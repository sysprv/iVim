---
updated: 2026-12-31
---
# Hardening

Vim is old C code that opens files from anywhere, so iVim opts in to some of
Apple's Enhanced Security. None of it needs a higher deployment target.

## What is on

- **Memory tagging, soft mode** (`iVim/iVim.entitlements`): iOS reports use
  of freed memory and writes past the end, without stopping iVim. Needs an A19
  chip or later (iPhone 17); no effect elsewhere. Blocks of about 100 kB and
  more have no tag. `enable-pure-data` includes plain data, so vim's text.
- `no-guard-objects`: security version 2 turns guard objects on, which stop
  the app even in soft mode.
- **Stack variables start as zero**: `CLANG_ENABLE_STACK_ZERO_INIT`.

Strict mode, later: remove `.soft-mode` and `.no-guard-objects`. It works for
third-party apps since iOS 26.4.

## Reports

Named `iVim-<date>.ips`, with `isSimulated` 1 and `GUARD_EXC_MTE_SYNC_FAULT`:

    xcrun devicectl device info files --device <id> --domain-type systemCrashLogs
    xcrun devicectl device copy from --device <id> --domain-type systemCrashLogs \
      --source Retired/iVim-<date>.ips --destination <file>

`Retired/iVim-2026-12-31-205219.ips` is a deliberate error of our own.

## Checked (2026-12-31)

- On the phone, tags are there and the deliberate error was reported; none in
  the smoke test, 17 shell commands, 60 pipelines and parallel jobs.
- On the Mac (M5 Max) in strict mode, natively: vim's own test suite (6,726
  tests) and about 9,000 of python 3.15.3's, no memory errors. An ad-hoc
  signature with the entitlements is enough: `codesign -s - -f --entitlements`.
  A Mac build of `vim/` needs `ex_cmds.h` without the `FEAT_GUI_IOS` commands
  and then `make cmdidxs`, or it stops with E943.
- **Not in the simulator**: its `malloc` (iOS 27.3) hands out no tags, also
  with `simctl ... --checked-allocations`, although Apple says it works since
  26.4. The kernel does check tags there. Reason unknown.

## Not used

- Pointer authentication (`arm64e`): the bundled frameworks are `arm64` only.
  So don't set `ENABLE_ENHANCED_SECURITY`, which includes it.
- Typed allocation, `hardened-heap`: little gain, vim allocates through
  `lalloc()`.
- `dyld-ro`, `platform-restrictions-string`: not tried yet; they crash
  instead of reporting.
- `-fbounds-safety`: needs annotations all over vim's source.
