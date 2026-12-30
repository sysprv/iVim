---
updated: 2026-12-30
---
# Build

## Frameworks

    scripts/fetch-frameworks.sh

Required before the first build: the project references the frameworks and
Xcode refuses to build without them (there is no "lite" build any more). It
downloads [python](python.md) and builds [ios_system](ios-system.md)
(ios_system, files, shell, text, tar, awk) and [ivish](ivish.md) from pinned
commits, ivish with `scripts/ivish-upstream-ios_system.patch`, all with debug
symbols, into `Frameworks/`; it also copies ios_system's
`commandDictionary.plist` to `Resources/` (both git-ignored). Sources and logs
are in `build/deps`. About 70 s; what is up to date isn't built again (stamp
files: commit, patch, Xcode version). After changing the patch, re-run
it, then rebuild iVim.

## Simulator

    xcodebuild -project iVim.xcodeproj -scheme iVim -configuration Debug \
      -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' \
      -derivedDataPath <dir> build
    xcrun simctl install "iPhone 17 Pro Max" <dir>/Build/Products/Debug-iphonesimulator/iVim.app
    xcrun simctl launch "iPhone 17 Pro Max" io.github.sysprv.ivim

`simctl` runs the simulator without a window; to see it, open Device Hub
(Xcode 27's replacement for Simulator.app):
`open /Applications/Xcode.app/Contents/Applications/DeviceHub.app`.
Reinstalling moves the app's data
container; get the path again with `xcrun simctl get_app_container <sim>
io.github.sysprv.ivim data`.

## iPhone

    xcodebuild ... -destination 'id=<udid>' -allowProvisioningUpdates build

then install and launch with devicectl, see [device](device.md).
Distribution: [release-testflight](release-testflight.md).

## Project notes

- Warnings: our own code builds without any, and they are errors (Swift:
  project settings; `gui_ios.m`, `ios_term.m`, `scenes_keeper.m`,
  `ctags_ios.m`: `-Werror` as a per-file flag, needed for new files too).
  Deprecations stay warnings, so that a new Xcode doesn't break the build:
  fix them when they appear. Upstream files (vim, ctags) are built with `-w`;
  undeclared functions and wrong pointer types are still errors there, which
  protects our patches. "Metadata extraction skipped" is from an Xcode tool,
  harmless.
- `ENABLE_CODE_COVERAGE = NO` on the iVim target: Xcode 26 enables coverage
  for Debug, and the app then writes `default.profraw` into its Documents
  folder (visible in Files).
- The project's `vim` group and the vim files in the iVim target are
  generated from `vim/src/Makefile` by `scripts/xcode-vim-sources.py`; don't
  edit them in Xcode. Skipped and extra files and per-file flags are set there.
  libvterm's `screen.c`/`mouse.c` share names with vim's; Xcode handles it.
  `xdiff/xpatience.c` has a per-file `-fno-modules` ([vim-upgrade](vim-upgrade.md)).
- `iVim/include/gui_ios.pro` hides a BOOL/block prototype from plain C
  files with `#ifdef __OBJC__`.
- Xcode dependency tracking doesn't notice changes in `__has_include`
  results: clean-build after adding or removing frameworks.
- Xcode re-sorts build settings and writes `xcuserdata/` (ignored) when the
  user opens the project; that's noise, not a change.
