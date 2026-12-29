#!/bin/sh
# Builds .build/Sowlic.app for this Mac, or for Apple silicon and Intel with UNIVERSAL=1.
# Signs for local use only unless SIGN_IDENTITY names a Developer ID.
set -e
cd "$(dirname "$0")/.."
VERSION=${VERSION:-$(cat VERSION)}
# Kept in a hidden folder so Spotlight and Launchpad only ever show the installed app.
APP=.build/Sowlic.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

compile() { # arch
  swift build -c release --product Sowlic --triple "$1-apple-macosx14.0" --scratch-path ".build/$1" \
    -Xswiftc -Osize -Xlinker -dead_strip >&2
  echo ".build/$1/$1-apple-macosx/release/Sowlic"
}
if [ -n "$UNIVERSAL" ]; then
  lipo -create "$(compile arm64)" "$(compile x86_64)" -output "$APP/Contents/MacOS/Sowlic"
else
  cp "$(compile "$(uname -m)")" "$APP/Contents/MacOS/Sowlic"
fi
strip -rSTx "$APP/Contents/MacOS/Sowlic" 2>/dev/null

cp assets/AppIcon.icns "$APP/Contents/Resources/"
sed "s/@VERSION@/$VERSION/" scripts/Info.plist > "$APP/Contents/Info.plist"
if [ -n "$SIGN_IDENTITY" ]; then
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
  codesign --force --sign - "$APP"
fi
echo "Built $APP $VERSION"
