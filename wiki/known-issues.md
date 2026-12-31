---
updated: 2026-12-31
---
# Known issues

- **Ctrl-C can't interrupt vim while it is busy** (a long loop, search or
  `:sleep`): `gui_mch_update()` in `gui_ios.m` is empty, so key presses are
  only seen afterwards (by reading, not tested). Running the event loop there
  isn't safe as is: touches, resizes and the background save call into vim
  directly and would do so in the middle of something else.
- **`cat` in a job shows its output only when it ends**: ios_system's version
  buffers it. `tail -f` doesn't.
- **Programs that need a tty / raw mode** (`less`, full-screen or
  REPL-style programs) don't work properly; **Ctrl-C** is imprecise. Both
  come from the ios_system APIs patched out of [ivish](ivish.md).
- **`system()` of a command with its own redirection** (e.g.
  `system('echo hi > f')`) runs it but gives E484 (see
  [fixes](fixes.md)).
- **ivish drops typeahead** sent while a command is running.
- **"Share with iVim"** shows in share sheets but can't work (no App
  Group, by choice).
- **`false`, `cut`, `ssh`, `curl` and other commands** aren't included; lua
  and iplug aren't wanted.
- **Downgrading from a vim 9.2 build to an 8.1 build** leaves junk files
  in `Library/ivim/scenes` (named like `_splitbelow = &splitbelow`): 9.2
  writes the auto-restore session as vim9script, and 8.1 reads
  `save_splitbelow = …` as `:save[as]`. Only when going back to an old
  build; harmless, delete the files.
- **`system('false')`** gives 127: `false` isn't an ios_system command
  (same on 8.1).
- **Commands started at the same instant** (e.g. two `job_start()` calls
  in a row) can get each other's or ios_system's default environment
  (then `ls` colours again): ios_system keeps one "next environment" slot
  and `ios_system()` blocks for the whole command, so iVim can't lock
  across store and copy. Seen in about 1 of 5 runs of a back-to-back test.

## Commands at the same time in different folders

Commands run as threads of one process and share its working directory. Twelve
`ls -la /` at once on the phone: half failed with "No such file or directory",
as `ls` changes folder while it reads. Fine: the same 12 in vim's own folder,
and `cat`, `wc` and `sort`; also anything one at a time.
