#!/bin/sh
# Builds dist/Sowlic-<version>.dmg, the drag-to-install disk image.
set -e
cd "$(dirname "$0")/.."
export VERSION=${VERSION:-$(cat VERSION)}
UNIVERSAL=1 scripts/build.sh
TOOLS=.build/dmgbuild
[ -x "$TOOLS/bin/dmgbuild" ] || { python3 -m venv "$TOOLS" && "$TOOLS/bin/pip" -q install dmgbuild==1.6.5; }
DMG="dist/Sowlic-$VERSION.dmg"
mkdir -p dist
rm -f "$DMG"
"$TOOLS/bin/dmgbuild" -s scripts/dmg-settings.py -D app=.build/Sowlic.app Sowlic "$DMG"
[ -z "$SIGN_IDENTITY" ] || codesign --timestamp --sign "$SIGN_IDENTITY" "$DMG"
echo "Built $DMG"
