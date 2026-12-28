#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="$ROOT_DIR/mobile/ios/Frameworks"

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "iOS XCFramework build requires macOS with Xcode." >&2
  exit 1
fi

rustup target add aarch64-apple-ios aarch64-apple-ios-sim

(cd "$ROOT_DIR" && cargo build --release -p rustify-ffi --target aarch64-apple-ios)
(cd "$ROOT_DIR" && cargo build --release -p rustify-ffi --target aarch64-apple-ios-sim)

rm -rf "$OUT_DIR/RustifyFFI.xcframework"
mkdir -p "$OUT_DIR"

xcodebuild -create-xcframework \
  -library "$ROOT_DIR/target/aarch64-apple-ios/release/librustify_ffi.a" \
  -library "$ROOT_DIR/target/aarch64-apple-ios-sim/release/librustify_ffi.a" \
  -output "$OUT_DIR/RustifyFFI.xcframework"

echo "Built iOS RustifyFFI.xcframework into $OUT_DIR"
