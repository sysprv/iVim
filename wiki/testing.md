---
updated: 2026-12-31
---
# Testing

## Smoke test

    scripts/smoke-test.sh [--release | --asan | iVim.app]

Run it before every commit that touches code, and after every upgrade. It
builds iVim (or takes a simulator build), installs it on a simulator of its
own ("iVim smoke test", created when missing) and prints ok/FAIL per check;
exit status 0 means all passed. About 50 s. Look at `screen.png` in
`build/smoke/` for layout problems, which it doesn't check, and read the
logs there, also when all passed: `stderr<n>.log` (by launch) and `app.log`.
When iVim hangs, `hang.txt` has the stacks of all threads.

The three modes use simulators of their own ("iVim smoke test", "… release",
"… asan"), so they can run at the same time.

`--release` (in `build/smoke-release/`) builds as for the phone: run it before
putting anything on the phone, and after changing project settings. It has
found bugs that debug builds hide.

`--asan` (in `build/smoke-asan/`) builds with the Address Sanitizer, which
stops at the first bad memory access in our code and prints both stacks in
stderr. Run it after changes in C or Objective-C. It doesn't see inside the
frameworks.

- `scripts/smoke-test.vim` runs inside iVim: features, `system()`, `:!`,
  jobs, `:terminal` with ivish, `:ictags`, guifont, files, runtime. Add new
  checks there: a `s:Name()` function plus its name in `s:tests`.
- `scripts/smoke-test.sh` checks the app around it: opening files (while
  running and at launch), background, focus afterwards, session restore,
  quitting, crashes. vim's timers and a blinking cursor repair a lost focus by
  themselves, so that check keeps vim quiet meanwhile.

On the phone, away from the user's files: copy a vimrc to `tmp/` that sources
`$VIM/vimrc`, sets `$HOME` to a new folder in `tmp/` and sources
`smoke-test.vim`, and start iVim with it. The value must begin with a space.
Starting iVim with auto-restore off deletes a saved session, so look at the
user's setting first ([user-setup](user-setup.md)):

    xcrun devicectl device process launch --device <id> io.github.sysprv.ivim -- \
      -kUDAutoRestoreEnable NO -kUDLaunchArguments ' -u $HOME/../tmp/<vimrc> -U NONE -i NONE'

Not covered: the keyboard, taps. In logs, the garbled
"session:" names are normal: ios_system prints iVim's context pointer.

## Scripted tests inside vim

For anything beyond the smoke test. Don't drive the simulator with osascript/System Events keystrokes: the
Mac's Norwegian layout and simulator shortcuts garble them (lost `:`,
dropped spaces, the app sent to the home screen). Instead:

1. Write a vim script to the app's `Documents/` (simulator:
   `xcrun simctl get_app_container "iPhone 17 Pro Max" io.github.sysprv.ivim data`).
2. Append a guarded `source` of it to `Documents/.vimrc`, keep a backup of
   the original `.vimrc`.
3. Drive the test with `timer_start()` (start after ~3–4 s: iVim restores
   the last session after startup and replaces the window), `system()`,
   `term_start()`, `term_sendkeys()` (one command per step: ivish drops
   typeahead while a command runs), `term_getline()`, `term_getstatus()`.
4. Write results with `writefile(..., 'a')` to a file in Documents and read
   it from the Mac.
5. Restore `.vimrc`, delete the test files. Clear
   `Library/ivim/scenes/` (auto-restore session) when a test leaves windows
   behind, or the next launch restores them.

Vim is 9.2 ([vim-upgrade](vim-upgrade.md)); when a test must also run on
an old 8.1 build, avoid 9.x-only syntax and options (`silent! set`, source
vim9script files behind `has('vim9script')`). Wrap steps in try/catch (an error
silently aborts a timer callback); `term_getjob()` of a finished terminal
is null. On the device, copy the script there only with the user's OK and
per [device](device.md).

## Taps (XCUITest)

For touch input, a temporary test in `iVimUITests` works:
`xcodebuild test ... -only-testing:iVimUITests/iVimUITests/<test>` with
`win.coordinate(withNormalizedOffset: .zero).withOffset(...).tap()`.
`app.keyboards.element.frame` excludes the extended bar (~100 pt above
it), so tap above that. XCTest closes the app at the end: take screenshots
from the test (`XCUIScreen.main.screenshot()`, written to a Mac path).
Each run reinstalls the app, which moves the data container (files move
along; get the path again).

## Diagnosing

- For hangs and deadlocks, all threads at once:
  `lldb -p <pid> -o "thread backtrace all" -o detach -o quit`.
- `sample <pid> 1` shows where a hang is (find the pid with
  `pgrep -f "iVim.app/iVim"`); CPU at 0 % means waiting, ~100 % a loop.
- `xcrun simctl spawn <sim> log show --last 2m --predicate 'process ==
  "iVim"'` includes ios_system's own logging ("Starting command", "command
  not found", cleanup).
- Temporary `NSLog("IVIMDBG ...")` lines plus that log command worked well
  for tracing input; remove them afterwards.
- `nm .../iVim.debug.dylib | grep` shows which symbols are defined or
  imported (e.g. whether stubs or ios_system's functions are used).

## Simulator settings

- Keep I/O > Keyboard > Connect Hardware Keyboard **on**: off drops Mac
  keystrokes entirely. Cmd-K toggles the software keyboard.
- The simulator's region is `en_US@rg=nozzzz` (Norway), like the user's
  phone; it matters for locale bugs ([guifont](fixes.md#guifont-sizes)).
- Set `com.apple.keyboard.preferences DidShowContinuousPathIntroduction`
  to true to skip the keyboard tutorial overlay.
- The user's config: run its `INSTALL` with `HOME` pointed at the app's
  Documents, then delete `.gvimrc`, which the phone doesn't have
  ([user-setup](user-setup.md)).
