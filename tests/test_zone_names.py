"""Offline tests for the daily Forever translation workflow."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import zone_names as zones


class TranslationTests(unittest.TestCase):
    def setUp(self):
        self.build = "1.60.1.71542"
        self.tables = {}
        for locale in zones.LOCALES:
            self.tables["UiMapAssignment", locale] = [{"AreaID": "12", "UiMapID": "1429"}]
            self.tables["UiMap", locale] = [{"ID": "1429", "Name_lang": "map-" + locale}]
            self.tables["AreaTable", locale] = [{"ID": "12", "AreaName_lang": "area-" + locale}]
            self.tables["QuestSort", locale] = [{"ID": "61", "SortName_lang": "sort-" + locale}]
            self.tables["GlobalStrings", locale] = [
                {"BaseTag": "OTHER", "TagText_lang": "other-" + locale},
                {"BaseTag": "QUESTS_LABEL", "TagText_lang": "quests-" + locale},
            ]
        self.enterContext(patch.object(zones, "INSTANCES", set()))
        self.enterContext(patch.object(zones, "QUEST_AREAS", set()))
        self.enterContext(patch.object(zones, "rows", side_effect=self.rows))
        self.file = Path(self.enterContext(tempfile.TemporaryDirectory())) / "ZoneNames.lua"
        self.before = zones.generate(self.build, {12})
        self.file.write_text(self.before, encoding="utf-8")

    def rows(self, table, locale, build):
        self.assertIn(build, (self.build, "1.60.2.72000"))
        return self.tables[table, locale]

    def test_build_only_change_does_not_open_pr(self):
        self.assertFalse(zones.update("1.60.2.72000", self.file))
        self.assertEqual(self.before, self.file.read_text(encoding="utf-8"))

    def test_new_unmapped_and_mapped_areas_in_all_languages(self):
        self.tables["UiMapAssignment", "enUS"].append({"AreaID": "90001", "UiMapID": "90002"})
        for locale in zones.LOCALES:
            self.tables["AreaTable", locale].extend([
                {"ID": "90001", "AreaName_lang": "area2-" + locale},
                {"ID": "90003", "AreaName_lang": 'text "quoted" ' + locale},
                {"ID": "90004", "AreaName_lang": "area-" + locale},
            ])
            self.tables["UiMap", locale].append({"ID": "90002", "Name_lang": "alias-" + locale})
        self.assertTrue(zones.update("1.60.2.72000", self.file))
        result = self.file.read_text(encoding="utf-8")
        for locale in zones.LOCALES:
            self.assertIn("area2-" + locale, result)
            self.assertIn("alias-" + locale, result)
            self.assertIn('text \\"quoted\\" ' + locale, result)
        self.assertIn("[90004]", result)  # Distinct map labels keep a shared area name identifiable.
        self.assertFalse(zones.update("1.60.2.72000", self.file))

    def test_translation_correction_in_same_build(self):
        self.tables["AreaTable", "deDE"][0]["AreaName_lang"] = "Korrektur"
        self.assertTrue(zones.update(self.build, self.file))
        self.assertIn("Korrektur", self.file.read_text(encoding="utf-8"))

    def test_incomplete_or_wrong_locale_leaves_previous_file_intact(self):
        for bad in ([], [{"ID": "12", "AreaName_lang": ""}], self.tables["AreaTable", "enUS"]):
            self.tables["AreaTable", "deDE"] = bad
            with self.assertRaises(ValueError):
                zones.update(self.build, self.file)
            self.assertEqual(self.before, self.file.read_text(encoding="utf-8"))

    def test_conflicting_map_assignments_do_not_depend_on_row_order(self):
        links = self.tables["UiMapAssignment", "enUS"]
        links.extend([links[0], {"AreaID": "0", "UiMapID": "1"}, {"AreaID": "0", "UiMapID": "2"}])
        self.assertFalse(zones.update(self.build, self.file))
        links.append({"AreaID": "12", "UiMapID": "999"})
        with self.assertRaisesRegex(ValueError, "Conflicting map assignments"):
            zones.update(self.build, self.file)

    def test_refuse_removal_of_a_saved_group(self):
        for locale in zones.LOCALES:
            self.tables["QuestSort", locale][0]["SortName_lang"] = "REUSE-" + locale
        with self.assertRaisesRegex(ValueError, "removed group IDs"):
            zones.update(self.build, self.file)

    def test_reject_other_products_and_old_or_malformed_versions(self):
        with patch.object(zones, "fetch", return_value='{"product":"wowt","version":"1.60.3.73000"}'):
            with self.assertRaises(ValueError):
                zones.latest()
        for build in ("1.60.1.71541", "12.3.1.71000", "1.60.2.72000&locale=enUS"):
            with self.assertRaises(ValueError):
                zones.update(build, self.file)
