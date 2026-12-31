---
updated: 2026-12-31
---
# The user's setup

- Phone: iPhone 17 Pro Max on iOS 27; test on the same simulator model.
- Vim config: [github.com/sysprv/vimrc](https://github.com/sysprv/vimrc);
  its `INSTALL` script copies `.vimrc`, `.gvimrc`, `.vim/0.vim`,
  `.vim/statusline_defs.vim`, `.vim/indent/python.vim`, `.vim/colors/`.
  Uses `showmode` (mode message on the command line; mode in the
  statusline is only for terminal panes), `guicursor ... blinkon0`,
  `guifont=Menlo:h10.0` on iOS, undo files under `~/.vim/var/un` managed by
  its own `wundo`/`rundo` autocmds, `set sessionoptions+=sesdir`.
- The phone has `.vimrc` and `.vim` with `0.vim`, `statusline_defs.vim`,
  `colors` and `indent`. The user removed an unused `.gvimrc` on 2026-12-31;
  until then it gave E329 at startup (no ToolBar menu), set `guioptions` `c`
  and saved sessions on `FocusLost`.
- iVim detection in vimscript: `has('ivim')` (also `has('ios')`,
  `has('gui_ios')`); `has('gui_running')` is true in iVim, so a `.gvimrc`
  would be loaded too.
- Sessions: iVim restores the last session itself (`Library/ivim/scenes`), with
  `-c`, so before `VimEnter`. With the user's `sesdir` that leaves vim in that
  folder, where `source Session.vim` failed (E484, hit-enter prompt) and `:e
  name` opened files that don't exist. Since 2026-12-31 the config's
  `VimEnter` goes back to `~` when `v:this_session` is set, and otherwise
  loads `Session.vim`, if there is one. iVim could also save its session
  without `sesdir`; not done.
- In iVim nothing updates `Session.vim`; that takes a `:mksession!`.
- `0.vim` sources the default `Session.vim` (iVim, no file arguments)
  directly from the vimrc. In the GUI the screen doesn't exist yet then
  (`&lines` 24, then 70 at GUIEnter, the real size after), and
  `update_topline()` (`vim/src/move.c`) without a valid screen sets the
  top line to the cursor line, so the session's `zt` is lost: the window
  starts at the cursor and later resizes keep it there, leaving the last
  lines of a long file at the top (cursor 298/300: top line 296 instead of
  the saved 266). Sourcing it later fixes it:
  `autocmd UserVimRc VimEnter * ++nested silent source Session.vim`
  gives the saved view (simulator, 2026-10-07). Same cause as the
  config's `v:version < 802` `z-` workaround. Not an iVim bug: any GUI
  vim sourcing a session from the vimrc does it. The user switched to
  VimEnter (2026-10-07) and dropped `autowriteall` (2026-12-31): once,
  after a killed session, a clean-swap recovery left an extra blank line
  that got written; not reproduced since.
- The config's normal-mode Enter mapping runs a search (E486 on stray
  Enters).
- A "blank, unreachable row" above the statusline after `G` is vim's
  end-of-buffer `~` filler: the colorscheme's `EndOfBuffer` (`#242940`)
  is nearly invisible. It appears when the line above the top line wraps
  into more rows than are left; `number` changes wrapping, so it comes
  and goes. Plain vim behaviour; `smoothscroll` removes it (tested on the
  simulator, 2026-10-06).
- Tested with a copy of the config on the simulator (2026-12-30, vim 9.2.1629
  with python): starts, font and colours apply, `UserUtcNow()`, `:UC` work.
- `ga` (also `g7`, `,C`, `,U`, `:UC`) shows code points and names from
  python's `unicodedata`, or `:ascii` without python (2026-12-31; `:UN` is
  gone). Names of combined characters can be too long for one line on the
  phone (73 columns, less `showcmd`): a hit-enter prompt, not an iVim bug.
- The config's `.vim/swap_tests` fail on the Mac (22 checks): without
  `/proc`, `UserSwapPidAlive()` takes every swap file's process as running.
- undotree is bundled. For this config: `packadd undotree` in `.vimrc`, inside
  `if has('ivim')` and before `runtime 0.vim`, which adjusts the plugin's
  autocommands. Tested with a copy of the config, including its wide layout
  and `/usr/bin/diff -u`.
- Files: Working Copy links repos into iVim's folder via the Files app
  (`UIFileSharingEnabled`, `LSSupportsOpeningDocumentsInPlace`). An empty
  or dot-files-only Documents folder doesn't show up in Files.
- The Mac and phone use a Norwegian keyboard layout and region, but the
  user types dots for decimals ([guifont fix](fixes.md#guifont-sizes)).
- Fonts: `:ifont` lists fonts, `:ifont Menlo 9` / `:ifont <n> <size>`
  selects; built-in names are `SourceCodePro-Regular`, `Courier`,
  `CourierNewPSMT`, `Menlo-Regular` (prefixes like `Menlo` work).
