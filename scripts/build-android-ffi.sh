#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="$ROOT_DIR/mobile/android/app/src/main/jniLibs"
ABIS="${RUSTIFY_ANDROID_ABIS:-arm64-v8a}"

mkdir -p "$OUT_DIR"

if command -v cargo-ndk >/dev/null 2>&1; then
  ARGS=()
  for abi in $ABIS; do
    ARGS+=(-t "$abi")
  done
  (cd "$ROOT_DIR" && cargo ndk -P 26 "${ARGS[@]}" -o "$OUT_DIR" build --release -p rustify-ffi)
else
  echo "cargo-ndk not found; install with: cargo install cargo-ndk" >&2
  exit 1
fi

echo "Built Android librustify_ffi.so into $OUT_DIR"
