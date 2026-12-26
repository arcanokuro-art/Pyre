#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bundle="${1:-build/linux/x64/release/bundle}"
salida="${2:-build/paquetes}"
test -x "$bundle/pyre"
test -s "$bundle/lib/libpyre_bridge.so"
directorio="$(mktemp -d)"
trap 'rm -rf "$directorio"' EXIT
mkdir -p "$directorio/DEBIAN" "$directorio/opt/pyre-dev" \
  "$directorio/usr/share/applications" "$directorio/usr/share/icons/hicolor/256x256/apps" \
  "$directorio/usr/share/doc/pyre-dev" "$salida"
cp -a "$bundle/." "$directorio/opt/pyre-dev/"
cp assets/icon/icon.png "$directorio/usr/share/icons/hicolor/256x256/apps/pyre-dev.png"
cp LICENSE "$directorio/usr/share/doc/pyre-dev/copyright"
cat > "$directorio/DEBIAN/control" <<'CONTROL'
Package: pyre-dev
Version: 1.2.3+17~dev
Architecture: amd64
Maintainer: Pyre development
Depends: libgtk-3-0, libsecret-1-0, libnotify4, libayatana-appindicator3-1, libstdc++6
Description: Pyre, compilación de desarrollo
 Paquete de pruebas de la reconstrucción de Pyre.
CONTROL
cat > "$directorio/usr/share/applications/pyre-dev.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Pyre Dev
Exec=/opt/pyre-dev/pyre
Icon=pyre-dev
Categories=Utility;
Terminal=false
DESKTOP
dpkg-deb --build --root-owner-group "$directorio" "$salida/pyre-dev_1.2.3+17~dev_amd64.deb"
sha256sum "$salida/pyre-dev_1.2.3+17~dev_amd64.deb"
