-- Clean Quest Tracker: the pictures the Background can show (the Look page), and which one is on. Plain dark is the panel
-- the add-on always had. Every other one is a few flat pictures over a dark panel that move slowly by themselves;
-- UI\FrameSky.lua draws them, the pictures are Media\Sky* (tools/backgrounds.py), with the star dust and stars from
-- tools/stars.py. What was picked and why: docs/decisions/themes.md.
--
-- These are the plain tracker's. A theme offers only its own ground and Plain dark, and remembers which (Themes.lua).

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- The list, in the order the settings show it. A background has:
--   key, name     as saved, and as shown under its picture
--   top, bottom   the panel's colour at its top and its bottom
--   shade         how much darker it gets where the words are (0 to 1)
--   stars         a few stars, some twinkling: { tint, light, fade = units from the top where they start to fade and are
--                 gone } (nil: none); falling: one falls now and then
--   view          how far down a 420 unit tall panel its picture in the settings looks, in units
--   layers, sprites   what it is made of, back to front; 6 layers at most (the drawing order in UI\FrameSky.lua)
--
-- A layer is one picture behind the whole list. Its size (w, h) and place are in units: `right` from the panel's right
-- edge, and `top`, `bottom` or `down` (a share of the panel's height) for the other way.
--   tile          "both" or "across": it repeats, both ways or only sideways
--   move          { left, up, seconds }: how many of its own widths and heights it moves in so many seconds, for ever.
--                 Whole numbers, so the end of one round is the start of the next. It has to repeat that way, and each
--                 direction needs its template in UI\FrameSky.xml.
--   breathe       { low, seconds }: fades between this share of its light and all of it, so many seconds each way
--   rise          it fades out towards the top of the panel
--   zoom          it grows with a panel larger than it was drawn for
--   hold          above its top, its first row carries on to the panel's own top
--   alpha, color  how strong it is (1 if left out), and its tint
-- With `glow` it is a round light instead: glow = { x, y } is its centre as shares of the panel, moved by dx, dy units;
-- ry is how far it reaches up and down, and rx (units) or across (a share of the width) sideways.
--
-- A sprite is one small thing, `size` units across, with `alpha` as above. `at` = { x, y } is its centre as shares of the
-- panel; `right` or `top`, units from that edge, takes the place of either. `cell`: which quarter of its picture it shows.
--   wander        { across, up, seconds }: goes round a loop this large
--   blink         seconds for one light and dark
--   fall          { sideways, seconds }: falls through a 520 unit tall panel in so many seconds, swinging
--   turn          seconds for a full turn of the sky
------------------------------------------------------------------------------------------------------------------------
local function RGB(r, g, b)
	return { r / 255, g / 255, b / 255 }
end

local NIGHT = { top = RGB(20, 28, 60), bottom = RGB(6, 8, 21) }
local WARM = { top = RGB(24, 18, 14), bottom = RGB(9, 7, 7) }
local STARS = { tint = RGB(255, 255, 255), light = 1 }

local function Dust(alpha)
	return { art = "MoonDust", w = 330, h = 660, right = 0, top = 0, zoom = true, alpha = alpha }
end

-- The light under a theme's title (tools/theme_art.py): from the picture's foot down, as wide as the panel.
local function Light(art)
	return { art = art, h = 480, top = 30.4, hold = true, alpha = 0.245 }
end

local function River(art, tint)
	return {
		{ art = art, w = 330, h = 660, right = 0, top = 0, tile = "both", move = { 1, -1, 170 } },
		{ art = "SkyStars", w = 330, h = 660, right = 0, top = 0, tile = "both", move = { 1, -1, 112 }, color = tint },
	}
end

-- Soft points that drift at a slant, the far ones smaller and slower. `up` is 1 for rising, -1 for falling; `seconds` is
-- how long they take to move one picture's height.
local function Motes(art, h, move, color, more)
	local layer = { art = art, w = 330, h = h, right = 0, top = 0, tile = "both", move = move, color = color }
	for key, value in pairs(more or {}) do
		layer[key] = value
	end
	return layer
end
local function Far(up, seconds, color, more)
	return Motes("SkyMotesFar", 300, { -1, 5 * up, 5 * seconds }, color, more)
end
local function Near(up, seconds, color, more)
	return Motes("SkyMotesNear", 330, { 1, 4 * up, 4 * seconds }, color, more)
end

local function Firefly(x, y, seconds, across, up)
	return { art = "SkyFirefly", size = 15, at = { x, y }, wander = { across, up, seconds }, blink = seconds / 4.6 }
end
local function Leaf(cell, size, x, y, seconds, sideways)
	return { art = "SkyLeaves", cell = cell, size = size, at = { x, y }, fall = { sideways, seconds }, alpha = 0.85 }
end

-- `theme`: a theme's own, made for it: a dark ground with a still light under the title. Only that theme has it.
Q.BACKGROUNDS = {
	{ key = "lamplight", name = "Adventurer", theme = "adventurer", top = RGB(26, 19, 12), bottom = RGB(11, 9, 7), layers = { Light("ThemeLightA") } },
	{ key = "plains", name = "Thunder Bluff", theme = "thunder", top = RGB(18, 18, 20), bottom = RGB(9, 9, 11), layers = { Light("ThemeLightT") } },
	{ key = "grove", name = "Darnassus", theme = "darnassus", top = RGB(18, 18, 20), bottom = RGB(9, 9, 11), layers = { Light("ThemeLightD") } },
	-- Warm
	{ key = "plain", name = "Plain dark" },
	{ key = "embers", name = "Embers", top = WARM.top, bottom = WARM.bottom, shade = 0.1, view = 240, layers = {
		{ glow = { 0.62, 1 }, across = 0.7, ry = 150, color = RGB(255, 112, 30), alpha = 0.42, breathe = { 0.62, 3.6 } },
		Far(1, 34, RGB(255, 146, 66), { rise = true }),
		{ art = "SkyEmbers", w = 330, h = 360, right = 0, top = 0, tile = "both", move = { 1, 4, 100 }, rise = true },
	} },
	{ key = "firelight", name = "Firelight", top = WARM.top, bottom = WARM.bottom, view = 240, layers = {
		{ art = "SkyHaze", w = 520, h = 300, right = 0, bottom = -70, tile = "across", move = { 1, 0, 95 }, alpha = 0.7 },
		{ glow = { 0.88, 1.04 }, across = 0.85, ry = 210, color = RGB(255, 132, 44), alpha = 0.44, breathe = { 0.55, 2.9 } },
		{ glow = { 0.12, 1.04 }, across = 0.7, ry = 170, color = RGB(255, 164, 70), alpha = 0.3, breathe = { 0.3, 4.7 } },
	} },
	{ key = "golden", name = "Golden light", top = WARM.top, bottom = WARM.bottom, shade = 0.15, view = 30, layers = {
		{ art = "SkyRaysA", w = 330, h = 520, right = 0, top = 0, breathe = { 0.35, 9 } },
		{ art = "SkyRaysB", w = 330, h = 520, right = 0, top = 0, breathe = { 0.2, 13 } },
		Far(-1, 88, RGB(246, 204, 128), { alpha = 0.9 }),
		Near(-1, 66, RGB(255, 226, 158), { alpha = 0.9 }),
	} },
	{ key = "golddust", name = "Gold dust", top = WARM.top, bottom = WARM.bottom, shade = 0.4, view = 0,
		layers = River("SkyGold", RGB(255, 228, 172)) },
	{ key = "fireflies", name = "Fireflies", top = RGB(12, 15, 17), bottom = RGB(15, 22, 13), view = 180, layers = {
		{ glow = { 0.7, 1 }, across = 0.9, ry = 200, color = RGB(120, 140, 50), alpha = 0.19 },
	}, sprites = {
		Firefly(0.80, 0.13, 26, -36, 16), Firefly(0.92, 0.31, 31, -30, -22), Firefly(0.68, 0.42, 28, 34, 14), Firefly(0.86, 0.57, 34, -40, 18),
		Firefly(0.06, 0.67, 30, 22, -18), Firefly(0.74, 0.75, 27, 36, 16), Firefly(0.94, 0.85, 33, -34, 14), Firefly(0.40, 0.91, 29, 30, 12),
	} },
	{ key = "sunset", name = "Sunset", top = RGB(24, 17, 34), bottom = RGB(78, 38, 31), shade = 0.34, view = 210,
		stars = { tint = RGB(255, 222, 180), light = 1.2, fade = { 130, 320 } }, layers = {
		{ glow = { 0.6, 1.04 }, across = 0.9, ry = 150, color = RGB(255, 160, 76), alpha = 0.38, breathe = { 0.55, 10 } },
		{ art = "SkyDuskB", w = 440, h = 130, right = 0, down = 0.26, tile = "across", move = { 1, 0, 170 }, alpha = 0.8 },
		{ art = "SkyDuskA", w = 520, h = 170, right = 0, bottom = 16, tile = "across", move = { 1, 0, 115 }, alpha = 0.85 },
	} },
	{ key = "leaves", name = "Autumn leaves", top = WARM.top, bottom = WARM.bottom, view = 60, layers = {
		{ glow = { 1, 0 }, rx = 280, ry = 240, color = RGB(236, 150, 60), alpha = 0.2 },
	}, sprites = {
		Leaf(1, 13, 0.82, 0.24, 21, -22), Leaf(2, 11, 0.93, 0.58, 26, -30), Leaf(3, 12, 0.67, 0.46, 24, 26), Leaf(2, 10, 0.05, 0.80, 29, 14),
		Leaf(4, 10, 0.78, 0.88, 31, 32),
	} },

	-- Night skies
	{ key = "stardust", name = "Star dust", top = NIGHT.top, bottom = NIGHT.bottom, stars = STARS, falling = true, view = 0,
		layers = { Dust(1) } },
	{ key = "milkyway", name = "Milky Way", top = NIGHT.top, bottom = NIGHT.bottom, shade = 0.34, stars = STARS, falling = true,
		view = 0, layers = River("SkyMilky", RGB(226, 235, 255)) },
	{ key = "elune", name = "Elune's moon", top = NIGHT.top, bottom = NIGHT.bottom, shade = 0.2, stars = STARS, falling = true,
		view = 20, layers = {
		{ glow = { 1, 0 }, dx = -34, dy = 100, rx = 270, ry = 240, color = RGB(120, 150, 235), alpha = 0.32 },
		{ glow = { 1, 0 }, dx = -34, dy = 100, rx = 150, ry = 150, color = RGB(186, 204, 255), alpha = 0.62, breathe = { 0.45, 8 } },
		{ art = "SkyElune", w = 126, h = 126, right = -29, top = 37, alpha = 0.44 },
		{ art = "SkyChild", w = 15, h = 15, right = 92, top = 148, alpha = 0.7 },
		{ art = "SkyVeil", w = 520, h = 150, right = 0, top = 44, tile = "across", move = { 1, 0, 105 }, alpha = 0.8 },
		{ art = "SkyVeil", w = 520, h = 150, right = 210, top = 200, tile = "across", move = { -1, 0, 170 }, alpha = 0.4 },
	} },
	{ key = "northern", name = "Northern lights", top = NIGHT.top, bottom = NIGHT.bottom, shade = 0.5, stars = STARS, falling = true,
		view = 100, layers = {
		{ art = "SkyAuroraB", w = 500, h = 330, right = 0, top = -6, tile = "across", move = { -1, 0, 150 }, alpha = 0.85, breathe = { 0.45, 11 } },
		{ art = "SkyAuroraA", w = 620, h = 330, right = 0, top = 8, tile = "across", move = { 1, 0, 210 }, alpha = 0.8, breathe = { 0.62, 8 } },
	} },
	{ key = "turning", name = "Turning sky", top = NIGHT.top, bottom = NIGHT.bottom, shade = 0.12, stars = STARS, falling = true,
		view = 0, layers = { Dust(0.7) }, sprites = { { art = "SkyTurn", size = 430, right = 58, top = 76, turn = 560 } } },
	{ key = "clouds", name = "Moonlit clouds", top = NIGHT.top, bottom = NIGHT.bottom, shade = 0.3, stars = STARS, falling = true,
		view = 90, layers = {
		{ glow = { 1, 0 }, rx = 300, ry = 220, color = RGB(150, 176, 250), alpha = 0.3 },
		{ art = "SkyCloudB", w = 440, h = 260, right = 0, top = -8, tile = "across", move = { 1, 0, 150 }, alpha = 0.95 },
		{ art = "SkyCloudA", w = 520, h = 330, right = 0, bottom = -46, tile = "across", move = { 1, 0, 100 }, alpha = 0.95 },
	} },
	{ key = "moonwell", name = "Moonwell", top = RGB(8, 12, 30), bottom = RGB(12, 38, 60), shade = 0.1, stars = STARS, falling = true,
		view = 240, layers = {
		{ glow = { 0.5, 1 }, across = 0.75, ry = 210, color = RGB(124, 218, 241), alpha = 0.42, breathe = { 0.55, 7 } },
		Far(1, 52, RGB(168, 212, 246), { rise = true }),
		Near(1, 38, RGB(196, 238, 250), { rise = true }),
	} },
	{ key = "wisps", name = "Wisps", top = NIGHT.top, bottom = NIGHT.bottom, stars = STARS, falling = true, view = 30,
		layers = { Dust(0.8) }, sprites = {
		{ art = "SkyWisp", size = 44, right = 66, at = { 1, 0.17 }, wander = { -34, -20, 34 } },
		{ art = "SkyWisp", size = 34, right = 31, at = { 1, 0.52 }, wander = { -28, 26, 46 } },
		{ art = "SkyWisp", size = 28, right = 110, at = { 1, 0.81 }, wander = { 36, -16, 52 } },
	} },
	{ key = "snow", name = "Soft snow", top = RGB(20, 28, 56), bottom = RGB(20, 29, 54), stars = STARS, falling = true, view = 0, layers = {
		{ glow = { 1, 0 }, rx = 300, ry = 260, color = RGB(170, 192, 250), alpha = 0.19 },
		Far(-1, 44, RGB(196, 210, 244)),
		Far(-1, 36, RGB(206, 218, 248), { w = 270, h = 240, right = 120, top = 90, move = { 1, -5, 180 }, alpha = 0.9 }),
		Near(-1, 30, RGB(228, 236, 255), { w = 300, h = 300 }),
	} },
}

-- The settings show them in sets: each has a name and, one after the other, its backgrounds from `first` to the next set's.
-- background.set is the number of the set it is in. Nine at most, since a set shows all at once with None. `theme`: only with
-- that theme on, and then alone: a theme's ground is part of it, so it offers that and Plain dark (`plain`).
Q.BACKGROUND_SETS = {
	{ name = "Adventurer", first = "lamplight", theme = "adventurer" },
	{ name = "Thunder Bluff", first = "plains", theme = "thunder" },
	{ name = "Darnassus", first = "grove", theme = "darnassus" },
	{ name = "Warm", first = "plain" },
	{ name = "Night sky", first = "stardust" },
}

local BY_KEY = {}
do
	local sets, index = Q.BACKGROUND_SETS, 0
	for _, background in ipairs(Q.BACKGROUNDS) do
		BY_KEY[background.key] = background
		if sets[index + 1] and sets[index + 1].first == background.key then
			index = index + 1
		end
		background.set = index
		table.insert(sets[index], background)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Which one is on, and its settings
------------------------------------------------------------------------------------------------------------------------
-- How fast the pictures move, as a share of the speeds above.
local SPEEDS = { still = 0, slow = 0.5, normal = 1, lively = 2 }

-- A background's entry in Q.BACKGROUNDS. One this version doesn't know shows as Plain dark.
function Q.FindBackground(key)
	return BY_KEY[key or ""] or BY_KEY.plain
end

-- The chosen one's. A theme's own shows in no other: there it is Plain dark.
function Q.Background()
	local background = Q.FindBackground(Q.Get("background"))
	if background.theme and background.theme ~= Q.ThemeKey() then
		return BY_KEY.plain
	end
	return background
end

-- The number of the set to choose from while a theme is on, or nil for all of them but the themes' own.
function Q.ThemeSet()
	for index, set in ipairs(Q.BACKGROUND_SETS) do
		if set.theme == Q.ThemeKey() then
			return index
		end
	end
end

-- How fast it moves now; 0 holds it still.
function Q.BackgroundSpeed()
	return Q.db.animSpeed ~= "off" and (SPEEDS[Q.Get("backgroundSpeed")] or SPEEDS[Q.defaults.backgroundSpeed]) or 0
end

-- The setting for how dark the Background is with `background`, or the one that is on: kept apart for Plain dark and for
-- the pictures, which need more of it.
function Q.OpacityKey(background)
	return (background or Q.Background()).layers and "pictureOpacity" or "opacity"
end
