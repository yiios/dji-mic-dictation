#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
app="${1:-.build}/MicRelay.app"
mkdir -p "$app/Contents/MacOS"
install -m 644 Info.plist "$app/Contents/Info.plist"
install -m 755 "$(swift build -c release --show-bin-path)/MicRelay" "$app/Contents/MacOS/MicRelay"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
