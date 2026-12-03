#!/bin/bash
set -e

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$DIR"

echo "💿 Packaging Cosmic Clipboard into macOS DMG..."

BUILD_DIR="$DIR/build"
APP_BUNDLE="$BUILD_DIR/CosmicClipboard.app"
DMG_OUTPUT="$BUILD_DIR/CosmicClipboard.dmg"
STAGING_DIR="$BUILD_DIR/dmg_staging"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "⚠️ CosmicClipboard.app not found in build directory. Building it first..."
    ./scripts/build.sh
fi

rm -rf "$STAGING_DIR"
mkdir -p "$STAGING_DIR"

echo "📦 Preparing staging directory..."
cp -R "$APP_BUNDLE" "$STAGING_DIR/"

echo "🎨 Creating disk image with create-dmg..."
if command -v create-dmg >/dev/null 2>&1; then
    rm -f "$DMG_OUTPUT"
    create-dmg \
      --volname "Cosmic Clipboard" \
      --volicon "$DIR/Resources/AppIcon.icns" \
      --window-pos 200 120 \
      --window-size 600 380 \
      --icon-size 110 \
      --icon "CosmicClipboard.app" 160 180 \
      --hide-extension "CosmicClipboard.app" \
      --app-drop-link 440 180 \
      --format UDZO \
      --skip-jenkins \
      --overwrite \
      "$DMG_OUTPUT" \
      "$STAGING_DIR" || {
        echo "create-dmg had a non-critical warning, ensuring DMG was created..."
      }
else
    echo "Using hdiutil fallback to create DMG..."
    ln -s /Applications "$STAGING_DIR/Applications"
    rm -f "$DMG_OUTPUT"
    hdiutil create -volname "Cosmic Clipboard" -srcfolder "$STAGING_DIR" -ov -format UDZO "$DMG_OUTPUT"
fi

# Cleanup staging directory
rm -rf "$STAGING_DIR"

if [ -f "$DMG_OUTPUT" ]; then
    echo "🔏 Code-signing DMG..."
    codesign --force --sign - "$DMG_OUTPUT" 2>/dev/null || true
    DMG_SIZE=$(du -sh "$DMG_OUTPUT" | cut -f1)
    echo "✅ Successfully created Cosmic Clipboard DMG at:"
    echo "   $DMG_OUTPUT ($DMG_SIZE)"
else
    echo "❌ Failed to create DMG."
    exit 1
fi
