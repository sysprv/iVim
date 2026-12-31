# Wiki index

LLM-maintained knowledge base for this fork; conventions are in
`../CLAUDE.md`. Read this index first, then the pages.

## Project

- [overview](overview.md) — what the fork is, status, identity and decisions
- [known-issues](known-issues.md) — open problems and accepted limitations
- [fixes](fixes.md) — every change vs. upstream with symptom and root cause

## Working on it

- [new-mac](new-mac.md) — from a fresh clone to a running simulator build
- [build](build.md) — fetch-frameworks.sh, simulator/device builds, project quirks
- [testing](testing.md) — smoke test, scripted vim tests, diagnosing hangs, simulator settings
- [device](device.md) — devicectl install/launch, file-copy pitfalls
- [security](security.md) — memory tagging and other hardening, reports, what was
  checked
- [release-testflight](release-testflight.md) — archive, upload, build numbers

## Internals

- [seams](seams.md) — where our code meets the upstream projects: review and plan
- [ios-system](ios-system.md) — one-process model, upstream differences
- [ivish](ivish.md) — the shell, the patch, how iVim talks to it
- [memory](memory.md) — what iVim uses, what was done about it, how to measure
- [python](python.md) — `:py3`: how it is built in, limits, updating
- [vim-upgrade](vim-upgrade.md) — vim 9.2 in `vim/`, iVim's patches to it, how to upgrade

## People and sources

- [user-setup](user-setup.md) — the user's vim config and environment
- [sources](sources.md) — upstream repos and other raw sources
- [log](log.md) — chronological record of wiki changes
