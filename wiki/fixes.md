---
updated: 2026-12-31
---
# Fixes: symptoms and root causes

Everything changed relative to upstream iVim, with the reasoning. Code is
in the three squashed commits on `ios27-keyboard-fix` plus later ones.

## Keyboard layout (the original bug)

- Symptom (iOS 27, App Store iVim): vim full-screen, statusline and command
  line behind the keyboard.
- Cause: `VimViewController.tuneFrameAccordingToKeyboard` set the root
  view's frame height on keyboard notifications; newer iOS re-lays out the
  root view and undoes it.
- Fix: `VimMainView` pins the vim view's bottom to `keyboardLayoutGuide`
  (iOS 15+; includes the extended bar, the input accessory view, and the
  bottom safe area). Manual frame code removed.
- Note: the old code also works on the iOS 26 simulator; the bug only
  showed on iOS 27, verified fixed on the phone.

## Crash at launch when built with the iOS 27 SDK

- Symptom: "iVim quit unexpectedly" right after launch, before vim starts;
  EXC_BREAKPOINT in UIKit's
  `UIApplicationEvaluateRuntimeIssueForNoSceneLifecycleAdoption`. Builds
  made with Xcode 26 are not affected.
- Cause: apps linked against the iOS 27 SDK must use the UIScene
  lifecycle; iVim had only the application delegate one.
- Fix: scene manifest in `Info.plist` and `SceneDelegate` in
  `VimAppDelegate.swift`, which creates the window, sets
  `AppDelegate.window` (`gui_ios.m` reads it) and then starts vim.
- `sceneWillEnterForeground` also fires at launch, unlike the application
  callback, so it is ignored until the scene has been in the background.
  If iOS drops the scene and makes a new one, the old window is moved to
  it, since vim keeps drawing in it (not tested).
- Checked on the iOS 27.3 simulator: launch, `system()`, `:terminal`,
  background/foreground, session restore, opening files by URL while
  running and at launch. The user confirmed a direct install on the
  phone (2026-12-30); not in a TestFlight build yet.

## Taps near the bottom land ~30 lines too high

- Symptom: with the software keyboard up and the cursor near the end of a
  long file, a tap (cursor, visual mode) sometimes put the cursor about a
  keyboard's height of lines above the tapped line; the screen flickered
  on every tap.
- Cause: `click()` called `resetKeyboard()` (resign + become first
  responder) on every tap, to make the keyboard drop an IME composition or
  dictation (iVim's `inputDelegate` is a stub, so there is no gentler
  way). With the [keyboard layout guide](#keyboard-layout-the-original-bug)
  the brief hide resizes vim (37 → 70 → 68 → 37 lines on the iPhone 17 Pro
  simulator); growing near the end of the buffer moves the top line up
  ~30 lines. The click carries a screen row, so when vim handles it before
  the shrink back, the row maps to a line ~30 lines higher. A timing race;
  the simulator always won it.
- Fix: reset only while there is marked text or dictation.
- Reproduced with a UI test tapping via XCUITest ([testing](testing.md)).

## Cursor flicker with `blinkon0`

- Cause: vim calls `gui_mch_start_blink()` on every wait for input; iVim's
  Swift `VimCursorBlinker.startBlinking` lacked the other GUIs' check that
  no blink time is zero, so the cursor was mostly hidden and flashed.
- Fix: guard in `startBlinking` (as in `gui_gtk_x11.c`).

## Shell commands hung (`system()`, `:!`)

- `mch_call_shell_fork` only creates pipes when output is shown; for
  `system()` (temp file) `fd_toshell`/`fd_fromshell` were uninitialised, so
  `ios_term_run` failed to open streams and returned without an exit code;
  vim's waitpid loop never ended, and ios_system's fork lock stayed held
  (next `fork()` deadlocked).
- Fix: initialise the fds to -1 (`os_unix.c`); `ios_term_run` uses
  `/dev/null` for missing fds and records exit code 127 if streams still
  can't be opened.
- Leftover: `system('cmd > file')` runs but gives E484 (ios_system doesn't
  handle vim's `(cmd) > tmpfile` wrapping).

## `:terminal` / ivish

- ivish didn't compile, crashed on start, garbled input, and hung on exit:
  see [ivish](ivish.md) and [ios-system](ios-system.md). Causes:
  unpublished ios_system APIs, `ivish_context_t` layout, input mode chosen
  by `ios_progname()` (the app's name), session closing.

## `:q` froze the app

- Cause: upstream ios_system replaces `exit()` with `pthread_exit`; vim's
  final `exit(r)` in `mch_exit()` only ended the main thread.
- Fix: `ios_term_exit_process()` calls libSystem's `exit` (via `dlopen` /
  `dlsym`, falls back to `_Exit`).
- Still open: quitting with a running `:terminal` hangs
  ([known-issues](known-issues.md)).

## guifont sizes

- Symptom: `:set guifont=Menlo:h9.0` did nothing; the user's config
  (`Menlo:h10.0`) never applied, so the default font at 14 pt was used.
- Causes: sizes parsed with `NumberFormatter()` in the phone's region
  format (Norway: decimal comma, so `9.0` → nil; whole numbers worked);
  font names had to match exactly (`Menlo-Regular`).
- Fix (`VimFontsManager.swift`): parse with the `en_US_POSIX` locale; fall
  back to the first font whose name starts with the given one. Shipped in
  TestFlight build 2.

## Vim 9.2 upgrade

Vim 8.1.2110 → 9.2.1135 ([vim-upgrade](vim-upgrade.md)). Problems found
while porting, all checked on the simulator:

- **Black screen at start**: 9.2's new `+socketserver` (clientserver over a
  Unix socket) failed to listen, and its error waited for Enter before the
  GUI had drawn anything. Fix: no `FEAT_SOCKETSERVER` on iOS
  (`feature.h`), so no `+clientserver` either (8.1 didn't have it).
- **Timers silently gone** (`has('timers')` 0, `timer_start` unknown): on
  Darwin, 9.x only enables `+reltime`/`+timers` with
  `HAVE_DISPATCH_DISPATCH_H`. Fix: define it in `ios_prefix.h`; the
  macOS `timer_create()` emulation in `os_mac.h` is skipped on iOS (it
  lives in `os_macosx.m`, not built), so timeouts use `setitimer()`.
- **`E254: Cannot allocate color grey25`**: iVim's colour lookup fell back
  to `$VIMRUNTIME/rgb.txt`, which 9.x removed. Fix: `gui_mch_get_color()`
  calls vim's `gui_get_color_cmn()` (all X11 names via `v:colornames`),
  like the Win32 and Haiku GUIs. `DarkYellow` is now vim's `#8b8b00`
  instead of iVim's `#bbbb00`.
- **`system(['cmd', 'arg'])`** (new in 9.x) runs argv directly via its own
  `fork()`/`execvp()`, which would never finish under ios_system. Fix: on
  iOS, `mch_get_cmd_output_direct()` shell-escapes the list and runs it as
  a string command.
- `:terminal` line endings: 9.x converts lone NL to CR NL itself for
  `PART_ERR`; on iOS (no pty) this now applies to all parts, replacing
  iVim's `ios_term_translate_msg()` (which also doubled existing CRs).
- Compile fixes: `extend()` in `list.c` clashed with an enum constant from
  `MacTypes.h`, which `gui.h` pulled into every file via
  `<CoreText/CoreText.h>`; `gui.h` now only forward-declares `CTFontRef`
  (`gui_ios.pro` imports `<objc/objc.h>` for `BOOL`, which used to come
  along). `xdiff/xpatience.c`'s `struct entry` clashes with Darwin's
  `search.h` under clang modules; that file is built with `-fno-modules`.
  Removed `FEAT_TITLE`/`FEAT_MBYTE`
  guards in `gui_ios.m` (the latter had silently disabled the wide cursor
  over double-width characters since 8.1.0733); new
  `gui_mch_get_scrollbar_{x,y}padding()` stubs; API renames
  (`MODE_NORMAL`, `UPD_NOT_VALID`, `SOURCING_NAME`, extra args to
  `trans_special`, `close_buffer`, `buf_reload`); macOS task QoS call
  skipped on iOS.
- Lua support dropped from `ios_prefix.h` (not wanted, never shipped).

## Command environment (`:!ls` colour codes)

- Symptom: `:!ls` showed ANSI colour escapes; jobs and `:terminal` never
  got vim's child environment (`TERM`, `COLUMNS`/`LINES`, `VIM_TERMINAL`,
  the `env` option of `job_start()`/`term_start()`). Same on 8.1.
- Cause: ios_system gives each command its own environment, copied from
  the command started last (`current_pid` in `libc_replacement.c`), not
  from `environ`; iVim only did `setenv()`. And ios_system sets
  `CLICOLOR=1` app-wide while its `ls` takes vim's pipe for a tty.
- Fix (`ios_term.m`, `copy_command_environment()`): vim's own `setenv()`
  calls stay as upstream (the process environment must have them anyway:
  ivish is Swift and reads `COLUMNS` with libc `getenv()`; without it,
  `atoi(NULL)` kills ivish on its first command); a copy of `environ` is
  handed to `storeEnvironment()` right before the command starts, with
  `TERM=dumb` (`:!`, `:r !`, jobs) without `CLICOLOR`. iVim's old settings
  cache (`ios_term_setenv()`) and its `os_unix.c` hunks are gone.
  `:terminal` keeps colours. `system()` still sees `TERM=xterm` (upstream
  sets no child environment there), but its output isn't a tty for ls.

## Stopping commands

- Symptoms: `job_stop(job, 'kill')`, wiping out a running terminal and
  `:qall!` with one ended iVim or hung; plain `job_stop()` did nothing; two
  commands at once in one folder could deadlock.
- Causes: ios_system's `kill()` is `pthread_kill()`, and SIGKILL acts on the
  whole process. Other signals never arrived, since commands inherit the
  blocked signals of dispatch queue threads. And v3.0.6 holds its process
  lock while a command waits for access to the current folder, which another
  command keeps for as long as it runs.
- Fixes: vim's `kill` is `ios_term_kill()` (`ios_term.m`), which cancels the
  command's thread, after a SIGURG that interrupts system calls that ignore
  cancelling (`kevent()` in `tail -f`; in this order, as cancelled threads
  get no signals). ivish has several threads, so it gets a hang-up instead:
  `ivish_hang_up()`, also when its input closes ([ivish](ivish.md)).
  The folder lock is fixed in the newer ios_system now used.
- Found on the way, with the Address Sanitizer: `gui_ios.m` read the 1-byte
  `ivim_post_done` as an `int`. By reading: the session lock in `ios_term.m`
  locked nothing, and session names were pointers to temporary strings.

## No output from commands during `:sleep`

- Symptom: a script that waits for a job or terminal with `:sleep` saw no
  output until it returned.
- Cause: output was only read from the event loop, which doesn't run then.
- Fix: vim's own polling, `channel_handle_events()`, as for the Win32 GUI
  (one condition in `getchar.c`). It replaced iVim's reading of what finished
  jobs left, so `job.c` is unmodified upstream again.

## `ctags` as a shell command

- Symptom: "command not found"; `:ictags` worked.
- Causes: registered as `SELF`, which ios_system looks up in itself. As
  `MAIN` it needs the function in the app's main binary (debug builds put
  code in a separate library) and exported (release builds hide it). And the
  port only had output and `exit()` handling for `:ictags`.
- Fix: the settings in [ios-system](ios-system.md), and `run_ctags()` in
  `ctags58/ctags_ios.m`, shared by both ways and one at a time.

## Commands with a full path

- Symptom: `system('/usr/bin/diff …')` gave 127 although
  `executable('/usr/bin/diff')` is 1; undotree's diff panel stayed empty.
- Cause: ios_system looks commands up by exactly what was typed;
  `ios_executable()` ignores the folder.
- Fix: `fetch-frameworks.sh` adds `/bin/` and `/usr/bin/` names for every
  command to `commandDictionary.plist`.

## Black screen after an error at startup

- Symptom: with an error in a `VimEnter` autocommand (such as sourcing a
  missing `Session.vim`) iVim started with an empty screen; Enter helped.
- Cause: the hit-enter prompt was drawn at the bottom of the full screen,
  then the keyboard covered it. Vim postpones resizing at that prompt.
- Fix: `ivim_resize_shell()` in `gui_ios.m` resizes at once and shows the
  prompt again. It also redraws the more and confirm prompts, which vim
  leaves to the GUI.

## Command line behind the extended bar after `:idocuments`

- Symptom: after closing the document picker vim's window was a few lines
  taller, with the command line behind the extended keyboard bar.
- Cause: iVim hid the bar while the picker was open, since it covered the
  picker, and showed it again afterwards. When the bar comes back while the
  keyboard does too, `keyboardLayoutGuide` leaves it out.
- Fix: nothing is hidden any more. The bar covered the picker because iOS
  looks for an `inputAccessoryView` up the responder chain and found iVim's;
  `VimDocumentPicker` now says it has none.

## Hollow cursor after switching apps

- Symptom: coming back from another app, the cursor was only an outline until
  the next tap or key, and vim got no `FocusGained`.
- Cause: with the scene lifecycle, `sceneDidBecomeActive` resumes the focus,
  but `isInFocus()` asked for the application's state, which is still
  `.inactive` in that callback; the scene's is `.foregroundActive` already.
- Fix: `isInFocus()` looks at the scene's `activationState`. Checked with ten
  switches on the simulator and by the user on the phone; the smoke test has a
  check for it.

## Questions answered by themselves

- Symptom: `confirm()` and vim's own questions returned "button 4" without
  asking, unless `guioptions` had `c` (the user's has).
- Cause: `gui_mch_dialog()` was a stub returning 4.
- Fix: no `FEAT_GUI_DIALOG` on iOS, so vim asks in the command line.
- Related: every swap file's process counted as "still running", since
  `kill(pid, 0)` always succeeded. So vim never removed unchanged leftover
  swap files by itself. `ios_term_kill()` now answers that.

## Smaller

- Two columns were lost with side-by-side windows: `guioptions` `L` keeps
  room for a scrollbar, which iVim doesn't have. Off in `iVim/vimrc`.

- Personal bundle ids, team, URL scheme, display name; entitlements for App
  Group/iCloud removed ([overview](overview.md)).
- Code coverage off, BOOL prototype ([build](build.md)).
- Deployment target 10 → 15, which allowed dropping the pre-iOS 15 code.
