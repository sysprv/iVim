---
updated: 2026-12-30
---
# Python (`:py3`)

Python 3.15.3 for `:py3`, `py3eval()` and plugins; no `python3` shell
command and no pip (the user's choice). The official iOS build from
python.org, pinned by checksum in `scripts/fetch-frameworks.sh`.

## How it fits together

- vim's `if_python3.c` is unmodified. It loads the library at run time
  (`DYNAMIC_PYTHON3` and `DYNAMIC_PYTHON3_DLL` in `iVim/ios_prefix.h`), so
  python costs nothing until it's first used.
- Only `if_python3.c` sees python's headers, through a per-file flag in
  `scripts/xcode-vim-sources.py`. `PYTHON_SLICE` (build setting) picks the
  device or simulator ones.
- `fetch-frameworks.sh` removes python's own tests, Tk, idle, pip's installer
  and compiled modules: 239 MB of library becomes 13 MB.
- The "Python library" build phase runs `install_python` from the package:
  the library goes to `iVim.app/python`, and each binary module becomes a
  framework of its own, because iOS loads nothing else. It only runs again
  when the package changed.
- `setupPython()` in `VimAppDelegate.swift` sets `PYTHONHOME`, and
  `PYTHONPYCACHEPREFIX` to the app's cache folder, since the app itself is
  read-only.

- `iVim/python/sitecustomize.py`, copied into the library by the same phase,
  sets `sys.executable` to the app's binary. Python looks for the frameworks
  next to it; inside vim it's just `python3`, and importing binary modules
  fails. (Debug builds with Xcode's debug library happened to find them.)

## Limits

- No processes: `subprocess` fails with "ios does not support processes". Use
  vim's `system()`.
- Python completion (`<C-x><C-o>`) doesn't look into imported modules unless
  `g:pythoncomplete_allow_import` is 1; vim's own security default.
- Extra pure-python modules can go in a `pythonx/` or `python3/` folder in
  `~/.vim`. Modules with binary parts can't be added on the phone.

## Updating

Change `PYTHON_VERSION` and `PYTHON_SHA256`, run `fetch-frameworks.sh` and the
[smoke test](testing.md#smoke-test). Get the checksum from a verified archive,
not just from a download: python.org has a signature and certificate next to
it.

    f=python-3.15.3-iOS-XCframework.tar.gz    # also fetch $f.sig and $f.crt
    base64 -d < $f.crt > c.pem; base64 -d < $f.sig > s.bin
    openssl x509 -in c.pem -noout -pubkey > k.pem
    openssl dgst -sha256 -verify k.pem -signature s.bin $f
    openssl x509 -in c.pem -noout -text | grep email:   # a release manager
    shasum -a 256 $f

Raise `trim-1` in the script when changing what is removed.
