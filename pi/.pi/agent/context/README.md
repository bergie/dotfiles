# Context documents

This directory contains reference documents for use across multiple projects. Pi does not load them automatically. Reference a document by path when you need it:

```
read ~/.pi/agent/context/component-basics.md
```

## Document structure

Write every context document to the same structure:

1. A `#` title that names the subject.
2. A purpose paragraph. State what the document gives rules for and when to load it.
3. A technical names list when the document introduces terms. Define each term once. Use the same term throughout.
4. `##` sections and `###` subsections. Do not use more than three heading levels.
5. Numbered lists for procedures. Present steps in execution order.
6. `-` bullets for unordered rules and options.

Write the text to ASD-STE100 (Simplified Technical English). `documentation.md` in this directory is the style guide. Its rules cover voice, sentence length, word choice, typography, and Markdown format.

## Current documents

| Document | Use it for |
|---|---|
| `documentation.md` | Text, typography, and Markdown rules for technical documents |
| `component-basics.md` | NoFlo 2.x component patterns |
| `js-modernization.md` | Updates to legacy JavaScript and CoffeeScript codebases |
| `package-installation.md` | Install instructions for first-party packages |
| `signalk-visuals.md` | Signal K plugin UI rules |
| `utility-spec.md` | The complete specification for utility PWAs |

## Guidelines

- Give each file a descriptive name that is easy to reference.
- Keep each document about one subject.
- Write each paragraph as one line. Let editors soft-wrap the text.
- Link related documents with a relative Markdown link.
