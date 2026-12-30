---
updated: 2026-12-30
---
# Seams: our code vs. the upstream projects

Review of 2026-12-30. Goals: repeatable updates to recent vim and libraries,
and python3 in iVim. The fork is long-lived and its own only upstream, so
patches should be cheap to replay, not acceptable to anyone else.

## Findings

| Seam | State | Main weakness |
|---|---|---|
| vim ← our patch | good | 37 of 81 hunks are in `os_unix.c`; iVim's own files live inside `vim/` |
| our code → vim internals | wide | `gui_ios.m`, `scenes_keeper.m`, `ios_term.m` use vim's structs directly; API renames break them at compile time |
| Xcode project ↔ vim's file list | weak | ~3,450 file references kept by hand; vim's flags apply to iVim's code too |
| [ios_system](ios-system.md) | narrow | only `ios_term.m`, `os_unix.c`, `VimAppDelegate.swift`; old hand-edited copy of `ios_error.h` |
| [ivish](ivish.md) | orphaned | patch against someone else's repo, idle since 2023; no licence file |
| python | dead code | 3.7.1 headers, paths and framework names; the library was never included |
| tests | none | `iVimTests` is Xcode's empty template |

### vim

`vim/` differs from the pristine `v9.2.1135` in 20 files under `src/` (433
lines added, 49 removed), the help index and tags, plus our own files. The
changes match the list in [vim-upgrade](vim-upgrade.md).

Upgrade rehearsal to **v9.2.1629** in a scratch copy: one conflict
(`runtime/doc/index.txt`), no source conflicts. The project's file list
needed fixing (`sixel.c`, `kitty.c` renamed to `image_*.c`; `image.c` new).
Then it built and ran on the iOS 27.3 simulator. Only startup, `system()`
and python were tried.

### ios_system

v3.0.6 is still the newest release with binaries: v3.0.7 changes only
`Package.swift` and has no downloads. Upstream's main branch is 268 commits
further, with calls that could replace some of our workarounds
(`ios_pidStatus()`, `ios_setCommandTTY()`, `ios_interruptpid()`), but it is
unreleased and also redirects `getopt`. Wait for a release.

Our `ios_error.h` differs from the v3.0.6 one in 43 lines. The newer header
also redirects `getenv`, `setenv` and `signal`, so replacing it would change
what `os_unix.c` does.

Found by reading `ios_term.m`, not reproduced:

- `switch_to_session_for_pid_safely()` locks on `currentSessionID`, which
  starts as nil (no lock at all) and is replaced inside the lock. It doesn't
  protect session switching; may be part of the concurrent-command problems
  in [known-issues](known-issues.md).
- `ios_term_waitpid()` spins without sleeping in a blocking wait, and tests
  `options && WNOHANG` (should be `&`).

### python

Spike in the same scratch copy: python.org's official iOS package (3.15.3,
minimum iOS 13) with vim's unmodified `if_python3.c`. Worked on the
simulator: `has('python3')`, `py3eval()`, the `vim` module, `json`, `math`,
`sqlite3`, `ssl`, `_hashlib`. `subprocess` doesn't: "ios does not support
processes".

- Changes needed: headers from the package instead of 3.7.1, and
  `DYNAMIC_PYTHON3_DLL` = `@rpath/Python.framework/Python`.
- iOS wants each binary module as its own framework; the package's
  `install_python` script does that (about 70 of them).
- The standard library is 239 MB on the simulator, 176 MB of it python's own
  tests, which can be left out.
- Not tried: the phone (signing), TestFlight.
- Scope (user, 2026-12-30): `:py3` inside vim only; no `python3` shell
  command, no pip packages.

## Status (keep this current)

Working order set by the user (2026-12-30): integrate first, then bugs. Per
step: change, `scripts/smoke-test.sh`, review the diff, update the wiki,
commit locally. No pushing; ask before anything goes to the phone.

- Done: steps 1 to 3.
- Next: step 4 with the newest vim (rehearsed with 9.2.1629), then step 5.
- After that, the bugs found by the smoke test ([known-issues](known-issues.md)),
  starting with the terminal wipe that kills iVim.

## Plan

1. **Smoke test script**: done, see [testing](testing.md#smoke-test).
   Everything below relies on it.
2. **Cut dead code**: done (Lua, python 3.7, 3,300 unused project entries,
   commands in the completion list that iVim doesn't have).
3. **Only upstream files in `vim/`**: done; it differs from upstream only in
   the 20 patched files in `src/` ([vim-upgrade](vim-upgrade.md)).
4. **`scripts/update-vim.sh <tag>`**: the three-way merge, regenerated files
   and the project's source list, plus a check that `vim/` differs from the
   pristine tag only in an allowed list of files. A script rather than a
   vendor branch, because squashing would lose the merge history. First use:
   the newest vim.
5. **python3**: pinned download with checksum in `fetch-frameworks.sh`, a
   build phase for the modules, standard library without tests.
6. **ivish and `ios_term.m`**: keep our own copy of ivish; fix the lock and
   the wait loop. Check the missing ivish licence first, since the repo is
   public.
7. **Stretch goal: the undotree plugin** (mbbill/undotree). It runs `diff`
   through the shell, so it also exercises the ios_system seam.
8. **Later, if upgrades start to hurt**: vim as its own library target, so
   its compiler flags don't cover iVim's code; replace the process functions
   in `os_unix.c` with our own versions in one file. The rehearsal had no
   conflicts there, and own versions would stop getting upstream's fixes.
