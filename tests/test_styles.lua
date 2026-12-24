-- Quest icon styles and untracked marker styles (TrackerIcons.lua, Tracker.lua): saved values are checked against the
-- lists, every icon style has its art in Media, Clean's focused icon has its own colours, and a dimmed title is darker
-- than a normal one.
local T, Q, check = TEST.T, TEST.Q, TEST.check
local db = Q.db
local ROOT = rawget(_G, "CQT_ROOT") or "."
local saved = { poiStyle = db.poiStyle, markerStyle = db.markerStyle, untrackedMarker = db.untrackedMarker,
	colorUntrackedIcon = db.colorUntrackedIcon }

check("S1 new settings have defaults", Q.defaults.poiStyle == "game" and Q.defaults.markerStyle == "outline"
	and Q.defaults.untrackedMarker == true and Q.defaults.colorUntracked == "74c4ff"
	and Q.defaults.colorUntrackedIcon == "74c4ff")

local function Exists(name)
	local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
	if file then
		file:close()
		return true
	end
	return false
end
local missing = {}
for _, name in ipairs({ "PoiIcons", "PoiDiscFill", "PoiDot", "PoiEye", "PoiPill", "PoiPillHole" }) do
	if not Exists(name) then
		missing[#missing + 1] = name
	end
end
check("S2 every texture the styles and markers draw is in Media", #missing == 0, table.concat(missing, ", "))

local keys = {}
for _, style in ipairs(T.POI_STYLES) do
	db.poiStyle = style.key
	keys[#keys + 1] = T.PoiStyle() == style.key and style.key or ("!" .. style.key)
end
check("S3 every listed icon style is accepted", table.concat(keys, " ") == "game button glyph", table.concat(keys, " "))
db.poiStyle = "sparkly"
check("S4 an unknown icon style falls back to Game", T.PoiStyle() == "game", T.PoiStyle())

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
local both, blue = { focused = true, untracked = true }, Q.defaults.colorUntrackedIcon
art:Draw("button", both, 20)
check("S4d a focused untracked quest's are dark blue, on blue, in a blue glow", ink == "101b42" and fill == "b1deff 5189b3" and glow == blue,
	ink .. " " .. fill .. " " .. glow)
check("S4d2 with a blue ring and no dot in the corner", ring == blue and grey[art.ring] and grey[art.glow] and not art.corner:IsShown(), ring)
db.colorUntrackedIcon = "ff8000"
art:Draw("button", both, 20)
check("S4d4 all of it follows the Untracked icon colour", ink == "241200" and fill == "ffb870 b35a00" and glow == "ff8000" and ring == "ff8000",
	ink .. " " .. fill .. " " .. glow .. " " .. ring)
db.colorUntrackedIcon = saved.colorUntrackedIcon
art:Draw("button", { focused = true, untracked = true, complete = true }, 20)
check("S4d3 and its ? is blue when finished", ink == blue and not art.corner:IsShown(), ink)
-- Blizzard's original and Glyph only are all blue the same way: the game's own focused art greyed and tinted, and Glyph
-- only's dots the dark blue of Clean's.
for name, case in pairs({ ["Blizzard's original"] = { "game", blue }, ["Glyph only"] = { "glyph", "101b42" } }) do
	for _, complete in ipairs({ false, true }) do
		art:Draw(case[1], focused, 20)
		art:Draw(case[1], { focused = true, untracked = true, complete = complete }, 20)
		local wanted = complete and blue or case[2]
		check(("S4i %s: a focused untracked quest is blue, glow too (finished: %s)"):format(name, tostring(complete)),
			ink == wanted and glow == blue and grey[art.glow] and grey[art.glyph], ink .. " " .. glow)
		check("S4i2 and so is Blizzard's disc: " .. name, case[1] ~= "game" or (disc == blue and grey[art.base]), disc)
		check("S4j with no dot in the corner: " .. name, art.glow:IsShown() and art.glyph:IsShown() and not art.corner:IsShown())
	end
end
for name, case in pairs({
	["Blizzard's original"] = { "game", focused, WHITE },
	["Glyph only"] = { "glyph", focused, BROWN },
	["Moonglow"] = { "moon", focused, WHITE },
	["Clean, in progress"] = { "button", {}, WHITE },
	["Clean, finished and focused"] = { "button", { focused = true, complete = true }, WHITE },
	["Clean, untracked"] = { "button", { untracked = true }, blue },
	["Moonglow, untracked and focused"] = { "moon", both, WHITE, true },
}) do
	for _, before in ipairs({ focused, both }) do
		art:Draw("button", before, 20)
		Q.WithTheme(case[1] == "moon" and "moonglow" or "original", art.Draw, art, case[1], case[2], 20)
		check("S4e Clean's colours stay in Clean: " .. name, ink == case[3], ink)
		check("S4f only Moonglow's focused untracked icon has the dot: " .. name, art.corner:IsShown() == (case[4] or false))
		check("S4g and their glow isn't blue: " .. name, case[1] == "moon" or not case[2].focused or glow == WHITE, glow)
		check("S4h nor left without its colours: " .. name, not case[2].focused or not (grey[art.glow] or grey[art.glyph]))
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

db.poiStyle, db.markerStyle, db.untrackedMarker = saved.poiStyle, saved.markerStyle, saved.untrackedMarker
