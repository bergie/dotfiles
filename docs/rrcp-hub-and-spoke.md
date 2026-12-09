# RRCP hub-and-spoke deployment (boat, VPS, Volvelle fleet)

Design document for the production RRCP topology serving the Volvelle fleet. Implementation lands as Ansible roles and inventory groups in this repository (alongside `setup.yml` / `inventory.yml`).

## Goal

Two hub servers (boat, always-online VPS) and a fleet of Volvelle client devices, synchronizing everything the Volvelle docs specify — vault, PIM, reader content, mail, hazards, weather, Signal K context, notifications, Dacar policy, app bundles — using the RRCP profiles (`profiles/file-sync.md`, `profiles/mail.md`, `profiles/content-sync.md`, `profiles/grant-sync.md` in the rrcp repository). Deliverable: an Ansible playbook collection that provisions both hubs end-to-end and emits the per-client provisioning material.

## Architecture

**One root trust anchor, delegated administration** (Dacar SPEC §4.2, §7.2):

- **Root trust anchor** — one dedicated identity. Its private key lives on the operator's personal machine (never on any server) and is used only at genesis and for hub recovery; it is also the natural `authoritative` anchor for §8 Strict Consistency Challenges.
- **Genesis grants** — the anchor grants each hub `admin` on exactly the objects that hub administers (admin confers grant/revoke authority *for that exact object*; no cascade without wildcards, §3.2):
  - boat identity: admin on `rrcp:sync:notes`, `rrcp:sync:pim`, `rrcp:content:sk`, `rrcp:content:weather`, `rrcp:content:hazards`, `rrcp:content:library`, `rrcp:mail:personal`, `rrcp:mail:work`, `rrcp:mail:winlink`, and boat-local `rrcp:cmd:*` objects.
  - VPS identity: admin on `rrcp:content:feeds`, `rrcp:content:articles`, `rrcp:content:books`, `rrcp:cmd:content-fetch`, and distill/fetch `rrcp:cmd:*` objects.
- **Hubs self-issue everything else.** Every client grant (read/write/execute per share, collection, or account) and every replica grant is issued by the hub whose object it is — the receiver verifies each cap through the delegation chain (hub admin → anchor genesis, §7.2).
- **One namespace, one salt, one policy CRDT.** All nodes pin the single anchor and share one privacy salt; policy converges over one grant-sync stream (RRCP `cmd=lxm` or RFed `dacar.policy.v1`).

Fleet clients hold **provisioned grants, never owner keys** (grant-sync model, `profiles/grant-sync.md`) — the fail-closed bootstrap of profile §9.4; anchors are always out-of-band provisioning. "VPS has no access to boat resources" remains cryptographic: a compromised VPS identity holds admin only on VPS objects and cannot mint a grant on any boat object, while the only root key lives off-server (blast radius equals the two-domain design, minus a root key on an always-online host). What this bounds is *minting* authority: the VPS's replica write grants (D4) can still alter the replicated shares, which is why internet-facing workers are isolated from the hub daemon (D14) and why replica relations stay minimal.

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

- **D1 — Boat terminates all email.** The radio hardware itself lives on board — pat drives the HF transceiver and modem directly, and Winlink sessions happen where the antenna is — so the mail-gateway role (`profiles/mail.md`) belongs on the boat: personal + work IMAP/SMTP bridges plus the Winlink client. Account credentials live only on the boat; the spool never carries them (mail profile §10). Clients sync mail as spool fetches from the boat; new upstream mail arrives during boat online windows (IMAP `IDLE`/poll) or HF sessions (Winlink).
- **D2 — Boat is the hazard (GDACS) gateway**, filtering by its always-on GPS position (relevant-area selection). Fetches during online windows; ttl-class records bound staleness so a rejoining device never replays expired hazards. High-severity events ride flash grade and mirror into `volvelle.notify`.
- **D3 — Weather is boat-only** for now: summary/tide replace-slots plus full GRIBs as W-custody payloads fetched on demand. No VPS weather collection; revisit if long boat-offline gaps demand it.
- **D4 — Boat content replicates to the VPS for redundancy:** the vault share, PIM shares, EPUB library, and the small Signal K subset. The VPS holds replica grants (read+write, issued by the boat under its object admin) so it can serve ashore clients and push ashore-made edits back — but it holds no admin on those objects itself and never any anchor material.
- **D5 — Single trust anchor with delegated hub administration** (above): genesis grants from the anchor machine, then the boat and VPS self-issue all client and replica grants under one namespace, one salt, one policy stream. Revocations ride grade 0, bootstrap A, grants G; envelope ttl ≥ intake horizon. Revoking a hub means the anchor revokes its admin tuples (its already-issued client grants then die individually, the standard partition penalty; destructive operations use the §8 Challenge).
- **D5a — Anchor custody.** The anchor identity is generated once, backed up as a Shamir-split recovery file (D12), and never stored on the boat or the VPS. New boat objects require a new anchor-issued admin grant (a deliberate, one-command act on the operator's machine — accepted in exchange for keeping object names spec-conformant, `rrcp:sync:<share>` / `rrcp:mail:<account>` / `rrcp:content:<collection>`, with no synthetic origin-segment prefixes).
- **D6 — VPS role:** always-online spool and drain point; content gateway for internet content (feed slots/items, web-article pool with ETag conditional fetching and refcount+pin GC); **e-book catalogs** (D11); `content-fetch` fulfillment through the documented 4-stage pipeline — curl-impersonate → browser WebExtension → Wayback CDX fallback on 404/410/dead pages → tombstone (reader.md §9.3, SSRF-guarded; `NEEDS_BROWSER` custody is accepted by the operator's browser-equipped laptop/phone running the reticulum-js WebExtension) — and distill-job custody; redundancy replicas; one LXMF propagation node.
- **D7 — Boat is the relay for VPS-originated deliveries to LoRa/BLE-only clients.** RNS transport enabled on the boat so paths propagate boat⇄VPS; the VPS addresses per-client envelopes to each client's transport destination and drains opportunistically. One origin per collection — relays carry opaque envelopes and never re-mint caps.
- **D8 — LXMF propagation:** the boat already runs one; the VPS adds one. Chat/LXMF does not ride RRCP (chat.rom fetches LXMF locally on the identity holder).
- **D9 — Clients pull on wake** (mail-list / content-pull catch-up, per profile push/pull rules); push reserved for flash/priority alerts, revocations, and always-connected clients.
- **D10 — Sneakernet CLA** for marina/courier runs: `rrcp-sneakernet --for <client identity>` loads manifests, deltas, and W-grade bulk (EPUBs, GRIBs) that LoRa can never carry. **Accepted risk:** a stopgap for failed network infrastructure (and, rarely, for very large transfers), not a hardened bearer. Envelopes are plaintext and the bearer is self-attested (SPEC §4.3), so a stick is public media *and* a credential handover — it carries the grantee's caps. Trusted-courier, short-window, wiped-after-trip only; no protocol change is planned.
- **D11 — The e-book pipeline is split by source, presented uniformly as OPDS, and on-demand.** Every book source publishes an OPDS catalog and one entry in the vault's `notes/catalogs.opml`; each catalog is owned by exactly one hub, and `catalog-search` / `opds-acq://` fetch requests route to the owning hub's collection:
  - **Boat** — the onboard library exposed as its own OPDS catalog (slot `lib-boat`, collection `rrcp:content:library`), plus its own OPDS server for aboard browsing. This is the only book index that syncs proactively: the user's own curated set is small, so its slot rides as a replace-class record for offline browsing.
  - **VPS** — Standard Ebooks and Project Gutenberg OPDS **plus Internet Archive's official OPDS feed** (stock OPDS, no adapter) as the initial catalog list (collection `rrcp:content:books`): **never mirrored wholesale** — no catalog index syncs. Browsing and search are on-demand (`catalog-search` jobs, paginated reply pages against upstream OPDS or a local search index); books are fetched on request, processed, and retained permanently on the VPS (Class A, public domain) — the mirror grows with use, never by bulk download. The boat pulls from the mirror during online windows for redundancy. Further libraries later land the same way — a VPS-side adapter plus one `catalogs.opml` entry, no client or wire change.
  - Book pool objects are content-addressed (`url_hash` + payload digest, content-sync §3.2), so a title present on both hubs is one object, and devices pull-and-pin (`content-pin`) from whichever hub they reach. Book payloads ride W-grade custody. Heavy processing (PDF → Markdown, OCR) runs on the hub that holds the source, inside the fetch custody lifecycle (reader.md §9.2–§9.4); user-initiated conversions ride distill jobs (P24).
- **D12 — Anchor recovery: Shamir-split recovery file (security review).** The anchor stays a *single identity* — the only anchor form every port can pin today (the rrcpd CLIs take one `--owner-public-key`; Dacar threshold groups are specified, but no store persists a group keyset yet). Its irreplaceable material is split with Shamir Secret Sharing: the 64-byte identity file (Dacar SPEC §13.10) plus the fleet salt, which the anchor's store must share or its grants hash to nothing. The rest of the anchor store (`state`, `clock`, `sent`, `ledger`) is deliberately left out — it is rebuildable, and a fresh HLC at correct wall time is always newer than past acts — so the recovery file stays static across genesis acts. Share placement: fewer than M shares on servers (none on the VPS), the rest spread across boat and shore so recovery works both when the laptop dies aboard and when the boat is lost. Usage: reassemble and sign on a fresh or air-gapped machine with `dacar grant --no-apply -o` / paper export, so the key never touches a networked device; check `SHA-256(pubkey)[:16]` against the anchor hash every node pins (Shamir has no integrity — keep M+1 shares reachable to isolate a bad one); sync time first (§12 rejects anything more than 24 h in the future); wipe afterwards. Accepted trade: SSS gives backup confidentiality and availability, not split control — any M shares *are* the anchor, and every use reconstitutes the full key on one machine.
- **D13 — Re-anchoring is the compromise response (security review).** If the anchor key or enough shares leak, mint a new anchor, add it beside the old one in every node's anchor list (the rrcpd library already accepts several anchors; its CLI needs a flag), re-issue the genesis grants, then remove the old one. Root on the hubs and Ansible reach on POSIX clients makes this a playbook run; T-Deck Max nodes are manual (flash + bundle), so the sweep is only as complete as physical reach, and a device still pinning the old anchor is treated as hostile until re-provisioned. Re-anchoring restores *authority* — not the integrity of data already accepted under the old grants, nor the confidentiality of anything already read.
- **D14 — Worker isolation on the hubs (security review).** Internet-facing work runs as separate Unix users from the hub daemon: on the VPS the feed, article, book-mirror, and distill workers; on the boat the GDACS/weather/GRIB fetchers, the mail bridge, `pat`, and Signal K. Hub material (`~/.dacar`, `~/.reticulum`, the spool) stays `0600`/`0700`; each worker holds only its own upstream credentials. The handoff is deliberately narrow: `rrcpd` authorizes and SSRF-checks a `content-fetch`, then drops a validated request (URL, kind, `url_hash`, job id — never an envelope) into a worker inbox; the worker writes content objects to an outbox it owns, and the hub user validates them (schema, size, MIME, `O_NOFOLLOW`) and copies them into the canonical store. Workers never get a write path into `tx/`, `rx/`, `custody/`, `state/`, share roots, or `mail/outbox/`: anything that can write there is published to the whole fleet under a hub-minted cap. A kernel egress filter on the worker UID (loopback, RFC 1918, CGNAT, link-local including cloud metadata, ULA, and the host's own address) backstops the application-level SSRF guard against DNS rebinding and redirects — today that guard is normative only in the Draft content-sync profile, and the shipped `rss-fetch` checks the URL scheme alone. Hardened systemd units (`NoNewPrivileges`, `ProtectSystem=strict`, `ProtectHome`, `PrivateTmp`, `MemoryMax`, `CPUQuota`) bound a runaway parser. Unchanged residuals: the replica write grants (D4), the `NEEDS_BROWSER` stage on the operator's devices, and fetched content as untrusted input to client-side parsers.

## Data → mechanism map

| Data | Mechanism | Origin / grant issuer | Grades |
|---|---|---|---|
| Vault (`notes/`, journal, clippings, drafts, OPML) | file-sync `rrcp:sync:notes` | boat, all nodes edit | A manifests / G deltas |
| PIM (`contacts/ cal/ tasks/`, freebusy) | file-sync `rrcp:sync:pim` + pim.md §7 conflict rules | boat | A / G |
| EPUB library — onboard | boat's onboard library as its own OPDS catalog: `lib-boat` slot (the only proactively-synced book index) + book pool objects; devices `catalog-search` / `content-fetch kind=book` + `content-pin` | boat (`rrcp:content:library`) | G index / W books |
| EPUB library — internet catalogs | on-demand only: `catalog-search` + `content-fetch kind=book` against SE/Gutenberg via the VPS; fetched books retained permanently, mirror grows with use (D11) | VPS (`rrcp:content:books`) | A search / W books |
| ZIM archives | boat-resident; reached via `sys/zim` over RNS when aboard or by sneakernet | boat | — |
| Feeds (RSS/Atom) | content-sync: replace index slots + append items (GUID dedup, per-slot cursor, `retention=read|latest`, cap 50) | VPS | G |
| Web articles / read-later | content-sync pool (`url_hash` identity, conditional fetch, refcount+pin GC) | VPS | G; W >64 KiB custody |
| Hazards (GDACS) | content-sync ttl events + `volvelle.notify` mirror | boat (GPS-filtered) | 0 Orange/Red, A otherwise |
| Weather & tides | replace slots + GRIBs as W-custody payloads on demand | boat only (D3) | G summaries / W GRIBs |
| Signal K context | replace-class slots (position, route horizon, depth/wind/battery) feeding `sys/context/space` (CE6: the context store never syncs; its inputs do) | boat; small subset replicated to VPS (D4) | G |
| Mail personal/work | mail profile gateway on boat; SMTP submission listener for POSIX MUAs | boat (D1) | A text / W parts |
| Winlink | mail profile `rrcp:mail:winlink`; `mail-poll` gated by boat connectivity/rig policy | boat | A |
| Dacar policy | grant-sync `cmd=lxm` sealed paper (one stream) | anchor (genesis) + each hub for its own objects | 0 / A / G |
| `volvelle.notify` alerts | producer per client envelope | both hubs (vessel alerts boat; job completions VPS) | 0 / A |
| Reader fetches | client → gateway owning the URL's collection; the VPS runs the 4-stage pipeline incl. Wayback CDX fallback for 404'd pages (reader.md §9.3), SSRF-guarded; `NEEDS_BROWSER` custody to the operator's browser hosts | clients → hub | A → G/W |
| Distill jobs (P24) | spool jobs `distill/<kind>`; hubs advertise families; results land as files in synced trees | clients → hub | G/W |
| App bundles / ROMs | hash-addressed RRCP payloads or sneakernet; optional `rrcp:sync:apps` share | signing host | G |
| Never synced | `var/cache/*`, `sys/context/*`, chat logs, per-device `pos/`/prefs/state, spools themselves | device-local | — |

## Implementation plan: Ansible (this repository)

Extend this repo's Ansible layout — new inventory groups for the two hubs, plus roles per concern:

```text
inventory.yml               # add [boat] and [vps] groups next to the existing ones
roles/
  rns                       # RNS config: TCPServer (vps) / TCPClient+AutoInterface+RNode+transport (boat)
  rrcpd                     # spool dirs, multi-share config files, daemon units, grade/TTL policy
  dacar                     # genesis grants from the anchor machine; hub stores pinned to the one anchor; per-node grant minting, anchor bundles
  content-gateway           # per-node workers: feeds/articles/book-mirrors (vps), hazards/SK/GRIB/onboard-library (boat)
  worker-sandbox            # shared hardening for every internet-facing worker (D14): dedicated users, hardened units, UID egress filter, request-inbox / result-outbox handoff
  mail-gateway              # IMAP/SMTP bridges + SMTP submission listener (boat; credentials via ansible-vault)
  winlink                   # pat + rig policy (boat)
  lxmf-propagation          # propagation node (vps; boat already runs one)
  client-provisioning       # emit per-device bundles: identity, grants, salts, anchors, rns + share configs
playbooks: site.yml boat.yml vps.yml provision-client.yml
```

- Hubs and POSIX clients (laptop/phone host graphs) are Ansible-managed; T-Deck Max provisioning stays manual (flash + copy the emitted bundle), so `provision-client.yml` runs in emit-only mode for devices it cannot reach.
- Secrets (IMAP/SMTP credentials, Winlink) live in ansible-vault and never appear in spool config, envelopes, or logs (mail profile §10).
- Worker isolation (D14): `worker-sandbox` creates one user and one hardened unit per internet-facing worker, installs the UID egress filter, and owns the handoff directories — a hub-owned request inbox and a worker-owned result outbox. The role asserts that no worker has a write path into the spool, a share root, or a mail outbox.
- Envelope TTL sizing: mail/content 30 d; vault/pim deltas 30–90 d; policy ≥ intake horizon (180 d floor; 365 d if courier-heavy).

## Open questions

- **Failover serving from VPS replicas:** trivial in the single-anchor model — the boat (admin on its objects) simply issues the VPS a `write` grant on `rrcp:content:sk`, making it a secondary gateway for that collection while the boat is offline. Decide whether SK context should be available ashore during boat outages, and similarly which replicas get which relations.
- **Mailbox replication for redundancy:** replicate the boat's maildirs to a VPS replica share? Default no — client snapshots and the mail profile's snapshot model may suffice.
- **Feed poll cadences, hazard area radius, GRIB regions** — deployment parameters to pin during implementation (book-mirror growth is inherently on-demand per D11; only the onboard-library slot and any explicitly curated lists sync proactively).
- **What the boat caches proactively from VPS collections** for aboard clients when the VPS is unreachable (relay-only default per D7, or boat-side pull grants).
- **Wildcard genesis tuples:** every `rrcp:sync:<share>` and `rrcp:mail:<account>` object is boat-administered (the VPS holds only replica grants there), so two suffix-wildcard genesis tuples — `admin` on `rrcp:sync:*` and `rrcp:mail:*` for the boat — would confine anchor acts, and thus recovery-file reassemblies (D12), to content and command objects. Blocked on the "signing host" of the optional `rrcp:sync:apps` share, which the boat would then administer too.
