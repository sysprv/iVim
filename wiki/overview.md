---
updated: 2026-12-30
---
# Overview

Personal fork of [terrychou/iVim](https://github.com/terrychou/iVim) (vim 8.1
for iOS; last upstream commit 2020), updated to vim 9.2
([vim-upgrade](vim-upgrade.md)), at
[sysprv/iVim](https://github.com/sysprv/iVim), branch `ios27-keyboard-fix`.
Quick cleanup for the user's own use, done with an LLM; not a maintained
continuation. Why iVim rather than Blink Shell or a-Shell: its extended
keyboard and a real `gui_running` vim.

## Goal and status

The trigger: on iOS 27 the App Store iVim drew vim full-screen, with the
statusline and command line hidden behind the keyboard. Fixed and verified
on the user's iPhone (iOS 27). Since then, also working: `:terminal` with
ivish and external commands ([ios-system](ios-system.md), [ivish](ivish.md)),
`:q`, the cursor with `blinkon0`, `guifont` sizes, taps near the bottom
of the window (build 6). All fixes with root
causes: [fixes](fixes.md). Vim 9.2.1629 ([vim-upgrade](vim-upgrade.md))
passes the [smoke test](testing.md#smoke-test) and works on the phone, with
python and the new ios_system (direct install, 2026-12-30). TestFlight still
has build 6, with 9.2.1135. Open problems: [known-issues](known-issues.md).

## Identity and decisions

- Bundle id `io.github.sysprv.ivim` (+ `.share`), shown as "iVim Dev", URL
  scheme `ivimdev`, so it can sit next to the App Store iVim.
- Paid Apple developer account, team B9Y5MBFAT8 (the same id the free
  personal team had). App Store Connect app "iVim sysprv fork"; distributed
  to the user via TestFlight, internal testing only
  ([release-testflight](release-testflight.md)).
- Deliberately no App Group (so "Share with iVim" can't work) and no iCloud.
- Export compliance: `ITSAppUsesNonExemptEncryption = NO` (vim's file
  encryption declared exempt, the user's decision).
- Deployment target iOS 15 (ios_system needs 14, ivish is built for 15).
- Long-lived: the user plans to use iVim for years; nothing goes upstream
  and this fork is the only upstream. Plan: [seams](seams.md).
- Python: `:py3` only ([python](python.md)). Lua (never) and iplug: not
  wanted.

## Environment

Since 2026-12-30 a Mac on macOS 27.3 with Xcode 27.3 ([new-mac](new-mac.md));
before that macOS 15 with Xcode 26.0 and only iOS 26 simulators. The iPhone
runs iOS 27 ([build](build.md), [device](device.md), [testing](testing.md)). The
user's vim setup: [user-setup](user-setup.md).
