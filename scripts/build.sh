#!/bin/bash
set -e

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$DIR"

echo "🪐 Building Cosmic Clipboard for macOS..."

BUILD_DIR="$DIR/build"
APP_BUNDLE="$BUILD_DIR/CosmicClipboard.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RESOURCES_DIR="$APP_BUNDLE/Contents/Resources"
ASSETS_DIR="$RESOURCES_DIR/Assets"

mkdir -p "$MACOS_DIR"
mkdir -p "$ASSETS_DIR"
mkdir -p /tmp/swift-module-cache

SWIFT_FILES=$(find Sources -name "*.swift")

echo "📦 Compiling Swift sources..."
swiftc -module-cache-path /tmp/swift-module-cache \
       -O \
       -target arm64-apple-macosx14.0 \
       $SWIFT_FILES \
       -o "$MACOS_DIR/CosmicClipboard"

echo "📋 Copying Info.plist & Assets..."
cp Resources/Info.plist "$APP_BUNDLE/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$RESOURCES_DIR/AppIcon.icns"
fi
if [ -d Resources/Assets ]; then
    cp -r Resources/Assets/* "$ASSETS_DIR/"
fi

echo "🔏 Code signing with stable designated requirement..."
xattr -cr "$APP_BUNDLE" 2>/dev/null || true
codesign --force --deep --sign - -r='designated => identifier "com.parvez.CosmicClipboard"' "$APP_BUNDLE"

# Notify Finder and register icon with macOS LaunchServices
touch "$APP_BUNDLE"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP_BUNDLE" 2>/dev/null || true

echo "✅ Build completed successfully at: $APP_BUNDLE"

if [ "$1" == "--run" ]; then
    echo "🚀 Launching Cosmic Clipboard..."
    pkill -x CosmicClipboard || true
    sleep 0.3
    open "$APP_BUNDLE"
    echo "🪐 Cosmic Clipboard is now running!"
fi
