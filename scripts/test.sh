#!/bin/sh
# Runs the tests with only Apple's command line tools; full Xcode isn't needed.
set -e
cd "$(dirname "$0")/.."
T=$(xcode-select -p)/Library/Developer
if [ -d "$T/Frameworks/Testing.framework" ]; then
  set -- -Xswiftc -F -Xswiftc "$T/Frameworks" -Xlinker -F -Xlinker "$T/Frameworks" \
    -Xlinker -rpath -Xlinker "$T/Frameworks" -Xlinker -rpath -Xlinker "$T/usr/lib" "$@"
fi
exec swift test --scratch-path .build/tests "$@"
