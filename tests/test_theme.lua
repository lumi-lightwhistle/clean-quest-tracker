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
local saved, savedThemes = { theme = db.theme, questHover = db.questHover, fontSize = db.fontSize }, db.themes
for _, key in ipairs(LOOK) do
	saved[key] = db[key]
end
-- Nothing changed in any theme, and Original on.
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

-- What makes up a theme on the settings' Theme page.
local function Things()
	local keys = {}
	for _, page in ipairs(Q.Options.PAGES) do
		for _, group in ipairs(page.draw and page.groups or {}) do
			for _, spec in ipairs(group[3]) do
				keys[#keys + 1] = spec.k ~= "theme" and spec.k or nil
			end
		end
	end
	return keys
end
-- How many of them the player changed in a theme, and how many of those are colours. `add` is the add-on.
local function Changes(add, theme)
	local count, colors, on = 0, 0, add.ThemeKey()
	add.SetTheme(theme)
	for _, key in ipairs(Things()) do
		if add.IsChanged(key) then
			count, colors = count + 1, colors + (key:find("^color") and 1 or 0)
		end
	end
	add.SetTheme(on)
	return count, colors
end

------------------------------------------------------------------------------------------------------------------------
-- Original
------------------------------------------------------------------------------------------------------------------------
check("M1 a new player starts on Original", Q.defaults.theme == "original" and Q.THEMES[1].key == "original")
Q.Set("colorZone", "abcdef")
check("M2 Original draws the player's own settings", Q.Look() == nil and Same(Q.Color("colorZone"), "abcdef")
	and db.colorZone == "abcdef" and Q.TextEdge() == nil and Q.OpacityKey() == "opacity" and not Q.HasThemeColor("zoneShade"))
check("M3 what belongs to a look, and nothing else", table.concat(LOOK, " ") == "backdrop background backgroundSpeed backgroundStrength "
	.. "boldZones border borderFinish borderWeight colorBadge colorBar colorCount colorDone colorObjective colorSearch colorTitle "
	.. "colorUntracked colorZone cornerSize difficulty opacity padding pictureOpacity poiStyle textEdge", table.concat(LOOK, " "))
local wrong = {}
for _, key in ipairs(LOOK) do
	wrong[#wrong + 1] = Q.defaults[key] == nil and key or nil
end
check("M3b each has a default", #wrong == 0, table.concat(wrong, " "))
check("M4 Original leaves a goal's words alone", T.MarkGoal("7/10 Crystals") == "7/10 Crystals")

------------------------------------------------------------------------------------------------------------------------
-- Moonglow, and changing it
------------------------------------------------------------------------------------------------------------------------
Q.SetAll({ colorDone = "123456", colorObjective = "654321", backdrop = true, borderWeight = "heavy", cornerSize = 4, difficulty = false })
Q.SetTheme("moonglow")
check("M5 Moonglow starts from its own colours, and Original's stay saved", Same(Q.Color("colorZone"), "f1f5ff")
	and Same(Q.Color("colorObjective"), "b9c3da") and Q.Get("poiStyle") == "moon" and Q.Get("borderFinish") == "silver"
	and db.colorZone == "abcdef" and db.colorObjective == "654321" and db.poiStyle == "game")
check("M6 what it has no say in, it takes over from Original", Same(Q.Color("colorDone"), "123456") and Q.Get("backdrop") == true
	and Q.Get("border") == false and Q.Get("borderWeight") == "heavy" and Q.Get("cornerSize") == 4 and Q.Get("difficulty") == false)
Q.SetAll({ colorDone = "00ff00", border = true })
local kept = db.colorDone .. " " .. tostring(db.border)
Q.SetTheme("original")
Q.SetAll({ backdrop = false, cornerSize = 8 })
Q.SetTheme("moonglow")
check("M6b only the first time: from then on neither changes the other", kept == "123456 false" and Q.Get("backdrop") == true
	and Q.Get("cornerSize") == 4 and Same(Q.Color("colorDone"), "00ff00") and Q.Get("border") == true, kept)
check("M7 its background uses the darkness of the pictures", Q.OpacityKey() == "pictureOpacity" and Q.defaults.pictureOpacity == 0.84)

Fresh()
Q.Set("colorZone", "abcdef")
Q.SetTheme("moonglow")
Q.Set("colorZone", "ff8800")
local seen = { Hex(Q.Color("colorZone")), db.colorZone }
Q.SetTheme("original")
seen[3] = Hex(Q.Color("colorZone"))
Q.SetTheme("moonglow")
seen[4] = Hex(Q.Color("colorZone"))
check("M8 every colour can be changed, and each theme remembers its own", table.concat(seen, " ") == "ff8800 abcdef abcdef ff8800",
	table.concat(seen, " "))
Q.Set("fontSize", 15)
check("M8b other settings are the same in every theme", db.fontSize == 15 and Q.Get("fontSize") == 15)
Q.Set("fontSize", saved.fontSize)
Q.Set("colorZone", "f1f5ff")
check("M8c choosing the theme's own is no change", next(db.themes.moonglow.changes) == nil and Changes(Q, "moonglow") == 0
	and Q.Own("colorZone") == "f1f5ff")

-- Everything a theme says can be read: Q.Color falls back quietly for a colour it can't.
local colours, wrong = 0, {}
for name, hex in pairs(Q.Look().colors) do
	colours = colours + 1
	wrong[#wrong + 1] = not Same(Q.Color(name), hex) and name or nil
end
for _, name in ipairs({ "zoneShade", "zoneLine", "goalCount", "goalDone", "badgeNumber", "title", "icon", "iconLit", "rule",
	"barStart", "barTip", "barTrack", "strip", "hoverLight", "hoverBright", "difficulty0", "difficulty1", "difficulty2",
	"difficulty3", "difficulty4" }) do
	wrong[#wrong + 1] = not Q.HasThemeColor(name) and name or nil
end
check("M9 every colour a theme draws with is there and can be read", colours == 20 and #wrong == 0,
	colours .. " colours, wrong: " .. table.concat(wrong, ", "))
wrong = {}
for key, value in pairs(Q.Look().starts) do
	local fine = Q.Resolve("original")[key] ~= nil and type(value) == type(Q.defaults[key])
	if key:find("^color") then
		fine = fine and Same(Q.Color(key), value)
	end
	wrong[#wrong + 1] = not fine and key or nil
end
check("M9b and every setting it starts from", #wrong == 0 and T.PoiStyle() == Q.Look().starts.poiStyle
	and Q.Background().key == Q.Look().starts.background and Q.TextEdge() == "OUTLINE", table.concat(wrong, " "))
local lit = Q.Color("colorObjective")
check("M9c a hovered goal can go back to its own colour", lit.reverse.reverse == lit)

-- Some of a theme's colours go with one of the player's: the theme's own until that one is changed, then made from it.
local follow, stuck = { zoneShade = "colorZone", zoneLine = "colorZone", goalCount = "colorObjective", goalDone = "colorObjective",
	badgeNumber = "colorBadge", barStart = "colorBar", barTip = "colorBar" }, {}
for name, key in pairs(follow) do
	local before = Hex(Q.Color(name))
	Q.Set(key, "cc2211")
	local red = Q.Color(name)
	if Hex(red) == before or red.r <= red.b then
		stuck[#stuck + 1] = name
	end
	Q.Set(key, Q.Own(key))
	if Hex(Q.Color(name)) ~= before then
		stuck[#stuck + 1] = name .. " stays"
	end
end
check("M9d the colours beside one follow it, and go back with it", #stuck == 0, table.concat(stuck, ", "))
Q.Set("colorZone", "cc2211")
check("M9e the line under a zone is its heading's colour", Same(Q.Color("zoneLine"), "cc2211"), Hex(Q.Color("zoneLine")))
Fresh()

-- What the player changed: how much, and putting it back.
local function Count(theme)
	return table.concat({ Changes(Q, theme) }, " of them colours: ")
end
local function PutBack()
	Q.SetAll(Q.OwnValues(Things()))
end
Q.SetTheme("moonglow")
Q.SetAll({ colorZone = "cc2211", colorBar = "cc2211" })
local counts = { Count("moonglow") }
Q.SetAll({ difficulty = false, colorTitle = "cc2211", backdrop = true, background = "embers", border = true, borderFinish = "dark" })
counts[2] = Count("moonglow")
counts[3] = Count("original")
check("M10o changes are counted as the player makes them: a colour or by difficulty is one, as is a background or none",
	table.concat(counts, "; ") == "2 of them colours: 2; 5 of them colours: 3; 0 of them colours: 0", table.concat(counts, "; "))
Q.SetTheme("original")
Q.Set("colorZone", "abcdef")
Q.SetTheme("moonglow")
local before = Q.Snapshot()
PutBack()
local reset = Count("moonglow") .. " " .. Hex(Q.Color("colorZone")) .. " " .. Q.Get("background") .. " " .. tostring(Q.Get("border"))
	.. " " .. db.colorZone
check("M10p all of it can be put back, in that theme only", reset == "0 of them colours: 0 f1f5ff stardust false abcdef", reset)
Q.PutBack(Q.ChangedSince(before))
check("M10q and that can be undone", Count("moonglow") == "5 of them colours: 3" and Same(Q.Color("colorTitle"), "cc2211")
	and Q.Get("background") == "embers" and Q.Get("borderFinish") == "dark", Count("moonglow"))
Q.SetTheme("original")
Q.SetAll({ poiStyle = "button", backdrop = true })
Q.Set("fontSize", 15)
before = Q.Snapshot()
PutBack()
reset = Count("original") .. " " .. db.colorZone .. " " .. db.poiStyle .. " " .. tostring(db.backdrop) .. " " .. db.fontSize
Q.PutBack(Q.ChangedSince(before))
check("M10r the same in Original, whose other settings stay", reset == "0 of them colours: 0 d9b04a game false 15"
	and db.colorZone == "abcdef" and db.poiStyle == "button" and db.backdrop == true and Count("moonglow") == "5 of them colours: 3", reset)
Fresh()
Q.Set("fontSize", saved.fontSize)
Q.SetTheme("moonglow")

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
Q.PaintEdge(text, "CQT_TEST_FONT")
local first = made
font.size = 18
Q.PaintEdge(text, "CQT_TEST_FONT")
local second = made
Q.SetTheme("original")
Q.PaintEdge(text, "CQT_TEST_FONT")
check("M10c a theme's text edge follows its font and comes off after", first == "14OUTLINE" and second == "18OUTLINE"
	and made == "CQT_TEST_FONT", ("%s %s %s"):format(tostring(first), tostring(second), tostring(made)))
Q.SetTheme("moonglow")
Q.PaintEdge(text, "CQT_TEST_FONT")
check("M10e and goes back on at the same size", made == "18OUTLINE", tostring(made))
Q.SetTheme("original")
made = nil
Q.PaintEdge(CreateFrame("Frame"), "CQT_TEST_NO_FONT")
check("M10d text that never had one is not touched", made == nil)

-- The Text edge setting: one for each theme, and what each choice does to a line of text.
local function Edges(original, moonglow)
	local out = {}
	for index, theme in ipairs({ "original", "moonglow" }) do
		Q.SetTheme(theme)
		Q.Set("textEdge", ({ original, moonglow })[index] or Q.Own("textEdge"))
		out[index] = Q.Get("textEdge") .. "=" .. tostring(Q.TextEdge())
	end
	return table.concat(out, " ")
end
local edges = Edges()
check("M10f each theme starts with the edge it always had", edges == "game=nil outline=OUTLINE", edges)
edges = Edges("outline", "shadow")
check("M10g and keeps its own", edges == "outline=OUTLINE shadow=SHADOW", edges)
edges = Edges("sparkly", "sparkly")
check("M10h one this version doesn't know is the theme's usual", edges == "game=nil outline=OUTLINE", edges)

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
	Q.Set("textEdge", edge)
	Q.Font(line, 15, Q.TextEdge())
	T.PaintZone(zone, gold)
	bold[index] = Drawn()
end
check("M10m bold headings with each edge", table.concat(bold, "; ")
	== "plain 1,0 0.5; plain 1,0 0.5; OUTLINE 1,-1 0; plain 1,0 0.5", table.concat(bold, "; "))
Q.SetAll({ boldZones = false, textEdge = "shadow" })
Q.Font(line, 15, Q.TextEdge())
T.PaintZone(zone, gold)
check("M10n without bold they have the edge of the rest", Drawn() == "plain 1.5,-1.5 0", Drawn())

Fresh()
Q.Set("colorZone", "abcdef")
Q.SetTheme("sparkly")
check("M11 a theme this version doesn't know draws as Original", Q.Look() == nil and Q.ThemeKey() == "original"
	and Same(Q.Color("colorZone"), "abcdef"))
Q.SetTheme("original")

-- A sample in the settings is drawn in a look of its own, and the one in use comes back even if the drawing fails.
local inside
Q.WithLook(Q.Resolve("moonglow"), function(what)
	inside = Q.ThemeKey() .. " " .. what .. " " .. Hex(Q.Color("colorZone")) .. " " .. Q.Get("poiStyle") .. " " .. tostring(Q.TextEdge())
end, "sample")
local fails = not pcall(Q.WithLook, Q.Resolve("moonglow"), function()
	error("stop")
end)
check("M12 a sample's look ends with the sample", inside == "moonglow sample f1f5ff moon OUTLINE" and fails and Q.Look() == nil
	and Same(Q.Color("colorZone"), "abcdef"), inside)
local trying = Q.Resolve("moonglow", { colorZone = "cc2211", backdrop = true, border = false })
check("M12b trying something saves nothing", Same(trying.colors.colorZone, "cc2211") and Same(trying.colors.zoneLine, "cc2211")
	and trying.backdrop == true and trying.poiStyle == "moon" and db.themes.moonglow == nil and db.backdrop == false)
local outer, inner, after
Q.WithLook(Q.Resolve("moonglow"), function()
	outer = Q.ThemeKey()
	Q.WithLook(Q.Resolve("original"), function()
		inner = Q.ThemeKey()
	end)
	after = Q.ThemeKey()
end)
check("M12c one sample can hold another", outer == "moonglow" and inner == "original" and after == "moonglow" and Q.ThemeKey() == "original")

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
local shown = Loaded({ bgTheme = "moonglow", backdrop = true, opacity = 0.6, colorZone = "ffd100" })
check("M13 a Moonglow background that showed becomes the theme", shown.theme == "moonglow" and shown.bgTheme == nil
	and shown.schema == Q.SCHEMA and shown.opacity == 0.6 and shown.colorZone == "ffd100"
	and shown.pictureOpacity == Q.defaults.pictureOpacity and shown.backdrop == true and shown.border == Q.defaults.border)
local chosen = Loaded({ bgTheme = "moonglow", backdrop = true, border = true, opacity = 0.3 }, 6)
check("M13b also from older versions, with a darkness and border the player chose", chosen.theme == "moonglow"
	and chosen.pictureOpacity == 0.3 and chosen.opacity == 0.3 and chosen.border == true)
local hidden = Loaded({ bgTheme = "moonglow", backdrop = false })
check("M14 one that never showed changes nothing", hidden.theme == "original" and hidden.bgTheme == nil)
check("M15 everyone else stays on Original", Loaded({ bgTheme = "current", backdrop = true }).theme == "original"
	and Loaded({}).theme == "original")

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
local moon, client = From100({ theme = "moonglow", background = "embers", themeBackground = "moonwell", themeTextEdge = "game", textEdge = "shadow",
	backdrop = true, border = true, borderWeight = "standard", borderFinish = "aged", padding = 12, pictureOpacity = 0.45, colorZone = "abcdef",
	colorDone = "123456", poiStyle = "glyph", boldZones = true, difficulty = false })
local shows = Shows(client, { "background", "textEdge", "backdrop", "border", "borderFinish", "padding", "pictureOpacity", "colorZone", "colorDone",
	"poiStyle", "boldZones", "difficulty" })
check("M13c Moonglow looks as it did, with the background and text edge it had", client.ThemeKey() == "moonglow"
	and shows == "moonwell game true true silver 12 0.45 f1f5ff 123456 moon false false" and moon.schema == Q.SCHEMA, shows)
check("M13d those two are what the player changed in it", table.concat({ Changes(client, "moonglow") }, " ") == "2 0")
client.SetTheme("original")
shows = Shows(client, { "background", "textEdge", "backdrop", "border", "borderFinish", "borderWeight", "padding", "colorZone", "poiStyle", "boldZones" })
check("M13e and Original is as they left it", shows == "embers shadow true true aged standard 12 abcdef glyph true", shows)
client.SetAll({ padding = 3, backdrop = false, colorDone = "654321" })
client.SetTheme("moonglow")
shows = Shows(client, { "padding", "backdrop", "colorDone" })
check("M13k changing one leaves the other alone from the first login on", shows == "12 true 123456", shows)
local plain
plain, client = From100({ theme = "original", themeBackground = "stardust", themeTextEdge = "outline", background = "plain", textEdge = "game" })
check("M13f someone who changed nothing has changed nothing", plain.themes.moonglow == nil and Changes(client, "moonglow") == 0
	and Changes(client, "original") == 0)
plain, client = From100({ theme = "original", themeBackground = "wisps", themeTextEdge = "outline", border = true, backdrop = true })
client.SetTheme("moonglow")
check("M13g a background chosen in Moonglow waits there", client.Get("background") == "wisps" and client.Get("textEdge") == "outline"
	and client.Get("border") == true and Changes(client, "moonglow") == 1)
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
check("M13j the settings that went leave nothing behind", #wrong == 0, table.concat(wrong, " "))

------------------------------------------------------------------------------------------------------------------------
-- Backgrounds (Core/Backgrounds.lua)
------------------------------------------------------------------------------------------------------------------------
Fresh()
check("M17 a new player has the plain panel", Q.defaults.background == "plain" and Q.defaults.backgroundSpeed == "normal"
	and Q.defaults.backgroundStrength == 1 and not Q.FindBackground("plain").layers)
Q.Set("background", "embers")
local own = Q.Background().key .. " " .. Q.OpacityKey()
Q.SetTheme("moonglow")
Q.Set("background", "wisps")
own = own .. " " .. Q.Background().key .. " " .. Q.OpacityKey()
Q.SetTheme("original")
check("M18 Original and a theme remember their own", own == "embers pictureOpacity wisps pictureOpacity" and Q.Background().key == "embers", own)
Q.Set("background", "plain")
own = Q.Background().key .. " " .. Q.OpacityKey()
Q.Set("background", "sparkly")
check("M19 one this version doesn't know shows as Plain dark, with its darkness", own == "plain opacity"
	and Q.Background().key == "plain" and Q.OpacityKey() == "opacity", own)
check("M19b the darkness of one that isn't on can be asked too", Q.OpacityKey(Q.FindBackground("wisps")) == "pictureOpacity")

-- The scrolling animations, which the client only makes from XML: each template moves the way its name says.
local file = assert(io.open(ROOT .. "/UI/FrameSky.xml", "rb"))
local xml = file:read("*a")
file:close()
local templates, misnamed = {}, {}
for name, u, v in xml:gmatch('<AnimationGroup name="(%w+)".-offsetU="(%-?%d+)" offsetV="(%-?%d+)"') do
	templates[name] = true
	if name ~= F.ScrollTemplate({ tonumber(u), tonumber(v) }) then
		misnamed[#misnamed + 1] = name
	end
end

-- A picture that repeats has to move by whole pictures, or it would jump each time round.
local seen, broken = {}, {}
for _, background in ipairs(Q.BACKGROUNDS) do
	local fine = not seen[background.key] and background.name
	seen[background.key] = true
	for _, layer in ipairs(background.layers or {}) do
		local move = layer.move
		fine = fine and (layer.art or layer.glow) and #background.layers <= 6 and (not move or layer.tile and move[1] % 1 == 0
			and move[2] % 1 == 0 and move[3] > 0 and (layer.tile == "both" or move[2] == 0))
		if move then
			local template = F.ScrollTemplate(move)
			fine = fine and templates[template] ~= nil
			templates[template] = templates[template] and "used"
		end
	end
	for _, sprite in ipairs(background.sprites or {}) do
		fine = fine and sprite.art and sprite.size and (sprite.turn or sprite.at and (sprite.wander or sprite.fall))
	end
	if not fine then
		broken[#broken + 1] = background.key
	end
end
check("M20 every background can be drawn", #Q.BACKGROUNDS == 17 and #broken == 0, table.concat(broken, ", "))
for name, used in pairs(templates) do
	if used ~= "used" then
		misnamed[#misnamed + 1] = name .. " (unused)"
	end
end
check("M20b the scrolling templates are named for the way they move, and all used", next(templates) and #misnamed == 0,
	table.concat(misnamed, ", "))

local speeds = {}
for _, speed in ipairs({ "still", "slow", "normal", "lively", "sparkly" }) do
	Q.Set("backgroundSpeed", speed)
	speeds[#speeds + 1] = Q.BackgroundSpeed()
end
Q.Set("backgroundSpeed", "lively")
local animSpeed = db.animSpeed
db.animSpeed = "off"
speeds[#speeds + 1] = Q.BackgroundSpeed()
db.animSpeed = animSpeed
check("M21 Background movement and Animation speed None hold it still", table.concat(speeds, " ") == "0 0.5 1 2 1 0", table.concat(speeds, " "))

------------------------------------------------------------------------------------------------------------------------
-- Hovering a quest (Tracker/TrackerHover.lua)
------------------------------------------------------------------------------------------------------------------------
check("M22 hovering is as it was until the player chooses", Q.defaults.questHover == "words" and T.HoverStyle() == "words")
db.questHover = "sparkly"
check("M23 a style this version doesn't know is the default", T.HoverStyle() == "words")
db.questHover = "words"
local block = CreateFrame("Frame")
block.offsetX = 18
function block:GetFrameLevel() return 5 end
T.ShowHover(block)
T.HideHover(block)
T.DropHover(block)
check("M24 the default makes nothing", block.qcHover == nil)
db.questHover = "card"
T.ShowHover(block)
local art = block.qcHover
local lit = art and art:IsShown()
T.DropHover(block)
check("M25 the others light the quest, and nothing is left when it goes", lit and not art:IsShown())
db.questHover = Q.defaults.questHover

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

------------------------------------------------------------------------------------------------------------------------
-- Pictures: every Moon*, Sky* and Hover* picture the code names is there, and every one named after MEDIA
------------------------------------------------------------------------------------------------------------------------
local missing, named = {}, {}
for line in io.lines(ROOT .. "/CleanQuestTracker.toc") do
	local path = line:gsub("%s+$", ""):gsub("\\", "/")
	if path:match("%.lua$") then
		local file = assert(io.open(ROOT .. "/" .. path, "rb"))
		local code = file:read("*a")
		for _, kind in ipairs({ "Moon", "Sky", "Hover" }) do
			for name in code:gmatch('[\\"](' .. kind .. '%u%a+)"') do
				named[name] = true
			end
		end
		if code:find([[local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"]], 1, true) then
			for name in code:gmatch('MEDIA %.%. "(%a+)"') do
				named[name] = true
			end
		end
		file:close()
	end
end
local count = 0
for name in pairs(named) do
	count = count + 1
	local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
	if file then
		file:close()
	else
		missing[#missing + 1] = name
	end
end
check("M16 every picture the themes, backgrounds, hover and settings draw is in Media", count == 59 and #missing == 0,
	count .. " named, missing " .. table.concat(missing, ", "))

db.themes = savedThemes
for key, value in pairs(saved) do
	db[key] = value
end
Q.ReadLook()
