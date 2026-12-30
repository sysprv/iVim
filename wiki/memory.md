---
updated: 2026-12-30
---
# Memory use

iOS ends suspended apps when it needs memory. A smaller app has a better
chance of still being there, so what counts most is the footprint **in the
background**.

## Measured

Release build on the simulator (iPhone 17 Pro Max) with a copy of the user's
config, 2026-12-30, in MB:

| situation | before | now |
|---|---|---|
| started | 69 | 51 |
| a file of 20,000 lines open | 86 | 54 |
| after `:py3 import ssl, sqlite3, json` | 92 | 60 |
| terminal open too | 92 | 60 |
| then in the background | 80 | 33 |

Python costs about 6 MB, and nothing until it is first used.

On the phone, the logs iOS wrote when it ran short of memory (23 to 29
December, the version before) list iVim suspended with 82 to 85 MB, 12th to
25th largest of 425 to 887 processes. In none of them was iVim the one that
was ended. The version with the changes below is on the phone since
2026-12-30; look at newer logs there when iVim was ended.

## What was done

- The drawing buffer (`VimView.swift`) was a square with the screen's height
  as its side, 31 MB. Now it has the size of the window, 15 MB, and is made
  again after rotation.
- One second after going to the background (iOS has taken its picture for the
  app switcher by then) the buffer is dropped. `ivim_redraw_screen()` draws
  all again when returning, from what vim remembers of the screen.
- vim caches two work buffers in every regex it has used
  (`regexp_nfa.c`, upstream). Filetype detection uses hundreds, so opening a
  file cost up to 60 MB. iVim's patch shares one pair; same speed, measured
  with opening files, syntax highlighting and searching.

Tried and left out:

- Freeing the regex buffers after each use instead of sharing them: a patch of
  6 lines instead of 45, but searching and syntax highlighting took 3 to 7
  times as long.
- `malloc_zone_pressure_relief()` in the background: no difference, also not
  after closing a file of 300,000 changed lines. iOS's own allocator
  (`libmalloc`) marks freed memory as reclaimable by itself, and that doesn't
  count. Only tested on the simulator, which has the Mac's version of it.

## Measuring

`footprint -p <pid>` shows the total and what it is made of, `heap <pid>`
what is allocated. For who allocated it, start iVim with
`SIMCTL_CHILD_MallocStackLogging=lite` and use `malloc_history <pid>
-allBySize`. Use a release build. The logs on the phone:
`devicectl device info files --domain-type systemCrashLogs`, files
`JetsamEvent-*`; they list all running apps, so extract iVim only.
