#!/bin/bash
# Builds, signs, notarizes and packages build/Bean.dmg for a GitHub release.
#
# One-time setup: store notarization credentials in the keychain
# (uses an app-specific password from account.apple.com):
#   xcrun notarytool store-credentials bean-notary --apple-id <apple-id> --team-id <team-id>
set -euo pipefail
cd "$(dirname "$0")"

PROFILE="${NOTARY_PROFILE:-bean-notary}"
IDENTITY="${IDENTITY:-$(security find-identity -v -p codesigning \
    | grep -o '"Developer ID Application: [^"]*"' | head -1 | tr -d '"' || true)}"
if [ -z "$IDENTITY" ]; then
    echo "No Developer ID Application certificate found in the keychain." >&2
    exit 1
fi

IDENTITY="$IDENTITY" ./build.sh

DMG="build/Bean.dmg"
STAGE="build/dmg"
mkdir -p "$STAGE"
ditto build/Bean.app "$STAGE/Bean.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
diskutil image create from --format UDZO --volumeName Bean "$STAGE" "$DMG" >/dev/null
rm -rf "$STAGE"
codesign --sign "$IDENTITY" --timestamp "$DMG"

xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$DMG"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' build/Bean.app/Contents/Info.plist)"
echo "Ready: $DMG ($VERSION)"
echo "Publish: gh release create v$VERSION $DMG --title \"Bean $VERSION\""
