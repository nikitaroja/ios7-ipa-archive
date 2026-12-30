#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
MINIMUM_OS=7.0
BUILD_DIR="$ROOT/build"

rm -rf "$BUILD_DIR"
python3 "$ROOT/SettingsApp/create_icon.py" "$BUILD_DIR/icons"

for ARCH in armv7 arm64; do
    LAYOUT="$BUILD_DIR/$ARCH/layout"
    APP="$LAYOUT/Applications/NoMoreStupidPopUpsSettings.app"
    mkdir -p \
        "$LAYOUT/Library/MobileSubstrate/DynamicLibraries" \
        "$APP"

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
        -fblocks \
        -fno-objc-arc \
        -framework Foundation -framework UIKit \
        "$ROOT/SettingsApp/main.m" \
        "$ROOT/SettingsApp/NMSettingsAppDelegate.m" \
        "$ROOT/SettingsApp/NMSettingsViewController.m" \
        -o "$APP/NoMoreStupidPopUpsSettings"

    cp "$ROOT/NoMoreStupidPopUpsFilter.plist" "$LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.plist"
    cp "$ROOT/SettingsApp/Info.plist" "$APP/Info.plist"
    cp "$BUILD_DIR/icons/Icon.png" "$APP/Icon.png"
    cp "$BUILD_DIR/icons/Icon@2x.png" "$APP/Icon@2x.png"
    cp -R "$ROOT/SettingsApp/Resources/en.lproj" "$APP/"
    cp -R "$ROOT/SettingsApp/Resources/ru.lproj" "$APP/"
    printf 'APPL????' > "$APP/PkgInfo"
    chmod 755 "$APP/NoMoreStupidPopUpsSettings"
done

ARM64_LAYOUT="$BUILD_DIR/arm64/layout"
ARMV7_LAYOUT="$BUILD_DIR/armv7/layout"
UNIVERSAL_DIR="$BUILD_DIR/universal"
ARM64_DYLIB="$ARM64_LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.dylib"
ARMV7_DYLIB="$ARMV7_LAYOUT/Library/MobileSubstrate/DynamicLibraries/NoMoreStupidPopUps.dylib"
ARM64_APP="$ARM64_LAYOUT/Applications/NoMoreStupidPopUpsSettings.app/NoMoreStupidPopUpsSettings"
ARMV7_APP="$ARMV7_LAYOUT/Applications/NoMoreStupidPopUpsSettings.app/NoMoreStupidPopUpsSettings"
mkdir -p "$UNIVERSAL_DIR"

xcrun lipo -create \
    "$ARMV7_DYLIB" \
    "$ARM64_DYLIB" \
    -output "$UNIVERSAL_DIR/NoMoreStupidPopUps.dylib"

xcrun lipo -create "$ARMV7_APP" "$ARM64_APP" \
    -output "$UNIVERSAL_DIR/NoMoreStupidPopUpsSettings"

cp "$UNIVERSAL_DIR/NoMoreStupidPopUps.dylib" "$ARMV7_DYLIB"
cp "$UNIVERSAL_DIR/NoMoreStupidPopUps.dylib" "$ARM64_DYLIB"
cp "$UNIVERSAL_DIR/NoMoreStupidPopUpsSettings" "$ARMV7_APP"
cp "$UNIVERSAL_DIR/NoMoreStupidPopUpsSettings" "$ARM64_APP"

python3 "$ROOT/package_deb.py" \
    --layout "$ARMV7_LAYOUT" \
    --control "$ROOT/control" \
    --architecture iphoneos-arm \
    --output "$ROOT/packages/ru.nikita.no-more-stupid-pop-ups_0.2.1_iphoneos-arm.deb"

python3 "$ROOT/package_deb.py" \
    --layout "$ARM64_LAYOUT" \
    --control "$ROOT/control" \
    --architecture iphoneos-arm64 \
    --output "$ROOT/packages/ru.nikita.no-more-stupid-pop-ups_0.2.1_iphoneos-arm64.deb"
