#!/bin/sh
# Make build/DockClean-<version>.dmg for direct download. Publishes nothing.
# Needs, for a public release:
#   1. a "Developer ID Application" certificate for team $TEAM_ID in your keychain
#   2. notarization login saved once:
#      xcrun notarytool store-credentials dockclean --team-id BM6A49NQLV
set -e
cd "$(dirname "$0")"
TEAM_ID="${TEAM_ID:-BM6A49NQLV}"   # personal team, never an employer's
PROFILE="${NOTARY_PROFILE:-dockclean}"
SIGN_ID=$(security find-identity -v -p codesigning | sed -n "s/.*\"\(Developer ID Application: .*($TEAM_ID)\)\".*/\1/p" | head -1)

SIGN_ID="${SIGN_ID:--}" ./build.sh
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' build/DockClean.app/Contents/Info.plist)
DMG="build/DockClean-$VERSION.dmg"
STAGE=$(mktemp -d)
cp -R build/DockClean.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname DockClean -srcfolder "$STAGE" -format UDZO "$DMG"
rm -rf "$STAGE"

if [ -z "$SIGN_ID" ]; then
  echo "TEST BUILD ONLY: $DMG"
  echo "No Developer ID Application certificate for team $TEAM_ID, so it is not signed for release or notarized."
  echo "Other Macs will block it. Do not share it."
  exit 0
fi
codesign --force --timestamp --sign "$SIGN_ID" "$DMG"
xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$DMG"
# Fails unless Apple accepted it.
spctl --assess --type open --context context:primary-signature -v "$DMG"
echo "Ready to share: $DMG"
