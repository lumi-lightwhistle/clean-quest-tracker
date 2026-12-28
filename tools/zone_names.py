"""Refresh Core/ZoneNames.lua from the live WoW Forever build, or reproduce a specific --build."""

import argparse
import csv
import io
import json
import re
import time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

LOCALES = ("enUS", "deDE", "frFR", "esES", "esMX", "ptBR", "ruRU", "koKR", "zhCN", "zhTW")
ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "Core" / "ZoneNames.lua"
BASELINE = ROOT / "tools" / "forever-1.60.1.71542-areas.txt"
AGENT = "CleanQuestTracker (+https://github.com/lumi-lightwhistle/clean-quest-tracker)"

# AreaTable IDs for instances (including raids and scenarios) without a direct UiMapAssignment.
# Map.AreaTableID is often zero in Forever, even for dungeons with an existing area.
INSTANCES = {
    209, 491, 717, 718, 719, 721, 722, 796, 1176, 1337, 1417, 1477, 1581, 1583, 1584, 1977, 2017, 2057,
    2100, 2159, 2257, 2437, 2557, 2677, 2717, 2917, 2918, 3428, 3429, 3456, 15475, 15531, 15532, 15825,
    15828, 15938, 16074, 16076, 16236, 16295, 16362, 16544, 16550, 16554, 16597, 16611, 16620, 16653,
    16667, 16732, 16842, 16870, 16871, 16919, 17191,
}
# Additional quest headers, including starting areas and towns. Cross-checked against the zoneOrSort
# IDs in QuestieDB's Forever data (1.1.15), with more towns that it could miss. All names come from Blizzard's DB2s.
QUEST_AREAS = {
    9, 19, 24, 25, 35, 42, 69, 77, 87, 108, 117, 131, 132, 133, 144, 146, 150, 153, 154, 159, 186, 188,
    220, 221, 222, 228, 271, 272, 279, 340, 348, 362, 363, 380, 392, 415, 442, 513, 541, 702, 976, 978,
    987, 1116, 1216, 1438, 1517, 1717, 1769, 1857, 2079, 2255, 2268, 2317, 2361, 2408, 3197, 3217, 3425,
    16560, 16848, 16941,
}


def fetch(path):
    request = Request("https://wago.tools/" + path, headers={"User-Agent": AGENT})
    for attempt in range(3):
        try:
            with urlopen(request, timeout=45) as response:
                return response.read().decode("utf-8-sig")
        except (URLError, TimeoutError) as error:
            if attempt == 2 or (isinstance(error, HTTPError) and error.code < 500 and error.code != 429):
                raise
            time.sleep(5 * (attempt + 1))


def latest():
    info = json.loads(fetch("api/builds/wowf/latest"))
    if info["product"] != "wowf":
        raise ValueError("Expected the live WoW Forever product")
    return info["version"]


def version(build):
    if not re.fullmatch(r"1\.[0-9]+\.[0-9]+\.[0-9]+", build):
        raise ValueError("Unexpected Forever version")
    return tuple(map(int, build.split(".")))


def rows(table, locale, build):
    data = fetch(f"db2/{table}/csv?build={build}&locale={locale}")
    return csv.DictReader(io.StringIO(data, newline=""), strict=True)


def names(table, field, build):
    columns = []
    for locale in LOCALES:
        column = {}
        for row in rows(table, locale, build):
            key = int(row["ID"])
            if key in column or key <= 0:
                raise ValueError(f"{table} {locale}: duplicate or invalid ID {key}")
            column[key] = row[field]
        columns.append(column)
    if not columns[0] or any(c.keys() != columns[0].keys() for c in columns):
        raise ValueError(f"{table} ID mismatch between locales")
    return {key: tuple(c[key] for c in columns) for key in columns[0]}


def lua(values):
    """All of them in one text, for size: a name that is the same as the one before it is left empty (Core/Locale.lua unpacks them)."""
    if any(not v.strip() or any(ord(char) < 32 or char == "|" for char in v) for v in values):
        raise ValueError(f"Check DB2 name: {values}")
    packed = ("" if index and v == values[index - 1] else v for index, v in enumerate(values))
    return json.dumps("|".join(packed), ensure_ascii=False)


def generate(build, baseline):
    links = {}
    for row in rows("UiMapAssignment", "enUS", build):
        area, ui_map = int(row["AreaID"]), int(row["UiMapID"])
        if area and links.setdefault(area, ui_map) != ui_map:
            raise ValueError(f"Conflicting map assignments for area {area}")
    if links.get(12) != 1429:
        raise ValueError("Missing or incorrect Forever map assignments")
    areas = names("AreaTable", "AreaName_lang", build)
    maps = names("UiMap", "Name_lang", build)
    categories = names("QuestSort", "SortName_lang", build)
    labels = [{r["BaseTag"]: r["TagText_lang"] for r in rows("GlobalStrings", locale, build)
               if r["BaseTag"] in ("OTHER", "QUESTS_LABEL")} for locale in LOCALES]
    other = [col["OTHER"] for col in labels]
    # Each table has a known term that differs from English in every other supported locale.
    for sample in (areas[12], maps[1429], categories[61], other):
        if sample[0] in sample[1:]:
            raise ValueError(f"Possible enUS fallback in localized DB2 export: {sample}")

    # A town and its instance can share every spelling. Prefer the mapped area, then the instance,
    # then the lowest ID. Keep distinct map labels even if the area names are identical.
    unique = {}
    # Include every new area, even unmapped instances, towns and IDs inserted below the old maximum.
    # The initial snapshot prevents importing over a thousand unrelated legacy subzones.
    for group in (links, INSTANCES, QUEST_AREAS, areas.keys() - baseline):
        for key in sorted(group):
            map_names = maps[links[key]] if key in links else areas[key]
            unique.setdefault((areas[key], map_names), key)

    lines = [
        f"-- Clean Quest Tracker: Blizzard's area, quest category and map names for WoW Forever {build}.",
        "-- Generated by python tools/zone_names.py from https://wago.tools/db2/. No downloads in game.",
        "",
        "local _, Q = ...",
        "",
        f"Q.ZoneLocales = {lua(LOCALES)}",
        "",
        "-- Positive keys are AreaTable IDs. Negative keys are QuestSort IDs. Zero is the fallback group. An empty name is the one before it.",
        "Q.ZoneNames = {",
        f"\t[0] = {lua(other)},",
    ]
    for key in sorted(unique.values()):
        lines.append(f"\t[{key}] = {lua(areas[key])},")
    for key, values in sorted(categories.items()):
        if not values[0].startswith("REUSE"):
            lines.append(f"\t[{-key}] = {lua(values)},")
    lines.extend(["}", "", "-- UiMap names that differ from AreaTable, keyed by area ID.", "Q.ZoneMapNames = {"])
    for area in sorted(unique.values()):
        if area in links and maps[links[area]] != areas[area]:
            lines.append(f"\t[{area}] = {lua(maps[links[area]])},")
    lines.append("}")
    legacy = [col["OTHER"] + " " + col["QUESTS_LABEL"] for col in labels]
    lines.extend(["", "-- Previous versions saved the fallback group under this combined label.",
                  f"Q.LegacyOtherZones = {lua(legacy)}"])
    return "\n".join(lines) + "\n"


def update(build, output=OUTPUT):
    current = output.read_text(encoding="utf-8")
    header, body = current.split("\n", 1)
    previous = header.split()[-1].removesuffix(".")
    if version(build) < version(previous):
        raise ValueError(f"Refusing to roll back from {previous} to {build}")
    baseline = set(map(int, BASELINE.read_text(encoding="ascii").split()))
    if len(baseline) != 1421:
        raise ValueError("Invalid initial Forever area snapshot")
    generated = generate(build, baseline)
    if generated.split("\n", 1)[1] == body:
        print(f"Forever {build}: no translation changes")
        return False
    # Fail closed if an incomplete export or changed alias would drop a saved group key.
    def keys(text):
        return set(re.findall(r"^\s*\[(-?\d+)\] =", text.split("Q.ZoneMapNames =")[0], re.M))

    missing = keys(current) - keys(generated)
    if missing:
        raise ValueError(f"Review removed group IDs before updating: {sorted(missing)}")
    output.write_text(generated, encoding="utf-8", newline="\n")
    print(f"Forever {build}: updated names for {len(LOCALES)} locales")
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", help="Use a specific Forever version instead of the latest live build")
    args = parser.parse_args()
    update(args.build or latest())


if __name__ == "__main__":
    main()
