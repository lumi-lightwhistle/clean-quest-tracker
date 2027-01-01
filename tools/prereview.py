"""Every check that needs no game. Run it before a commit; CI runs the same thing on every pull request.

Usage: python tools/prereview.py          about two seconds
       python tools/prereview.py --ci     the same, but a check that can't run here is a failure and not a skip

  1. Lua           every file compiles in Lua 5.1, and the add-on uses only known global names (tools/check_lua.py).
  2. Load order    every Lua and XML file is listed in the .toc and every .toc entry exists.
  3. Dead settings keys in Q.defaults (Core/Core.lua) that no other line of Lua reads.
  4. Highlight keys `hl = "x"` in the settings pages that nothing handles (a hover would shade nothing).
  5. Stale words   page names or phrases that older versions used, left in Lua comments or text.
  6. Docs          every file the docs, skills and workflows name by its path (`docs/testing.md`) exists.
  7. Pictures      each is in Media once, and every large one compressed (tools/pictures.py).
  8. Size          the pictures, the Lua and the longest file are within LIMITS, which only go down.
  9. Offline tests tests/run.lua, every suite listed there, and the checks the tools have of themselves.
Lua and the offline tests need Lua 5.1 (pip install lupa). The unread-settings check is a heuristic: a key named only in
a comment counts as read. None of this can judge design, duplication or whether a comment is still true; that is the
reviewer's job.
"""
import re
import struct
import subprocess
import sys
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import check_lua

ROOT = Path(__file__).resolve().parent.parent
STALE = {
    **dict.fromkeys(("Text & bars", "Themes page", "Quests page", "Layout page", "Search page", "Animations page", "Extras page",
                     "Theme & background", "Look page", "Quest style page", "Which quests page", "Size and place"),
                    "that page no longer exists (docs/decisions/settings.md lists the pages)"),
    **dict.fromkeys(("Reset colours", "Reset this theme", "Put it all back"), "Changed settings puts things back, one or all at once"),
    **dict.fromkeys(("OptionsTheme", "Show sections"), "it went with the old settings window"),
    **dict.fromkeys(("Thin ring", "No ring", "Roomy", "All your changes", "First turn on"),
                    "settings go by their usual terms again (UI/OptionsPages.lua)"),
    "Also match zone names": "the setting is called Search zone names too",
    "Show quest focus icons": "the setting is called Show quest icons",
    "Always show header icons": "the setting is called Always show the Quests bar's icons",
    "POI_ROOM ": "replaced by T.PoiRoom()",
    "bandRim": "the bar's teal rim was removed",
    "box.rim": "the search box's own rim was removed",
    "UNTRACKED_COLOR": "replaced by the colorUntracked setting (Q.Color)",
    "DressUntracked": "replaced by T.DressPoi in Tracker/TrackerIcons.lua",
    "qcEye": "the crossed-out eye over the icon was replaced by the blue icon (TrackerIcons.lua)",
    "lighter once": "the party badge no longer changes colour with how many members share the quest",
}
# Lua that is not part of the add-on: tools, the offline tests and the in-game self-test add-on. Not in the .toc, and
# the settings they name don't count as read.
NOT_ADDON = ("tools/", "tests/", "Dev/")
# How much there may be: MB of pictures, KB of Lua, lines of the longest file (26 Dec 2026; docs/rework.md, stage 6;
# the Lua 28 Dec, for quests from other zones, and then for the messenger; 29 Dec, for the party tooltip;
# 1 Jan 2027, for quests at a zone's border and the dungeon you're in).
LIMITS = {"pictures": 13.7, "code": 1200, "longest": 2100}
LARGE = 128 * 128  # as in tools/pictures.py, which needs numpy and this doesn't
# Settings read only through a loop over the defaults, or stored for the add-on's own bookkeeping.
INTERNAL_KEYS = {"point", "x", "y", "schema", "legacyPosition"}
# Settings whose hover has nothing in the tracker to shade (they change behaviour, not a visible part), on purpose.
NO_SHADE_KEYS = {"anim"}


def run(*args):
    return subprocess.run(args, cwd=ROOT, capture_output=True, text=True, encoding="utf-8").stdout


def check_syntax():
    """Returns (problems, note). A note means this machine has no Lua 5.1."""
    problems = check_lua.check(check_lua.lua_files(), set(check_lua.toc_files()), check_lua.allowed())
    return (problems, None) if problems is not None else ([], "skipped: no Lua 5.1 here (pip install lupa)")


def check_toc():
    """Every Lua and XML file of the add-on (not tools/, tests/ or Dev/) is in the .toc, and the other way round."""
    listed = set(check_lua.toc_files())
    on_disk = {n for n in check_lua.lua_files() + check_lua.lua_files("*.xml") if not n.startswith(NOT_ADDON)}
    problems = [f"not in the .toc: {n}" for n in sorted(on_disk - listed)]
    problems += [f".toc lists a missing file: {n}" for n in sorted(listed - on_disk)]
    return problems


def all_lua_text():
    return {n: (ROOT / n).read_text(encoding="utf-8", errors="replace") for n in check_lua.lua_files()}


def check_dead_settings(texts):
    core = texts.get("Core/Core.lua", "")
    block = re.search(r"Q\.defaults = \{(.*?)\n\}", core, re.S)
    keys = re.findall(r"^\t([A-Za-z_][A-Za-z0-9_]*) = ", block.group(1), re.M) if block else []
    problems = []
    for key in keys:
        if key in INTERNAL_KEYS:
            continue
        pattern = re.compile(r"\b" + re.escape(key) + r"\b")
        uses = sum(len(pattern.findall(text)) for name, text in texts.items() if not name.startswith(NOT_ADDON))
        defined_only = len(pattern.findall(block.group(1)))
        if uses - defined_only <= 0:
            problems.append(f"setting '{key}' is in Q.defaults but nothing reads it")
    return problems


def check_highlight_keys(texts):
    texts = defaultdict(str, texts)  # a renamed file reads as empty, so its keys are reported
    pages = texts["UI/OptionsPages.lua"]
    wanted = set(re.findall(r'hl = "(\w+)"', pages)) | set(re.findall(r'SetHighlight\("(\w+)"\)', texts["UI/Options.lua"]))
    handled = set(re.findall(r"SHADERS\.(\w+)\s*=|function SHADERS\.(\w+)\(", texts["Tracker/TrackerHighlight.lua"]))
    handled = {a or b for a, b in handled}
    frame = texts["UI/Frame.lua"]
    problems = []
    for key in sorted(wanted - handled - NO_SHADE_KEYS):
        if f'"{key}"' not in frame:
            problems.append(f"highlight key '{key}' is used by a setting but no shader or frame handler names it")
    return problems


def check_stale(texts):
    problems = []
    for name, text in texts.items():
        for number, line in enumerate(text.splitlines(), 1):
            for phrase, why in STALE.items():
                if phrase in line:
                    problems.append(f"{name}:{number}: '{phrase.strip()}' ({why})")
    return problems


def check_suites():
    """Every tests/test_*.lua is listed in SUITES in tests/run.lua, so none is silently left out."""
    runner = (ROOT / "tests" / "run.lua").read_text(encoding="utf-8")
    listed = set(re.findall(r'"(test_\w+\.lua)"', re.search(r"local SUITES = \{(.*?)\}", runner).group(1)))
    on_disk = {p.name for p in (ROOT / "tests").glob("test_*.lua")}
    problems = [f"tests/{n} is not in SUITES in tests/run.lua, so it never runs" for n in sorted(on_disk - listed)]
    problems += [f"SUITES in tests/run.lua lists a missing file: {n}" for n in sorted(listed - on_disk)]
    return problems


def check_docs():
    """Every file of this repository that the docs, skills and workflows name exists, spelled the same (Windows doesn't
    care about capitals, Linux does). Dated decisions are left out: they describe their own day."""
    named = re.compile(r"(?<![\w./\\-])(?:\.\./)*"
                       r"((?:tools|tests|docs|Core|Tracker|UI|Media|Dev|\.github|\.claude)/[\w./-]*\w\.\w+)")
    files = {n for n in run("git", "ls-files", "-co", "--exclude-standard").splitlines() if (ROOT / n).is_file()}
    problems = []
    for name in sorted(n for n in files if n.endswith((".md", ".yml"))):
        if name == "CHANGELOG.md" or name.startswith("docs/decisions/"):
            continue
        for number, line in enumerate((ROOT / name).read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            problems += [f"{name}:{number}: names {path}, which doesn't exist"
                         for path in named.findall(line) if path not in files]
    return problems


def check_media():
    """No picture is in Media in both forms (the game would show the BLP and the other be dead weight), and no large one
    is a TGA, which takes 4 times the room. The quest icons are: they are looked at up close."""
    names = {p.name for p in (ROOT / "Media").iterdir()}
    problems = [f"Media/{n} is there as a .blp too: delete the one its maker no longer writes"
                for n in sorted(names) if n.endswith(".tga") and n[:-4] + ".blp" in names]
    for name in sorted(n for n in names if n.endswith(".tga") and not n.startswith("Poi")):
        with open(ROOT / "Media" / name, "rb") as picture:
            width, height = struct.unpack("<HH", picture.read(16)[12:])
        if width * height >= LARGE:
            problems.append(f"Media/{name} is {width}x{height}: save it with tools/pictures.py, compressed")
    return problems


def check_size():
    """The add-on doubled between 1.1.1 and the modules, a little at a time. When something new is worth more room than there
    is, raise its limit in the same change and say so in the pull request; when something goes, lower it."""
    lua = [path for folder in ("Core", "Tracker", "UI") for path in (ROOT / folder).glob("*.lua")]
    pictures = sum(path.stat().st_size for path in (ROOT / "Media").iterdir()) / 2**20
    # A line's end counts as one letter, whichever way this checkout has it.
    texts = {path.name: path.read_text(encoding="utf-8") for path in lua}
    code = sum(len(text.encode("utf-8")) for text in texts.values()) / 1024
    name, longest = max(((name, text.count("\n")) for name, text in texts.items()), key=lambda one: one[1])
    problems = [f"{what} {size:.{digits}f} {unit}, and the limit is {LIMITS[key]} (LIMITS, tools/prereview.py)"
                for key, what, size, unit, digits in (("pictures", "Media is", pictures, "MB", 2), ("code", "the Lua is", code, "KB", 0),
                                                      ("longest", f"{name} has", longest, "lines", 0)) if size > LIMITS[key]]
    return problems, f"pictures {pictures:.1f} MB, Lua {code:.0f} KB, longest file {longest:,} lines"


def run_tests():
    """Returns (problems, note): the add-on's offline tests, then each tool's test of itself, all at once."""
    tools = ["release.py", "game_versions.py", "zipcheck.py", "sync_game.py", "check_lua.py", "repomap.py", "commit_gate.py"]
    commands = [["tools/runtests.py"], ["-m", "unittest", "discover", "-s", "tests", "-p", "test_*.py"]]
    commands += [["tools/" + tool, "--self-test"] for tool in tools]

    def start(command):
        return subprocess.run([sys.executable, *command], cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                              errors="replace")

    with ThreadPoolExecutor() as pool:
        results = list(pool.map(start, commands))
    problems, note = [], None
    for command, out in zip(commands, results):
        lines = (out.stdout + out.stderr).strip().splitlines()
        if out.returncode == check_lua.NO_LUA:
            if command == commands[0]:
                note = "skipped: no Lua 5.1 here (docs/testing.md); CI runs them"
        elif out.returncode != 0:
            found = [line for line in lines if line.startswith(("FAIL", "ERROR"))]
            if command[0] == "-m" or not found:  # unittest gives the reason below its FAIL line; a crash has none
                found = lines[-30:]
            problems += [f"{command[0].removeprefix('tools/')}: {line}" for line in found or ["failed"]]
        elif command == commands[0]:
            note = lines[-1]
    return problems, note


def main():
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ci = "--ci" in sys.argv
    texts = all_lua_text()
    lua_problems, lua_note = check_syntax()
    test_problems, test_note = run_tests()
    sections = [
        ("Lua", lua_problems, lua_note),
        ("Load order (.toc)", check_toc(), None),
        ("Settings nothing reads", check_dead_settings(texts), None),
        ("Highlight keys", check_highlight_keys(texts), None),
        ("Stale wording", check_stale(texts), None),
        ("Files the docs name", check_docs(), None),
        ("Pictures", check_media(), None),
        ("Size", *check_size()),
        ("Tests", check_suites() + test_problems, test_note),
    ]
    failed = 0
    for title, problems, note in sections:
        if ci and note and note.startswith("skipped"):
            problems = problems + [note]
        print(f"[{'FIX' if problems else 'ok'}] {title}" + (f" ({note})" if note and not problems else ""))
        for problem in problems:
            print(f"    - {problem}")
        failed += len(problems)
    print(f"\n{failed} problem(s)")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
