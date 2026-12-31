#!/bin/sh
set -eu

root="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$root"

nix flake check --print-build-logs
nix build .#blood .#flakecraft --print-build-logs
nix run .#blood -- --version | grep -F "0.0.29"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cp -R samples/hello "$work/hello"
chmod -R u+w "$work/hello"

(
  cd "$work/hello"
  nix develop "$root" --command blood test
  nix develop "$root" --command blood build --target wasm32-unknown-unknown -o hello.wasm
  test -s hello.wasm
)

nix run .#flakecraft -- --dir samples/hello | grep -F "preview"
if nix run .#flakecraft -- --wat >/dev/null 2>&1; then
  echo "generator accepted an unknown flag" >&2
  exit 1
fi
