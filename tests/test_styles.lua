-- Quest icon styles and untracked marker styles (TrackerIcons.lua, Tracker.lua): saved values are checked against the
-- lists, every icon style has its art in Media, Clean's focused icon has its own colours, and a dimmed title is darker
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
for _, name in ipairs({ "PoiIcons", "PoiDiscFill", "PoiSun", "PoiDot", "PoiEye", "PoiPill", "PoiPillHole" }) do
	if not Exists(name) then
		missing[#missing + 1] = name
	end
end
check("S2 every texture the styles and markers draw is in Media", #missing == 0, table.concat(missing, ", "))

-- The dots stay as big as they were when the quest is focused: how much of a cell's middle line is bright.
local function DotsWide(name, cell)
	local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
	local bytes = file:read("*a")
	file:close()
	local width, first, last = bytes:byte(13) + bytes:byte(14) * 256, nil, nil
	for x = 0, 63 do
		local _, green, _, alpha = bytes:byte(18 + (32 * width + cell * 64 + x) * 4 + 1, 18 + (32 * width + cell * 64 + x) * 4 + 4)
		if green > 140 and alpha > 128 then
			first, last = first or x, x
		end
	end
	return last - first + 1
end
local dots = { DotsWide("PoiSun", 0), DotsWide("PoiSun", 3), DotsWide("PoiSun", 4), DotsWide("PoiIcons", 2), DotsWide("PoiIcons", 1) }
check("S2b Thunder Bluff's dots keep their size on focus, and its Clean's are Clean's", math.abs(dots[1] - dots[2]) <= 1
	and math.abs(dots[3] - dots[4]) <= 1 and math.abs(dots[3] - dots[5]) <= 2 and dots[1] >= 32, table.concat(dots, " "))

local keys = {}
local theme = Q.ThemeKey()
for _, on in ipairs({ theme, "adventurer", "thunder" }) do
	Q.SetTheme(on)
	local before = Q.Get("poiStyle")
	keys[#keys + 1] = on .. ":"
	for _, style in ipairs(T.POI_STYLES) do
		Q.Set("poiStyle", style.key)
		keys[#keys + 1] = T.PoiStyle() == style.key and style.key or ("!" .. style.key)
	end
	Q.Set("poiStyle", before)
end
check("S3 every listed icon style is accepted, the suns in Thunder Bluff only", table.concat(keys, " ") == theme
	.. ": game button glyph !sunclean !sun adventurer: game button glyph !sunclean !sun thunder: game button glyph sunclean sun", table.concat(keys, " "))
check("S3b which starts with the dots alone", T.PoiStyle() == "sun" and Q.Own("poiStyle") == "sun")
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
-- Blizzard's and Glyph only are all blue the same way: the game's own focused art greyed and tinted, and Glyph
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

-- Thunder Bluff: its two suns, and a sage Clean. What each drawing shows, in the order of the layers.
do
	local seen, light, layer, wide = {}, nil, nil, nil
	function art.hover:SetVertexColor(r, g, b, a)
		light = Hex(r, g, b) .. " " .. a
	end
	function art.hover:SetDrawLayer(name)
		layer = name
	end
	function art.glyph:SetSize(width)
		wide = width
	end
	for _, name in ipairs({ "glow", "base", "ring", "glyph", "hover" }) do
		local texture = art[name]
		function texture:SetTexture(file)
			seen[name] = file:match("(%a+)$")
		end
		function texture:SetAtlas()
			seen[name] = "game"
		end
		function texture:SetTexCoord(left)
			seen[name .. "Cell"] = left * (seen[name] == "PoiSun" and 8 or 4)
		end
	end
	local function Seen(style, state)
		ink, fill, glow, ring = nil, nil, nil, nil
		art:Draw(style, state, 20)
		local parts = {}
		for _, name in ipairs({ "glow", "base", "ring", "glyph" }) do
			parts[#parts + 1] = art[name]:IsShown() and seen[name] .. (seen[name] ~= "game" and seen[name .. "Cell"] or "") or "-"
		end
		return table.concat(parts, " ")
	end
	local SAGE, TEAL, GREEN = "bccb9c 86a67e", "0a3a3c", "bfe88a"
	Q.SetTheme("thunder")
	local done, doneFocused = { complete = true }, { focused = true, complete = true }
	check("S12 Sun glyph only in progress is its dots alone, in their own colours", Seen("sun", {}) == "- - - PoiSun0" and ink == WHITE and not grey[art.glyph])
	check("S12b finished, the gold ?", Seen("sun", done) == "- - - PoiIcons3" and ink == WHITE)
	local size = wide
	check("S12c focused, a sage sun with dark dots in a soft green light", Seen("sun", focused) == "BackdropGlow0 PoiSun2 PoiSun1 PoiSun3"
		and fill == SAGE and ink == TEAL and glow == GREEN and ring == WHITE and not grey[art.ring], fill)
	check("S12d focused and finished, the gold ? on it, as big as before", Seen("sun", doneFocused) == "BackdropGlow0 PoiSun2 PoiSun1 PoiIcons3"
		and fill == SAGE and ink == WHITE and wide == size, wide)
	check("S12e untracked, all blue", Seen("sun", { untracked = true }) == "- - - PoiSun0" and ink == blue and grey[art.glyph])
	check("S12f and focused too, its light as well", Seen("sun", both) == "BackdropGlow0 PoiSun2 PoiSun1 PoiSun3" and fill == "9ed6ff 487a9e"
		and ink == "101b42" and glow == blue and ring == blue and grey[art.ring], tostring(fill) .. " " .. tostring(ink))
	check("S12k Sun clean is its dots in a ring, on a dark centre", Seen("sunclean", {}) == "- PoiSun7 PoiSun5 PoiSun4" and fill == "12262a 050c0e"
		and ink == WHITE and ring == WHITE and not grey[art.ring], fill)
	check("S12l finished, the gold ? in it", Seen("sunclean", done) == "- PoiSun7 PoiSun5 PoiIcons3" and ink == WHITE)
	size = wide
	check("S12m focused, the points come out round it", Seen("sunclean", focused) == "BackdropGlow0 PoiSun7 PoiSun6 PoiIcons2" and fill == SAGE
		and ink == TEAL and glow == GREEN and ring == WHITE)
	check("S12n and with the ? as big as before", Seen("sunclean", doneFocused) == "BackdropGlow0 PoiSun7 PoiSun6 PoiIcons3" and ink == WHITE and wide == size)
	check("S12o untracked, a blue ring on the dark centre", Seen("sunclean", { untracked = true }) == "- PoiSun7 PoiSun5 PoiSun4" and fill == "12262a 050c0e"
		and ink == blue and ring == blue and grey[art.ring])
	check("S12p and focused too, a blue sun", Seen("sunclean", both) == "BackdropGlow0 PoiSun7 PoiSun6 PoiIcons2" and fill == "9ed6ff 487a9e"
		and ink == "101b42" and glow == blue and ring == blue)
	-- Under the mouse: a soft light behind the suns, and the game's own highlight over every other icon, whatever was drawn before it.
	for _, style in ipairs({ "sun", "sunclean" }) do
		Seen(style, focused)
		local plain = light .. " " .. layer .. " " .. seen.hover
		Seen(style, { untracked = true })
		check("S13 a soft light behind the icon under the mouse: " .. style, plain == "cdeedd 0.5 BACKGROUND BackdropGlow"
			and light .. " " .. layer == blue .. " 0.5 BACKGROUND", plain)
		for _, other in ipairs({ "game", "button", "glyph" }) do
			Seen(style, both)
			Seen(other, both)
			check("S13b and the game's highlight as it was on " .. other .. " after " .. style, light .. " " .. layer .. " " .. seen.hover == "ffffff 1 OVERLAY game"
				and not grey[art.hover], light .. " " .. layer)
		end
	end
	Seen("sun", {})
	local hidden = art.hover:IsShown()
	art:SetHover(true)
	check("S13c which is there only under the mouse", not hidden and art.hover:IsShown())
	art:SetHover(false)
	check("S12g Clean is sage there, with the game's own light", Seen("button", focused) == "game PoiDiscFill0 PoiIcons0 PoiIcons2" and fill == SAGE
		and ink == TEAL and glow == WHITE, fill)
	check("S12h and Glyph only as everywhere", Seen("glyph", focused) == "game - - PoiIcons2" and ink == BROWN and glow == WHITE)
	check("S12i Blizzard's too", Seen("game", focused) == "game game - game" and ink == WHITE and not grey[art.base])
	Q.SetTheme("adventurer")
	check("S12j Adventurer's Clean is the soft gold", Seen("button", focused) == "game PoiDiscFill0 PoiIcons0 PoiIcons2" and fill == "f2d67c d0a038" and ink == CLEAN)
	Q.SetTheme(theme)
end

-- An icon that goes further than the game's own, as the suns' points do: the light on the quest you focus, the outline under the mouse and
-- the gaps between quests make room for it, and no row moves for it at either preset's size.
do
	local usual = { hover = db.questHover }
	local KEYS = { "fontSize", "zoneSize", "questGap", "zoneGap", "poiSize" }
	for _, key in ipairs(KEYS) do
		usual[key] = db[key]
	end
	Q.SetTheme("thunder")
	local before = Q.Get("poiStyle")

	-- How far a cell's picture goes from its centre, up, down and to the sides.
	local function Reach(cell)
		local file = io.open(ROOT .. "/Media/PoiSun.tga", "rb")
		local bytes = file:read("*a")
		file:close()
		local most = 0
		for y = 0, 63 do
			for x = 0, 63 do
				if bytes:byte(18 + ((63 - y) * 512 + cell * 64 + x) * 4 + 4) > 60 then
					most = math.max(most, math.abs(x + 0.5 - 32), math.abs(y + 0.5 - 32))
				end
			end
		end
		return most + 0.5
	end
	for style, cell in pairs({ sun = 1, sunclean = 6 }) do
		Q.Set("poiStyle", style)
		local art, says = Reach(cell), T.PoiReach(64)
		check("S14 a sun goes as far as it says, but for its soft edge: " .. style, art <= says + 1 and art > says - 1, art .. " of " .. says)
	end
	for _, style in ipairs({ "game", "button", "glyph" }) do
		Q.Set("poiStyle", style)
		local above, below = T.PoiPast(7, 14)
		check("S14b the others need no room: " .. style, T.PoiReach() == nil and above == 0 and below == 0)
	end

	local moved, touching, tight = {}, {}, {}
	for name, preset in pairs(Q.PRESETS) do
		for _, key in ipairs(KEYS) do
			db[key] = preset[key]
		end
		Q.Set("poiStyle", "button")
		local plain = F.ThemeSpacing()
		for _, style in ipairs({ "sun", "sunclean" }) do
			Q.Set("poiStyle", style)
			local spaced = F.ThemeSpacing()
			if spaced.quest ~= plain.quest or spaced.zone ~= plain.zone or spaced.band ~= plain.band then
				moved[#moved + 1] = name .. " " .. style
			end
			for size = 16, 40 do
				db.poiSize = size
				local line = db.fontSize + 1
				local gap, above, below = F.ThemeSpacing(), T.PoiPast(line / 2, line)
				if above > gap.quest or above > gap.zone or below > gap.quest then
					touching[#touching + 1] = name .. " " .. style .. " " .. size
				end
				if math.max(3, above) + line / 2 < T.PoiReach() + 2 or math.max(3, below) + line / 2 < T.PoiReach() + 2 then
					tight[#tight + 1] = name .. " " .. style .. " " .. size
				end
			end
			db.poiSize = preset.poiSize
		end
	end
	check("S14c no quest moves for a sun at either preset", #moved == 0, table.concat(moved, ", "))
	check("S14d at any size the light stays off the quests beside it", #touching == 0, table.concat(touching, ", "))
	check("S14e and has the whole sun in it, with some to spare", #tight == 0, table.concat(tight, ", "))
	local tall, below = T.PoiPast(7, 60)
	check("S14f a quest with goals needs more only over its title", tall > 0 and below == 0, tall .. " " .. below)

	-- Where the light and the outline end, over and under the quest.
	local function Ends(frame)
		local ends = {}
		function frame:SetPoint(point, _, _, x, y)
			ends[point] = { x, y }
		end
		return ends
	end
	local quest = CreateFrame("Frame")
	quest.HeaderText = CreateFrame("FontString")
	quest.offsetX = 0
	function quest:GetFrameLevel() return 5 end
	function quest:GetHeight() return 14 end
	function quest.HeaderText:GetStringHeight() return 14 end
	function quest.HeaderText:GetNumLines() return 1 end
	db.questHover, db.poiSize = "card", 24
	Q.Set("poiStyle", "sun")
	T.ShowHover(quest)
	local outline = Ends(quest.qcHover)
	T.FitHover(quest)
	local usually = outline.TOPLEFT[2]
	quest.poiIsSuperTracked = true
	T.FitHover(quest) -- focused with the mouse on it
	local above = T.PoiPastBlock(quest)
	check("S14g the outline under the mouse has the sun in it, just inside the light", usually == 2 and outline.TOPLEFT[2] < above
		and outline.TOPLEFT[2] + 7 > T.PoiReach() and outline.BOTTOMRIGHT[2] == -outline.TOPLEFT[2], usually .. " " .. outline.TOPLEFT[2])
	Q.Set("poiStyle", "button")
	T.FitHover(quest)
	check("S14h and is as it was round the others", outline.TOPLEFT[1] == 1 and outline.TOPLEFT[2] == 2, outline.TOPLEFT[2])
	T.DropHover(quest)
	outline.TOPLEFT = nil
	T.FitHover(quest)
	check("S14i nothing is laid out for a quest the mouse isn't on", outline.TOPLEFT == nil)

	Q.Set("poiStyle", before)
	Q.SetTheme(theme)
	db.questHover = usual.hover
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

db.untrackedMarker = true
keys = {}
for _, style in ipairs(T.MARKER_STYLES) do
	db.markerStyle = style.key
	keys[#keys + 1] = T.MarkerStyle() == style.key and style.key or ("!" .. style.key)
end
check("S5 every listed marker style is accepted", table.concat(keys, " ") == "outline dot eye dim", table.concat(keys, " "))
db.markerStyle = "edgebar"
check("S6 an unknown marker style falls back to Chip", T.MarkerStyle() == "outline", T.MarkerStyle())
db.untrackedMarker = false
check("S7 no marker while the marker is off", T.MarkerStyle() == nil, T.MarkerStyle())
check("S7b the style still reads back while it is off", T.MarkerStyle(true) == "outline", T.MarkerStyle(true))

local dim = T.DimTitle({ r = 1, g = 0.5, b = 0 })
check("S8 a dimmed title is darker in every channel", dim.r < 1 and dim.g < 0.5 and dim.b == 0)

-- A player can hide objectives on the world map and still click the tracker's icons, or do the reverse.
local getCVarBool, showFocusIcons = GetCVarBool, db.showFocusIcons
check("S9 tracker icons default to on even with map objectives hidden", showFocusIcons == true)
for _, mapOn in ipairs({ false, true }) do
	GetCVarBool = function(key)
		if key == "questPOI" then
			return mapOn
		end
		return getCVarBool(key)
	end
	db.showFocusIcons = true
	check("S10 tracker reserves room for icons", T.PoiShown() and T.QuestOffset(true) == T.PoiRoom() + db.poiIndent, mapOn)
	db.showFocusIcons = false
	check("S11 tracker uses the plain indent", not T.PoiShown() and T.QuestOffset(true) == T.ZONE_OFFSET_X + db.indent, mapOn)
end
GetCVarBool, db.showFocusIcons = getCVarBool, showFocusIcons

for key, value in pairs(saved) do
	Q.Set(key, value)
end
