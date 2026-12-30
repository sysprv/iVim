#!/bin/sh
#
# Fetch and build the frameworks for iVim's external commands, :terminal
# and the ivish shell, into Frameworks/ (not committed):
#
# - ios_system and its command frameworks, from the upstream releases at
#   https://github.com/holzschu/ios_system
# - ivish, built from https://github.com/terrychou/ivish with
#   ivish-upstream-ios_system.patch applied (the original was built
#   against an unpublished, modified ios_system)
#
# and python's official iOS build, for :py3.
#
# iVim doesn't build without them.
#
# Needs: Xcode, git, curl, unzip.  Usage: scripts/fetch-frameworks.sh

set -eu

IOS_SYSTEM_VERSION=v3.0.6
IOS_SYSTEM_FRAMEWORKS="ios_system files shell text tar awk"
IVISH_REPO=https://github.com/terrychou/ivish.git
IVISH_COMMIT=5647a86
# checksum of the archive signed on python.org; updating: wiki/python.md
PYTHON_VERSION=3.15.3
PYTHON_SHA256=0b397be1701f9a82169a0105fb726ec094b42cf0c8e8e53a0a23eb459481278e

cd "$(dirname "$0")/.."
ROOT=$(pwd)
FW="$ROOT/Frameworks"
WORK="$ROOT/build/deps"
RELEASES="https://github.com/holzschu/ios_system/releases/download/$IOS_SYSTEM_VERSION"

mkdir -p "$FW" "$WORK" "$ROOT/Resources"

echo "== ios_system $IOS_SYSTEM_VERSION"
# the version is pinned: reuse downloads, fetch missing ones in parallel
for f in $IOS_SYSTEM_FRAMEWORKS; do
    zip="$WORK/$IOS_SYSTEM_VERSION-$f.xcframework.zip"
    if [ ! -f "$zip" ]; then
        { curl -fsSL -o "$zip.part" "$RELEASES/$f.xcframework.zip" &&
            mv "$zip.part" "$zip"; } &
    fi
done
wait    # a failed download shows up as a missing zip below
for f in $IOS_SYSTEM_FRAMEWORKS; do
    rm -rf "$FW/$f.xcframework"
    unzip -q "$WORK/$IOS_SYSTEM_VERSION-$f.xcframework.zip" -d "$FW"
    echo "   $f.xcframework"
done
curl -fsSL -o "$ROOT/Resources/commandDictionary.plist" \
    "$RELEASES/commandDictionary.plist"

echo "== python $PYTHON_VERSION"
PYTHON_STAMP="$PYTHON_SHA256 trim-1"    # raise after changing what is removed
if [ "$(cat "$FW/Python.xcframework/stamp" 2>/dev/null)" = "$PYTHON_STAMP" ]; then
    echo "   Python.xcframework (up to date)"
else
    tgz="$WORK/python-$PYTHON_VERSION-iOS.tar.gz"
    [ -f "$tgz" ] || { curl -fsSL -o "$tgz.part" \
        "https://www.python.org/ftp/python/$PYTHON_VERSION/python-$PYTHON_VERSION-iOS-XCframework.tar.gz" &&
        mv "$tgz.part" "$tgz"; }
    echo "$PYTHON_SHA256  $tgz" | shasum -a 256 -c - >/dev/null || {
        echo "wrong checksum: $tgz" >&2
        exit 1
    }
    rm -rf "$WORK/python" "$FW/Python.xcframework"
    mkdir "$WORK/python"
    tar xzf "$tgz" -C "$WORK/python" Python.xcframework
    # leave out what is no use in iVim: python's own tests (most of its size),
    # Tk programs, pip's installer, and compiled modules, which don't survive
    # packaging (VimAppDelegate.swift sets a cache folder for them)
    (
        cd "$WORK/python/Python.xcframework"
        find . -type d -name __pycache__ -prune -exec rm -rf {} +
        find . -name '_test*.so' -o -name '_ctypes_test*.so' \
            -o -name '_xxtest*.so' -o -name 'xx*.so' | xargs rm -f
        cd lib/python3.*
        rm -rf test idlelib tkinter turtledemo turtle.py ensurepip
    )
    echo "$PYTHON_STAMP" > "$WORK/python/Python.xcframework/stamp"
    mv "$WORK/python/Python.xcframework" "$FW/"
    rm -rf "$WORK/python"
    echo "   Python.xcframework"
fi

echo "== ivish $IVISH_COMMIT"
PATCH="$ROOT/scripts/ivish-upstream-ios_system.patch"
STAMP="$IVISH_COMMIT $(shasum "$PATCH" | cut -d' ' -f1)"
if [ -d "$FW/ivish.xcframework" ] &&
    [ "$(cat "$WORK/ivish.stamp" 2>/dev/null)" = "$STAMP" ]; then
    echo "   ivish.xcframework (up to date)"
    echo "done: $FW"
    exit 0
fi
[ -d "$WORK/ivish" ] || git clone -q "$IVISH_REPO" "$WORK/ivish"
git -C "$WORK/ivish" checkout -q -f "$IVISH_COMMIT"
git -C "$WORK/ivish" apply "$PATCH"
# the ivish project expects ../frameworks/ios_system.xcframework
mkdir -p "$WORK/frameworks"
rm -rf "$WORK/frameworks/ios_system.xcframework"
ln -s "$FW/ios_system.xcframework" "$WORK/frameworks/"

args=""
for sdk in iphoneos iphonesimulator; do
    xcodebuild -quiet -project "$WORK/ivish/ivish.xcodeproj" \
        -scheme ivish -configuration Release -sdk "$sdk" \
        -derivedDataPath "$WORK/ivish-dd" \
        CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM= \
        IPHONEOS_DEPLOYMENT_TARGET=15.0 SKIP_INSTALL=NO \
        BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
        build
    args="$args -framework $WORK/ivish-dd/Build/Products/Release-$sdk/ivish.framework"
done
rm -rf "$FW/ivish.xcframework"
# shellcheck disable=SC2086
xcodebuild -create-xcframework $args -output "$FW/ivish.xcframework" >/dev/null
echo "$STAMP" > "$WORK/ivish.stamp"
echo "   ivish.xcframework"

echo "done: $FW"
