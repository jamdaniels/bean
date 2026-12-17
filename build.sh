#!/bin/bash
# Builds a universal Bean.app (Apple silicon + Intel) for macOS 13 and later.
# Signs ad hoc by default; set IDENTITY to sign with a Developer ID (see release.sh).
set -euo pipefail
cd "$(dirname "$0")"

VERSION="0.1.0"
MIN_MACOS="13.0"
IDENTITY="${IDENTITY:--}"

APP="build/Bean.app"
rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

for arch in arm64 x86_64; do
    swiftc -O -swift-version 6 -target "$arch-apple-macos$MIN_MACOS" main.swift -o "build/Bean-$arch"
done
lipo -create build/Bean-arm64 build/Bean-x86_64 -output "$APP/Contents/MacOS/Bean"
rm build/Bean-arm64 build/Bean-x86_64

# App icon (Icon Composer document; adapts to light, dark, clear and tinted).
xcrun actool Bean.icon --compile "$APP/Contents/Resources" --app-icon Bean \
    --platform macosx --minimum-deployment-target "$MIN_MACOS" \
    --output-partial-info-plist build/icon.plist >/dev/null
rm -f build/icon.plist

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>         <string>com.jamdaniels.bean</string>
    <key>CFBundleName</key>               <string>Bean</string>
    <key>CFBundleExecutable</key>         <string>Bean</string>
    <key>CFBundleIconFile</key>           <string>Bean</string>
    <key>CFBundleIconName</key>           <string>Bean</string>
    <key>CFBundlePackageType</key>        <string>APPL</string>
    <key>CFBundleShortVersionString</key> <string>$VERSION</string>
    <key>CFBundleVersion</key>            <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>     <string>$MIN_MACOS</string>
    <key>LSUIElement</key>                <true/>
</dict>
</plist>
PLIST

if [ "$IDENTITY" = "-" ]; then
    codesign --force --sign - "$APP"
else
    codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP"
fi
echo "Built $APP ($VERSION)"
