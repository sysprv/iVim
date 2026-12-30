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

Built from the main branch since, 268 commits after the last release, v3.0.6.
It has calls that could replace some of our workarounds (`ios_pidStatus()`,
`ios_setCommandTTY()`, `ios_interruptpid()`).

Our `ios_error.h` differs from the v3.0.6 one in 43 lines. The newer header
also redirects `getenv`, `setenv` and `signal`, so replacing it would change
what `os_unix.c` does.

Found by reading `ios_term.m`, not reproduced: `ios_term_waitpid()` spins without sleeping in a blocking wait, and tests
  `options && WNOHANG` (should be `&`).

### python

Included since: see [python](python.md). The spike that showed it works used
vim's `if_python3.c` unmodified, so this seam is only build setup.

## Status (keep this current)

Working order set by the user (2026-12-30): integrate first, then bugs. Per
step: change, `scripts/smoke-test.sh`, review the diff, update the wiki,
commit locally. No pushing; ask before anything goes to the phone.

- Done: steps 1 to 5, 7, 9 and 10, and the `ios_term.m` part of step 6 except
  the wait loop. Also stopping commands, `ctags`, output during `:sleep`,
  prompts and dialogs ([fixes](fixes.md)), and [less memory](memory.md).
- On the phone as a direct install (lasts until 2027-12-29), and on TestFlight
  as build 7 ([release-testflight](release-testflight.md)).
- **Paused** by the user on 2026-12-30, maybe for long. When picking it up:
  read [known-issues](known-issues.md); update vim, ios_system and python
  ([vim-upgrade](vim-upgrade.md), [ios-system](ios-system.md),
  [python](python.md)); run the [smoke test](testing.md#smoke-test) in its
  three modes.
- Open: Ctrl-C while vim is busy (step 11), vim as a target of its own (step
  8), ivish's licence before copying its source here (step 6).

## Plan

1. **Smoke test script**: done, see [testing](testing.md#smoke-test).
   Everything below relies on it.
2. **Cut dead code**: done (Lua, python 3.7, 3,300 unused project entries,
   commands in the completion list that iVim doesn't have).
3. **Only upstream files in `vim/`**: done; it differs from upstream only in
   the 20 patched files in `src/` ([vim-upgrade](vim-upgrade.md)).
4. **`scripts/update-vim.sh`**: done ([vim-upgrade](vim-upgrade.md)). A script
   rather than a vendor branch, because squashing would lose the merge
   history.
5. **python3**: done ([python](python.md)).
6. **ivish and `ios_term.m`**: keep our own copy of ivish; fix the lock and
   the wait loop. Check the missing ivish licence first, since the repo is
   public.
7. **The undotree plugin**: bundled, `:packadd undotree`.
8. **Later, if upgrades start to hurt**: vim as its own library target, so
   its compiler flags don't cover iVim's code; replace the process functions
   in `os_unix.c` with our own versions in one file. The rehearsal had no
   conflicts there, and own versions would stop getting upstream's fixes.
9. **ios_system from source**: done ([ios-system](ios-system.md)); the user's
   call, instead of waiting for a release.
10. **A build without warnings** in our own code (the user's wish; upstream's
   don't matter), warnings as errors: done ([build](build.md)).
11. **Parked: Ctrl-C while vim is busy** ([known-issues](known-issues.md)).
   Plan: run the event loop briefly in `gui_mch_update()`, a few times a
   second at most; set `got_int` when Ctrl-C comes in, as `gui_w32.c` does;
   and queue everything else that calls into vim (about 20 of 50 calls in the
   Swift code: `do_cmdline_cmd()`, resizing, the background save) until vim
   waits for input. The queue is the risky part. No vim patch needed. Test
   with an endless loop, rotation and app switches under `--asan`.
