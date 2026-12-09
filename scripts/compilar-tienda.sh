#!/usr/bin/env bash
# Compila la edición de la TIENDA (sin Z-Library) y comprueba que el programa no lleve ni su nombre.
# Uso: scripts/compilar-tienda.sh          (Mac, Release Tienda)
#      scripts/compilar-tienda.sh ios      (iPhone, Release Tienda, sin firmar)
# Necesita: Xcode y xcodegen. Deja la compilación en /tmp/dd-gabinete-tienda. Sale con error si encuentra rastros.
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate --quiet

case "${1:-mac}" in
  ios) scheme="Lectora_iOS"; destination="generic/platform=iOS"; products="Release Tienda-iphoneos" ;;
  *)   scheme="Lectora_macOS"; destination="platform=macOS"; products="Release Tienda" ;;
esac

xcodebuild build -project Lectora.xcodeproj -scheme "$scheme" -configuration "Release Tienda" -destination "$destination" \
  -derivedDataPath /tmp/dd-gabinete-tienda CODE_SIGNING_ALLOWED=NO -quiet

app=$(find "/tmp/dd-gabinete-tienda/Build/Products/$products" -maxdepth 1 -name '*.app' | head -1)
[ -n "$app" ] || { echo "No encontré la app compilada" >&2; exit 1; }

# Lo que la edición de la tienda no debe llevar: ni el nombre, ni sus direcciones, ni sus campos de sesión.
rastros=$(grep -rliaE 'z-lib|z-library|zlibrary|remix[-_]user' "$app" || true)
if [ -n "$rastros" ]; then
  echo "La edición de la tienda todavía lleva rastros de la fuente personal en:" >&2
  echo "$rastros" >&2
  exit 1
fi
echo "Edición de la tienda: sin rastros de la fuente personal ($app)"
