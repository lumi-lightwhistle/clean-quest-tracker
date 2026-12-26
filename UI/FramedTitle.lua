-- Clean Quest Tracker: Framed's own title styles, made of its border: a small point in the line under the title, and a slimmer bar.
-- What was picked and why: docs/decisions/themes.md.
--
-- FrameTheme.lua hands its title over to this while one of them is on (F.FramedTitle), on the tracker and in the settings window alike. The
-- fills are the game's own files; the shades and edges are ours (Media\TitleParts and Media\TitlePoint, tools/framed_title.py).

local _, Q = ...
local F = Q.Frame
local Paint = Q.Paint
local Place = Paint.Place

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local PARTS, POINTED = MEDIA .. "TitleParts", MEDIA .. "TitlePoint"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function RGB(hex)
	return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end

------------------------------------------------------------------------------------------------------------------------
-- The styles and their fills
------------------------------------------------------------------------------------------------------------------------
-- height: how high the bar is inside the border, whatever the padding; the panel starts lower for it (F.TitleDrop). rests: how far under the bar's
-- foot (F.ThemeLineDrop) the search box stands on the line.
F.FRAMED_TITLES = {
	{ key = "point", name = "Point", rests = 0.27 },
	{ key = "slim", name = "Slim", height = 21.6, rests = 0.27 },
}
-- The Collections window's stone, one pixel a unit. `start`: which of its pixels is at the list's corner. It is drawn this much lighter.
local STONE = { file = 984835, size = 256, start = { 44, 164 }, lighter = 0.12 }
-- The slate of the game's group finder: a part of a larger picture, laid over the whole bar. `mean`: in the point under that.
local SLATE = { file = 5854942, size = { 2048, 1024 }, left = 1007, top = 1, width = 1026, height = 72, mean = { 0.16, 0.15, 0.134 } }
local FACTIONS = { Alliance = RGB("10233c"), Horde = RGB("35100d") }

-- The style in use, or nil for the usual title. It stands on the border or a background; with neither there is nothing to make it of.
function F.FramedTitle()
	if Q.ThemeKey() ~= "framed" or not F.ThemeArt() then
		return nil
	end
	local key = Q.Get("framedTitle")
	for _, style in ipairs(F.FRAMED_TITLES) do
		if style.key == key then
			return style
		end
	end
	return nil
end

-- How much lower than usual the panel starts for that style, with the padding, border and thickness that were read into `look`.
function F.TitleDrop(style, look)
	return style and style.height and math.max(0, F.TITLE_TOP - style.height + look.pad - (look.border and look.inside or 0)) or 0
end

-- What fills it: "stone", "slate", or one colour at the bar's top and one at its foot.
local function Fill()
	local fill = Q.Get("framedFill")
	local color = fill == "faction" and FACTIONS[UnitFactionGroup("player") or ""]
	if color then
		local top, foot = {}, {}
		for index = 1, 3 do
			top[index], foot[index] = color[index] * 1.12 + 0.012, color[index] * 0.78
		end
		return "faction", top, foot
	end
	return fill == "slate" and "slate" or "stone"
end

------------------------------------------------------------------------------------------------------------------------
-- Drawing: everything is in units from the owner's top-left corner
------------------------------------------------------------------------------------------------------------------------
local LINE = 25.52 -- the middle of the line under the title, below the list's top
local METAL = 1.7 -- how thick it is
F.TITLE_TOP = LINE - METAL / 2 -- where it starts
local SEAT, GLINT = 0.56, 0.3 -- how far the dark under it goes past it, and where the light along it has its middle
local DARK, LIGHT = RGB("0a0602"), { 1, 0.91, 0.73 }
local SEGMENTS = 6 -- pieces of it, each shaded from one point of the metal to the next
local SHADE = 0.45 -- how dark the shade along the border and the line is
local POINT = { half = 8.5, deep = 5.4, over = 3, high = 8, tall = 14 } -- as in tools/framed_title.py
local ABOVE = 16 -- how many levels over the title the point is: over the quests that scroll under it

-- Media\TitleParts: 8 cells across, each with 10 units of picture.
local CELL = { size = 64, edge = 2, across = 8, width = 512, height = 128, units = 10 }
local CORNERS = { 0, 3, 6, 9, 12 } -- the radius of the first cells' shades
local TIP, TIP_SEAT, TIP_GLINT, TIP_SHADE = 5, 6, 7, 8

local Title = {}
Title.__index = Title

function F.NewFramedTitle(owner)
	return setmetatable({ owner = owner, pieces = {}, used = 0, tips = {}, tipped = 0, masks = {}, laid = {} }, Title)
end

-- What a piece shows: a part of a picture, one colour, or white for a gradient. While the list's height eases all of it is gone over in each
-- frame, so each piece knows what it has and only what is new is said (as in Core/Paint.lua, which does the rest).
local function Picture(piece, file, wrap, left, right, top, bottom)
	if piece.shows ~= file then
		piece.shows = file
		piece:SetTexture(file, wrap, wrap)
	end
	Paint.Crop(piece, left, right, top, bottom)
end
local function Plain(piece, r, g, b, a)
	piece.shows = "plain"
	Paint.Flat(piece, r, g, b, a)
end
local function Grade(piece, way, ...)
	if piece.shows ~= "white" then
		piece.shows = "white"
		piece:SetColorTexture(1, 1, 1, 1)
	end
	Paint.Grade(piece, way, ...)
end
local function Blend(piece, mode)
	if piece.mode ~= mode then
		piece.mode = mode
		piece:SetBlendMode(mode)
	end
end

-- The next piece, on the owner or on `over`, the frame over the quests, and with the mask `cut` or none.
function Title:Piece(layer, sublevel, over, cut)
	local pieces, count = self.pieces, "used"
	if over then
		pieces, count = self.tips, "tipped"
	end
	local index = self[count] + 1
	self[count] = index
	local piece = pieces[index]
	if not piece then
		piece = (over or self.owner):CreateTexture(nil, layer, nil, sublevel)
		pieces[index] = piece
	end
	if piece.layer ~= layer or piece.level ~= sublevel then
		piece.layer, piece.level = layer, sublevel
		piece:SetDrawLayer(layer, sublevel)
	end
	Blend(piece, "BLEND")
	if piece.cut ~= cut then
		if piece.cut then
			piece:RemoveMaskTexture(piece.cut)
		end
		piece.cut = cut
		if cut then
			piece:AddMaskTexture(cut)
		end
	end
	return piece
end

-- A cell of our art, or a part of it: from..to across and down, in shares of its 10 units. Mirrored with the greater first.
local function Cell(piece, cell, left, right, top, bottom)
	local x, y = cell % CELL.across * CELL.size + CELL.edge, math.floor(cell / CELL.across) * CELL.size + CELL.edge
	local span = CELL.size - 2 * CELL.edge
	Picture(piece, PARTS, nil, (x + left * span) / CELL.width, (x + right * span) / CELL.width, (y + top * span) / CELL.height,
		(y + bottom * span) / CELL.height)
end

local LAST = 1 - 0.5 / 60 -- the middle of a cell's last column

-- An edge all the way round a box: a cell in its corners, and that cell's last column along its sides. low: the cell of the lower corners.
-- Paints(piece) colours each. gap: what is left out of the middle of its foot.
function Title:Round(cell, low, x0, y0, x1, y1, sublevel, Paints, gap)
	local size = CELL.units
	local wide, tall = math.min(size, (x1 - x0) / 2), math.min(size, (y1 - y0) / 2)
	local function Lay(which, x, y, x2, y2, left, right, top, bottom)
		if x2 - x > 0.01 and y2 - y > 0.01 then
			local piece = self:Piece("BACKGROUND", sublevel)
			Cell(piece, which, left, right, top, bottom)
			Paints(piece)
			Place(piece, x, y, x2 - x, y2 - y, self.owner)
		end
	end
	local across, down = wide / size, tall / size
	Lay(cell, x0, y0, x0 + wide, y0 + tall, 0, across, 0, down)
	Lay(cell, x1 - wide, y0, x1, y0 + tall, across, 0, 0, down)
	Lay(low, x0, y1 - tall, x0 + wide, y1, 0, across, down, 0)
	Lay(low, x1 - wide, y1 - tall, x1, y1, across, 0, down, 0)
	Lay(cell, x0 + wide, y0, x1 - wide, y0 + tall, LAST, LAST, 0, down)
	Lay(cell, x0, y0 + tall, x0 + wide, y1 - tall, 0, across, LAST, LAST)
	Lay(cell, x1 - wide, y0 + tall, x1, y1 - tall, across, 0, LAST, LAST)
	local from, to = gap and gap[1] or x1 - wide, gap and gap[2] or x1 - wide
	Lay(low, x0 + wide, y1 - tall, from, y1, LAST, LAST, down, 0)
	Lay(low, to, y1 - tall, x1 - wide, y1, LAST, LAST, down, 0)
end

-- A round corner of `radius` round (x, y), cut out of the piece that lies there.
function Title:Corner(index, x, y, radius)
	local mask = self.masks[index]
	if not mask then
		mask = self.owner:CreateMaskTexture()
		mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		self.masks[index] = mask
	end
	Paint.Center(mask, x, y, self.owner)
	Paint.Size(mask, 2 * radius, 2 * radius)
	return mask
end

local function Mix(one, other, share)
	return one[1] + (other[1] - one[1]) * share, one[2] + (other[2] - one[2]) * share, one[3] + (other[3] - one[3]) * share
end

-- Fills a box with what the player chose. `bar`: where the whole bar is, which a slate or a colour is spread over; under that both are plain.
-- `frame` and `mask` are the point's.
function Title:Fill(bar, x, y, x2, y2, mask, frame)
	if x2 - x <= 0.01 or y2 - y <= 0.01 then
		return
	end
	local kind, top, foot = self.kind, self.top, self.foot
	if kind ~= "stone" and y < bar.y2 and y2 > bar.y2 + 0.01 then -- past the bar's foot
		self:Fill(bar, x, y, x2, bar.y2, mask, frame)
		self:Fill(bar, x, bar.y2, x2, y2, mask, frame)
		return
	end
	local function Lay(sublevel)
		local piece = self:Piece("BACKGROUND", sublevel, frame, mask)
		Place(piece, x, y, x2 - x, y2 - y, self.owner)
		return piece
	end
	if kind == "stone" then
		local size = STONE.size
		local left, up = STONE.start[1] - bar.listX, STONE.start[2] - bar.listY
		for pass = 1, 2 do
			local piece = Lay(pass - 6)
			Picture(piece, STONE.file, "REPEAT", (x + left) / size, (x2 + left) / size, (y + up) / size, (y2 + up) / size)
			if pass == 2 then -- a texture can't be tinted lighter than it is
				Blend(piece, "ADD")
			end
			Paint.Tint(piece, 1, 1, 1, pass == 2 and STONE.lighter or 1)
		end
	elseif y >= bar.y2 - 0.01 then
		local color = kind == "slate" and SLATE.mean or foot
		Plain(Lay(-5), color[1], color[2], color[3], 1)
	elseif kind == "slate" then
		local function Across(at)
			return (SLATE.left + (at - bar.x) / (bar.x2 - bar.x) * SLATE.width) / SLATE.size[1]
		end
		local function Down(at)
			return (SLATE.top + (at - bar.y) / (bar.y2 - bar.y) * SLATE.height) / SLATE.size[2]
		end
		local piece = Lay(-5)
		Picture(piece, SLATE.file, nil, Across(x), Across(x2), Down(y), Down(y2))
		Paint.Tint(piece, 1, 1, 1, 1)
	else
		local r, g, b = Mix(top, foot, (y2 - bar.y) / (bar.y2 - bar.y))
		local r2, g2, b2 = Mix(top, foot, (y - bar.y) / (bar.y2 - bar.y))
		Grade(Lay(-5), "VERTICAL", r, g, b, 1, r2, g2, b2, 1)
	end
end

-- Fills a box with round corners: `upper` and `lower` are their radii.
function Title:FillRound(bar, x, y, x2, y2, upper, lower)
	self:Fill(bar, x + upper, y, x2 - upper, y2 - lower)
	if upper > 0 then
		self:Fill(bar, x, y, x + upper, y + upper, self:Corner(1, x + upper, y + upper, upper))
		self:Fill(bar, x2 - upper, y, x2, y + upper, self:Corner(2, x2 - upper, y + upper, upper))
		self:Fill(bar, x, y + upper, x + upper, y2 - lower)
		self:Fill(bar, x2 - upper, y + upper, x2, y2 - lower)
	end
	if lower > 0 then
		self:Fill(bar, x + lower, y2 - lower, x2 - lower, y2)
		self:Fill(bar, x, y2 - lower, x + lower, y2, self:Corner(3, x + lower, y2 - lower, lower))
		self:Fill(bar, x2 - lower, y2 - lower, x2, y2, self:Corner(4, x2 - lower, y2 - lower, lower))
	end
end

-- The line under the title from x to x2, of the border's metal.
function Title:Beam(metal, x, x2, y, alpha)
	if x2 - x <= 0.01 or alpha <= 0 then
		return
	end
	local owner, perUnit = self.owner, Q.Tracker.PixelsPerUnit(self.owner)
	local half = math.max(1, math.floor(METAL * perUnit + 0.5)) / perUnit / 2
	local function Strip(sublevel, up, down, color, solid)
		local piece = self:Piece("BORDER", sublevel)
		Plain(piece, color[1], color[2], color[3], solid * alpha)
		Place(piece, x, y + up, x2 - x, down - up, owner)
	end
	Strip(1, -half - SEAT, half + SEAT, DARK, 0.85)
	Strip(3, half + GLINT - 0.28, half + GLINT + 0.28, LIGHT, 0.3)
	Strip(3, -half - GLINT - 0.28, -half - GLINT + 0.28, LIGHT, 0.2)
	local step = (x2 - x) / SEGMENTS
	for index = 1, SEGMENTS do
		local from = x + (index - 1) * step
		local piece = self:Piece("BORDER", 2)
		local r, g, b = metal(from, y)
		local r2, g2, b2 = metal(from + step, y)
		Grade(piece, "HORIZONTAL", r, g, b, alpha, r2, g2, b2, alpha)
		Place(piece, from, y - half, step, 2 * half, owner)
	end
end

-- The frame for what lies over the quests.
function Title:Over()
	if not self.over then
		self.over = CreateFrame("Frame", nil, self.owner)
		self.over:SetAllPoints()
		self.over:SetFrameLevel(self.owner:GetFrameLevel() + ABOVE)
	end
	return self.over
end

-- The point in the middle of that line, with the title's fill in it. It hangs over the list.
function Title:Point(bar, metal, middle, y)
	local over = self:Over()
	if not self.tipMask then
		self.tipMask = over:CreateMaskTexture()
		self.tipMask:SetTexture(POINTED, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	end
	local half = POINT.half
	Place(self.tipMask, middle - half, y, 2 * half, POINT.deep, self.owner)
	self:Fill(bar, middle - half, y, middle + half, y + POINT.deep, self.tipMask, over)
	local function Halves(cell, layer, sublevel, up, tall, Paints)
		local wide = half / CELL.units
		for side = 1, 2 do
			local piece = self:Piece(layer, sublevel, over)
			Cell(piece, cell, side == 1 and 0 or wide, side == 1 and wide or 0, 0, 1)
			Paints(piece, side)
			Place(piece, side == 1 and middle - half or middle, y - up, half, tall, self.owner)
		end
	end
	Halves(TIP_SHADE, "BACKGROUND", 0, POINT.high, POINT.tall, function(piece)
		Paint.Tint(piece, 0, 0, 0, SHADE)
	end)
	Halves(TIP_SEAT, "BORDER", 1, POINT.over, CELL.units, function(piece)
		Paint.Tint(piece, DARK[1], DARK[2], DARK[3], 0.85)
	end)
	Halves(TIP, "BORDER", 2, POINT.over, CELL.units, function(piece, side)
		local r, g, b = metal(middle + (side - 1.5) * half, y)
		Paint.Tint(piece, r, g, b, 1)
	end)
	Halves(TIP_GLINT, "BORDER", 3, POINT.over, CELL.units, function(piece)
		Paint.Tint(piece, LIGHT[1], LIGHT[2], LIGHT[3], 1)
	end)
end

------------------------------------------------------------------------------------------------------------------------
-- The title as a whole. (x, y): the list's top-left corner; width and tall: its size, down to the border's padding. folding: how far the
-- bar is one that stands by itself, 0 to 1.
------------------------------------------------------------------------------------------------------------------------
local function Clear(pieces, used)
	for index = used + 1, #pieces do
		Paint.Hide(pieces[index])
	end
end

function Title:Layout(style, look, x, y, width, tall, folding)
	local kind, top, foot = Fill()
	local stops = F.BorderMetal()
	if width <= 0 or not Paint.Changed(self.laid, style, kind, top and top[1], stops, look.pad, look.radius, look.inside, look.drop, x, y, width, tall, folding,
		Q.Tracker.PixelsPerUnit(self.owner)) then
		return
	end
	self.kind, self.top, self.foot = kind, top, foot
	self.used, self.tipped = 0, 0
	-- The panel, and what of it is inside the border.
	local pad, inside, half = look.pad, look.inside, look.border and look.layers.weight / 2 or 0
	local px, py, px2, py2 = x - pad, y - pad + look.drop, x + width + pad, y + tall + pad
	local x0, y0, x1, y1 = px + inside, py + inside, px2 - inside, py2 - inside
	local function Metal(at, down)
		return F.MetalAt(stops, at - px, down - py, px2 - px, py2 - py)
	end
	local alone = folding > 0.98
	local line = y + LINE
	local ends = alone and y1 or math.min(line, y1)
	local bar = { x = px, y = py, x2 = px2, y2 = alone and py2 or line, listX = x, listY = y }
	local radius = math.max(0, math.min(look.radius - inside, (x1 - x0) / 2, (y1 - y0) / 2))
	local shade = 1
	for index, round in ipairs(CORNERS) do
		if math.abs(round - radius) < math.abs(CORNERS[shade] - radius) then
			shade = index
		end
	end
	local function Dark(piece)
		Paint.Tint(piece, 0, 0, 0, SHADE)
	end
	self:FillRound(bar, x0, y0, x1, ends, radius, alone and radius or 0)
	local middle = x + width / 2
	local tip = style.key == "point" and folding < 0.5
	self:Round(shade - 1, alone and shade - 1 or 0, x0, y0, x1, ends, -3, Dark, tip and { middle - POINT.half, middle + POINT.half } or nil)
	if not alone and line < y1 + METAL then
		local from, to = px + half - (half > 0 and 0.25 or 0), px2 - half + (half > 0 and 0.25 or 0)
		if tip then
			self:Beam(Metal, from, middle - POINT.half, line, 1 - folding)
			self:Beam(Metal, middle + POINT.half, to, line, 1 - folding)
			self:Point(bar, Metal, middle, line)
			self.over:SetAlpha(1 - 2 * folding)
		else
			self:Beam(Metal, from, to, line, 1 - folding)
		end
	end
	Clear(self.pieces, self.used)
	Clear(self.tips, self.tipped)
end

function Title:Hide()
	Paint.HideAll(self.pieces)
	Paint.HideAll(self.tips)
	wipe(self.laid)
end
