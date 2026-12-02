#!/bin/zsh
# Compila Gabinete en Release y lo instala en un iPhone conectado, con número de compilación: los commits de la rama
# (`git rev-list --count HEAD`). Ese número sale en Ajustes, en el colofón («Versión 0.1.0 · 310»), para saber cuál tienes.
# Uso: scripts/instalar-iphone.sh <udid-del-iphone>   (xcrun devicectl list devices)
set -euo pipefail
DEVICE=${1:?"falta el udid del iPhone (xcrun devicectl list devices)"}
REPO=$(cd "$(dirname "$0")/.." && pwd)
BUILD=$(git -C "$REPO" rev-list --count HEAD)
DD=/tmp/dd-gabinete
log=$(mktemp -t gabinete-build)
echo "Compilando Gabinete número $BUILD para $DEVICE…"
cd "$REPO"
xcodegen generate -q
if ! xcodebuild -project Lectora.xcodeproj -scheme Lectora_iOS -configuration Release -destination 'generic/platform=iOS' \
     -derivedDataPath "$DD" -allowProvisioningUpdates CURRENT_PROJECT_VERSION="$BUILD" build >"$log" 2>&1; then
  grep -E "error:|BUILD FAILED" "$log" | sort -u | head -n 40
  exit 1
fi
rm -f "$log"
xcrun devicectl device install app --device "$DEVICE" "$DD/Build/Products/Release-iphoneos/Gabinete.app"
echo "Instalada Gabinete, compilación $BUILD."
