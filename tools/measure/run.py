"""Measures the add-on, for a before and after (docs/rework.md, Measuring again).

Usage: python tools/measure/run.py calls [FOLDER]      what each thing it does asks of the game, counted offline: this checkout, or
                                                       another copy of the add-on (one made with git archive, say). Needs lupa.
       python tools/measure/run.py effects [FOLDER]    how long our own sums for a frame of each effect take, in that copy and in this checkout
       python tools/measure/run.py drawn FOLDER        whether this checkout draws every effect as that copy does, to a millionth of a unit
       python tools/measure/run.py size                the pictures and the Lua: on disk, zipped, and how much memory the Lua takes
       python tools/measure/run.py kit                 the timing kit for the game (game.lua) in one line, to paste there
"""
import io
import re
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent


def offline(folder, file):
    from lupa import lua51
    lua = lua51.LuaRuntime()
    names = lua.globals()
    names.CQT_ROOT = folder.as_posix()
    # Blizzard's side of the tracker, as the tests of its rows have it.
    rows = (ROOT / "tests" / "test_rows.lua").read_text(encoding="utf-8")
    rows = rows[:rows.index("-- A session of its own")].replace("local check = TEST.check", "")
    for own, shared in (("local drawn, placed =", "drawn, placed ="), ("local function Thing", "function Thing"),
                        ("local Block = {}", "Block = {}"), ("local Module = {}", "Module = {}")):
        rows = rows.replace(own, shared)
    names.BLIZZ = rows
    load = lua.eval("function(source, name) return assert(loadstring(source, name))() end")
    load((HERE / "session.lua").read_text(encoding="utf-8"), "@session.lua")
    result = load((HERE / file).read_text(encoding="utf-8"), "@" + file)
    sys.stdout.flush()
    return result


def effects(folders):
    """In turns, and the least of each: whatever else the machine does can only add."""
    copies = [offline(folder, "effects.lua") for folder in folders]
    least = {}
    for _ in range(12):
        for name in copies[-1].Names().split(","):
            for copy, drawn in enumerate(copies):
                least[name, copy] = min(least.get((name, copy), 1e9), drawn.Time(name))
    print("millionths of a second a frame:", ", ".join(folder.name for folder in folders))
    for name in copies[-1].Names().split(","):
        print(f"  {name:22}" + "".join(f"{least[name, copy]:8.1f}" for copy in range(len(copies))))


def drawn(folder):
    copies = [offline(one, "effects.lua") for one in (folder, ROOT)]
    count, wrong = 0, 0
    for name in copies[-1].Names().split(","):
        seen = [{}, {}]
        for copy, pictures in zip(copies, seen):
            copy.Pictures(name, lambda label, *values, pictures=pictures: pictures.__setitem__(label, values))
        count += len(seen[1])
        other = [k for k in seen[0].keys() | seen[1].keys() if k not in seen[0] or k not in seen[1]
                 or any(abs(a - b) > 1e-6 for a, b in zip(seen[0][k], seen[1][k]))]
        wrong += len(other)
        if other:
            print(f"  {name}: {len(other)} differ, one is {min(other)}")
    print(f"{count} pictures compared, {wrong} differ")


def zipped(paths):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in paths:
            archive.write(path, path.name)
    return len(data.getvalue())


def size():
    from lupa import lua51
    lua = lua51.LuaRuntime()
    held = lua.eval("""function(source, name)
        collectgarbage() collectgarbage()
        local before = collectgarbage("count")
        KEPT = KEPT or {}
        KEPT[#KEPT + 1] = assert(loadstring(source, name))
        collectgarbage() collectgarbage()
        return collectgarbage("count") - before
    end""")
    pictures = sorted((ROOT / "Media").iterdir())
    files = [ROOT / line.strip().replace("\\", "/") for line in (ROOT / "CleanQuestTracker.toc").read_text(encoding="utf-8").splitlines()
             if line.strip().endswith(".lua") and not line.startswith("#")]
    print(f"Media: {len(pictures)} files, {sum(p.stat().st_size for p in pictures) / 2**20:.1f} MB, zipped {zipped(pictures) / 2**20:.2f} MB")
    print(f"Lua: {len(files)} files, {sum(p.stat().st_size for p in files) / 1024:.0f} KB, zipped {zipped(files) / 2**20:.2f} MB")
    parts = {"the settings window": "UI/Options", "themes, backgrounds, effects": ("UI/FrameTheme", "UI/FrameEffects", "UI/FrameFocus", "UI/FrameSky",
             "UI/FrameMap", "Core/Effects", "Core/ZoneArt"), "zone names": "Core/ZoneNames", "gamepad": "UI/FrameGamepad"}
    memory = {file.relative_to(ROOT).as_posix(): held(file.read_text(encoding="utf-8"), "@" + file.name) for file in files}
    print(f"Compiled: {sum(memory.values()):.0f} KB; " + ", ".join(
        f"{part} {sum(kb for name, kb in memory.items() if name.startswith(start)):.0f}" for part, start in parts.items()))


def kit():
    lines = [re.sub(r"^\s*--.*$", "", line).strip() for line in (HERE / "game.lua").read_text(encoding="utf-8").splitlines()]
    print(" ".join(line for line in lines if line))


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    other = Path(sys.argv[2]).resolve() if len(sys.argv) > 2 else None
    if what == "calls":
        offline(other or ROOT, "calls.lua")
    elif what == "effects":
        effects([folder for folder in (other, ROOT) if folder])
    elif what == "drawn" and other:
        drawn(other)
    elif what == "size":
        size()
    elif what == "kit":
        kit()
    else:
        sys.exit(__doc__)
