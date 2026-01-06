#!/bin/bash
set -e

# Create directories
mkdir -p BlackOut.app/Contents/MacOS
mkdir -p BlackOut.app/Contents/Resources

# Copy binary
cp .build/release/BlackOut BlackOut.app/Contents/MacOS/

# Copy Icon
if [ -f BlackOut.icns ]; then
    cp BlackOut.icns BlackOut.app/Contents/Resources/AppIcon.icns
fi

# Create Info.plist
cat > BlackOut.app/Contents/Info.plist <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>BlackOut</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.user.BlackOut</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>BlackOut</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>PDF Document</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>com.adobe.pdf</string>
            </array>
        </dict>
        <dict>
            <key>CFBundleTypeName</key>
            <string>EPUB Document</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>org.idpf.epub-container</string>
            </array>
        </dict>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Text Document</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.plain-text</string>
                <string>public.rtf</string>
                <string>public.html</string>
                <string>org.openxmlformats.wordprocessingml.document</string>
                <string>com.microsoft.word.doc</string>
            </array>
        </dict>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Comic Book Archive</string>
            <key>CFBundleTypeRole</key>
            <string>Viewer</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>com.macitbetter.cbz-archive</string>
                <string>public.archive</string>
                <string>public.zip-archive</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

# Create DMG
mkdir -p dmg_canvas
cp -r BlackOut.app dmg_canvas/
ln -s /Applications dmg_canvas/Applications
hdiutil create -volname "BlackOut" -srcfolder dmg_canvas -ov -format UDZO BlackOut.dmg

# Cleanup (Keep BlackOut.app for testing)
rm -rf .build dmg_canvas
