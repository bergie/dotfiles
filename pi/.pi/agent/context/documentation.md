# Documentation and UI style guide

This guide states the writing rules of ASD-STE100 (Simplified Technical English) for this project, plus the project typography and Markdown structure rules. Apply it to README files, guides, reference documents, and context documents. The ASD-STE100 specification (ASD-STE100, current issue 9, from ASD) is the authority. This guide summarizes its Part 1 writing rules and says how this project applies Part 2, the dictionary.

## 1. Words

- Use only approved words. Use each word only in its approved part of speech and its approved meaning (Part 2 dictionary).
- Use one word for one meaning. Do not use synonyms for the same thing.
- Do not use contractions ("don't"), slang, jargon, or invented words.
- Write "for example", not "e.g.". Do not use "etc.", "i.e.", "and so on", or "and/or". Write "and" or "or".
- Spell out an acronym at its first use, unless it is a recorded technical name.
- Use technical names for things that the dictionary does not cover. A technical name is a noun or noun phrase. Record it (§4), use one form consistently, and keep a multi-word technical name to three words where you can.

## 2. Noun phrases

- Do not make a noun cluster of more than three words. Use hyphens or prepositions to make the relations clear.
- Use an article ("the", "a", "an") before a noun that needs one.

## 3. Verbs

- Use only approved verbs, with approved meanings and approved forms.
- Use the active voice. Name the actor that performs the action.
- In procedures, use the imperative. Put only one instruction in each sentence.
- Do not use -ing forms (gerunds, participles) as nouns or adjectives, except inside a recorded technical name.
- Do not use past participles as adjectives, except inside a recorded technical name.
- Do not use "should", "would", or "could" for requirements. Use "must" for a requirement, "can" for a possibility, and "may" for permission.
- Keep to simple tenses: present, past, and future.

## 4. Adjectives and adverbs

- Use only approved adjectives and approved adverbs.
- Do not use an adjective as an adverb, and do not make adverbs that the dictionary does not approve.

## 5. Pronouns

- Use only approved pronouns.
- Use "it", "this", "they", and "them" only when the noun that they replace is clear. Otherwise repeat the noun.
- Keep relative clauses ("which", "that", "who") short, and put them next to their noun.

## 6. Sentences and paragraphs

- Procedural sentences: maximum 20 words. Descriptive sentences: maximum 25 words.
- One topic per sentence. If a sentence holds two unrelated topics, make two sentences.
- One topic per paragraph. The first sentence states the topic. Maximum six sentences per paragraph.

## 7. Procedures

- Each step is one instruction in the imperative.
- Put the condition before the instruction: "If x is true, do y."
- Maximum ten steps per procedure. Present steps as a numbered list in execution order.

## 8. Punctuation

- Approved: period, comma, question mark, hyphen, apostrophe, parentheses, quotation marks, and a colon to introduce a list or an example.
- Not approved: semicolons, exclamation marks, and dashes (em or en). Make separate sentences instead.
- Do not use "/" for "and" or "or" in prose. Slashes are allowed inside technical names and inside code.
- Write each paragraph as one continuous line. Do not hard-wrap prose at a fixed column. Editors and viewers soft-wrap the text.

## 9. Part 2: the dictionary

The official ASD-STE100 dictionary (Part 2) is the authority for approved words. This project extends it through recorded technical names and additions. Record a new item here before you use it, and define per-document terms in the first section of that document.

Registered technical names (software-domain nouns): activation, adapter, announce, backpressure, Baseline (newly or widely available), branding, capability advertisement, claim URL, client graph, exported port, fan-out, has-first, host graph, host-link, information packet, light DOM, one-time code, pairing, processing pipeline, routing, subgraph, teardown, throttling, tier, upstream, downstream, view-model, vendoring, wire-safe, leaf node, runner library, early-return, round-trip. RRCP integration names: envelope, grant, revoke, spool, custody, xferlog, ndb snapshot, share, sync slug, sneakernet tray, transport node, version vector, sealed paper payload, grade, salt.

Registered word additions: automatically, explicitly, immediately, directly, vendor (verb), pin (verb), scope (verb), fork, merge, relay.

Registered participial modifiers used as technical names: signed, vendored, pinned, cached, scoped, retained, untrusted, registered, serialized, configured, pre-parsed, hand-maintained, kebab-case.

## 10. Typography rules (Atkinson Hyperlegible)

Select typefaces that prevent glyph confusion on low-resolution displays, e-ink screens, and small terminals.

| Role | Typeface | Weight | Use case |
|---|---|---|---|
| Body text | Atkinson Hyperlegible Next | Regular (400) | Prose, lists, and labels |
| Emphasis | Atkinson Hyperlegible Next | Bold (700) | Headings and key terms |
| Code and data | Atkinson Hyperlegible Mono | Regular (400) | Commands, paths, and identifiers |

- Set minimum text size. Use at least 16px (1rem) for body text on screen displays.
- Maintain line height. Set line height to 1.4 or greater for body text blocks.
- Preserve character distinction. Do not substitute typefaces where 1, l, and I or 0 and O share identical shapes.
- Bundle font files locally. Store font files in the repository under a permissive license (SIL Open Font License).

## 11. Document structure

Format all documentation as plain-text Markdown, so any text editor or terminal pager can display it without build tools.

- Limit heading depth. Use a maximum of three heading levels (`#`, `##`, `###`).
- State the purpose at the top. The first paragraph says what the document gives rules for and when to read it.
- Define technical names at the top of the document when the document introduces terms.
- Use numbered lists for procedures. Use `-` bullets for unordered items.
- Use one English variety. This document set uses US spelling (color, license, behavior).
