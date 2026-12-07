#!/usr/bin/env bash
# Pruebas de la app (GabineteAppTests): corren en la Mac, alojadas en la app de la Mac, sin simulador.
# Uso: scripts/app-tests.sh   (genera el proyecto con xcodegen y usa /tmp/dd-gabinete-mac)
set -euo pipefail
cd "$(dirname "$0")/.."
xcodegen generate --quiet
xcodebuild test -project Lectora.xcodeproj -scheme GabineteAppTests -destination 'platform=macOS' \
  -derivedDataPath /tmp/dd-gabinete-mac CODE_SIGNING_ALLOWED=NO \
  SWIFT_TREAT_WARNINGS_AS_ERRORS=YES -quiet
