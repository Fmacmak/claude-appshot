#!/bin/sh
# Builds the menu bar helper into ~/.claude/appshots and stops a running copy.
#
# The app is signed ad hoc, so macOS ties its permissions to this exact build.
# After a rebuild the old grants are dead entries; they are cleared here, for
# this app alone, and macOS asks again.
set -eu

[ "$(uname)" = Darwin ] || { echo "App Shot needs macOS." >&2; exit 1; }
xcrun --find swiftc >/dev/null 2>&1 || {
  echo "The Swift compiler is missing. Run: xcode-select --install" >&2
  exit 1
}

here=$(cd "$(dirname "$0")" && pwd)
id=local.claude-code.appshot
home="$HOME/.claude/appshots"
app="$home/App Shot.app"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Compiled first: a failed build leaves the installed copy alone.
xcrun swiftc -O -o "$work/appshot" "$here/main.swift"
# 512 is the largest size sips writes to an icns at this resolution.
sips -z 512 512 -s format icns "$here/../.claude-plugin/icon.png" --out "$work/AppShot.icns" >/dev/null

pkill -f "$app/Contents/MacOS/appshot" 2>/dev/null || true
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
chmod 700 "$home"
cat > "$app/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$id</string>
<key>CFBundleName</key><string>App Shot</string>
<key>CFBundleExecutable</key><string>appshot</string>
<key>CFBundleIconFile</key><string>AppShot</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
P
mv -f "$work/appshot" "$app/Contents/MacOS/appshot"
mv -f "$work/AppShot.icns" "$app/Contents/Resources/AppShot.icns"
codesign --force --sign - "$app"
tccutil reset ScreenCapture "$id" >/dev/null 2>&1 || true
tccutil reset Accessibility "$id" >/dev/null 2>&1 || true
echo "Built $app"
