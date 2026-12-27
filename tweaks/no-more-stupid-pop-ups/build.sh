#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
MINIMUM_OS=7.0
BUILD_DIR="$ROOT/build"

rm -rf "$BUILD_DIR"

for ARCH in armv7 arm64; do
    LAYOUT="$BUILD_DIR/$ARCH/layout"
    PREFERENCES="$LAYOUT/Library/PreferenceBundles/NoMoreStupidPopUps.bundle"
    mkdir -p \
        "$LAYOUT/Library/MobileSubstrate/DynamicLibraries" \
        "$LAYOUT/Library/PreferenceLoader/Preferences" \
        "$PREFERENCES"

    xcrun --sdk iphoneos clang \
        -target "$ARCH-apple-ios$MINIMUM_OS" \
        -isysroot "$SDK" \
        -miphoneos-version-min="$MINIMUM_OS" \
        -fno-objc-arc \
        -framework Foundation -framework UIKit \
        -dynamiclib "$ROOT/Tweak.m" \
        -o "$LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.dylib"

    xcrun --sdk iphoneos clang \
        -target "$ARCH-apple-ios$MINIMUM_OS" \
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
done

python3 "$ROOT/package_deb.py" \
    --layout "$BUILD_DIR/armv7/layout" \
    --control "$ROOT/control" \
    --architecture iphoneos-arm \
    --output "$ROOT/packages/ru.nikita.no-more-stupid-pop-ups_0.1.2_iphoneos-arm.deb"

ARM64_LAYOUT="$BUILD_DIR/arm64/layout"
ARMV7_LAYOUT="$BUILD_DIR/armv7/layout"
ARM64_DYLIB="$ARM64_LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.dylib"
ARM64_PREFERENCE="$ARM64_LAYOUT/Library/PreferenceBundles/NoMoreStupidPopUps.bundle/NoMoreStupidPopUps"

xcrun lipo -create \
    "$ARMV7_LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.dylib" \
    "$ARM64_DYLIB" \
    -output "$ARM64_DYLIB.universal"
mv "$ARM64_DYLIB.universal" "$ARM64_DYLIB"

xcrun lipo -create \
    "$ARMV7_LAYOUT/Library/PreferenceBundles/NoMoreStupidPopUps.bundle/NoMoreStupidPopUps" \
    "$ARM64_PREFERENCE" \
    -output "$ARM64_PREFERENCE.universal"
mv "$ARM64_PREFERENCE.universal" "$ARM64_PREFERENCE"

python3 "$ROOT/package_deb.py" \
    --layout "$ARM64_LAYOUT" \
    --control "$ROOT/control" \
    --architecture iphoneos-arm64 \
    --output "$ROOT/packages/ru.nikita.no-more-stupid-pop-ups_0.1.2_iphoneos-arm64.deb"
