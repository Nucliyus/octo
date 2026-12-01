#!/bin/zsh
# Build Octo.app.   ./build.sh            -> build/Octo.app (this Mac's chip)
#                   UNIVERSAL=1 ./build.sh -> Apple silicon + Intel (used by share.sh)
#                   ./build.sh install     -> also copy to /Applications and start it
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Octo.app"
mkdir -p build

if [[ ! -f build/AppIcon.icns ]]; then
  echo "• drawing icon"
  swift tools/make_icon.swift build/icon_1024.png frosted
  rm -rf build/AppIcon.iconset && mkdir -p build/AppIcon.iconset
  for s in 16 32 128 256 512; do
    sips -z $s $s build/icon_1024.png --out build/AppIcon.iconset/icon_${s}x${s}.png >/dev/null
    sips -z $((s*2)) $((s*2)) build/icon_1024.png --out build/AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
  done
  iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi

echo "• compiling"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
  for arch in arm64 x86_64; do
    swiftc -O -swift-version 5 -parse-as-library -target $arch-apple-macos14.0 Sources/*.swift -o build/Octo-$arch
  done
  lipo -create build/Octo-arm64 build/Octo-x86_64 -output "$APP/Contents/MacOS/Octo"
  rm -f build/Octo-arm64 build/Octo-x86_64
else
  swiftc -O -swift-version 5 -parse-as-library -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o "$APP/Contents/MacOS/Octo"
fi
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Sign with a local code-signing certificate if you have one (permissions then survive rebuilds);
# otherwise sign ad hoc. Set OCTO_SIGN_IDENTITY to use your own.
SIGN_NAME="${OCTO_SIGN_IDENTITY:-Clipshot Local Signing}"
SIGN_ID=$(security find-identity -p codesigning 2>/dev/null | awk -F'"' -v n="$SIGN_NAME" '$2 == n {print $0; exit}' | awk '{print $2}')
if [[ -n "$SIGN_ID" ]]; then
  codesign --force --sign "$SIGN_ID" --identifier io.github.nucliyus.octo "$APP"
  echo "• signed with $SIGN_NAME"
else
  codesign --force --sign - --identifier io.github.nucliyus.octo "$APP" >/dev/null 2>&1
  echo "• signed ad hoc (permissions must be allowed again after each rebuild)"
fi
echo "• built $APP"

if [[ "${1:-}" == "install" ]]; then
  pkill -x Octo 2>/dev/null || true
  sleep 0.5
  rm -rf /Applications/Octo.app
  cp -R "$APP" /Applications/
  open /Applications/Octo.app
  echo "• installed to /Applications and started"
fi
