#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
xcodebuild \
    -project "$ROOT/IPAArchive.xcodeproj" \
    -scheme IPAArchivePackage \
    -sdk iphoneos \
    -configuration Release \
    -derivedDataPath "$ROOT/build/DerivedData" \
    IPHONEOS_DEPLOYMENT_TARGET=7.0
