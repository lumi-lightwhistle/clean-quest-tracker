-- Quest icon styles and untracked marker styles (TrackerIcons.lua, Tracker.lua): saved values are checked against the
-- lists, every icon style has its art in Media, and a dimmed title is darker than a normal one.
local T, Q, check = TEST.T, TEST.Q, TEST.check
local db = Q.db
local ROOT = rawget(_G, "CQT_ROOT") or "."
local saved = { poiStyle = db.poiStyle, markerStyle = db.markerStyle, untrackedMarker = db.untrackedMarker }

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
