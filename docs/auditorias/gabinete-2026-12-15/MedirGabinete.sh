#!/bin/bash
set -eu
lib="$HOME/code/biblioteca-lectora/Packages/LectoraCore/.build/debug"
tmp=$(mktemp -d)
trap 'unlink "$tmp/prueba" 2>/dev/null || true; rmdir "$tmp"' EXIT
swiftc -I "$lib" -L "$lib" -lLectoraCore "$(dirname "$0")/MedirGabinete.swift" -o "$tmp/prueba"
"$tmp/prueba"
