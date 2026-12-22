-- Themes (Core/Themes.lua): Original changes nothing, a theme lays its own colours over the saved ones without touching
-- them, the old experimental background moves over. Backgrounds, the light behind a hovered quest, and that every picture
-- they draw is in Media.
local Q, T, F, check = TEST.Q, TEST.T, TEST.Q.Frame, TEST.check
local db = Q.db
local ROOT = rawget(_G, "CQT_ROOT") or "."
local saved = { theme = db.theme, border = db.border, colorZone = db.colorZone, colorDone = db.colorDone, difficulty = db.difficulty,
	textEdge = db.textEdge, themeTextEdge = db.themeTextEdge, boldZones = db.boldZones,
	background = db.background, themeBackground = db.themeBackground, backgroundSpeed = db.backgroundSpeed, questHover = db.questHover }

local function Same(color, hex)
	return ("%02x%02x%02x"):format(color.r * 255 + 0.5, color.g * 255 + 0.5, color.b * 255 + 0.5) == hex
end

------------------------------------------------------------------------------------------------------------------------
-- Original
------------------------------------------------------------------------------------------------------------------------
check("M1 a new player starts on Original", Q.defaults.theme == "original" and Q.THEMES[1].key == "original")
db.theme = "original"
db.colorZone = "abcdef"
check("M2 Original draws the player's own settings", Q.Look() == nil and Same(Q.Color("colorZone"), "abcdef")
	and Q.TextEdge() == nil and Q.OpacityKey() == "opacity" and not Q.HasThemeColor("colorZone"))
check("M3 Original leaves every setting to the player", not Q.ThemeSets("colorZone") and not Q.ThemeSets("rounded"))
check("M4 Original leaves a goal's words alone", T.MarkGoal("7/10 Crystals") == "7/10 Crystals")

------------------------------------------------------------------------------------------------------------------------
-- Moonglow
------------------------------------------------------------------------------------------------------------------------
db.theme = "moonglow"
check("M5 Moonglow's colours come before the player's, which stay saved", Same(Q.Color("colorZone"), "f1f5ff")
	and db.colorZone == "abcdef")
check("M6 finished, untracked and search colours stay the player's", not Q.HasThemeColor("colorDone")
	and not Q.HasThemeColor("colorUntracked") and not Q.HasThemeColor("colorSearch"))
check("M7 its background uses the darkness of the pictures", Q.OpacityKey() == "pictureOpacity" and Q.defaults.pictureOpacity == 0.84)
db.border = true
local both = Q.ThemeSets("rounded") and Q.ThemeSets("cornerSize")
db.border = false
check("M8 corners are the theme's only while its border shows", both and not Q.ThemeSets("rounded")
	and Q.ThemeSets("colorZone") and not Q.ThemeSets("colorDone") and not Q.ThemeSets("backdrop"))
local taken = {}
for key in pairs(Q.defaults) do
	if Q.ThemeCanSet(key) then
		taken[#taken + 1] = key
	end
end
table.sort(taken)
taken = table.concat(taken, " ")
check("M9 a theme takes over these settings and no others", taken == "boldZones borderCrest borderFinish borderFlourish borderWeight "
	.. "colorBadge colorBar colorCount colorObjective colorTitle colorZone cornerSize flourishSize poiStyle rounded", taken)

-- Q.Color falls back to the default for a colour it can't read, and stops for one that has none.
local colours, wrong = 0, {}
for name, hex in pairs(Q.Look().colors) do
	colours = colours + 1
	if not Same(Q.Color(name), hex) then
		wrong[#wrong + 1] = name
	end
end
for _, name in ipairs({ "zoneShade", "goalCount", "goalDone", "badgeNumber", "title", "icon", "iconLit", "rule", "barStart", "barTip",
	"barTrack", "strip", "hoverLight", "hoverBright", "difficulty0", "difficulty1", "difficulty2", "difficulty3", "difficulty4" }) do
	if not Q.HasThemeColor(name) then
		wrong[#wrong + 1] = name
	end
end
check("M9b every colour a theme draws with is there and can be read", colours == 25 and #wrong == 0,
	colours .. " colours, wrong: " .. table.concat(wrong, ", "))
local lit = Q.Color("colorObjective")
check("M9c a hovered goal can go back to its own colour", lit.reverse.reverse == lit)

-- The Colours page's reset leaves the colours a theme stands in for: the player can't see them, and keeps them for Original.
local function ResetColours()
	db.colorZone, db.colorDone, db.difficulty = "abcdef", "abcdef", false
	for _, page in ipairs(Q.Options.PAGES) do
		for _, group in ipairs(page.groups) do
			if group.button and group.button.label == "Reset colours" then
				group.button.run()
			end
		end
	end
	return db.colorZone, db.colorDone, db.difficulty
end
local zone, done, byDifficulty = ResetColours()
check("M9d Reset colours keeps the hidden ones in a theme", zone == "abcdef" and done == Q.defaults.colorDone and byDifficulty == false)
db.theme = "original"
zone, done, byDifficulty = ResetColours()
check("M9e and resets them all on Original", zone == Q.defaults.colorZone and done == Q.defaults.colorDone
	and byDifficulty == Q.defaults.difficulty)
db.theme, db.colorZone = "moonglow", "abcdef"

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
db.theme = "original"
Q.PaintEdge(text, "CQT_TEST_FONT")
check("M10c a theme's text edge follows its font and comes off after", first == "14OUTLINE" and second == "18OUTLINE"
	and made == "CQT_TEST_FONT", ("%s %s %s"):format(tostring(first), tostring(second), tostring(made)))
db.theme = "moonglow"
Q.PaintEdge(text, "CQT_TEST_FONT")
check("M10e and goes back on at the same size", made == "18OUTLINE", tostring(made))
db.theme = "original"
made = nil
Q.PaintEdge(CreateFrame("Frame"), "CQT_TEST_NO_FONT")
check("M10d text that never had one is not touched", made == nil)

-- The Text edge setting: one for each look, and what each choice does to a line of text.
local function Edges()
	local out = {}
	for _, theme in ipairs({ "original", "moonglow" }) do
		db.theme = theme
		out[#out + 1] = Q.ChosenEdge().key .. "=" .. tostring(Q.TextEdge())
	end
	return table.concat(out, " ")
end
db.textEdge, db.themeTextEdge = Q.defaults.textEdge, Q.defaults.themeTextEdge
check("M10f each look starts with the edge it always had", Edges() == "game=nil outline=OUTLINE", Edges())
db.textEdge, db.themeTextEdge = "outline", "shadow"
check("M10g and keeps its own", Edges() == "outline=OUTLINE shadow=SHADOW", Edges())
db.textEdge, db.themeTextEdge = "sparkly", "sparkly"
check("M10h one this version doesn't know is the look's usual", Edges() == "game=nil outline=OUTLINE", Edges())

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
db.theme, db.boldZones = "original", true
for index, edge in ipairs({ "game", "shadow", "outline", "game" }) do
	db.textEdge = edge
	Q.Font(line, 15, Q.TextEdge())
	T.PaintZone(zone, gold)
	bold[index] = Drawn()
end
check("M10m bold headings with each edge", table.concat(bold, "; ")
	== "plain 1,0 0.5; plain 1,0 0.5; OUTLINE 1,-1 0; plain 1,0 0.5", table.concat(bold, "; "))
db.boldZones, db.textEdge = false, "shadow"
Q.Font(line, 15, Q.TextEdge())
T.PaintZone(zone, gold)
check("M10n without bold they have the edge of the rest", Drawn() == "plain 1.5,-1.5 0", Drawn())
db.textEdge, db.themeTextEdge = Q.defaults.textEdge, Q.defaults.themeTextEdge

db.theme = "sparkly"
check("M11 a theme this version doesn't know draws as Original", Q.Look() == nil and Q.ThemeKey() == "original"
	and Same(Q.Color("colorZone"), "abcdef"))

-- A settings card is drawn in its own theme, and the theme in use comes back even if the drawing fails.
db.theme = "original"
local inside
Q.WithTheme("moonglow", function()
	inside = Q.Look() ~= nil
end)
local key
Q.WithTheme("moonglow", function()
	key = Q.ThemeKey()
end)
local failed = pcall(Q.WithTheme, "moonglow", function()
	error("stop")
end)
check("M12 a card's theme ends with the card", inside and key == "moonglow" and not failed and Q.Look() == nil)
db.theme = "moonglow"
local outer, inner, after
Q.WithTheme("original", function()
	outer = Q.ThemeKey()
	Q.WithTheme("moonglow", function()
		inner = Q.ThemeKey()
	end)
	after = Q.ThemeKey()
end)
check("M12b Original's card stays Original in a theme, and one card can hold another", outer == "original" and inner == "moonglow"
	and after == "original" and Q.ThemeKey() == "moonglow")

------------------------------------------------------------------------------------------------------------------------
-- Settings from before themes
------------------------------------------------------------------------------------------------------------------------
local function Loaded(settings, schema)
	settings.schema = schema or 7
	return TEST.Client(settings, function(env)
		env.GetLocale = function()
			return "enUS"
		end
	end).db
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

------------------------------------------------------------------------------------------------------------------------
-- Backgrounds (Core/Backgrounds.lua)
------------------------------------------------------------------------------------------------------------------------
check("M17 a new player has today's plain panel, and star dust in a theme", Q.defaults.background == "plain" and Q.defaults.themeBackground == "stardust"
	and Q.defaults.backgroundSpeed == "normal" and not Q.FindBackground("plain").layers)
db.theme, db.background, db.themeBackground = "original", "embers", "wisps"
local own = Q.Background().key .. " " .. Q.OpacityKey()
db.theme = "moonglow"
own = own .. " " .. Q.Background().key .. " " .. Q.OpacityKey()
check("M18 Original and a theme remember their own", own == "embers pictureOpacity wisps pictureOpacity", own)
db.themeBackground = "plain"
own = Q.Background().key .. " " .. Q.OpacityKey()
db.themeBackground = "sparkly"
check("M19 one this version doesn't know shows as Plain dark, with its darkness", own == "plain opacity"
	and Q.Background().key == "plain" and Q.OpacityKey() == "opacity", own)
db.themeBackground, db.background = Q.defaults.themeBackground, Q.defaults.background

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
	local fine = not seen[background.key] and background.name and (background.set == "warm" or background.set == "night")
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
	db.backgroundSpeed = speed
	speeds[#speeds + 1] = Q.BackgroundSpeed()
end
db.backgroundSpeed = "lively"
local animSpeed = db.animSpeed
db.animSpeed = "off"
speeds[#speeds + 1] = Q.BackgroundSpeed()
db.animSpeed, db.backgroundSpeed = animSpeed, Q.defaults.backgroundSpeed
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
-- Pictures: every Moon*, Sky* and Hover* picture the code names is there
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
check("M16 every picture the themes, backgrounds and hover draw is in Media", count == 41 and #missing == 0,
	count .. " named, missing " .. table.concat(missing, ", "))

for key, value in pairs(saved) do
	db[key] = value
end
