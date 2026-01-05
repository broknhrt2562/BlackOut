#!/bin/bash
set -e

SRC="icon_master.png"
ICONSET="BlackOut.iconset"

mkdir -p "$ICONSET"

sips -s format png -z 16 16     "$SRC" --out "$ICONSET/icon_16x16.png"
sips -s format png -z 32 32     "$SRC" --out "$ICONSET/icon_16x16@2x.png"
sips -s format png -z 32 32     "$SRC" --out "$ICONSET/icon_32x32.png"
sips -s format png -z 64 64     "$SRC" --out "$ICONSET/icon_32x32@2x.png"
sips -s format png -z 128 128   "$SRC" --out "$ICONSET/icon_128x128.png"
sips -s format png -z 256 256   "$SRC" --out "$ICONSET/icon_128x128@2x.png"
sips -s format png -z 256 256   "$SRC" --out "$ICONSET/icon_256x256.png"
sips -s format png -z 512 512   "$SRC" --out "$ICONSET/icon_256x256@2x.png"
sips -s format png -z 512 512   "$SRC" --out "$ICONSET/icon_512x512.png"
sips -s format png -z 1024 1024 "$SRC" --out "$ICONSET/icon_512x512@2x.png"

iconutil -c icns "$ICONSET"
rm -rf "$ICONSET"

echo "ICNS created successfully."
