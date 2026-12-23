# Package installation: rngit releases first

Use these rules when you write or edit README files, setup instructions, CI publish steps, or install snippets for first-party packages.

## Principle

First-party packages are `@reticulum/*` (reticulum-js), `dacar`, `noflo`, `rfed`, and the meri-imperiumi `signalk-*` plugins. Their canonical distribution is signed rngit releases over the Reticulum mesh. The centralized registries (npm, JSR, PyPI) are mirrors of those releases.

Install instructions for first-party packages always show, in this order:

1. **rngit releases** (canonical, signed)
2. **Centralized registries** (npm, JSR, or pip) as a convenience for users without mesh access

Do not remove or demote the mesh section when you edit install documents. Keep the versions consistent between the two sections.

## The mesh install path

This path requires [Reticulum](https://reticulum.network). The `rngit` CLI ships inside RNS. The path uses two commands and needs no package manager integration:

```sh
# Fetch and verify a signed release into the current directory.
# <signer> is the release signer's Reticulum identity hash. Pin it in the README.
rngit release fetch rns://<origin>/<group>/<repo> "v<version>:*" <signer>

# Then install the verified artifact with the native tool:
pip install ./*.whl        # Python packages
npm install ./*.tgz        # npm packages
```

Example: `rfed-python` on the rngit node. The signer hash is a placeholder:

```sh
rngit release fetch rns://3ea5aad068a337670f5bb8073226adb4/public/rfed-python "v0.1.0:*" <signer>
pip install ./rfed-0.1.0.tar.gz
```

Related commands:

- `rngit release list rns://...` and `rngit release latest rns://...` show the available releases
- `rngit release verify <manifest.rsm> ... --offline` re-validates downloaded artifacts without network
- The fetched artifacts form a set that installs offline (`pip install --no-index --find-links .`, or npm local tarballs)

Bootstrap: this path needs only `rngit` itself. The wrapper tools (`rns-pip`, `npm-rns`, proposed in dotfiles work documents #2 and #3) are convenience layers, never prerequisites.

## Rules for implementers

- **Order is mandatory**: rngit first, registries second. If an install section lacks the mesh path, add it.
- **Pin the signer**: every README documents the identity hash of the release signer next to the fetch command. Users verify instead of trust.
- **New first-party package**: it must produce signed rngit releases at tag time. Its README must document the mesh install. Tooling status lives in the dotfiles work documents (#2 rns-pip, #3 npm mirror, #4 universal canonical releases). Run `work.js list` on the dotfiles board before you assume a capability exists.
- **Do not invent syntax**: the only canonical commands are `rngit release fetch`, `verify`, `list`, `latest`, `view`. Run `rngit release --help` before you write a command form you have not used before. The target format is `"<tag>:<artifact-glob>"` (fnmatch). The value `all` fetches everything.
- **Keep the registry fallback**: the npm, JSR, and pip sections are correct and wanted. They serve users without mesh access and the Signal K appstore-style consumers. Frame the registries as mirrors. Do not call them deprecated, and do not recommend them over the mesh.
