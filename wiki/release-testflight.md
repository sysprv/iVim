---
updated: 2026-12-30
---
# Release via TestFlight

App Store Connect app "iVim sysprv fork", bundle id `io.github.sysprv.ivim`,
team B9Y5MBFAT8 (see [overview](overview.md)). Version 2.15.

## Steps

1. Raise `CURRENT_PROJECT_VERSION` in `iVim.xcodeproj/project.pbxproj`
   (all four entries: app and share extension, Debug and Release must
   match). Each upload needs a higher build number.
2. Archive:

       xcodebuild -project iVim.xcodeproj -scheme iVim -configuration Release \
         -destination 'generic/platform=iOS' -archivePath <dir>/iVim.xcarchive \
         -allowProvisioningUpdates archive

3. Upload:

       xcodebuild -exportArchive -archivePath <dir>/iVim.xcarchive \
         -exportOptionsPlist <opts> -exportPath <dir>/upload -allowProvisioningUpdates

   `<opts>`: plist with `method` = `app-store-connect`, `destination` =
   `upload` (or `export` to write an .ipa), `teamID` = B9Y5MBFAT8,
   `signingStyle` = `automatic`, `manageAppVersionAndBuildNumber` = false.
   With `export` first, signing problems show up before anything is uploaded.
4. Processing takes 5–30 min; the user adds the build to the internal
   testing group if it isn't added automatically, and installs from the
   TestFlight app. TestFlight builds last 90 days.

## Notes

- Signing uses a cloud-managed Apple Distribution certificate (nothing in
  the local keychain); that's normal.
- "Upload Symbols Failed … did not include a dSYM", about 50 times for
  python's frameworks: harmless (only crash symbolication; python.org's build
  has none). Ours have them.
- **Which install lasts longer:** a TestFlight build stops working 90 days
  after the upload. A direct install ([device](device.md)) lasts as long as
  its profile: a year with the paid account (a week with a free one), and
  needs Developer Mode on the phone. Installing one replaces the other and keeps the
  files. TestFlight may update by itself (a switch per app in TestFlight).
- App Store Connect raises the minimum SDK every spring; build 7 was made
  with Xcode 27.3.
- The share extension is still built and shows in share sheets but can't
  work without an App Group; removing it is an open option.

## History

- Build 1: first upload. Build 2: [guifont fix](fixes.md#guifont-sizes),
  verified on the phone.
- Build 3 (2026-09-28): vim 9.2.1135
  ([vim-upgrade](vim-upgrade.md)); verified on the phone.
- Build 4 (2026-09-28): the simplify pass on the vim 9.2 patches;
  verified on the phone.
- Build 5 (2026-09-28): commands get vim's child environment (no `ls`
  colour codes in `:!`); verified on the phone.
- Build 6 (2026-10-06): no keyboard reset on taps
  ([fix](fixes.md#taps-near-the-bottom-land-30-lines-too-high)); verified
  on the phone.
- Build 7 (2026-12-30): vim 9.2.1629, python 3.15.3, ios_system from source,
  undotree, less memory and many fixes ([log](log.md)). The same code was
  confirmed on the phone as a direct install. Expires around 2027-03-30.
