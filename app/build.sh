#!/bin/bash
# Baut app/VegaPPT.app (Menüleisten-App, x86_64, macOS 13+) mit swiftc aus den Xcode-Werkzeugen.
set -euo pipefail
cd "$(dirname "$0")"
APP=VegaPPT.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
xcrun swiftc -O -target x86_64-apple-macos13.0 -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
    VegaPPTMenu.swift -o "$APP/Contents/MacOS/VegaPPT"
cp icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleExecutable</key>
	<string>VegaPPT</string>
	<key>CFBundleIconFile</key>
	<string>AppIcon</string>
	<key>CFBundleIdentifier</key>
	<string>dev.bague.VegaPPT.menu</string>
	<key>CFBundleName</key>
	<string>VegaPPT</string>
	<key>CFBundleDisplayName</key>
	<string>VegaPPT</string>
	<key>CFBundlePackageType</key>
	<string>APPL</string>
	<key>CFBundleShortVersionString</key>
	<string>2.0.1</string>
	<key>CFBundleVersion</key>
	<string>2.0.1</string>
	<key>LSMinimumSystemVersion</key>
	<string>13.0</string>
	<key>LSUIElement</key>
	<true/>
	<key>NSHumanReadableCopyright</key>
	<string>MIT License, bagueDev</string>
</dict>
</plist>
EOF
codesign -s - -f "$APP" >/dev/null 2>&1
echo "built: $PWD/$APP"
