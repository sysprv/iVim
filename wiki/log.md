# Wiki log

Append-only. Entry format: `## [YYYY-MM-DD] kind | title` (kinds: ingest,
query, lint, update). Last entries: `grep "^## \[" wiki/log.md | tail -5`.

## [2026-09-27] ingest | Initial wiki from CLAUDE.md and the first sessions

Created the wiki. Moved build/test/device/TestFlight/ios_system details out
of CLAUDE.md, and ingested the working sessions: the keyboard layout fix,
lite build and its removal, ios_system/ivish bring-up, exit, cursor blink,
guifont, devicectl mishaps, TestFlight builds 1–2. Pages: overview, build,
testing, device, release-testflight, ios-system, ivish, fixes,
known-issues, user-setup, sources.

## [2026-09-28] ingest | Vim 8.1.2110 → 9.2.1135

Rebased iVim's vim patches onto vim 9.2.1135 (branch `vim9-rebase`),
tested on the simulator against the 8.1 build as baseline. New page
vim-upgrade; fixes (vim 9.2 section), known-issues (downgrade junk files,
`false`), overview, sources, testing updated.

## [2026-09-28] update | TestFlight build 3

Uploaded build 3 (vim 9.2) from `vim9-rebase`; release-testflight history.

## [2026-09-28] update | Build 3 verified

User confirmed TestFlight build 3 (vim 9.2) works on the phone.

## [2026-09-28] update | Simplify pass on the vim 9.2 patches

One guard name (`FEAT_GUI_IOS`), smaller hunks (CoreText out of `gui.h`,
`-fno-modules` for xpatience.c instead of a rename, `setenv` macro,
redundant hunks dropped), dead `ios_term_translate_msg` removed. Same
`:version` features and test results as build 3. vim-upgrade, fixes,
build updated.

## [2026-09-28] update | vim9-rebase merged

Fast-forwarded `ios27-keyboard-fix` to `vim9-rebase` and deleted the
branch; overview, vim-upgrade, release-testflight updated.

## [2026-09-28] update | TestFlight build 4

Uploaded build 4 (simplified vim 9.2 patches); release-testflight history.

## [2026-09-28] update | Two nits from build 4

`:!ls` colour escapes traced to ios_system's per-command environment;
session scroll after restoring `Session.vim`. Both in known-issues.

## [2026-09-28] update | Command environment fixed

Commands now get vim's child environment via `storeEnvironment()`; no more
`ls` colour codes in `:!` output. fixes, ios-system, known-issues updated.

## [2026-09-28] update | Simplify pass on the command environment

Dropped iVim's settings cache: vim's upstream `setenv()` calls stay, and
`copy_command_environment()` hands `environ` to `storeEnvironment()`.
Found and documented the concurrent-start race. fixes, known-issues,
vim-upgrade updated.

## [2026-09-28] update | TestFlight build 5

Uploaded build 5 (command environment); build 4 marked verified.

## [2026-09-28] update | Build 5 verified

User confirmed build 5 works on the phone.

## [2026-09-28] update | End-of-session doc pass

README (vim 9.2, TestFlight), CLAUDE.md (pointer to vim-upgrade), fixes
formatting.

## [2026-10-06] update | Tap lands ~30 lines too high

Reproduced the cause in the simulator (keyboard reset on tap resizes vim
before the click is handled); fix in fixes.md, XCUITest taps in
testing.md; TestFlight build 6.

## [2026-10-06] query | Blank row above the statusline at EOF

Vim's `~` filler in a near-invisible colour, not an iVim bug; noted in
user-setup.md.

## [2026-10-06] update | Build 6 verified

User confirmed taps land correctly on the phone; overview status updated.

## [2026-10-07] update | Session.vim restore scroll explained

The last lines at the top after restoring a long file come from sourcing
`Session.vim` in the vimrc, before the GUI screen exists; sourcing it from
VimEnter restores the saved view. Moved from known-issues to user-setup.

## [2026-10-07] update | "user" instead of "owner"

Wiki and CLAUDE.md now call the person who uses and directs the fork the
user.

## [2026-12-30] update | New Mac

Moved to macOS 27.3 / Xcode 27.3 with an iOS 27.3 simulator (iPhone 17 Pro
Max, the user's model). Steps in the new page new-mac; overview, build,
testing, user-setup and CLAUDE.md updated.

## [2026-12-30] update | Scene lifecycle

Fixed the launch crash of builds made with the iOS 27 SDK; see fixes.

## [2026-12-30] query | Seams review

Compared `vim/` with the pristine tag, rehearsed the upgrade to 9.2.1629 and
tried python 3.15.3 in a scratch copy; findings and plan in the new page
seams. overview: long-lived fork, no Lua.

## [2026-12-30] update | Smoke test

`scripts/smoke-test.sh`, described in testing. Writing it turned up four bugs,
now in known-issues; the worst: killing a job or wiping a running terminal
kills iVim.

## [2026-12-30] update | Only upstream files in vim/

Lua and python 3.7 removed; iVim's GUI, headers and help pages moved to
`iVim/`; the project's vim file list is generated. build, ios-system,
vim-upgrade, seams (now with a status section) updated.

## [2026-12-30] update | vim 9.2.1629

Upgraded with the new `scripts/update-vim.sh`; vim-upgrade rewritten around
it.

## [2026-12-30] update | Python 3.15.3

`:py3` works, from python.org's iOS build; new page python. Tested with the
user's own config too (notes in user-setup). README, build, overview,
known-issues and seams updated.

## [2026-12-30] update | Stopping commands

Killing jobs and wiping terminals no longer ends or hangs iVim; deadlock
between two commands avoided. Smoke test: complete logs, `--asan`, stop and
wipe checks. fixes, known-issues, ivish, testing, seams updated.

## [2026-12-30] update | ios_system from source, release mode

ios_system is built from its main branch; `ctags` works as a command; binary
python modules load in release builds. The smoke test has a `--release` mode.
ios-system, build, fixes, known-issues, python, testing, seams updated.

## [2026-12-30] update | Verified on the phone

The user confirmed vim 9.2.1629, python and the new ios_system on the phone,
as a directly installed release build.

## [2026-12-30] update | No warnings in our code

Our own code builds without warnings and they are now errors; upstream files
are built quietly. build, seams, vim-upgrade, known-issues updated.

## [2026-12-30] update | Output during :sleep

Vim polls channels itself; smaller patch. fixes, known-issues, vim-upgrade,
testing, seams updated.

## [2026-12-30] update | undotree and startup prompts

undotree bundled; testing it led to fixes for commands with a full path,
prompts behind the keyboard, dialogs and swap files. fixes, sources,
user-setup, build, seams updated.

## [2026-12-30] update | Less memory

New page memory: a smaller drawing buffer, none in the background, shared
regex buffers. index, vim-upgrade, seams, testing updated.

## [2026-12-30] update | Extended bar and the document picker

The user confirmed the version with less memory use on the phone, and found
the command line behind the extended bar after `:idocuments`: fixed. fixes
and seams updated.

## [2026-12-30] update | TestFlight build 7, paused

Build 7 uploaded. release-testflight, overview and seams (status, what to do
first when returning) updated.

## [2026-12-31] update | The user's config: ga and nanoseconds

Both config bugs found on 2026-12-30 fixed in the vimrc repo, the unicode
lookup rewritten and mapped to `ga`. user-setup updated.

## [2026-12-31] update | The user's config: leftovers from iVim's vim 8.1

Tested sessions with the config on 9.2: folds and view come back. Fixed in the
config: loading `Session.vim` after iVim's own restore. user-setup, testing updated.

## [2026-12-31] update | Hollow cursor after switching apps

Reported from the phone, reproduced on the simulator, fixed. fixes updated.

## [2026-12-31] update | Memory tagging, tests on the phone

New page security. Tagging in soft mode, stack variables zeroed; tested on the
Mac and the phone. The first smoke test on the phone found two differences to
the simulator. known-issues, testing, user-setup, index updated.
