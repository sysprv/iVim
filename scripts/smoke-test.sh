#!/bin/bash
#
# Build iVim, run it on a simulator of its own and check the basics: vim's
# side (smoke-test.vim) and the app's (opening files, background, session
# restore, quitting).
#
# Usage: scripts/smoke-test.sh [--release | --asan | path/to/iVim.app]
#
# --release builds as for the phone, but for the simulator.  --asan builds with
# the Address Sanitizer, which ends iVim at the first bad memory access; its
# report is in the stderr log.  With an .app (built for the simulator) nothing
# is built.  Exit status is 0 when everything passed.
#
# A screenshot and complete logs go to build/smoke/ (or smoke-release/,
# smoke-asan/): what iVim wrote to stdout and stderr, by launch, and app.log,
# the system log.  Read them, also when everything passed.
#
# Each mode has a simulator of its own, so they can run at the same time.

set -u

BUNDLE=io.github.sysprv.ivim
SIM_NAME="iVim smoke test"
SIM_TYPE=${SIM_TYPE:-iPhone 17 Pro Max}

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(dirname "$HERE")
OUT="$ROOT/build/smoke"
APP=
BUILD_OPTIONS=()
CONFIGURATION=Debug
case ${1:-} in
--release) OUT="$OUT-release"; SIM_NAME="$SIM_NAME release"
    CONFIGURATION=Release; BUILD_OPTIONS=(ONLY_ACTIVE_ARCH=YES) ;;
--asan) OUT="$OUT-asan"; SIM_NAME="$SIM_NAME asan"
    BUILD_OPTIONS=(-enableAddressSanitizer YES) ;;
*) APP=${1:-} ;;
esac
FAILED=0
mkdir -p "$OUT"

die() { echo "smoke-test: $*" >&2; exit 2; }
ok() { echo "ok   $1"; }
fail() { echo "FAIL $1${2:+: $2}"; FAILED=1; }

# wait_for <seconds> <command...>: until the command succeeds
wait_for() {
    local end=$((SECONDS + $1)); shift
    until "$@"; do
        [ $SECONDS -lt $end ] || return 1
        sleep 0.2
    done
}

# -- build and boot, at the same time

SIM=$(xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
print(next((d["udid"] for ds in json.load(sys.stdin)["devices"].values()
            for d in ds if d["name"] == sys.argv[1]), ""))' "$SIM_NAME")
[ -n "$SIM" ] || SIM=$(xcrun simctl create "$SIM_NAME" "$SIM_TYPE" 2> /dev/null) ||
    die "can't create a simulator ($SIM_TYPE)"

# still booted only if an earlier run was cut short, maybe with iVim hanging
xcrun simctl shutdown "$SIM" 2> /dev/null
xcrun simctl bootstatus "$SIM" -b > "$OUT/boot.log" 2>&1 &
BOOT=$!
if [ -z "$APP" ]; then
    xcodebuild -project "$ROOT/iVim.xcodeproj" -scheme iVim \
        -configuration $CONFIGURATION -destination "id=$SIM" \
        -derivedDataPath "$OUT/dd" ${BUILD_OPTIONS[@]+"${BUILD_OPTIONS[@]}"} \
        build > "$OUT/build.log" 2>&1 || {
        grep -E 'error:' "$OUT/build.log" | sort -u | head -20
        die "build failed, see $OUT/build.log"
    }
    APP="$OUT/dd/Build/Products/$CONFIGURATION-iphonesimulator/iVim.app"
fi
[ -d "$APP" ] || die "no such app: $APP"
wait $BOOT || die "simulator doesn't boot, see $OUT/boot.log"
trap 'xcrun simctl terminate "$SIM" $BUNDLE 2>/dev/null
      xcrun simctl shutdown "$SIM" 2>/dev/null' EXIT

# -- a fresh install

touch "$OUT/start"
rm -f "$OUT"/std*.log
START=$(date '+%Y-%m-%d %H:%M:%S')
LAUNCHES=0
xcrun simctl spawn "$SIM" defaults write com.apple.keyboard.preferences \
    DidShowContinuousPathIntroduction -bool true
xcrun simctl uninstall "$SIM" $BUNDLE
xcrun simctl install "$SIM" "$APP" || die "can't install $APP"
DATA=$(xcrun simctl get_app_container "$SIM" $BUNDLE data) || die "no container"
DOCS="$DATA/Documents"
cp "$HERE/smoke-test.vim" "$DOCS/"
echo 'source ~/smoke-test.vim' > "$DOCS/.vimrc"
touch "$DOCS/smoke.run"
for f in one two three; do echo $f > "$DOCS/$f.txt"; done

launch() {
    LAUNCHES=$((LAUNCHES + 1))
    PID=$(xcrun simctl launch --stdout="$OUT/stdout$LAUNCHES.log" \
        --stderr="$OUT/stderr$LAUNCHES.log" "$SIM" $BUNDLE 2>&1 | sed 's/.*: //')
}
background() { xcrun simctl launch "$SIM" com.apple.Preferences > /dev/null; }
open_file() { xcrun simctl openurl "$SIM" "file://$DOCS/$1"; }
running() { kill -0 "$PID" 2> /dev/null; }
gone() { ! running; }
state() { cat "$DOCS/smoke.state" 2> /dev/null; }

# state_is <pattern>: what vim says about itself: pid|current file|buffers
state_is() { [[ "$(state)" == $1 ]]; }

# check_state <name> <pattern>: vim gets there, going by a newly written state
check_state() {
    rm -f "$DOCS/smoke.state"
    if wait_for 15 state_is "$2"; then ok "$1"
    else fail "$1" "expected '$2', got '$(state)'"; fi
}

stop_in_background() {
    background
    wait_for 10 test -s "$DATA/Library/ivim/scenes/session.vim" ||
        fail "$1" "no session saved in the background"
    sleep 1    # let it finish saving
    xcrun simctl terminate "$SIM" $BUNDLE
}

# -- vim's own tests

launch
tests_done() { grep -qs '^done' "$DOCS/smoke.out" || gone; }
wait_for 60 tests_done
grep -s '^version' "$DOCS/smoke.out"
while read -r result name; do
    case $result in
    ok) ok "$name" ;;
    FAIL) fail "$name" ;;
    esac
done < <(cat "$DOCS/smoke.out" 2> /dev/null)
if gone; then
    fail "launch" "iVim isn't running any more"
elif ! grep -qs '^done' "$DOCS/smoke.out"; then
    fail "vim tests" "not finished after 60 s, see $OUT/hang.txt"
    sample "$PID" 2 -file "$OUT/hang.txt" > /dev/null 2>&1
    kill -9 "$PID"
fi
xcrun simctl io "$SIM" screenshot "$OUT/screen.png" > /dev/null 2>&1

# -- the app around vim

if running; then
    open_file one.txt
    check_state "open a file" "$PID|one.txt|*one.txt*"
    touch "$DOCS/smoke.quiet"
    wait_for 5 test ! -e "$DOCS/smoke.quiet"
    background
    wait_for 10 test -s "$DATA/Library/ivim/scenes/session.vim" ||
        fail "background" "no session saved"
    OLD=$PID
    launch
    sleep 2    # vim is still quiet: does it know that it has the focus?
    if grep -qx focus "$DOCS/smoke.focus"; then ok "focus"
    else fail "focus" "$(cat "$DOCS/smoke.focus" 2>&1)"; fi
    check_state "back from the background" "$OLD|one.txt|*one.txt*"
    open_file two.txt
    check_state "open a second file" "$OLD|two.txt|*one.txt,two.txt*"

    stop_in_background "session restore"
    launch
    check_state "session restore" "$PID|two.txt|*one.txt,two.txt*"

    stop_in_background "open a file at launch"
    open_file three.txt
    check_state "open a file at launch" "*|three.txt|*one.txt,two.txt,three.txt*"
    PID=$(state | cut -d'|' -f1)

    touch "$DOCS/smoke.quit"
    if [ -n "$PID" ] && wait_for 10 gone; then ok "quit"
    else fail "quit" "still running"; fi
fi

crash_reports() {
    find ~/Library/Logs/DiagnosticReports -name 'iVim-*.ips' \
        -newer "$OUT/start" -exec grep -l "$SIM" {} + 2> /dev/null | grep .
}
# the report comes a few seconds after a crash
if [ $FAILED = 1 ] && gone; then wait_for 10 crash_reports > /dev/null; fi
for r in $(crash_reports); do fail "crash" "$r"; done

xcrun simctl spawn "$SIM" log show --start "$START" --info --style compact \
    --predicate 'process == "iVim"' > "$OUT/app.log" 2>&1
echo "screenshot and logs: $OUT"
[ $FAILED = 0 ] && echo "all passed" || echo "FAILED"
exit $FAILED
