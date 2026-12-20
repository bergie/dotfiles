# Documentation and UI style guide

This guide defines the text, typography, and layout rules for technical documents and durable software systems. Every rule in this guide follows the ASD-STE100 specification. Apply it to README files, guides, reference documents, and context documents.

## 1. Technical names

Define project terms once at the top of each document. Use the exact same term throughout the document. Do not use synonyms.

- ASD-STE100: the Simplified Technical English specification.
- Information packet: a discrete data message that passes between two components.
- Technical name: an approved noun or noun phrase specific to a software project.

## 2. Text rules

Write clear, unambiguous text that stays readable across decades and translation tools.

- Use short sentences. Limit procedural instructions to 20 words or fewer. Limit descriptive sentences to 25 words or fewer.
- Use active voice. Name the actor that performs each action ("The parser reads the file", not "The file is read").
- Use one word for one meaning. Select a single approved verb for each operation (load, send, store, stop).
- Omit -ing verb forms. Do not use gerunds or present participles, except inside an approved technical name.
- Replace vague pronouns. Repeat the exact noun instead of "it", "this", or "they" when the reference can cause doubt.
- Write positive instructions. Tell the reader what to do before you state exceptions ("Save the file before you close the window").
- Use full forms. Write "do not", not "don't". Write "for example", not "e.g.". Do not use "etc.", "i.e.", or "and so on".
- Use one English variety. This document set uses US spelling (color, license, behavior).
- Do not use idioms or slang. State the rule directly instead.

## 3. Typography rules (Atkinson Hyperlegible)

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

## 4. Document structure

Format all documentation as plain-text Markdown, so any text editor or terminal pager can display it without build tools.

- Limit heading depth. Use a maximum of three heading levels (`#`, `##`, `###`).
- State the purpose at the top. The first paragraph says what the document gives rules for and when to read it.
- Use numbered lists for procedures. Present sequential steps in strict execution order.
- Use bullet lists for unordered items. Present options, features, or rules without sequence numbers. Use `-` as the bullet marker.
- Write each paragraph as one continuous line. Do not hard-wrap prose at a fixed column. Editors and viewers soft-wrap the text.
