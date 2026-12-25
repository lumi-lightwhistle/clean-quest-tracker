"""Copies the add-on from this checkout into the game to try it, and shows what differs first.

Usage: python tools/sync_game.py                     show what differs; copies nothing
       python tools/sync_game.py --apply PATH ...    copy only these files (yours, when another branch is on trial too)
       python tools/sync_game.py --all               copy every changed and missing file
       python tools/sync_game.py --game FOLDER       the game's AddOns folder, or the add-on's own folder in it, when
                                                     CLAUDE.local.md doesn't name it
       python tools/sync_game.py --self-test

- It copies what the game loads: the .toc, the Lua and XML files it lists and Media/. It never deletes anything: a file
  in the game that this checkout doesn't have is only listed.
- It won't replace a file whose content is neither in git nor in any checkout: that would be the only copy of someone's
  work. --force copies anyway. What it copies, it stores in git first (a loose object, no commit), so trying the next
  version of your own edit is never refused.
- Line endings and the .toc's version line don't count as a difference.
- The game's folder is the `...\\AddOns\\CleanQuestTracker` path in CLAUDE.local.md, here or in the main checkout.
- It ends with what the game needs: /reload, or a restart for a changed .toc, new or changed textures and files new to
  the game.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import check_lua

ROOT = Path(__file__).resolve().parent.parent
NAME = "CleanQuestTracker"
TOC = NAME + ".toc"
INSTALLED = re.compile(r"[A-Za-z]:\\[^`\"*?<>|\n]*?\\AddOns\\" + NAME + r"\b")
VERSION = re.compile(rb"^## Version:.*$", re.M)
NOT_OURS = {"CHANGELOG.md", "LICENSE"}  # in the players' zip, not needed to try a change


def git(root, *args, data=None):
    out = subprocess.run(["git", "-C", str(root), *args], input=data, capture_output=True)
    return out.stdout.decode("utf-8", "replace").strip() if out.returncode == 0 else ""


def checkouts(root):
    """Every checkout of this repository, the main one first."""
    return [Path(line[9:]) for line in git(root, "worktree", "list", "--porcelain").splitlines()
            if line.startswith("worktree ")]


def find_game(root):
    for folder in [root] + checkouts(root)[:1]:
        notes = folder / "CLAUDE.local.md"
        match = notes.exists() and INSTALLED.search(notes.read_text(encoding="utf-8"))
        if match:
            return Path(match.group(0))
    return None


def stored(path):
    """A file's content as git stores it: text with LF."""
    data = path.read_bytes()
    return data if path.suffix in (".tga", ".blp") else data.replace(b"\r\n", b"\n")


def same(one, other):
    """Whether two files are the same but for line endings and the .toc's version, which a release stamps."""
    first, second = stored(one), stored(other)
    if one.name == TOC:
        first, second = VERSION.sub(b"", first), VERSION.sub(b"", second)
    return first == second


def shipped(root):
    media = sorted(p.relative_to(root).as_posix() for p in (root / "Media").rglob("*") if p.is_file())
    return [TOC] + check_lua.toc_files(root) + media


def only_copy(root, game, name):
    """True when the game's version of this file is neither in git nor in any checkout."""
    data = stored(game / name)
    versions = [data] + ([VERSION.sub(b"## Version: dev", data)] if name == TOC else [])
    if any(git(root, "cat-file", "-t", git(root, "hash-object", "--stdin", data=v)) == "blob" for v in versions):
        return False
    return not any((c / name).is_file() and same(c / name, game / name) for c in checkouts(root))


def left_out(game):
    """What the game won't load as it is now: [what is wrong between its .toc and the files it loads]."""
    if not (game / TOC).is_file():
        return [f"The game has no {TOC}: copy it too."]
    loads = check_lua.toc_files(game)
    here = {p.relative_to(game).as_posix() for p in game.rglob("*") if p.suffix in (".lua", ".xml")}
    return ([f"The game's .toc names {n}, which isn't there: copy it too." for n in loads if n not in here]
            + [f"The game's .toc doesn't list {n}, so it won't load: copy {TOC} too." for n in sorted(here - set(loads))])


def sync(root, game, apply=None, everything=False, force=False):
    """Shows what differs; copies the files `apply` names, or `everything`. Returns the exit code."""
    want = shipped(root)
    gone = [n for n in want if not (root / n).is_file()]
    if gone:
        print("The .toc names files this checkout doesn't have: " + ", ".join(gone))
        return 1
    named = [Path(n).as_posix() for n in apply or []]
    unknown = [n for n in named if n not in want]
    if unknown:
        print("Not part of the add-on, so not copied: " + ", ".join(unknown))
        return 1
    new = [n for n in want if not (game / n).is_file()]
    changed = [n for n in want if n not in new and not same(root / n, game / n)]
    todo = [n for n in changed + new if everything or not named or n in named]
    held = [] if force else [n for n in todo if n in changed and only_copy(root, game, n)]
    for name in changed + new:
        note = "  (the game's version is saved nowhere else)" if name in held else ""
        print(f"{'new     ' if name in new else 'changed '} {name}{note}")
    if game.is_dir():
        have = (p.relative_to(game).as_posix() for p in sorted(game.rglob("*")) if p.is_file())
        for name in have:
            if name not in want and name not in NOT_OURS:
                print(f"only in the game  {name}")
    if not named and not everything:
        print(f"{len(changed)} changed, {len(new)} new. Nothing copied: --apply PATH ... or --all copies.")
        return 0
    if held:
        print("Nothing copied. Save the game's version of these first, or add --force: " + ", ".join(held))
        return 1
    for name in todo:
        git(root, "hash-object", "-w", "--stdin", data=stored(root / name))
        (game / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(root / name, game / name)
    left = [n for n in changed + new if n not in todo]
    print(f"Copied {len(todo)} file(s) to {game}" + (f"; {len(left)} other(s) left alone" if left else ""))
    warnings = left_out(game)
    print("\n".join(warnings) + "\n" if warnings else "", end="")
    if todo:
        restart = any(n in new or n.endswith((".tga", ".blp", ".toc")) for n in todo)
        print("Now: " + ("restart the game (a new file, a texture or the .toc)" if restart else "/reload"))
    return 0


def self_test():
    problems = []

    def check(what, ok):
        if not ok:
            problems.append(what)

    # Inside a git hook or `git rebase --exec` these name the real repository: drop them, or this would write to it.
    for name in [n for n in os.environ if n.startswith("GIT_")]:
        del os.environ[name]
    os.environ.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")
    with tempfile.TemporaryDirectory() as folder:
        root, game = Path(folder, "repo"), Path(folder, "AddOns", NAME)
        lua, toc, texture = game / "A.lua", game / TOC, game / "Media" / "x.tga"
        for base, version in ((root, b"dev"), (game, b"0.1.0")):
            (base / "Media").mkdir(parents=True)
            (base / TOC).write_bytes(b"## Version: " + version + b"\nA.lua\nB.lua\n")
            (base / "Media" / "x.tga").write_bytes(b"x")
            (base / "A.lua").write_bytes(b"-- old A\n")
            (base / "B.lua").write_bytes(b"-- old B\n")
        run = ["git", "-C", str(root), "-c", "user.name=t", "-c", "user.email=t@example.com"]
        for args in (["init", "-q"], ["add", "-A"], ["commit", "-q", "-m", "start"]):
            subprocess.run(run + args, check=True, capture_output=True)
        (root / "CLAUDE.local.md").write_text("- `D:\\Games\\AddOns\\CleanQuestTracker`, live\n", encoding="utf-8")
        check("the folder in CLAUDE.local.md", str(find_game(root)) == "D:\\Games\\AddOns\\CleanQuestTracker")
        lua.write_bytes(b"-- old A\r\n")
        sync(root, game, everything=True)
        check("a line ending or the .toc's version is no difference",
              lua.read_bytes() == b"-- old A\r\n" and b"0.1.0" in toc.read_bytes())
        (root / "B.lua").write_bytes(b"-- new B\n")
        (root / "Media" / "x.tga").write_bytes(b"y")
        sync(root, game)
        check("showing copies nothing", (game / "B.lua").read_bytes() == b"-- old B\n")
        check("a named file is copied", sync(root, game, ["B.lua"]) == 0
              and (game / "B.lua").read_bytes() == b"-- new B\n")
        check("the rest is left alone", texture.read_bytes() == b"x")
        (root / "B.lua").write_bytes(b"-- newer B\n")
        check("a second try of your own edit", sync(root, game, ["B.lua"]) == 0
              and (game / "B.lua").read_bytes() == b"-- newer B\n")
        check("a file outside the add-on is refused", sync(root, game, ["tools/x.py"]) == 1)
        lua.write_bytes(b"-- written in the game folder\n")
        check("the only copy of a change is kept", sync(root, game, ["A.lua"]) == 1
              and lua.read_bytes() == b"-- written in the game folder\n")
        check("--force replaces it", sync(root, game, ["A.lua"], force=True) == 0 and lua.read_bytes() == b"-- old A\n")
        check("copying everything", sync(root, game, everything=True) == 0 and texture.read_bytes() == b"y")
        (root / "C.lua").write_bytes(b"-- C\n")
        (root / "C.xml").write_bytes(b"<Ui/>\n")
        (root / TOC).write_bytes(b"## Version: dev\nA.lua\nB.lua\nC.xml\nC.lua\n")
        sync(root, game, ["C.lua", "C.xml"])
        check("files the game's .toc doesn't list are reported", len(left_out(game)) == 2)
        check("a released .toc is in git", sync(root, game, [TOC]) == 0 and left_out(game) == [])
        toc.write_bytes(b"## Version: dev\nA.lua\nMine.lua\n")
        check("a .toc edited in the game is kept", sync(root, game, [TOC]) == 1 and b"Mine" in toc.read_bytes())
        check("files its .toc names or leaves out", len(left_out(game)) == 4)
    for problem in problems:
        print("FAIL " + problem)
    print("sync_game self-test: " + (f"{len(problems)} problem(s)" if problems else "ok"))
    return 1 if problems else 0


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    which = parser.add_mutually_exclusive_group()
    which.add_argument("--apply", nargs="+", metavar="PATH")
    which.add_argument("--all", action="store_true")
    parser.add_argument("--game", metavar="FOLDER")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    game = Path(args.game) if args.game else find_game(ROOT)
    if game and game.name != NAME:
        game = game / NAME
    if not game or game.parent.name.lower() != "addons" or not game.parent.is_dir():
        print(f"No AddOns folder ({game or 'not named in CLAUDE.local.md'}): give it with --game")
        return 2
    return sync(ROOT, game, args.apply, args.all, args.force)


if __name__ == "__main__":
    sys.exit(main())
