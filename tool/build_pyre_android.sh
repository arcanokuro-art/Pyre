#!/usr/bin/env bash
set -euo pipefail
raiz="$(cd "$(dirname "$0")/.." && pwd)"
# cargo-ndk consulta los metadatos desde el directorio de trabajo.
cd "$raiz/rust"
cargo ndk -t arm64-v8a -o "$raiz/android/app/src/main/jniLibs" \
  build --manifest-path "$raiz/rust/Cargo.toml" --release -p pyre_bridge
