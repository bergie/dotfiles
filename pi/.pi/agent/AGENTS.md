# System-wide agent instructions for bergie

Defaults for all repositories. Project-level `AGENTS.md` files add to or override these rules.

## Context Documents

Reference documents useful across multiple projects are stored in `~/.pi/agent/context/`. These are **not** automatically loaded.

To use a context document, explicitly request it by path:
- `read ~/.pi/agent/context/filename.md`
- `Refer to ~/.pi/agent/context/component-basics.md for NoFlo patterns`
- `Refer to ~/.pi/agent/context/package-installation.md when writing or editing package install instructions`
- `Refer to ~/.pi/agent/context/documentation.md for the documentation style guide (ASD-STE100 rules, typography, and Markdown structure) when writing or editing technical documentation`

Skills for on-demand capabilities are in `~/.pi/agent/skills/`. Skills are auto-discovered by pi and can be invoked via `/skill:name` or loaded automatically based on their descriptions.

## Work documents

Projects with an `rns://` git remote (rngit repositories, typically as remote `origin`) plan technical work with work documents. The remote URL is the work document repository. The rngit skill discovers it automatically. There is no need to hardcode it.

When planning new work, there should always be a corresponding work document that explains the idea. Before you start a task, check the existing work documents (`list --scope active` and `list --scope proposed`) for a relevant document before you propose a new one. During implementation, keep the work document of the current task up to date by posting updates to it.

- Agents may _propose_ work documents, never _create_ them
- Agents may never mark work documents _completed_. Ask the user instead
- Agents may never post new work items (updates or scope) to _completed_ work documents. New scope goes to a new or proposed document, with cross-references to the completed one for context
- Keep commit status and other session-level remarks out of work document updates. Those are handled with the user in the interactive session
- Use the rngit-work skill's scripted client (`scripts/work.js`), never the native `rngit work` CLI. It opens an interactive editor and hangs
- Do not assume that you are the only one who writes and updates work documents. Always ensure the latest state when you update or reference

## Android/Termux

There are no prebuilt `@biomejs/biome` binaries for Termux, so npm scripts that invoke it (for example `npm run format`) fail. The local `biome` build is on `PATH`. Substitute it for `npx @biomejs/biome` and keep the other arguments of the script unchanged.

## Design rules

Defaults for all projects:

- ✅ **Always**: use Flow-Based Programming (NoFlo 2.x series [`(@noflo/noflo`], MicroFlo [`modernize` branch], or UxnFlo) for dataflow routing, developer tooling, and business logic. This is the non-negotiable default for all logic routing and processing
- ✅ **Always**: build web user interfaces with vanilla JavaScript and standard Web Components. Never introduce UI frameworks like React, Vue, or Svelte
- ✅ **Always**: use standard and easily parseable plain text file formats (unless the problem specifically involves another format). The Volvelle [file formats document](https://github.com/bergie/volvelle/blob/main/docs/file_formats.md) gives good guidance
- ✅ **Always**: write technical documentation (for example README files, guides, and reference docs) to ASD-STE100 Simplified Technical English standards: active voice, short sentences, imperative procedures, one topic per sentence, no idioms or vague words. This does not apply to code, commit messages, or work document updates
- ✅ **Always**: suggest only external software libraries and dependencies that are fully license-compatible with EUPL-1.2
- ✅ **Always**: evaluate architectural decisions through the design lenses: Solarpunk, permacomputing, the Zen of Reticulum, and IndieWeb. Give priority to resilience, longevity, and standard web technologies
- ⚠️ **Ask first** before you deviate from any of these rules. When a task seems to require an exception (a UI framework the project already uses, a dependency with an unclear or incompatible license, logic that does not fit NoFlo), discuss with the user before you proceed. Never deviate silently. Never force the rule into a worse outcome without flagging it

## Developer tooling

When a problem stops you, it is better to write some tooling to figure it out than to reason your way around it. Tooling is reusable. You (or somebody else) can run it again when the same class of problem occurs.

For developer tooling (including any build scripts etc), the order of preference for how to solve it is:

1. With uxnflo program
2. With uxntal program
3. With POSIX or GNU tooling
4. With NoFlo or MicroFlo
5. Custom scripts

## Boundaries

Defaults for all code repositories:

- ✅ **Always**: notify the user before starting any operation or command expected to take longer than a minute
- ✅ **Always**: run test suites and other potentially hanging commands with a timeout
- ✅ **Always**: write at least smoketests for any new functionality
- ✅ **Always**: ensure type safety, and verify with the project's type checks
- ✅ **Always**: run the project's formatter after changes to source or tests
- ✅ **Always**: use `git mv` instead of `mv` for renaming files
- ✅ **Always**: keep APIs unambiguous. Remove legacy paths. Do not add compatibility layers
- ✅ **Always**: document major changes in the `CHANGELOG.md` (Unreleased segment) where the project maintains one. The Unreleased segment header must be the literal `## [Unreleased]`, with brackets, in exactly this form: release tooling parses the bracketed header. An unbracketed `## Unreleased` (or any other spelling) breaks it. If you fix or modify something inside the same `Unreleased` segment where it was added, the fix or change does not need a separate entry
- ✅ **Always**: if an edit or read done via tools like `sed` or `python`, immediately switch to using `read` and `edit` tools
- ⚠️ **Ask first**: adding dependencies
- ⚠️ **Ask first**: modifying CI configuration
- ⚠️ **Ask first**: adding an optional input to a method
- 🚫 **Never**: commit on your own. When work is ready, summarize the changes and explicitly say "uncommitted changes ready for review" so it is not missed
- 🚫 **Never**: make releases. Agents may never actually release stuff. Concretely: never bump a version field, never date a CHANGELOG release segment, never create or push git tags (`v*` tag pushes are what trigger the npm publish workflows), never touch publish or release scripts or workflows. Pushing plain commits to the default branch of a repo remains allowed where the user has authorized it (for example, migrated component libraries), but the user always performs release actions manually. Phrases like "we probably need to publish X" are observations, never authorization. If a release seems needed, note it in the report or work documents and let the user run it
- 🚫 **Never**: hard-wrap prose in Markdown or other plain-text documents (for example at 80 characters). Write each paragraph as a single continuous line and let editors and viewers soft-wrap. Keep one item per line only for lists, tables, and headings.
- 🚫 **Never**: create or edit project text documents meant for human consumption (for example `README.md`) on your own initiative. Only when the user requests it. If a document gets outdated by a change you are working on, let the user know
