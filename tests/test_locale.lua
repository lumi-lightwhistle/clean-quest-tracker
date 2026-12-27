-- Client language, migration from name-keyed folds, zone lookup, menus and search across languages.
local check = TEST.check

local expected = {
	enUS = "Elwynn Forest", deDE = "Wald von Elwynn", frFR = "Forêt d'Elwynn", esES = "Bosque de Elwynn",
	esMX = "Bosque de Elwynn", ptBR = "Floresta de Elwynn", ruRU = "Элвиннский лес", koKR = "엘윈 숲",
	zhCN = "艾尔文森林", zhTW = "艾爾文森林",
}

for locale, title in pairs(expected) do
	local Q = TEST.Client(nil, function(env)
		env.GetLocale = function() return locale end
		env.GetOSLocale = function() return "xxXX" end
	end)
	local key = Q.LogZone(title)
	check(locale .. " text detected and kept", Q.locale == locale and Q.db.zoneLanguage == "auto"
		and key == "zone:12" and Q.ZoneLabel(key) == title)
	check(locale .. " recognized English header", Q.ZoneLabel(Q.LogZone("Elwynn Forest")) == title)
	-- Cover every shared spelling, including any introduced by a future zone data refresh.
	for i, source in ipairs(Q.ZoneLocales) do
		if source == locale then
			for area, names in pairs(Q.ZoneNames) do
				if area > 0 and Q.ZoneKey(names[i]) == names[i] then
					Q.BeginZoneScan()
					local group = Q.LogZone(names[i], 2^30 + area)
					for j, target in ipairs(Q.ZoneLocales) do
						Q.db.zoneLanguage = target
						check(locale .. " area " .. area .. " to " .. target, Q.ZoneLabel(group) == names[j])
					end
				end
			end
		end
	end
	Q.BeginZoneScan()
	Q.db.zoneLanguage = "auto"
	if locale == "esES" or locale == "esMX" then
		local expectedKey = locale == "esMX" and "zone:2557" or "La Masacre"
		check(locale .. " distinguish shared spellings when possible", Q.LogZone("La Masacre") == expectedKey)
		Q.db.zoneLanguage = "enUS"
		check(locale .. " never guess between two English names", Q.ZoneLabel(expectedKey)
			== (locale == "esMX" and "Dire Maul" or "La Masacre"))
	end
end

-- The live English log has a single Blackmaw Hold group. Areas 1216 and 16554 differ only in German.
do
	local client = TEST.Client(nil, function(api) api.GetLocale = function() return "enUS" end end)
	local key = client.LogZone("Blackmaw Hold")
	client.db.collapsed[key] = true
	client.db.zoneLanguage = "frFR"
	check("ambiguous IDs agree on French", client.ZoneLabel(key) == "Repaire des Noiregueules")
	client.db.zoneLanguage = "zhCN"
	check("ambiguous IDs agree on Chinese", client.ZoneLabel(key) == "黑喉要塞")
	client.db.zoneLanguage = "deDE"
	check("keep the log heading on disagreement", client.ZoneLabel(key) == "Blackmaw Hold")
	client.db.zoneLanguage = "auto"
	check("shared display names leave the fold and identity intact", key == "Blackmaw Hold"
		and client.ZoneLabel(key) == key and client.db.collapsed[client.LogZone(key)])
end

-- Shared headings use the area encoded by the header, even with no visible quest beneath it.
do
	local hold = "Blackmaw Hold"
	local client, api = TEST.Client(nil, function(e) e.GetLocale = function() return "enUS" end end)
	client.db.zoneLanguage, client.db.collapsed[hold] = "deDE", true
	local dungeon = { title = hold, isHeader = true, headerSortKey = 2^30 + 16554 }
	local outdoor = { title = hold, isHeader = true, headerSortKey = 2^30 + 1216 }
	local future = { questID = 999999 }
	local log = { dungeon, future, { questID = 999998 } }
	api.WOW.log, api.WOW.watches = log, { future.questID }
	local internal = client.Tracker._internal
	local function Draw()
		local groups = internal.Group(internal.Collect())
		return groups[1].label, groups[1].name
	end
	local label, key = Draw()
	check("new quests use the dungeon's header", label == "Die Schwarzschlundfeste" and key == hold)
	local watched, rest = client.Tracker.ZoneQuests(key)
	check("header lookup keeps the menu, fold and bulk actions", client.ZoneLabel(key) == label
		and client.db.collapsed[key] and client.db.zoneOf[future.questID] == key
		and watched[1] == future.questID and rest[1] == 999998)
	log[1] = outdoor
	check("same quests and spelling can use the other area's label", Draw() == "Schwarzschlundfeste")
	log[3] = dungeon
	check("two different headers sharing a spelling do not pick the first area", Draw() == hold)
	log[1], log[3] = dungeon, outdoor
	check("conflicting headers are independent of log order", Draw() == hold)
	client.db.zoneLanguage = "frFR"
	check("both areas can still agree on a translation", Draw() == "Repaire des Noiregueules")
	client.db.zoneLanguage = "deDE"
	log[1], log[2], log[3] = future, dungeon, nil
	dungeon.isCollapsed = true
	check("a folded header with no children still resolves a cached group", Draw() == "Die Schwarzschlundfeste")
	log[1], log[2] = dungeon, future
	dungeon.isCollapsed = false
	api.WOW.secret[2^30 + 16554] = true
	check("restricted header data is ignored", Draw() == hold)
	api.WOW.secret[2^30 + 16554] = nil
	dungeon.headerSortKey = nil
	future.questID, api.WOW.watches[1] = 92343, 92343
	check("missing keys clear prior evidence even for a known dungeon quest", Draw() == hold)
	dungeon.headerSortKey = "not a sort key"
	check("malformed header data is harmless", Draw() == hold)
	dungeon.headerSortKey = 2^30 + 2557
	check("an unrelated area cannot rename a zone", Draw() == hold)
	dungeon.headerSortKey = 16554
	check("a number without the area flag is not an area header", Draw() == hold)
	dungeon.headerSortKey = 2^30 + 16554
	log[3] = { isHeader = true, title = hold }
	check("a second unresolved header makes the group ambiguous", Draw() == hold)
	for _, row in ipairs({
		{ "esES", "enUS", "La Masacre", 2557, "Dire Maul" },
		{ "esES", "enUS", "La Masacre", 3217, "The Maul" },
		{ "deDE", "frFR", "Dalaran", 16544, "Cité de Dalaran" },
		{ "deDE", "frFR", "Dalaran", 279, "Dalaran" },
		{ "frFR", "deDE", "Ruines de Lordaeron", 153, "Ruinen von Lordaeron" },
		{ "zhCN", "deDE", "黑喉要塞", 16554, "Die Schwarzschlundfeste" },
		{ "enUS", "deDE", "Ruins of Lordaeron", 16611, "Die Ruinen von Lordaeron" },
		{ "enUS", "frFR", "Dalaran", 16544, "Dalaran" }, -- already unique in English
	}) do
		local c = TEST.Client(nil, function(e) e.GetLocale = function() return row[1] end end)
		c.db.zoneLanguage = row[2]
		local zone = c.LogZone(row[3], 2^30 + row[4])
		check("resolve " .. row[3] .. " for area " .. row[4], c.ZoneLabel(zone) == row[5])
	end
end

do
	-- A raw heading saved before a new zone's data shipped must keep its fold on the next login.
	local client = TEST.Client({ schema = 7, collapsed = { ["Elwynn Forest"] = true, ["zone:40"] = true },
		collapsedBeforeFocus = { ["Elwynn Forest"] = true }, zoneOf = { [8] = "Elwynn Forest" } }, function() end)
	check("a translation update preserves folds and remembered zones", client.db.collapsed["zone:12"]
		and client.db.collapsed["zone:40"] and client.db.collapsedBeforeFocus["zone:12"]
		and client.db.zoneOf[8] == "zone:12")
end

local old = {
	schema = 6, zoneLanguage = "unsupported", focusZone = true, width = 428,
	collapsed = { ["Forêt d'Elwynn"] = true, ["Autre Quêtes"] = true, ["Custom group"] = true },
	collapsedBeforeFocus = { ["Marche de l'Ouest"] = true },
	zoneOf = { [8] = "Elwynn Forest", [9] = "Marche de l'Ouest (Westfall)" },
}
local Q, env = TEST.Client(old, function(api)
	api.GetLocale = function() return "deDE" end
	api.GENERAL, api.LANGUAGE, api.DEDE = "Allgemein", "Sprache", "Deutsch"
	api.OTHER, api.QUEST_LOG_TRACK_ALL = "Anderes", "Alle verfolgen"
	api.C_Map.GetAreaInfo = function(id)
		if id == 12 then return "Wald von Elwynn" end
		if id == 33 then return "restricted" end
		error("missing")
	end
	api.WOW.secret.restricted = true
end)
local db, O, T, wow = Q.db, Q.Options, Q.Tracker, env.WOW
do
	-- Switching scripts can reset a pooled heading to the new font's default height.
	local block, font = env.CreateFrame("Frame"), env.CreateFrame("Frame")
	block.HeaderText, block.qcRule, block.qcCount, block.qcChevron = font, block, block, block
	block.qcChevronTarget = -math.pi / 2
	function block:SetHeader(label)
		font.label, font.height, self.height = label, 12, 12
	end
	function font:SetFontHeight(size) self.height = size end
	function font:GetHeight() return self.height end
	-- The line under a heading: one unit, rounded up to whole screen pixels at every scale.
	local line, scale
	function block:SetHeight(height) line = height end
	function block:GetEffectiveScale() return scale end
	env.GetPhysicalScreenSize = function() return 2560, 1440 end
	for _, case in ipairs({ { 0.4, 1 }, { 768 / 1440, 1 }, { 0.9, 2 }, { 2 * 768 / 1440, 2 }, { 1.2, 3 } }) do
		scale = case[1]
		T.StyleZone(block, { name = "Hyjal", label = "Mount Hyjal", quests = {} })
		local pixels = line * scale * 1440 / 768
		check("heading line is " .. case[2] .. " whole pixels at scale " .. scale, math.abs(pixels - case[2]) < 1e-6, pixels)
	end
	local size = math.max(Q.Get("zoneSize"), Q.Get("fontSize") + 1)
	for _, name in ipairs({ "海加尔山", "Mount Hyjal" }) do
		T.StyleZone(block, { name = "Hyjal", label = name, quests = {} })
		check("size and measure the new heading " .. name, font.label == name and font.height == size and block.height == size + 7)
	end
	-- In a border it stands on a band, which has the lines: as tall as that, and without its own.
	local rule, was = nil, db.border
	function block.qcRule:SetShown(shown) rule = shown end
	db.border = true
	Q.ReadLook()
	T.StyleZone(block, { name = "Hyjal", label = "Mount Hyjal", quests = {} })
	check("a heading in a border is a band", block.height == Q.Frame.ThemeSpacing().band and block.height > size + 7 and rule == false, block.height)
	db.border = was
	Q.ReadLook()
	T.StyleZone(block, { name = "Hyjal", label = "Mount Hyjal", quests = {} })
	check("and without one it has its own line again", block.height == size + 7 and rule == true, block.height)
	local rowDrawn, measured = T.RowDrawn, nil
	T.RowDrawn = function(_, has) measured = has end
	T.StyleZone(block, { name = "Hyjal", label = "Mount Hyjal", quests = {} })
	check("a heading that has its height is done", measured == true)
	function font:GetHeight() return 0 end -- its font is still loading
	T.StyleZone(block, { name = "Hyjal", label = "Mount Hyjal", quests = {} })
	check("one that hasn't is drawn again", measured == false)
	T.RowDrawn = rowDrawn
end
local I = T._internal
local elwynn, westfall = Q.ZoneKey("Elwynn Forest"), Q.ZoneKey("Westfall")
check("L1 settings migrated", db.schema == Q.SCHEMA and db.width == 428 and db.focusZone and db.zoneLanguage == "auto")
check("L2 saved folds and unknown headings", db.collapsed[elwynn] and db.collapsed[Q.OTHER_ZONE]
	and db.collapsed["Custom group"] and db.collapsedBeforeFocus[westfall])
check("L3 cached headings follow the client", db.zoneOf[8] == elwynn and db.zoneOf[9] == westfall
	and Q.ZoneLabel(db.zoneOf[8]) == "Wald von Elwynn" and Q.ZoneLabel(db.zoneOf[9]) == "Westfall")
check("L4 unknown and ambiguous names stay intact", Q.ZoneLabel(Q.LogZone("Custom group")) == "Custom group"
	and Q.ZoneKey("La Masacre") == "La Masacre")
check("L5 a secret area uses Blizzard's bundled name", Q.ZoneLabel("zone:33") == "Schlingendorntal")
check("L6 no concatenated English grammar", Q.ZoneLabel(Q.OTHER_ZONE) == "Anderes")
local spec = O.SETTINGS.zoneLanguage
local choices = O.Options(spec)
check("L7 the game's language and ten others to choose from, each by its own name", #choices == 11 and choices[1][1] == "auto"
	and choices[2][2] == Q.LocaleName(Q.ZoneLocales[1]))
local choose = {}
for index, code in ipairs(Q.ZoneLocales) do
	choose[code] = function() O.Set(spec, choices[index + 1][1]) end
	choose[code]()
	check("L10 " .. code .. " uses the right column", db.zoneLanguage == code and Q.ZoneLabel(elwynn) == expected[code])
end
O.Set(spec, "auto")
check("L11 auto restored without changing folds", db.zoneLanguage == "auto" and db.collapsed[elwynn])

wow.log = {
	{ title = "Wald von Elwynn", isHeader = true }, { questID = 8 }, { questID = 10 },
	{ title = "Westfall", isHeader = true }, { questID = 9 },
	{ title = "Krieger", isHeader = true }, { questID = 11 },
	{ title = "restricted", isHeader = true }, { questID = 12 },
	{ title = "", isHeader = true }, { questID = 13 },
}
wow.watches = { 8, 9, 11, 12, 13 }
wow.zone = { real = "Wald von Elwynn" }
T.ReadWhere()
T.ToggleFocus()
check("L12 leaving focus restores the migrated snapshot", db.collapsed[westfall] and not db.collapsed[elwynn])
choose.frFR()
local groups, here = I.Group(I.Collect())
check("L13 the current zone is pinned under its translated name", here == elwynn and groups[1].name == here
	and groups[1].label == expected.frFR)
check("L14 class grouping stays separate", groups[2].label == "Guerrier" and groups[3].name == westfall)
check("L15 secret and blank headings go to Other, last", groups[4].label == "Autre" and TEST.ids(groups[4].quests) == "12,13")
env.Enum.CollationStrength = { Tertiary = 2 }
env.C_Intl = { GetSortKey = function(label, strength)
	assert(strength == 2)
	return label == "Guerrier" and "z" or "a"
end }
groups = I.Group(I.Collect())
check("L15a client collation uses displayed headings and keeps current first", groups[1].name == here
	and groups[2].name == westfall and groups[3].label == "Guerrier" and groups[4].name == Q.OTHER_ZONE)
wipe(Q.Tracker._internal.sortKeys) -- a key the client gave once is kept
env.C_Intl.GetSortKey = function(label) return label == "Guerrier" and "restricted" or "z" end
groups = I.Group(I.Collect())
check("L15b a secret sort key restores plain sorting", groups[2].label == "Guerrier")
env.C_Intl = nil
local menuTitle, run
Q.Frame.OpenMenu = function(_, generator)
	generator(nil, {
		CreateTitle = function(_, title) menuTitle = title end,
		CreateButton = function(_, text, action) if text == "Alle verfolgen" then run = action end end,
	})
end
T.OpenZoneMenu({ qcZone = here })
check("L16 the menu uses the visible name and client actions", menuTitle == expected.frFR and run)
run()
check("L17 bulk tracking uses the original group", wow.watches[1] == 10 and #wow.watches == 6)
local actual = env.C_QuestLog.AddQuestWatch
env.C_QuestLog.RemoveQuestWatch(10)
env.C_QuestLog.AddQuestWatch = function() return false end
T.TrackZone(here)
check("L18 partial tracking reports the visible zone", wow.printed[1]:find(expected.frFR, 1, true))
env.C_QuestLog.AddQuestWatch = actual

-- Run the real list filtering and grouping, replacing only the drawing calls.
env.GetNumQuestLeaderBoards = function() return 0 end
local shown, zone = {}, nil
local module = {
	WatchMoney = function() end, GetBlock = function() return {} end, AnchorBlock = function() end,
	LayoutBlock = function() return true end,
	QCQuest = function(_, quest) shown[#shown + 1] = quest return true end,
}
T.StyleZone = function(_, group) zone = group.label end
db.searchZones, db.showUntracked = true, true
T.SetSearch("Elwynn")
I.LayoutContents(module)
check("L19 search includes the whole translated zone", zone == expected.frFR and TEST.ids(shown) == "8,10")
T.SetSearch("Wald")
I.LayoutContents(module)
check("L20 hidden source label doesn't match", module.qcCount == 0)
choose.deDE()
I.LayoutContents(module)
check("L21 same filter after switching languages", module.qcCount == 2 and zone == expected.deDE)
T.SetSearch("")
wow.secret[8], wow.secret[10] = true, true
local tracked, untracked = T.ZoneQuests(elwynn)
check("L21b bulk actions skip unreadable quest IDs", #tracked == 0 and #untracked == 0)
check("L21c collection skips the same quests", #I.Collect() == 4)
wow.secret[8], wow.secret[10] = nil, nil
choose.esES()
check("L22 two headings can share a translation", Q.ZoneLabel(Q.LogZone("Dire Maul")) == "La Masacre"
	and Q.ZoneLabel(Q.LogZone("The Maul")) == "La Masacre" and Q.ZoneKey("Dire Maul") ~= Q.ZoneKey("The Maul"))
local nextSession = TEST.Client(db, function(api) api.GetLocale = function() return "koKR" end end)
check("L23 saved choice and folds persist", nextSession.db.zoneLanguage == "esES" and nextSession.db.collapsed[westfall]
	and nextSession.ZoneLabel(elwynn) == expected.esES)
nextSession.ResetSettings()
check("L24 reset follows the new client", nextSession.db.zoneLanguage == "auto" and nextSession.ZoneLabel(elwynn) == expected.koKR)

for _, case in ipairs({ "missing", "error", "secret", "unknown", "enGB" }) do
	local client = TEST.Client(nil, function(api)
		api.WOW.secret.secret = true
		if case ~= "missing" then
			api.GetLocale = function()
				if case == "error" then error("unavailable") end
				return case == "unknown" and "xxXX" or case
			end
		end
	end)
	local key = client.LogZone("Unknown header")
	check("L25 " .. case .. " locale keeps client text", client.ZoneLabel(key) == "Unknown header"
		and client.db.zoneLanguage == "auto" and client.locale == ({ enGB = "enUS", unknown = "xxXX" })[case])
end
