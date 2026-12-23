# RRCP hub-and-spoke deployment (boat, VPS, Volvelle fleet)

Design document for the production RRCP topology. The topology serves the Volvelle fleet. The implementation lands as Ansible roles and inventory groups in this repository, next to `setup.yml` and `inventory.yml`.

## Goal

The design covers two hub servers (the boat and an always-online VPS) and a fleet of Volvelle client devices. The fleet synchronizes everything that the Volvelle docs specify: vault, PIM, reader content, mail, hazards, weather, Signal K context, notifications, Dacar policy, and app bundles. The sync uses the RRCP profiles (`profiles/file-sync.md`, `profiles/mail.md`, `profiles/content-sync.md`, and `profiles/grant-sync.md` in the rrcp repository). The deliverable is an Ansible playbook collection. It provisions both hubs end-to-end and emits the material to provision each client.

## Architecture

**One root trust anchor. The anchor delegates administration** (Dacar SPEC §4.2, §7.2):

- **Root trust anchor**: one dedicated identity. Its private key lives on the personal machine of the operator (never on a server). The anchor uses the key only at genesis and for hub recovery. It is also the natural `authoritative` anchor for the §8 Strict Consistency Challenges.
- **Genesis grants**: the anchor grants each hub `admin` on exactly the objects that the hub administers. The `admin` relation confers authority to grant and revoke *for that exact object* only. Without wildcards, that authority does not cascade (§3.2):
  - boat identity: admin on `rrcp:sync:notes`, `rrcp:sync:pim`, `rrcp:content:sk`, `rrcp:content:weather`, `rrcp:content:hazards`, `rrcp:content:library`, `rrcp:mail:personal`, `rrcp:mail:work`, `rrcp:mail:winlink`, and boat-local `rrcp:cmd:*` objects.
  - VPS identity: admin on `rrcp:content:feeds`, `rrcp:content:articles`, `rrcp:content:books`, `rrcp:cmd:content-fetch`, and the distill and fetch `rrcp:cmd:*` objects.
- **Hubs self-issue everything else.** The hub that owns an object issues every client grant (read, write, or execute per share, collection, or account) and every replica grant. The receiver verifies each cap through the delegation chain (hub admin → anchor genesis, §7.2).
- **One namespace, one salt, one policy CRDT.** All nodes pin the single anchor and share one privacy salt. Policy converges over one grant-sync stream (RRCP `cmd=lxm` or RFed `dacar.policy.v1`).

Fleet clients hold **provisioned grants, never owner keys** (grant-sync model, `profiles/grant-sync.md`). This is the fail-closed bootstrap of profile §9.4. Anchors are always out-of-band provisioning. The rule "the VPS has no access to boat resources" stays cryptographic. A compromised VPS identity holds admin only on VPS objects. It cannot mint a grant on any boat object. The only root key lives off a server. The blast radius equals the two-domain design, minus a root key on an always-online host. This bounds the *minting* authority only. The replica write grants of the VPS (D4) can still alter the replica shares. For that reason, internet-facing workers stay isolated from the hub daemon (D14), and replica relations stay minimal.

```text
                ┌───────────────────────────────┐
                │ VPS · always online           │  TCPServerInterface (public)
                │ feeds + web-article pool      │◀──── clients with internet
                │ book mirrors (SE, Gutenberg)  │      (TCP)
                │ content-fetch / distill       │
                │ redundancy replicas of boat   │
                │ content + LXMF propagation    │
                └──────┬────────────────────────┘
     TCP (boat-initiated when online, rrcpd self-heals)
                ┌──────┴────────────────────────┐
                │ BOAT · sometimes internet     │  TCPClient → VPS
                │ MAIL gateway (pat + HF rig,   │  AutoInterface (aboard LAN)
                │  IMAP/SMTP, Winlink), GDACS,  │  RNode LoRa + BLE (field)
                │  SK, GRIBs, onboard library,  │  RNS transport: enabled
                │  notify, LXMF propagation     │
                └──────┬────────────────────────┘
                       ▼
        fleet: T-Deck Max, phones, laptops
        aboard: AutoInterface/BLE · field: LoRa/BLE ·
        offline: sneakernet stick · ashore: TCP → VPS
```

## Decisions (design session 2026-12-10)

- **D1: Boat terminates all email.** The radio hardware lives on board. The `pat` client drives the HF transceiver and modem directly. Winlink sessions happen where the antenna is. For that reason, the mail-gateway role (`profiles/mail.md`) belongs on the boat: personal and work IMAP and SMTP bridges, plus the Winlink client. Account credentials live only on the boat. The spool never carries them (mail profile §10). Clients sync mail as spool fetches from the boat. New upstream mail arrives during the online windows of the boat (IMAP `IDLE` or poll) or in HF sessions (Winlink).
- **D2: Boat is the hazard (GDACS) gateway.** The boat filters by its always-on GPS position (relevant-area selection). It fetches during its online windows. ttl-class records bound staleness, so a device that rejoins never replays expired hazards. High-severity events ride the flash grade and mirror into `volvelle.notify`.
- **D3: Weather stays on the boat** for now. The boat serves summary and tide replace-slots, plus full GRIBs as W-custody payloads that it fetches on demand. The VPS holds no weather collection. Revisit this if long offline periods on the boat demand it.
- **D4: Boat content replicates to the VPS for redundancy.** The set is: the vault share, the PIM shares, the EPUB library, and the small Signal K subset. The boat issues the replica grants (read and write) under its object admin. With them, the VPS can serve clients ashore and push edits made ashore back. The VPS holds no admin on those objects itself. It never holds anchor material.
- **D5: One trust anchor. The anchor delegates hub administration** (see above). Genesis grants come from the anchor machine. Then the boat and the VPS self-issue all client and replica grants, under one namespace, one salt, and one policy stream. Revocations ride grade 0, bootstrap A, and grants G. The envelope ttl is at least the intake horizon. When a hub loses its authority, the anchor revokes its admin tuples. The client grants that the hub issued before then die individually. That is the standard partition penalty. Destructive operations use the §8 Challenge.
- **D5a: Anchor custody.** The operator generates the anchor identity once, backs it up as a Shamir-split recovery file (D12), and never stores it on the boat or the VPS. New boat objects require a new admin grant that the anchor issues. This is a deliberate, one-command act on the machine of the operator. The operator accepts it in exchange for object names that conform to the spec (`rrcp:sync:<share>`, `rrcp:mail:<account>`, or `rrcp:content:<collection>`), with no synthetic origin-segment prefixes.
- **D6: VPS role.** The VPS is the always-online spool and drain point. It is the content gateway for internet content: feed slots and items, the web-article pool with ETag conditional fetch and refcount+pin GC, and the **e-book catalogs** (D11). It fulfills `content-fetch` through the documented 4-stage pipeline: curl-impersonate → browser WebExtension → Wayback CDX fallback on 404, 410, or dead pages → tombstone (reader.md §9.3, with the SSRF guard). The operator accepts the `NEEDS_BROWSER` custody on the browser-equipped laptop or phone that runs the reticulum-js WebExtension. The VPS also holds distill-job custody, redundancy replicas, and one LXMF propagation node.
- **D7: Boat is the relay for deliveries that originate at the VPS, to clients that only reach LoRa or BLE.** The boat enables RNS transport, so paths propagate between boat and VPS. The VPS addresses per-client envelopes to the transport destination of each client and drains opportunistically. One origin per collection. Relays carry opaque envelopes and never re-mint caps.
- **D8: LXMF propagation.** The boat already runs one propagation node. The VPS adds one. Chat and LXMF do not ride RRCP (the chat.rom fetches LXMF locally on the identity holder).
- **D9: Clients pull on wake.** They catch up through mail-list and content-pull, per the push and pull rules of the profiles. Push stays reserved for flash and priority alerts, revocations, and always-connected clients.
- **D10: Sneakernet CLA for runs by marina or courier.** The `rrcp-sneakernet --for <client identity>` command loads manifests, deltas, and W-grade bulk (EPUBs, GRIBs) that LoRa can never carry. **Accepted risk:** it is a stopgap for failed network infrastructure (and, rarely, for very large transfers), not a hardened bearer. Envelopes are plaintext and the bearer is self-attested (SPEC §4.3). A stick is therefore public media *and* a credential handover: it carries the caps of the grantee. Use it only with a trusted courier, a short window, and a wipe after the trip. No protocol change is planned.
- **D11: The e-book pipeline splits by source, presents uniformly as OPDS, and works on demand.** Every book source publishes an OPDS catalog and one entry in the `notes/catalogs.opml` file of the vault. Exactly one hub owns each catalog. Fetch requests of type `catalog-search` or `opds-acq://` route to the collection of the hub that owns the catalog:
  - **Boat**: the boat exposes the onboard library as its own OPDS catalog (slot `lib-boat`, collection `rrcp:content:library`), plus its own OPDS server for browsing aboard. This is the only book index that syncs proactively. The set that the user curates is small, so its slot rides as a replace-class record for offline browsing.
  - **VPS**: the initial catalog list is Standard Ebooks and Project Gutenberg OPDS, **plus the official OPDS feed of the Internet Archive** (stock OPDS, no adapter), under collection `rrcp:content:books`. **Never mirror a catalog wholesale:** no catalog index syncs. Browsing and search are on demand (`catalog-search` jobs, paginated reply pages against the upstream OPDS or a local search index). The VPS fetches books on request, processes them, and retains them permanently (Class A, public domain). The mirror grows with use, never by bulk download. The boat pulls from the mirror during its online windows, for redundancy. Further libraries later land the same way: a VPS-side adapter, plus one `catalogs.opml` entry, with no change to clients or the wire.
  - Book pool objects are content-addressed (`url_hash` + payload digest, content-sync §3.2). A title that is present on both hubs is therefore one object. Devices pull and pin (`content-pin`) from whichever hub they reach. Book payloads ride W-grade custody. Heavy processing (PDF → Markdown, OCR) runs on the hub that holds the source, inside the fetch custody lifecycle (reader.md §9.2 to §9.4). Conversions that the user initiates ride distill jobs (P24).
- **D12: Anchor recovery, with a Shamir-split recovery file (security review).** The anchor stays a *single identity*. It is the only anchor form that every port can pin today: the rrcpd CLIs take one `--owner-public-key`. Dacar specifies threshold groups, but no store persists a group keyset yet. Its irreplaceable material is the 64-byte identity file (Dacar SPEC §13.10) plus the fleet salt. The operator splits that material with Shamir Secret Sharing. The store of the anchor must share that salt, or its grants hash to nothing. The rest of the anchor store (`state`, `clock`, `sent`, `ledger`) is deliberately left out. It is rebuildable, and a fresh HLC at the correct wall time is always newer than past acts. The recovery file therefore stays static across genesis acts. Share placement: fewer than M shares on servers (none on the VPS). The rest spread across boat and shore. Recovery then works both when the laptop dies aboard and when the boat is lost. Usage: reassemble and sign on a fresh or air-gapped machine, with `dacar grant --no-apply -o` or paper export. The key then never touches a networked device. Check `SHA-256(pubkey)[:16]` against the anchor hash that every node pins. Shamir has no integrity check, so keep M+1 shares reachable to isolate a bad share. Sync time first (§12 rejects anything more than 24 h in the future). Wipe afterwards. **Accepted trade:** SSS gives backup confidentiality and availability, not split control. Any M shares *are* the anchor, and every use reconstitutes the full key on one machine.
- **D13: Re-anchoring is the compromise response (security review).** If the anchor key leaks, or enough shares leak, mint a new anchor. Add it beside the old one in the anchor list of every node. The rrcpd library already accepts several anchors. Its CLI needs a flag for this. Re-issue the genesis grants. Then remove the old anchor. Root on the hubs and Ansible reach on POSIX clients make this a playbook run. T-Deck Max nodes are manual (flash, then bundle). The sweep is therefore only as complete as physical reach. A device that still pins the old anchor is hostile until the fleet re-provisions it. Re-anchoring restores *authority*. It does not restore the integrity of data accepted under the old grants, nor the confidentiality of anything already read.
- **D14: Worker isolation on the hubs (security review).** Internet-facing work runs as separate Unix users, not as the hub daemon user. On the VPS: the feed, article, book-mirror, and distill workers. On the boat: the GDACS, weather, and GRIB fetchers, the mail bridge, `pat`, and Signal K. Hub material (`~/.dacar`, `~/.reticulum`, the spool) stays at mode `0600` or `0700`. Each worker holds only its own upstream credentials. The handoff is deliberately narrow. `rrcpd` authorizes a `content-fetch` and checks it for SSRF. It then drops a request that it validated (URL, kind, `url_hash`, job id, never an envelope) into the inbox of a worker. The worker writes content objects to an outbox that it owns. The hub user validates them (schema, size, MIME, `O_NOFOLLOW`) and copies them into the canonical store. Workers never get a write path into `tx/`, `rx/`, `custody/`, `state/`, share roots, or `mail/outbox/`. Anything that can write there is published to the whole fleet under a cap that the hub minted. A kernel egress filter on the worker UID backstops the application-level SSRF guard against DNS rebinding and redirects. The filter blocks loopback, RFC 1918, CGNAT, link-local ranges (including cloud metadata), ULA, and the address of the host. Today that guard is normative only in the Draft content-sync profile, and the shipped `rss-fetch` checks the URL scheme alone. Hardened systemd units (`NoNewPrivileges`, `ProtectSystem=strict`, `ProtectHome`, `PrivateTmp`, `MemoryMax`, `CPUQuota`) bound a parser that runs away. **Unchanged residuals:** the replica write grants (D4), the `NEEDS_BROWSER` stage on the devices of the operator, and fetched content as untrusted input to parsers on the client side.

## Data → mechanism map

| Data | Mechanism | Origin and grant issuer | Grades |
|---|---|---|---|
| Vault (`notes/`, journal, clippings, drafts, OPML) | file-sync `rrcp:sync:notes` | boat, all nodes edit | A manifests, G deltas |
| PIM (`contacts/ cal/ tasks/`, freebusy) | file-sync `rrcp:sync:pim`, plus the pim.md §7 conflict rules | boat | A, G |
| EPUB library, onboard | the onboard library of the boat as its own OPDS catalog: `lib-boat` slot (the only book index that syncs proactively), plus book pool objects. Devices use `catalog-search`, `content-fetch kind=book`, and `content-pin` | boat (`rrcp:content:library`) | G index, W books |
| EPUB library, internet catalogs | on demand only: `catalog-search` and `content-fetch kind=book` against SE and Gutenberg through the VPS. The VPS retains fetched books permanently, and the mirror grows with use (D11) | VPS (`rrcp:content:books`) | A search, W books |
| ZIM archives | resident on the boat. Reachable via `sys/zim` over RNS when aboard, or by sneakernet | boat | none |
| Feeds (RSS and Atom) | content-sync: replace index slots and append items (GUID dedup, per-slot cursor, `retention=read|latest`, cap 50) | VPS | G |
| Web articles and read-later | content-sync pool (`url_hash` identity, conditional fetch, refcount+pin GC) | VPS | G, W above 64 KiB custody |
| Hazards (GDACS) | content-sync ttl events, plus a `volvelle.notify` mirror | boat (GPS position filter) | 0 Orange or Red, A otherwise |
| Weather and tides | replace slots, and GRIBs as W-custody payloads on demand | boat only (D3) | G summaries, W GRIBs |
| Signal K context | replace-class slots (position, route horizon, depth, wind, battery) that feed `sys/context/space` (CE6: the context store never syncs, but its inputs do) | boat. A small subset replicates to the VPS (D4) | G |
| Mail personal and work | mail profile gateway on boat, plus an SMTP submission listener for POSIX MUAs | boat (D1) | A text, W parts |
| Winlink | mail profile `rrcp:mail:winlink`. `mail-poll` runs only when boat connectivity and rig policy allow | boat | A |
| Dacar policy | grant-sync `cmd=lxm` sealed paper payload (one stream) | anchor (genesis), and each hub for its own objects | 0, A, G |
| `volvelle.notify` alerts | producer per client envelope | both hubs (vessel alerts on the boat, job completions on the VPS) | 0, A |
| Reader fetches | client → gateway that owns the URL collection. The VPS runs the 4-stage pipeline, with Wayback CDX fallback for 404 pages (reader.md §9.3) and the SSRF guard. `NEEDS_BROWSER` custody goes to the browser hosts of the operator | clients → hub | A → G or W |
| Distill jobs (P24) | spool jobs `distill/<kind>`. Hubs advertise families. Results land as files in the trees that sync | clients → hub | G, W |
| App bundles and ROMs | hash-addressed RRCP payloads, or sneakernet. Optional `rrcp:sync:apps` share | signing host | G |
| Never synced | `var/cache/*`, `sys/context/*`, chat logs, per-device `pos/`, prefs, and state, and the spools themselves | device-local | none |

## Implementation plan: Ansible (this repository)

Extend the Ansible layout of this repository: new inventory groups for the two hubs, plus roles per concern:

```text
inventory.yml               # add [boat] and [vps] groups next to the existing ones
roles/
  rns                       # RNS config: TCPServer (vps), and TCPClient+AutoInterface+RNode+transport (boat)
  rrcpd                     # spool dirs, multi-share config files, daemon units, grade and TTL policy
  dacar                     # genesis grants from the anchor machine, hub stores pinned to the one anchor, per-node grant minting and anchor bundles
  content-gateway           # per-node workers: feeds, articles, and book-mirrors (vps); hazards, SK, GRIB, and onboard-library (boat)
  worker-sandbox            # shared hardening for every internet-facing worker (D14): dedicated users, hardened units, UID egress filter, request-inbox and result-outbox handoff
  mail-gateway              # IMAP and SMTP bridges, plus SMTP submission listener (boat, credentials via ansible-vault)
  winlink                   # pat and rig policy (boat)
  lxmf-propagation          # propagation node (vps, the boat already runs one)
  client-provisioning       # emit per-device bundles: identity, grants, salts, anchors, rns and share configs
playbooks: site.yml boat.yml vps.yml provision-client.yml
```

- The Ansible setup manages the hubs and the POSIX clients (laptop and phone host graphs). T-Deck Max provisioning stays manual (flash, then copy the emitted bundle). So `provision-client.yml` runs in emit-only mode for devices that it cannot reach.
- Secrets (IMAP and SMTP credentials, Winlink) live in ansible-vault and never appear in spool config, envelopes, or logs (mail profile §10).
- Worker isolation (D14): `worker-sandbox` creates one user and one hardened unit per internet-facing worker, installs the UID egress filter, and owns the handoff directories: a request inbox owned by the hub, and a result outbox owned by the worker. The role asserts that no worker has a write path into the spool, a share root, or a mail outbox.
- Envelope TTL sizing: mail and content 30 d. Vault and PIM deltas 30 to 90 d. Policy at least the intake horizon (180 d floor, 365 d if courier traffic is heavy).

## Open questions

- **Failover serving from VPS replicas:** trivial in the single-anchor model. The boat (admin on its objects) simply issues the VPS a `write` grant on `rrcp:content:sk`. The VPS then acts as a secondary gateway for that collection while the boat is offline. Decide whether the SK context is available ashore during boat outages, and which replicas get which relations.
- **Mailbox replication for redundancy:** replicate the maildirs of the boat to a VPS replica share? The default is no. Client snapshots and the snapshot model of the mail profile may suffice.
- **Feed poll cadences, hazard area radius, GRIB regions:** deployment parameters to pin during implementation. Book-mirror growth is inherently on demand per D11. Only the onboard-library slot and any lists that are curated explicitly sync proactively.
- **What the boat caches proactively from VPS collections** for aboard clients when the VPS is unreachable (relay-only default per D7, or pull grants on the boat side).
- **Wildcard genesis tuples:** every `rrcp:sync:<share>` and `rrcp:mail:<account>` object is administered by the boat (the VPS holds only replica grants there). Two suffix-wildcard genesis tuples for the boat, `admin` on `rrcp:sync:*` and on `rrcp:mail:*`, would then confine anchor acts, and thus recovery-file reassemblies (D12), to content and command objects. This is blocked on the "signing host" of the optional `rrcp:sync:apps` share. The boat would administer that share too.
