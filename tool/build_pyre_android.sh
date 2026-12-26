#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# El NDK y cargo-ndk deben estar instalados para compilar la biblioteca nativa.
cargo ndk -t arm64-v8a -o android/app/src/main/jniLibs \
  build --manifest-path rust/Cargo.toml --release -p pyre_bridge
