#!/bin/sh
# Redraws the app icon, README images and installer background from art/.
set -e
cd "$(dirname "$0")/.."
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir "$T/AppIcon.iconset"
swiftc -parse-as-library art/render.swift Sources/Sowlic/CatGlyph.swift -o "$T/render"
"$T/render" "$T"
iconutil -c icns "$T/AppIcon.iconset" -o assets/AppIcon.icns
tiffutil -cathidpicheck "$T/installer.png" "$T/installer@2x.png" -out assets/installer.tiff
