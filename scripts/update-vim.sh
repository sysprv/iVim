#!/bin/bash
#
# Update vim/ to another upstream version, keeping iVim's patches.
#
# Usage:
#   scripts/update-vim.sh [tag]       merge the tag (default: the newest)
#   scripts/update-vim.sh --continue  after resolving conflicts
#   scripts/update-vim.sh --check     does vim/ differ from its own upstream
#                                     version only in the PATCHED files?
#
# A three-way merge in a scratch repository, build/vim-update/repo: base = the
# upstream version vim/ is at now, ours = vim/, theirs = the new tag.  What
# version vim/ is at is read from its sources.

set -eu

UPSTREAM=https://github.com/vim/vim.git
# the only files in vim/ that may differ from upstream (see wiki/vim-upgrade.md)
PATCHED="blowfish.c channel.c cmdexpand.c evalfunc.c ex_cmdidxs.h ex_cmds.h
feature.h getchar.c gui.c gui.h highlight.c main.c os_mac.h os_unix.c
proto.h regexp_nfa.c term.c termlib.c version.c vim.h"

cd "$(dirname "$0")/.."
ROOT=$(pwd)
REPO="$ROOT/build/vim-update/repo"
TARGET="$ROOT/build/vim-update/target"

die() { echo "update-vim: $*" >&2; exit 1; }

git_() {
    git -C "$REPO" -c user.name=update-vim -c user.email=update-vim@invalid \
        -c core.autocrlf=false -c commit.gpgsign=false -c advice.detachedHead=false "$@"
}

current_tag() {
    awk '/define VIM_VERSION_MAJOR[ \t]/ { major = $3 }
         /define VIM_VERSION_MINOR[ \t]/ { minor = $3 }
         /included_patches\[\]/ { list = 1 }
         list && /^ +[0-9]+,/ { printf "v%d.%d.%04d\n", major, minor, $1; exit }
        ' "$ROOT/vim/src/version.h" "$ROOT/vim/src/version.c"
}

fetch() {    # fetch <tag>
    [ -d "$REPO" ] || git init -q "$REPO"
    git_ rev-parse -q --verify "refs/tags/$1^{commit}" > /dev/null ||
        git_ fetch -q --depth 1 "$UPSTREAM" "refs/tags/$1:refs/tags/$1" ||
        die "can't fetch $1"
}

# upstream's dotfiles (.github, ...) are left out of vim/ and left alone here
copy_tree() { rsync -a --delete --exclude '.*' "$1/" "$2/"; }

check() {
    local tag expected actual
    tag=$(current_tag)
    fetch "$tag"
    git_ checkout -q -f "$tag"
    git_ clean -q -f -d -x
    copy_tree "$ROOT/vim" "$REPO"
    git_ add -A -f
    expected=$(printf 'src/%s\n' $PATCHED | sort)
    actual=$(git_ diff --cached --name-only "$tag" | sort)
    git_ reset -q --hard "$tag"
    if [ "$expected" != "$actual" ]; then
        echo "vim/ vs. $tag, < expected to differ, > differs:"
        diff <(echo "$expected") <(echo "$actual") || true
        return 1
    fi
    echo "vim/ is $tag plus the expected patches"
}

finish() {
    local tag
    tag=$(cat "$TARGET") || die "no update in progress"
    git_ diff --quiet --diff-filter=U || die "unresolved conflicts in $REPO"
    ! git_ grep -nE '^(<<<<<<< |>>>>>>> )' -- src runtime/doc ||
        die "conflict markers left in $REPO"
    # a table made from ex_cmds.h
    (cd "$REPO/src" && /usr/bin/vim --clean -X --not-a-term \
        -S create_cmdidxs.vim -c quit > /dev/null 2>&1) ||
        die "can't make ex_cmdidxs.h"
    copy_tree "$REPO" "$ROOT/vim"
    rm "$TARGET"
    [ "$(current_tag)" = "$tag" ] || die "vim/ is $(current_tag), not $tag"
    scripts/xcode-vim-sources.py
    check
    echo "Next: scripts/smoke-test.sh, then update wiki/vim-upgrade.md."
}

update() {
    local new=${1:-} old
    old=$(current_tag)
    [ -z "$(git status --porcelain -- vim iVim.xcodeproj)" ] ||
        die "commit or undo the changes in vim/ and iVim.xcodeproj first"
    [ -n "$new" ] || new=$(git ls-remote --tags --refs "$UPSTREAM" 'v[0-9]*' |
        sed 's|.*refs/tags/||' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' |
        sort -V | tail -1)
    [ "$new" != "$old" ] || { echo "already at $old"; return; }
    echo "$old -> $new"
    check || die "vim/ has unexpected changes, see above"
    fetch "$new"

    git_ checkout -q -f "$old"
    copy_tree "$ROOT/vim" "$REPO"
    git_ checkout -q "$old" -- src/ex_cmdidxs.h    # made again in finish()
    git_ add -A -f
    git_ commit -q -m "iVim's patches to $old"
    local ours
    ours=$(git_ rev-parse HEAD)
    git_ checkout -q -f "$new"
    echo "$new" > "$TARGET"
    if ! git_ cherry-pick "$ours" > /dev/null 2>&1; then
        echo "Conflicts, to be resolved in $REPO:"
        git_ diff --name-only --diff-filter=U | sed 's/^/  /'
        echo "Our change to a file: git diff $old $ours -- <file>"
        echo "Then: git add <file>, and scripts/update-vim.sh --continue"
        exit 1
    fi
    finish
}

case ${1:-} in
--check) check ;;
--continue) finish ;;
-*) sed -n '3,14s/^# \{0,1\}//p' "$0"; exit 2 ;;
*) update "${1:-}" ;;
esac
