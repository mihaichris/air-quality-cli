#!/bin/sh
# Builds build/Aer.app with an ad-hoc signature.
set -e
cd "$(dirname "$0")/.."
swift build -c release --product Aer
APP=build/Aer.app
mkdir -p "$APP/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Aer" "$APP/Contents/MacOS/Aer"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>dev.mihaifagadau.aer</string>
<key>CFBundleName</key><string>Aer</string>
<key>CFBundleExecutable</key><string>Aer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.1</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleDevelopmentRegion</key><string>ro</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSLocationUsageDescription</key><string>Ca să arate aerul și polenul din zona ta. Prognoza se cere pentru o poziție rotunjită la circa 11 km, iar numele orașului vine de la Apple.</string>
<key>NSLocationWhenInUseUsageDescription</key><string>Ca să arate aerul și polenul din zona ta. Prognoza se cere pentru o poziție rotunjită la circa 11 km, iar numele orașului vine de la Apple.</string>
</dict></plist>
P
codesign --force --sign - "$APP"
echo "Built $PWD/$APP"
