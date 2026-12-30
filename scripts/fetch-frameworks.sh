#!/bin/sh
#
# Fetch and build the frameworks for iVim's external commands, :terminal
# and the ivish shell, into Frameworks/ (not committed):
#
# - ios_system and its command frameworks, built from
#   https://github.com/holzschu/ios_system
# - ivish, built from https://github.com/terrychou/ivish with
#   ivish-upstream-ios_system.patch applied (the original was built
#   against an unpublished, modified ios_system)
# - python's official iOS build, for :py3
#
# iVim doesn't build without them. What is up to date isn't built again.
#
# Needs: Xcode, git, curl.  Usage: scripts/fetch-frameworks.sh

set -eu

IOS_SYSTEM_REPO=https://github.com/holzschu/ios_system.git
# main branch, 2026-12-23: v3.0.6 deadlocks with two commands in one folder
IOS_SYSTEM_COMMIT=0160b317801c2154c1443ea5169b5a8b9acd3b89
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
XCODE=$(xcodebuild -version | tr '\n' ' ')

mkdir -p "$FW" "$WORK" "$ROOT/Resources"

# checkout <repo> <commit> <dir>: a clean checkout with submodules
checkout() {
    [ -d "$3" ] || git clone -q "$1" "$3"
    git -C "$3" cat-file -e "$2^{commit}" 2>/dev/null ||
        git -C "$3" fetch -q origin
    git -C "$3" checkout -q -f "$2"
    git -C "$3" -c url.https://github.com/.insteadOf=git@github.com: \
        submodule update -q --init --depth 1
}

# build <project> <scheme> <derived data> [setting...]: an xcframework for
# devices and the simulator, with debug symbols, in $FW
build() {
    project=$1 scheme=$2 dd=$3
    shift 3
    set -- "$@" CODE_SIGNING_ALLOWED=NO DEVELOPMENT_TEAM= \
        IPHONEOS_DEPLOYMENT_TARGET=15.0 SKIP_INSTALL=NO \
        DEBUG_INFORMATION_FORMAT=dwarf-with-dsym
    log="$WORK/$scheme.log"
    : > "$log"
    for sdk in iphoneos iphonesimulator; do
        xcodebuild -quiet -project "$project" -scheme "$scheme" \
            -configuration Release -sdk "$sdk" -derivedDataPath "$dd" \
            "$@" build >> "$log" 2>&1 || {
            grep ' error:' "$log" | sort -u >&2
            echo "can't build $scheme, see $log" >&2
            exit 1
        }
    done
    rm -rf "$FW/$scheme.xcframework"
    products="$dd/Build/Products"
    xcodebuild -create-xcframework \
        -framework "$products/Release-iphoneos/$scheme.framework" \
        -debug-symbols "$products/Release-iphoneos/$scheme.framework.dSYM" \
        -framework "$products/Release-iphonesimulator/$scheme.framework" \
        -debug-symbols "$products/Release-iphonesimulator/$scheme.framework.dSYM" \
        -output "$FW/$scheme.xcframework" >/dev/null
    echo "   $scheme.xcframework"
}

echo "== ios_system $IOS_SYSTEM_COMMIT"
IOS_SYSTEM_STAMP="$IOS_SYSTEM_COMMIT $XCODE"
if [ "$(cat "$WORK/ios_system.stamp" 2>/dev/null)" = "$IOS_SYSTEM_STAMP" ]; then
    echo "   up to date"
else
    rm -f "$WORK/ios_system.stamp"
    checkout "$IOS_SYSTEM_REPO" "$IOS_SYSTEM_COMMIT" "$WORK/ios_system"
    for f in $IOS_SYSTEM_FRAMEWORKS; do
        build "$WORK/ios_system/ios_system.xcodeproj" "$f" "$WORK/ios_system-dd"
    done
    echo "$IOS_SYSTEM_STAMP" > "$WORK/ios_system.stamp"
fi
# the list of commands; ios_system only finds "/usr/bin/diff" (which
# executable() says exists) when it is listed like that
/usr/bin/python3 - "$WORK/ios_system/Resources/commandDictionary.plist" \
    "$ROOT/Resources/commandDictionary.plist" <<'EOF'
import plistlib, sys
with open(sys.argv[1], "rb") as f:
    commands = plistlib.load(f)
for name, entry in list(commands.items()):
    for folder in ("/bin/", "/usr/bin/"):
        commands[folder + name] = entry
with open(sys.argv[2], "wb") as f:
    plistlib.dump(commands, f)
EOF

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
IVISH_STAMP="$IVISH_COMMIT $(shasum "$PATCH" | cut -d' ' -f1) $IOS_SYSTEM_STAMP"
if [ "$(cat "$WORK/ivish.stamp" 2>/dev/null)" = "$IVISH_STAMP" ]; then
    echo "   up to date"
else
    rm -f "$WORK/ivish.stamp"
    checkout "$IVISH_REPO" "$IVISH_COMMIT" "$WORK/ivish"
    git -C "$WORK/ivish" apply --whitespace=nowarn "$PATCH"
    # the ivish project expects ../frameworks/ios_system.xcframework
    mkdir -p "$WORK/frameworks"
    rm -rf "$WORK/frameworks/ios_system.xcframework"
    ln -s "$FW/ios_system.xcframework" "$WORK/frameworks/"
    build "$WORK/ivish/ivish.xcodeproj" ivish "$WORK/ivish-dd" \
        BUILD_LIBRARY_FOR_DISTRIBUTION=YES
    echo "$IVISH_STAMP" > "$WORK/ivish.stamp"
fi

echo "done: $FW"
