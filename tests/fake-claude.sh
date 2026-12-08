#!/bin/bash
# Make a fake Claude.app for tests: just enough for claude-profiles to work with.
# It uses a test bundle ID and no URL schemes, so macOS never mistakes it for Claude.
# Usage: tests/fake-claude.sh <path/to/Claude.app> [bundle-id]
set -euo pipefail
app="$1"
id="${2:-test.claude-profiles.fake-claude}"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$id</string>
  <key>CFBundleName</key><string>Claude</string>
  <key>CFBundleExecutable</key><string>Claude</string>
</dict>
</plist>
PLIST
printf 'icns' > "$app/Contents/Resources/electron.icns"
printf '#!/bin/sh\nexit 0\n' > "$app/Contents/MacOS/Claude"
chmod +x "$app/Contents/MacOS/Claude"
