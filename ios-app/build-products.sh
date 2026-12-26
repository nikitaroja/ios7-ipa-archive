#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
python3 "$ROOT/create_icons.py"
BUILD_DIR="$ROOT/build/manual"
APP="$BUILD_DIR/IPAArchive.app"
OBJECTS="$BUILD_DIR/objects"
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
MINIMUM_OS=7.0

rm -rf "$BUILD_DIR"
mkdir -p "$APP" "$OBJECTS"

for SOURCE in main.m IPAArchiveAppDelegate.m IPAArchiveViewController.m IPAInstallOperation.m; do
    OBJECT="$OBJECTS/${SOURCE%.m}.o"
    xcrun --sdk iphoneos clang \
        -target armv7-apple-ios"$MINIMUM_OS" \
        -isysroot "$SDK" \
        -miphoneos-version-min="$MINIMUM_OS" \
        -fblocks \
        -fno-objc-arc \
        -Wno-deprecated-declarations \
        -Wno-unguarded-availability \
        -Wno-enum-conversion \
        -I"$ROOT" \
        -c "$ROOT/$SOURCE" \
        -o "$OBJECT"
done

xcrun --sdk iphoneos clang \
    -target armv7-apple-ios"$MINIMUM_OS" \
    -isysroot "$SDK" \
    -miphoneos-version-min="$MINIMUM_OS" \
    -fblocks \
    -fno-objc-arc \
    "$OBJECTS/main.o" \
    "$OBJECTS/IPAArchiveAppDelegate.o" \
    "$OBJECTS/IPAArchiveViewController.o" \
    "$OBJECTS/IPAInstallOperation.o" \
    -framework UIKit \
    -framework Foundation \
    -o "$APP/IPAArchive"
chmod 755 "$APP/IPAArchive"

cp "$ROOT/Info.plist" "$APP/Info.plist"
printf 'APPL????' > "$APP/PkgInfo"
cp -R "$ROOT/Resources/en.lproj" "$APP/"
cp -R "$ROOT/Resources/ru.lproj" "$APP/"
cp "$ROOT"/Resources/Icons/Icon*.png "$APP/"
cp "$ROOT/layout/Applications/IPAArchive.app/bridge.token" "$APP/bridge.token"

xcrun --sdk iphoneos clang \
    -target armv7-apple-ios"$MINIMUM_OS" \
    -isysroot "$SDK" \
    -miphoneos-version-min="$MINIMUM_OS" \
    -Wall \
    -Wextra \
    -Werror \
    "$ROOT/installer/main.c" \
    -o "$BUILD_DIR/ipa-archive-installer"
chmod 755 "$BUILD_DIR/ipa-archive-installer"

python3 "$ROOT/package_deb.py" \
    --app "$APP" \
    --installer "$BUILD_DIR/ipa-archive-installer" \
    --output "$ROOT/packages/ru.nikita.ipa-archive_0.0.3_iphoneos-arm.deb"
