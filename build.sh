#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

APP_NAME="WiFi Surveyor"
BUNDLE_NAME="WiFiSurveyor"
APP_DIR="$SCRIPT_DIR/build/${APP_NAME}.app"

echo "Building WiFi Surveyor..."
swift build -c release 2>&1

echo "Assembling .app bundle..."
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

# Copy executable
cp ".build/release/WiFiSurveyor" "$APP_DIR/Contents/MacOS/WiFiSurveyor"

# Copy Info.plist
cp Info.plist "$APP_DIR/Contents/Info.plist"

# Create PkgInfo
echo -n "APPL????" > "$APP_DIR/Contents/PkgInfo"

# Ad-hoc sign so macOS allows it to run and request permissions
codesign --force --deep --sign - "$APP_DIR"

echo ""
echo "Build complete: $APP_DIR"
echo ""
echo "To run:"
echo "  open \"$APP_DIR\""
echo ""
echo "If SSIDs show as hidden, grant Location Services permission:"
echo "  System Settings > Privacy & Security > Location Services > WiFi Surveyor"
