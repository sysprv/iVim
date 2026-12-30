---
updated: 2026-12-30
---
# Vim version and upgrading it

`vim/` holds vim **9.2.1629** plus iVim's patches in 20 files under `src/`;
everything else in it is unmodified upstream (upstream's dotfiles are left
out). Upstream iVim shipped 8.1.2110.

## Upgrading

    scripts/update-vim.sh          # the newest tag, or give one: v9.2.1700
    scripts/smoke-test.sh

The script does a three-way merge in a scratch repository
(`build/vim-update/repo`), regenerates `ex_cmdidxs.h` and the Xcode project's
source list, copies the result to `vim/` and checks that only the patched
files differ from upstream (`--check` does just that check). On conflicts it
stops and says what to do; continue with `--continue`.

Then look for what a clean merge hides. In the scratch repository,
`git diff <old tag> <new tag> -- src`, for:

- new `fork`/`exec`/`waitpid`/`kill`/`exit` calls: need the `ios_term_*`
  treatment ([ios-system](ios-system.md));
- new features in `feature.h` that need opting out (as `+socketserver` did);
- lists of `FEAT_GUI_*` platforms that iOS should be in.

"call to undeclared function" warnings in `build/smoke/build.log` matter: the
project doesn't treat them as errors ([build](build.md)).

History: 9.2.1135 (2026-09-28), 9.2.1629 (2026-12-30: no conflicts, nothing
to guard; image support stays off without pixman).

## The iVim patches in vim's sources

All fork hunks are guarded by `FEAT_GUI_IOS` (defined in `ios_prefix.h`);
grep for it. Keep it that way: one name, and keep hunks minimal.

| File | What |
|---|---|
| `os_unix.c` | the ios_system process model: fork runs both branches, `ios_term_*` hooks, no pty, `waitpid` → `ios_term_waitpid`, `mch_exit` → `ios_term_exit_process`, no shell wildcard expansion; see [ios-system](ios-system.md) |
| `channel.c`, `job.c` | register channels with the GUI; terminal input via `ios_term_handle_channel_input`; `ivim_read_channel`, `ivim_cleanup_existing_jobs` (split across both files since 9.x moved jobs to `job.c`) |
| `getchar.c` | calls `ivim_cleanup_existing_jobs()` |
| `ex_cmds.h`, `ex_cmdidxs.h`, `cmdexpand.c` | the `:i…` commands (`:ifont`, `:ishare`, …) |
| `evalfunc.c` | `has('ios')`, `has('ivim')`, `has('gui_ios')`; `mac`/`osx` off |
| `feature.h`, `vim.h`, `gui.h`, `os_mac.h` | GUI enablement, CTFont as `GuiFont` (forward-declared, no CoreText include), no curses/select, no socketserver, IME hooks, `STRCPY` → `istrcpy` |
| `version.c`, `main.c` | version text, `VimMain` entry point |
| `blowfish.c`, `term.c`, `termlib.c`, `highlight.c`, `gui.c` | small fixes (endianness, termlib, italic, default colours) |

iVim's own files are outside `vim/`: the iOS GUI in `iVim/gui_ios.m` and
`iVim/include/gui_ios.pro`, the help pages in `iVim/vimfiles/` (in the app:
`$VIM/vimfiles`, which vim searches by default; run `:helptags` on its `doc/`
after editing). `runtime/` is unmodified upstream.

Feature defines live in `iVim/ios_prefix.h` (no autoconf). `xdiff/xpatience.c`
is compiled with `-fno-modules` (per-file flag in the project).

## Things vim 9 changed that mattered on iOS

Symptoms and fixes in [fixes](fixes.md#vim-92-upgrade). In short: the new
socket client-server, timers gated on `HAVE_DISPATCH_DISPATCH_H`,
`rgb.txt` gone (colour names via `v:colornames`), `system()` with a List
(new direct-exec path that forks), vim9script session files.
