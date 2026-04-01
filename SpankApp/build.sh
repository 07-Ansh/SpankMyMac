#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$SCRIPT_DIR/build"
APP_NAME="SpankMyMac"
APP_DISPLAY="Spank My Mac"
APP_BUNDLE="$BUILD_DIR/$APP_DISPLAY.app"

echo "==> Cleaning previous build..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

# ── 1. Build the Go CLI binary ──────────────────────────────────────
# Try to find Go in common locations
GO_BIN=""
for candidate in "$(command -v go 2>/dev/null)" \
                 "/usr/local/go/bin/go" \
                 "/opt/homebrew/bin/go" \
                 "$HOME/go/bin/go" \
                 "$HOME/.local/bin/go"; do
    if [ -n "$candidate" ] && [ -x "$candidate" ]; then
        GO_BIN="$candidate"
        break
    fi
done

SPANK_BIN="$BUILD_DIR/spank"
if [ -n "$GO_BIN" ]; then
    echo "==> Building Go binary (darwin/arm64) using $GO_BIN..."
    cd "$PROJECT_DIR"
    CGO_ENABLED=0 GOARCH=arm64 GOOS=darwin "$GO_BIN" build -ldflags="-s -w" -o "$SPANK_BIN" .
elif [ -f "$PROJECT_DIR/spank" ]; then
    echo "==> Go not found. Using existing spank binary..."
    cp "$PROJECT_DIR/spank" "$SPANK_BIN"
else
    echo "⚠️  Go not found and no pre-built spank binary exists."
    echo "   Install Go (https://go.dev/dl/) or place a pre-built 'spank' binary"
    echo "   in the project root: $PROJECT_DIR/spank"
    echo "   Building Swift app without embedded binary (will need manual setup)..."
    SPANK_BIN=""
fi

# ── 2. Create .app bundle structure ─────────────────────────────────
echo "==> Creating app bundle..."
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# ── 3. Copy Info.plist ──────────────────────────────────────────────
cp "$SCRIPT_DIR/Info.plist" "$APP_BUNDLE/Contents/"

# ── 4. Generate icns from PNG if available ──────────────────────────
ICON_PNG="$SCRIPT_DIR/assets/AppIcon.png"
if [ -f "$ICON_PNG" ]; then
    echo "==> Generating app icon..."
    # Ensure the source is actual PNG (may be JPEG with .png extension)
    ACTUAL_FMT=$(file -b "$ICON_PNG" | head -1)
    if echo "$ACTUAL_FMT" | grep -qi "jpeg"; then
        sips -s format png "$ICON_PNG" --out "${ICON_PNG}.tmp" >/dev/null 2>&1
        mv "${ICON_PNG}.tmp" "$ICON_PNG"
    fi
    ICONSET="$BUILD_DIR/AppIcon.iconset"
    mkdir -p "$ICONSET"
    for SIZE in 16 32 128 256 512; do
        sips -z $SIZE $SIZE "$ICON_PNG" --out "$ICONSET/icon_${SIZE}x${SIZE}.png" >/dev/null 2>&1 || true
    done
    sips -z 32 32     "$ICON_PNG" --out "$ICONSET/icon_16x16@2x.png"   >/dev/null 2>&1 || true
    sips -z 64 64     "$ICON_PNG" --out "$ICONSET/icon_32x32@2x.png"   >/dev/null 2>&1 || true
    sips -z 256 256   "$ICON_PNG" --out "$ICONSET/icon_128x128@2x.png" >/dev/null 2>&1 || true
    sips -z 512 512   "$ICON_PNG" --out "$ICONSET/icon_256x256@2x.png" >/dev/null 2>&1 || true
    sips -z 1024 1024 "$ICON_PNG" --out "$ICONSET/icon_512x512@2x.png" >/dev/null 2>&1 || true
    iconutil -c icns "$ICONSET" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns" 2>/dev/null || echo "   (iconutil not available, icon skipped)"
    rm -rf "$ICONSET"
fi

# ── 5. Compile Swift sources ────────────────────────────────────────
echo "==> Compiling Swift app..."
SDK_PATH="$(xcrun --show-sdk-path)"
swiftc \
    -target arm64-apple-macos13 \
    -sdk "$SDK_PATH" \
    -parse-as-library \
    -O \
    -framework AppKit \
    -framework SwiftUI \
    -o "$APP_BUNDLE/Contents/MacOS/$APP_NAME" \
    "$SCRIPT_DIR/Sources/"*.swift

# ── 6. Copy Go binary into Resources ───────────────────────────────
if [ -n "$SPANK_BIN" ] && [ -f "$SPANK_BIN" ]; then
    cp "$SPANK_BIN" "$APP_BUNDLE/Contents/Resources/"
    chmod +x "$APP_BUNDLE/Contents/Resources/spank"
fi

# ── 6b. Copy menu bar icons into Resources ─────────────────────────
MENUBAR_ICON="$SCRIPT_DIR/assets/Icon-16x16.png"
if [ -f "$MENUBAR_ICON" ]; then
    cp "$MENUBAR_ICON" "$APP_BUNDLE/Contents/Resources/MenuBarIcon.png"
fi

# ── 7. Self-sign ───────────────────────────────────────────────────
echo "==> Code signing (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

# ── 8. Generate quarantine fix script ──────────────────────────────
cat > "$BUILD_DIR/fix_quarantine.command" << 'FIXSCRIPT'
#!/bin/bash
# Double-click this to allow Spank My Mac to run on macOS.
DIR="$(cd "$(dirname "$0")" && pwd)"
xattr -cr "$DIR/Spank My Mac.app"
echo "✅ Quarantine cleared! You can now open Spank My Mac."
echo "   (You can delete this script after running it.)"
read -p "Press Enter to close..."
FIXSCRIPT
chmod +x "$BUILD_DIR/fix_quarantine.command"

# ── Done ────────────────────────────────────────────────────────────
echo ""
echo "✅  Build complete!"
echo "    $APP_BUNDLE"
echo ""
echo "To run:"
echo "    open $APP_BUNDLE"
echo ""
echo "If macOS blocks it, run:"
echo "    xattr -d com.apple.quarantine $APP_BUNDLE"
