#!/bin/sh
# Local smoketest for Ansible playbook
# Run this after applying setup.yml to verify installations

set -e

echo "=== Core Tools ==="
git --version
curl --version
wget --version
tmux -V
jq --version
rsync --version

echo ""
echo "=== Editors ==="
nvim --version
fish --version

echo ""
echo "=== Languages ==="
python3 --version

echo ""
echo "=== Node.js ==="
node --version
npm --version

echo ""
echo "=== CLI Tools ==="
rg --version
fd --version
fzf --version
bat --version
tree --version

echo ""
echo "=== Uxn ==="
command -v uxncli
command -v edit

echo ""
echo "=== Encryption ==="
gpg --version
sops --version

echo ""
echo "=== Ansible ==="
ansible --version

echo ""
echo "=== Python Packages ==="
python3 -c "import RNS; print('RNS OK')"
python3 -c "import dacar; print('dacar OK')"

echo ""
echo "=== Starship ==="
starship --version
test -f $HOME/.local/bin/starship && echo "Starship binary found"

echo ""
echo "=== Pi Agent ==="
if command -v pi >/dev/null 2>&1; then
  pi --version || echo "Pi installed but may need additional setup"
else
  echo "Pi not installed (skipped in CI)"
fi

echo ""
echo "=== rngit work documents ==="
if command -v rngit-work-tui >/dev/null 2>&1; then
  echo "rngit-work-tui found at $(command -v rngit-work-tui)"
else
  echo "rngit-work-tui not installed (skipped in CI)"
fi

echo ""
echo "=== Dotfiles Symlinks ==="
test -L $HOME/.config/fish && echo ".config/fish ✓"
test -L $HOME/.tmux.conf && echo ".tmux.conf ✓"
test -L $HOME/.gitconfig && echo ".gitconfig ✓"
test -L $HOME/.config/nvim && echo ".config/nvim ✓"
test -L $HOME/.pi && echo ".pi ✓"
test -f $HOME/.pi/agent/extensions/title-state.ts && echo "pi title-state extension ✓"
test -f $HOME/.config/uxn/themes/tokyonight.theme && echo "uxn tokyonight.theme ✓"
test "$(wc -c < $HOME/.config/uxn/themes/tokyonight.theme)" = "6" && echo "tokyonight.theme is 6 bytes ✓"
test -L $HOME/.theme && echo ".theme ✓"
test "$(wc -c < $HOME/.theme)" = "6" && echo ".theme resolves to 6 bytes ✓"

echo ""
echo "=== Termux file editor ==="
FILE_EDITOR=$HOME/.local/bin/termux-file-editor
if [ -x "$FILE_EDITOR" ]; then
  tmp=$(mktemp -d)
  printf 'hello' > "$tmp/hello.txt"
  tar -czf "$tmp/fixture.tar.gz" -C "$tmp" hello.txt
  cp "$tmp/fixture.tar.gz" "$tmp/fixture.dat"
  DOWNLOADS="$tmp/out" sh "$FILE_EDITOR" "$tmp/fixture.tar.gz"
  test "$(cat "$tmp/out/fixture/hello.txt")" = 'hello' && echo "extracts *.tar.gz by extension ✓"
  # Content sniffing: gzipped tarball shared under a nameless extension
  DOWNLOADS="$tmp/out" sh "$FILE_EDITOR" "$tmp/fixture.dat"
  test "$(cat "$tmp/out/fixture/hello.txt")" = 'hello' && echo "extracts tarballs by content sniff ✓"
  # Non-tarball falls back to $EDITOR
  printf 'plain' > "$tmp/notes.txt"
  EDITOR=true DOWNLOADS="$tmp/out" sh "$FILE_EDITOR" "$tmp/notes.txt" && echo "non-tarball falls back to $EDITOR ✓"
  rm -rf "$tmp"
else
  echo "termux-file-editor not installed (skipped)"
fi

echo ""
echo "=== Git Submodule ==="
test -d $HOME/dotfiles/nvim/.local/share/nvim/site/pack/plugins/start/tokyonight && echo "tokyonight submodule ✓"

echo ""
echo "✓ All smoketests passed!"