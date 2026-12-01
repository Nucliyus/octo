#!/bin/zsh
# Makes the download people install from:   ./share.sh
#   dist/Octo-<version>.dmg   open it, drag Octo to Applications (with the install guide)
#   dist/Octo-<version>.zip   the same app as a zip
# Built for Apple silicon and Intel. Not notarized by Apple (that needs a paid Apple Developer
# account), so people open it once through System Settings › Privacy & Security › Open Anyway.
set -euo pipefail
cd "$(dirname "$0")"

UNIVERSAL=1 ./build.sh
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" build/Octo.app/Contents/Info.plist)
NAME="Octo-$VERSION"
mkdir -p dist
rm -rf "dist/$NAME.dmg" "dist/$NAME.zip" build/dmg build/zip

echo "• checking the app"
codesign --verify --deep --strict build/Octo.app
lipo -archs build/Octo.app/Contents/MacOS/Octo

echo "• making $NAME.dmg"
mkdir -p build/dmg
ditto build/Octo.app build/dmg/Octo.app
ln -s /Applications build/dmg/Applications
cp INSTALL.md "build/dmg/How to install Octo.txt"
hdiutil create -quiet -volname "Octo $VERSION" -srcfolder build/dmg -ov -format UDZO "dist/$NAME.dmg"
rm -rf build/dmg

echo "• making $NAME.zip"
mkdir -p build/zip
ditto build/Octo.app build/zip/Octo.app
cp INSTALL.md "build/zip/How to install Octo.txt"
(cd build/zip && ditto -c -k --sequesterRsrc . "../../dist/$NAME.zip")
rm -rf build/zip
ls -lh "dist/$NAME.dmg" "dist/$NAME.zip"
