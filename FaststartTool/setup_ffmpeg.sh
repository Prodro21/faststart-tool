#!/bin/bash
#
# setup_ffmpeg.sh — Download static ffmpeg + ffprobe binaries for macOS
# and place them in the Xcode project's Resources folder so they get
# bundled into the .app automatically.
#
# Usage: ./setup_ffmpeg.sh
#
# Supports both Apple Silicon (arm64) and Intel (x86_64)
#

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESOURCES_DIR="$SCRIPT_DIR/FaststartTool/Resources"

echo "⚡ Faststart Tool — FFmpeg Binary Setup"
echo "========================================"
echo ""

# Detect architecture
ARCH=$(uname -m)
echo "Detected architecture: $ARCH"

# Create Resources directory
mkdir -p "$RESOURCES_DIR"

# ---- Download source selection ----
# Using martin-riedl.de for signed, notarized macOS binaries
# This is the most reliable source for macOS static builds

if [ "$ARCH" = "arm64" ]; then
    FFMPEG_URL="https://ffmpeg.martin-riedl.de/redirect/latest/macos/arm64/release/ffmpeg.zip"
    FFPROBE_URL="https://ffmpeg.martin-riedl.de/redirect/latest/macos/arm64/release/ffprobe.zip"
    echo "Platform: macOS Apple Silicon (arm64)"
elif [ "$ARCH" = "x86_64" ]; then
    FFMPEG_URL="https://ffmpeg.martin-riedl.de/redirect/latest/macos/amd64/release/ffmpeg.zip"
    FFPROBE_URL="https://ffmpeg.martin-riedl.de/redirect/latest/macos/amd64/release/ffprobe.zip"
    echo "Platform: macOS Intel (x86_64)"
else
    echo "❌ Unsupported architecture: $ARCH"
    echo "   This script supports macOS arm64 and x86_64 only."
    exit 1
fi

echo ""

# ---- Download ffmpeg ----
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

echo "📥 Downloading ffmpeg..."
if curl -L --progress-bar -o "$TEMP_DIR/ffmpeg.zip" "$FFMPEG_URL"; then
    echo "   ✅ Downloaded ffmpeg"
else
    echo "   ❌ Failed to download ffmpeg from martin-riedl.de"
    echo ""
    echo "   Alternative: Download manually from https://evermeet.cx/ffmpeg/"
    echo "   or install via Homebrew: brew install ffmpeg"
    echo "   Then copy the binaries:"
    echo "     cp \$(which ffmpeg) $RESOURCES_DIR/ffmpeg"
    echo "     cp \$(which ffprobe) $RESOURCES_DIR/ffprobe"
    exit 1
fi

echo "📥 Downloading ffprobe..."
if curl -L --progress-bar -o "$TEMP_DIR/ffprobe.zip" "$FFPROBE_URL"; then
    echo "   ✅ Downloaded ffprobe"
else
    echo "   ❌ Failed to download ffprobe"
    exit 1
fi

# ---- Extract ----
echo ""
echo "📦 Extracting binaries..."

unzip -o -q "$TEMP_DIR/ffmpeg.zip" -d "$TEMP_DIR/ffmpeg_extracted"
unzip -o -q "$TEMP_DIR/ffprobe.zip" -d "$TEMP_DIR/ffprobe_extracted"

# Find the actual binaries (may be nested in folders)
FFMPEG_BIN=$(find "$TEMP_DIR/ffmpeg_extracted" -name "ffmpeg" -type f | head -1)
FFPROBE_BIN=$(find "$TEMP_DIR/ffprobe_extracted" -name "ffprobe" -type f | head -1)

if [ -z "$FFMPEG_BIN" ] || [ -z "$FFPROBE_BIN" ]; then
    echo "   ❌ Could not find binaries in downloaded archives"
    echo "   Archive contents:"
    ls -R "$TEMP_DIR/ffmpeg_extracted/"
    ls -R "$TEMP_DIR/ffprobe_extracted/"
    exit 1
fi

# ---- Install to Resources ----
echo "📁 Installing to Resources..."

cp "$FFMPEG_BIN" "$RESOURCES_DIR/ffmpeg"
cp "$FFPROBE_BIN" "$RESOURCES_DIR/ffprobe"

chmod +x "$RESOURCES_DIR/ffmpeg"
chmod +x "$RESOURCES_DIR/ffprobe"

# ---- Remove quarantine (macOS Catalina+) ----
echo "🔓 Removing quarantine flags..."
xattr -dr com.apple.quarantine "$RESOURCES_DIR/ffmpeg" 2>/dev/null || true
xattr -dr com.apple.quarantine "$RESOURCES_DIR/ffprobe" 2>/dev/null || true

# ---- Verify ----
echo ""
echo "🔍 Verifying binaries..."

FFMPEG_VERSION=$("$RESOURCES_DIR/ffmpeg" -version 2>/dev/null | head -1 || echo "failed")
FFPROBE_VERSION=$("$RESOURCES_DIR/ffprobe" -version 2>/dev/null | head -1 || echo "failed")

echo "   ffmpeg:  $FFMPEG_VERSION"
echo "   ffprobe: $FFPROBE_VERSION"

# ---- File sizes ----
FFMPEG_SIZE=$(du -h "$RESOURCES_DIR/ffmpeg" | cut -f1)
FFPROBE_SIZE=$(du -h "$RESOURCES_DIR/ffprobe" | cut -f1)

echo ""
echo "   ffmpeg size:  $FFMPEG_SIZE"
echo "   ffprobe size: $FFPROBE_SIZE"

echo ""
echo "========================================"
echo "✅ Setup complete!"
echo ""
echo "Binaries installed to:"
echo "   $RESOURCES_DIR/ffmpeg"
echo "   $RESOURCES_DIR/ffprobe"
echo ""
echo "Next steps:"
echo "  1. Open FaststartTool.xcodeproj in Xcode"
echo "  2. Drag the Resources folder into the Xcode project navigator"
echo "     (make sure 'Copy items if needed' is unchecked — they're already in place)"
echo "  3. Ensure ffmpeg and ffprobe are listed under"
echo "     Target > Build Phases > Copy Bundle Resources"
echo "  4. Build & run! ⚡"
echo ""
