#!/bin/sh
# Build a universal DockClean.app (macOS 13+). `./build.sh install` also copies it to /Applications and opens it.
# SIGN_ID selects the signing certificate; the default "-" is a local ad-hoc signature.
set -e
cd "$(dirname "$0")"
VERSION=1.0
APP=build/DockClean.app
SIGN_ID="${SIGN_ID:--}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos13.0" main.swift -o "build/DockClean-$arch"
done
lipo -create build/DockClean-arm64 build/DockClean-x86_64 -output "$APP/Contents/MacOS/DockClean"
rm build/DockClean-arm64 build/DockClean-x86_64
cp AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.kentdaniel.dockclean</string>
  <key>CFBundleName</key><string>DockClean</string>
  <key>CFBundleExecutable</key><string>DockClean</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
# Hardened runtime is required for notarization; a secure timestamp needs a real certificate.
if [ "$SIGN_ID" = "-" ]; then TS=--timestamp=none; else TS=--timestamp; fi
codesign --force --options runtime $TS --sign "$SIGN_ID" "$APP"
echo "Built $APP"
if [ "$1" = "install" ]; then
  pkill -x DockClean || true
  rm -rf /Applications/DockClean.app
  cp -R "$APP" /Applications/
  open /Applications/DockClean.app
  echo "Installed to /Applications and opened"
fi
