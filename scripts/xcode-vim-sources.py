#!/usr/bin/python3
"""Make the Xcode project compile the vim sources that vim's Makefile lists.

Rewrites the "vim" group and its entries in the iVim target from
vim/src/Makefile.  Run by update-vim.sh; run it by hand after changing the
lists below.  Prints what it added and removed.
"""

import glob
import hashlib
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT = os.path.join(ROOT, "iVim.xcodeproj/project.pbxproj")
SRC = os.path.join(ROOT, "vim/src")

# in BASIC_SRC, but not for iOS
SKIP = {"auto/pathdef.c", "cairo.c", "hardcopy_pango.c", "if_xcmdsrv.c"}
# not in BASIC_SRC, but needed (optional features, no curses library)
EXTRA = ["channel.c", "gui.c", "if_python3.c", "job.c", "termlib.c"]
# no warnings about upstream's code; what clang makes errors by itself
# (undeclared functions, wrong pointer types) stays an error
ALL_FLAGS = "-w"
FLAGS = {
    # struct entry clashes with Darwin's search.h under clang modules
    "xdiff/xpatience.c": "-fno-modules",
    # only this file sees python's headers; PYTHON_SLICE is a build setting
    "if_python3.c": '-I\\"$(PROJECT_DIR)/Frameworks/Python.xcframework/'
                    '$(PYTHON_SLICE)/Python.framework/Headers\\"',
}

# every object made here has an id with this prefix, so they can be replaced
PREFIX = "71D0EC"
GROUP = PREFIX + "0" * 18
SOURCES_PHASE = "DE531AEE1F20941100D71DB3"


def object_id(kind, name):
    digest = hashlib.sha1((kind + name).encode()).hexdigest().upper()
    return PREFIX + digest[:18]


def makefile_list(makefile, name):
    match = re.search(r"^%s\s*=((?:.*\\\n)*.*)" % name, makefile, re.M)
    return re.findall(r"[\w/]+\.c\b", match.group(1))


def wanted_sources():
    with open(os.path.join(SRC, "Makefile")) as f:
        makefile = f.read()
    names = set(makefile_list(makefile, "BASIC_SRC")) - SKIP
    names.update(EXTRA, makefile_list(makefile, "XDIFF_SRC"))
    names.update(os.path.relpath(p, SRC)
                 for p in glob.glob(os.path.join(SRC, "libvterm/src/*.c")))
    missing = [n for n in names if not os.path.exists(os.path.join(SRC, n))]
    if missing:
        raise SystemExit("listed but not in vim/src: %s" % sorted(missing))
    return sorted(names)


def insert_after(text, marker, lines):
    assert text.count(marker) == 1, marker
    return text.replace(marker, marker + "".join(lines))


def main():
    with open(PROJECT) as f:
        text = f.read()
    old = set(re.findall(r"%s\w+ /\* .*? \*/ = \{isa = PBXFileReference;.*?"
                         r"path = \"?vim/src/([^;\"]+)" % PREFIX, text))

    # drop everything made by an earlier run, except the mention of the group
    text = re.sub(r"^\t\t%s /\* vim \*/ = \{\n.*?^\t\t\};\n" % GROUP, "", text,
                  flags=re.S | re.M)
    text = re.sub(r"\t+%s(?!0{18})\w{18} .*\n" % PREFIX, "", text)

    names = wanted_sources()
    refs, builds, children, phase = [], [], [], []
    for name in names:
        ref, build = object_id("ref", name), object_id("build", name)
        base = os.path.basename(name)
        flags = (' settings = {COMPILER_FLAGS = "%s"; };'
                 % " ".join([ALL_FLAGS, FLAGS.get(name, "")]).strip())
        refs.append("\t\t%s /* %s */ = {isa = PBXFileReference; "
                    "lastKnownFileType = sourcecode.c.c; name = %s; "
                    "path = vim/src/%s; sourceTree = SOURCE_ROOT; };\n"
                    % (ref, base, base, name))
        builds.append("\t\t%s /* %s in Sources */ = {isa = PBXBuildFile; "
                      "fileRef = %s /* %s */;%s };\n"
                      % (build, base, ref, base, flags))
        children.append("\t\t\t\t%s /* %s */,\n" % (ref, base))
        phase.append("\t\t\t\t%s /* %s in Sources */,\n" % (build, base))
    group = ("\t\t%s /* vim */ = {\n\t\t\tisa = PBXGroup;\n"
             "\t\t\tchildren = (\n%s\t\t\t);\n\t\t\tname = vim;\n"
             "\t\t\tsourceTree = \"<group>\";\n\t\t};\n"
             % (GROUP, "".join(children)))

    text = insert_after(text, "/* Begin PBXFileReference section */\n", refs)
    text = insert_after(text, "/* Begin PBXBuildFile section */\n", builds)
    text = insert_after(text, "/* Begin PBXGroup section */\n", [group])
    text = insert_after(
        text, re.search(r"\t\t%s /\* Sources \*/ = \{.*?files = \(\n"
                        % SOURCES_PHASE, text, re.S).group(0), phase)
    with open(PROJECT, "w") as f:
        f.write(text)

    print("%d vim sources" % len(names))
    for label, diff in (("added", set(names) - old),
                        ("removed", old - set(names))):
        if diff and old:
            print("%s: %s" % (label, " ".join(sorted(diff))))


if __name__ == "__main__":
    main()
