---
updated: 2026-12-30
---
# Setting up a new Mac

From a fresh clone to a running simulator build. Steps marked (user) need
the user's hands or credentials.

## 1. Look

    git status -sb && git fetch && git log -1 origin/ios27-keyboard-fix
    xcodebuild -version && xcodebuild -checkFirstLaunchStatus; echo $?
    xcrun simctl list runtimes
    security find-identity -v -p codesigning
    git config user.name; git config user.email

If `simctl` is missing, Xcode's components aren't installed yet:
`sudo xcodebuild -runFirstLaunch` (user).

## 2. Simulator build

    git remote add upstream https://github.com/terrychou/iVim.git
    git fetch upstream
    scripts/fetch-frameworks.sh           # Frameworks/, git-ignored
    xcodebuild -downloadPlatform iOS      # simulator runtime, 9 GB
    xcrun simctl create "iPhone 17 Pro Max" "iPhone 17 Pro Max"

The script and the download can run at the same time; create the simulator
after the download (the user's phone model; Xcode 27 has no 17 Pro or Pro
Max by default). Then build, install and launch as in
[build](build.md).

Done 2026-12-30 with Xcode 27.3 on macOS 27.3: ivish and iVim compile
as they are, but the iOS 27 SDK needs the scene lifecycle or the app
crashes at launch ([fixes](fixes.md)). `generic/platform=iOS Simulator` as the destination
builds iVim before the runtime is installed. Warnings about missing `.pcm`
files while ivish builds are harmless.

## 3. Commits, phone and TestFlight

- (user) Git name and email for commits.
- Push: over SSH if the key has access, else `brew install gh` and
  `gh auth login` (user) for the https push in `../CLAUDE.md`.
- (user) Apple account in Xcode > Settings > Accounts, team B9Y5MBFAT8;
  `-allowProvisioningUpdates` then takes care of signing.
- (user) Connect the iPhone and tap Trust; [device](device.md).
- [TestFlight](release-testflight.md) needs only the Apple account, not the
  phone.
