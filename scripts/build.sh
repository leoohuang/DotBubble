#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/DotBubble.app/Contents/MacOS .build/DotBubble.app/Contents/Resources
swift scripts/icon.swift .build/DotBubble.iconset
iconutil -c icns .build/DotBubble.iconset -o .build/DotBubble.app/Contents/Resources/DotBubble.icns
swiftc -target "$(uname -m)-apple-macosx13.0" -O Sources/main.swift -o .build/DotBubble.app/Contents/MacOS/DotBubble -framework AppKit -framework SwiftUI -framework ServiceManagement
cat > .build/DotBubble.app/Contents/Info.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>DotBubble</string>
<key>CFBundleDisplayName</key><string>DotBubble</string>
<key>CFBundleIdentifier</key><string>com.dotbubble.desktop</string>
<key>CFBundleIconFile</key><string>DotBubble.icns</string>
<key>CFBundleExecutable</key><string>DotBubble</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.14.0</string>
<key>CFBundleVersion</key><string>15</string>
<key>LSUIElement</key><true/>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
codesign --force --sign - .build/DotBubble.app
.build/DotBubble.app/Contents/MacOS/DotBubble --self-test
