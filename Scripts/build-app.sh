#!/bin/zsh
# Builds hiRar.app: compiles in release mode, bundles libarchive and
# its Homebrew dependencies inside the app (so it runs on Macs without
# Homebrew), and applies an ad-hoc code signature.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP="$PROJECT_DIR/hiRar.app"
MACOS_DIR="$APP/Contents/MacOS"
FRAMEWORKS_DIR="$APP/Contents/Frameworks"
RESOURCES_DIR="$APP/Contents/Resources"

echo "==> Compilando (release)…"
cd "$PROJECT_DIR"
swift build -c release 2>&1 | grep -v "^ld: warning" || true
BINARY="$PROJECT_DIR/.build/release/Descomprimir"
[[ -f "$BINARY" ]] || { echo "ERROR: no se generó el binario"; exit 1; }

echo "==> Creando bundle…"
rm -rf "$APP"
mkdir -p "$MACOS_DIR" "$FRAMEWORKS_DIR" "$RESOURCES_DIR"
cp "$BINARY" "$MACOS_DIR/hiRar"
cp "$PROJECT_DIR/Resources/Info.plist" "$APP/Contents/Info.plist"
if [[ -f "$PROJECT_DIR/Resources/AppIcon.icns" ]]; then
    cp "$PROJECT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist" 2>/dev/null || true
fi

echo "==> Embebiendo dylibs de Homebrew…"
# Copy libarchive plus every /opt/homebrew dependency it pulls in,
# then rewrite install names to @rpath and point rpath at Frameworks/.
copy_with_deps() {
    local lib="$1"
    local name
    name="$(basename "$lib")"
    [[ -f "$FRAMEWORKS_DIR/$name" ]] && return 0
    cp "$(realpath "$lib")" "$FRAMEWORKS_DIR/$name"
    chmod u+w "$FRAMEWORKS_DIR/$name"
    install_name_tool -id "@rpath/$name" "$FRAMEWORKS_DIR/$name" 2>/dev/null
    local dep
    otool -L "$FRAMEWORKS_DIR/$name" | awk 'NR>1 {print $1}' | grep "^/opt/homebrew" | while read -r dep; do
        copy_with_deps "$dep"
        install_name_tool -change "$dep" "@rpath/$(basename "$dep")" "$FRAMEWORKS_DIR/$name" 2>/dev/null
    done
}

copy_with_deps "/opt/homebrew/opt/libarchive/lib/libarchive.13.dylib"

# Repoint the app binary at the bundled copy.
install_name_tool -change "/opt/homebrew/opt/libarchive/lib/libarchive.13.dylib" \
    "@rpath/libarchive.13.dylib" "$MACOS_DIR/hiRar" 2>/dev/null
install_name_tool -add_rpath "@executable_path/../Frameworks" "$MACOS_DIR/hiRar" 2>/dev/null || true
# Drop the Homebrew rpath baked in at link time so only the bundled lib is used.
install_name_tool -delete_rpath "/opt/homebrew/opt/libarchive/lib" "$MACOS_DIR/hiRar" 2>/dev/null || true

echo "==> Verificando que no queden referencias a Homebrew…"
if otool -L "$MACOS_DIR/hiRar" "$FRAMEWORKS_DIR"/*.dylib | grep -q "/opt/homebrew"; then
    echo "ERROR: quedan referencias a /opt/homebrew:"
    otool -L "$MACOS_DIR/hiRar" "$FRAMEWORKS_DIR"/*.dylib | grep "/opt/homebrew"
    exit 1
fi

echo "==> Firmando (ad-hoc)…"
codesign --force --sign - "$FRAMEWORKS_DIR"/*.dylib
codesign --force --sign - "$APP"

echo "==> Listo: $APP"
