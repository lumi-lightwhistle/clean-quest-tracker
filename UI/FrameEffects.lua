-- Clean Quest Tracker: draws an effect behind the quests or in front of them (Core/Effects.lua lists them), and holds what
-- the ones on a focused quest are drawn with too (UI/FrameFocus.lua).
--
-- An effect is a function of time: it says where everything is at a moment, and a canvas puts it there. So nothing is kept from one
-- picture to the next, it runs at any frame rate, and it can be drawn at any moment for the settings window and the tests.
-- The art is Media\Fx* (tools/effects_art.py); some is the game's own, by its number. A canvas uses its textures again and only tells the
-- client what changed.
--
-- One frame of the tracker's runs it, and only while there is something to see: not while the list is rolled up or hidden, and not in
-- combat, where it fades out. With Animations off it holds still. They are plain textures, never secure frames.

local _, Q = ...
local F = Q.Frame
local min, max, floor, sin, cos, atan2, exp, abs, pi = math.min, math.max, math.floor, math.sin, math.cos, math.atan2, math.exp, math.abs, math.pi

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local TAU = 2 * pi

local function RGB(hex)
	return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end
local WHITE, BLACK = RGB("ffffff"), RGB("000000")

------------------------------------------------------------------------------------------------------------------------
-- Numbers. All of them are pure: the same in, the same out. (FrameFocus.lua uses them as F.Ease.)
------------------------------------------------------------------------------------------------------------------------
local function Clamp(x, low, high)
	low, high = low or 0, high or 1
	if x < low then
		x = low
	end
	return x > high and high or x
end

local function Mix(one, other, share)
	return one + (other - one) * share
end

-- 0 up to `low`, 1 from `high` on, and soft at both.
local function Smooth(x, low, high)
	low = low or 0
	x = (x - low) / ((high or 1) - low)
	return x <= 0 and 0 or x >= 1 and 1 or x * x * (3 - 2 * x)
end

-- Fast at first, then slower and slower: from 0 to 1.
local function Out(x)
	x = 1 - Clamp(x)
	return 1 - x * x * x
end

-- A number from 0 to 1 that looks like chance, the same for the same three.
local function Chance(a, b, c)
	local x = sin(a * 12.9898 + (b or 0) * 78.233 + (c or 0) * 37.719) * 43758.5453
	return x - floor(x)
end

-- Wanders between -1 and 1 as x goes on; each `path` goes its own way. It goes from one chance to the next, and most calls are between
-- the same two as the one before.
local between = {} -- [path] = { the whole number it was past, the chance there, the chance at the next }
local function Wander(x, path)
	local whole = floor(x)
	local part = x - whole
	local two = between[path]
	if not two then
		two = {}
		between[path] = two
	end
	if two[1] ~= whole then
		two[1], two[2], two[3] = whole, Chance(whole, path), Chance(whole + 1, path)
	end
	return (two[2] + (two[3] - two[2]) * part * part * part * (part * (part * 6 - 15) + 10)) * 2 - 1
end

F.Ease = { Clamp = Clamp, Mix = Mix, Smooth = Smooth, Out = Out, Chance = Chance, Wander = Wander, RGB = RGB }

------------------------------------------------------------------------------------------------------------------------
-- A canvas: what is drawn on one frame. x and y are units from its top-left corner, y down; `turn` is clockwise. Between Begin and
-- End everything is drawn again from nothing; what isn't drawn that time is hidden.
--
-- Turning and bending is done by moving a texture's four corners (SetVertexOffset, as the game's own curved lines are drawn), so what is
-- cut out of a sheet of frames stays cut out.
------------------------------------------------------------------------------------------------------------------------
local Canvas = {}
Canvas.__index = Canvas

function F.NewCanvas(frame)
	return setmetatable({ frame = frame, files = {}, pools = {}, masks = {}, made = {}, strength = 1 }, Canvas)
end

local function NewMask(frame, file, beyond)
	local mask = frame:CreateMaskTexture()
	beyond = beyond or "CLAMPTOBLACKADDITIVE"
	mask:SetTexture(file, beyond, beyond)
	return mask
end

function Canvas:Begin(strength)
	self.strength = strength or 1
	for _, pool in ipairs(self.pools) do
		pool.used = 0
	end
end

function Canvas:End()
	for _, pool in ipairs(self.pools) do
		for index = pool.used + 1, pool.shown do
			pool[index]:Hide()
		end
		pool.shown = pool.used
	end
end

function Canvas:Clear()
	self:Begin()
	self:End()
end

-- Everything on it shows through these masks (files of ours), at most two, or three where nothing has one of its own (Canvas.Own): a
-- texture takes three. radius: of the corners that FxCornerL and FxCornerR cut round.
function Canvas:SetMasks(files, radius)
	local masks = {}
	for index, file in ipairs(files) do
		local mask, corner = self.made[file], file:find("^FxCorner")
		if not mask then
			-- Past its picture a corner's goes on as it is at the edge; the others end there.
			mask = NewMask(self.frame, MEDIA .. file, corner and "CLAMP")
			if corner then
				mask:SetPoint(file == "FxCornerL" and "BOTTOMLEFT" or "BOTTOMRIGHT")
			else
				mask:SetAllPoints()
			end
			self.made[file] = mask
		end
		if corner then
			mask:SetSize(radius, radius)
		end
		masks[index] = mask
	end
	for _, pool in ipairs(self.pools) do
		for _, piece in ipairs(pool) do
			for _, mask in ipairs(self.masks) do
				piece:RemoveMaskTexture(mask)
			end
			if piece.own then -- the effect that is drawn next can need the room
				piece:RemoveMaskTexture(piece.own)
				piece.own = nil
			end
			for _, mask in ipairs(masks) do
				piece:AddMaskTexture(mask)
			end
		end
	end
	self.masks = masks
end

-- One piece of it shows through a mask of its own too, until the canvas gets other masks.
function Canvas.Own(piece, mask)
	if piece.own ~= mask then
		if piece.own then
			piece:RemoveMaskTexture(piece.own)
		end
		piece:AddMaskTexture(mask)
		piece.own = mask
	end
end

local function NewPiece(canvas, layer, file)
	-- 15 layers at most, the first at the back.
	local piece = canvas.frame:CreateTexture(nil, "ARTWORK", nil, layer - 8)
	if file == "white" then
		piece:SetColorTexture(1, 1, 1, 1)
	elseif type(file) == "number" then
		piece:SetTexture(file)
	elseif file:find("^Fx") then
		piece:SetTexture(MEDIA .. file)
	else
		piece:SetAtlas(file)
	end
	if piece.SetSnapToPixelGrid then -- it moves by less than a pixel at a time
		piece:SetSnapToPixelGrid(false)
		piece:SetTexelSnappingBias(0)
	end
	piece:SetPoint("TOPLEFT")
	piece:SetSize(1, 1) -- its corners are moved from there
	for _, mask in ipairs(canvas.masks) do
		piece:AddMaskTexture(mask)
	end
	piece.at = {}
	return piece
end

-- The textures with this picture on this layer. file: one of ours (Fx...), the number of one of the game's, one of its atlases, or
-- "white".
local function Pool(self, layer, file)
	local layers = self.files[file]
	if not layers then
		layers = {}
		self.files[file] = layers
	end
	local pool = layers[layer]
	if not pool then
		pool = { used = 0, shown = 0 }
		layers[layer] = pool
		self.pools[#self.pools + 1] = pool
	end
	return pool
end

-- The next one of them.
local function Next(self, pool, layer, file)
	local index = pool.used + 1
	pool.used = index
	local piece = pool[index]
	if not piece then
		piece = NewPiece(self, layer, file)
		pool[index] = piece
	end
	if index > pool.shown then
		pool.shown = index
		piece:Show()
	end
	return piece
end

-- Its corners: top left, top right, bottom left, bottom right.
local function Corners(piece, x1, y1, x2, y2, x3, y3, x4, y4)
	local at = piece.at
	-- UPPER_LEFT_VERTEX, LOWER_LEFT_VERTEX, UPPER_RIGHT_VERTEX, LOWER_RIGHT_VERTEX
	if at[1] ~= x1 or at[2] ~= y1 then
		at[1], at[2] = x1, y1
		piece:SetVertexOffset(1, x1, -y1)
	end
	if at[5] ~= x3 or at[6] ~= y3 then
		at[5], at[6] = x3, y3
		piece:SetVertexOffset(2, x3, 1 - y3)
	end
	if at[3] ~= x2 or at[4] ~= y2 then
		at[3], at[4] = x2, y2
		piece:SetVertexOffset(3, x2 - 1, -y2)
	end
	if at[7] ~= x4 or at[8] ~= y4 then
		at[7], at[8] = x4, y4
		piece:SetVertexOffset(4, x4 - 1, 1 - y4)
	end
end

-- light: it adds to what is under it.
local function Paint(piece, color, alpha, light)
	light = light or false
	if piece.light ~= light then
		piece.light = light
		piece:SetBlendMode(light and "ADD" or "BLEND")
	end
	alpha = alpha > 1 and 1 or alpha
	if piece.color ~= color or piece.alpha ~= alpha then
		piece.color, piece.alpha = color, alpha
		piece:SetVertexColor(color[1], color[2], color[3], alpha)
	end
end

-- What of its picture shows.
local function Cut(piece, u0, u1, v0, v1)
	if piece.u0 ~= u0 or piece.u1 ~= u1 or piece.v0 ~= v0 or piece.v1 ~= v1 then
		piece.u0, piece.u1, piece.v0, piece.v1 = u0, u1, v0, v1
		piece:SetTexCoord(u0, u1, v0, v1)
	end
end

local FAINT = 0.004 -- less than that isn't seen

-- A picture `w` by `h` with its middle at (x, y). Nil when it is too faint to draw.
function Canvas:Pic(layer, file, x, y, w, h, turn, color, alpha, light)
	alpha = alpha * self.strength
	if alpha < FAINT then
		return
	end
	local piece = Next(self, Pool(self, layer, file), layer, file)
	w, h = w / 2, h / 2
	if not turn or turn == 0 then
		Corners(piece, x - w, y - h, x + w, y - h, x - w, y + h, x + w, y + h)
	else
		local c, s = cos(turn), sin(turn)
		local wc, ws, hc, hs = w * c, w * s, h * c, h * s
		Corners(piece, x - wc + hs, y - ws - hc, x + wc + hs, y + ws - hc, x - wc - hs, y - ws + hc, x + wc - hs, y + ws + hc)
	end
	Paint(piece, color, alpha, light)
	return piece
end

-- The same with part of the picture: from (u0, v0) to (u1, v1), 0 to 1.
function Canvas:Part(layer, file, u0, u1, v0, v1, ...)
	local piece = self:Pic(layer, file, ...)
	if piece then
		Cut(piece, u0, u1, v0, v1)
	end
	return piece
end

-- A round light or shadow.
function Canvas:Spot(layer, color, alpha, x, y, across, down, light)
	return self:Pic(layer, "FxSoft", x, y, 2 * across, 2 * (down or across), nil, color, alpha, light)
end

-- One frame of a sheet, going over into the next as `at` goes on. film: { file, across = frames in a row, count, w, h = a frame's size
-- and top = where the first row is, in shares of the sheet }. What is in both frames stays as solid as in one: with light the two add up;
-- else the one that goes is as much of `alpha` as the one coming in over it leaves to be seen. Simply fading the one out as the other
-- fades in lets what is behind them through halfway, so many times a second that it flickers.
function Canvas:Film(layer, film, at, x, y, w, h, turn, color, alpha, light)
	local whole = floor(at)
	local part = Smooth(at - whole)
	local all = Clamp(alpha * self.strength)
	if all < FAINT then
		return
	end
	local comes = all * part
	local goes = light and all - comes or comes < 0.999 and (all - comes) / (1 - comes) or 0
	for step = 0, 1 do
		local index = (whole + step) % film.count
		local u, v = index % film.across * film.w, film.top + floor(index / film.across) * film.h
		self:Part(layer, film.file, u, u + film.w, v, v + film.h, x, y, w, h, turn, color, (step == 0 and goes or comes) / self.strength, light)
	end
end

-- One colour over a box that fades out towards its top, or with `down` towards its foot. alpha: how strong it is at the other end.
local RAMP = 0.5 / 64 -- half a dot of the picture: past that it goes round to its other end
function Canvas:Shade(layer, x, y, w, h, color, alpha, down, light)
	local from, to = down and 1 - RAMP or RAMP, down and RAMP or 1 - RAMP
	self:Part(layer, "FxRamp", 0, 1, from, to, x + w / 2, y + h / 2, w, h, nil, color, alpha, light)
end

-- Four corners of your own: top left, top right, bottom left, bottom right.
function Canvas:Quad(layer, file, color, alpha, light, x1, y1, x2, y2, x3, y3, x4, y4)
	alpha = alpha * self.strength
	if alpha < FAINT then
		return
	end
	local piece = Next(self, Pool(self, layer, file), layer, file)
	Corners(piece, x1, y1, x2, y2, x3, y3, x4, y4)
	Paint(piece, color, alpha, light)
	return piece
end

-- A line through points: `line` is { x, y, width, x, y, width ... }. Bend it after its points are set: that works out which way each
-- joint is cut, at the angle between its two sides, so nothing lies double. A line that stays as it is needs that only once.
local function Bend(line, points)
	local last = points - 1
	local bends = line.bends or {}
	line.bends, line.last = bends, last
	local ex, ey -- the way the piece before goes
	for index = 0, last do
		local dx, dy = ex, ey
		if index < last then
			local a = index * 3 + 1
			dx, dy = line[a + 3] - line[a], line[a + 4] - line[a + 1]
			local length = max(0.0001, (dx * dx + dy * dy) ^ 0.5)
			dx, dy = dx / length, dy / length
		end
		local x, y = dx, dy
		if index > 0 and index < last then
			local mx, my = dx + ex, dy + ey
			local length = (mx * mx + my * my) ^ 0.5
			if length > 0.5 then
				local far = min(1.6, 2 / length) / length
				x, y = mx * far, my * far
			end
		end
		bends[index * 2 + 1], bends[index * 2 + 2] = x, y
		ex, ey = dx, dy
	end
	return line
end
F.Bend = Bend

-- A place between two of its points: the place, and how far its two sides are from it across and down.
local function Between(line, at, thin)
	local index = min(line.last - 1, floor(at))
	local part = at - index
	local a, b = index * 3 + 1, index * 3 + 4
	local half = max(0.1, Mix(line[a + 2], line[b + 2], part) - thin)
	local dx, dy
	if part < 0.001 or part > 0.999 then
		local bends, whole = line.bends, part < 0.5 and index or index + 1
		dx, dy = bends[whole * 2 + 1], bends[whole * 2 + 2]
	else
		dx, dy = line[b] - line[a], line[b + 1] - line[a + 1]
		local length = max(0.0001, (dx * dx + dy * dy) ^ 0.5)
		dx, dy = dx / length, dy / length
	end
	return Mix(line[a], line[b], part), Mix(line[a + 1], line[b + 1], part), dy * half, dx * half
end

-- Draws a line that is bent. from, to: which part of it, 0 to 1. thin: how much narrower.
function Canvas:Line(layer, line, color, alpha, light, from, to, thin)
	local last = line.last
	from, to, thin = Clamp(from or 0) * last, Clamp(to or 1) * last, thin or 0
	alpha = alpha * self.strength
	if to <= from or alpha < FAINT then
		return
	end
	local pool, bends = Pool(self, layer, "FxStroke"), line.bends
	local px, py, pw, ph = Between(line, from, thin)
	for index = floor(from) + 1, math.ceil(to) do
		local x, y, w, h
		if index <= to then
			local a = index * 3 + 1
			local half = max(0.1, line[a + 2] - thin) -- the picture is twice as wide as the line
			x, y, w, h = line[a], line[a + 1], bends[index * 2 + 2] * half, bends[index * 2 + 1] * half
		else
			x, y, w, h = Between(line, to, thin)
		end
		if abs(x - px) + abs(y - py) > 0.001 then
			-- Across the picture is across the line: its left side the picture's left.
			local piece = Next(self, pool, layer, "FxStroke")
			Corners(piece, x + w, y - h, x - w, y + h, px + pw, py - ph, px - pw, py + ph)
			Paint(piece, color, alpha, light)
		end
		px, py, pw, ph = x, y, w, h
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The effects. Each: draw(stage, t, elapsed, share), and
--   start   the moment it begins at
--   still   the moment its picture in the settings shows, and the list while nothing may move; rest: another one there, or false for
--           nothing, where it is only passing
--   bed     it is on the ground of an open zone and needs that zone's map; map: it only adds to that
--   ownMap  it draws that map itself, so the list's own is hidden
--   build   makes what it needs besides the canvases, once, on `stage`; tie: draws its map copies for the zone it is on now
--
-- They were drawn for a list USUAL.w by USUAL.h; what stands at the right or at the foot stays there in any other.
-- A stage has two canvases, `low` and `top`, with the map copies between them (`maps`, a frame where the ground of the zone is); `kept`,
-- a table of the effect's own for what it works out only now and then; and Words(add), which calls `add` with each text on the list.
------------------------------------------------------------------------------------------------------------------------
local USUAL = { w = 313.6, h = 377.3 }
local EFFECTS = {}
F.EFFECTS = EFFECTS

-- Another copy of the zone's map on a frame of its own, as large as the ground. `copy`: F.NewZoneMap's.
local function MapCopy(stage, copy, mask)
	local frame = CreateFrame("Frame", nil, stage.maps)
	frame:SetAllPoints()
	if mask then
		copy.mask = NewMask(frame, mask)
	else
		copy.corners = stage.field.corners -- one with a mask of its own has no room for them
	end
	local map = F.NewZoneMap(frame, true, copy)
	stage.copies[#stage.copies + 1] = map
	return map
end

-- Adventurer ------------------------------------------------------------------------------------------------------------

-- The Eastern Kingdoms' own shores, with a map-maker's sea lines running out from them.
local SHORE, SHADE = RGB("e2ad66"), RGB("c98a45")
local SHORE_FADE = 212 -- fainter up to here from the left, where the words are

local function CoastLayer(stage, layer, file, u0, v0, share, color, alpha)
	-- In two pieces: one that comes in from the left, and the rest.
	local scale = max(stage.width / USUAL.w, stage.height / 377.8)
	local w, h, left = USUAL.w * scale, 377.8 * scale, stage.width - USUAL.w * scale
	local fade = SHORE_FADE * scale
	for piece = 1, 5 do
		local from, to = (piece - 1) / 4 * fade, piece / 4 * fade
		local part = 0.45 + 0.55 * (piece - 0.5) / 4
		if piece == 5 then
			from, to, part = fade, w, 1
		end
		stage.top:Part(layer, file, u0 + share * from / w, u0 + share * to / w, v0, v0 + share, left + (from + to) / 2, h / 2, to - from, h,
			nil, color, alpha * part)
	end
end

EFFECTS.coast = { start = 0, still = 3, draw = function(stage, t)
	CoastLayer(stage, 1, "FxCoastIn", 0, 0, 1, SHADE, 0.144)
	CoastLayer(stage, 2, "FxCoastA", 0, 0, 0.5, SHORE, 0.594)
	for index = 1, 7 do
		local wave = (0.5 + 0.5 * cos((t / 5.4 - (index - 1) * 0.128) * TAU)) ^ 2.2
		CoastLayer(stage, 2, index < 4 and "FxCoastA" or "FxCoastB", index % 2 * 0.5, floor(index % 4 / 2) * 0.5, 0.5, SHORE,
			0.9 * (0.05 + 0.68 * wave) * (1 - (index - 1) / 8.2))
	end
end }

-- A map's compass, let into the bottom corner: it turns as you do. Where the game doesn't say which way you face, it sways.
local INK = RGB("e8b979")
EFFECTS.compass = { start = 0, still = 1, draw = function(stage, t, elapsed)
	local facing = stage.live and GetPlayerFacing and GetPlayerFacing()
	if facing and not Q.Readable(facing) then
		facing = nil
	end
	local want = facing or 0.5 + 0.5 * sin(t * 0.21) + 0.22 * sin(t * 0.47 + 1)
	local turn = stage.compass or want
	if elapsed > 0 and stage.compass then
		-- The short way round, slowing down as it gets there.
		turn = turn + ((want - turn + pi) % TAU - pi) * (1 - exp(-elapsed * 1.6))
	end
	stage.compass = turn
	local radius = min(166.7, stage.width * 0.53)
	local x, y = stage.width - 3.3, stage.height - 3.3
	stage.top:Spot(1, BLACK, 0.22, x, y, radius * 1.2)
	stage.top:Pic(2, "FxCompass", x, y, radius * 2.09, radius * 2.09, turn, INK, 0.30)
end }

-- A gryphon's shadow crosses the map, like the flight masters' birds, and the sun is out while it does.
local GRYPHON = { file = "FxGryphon", across = 9, count = 36, w = 113 / 1024, h = 124 / 512, top = 0 }
local WING, SUNLIT, WARMTH = RGB("0a0603"), RGB("f0cd96"), RGB("96683a")
local SUNNY = { { 0, 0.5 }, { 0.62, 1 }, { 1, 1 } }
EFFECTS.gryphon = { start = 0.4, still = 4.1, rest = false, map = true, build = function(stage)
	stage.sunny = MapCopy(stage, { stops = SUNNY })
end, tie = function(stage, art, heading)
	stage.sunny:Draw(art, heading, 0.40, 0, SUNLIT, 0.52, stage.loose)
end, draw = function(stage, t, _, share)
	local round = floor(t / 11)
	local since = t - round * 11
	local sun = Smooth(since, 0, 1.7) * (1 - Smooth(since, 5.8, 8.4))
	stage.sunny.frame:SetAlpha(Clamp(sun * stage.strength * share))
	local w, h = stage.width, stage.height
	stage.low:Shade(1, 0, h * 0.33, w, h * 0.2, WARMTH, 0.24 * sun)
	stage.low:Shade(1, 0, h * 0.53, w, h * 0.47, WARMTH, 0.24 * sun, true)
	local along = (since - 0.5) / 6.4
	if along <= 0 or along >= 1 then
		return
	end
	-- Along a wide curve, from one side to the other, and back again the next time.
	local back = round % 2 == 1
	local down, up = (back and 0.17 or 0.58) + 0.12 * (Chance(round, 3) - 0.5), (back and 0.52 or 0.14) + 0.12 * (Chance(round, 4) - 0.5)
	local x0, x1, x2 = back and w + 104 or -104, w * 0.555, back and -104 or w + 104
	local y0, y2 = down * h, up * h
	local y1 = (y0 + y2) / 2 + (back and -50 or -22)
	local rest = 1 - along
	local dx, dy = rest * (x1 - x0) + along * (x2 - x1), rest * (y1 - y0) + along * (y2 - y1)
	stage.top:Film(1, GRYPHON, t * 24, rest * rest * x0 + 2 * along * rest * x1 + along * along * x2,
		rest * rest * y0 + 2 * along * rest * y1 + along * along * y2, 126.7, 139.1, math.atan2(dy, dx), WING, 0.80)
end }

-- A scout's glass rests on one place on the zone's map, then on the next.
local LOOKS = { { 0.81, 38 }, { 0.685, 94 }, { 0.84, 134 }, { 0.655, 45 }, { 0.855, 76 }, { 0.72, 148 } }
local GLASS, NEARER, BRASS_DARK = 41, 1.75, RGB("1a110a")
local ABOVE = 40 -- it may stand over the zone's heading, and sees that much of the map from above its foot
local BELOW = 14 -- and so far over what comes under the zone
EFFECTS.spyglass = { start = 0.4, still = 1.2, bed = true, build = function(stage)
	-- The map in it is a copy that is larger, and moves so that what the glass is on stays in its middle.
	local lens = CreateFrame("Frame", nil, stage.maps)
	lens:SetScale(NEARER)
	stage.lens, stage.lensMask = lens, NewMask(lens, CIRCLE)
	stage.lensMask:SetSize(2 * GLASS / NEARER, 2 * GLASS / NEARER)
	stage.nearer = F.NewZoneMap(lens, true, { stops = F.EVEN_MAP, mask = stage.lensMask, corners = stage.field.corners, whole = true, above = ABOVE })
end, tie = function(stage, art, heading)
	stage.lens:SetSize(stage.bed:GetWidth(), 270)
	stage.nearer:Draw(art, heading, 0.64, 0, WHITE, 0.46)
end, draw = function(stage, t, _, share)
	local index = floor(t / 3.6)
	local one, other = LOOKS[index % 6 + 1], LOOKS[(index + 1) % 6 + 1]
	local go = Smooth(t / 3.6 - index, 0.5, 1)
	-- There is no more map to look at below that, or no more of the zone's ground or the list to see it on.
	local lowest = min(stage.nearer:Depth() - GLASS / NEARER, max(20, min(stage.bed:GetHeight() + BELOW, stage.height - stage.bedTop) - GLASS))
	local x = Mix(one[1], other[1], go) * stage.width + 1.7 * Wander(t * 0.7, 1)
	local y = min(lowest, Mix(one[2], other[2], go) - 14 * sin(pi * go) + 1.7 * Wander(t * 0.7, 2))
	stage.lensMask:ClearAllPoints()
	stage.lensMask:SetPoint("CENTER", stage.maps, "TOPLEFT", x / NEARER, -y / NEARER)
	stage.lens:ClearAllPoints()
	stage.lens:SetPoint("TOPLEFT", stage.maps, "TOPLEFT", x / NEARER - x, y + ABOVE - y / NEARER)
	stage.lens:SetAlpha(Clamp(stage.strength * share))
	-- The canvases are the whole list's; the glass is where the zone is.
	y = y + stage.bedTop
	local disc = stage.low:Pic(1, "FxDisc", x, y, 2 * GLASS, 2 * GLASS, nil, BRASS_DARK, 1)
	if disc then
		stage.top:Pic(1, "FxGlass", x, y, 2 * 1.42 * GLASS, 2 * 1.42 * GLASS, nil, WHITE, 1)
	end
end }

-- Blank land fills in, a place at a time, like walking into a new zone.
local PLACES = { { 0.80, 47, 106 }, { 0.50, 66, 100 }, { 0.695, 111, 111 }, { 0.605, 33, 97 }, { 0.855, 94, 106 }, { 0.41, 111, 94 } }
local RIM = RGB("ffcf7a")
local BLOTS, RIMS = { "FxBlot1", "FxBlot2", "FxBlot3" }, { "FxRim1", "FxRim2", "FxRim3" }
EFFECTS.undiscovered = { start = 0, still = 5, bed = true, ownMap = true, build = function(stage)
	stage.usual, stage.blank = MapCopy(stage, {}), MapCopy(stage, { bare = true })
	stage.places = {}
	for index = 1, 3 do
		stage.places[index] = { map = MapCopy(stage, {}, MEDIA .. BLOTS[index]), rim = RIMS[index] }
	end
	-- Their edges end where the zone's ground does.
	local clip = CreateFrame("Frame", nil, stage.maps)
	clip:SetAllPoints()
	clip:SetClipsChildren(true)
	local frame = CreateFrame("Frame", nil, clip)
	frame:SetAllPoints()
	stage.rims = F.NewCanvas(frame)
end, tie = function(stage, art, heading)
	local strength = Q.MapStrength("questMap")
	stage.usual:Draw(art, heading, strength, 0.25, WHITE, 0.44, stage.loose)
	strength = max(0.27, strength)
	stage.blank:Draw(art, heading, strength, 0.25, WHITE, 0.44, stage.loose)
	for _, place in ipairs(stage.places) do
		place.map:Draw(art, heading, Clamp(strength + 0.25), 0, WHITE, 0.47, stage.loose)
	end
end, draw = function(stage, t, _, share)
	stage.usual.frame:SetAlpha(1 - share)
	stage.blank.frame:SetAlpha(share)
	local lowest = stage.blank:Depth() - 24
	stage.rims:Begin(stage.strength * share)
	for index, place in ipairs(stage.places) do
		local at = t + (index - 1) * 14 / 3
		local round = floor(at / 14)
		local since = at - round * 14
		local spot = PLACES[(round * 3 + (index - 1) * 2 + round % 2) % 6 + 1]
		local grown = Mix(0.12, 1, 1 - (1 - Clamp(since / 3.6)) ^ 2.6)
		local shown = Smooth(since, 0, 0.5) * (1 - Smooth(since, 8.6, 12.6))
		local x, y, size, mask = spot[1] * stage.width, min(lowest, spot[2]), 2 * spot[3] * grown, place.map.mask
		mask:ClearAllPoints()
		mask:SetPoint("CENTER", stage.maps, "TOPLEFT", x, -y)
		mask:SetSize(size, size)
		place.map.frame:SetAlpha(Clamp(shown * stage.strength * share))
		stage.rims:Pic(1, place.rim, x, y, size, size, nil, RIM, 0.26 * shown * (1 - Smooth(since, 1.9, 4.2)), true)
	end
	stage.rims:End()
end }

-- Thunder Bluff ---------------------------------------------------------------------------------------------------------

-- The hide sails of one of Thunder Bluff's windmills.
EFFECTS.windmill = { start = 0, still = 1, fromLeft = true, draw = function(stage, t)
	local x, y, turn = stage.width - 53.2, stage.height - 108.3, t * TAU / 34
	stage.top:Pic(1, "FxMillShade", x + 4.4, y + 6.7, 339, 339, turn, BLACK, 0.42)
	stage.top:Pic(2, "FxMill", x, y, 339, 339, turn, WHITE, 0.56)
end }

-- A tauren eagle kite in a high wind.
local STRING = RGB("cfe4d8")
local function KiteAt(t)
	return 45.6 * sin(t * 0.52 + 0.6) * cos(t * 0.19) + 8.9 * Wander(t * 0.9, 4), 86.7 + 24.4 * sin(t * 1.04 + 1.2) + 16.7 * Wander(t * 0.36, 5)
end
EFFECTS.kite = { start = 0, still = 0.6, draw = function(stage, t)
	local x, y = KiteAt(t)
	local ax, ay = KiteAt(t - 0.12)
	local bx, by = KiteAt(t + 0.12)
	local vx, vy = (bx - ax) / 0.24, (by - ay) / 0.24
	x, y = x + stage.width - 83.2, y * min(1, stage.height / 170) -- a short list has less sky
	local turn = Clamp(vx * 0.0171 + 0.10 * Wander(t * 1.3, 7), -0.6, 0.6)
	local pull = Clamp(1 - vy * 0.0072, 0.8, 1.14)
	local flap = 1 + 0.018 * sin(t * 9) + 0.02 * Wander(t * 3, 8)
	local w, h = 121.8 * flap, 60.9 * pull
	-- Its line runs down to the corner, and hangs a little.
	local ex, ey, sag = stage.width - 10, stage.height + 2.2, 12.2 + vy * 0.25
	local ox, oy = x - sin(turn) * 1.1, y + 2.2
	local line = stage.line or {}
	stage.line = line
	local bend1, down1 = Mix(ox, ex, 0.15) - sag * 0.5, Mix(oy, ey, 0.4)
	local bend2, down2 = Mix(ox, ex, 0.55) - sag, Mix(oy, ey, 0.75) + sag * 0.4
	for step = 0, 16 do
		local u = step / 16
		local a, b, c, d = (1 - u) ^ 3, 3 * u * (1 - u) ^ 2, 3 * u * u * (1 - u), u ^ 3
		line[step * 3 + 1], line[step * 3 + 2], line[step * 3 + 3] = a * ox + b * bend1 + c * bend2 + d * ex, a * oy + b * down1 + c * down2 + d * ey, 0.7
	end
	stage.top:Line(1, Bend(line, 17), STRING, 0.5)
	-- It hangs from a little above its middle.
	local mx, my = x - sin(turn) * h * 0.073, y + cos(turn) * h * 0.073
	stage.top:Part(2, "FxKite", 0, 1, 0.5, 1, mx + 5, my + 7.8, w, h, turn, BLACK, 0.42)
	stage.top:Part(3, "FxKite", 0, 1, 0, 0.5, mx, my, w, h, turn, WHITE, 0.84)
end }

-- Kodos cross the plains: the tauren's most sacred animal. { with a pack, how far behind the first, how large }
local KODO = { file = "FxKodo", across = 7, count = 30, w = 145 / 1024, h = 90 / 1024, top = 0 }
local PACK = { file = "FxKodo", across = 7, count = 30, w = 145 / 1024, h = 108 / 1024, top = 450 / 1024 }
local HERD = { { true, 0, 0.84 }, { false, 105.6, 0.74 }, { false, 187.8, 0.42 }, { false, 280.6, 0.80 }, { true, 388.9, 0.78 } }
local HIDE, DUST, HAZE = RGB("23403f"), RGB("96c8b0"), RGB("608c7a")
EFFECTS.kodo = { start = 2, still = 14, rest = false, draw = function(stage, t)
	local w, h = stage.width, stage.height
	local round = (w + 566) / 18.3
	local since = t % round
	local near = Smooth(since, 1, 5) * (1 - Smooth(since, round - 10, round - 4))
	stage.low:Shade(1, 0, h - 83, w, 83, DUST, 0.27 * near)
	for index, beast in ipairs(HERD) do
		local size, film = beast[3], beast[1] and PACK or KODO
		local x = since * 18.3 - 16.7 - beast[2]
		if x > -133 and x < w + 128 then
			-- Its feet keep step with the ground.
			local step = (since / 1.467 * 0.66 / size + Chance(index, 3)) * 30
			local tall = beast[1] and 86.7 or 72.2
			local foot = beast[1] and 83.3 or 68.9
			stage.top:Film(index, film, step, x - 19.4 * size, h - 0.6 + (tall / 2 - foot) * size, 116.7 * size, tall * size, nil, HIDE, 1)
		end
	end
	stage.top:Shade(7, 0, h - 14.4, w, 14.4, HAZE, 0.30 * near)
end }

-- Wind runs through Mulgore's own grass: the game's own tufts. { file, u0, u1, v0, v1, width / height }
local TUFTS = {
	{ 1063593, 0, 165 / 512, 190 / 512, 1, 165 / 322 }, { 1063593, 160 / 512, 340 / 512, 258 / 512, 1, 180 / 254 },
	{ 1708361, 0, 136 / 256, 0, 1, 136 / 256 }, { 1708361, 146 / 256, 242 / 256, 0, 1, 96 / 256 },
}
local BLADES = 3 -- pieces of a tuft, one over the other
local FAR, NEAR = RGB("6f9c86"), RGB("c2d68c")
-- Gusts run across, each followed by a flutter. Which are on their way at a moment, once for all the tufts.
local gusts = { {}, {}, {}, {} } -- { its middle, how far it reaches, how hard it blows }
local function Blow(t)
	for back = -1, 2 do
		local index = floor(t / 5.2) - back
		local since = t - index * 5.2 - Chance(index, 51) * 1.4
		local gust = gusts[back + 2]
		gust[1], gust[2], gust[3] = -89 + since * (117 + 50 * Chance(index, 52)), 67 + 44 * Chance(index, 53), 0.5 + 0.5 * Chance(index, 54)
	end
end
-- How hard the wind blows at x.
local function Gust(x)
	local blow = 0
	for index = 1, 4 do
		local gust = gusts[index]
		local d = (x - gust[1]) / gust[2]
		if d > -5 and d < 3 then
			local after = d + 1.5
			blow = blow + gust[3] * exp(-d * d) + 0.22 * exp(-after * after) * sin(d * 5)
		end
	end
	return blow
end
-- Where the tufts stand in a frame `w` wide and how tall they are, which the wind doesn't change.
local function Plant(tufts, w, low, thin)
	tufts.w, tufts.low, tufts.thin, tufts.count = w, low, thin, min(80, floor(46 * w / USUAL.w + 0.5))
	for index = 0, tufts.count - 1 do
		local tuft, near = tufts[index] or {}, index % 2 == 1
		tufts[index] = tuft
		tuft.art = TUFTS[floor(Chance(index, 61) * 4) + 1]
		tuft.x = -4.4 + (index + 0.5 + 0.7 * (Chance(index, 62) - 0.5)) / tufts.count * (w + 8.9)
		tuft.tall = low * (near and 55.6 or 78.9) * (0.72 + 0.5 * Chance(index, 63)) * (0.72 + 0.34 * Smooth(tuft.x, 50, w - 50))
		tuft.half = tuft.tall * tuft.art[6] / 2
		tuft.flutter = tuft.x * 0.054 + Chance(index, 64) * 6
		tuft.layer, tuft.color, tuft.alpha = near and 2 or 1, near and NEAR or FAR, thin * (near and 0.85 or 0.6)
	end
end
local LEANS = {} -- how far each piece of a tuft leans, for its top
for blade = 1, BLADES do
	LEANS[blade] = (blade / BLADES) ^ 1.75
end
for _, art in ipairs(TUFTS) do
	art.cuts = {} -- where its picture is cut, from the foot up
	for blade = 0, BLADES do
		art.cuts[blade] = Mix(art[5], art[4], blade / BLADES)
	end
end
EFFECTS.grass = { start = 0, still = 3, draw = function(stage, t)
	local foot = stage.height + 3.3
	-- In front it covers the last words, which still read through it. With nothing round the list those stand higher.
	local low, thin = stage.front and not stage.loose and 0.8 or 1, stage.front and 0.75 or 1
	local tufts = stage.tufts or {}
	stage.tufts = tufts
	if tufts.w ~= stage.width or tufts.low ~= low or tufts.thin ~= thin then
		Plant(tufts, stage.width, low, thin)
	end
	Blow(t)
	local canvas = stage.top
	for index = 0, tufts.count - 1 do
		local tuft = tufts[index]
		local art, x, tall = tuft.art, tuft.x, tuft.tall
		local cuts, left, right = art.cuts, x - tuft.half, x + tuft.half
		local bend = (0.10 + 0.85 * Gust(x) + 0.055 * sin(t * 2.1 + tuft.flutter)) * tall * 0.62
		local lower = 0.10 * abs(bend) -- a bent one is lower
		local before, under = 0, foot
		for blade = 1, BLADES do
			local up = blade / BLADES
			local lean = bend * LEANS[blade]
			local over = foot - up * tall + lower * up * up
			local piece = canvas:Quad(tuft.layer, art[1], tuft.color, tuft.alpha, false,
				left + lean, over, right + lean, over, left + before, under, right + before, under)
			if piece then
				Cut(piece, art[2], art[3], cuts[blade], cuts[blade - 1])
			end
			before, under = lean, over
		end
	end
end }

-- Smoke from the pipe that tauren share when they talk peace: four strands that wind round each other.
local SMOKE, RISES = RGB("d6e8e2"), 34
-- What stays the same at each step up a strand: how far up it is, how far it swings, where in its swings and its twist it is, how wide it
-- is and how much of it there is.
local STRANDS = {}
for strand = 0, 3 do
	local puffs, phase = {}, strand * 0.8
	STRANDS[strand + 1] = puffs
	for step = 0, RISES do
		local s = step / RISES
		local m, wide = s - 0.5 / RISES, (1.45 + 34.4 * s ^ 1.1) / 2
		puffs[step] = { s, 30 * s ^ 1.25 + 2.2 * s, s * 7.2 + phase * 0.55 * s, s * 7.2 * 1.73 + 1.1 + phase * s, s * 5.1 + phase * (0.5 + s * 1.6),
			0.16 * wide, 0.84 * wide, step > 0 and 0.224 * (1 - m) ^ 0.75 * Smooth(m, 0, 0.03) or 0 }
	end
end
EFFECTS.pipe = { start = 0, still = 8, draw = function(stage, t)
	local foot, head = stage.height + 4.4, 8.9
	local from = stage.width * (stage.front and 0.56 or 0.788) -- in front it drifts over the words, behind them it is beside them
	local canvas, swing, sway, twist, drift = stage.top, t * 0.62, t * 0.62 * 1.73, t * 0.47, t * 0.22
	local strength = canvas.strength
	for strand, puffs in ipairs(STRANDS) do
		local pool = Pool(canvas, strand, "FxStrand")
		local left, right, wide, y
		for step = 0, RISES do
			local puff = puffs[step]
			local s, reach = puff[1], puff[2]
			local x = from - 18.9 * s + reach * (sin(puff[3] - swing) + 0.55 * sin(puff[4] - sway)) + 10 * s * Wander(s * 3 - drift, 10 + strand)
			local w = puff[6] + puff[7] * abs(sin(puff[5] - twist))
			local l, r, up = x - w, x + w, foot - (foot - head) * s
			if step > 0 then
				local thin = 1.75 / (0.35 + (w + wide) * 0.0936)
				local alpha = (thin > 1 and 1 or thin) * puff[8] * strength
				if alpha >= FAINT then
					local piece = Next(canvas, pool, strand, "FxStrand")
					Corners(piece, l, up, r, up, left, y, right, y)
					Paint(piece, SMOKE, alpha)
				end
			end
			left, right, wide, y = l, r, w, up
		end
	end
end }

-- A storm far off, behind the clouds.
local CLOUD, DARK, LIT, FLASH, SKY, UNDER = RGB("8fb7bd"), RGB("05090b"), RGB("d8ecff"), RGB("96c4ff"), RGB("a9ccff"), RGB("081013")
EFFECTS.thunder = { start = 0, still = 6, rest = 0, build = function(stage)
	stage.stormMask = NewMask(stage.top.frame, MEDIA .. "FxSoft")
	stage.stormMask:SetSize(255.6, 166.7)
end, draw = function(stage, t)
	local wide = stage.width / USUAL.w
	local one, other = -50 * wide + 6.7 * sin(t * 0.044), -61 * wide - 6.7 * sin(t * 0.0374)
	local function Bank(canvas, layer, index, color, alpha, light)
		local x, w, y, h = index == 0 and one or other, (index == 0 and 422 or 439) * wide, index == 0 and -11 or 3.3, index == 0 and 183 or 167
		return canvas:Part(layer, "FxClouds", 0, 1, index * 0.5, index * 0.5 + 222 / 512, x + w / 2, y + h / 2, w, h, nil, color, alpha, light)
	end
	Bank(stage.low, 1, 0, CLOUD, 0.24)
	Bank(stage.low, 2, 1, DARK, 0.55)
	local index = floor((t - 0.35) / 4.4)
	local since = t - index * 4.4 - 0.35 - Chance(index, 71) * 1.2
	if index < 0 or since < 0 or since > 2.2 then
		return
	end
	-- Three flashes, the last the brightest, each gone sooner than it came.
	local bright = 0
	for _, flash in ipairs({ { 0, 0.66, 5.2 }, { 0.40, 0.45, 7 }, { 0.86, 0.9, 2.6 } }) do
		if since > flash[1] then
			bright = bright + flash[2] * Smooth(since, flash[1], flash[1] + 0.10) * exp(-(since - flash[1]) * flash[3])
		end
	end
	local x, y = 50 + Chance(index, 72) * (stage.width - 83), 24.4 + 25.6 * Chance(index, 73)
	stage.stormMask:ClearAllPoints()
	stage.stormMask:SetPoint("CENTER", stage.top.frame, "TOPLEFT", x, -y)
	local lit = Bank(stage.top, 1, 0, LIT, 0.62 * bright, true)
	if lit then
		stage.top.Own(lit, stage.stormMask)
	end
	stage.top:Spot(2, FLASH, 0.30 * bright, x, y, 139, 94, true)
	stage.top:Pic(2, "white", stage.width / 2, stage.height / 2, stage.width, stage.height, nil, SKY, 0.055 * bright, true)
	Bank(stage.top, 3, 1, UNDER, 0.62 * min(1, bright * 1.3))
end }

-- Darnassus -------------------------------------------------------------------------------------------------------------
local WELL, WELL_LIGHT, VIOLET = RGB("7ff0e6"), RGB("d8fffa"), RGB("8a5ad8")
local WISP, BOUGH = 1063509, 1063512 -- the game's own, by number: from the night elves' scene on the character screen

-- Without the colours it has a picture takes ours whole.
local function Grey(piece, on)
	if piece and piece.greyed ~= on then
		piece.greyed = on
		piece:SetDesaturated(on)
	end
end
F.Grey = Grey

-- A piece of a light's tail, from one place it was at to the next. It is as long as the way between them, so the tail is one streak
-- however fast the light goes. wide: half of it across.
local function Streak(canvas, layer, x1, y1, x2, y2, wide, color, alpha)
	local dx, dy = x2 - x1, y2 - y1
	local long = (dx * dx + dy * dy) ^ 0.5
	local c, s = 1, 0
	if long > 0.1 then
		c, s = dx / long, dy / long
	end
	local x, y, half = (x1 + x2) / 2, (y1 + y2) / 2, wide + 0.75 * long
	local wc, ws, hc, hs = half * c, half * s, wide * c, wide * s
	canvas:Quad(layer, "FxSoft", color, alpha, true, x - wc + hs, y - ws - hc, x + wc + hs, y + ws - hc, x - wc - hs, y - ws + hc, x + wc - hs, y + ws + hc)
end
-- The colours of such a tail, from the light to its end.
local TAIL = {}
for step = 0, 10 do
	local u = Smooth(step / 10, 0.25, 0.75)
	TAIL[step] = { Mix(WELL[1], VIOLET[1], u), Mix(WELL[2], VIOLET[2], u), Mix(WELL[3], VIOLET[3], u) }
end
F.Streak, F.TAIL = Streak, TAIL

-- A wisp that wanders: in loose curves over the right half, and once a visit something catches its eye: it sprints in among the words,
-- small, and comes back in no hurry. It is led by points it heads for (a cubic B-spline through them), each on from the last in the way it
-- is going, turning a little. It knows where the words are: its points keep clear of them, and it drifts round them.
local VISIT, LEG, LEGS = 16, 1.22, 14 -- seconds from one visit to the next, and from one point to the next; and how many points
local RUSH, RUSH_LONG = 2.5, 1.1 -- the sprint: so many points further in so many seconds
local ROWS = 8 -- how far apart the heights are at which it is worked out how far the words reach

-- { top, foot, right } of each of the words on the list, in units from its top left.
local function WordsOn(stage)
	local list = {}
	local left, top = stage.field:GetLeft(), stage.field:GetTop()
	if stage.Words and left and top then
		stage.Words(function(text)
			local x, y, foot = text:GetLeft(), text:GetTop(), text:GetBottom()
			if x and y and foot and text:IsVisible() then
				list[#list + 1] = { top - y, top - foot, x - left + min(text:GetWidth(), text:GetStringWidth()) }
			end
		end)
	end
	return list
end

-- Clear of the words: past the end of a short line, above or below a long one.
local function Clear(words, w, x, y)
	for _, line in ipairs(words) do
		if y > line[1] - 9 and y < line[2] + 9 then
			if line[3] + 24 < 0.88 * w then
				x = max(x, line[3] + 24)
			else
				x = max(x, 0.86 * w)
				y = y < (line[1] + line[2]) / 2 and line[1] - 12 or line[2] + 12
			end
		end
	end
	return x, y
end

-- How far it is from one way to another, the short way round.
local function Turned(from, to)
	return (to - from + pi) % TAU - pi
end

-- The way it goes on one visit, worked out as it sets out.
local function Route(stage, visit, w, h)
	local words = WordsOn(stage)
	local dart = 4 + floor((LEGS - 11) * Chance(visit, 1, 72)) -- the point it sprints from
	local xs, ys = {}, {}
	local x, y = 0.86 * w, (0.15 + 0.70 * Chance(visit, 2, 71)) * h
	local heading = pi + 1.6 * (Chance(visit, 3, 71) - 0.5)
	local k, aim = -1, nil
	while k <= LEGS + 3 do
		if k == dart then
			-- It hangs back a little, swoops in and is out again at another height.
			local down = y < 0.36 * h or y < 0.64 * h and Chance(visit, dart, 77) < 0.5
			local side, deep = down and h or -h, (0.25 + 0.16 * Chance(visit, dart, 76)) * w
			local from, bow = y, 0.8 + 0.35 * Chance(visit, dart, 78)
			x = max(0.66 * w, x)
			for _, place in ipairs({ { x, 0 }, { x + 0.04 * w, -0.012 }, { deep + 0.10 * w, 0.07 }, { deep, 0.18 }, { 0.74 * w, 0.30 }, { 0.84 * w, 0.33 } }) do
				xs[k], ys[k] = place[1], Clamp(from + place[2] * bow * side, 0.05 * h, 0.95 * h)
				k = k + 1
			end
			x, y = xs[k - 1], ys[k - 1]
			heading, aim = side > 0 and 0.5 or -0.5, nil
		else
			xs[k], ys[k] = Clear(words, w, x, y)
			k = k + 1
		end
		-- It is always on its way to somewhere else on the right, never straight there: so it roams, and never knots up in one place.
		if not aim or k >= aim[3] then
			local across, tall = (0.60 + 0.35 * Chance(visit, k, 79)) * w, (0.30 + 0.32 * Chance(visit, k, 80)) * h
			local below = y < 0.42 * h or y < 0.60 * h and Chance(visit, k, 81) < 0.5
			aim = { across, Clamp(y + (below and tall or -tall), 0.08 * h, 0.92 * h), k + 3 }
		end
		heading = heading + 0.45 * Turned(heading, atan2(aim[2] - y, aim[1] - x)) + 1.9 * (Chance(visit, k, 74) - 0.5)
		local go = min(36 + 42 * Chance(visit, k, 73), 0.5 * h)
		local nx, ny = x + go * cos(heading), y + go * sin(heading)
		if nx < 0.57 * w or nx > 0.965 * w or ny < 0.07 * h or ny > 0.94 * h then -- near a side it turns in
			heading = heading + Turned(heading, atan2(0.5 * h - y, 0.77 * w - x)) * (0.55 + 0.35 * Chance(visit, k, 75))
			nx, ny = x + go * cos(heading), y + go * sin(heading)
		end
		x, y = Clamp(nx, 0.57 * w, 0.965 * w), Clamp(ny, 0.07 * h, 0.94 * h)
	end
	for index = -1, LEGS + 6 do
		if index <= 0 or index >= LEGS then -- it comes and goes past the right side
			xs[index], ys[index] = 1.20 * w, ys[index] or y
		end
	end
	-- How far right it has to be to clear the words, all the way down.
	local edge = {}
	for index = 0, floor(h / ROWS) + 2 do
		local need = 0
		for _, line in ipairs(words) do
			local away = max(0, line[1] - index * ROWS, index * ROWS - line[2])
			need = max(need, min(line[3] + 20, 0.965 * w) - 90 * Smooth(away, 4, 84))
		end
		edge[index] = need
	end
	return { visit = visit, w = w, h = h, rush = (dart + 0.85) * LEG, xs = xs, ys = ys, edge = edge }
end

-- Where it is `since` seconds into a visit, and how much of its sprint is on, 0 to 1; nil once it is gone.
local function OnRoute(route, since)
	local rush = since - route.rush
	local at = since / LEG + RUSH * Smooth(rush, 0, RUSH_LONG)
	if at >= LEGS then
		return nil
	end
	local k = floor(at)
	local f = at - k
	local g, ff, xs, ys = 1 - f, f * f, route.xs, route.ys
	local a, b, c, d = g * g * g / 6, (3 * ff * f - 6 * ff + 4) / 6, (3 * ff - 3 * ff * f + 3 * f + 1) / 6, ff * f / 6
	local x = a * xs[k - 1] + b * xs[k] + c * xs[k + 1] + d * xs[k + 2] + 3 * Wander(since * 1.3, 33)
	local y = a * ys[k - 1] + b * ys[k] + c * ys[k + 1] + d * ys[k + 2] + 4 * Wander(since * 1.1, 34)
	local row = Clamp(y / ROWS, 0, floor(route.h / ROWS) + 1)
	local above = floor(row)
	local over = x - Mix(route.edge[above], route.edge[above + 1], row - above)
	local round, small = ((over * over + 220) ^ 0.5 - over) / 2, 0
	if rush > 0 and rush < 1.3 then
		round = round * (1 - Smooth(rush, 0, 0.30) * (1 - Smooth(rush, 0.75, 1.30)))
		small = Smooth(rush, 0.12, 0.40) * (1 - Smooth(rush, 0.66, 1.06))
	end
	return x + round, y, small
end

-- Its tail is the last places it was at, one every GAP seconds: so there is one more to work out each time, and not all of them a frame.
local GAP, PLACES = 0.05, 19
EFFECTS.wisp = { start = 0.6, still = 7.4, rest = false, draw = function(stage, t)
	local low, top, w, h, kept = stage.low, stage.top, stage.width, stage.height, stage.kept
	local visit = floor(t / VISIT)
	local since, route = t - visit * VISIT, kept.route
	if not route or route.visit ~= visit or h > 1.5 * route.h then
		route = Route(stage, visit, w, h)
		kept.route, kept.last, kept.xs, kept.ys, kept.small = route, -1, {}, {}, {}
	end
	local x, y, zip = OnRoute(route, since)
	if not x then
		return
	end
	local xs, ys, small, last = kept.xs, kept.ys, kept.small, floor(since / GAP)
	for place = max(last < kept.last and 0 or kept.last + 1, last - PLACES, 0), last do
		local index = place % (PLACES + 1)
		xs[index], ys[index], small[index] = OnRoute(route, place * GAP)
	end
	kept.last = last
	-- The list can have changed its size since it set out.
	local wide, tall = w / route.w, h / route.h
	local lx, ly
	for place = max(0, last - PLACES), last + 1 do
		local index = place % (PLACES + 1)
		local px, py, less, share = xs[index], ys[index], small[index], 1
		local age = max(0, (since - place * GAP) / (PLACES * GAP)) -- rounding can have it just under 0
		if place > last then -- up to where it is now; it comes in as it gets longer
			px, py, less, share, age = x, y, zip, since / GAP - last, 0
		end
		px, py = px * wide, py * tall
		if lx and age < 1 then
			Streak(top, 1, lx, ly, px, py, (10 - 7.5 * age) * (1 - 0.58 * less), TAIL[floor(age * 10)], 0.26 * share * (1 - age) * (1 - 0.4 * less))
		end
		lx, ly = px, py
	end
	-- Only the sprint changes its size and its light.
	x, y = x * wide, y * tall
	local size, clear, glow = 1 - 0.58 * zip, 1 - 0.25 * zip, 1 - 0.65 * zip
	local round = glow * (1 - Smooth(x, w, 1.12 * w)) -- its light goes further than it does: gone before it is
	low:Spot(1, WELL, 0.12 * round, x, y, 66 * size, nil, true)
	low:Spot(1, VIOLET, 0.36 * round, x, y, 112 * (1 - 0.3 * zip), nil, true)
	local beat = (1 + 0.10 * sin(t * 5.1)) * size
	top:Spot(2, WELL, 0.50 * glow, x, y, 14 * beat, nil, true)
	top:Pic(3, WISP, x, y, 27 * beat, 27 * beat, t * 0.8, WELL, 0.8 * clear, true)
	top:Spot(4, WELL_LIGHT, 0.95 * clear, x, y, 4.6 * size, nil, true)
end }

-- The ponds of the Temple Gardens: fish glide by under the words, and the water rings where one comes up.
local POND, POND_LIT, PAD_TINT, NECTAR = RGB("0f4a52"), RGB("9fe4dc"), RGB("c4d2bc"), RGB("ffc24a")
-- How a fish looks from deep down, where the words are, to near the top.
local DEPTHS = {}
for depth = 0, 10 do
	local u = depth / 10
	DEPTHS[depth] = { Mix(0.16, 0.80, u), Mix(0.24, 0.86, u), Mix(0.27, 0.84, u) }
end
-- Each: how long it takes to come in, turn and go, how big it is and how fast it swims. Every other one is pale, and goes deeper.
local SHOAL = {}
for fish = 1, 5 do
	local pale = fish % 2 == 0
	SHOAL[fish] = { long = 19 + 3 * fish, from = fish * 0.37, size = 46 + 16 * Chance(fish, 71), beats = 9 + 2 * Chance(fish, 73), deep = pale and 0.66 or 1,
		film = { file = "FxKoi", across = 8, count = 12, w = 128 / 1024, h = 48 / 256, top = pale and 0 or 96 / 256 } }
end
local PADS = { { 30, -26, 74, 0.4 }, { 84, -6, 50, 2.2 }, { 2, -78, 46, 4.0 } } -- from the right, from the foot, wide, turned
local DROP = 4.7 -- seconds from one ring on the water to the next
EFFECTS.pond = { start = 6, still = 9, draw = function(stage, t)
	local low, top, w, h = stage.low, stage.top, stage.width, stage.height
	low:Shade(1, 0, h * 0.25, w, h * 0.75, POND, 0.50)
	low:Spot(2, POND_LIT, 0.10 + 0.02 * sin(t * 0.6), w - 50, h - 50, 190, 150, true)
	for index, fish in ipairs(SHOAL) do
		local at = t / fish.long + fish.from
		local turn, size = floor(at), fish.size
		local u = at - turn -- how far along its way it is
		local way = (turn + index) % 2 == 0 and 1 or -1
		local reach, half = size + w * (0.28 + 0.20 * Chance(index + turn * 5, 72)), way * (h * 0.13 + 14)
		-- In from the right, round in a wide turn before it is under the words, and out again.
		local c, s = cos(pi * u), sin(pi * u)
		local x = w + size * 0.6 - reach * s + 5 * sin(14 * u + index)
		local y = h * (0.18 + 0.64 * ((index * 0.382 + turn * 0.618) % 1)) + half * (1 - c) - way * h * 0.13 + 6 * sin(11 * u + index)
		-- It looks where it goes; its picture looks left.
		local angle = atan2(half * pi * s + 66 * cos(11 * u + index), 70 * cos(14 * u + index) - reach * pi * c) + pi
		local up = 0.5 + 0.5 * sin(t * 0.35 + index * 1.9) -- how near the top it swims
		local clear = Smooth(x, w * 0.46, w * 0.94)
		top:Pic(1, "FxSoft", x + 5, y + 9 + 5 * up, size * 1.1, size * 0.42, angle, BLACK, 0.34)
		top:Film(2, fish.film, t * fish.beats, x, y, size, size * 0.375, angle, DEPTHS[floor(10 * clear * (0.78 + 0.22 * up) * fish.deep + 0.5)], Mix(0.42, 0.96, clear))
	end
	for index, pad in ipairs(PADS) do
		local x, y, wide = w - pad[1] + 2.5 * Wander(t * 0.18, 74 + index), h + pad[2] + 2 * Wander(t * 0.2, 78 + index), pad[3]
		local turned = pad[4] + 0.07 * Wander(t * 0.15, 82 + index)
		top:Pic(3, "FxSoft", x + 4, y + 7, wide * 1.35, wide * 1.25, nil, BLACK, 0.45)
		top:Pic(4, "FxPad", x, y, wide, wide, turned, PAD_TINT, 0.92)
		if index == 1 then
			top:Pic(5, "FxBloom", x - 6, y - 2, 30, 30, turned + 1, WHITE, 0.95)
			top:Spot(6, NECTAR, 0.55, x - 6, y - 2, 4.5, nil, true)
		end
	end
	for index = max(0, floor(t / DROP) - 1), floor(t / DROP) do
		local since = t - index * DROP - 1.2 * Chance(index, 86)
		if since > 0 and since < 5 then
			local x, y = w * (0.45 + 0.5 * Chance(index, 87)), h * (0.12 + 0.8 * Chance(index, 88))
			for ring = 0, 2 do
				local u = (since - ring * 0.5) / 4
				if u > 0 and u < 1 then
					local out = 52 * Out(u) + 2
					top:Pic(6, "FxRing", x, y, 2 * out, 1.9 * out, nil, POND_LIT, 0.26 * (1 - u) ^ 1.5 * Smooth(u, 0, 0.08) * (1 - ring * 0.28), true)
				end
			end
		end
	end
end }

-- Butterflies dance round each other over the list; one settles, opens and shuts its wings, and is off.
local FLIES = { { cell = 7, size = 38, late = 0, sits = true }, { cell = 0, size = 33, late = 0.45 }, { cell = 14, size = 30, late = 9, sits = true } }
local ROUND = 19 -- seconds from one visit of each to its next
-- Where one is `time` seconds into its visit, if it settles at (lx, ly).
local function Flutter(fly, index, w, lx, ly, time)
	if time < 7 then -- in from the side
		local u = Smooth(time, 0, 7)
		local far = 1 - u
		return Mix(w + 34, lx, Smooth(time, 0, 4.2)) + far * (64 * sin(time * 1.25 + index * 0.5) - 44),
			Mix(ly + 90, ly, u) + far * (52 * cos(time * 1.55 + index) + 14 * Wander(time * 1.3, 93 + index))
	elseif time < 12 and fly.sits then
		return lx, ly
	end
	local gone = time - (fly.sits and 12 or 7)
	return lx - 24 * sin(gone * 1.4) - 13 * gone, ly - 12 * gone - 6.5 * gone * gone + 9 * sin(gone * 2.3)
end
EFFECTS.butterflies = { start = 0, still = 4.5, rest = false, draw = function(stage, t)
	local top, w, h = stage.top, stage.width, stage.height
	for index, fly in ipairs(FLIES) do
		local round, sits, size = floor((t - fly.late) / ROUND), fly.sits, fly.size
		local since = t - fly.late - round * ROUND
		if since < (sits and 17 or 13) then
			local lx, ly = w - 26 - 34 * Chance(round, index, 91), h * (0.20 + 0.55 * Chance(round, index, 92))
			local x, y = Flutter(fly, index, w, lx, ly, since)
			local nx, ny = Flutter(fly, index, w, lx, ly, since + 0.12)
			local heading, sat = atan2(ny - y, nx - x) + pi, 0
			if sits and since > 6 and since < 12.7 then
				sat = Smooth(since, 6.7, 7.1) * (1 - Smooth(since, 11.9, 12.1))
				-- It lands facing up and to the left.
				local rest, mix = 0.9 + index * 0.35, Smooth(since, 6.1, 6.9) * (1 - Smooth(since, 12, 12.6))
				heading = atan2(Mix(sin(heading), sin(rest), mix), Mix(cos(heading), cos(rest), mix))
			end
			local beat = cos(t * 27 + index * 2)
			local shut, lift = Mix(0.5 - 0.5 * beat, 0.5 - 0.42 * cos((since - 7) * 2.3), sat), 1 - sat
			local seen = Mix(0.24, 1, Smooth(x, w * 0.34, w * 0.78)) * Smooth(since, 0, 0.5) * (1 - Smooth(since, sits and 16 or 12, sits and 17 or 13))
			top:Pic(1, "FxSoft", x + 5 + 7 * lift, y + 6 + 11 * lift, size * 1.1, size * (1 - 0.6 * shut), heading, BLACK, 0.42 * seen)
			-- Seen from above, a nearly shut wing is a thin line: the picture nearest to it is enough.
			local cell = fly.cell + floor(shut * 6.999)
			local u, v = cell % 5 * 96 / 512, floor(cell / 5) * 96 / 512
			top:Part(1 + index, "FxFlies", u, u + 96 / 512, v, v + 96 / 512, x, y - 2.6 * lift * beat, size, size, heading, WHITE, 0.94 * seen)
		end
	end
end }

-- Teldrassil's violet boughs hang in from above and stir, and the evening sun comes through as they part.
local LEAVES, LEAF_LIT, LEAF_NEAR, LEAF_SHADE, LEAF_SUN = RGB("b898ff"), RGB("6a48c8"), RGB("c4b4f4"), RGB("4f8f78"), RGB("e8c070")
-- Each: its middle from the right and from the top, how wide and tall, how far it is turned, how much it stirs; the far ones first.
local BOUGHS = { { 118, 14, 190, 95, 0.10, 0.6, far = true }, { -4, 118, 170, 85, 1.15, 0.7, far = true }, { 34, 26, 210, 105, 0.42, 1 }, { 6, 74, 150, 75, 0.95, 1.15 } }
for _, bough in ipairs(BOUGHS) do
	local w, h, c, s = bough[3], bough[4], cos(bough[5]), sin(bough[5])
	local wc, ws, hc, hs = w * c / 2, w * s / 2, h * c / 2, h * s / 2
	-- Its corners from the top right of the list. It hangs from its top: that edge stays; the other goes this way as it stirs.
	bough.x, bough.y = { hs - wc, wc + hs, -wc - hs, wc - hs }, { -ws - hc, ws - hc, hc - ws, ws + hc }
	for corner = 1, 4 do
		bough.x[corner], bough.y[corner] = bough.x[corner] - bough[1], bough.y[corner] + bough[2]
	end
	bough.goes, bough.falls = -h * (0.2 * s + c), 0.10 * w
end
EFFECTS.boughs = { start = 0, still = 3, draw = function(stage, t)
	local top, w = stage.top, stage.width
	local breath = 0.5 + 0.5 * Wander(t * 0.22, 21)
	stage.low:Spot(1, VIOLET, 0.12, w - 40, 40, 170, 130, true)
	stage.low:Spot(2, LEAF_SUN, 0.16 + 0.10 * breath, w - 34, 44, 120, 92, true)
	for index, bough in ipairs(BOUGHS) do
		local sway = bough[6] * (0.018 * sin(t * 0.9 + index * 1.7) + 0.05 * breath * sin(t * 1.35 + index))
		local x, y, goes, falls = bough.x, bough.y, bough.goes * sway, bough.falls * sway
		local x1, x2, x3, x4 = w + x[1], w + x[2], w + x[3] + 1.5 * goes, w + x[4] + goes
		local y1, y2, y3, y4 = y[1], y[2], y[3] + 1.5 * falls, y[4] + falls
		if bough.far then
			Grey(top:Quad(1, BOUGH, LEAF_SHADE, 0.80, false, x1, y1, x2, y2, x3, y3, x4, y4), true)
		else
			Grey(top:Quad(2, BOUGH, LEAVES, 0.92, false, x1, y1, x2, y2, x3, y3, x4, y4), true)
			top:Quad(3, BOUGH, LEAF_NEAR, 0.42, false, x1, y1, x2, y2, x3, y3, x4, y4)
			Grey(top:Quad(4, BOUGH, LEAF_LIT, 0.45, true, x1, y1, x2, y2, x3, y3, x4, y4), true)
		end
	end
end }

-- A nightsaber prowls past in the dark: the moonlight falling through the trees is all that gives it away.
local PROWL = { across = 5, count = 48, w = 200 / 1024, h = 100 / 1024 }
local STRIDE, PACE = 109.5, 1.8 -- how far four steps take it, as the game's own animal goes, and how long it takes over them
local MOONSHINE, MOON_AIR = RGB("f2ecc4"), RGB("86a8a0")
local SHAFTS = { { 1.00, 210, 1.0, 0.0 }, { 0.72, 160, 0.62, 2.1 } } -- where it stands, wide, how bright, and when it breathes
local BLINKS = { 1.7, 3.3, 4.6 }
local function Cat(top, layer, cell, back, x, y, wide, alpha)
	local u, v = cell % PROWL.across * PROWL.w, floor(cell / PROWL.across) * PROWL.h
	return top:Part(layer, "FxProwl", back and u + PROWL.w or u, back and u or u + PROWL.w, v, v + PROWL.h, x, y, wide, wide / 2, nil, WHITE, alpha)
end
EFFECTS.nightsaber = { start = 2.2, still = 2.6, build = function(stage)
	stage.shafts = {}
	for index in ipairs(SHAFTS) do
		stage.shafts[index] = NewMask(stage.top.frame, MEDIA .. "FxShaft")
	end
end, draw = function(stage, t)
	local low, top, w, h, trip = stage.low, stage.top, stage.width, stage.height, stage.kept
	-- Past, out of the light, and back again. On a short list it is smaller, as it was when it set out.
	if not trip.from or t < trip.from or t >= trip.from + trip.long then
		local from = trip.from and t >= trip.from and t < trip.from + 2 * trip.long and trip.from + trip.long
		trip.big = Clamp(h / 120, 0.45, 1)
		trip.speed = STRIDE * trip.big / PACE
		trip.long = (w * 0.8 + 90) / trip.speed + 1.2
		trip.count = from and trip.count + 1 or floor(t / trip.long)
		trip.from = from or trip.count * trip.long
	end
	local back, big, since = trip.count % 2 == 1, trip.big, t - trip.from
	local x, y, wide = back and w * 0.2 - 10 + trip.speed * since or w + 80 - trip.speed * since, h - 42 * big, 168 * big
	local step = t / PACE * PROWL.count
	local whole = floor(step)
	local part = Smooth(step - whole)
	local one, two = whole % PROWL.count, (whole + 1) % PROWL.count
	-- In the dark there is hardly more of it than a shape.
	local seen = Smooth(x, w * 0.20, w * 0.52) * (1 - Smooth(x, w, w + 70))
	local comes = 0.55 * seen * part
	Cat(top, 1, one, back, x, y, wide, (0.55 * seen - comes) / (1 - comes))
	Cat(top, 1, two, back, x, y, wide, comes)
	for index, shaft in ipairs(SHAFTS) do
		local sx, swide, tall = w * shaft[1] - 34, shaft[2], h * 1.02
		local breathes = shaft[3] * (0.82 + 0.18 * sin(t * 0.5 + shaft[4]))
		low:Pic(1, "FxShaft", sx, h * 0.5, swide, tall, nil, MOONSHINE, 0.30 * breathes, true)
		low:Spot(2, MOON_AIR, 0.26 * breathes, sx - swide * 0.2, h * 0.84, swide * 0.42, 34, true)
		local mask = stage.shafts[index]
		if mask.x ~= sx or mask.tall ~= tall then
			mask.x, mask.tall = sx, tall
			mask:SetSize(swide, tall)
			mask:ClearAllPoints()
			mask:SetPoint("CENTER", top.frame, "TOPLEFT", sx, -h * 0.5)
		end
		-- What of it is in this light.
		local lit = seen * min(1, 0.60 + 0.40 * shaft[3])
		local under, over = Cat(top, 2, one, back, x, y, wide, lit), Cat(top, 3, two, back, x, y, wide, lit * part)
		if under then
			top.Own(under, mask)
		end
		if over then
			top.Own(over, mask)
		end
	end
	-- Its eye never goes out, but it blinks.
	local ex = x + (back and -1 or 1) * (cos(step / 48 * TAU) - 80.5) / 200 * wide
	local ey = y + (-1.3 - 1.9 * cos(step / 24 * TAU)) / 200 * wide
	local open = seen
	for _, blink in ipairs(BLINKS) do
		if abs(since - blink) < 0.3 then
			open = open * (1 - exp(-((since - blink) / 0.08) ^ 2))
		end
	end
	top:Spot(4, WELL, 0.60 * open, ex, ey, 8 * big, nil, true)
	top:Pic(5, "FxDisc", ex, ey, 3.8 * big, max(0.2, 2.5 * open) * big, back and -0.35 or 0.35, WELL_LIGHT, open)
end }

------------------------------------------------------------------------------------------------------------------------
-- A stage: where effects play, on a list's `field` (the frame its bands are on, which cuts them off where the list ends) and over its
-- words. The tracker has one, and so has each sample in the settings window.
------------------------------------------------------------------------------------------------------------------------
local Stage = {}
Stage.__index = Stage

-- What lies on the field, in levels over the bands: the low canvas, the map copies, the top canvas; the focus effects' go over them.
local LOW, MAPS, TOP = 1, 2, 3
F.FOCUS_LEVEL = 4

-- `owner` and `level`: what the frame over the words hangs on, and its level.
function F.NewStage(field, owner, level)
	local over = CreateFrame("Frame", nil, owner)
	over:SetAllPoints(field)
	over:SetFrameLevel(level)
	over:SetClipsChildren(true)
	return setmetatable({ field = field, over = over, kits = {}, time = 0, strength = 1 }, Stage)
end

-- The frames of an effect, behind the words or over them. Each is made when it is first needed.
function Stage:Kit(front)
	local kit = self.kits[front]
	if not kit then
		local parent = front and self.over or self.field
		local function On(up)
			local frame = CreateFrame("Frame", nil, parent)
			frame:SetAllPoints()
			frame:SetFrameLevel(parent:GetFrameLevel() + up)
			return frame
		end
		kit = { low = F.NewCanvas(On(LOW)), top = F.NewCanvas(On(TOP)), On = On, sets = {}, built = {} }
		self.kits[front] = kit
	end
	return kit
end

-- The map copies of an effect that has any. Each effect has a set of its own, so one never shows with another's.
function Stage:Maps(kit, kind)
	local set = kit.sets[kind]
	if not set and kind.tie then
		set = { frame = kit.On(MAPS), copies = {} }
		set.frame:Hide()
		-- The ground changes size as the quests glide to their places.
		set.frame:SetScript("OnSizeChanged", function()
			for _, map in ipairs(set.copies) do
				map:Fit()
			end
		end)
		kit.sets[kind] = set
	end
	return set
end

-- Sets it up for an effect (an entry of Q.EFFECTS, or nil for none), as strong as `strength`, over the words if `front`. loose: nothing
-- is round the list; else radius: its lower corners'. Returns whether it is another effect than before, and whether it changed places.
function Stage:Set(effect, strength, front, loose, radius)
	local kind = effect and EFFECTS[effect.key]
	front, loose = front or false, loose or false
	local other, moved = self.kind ~= kind, self.front ~= front
	if other or moved then
		self:Clear()
		self.kind, self.front, self.shape, self.bed = kind, front, nil, nil
		self.kept = {} -- what the effect works out only now and then
		self.time = not other and self.time or kind and kind.start
	end
	self.strength, self.loose = strength or 1, loose
	if not kind then
		return other
	end
	local kit = self:Kit(front)
	local set = self:Maps(kit, kind)
	self.low, self.top, self.maps, self.copies = kit.low, kit.top, set and set.frame, set and set.copies
	local shape = loose and "loose" or radius
	if self.shape ~= shape then
		self.shape = shape
		local files = loose and { "FxEnds" } or radius > 1 and { "FxCornerL", "FxCornerR" } or {}
		if kind.fromLeft then
			files[#files + 1] = "FxFromLeft"
		end
		kit.low:SetMasks(files, radius)
		kit.top:SetMasks(files, radius)
	end
	if kind.build and not kit.built[kind] then
		kit.built[kind] = true
		kind.build(self)
	end
	return other, moved
end

-- Whether it lays the zone's map itself, in the place of the one there.
function Stage:TakesMap()
	return self.kind ~= nil and self.kind.ownMap or false
end

-- Whether it goes with an open zone's map.
function Stage:NeedsBed()
	return self.kind ~= nil and self.kind.tie ~= nil
end

-- Ties it to the ground of an open zone, for the effects that go with its map: that frame, the map (Q.ZoneArt) and how tall the zone's
-- heading is; or nil, where no zone with a map is open.
function Stage:Tie(bed, art, heading)
	if not self:NeedsBed() then
		return
	end
	if self.bed ~= bed then
		self.bed = bed
		self:Clear()
		if bed then
			self.maps:ClearAllPoints()
			self.maps:SetPoint("TOPLEFT", bed)
			self.maps:SetPoint("BOTTOMRIGHT", bed)
		end
	end
	if bed then
		self.kind.tie(self, art, heading)
	end
end

-- The same with one of Stage:Ground's. The zone's own map makes room for the effect's.
function Stage:TieTo(tie)
	self:Tie(tie.bed, tie.art, tie.heading)
	self.zone = tie.bed and tie.bed.drew
	tie.list:HideMap(self:TakesMap() and tie.bed or nil)
end

-- What there is to tie it to on a list (FrameTheme.lua): the ground of the zone you're in, or else of the first open one that has a
-- map; and that of the zone it is tied to now, if that is still there.
function Stage:Ground(list)
	local best, now = { list = list }, nil
	for _, bed in ipairs(list.beds) do
		local art = bed:IsShown() and bed.heading and Q.ZoneArt(bed.zone.name)
		if art and F.HasMap(art) then
			local tie = { bed = bed, art = art, heading = bed.heading, list = list }
			if bed == self.bed and bed.drew == self.zone then
				now = tie
			end
			if not best.bed or bed.zone.here then
				best = tie
			end
		end
	end
	return best, now
end

-- Nothing of it shows, until the next Step.
function Stage:Clear()
	if self.kind then
		self.low:Clear()
		self.top:Clear()
		if self.maps then
			self.maps:Hide()
		end
	end
end

-- Draws it `elapsed` seconds on. share: how much of it shows, 0 to 1.
function Stage:Step(elapsed, share)
	local kind = self.kind
	if not kind then
		return
	end
	self.time = self.time + elapsed
	self.width, self.height = self.low.frame:GetSize()
	if self.width < 1 or self.height < 1 or kind.bed and not self.bed then
		self:Clear()
		return
	end
	local bed, seen = self.bed, 1
	self.bedTop = 0
	if bed then
		-- It goes with the ground as that folds.
		seen = bed:GetAlpha()
		self.bedTop = (self.field:GetTop() or 0) - (bed:GetTop() or 0)
		self.maps:SetAlpha(seen)
		self.maps:Show()
	end
	if not kind.bed then
		seen = 1
	end
	self.low:Begin(self.strength * share * seen)
	self.top:Begin(self.strength * share * seen)
	kind.draw(self, self.time, elapsed, share)
	self.low:End()
	self.top:End()
end

-- Draws it at one moment.
function Stage:Show(time)
	self.time = time
	self:Step(0, 1)
end

-- What there is of it where nothing may move: one picture, or for some nothing.
function Stage:Rest()
	local moment = self.kind.rest
	if moment == nil then
		moment = self.kind.still
	end
	if moment then
		self:Show(moment)
	else
		self:Clear()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own. FrameTheme.lua calls these: F.SetEffect after each change to the look or the frame, F.TieEffect after each layout of
-- the list, F.FollowEffect as the list comes and goes.
------------------------------------------------------------------------------------------------------------------------
local OVER_WORDS = 12 -- levels over the frame: past the rows and what is on them, under the lock strip and the grip
local COME, GO = 0.5, 0.3 -- seconds

local stage, clock
local share, fighting = 0, false
local nextTie -- { bed, art, heading } of the zone it goes over to once it has faded out

local function Tie(tie)
	stage:TieTo(tie)
	nextTie = nil
end

-- With no movement at all: one picture, or none.
local function Still()
	if nextTie then
		Tie(nextTie)
	end
	stage:Rest()
end

local function Tick(_, elapsed)
	local want = (fighting or nextTie) and 0 or 1
	elapsed = min(elapsed, 0.1) -- after a loading screen it goes on from where it was
	share = share < want and min(want, share + elapsed / COME) or max(want, share - elapsed / GO)
	if share == 0 and nextTie then
		Tie(nextTie)
	end
	stage:Step(elapsed, Smooth(share))
	if share == 0 and fighting then
		clock:Hide()
	end
end

-- Runs it, or draws the one picture. Nothing runs while the list is hidden: the clock is on its field.
local function Run()
	if not stage then
		return
	end
	local moves = Q.db.animSpeed ~= "off"
	clock:SetShown(stage.kind ~= nil and moves and not (fighting and share == 0))
	if stage.kind and not moves then
		share = 1
		Still()
	end
end

-- The effect that is on (Q.Effect), or nil where the list has nothing to have it on: Framed without a border and a background.
function F.EffectOn()
	if F.ThemeArt() then
		return Q.Effect()
	end
end

-- Puts it on the frame as that is.
function F.SetEffect(host, field, loose, radius)
	local effect, strength, front = F.EffectOn()
	if not stage then
		if not effect then
			return
		end
		stage = F.NewStage(field, host, host:GetFrameLevel() + OVER_WORDS)
		stage.live = true
		function stage.Words(add)
			Q.Tracker.module:EnumerateActiveBlocks(function(block)
				add(block.HeaderText)
				for _, line in pairs(block.usedLines or {}) do
					if line.Text then
						add(line.Text)
					end
				end
			end)
		end
		fighting = InCombatLockdown() and true or false
		clock = CreateFrame("Frame", nil, field)
		clock:SetScript("OnUpdate", Tick)
		clock:RegisterEvent("PLAYER_REGEN_DISABLED")
		clock:RegisterEvent("PLAYER_REGEN_ENABLED")
		clock:SetScript("OnEvent", function(_, event)
			fighting = event == "PLAYER_REGEN_DISABLED"
			Run()
		end)
		field:HookScript("OnSizeChanged", function()
			if stage.kind and Q.db.animSpeed == "off" then
				Still()
			end
		end)
		F.FollowEffect(field)
	end
	local other, moved = stage:Set(effect, strength, front, loose, radius)
	if other then
		share = 0
	elseif moved then -- it goes on where it was
		stage:Step(0, Smooth(share))
	end
	Run()
end

-- The ground it is on: the zone you're in, or else the first open one that has a map.
function F.TieEffect(list)
	if not stage or not stage:NeedsBed() then
		if stage then
			list:HideMap()
		end
		return
	end
	local tie, now = stage:Ground(list)
	if now and now.bed ~= tie.bed then
		-- You went to another zone: it goes from the one to the other.
		Tie(now)
		nextTie = tie
	else
		if not now then
			share = 0 -- its zone is folded or gone
		end
		Tie(tie)
	end
	Run()
end

-- As the list fades and folds with the frame: what is over the words isn't on its field.
function F.FollowEffect(field)
	if stage then
		stage.over:SetAlpha(field:GetAlpha())
		stage.over:SetShown(field:IsShown())
	end
end

-- The tracker's own stage and what runs it, for the tests; nil until an effect was on.
function F.EffectStage()
	return stage, clock
end
