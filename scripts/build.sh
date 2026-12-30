#!/usr/bin/env bash
# Build build/Dante.app. On its own this makes a development build, which never updates itself.
# The release workflow sets these:
#   DANTE_VERSION        version to stamp, such as 0.1.42
#   DANTE_UPDATE_FEED    releases page to follow, such as https://github.com/owner/repo/releases
#   DANTE_SIGN_IDENTITY  certificate to sign with instead of an ad-hoc signature
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

export PATH="$HOME/.blood/bin:$PATH"
if [[ -z "${SDKROOT:-}" && -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
fi

APP_BUNDLE="$ROOT_DIR/build/Dante.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RES_DIR="$APP_BUNDLE/Contents/Resources"
FW_DIR="$APP_BUNDLE/Contents/Frameworks"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR" "$FW_DIR"

echo "[dante] Building pure-Blood native macOS binary..."
blood build dante.app.main -o "$MACOS_DIR/Dante"

cp "$ROOT_DIR/assets/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
if [[ -n "${DANTE_VERSION:-}" ]]; then
    plutil -replace CFBundleShortVersionString -string "$DANTE_VERSION" "$APP_BUNDLE/Contents/Info.plist"
    plutil -replace CFBundleVersion -string "$DANTE_VERSION" "$APP_BUNDLE/Contents/Info.plist"
fi
if [[ -n "${DANTE_UPDATE_FEED:-}" ]]; then
    plutil -replace DanteUpdateFeed -string "$DANTE_UPDATE_FEED" "$APP_BUNDLE/Contents/Info.plist"
fi
printf 'APPL????' > "$APP_BUNDLE/Contents/PkgInfo"

# Bundle Homebrew dylibs into Contents/Frameworks so Dante.app is self-contained
for dylib in /opt/homebrew/opt/libsodium/lib/libsodium.26.dylib /opt/homebrew/opt/opus/lib/libopus.0.dylib; do
    if [[ -f "$dylib" ]]; then
        base="$(basename "$dylib")"
        cp -L "$dylib" "$FW_DIR/$base"
        chmod 755 "$FW_DIR/$base"
        install_name_tool -id "@executable_path/../Frameworks/$base" "$FW_DIR/$base"
        install_name_tool -change "$dylib" "@executable_path/../Frameworks/$base" "$MACOS_DIR/Dante"
    fi
done

# Generate multi-resolution macOS AppIcon.icns from assets/icon.svg
ICON_TMP="$(mktemp -d)"
trap 'rm -rf "$ICON_TMP"' EXIT
if qlmanage -t -s 1024 -o "$ICON_TMP" "$ROOT_DIR/assets/icon.svg" >/dev/null 2>&1 && [[ -f "$ICON_TMP/icon.svg.png" ]]; then
    ICONSET="$ICON_TMP/AppIcon.iconset"
    mkdir -p "$ICONSET"
    for sz in 16 32 128 256 512; do
        sips -z "$sz" "$sz" "$ICON_TMP/icon.svg.png" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
        sz2=$((sz * 2))
        sips -z "$sz2" "$sz2" "$ICON_TMP/icon.svg.png" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
    done
    iconutil -c icns "$ICONSET" -o "$RES_DIR/AppIcon.icns"
fi

# macOS remembers camera, microphone and screen access per signature. An ad-hoc one is new with every
# build, so releases need a certificate to keep those permissions and to accept each other as updates.
IDENTITY="${DANTE_SIGN_IDENTITY:--}"
for fw in "$FW_DIR"/*.dylib; do
    [[ -f "$fw" ]] && codesign --force --sign "$IDENTITY" "$fw"
done
codesign --force --deep --sign "$IDENTITY" "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "[dante] Built self-contained signed bundle: $APP_BUNDLE"
