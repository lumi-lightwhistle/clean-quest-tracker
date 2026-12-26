-- Clean Quest Tracker: the zone's map in a theme's list (FrameTheme.lua), on its heading and from there on down behind its quests. It is
-- the client's own map of that zone with what you have explored on it, or a dungeon's painting; what of it shows is in Core/ZoneArt.lua.
--
-- A map comes in a dozen files, with what you explored as more files over them. What of each lies on a heading is cut out here and laid
-- side by side, stronger towards the right. That is done as the list is laid out, and only for a zone where something changed. While
-- quests glide to their places, only how far down the map behind them shows changes with every step. Nothing runs while the list scrolls.

local _, Q = ...
local F = Q.Frame
local max, min = math.max, math.min

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"

local ACROSS = 579 -- how much of a map goes across the list, in the map's own pixels, however wide the list is
local TORN = 24 -- a map ends in torn paper: this much of it is left out
local DEEP = 400 -- behind the quests: how far down it goes at most
local STEP = 40 -- and it is cut out for this many units more at a time, so not again for each quest that comes or goes
-- Pictures of places, by the key that names one in Core/ZoneArt.lua: its file (that name goes in at %s), how large that is, where in it the
-- picture is, and how many of its pixels go across the list. One of fewer than that stands at the right.
local PICTURES = {
	painting = { "Interface\\EncounterJournal\\UI-EJ-LOREBG-%s", size = { 512, 512 }, x = 31, y = 43, w = 328, h = 245, across = 328 }, -- the Adventure Guide's
	button = { "Interface\\EncounterJournal\\UI-EJ-DUNGEONBUTTON-%s", size = { 256, 128 }, x = 4, y = 4, w = 164, h = 86, across = 240 }, -- its small ones
	banner = { "Interface\\PVPFrame\\PvpBg-%s-ToastBG", size = { 256, 128 }, x = 0, y = 0, w = 256, h = 128, across = 360 }, -- a battleground's
	cut = { MEDIA .. "ZonePictures", size = { 1024, 512 }, x = 1, y = 1, w = 254, h = 254, across = 508, cell = 256 }, -- ours, by number (tools/zone_pictures.py)
}

-- How much of its strength a map has across the list, { how far across, how much }: on a heading faint under the zone's name, behind the
-- quests faint under their words. A painting has no left half.
local HEAD = { { 0, 0.03 }, { 0.18, 0.08 }, { 0.45, 0.36 }, { 0.85, 1 }, { 1, 1 } }
local QUESTS = { { 0, 0.05 }, { 0.3, 0.18 }, { 0.75, 0.85 }, { 1, 1 } }
local EVEN = { { 0, 1 }, { 1, 1 } } -- an effect's own copy of a map
local PAINTED = { { 0.5, 0 }, { 0.55, 0.16 }, { 0.65, 0.84 }, { 0.7, 1 }, { 1, 1 } }
local PAINTED_QUESTS = 0.7 -- behind the quests a painting has this much of that
local COME, LATE = 0.17, 0.07 -- a map that starts in from the left fades in over so much of the width, or past the middle sooner

local MOST = 0.35 -- the most light added to what you explored: its parts lap over each other, and each adds it
local GROUND = 0.06 -- how light the ground under it is (0 to 1): the theme's dark
-- Sublevels: the map, what you explored over it, and the parts of that which the client wants on top; each can have its own light just
-- above it. FrameTheme.lua's own pieces lie under and over them.
local BASE, EXPLORED, TOP = -6, -4, -2

------------------------------------------------------------------------------------------------------------------------
-- The client's files of a map: { file, level, explored, x, y, w, h, u0, u1, v1 } each, in the map's pixels, and which part of the file
-- that is (from u0 to u1 across, and v0, usually 0, to v1 down). With them the map's height.
------------------------------------------------------------------------------------------------------------------------
local maps = {} -- by map ID, until more is explored

-- An explored part's last files are cut to the next power of two.
local function FileSize(length)
	local size = 16
	while size < length do
		size = size * 2
	end
	return size
end

local function Read(mapID)
	local layer = C_Map.GetMapArtLayers(mapID)[1]
	local textures = C_Map.GetMapArtLayerTextures(mapID, 1)
	local wide, tall = layer.tileWidth, layer.tileHeight
	local files = { height = layer.layerHeight }
	local columns = math.ceil(layer.layerWidth / wide)
	for index, file in ipairs(textures) do
		local x, y = (index - 1) % columns * wide, math.floor((index - 1) / columns) * tall
		local w, h = min(wide, layer.layerWidth - x), min(tall, layer.layerHeight - y)
		if w > 0 and h > 0 then
			files[#files + 1] = { file = file, level = BASE, x = x, y = y, w = w, h = h, u0 = 0, u1 = w / wide, v1 = h / tall }
		end
	end
	local explored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures(mapID)
	for _, part in ipairs(explored or {}) do
		local across, down = math.ceil(part.textureWidth / wide), math.ceil(part.textureHeight / tall)
		for index = 1, part.isShownByMouseOver and 0 or across * down do
			local column, row = (index - 1) % across, math.floor((index - 1) / across)
			local w, h = min(wide, part.textureWidth - column * wide), min(tall, part.textureHeight - row * tall)
			files[#files + 1] = { file = part.fileDataIDs[index], level = part.isDrawOnTopLayer and TOP or EXPLORED, explored = true,
				x = part.offsetX + column * wide, y = part.offsetY + row * tall, w = w, h = h, u0 = 0, u1 = w / (column + 1 < across and wide or FileSize(w)),
				v1 = h / (row + 1 < down and tall or FileSize(h)) }
		end
	end
	return files
end

-- Listens for more of the world being explored, once a map is asked for. The tracker's list is drawn again; the settings window's
-- own follows the next time it is.
local watcher
local function Watch()
	if watcher then
		return
	end
	watcher = CreateFrame("Frame")
	pcall(watcher.RegisterEvent, watcher, "MAP_EXPLORATION_UPDATED")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD") -- what is explored may only be known by then
	watcher:SetScript("OnEvent", function()
		Q.Debounce("explored", 0.5, function()
			maps = {}
			Q.Tracker.LayoutTheme()
		end)
	end)
end

local function Picture(art)
	for kind, P in pairs(PICTURES) do
		local name = art[kind]
		if name then
			local wide, tall, x, y = P.size[1], P.size[2], P.x, P.y
			if P.cell then
				local row = wide / P.cell
				x, y = x + (name - 1) % row * P.cell, y + math.floor((name - 1) / row) * P.cell
			end
			local left, right = x / wide, (x + P.w) / wide
			if art.turned then
				left, right = right, left
			end
			return { height = P.h, across = P.across, { file = P[1]:format(name), level = BASE, x = P.across - P.w, y = 0, w = P.w, h = P.h,
				u0 = left, u1 = right, v0 = y / tall, v1 = (y + P.h) / tall } }
		end
	end
end

-- The files of a zone's map or painting (an entry of Core/ZoneArt.lua); nil when the client hasn't got it.
local function Files(art)
	if not art.map then
		art.files = art.files or Picture(art)
		return art.files
	end
	Watch()
	if maps[art.map] == nil then
		local ok, files = pcall(Read, art.map)
		maps[art.map] = ok and files or false
	end
	return maps[art.map] or nil
end

-- Whether the client has the map of this entry of Core/ZoneArt.lua.
function F.HasMap(art)
	return Files(art) ~= nil
end

------------------------------------------------------------------------------------------------------------------------
-- One map on one frame, as wide as that
------------------------------------------------------------------------------------------------------------------------
local Map = {}
Map.__index = Map
F.HEAD_STOPS, F.QUEST_STOPS = HEAD, QUESTS -- for what goes under a map (FrameLineMap.lua)
F.EVEN_MAP = EVEN -- for a copy's `stops`: the same all the way across

-- behind: it goes behind the quests, else it is a heading's. An effect (FrameEffects.lua) lays another over that: `copy` can have
-- `stops`, how much of its strength it has across the list; `mask`, a mask of its own to show through, or `masks`, several; `bare`, without what you
-- explored; `whole`, as strong at its foot as anywhere; and `above`, so many units of the map more over what is under the heading. For any
-- of them `corners` are the list's (FrameTheme.lua).
function F.NewZoneMap(frame, behind, copy)
	local map = setmetatable({ frame = frame, behind = behind, pieces = {}, used = 0, rows = 0, drawn = {} }, Map)
	for key, value in pairs(copy or {}) do
		map[key] = value
	end
	return map
end

local function Mask(frame, file)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture(MEDIA .. file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetPoint("TOPLEFT")
	mask:SetPoint("TOPRIGHT")
	return mask
end

-- The next texture, at this sublevel; with `light` it lights what is under it.
function Map:Piece(sublevel, light)
	self.used = self.used + 1
	local piece = self.pieces[self.used]
	if not piece then
		piece = self.frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
		if self.foot then
			piece:AddMaskTexture(self.foot)
		end
		if self.mask then
			piece:AddMaskTexture(self.mask)
		end
		for _, mask in ipairs(self.masks or {}) do
			piece:AddMaskTexture(mask)
		end
		self.pieces[self.used] = piece
	end
	piece:SetDrawLayer("BACKGROUND", sublevel)
	piece:SetBlendMode(light and "ADD" or "BLEND")
	local edges = self.loose and self.ends or self.corners
	if piece.edges ~= edges then -- the one or the other: a texture takes three masks
		for _, mask in ipairs(piece.edges or {}) do
			piece:RemoveMaskTexture(mask)
		end
		for _, mask in ipairs(edges or {}) do
			piece:AddMaskTexture(mask)
		end
		piece.edges = edges
	end
	piece:Show()
	return piece
end

-- Between two of the stops { how far across, how much }.
local function At(stops, across)
	for index = 2, #stops do
		local one, other = stops[index - 1], stops[index]
		if across <= other[1] then
			return one[2] + (other[2] - one[2]) * max(0, (across - one[1]) / (other[1] - one[1]))
		end
	end
	return stops[#stops][2]
end

-- The same stops with nothing left of `start`, coming in from there.
local function StartAt(stops, start)
	local whole = start + (start > 0.59 and LATE or COME)
	local late = { { start, 0 }, { whole, At(stops, whole) } }
	for _, stop in ipairs(stops) do
		if stop[1] > whole then
			late[#late + 1] = stop
		end
	end
	return late
end

-- How a file is drawn to show `strength` of itself (0 to 1) and be `lift` times as light: its opacity, how bright, and how much of its
-- own light it adds to that where it can't be bright enough. What you explored lies over the same place on the bare map, which would
-- show through and take the names and colours off it: so it is more solid, and darker by as much, and comes out as light as if it lay on
-- the ground itself. light: how light the map then is.
local function Solidity(strength, lift, light, explored)
	local opacity, bright
	if explored then
		local whole = GROUND * (1 - strength) + strength * light
		opacity, bright = strength * light / whole, min(1, lift * whole / light)
	else
		opacity, bright = min(1, strength * max(1, lift)), min(1, lift)
	end
	return opacity, bright, max(0, min(explored and MOST or 1, strength * lift - opacity * bright))
end

local function Gradient(piece, color, one, bright, other, otherBright)
	-- Always as a gradient, or one that the piece had in its last place would stay.
	Q.Paint.Grade(piece, "HORIZONTAL", color[1] * bright, color[2] * bright, color[3] * bright, one,
		color[1] * otherBright, color[2] * otherBright, color[3] * otherBright, other)
end

-- Lays what of `file` is in the box `across` by `rows` pixels from (left, top), `scale` units a pixel, between the stops.
function Map:Lay(file, left, top, across, rows, scale, stops, lift)
	local up, down = max(file.y, top), min(file.y + file.h, top + rows)
	if down - up < 0.01 then
		return
	end
	local v0 = file.v0 or 0
	local wide, tall = (file.u1 - file.u0) / file.w, (file.v1 - v0) / file.h -- of the file, a pixel
	local function Put(from, to, sublevel, light)
		local piece = self:Piece(sublevel, light)
		piece:SetTexture(file.file)
		piece:SetTexCoord(file.u0 + (from - file.x) * wide, file.u0 + (to - file.x) * wide, v0 + (up - file.y) * tall,
			v0 + (down - file.y) * tall)
		piece:ClearAllPoints()
		piece:SetPoint("TOPLEFT", self.frame, "TOPLEFT", (from - left) * scale, (top - up) * scale)
		piece:SetSize((to - from) * scale, (down - up) * scale)
		piece:SetDesaturation(self.grey)
		return piece
	end
	local sublevel, strength = file.level, self.alpha * self.share
	for index = 2, #stops do
		local from = max(file.x, left + stops[index - 1][1] * across)
		local to = min(file.x + file.w, left + stops[index][1] * across)
		if to - from > 0.01 then
			local one, bright, extra = Solidity(strength * At(stops, (from - left) / across), lift, self.light, file.explored)
			local other, otherBright, more = Solidity(strength * At(stops, (to - left) / across), lift, self.light, file.explored)
			Gradient(Put(from, to, sublevel), self.color, one, bright, other, otherBright)
			if max(extra, more) > 0.02 then
				Gradient(Put(from, to, sublevel + 1, true), self.color, extra, 1, more, 1)
			end
		end
	end
end

-- Whether the map would be drawn with just what it was drawn with last.
function Map:Same(...)
	local drawn, same = self.drawn, true
	for index = 1, select("#", ...) do
		local value = select(index, ...)
		if drawn[index] ~= value then
			drawn[index], same = value, false
		end
	end
	return same
end

-- Draws the map of `art` (Core/ZoneArt.lua; nil for none). heading: how tall the zone's heading is, in units. alpha: how strong it is
-- where it is strongest; grey: how much of its colour is gone; color: what it is tinted with; light: how light it is made, 0 to 1. loose:
-- with soft ends, for a tracker with nothing round it. Returns whether there is a map to see: not at no strength, nor for a zone whose
-- map the client hasn't got.
function Map:Draw(art, heading, alpha, grey, color, light, loose)
	self.art, self.heading, self.alpha, self.grey, self.color, self.light, self.loose = art, heading, alpha, grey, color, light, loose
	self.files = art and alpha > 0.004 and Files(art) or nil
	self:Fit()
	return self.files ~= nil
end

-- How far down it goes behind quests that have the room, in units.
function Map:Depth()
	return self.files and self.depth or 0
end

-- For the frame's size as it is, which also changes on its own: behind the quests, as they glide to their places.
function Map:Fit()
	local art, frame, behind = self.art, self.frame, self.behind
	local width, height = frame:GetWidth(), frame:GetHeight()
	local files = self.files
	if not files or width <= 0 or height <= 0 then
		self:Hide()
		return
	end
	local across = files.across or ACROSS
	local scale = width / across
	local rows = self.heading / scale
	local top = max(0, min(files.height - rows, art.y - rows / 2))
	if behind then
		top = top + rows
		rows = min(DEEP, files.height - (files.across and 0 or TORN) - top)
		self.depth = rows * scale
		if self.above then
			top, rows = top - self.above / scale, rows + self.above / scale
		end
		height = min(height, rows * scale)
	end
	if height < 1 then
		self:Hide()
		return
	end
	if behind and not self.whole then
		self.foot = self.foot or Mask(frame, "ThemeMapFoot")
		self.foot:SetHeight(height)
	end
	if self.loose then
		self.ends = self.ends or { Mask(frame, "ThemeEnds") }
		self.ends[1]:SetHeight(height)
	end
	rows = min(rows, math.ceil(height / STEP) * STEP / scale)
	-- What goes further down than the quests do is behind the mask's foot, so a map that is deep enough stays as it is.
	local same = self:Same(files, width, top, not behind and rows, self.alpha, self.grey, self.color, self.light, self.loose or false)
	if same and rows <= self.rows then
		if self.hidden then
			self.hidden = nil
			for index = 1, self.used do
				self.pieces[index]:Show()
			end
		end
		return
	end
	self.rows, self.hidden = rows, nil
	self.used = 0
	local left, stops = art.x or 0, self.stops or behind and QUESTS or HEAD
	-- Where the map only starts in from the left: at its own edge, or past a neighbour's name.
	local start = left < 0 and (TORN - left) / across or not behind and art.from or nil
	self.share = behind and files.across and PAINTED_QUESTS or 1
	if self.stops == EVEN then
		stops = EVEN
	elseif files.across then
		stops = PAINTED
	elseif start then
		stops = StartAt(stops, start)
	end
	for _, file in ipairs(files) do
		if not (self.bare and file.explored) then
			self:Lay(file, left, top, across, rows, scale, stops, self.light / (behind and art.quests or art.head))
		end
	end
	for index = self.used + 1, #self.pieces do
		self.pieces[index]:Hide()
	end
end

-- It stays as it was drawn, for when it comes back.
function Map:Hide()
	if self.hidden then
		return
	end
	self.hidden = true
	for index = 1, self.used do
		self.pieces[index]:Hide()
	end
end
