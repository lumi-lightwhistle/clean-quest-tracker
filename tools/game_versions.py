"""Which WoW Forever versions a release is for (docs/RELEASING.md): looks them up and puts them in the .toc's ## Interface line, which
the packager turns into CurseForge's game versions. CI's zip job and the Release workflow run it; Clean Quest Log and Clean Quest
Tracker have the same file.

Usage: python tools/game_versions.py               print them, change nothing
       python tools/game_versions.py --write       and put them in this checkout's .toc
       python tools/game_versions.py --self-test   (no network)

- Live: what Blizzard's version server gives each region (a patch reaches the US a day before Europe, so there can be two).
- Newer: any Forever build above those, so the test realm's (from wago.tools, whatever Blizzard calls that realm's client).
- 1.60.2 is interface 16002. Every live version is always in the list: a test realm is only ever added to it.
- No answer about the live game: the .toc keeps the numbers it has. None about the test realm: its numbers above the live ones stay.
  Both leave a warning on the run's page and never stop a release.
"""
import json
import re
import sys
import time
from pathlib import Path
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parent.parent
LIVE = "https://us.version.battle.net/v2/products/wowf/versions"
BUILDS = "https://wago.tools/api/builds/latest"
LINE = re.compile(rb"^(## Interface:[ \t]*)([^\r\n]*)", re.M)


def fetch(url):
    for wait in (3, 6, None):
        try:
            with urlopen(Request(url, headers={"User-Agent": "addon-release"}), timeout=15) as answer:
                return answer.read().decode("utf-8")
        except OSError:  # (URLError and TimeoutError are ones)
            if wait is None:
                raise
            time.sleep(wait)


def number(version):
    """The interface number of a WoW Forever version ("1.60.2.71567": 16002), or None for another game's."""
    m = re.fullmatch(r"1\.(6\d)\.(\d{1,2})\.\d+", version)
    return 10000 + int(m.group(1)) * 100 + int(m.group(2)) if m else None


def live_numbers(text):
    """From Blizzard's table: a line of column names (Region!STRING:0|...), comments (##), then a line for each region."""
    lines = [line.split("|") for line in text.splitlines() if line.strip() and not line.startswith("#")]
    column = [name.split("!")[0] for name in lines[0]].index("VersionsName")
    found = {number(line[column]) for line in lines[1:]}
    if not found or None in found:
        raise ValueError("no WoW Forever version in Blizzard's answer")
    return found


def all_numbers(text):
    return {number(build["version"]) for build in json.loads(text).values()} - {None}


def choose(have, live, builds):
    """(interface numbers, warnings). have: the .toc's numbers; live, builds: functions that give the two answers' text."""
    try:
        now = live_numbers(live())
    except Exception as error:  # whatever is wrong with the answer, a release goes on
        return have, ["Couldn't look up the live game's version (%r): the .toc keeps %s." % (error, have)]
    warnings = []
    try:
        known = all_numbers(builds())
    except Exception as error:
        known = set(have)
        warnings = ["Couldn't look up the test realm's version (%r)." % error]
    return sorted(now | {n for n in known if n > max(now)}), warnings


def read(toc):
    return [int(n) for n in LINE.search(toc).group(2).decode().split(",")]


def written(toc, numbers):
    return LINE.sub(lambda m: m.group(1) + ", ".join(map(str, numbers)).encode(), toc, count=1)


def self_test():
    def table(*versions):
        return lambda: "Region!STRING:0|BuildId!DEC:4|VersionsName!String:0\n## seqn = 1\n" + "".join(
            "r%d|7|%s\n" % each for each in enumerate(versions))

    def builds(*versions):
        return lambda: json.dumps({"p%d" % i: {"version": v} for i, v in enumerate(versions)})

    def down():
        raise OSError("down")
    others = ("12.1.7.71586", "1.15.9.71313", "5.5.4.71317", "2.5.6.71321")
    cases = [
        ("live and the test realm", table("1.60.1.7", "1.60.1.7"), builds("1.60.1.7", "1.60.2.8", *others), [16001, 16002], 0),
        ("the patch is out", table("1.60.2.9"), builds("1.60.2.9", "1.60.2.8", "1.60.1.7", *others), [16002], 0),
        ("out in the US only", table("1.60.3.9", "1.60.2.7"), builds("1.60.3.9"), [16002, 16003], 0),
        ("a bigger patch", table("1.61.0.9"), builds("1.61.0.9", "1.61.10.12"), [16100, 16110], 0),
        ("no live answer", down, builds("1.60.3.9"), [16001, 16002], 1),
        ("a live answer that makes no sense", lambda: "<html>", builds("1.60.3.9"), [16001, 16002], 1),
        ("an empty live answer", lambda: "", builds("1.60.3.9"), [16001, 16002], 1),
        ("another game's live answer", table("12.1.7.7"), builds("1.60.3.9"), [16001, 16002], 1),
        ("no test realm answer", table("1.60.1.7"), down, [16001, 16002], 1),
        ("no test realm answer, a new patch", table("1.60.3.7"), down, [16003], 1),
    ]
    failed = []
    for what, live, known, want, warned in cases:
        got, warnings = choose([16001, 16002], live, known)
        if (got, len(warnings)) != (want, warned):
            failed.append("FAIL %s: %s, %d warning(s); want %s, %d" % (what, got, len(warnings), want, warned))
    toc = b"## Interface: 16001\r\n## Title: X\r\n"
    if read(toc) != [16001] or written(toc, [16001, 16002]) != b"## Interface: 16001, 16002\r\n## Title: X\r\n":
        failed.append("FAIL the .toc's line")
    print("\n".join(failed + ["game_versions self-test: " + ("%d problem(s)" % len(failed) if failed else "ok")]))
    return 1 if failed else 0


def main(args):
    if args == ["--self-test"]:
        return self_test()
    if args not in ([], ["--write"]):
        print(__doc__)
        return 2
    path, = ROOT.glob("*.toc")
    toc = path.read_bytes()
    numbers, warnings = choose(read(toc), lambda: fetch(LIVE), lambda: fetch(BUILDS))
    for warning in warnings:
        print("::warning::" + warning)
    if args:
        path.write_bytes(written(toc, numbers))
    print("WoW Forever versions: " + ", ".join("%d (1.%d.%d)" % (n, n // 100 % 100, n % 100) for n in numbers))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
