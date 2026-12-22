"""Prints a map of the Lua, so you can open only the lines you need. It reads the files as they are now: nothing is
stored, so it is never out of date and never conflicts between branches.

Usage: python tools/repomap.py                  every file, its length and what it is for
       python tools/repomap.py Tracker ...      a folder or file (`UI/Frame.lua`, `Frame.lua` or `Frame`): its sections
                                                and functions, with their lines
       python tools/repomap.py PoiRoom ...      a name: where it is defined or set, and every line that uses it
       python tools/repomap.py --self-test

In a map `L123` is the line something starts on. Names with a dot or colon (`F.Layout`) are shared between files; bare
names are local to theirs. It relies on the add-on's own conventions: a comment at the top of each file, a section name
between two `-----` lines, and functions declared at the start of a line or one tab in.
"""
import re
import sys
import textwrap
from pathlib import Path

import check_lua

ROOT = Path(__file__).resolve().parent.parent
BANNER = re.compile(r"^-{20,}\s*$")
FUNCTIONS = [
    re.compile(r"^\t?function\s+([A-Za-z_][\w.:]*)\s*\("),
    re.compile(r"^\t?local\s+function\s+([A-Za-z_]\w*)\s*\("),
    re.compile(r"^\t?(?:local\s+)?([A-Za-z_][\w.]*)\s*=\s*function\s*\("),
]


def lua_files():
    """The add-on's files in the order the game loads them, then the tests and the in-game self-test."""
    return [n for n in check_lua.toc_files() if n.endswith(".lua") and (ROOT / n).is_file()] + [
        p.relative_to(ROOT).as_posix() for folder in ("tests", "Dev") for p in sorted((ROOT / folder).rglob("*.lua"))]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8", errors="replace").splitlines()


def purpose(lines):
    """The comment at the top of a file, on one line."""
    text = []
    for line in lines:
        if not line.startswith("--"):
            break
        text.append(line.lstrip("-").strip())
    return " ".join(t for t in text if t).removeprefix("Clean Quest Tracker:").strip()


def scan(lines):
    """[(section name, its line, [(function, its line)])]; what comes before the first section is under "(top)"."""
    sections = [("(top)", 1, [])]
    for number, line in enumerate(lines, 1):
        before, after = lines[number - 2] if number > 1 else "", lines[number] if number < len(lines) else ""
        if line.startswith("-- ") and BANNER.match(before) and BANNER.match(after):
            sections.append((line[3:].strip(), number, []))
            continue
        match = next(filter(None, (pattern.match(line) for pattern in FUNCTIONS)), None)
        if match:
            sections[-1][2].append((match.group(1), number))
    return [s for s in sections if s[2] or s[0] != "(top)"]


def wrap(text, indent="  "):
    """Lines of at most 160 characters. A no-break space (between a function and its line) never splits."""
    lines = textwrap.wrap(text, 160, subsequent_indent=indent, break_long_words=False, break_on_hyphens=False)
    return [line.replace("\u00a0", " ") for line in lines]


def overview(files):
    out = []
    for name in files:
        lines = read(name)
        out.append(f"{name} ({len(lines)}): " + textwrap.shorten(purpose(lines), 150, placeholder=" ..."))
    return out


def describe(name):
    lines = read(name)
    out = [f"## {name} ({len(lines)} lines)"] + wrap(purpose(lines), "")
    for title, start, functions in scan(lines):
        names = ", ".join(f"{function}\u00a0L{line}" for function, line in functions)
        out += wrap(f"- {textwrap.shorten(title, 100, placeholder=' ...')} L{start}" + (f": {names}" if names else ""))
    return out + [""]


def defines(name):
    """Matches a line that defines or sets `name`: a function at any depth, a local, or `name = ` (also in a table)."""
    word = re.escape(name) + r"(?!\w)"
    return re.compile(r"^\s*(?:local\s+)?function\s+(?:[\w.]+[.:])?" + word
                      + r"|^\s*local\s+(?:\w+\s*,\s*)*" + word
                      + r"|^\s*(?:[\w.]+\.)?" + word + r"\s*=(?!=)")


def find(name, texts):
    """Where `name` (with or without its table, `PoiRoom` or `T.PoiRoom`) is defined, then the lines that use it.
    `texts` is {file: its lines}. ([], []) when nothing has that name."""
    word, definition = re.compile(r"(?<!\w)" + re.escape(name) + r"(?!\w)"), defines(name)
    defined, used = [], []
    for file, lines in texts.items():
        for number, line in enumerate(lines, 1):
            if word.search(line):
                (defined if definition.match(line) else used).append(f"  {file}:{number}: {line.strip()[:120]}")
    return defined, used


def self_test():
    line = "-" * 30
    text = ["-- Clean Quest Tracker: what it", "-- is for.", "local function Top()", "end", line, "-- Part one", line,
            "function T.Go(a)", "\tlocal function Inner()", "\t\tlocal function Deep()", "Later = function()", "x = 1"]
    want = [("(top)", 1, [("Top", 3)]), ("Part one", 6, [("T.Go", 8), ("Inner", 9), ("Later", 11)])]
    got = [scan(text) == want, purpose(text) == "what it is for."]
    code = ["\t\tlocal function Deep()", "function T.Deep(a)", "local a, Deep = 1", "T.Deep = 2", "\tDeep = 3,", "Deep(4)",
            "if Deep == 5 then", "local x = Deep", "local Deeper = 6", "-- Deep = 7"]
    defined, used = find("Deep", {"a.lua": code})
    got += [[line.split(":")[1] for line in found] for found in (defined, used)]
    ok = got == [True, True, ["1", "2", "3", "4", "5"], ["6", "7", "8", "10"]]
    files = ["UI/Frame.lua", "UI/FrameGamepad.lua", "Tracker/Tracker.lua"]
    names = [("UI", 2), ("UI/Frame.lua", 1), ("Frame.lua", 1), ("Frame", 1), ("Tracker", 1), ("Fram", 0)]
    ok = ok and all(len(matching(arg, files)) == count for arg, count in names)
    print("repomap self-test: " + ("ok" if ok else f"FAIL {got}"))
    return 0 if ok else 1


def matching(arg, files):
    """The files `arg` names: a folder, a path, or a bare file name with or without `.lua`."""
    path = arg.replace("\\", "/").strip("/")
    return ([n for n in files if n == path or n.startswith(path + "/")]
            or [n for n in files if path in (Path(n).name, Path(n).stem)])


def main(args):
    sys.stdout.reconfigure(encoding="utf-8")
    if args == ["--self-test"]:
        return self_test()
    files, out, missing = lua_files(), [], []
    if not args:
        out = overview(files)
    for arg in args:
        chosen = matching(arg, files)
        defined, used = find(arg, {n: read(n) for n in files})
        out += [line for n in chosen for line in describe(n)]
        if defined or (used and not chosen):
            out += [f"## {arg}: defined or set"] + (defined or ["  nowhere here"]) + [f"used ({len(used)})"] + used + [""]
        elif not chosen:
            missing.append(arg)
    print("\n".join(out))
    if missing:
        print("Nothing called " + ", ".join(missing) + " in the Lua files")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
