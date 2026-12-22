"""Checks the add-on zip the packager built, before players get it (docs/RELEASING.md). CI and the Release workflow run it.

Usage: python tools/zipcheck.py ZIP [--summary FILE]     --summary adds a short report to the run's page
       python tools/zipcheck.py --self-test

- Everything sits in one CleanQuestTracker/ folder with the .toc in it, and the .toc has a real version (not "dev").
- Every file the .toc names is there, and every Lua and XML file there is named by the .toc.
- Nothing else got in: only the .toc, CHANGELOG.md, LICENSE and the folders Core, Tracker, UI and Media.
- Every texture in this checkout's Media/ is in it.
Exit code 1 on any problem.
"""
import re
import sys
import tempfile
import zipfile
from pathlib import Path

import check_lua

ROOT = Path(__file__).resolve().parent.parent
NAME = "CleanQuestTracker"
TOP_FILES = {NAME + ".toc", "CHANGELOG.md", "LICENSE"}
TOP_FOLDERS = {"Core", "Tracker", "UI", "Media"}


def check(path, media):
    """(problems, version, number of files). `media` is the set of Media/ files that must be there."""
    with zipfile.ZipFile(path) as archive:
        names = [n for n in archive.namelist() if not n.endswith("/")]
        toc_name = f"{NAME}/{NAME}.toc"
        if toc_name not in names:
            return [f"no {toc_name}"], None, len(names)
        toc = archive.read(toc_name).decode("utf-8-sig")
    problems = [f"outside the {NAME} folder: {n}" for n in names if not n.startswith(NAME + "/")]
    files = {n[len(NAME) + 1:] for n in names if n.startswith(NAME + "/")}
    for name in sorted(files):
        top, _, rest = name.partition("/")
        if (top not in TOP_FOLDERS) if rest else (top not in TOP_FILES):
            problems.append(f"not part of the add-on: {name}")
    match = re.search(r"^## Version:\s*(\S+)", toc, re.M)
    version = match.group(1) if match else None
    if not version or not version[0].isdigit():
        problems.append(f"the .toc's version is {version!r}, not a release's")
    loads = set(check_lua.listed(toc))
    problems += [f"the .toc names {n}, which is missing" for n in sorted(loads - files)]
    problems += [f"{n} is not in the .toc" for n in sorted(files - loads) if n.endswith((".lua", ".xml"))]
    problems += [f"texture missing: {n}" for n in sorted(media - files)]
    return problems, version, len(names)


def self_test():
    toc = "## Interface: 16001\n## Version: %s\n\nCore\\Core.lua\nUI\\Frame.lua\n"
    good = ["Core/Core.lua", "UI/Frame.lua", "Media/A.tga", "CHANGELOG.md", "LICENSE"]
    cases = {
        "a good zip": (good, "0.2.0", None),
        "a stray folder": (good + ["tools/x.py"], "0.2.0", "not part of the add-on: tools/x.py"),
        "a stray file": (good + ["README.md"], "0.2.0", "not part of the add-on: README.md"),
        "a missing Lua file": (good[1:], "0.2.0", "the .toc names Core/Core.lua, which is missing"),
        "an unlisted Lua file": (good + ["UI/New.lua"], "0.2.0", "UI/New.lua is not in the .toc"),
        "an unlisted XML file": (good + ["UI/New.xml"], "0.2.0", "UI/New.xml is not in the .toc"),
        "a missing texture": (good[:2] + good[3:], "0.2.0", "texture missing: Media/A.tga"),
        "an unset version": (good, "dev", "the .toc's version is 'dev', not a release's"),
    }
    failed = 0
    with tempfile.TemporaryDirectory() as folder:
        for what, (files, version, want) in cases.items():
            path = Path(folder, "test.zip")
            with zipfile.ZipFile(path, "w") as archive:
                archive.writestr(f"{NAME}/{NAME}.toc", toc % version)
                for name in files:
                    archive.writestr(f"{NAME}/{name}", "")
            problems = check(path, {"Media/A.tga"})[0]
            if problems != ([want] if want else []):
                failed += 1
                print(f"FAIL {what}: {problems}, want {want}")
    print("zipcheck self-test: " + (f"{failed} problem(s)" if failed else "ok"))
    return 1 if failed else 0


def main(args):
    if args == ["--self-test"]:
        return self_test()
    if len(args) not in (1, 3) or (len(args) == 3 and args[1] != "--summary"):
        print(__doc__)
        return 2
    path = Path(args[0])
    media = {p.relative_to(ROOT).as_posix() for p in (ROOT / "Media").rglob("*") if p.is_file()}
    problems, version, count = check(path, media)
    size = path.stat().st_size / 1024
    result = f"{path.name}: version {version}, {count} files, {size:.0f} KB"
    print("\n".join(["FAIL " + p for p in problems] + [result + (": FAILED" if problems else ": ok")]))
    if len(args) == 3:
        with open(args[2], "a", encoding="utf-8", newline="\n") as out:
            out.write("### The zip\n\n" + result + "\n\n" + "".join(f"- {p}\n" for p in problems))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
