-- Quest icon styles and untracked marker styles (TrackerIcons.lua, Tracker.lua): saved values are checked against the
-- lists, every icon style has its art in Media, Clean's focused icon has its own colours, and a fainter name is darker
-- than a normal one.
local T, Q, F, check = TEST.T, TEST.Q, TEST.Q.Frame, TEST.check
local db = Q.db
local ROOT = rawget(_G, "CQT_ROOT") or "."
local saved = { poiStyle = db.poiStyle, markerStyle = db.markerStyle, untrackedMarker = db.untrackedMarker,
	colorUntracked = db.colorUntracked }

check("S1 a new player's icons and markers", Q.defaults.poiStyle == "game" and Q.defaults.markerStyle == "outline"
	and Q.defaults.untrackedMarker == true and Q.defaults.colorUntracked == "74c4ff")

local function Exists(name)
	local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
	if file then
		file:close()
		return true
	end
	return false
end
local missing = {}
for _, name in ipairs({ "PoiIcons", "PoiMarks", "PoiDiscFill", "PoiDot", "PoiEye", "PoiPill", "PoiPillHole" }) do
	if not Exists(name) then
		missing[#missing + 1] = name
	end
end
check("S2 every texture the styles and markers draw is in Media", #missing == 0, table.concat(missing, ", "))

local keys = {}
local theme = Q.ThemeKey()
for _, on in ipairs({ theme, "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(on)
	local before = Q.Get("poiStyle")
	keys[#keys + 1] = on .. ":"
	for _, style in ipairs(T.POI_STYLES) do
		Q.Set("poiStyle", style.key)
		keys[#keys + 1] = T.PoiStyle() == style.key and style.key or ("!" .. style.key)
	end
	Q.Set("poiStyle", before)
end
check("S3 the three icon styles are there in every module", table.concat(keys, " ") == theme .. ": game button glyph adventurer: game button glyph"
	.. " thunder: game button glyph darnassus: game button glyph", table.concat(keys, " "))
local starts = {}
for _, on in ipairs({ "original", "framed", "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(on)
	starts[#starts + 1] = Q.Own("poiStyle")
end
check("S3b the three themes come with Clean, the others with Blizzard's", table.concat(starts, " ") == "game game button button button", table.concat(starts, " "))
-- Until schema 20 each theme had an icon of its own.
local older = { poiStyle = "glyph", themes = { framed = { changes = { poiStyle = "button" } }, adventurer = { changes = { poiStyle = "compass", poiSize = 30 } },
	thunder = { changes = { poiStyle = "game" } }, darnassus = "broken" } }
Q.DropThemeIcons(older)
check("S3c who had one has Clean there, and Original and Framed keep theirs", older.poiStyle == "glyph" and older.themes.framed.changes.poiStyle == "button"
	and older.themes.adventurer.changes.poiStyle == nil and older.themes.adventurer.changes.poiSize == 30 and older.themes.thunder.changes.poiStyle == nil)
Q.SetTheme(theme)
Q.Set("poiStyle", "sparkly")
check("S4 an unknown icon style falls back to Blizzard's", T.PoiStyle() == "game", T.PoiStyle())

-- Clean's focused icon: near-black dots on soft gold. The pool draws the same textures again for other quests and
-- styles, so each case is drawn right after Clean's and has to put the dots' colour back.
local snap = T.SnapToPixels
T.SnapToPixels = function(_, size) return size end -- there is no screen here
local art = T.NewPoiArt(CreateFrame("Frame"))
local ink, fill, glow, ring, disc
local grey = {} -- [texture] = whether its own colours are taken out, so that the blue shows
local function Hex(r, g, b)
	return ("%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
end
function art.glyph:SetVertexColor(r, g, b)
	ink = Hex(r, g, b)
end
function art.glow:SetVertexColor(r, g, b)
	glow = Hex(r, g, b)
end
function art.ring:SetVertexColor(r, g, b)
	ring = Hex(r, g, b)
end
function art.base:SetVertexColor(r, g, b)
	disc = Hex(r, g, b)
end
for _, texture in ipairs({ art.glyph, art.glow, art.ring, art.base }) do
	function texture:SetDesaturated(on)
		grey[self] = on
	end
end
function art.base:SetGradient(_, bottom, top)
	fill = Hex(top.r, top.g, top.b) .. " " .. Hex(bottom.r, bottom.g, bottom.b)
end
local WHITE, CLEAN, BROWN = "ffffff", "1a1005", "4a2a22"
local focused = { focused = true }
art:Draw("button", focused, 20)
check("S4b Clean's focused dots are near-black", ink == CLEAN, ink)
check("S4c on soft gold, in the game's glow", fill == "f2d67c d0a038" and glow == WHITE, fill .. " " .. glow)
local both, blue = { focused = true, untracked = true }, Q.defaults.colorUntracked
art:Draw("button", both, 20)
check("S4d a focused untracked quest's are dark blue, on blue, in a blue glow", ink == "101b42" and fill == "b1deff 5189b3" and glow == blue,
	ink .. " " .. fill .. " " .. glow)
check("S4d2 with a blue ring", ring == blue and grey[art.ring] and grey[art.glow], ring)
Q.Set("colorUntracked", "ff8000")
art:Draw("button", both, 20)
check("S4d4 all of it follows the Untracked quests colour", ink == "241200" and fill == "ffb870 b35a00" and glow == "ff8000" and ring == "ff8000",
	ink .. " " .. fill .. " " .. glow .. " " .. ring)
Q.Set("colorUntracked", saved.colorUntracked)
art:Draw("button", { focused = true, untracked = true, complete = true }, 20)
check("S4d3 and its ? is blue when finished", ink == blue, ink)
-- The game's own and Glyph only are all blue the same way: the game's own focused art greyed and tinted, and Glyph
-- only's dots the dark blue of Clean's.
for name, case in pairs({ ["Blizzard's"] = { "game", blue }, ["Glyph only"] = { "glyph", "101b42" } }) do
	for _, complete in ipairs({ false, true }) do
		art:Draw(case[1], focused, 20)
		art:Draw(case[1], { focused = true, untracked = true, complete = complete }, 20)
		local wanted = complete and blue or case[2]
		check(("S4i %s: a focused untracked quest is blue, glow too (finished: %s)"):format(name, tostring(complete)),
			ink == wanted and glow == blue and grey[art.glow] and grey[art.glyph], ink .. " " .. glow)
		check("S4i2 and so is Blizzard's disc: " .. name, case[1] ~= "game" or (disc == blue and grey[art.base]), disc)
		check("S4j and both are there: " .. name, art.glow:IsShown() and art.glyph:IsShown())
	end
end
for name, case in pairs({
	["Blizzard's"] = { "game", focused, WHITE },
	["Glyph only"] = { "glyph", focused, BROWN },
	["Clean, in progress"] = { "button", {}, WHITE },
	["Clean, finished and focused"] = { "button", { focused = true, complete = true }, WHITE },
	["Clean, untracked"] = { "button", { untracked = true }, blue },
}) do
	for _, before in ipairs({ focused, both }) do
		art:Draw("button", before, 20)
		art:Draw(case[1], case[2], 20)
		check("S4e Clean's colours stay in Clean: " .. name, ink == case[3], ink)
		check("S4g and their glow isn't blue: " .. name, not case[2].focused or glow == WHITE, glow)
		check("S4h nor left without its colours: " .. name, not case[2].focused or not (grey[art.glow] or grey[art.glyph]))
	end
end

-- What each drawing shows, in the order of the layers.
do
	local seen, wide = {}, {}
	for _, name in ipairs({ "glow", "base", "ring", "glyph", "hover" }) do
		local texture = art[name]
		function texture:SetTexture(file)
			seen[name] = file:match("(%a+)$")
		end
		function texture:SetAtlas()
			seen[name] = "game"
		end
		function texture:SetTexCoord(left)
			seen[name .. "Cell"] = left * 4
		end
		function texture:SetSize(width)
			wide[name] = width
		end
	end
	local function Seen(style, state)
		ink, fill, glow, ring, disc = nil, nil, nil, nil, nil
		art:Draw(style, state, 20)
		local parts = {}
		for _, name in ipairs({ "glow", "base", "ring", "glyph" }) do
			parts[#parts + 1] = art[name]:IsShown() and seen[name] .. (seen[name] ~= "game" and seen[name .. "Cell"] or "") or "-"
		end
		return table.concat(parts, " ")
	end
	-- Clean's are wider than its ring by as many pixels on one side as on the other, so they are on its middle at every size and scale.
	local unsnapped, uneven = T.SnapToPixels, {}
	for _, perUnit in ipairs({ 0.71, 1, 1.42, 1.8, 2.3 }) do
		T.SnapToPixels = function(_, size)
			return math.floor(size * perUnit + 0.5) / perUnit
		end
		for size = 10, 25 do
			art:Draw("button", {}, size)
			local more = (wide.glyph - wide.ring) * perUnit
			if more < 0 or math.abs(more / 2 - math.floor(more / 2 + 0.5)) > 0.001 then
				uneven[#uneven + 1] = size .. " at " .. perUnit
			end
		end
	end
	T.SnapToPixels = unsnapped
	check("S13f Clean's marks are on the middle of its ring", #uneven == 0, table.concat(uneven, ", "))
	Seen("button", {})
	local hidden = art.hover:IsShown()
	art:SetHover(true)
	check("S13c which is there only under the mouse", not hidden and art.hover:IsShown())
	art:SetHover(false)

	local SAGE, TEAL = "bccb9c 86a67e", "0a3a3c"
	Q.SetTheme("thunder")
	check("S12g Clean is sage in Thunder Bluff, with the game's own light", Seen("button", focused) == "game PoiDiscFill0 PoiIcons0 PoiMarks2" and fill == SAGE
		and ink == TEAL and glow == WHITE, fill)
	check("S12h and Glyph only as everywhere", Seen("glyph", focused) == "game - - PoiIcons2" and ink == BROWN and glow == WHITE)
	check("S12i Blizzard's too", Seen("game", focused) == "game game - game" and ink == WHITE and not grey[art.base])
	for _, on in ipairs({ "adventurer", "darnassus" }) do
		Q.SetTheme(on)
		check("S12j Clean is the soft gold in " .. on, Seen("button", focused) == "game PoiDiscFill0 PoiIcons0 PoiMarks2" and fill == "f2d67c d0a038" and ink == CLEAN)
	end
	Q.SetTheme(theme)
end

-- The list has the same room whatever the icons are, in every module with headings that are bands; and what lights up under the mouse goes as far.
do
	local usual = { hover = Q.Get("questHover") }
	local KEYS = { "fontSize", "zoneSize", "questGap", "zoneGap", "poiSize" }
	for _, key in ipairs(KEYS) do
		usual[key] = db[key]
	end
	local moved = {}
	local function Room(theme, style) -- all of it, in one line
		Q.SetTheme(theme)
		Q.Set("poiStyle", style)
		local gap = F.ThemeSpacing()
		return ("%g %g %g %g, rows %g, light %g"):format(gap.band, gap.zone, gap.after, gap.quest, T.PoiMinRow(), T.HoverReach())
	end
	local before = {}
	for _, look in ipairs({ "framed", "adventurer", "thunder", "darnassus" }) do
		Q.SetTheme(look)
		before[look] = { Q.Get("poiStyle"), Q.Get("poiSize"), Q.Get("zoneStyle") }
	end
	for name, preset in pairs(Q.PRESETS) do
		for _, size in ipairs({ 16, 24, 40 }) do
			for look in pairs(before) do
				Q.SetTheme(look)
				for _, key in ipairs(KEYS) do
					Q.Set(key, preset[key])
				end
				Q.Set("poiSize", size)
			end
			Q.SetTheme("framed")
			Q.Set("zoneStyle", "sunken") -- as the themes start
			local framed = Room("framed", "game")
			for look in pairs(before) do
				for _, style in ipairs(T.POI_STYLES) do
					if Room(look, style.key) ~= framed then
						moved[#moved + 1] = name .. " " .. look .. " " .. style.key .. " " .. size
					end
				end
			end
		end
	end
	check("S14c a theme's room is Framed's, whatever the icons are, at any size and either preset", #moved == 0, table.concat(moved, ", "))
	for look, was in pairs(before) do
		Q.SetTheme(look)
		Q.Set("poiStyle", was[1])
		Q.Set("poiSize", was[2])
		Q.Set("zoneStyle", was[3])
	end

	-- Where the outline ends, over and under the quest.
	local quest, outline = CreateFrame("Frame"), {}
	quest.HeaderText = CreateFrame("FontString")
	quest.offsetX = 0
	function quest:GetFrameLevel() return 5 end
	Q.SetTheme("thunder")
	Q.Set("questHover", "card")
	T.ShowHover(quest)
	function quest.qcHover:SetPoint(point, _, _, x, y)
		outline[point] = { x, y }
	end
	local ends = {}
	for index, focused in ipairs({ false, true }) do
		quest.poiIsSuperTracked = focused
		quest.offsetX = 4 * index
		T.FitHover(quest)
		ends[#ends + 1] = outline.TOPLEFT[1] == 1 - quest.offsetX and outline.TOPLEFT[2] == T.HoverReach() and outline.BOTTOMRIGHT[2] == -T.HoverReach()
	end
	check("S14h the outline goes as far as there is room, focused or not", ends[1] and ends[2], outline.TOPLEFT[2])
	local calls = 0
	local function Count() calls = calls + 1 end
	quest.qcHover.SetPoint, quest.qcHover.ClearAllPoints, quest.qcHover.card.Paint = Count, Count, Count
	T.ShowHover(quest)
	T.FitHover(quest)
	check("S14j the mouse on the same quest again, or from its name to its goals, draws nothing anew", calls == 0, calls)
	Q.Set("questHover", "band")
	T.ShowHover(quest)
	Q.Set("questHover", "card")
	T.ShowHover(quest)
	check("S14k another look does, and back", calls > 0)
	function quest.qcHover:SetPoint(point, _, _, x, y)
		outline[point] = { x, y }
	end
	T.DropHover(quest)
	outline.TOPLEFT, quest.offsetX = nil, 12
	T.FitHover(quest)
	check("S14i nothing is laid out for a quest the mouse isn't on", outline.TOPLEFT == nil)
	Q.SetTheme(theme)
	Q.Set("questHover", usual.hover)
	for _, key in ipairs(KEYS) do
		db[key] = usual[key]
	end
end

-- Blizzard's own icon is never touched on a tracked quest, and it comes back as it was once a quest is tracked again.
local function Part(alpha)
	return { alpha = alpha, GetAlpha = function(self) return self.alpha end, SetAlpha = function(self, to) self.alpha = to end }
end
local button, ringPart, dotsPart = CreateFrame("Button"), Part(1), Part(0.8)
button.UpdateButtonStyle, button.AddAnim = function() end, false
function button:GetRegions() return ringPart end
function button:GetChildren() return dotsPart end
function button:IsMouseOver() return false end
function button:GetFrameLevel() return 1 end
function button:GetWidth() return 20 end
local block = { poiIsSuperTracked = true }
db.poiStyle = "game"
T.DressPoi(block, button)
check("S4k a focused tracked quest keeps Blizzard's own icon", button.qcArt == nil and ringPart.alpha == 1 and dotsPart.alpha == 0.8)
local plainHook = hooksecurefunc
hooksecurefunc = function(on, name, after) -- the stub's does nothing; the restyle below needs the real thing
	local original = on[name]
	on[name] = function(...)
		original(...)
		after(...)
	end
end
block.qcUntracked = true
T.DressPoi(block, button)
hooksecurefunc = plainHook
check("S4l a focused untracked one has the blue in its place", button.qcArt and button.qcArt:IsShown() and ringPart.alpha == 0 and dotsPart.alpha == 0)
ringPart.alpha = 1 -- the game restyles the button and shows its art again
button:UpdateButtonStyle()
check("S4l2 and still has after the game restyles the button", ringPart.alpha == 0, ringPart.alpha)
block.qcUntracked = nil
T.DressPoi(block, button)
check("S4m and Blizzard's own is back once it is tracked", not button.qcArt:IsShown() and ringPart.alpha == 1 and dotsPart.alpha == 0.8)
T.SnapToPixels = snap

Q.Set("untrackedMarker", true)
keys = {}
for _, style in ipairs(T.MARKER_STYLES) do
	Q.Set("markerStyle", style.key)
	keys[#keys + 1] = T.MarkerStyle() == style.key and style.key or ("!" .. style.key)
end
check("S5 every listed marker style is accepted", table.concat(keys, " ") == "outline dot eye dim", table.concat(keys, " "))
Q.Set("markerStyle", "edgebar")
check("S6 an unknown marker style falls back to the word", T.MarkerStyle() == "outline", T.MarkerStyle())
Q.Set("untrackedMarker", false)
check("S7 no marker while the marker is off", T.MarkerStyle() == nil, T.MarkerStyle())
check("S7b the style still reads back while it is off", T.MarkerStyle(true) == "outline", T.MarkerStyle(true))

local dim = T.DimTitle({ r = 1, g = 0.5, b = 0 })
check("S8 a fainter name is darker in every channel", dim.r < 1 and dim.g < 0.5 and dim.b == 0)

-- A player can hide objectives on the world map and still click the tracker's icons, or do the reverse.
local getCVarBool, showFocusIcons = GetCVarBool, Q.Get("showFocusIcons")
check("S9 tracker icons default to on even with map objectives hidden", showFocusIcons == true)
for _, mapOn in ipairs({ false, true }) do
	GetCVarBool = function(key)
		if key == "questPOI" then
			return mapOn
		end
		return getCVarBool(key)
	end
	Q.Set("showFocusIcons", true)
	check("S10 tracker reserves room for icons", T.PoiShown() and T.QuestOffset(true) == T.PoiRoom() + Q.Get("poiIndent"), mapOn)
	Q.Set("showFocusIcons", false)
	check("S11 tracker uses the plain indent", not T.PoiShown() and T.QuestOffset(true) == T.ZONE_OFFSET_X + Q.Get("indent"), mapOn)
end
GetCVarBool = getCVarBool
Q.Set("showFocusIcons", showFocusIcons)

for key, value in pairs(saved) do
	Q.Set(key, value)
end

------------------------------------------------------------------------------------------------------------------------
-- The party badge: every style with the little person, and with the word Party in its place
------------------------------------------------------------------------------------------------------------------------
do
	local Window = dofile((rawget(_G, "CQT_ROOT") or ".") .. "/tests/window.lua")
	local W = Window({ schema = TEST.Q.SCHEMA, partyStyle = "icon" })
	local P, db = W.client.Party, W.client.db
	local badge, wrong, widths = P.CreatePreview(W.env.UIParent), {}, {}
	for _, kind in ipairs({ "icon", "text" }) do
		W.client.Set("partyStyle", kind)
		for _, style in ipairs(P.STYLES) do
			badge:ShowStyle(style.key)
			local lead, other = kind == "text" and badge.word or badge.icon, kind == "text" and badge.icon or badge.word
			local dark = style.key == "solid"
			widths[kind .. badge:GetWidth()] = true
			widths[kind] = badge:GetWidth()
			if not lead:IsShown() or other:IsShown() or badge.label.text ~= "1" or badge.block:IsShown() ~= (style.key == "split")
				or badge.label.shadow[4] ~= (dark and 0 or 1)
				or kind == "text" and (lead.text ~= "Party" or lead.shadow[4] ~= ((dark or style.key == "split") and 0 or 1)) then
				wrong[#wrong + 1] = kind .. " " .. style.key
			end
		end
	end
	local kinds = 0
	for _ in pairs(widths) do
		kinds = kinds + 1
	end
	check("P1 each style has the person or the word, the number, and no shadow under dark letters", #wrong == 0, table.concat(wrong, ", "))
	check("P2 going from one style to another never moves a quest's name", kinds == 4 and widths.text > widths.icon, kinds)

	-- Its size is a share of the quest's name.
	local text, off, last = db.fontSize, {}, 0
	for _, kind in ipairs({ "icon", "text" }) do
		W.client.Set("partyStyle", kind)
		last = 0
		for size = 10, 20 do
			W.client.Set("fontSize", size)
			badge:ShowStyle("pill")
			local tall = P.BadgeHeight()
			if tall <= last or tall < badge.label.font[2] + (kind == "text" and 2.5 or 1) or tall > 1.3 * size or badge.label.font[2] < 9
				or math.abs(badge:GetHeight() - tall) * W.client.Tracker.PixelsPerUnit(badge) > 1.31 or badge:GetWidth() < tall then
				off[#off + 1] = kind .. size
			end
			last = tall
		end
	end
	check("P3 the badge grows with the quest's name, holds its number and stays about as tall as the name", #off == 0, table.concat(off, ", "))
	W.client.Set("fontSize", 13)
	W.client.Set("questGap", 6)
	check("P4 and makes no row of one line much taller", P.MinRow() < 13 and P.MinRow() + 6 >= P.BadgeHeight() + 3, P.MinRow())

	-- On the middle of the name, on whole pixels, also after its quest has moved.
	local top, places = 500.3, 0
	local block = W.env.CreateFrame("Frame", nil, W.env.UIParent)
	block.id, block.HeaderText = 7, { GetStringHeight = function() return 26 end, GetNumLines = function() return 2 end }
	function block:GetRight() return 300.2 end
	function block:GetTop() return top end
	P.Attach(block, { {} }, 2, -4)
	local x, y
	function block.qcBadge:SetPoint(_, _, _, across, up)
		x, y, places = across, up, places + 1
	end
	P.Place(block)
	local still = places
	top = 480.8
	P.Place(block)
	local pixel = W.client.Tracker.PixelsPerUnit(block.qcBadge)
	local function Whole(value)
		return math.abs(value * pixel - math.floor(value * pixel + 0.5)) < 0.001
	end
	local middle = block.qcBadge:GetHeight() / 2 - y -- under the top of the quest
	check("P5 a badge is level with the first line of the name, on whole pixels, and placed again only once its quest has moved",
		still == 0 and places == 1 and Whole(300.2 + x) and Whole(top + y) and math.abs(middle - P.Middle(block.HeaderText)) <= 0.51 / pixel and middle < 6.5,
		still .. " " .. places .. " " .. middle)
	-- Another scale moves no quest and draws none again.
	local scale = 0.7
	block.qcBadge.GetEffectiveScale = function() return scale end
	P.Place(block)
	pixel = W.client.Tracker.PixelsPerUnit(block.qcBadge)
	check("P6 and after another scale its size is whole pixels again too", places == 2 and Whole(block.qcBadge:GetHeight()) and Whole(block.qcBadge:GetWidth())
		and Whole(top + y), places .. " " .. block.qcBadge:GetHeight() * pixel)
	P.Detach(block)

	-- The number stands close to the word or the person, a "1" as close as any other, with as much clear space at both ends.
	local loose = {}
	for _, kind in ipairs({ "text", "icon" }) do
		W.client.Set("partyStyle", kind)
		for size = 10, 20 do
			W.client.Set("fontSize", size)
			local lead, number, wide = {}, {}, {}
			for count = 1, 2 do
				P.Attach(block, count == 1 and { {} } or { {}, {} }, 2, -4)
				local tag = block.qcBadge
				local first = kind == "text" and tag.word or tag.icon
				function first:SetPoint(_, across) lead[count] = across end
				function tag.label:SetPoint(_, _, _, across) number[count] = across end
				P.Attach(block, count == 1 and { {} } or { {}, {} }, 2, -4)
				wide[count] = tag:GetWidth()
				first.SetPoint, tag.label.SetPoint = nil, nil
			end
			local letters = block.qcBadge.label.font[2]
			local moved, nearer = lead[2] and lead[1] - lead[2], (number[2] - lead[2]) - (number[1] - lead[1])
			if wide[1] ~= wide[2] or math.abs(moved - 0.13 * letters) > 0.01 or math.abs(nearer - 0.11 * letters) > 0.01 then
				loose[#loose + 1] = kind .. size
			end
		end
	end
	check("P6b a \"1\" stands as close to the word as the other numbers, and what it leaves over goes to both ends", #loose == 0, table.concat(loose, ", "))
	W.client.Set("fontSize", 13)
	W.client.Set("partyStyle", "text")
	P.Detach(block)

	-- The finish: a nearly black centre and an outline darker at its foot; Teal rim's turns from gold to teal.
	local plainest = {}
	for _, style in ipairs(P.STYLES) do
		badge:ShowStyle(style.key)
		local pill, line, low = badge.pill, nil, nil
		pill.TOP.SetColorTexture = function(_, r, g, b) line = { r, g, b } end
		pill.BOTTOM.SetColorTexture = function(_, r, g, b) low = { r, g, b } end
		badge:ShowStyle(style.key)
		local shape = style.key ~= "plain"
		if pill.TOP:IsShown() ~= shape or pill.fill:IsShown() ~= shape or (line ~= nil) ~= shape
			or shape and (style.key == "rim" and not (line[1] > line[3] and low[3] > low[1]) or style.key ~= "rim" and low[1] >= line[1]) then
			plainest[#plainest + 1] = style.key
		end
	end
	local tip = W.client.Tracker.Shade({ r = 1, g = 0.5, b = 0 }, 1.2)
	check("P8b a lighter shade of a bright colour stays a colour", tip.r == 1 and math.abs(tip.g - 0.6) < 1e-6 and tip.b == 0)
	check("P8 every badge style but Plain has the icons' finish, and Teal rim's outline goes from gold to teal", #plainest == 0, table.concat(plainest, ", "))

	-- The tags beside a name: the badge and the untracked marker (Spoken's button, the gaps and moved rows: test_rows.lua, K15).
	local T, uneven, sizes = W.client.Tracker, {}, {}
	for size = 10, 20 do
		W.client.Set("fontSize", size)
		for _, style in ipairs({ "badge", "outline", "eye", "dot" }) do
			local quest = W.env.CreateFrame("Frame", nil, W.env.UIParent)
			quest.id, quest.HeaderText = 8, block.HeaderText
			quest.GetRight, quest.GetTop = block.GetRight, block.GetTop
			if style == "badge" then
				P.Attach(quest, { {} }, 2, 0)
			else
				T.PlaceMarker(quest, 0, style)
			end
			local tag = quest.qcBadge or quest.qcMarker
			local right, up
			function tag:SetPoint(_, _, _, across, above)
				right, up = across, above
			end
			tag.qcRight = nil
			T.PlaceTag(tag, quest, 0)
			local per = T.PixelsPerUnit(tag)
			local tall, down = tag:GetHeight() * per, (tag:GetHeight() / 2 - up - P.Middle(quest.HeaderText)) * per
			sizes[size .. " " .. math.floor(tall + 0.5)] = true
			if math.abs(tall / 2 - math.floor(tall / 2 + 0.5)) > 0.001 or math.abs(down) > 0.51 or math.abs(right * per) > 0.51 then
				uneven[#uneven + 1] = style .. size
			end
		end
	end
	local tallest = 0
	for _ in pairs(sizes) do
		tallest = tallest + 1
	end
	check("P7 the party badge and every untracked marker are as tall as each other, on the middle of the name and flush with the right edge, at every text size",
		#uneven == 0 and tallest == 11, tallest .. " " .. table.concat(uneven, ", "))
	W.client.Set("fontSize", text)
end

------------------------------------------------------------------------------------------------------------------------
-- How far the light under the mouse goes past a quest
------------------------------------------------------------------------------------------------------------------------
do
	local on, usual, wrong = Q.ThemeKey(), {}, {}
	local KEYS = { "questGap", "zoneGap", "fontSize", "poiSize", "poiStyle", "zonePad" }
	local function Reach(look, quests, zones, size)
		Q.SetTheme(look)
		usual[look or "none"] = usual[look or "none"] or { Q.Get(KEYS[1]), Q.Get(KEYS[2]), Q.Get(KEYS[3]), Q.Get(KEYS[4]), Q.Get(KEYS[5]), Q.Get(KEYS[6]) }
		Q.Set("questGap", quests)
		Q.Set("zoneGap", zones)
		Q.Set("fontSize", 13)
		Q.Set("poiSize", size or 24)
		return T.HoverReach()
	end
	local function Expect(name, reach, wanted)
		if math.abs(reach - wanted) > 0.01 then
			wrong[#wrong + 1] = name .. " " .. reach
		end
	end
	for _, case in ipairs({ { 0, 10, 2 }, { 2, 6, 2 }, { 4, 10, 2 }, { 6, 10, 3 }, { 20, 10, 6 }, { 20, 4, 2 }, { 20, 0, 2 } }) do
		Expect("Original " .. case[1] .. "/" .. case[2], Reach("original", case[1], case[2]), case[3])
	end
	local grouping = Q.db.grouping
	Q.db.grouping = false
	Expect("Original, not by zone", Reach("original", 20, 4), 6)
	Q.db.grouping = grouping
	for _, case in ipairs({ { 0, 10, 2 }, { 2, 6, 2 }, { 4, 10, 2 }, { 6, 10, 3 }, { 20, 10, 6 }, { 20, 0, 6 } }) do
		Expect("Framed " .. case[1] .. "/" .. case[2], Reach("framed", case[1], case[2]), case[3])
	end
	check("H1 the light goes halfway to the next quest, 2 to 6 units, and stays off the zones' names", #wrong == 0, table.concat(wrong, ", "))
	-- The mouse is on a quest wherever that would light up (T.FitMouse), on a list of quests and headings.
	local function Mouse(look, quests, list) -- `list`: how far each row is below the last, "z" before a heading's
		Reach(look, quests, 10)
		Q.Set("zonePad", quests + 3)
		local first, before
		local rows = {}
		for gap in list:gmatch("%S+") do
			local row = { qcWatched = not gap:find("z"), qcAnchorY = -tonumber((gap:gsub("z", ""))), offsetX = 28 }
			row.HeaderText = { GetStringHeight = function() return 13 end, GetNumLines = function() return 1 end }
			function row:GetHeight() return 13 end
			function row:SetHitRectInsets(left, right, above, below) self.at = ("%g %g %g %g"):format(-left, -right, -above, -below) end
			if before then
				before.nextBlock = row
			end
			first, before = first or row, row
			rows[#rows + 1] = row
		end
		T.FitMouse(first)
		local out = {}
		for index, row in ipairs(rows) do
			out[index] = row.at or "-"
		end
		return table.concat(out, " | ")
	end
	Q.Set("questHover", "card")
	local far, near, bare = Mouse("original", 12, "6 12 z10 4 12"), Mouse("original", 2, "6 2 2"), Mouse("original", 12, "z0 1")
	check("H7 the mouse is on a quest wherever it would light up", far == "27 3 6 6 | 27 3 6 6 | - | 27 3 4 6 | 27 3 6 6", far)
	check("H7b two that are too close for that meet halfway", near == "27 3 2 1 | 27 3 1 1 | 27 3 1 2", near)
	check("H7c and none has any of a heading's place", bare == "- | 27 3 1 6", bare)
	-- Going from one module to another moves the list as little as can be: the same settings give the same room.
	local rooms, snug = {}, nil
	for _, look in ipairs({ "framed", "adventurer", "thunder", "darnassus" }) do
		Q.SetTheme(look)
		local style, map, out = Q.Get("zoneStyle"), Q.Get("showHeadMap"), {}
		for _, kind in ipairs({ "flat", "sunken" }) do
			Q.Set("zoneStyle", kind)
			Q.Set("showHeadMap", true)
			for _, zones in ipairs({ 4, 10, 20 }) do
				Reach(look, 8, zones)
				local own = Q.Frame.ThemeSpacing()
				out[#out + 1] = ("%g %g %g %g"):format(own.band - math.max(Q.Get("zoneSize"), 14), own.zone, own.after, own.quest)
			end
		end
		rooms[#rooms + 1] = table.concat(out, ", ")
		if look == "framed" then
			Q.Set("zoneStyle", "flat")
			Q.Set("showHeadMap", false)
			Reach(look, 0, 10)
			local own = Q.Frame.ThemeSpacing()
			snug = own.zone .. " " .. own.after .. " " .. own.quest
		end
		Q.Set("zoneStyle", style)
		Q.Set("showHeadMap", map)
	end
	check("H3 every module has the same room round its headings and quests", rooms[1] == "7 8 8 8, 13 8 8 8, 16 11 15 8, 7 11 11 8, 13 11 11 8, 16 14 18 8"
		and rooms[2] == rooms[1] and rooms[3] == rooms[1] and rooms[4] == rooms[1], table.concat(rooms, "; "))
	check("H4 Framed's list is as close as the plain tracker's while nothing shows where a heading starts", snug == "8 4 0", snug)
	-- Quest area padding: as much over a zone's first quest as under its last, and at the foot of the list.
	local pads, look = {}, { shown = true, border = true, inside = 1, pad = 6, radius = 10 }
	for _, theme in ipairs({ "framed", "darnassus" }) do
		Q.SetTheme(theme)
		local style = Q.Get("zoneStyle")
		Q.Set("zoneStyle", "sunken")
		for _, pad in ipairs({ 0, 7, 20 }) do
			Reach(theme, 4, 10)
			Q.Set("poiStyle", Q.Own("poiStyle"))
			local before = Q.Frame.ThemeSpacing()
			Q.Set("zonePad", pad)
			local own = Q.Frame.ThemeSpacing()
			local fine = own.zone == pad + 3 and own.after == pad + 3 and own.band == before.band and own.quest == before.quest -- 3 for the shadow
				and math.abs(Q.Frame.ListFoot(look, false) - 4 - pad) < 0.001 and Q.Frame.ListFoot(look, true) < 0
			Q.db.grouping = false
			fine = fine and Q.Frame.ThemeSpacing().zone == 7 and Q.Frame.ListFoot(look, false) == 8
			Q.db.grouping = grouping
			pads[#pads + 1] = not fine and theme .. " " .. pad .. ": " .. own.zone .. " " .. own.after or nil
			Q.Set("zonePad", Q.Own("zonePad"))
		end
		Q.Set("zoneStyle", style)
	end
	check("H5 Quest area padding is the room above and below a zone's quests, and nothing else", #pads == 0, table.concat(pads, ", "))
	-- A layout preset sets the same numbers in every module, whatever its zones look like.
	local with, same = {}, {}
	for _, theme in ipairs(Q.THEMES) do
		Q.SetTheme(theme.key)
		local style, says = Q.Get("zoneStyle"), {}
		for _, kind in ipairs({ "flat", "sunken" }) do
			for _, preset in ipairs({ "compact", "comfortable" }) do
				Q.Set("zoneStyle", kind)
				Q.Set("zonePad", 12)
				says[#says + 1] = Q.PresetName()
				Q.ApplyPreset(preset)
				says[#says + 1] = Q.PresetName() .. " " .. Q.Get("zonePad")
				for _, key in ipairs(Q.PRESET_KEYS) do
					same[#same + 1] = Q.Get(key) ~= Q.PRESETS[preset][key] and theme.key .. " " .. key or nil
				end
			end
		end
		with[#with + 1] = table.concat(says, ", ")
		Q.Set("zoneStyle", style)
	end
	local all = "custom, compact 5, custom, comfortable 8, custom, compact 5, custom, comfortable 8"
	check("H9 a preset has the same sizes in every module, Quest area padding with them, and says Custom once that is moved", #same == 0
		and table.concat(with, "; ") == table.concat({ all, all, all, all, all }, "; "), table.concat(same, ", ") .. table.concat(with, "; "))
	Q.SetTheme("original")
	-- In Original it is counted from the heading's line, 3 over the row's end; under the last quest it adds to Zone spacing.
	local plain, none = {}, { shown = false, border = false, inside = 0, pad = 0, radius = 0 }
	for _, case in ipairs({ { 7, 4 }, { 5, 2 }, { 0, 4 }, { 14, 4 }, { 14, 0 }, { 13, 10 }, { 20, 10 } }) do
		Q.SetAll({ zonePad = case[1], questGap = case[2], zoneGap = 10 })
		local own = Q.Frame.Spacing()
		plain[#plain + 1] = ("%g %g %g %g"):format(own.zone, own.after, own.folded, Q.Frame.ListFoot(none, false) - 8)
	end
	Q.db.grouping = false
	plain[#plain + 1] = Q.Frame.ListFoot(none, false)
	Q.db.grouping = grouping
	for _, key in ipairs({ "zonePad", "questGap", "zoneGap" }) do
		Q.Set(key, Q.Own(key))
	end
	check("H6 Original has it too: as today at the usual, and more goes over the first quest and under the last alike", table.concat(plain, ", ")
		== "4 10 10 0, 2 10 10 0, 0 10 10 0, 11 17 10 7, 11 17 10 7, 10 10 10 0, 17 17 10 7, 8", table.concat(plain, ", "))
	-- With the headings' maps on it is seen where a heading starts, over its row: the padding ends there.
	local clear = {}
	for _, case in ipairs({ { 8, 10 }, { 0, 10 }, { 20, 10 }, { 5, 6 }, { 8, 0 }, { 8, 20 } }) do
		Q.SetAll({ zonePad = case[1], zoneGap = case[2], questGap = 4, showHeadMap = false })
		local off = Q.Frame.Spacing()
		Q.Set("showHeadMap", true)
		local on = Q.Frame.Spacing()
		clear[#clear + 1] = ("%g %g%s"):format(on.after - Q.Frame.PlainRise(), on.after - off.after, (on.zone ~= off.zone or on.folded ~= off.folded) and " moved" or "")
	end
	for _, key in ipairs({ "zonePad", "questGap", "zoneGap", "showHeadMap" }) do
		Q.Set(key, Q.Own(key))
	end
	check("H6b and it ends where the next heading's map starts, with nothing else moved for it", table.concat(clear, ", ") == "8 7, 0 0, 20 7, 5 7, 8 9, 11 0",
		table.concat(clear, ", "))
	-- With the mouse on it, the room over a zone's first quest is shaded, and that under its last one, also at the end of the list.
	local module, container, shaded, wrong = T.module, T.container, {}, {}
	local function Row(id, zone, anchor, gap)
		return setmetatable({ id = id, qcZone = zone, qcAnchor = anchor, qcAnchorY = -gap }, { __index = function(_, key)
			return key == "IsVisible" and function()
				return true
			end or nil
		end })
	end
	T.container = CreateFrame("Frame")
	T.container.GetFrameLevel = function()
		return 1
	end
	local textures = {}
	local Create = CreateFrame
	CreateFrame = function(...)
		local frame = Create(...)
		frame.CreateTexture = function()
			local texture = { points = {} }
			texture.SetPoint = function(self, _, region, point, _, y)
				self.points[#self.points + 1] = { region, point, y or 0 }
			end
			texture.ClearAllPoints = function(self)
				self.points = {}
			end
			for _, name in ipairs({ "Show", "Hide", "SetColorTexture" }) do
				texture[name] = function(self)
					self.shown = name == "Show" or name ~= "Hide" and self.shown
				end
			end
			textures[#textures + 1] = texture
			return texture
		end
		return frame
	end
	for _, look in ipairs({ "original", "framed", "adventurer" }) do
		Q.SetTheme(look)
		for _, pad in ipairs({ 7, 15 }) do
			Q.SetAll({ zonePad = pad, questGap = 4, zoneGap = 10 })
			local own = Q.Frame.Spacing()
			local zone = Row("a", "zone:28", nil, 0)
			local first = Row(1, nil, zone, own.zone)
			local second = Row(2, nil, first, own.quest)
			local other = Row("b", "zone:139", second, own.after)
			local last = Row(3, nil, other, own.zone)
			T.module = { EnumerateActiveBlocks = function(_, each)
				for _, block in ipairs({ zone, first, second, other, last }) do
					each(block)
				end
			end }
			T.SetHighlight("zp")
			shaded = {}
			for _, texture in ipairs(textures) do
				if texture.shown then
					local from, to = unpack(texture.points)
					shaded[#shaded + 1] = tostring(from[1].id) .. (from[2] == "BOTTOMLEFT" and " under" or " over") .. (from[3] - to[3] >= pad and "" or " only " .. from[3] - to[3])
				end
			end
			table.sort(shaded)
			local says = table.concat(shaded, ", ")
			wrong[#wrong + 1] = says ~= "1 over, 2 under, 3 over, 3 under" and look .. " " .. pad .. ": " .. says or nil
		end
	end
	T.SetHighlight(nil)
	CreateFrame, T.module, T.container = Create, module, container
	check("H10 with the mouse on Quest area padding its room is shaded over the first quest and under the last, in every module", #textures == 4 and #wrong == 0,
		#textures .. " " .. table.concat(wrong, "; "))
	Q.SetTheme("original")
	for _, key in ipairs({ "zonePad", "questGap", "zoneGap" }) do
		Q.Set(key, Q.Own(key))
	end
	for look, values in pairs(usual) do
		Q.SetTheme(look ~= "none" and look or nil)
		for index, key in ipairs(KEYS) do
			Q.Set(key, values[index])
		end
	end
	Q.SetTheme(on)
end
