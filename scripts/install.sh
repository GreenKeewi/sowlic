#!/bin/sh
# Builds Sowlic, puts it in /Applications and opens it.
set -e
cd "$(dirname "$0")/.."
scripts/build.sh
osascript -e 'if application id "dev.harshs.sowlic" is running then tell application id "dev.harshs.sowlic" to quit' 2>/dev/null || true
i=0; while pgrep -xq Sowlic && [ $i -lt 20 ]; do sleep 0.25; i=$((i + 1)); done
rm -rf /Applications/Sowlic.app
cp -R .build/Sowlic.app /Applications/
open /Applications/Sowlic.app
echo "Sowlic is in your menu bar"
