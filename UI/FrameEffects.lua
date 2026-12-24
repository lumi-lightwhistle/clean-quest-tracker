-- Clean Quest Tracker: draws a theme's effect behind the quests or in front of them (Core/Effects.lua lists them), and holds what
-- the ones on a focused quest are drawn with too (UI/FrameFocus.lua).
--
-- An effect is a function of time: it says where everything is at a moment, and a canvas puts it there. So nothing is kept from one
-- picture to the next, it runs at any frame rate, and it can be drawn at any moment for the settings window and the tests.
-- The art is Media\Fx* (tools/effects_art.py); some is the game's own, by its number. A canvas uses its textures again and only tells the
-- client what changed.
--
-- One frame of the tracker's runs it, and only while there is something to see: not while the list is rolled up or hidden, and not in
-- combat, where it fades out. With Animation speed on None it holds still. They are plain textures, never secure frames.

local _, Q = ...
local F = Q.Frame
local min, max, floor, sin, cos, exp, abs, pi = math.min, math.max, math.floor, math.sin, math.cos, math.exp, math.abs, math.pi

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
	return min(high or 1, max(low or 0, x))
end

local function Mix(one, other, share)
	return one + (other - one) * share
end

-- 0 up to `low`, 1 from `high` on, and soft at both.
local function Smooth(x, low, high)
	x = Clamp((x - (low or 0)) / ((high or 1) - (low or 0)))
	return x * x * (3 - 2 * x)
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

-- Wanders between -1 and 1 as x goes on; each `path` goes its own way.
local function Wander(x, path)
	local whole = floor(x)
	local part = x - whole
	return Mix(Chance(whole, path), Chance(whole + 1, path), part * part * part * (part * (part * 6 - 15) + 10)) * 2 - 1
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

-- The next texture with this picture on this layer. file: one of ours (Fx...), the number of one of the game's, one of its atlases, or
-- "white".
function Canvas:Take(layer, file)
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
	if at[1] == x1 and at[2] == y1 and at[3] == x2 and at[4] == y2 and at[5] == x3 and at[6] == y3 and at[7] == x4 and at[8] == y4 then
		return
	end
	at[1], at[2], at[3], at[4], at[5], at[6], at[7], at[8] = x1, y1, x2, y2, x3, y3, x4, y4
	piece:SetVertexOffset(1, x1, -y1) -- UPPER_LEFT_VERTEX, LOWER_LEFT_VERTEX, UPPER_RIGHT_VERTEX, LOWER_RIGHT_VERTEX
	piece:SetVertexOffset(2, x3, 1 - y3)
	piece:SetVertexOffset(3, x2 - 1, -y2)
	piece:SetVertexOffset(4, x4 - 1, 1 - y4)
end

-- light: it adds to what is under it.
local function Paint(piece, color, alpha, light)
	light = light or false
	if piece.light ~= light then
		piece.light = light
		piece:SetBlendMode(light and "ADD" or "BLEND")
	end
	alpha = Clamp(alpha)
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
	local piece = self:Take(layer, file)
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

-- Four corners of your own.
function Canvas:Quad(layer, file, color, alpha, light, ...)
	alpha = alpha * self.strength
	if alpha < FAINT then
		return
	end
	local piece = self:Take(layer, file)
	Corners(piece, ...)
	Paint(piece, color, alpha, light)
	return piece
end

-- A line through points: `line` is { x, y, width, x, y, width ... }. from, to: which part of it, 0 to 1. thin: how much narrower.
-- Each joint is cut at the angle between its two sides, so nothing lies double.
function Canvas:Line(layer, line, color, alpha, light, from, to, thin)
	local last = #line / 3 - 1
	from, to = Clamp(from or 0) * last, Clamp(to or 1) * last
	if to <= from or alpha * self.strength < FAINT then
		return
	end
	local px, py, plx, ply, prx, pry
	local first = floor(from)
	local count = math.ceil(to)
	-- The point `at` steps along, and its two sides.
	local function Sides(at)
		local index = min(last - 1, floor(at))
		local part = at - index
		local a, b = index * 3 + 1, index * 3 + 4
		local x, y = Mix(line[a], line[b], part), Mix(line[a + 1], line[b + 1], part)
		local half = max(0.1, Mix(line[a + 2], line[b + 2], part) - (thin or 0)) -- the picture is twice as wide as the line
		-- The way it goes: along its piece, and between the two at a joint.
		local dx, dy = line[b] - line[a], line[b + 1] - line[a + 1]
		local length = max(0.0001, (dx * dx + dy * dy) ^ 0.5)
		dx, dy = dx / length, dy / length
		local other = part < 0.001 and index > 0 and a - 3 or part > 0.999 and index + 2 <= last and b or nil
		if other then
			local ex, ey = line[other + 3] - line[other], line[other + 4] - line[other + 1]
			length = max(0.0001, (ex * ex + ey * ey) ^ 0.5)
			local mx, my = dx + ex / length, dy + ey / length
			length = (mx * mx + my * my) ^ 0.5
			if length > 0.5 then
				dx, dy = mx / length, my / length
				half = half * min(1.6, 2 / length)
			end
		end
		return x, y, x + dy * half, y - dx * half, x - dy * half, y + dx * half
	end
	px, py, plx, ply, prx, pry = Sides(from)
	for index = first + 1, count do
		local x, y, lx, ly, rx, ry = Sides(min(index, to))
		if abs(x - px) + abs(y - py) > 0.001 then
			-- Across the picture is across the line: its left side the picture's left.
			self:Quad(layer, "FxStroke", color, alpha, light, lx, ly, rx, ry, plx, ply, prx, pry)
		end
		px, py, plx, ply, prx, pry = x, y, lx, ly, rx, ry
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
-- A stage has two canvases, `low` and `top`, with the map copies between them (`maps`, a frame where the ground of the zone is).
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
	local strength = Q.Get("questMap")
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
	stage.top:Line(1, line, STRING, 0.5)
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
-- How hard the wind blows at x: gusts that run across, each followed by a flutter.
local function Gust(x, t)
	local blow = 0
	for back = -1, 2 do
		local index = floor(t / 5.2) - back
		local since = t - index * 5.2 - Chance(index, 51) * 1.4
		local middle = -89 + since * (117 + 50 * Chance(index, 52))
		local d = (x - middle) / (67 + 44 * Chance(index, 53))
		if d > -5 and d < 3 then
			blow = blow + (0.5 + 0.5 * Chance(index, 54)) * exp(-d * d) + 0.22 * exp(-(d + 1.5) ^ 2) * sin(d * 5)
		end
	end
	return blow
end
EFFECTS.grass = { start = 0, still = 3, draw = function(stage, t)
	local w, foot = stage.width, stage.height + 3.3
	local count = min(80, floor(46 * w / USUAL.w + 0.5))
	-- In front it covers the last words, which still read through it. With nothing round the list those stand higher.
	local low, thin = stage.front and not stage.loose and 0.8 or 1, stage.front and 0.75 or 1
	for index = 0, count - 1 do
		local near = index % 2 == 1
		local tuft = TUFTS[floor(Chance(index, 61) * 4) + 1]
		local x = -4.4 + (index + 0.5 + 0.7 * (Chance(index, 62) - 0.5)) / count * (w + 8.9)
		local tall = low * (near and 55.6 or 78.9) * (0.72 + 0.5 * Chance(index, 63)) * (0.72 + 0.34 * Smooth(x, 50, w - 50))
		local half = tall * tuft[6] / 2
		local bend = (0.10 + 0.85 * Gust(x, t) + 0.055 * sin(t * 2.1 + x * 0.054 + Chance(index, 64) * 6)) * tall * 0.62
		local before, under = 0, foot
		for blade = 1, BLADES do
			local up = blade / BLADES
			local lean = bend * up ^ 1.75
			local over = foot - up * tall + 0.10 * abs(bend) * up * up -- a bent one is lower
			local piece = stage.top:Quad(near and 2 or 1, tuft[1], near and NEAR or FAR, thin * (near and 0.85 or 0.6), false,
				x - half + lean, over, x + half + lean, over, x - half + before, under, x + half + before, under)
			if piece then
				Cut(piece, tuft[2], tuft[3], Mix(tuft[5], tuft[4], up), Mix(tuft[5], tuft[4], up - 1 / BLADES))
			end
			before, under = lean, over
		end
	end
end }

-- Smoke from the pipe that tauren share when they talk peace: four strands that wind round each other.
local SMOKE, RISES = RGB("d6e8e2"), 34
EFFECTS.pipe = { start = 0, still = 8, draw = function(stage, t)
	local foot, head = stage.height + 4.4, 8.9
	local from = stage.width * (stage.front and 0.56 or 0.788) -- in front it drifts over the words, behind them it is beside them
	for strand = 0, 3 do
		local phase = strand * 0.8
		local x0, w0, y0
		for step = 0, RISES do
			local s = step / RISES
			local reach, q = 30 * s ^ 1.25 + 2.2 * s, s * 7.2 - t * 0.62
			local x = from - 18.9 * s + reach * sin(q + phase * 0.55 * s) + reach * 0.55 * sin(q * 1.73 + 1.1 + phase * s)
				+ 10 * s * Wander(s * 3 - t * 0.22, 11 + strand)
			local twist = abs(sin(s * 5.1 - t * 0.47 + phase * (0.5 + s * 1.6)))
			local wide = (1.45 + 34.4 * s ^ 1.1) * (0.16 + 0.84 * twist) / 2
			local y = foot - (foot - head) * s
			if step > 0 then
				local m = s - 0.5 / RISES
				local alpha = 0.224 * Clamp(1.75 / (0.35 + (wide + w0) * 0.0936)) * (1 - m) ^ 0.75 * Smooth(m, 0, 0.03)
				stage.top:Quad(1 + strand, "FxStrand", SMOKE, alpha, false, x - wide, y, x + wide, y, x0 - w0, y0, x0 + w0, y0)
			end
			x0, w0, y0 = x, wide, y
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
-- is round the list; else radius: its lower corners'. Returns whether it is another effect than before.
function Stage:Set(effect, strength, front, loose, radius)
	local kind = effect and EFFECTS[effect.key]
	front, loose = front or false, loose or false
	local other = self.kind ~= kind or self.front ~= front
	if other then
		self:Clear()
		self.kind, self.front, self.shape, self.bed = kind, front, nil, nil
		self.time = kind and kind.start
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
	return other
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

-- What there is to tie it to on a theme's list (FrameTheme.lua): the ground of the zone you're in, or else of the first open one that has a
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

-- The effect that is on, for the frame as it is; for a tracker with no theme, none.
function F.SetEffect(host, field, loose, radius)
	local effect, strength, front = Q.Effect()
	if not stage then
		if not effect then
			return
		end
		stage = F.NewStage(field, host, host:GetFrameLevel() + OVER_WORDS)
		stage.live = true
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
	if stage:Set(effect, strength, front, loose, radius) then
		share = 0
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
