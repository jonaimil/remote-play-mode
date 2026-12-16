#!/bin/zsh
# Builds "Remote Play Mode.app" and puts it in /Applications.
set -euo pipefail
cd "${0:A:h}"
swift build -c release
APP="build/Remote Play Mode.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/RemotePlayMode "$APP/Contents/MacOS/"
# App icon: every size macOS wants, from the 1024 master exported from Paper.
mkdir -p "$APP/Contents/Resources"
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Remote Play Mode</string>
  <key>CFBundleIdentifier</key><string>local.remoteplaymode</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleExecutable</key><string>RemotePlayMode</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
rm -rf "/Applications/Remote Play Mode.app"
cp -R "$APP" /Applications/
touch "/Applications/Remote Play Mode.app"   # nudge Finder to pick up the new icon
echo "Installed: /Applications/Remote Play Mode.app"
