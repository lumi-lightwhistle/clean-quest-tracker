-- Clean Quest Tracker: what happens on a quest as you focus it (Core/Effects.lua lists the effects). Each is over in a few seconds and
-- leaves nothing behind.
--
-- Like the ones behind the list they are functions of time, drawn on canvases (FrameEffects.lua): under the words and over them,
-- and one that ends where the quest's row does. Where the quest is gets read afresh every frame, so they go along as the list scrolls and
-- glides. One moves the quest's own icon: a copy of it moves, and the real one is hidden until that is done. One writes the words again,
-- and they are put back however it ends. None of them moves the words: a row that jumps looks like a fault.
--
-- They play only for a quest that has just been focused: not at login, not in combat, not with Animations off, and the start of
-- combat ends them. Clicking a quest does what it always did, at once.

local _, Q = ...
local F, T = Q.Frame, Q.Tracker
local Clamp, Mix, Smooth, Out, Chance, RGB = F.Ease.Clamp, F.Ease.Mix, F.Ease.Smooth, F.Ease.Out, F.Ease.Chance, F.Ease.RGB
local Wander, Bend = F.Ease.Wander, F.Bend
local min, max, floor, sin, cos, exp, abs, pi = math.min, math.max, math.floor, math.sin, math.cos, math.exp, math.abs, math.pi

local MEDIA = Q.MEDIA
local TAU = 2 * pi
local WHITE, BLACK, GOLD = RGB("ffffff"), RGB("000000"), RGB("ffd98a")
local ROW_ROOM = 3 -- how far the row's light goes past it, up and down (FrameTheme.lua, FOLLOW)
local RING = 0.86 -- how far out the middle of FxRing's line is

------------------------------------------------------------------------------------------------------------------------
-- The effects. Each: length, in seconds, or a function of `at` that says; draw(focus, t, at); and
--   still  the moment its picture in the settings shows
--   icon   it moves the quest's icon (focus:Icon); words: it writes the quest's words (focus:Write)
--   ends   its pieces reach the sides of the list, so those are soft where nothing is round it
--
-- `at` is where the quest is, in units from the top left of the list: top and bottom (the row), x and y (the middle of its icon),
-- px (a 26th of the icon's width), left, right, line and foot (its title: the sides, the middle of its first line, its foot), and width
-- and height, the list's. seed is a number of the quest's own.
------------------------------------------------------------------------------------------------------------------------
local EFFECTS = {}
F.FOCUS_EFFECTS = EFFECTS

-- Adventurer ------------------------------------------------------------------------------------------------------------

-- The quest's coin is tossed, and lands bright side up.
local COIN_EDGE, COIN_DARK, COIN_SHINE = RGB("8a5a1c"), RGB("1a120a"), RGB("ffe096")
EFFECTS.coin = { length = 0.95, still = 0.6, icon = true, draw = function(focus, t, at)
	local u, px = Clamp(t / 0.72), at.px
	local turned = pi * 3 * (1 - (1 - u) ^ 1.9)
	local up, high = 92 * u * (1 - u) * px, sin(pi * u)
	local bright = floor(turned / pi + 0.5) % 2 == 1
	local settle = t > 0.72 and 1 - 0.10 * exp(-(t - 0.72) * 16) * cos((t - 0.72) * 34) or 1
	local wide, near = max(0.05, abs(cos(turned))), 1 + 0.24 * high
	focus.over:Pic(1, "FxDisc", at.x + px, at.y + 13 * px, (22 - 6 * high) * px, 6 * px, nil, BLACK, 0.35 * high)
	if u < 1 and wide < 0.55 then
		-- It is on its side: the edge of it.
		local side = cos(turned) * (bright and -1 or 1) > 0 and 1.6 or -1.6
		focus.over:Pic(2, "FxDisc", at.x + side * px, at.y - up, 2 * (13.4 * near * wide + 1.6) * px, 26.8 * near * px, nil, COIN_EDGE, 1)
		focus.over:Pic(3, "FxDisc", at.x, at.y - up, 26.4 * near * wide * px, 26.4 * near * px, nil, COIN_DARK, 1)
	end
	focus:Icon(bright, up, wide * near * (2 - settle), near * settle)
	if u < 1 then
		focus.shine:Spot(1, COIN_SHINE, 0.34 * (max(0, wide - 0.86) / 0.14) ^ 2 * high, at.x, at.y - up, 17 * px, nil, true)
	end
	local landed = (t - 0.72) / 0.23
	if landed > 0 and landed < 1 then
		local across = 2 * (14 + 9 * Out(landed)) * px / RING
		focus.shine:Pic(2, "FxRing", at.x, at.y, across, across, nil, GOLD, 0.7 * (1 - landed), true)
	end
end }

-- Ringed and underlined, as on a marked-up map. Both lines stay as they are for as long as the title and the icon do.
local INK, WET = RGB("d63a28"), RGB("ff9a82")
local function InkRing(line, at, seed)
	if line.x == at.x and line.y == at.y and line.px == at.px and line.seed == seed then
		return line
	end
	line.x, line.y, line.px, line.seed = at.x, at.y, at.px, seed
	for step = 0, 74 do
		local u = step / 74
		local angle = -2.35 + u * TAU * 1.13
		local out = 1 + 0.055 * sin(angle * 2 + seed) + 0.10 * (u - 0.5)
		line[step * 3 + 1] = at.x + 22 * out * cos(angle) * at.px
		line[step * 3 + 2] = at.y + 20.5 * out * sin(angle) * at.px
		line[step * 3 + 3] = 0.72 + 1.05 * sin(pi * Clamp(u * 0.92 + 0.06)) ^ 0.8 * (1 + 0.35 * Wander(u * 9, seed))
	end
	return Bend(line, 75)
end
local function InkLine(line, at, seed)
	if line.left == at.left and line.right == at.right and line.foot == at.foot and line.seed == seed then
		return line
	end
	line.left, line.right, line.foot, line.seed = at.left, at.right, at.foot, seed
	for step = 0, 40 do
		local u = step / 40
		line[step * 3 + 1] = Mix(at.left, at.right + 5, u)
		line[step * 3 + 2] = at.foot + 1.2 + 0.9 * sin(u * 4.2 + seed) - 1.3 * u
		line[step * 3 + 3] = (0.78 + 0.94 * sin(pi * Clamp(u * 0.9 + 0.08))) * (1 - 0.55 * u ^ 6) * (1 + 0.3 * Wander(u * 12, seed + 5))
	end
	return Bend(line, 41)
end
EFFECTS.ink = { length = 4.4, still = 1, draw = function(focus, t, at)
	focus.inkRing = InkRing(focus.inkRing or {}, at, at.seed % 7)
	focus.inkLine = InkLine(focus.inkLine or {}, at, at.seed % 7)
	local left = 1 - Smooth(t, 3.2, 4.4)
	local ring, line = 1 - (1 - Clamp(t / 0.42)) ^ 1.6, 1 - (1 - Clamp((t - 0.46) / 0.34)) ^ 1.7
	focus.over:Line(1, focus.inkRing, INK, 0.95 * left, false, 0, ring)
	focus.over:Line(1, focus.inkLine, INK, 0.95 * left, false, 0, line)
	-- The end of the stroke is still wet.
	local wet = 0.5 * (1 - Smooth(t, 0.7, 1.9))
	focus.over:Line(2, focus.inkRing, WET, wet, false, max(0, ring - 0.45 * (1 - Smooth(t, 0.5, 1.9))), ring, 0.5)
	focus.over:Line(2, focus.inkLine, WET, wet, false, max(0, line - 0.6), line, 0.5)
end }

-- The quest is written in again, the ink still wet.
local FRESH = RGB("ffd98a")
EFFECTS.written = { length = 1.5, still = 0.4, words = true, draw = function(focus, t, at)
	local words = focus.target.Words()
	local wait = min(0.2, 0.73 / max(1, #words - 1))
	for index, text in ipairs(words) do
		local u = Clamp((t - (index - 1) * wait) / 0.52)
		u = u * u * (3 - 2 * u)
		focus:Write(text, u)
		local left, top, right, foot = focus:Edges(text)
		if left and u > 0 and u < 1 then
			local shine = Smooth(u, 0, 0.08) * (1 - Smooth(u, 0.9, 1))
			local x, y = Mix(left, right, u), (top + foot) / 2
			focus.over:Spot(1, FRESH, 0.42 * shine, x - 12, y, 26, 11, true)
			focus.over:Spot(1, FRESH, 0.55 * shine, x, y, 6, 9, true)
		end
	end
end }

-- A pin drops where the quest is on the map.
local PIN_PLACES = { 0.822, 0.730, 0.864, 0.62 }
EFFECTS.pin = { length = 4.2, still = 0.52, ground = true, draw = function(focus, t, at)
	local x = Clamp(max(at.right + 16, at.width * PIN_PLACES[at.seed % 4 + 1]), 30, min(at.width - 30, at.free - 12))
	local y = min(at.bottom - 4, Mix(at.top, at.bottom, 0.62))
	local falls, hit, left = Clamp(t / 0.30), t - 0.30, 1 - Smooth(t, 3.1, 4.2)
	-- The map round the spot comes up a little.
	local lit = 25.6 + 24.4 * Out(hit / 0.7)
	focus:Ground(hit > 0 and 0.6 * left * Smooth(hit, 0, 0.25) or 0, x, y, lit * 1.5, lit)
	for ring = 0, 1 do
		local u = (hit - ring * 0.17) / 0.75
		if u > 0 and u < 1 then
			local across = 2 * (2.8 + 22.2 * Out(u)) / RING
			focus.under:Pic(1, "FxRing", x, y, across, across * 0.42, nil, GOLD, 0.8 * (1 - u) ^ 2 * (ring == 1 and 0.6 or 1))
		end
	end
	local down = falls * falls
	local squash = hit > 0 and 0.32 * exp(-hit * 9) * cos(hit * 30) or -0.12 * falls
	local turn = 0.16 + (hit > 0 and 0.16 * exp(-hit * 5) * sin(hit * 24) or 0)
	-- By a long title it stands on the end of the words.
	focus.over:Spot(2, BLACK, 0.55 * left * down, x + 1.1, y + 0.6, 5 * (2 - down), 1.9 * (2 - down))
	local tall = 8.3 * (1 - squash)
	focus.over:Pic(3, "FxPin", x + sin(turn) * tall, y - 66.7 * (1 - down) - cos(turn) * tall, 9.4 * (1 + squash * 0.5), 18.9 * (1 - squash), turn,
		WHITE, left * Smooth(falls, 0, 0.4))
end }

-- Your faction's wax seal is pressed by the title.
local PRESSED = RGB("fff0cf")
EFFECTS.seal = { length = 3.4, still = 0.5, draw = function(focus, t, at)
	local hit = t - 0.2
	local size = hit < 0 and Mix(2.3, 1, Clamp(t / 0.2) ^ 2) or 1 - 0.07 * exp(-hit * 13) * cos(hit * 26)
	local x, y, w, h = min(at.right + 24.4, at.width - 53, at.free - 20), at.line, 34.4, 32
	local seen, over = Smooth(t, 0, 0.12) * (1 - Smooth(t, 2.5, 3.4)), focus.over
	over:Spot(1, BLACK, 0.5 * seen * (hit < 0 and t / 0.2 * 0.6 or 1), x + 1.7, y + 3.3, w * 0.62 * size, h * 0.62 * size)
	over:Pic(2, focus:Faction() == "Horde" and "Quest-Horde-WaxSeal" or "Quest-Alliance-WaxSeal", x, y, w * size, h * size, nil, WHITE, seen)
	if hit > 0 and hit < 0.3 then
		local out = Out(hit / 0.3)
		over:Pic(3, "FxRing", x, y, (w + 26.7 * out) / RING, (h + 20 * out) / RING, nil, PRESSED, 0.35 * (1 - hit / 0.3), true)
	end
end }

-- Thunder Bluff ---------------------------------------------------------------------------------------------------------

-- How large an animal is that stands `tall` in full: no taller than its quest, to stay off the one above, but large enough to see. A
-- smaller one's legs go faster.
local SMALLEST = 26
local function Fit(at, tall)
	return min(1, max(SMALLEST, at.bottom - at.top - 2 * ROW_ROOM) / tall)
end

-- A shaman's ghost wolf runs along the quest.
local WOLF = { file = "FxWolf", across = 5, count = 20, w = 200 / 1024, h = 112 / 512, top = 0 }
local MIST = { file = "FxWolfMist", across = 5, count = 20, w = 100 / 512, h = 56 / 256, top = 0 }
local GHOST, BREATH = RGB("7fe0cf"), RGB("8ce6ce")
EFFECTS.wolf = { length = function(at)
	return 2.1 * Fit(at, 40) ^ -0.5 + 0.6 -- its mist thins out behind it
end, still = 1.25, ends = true, draw = function(focus, t, at)
	local size = Fit(at, 40)
	local under, w, h = focus.under, 82.2 * size, 46 * size
	local speed = (at.width + 115.5) / 2.1 * size ^ 0.5
	local x, y, step = speed * t - 5.6 * size - w / 2, at.bottom - 2.4 - h / 2, t / 0.666 * 20.4 * size ^ -0.5
	-- The mist it leaves, thinning behind it.
	for back = 11, 1, -1 do
		local tall = h * (1 + back * 0.012)
		under:Film(1, MIST, step - back * 0.9, x - back * speed * 0.030, y - back * 0.3 * size, w, tall, nil, GHOST, 0.10 * (1 - back / 12) ^ 1.6, true)
	end
	for puff = 0, 23 do
		local age = t - puff * 0.105
		if age > 0 and age < 1.15 then
			under:Spot(1, BREATH, 0.20 * (1 - age / 1.15) ^ 1.4 * Smooth(age, 0, 0.15), speed * puff * 0.105 - 0.4 * w + 16.7 * size * age,
				at.bottom - (9.6 + 12.2 * Chance(puff, 3) + 7.2 * age) * size, (16.7 + 21 * age) * size, (7.2 + 6.7 * age) * size, true)
		end
	end
	under:Film(2, MIST, step, x, y, w, h, nil, GHOST, 0.20, true)
	under:Film(3, WOLF, step, x, y, w, h, nil, WHITE, 0.62, true)
end }

-- A bolt from the title strikes the quest.
local WIDE = 5
local BOLT = { { WIDE, RGB("4f8fff"), 0.10 }, { 2.5, RGB("8fc0ff"), 0.24 }, { 1.1, RGB("f2f9ff"), 1 } }
local STRUCK, NEAR_IT, ROW_LIT, SPARK = RGB("82baff"), RGB("96c4ff"), RGB("9cc6ff"), RGB("dff0ff")
-- Its jagged way down and three branches, as offsets from where it strikes. high: how far up it starts; aside: how far to the right.
local function NewBolt(seed, aside, high)
	local way, wild = { aside, -high, 0, 0 }, 25.6
	for round = 0, 4 do
		local finer = { way[1], way[2] }
		for index = 3, #way, 2 do
			local ax, ay, bx, by = way[index - 2], way[index - 1], way[index], way[index + 1]
			local off = (Chance((index - 1) / 2, round, seed) - 0.5) * wild
			local long = max(0.1, ((bx - ax) ^ 2 + (by - ay) ^ 2) ^ 0.5)
			finer[#finer + 1] = (ax + bx) / 2 - (by - ay) / long * off
			finer[#finer + 1] = (ay + by) / 2 + (bx - ax) / long * off
			finer[#finer + 1], finer[#finer + 2] = bx, by
		end
		way, wild = finer, wild * 0.52
	end
	local bolt = { way }
	for branch = 0, 2 do
		local from = floor((0.2 + 0.22 * branch + 0.1 * Chance(branch, seed)) * #way / 2)
		local x, y = way[from * 2 + 1], way[from * 2 + 2]
		local long, turn = 2.4 + 3.1 * Chance(branch, seed, 2), 1.15 + 0.9 * (Chance(branch, seed, 4) - 0.35) * (branch % 2 == 1 and -1 or 1)
		local twig = { x, y }
		for step = 0, 5 do
			x, y = x + long * cos(turn) + (Chance(step, branch, seed) - 0.5) * 5, y + long * sin(turn) + 1.1
			twig[#twig + 1], twig[#twig + 2] = x, y
		end
		bolt[#bolt + 1] = twig
	end
	return bolt
end
local function Strike(focus, seed, aside, at, alpha)
	if alpha < 0.01 then
		return
	end
	local high = max(10, at.y - 5.6)
	local bolts = focus.bolts or {}
	focus.bolts = bolts
	local bolt = bolts[seed]
	if not bolt or abs(bolt.high - high) > 4 then
		bolt = NewBolt(seed, aside, high)
		bolt.high, bolt.lines = high, {}
		bolts[seed] = bolt
	end
	if bolt.x ~= at.x or bolt.y ~= at.y then
		bolt.x, bolt.y = at.x, at.y
		for part, way in ipairs(bolt) do
			local line = bolt.lines[part] or {}
			for index = 1, #way / 2 do
				line[index * 3 - 2], line[index * 3 - 1], line[index * 3] = at.x + way[index * 2 - 1], at.y - 5.6 + way[index * 2], WIDE
			end
			bolt.lines[part] = Bend(line, #way / 2)
		end
	end
	for part, line in ipairs(bolt.lines) do
		for layer, ink in ipairs(BOLT) do
			focus.over:Line(layer, line, ink[2], alpha * ink[3] * (part > 1 and 0.6 or 1), true, 0, 1, WIDE - (layer == 3 and part > 1 and 0.6 or ink[1]))
		end
	end
end
EFFECTS.lightning = { length = 1.5, still = 0.2, ends = true, draw = function(focus, t, at)
	local first = t < 0.04 and t / 0.04 or exp(-(t - 0.04) * 11)
	local second = t < 0.17 and 0 or t < 0.2 and (t - 0.17) / 0.03 or exp(-(t - 0.2) * 7)
	if t < 0.17 then
		Strike(focus, 31 + at.seed % 9, 34.4, at, first)
	else
		Strike(focus, 47 + at.seed % 9, 65.6, at, second)
		focus.row:Pic(1, "white", at.width / 2, (at.top + at.bottom) / 2, at.width, at.bottom - at.top, nil, ROW_LIT, 0.13 * exp(-(t - 0.17) * 6), true)
	end
	local flash, after = max(first * 0.8, second), exp(-t * 2.4) * (1 - Smooth(t, 1, 1.5)) * Smooth(t, 0, 0.05)
	focus.over:Spot(4, STRUCK, 0.55 * flash + 0.42 * after, at.x, at.y, 32.2, nil, true)
	focus.over:Spot(4, NEAR_IT, 0.16 * flash, at.x + 33.3, 0, 105.6, 50, true)
	for spark = 0, 8 do
		local u = (t - 0.2) / (0.35 + 0.4 * Chance(spark, 8))
		if u > 0 and u < 1 then
			local way, far = -pi * Chance(spark, 9), 12.2 + 25.6 * Chance(spark, 7)
			local x, y = at.x + cos(way) * far * u, at.y + sin(way) * far * u + 25.6 * u * u
			local line = focus.spark or {}
			focus.spark = line
			line[1], line[2], line[3], line[4], line[5], line[6] = x, y, 0.75, x - cos(way) * 2.2, y - (sin(way) * 4 + 3 * u) / 1.8, 0.75
			focus.over:Line(5, Bend(line, 2), SPARK, 1 - u, true)
		end
	end
end }

-- An eagle feather swings down and settles by the title.
EFFECTS.feather = { length = 4.6, still = 1.35, draw = function(focus, t, at)
	local restX, restY = min(at.right + 22, at.width - 52, at.free - 22), at.line
	local u = Clamp(t / 1.9)
	local down = 1 - (1 - u) ^ 1.5
	local swings = u * TAU * 1.35 + 0.4
	local swing = sin(swings) * (1 - down)
	local x, y = restX + 51 * swing, Mix(5.6, restY, down) - 12.2 * abs(swing) * (1 - u)
	local turn = Mix(0.5 + 1.25 * cos(swings) * (1 - down), -1.32, Smooth(u, 0.55, 1))
	if t > 1.9 then
		turn = turn + 0.05 * exp(-(t - 1.9) * 4) * sin((t - 1.9) * 14)
	end
	local wide, seen = 40.5 * (0.62 + 0.38 * abs(cos(swings + 0.5))), Smooth(t, 0, 0.2) * (1 - Smooth(t, 3.4, 4.6))
	focus.under:Part(1, "FxFeather", 0.5, 1, 0, 1, x + 1.7 + 8.9 * (1 - down), y + 2.8 + 14.4 * (1 - down), wide, 40.5, turn, BLACK, 0.4 * seen * down)
	focus.under:Part(2, "FxFeather", 0, 0.5, 0, 1, x, y, wide, 40.5, turn, WHITE, seen)
end }

-- An'she, the tauren's sun, opens round the icon.
EFFECTS.sun = { length = 1.7, still = 0.4, draw = function(focus, t, at)
	local open, shut = Clamp(t / 0.5) - 1, Smooth(t, 0.95, 1.65)
	open = 1 + 2.4 * open ^ 3 + 1.4 * open ^ 2 -- a little too far, and back
	local long, left = Mix(16, 44, open) * (1 - shut) + 14 * shut, 1 - Smooth(t, 1.35, 1.7)
	for ray = 0, 15 do
		local big = ray % 2 == 0
		local from, to, half = big and 15 or 16, big and long or 16 + (long - 16) * 0.42, big and 5.2 or 2.6
		if to > from then
			local tall = (to - from) * 128 / 126
			local out, turn = (to - tall / 2) * at.px, 0.42 * Out(t / 1.5) + ray / 16 * TAU
			focus.under:Part(big and 1 or 2, "FxRays", big and 0 or 0.5, big and 0.5 or 1, 0, 1, at.x + sin(turn) * out, at.y - cos(turn) * out,
				half * 2 * 32 / 30 * at.px, tall * at.px, turn, WHITE, 0.92 * left)
		end
	end
end }

-- Darnassus -------------------------------------------------------------------------------------------------------------
local WELL, WELL_LIGHT, LILAC = RGB("7ff0e6"), RGB("d8fffa"), RGB("c9a8ff")

-- A ring and a flash where something has reached the icon, `since` seconds ago.
local function Touch(focus, at, since, color, long)
	local u = since / long
	if u > 0 and u < 1 then
		local across = 2 * (13 + 15 * Out(u)) * at.px / RING
		focus.shine:Pic(2, "FxRing", at.x, at.y, across, across, nil, color, 0.8 * (1 - u) ^ 1.5, true)
		focus.shine:Spot(1, color, 0.5 * (1 - u) ^ 2, at.x, at.y, 26 * at.px, nil, true)
	end
end

-- A wisp circles down and goes into the icon.
local WISP, WISP_FALLS = 1063509, 1.15
local function WispFalls(at, t)
	local u = Clamp(t / WISP_FALLS)
	local out, angle = 92 * (1 - u) ^ 1.5, u * u * TAU * 1.55 - 0.75
	local side = cos(angle)
	return at.x + (side < 0 and min(out, at.x - 7) or out) * side, at.y + 0.42 * out * sin(angle) - 10 * (1 - u)
end
EFFECTS.wispfall = { length = 1.9, still = 0.75, draw = function(focus, t, at)
	local over, left = focus.over, 1 - Smooth(t, 1.2, 1.6)
	local lx, ly
	for back = 14, 0, -1 do
		local time = t - back * 0.036
		if time > 0 and time < WISP_FALLS and left > 0 then
			local x, y = WispFalls(at, time)
			if lx then
				local u = back / 14
				F.Streak(over, 1, lx, ly, x, y, 8.5 - 6.5 * u, F.TAIL[floor(u * 10)], 0.42 * (1 - u) * Smooth(time, 0, 0.18) * left)
			end
			lx, ly = x, y
		end
	end
	local seen = Smooth(t, 0, 0.18) * (1 - Smooth(t, 1.08, 1.22))
	if seen > 0 then
		local x, y = WispFalls(at, t)
		over:Spot(2, WELL, 0.6 * seen, x, y, 14, nil, true)
		over:Pic(3, WISP, x, y, 25, 25, t * 2, WELL, 0.85 * seen, true)
		over:Spot(4, WELL_LIGHT, 0.95 * seen, x, y, 4.6, nil, true)
	end
	Touch(focus, at, t - 1.12, WELL, 0.75)
end }

-- A star falls out of the sky onto the quest.
local STAR, STAR_GOLD, STAR_TAIL = RGB("fffbe8"), RGB("ffd27a"), RGB("7fa0ff")
local STAR_X, STAR_Y, STAR_LANDS = 236, -128, 0.44 -- where it falls from, seen from the icon, and how long it takes
EFFECTS.star = { length = 1.8, still = 0.36, draw = function(focus, t, at)
	local over = focus.over
	local flies = Clamp(t / STAR_LANDS)
	local go, tail = flies ^ 1.5, 1 - Smooth(t, STAR_LANDS, 0.74)
	local x, y = at.x + STAR_X * (1 - go), at.y + STAR_Y * (1 - go)
	if tail > 0 then
		local line, long = focus.fall or {}, min(150, 268 * go + 12) / 268.5
		focus.fall = line
		line[1], line[2], line[3], line[4], line[5], line[6] = x + STAR_X * long, y + STAR_Y * long, 0.2, x, y, 3.2
		Bend(line, 2)
		over:Line(1, line, STAR_TAIL, 0.55 * tail, true)
		over:Line(1, line, STAR_GOLD, 0.60 * tail, true, 0.45, 1, 0.8)
		over:Line(2, line, STAR, 0.95 * tail, true, 0.74, 1, 1.4)
	end
	if flies < 1 then
		over:Spot(2, STAR_GOLD, 0.65, x, y, 15, nil, true)
		over:Spot(3, STAR, 1, x, y, 5.4, nil, true)
		return
	end
	local hit, px = t - STAR_LANDS, at.px
	focus.shine:Spot(1, STAR, 0.9 * exp(-hit * 7), at.x, at.y, 24 * px, nil, true)
	over:Spot(2, STAR_GOLD, 0.75 * exp(-hit * 4), at.x, at.y, 46 * px, nil, true)
	-- Four long points of light, gone at once, and a ring.
	local ray, u = 1 - Out(hit / 0.5), hit / 0.6
	if ray > 0 then
		over:Spot(3, STAR, 0.95 * ray, at.x, at.y, 62 * ray * px + 6, 2.2, true)
		over:Spot(3, STAR, 0.95 * ray, at.x, at.y, 2.2, 44 * ray * px + 6, true)
	end
	if u < 1 then
		local across = 2 * (13 + 22 * Out(u)) * px / RING
		over:Pic(4, "FxRing", at.x, at.y, across, across, nil, STAR_GOLD, 0.75 * (1 - u) ^ 1.4, true)
	end
	-- What it knocks loose falls, and goes out.
	for spark = 0, 9 do
		local life = hit / (0.55 + 0.6 * Chance(spark, 11))
		if life < 1 then
			local angle, fast = -0.2 - 2.7 * Chance(spark, 12), (55 + 75 * Chance(spark, 13)) * hit
			local sx, sy = at.x + cos(angle) * fast, at.y + sin(angle) * fast + 150 * hit * hit
			over:Spot(5, spark % 3 == 0 and STAR_TAIL or STAR_GOLD, 0.95 * (1 - life), sx, sy, 3.4 * (1 - 0.5 * life), nil, true)
			over:Spot(6, STAR, 0.9 * (1 - life), sx, sy, 1.5, nil, true)
		end
	end
end }

-- A moonpetal opens behind the icon, and shuts again.
local PETAL_GLOW, POLLEN, BACK_ROW = RGB("a88cf0"), RGB("ffd66a"), RGB("9c86d6")
EFFECTS.lily = { length = 3, still = 0.95, draw = function(focus, t, at)
	local under, px, shut = focus.under, at.px, Smooth(t, 2.1, 2.9)
	local open = (t < 0.75 and Out(t / 0.75) * (1 + 0.16 * sin(pi * t / 0.75)) or 1) * (1 - shut)
	local turn = 0.9 * shut - 1.5 * (1 - Out(t / 0.95))
	under:Spot(1, PETAL_GLOW, 0.50 * open, at.x, at.y, 48 * px, nil, true)
	if open > 0.02 then
		-- Two rows of petals, the back one later.
		local size, back = 60 * px * open, 72 * px * Clamp(open * 1.15 - 0.15)
		under:Pic(2, "FxSoft", at.x + 2, at.y + 4, back * 1.15, back * 1.15, nil, BLACK, 0.5 * open)
		under:Pic(3, "FxBloom", at.x, at.y, back, back, turn * 0.6 + pi / 5, BACK_ROW, 0.96)
		under:Pic(4, "FxBloom", at.x, at.y, size, size, turn, WHITE, 1)
	end
	-- Its pollen drifts off.
	for grain = 0, 8 do
		local age = t - 0.55 - 0.09 * grain
		local life = age / 1.35
		if life > 0 and life < 1 then
			local angle, out = TAU * grain * 0.382 + 0.5, (14 + 25 * Out(life)) * px
			focus.over:Spot(1, POLLEN, 0.95 * sin(pi * life), at.x + cos(angle) * out + 3 * sin(age * 4 + grain), at.y + sin(angle) * out * 0.9 - 9 * life, 2.3, nil, true)
		end
	end
	local flash = (t - 0.5) / 0.5
	if flash > 0 and flash < 1 then
		focus.shine:Spot(1, POLLEN, 0.55 * (1 - flash) ^ 2, at.x, at.y, 20 * px, nil, true)
	end
end }

-- A white stag bounds past behind the words, and flowers open where it lands.
local STAG = { across = 6, count = 20, w = 170 / 1024, h = 142 / 1024 }
local LEAP, LEAP_FROM = 22, 20 -- its leap is in the same picture, after the run
local STAG_AIR, STAG_GLOW = RGB("bfe6b0"), RGB("fff0b8")
-- The run and the leap as the game's own stag makes them: a turn of its legs takes it 81.9 dots, and the leap begins and ends in the run.
local RUN_TIME, RUN_LONG, LEAP_TIME, LEAP_HIGH = 0.48, 81.9, 0.60, 23
local STAG_WIDE, STAG_TALL = 106, 106 * 142 / 170
-- Its flowers: how long after it lands (the first: after it leaves the ground), how far on from its middle, and how large.
local FLOWERS = { { -0.72 * RUN_TIME, 30, 11 }, { 0, 26, 17 }, { 0.05, 42, 13 }, { 0.10, 12, 12 }, { RUN_TIME, 30, 11 } }
-- The one that runs now: how large, how fast its legs and it go, how long it is in the air, and when it leaves the ground, to leap over the
-- middle. Its leap is less quickened than its legs, or it looks hurried.
local run = {}
local function Stag(at)
	local size = Fit(at, 77)
	if run.size ~= size or run.width ~= at.width then
		run.size, run.width, run.legs = size, at.width, size ^ -0.5
		run.speed, run.turn, run.leap = RUN_LONG / RUN_TIME * size * run.legs, RUN_TIME / run.legs, LEAP_TIME * run.legs ^ -0.35
		run.away = (at.width * 0.44 + 56 * size) / run.speed - run.leap / 2
	end
	return run
end
-- Where it is at a moment, and its frame, with how far on it is to the next.
local function StagAt(time, ground)
	local x, y, u = run.speed * time - 56 * run.size, ground + (12 * STAG_WIDE / 170 - STAG_TALL / 2) * run.size, (time - run.away) / run.leap
	if u > 0 and u < 1 then
		local at = u * (LEAP - 1)
		local whole = floor(at)
		return x, y - 4 * LEAP_HIGH * run.size * u * (1 - u), LEAP_FROM + whole, LEAP_FROM + min(LEAP - 1, whole + 1), Smooth(at - whole)
	end
	local at = (u <= 0 and 0.68 + (time - run.away) / run.turn or (time - run.away - run.leap) / run.turn) * STAG.count
	local whole = floor(at)
	return x, y, whole % STAG.count, (whole + 1) % STAG.count, Smooth(at - whole)
end
local function StagCell(canvas, layer, file, cell, x, y, grow, color, alpha)
	local u, v = cell % STAG.across * STAG.w, floor(cell / STAG.across) * STAG.h
	canvas:Part(layer, file, u, u + STAG.w, v, v + STAG.h, x, y, STAG_WIDE * grow, STAG_TALL * grow, nil, color, alpha, true)
end
EFFECTS.stag = { length = function(at)
	return (at.width + 116 * Stag(at).size) / run.speed
end, still = 1.95, ends = true, draw = function(focus, t, at)
	local under, ground, size = focus.under, at.bottom - 1, Stag(at).size
	local gone = at.width + 60 * size
	-- Where it was: out of focus, so one of its frames is enough.
	for back = 7, 1, -1 do
		local x, y, cell = StagAt(t - back * 0.036, ground)
		if x < gone then
			StagCell(under, 1, "FxStagMist", cell, x, y, size * (1 + back * 0.012), STAG_AIR, 0.15 * (1 - back / 8) ^ 1.4)
		end
	end
	for index, flower in ipairs(FLOWERS) do
		local opens = run.away + (index > 1 and run.leap or 0) + flower[1] / run.legs
		local age, x = t - opens, run.speed * opens + (flower[2] - 56) * size
		if age > 0 and age < 1.05 and x > 0 and x < at.width then
			local open, y, size = Out(age / 0.34) * (1 - Smooth(age, 0.62, 1.05)), ground - (5 + 3 * Chance(index, 5)) * size ^ 0.5, flower[3] * size ^ 0.5
			under:Spot(2, STAG_GLOW, 0.26 * open, x, y, size * 1.1, size * 0.7, true)
			under:Pic(3, "FxBloom", x, y, size * open, size * 0.8 * open, age * 0.5 + index, WHITE, 0.95 * open)
		end
	end
	local x, y, one, two, part = StagAt(t, ground)
	if x < gone then
		under:Spot(1, STAG_GLOW, 0.22, x + 4 * size, y - 4 * size, 60 * size, 38 * size, true)
		StagCell(under, 4, "FxStagMist", one, x, y, size, STAG_AIR, 0.30)
		StagCell(under, 5, "FxStag", one, x, y, size, WHITE, 0.95 * (1 - part))
		StagCell(under, 5, "FxStag", two, x, y, size, WHITE, 0.95 * part)
	end
end }

-- The portal at Rut'theran opens behind the icon. It is open at once, for a turn, and then it falls in on the icon, faster and faster.
local SWIRL, PINK, MAGENTA, ROSE, DEEP_ROSE = 6054141, RGB("ff8ad8"), RGB("c23cc8"), RGB("ffd8f4"), RGB("2a0830")
EFFECTS.portal = { length = 1.45, still = 0.42, ends = true, draw = function(focus, t, at)
	local under, shuts = focus.under, Clamp((t - 0.55) / 0.33)
	if shuts < 1 then
		local open = Out(t / 0.24) * (1 - shuts ^ 2.2)
		local size, spin = 92 * at.px * open, 6.5 * t + 5 * shuts ^ 2
		under:Spot(1, MAGENTA, 0.60 * open, at.x + 20, at.y, 105, 40, true)
		under:Pic(2, "FxDisc", at.x, at.y, size * 0.72, size * 0.72, nil, DEEP_ROSE, 0.92 * open)
		under:Spot(3, MAGENTA, 0.9 * open, at.x, at.y, size * 0.42, nil, true)
		for ring = 0, 3 do
			-- Each ring is drawn in towards the middle, and a new one opens outside it.
			local u = (t * 1.9 + ring / 4) % 1
			local out, seen, turn = size * (1.28 - 0.95 * u), open * sin(pi * u) ^ 0.6, ring * 1.7 + u * 2
			under:Pic(4, SWIRL, at.x, at.y, out, out, -spin - turn, ring % 2 == 0 and PINK or ROSE, seen, true)
			under:Pic(5, SWIRL, at.x, at.y, out * 0.96, out * 0.96, 1 - spin * 1.2 - turn, PINK, seen, true)
		end
		for spark = 0, 9 do
			local u = (t * 2.2 + spark * 0.31) % 1
			local angle, out = spark * 2.4 + t * 6 + u * 2.6, size * (0.9 - 0.65 * u)
			focus.over:Spot(1, PINK, 0.9 * open * sin(pi * u), at.x + cos(angle) * out, at.y + sin(angle) * out, 2.4, nil, true)
		end
	end
	Touch(focus, at, t - 0.80, PINK, 0.70)
end }

-- Every theme's ----------------------------------------------------------------------------------------------------------
-- What is the game's own here, by its number.
local PING_OUT, PING_IN, LEVEL_UP = 136438, 136439, 397908

-- The game's own are gold. In Darnassus they are greyed first, to take its colours whole.
local GREYED = { darnassus = true }
local function Tinted(piece)
	F.Grey(piece, GREYED[Q.ThemeKey()] or false)
end

-- The minimap's own ping closes on the icon.
local PINGS = { adventurer = RGB("ffd884"), thunder = RGB("9ff3d8"), darnassus = RGB("a4fff2") }
EFFECTS.ping = { length = 1.5, still = 0.32, draw = function(focus, t, at)
	local color, px, over = PINGS[Q.ThemeKey()] or PINGS.adventurer, at.px, focus.over
	local closes = Clamp(t / 0.62)
	if closes < 1 then
		local size = Mix(210, 46, Out(closes)) * px
		Tinted(over:Pic(1, PING_IN, at.x, at.y, size, size, nil, color, 0.95 * Smooth(closes, 0, 0.15) * (1 - Smooth(closes, 0.8, 1)), true))
	end
	local size = Mix(150, 64, Out(t / 0.8)) * px
	Tinted(over:Pic(2, PING_OUT, at.x, at.y, size, size, t * 2.6, color, Smooth(t, 0.08, 0.28) * (1 - Smooth(t, 1, 1.5)), true))
	local goes = (t - 0.55) / 0.7
	if goes > 0 and goes < 1 then
		size = Mix(40, 120, Out(goes)) * px
		Tinted(over:Pic(2, PING_OUT, at.x, at.y, size, size, nil, color, 0.55 * (1 - goes) ^ 2, true))
	end
end }

-- The level-up lines and light, for one quest. Each: where its light is in the picture, the lines' colour, the light's and how strong it is.
local LEVELS = {
	adventurer = { 124, 115, WHITE, WHITE, 0.85 },
	thunder = { 246, 112, RGB("dcffc8"), WHITE, 0.85 },
	darnassus = { 246, 112, RGB("a4fff2"), LILAC, 0.95 },
}
EFFECTS.level = { length = 2.2, still = 0.9, ends = true, draw = function(focus, t, at)
	local look = LEVELS[Q.ThemeKey()] or LEVELS.adventurer
	local left, w = 1 - Smooth(t, 1.35, 2.2), at.width
	local tall = (at.bottom - at.top) * 1.02 * Mix(0.3, 1, Out((t - 0.18) / 0.5))
	Tinted(focus.row:Part(1, LEVEL_UP, 287 / 512, 489 / 512, look[1] / 512, (look[1] + look[2]) / 512, w / 2, at.bottom - tall / 2, w * 1.12, tall, nil,
		look[4], look[5] * Smooth(t, 0.18, 0.62) * left, true))
	for line = 0, 1 do
		Tinted(focus.under:Part(1, LEVEL_UP, 1 / 512, 419 / 512, 10 / 512, 17 / 512, w / 2, line == 0 and at.top + 0.5 or at.bottom - 0.5,
			w * 0.98 * max(0.001, Out(t / 0.42)), 3.9, nil, look[3], left, true))
	end
end }

------------------------------------------------------------------------------------------------------------------------
-- What plays them on one list. The tracker has one, and so has each sample in the settings window. A `target` is the quest:
--   row      its frame; Is(): whether that is still this quest's
--   seed     a number of its own
--   title    its title; Words(): all its words, from the top
--   icon     a frame as large as its icon is (nil without one)
--   DrawIcon(art, focused, size): draws the icon on T.NewPoiArt's; HideIcon(hidden): the real one
--   Ground()  the ground of its zone: the frame, the map on it (Q.ZoneArt) and how tall the zone's heading is
--   Beside()  the frames on its row, some of them maybe buttons beside the words: ours, or another add-on's
------------------------------------------------------------------------------------------------------------------------
local Focus = {}
Focus.__index = Focus

local ICON_ART = 26 -- the icon's width in the numbers above

-- On a list's `field`, as F.NewStage; `owner` and `level`: what is over the words hangs on.
function F.NewFocus(field, owner, level)
	local focus = setmetatable({ field = field, faces = {}, at = {}, written = {} }, Focus)
	local function On(parent, up)
		local frame = CreateFrame("Frame", nil, parent)
		frame:SetAllPoints(field)
		frame:SetFrameLevel(parent:GetFrameLevel() + up)
		return frame
	end
	local clip = CreateFrame("Frame", nil, field)
	clip:SetFrameLevel(field:GetFrameLevel() + F.FOCUS_LEVEL)
	clip:SetClipsChildren(true)
	local function Over(size, up)
		local frame = CreateFrame("Frame", nil, owner)
		frame:SetAllPoints(size)
		frame:SetFrameLevel(level + up)
		frame:SetClipsChildren(true)
		return frame
	end
	-- The icon and what shines on it are cut off where the list's own icons are: their light goes further than the field.
	local above, lit = Over(field, 0), Over(field.light or field, 1)
	focus.clip, focus.above = clip, { above, lit }
	focus.row, focus.under = F.NewCanvas(On(clip, 2)), F.NewCanvas(On(field, F.FOCUS_LEVEL + 1))
	focus.over, focus.icons, focus.shine = F.NewCanvas(On(above, 0)), On(lit, 0), F.NewCanvas(On(lit, 1))
	focus.canvases = { focus.row, focus.under, focus.over, focus.shine }
	return focus
end

-- Plays an effect (an entry of Q.FOCUS_EFFECTS) on a target, in the place of one that is playing. loose, radius: as Stage:Set has them.
function Focus:Play(effect, target, loose, radius)
	self:Stop()
	local kind = EFFECTS[effect.key]
	self.kind, self.target, self.time = kind, target, 0
	local corners = not loose and radius and radius > 1 and { "FxCornerL", "FxCornerR" } or {}
	local ends = loose and kind.ends and { "FxEnds" } or corners
	self.row:SetMasks(ends, radius)
	self.under:SetMasks(ends, radius)
	self.over:SetMasks(corners, radius)
	if kind.icon and target.icon then
		target.HideIcon(true)
	end
	self:Step(0) -- its first picture is there in the frame that the quest is focused in
end

function Focus:Playing()
	return self.kind ~= nil
end

-- Ends it, and puts everything back.
function Focus:Stop()
	local target = self.target
	if not self.kind then
		return
	end
	local kind = self.kind
	self.kind = nil
	for text in pairs(self.written) do
		self.written[text] = nil
		pcall(text.SetAlphaGradient, text, 1024, 30) -- as the game's quest window does for words that are all there
	end
	if kind.icon and target.icon then
		target.HideIcon(false)
	end
	for _, face in pairs(self.faces) do
		face:Hide()
		face.drawn = nil
	end
	if self.map then
		self.map.frame:Hide()
	end
	for _, canvas in ipairs(self.canvases) do
		canvas:Clear()
	end
	self.target, self.zone, self.bolts = nil, nil, nil
end

-- The sides of some words, in units from the top left of the list: left, top, right, bottom; nil while they have no place.
function Focus:Edges(text)
	local left, top, foot = text:GetLeft(), text:GetTop(), text:GetBottom()
	if not left or not top or not foot then
		return nil
	end
	local x, y = self.field:GetLeft(), self.field:GetTop()
	return left - x, y - top, left - x + min(text:GetWidth(), text:GetStringWidth()), y - foot
end

-- How far from the left the row is free: up to the first of these frames that stands in its right half and is seen.
local function Free(width, scale, left, ...)
	local free = width
	for index = 1, select("#", ...) do
		local frame = select(index, ...)
		local x = frame:IsShown() and frame:GetLeft()
		x = x and x * frame:GetEffectiveScale() / scale - left
		if x and x > width / 2 and x < free then
			free = x
		end
	end
	return free
end

-- Reads where the quest is; false when it is nowhere.
function Focus:Look()
	local at, target, field = self.at, self.target, self.field
	local row, left, top = target.row, field:GetLeft(), field:GetTop()
	local high, low = row:GetTop(), row:GetBottom()
	if not target.Is() or not row:IsVisible() or not left or not top or not high or not low then
		return false
	end
	at.width, at.height = field:GetSize()
	at.top, at.bottom, at.seed = top - high - ROW_ROOM, top - low + ROW_ROOM, target.seed
	local from, head, to, foot = self:Edges(target.title)
	if not from or at.width < 1 then
		return false
	end
	at.left, at.right, at.foot = from, to, foot
	at.free = Free(at.width, field:GetEffectiveScale(), left, target.Beside())
	local lines = target.title.GetNumLines and target.title:GetNumLines() or 1
	at.line = head + (foot - head) / max(1, lines) / 2
	local icon = target.icon
	local x, y
	if icon then
		x, y = icon:GetCenter()
	end
	if x then
		local scale = icon:GetEffectiveScale() / field:GetEffectiveScale()
		at.size = icon:GetWidth() * scale
		at.x, at.y = x * scale - left, top - y * scale
	else -- no icon: where it would be
		at.size, at.x, at.y = 15, from - 14, at.line
	end
	at.px = at.size / ICON_ART
	return true
end

-- `elapsed` seconds on.
function Focus:Step(elapsed)
	local kind = self.kind
	if not kind then
		return
	end
	self.time = self.time + elapsed
	if not self:Look() or self.time >= (type(kind.length) == "function" and kind.length(self.at) or kind.length) then
		self:Stop()
		return
	end
	local at = self.at
	self.clip:ClearAllPoints()
	self.clip:SetPoint("TOPLEFT", self.field, "TOPLEFT", 0, -at.top)
	self.clip:SetPoint("BOTTOMRIGHT", self.field, "TOPRIGHT", 0, -at.bottom)
	local seen = self.target.row:GetAlpha()
	for _, canvas in ipairs(self.canvases) do
		canvas:Begin(seen)
	end
	kind.draw(self, self.time, at)
	for _, canvas in ipairs(self.canvases) do
		canvas:End()
	end
end

-- Draws it at one moment.
function Focus:Show(time)
	self.time = time
	self:Step(0)
end

-- The quest's icon `up` units over its place, and so many times as wide and high; as it is once it is focused, or before.
function Focus:Icon(focused, up, wide, high)
	local target, at = self.target, self.at
	if not target.icon then
		return
	end
	local face = self.faces[focused]
	if not face then
		face = T.NewPoiArt(self.icons)
		face.regions = { face.glow, face.base, face.ring, face.glyph, face.hover }
		self.faces[focused] = face
	end
	if not face.drawn then
		face.drawn = true
		target.DrawIcon(face, focused, at.size)
		for _, region in ipairs(face.regions) do
			region.across = region:GetWidth()
			if region.SetSnapToPixelGrid then -- it moves by less than a pixel at a time
				region:SetSnapToPixelGrid(false)
			end
		end
	end
	for _, region in ipairs(face.regions) do
		region:SetSize(max(0.1, region.across * wide), max(0.1, region.across * high))
		region:ClearAllPoints()
		region:SetPoint("CENTER", self.icons, "TOPLEFT", at.x, up - at.y)
	end
	face:SetAlpha(target.row:GetAlpha())
	face:Show()
	local other = self.faces[not focused]
	if other then
		other:Hide()
	end
end

-- Shows some words up to `share` of the way through.
local function Letters(text)
	local words = (text:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return select(2, words:gsub("[^\128-\191]", ""))
end
function Focus:Write(text, share)
	if text.SetAlphaGradient then
		self.written[text] = true
		pcall(text.SetAlphaGradient, text, share >= 1 and 1024 or floor(share * Letters(text)), share <= 0 and 1 or 30)
	end
end

-- The zone's map round (x, y), stronger than it is there: `across` and `down` units to where it is gone.
function Focus:Ground(alpha, x, y, across, down)
	if self.zone == nil then
		local bed, art, heading = self.target.Ground()
		self.zone = bed or false
		if bed and art then
			local map = self.map
			if not map then
				local frame = CreateFrame("Frame", nil, self.clip)
				local mask = frame:CreateMaskTexture()
				mask:SetTexture(MEDIA .. "FxSoft", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				map = F.NewZoneMap(frame, true, { stops = F.EVEN_MAP, mask = mask })
				self.map = map
			end
			map.frame:ClearAllPoints()
			map.frame:SetPoint("TOPLEFT", bed)
			map.frame:SetPoint("BOTTOMRIGHT", bed)
			map:Draw(art, heading, 1, 0, WHITE, 0.5)
		end
	end
	local map = self.map
	if map and self.zone then
		map.frame:SetShown(alpha > 0.004)
		map.frame:SetAlpha(Clamp(alpha))
		map.mask:ClearAllPoints()
		map.mask:SetPoint("CENTER", self.field, "TOPLEFT", x, -y)
		map.mask:SetSize(2 * across, 2 * down)
	end
end

function Focus:Faction()
	return UnitFactionGroup("player")
end

-- A target's Ground, on a list (FrameTheme.lua, FrameLineMap.lua; nil for one that has no ground): the one that `row` is on.
function F.GroundUnder(list, row)
	for _, bed in ipairs(list and list.beds or {}) do
		local top, foot = bed:GetTop(), bed:GetBottom()
		if bed:IsShown() and bed.heading and top and foot and top >= row:GetTop() - 1 and foot <= row:GetBottom() + 1 then
			local art = Q.ZoneArt(bed.zone.name)
			return bed, art and F.HasMap(art) and art, bed.heading
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own
------------------------------------------------------------------------------------------------------------------------
local OVER_WORDS = 15 -- levels over the frame: over an effect in front of the words, under the lock strip and the grip
local QUIET = 3 -- seconds after a loading screen in which the quest you had focused may only come back

local players = {} -- by the field of their list: { focus, clock }. Original's list has another than the rest (FrameLineMap.lua)
local focus, clock -- the one that played last
local known -- the quest that is focused (0 for none); nil until that is known
local quiet = 0 -- until when

-- A quest's row on the tracker, as a target. list: what it is on (F.GroundUnder).
local function Target(block, list)
	local id, text, button = block.id, block.HeaderText, block.poiButton
	local target = { row = block, title = text, icon = button, seed = type(id) == "number" and id or 0 }
	function target.Is()
		return block.id == id and (not button or block.poiButton == button)
	end
	function target.Words()
		local words = { text }
		for _, line in pairs(block.usedLines or {}) do
			if line.Text and line:IsShown() and line.Text:GetTop() then
				words[#words + 1] = line.Text
			end
		end
		table.sort(words, function(one, other)
			return (one:GetTop() or 0) > (other:GetTop() or 0)
		end)
		return words
	end
	function target.DrawIcon(art, lit, size)
		T.DrawPoi(block, art, lit, size)
	end
	function target.HideIcon(hidden)
		T.BorrowPoi(button, hidden)
	end
	function target.Ground()
		return F.GroundUnder(list, block)
	end
	function target.Beside()
		return block:GetChildren()
	end
	return target
end

local function Stop()
	if focus then
		focus:Stop()
		clock:Hide()
	end
end

-- After each layout of the list: the quest your arrow points to (0 for none, nil when the client won't say) and its row, if that is on the
-- list. Plays the effect on a quest that has just been focused.
function F.NoteFocus(host, field, list, id, row, loose, radius)
	if not id then
		return
	end
	local other = known ~= nil and known ~= id
	known = id
	if not other then
		return
	end
	Stop()
	local effect = Q.FocusEffect()
	if not effect or effect.maps and not Q.db.grouping or not row or id == 0 or GetTime() < quiet or Q.db.animSpeed == "off" or InCombatLockdown() or not field:IsVisible() then
		return
	end
	local player = players[field]
	if player then
		focus, clock = player.focus, player.clock
	else
		focus = F.NewFocus(field, host, host:GetFrameLevel() + OVER_WORDS)
		clock = CreateFrame("Frame", nil, field)
		players[field] = { focus = focus, clock = clock }
		clock:SetScript("OnUpdate", function(_, elapsed)
			focus:Step(min(elapsed, 0.1)) -- only the one that played last has its clock shown
			clock:SetShown(focus:Playing())
		end)
		clock:SetScript("OnHide", Stop) -- with the list
		clock:RegisterEvent("PLAYER_REGEN_DISABLED")
		clock:SetScript("OnEvent", Stop)
		F.FollowFocus(field)
	end
	focus:Play(effect, Target(row, list), loose, radius)
	clock:SetShown(focus:Playing())
end

-- Another module is on, or no list that is watched for it: whatever is focused once one is was not focused just then. The next
-- quest you click is, however soon.
function F.ForgetFocus()
	Stop()
	known = nil
end

-- As the list fades and folds with the frame: what is over the words isn't on its field.
function F.FollowFocus(field)
	local player = players[field]
	if player then
		for _, frame in ipairs(player.focus.above) do
			frame:SetAlpha(field:GetAlpha())
			frame:SetShown(field:IsShown())
		end
	end
end

local arrivals = CreateFrame("Frame")
arrivals:RegisterEvent("PLAYER_ENTERING_WORLD")
arrivals:SetScript("OnEvent", function()
	quiet = GetTime() + QUIET
end)

-- The tracker's own and what runs it, for the tests; nil until an effect was played.
function F.FocusPlayer()
	return focus, clock
end
