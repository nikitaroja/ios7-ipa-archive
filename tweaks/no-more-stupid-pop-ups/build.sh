#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
MINIMUM_OS=7.0
BUILD_DIR="$ROOT/build"
LAYOUT="$BUILD_DIR/layout"
PREFERENCES="$LAYOUT/Library/PreferenceBundles/NoMoreStupidPopUps.bundle"

rm -rf "$BUILD_DIR"
mkdir -p \
    "$BUILD_DIR/objects" \
    "$LAYOUT/Library/MobileSubstrate/DynamicLibraries" \
    "$LAYOUT/Library/PreferenceLoader/Preferences" \
    "$PREFERENCES"

xcrun --sdk iphoneos clang \
    -target armv7-apple-ios"$MINIMUM_OS" \
    -isysroot "$SDK" \
    -miphoneos-version-min="$MINIMUM_OS" \
    -fno-objc-arc \
    -framework Foundation -framework UIKit \
    -dynamiclib "$ROOT/Tweak.m" \
    -o "$LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.dylib"

xcrun --sdk iphoneos clang \
    -target armv7-apple-ios"$MINIMUM_OS" \
    -isysroot "$SDK" \
    -miphoneos-version-min="$MINIMUM_OS" \
    -fno-objc-arc \
    -fblocks -bundle -undefined dynamic_lookup \
    -framework Foundation -framework UIKit \
    "$ROOT/Preferences/NoMoreStupidPopUpsController.m" \
    -o "$PREFERENCES/NoMoreStupidPopUps"

cp "$ROOT/Preferences/Info.plist" "$PREFERENCES/Info.plist"
cp "$ROOT/NoMoreStupidPopUps.plist" "$LAYOUT/Library/PreferenceLoader/Preferences/NoMoreStupidPopUps.plist"
cp "$ROOT/NoMoreStupidPopUpsFilter.plist" "$LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.plist"
python3 "$ROOT/package_deb.py" \
    --layout "$LAYOUT" \
    --control "$ROOT/control" \
    --output "$ROOT/packages/ru.nikita.no-more-stupid-pop-ups_0.1.0_iphoneos-arm.deb"
