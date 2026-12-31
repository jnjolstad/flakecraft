#!/bin/sh
set -eu

root="$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)"
cd "$root"

blood --version | grep -F "0.0.29"
blood check
blood test
blood lint
blood build flakecraft.main -o "$root/flakecraft"

"$root/flakecraft" --dir "$root/samples/hello" | grep -F 'version = "0.0.29"'
if "$root/flakecraft" --wat >/dev/null 2>&1; then
  echo "generator accepted an unknown flag" >&2
  exit 1
fi

(
  cd "$root/samples/hello"
  blood test
  blood build hello.main -o /tmp/flakecraft-hello
  /tmp/flakecraft-hello | grep -F "hello from flakecraft"
  blood build --target wasm32-unknown-unknown -o /tmp/flakecraft-hello.wasm
  test -s /tmp/flakecraft-hello.wasm
)
