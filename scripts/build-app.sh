#!/bin/zsh
# Builds build/EdgeSlide.app.
set -euo pipefail
cd "${0:A:h}/.."
swift build -c release
app=build/EdgeSlide.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp .build/release/EdgeSlide "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.edgeslide</string>
<key>CFBundleName</key><string>EdgeSlide</string>
<key>CFBundleExecutable</key><string>EdgeSlide</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
echo "Built $PWD/$app"
