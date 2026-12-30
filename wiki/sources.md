---
updated: 2026-12-30
---
# Sources

The raw layer: external material this wiki is built from. Read-only; not
copied into the repo.

| Source | Used for |
|---|---|
| [terrychou/iVim](https://github.com/terrychou/iVim) (remote `upstream`, last commit d09cbb5, 2020) | the code base; README's build notes |
| [holzschu/ios_system](https://github.com/holzschu/ios_system) v3.0.6 release assets and `ios_system.m`, `libc_replacement.c` | [ios-system](ios-system.md): fork/exit/session behaviour |
| [terrychou/ivish](https://github.com/terrychou/ivish) 5647a86 | [ivish](ivish.md) |
| [sysprv/vimrc](https://github.com/sysprv/vimrc) | [user-setup](user-setup.md), testing |
| [mbbill/undotree](https://github.com/mbbill/undotree) 30e9705 (2026-12-28, BSD) | bundled unmodified, plus `doc/tags`, in `iVim/vimfiles/pack/ivim/opt/undotree`; to update, replace the folder and run `:helptags` on its `doc/` |
| vim sources in `vim/src` (e.g. `gui_gtk_x11.c` blink handling) | [fixes](fixes.md) |
| [vim/vim](https://github.com/vim/vim) tags `v8.1.2110` (iVim's base) and `v9.2.1135` | [vim-upgrade](vim-upgrade.md) |
| Working sessions with the user (Claude Code, 2026-09-27) | most of this wiki; see [log](log.md) |
| [Karpathy, "LLM Wiki"](https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f) | the wiki pattern itself (schema in `CLAUDE.md`) |
