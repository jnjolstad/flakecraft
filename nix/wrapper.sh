#!/bin/sh
set -eu

prog=$(basename "$0")
export BLOOD_WASM_LD="${BLOOD_WASM_LD:-@wasmLd@}"
export BLOOD_STD_STORE="${BLOOD_STD_STORE:-@stdStore@}"
export BLOOD_TOOLCHAIN="${BLOOD_TOOLCHAIN:-local}"
export PATH="@binPath@${PATH:+:$PATH}"

cc="@clang@"
prev=""
for arg in "$@"; do
  target=""
  if [ "$prev" = "--target" ]; then
    target="$arg"
  fi
  case "$arg" in
    --target=*)
      target="${arg#--target=}"
      ;;
  esac
  case "$target" in
    wasm*|wasi*)
      cc="@wasmClang@"
      export NIX_HARDENING_ENABLE=""
      ;;
  esac
  prev="$arg"
done
export BLOOD_CC="${BLOOD_CC:-$cc}"

exec "@libexec@/$prog" "$@"
