#!/usr/bin/env bash
# Builds the release bundle and packs it as dist/TwinCalc-linux-x64.tar.gz.
# Usage: linux/build_bundle.sh   (flutter must be on PATH)
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build linux --release
out=dist/TwinCalc-linux-x64
rm -rf "$out" && mkdir -p dist
cp -r build/linux/x64/release/bundle "$out"
cp assets/icon/twincalc.png "$out/twincalc.png"
cp LICENSE "$out/LICENSE"
cat > "$out/install.sh" <<'S'
#!/bin/sh
# Adds TwinCalc to the application menu of the current user.
set -e
here=$(cd "$(dirname "$0")" && pwd)
apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$apps"
cat > "$apps/dev.twincalc.twincalc.desktop" <<D
[Desktop Entry]
Type=Application
Name=TwinCalc
Comment=Offline scientific calculator
Exec="$here/twincalc"
Icon=$here/twincalc.png
Categories=Utility;Calculator;
StartupWMClass=dev.twincalc.twincalc
D
echo "Installed. Start TwinCalc from the application menu."
S
chmod +x "$out/install.sh"
tar -C dist -czf "$out.tar.gz" TwinCalc-linux-x64
ls -l "$out.tar.gz"
