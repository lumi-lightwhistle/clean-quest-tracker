-- Themes (Core/Themes.lua): what each one starts from, that the player can change any of it and each theme keeps its own
-- changes, and what carries over from older versions. Backgrounds, the light behind a hovered quest, and that every picture
-- they draw is in Media.
local Q, T, F, check = TEST.Q, TEST.T, TEST.Q.Frame, TEST.check
local db = Q.db
local ROOT = rawget(_G, "CQT_ROOT") or "."

-- The settings that make up a look: each theme has its own of them.
local LOOK = {}
for key in pairs(Q.Resolve("original")) do
	if key ~= "theme" and key ~= "own" and key ~= "flags" and key ~= "colors" then
		LOOK[#LOOK + 1] = key
	end
end
table.sort(LOOK)
local saved, savedThemes = { theme = db.theme, questHover = Q.Get("questHover"), fontSize = Q.Get("fontSize") }, db.themes
for _, key in ipairs(LOOK) do
	saved[key] = db[key]
end
-- Nothing changed in any theme, and none on.
local function Fresh()
	db.themes = {}
	for _, key in ipairs(LOOK) do
		db[key] = Q.defaults[key]
	end
	Q.SetTheme("original")
end
Fresh()

local function Hex(color)
	return ("%02x%02x%02x"):format(color.r * 255 + 0.5, color.g * 255 + 0.5, color.b * 255 + 0.5)
end
local function Same(color, hex)
	return Hex(color) == hex
end

-- How many settings of a theme the player changed, as the settings window sees it, and how many of them are colours. `add` is the add-on.
local function Changes(add, theme)
	local O, all, colors = add.Options, 0, 0
	add.WithLook(add.Resolve(theme), function()
		for id, spec in pairs(O.SETTINGS) do
			local one = O.HOME[id].group == "module" and O.IsChanged(spec) and 1 or 0
			all, colors = all + one, colors + (spec.kind == "colour" and one or 0)
		end
	end)
	assert(O.IsModuleChanged(theme) == (all > 0), "IsModuleChanged")
	return all, colors
end

------------------------------------------------------------------------------------------------------------------------
-- The plain tracker
------------------------------------------------------------------------------------------------------------------------
check("M1 a new player has no theme on", Q.defaults.theme == "original" and Q.THEMES[1].key == "original" and Q.THEMES[2].key == "framed" and Q.Look() == nil)
Q.Set("colorZone", "abcdef")
check("M2 the plain tracker draws the player's own settings", Q.Look() == nil and Same(Q.Color("colorZone"), "abcdef")
	and db.colorZone == "abcdef" and Q.TextEdge() == nil and Q.OpacityKey() == "opacity" and not Q.HasThemeColor("zoneShade"))
check("M3 what belongs to a look, and nothing else", table.concat(LOOK, " ") == "backdrop background badgeStyle bandColor "
	.. "barGap barHeight barStyle bars boldZones border borderFinish borderWeight colorBadge colorBar colorCount colorDone colorHead colorObjective colorTitle "
	.. "colorUntracked colorZone cornerSize difficulty effect effectPlace effectStrength focusEffect fontSize framedFill framedTitle headMap "
	.. "indent markerStyle opacity padding partyStyle pictureOpacity poiIndent poiSize poiStyle pressedColor questGap questHover questMap scrollBar scrollColor showFocusIcons showHeadMap showQuestMap spacing "
	.. "textEdge titleEdge titleIcons titlePicture titleStyle untrackedMarker zoneEdge zoneGap zonePad zoneSize zoneStyle", table.concat(LOOK, " "))
local wrong = {}
for _, key in ipairs(LOOK) do
	wrong[#wrong + 1] = Q.defaults[key] == nil and key or nil
end
check("M3b each has a default", #wrong == 0, table.concat(wrong, " "))
check("M4 the plain tracker leaves a goal's words alone", T.MarkGoal("7/10 Crystals") == "7/10 Crystals")

------------------------------------------------------------------------------------------------------------------------
-- A theme, and changing it
------------------------------------------------------------------------------------------------------------------------
Q.SetAll({ colorDone = "123456", colorObjective = "654321", border = false, borderWeight = 3.5, cornerSize = 4, difficulty = false })
Q.SetTheme("adventurer")
check("M5 a theme starts from its own look, and the plain tracker's stays saved", Same(Q.Color("colorZone"), "ffd100")
	and Same(Q.Color("colorObjective"), "cccccc") and Q.Get("poiStyle") == "button" and Q.Get("borderFinish") == "polished"
	and Q.Get("border") == true and Q.Get("borderWeight") == 2.5 and Q.Get("cornerSize") == 10 and Q.Get("difficulty") == true
	and db.colorZone == "abcdef" and db.colorObjective == "654321" and db.poiStyle == "game" and db.border == false
	and db.borderWeight == 3.5 and db.cornerSize == 4 and db.difficulty == false)
check("M6 what it has no say in is as it comes, whatever Original has", Same(Q.Color("colorDone"), Q.defaults.colorDone))
Q.SetAll({ colorDone = "00ff00", border = false })
local kept = db.colorDone .. " " .. tostring(db.border)
Q.SetTheme("original")
Q.SetAll({ colorDone = "0000ff", colorUntracked = "0000ff" })
Q.SetTheme("adventurer")
check("M6b neither changes the other", kept == "123456 false" and Same(Q.Color("colorDone"), "00ff00")
	and Same(Q.Color("colorUntracked"), Q.defaults.colorUntracked) and Q.Get("border") == false, kept)
check("M7 its background uses the darkness of the pictures", Q.OpacityKey() == "pictureOpacity" and Q.Get("pictureOpacity") == 0.86)
Q.SetTheme("thunder")
check("M7b the other one has its own", Same(Q.Color("colorZone"), "fff7d9") and Q.Get("borderFinish") == "bluff" and Q.Get("border") == true
	and Q.Background().key == "plains" and Same(Q.Color("colorDone"), Q.defaults.colorDone))

Fresh()
Q.Set("colorZone", "abcdef")
Q.SetTheme("adventurer")
Q.Set("colorZone", "ff8800")
local seen = { Hex(Q.Color("colorZone")), db.colorZone }
Q.SetTheme("original")
seen[3] = Hex(Q.Color("colorZone"))
Q.SetTheme("adventurer")
seen[4] = Hex(Q.Color("colorZone"))
check("M8 every colour can be changed, and each theme remembers its own", table.concat(seen, " ") == "ff8800 abcdef abcdef ff8800",
	table.concat(seen, " "))
Q.SetAll({ fontSize = 15, bars = false, questGap = 9, badgeStyle = "chip" })
Q.Set("grouping", false)
seen = Q.Get("fontSize") .. " " .. tostring(Q.Get("bars")) .. " " .. Q.Get("questGap") .. " " .. Q.Get("badgeStyle") .. " " .. db.fontSize
Q.SetTheme("thunder")
seen = seen .. ", " .. Q.Get("fontSize") .. " " .. tostring(Q.Get("bars")) .. " " .. Q.Get("questGap") .. " " .. Q.Get("badgeStyle")
check("M8b sizes, bars, spacing and the badge are a module's own too; what the tracker does is the same in all of them",
	seen == "15 false 9 chip 13, 13 true 4 pill" and Q.Get("grouping") == false, seen)
Q.Set("grouping", true)
Q.SetTheme("adventurer")
check("M8d a preset is only the module's in use", Q.PresetName() == "custom" and Q.Resolve("thunder").questGap == 4)
Q.ApplyPreset("compact")
seen = Q.PresetName()
Q.SetTheme("original")
seen = seen .. " " .. Q.PresetName()
check("M8e and so is its name", seen == "compact comfortable", seen)
Q.SetTheme("adventurer")
for _, key in ipairs({ "bars", "badgeStyle", "fontSize", "zoneSize", "spacing", "questGap", "zoneGap", "zonePad", "indent", "poiIndent", "barGap", "poiSize" }) do
	Q.Set(key, Q.Own(key))
end
Q.Set("colorZone", "ffd100")
check("M8c choosing the theme's own is no change", next(db.themes.adventurer.changes) == nil and Changes(Q, "adventurer") == 0
	and Q.Own("colorZone") == "ffd100")

-- Everything a theme says can be read: Q.Color falls back quietly for a colour it can't.
for _, theme in ipairs({ "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(theme)
	local colours, wrong = 0, {}
	for name, hex in pairs(Q.Look().colors) do
		colours = colours + 1
		wrong[#wrong + 1] = not Same(Q.Color(name), hex) and name or nil
	end
	for _, name in ipairs({ "zoneShade", "zoneLine", "goalCount", "goalDone", "badgeNumber", "fold", "icon", "rule",
		"barStart", "barTip", "barTrack", "timer", "strip", "hoverLight", "hoverBright", "difficulty0", "difficulty1", "difficulty2",
		"difficulty3", "difficulty4" }) do
		wrong[#wrong + 1] = not Q.HasThemeColor(name) and name or nil
	end
	check("M9 every colour a theme draws with is there and can be read, " .. theme, colours == 20 and #wrong == 0,
		colours .. " colours, wrong: " .. table.concat(wrong, ", "))
	wrong = {}
	for key, value in pairs(Q.Look().starts) do
		local fine = Q.Resolve("original")[key] ~= nil and type(value) == type(Q.defaults[key])
		if key:find("^color") then
			fine = fine and Same(Q.Color(key), value)
		end
		wrong[#wrong + 1] = not fine and key or nil
	end
	check("M9b and every setting it starts from, " .. theme, #wrong == 0 and T.PoiStyle() == Q.Look().starts.poiStyle
		and Q.Background().key == Q.Look().starts.background and F.BorderFinish() == Q.Look().starts.borderFinish
		and Q.TextEdge() == "SHADOW", table.concat(wrong, " "))
end
local lit = Q.Color("colorObjective")
check("M9c a hovered goal can go back to its own colour", lit.reverse.reverse == lit)

-- Some of a theme's colours go with one of the player's: the theme's own until that one is changed, then made from it.
for theme, done in pairs({ adventurer = "colorDone", thunder = "colorObjective", darnassus = "colorObjective" }) do
	local stuck = {}
	Q.SetTheme(theme)
	-- A finished goal in Adventurer is always in the player's own colour for finished quests.
	for name, key in pairs({ zoneShade = "colorZone", zoneLine = "colorZone", goalCount = "colorObjective", goalDone = done,
		badgeNumber = "colorBadge", barStart = "colorBar", barTip = "colorBar" }) do
		local before, own = Hex(Q.Color(name)), Q.IsFollowing(name)
		Q.Set(key, "cc2211")
		local red = Q.Color(name)
		if Hex(red) == before or red.r <= red.b or own ~= (key == "colorDone") or not Q.IsFollowing(name) then
			stuck[#stuck + 1] = name
		end
		Q.Set(key, Q.Own(key))
		if key ~= "colorDone" and Hex(Q.Color(name)) ~= before then
			stuck[#stuck + 1] = name .. " stays"
		end
	end
	check("M9d the colours beside one follow it, and go back with it, " .. theme, #stuck == 0, table.concat(stuck, ", "))
end
Q.SetTheme("adventurer")
Q.Set("colorZone", "cc2211")
check("M9e the line under a zone is its heading's colour", Same(Q.Color("zoneLine"), "cc2211"), Hex(Q.Color("zoneLine")))
Fresh()

-- What the player changed: how much, and putting it back.
local function Count(theme)
	return table.concat({ Changes(Q, theme) }, " of them colours: ")
end
Q.SetTheme("adventurer")
Q.SetAll({ colorZone = "cc2211", colorBar = "cc2211" })
local counts = { Count("adventurer") }
Q.SetAll({ difficulty = false, colorTitle = "cc2211", backdrop = true, background = "charcoal", border = true, borderFinish = "dark" })
counts[2] = Count("adventurer")
counts[3] = Count("original")
check("M10o changes are counted as the player makes them: a colour or by difficulty is one, as is a background or none",
	table.concat(counts, "; ") == "2 of them colours: 2; 5 of them colours: 3; 0 of them colours: 0", table.concat(counts, "; "))
Q.SetTheme("original")
Q.Set("colorZone", "abcdef")
Q.SetTheme("adventurer")
local before = Q.Snapshot()
Q.ResetModule()
local reset = Count("adventurer") .. " " .. Hex(Q.Color("colorZone")) .. " " .. Q.Get("background") .. " " .. tostring(Q.Get("border"))
	.. " " .. db.colorZone
check("M10p all of it can be put back, in that theme only", reset == "0 of them colours: 0 ffd100 lamplight true abcdef", reset)
Q.PutBack(Q.ChangedSince(before))
check("M10q and that can be undone", Count("adventurer") == "5 of them colours: 3" and Same(Q.Color("colorTitle"), "cc2211")
	and Q.Get("background") == "charcoal" and Q.Get("borderFinish") == "dark", Count("adventurer"))
Q.SetTheme("original")
Q.SetAll({ poiStyle = "button", backdrop = true })
Q.Set("fontSize", 15)
before = Q.Snapshot()
Q.ResetModule()
reset = Count("original") .. " " .. db.colorZone .. " " .. db.poiStyle .. " " .. tostring(db.backdrop) .. " " .. Q.Get("fontSize")
Q.PutBack(Q.ChangedSince(before))
check("M10r the same on the plain tracker, sizes too", reset == "0 of them colours: 0 d9b04a game false 13"
	and db.colorZone == "abcdef" and db.poiStyle == "button" and db.backdrop == true and Count("adventurer") == "5 of them colours: 3", reset)
Fresh()
Q.Set("fontSize", saved.fontSize)
Q.SetTheme("adventurer")

-- A goal's count is brighter than its words, wherever the count stands; words without one are left alone.
local function Marked(text)
	return (T.MarkGoal(text):gsub("|c%x%x%x%x%x%x%x%x", "<"):gsub("|r", ">"))
end
check("M10 the count is picked out of a goal", Marked("7/10 Crystals") == "<7/10> Crystals"
	and Marked("Crystals: 7/10") == "Crystals: <7/10>" and Marked("Speak to Marshal") == "Speak to Marshal",
	Marked("7/10 Crystals") .. " | " .. Marked("Crystals: 7/10"))
check("M10b spaces and thousands belong to it; text with colours of its own is left alone", Marked("Ours : 3 / 8") == "Ours : <3 / 8>"
	and Marked("1,200/5,000 Honor") == "<1,200/5,000> Honor" and Marked("Ours\194\160: 3\194\160/\194\1608") == "Ours\194\160: <3\194\160/\194\1608>"
	and T.MarkGoal("|cffffd1003/8|r Wolves") == "|cffffd1003/8|r Wolves", Marked("Ours : 3 / 8") .. " | " .. Marked("1,200/5,000 Honor"))

-- Text edges: put on in a theme, taken off after it, and following a font whose size the game changes.
local made
local font = CreateFrame("Frame", "CQT_TEST_FONT")
function font:GetFont() return "file", font.size, "" end
local text = CreateFrame("Frame")
function text:SetFontObject(name) made, self.size = name, name == "CQT_TEST_FONT" and font.size or 12 end
function text:SetFont(_, size, flags) made, self.size = size .. flags, size end
function text:GetFont() return "file", self.size or 14, "" end
font.size = 14
Q.Set("textEdge", "outline")
Q.PaintEdge(text, "CQT_TEST_FONT")
local first = made
font.size = 18
Q.PaintEdge(text, "CQT_TEST_FONT")
local second = made
Q.SetTheme("original")
Q.PaintEdge(text, "CQT_TEST_FONT")
check("M10c a theme's text edge follows its font and comes off after", first == "14OUTLINE" and second == "18OUTLINE"
	and made == "CQT_TEST_FONT", ("%s %s %s"):format(tostring(first), tostring(second), tostring(made)))
Q.SetTheme("adventurer")
Q.PaintEdge(text, "CQT_TEST_FONT")
check("M10e and goes back on at the same size", made == "18OUTLINE", tostring(made))
Q.SetTheme("original")
made = nil
Q.PaintEdge(CreateFrame("Frame"), "CQT_TEST_NO_FONT")
check("M10d text that never had one is not touched", made == nil)

-- The Text edge setting: one for each theme, and what each choice does to a line of text.
local function Edges(original, adventurer)
	local out = {}
	for index, theme in ipairs({ "original", "adventurer" }) do
		Q.SetTheme(theme)
		Q.Set("textEdge", ({ original, adventurer })[index] or Q.Own("textEdge"))
		out[index] = Q.Get("textEdge") .. "=" .. tostring(Q.TextEdge())
	end
	return table.concat(out, " ")
end
local edges = Edges()
check("M10f each theme starts with the edge it always had", edges == "game=nil shadow=SHADOW", edges)
edges = Edges("shadow", "outline")
check("M10g and keeps its own", edges == "shadow=SHADOW outline=OUTLINE", edges)
edges = Edges("sparkly", "sparkly")
check("M10h one this version doesn't know is the theme's usual", edges == "game=nil shadow=SHADOW", edges)

local line = CreateFrame("Frame")
line.flags, line.offset, line.color, line.sets = "", { 1, -1 }, { 0, 0, 0, 1 }, 0
function line:GetFont() return "file", self.size or 12, self.flags end
function line:SetFont(_, size, flags) self.size, self.flags = size, flags end
function line:GetShadowOffset() return self.offset[1], self.offset[2] end
function line:GetShadowColor() return self.color[1], self.color[2], self.color[3], self.color[4] end
function line:SetShadowOffset(x, y) self.offset, self.sets = { x, y }, self.sets + 1 end
function line:SetShadowColor(...) self.color = { ... } end
function line:SetTextColor() end
local function Drawn()
	return ("%s %s,%s %s"):format(line.flags == "" and "plain" or line.flags, line.offset[1], line.offset[2], line.color[1])
end
Q.Font(line, 13)
check("M10i the game's own edge leaves the shadow alone", Drawn() == "plain 1,-1 0" and line.sets == 0, Drawn())
Q.Font(line, 13, "SHADOW")
Q.Font(line, 14, "SHADOW")
check("M10j a deep shadow is the font's own, further out, and set once", Drawn() == "plain 1.5,-1.5 0" and line.sets == 1, Drawn())
Q.Font(line, 14, "OUTLINE")
check("M10k an outline puts the font's shadow back", Drawn() == "OUTLINE 1,-1 0", Drawn())
Q.Font(line, 14)
check("M10l and the game's own takes the outline off", Drawn() == "plain 1,-1 0", Drawn())

-- Bold zone headings are a shadow too: they come before a deep one, and wait while there is an outline.
local arrow = CreateFrame("Frame")
function arrow:SetDesaturated() end
function arrow:SetVertexColor() end
local zone, gold, bold = { HeaderText = line, qcChevron = arrow }, { r = 0.5, g = 0.4, b = 0.3 }, {}
Q.SetTheme("original")
Q.Set("boldZones", true)
for index, edge in ipairs({ "game", "shadow", "outline", "game" }) do
	Q.Set("zoneEdge", edge)
	Q.Font(line, 15, Q.TextEdge("zoneEdge"))
	T.PaintZone(zone, gold)
	bold[index] = Drawn()
end
check("M10m bold headings with each edge", table.concat(bold, "; ")
	== "plain 1,0 0.5; plain 1,0 0.5; OUTLINE 1,-1 0; plain 1,0 0.5", table.concat(bold, "; "))
Q.SetAll({ boldZones = false, zoneEdge = "shadow", textEdge = "outline", titleEdge = "game" })
Q.Font(line, 15, Q.TextEdge("zoneEdge"))
T.PaintZone(zone, gold)
check("M10n without bold they have their own edge, whatever the quests and the title have", Drawn() == "plain 1.5,-1.5 0", Drawn())
made = nil
font.size = 14
local other = CreateFrame("Frame")
other.SetFontObject, other.SetFont, other.GetFont = text.SetFontObject, text.SetFont, text.GetFont
Q.PaintEdge(other, "CQT_TEST_FONT", "titleEdge")
local plain = made
Q.Set("titleEdge", "outline")
Q.PaintEdge(other, "CQT_TEST_FONT", "titleEdge")
check("M10o and so has the title", plain == nil and made == "14OUTLINE", tostring(plain) .. " " .. tostring(made))
Q.SetAll({ textEdge = "game", titleEdge = "game", zoneEdge = "game" })

Fresh()
Q.Set("colorZone", "abcdef")
Q.SetTheme("sparkly")
check("M11 a theme this version doesn't know is the plain tracker", Q.Look() == nil and Q.ThemeKey() == "original"
	and Same(Q.Color("colorZone"), "abcdef"))
Q.SetTheme("original")

-- A sample in the settings is drawn in a look of its own, and the one in use comes back even if the drawing fails.
local inside
Q.WithLook(Q.Resolve("adventurer"), function(what)
	inside = Q.ThemeKey() .. " " .. what .. " " .. Hex(Q.Color("colorZone")) .. " " .. Q.Get("poiStyle") .. " " .. tostring(Q.TextEdge())
end, "sample")
local fails = not pcall(Q.WithLook, Q.Resolve("adventurer"), function()
	error("stop")
end)
check("M12 a sample's look ends with the sample", inside == "adventurer sample ffd100 button SHADOW" and fails and Q.Look() == nil
	and Same(Q.Color("colorZone"), "abcdef"), inside)
local trying = Q.Resolve("adventurer", { colorZone = "cc2211", backdrop = true, border = false })
check("M12b trying something saves nothing", Same(trying.colors.colorZone, "cc2211") and Same(trying.colors.zoneLine, "cc2211")
	and trying.backdrop == true and trying.poiStyle == "button" and db.themes.adventurer == nil and db.backdrop == false)
local outer, inner, after
Q.WithLook(Q.Resolve("adventurer"), function()
	outer = Q.ThemeKey()
	Q.WithLook(Q.Resolve("original"), function()
		inner = Q.ThemeKey()
	end)
	after = Q.ThemeKey()
end)
check("M12c one sample can hold another", outer == "adventurer" and inner == "original" and after == "adventurer" and Q.ThemeKey() == "original")

------------------------------------------------------------------------------------------------------------------------
-- Settings from older versions
------------------------------------------------------------------------------------------------------------------------
local function Loaded(settings, schema)
	settings.schema = schema or 7
	local client = TEST.Client(settings, function(env)
		env.GetLocale = function()
			return "enUS"
		end
	end)
	return client.db, client
end
local shown, in_use = Loaded({ bgTheme = "moonglow", backdrop = true, opacity = 0.6, colorZone = "ffd100" })
check("M13 the first Moonglow background, where it showed, is the plain dark one now", shown.theme == "framed" and shown.bgTheme == nil
	and in_use.Get("background") == "plain" and shown.schema == Q.SCHEMA and in_use.Get("opacity") == Q.defaults.pictureOpacity and in_use.Get("colorZone") == "ffd100"
	and in_use.Get("pictureOpacity") == Q.defaults.pictureOpacity and in_use.Get("backdrop") == true and shown.moonglowNote == nil)
local _, chosen = Loaded({ bgTheme = "moonglow", backdrop = true, border = true, opacity = 0.3 }, 6)
check("M13b also from older versions, with a darkness and border the player chose", chosen.Get("background") == "plain"
	and chosen.Get("pictureOpacity") == 0.3 and chosen.Get("opacity") == 0.3 and chosen.Get("border") == true)
local hidden = Loaded({ bgTheme = "moonglow", backdrop = false })
check("M14 one that never showed changes nothing", hidden.background == Q.defaults.background and hidden.bgTheme == nil)
check("M15 nobody gets a theme they didn't turn on", Loaded({ bgTheme = "current" }).theme == "original"
	and Loaded({}).theme == "original")

-- Until schema 14 a map was off at a strength of nothing; now it has a switch.
do
	local saved = { theme = "darnassus", themes = { darnassus = { changes = { headMap = 0, questMap = 0.5 } }, thunder = { changes = { questMap = 0 } } } }
	local _, client = Loaded(saved, 13)
	check("M15b a map that was slid to nothing is switched off, and one that wasn't stays", client.Get("showHeadMap") == false
		and client.MapStrength("headMap") == 0 and client.Get("headMap") > 0.05 and client.Get("showQuestMap") == true and client.MapStrength("questMap") == 0.5)
	client.SetTheme("thunder")
	check("M15c in every module", client.MapStrength("questMap") == 0 and client.Get("showQuestMap") == false)
	client.Set("showQuestMap", true)
	check("M15d switched on, it is as strong as it comes there", client.MapStrength("questMap") > 0.05)
	local _, again = Loaded({ theme = "darnassus", themes = { darnassus = { changes = { headMap = 0.05 } } } }, 13)
	check("M15e the least the slider gives now is no nothing", again.MapStrength("headMap") == 0.05)
end

-- Until schema 16 the themes came with both maps on, the one behind the quests at 30%.
do
	local wrong = {}
	for _, theme in ipairs({ "adventurer", "thunder", "darnassus" }) do
		local _, client = Loaded({ theme = theme }, Q.SCHEMA)
		client.SetTheme(theme)
		local off = client.MapStrength("headMap") + client.MapStrength("questMap")
		client.SetAll({ showHeadMap = true, showQuestMap = true })
		if off ~= 0 or client.MapStrength("headMap") ~= 0.6 or client.MapStrength("questMap") ~= 0.25 then
			wrong[#wrong + 1] = theme
		end
	end
	check("M15f every theme's maps are off, and 60% and 25% once switched on", #wrong == 0, table.concat(wrong, ", "))
	local saved = { theme = "darnassus", themes = { darnassus = { changes = { headMap = 0.8, questMap = 0.25, fontSize = 15 } },
		thunder = { changes = { showHeadMap = false, questMap = 0.4 } }, adventurer = { changes = { headMap = 0.7, showHeadMap = false } } } }
	local _, client = Loaded(saved, 14)
	check("M15g a map whose strength the player had set stays on, as strong as it was", client.MapStrength("headMap") == 0.8
		and client.MapStrength("questMap") == 0.25 and client.Get("fontSize") == 15)
	client.SetTheme("thunder")
	check("M15h one they had switched off stays off, and no change is left of it", client.MapStrength("headMap") == 0
		and client.MapStrength("questMap") == 0.4 and client.db.themes.thunder.changes.showHeadMap == nil)
	client.SetTheme("adventurer")
	check("M15i with the strength it had", client.MapStrength("headMap") == 0 and client.Get("headMap") == 0.7)
	client.Set("showHeadMap", false)
	client.SetTheme("darnassus")
	client.Set("showHeadMap", false)
	local _, again = Loaded(client.db, Q.SCHEMA)
	check("M15j and that is done once", again.MapStrength("headMap") == 0 and again.Get("headMap") == 0.8)
	-- Original and Framed had none, saved as on at no strength; Framed as what it had other than it came with.
	wrong = {}
	for schema, saved in pairs({ [15] = { headMap = 0, showHeadMap = true, questMap = 0, showQuestMap = true,
		themes = { framed = { changes = { headMap = 0, showQuestMap = true, fontSize = 15 } } } }, [12] = { headMap = 0, questMap = 0 }, [Q.SCHEMA] = {} }) do
		local _, plain = Loaded(saved, schema)
		for theme, strong in pairs({ original = { 0.6, 0.25 }, framed = { 0.6, 0.25 } }) do
			plain.SetTheme(theme)
			local before = plain.MapStrength("headMap") + plain.MapStrength("questMap")
			plain.SetAll({ showHeadMap = true, showQuestMap = true })
			if before ~= 0 or plain.MapStrength("headMap") ~= strong[1] or plain.MapStrength("questMap") ~= strong[2]
				or theme == "framed" and schema == 15 and plain.Get("fontSize") ~= 15 then
				wrong[#wrong + 1] = theme .. " " .. schema
			end
		end
	end
	check("M15k Original and Framed have none until they are switched on, whatever was saved", #wrong == 0, table.concat(wrong, ", "))
end

-- Until schema 17 Framed's title could have the list sunk into it.
do
	local _, client = Loaded({ theme = "framed", themes = { framed = { changes = { framedTitle = "sunk", framedFill = "slate", fontSize = 15 } } } }, 16)
	check("M15l a sunken list is the usual title again, and the rest stays", client.Get("framedTitle") == "usual" and client.db.themes.framed.changes.framedTitle == nil
		and client.Get("framedFill") == "slate" and client.Get("fontSize") == 15)
	local _, other = Loaded({ theme = "framed", themes = { framed = { changes = { framedTitle = "point" } } } }, 16)
	check("M15m the other titles stay", other.Get("framedTitle") == "point")
end

-- Until schema 28 there were backgrounds that moved, and until schema 18 seven more.
do
	local wrong = {}
	local GONE = { "firelight", "golddust", "fireflies", "sunset", "milkyway", "northern", "wisps", "embers", "golden", "leaves", "stardust", "elune", "turning",
		"clouds", "moonwell", "snow" }
	for _, key in ipairs(GONE) do
		for schema, saved in pairs({ [27] = { theme = "framed", themes = { framed = { changes = { background = key, pictureOpacity = 0.4, fontSize = 15, backgroundSpeed = 0.5,
			backgroundStrength = 0.6 } } } }, [17] = { theme = "framed", themes = { framed = { changes = { background = key, pictureOpacity = 0.4, fontSize = 15 } } } },
			[10] = { background = key, backdrop = true, pictureOpacity = 0.4, fontSize = 15 } }) do -- 1.1.1
			local _, client = Loaded(saved, schema)
			client.SetTheme("framed")
			if not client.Get("backdrop") or client.Get("background") ~= "plain" or client.Get("opacity") ~= 0.4 or client.Get("fontSize") ~= 15
				or client.db.themes.framed.changes.backgroundSpeed or client.db.backgroundStrength then
				wrong[#wrong + 1] = key .. " " .. schema
			end
		end
	end
	check("M15n a background that is gone is the plain dark one, as dark as it was", #wrong == 0, table.concat(wrong, ", "))
	wrong = {}
	for _, key in ipairs(GONE) do
		for _, plain in ipairs({ 0.6, 0.3 }) do -- as 1.1.1 saves it: every setting, changed or not
			local _, client = Loaded({ background = key, backdrop = true, border = plain == 0.6, opacity = plain, pictureOpacity = 0.84 }, 8)
			if client.ThemeKey() ~= "framed" or client.Get("background") ~= "plain" or client.Get("opacity") ~= 0.84 then
				wrong[#wrong + 1] = key .. " " .. tostring(client.Get("opacity"))
			end
		end
	end
	check("M15q also when the player never changed how dark it was", #wrong == 0, table.concat(wrong, ", "))
	local _, client = Loaded({ theme = "framed", themes = { framed = { changes = { background = "sunset" } }, darnassus = { changes = { background = "wisps", pictureOpacity = 0.5 } } } }, 17)
	local framed = client.Get("opacity")
	client.SetTheme("darnassus")
	check("M15o one whose darkness wasn't changed is as dark as it comes, and a theme has its own again", framed == 0.93 and client.Background().theme == "darnassus"
		and client.Get("pictureOpacity") == 0.5)
	local _, kept = Loaded({ theme = "framed", themes = { framed = { changes = { background = "charcoal", opacity = 0.5 } } } }, 27)
	check("M15p Charcoal stays", kept.Get("background") == "charcoal" and kept.Get("opacity") == 0.5)
end

-- Until schema 19 only the words of a hovered quest brightened unless the player chose otherwise. 1.0.0 to 1.1.1 (schema 8) saved that for
-- everybody, picked or not; before those there was no such setting.
do
	-- How a quest lights up in every module, the one in use in capitals.
	local function Hovers(client)
		local out, on = {}, client.ThemeKey()
		for _, theme in ipairs(client.THEMES) do
			client.WithLook(client.Resolve(theme.key), function()
				local style = client.Tracker.HoverStyle()
				out[#out + 1] = theme.key == on and style:upper() or style
			end)
		end
		return table.concat(out, " ")
	end
	local wrong = {}
	local function Expect(name, saved, schema, expected)
		local _, client = Loaded(saved, schema)
		local is = Hovers(client)
		local _, again = Loaded(client.db, client.SCHEMA)
		if is ~= expected or Hovers(again) ~= expected then
			wrong[#wrong + 1] = name .. ": " .. is .. " / " .. Hovers(again)
		end
		return client
	end
	local function Check(name)
		check(name, #wrong == 0, table.concat(wrong, ", "))
		wrong = {}
	end

	local client = TEST.Client({}, function(env)
		env.GetLocale = function()
			return "enUS"
		end
	end)
	check("M26 a new player has a card in every module", Hovers(client) == "CARD card card card card", Hovers(client))
	-- Picked or never touched, "words" is all that is in the file: their tracker stays, and what they never used comes as it does for all.
	Expect("plain", { questHover = "words" }, 8, "WORDS card card card card")
	Expect("border", { questHover = "words", border = true }, 8, "words WORDS card card card")
	Expect("background", { questHover = "words", backdrop = true }, 8, "words WORDS card card card")
	Expect("Moonglow", { questHover = "words", theme = "moonglow", backdrop = true }, 8, "words WORDS card card card")
	Check("M26b from 1.1.1 with brighter text: the tracker they have stays as it is")
	for _, style in ipairs({ "edge", "band", "card" }) do
		local all, on = " " .. (style .. " "):rep(4), style:upper()
		Expect(style, { questHover = style }, 8, (on .. all):sub(1, -2))
		Expect(style .. " with a border", { questHover = style, border = true }, 8, style .. " " .. on .. (" " .. style):rep(3))
		Expect(style .. " in Moonglow", { questHover = style, theme = "moonglow" }, 8, (on .. all):sub(1, -2))
	end
	Check("M26c a style that can only have been picked is so in every module")
	Expect("plain", { fontSize = 14 }, 7, "WORDS card card card card")
	Expect("background", { backdrop = true }, 7, "words WORDS card card card")
	Expect("0.5", { width = 300 }, 1, "WORDS card card card card")
	Check("M26d from before there was a choice, their tracker stays as it is too")

	-- Each module with its own already: a card picked in one is no change of its own any more, or the settings window would take
	-- picking it again for a change that isn't saved.
	client = Expect("modules", { questHover = "words", theme = "darnassus", themes = { darnassus = { changes = { questHover = "card", fontSize = 15 } },
		framed = { changes = { questHover = "edge" } }, thunder = { changes = { fontSize = 16 } } } }, 18, "words edge card card CARD")
	check("M26e what each module had picked stays, and a card is no change there", #wrong == 0 and client.db.themes.darnassus.changes.questHover == nil
		and client.db.themes.darnassus.changes.fontSize == 15 and client.db.themes.framed.changes.questHover == "edge", table.concat(wrong, ", "))
	-- From here on what they pick is told apart, brighter text too.
	local kept = {}
	for _, theme in ipairs({ "framed", "adventurer", "thunder", "darnassus" }) do
		client.SetTheme(theme)
		client.Set("questHover", "words")
	end
	client.db.schema = 8 -- and a visit to 1.1.1
	local _, back = Loaded(client.db, 8)
	kept = Hovers(back)
	check("M26f brighter text that is picked in a module stays, also after a visit to 1.1.1", kept == "words words words words WORDS", kept)
	client = Expect("reset", { questHover = "words", theme = "framed", border = true }, 8, "words WORDS card card card")
	client.ApplyPreset("compact")
	local after = Hovers(client)
	client.ResetModule()
	after = after .. " / " .. Hovers(client)
	client.SetTheme("original")
	client.ResetModule()
	check("M26g a spacing preset leaves it alone, and resetting a module gives it the card", after == "words WORDS card card card / words CARD card card card"
		and Hovers(client) == "CARD card card card card", after .. " / " .. Hovers(client))
end

-- What the modules hold is kept through a visit to a version from before them, and a damaged file costs only what is damaged.
do
	local MODULES = { "original", "framed", "adventurer", "thunder", "darnassus" }
	local _, client = Loaded({}, Q.SCHEMA)
	for _, theme in ipairs(MODULES) do
		client.SetTheme(theme)
		client.SetAll({ fontSize = 15, colorZone = "8fc4ea", border = theme ~= "original" })
	end
	client.db.schema, client.db.moonglowNote = 8, nil -- 1.1.1 writes its own number, and nothing of the modules
	local _, back = Loaded(client.db, 8)
	local lost = {}
	for _, theme in ipairs(MODULES) do
		back.SetTheme(theme)
		if back.Get("fontSize") ~= 15 or back.Get("colorZone") ~= "8fc4ea" or back.Get("border") ~= (theme ~= "original") then
			lost[#lost + 1] = theme
		end
	end
	check("M17 going back to 1.1.1 for a while leaves every module as it was", #lost == 0, table.concat(lost, ", "))

	local broken = {}
	for name, themes in pairs({ word = "x", list = { 1, 2 }, entry = { thunder = "x" }, changes = { thunder = { changes = 5 } },
		value = { thunder = { changes = { fontSize = "big", colorZone = 7, borderWeight = 3 } } } }) do
		local fine, _, damaged = pcall(Loaded, { theme = "thunder", themes = themes }, Q.SCHEMA)
		if not fine or damaged.Get("fontSize") ~= Q.Resolve("thunder").fontSize
			or name == "value" and damaged.Get("borderWeight") ~= 3 then
			broken[#broken + 1] = name
		end
	end
	-- A setting of the wrong kind is as it comes, and the rest of the file stays; so it is with the file's own numbers.
	for key, value in pairs(Q.defaults) do
		local other = key == "colorZone" and "colorHead" or "colorZone"
		for _, wrong in ipairs({ {}, type(value) == "string" and 5 or "junk" }) do
			local fine, saved = pcall(Loaded, { [key] = wrong, [other] = "8fc4ea" }, Q.SCHEMA)
			if not fine or type(saved[key]) ~= type(value) or saved[other] ~= "8fc4ea" then
				broken[#broken + 1] = key
			end
		end
	end
	for _, wrong in ipairs({ {}, true, "junk" }) do
		for name, numbers in pairs({ schema = { wrong, Q.SCHEMA }, modules = { Q.SCHEMA, wrong }, back = { 8, wrong }, both = { wrong, wrong } }) do
			local fine, saved = pcall(Loaded, { modulesSchema = numbers[2], fontSize = 15, opacity = 0.3, themes = { thunder = { changes = { fontSize = 16 } } } }, numbers[1])
			if not fine or saved.fontSize ~= 15 or saved.schema ~= Q.SCHEMA or saved.modulesSchema ~= Q.SCHEMA or saved.themes.thunder.changes.fontSize ~= 16
				or name ~= "both" and saved.theme ~= "original" then
				broken[#broken + 1] = name .. " " .. type(wrong)
			end
		end
	end
	check("M17b a damaged file costs only what is damaged", #broken == 0, table.concat(broken, ", "))

	-- In 1.1.1 again the player turns a border or a background on: Original has no settings for those, so it is Framed on the way back.
	local visits = {}
	for _, case in ipairs({ { border = true }, { backdrop = true, background = "embers", opacity = 0.4 }, { border = true, themes = { framed = { changes = { fontSize = 16 } } } } }) do
		case.modulesSchema, case.theme = Q.SCHEMA, "original"
		local saved, visit = Loaded(case, 8)
		visits[#visits + 1] = table.concat({ saved.theme, tostring(saved.border or saved.backdrop), visit.Get("background"), visit.Get("fontSize"),
			visit.Resolve("framed").fontSize }, " ")
	end
	check("M17c a border or a background from a visit to 1.1.1 isn't left on Original", table.concat(visits, ", ")
		== "framed false plain 13 13, framed false plain 13 13, original false plain 13 16", table.concat(visits, ", "))
	local odd = {}
	for _, theme in ipairs(MODULES) do
		Q.WithLook(Q.Resolve(theme), function()
			for key, value in pairs(Q.defaults) do
				if type(Q.Own(key)) ~= type(value) then
					odd[#odd + 1] = theme .. "." .. key
				end
			end
		end)
	end
	check("M17c a module starts with values of the kind the settings have", #odd == 0, table.concat(odd, ", "))
end

-- From 1.0.0 (schema 8), where a theme lay over the settings, with a background and a text edge that all themes shared.
local function From100(settings)
	return Loaded(settings, 8)
end
local function Shows(client, keys)
	local out = {}
	for index, key in ipairs(keys) do
		out[index] = tostring(client.Get(key))
	end
	return table.concat(out, " ")
end
-- Moonglow went: whoever had it on is back to their plain tracker as they left it, and is told once.
local LEFT = { "background", "textEdge", "backdrop", "border", "borderFinish", "borderWeight", "padding", "pictureOpacity", "colorZone",
	"colorDone", "poiStyle", "boldZones", "difficulty" }
local function Player(theme, more)
	local settings = { theme = theme, background = "embers", themeBackground = "moonwell", themeTextEdge = "game", textEdge = "shadow",
		backdrop = true, border = true, borderWeight = "standard", borderFinish = "aged", padding = 12, pictureOpacity = 0.45,
		colorZone = "abcdef", colorDone = "123456", poiStyle = "glyph", boldZones = true, difficulty = false }
	for key, value in pairs(more or {}) do
		settings[key] = value
	end
	return settings
end
local AS_LEFT = "plain shadow true true aged 2.5 12 0.45 abcdef 123456 glyph true false"
local moon, client = From100(Player("moonglow"))
local shows = Shows(client, LEFT)
check("M13c a Moonglow player from 1.0.0 has their plain tracker as they left it", client.ThemeKey() == "framed" and client.Look() == nil
	and shows == AS_LEFT and moon.schema == Q.SCHEMA and moon.themes.moonglow == nil, shows)
check("M13d and there is a line for them", moon.moonglowNote == true)
local plain
plain, client = From100(Player("original"))
shows = Shows(client, LEFT)
check("M13e everyone else from 1.0.0 sees no change and gets no line", client.ThemeKey() == "framed" and shows == AS_LEFT
	and plain.moonglowNote == nil, shows)
-- What was a plain tracker with a border or a background is Framed; Original has its colours still, and neither of the two.
client.SetTheme("original")
shows = Shows(client, LEFT)
check("M13n and Original is without a border and a background again", shows == "plain shadow false false aged 2.5 12 0.45 abcdef 123456 glyph true false"
	and client.Frame.ThemeArt() == nil, shows)
plain, client = Loaded(Player("thunder", { borderWeight = 2.5, themes = { thunder = { changes = { padding = 9 }, base = {} } } }), 11)
shows = client.ThemeKey() .. " " .. client.Get("padding") .. " " .. tostring(plain.border)
client.SetTheme("framed")
shows = shows .. " " .. Shows(client, LEFT)
check("M13o the same behind a theme, which stays on as it was", shows == "thunder 9 false " .. AS_LEFT, shows)
plain, client = Loaded({ border = true }, 11)
check("M13p a border alone is one without a background, and the rest is no change", client.ThemeKey() == "framed" and not client.Get("backdrop")
	and plain.themes.framed.changes.border == nil and plain.themes.framed.changes.colorZone == nil and plain.themes.framed.changes.opacity == 0.6)
client.SetTheme("original")
client.Set("border", true)
plain, client = Loaded(client.db, Q.SCHEMA)
check("M13q once: what is put on Original later stays there", client.ThemeKey() == "original" and client.Get("border") == true)
plain, client = From100({ theme = "original", themeBackground = "stardust", themeTextEdge = "outline", background = "plain", textEdge = "game" })
check("M13f someone who changed nothing has changed nothing", next(plain.themes) == nil and Changes(client, "original") == 0
	and Changes(client, "adventurer") == 0 and Changes(client, "thunder") == 0)
plain, client = Loaded(Player("moonglow", { themeBackground = false, themes = { moonglow = { changes = { colorZone = "ff8800" }, base = {} } } }), 9)
shows = Shows(client, LEFT)
check("M13g the same from a test copy of the changeable themes", client.ThemeKey() == "framed" and shows == AS_LEFT
	and plain.moonglowNote == true and plain.themes.moonglow == nil, shows)
plain, client = From100({ theme = "original", poiStyle = "moon", borderFinish = "silver", border = true })
check("M13k Moonglow's icon went with it; its silver is a border like the others", client.Tracker.PoiStyle() == "game"
	and plain.poiStyle == Q.defaults.poiStyle and client.Frame.BorderFinish() == "silver" and client.Get("border") == true)
client.SetTheme("thunder")
client.SetAll({ colorZone = "ff8800", border = false })
local again
again, client = Loaded(client.db, Q.SCHEMA)
check("M13l a theme and its changes are there the next time", client.ThemeKey() == "thunder" and client.Get("colorZone") == "ff8800"
	and client.Get("border") == false and again.themes.framed.changes.borderFinish == "silver" and again.moonglowNote == nil)
local square = From100({ rounded = false, cornerSize = 14 })
local round = From100({ rounded = true, cornerSize = 14 })
check("M13h corners that weren't rounded are square, by their one setting", square.cornerSize == 0 and round.cornerSize == 14)
local blues = {}
for index, pair in ipairs({ { nil, nil }, { "ff0000", nil }, { nil, "00ff00" }, { "ff0000", "00ff00" }, { "74c4ff", "00ff00" } }) do
	blues[index] = From100({ colorUntracked = pair[1], colorUntrackedIcon = pair[2], theme = "original" }).colorUntracked
end
check("M13i untracked quests have one colour, whichever was changed", table.concat(blues, " ") == "74c4ff ff0000 00ff00 ff0000 00ff00",
	table.concat(blues, " "))
local gone = From100({ theme = "moonglow", themeBackground = "wisps", themeTextEdge = "game", rounded = true, colorUntrackedIcon = "00ff00",
	borderFlourish = true, borderCrest = true, flourishSize = 90 })
wrong = {}
for _, key in ipairs({ "themeBackground", "themeTextEdge", "rounded", "colorUntrackedIcon", "borderFlourish", "borderCrest", "flourishSize" }) do
	wrong[#wrong + 1] = (gone[key] ~= nil or Q.defaults[key] ~= nil) and key or nil
end
-- From 1.1.1 (schema 10), where the border's thickness was a few words.
local numbers = {}
for _, word in ipairs({ "fine", "standard", "heavy", "sparkly" }) do
	plain, client = Loaded({ borderWeight = word, backgroundSpeed = "slow", showSections = false, theme = "adventurer",
		themes = { adventurer = { changes = { borderWeight = word }, base = { backgroundSpeed = "slow" } } } }, 10)
	numbers[#numbers + 1] = plain.borderWeight .. " " .. tostring(plain.backgroundSpeed) .. " " .. client.Get("borderWeight") .. " " .. tostring(plain.showSections)
end
check("M13m thickness is a number, for the plain tracker and in each theme; a word that isn't known is as it comes",
	table.concat(numbers, ", ") == "1.5 nil 1.5 nil, 2.5 nil 2.5 nil, 3.5 nil 3.5 nil, " .. Q.defaults.borderWeight .. " nil 2.5 nil", table.concat(numbers, ", "))
-- Until 1.1.1 with Framed (schema 12) text, icons, bars, badge and spacing were the same in every look, and a theme kept what it took over
-- from Original the first time it was put on. Now each module has all of its own: nobody's tracker may look different for it.
local SIZES = { fontSize = 16, zoneSize = 19, levels = false, questHover = "card", showFocusIcons = false, poiSize = 30, bars = false,
	barHeight = 5, barStyle = "segmented", partyStyle = "text", badgeStyle = "solid", spacing = 5, questGap = 9, zoneGap = 14, barGap = 6,
	indent = 4, poiIndent = 7 }
local before = { theme = "thunder", colorZone = "abcdef", colorBar = "111111", preset = "custom", questSort = "easy",
	themes = { thunder = { changes = { colorHead = "ff8800" }, base = { colorDone = "123456", borderWeight = 4, boldZones = false } },
		framed = { changes = { borderFinish = "silver" } } } }
for key, value in pairs(SIZES) do
	before[key] = value
end
plain, client = Loaded(before, 12)
wrong = {}
for _, theme in ipairs(Q.THEMES) do
	client.SetTheme(theme.key)
	for key, value in pairs(SIZES) do
		wrong[#wrong + 1] = client.Get(key) ~= value and theme.key .. " " .. key .. " " .. tostring(client.Get(key)) or nil
	end
end
check("M20 every module has the sizes, icons, bars and badge the player had", #wrong == 0, table.concat(wrong, ", "))
client.SetTheme("thunder")
shows = Shows(client, { "colorHead", "colorDone", "borderWeight", "questSort" })
client.SetTheme("framed")
shows = shows .. " / " .. Shows(client, { "borderFinish", "colorDone" })
client.SetTheme("adventurer")
shows = shows .. " / " .. Shows(client, { "colorZone", "colorBar" })
check("M20b a theme that was worn keeps what it had, and one that wasn't is as it comes", shows == "ff8800 123456 4 easy / silver "
	.. Q.defaults.colorDone .. " / ffd100 1f9eff" and plain.preset == nil and plain.themes.thunder.base == nil, shows)
client.Set("fontSize", 11)
client.SetTheme("thunder")
local other = client.Get("fontSize")
again, client = Loaded(client.db, Q.SCHEMA)
client.SetTheme("adventurer")
check("M20c from then on each has its own, also the next time", other == 16 and client.Get("fontSize") == 11 and again.fontSize == 16)
plain, client = Loaded({ theme = "darnassus", grouping = true }, 12)
check("M20d who changed nothing has nothing changed in any of them", (function()
	for _, theme in ipairs(Q.THEMES) do
		if client.Options.IsModuleChanged(theme.key) then
			return false
		end
	end
	return true
end)())
check("M13j the settings that went leave nothing behind", #wrong == 0, table.concat(wrong, " "))

------------------------------------------------------------------------------------------------------------------------
-- Backgrounds (Core/Backgrounds.lua)
------------------------------------------------------------------------------------------------------------------------
Fresh()
check("M17 a new player has the plain panel", Q.defaults.background == "plain" and not Q.FindBackground("plain").light)
Q.Set("background", "charcoal")
local own = Q.Background().key .. " " .. Q.OpacityKey()
Q.SetTheme("adventurer")
own = own .. " " .. Q.Background().key .. " " .. Q.OpacityKey()
Q.SetTheme("original")
check("M18 the plain tracker and a theme remember their own", own == "charcoal opacity lamplight pictureOpacity" and Q.Background().key == "charcoal", own)
Q.Set("background", "plain")
own = Q.Background().key .. " " .. Q.OpacityKey()
Q.Set("background", "sparkly")
check("M19 one this version doesn't know shows as Plain dark, with its darkness", own == "plain opacity"
	and Q.Background().key == "plain" and Q.OpacityKey() == "opacity", own)
Q.SetAll({ background = "plains", backdrop = true })
own = Q.Background().key
Q.SetTheme("adventurer")
Q.Set("background", Q.Own("background"))
own = own .. " " .. Q.Background().key .. " " .. #Q.BackgroundsOf(Q.ThemeKey())
Q.Set("background", "plains")
own = own .. " " .. Q.Background().key
Q.SetTheme("thunder")
own = own .. " " .. Q.Background().key .. " " .. #Q.BackgroundsOf(Q.ThemeKey())
Q.SetTheme("original")
check("M19c a theme's own background shows in that theme only, and is all it offers beside the plain ones", own
	== "plain lamplight 3 plain plains 3" and #Q.BackgroundsOf("framed") == 2, own)
Q.Set("borderFinish", "bluff")
own = F.BorderFinish()
Q.SetTheme("thunder")
own = own .. " " .. F.BorderFinish()
Q.SetTheme("original")
Q.Set("borderFinish", "silver")
own = own .. " " .. F.BorderFinish()
Q.Set("borderFinish", "sparkly")
own = own .. " " .. F.BorderFinish()
check("M19d the blue-green border comes with Thunder Bluff; the others are for all", own == "polished bluff silver polished", own)
check("M19b the darkness of one that isn't on can be asked too", Q.OpacityKey(Q.FindBackground("grove")) == "pictureOpacity")

-- The plain ones are one flat colour with Plain dark's Opacity. A theme's own has a light, which only it brings, and nothing moves.
do
	local wrong, seen = {}, {}
	for _, background in ipairs(Q.BACKGROUNDS) do
		Q.SetTheme(background.theme or "framed")
		Q.SetAll({ backdrop = true, background = background.key })
		local flat = background.top == background.bottom
		local fine = not seen[background.key] and background.name and Q.Background() == background and (background.light ~= nil) == (background.theme ~= nil)
			and flat == not background.theme and Q.OpacityKey() == (flat and "opacity" or "pictureOpacity")
		seen[background.key] = true
		seen[#seen + 1] = background.key
		wrong[#wrong + 1] = not fine and background.key or nil
	end
	check("M20 the backgrounds: one of each theme's own, and two plain ones", #wrong == 0
		and table.concat(seen, " ") == "lamplight plains grove plain charcoal", table.concat(wrong, " ") .. " / " .. table.concat(seen, " "))
	Fresh()
end

-- The light under a theme's title lies over the whole panel once, whatever its corners, and goes with the theme (UI/FrameSky.lua).
do
	local host, made, wrong = CreateFrame("Frame"), {}, {}
	function host:CreateTexture()
		local piece = CreateFrame("Texture")
		function piece:SetTexture(file) self.file = file end
		function piece:SetAlpha(alpha) self.light = alpha end
		made[#made + 1] = piece
		return piece
	end
	local sky = F.NewSky(host)
	for _, radius in ipairs({ 0, 14 }) do
		sky:Layout(Q.FindBackground("grove"), 4, 6, 300, 400, radius, 0.5)
		local covered, shown = 0, 0
		for _, piece in ipairs(made) do
			if piece:IsShown() then
				shown = shown + 1
				covered = covered + piece.paintWidth * piece.paintHeight
				wrong[#wrong + 1] = not (piece.file:find("ThemeLightD", 1, true) and math.abs(piece.light - 0.1225) < 1e-9) and piece.file .. " " .. piece.light or nil
			end
		end
		wrong[#wrong + 1] = not (math.abs(covered - 300 * 400) < 0.5 and shown == (radius > 0 and 7 or 1)) and radius .. ": " .. covered .. " in " .. shown or nil
	end
	sky:Layout(Q.FindBackground("charcoal"), 4, 6, 300, 400, 14, 1)
	for index, piece in ipairs(made) do
		wrong[#wrong + 1] = piece:IsShown() and "left " .. index or nil
	end
	check("M20b a theme's light covers its panel once, and a plain background has none", #made == 7 and #wrong == 0, table.concat(wrong, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- What draws a theme (UI/FrameTheme.lua)
------------------------------------------------------------------------------------------------------------------------
local pixelsPerUnit = T.PixelsPerUnit
T.PixelsPerUnit = function()
	return 1.875 -- 1440 pixels high at scale 1
end

-- A frame that remembers the pictures made on it: which file, which part of it, where and how large.
local function Canvas()
	local canvas = CreateFrame("Frame")
	canvas.pictures = {}
	function canvas:CreateTexture()
		local picture = CreateFrame("Texture")
		function picture:SetTexture(file) self.file = file end
		function picture:SetTexCoord(...) self.part = { ... } end
		function picture:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
		function picture:SetSize(width, height) self.width, self.height = width, height end
		self.pictures[#self.pictures + 1] = picture
		return picture
	end
	return canvas
end

-- The title picture covers its bar once, whatever the width and the corners, and never leaves the part of the game's file it may
-- show: on the wide map, the characters who stand on it would come in from the sides.
local MAY_SHOW = { adventurer = { 656 / 2048, 1540 / 2048 }, thunder = { 0, 1 }, darnassus = { 0, 1 } }
local off = {}
for theme, may in pairs(MAY_SHOW) do
	Q.SetTheme(theme)
	for _, width in ipairs({ 220, 306, 460, 700 }) do
		for _, radius in ipairs({ 0, 10, 20 }) do
			for _, folded in ipairs({ false, true }) do
				local canvas = Canvas()
				F.NewThemeTitle(canvas):Layout(F.ThemeArt(), 0, 0, width, 30, radius, folded, 1)
				local covered, inside = 0, true
				for _, picture in ipairs(canvas.pictures) do
					if type(picture.file) == "number" then
						covered = covered + picture.width * picture.height
						inside = inside and picture.part[1] >= may[1] - 1e-6 and picture.part[2] <= may[2] + 1e-6 and picture.part[3] >= 0
							and picture.part[4] <= 1 and picture.part[1] < picture.part[2] and picture.part[3] < picture.part[4]
					end
				end
				if not inside or math.abs(covered - width * 30) > 0.5 then
					off[#off + 1] = ("%s %d/%d%s"):format(theme, width, radius, folded and " folded" or "")
				end
			end
		end
	end
end
check("M21 the title picture fills its bar once, within what it may show", #off == 0, table.concat(off, ", "))

-- The bands: one behind each heading, tied to its row so that both fade together, and let go when the row is used elsewhere.
local field, rows = CreateFrame("Frame"), {}
for index = 1, 4 do
	rows[index] = CreateFrame("Frame")
end
local list = F.NewThemeList(field)
local foot = { rows[4], "BOTTOM", 8 }
list:Layout(F.ThemeArt(), { { row = rows[1], open = true, here = true, gap = 9 }, { row = rows[2] }, { row = rows[3] } }, foot, false, false)
check("M21b a band goes with its heading's row", #list.bands == 3 and rows[2].qcBand == list.bands[2] and #list.beds == 1
	and rows[4].qcBand == nil)
list:Layout(F.ThemeArt(), { { row = rows[3] } }, foot, false, false)
check("M21c and lets go of rows that are no heading any more", rows[1].qcBand == nil and rows[2].qcBand == nil
	and rows[3].qcBand == list.bands[1] and list.bands[1]:IsShown() and not list.bands[2]:IsShown() and not list.beds[1]:IsShown())
list:Follow(F.ThemeArt(), rows[4], false)
local lit = rows[4].qcBand == list.glow and list.glow:IsShown()
list:Hide()
check("M21d the light on a quest goes with its row too, and all of it can go", lit and rows[4].qcBand == nil and rows[3].qcBand == nil
	and not list.glow:IsShown() and not list.bands[1]:IsShown())
local ends = {}
function list.glow:SetPoint(point, _, _, _, y) ends[#ends + 1] = point .. " " .. tostring(y) end
list.glow.hung = nil -- or a place it is at already isn't said again
list:Follow(F.ThemeArt(), rows[4], false)
check("M21d2 it goes a little past the quest", table.concat(ends, ", ") == "TOP 3, BOTTOM -3", table.concat(ends, ", "))
list.glow.SetPoint = nil
list:Hide()

-- A zone keeps the band and the ground that have its map on them, wherever in the list it goes.
local function Zones(...)
	local zones = {}
	for index, name in ipairs({ ... }) do
		zones[index] = { row = rows[index], name = name:lower(), open = name:upper() == name }
	end
	list:Layout(F.ThemeArt(), zones, foot, false, false)
	local out = {}
	for index in ipairs(zones) do
		out[index] = rows[index].qcBand
	end
	return out
end
local first = Zones("ZONE:12", "ZONE:40", "ZONE:44")
local bedOf = { list.beds[1], list.beds[2], list.beds[3] }
local gone = Zones("ZONE:40", "ZONE:44")
local bedsStay = list.beds[1] == bedOf[2] and list.beds[2] == bedOf[3] and not list.beds[3]:IsShown()
local come = Zones("ZONE:33", "zone:40", "ZONE:44")
check("M21c2 a zone keeps the frames with its map as others come and go", gone[1] == first[2] and gone[2] == first[3] and bedsStay
	and come[2] == first[2] and come[3] == first[3] and come[1] == first[1] and list.beds[2] == bedOf[3] and #list.bands == 3 and #list.beds == 3)
check("M21c3 no map, no shade under the count", come[1].shade == nil or not come[1].shade:IsShown())
-- Its ground goes with the quests of a zone that folds, and is whole again once the list is laid out.
local fades = {}
for index, bed in ipairs({ list.beds[1], list.beds[2] }) do
	function bed:SetAlpha(alpha) fades[index] = alpha end
end
list:Fold({ ["zone:33"] = true }, 0.4)
local seen = tostring(fades[1]) .. " " .. tostring(fades[2])
Zones("ZONE:33", "zone:40", "ZONE:44")
seen = seen .. ", " .. fades[1] .. " " .. fades[2]
list:Fold()
Zones("ZONE:33", "zone:40", "ZONE:44")
seen = seen .. ", " .. fades[1] .. " " .. fades[2]
check("M21c4 the ground of a zone that folds fades with its quests", seen == "0.4 nil, 0.4 1, 1 1", seen)
list:Hide()

-- What is at the foot of each heading: its faint line, the plain tracker's rule or none; and the quests that lie sunk in under it, with the
-- edge of the next heading at their foot when there is one.
local function Strip(line)
	return math.floor(line.paintCrop[3] * 16) % 3 == 2 and "faint" or "wrong"
end
local function Lines()
	local out = {}
	for index, band in ipairs(list.bands) do
		if band:IsShown() then
			local bed
			for _, one in ipairs(list.beds) do
				bed = one:IsShown() and one.drew == band.drew and one or bed
			end
			local sunk, same = bed and bed.sunk, true
			for name, part in pairs(sunk or {}) do
				same = same and (part:IsShown() == sunk.floor:IsShown() or name == "ledge" or name == "hair") and sunk.ledge:IsShown() == sunk.hair:IsShown()
			end
			out[index] = (band.rule and band.rule:IsShown() and "rule" or "") .. (band.line:IsShown() and Strip(band.line) or "")
				.. (band.hair:IsShown() == band.line:IsShown() and "" or " half")
				.. (sunk and sunk.floor:IsShown() and (sunk.ledge:IsShown() and "sunk+edge" or "sunk") or "") .. (same and "" or " in part")
		end
	end
	return table.concat(out, " ")
end
local kinds, faces = {}, {}
for _, theme in ipairs({ "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(theme)
	faces[#faces + 1] = tostring(F.Sunken() and list.face == nil or list.face:IsShown())
	Zones("ZONE:12", "ZONE:40", "zone:44", "ZONE:33")
	kinds[#kinds + 1] = Lines()
	Zones("zone:12", "zone:40", "zone:44", "ZONE:33")
	kinds[#kinds + 1] = Lines()
	Zones("ZONE:33", "zone:40")
	kinds[#kinds + 1] = Lines()
	local lifted = list.face:IsShown() and not list.beds[1].sides[1]:IsShown()
	Q.Set("zoneStyle", "flat")
	Zones("ZONE:12", "ZONE:40", "zone:44", "ZONE:33")
	kinds[#kinds + 1] = Lines()
	faces[#faces] = lifted and not list.face:IsShown() and list.beds[1].sides[1]:IsShown() and "yes" or theme
	Q.Set("zoneStyle", nil)
	Zones("ZONE:33", "zone:40")
	local open = Lines()
	Zones("zone:33", "zone:40")
	kinds[#kinds] = kinds[#kinds] .. (open == "sunk+edge faint" and Lines() == "faint faint" and "" or " not back")
end
local want = "sunk+edge sunk+edge faint sunk, faint faint faint sunk, sunk+edge faint, faint faint faint faint"
check("M21g in a theme quests lie sunk in, up to the next heading's edge, or flat with a faint line under every heading", table.concat(kinds, ", ") == table.concat({ want, want, want }, ", "),
	table.concat(kinds, ", "))
check("M21u the headings are a little lighter while quests are sunk in, and the usual shade at the sides is gone", table.concat(faces, " ") == "yes yes yes",
	table.concat(faces, " "))
do
	local was = { Q.Get("backdrop"), db.grouping }
	local on = tostring(F.Sunken())
	Q.Set("backdrop", false)
	on = on .. " " .. tostring(F.Sunken())
	Q.Set("backdrop", was[1])
	db.grouping = false
	on = on .. " " .. tostring(F.Sunken())
	db.grouping = was[2]
	check("M21v only on a background, and with zones", on == "true false false", on)
end
-- A closed zone at the end has none where it ends at the border: that is its line.
local ends = {}
Q.Set("zoneStyle", "flat")
for _, flush in ipairs({ true, false }) do
	foot.flush = flush
	for _, last in ipairs({ "zone:40", "ZONE:40" }) do
		local bands = Zones("zone:33", last)
		ends[#ends + 1] = tostring(bands[1].line:IsShown()) .. " " .. tostring(bands[2].line:IsShown()) .. " " .. tostring(bands[2].hair:IsShown())
	end
end
foot.flush = nil
Q.Set("zoneStyle", nil)
Zones("ZONE:33", "zone:40")
check("M21o the last heading has no line of its own at the border", table.concat(ends, ", ") == "true false false, true true true, true true true, true true true",
	table.concat(ends, ", "))
-- At every size of the screen a heading's dark hairline fills one row of pixels, with its faint line in the next; and so do the edge that quests are
-- sunk under and the hairline on it, at its foot.
local feet, once = {}, T.PixelsPerUnit
for _, scale in ipairs({ 0.64, 1, 1.875, 2.5 }) do
	T.PixelsPerUnit = function() return scale end
	local band, sunk, tall = list.bands[1], list.beds[1].sunk, nil
	local up, high = {}, {}
	function band.hair:SetHeight(height) tall = height end
	for index, one in ipairs({ band.line, sunk.ledge, sunk.hair }) do
		function one:SetPoint(_, _, _, _, y) up[index] = y end
		function one:SetHeight(height) high[index] = height end
		one.paintHeight = nil -- or a height it has already isn't said again
	end
	band.hair.paintHeight = nil
	Zones("ZONE:33", "zone:40")
	-- The part of its picture a line takes is one row of it, so that it looks the same wherever its rows of pixels fall.
	local flat = band.line.paintCrop[4] - band.line.paintCrop[3] == 1 / 512
	feet[#feet + 1] = ("%g: %g, %g at %g, %g at %g, %g at %g%s"):format(scale, tall * scale, high[1] * scale, up[1] * scale, high[2] * scale, up[2] * scale,
		high[3] * scale, up[3] * scale, flat and "" or " not flat")
	band.hair.SetHeight = nil
	for _, one in ipairs({ band.line, sunk.ledge, sunk.hair }) do
		one.SetPoint, one.SetHeight = nil, nil
	end
end
T.PixelsPerUnit = once
Zones("ZONE:33", "zone:40")
check("M21h a heading's hairline is one pixel high and its lines whole rows of them, at any scale", table.concat(feet, "; ")
	== "0.64: 1, 1 at 1, 1 at 0, 1 at 0; 1: 1, 1 at 1, 2 at 0, 1 at 0; 1.875: 1, 1 at 1, 4 at 0, 1 at 0; 2.5: 1, 1 at 1, 6 at 0, 1 at 0", table.concat(feet, "; "))
-- In a colour of the player's own the lines are in that, but never too dark to see.
local inks = {}
for _, color in ipairs({ "ff8fb0", "200000", "000000" }) do
	Q.Set("colorZone", color)
	Zones("ZONE:33", "zone:40")
	for _, line in ipairs({ list.beds[1].sunk.ledge, list.bands[1].line }) do
		inks[#inks + 1] = ("%.2f %.2f %.2f"):format(line.paintInk[2], line.paintInk[3], line.paintInk[4])
	end
end
local picked = Q.Color("zoneLine")
check("M21i the lines take the zones' own colour, lifted where it is dark", inks[1] == inks[2] and inks[3] == "0.62 0.00 0.00" and inks[4] == inks[3]
	and inks[5] == "0.62 0.62 0.62" and inks[6] == inks[5] and math.max(picked.r, picked.g, picked.b) < 0.62, table.concat(inks, ", "))
Q.Set("colorZone", nil)
Q.SetTheme("adventurer")
list:Hide()

-- The plain tracker makes none of it.
local made = #WOW.frames
Q.SetTheme("original")
db.backdrop, db.border = false, false
Q.ReadLook()
F.CreateTheme(CreateFrame("Frame"), CreateFrame("Frame"), CreateFrame("Frame"), 26)
local own = #WOW.frames - made
F.LayoutTheme({ shown = true, border = true, inside = 1, pad = 6, radius = 10 })
F.LayoutThemeList({ { row = rows[1] } }, rows[4], nil)
F.DimTheme(1)
F.FollowList()
check("M21e the plain tracker with no border and no background makes nothing of it", F.ThemeArt() == nil and #WOW.frames - made == own and rows[1].qcBand == nil
	and F.ThemeLineDrop() == 0)
-- Minimised, the bar ends where its line was over the list, border and all, so that it is as tall as before.
do
	local bare = F.BarHeight({ shown = false, border = false, inside = 0, pad = 6, radius = 10 })
	Q.SetTheme("adventurer")
	local thin = F.BarHeight({ shown = true, border = true, inside = 2, pad = 6, radius = 10 })
	local wide = F.BarHeight({ shown = true, border = true, inside = 2, pad = 16, radius = 10 })
	local loose = F.BarHeight({ shown = false, border = false, inside = 0, pad = 6, radius = 10 })
	Q.SetTheme("original")
	check("M21s a minimised bar is no taller than it is over the list", bare == 26 and math.abs(thin - 20.4) < 0.001 and math.abs(wide - 10.4) < 0.001 and loose == 26,
		bare .. " " .. thin .. " " .. wide .. " " .. loose)
end
do
	local look = { shown = true, border = true, inside = 2, pad = 6, radius = 10 }
	Q.SetTheme("darnassus")
	local themed = F.ThemeReach(look)
	Q.SetTheme("original")
	db.backdrop, db.border = false, false
	Q.ReadLook()
	check("M21t how far left the light on a quest may go is up to the look it is asked for, and past any light with nothing round it", math.abs(themed - 3.8) < 0.001 and F.ThemeReach(look) == 14, themed)
end
-- With a border or a background its headings are bands too, from edge to edge, and the last one ends at the border; it has no picture, no
-- map and no light of a theme's, and nothing is darkened between its lines.
local function Framed(backdrop, border)
	db.backdrop, db.border = backdrop, border
	Q.ReadLook()
	local look = { shown = backdrop, border = border, inside = border and 2 or 0, pad = 6, radius = 10 }
	list:Hide()
	local art = F.ThemeArt()
	local _, loose, bare = F.ThemeStand(look)
	list:Layout(art, { { row = rows[1], name = "zone:139", open = true }, { row = rows[2], name = "zone:12" } }, foot, loose, bare)
	list:Follow(art, rows[1], loose)
	local band, bed = rows[1].qcBand, list.beds[1]
	return ("%s %s %s %s %s"):format(tostring(band.ink:IsShown()), tostring(bed.sides[1]:IsShown()), Lines(),
		F.ListFoot(look, true) < 0 and "flush" or "short", tostring(bed.light ~= nil and bed.light:IsShown() or list.glow ~= nil and list.glow:IsShown()))
end
-- Framed keeps its own settings, but it is the plain tracker that is drawn.
Q.SetTheme("original")
Q.Set("colorZone", "ff8800")
Q.SetTheme("framed")
local framed = tostring(Q.Look()) .. " " .. Q.Get("colorZone") .. " " .. tostring(Q.Get("border")) .. " " .. tostring(Q.Get("backdrop")) .. " " .. Count("framed")
Q.SetAll({ colorZone = "00ff88", border = false })
framed = framed .. ", " .. Q.Get("colorZone") .. " " .. Count("framed")
Q.SetTheme("original")
framed = framed .. ", " .. Q.Get("colorZone") .. " " .. tostring(Q.Get("border"))
Q.SetTheme("framed")
framed = framed .. ", " .. Q.Get("colorZone") .. " " .. tostring(T.PoiStyle() == Q.defaults.poiStyle and Q.Effect() == nil)
check("M30 Framed is the plain tracker with settings of its own", framed:find("^nil d9b04a true true 0") ~= nil and framed:find(", 00ff88 2", 1, true) ~= nil
	and framed:find(", ff8800 false, 00ff88 true", 1, true) ~= nil, framed)
Q.SetTheme("original")
Q.Set("colorZone", Q.defaults.colorZone)
db.themes.framed = nil
Q.SetTheme("original")
local both, ground, line = Framed(true, true), Framed(true, false), Framed(false, true)
check("M21j the plain tracker with a border or a background is one piece with it", both == "false false rule rule flush false" and ground == both
	and line == both, both .. "; " .. ground .. "; " .. line)
do
	local rule = rows[1].qcBand.rule
	local color, high, perUnit = Q.Color("colorZone"), {}, T.PixelsPerUnit
	local same = rule.paintInk[2] == color.r and rule.paintInk[3] == color.g and rule.paintInk[4] == color.b and rule.paintInk[5] == T.RULE_ALPHA
	for index, scale in ipairs({ 0.64, 1, 1.875, 2.5 }) do
		T.PixelsPerUnit = function() return scale end
		Framed(true, true)
		high[index] = ("%g"):format(rule.paintHeight * scale)
	end
	T.PixelsPerUnit = perUnit
	check("M21w its headings keep the plain tracker's own rule, in whole rows of pixels", same and table.concat(high, " ") == "1 1 2 3", table.concat(high, " "))
	Q.Set("zoneStyle", "sunken")
	local sunk, edge = Framed(true, true), Framed(false, true)
	Q.Set("zoneStyle", nil)
	check("M21x and its quests can lie sunk in as well, on a background", sunk == "false false sunk+edge faint flush false" and edge == both, sunk .. "; " .. edge)
	local old = select(2, Loaded({ backdrop = true, border = true, opacity = 0.8 }, 8))
	local starts = {}
	for index, info in ipairs(Q.THEMES) do
		starts[index] = tostring(Q.Resolve(info.key).zoneStyle)
	end
	check("M21y whoever had a background keeps flat headings; only the themes start sunk in", old.ThemeKey() == "framed" and old.Get("zoneStyle") == "flat"
		and table.concat(starts, " ") == "flat flat sunken sunken sunken", table.concat(starts, " "))
end
local clear, opacity = nil, db.opacity
db.backdrop, db.border, db.background, db.opacity = true, false, "plain", 0
Q.ReadLook()
clear = F.ThemeArt()
db.border = true
Q.ReadLook()
check("M21m a background of 0% is none, unless there is a border", clear == nil and F.ThemeArt() ~= nil)
db.opacity = opacity
db.border = true
Q.ReadLook()
local maps = Q.Get("titlePicture") == "none" and Q.MapStrength("headMap") == 0 and Q.MapStrength("questMap") == 0
check("M21k and only that: no picture, no map until one is on, no effect, its own colours", maps and Q.Look() == nil and Q.Effect() == nil and Q.FocusEffect() == nil)
local rowsApart = F.ThemeSpacing()
check("M21l its spacing follows the settings", rowsApart.band >= Q.Get("zoneSize") + Q.Get("zoneGap") and rowsApart.quest >= Q.Get("questGap"))
db.backdrop, db.border = false, false
Q.ReadLook()
list:Hide()
-- Without a border and a background the zones' maps stand on the headings' own lines (UI/FrameLineMap.lua).
do
	local host, view, zones, made = CreateFrame("Frame"), CreateFrame("Frame"), {}, nil
	for index = 1, 3 do
		zones[index] = { row = rows[index], rule = rows[index]:CreateTexture(), name = index == 2 and "zone:12" or "zone:139", open = index ~= 2 }
	end
	function host:GetFrameLevel() return 1 end
	F.CreateLineMaps(host, view)
	made = #WOW.frames
	F.LayoutLineMaps()
	F.FoldLineMaps({}, 0.5)
	F.LineMapsScrolled(100)
	F.FollowLineMaps()
	check("M21u no map, no frame", not F.HasLineMaps() and #WOW.frames == made)
	Q.SetAll({ showHeadMap = true, showQuestMap = true })
	check("M21v only where headings have a line of their own", F.HasLineMaps())
	F.LayoutLineMaps(zones, rows[4])
	local lines = rows[1].qcBand.list
	check("M21w one on each heading, and one behind the quests of each open zone", #lines.bands == 3 and #lines.beds == 2 and rows[2].qcBand == lines.bands[2]
		and lines.beds[1].hung[4] == rows[2] and lines.beds[2].hung[4] == rows[4])
	local gap = Q.Get("zoneGap") + 2 -- and to the line above
	check("M21zd a heading's map goes up to the line of a closed zone above it, and ends softly under quests", rows[3].qcBand.hung[3] == -gap and not rows[3].qcBand.soft
		and rows[2].qcBand.hung[3] == -math.min(10, gap) and rows[2].qcBand.soft and rows[1].qcBand.soft, rows[3].qcBand.hung[3] .. " " .. rows[2].qcBand.hung[3])
	local fades = {}
	local bed = lines.beds[1]
	function bed:SetAlpha(alpha) fades[#fades + 1] = alpha end
	F.FoldLineMaps({ ["zone:139"] = true }, 0.4)
	check("M21x they fade with a zone that folds", fades[1] == 0.4 and #fades == 1)
	F.FoldLineMaps()
	made = #WOW.frames
	F.LayoutLineMaps(zones, rows[4])
	check("M21y nothing new is made for the same list", #WOW.frames == made and fades[#fades] == 1)
	Q.db.grouping = false
	local grouped = F.HasLineMaps()
	Q.db.grouping = true
	F.LayoutLineMaps()
	check("M21z and all of it goes: a list with no headings, or both maps off", not grouped and rows[1].qcBand == nil and not lines.bands[1]:IsShown()
		and not lines.beds[1]:IsShown())
	Q.SetAll({ showHeadMap = false, showQuestMap = false })
	-- What plays on a quest you focus is on that list too, also where it isn't grouped.
	do
		local noted, forgot, Note, Forget = {}, 0, F.NoteFocus, F.ForgetFocus
		F.NoteFocus = function(_, field, on, quest, row, loose) noted[#noted + 1] = tostring(on == lines and field ~= nil and field ~= lines.field and loose) .. " " .. tostring(quest) .. " " .. tostring(row == rows[2]) end
		F.ForgetFocus = function() forgot = forgot + 1 end
		local none = F.HasPlainList()
		Q.Set("focusEffect", "wolf")
		Q.db.grouping = false
		local plain = F.HasPlainList()
		Q.db.grouping = true
		F.LayoutLineMaps(zones, rows[4], rows[2], 57)
		F.LayoutLineMaps(zones, nil, nil, 57) -- nothing on the list
		Q.Set("focusEffect", nil)
		F.LayoutLineMaps()
		F.LayoutLineMaps()
		F.NoteFocus, F.ForgetFocus = Note, Forget
		check("M21zb an effect on a quest is told where the arrow points, and forgets it once it is off", not none and plain
			and table.concat(noted, ", ") == "true 57 true, nil 57 false" and forgot == 1, table.concat(noted, ", ") .. " / " .. forgot)
	end
end
-- The count on a heading with a map has a shade of its own under it.
do
	local Draw = list.DrawHeadMap
	list.DrawHeadMap = function() return true end
	Q.SetTheme("framed")
	local fine, why = pcall(list.Layout, list, F.ThemeArt(), { { row = rows[1], rule = rows[1]:CreateTexture(), name = "zone:139", open = true } }, foot, false, false)
	list.DrawHeadMap = Draw
	check("M21zc a heading with a map has a shade under its count", fine and rows[1].qcBand.shade ~= nil, why)
end
-- A closed zone's map comes up under the mouse, one that is open is there already.
Q.SetTheme("adventurer")
Q.SetAll({ showHeadMap = true, showQuestMap = true })
list:Layout(F.ThemeArt(), { { row = rows[1], name = "zone:139" }, { row = rows[2], name = "zone:139", open = true } }, foot, false, false)
local function Strength(row, over)
	local band, strength = row.qcBand, nil
	band.map.Draw = function(_, _, _, alpha)
		strength = alpha
	end
	row.isHighlighted = over
	list:DrawHeadMap(band)
	band.map.Draw, row.isHighlighted = nil, nil
	return strength
end
local over, away, open = Strength(rows[1], true), Strength(rows[1]), Strength(rows[2])
check("M21f a closed zone's map comes up under the mouse", over == open and away < over and Strength(rows[2], true) == open, over .. " " .. away)
list:Hide()
-- The title picture is a setting: the theme's own, one of the bars, or none, where the line under the title stays.
Q.SetTheme("adventurer")
local function TitleFile()
	local canvas, line = Canvas(), 0
	F.NewThemeTitle(canvas):Layout(F.ThemeArt(), 0, 0, 306, 30, 10, false, 1)
	for _, picture in ipairs(canvas.pictures) do
		if type(picture.file) == "number" and picture:IsShown() then
			return picture.file
		end
		line = line + (picture:IsShown() and tostring(picture.file):find("ThemeLines", 1, true) and 1 or 0)
	end
	return "none, " .. line .. " line"
end
local files = { TitleFile() }
for _, choice in ipairs({ "none", "adventurer" }) do
	Q.Set("titlePicture", choice)
	files[#files + 1] = tostring(TitleFile())
end
check("M29 the title has the theme's picture, or none and its line", files[1] == 1498773 and files[2] == "none, 1 line" and files[3] == "1498773",
	table.concat(files, "; "))
do
	local offers = {}
	for _, theme in ipairs({ "adventurer", "thunder", "darnassus" }) do
		Q.WithLook(Q.Resolve(theme), function()
			for _, option in ipairs(Q.Options.Options(Q.Options.SETTINGS.titlePicture)) do
				offers[#offers + 1] = option[1]
			end
		end)
	end
	check("M29b each theme offers none, its own picture and the bars all of them have", table.concat(offers, " ") == "none adventurer glass silk two none thunder glass silk two "
		.. "none darnassus glass silk two", table.concat(offers, " "))
	local sound = Q.SoundModules({ adventurer = { changes = { titlePicture = "thunder", fontSize = 15 } }, thunder = { changes = { titlePicture = "none" } },
		darnassus = { changes = { titlePicture = "glass" } } })
	check("M29c one that had another theme's has its own again, and None and Frosted glass stay", sound.adventurer.changes.titlePicture == nil
		and sound.adventurer.changes.fontSize == 15 and sound.thunder.changes.titlePicture == "none" and sound.darnassus.changes.titlePicture == "glass")

	-- Each of those bars covers the whole bar once with its own file, whatever its width and corners; glass alone has light on its edge, where it has an edge.
	local wrong, files = {}, {}
	for _, theme in ipairs({ "adventurer", "thunder", "darnassus" }) do
		for _, bar in ipairs(F.TITLE_BARS) do
			Q.WithLook(Q.Resolve(theme, { titlePicture = bar.key }), function()
				for _, width in ipairs({ 220, 700 }) do
					for _, radius in ipairs({ 0, 10 }) do
						for _, way in ipairs({ "open", "folded", "loose" }) do
							local title = F.NewThemeTitle(Canvas())
							title:Layout(F.ThemeArt(), 0, 0, width, 28, radius, way == "folded", 1, way == "loose")
							local area, seen, lit = 0, 0, 0
							for _, piece in ipairs(title.pieces) do
								if piece:IsShown() then
									files[piece.file] = true
									area = area + piece.width * piece.height
									seen = seen + (piece.part[2] - piece.part[1]) * (piece.part[4] - piece.part[3])
								end
							end
							for _, piece in ipairs(title.rim or {}) do
								lit = lit + (piece:IsShown() and 1 or 0)
							end
							local edge = bar.key == "glass" and way ~= "loose" and 5 + (radius > 0 and (way == "folded" and 4 or 2) or 0) or 0
							if math.abs(area - width * 28) > 0.1 or math.abs(seen - 1) > 0.001 or lit ~= edge then
								wrong[#wrong + 1] = ("%s %s %d %d %s: %.0f %.3f %d"):format(theme, bar.key, width, radius, way, area, seen, lit)
							end
							title:Hide()
							for _, piece in ipairs(title.rim or {}) do
								wrong[#wrong + 1] = piece:IsShown() and theme .. " still lit" or nil
							end
						end
					end
				end
			end)
		end
	end
	local missing, count = {}, 0
	for name in pairs(files) do
		count = count + 1
		local file = io.open(ROOT .. "/Media/" .. name:match("Media\\(%a+)$") .. ".tga", "rb")
		missing[#missing + 1] = not file and name or nil
		if file then
			file:close()
		end
	end
	check("M29d the other bars fill the title bar in every theme, and glass has light on its edge", #wrong == 0, table.concat(wrong, "; "))
	check("M29e each has a picture for each theme", count == 9 and #missing == 0, count .. " " .. table.concat(missing, ", "))
end
T.PixelsPerUnit = pixelsPerUnit
Q.Set("headMap", 1)
Q.Set("colorHead", "8ec9f0")
local kept = { Q.Get("headMap"), Q.Get("questMap") }
Q.SetTheme("thunder")
kept[3], kept[4] = Q.Get("headMap"), Q.Get("colorHead")
Q.SetTheme("original")
kept[5], kept[6] = Q.Get("headMap"), Q.Get("colorHead")
check("M29b each theme remembers its own maps and title, and so does the plain tracker", table.concat(kept, " ") == "1 0.25 0.6 fffbe6 0.6 ffd100",
	table.concat(kept, " "))

------------------------------------------------------------------------------------------------------------------------
-- The zone's map (Core/ZoneArt.lua, UI/FrameMap.lua)
------------------------------------------------------------------------------------------------------------------------
local odd, zones, paintings, pictures = {}, 0, 0, 0
local code = assert(io.open(ROOT .. "/Core/ZoneArt.lua", "rb"))
local text = code:read("*a")
code:close()
for area in text:gmatch("\n\t%[(%d+)%] = {") do
	local art = Q.ZoneArt("zone:" .. area)
	local light = art and art.head > 0.1 and art.head < 0.8 and art.quests > 0.1 and art.quests < 0.8
	local tall = art and (art.button and 86 or art.banner and 128 or art.cut and 254) -- of a picture (PICTURES in UI/FrameMap.lua)
	local place = art and (tall and not art.map and art.y >= 16 and art.y <= tall - 16 or art.painting and art.y >= 16 and art.y <= 229 and not art.map
		or art.map and art.x > -450 and art.x < 423 and art.y > 24 and art.y < 644 and (not art.from or art.from < 0.9))
	odd[#odd + 1] = not (light and place) and area or nil
	zones, paintings, pictures = zones + 1, paintings + (art and art.painting and 1 or 0), pictures + (tall and 1 or 0)
end
check("M30 every zone and dungeon has a place on its map, painting or picture", zones == 91 and paintings == 26 and pictures == 15 and #odd == 0,
	zones .. " " .. paintings .. " " .. pictures .. " " .. table.concat(odd, " "))
local inside, astray = text:match("INSIDE = (%b{})"), {}
for area, zone in inside:gmatch("%[(%d+)%] = (%d+)") do
	local art = Q.ZoneArt("zone:" .. area)
	astray[#astray + 1] = (not art or art ~= Q.ZoneArt("zone:" .. zone)) and area or nil
end
check("M30b a smaller place has the map of the zone it is in", #astray == 0, table.concat(astray, " "))
do -- the quest log files quests under towns too (Booty Bay): the map of the zone each stands in, from our own list, whatever Questie knows
	local lost = {}
	for town, zone in pairs({ ["Booty Bay"] = 33, Everlook = 618, ["Theramore Isle"] = 15, Kargath = 3, Ratchet = 17, ["Light's Hope Chapel"] = 139,
		["Chillwind Camp"] = 28, ["Cenarion Hold"] = 1377, ["Marshal's Refuge"] = 490, ["Grom'gol Base Camp"] = 33 }) do
		local art = Q.ZoneArt(Q.LogZone(town))
		lost[#lost + 1] = (not art or art ~= Q.ZoneArt("zone:" .. zone)) and town or nil
	end
	check("M30d a town's quests have the map of its zone", #lost == 0, table.concat(lost, ", "))
end
check("M30c a heading that is no place has none", Q.ZoneArt("zone:99999") == nil and Q.ZoneArt("Epic") == nil and Q.ZoneArt(nil) == nil)

-- Seen in game on 24 Dec 2026: Blackmaw Hold, which is two areas of Azshara, had no map.
do
	local hold, art = "Blackmaw Hold", Q.ZoneArt("zone:16")
	local unsaid = Q.ZoneArt(hold)
	Q.LogZone(hold, 2^30 + 16554)
	local dungeon = Q.ZoneArt(hold)
	Q.BeginZoneScan()
	Q.LogZone(hold, 2^30 + 1216)
	local outdoor = Q.ZoneArt(hold)
	Q.BeginZoneScan()
	Q.LogZone(hold)
	check("M30e a name two places share has their map, whether the quest log says which or not", art and unsaid == art and dungeon == art
		and outdoor == art and Q.ZoneArt(hold) == art)
	Q.BeginZoneScan()
end

-- A client's map of 1002x668 in files of 256, and one part of it that was explored.
local savedMap, savedExplored = C_Map, C_MapExplorationInfo
local asked = 0
C_Map = setmetatable({
	GetMapArtLayers = function(map)
		asked = asked + 1
		return map == 1423 and { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } or {}
	end,
	GetMapArtLayerTextures = function()
		return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }
	end,
}, { __index = savedMap })
C_MapExplorationInfo = { GetExploredMapTextures = function()
	return { { textureWidth = 300, textureHeight = 200, offsetX = 200, offsetY = 300, fileDataIDs = { 101, 102 }, isShownByMouseOver = false },
		{ textureWidth = 128, textureHeight = 128, offsetX = 300, offsetY = 300, fileDataIDs = { 103 }, isShownByMouseOver = true },
		{ textureWidth = 40, textureHeight = 200, offsetX = 700, offsetY = 300, fileDataIDs = { 104 }, isDrawOnTopLayer = true } }
end }
local function MapCanvas(width, height)
	local canvas = Canvas()
	canvas.width, canvas.height, canvas.drawn = width, height, 0
	function canvas:GetWidth() return self.width end
	function canvas:GetHeight() return self.height end
	local create = canvas.CreateTexture
	function canvas:CreateTexture()
		local picture = create(self)
		function picture:SetPoint(_, _, _, x, y) self.x, self.y = x, y end
		function picture:SetGradient(_, from, to) self.from, self.to = { a = from.a }, { a = to.a } end -- the same two each time (Paint.lua)
		function picture:SetBlendMode(mode) self.mode = mode end
		function picture:SetDrawLayer(_, level) self.level = level end
		function picture:AddMaskTexture(mask) self.masks = self.masks or {} self.masks[mask] = true end
		function picture:RemoveMaskTexture(mask) self.masks[mask] = nil end
		function picture:SetTexture(file) self.file, canvas.drawn = file, canvas.drawn + 1 end
		return picture
	end
	return canvas
end
-- What of a canvas is covered, by the map itself and by what was explored: { left, right, area } each.
local function Covered(canvas)
	local seen = { { 1e9, -1e9, 0 }, { 1e9, -1e9, 0 } }
	for _, picture in ipairs(canvas.pictures) do
		if picture:IsShown() and picture.mode == "BLEND" then
			local one = seen[picture.file > 100 and 2 or 1]
			one[1], one[2] = math.min(one[1], picture.x), math.max(one[2], picture.x + picture.width)
			one[3] = one[3] + picture.width * picture.height
		end
	end
	return seen[1], seen[2]
end
local function Near(one, other)
	return math.abs(one - other) < 0.01
end
-- What the client had no map of before now, as it was without any above, is asked again once more of the world is explored.
local drawn, layout = 0, T.LayoutTheme
T.LayoutTheme = function() drawn = drawn + 1 end
WOW.Fire("MAP_EXPLORATION_UPDATED")
WOW.Fire("MAP_EXPLORATION_UPDATED")
WOW.Advance(1)
WOW.RunTimers()
T.LayoutTheme = layout
check("M30d the list is drawn once when more is explored", drawn == 1, drawn)
local white = { 1, 1, 1 }
local plague = Q.ZoneArt("zone:139") -- from pixel 91 to 670 of its map, so 200 to 500 is explored of it
local scale = 315.2 / 579
local canvas = MapCanvas(315.2, 29)
local map = F.NewZoneMap(canvas, false)
map:Draw(plague, 29, 0.8, 0.1, white, 0.46, false)
local base, explored = Covered(canvas)
check("M31 a heading is covered by its map once, from side to side", Near(base[1], 0) and Near(base[2], 315.2) and Near(base[3], 315.2 * 29),
	table.concat(base, " "))
check("M31b with what was explored over it, and nothing that only shows under the mouse", Near(explored[1], (200 - 91) * scale)
	and Near(explored[2], (500 - 91) * scale) and Near(explored[3], 300 * scale * 29), table.concat(explored, " "))
local strong, faint = 0, 1
for _, picture in ipairs(canvas.pictures) do
	if picture:IsShown() and picture.mode == "BLEND" and picture.file <= 100 then
		strong = Near(picture.x + picture.width, 315.2) and picture.to.a or strong
		faint = Near(picture.x, 0) and picture.from.a or faint
	end
end
check("M31c it comes up from faint under the name to as strong as asked", faint < 0.05 and strong >= 0.8 and strong <= 1, faint .. " " .. strong)
local over, under = 0, -8
local wide = MapCanvas(700, 29)
F.NewZoneMap(wide, false):Draw({ map = 1423, x = 250, y = 400, head = 0.4, quests = 0.4 }, 29, 0.8, 0.1, white, 0.46, false)
for _, picture in ipairs(wide.pictures) do
	if picture.mode == "BLEND" and picture.file == 104 then
		over = picture.level
	elseif picture.file ~= 104 then
		under = math.max(under, picture.level)
	end
end
check("M31d what the client wants on top is over all the rest, and under our own lines", over > under and over + 1 < 0, over .. " " .. under)
local before = canvas.drawn
map:Draw(plague, 29, 0.8, 0.1, white, 0.46, false)
canvas.height = 29
map:Fit()
check("M32 the same again draws nothing", canvas.drawn == before and asked == 1, canvas.drawn - before .. " " .. asked)
map:Draw(plague, 29, 0.4, 0.1, white, 0.46, false)
local again = canvas.drawn
map:Draw(plague, 29, 0, 0.1, white, 0.46, false)
local shown = 0
for _, picture in ipairs(canvas.pictures) do
	shown = shown + (picture:IsShown() and 1 or 0)
end
check("M32b another strength does, and none of it is nothing", again > before and shown == 0, shown)
for _, width in ipairs({ 220, 460, 700 }) do
	canvas = MapCanvas(width, 29)
	F.NewZoneMap(canvas, false):Draw(plague, 29, 0.8, 0.1, white, 0.46, false)
	base = Covered(canvas)
	astray[#astray + 1] = not (Near(base[1], 0) and Near(base[2], width) and Near(base[3], width * 29)) and width or nil
end
check("M32c at any width", #astray == 0, table.concat(astray, " "))

-- Behind the quests it goes on where the heading's ends, as far down as they go and no further than the map.
canvas = MapCanvas(315.2, 100)
map = F.NewZoneMap(canvas, true)
map:Draw(plague, 29, 0.3, 0.25, white, 0.44, false)
local top, foot = 1, 0
for _, picture in ipairs(canvas.pictures) do
	if picture:IsShown() and picture.file <= 100 then
		top, foot = math.max(top == 1 and -1e9 or top, picture.y), math.max(foot, picture.height - picture.y)
	end
end
check("M33 behind the quests it goes from the heading down past the last of them", Near(top, 0) and foot >= 100 and foot < 141, top .. " " .. foot)
before = canvas.drawn
canvas.height = 110
map:Fit()
local small = canvas.drawn
canvas.height = 400
map:Fit()
check("M33b a little taller needs no more of it, much taller does", small == before and canvas.drawn > small)
-- As its zone opens the ground behind the quests grows from nothing to where it was drawn for.
before = canvas.drawn
local function Shown()
	local count = 0
	for _, picture in ipairs(canvas.pictures) do
		count = count + (picture:IsShown() and 1 or 0)
	end
	return count
end
local whole, steps = Shown(), {}
for _, height in ipairs({ 0, 0.5, 60, 200, 400 }) do
	canvas.height = height
	map:Fit()
	steps[#steps + 1] = Shown() == whole and "all" or Shown()
end
check("M33c opening a zone draws its map once, for all of the way", canvas.drawn == before and table.concat(steps, " ") == "0 0 all all all",
	canvas.drawn - before .. " " .. table.concat(steps, " "))
-- With nothing round the list its ends are soft, and not any more when there is.
local function Masks()
	local least, most = 9, 0
	for _, picture in ipairs(canvas.pictures) do
		if picture:IsShown() then
			local count = 0
			for _ in pairs(picture.masks or {}) do
				count = count + 1
			end
			least, most = math.min(least, count), math.max(most, count)
		end
	end
	return least .. most
end
local masks = { Masks() }
map:Draw(plague, 29, 0.3, 0.25, white, 0.44, true)
masks[2] = Masks()
map:Draw(plague, 29, 0.3, 0.25, white, 0.44, false)
masks[3] = Masks()
check("M33d soft ends come and go on the same pieces", table.concat(masks, " ") == "11 22 11", table.concat(masks, " "))
canvas = MapCanvas(315.2, 29)
F.NewZoneMap(canvas, false):Draw(Q.ZoneArt("zone:36"), 29, 0.8, 0.1, white, 0.46, false) -- the stub has only the one map
local gone = #canvas.pictures
C_Map = savedMap
canvas = MapCanvas(315.2, 29)
F.NewZoneMap(canvas, false):Draw(Q.ZoneArt("zone:12"), 29, 0.8, 0.1, white, 0.46, false)
F.NewZoneMap(canvas, false):Draw(nil, 29, 0.8, 0.1, white, 0.46, false)
check("M34 a client without that map, or without maps, has a plain band", gone == 0 and #canvas.pictures == 0)
F.NewZoneMap(canvas, false):Draw(Q.ZoneArt("zone:1584"), 29, 0.8, 0.1, white, 0.46, false)
check("M34b a dungeon has its painting", #canvas.pictures > 0 and tostring(canvas.pictures[1].file):find("BlackrockDepths", 1, true) ~= nil)
canvas = MapCanvas(315.2, 29)
F.NewZoneMap(canvas, false):Draw(Q.ZoneArt("zone:1581"), 29, 0.8, 0.1, white, 0.46, false)
local fromRight = true
for _, picture in ipairs(canvas.pictures) do
	fromRight = fromRight and picture.part and picture.part[1] > picture.part[2]
end
check("M34c and one that is turned is drawn from its right to its left", #canvas.pictures > 0 and fromRight)
-- A battleground and a new place have a picture, which stands at the right and is no wider than it is there.
do
	local wrong = {}
	for area, file in pairs({ [2597] = "AlteracValley", [3277] = "ZonePictures", [16611] = "ZonePictures", [2159] = "Onyxia", [16550] = "Default" }) do
		for _, behind in ipairs({ false, true }) do
			local own, left, right = MapCanvas(315.2, behind and 90 or 29), 1e9, 0
			F.NewZoneMap(own, behind):Draw(Q.ZoneArt("zone:" .. area), 29, 0.8, 0.1, white, 0.46, false)
			for _, picture in ipairs(own.pictures) do
				if picture:IsShown() and picture.mode == "BLEND" and tostring(picture.file):find(file, 1, true) then
					left, right = math.min(left, picture.x), math.max(right, picture.x + picture.width)
				end
			end
			wrong[#wrong + 1] = not (left > 80 and Near(right, 315.2)) and area .. " " .. left .. " " .. right or nil
		end
	end
	check("M34e a battleground and a new place have a picture, at the right", #wrong == 0, table.concat(wrong, ", "))
	check("M34f the Ruins of Lordaeron have theirs whichever of the two places it is", Q.ZoneArt(Q.LogZone("Ruins of Lordaeron")) == Q.ZoneArt("zone:16611"))
end
C_MapExplorationInfo = savedExplored

------------------------------------------------------------------------------------------------------------------------
-- Hovering a quest (Tracker/TrackerHover.lua)
------------------------------------------------------------------------------------------------------------------------
own = {}
for _, theme in ipairs(Q.THEMES) do
	Q.SetTheme(theme.key)
	own[#own + 1] = T.HoverStyle() == "card" and Q.Own("questHover") == "card" and not Q.IsChanged("questHover") and "card" or theme.key
end
Q.SetTheme("original")
check("M22 every module comes with a card behind the quest under the mouse", table.concat(own, " ") == "card card card card card", table.concat(own, " "))
Q.Set("questHover", "sparkly")
check("M23 a style this version doesn't know is the default", T.HoverStyle() == "card")
Q.Set("questHover", "words")
local block = CreateFrame("Frame")
block.offsetX = 18
function block:GetFrameLevel() return 5 end
T.ShowHover(block)
T.HideHover(block)
T.DropHover(block)
check("M24 brighter text alone makes nothing", block.qcHover == nil)
Q.Set("questHover", "card")
T.ShowHover(block)
local art = block.qcHover
local lit = art and art:IsShown()
T.DropHover(block)
check("M25 the others light the quest, and nothing is left when it goes", lit and not art:IsShown())
do -- in a fight too: a light moves nothing
	local tween, speed, times = Q.Motion.Tween, db.animSpeed, {}
	function Q.Motion.Tween(key, _, _, seconds) times[#times + 1] = key == art and (seconds > 0 and "fades" or "at once") or nil end
	WOW.combat = true
	T.ShowHover(block)
	T.HideHover(block)
	db.animSpeed = "off"
	T.ShowHover(block)
	T.HideHover(block)
	WOW.combat, db.animSpeed, Q.Motion.Tween = false, speed, tween
	check("M25b it fades in a fight as well, and with animations off never", table.concat(times, ", ") == "fades, at once", table.concat(times, ", "))
	T.DropHover(block)
end
Q.Set("questHover", Q.defaults.questHover)

local seen = {}
function block:OnHeaderEnter() seen[#seen + 1] = self.qcOnGoals and "goals lit" or "title lit" end
function block:OnHeaderLeave() seen[#seen + 1] = self.qcOnGoals and "goals left" or "title left" end
block.qcOnGoals, block.qcWatched = false, false
T.WatchGoals(block)
local enter = block:GetScript("OnEnter")
T.WatchGoals(block)
enter(block)
block:GetScript("OnLeave")(block)
block:OnHeaderEnter()
local mouse, passed = {}, 0
function block:SetMouseMotionEnabled(on) mouse.motion = on end
function block:SetMouseClickEnabled(on) mouse.click = on end
function block:SetPassThroughButtons(...) passed = passed + select("#", ...) end
block.qcWatched, block.qcPasses = false, false
WOW.combat = true
T.WatchGoals(block)
check("M27b the goals notice the mouse and its clicks", mouse.motion and mouse.click)
check("M27c nothing the game refuses in combat", passed == 0, passed)
WOW.combat = false
T.WatchGoals(block)
T.WatchGoals(block)
check("M27d the other mouse buttons go on to the game, asked for once", passed == 29, passed)
block.qcWatched, block.qcPasses, passed = false, false, 0
WOW.combat = true
T.WatchGoals(block)
WOW.combat = false
T.WatchLateGoals()
T.WatchLateGoals()
check("M27e also for a quest first drawn in a fight, when it is over", passed == 29, passed)
enter = block:GetScript("OnEnter")
local clicks = {}
function block:OnHeaderClick(button) clicks[#clicks + 1] = button end
local click = block:GetScript("OnMouseUp")
click(block, "LeftButton", true)
click(block, "RightButton", true)
click(block, "LeftButton", false)
click(block, "Button4", true)
check("M27 the goals take the title's clicks, left and right, and not a drag that ends elsewhere",
	table.concat(clicks, " ") == "LeftButton RightButton", table.concat(clicks, " "))
check("M26 the goals light the quest as its title does, and the title's own hover isn't taken for theirs",
	table.concat(seen, ", ") == "goals lit, goals left, title lit" and block:GetScript("OnEnter") == enter,
	table.concat(seen, ", "))

-- A button on the quest: its icon, item, party badge or Spoken's.
do
	local quest, button, was = CreateFrame("Frame"), CreateFrame("Button"), {}
	local parent = quest
	function button:GetParent() return parent end
	function quest:OnHeaderEnter() was[#was + 1] = self.qcOnGoals and "lit" or "lit with its tooltip" end
	function quest:OnHeaderLeave() was[#was + 1] = self.qcOnGoals and "left" or "left with its tooltip" end
	T.WatchPart(button)
	T.WatchPart(button)
	button:GetScript("OnEnter")(button)
	parent = nil -- the button goes to another quest under the mouse
	button:GetScript("OnLeave")(button)
	button:GetScript("OnLeave")(button)
	check("M28 the mouse on a button of a quest lights the quest too, once, and lets go of the one it lit", table.concat(was, ", ") == "lit, left"
		and quest.qcOnGoals == nil, table.concat(was, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- The foot of the list: where it ends with a zone's heading, that heading's band ends at the border, whatever the border is
------------------------------------------------------------------------------------------------------------------------
do
	local feet = {}
	Q.SetTheme("adventurer")
	for _, look in ipairs({
		{ shown = true, border = true, pad = 6, inside = 1.5, radius = 10 },
		{ shown = true, border = true, pad = 12, inside = 2.5, radius = 0 },
		{ shown = true, border = false, pad = 6, inside = 0, radius = 14 },
		{ shown = true, border = true, pad = 0, inside = 2.5, radius = 14 },
	}) do
		local border = look.pad - (look.border and look.inside or 0)
		local gap = border + F.ListFoot(look, true) -- the band goes this much less far below the frame than the border's inside
		local open = F.ListFoot(look, false)
		if border > 0.5 and (gap < 0 or gap > 0.5) or border <= 0 and F.ListFoot(look, true) ~= 8 or open ~= 12 then
			feet[#feet + 1] = ("pad %d: %.1f %.1f"):format(look.pad, gap, open)
		end
	end
	local loose = { shown = false, border = false, pad = 0, inside = 0, radius = 0 }
	check("M17 a list that ends with a zone's heading ends at the border", #feet == 0, table.concat(feet, "; "))
	check("M17b with nothing round it, it keeps the room it has under quests", F.ListFoot(loose, true) == 8 and F.ThemeUnder(loose) == 0)

	-- With nothing round the list the ground of a zone goes a little under both headings beside it, where it ends softly: else the world
	-- shows between them as a gap.
	local create, perUnit = CreateFrame, T.PixelsPerUnit
	function T.PixelsPerUnit() return 1 end
	local list = F.NewThemeList(create("Frame"))
	local function Joins(edges)
		local first, next = create("Frame"), create("Frame")
		function first:GetHeight() return 28 end
		next.GetHeight = first.GetHeight
		CreateFrame = function(...)
			local frame = create(...)
			frame.SetPoint = function(self, point, _, _, _, y)
				self.hung = self.hung or {}
				self.hung[point] = y or 0
			end
			local make = frame.CreateTexture
			function frame:CreateTexture(...)
				local texture = make(self, ...)
				texture.owner, texture.hung = self, {}
				function texture:SetPoint(point, _, to, _, y) self.hung[point] = tostring(to) .. " " .. tostring(y) end
				function texture:SetHeight(height) self.tall = height end
				return texture
			end
			frame.parent = select(3, ...)
			return frame
		end
		list:Layout(F.ThemeArt(), { { row = first, open = true, name = "one" }, { row = next, name = "two" } }, { next, "BOTTOM", 14 }, edges, false)
		CreateFrame = create
		local bed = list.beds[1]
		return bed.hung.TOP, bed.hung.BOTTOM
	end
	local over, under = Joins(true)
	check("M17d with nothing round the list there is no gap between a zone's quests and the headings", over == 3 and under == -3, tostring(over) .. " "
		.. tostring(under))
	over, under = Joins(false)
	check("M17e with a border they only touch", over == 0 and under == 0, tostring(over) .. " " .. tostring(under))
	T.PixelsPerUnit = perUnit

	local savedFirst = T.module and T.module.firstBlock
	local own = T.module
	T.module = own or {}
	local quest, zone = { template = "a quest's" }, { template = T.ZONE_TEMPLATE }
	T.module.firstBlock, zone.nextBlock = zone, quest
	local quests = T.EndsFolded()
	quest.nextBlock = { template = T.ZONE_TEMPLATE }
	local folded = T.EndsFolded()
	T.module.firstBlock = nil
	check("M17c and it knows which it ends with", not quests and folded and not T.EndsFolded())
	T.module.firstBlock = savedFirst
	T.module = own
end

------------------------------------------------------------------------------------------------------------------------
-- Pictures: every Theme*, Hover* and Fx* picture the code names is there, and every one named after MEDIA
------------------------------------------------------------------------------------------------------------------------
local missing, named = {}, {}
for line in io.lines(ROOT .. "/CleanQuestTracker.toc") do
	local path = line:gsub("%s+$", ""):gsub("\\", "/")
	if path:match("%.lua$") then
		local file = assert(io.open(ROOT .. "/" .. path, "rb"))
		local code = file:read("*a")
		for _, kind in ipairs({ "Theme", "Hover", "Fx" }) do
			for name in code:gmatch('[\\"](' .. kind .. '%u%a+%d?)"') do
				named[name] = true
			end
		end
		if code:find("local MEDIA = Q.MEDIA", 1, true) then
			for name in code:gmatch('MEDIA %.%. "(%a+%d?)"') do
				named[name] = true
			end
		end
		file:close()
	end
end
-- The title bar's icons: a picture for every set in every module's colours.
local icon, icons, wrong = { SetTexture = function(self, file)
	self.file = file
end, SetTexCoord = function(self, left, right, top, bottom)
	self.at = { left, right, top, bottom }
end }, {}, {}
for _, info in ipairs(Q.THEMES) do
	for _, set in ipairs(F.TITLE_ICONS) do
		Q.WithLook(Q.Resolve(info.key, { titleIcons = set.key }), function()
			local places = {}
			for _, sign in ipairs({ "pin", "expand", "collapse", "search", "focus", "cog", "lock", "unlock", "minus", "plus" }) do
				for _, lit in ipairs({ false, true }) do
					F.DrawTitleIcon(icon, sign, lit)
					local at = icon.at
					local place = table.concat(at, " ")
					wrong[#wrong + 1] = (at[1] < 0 or at[2] > 1 or at[3] < 0 or at[4] > 1 or places[place]) and info.key .. " " .. sign or nil
					places[place] = true
				end
			end
		end)
		local name = icon.file:match("Media\\(%a+)$")
		named[name], icons[name] = true, (icons[name] or "") .. info.key .. " "
	end
end
check("M16a each icon of the title bar has a place of its own in its picture, at rest and lit", #wrong == 0, table.concat(wrong, ", "))
check("M16b Framed has Original's icons, and each theme its own", icons.TitleSoftOriginal == "original framed " and icons.TitleSoftAdventurer == "adventurer "
	and icons.TitlePolishedThunder == "thunder " and icons.TitleRunDarnassus == "darnassus ")
Q.Set("titleIcons", "soft")
local plain, other = F.TitleIcons().key, nil
Q.WithLook(Q.Resolve("darnassus"), function()
	other = F.TitleIcons().key
end)
Q.Set("titleIcons", "of another version")
check("M16c a new player has Polished, each module keeps its own choice, and one that isn't there is Polished", Q.defaults.titleIcons == "polished"
	and plain == "soft" and other == "polished" and F.TitleIcons().key == "polished")
Q.Set("titleIcons", nil)

-- What a button of the title bar does with the mouse on it: lit, a little lower while pressed, and lit without it while what it turns on is on.
do
	local button, says = CreateFrame("Button"), {}
	button.CreateTexture = function()
		return { SetSize = function() end, SetTexture = function() end, SetTexCoord = function(self, _, _, top)
			self.lit = top > 0.5
		end, SetPoint = function(self, _, _, y)
			self.y = y or 0
		end }
	end
	F._internal.DressButton(button, "pin")
	local function Say(name, which)
		if name then
			button:GetScript(name)(button, which)
		end
		says[#says + 1] = (button.icon.lit and "lit" or "rest") .. (button.icon.y < 0 and " down" or "")
	end
	Say()
	Say("OnEnter")
	Say("OnMouseDown", "RightButton")
	Say("OnMouseDown", "LeftButton")
	Say("OnMouseUp", "LeftButton")
	Say("OnMouseDown", "LeftButton")
	Say("OnLeave")
	Say("OnEnter")
	Say("OnHide")
	F._internal.SetSign(button, "pin", true)
	Say()
	Say("OnEnter")
	Say("OnLeave")
	F._internal.SetSign(button, "pin", false)
	Say()
	check("M16d a button of the title bar is lit under the mouse and while it is on, and goes down with a left press only", table.concat(says, ", ")
		== "rest, lit, lit, lit down, lit, lit down, rest, lit, rest, lit, lit, lit, rest", table.concat(says, ", "))
end
local count = 0
for name in pairs(named) do
	count = count + 1
	local file = io.open(ROOT .. "/Media/" .. name .. ".blp", "rb") or io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
	if file then
		file:close()
	else
		missing[#missing + 1] = name
	end
end
check("M16 every picture the themes, backgrounds, hover and settings draw is in Media", count == 81 and #missing == 0,
	count .. " named, missing " .. table.concat(missing, ", "))

db.themes = savedThemes
for key, value in pairs(saved) do
	db[key] = value
end
Q.ReadLook()
