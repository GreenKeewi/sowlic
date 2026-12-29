#!/bin/sh
# Removes Sowlic, its settings and its sudo rule, and turns normal lid sleep back on.
set -e
osascript -e 'if application id "dev.harshs.sowlic" is running then tell application id "dev.harshs.sowlic" to quit' 2>/dev/null || true
if [ -e /etc/sudoers.d/sowlic ]; then
  sudo /usr/bin/pmset -a disablesleep 0
  sudo rm /etc/sudoers.d/sowlic
fi
rm -rf /Applications/Sowlic.app
defaults delete dev.harshs.sowlic 2>/dev/null || true
echo "Sowlic is gone. If it's still listed in System Settings > General > Login Items, remove it there."
