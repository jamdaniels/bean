#!/bin/bash
# Builds Bean.app with only swiftc. Targets the macOS version of this Mac.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Bean.app"
OS="$(sw_vers -productVersion | cut -d. -f1)"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

swiftc -O -swift-version 6 -target "$(uname -m)-apple-macos$OS" main.swift -o "$APP/Contents/MacOS/Bean"

# App icon (Icon Composer document; adapts to light, dark, clear and tinted).
xcrun actool Bean.icon --compile "$APP/Contents/Resources" --app-icon Bean \
    --platform macosx --minimum-deployment-target "$OS.0" \
    --output-partial-info-plist build/icon.plist >/dev/null
rm -f build/icon.plist

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>         <string>local.bean</string>
    <key>CFBundleName</key>               <string>Bean</string>
    <key>CFBundleExecutable</key>         <string>Bean</string>
    <key>CFBundleIconFile</key>           <string>Bean</string>
    <key>CFBundleIconName</key>           <string>Bean</string>
    <key>CFBundlePackageType</key>        <string>APPL</string>
    <key>CFBundleShortVersionString</key> <string>1.0</string>
    <key>CFBundleVersion</key>            <string>1</string>
    <key>LSMinimumSystemVersion</key>     <string>$OS.0</string>
    <key>LSUIElement</key>                <true/>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"
echo "Built $APP"
