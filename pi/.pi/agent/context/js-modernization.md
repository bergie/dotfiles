# JavaScript codebase modernization protocol

Use this protocol to update a legacy JavaScript or CoffeeScript repository to modern, zero-build, cross-runtime standards. Give priority to standard Web APIs, minimal dependencies, and strict typing with JSDoc. Execute the checklist in order.

## 1. Core language and module system

- **Transpile CoffeeScript:** If `.coffee` files exist, convert them to idiomatic, readable JavaScript. Delete the original `.coffee` files and remove `coffeescript` from devDependencies.
- **Convert to ESM:** Convert all CommonJS (`require()` / `module.exports`) to ECMAScript Modules (`import` / `export`).
- **Node.js prefixes:** Scope all Node.js standard library imports with the `node:` prefix (for example `import fs from 'node:fs';`).
- **Eliminate build steps:** Remove Webpack, Babel, Gulp, or Grunt configurations. The resulting codebase runs directly in modern runtimes without a build step.
- **Lint:** Switch to `@biomejs/biome`. Add the `.editorconfig` from below and run:

  ```
  "lint": "npx @biomejs/biome check --use-editorconfig=true src/",
  "format": "npx @biomejs/biome check --use-editorconfig=true --write src/ tests/",
  ```

Editorconfig:

```
root = true

[*]
end_of_line = lf
insert_final_newline = true
charset = utf-8
indent_style = space
indent_size = 2
trim_trailing_whitespace = true
```

## 2. Tests and assertions

- **Migrate test frameworks:** Replace Mocha, Jest, Chai, or Tape with the native `node:test` runner.
- **Migrate assertions:** Replace external assertion libraries with the native `node:assert` module.
- **Update test scripts:** Set the `"test"` script in `package.json` to run `node --test`.

## 3. Dependency elimination and web standards

- **Remove HTTP clients:** Replace `request`, `axios`, or `node-fetch` with the native `fetch` API.
- **Remove utility libraries:** Replace `lodash`, `underscore`, `bluebird`, or `moment` with native `Array`, `Object`, `Promise`, and `Intl` methods.
- **Adopt cross-runtime standards:** Replace Node-specific concepts with Web Standards for compatibility across Node.js, Deno, and native browsers:
  - Replace `Buffer` with `Uint8Array`.
  - Prefer Web Crypto (`crypto.subtle`) over `node:crypto` when the code needs platform-independent crypto.

## 4. Promises

- **Switch to Promises:** Use Promises and async/await. Remove old callback-style async methods.
- **Web Streams:** Use Web Streams where the code streams data.

## 5. Types and validation

- **Add JSDoc types:** Add JSDoc annotations to all functions, classes, and exported modules.
- **Verify types:** Do not convert the codebase to `.ts` files. Instead, add a `tsconfig.json` configured for JS checking (`"allowJs": true`, `"checkJs": true`, `"noEmit": true`).
- **Add a lint step:** Add a `tsc` validation step to the test script to enforce type correctness.

## 6. Package and metadata updates

- **package.json structure:**
  - Add `"type": "module"`.
  - Add an `"exports"` map that defines the entry points.
  - Set `"engines"` to require `"node": ">=20.0.0"`.
- **License update:** Check the git history and the contributors list. If the project has no external contributors, set the `LICENSE` file and the `package.json` license field to `EUPL-1.2`.
- **Changelog:** If a "Changes" or "History" section exists in `README.md`, extract it into a `CHANGELOG.md` in the [Keep a Changelog](https://keepachangelog.com/) format.
- **README:** Update all code examples and other claims. Remove all badges.

## 7. CI/CD and automation

- **Remove legacy automation:** Delete deprecated CI files (for example `.travis.yml` and CircleCI configurations).
- **Remove Dependabot:** Delete `.github/dependabot.yml` if it exists.
- **Modernize workflows:** Update all `.github/workflows/*.yml` scripts to test against modern Node.js versions (for example `20.x` and `22.x`). Remove references to unsupported versions (14, 16, 18).
- **Publish with OIDC:** Create or update `.github/workflows/publish.yml` to use OpenID Connect (OIDC) for publishing without npm tokens (use `permissions: id-token: write` for npm provenance). Remove legacy secrets-based npm token authentication.
