-- Clean Quest Tracker: what the plain tracker's title stands on, and the number of quests in your log at its right.
--
-- Original has a choice of them (F.TITLE_STYLES): a thin line (the game's, drawn anew), a short one that runs out while the mouse is on the title, a band,
-- a scroll of stone between two rods, and a hollow pressed into stone. The last three come in the colours of F.TITLE_COLORS, and each keeps the
-- one that was chosen for it. Framed and the themes have a title of their own (FrameTheme.lua). What was picked and why:
-- docs/decisions/title.md.
--
-- The same drawing is used for the tracker in the settings window and for the small pictures there: F.NewTitlePlate(owner, area) draws on
-- `owner`, where the frame `area` is, which is as wide as the bar and as high. Everything on it hangs from the sides of that, so it follows
-- the tracker's width by itself, but for the grain of the stone and the short line (Plate:Fit).

local _, Q = ...
local F, T, Paint = Q.Frame, Q.Tracker, Q.Paint
local MEDIA = Q.MEDIA

------------------------------------------------------------------------------------------------------------------------
-- The styles and their colours
------------------------------------------------------------------------------------------------------------------------
-- color: the setting that keeps its colour. inset: how much further in the button at the right stands, clear of the style's own edge.
F.TITLE_STYLES = {
	{ key = "line", name = "Line" },
	{ key = "short", name = "Short line" },
	{ key = "band", name = "Band", color = "bandColor" },
	{ key = "scroll", name = "Scroll", color = "scrollColor", inset = 4.6 },
	{ key = "pressed", name = "Pressed", color = "pressedColor", inset = 1.5 },
}

-- stone: how light the stone is in it, on average. band and rule: a band's ground and the line at its foot. `art`: a picture of the game's in
-- the place of that ground. `sides`: which of the others it is, by the player's faction.
F.TITLE_COLORS = {
	{ key = "natural", name = "Natural", stone = "332e25", band = "2b2720", rule = "9a8e74" },
	{ key = "dark", name = "Dark", stone = "211e19", band = "0b0805", rule = "c99f55", shaded = true },
	{ key = "light", name = "Light", stone = "484134", band = "3f392e", rule = "b0a588" },
	{ key = "brown", name = "Brown", stone = "3e2817", band = "36210f", rule = "a8713f" },
	{ key = "bronze", name = "Bronze", stone = "50381c", band = "46300f", rule = "c99a4a" },
	{ key = "charcoal", name = "Charcoal", stone = "2a2a2b", band = "222224", rule = "8f9094", art = "go-bg-header" },
	{ key = "slate", name = "Slate", stone = "2b323b", band = "1f262f", rule = "8397ad" },
	{ key = "night", name = "Night blue", stone = "1d283c", band = "13203a", rule = "6689c4" },
	{ key = "teal", name = "Teal", stone = "1c3332", band = "102c2b", rule = "4fa39c" },
	{ key = "moss", name = "Moss", stone = "2d351f", band = "252e16", rule = "8fa85a" },
	{ key = "wine", name = "Wine", stone = "401d1b", band = "38130f", rule = "c0645a" },
	{ key = "plum", name = "Plum", stone = "352538", band = "2c1b30", rule = "a87fb4" },
	{ key = "faction", name = "Faction", sides = {
		Alliance = { stone = "14263e", band = "10233c", rule = "5f9fd8" },
		Horde = { stone = "3c1512", band = "35100d", rule = "d0563f" },
	} },
}

-- The entry of a list by its key; one that this version doesn't know is the `usual` one.
local function Find(list, key, usual)
	local found
	for _, entry in ipairs(list) do
		if entry.key == key then
			return entry
		end
		found = entry.key == usual and entry or found
	end
	return found
end

-- The style in use, or nil where a title is drawn with the border and the background (FrameTheme.lua).
function F.TitleStyle()
	if F.ThemeArt() then
		return nil
	end
	return Find(F.TITLE_STYLES, Q.ThemeKey() == "original" and Q.Get("titleStyle"), "line") -- Framed with nothing round it has the line
end

-- The colour a style has.
function F.TitleColor(style)
	return Find(F.TITLE_COLORS, style.color and Q.Get(style.color), "dark")
end

-- How much further in than usual the button at the right stands.
function F.TitleInset()
	local style = F.TitleStyle()
	return style and style.inset or 0
end

local function Part(color, part)
	local side = color.sides and (color.sides[UnitFactionGroup("player") or ""] or color.sides.Alliance) or color
	return Q.HexColor(side[part])
end

------------------------------------------------------------------------------------------------------------------------
-- Drawing one. `Pixel`: lines are whole screen pixels, on whole ones, at any scale.
------------------------------------------------------------------------------------------------------------------------
local FOOT = 25.8 -- where a band ends, below the bar's top: its middle is the word's
local SHORT = { width = 120, foot = 23, past = 8 } -- the short line at rest, and how far it goes past the bar's sides at its longest
-- The plain line (TitleLine), `x` in from the bar's sides, with its `cap` units long ends. It is drawn a row of its picture for a screen pixel, or
-- for several where those are small; with less than `least` of them to a unit there is a slighter one.
local LINE = { y = 23, x = 7, cap = 32, past = 10, usual = 1.783, least = 1.3, full = { 0, 6 }, slight = { 8, 4 } }
local GOLD, BLACK = "d9b35f", "000000"
-- The stone of the Collections window's ground: a file that repeats, a pixel for a unit. Its left half is turned over for the right, so both
-- ends are the same, and it is cut where it is quiet: `middle` and `top` are the column under the word and the first row.
local STONE = { file = 984835, size = 256, middle = 286, top = 152, light = 0.163 } -- light: how light it is on average, of 1
local SCROLL = { top = 1.25, foot = 24.75, past = 2.5, fade = 2, faded = 6.5, sides = 0.88, middle = 0.62, shade = 0.34, shaded = 6.5 }
local PRESSED = { sides = 0.9, middle = 0.5, corner = 8, left = 8, over = 2, wide = 16, tall = 32 }
local SOLID, GLOW = 0.95, 310
-- The rods are those of Blizzard's own heading: its lower one, and the same turned over. Rows and columns of that picture, 600 by 80 pixels,
-- two of them a unit: the knob at the left end, the rod from there, and what of it stretches up to the middle.
local ROD = { atlas = "UI-QuestTracker-Primary-Objective-Header", width = 600, height = 80, first = 57, rows = 22, middle = 10.5, past = 6,
	{ from = 16, to = 33, top = 4 }, { from = 33, to = 60, top = 7 }, { from = 60, to = 294, top = 7 } }
local UPPER = 15 -- of the turned one, only its first rows: under them is the shadow it throws down
-- Our own pictures (tools/title_styles.py): the parts of TitleSoft, from its top.
local SOFT = { file = "TitleSoft", falls = { 0, 0.5 }, line = { 0.5, 0.75 }, middle = { 0.75, 1 } }
local SHADE = { tall = 21, alpha = 0.88 } -- under the title while the list is scrolled

-- How far below the bar's top the first of it begins that has an edge to see: a line, or a ground.
function F.TitleTop()
	local style = F.TitleStyle()
	if not style then
		return Q.Look() and Q.Get("titlePicture") == "none" and 25 or 0 -- a theme's line alone (FrameTheme.lua, TITLE_LINE)
	elseif style.key == "scroll" or style.key == "pressed" then
		return 0
	elseif style.key == "band" then
		return F.TitleColor(style).shaded and FOOT or 0
	end
	return style.key == "short" and SHORT.foot or LINE.y
end

local Plate = {}
Plate.__index = Plate

local function Pixel(owner, value, least)
	return math.max(least or 0, math.floor(value * T.PixelsPerUnit(owner) + 0.5)) / T.PixelsPerUnit(owner)
end

function F.NewTitlePlate(owner, area)
	return setmetatable({ owner = owner, area = area, pieces = {}, masks = {}, grown = 0, scrolled = 0, dim = 0 }, Plate)
end

-- One of its pieces, by a name of its own: made the first time it is wanted, and shown from now on.
function Plate:Piece(name, file, layer, sublevel)
	local piece = self.pieces[name]
	if not piece then
		piece = self.owner:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or 1)
		if type(file) == "table" then
			piece:SetTexture(MEDIA .. file.file)
		elseif file then
			piece:SetTexture(MEDIA .. file)
		end
		self.pieces[name] = piece
	end
	piece.used = true
	return piece
end

-- Hangs a piece between two sides of the bar ("LEFT", "" for its middle, "RIGHT"), `y` below its top.
function Plate:Hang(piece, side, x, side2, x2, y, height)
	piece.hung = piece.hung or {}
	if Paint.Changed(piece.hung, side, x, side2, x2, y) then
		piece:SetPoint("TOPLEFT", self.area, "TOP" .. side, x, -y)
		piece:SetPoint("TOPRIGHT", self.area, "TOP" .. side2, x2, -y)
	end
	Paint.Size(piece, nil, height)
end

-- A piece's colour. part: what else it goes by, "grown", "rest" or "scrolled" (Plate:Ink).
local function Ink(piece, color, alpha, part)
	piece.color, piece.alpha, piece.part = color, alpha, part
end

function Plate:Mask(name, file, side, x, y, width, height)
	local mask = self.masks[name]
	if not mask then
		mask = self.owner:CreateMaskTexture()
		mask:SetTexture(MEDIA .. file, "CLAMP", "CLAMP") -- past its picture it goes on as it is at the edge
		mask:SetPoint("TOP" .. side, self.area, "TOP" .. side, x, -y)
		mask:SetSize(width, height)
		self.masks[name] = mask
	end
	return mask
end

-- A soft-ended line or shade from one side of the bar to the other, `past` over its sides.
function Plate:Soft(name, part, sublevel, layer, past, y, height, color, alpha, goes)
	local piece = self:Piece(name, SOFT, layer, sublevel)
	local inset = 0.5 / 64 -- half a pixel, so that the next part never blends in
	Paint.Crop(piece, 0, 1, part[1] + inset, part[2] - inset)
	self:Hang(piece, "LEFT", -past, "RIGHT", past, y, height)
	Ink(piece, color, alpha, goes)
	return piece
end

-- `share` of a colour, as light as it takes to make that of the stone, which is dark itself; a colour can only darken a picture, so what
-- it takes over 1 goes on another piece that adds its light.
local function Lit(color, share)
	local k = share / STONE.light
	return { r = color.r * k, g = color.g * k, b = color.b * k }
end

local function Most(color)
	return math.max(color.r, color.g, color.b)
end

local function Over(color)
	return { r = math.max(0, color.r - 1), g = math.max(0, color.g - 1), b = math.max(0, color.b - 1) }
end

-- The stone, `past` over the bar's sides: its ground, and more light behind the word. `ends`: the masks of its two ends, by file and place.
function Plate:Stone(name, color, look, past, y, height, ends)
	local ground = Lit(color, look.sides)
	local lights = { { ground }, Most(ground) > 1 and { Over(ground) } or false, { Lit(color, look.middle), glow = true } }
	for half, side in ipairs({ "LEFT", "RIGHT" }) do
		local cut = self:Mask(name .. side, ends.file .. (half == 1 and "L" or "R"), side, half == 1 and ends.x or -ends.x, y, ends.width, height)
		for index, light in ipairs(lights) do
			if light then
				local new = not self.pieces[name .. side .. index]
				local piece = self:Piece(name .. side .. index, nil, nil, index == 1 and 1 or 2)
				if new then
					piece:SetTexture(STONE.file, "REPEAT", "REPEAT")
					piece:SetDesaturated(true)
					piece:SetBlendMode(index == 1 and "BLEND" or "ADD")
					piece:AddMaskTexture(cut)
					if light.glow then
						piece:AddMaskTexture(self:Mask(name .. "glow", "TitleGlow", "", 0, y, GLOW, height))
					end
				end
				piece.grain = { half = half, past = past, tall = height }
				self:Hang(piece, half == 1 and "LEFT" or "", half == 1 and -past or 0, half == 1 and "" or "RIGHT", half == 1 and 0 or past, y, height)
				Ink(piece, light[1], SOLID)
			end
		end
	end
	return self.masks[name .. "LEFT"], self.masks[name .. "RIGHT"]
end

-- Where a part of a picture of the game's is in its file, by how far across and down it is.
local function Inside(info, left, right, top, bottom)
	local x, y = info.leftTexCoord, info.topTexCoord
	local across, down = info.rightTexCoord - x, info.bottomTexCoord - y
	return x + across * left, x + across * right, y + down * top, y + down * bottom
end

local function Atlas(name)
	local ok, info = pcall(function()
		return Q.HasAtlas(name) and C_Texture.GetAtlasInfo(name)
	end)
	return ok and info and info.leftTexCoord and (info.file or info.filename) and info or nil
end

-- A rod with its middle `y` below the bar's top; `turned`: the upper one.
function Plate:Rod(name, y, turned)
	local info = Atlas(ROD.atlas)
	if not info then
		return
	end
	local top = y - (turned and ROD.rows - ROD.middle or ROD.middle) / 2
	for index, part in ipairs(ROD) do
		local first, last = part.top, turned and UPPER or ROD.rows
		local left, right, up, down = Inside(info, part.from / ROD.width, part.to / ROD.width, (ROD.first + first) / ROD.height, (ROD.first + last) / ROD.height)
		if turned then
			up, down = down, up
		end
		local from = (part.from - ROD[1].from) / 2 - ROD.past
		local at = top + (turned and ROD.rows - last or first) / 2
		for half = 1, 2 do
			local piece = self:Piece(name .. index .. half, nil, "BORDER", 5)
			if not piece.crop then
				piece.crop = true
				piece:SetTexture(info.file or info.filename)
			end
			if half == 1 then
				Paint.Crop(piece, left, right, up, down)
				self:Hang(piece, "LEFT", from, index == 3 and "" or "LEFT", index == 3 and 0 or from + (part.to - part.from) / 2, at, (last - first) / 2)
			else
				Paint.Crop(piece, right, left, up, down)
				self:Hang(piece, index == 3 and "" or "RIGHT", index == 3 and 0 or -from - (part.to - part.from) / 2, "RIGHT", -from, at, (last - first) / 2)
			end
			Ink(piece, nil, 1)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The styles
------------------------------------------------------------------------------------------------------------------------
local DRAW = {}

-- The game's own line, drawn anew: a brighter edge along it, a fuller shade behind the word, and both ends alike.
function DRAW.line(plate, pixel)
	local owner = plate.owner
	local y, cap = Pixel(owner, LINE.y), Pixel(owner, LINE.x + LINE.cap)
	local shade = plate:Piece("shade", "TitleShade")
	plate:Hang(shade, "LEFT", -LINE.past, "RIGHT", LINE.past, 0, y)
	Ink(shade, nil, 1)
	local scale = T.PixelsPerUnit(owner)
	local first, rows = unpack(scale < LINE.least and LINE.slight or LINE.full)
	local tall = rows * pixel * math.max(1, math.floor(scale / LINE.usual + 0.5))
	for name, place in pairs({ left = { "LEFT", LINE.x, "LEFT", cap, 0, 64, 16 }, long = { "LEFT", cap, "RIGHT", -cap, 0.5, 255.5, 0 },
		right = { "RIGHT", -cap, "RIGHT", -LINE.x, 64, 0, 16 } }) do
		local new = not plate.pieces[name]
		local piece = plate:Piece(name, "TitleLine", "BORDER", 2)
		if new then -- each row on one row of the screen, wherever the tracker stands
			Paint.Crisp(piece)
		end
		Paint.Crop(piece, place[5] / 256, place[6] / 256, (place[7] + first) / 32, (place[7] + first + rows) / 32)
		plate:Hang(piece, place[1], place[2], place[3], place[4], y, tall)
		Ink(piece, nil, 1)
	end
	return y + tall * 2 / 3
end

-- A line that is strongest in its middle at rest, and even once it runs from side to side.
function DRAW.short(plate, pixel)
	local y, thick = Pixel(plate.owner, SHORT.foot), Pixel(plate.owner, 1.12, 1)
	for name, part in pairs({ rest = SOFT.middle, grown = SOFT.line }) do
		local line = plate:Soft(name, part, 2, "BORDER", 0, y, thick, Q.HexColor(GOLD), name == "rest" and 1 or 0.9, name)
		local under = plate:Soft(name .. "Under", part, 1, "BORDER", 0, y + thick, pixel, Q.HexColor(BLACK), name == "rest" and 0.5 or 0.45, name)
		line.runs, under.runs = { y, thick }, { y + thick, pixel }
	end
	return y + thick
end

function DRAW.band(plate, pixel, color)
	local owner = plate.owner
	local y, thick = Pixel(owner, FOOT), Pixel(owner, 0.56, 1)
	local info = color.art and Atlas(color.art)
	if info then
		local piece = plate:Piece(color.art)
		if not piece.crop then
			piece.crop = true
			piece:SetTexture(info.file or info.filename)
			local mask = owner:CreateMaskTexture()
			mask:SetTexture(MEDIA .. "TitleEnds", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(piece)
			piece:AddMaskTexture(mask)
		end
		Paint.Crop(piece, Inside(info, 0, 1, 0, 1))
		plate:Hang(piece, "LEFT", -8, "RIGHT", 8, 0, 26)
		Ink(piece, nil, 1)
		return y + 2 * pixel
	end
	local shaded = color.shaded -- the dark one shows by its shades alone, over and under its line
	plate:Soft("ground", SOFT.line, 1, nil, 10, 0, y, Part(color, "band"), shaded and 0.6 or 0.82)
	plate:Soft("rule", SOFT.line, 2, "BORDER", 8, y, thick, Part(color, "rule"), shaded and 0.95 or 0.85)
	plate:Soft("under", SOFT.line, 1, "BORDER", 8, y + thick, pixel, Q.HexColor(BLACK), 0.55)
	if shaded then
		plate:Soft("falls", SOFT.falls, 1, nil, 8, y + thick, 20, Q.HexColor(BLACK), 0.6)
	end
	return y + thick, shaded and 0.8
end

function DRAW.scroll(plate, _, color)
	local tall = SCROLL.foot - SCROLL.top
	local left, right = plate:Stone("scroll", Part(color, "stone"), SCROLL, SCROLL.past, SCROLL.top, tall,
		{ file = "TitleFade", x = SCROLL.fade, width = SCROLL.faded })
	-- Darker along both rods.
	for name, y in pairs({ upper = SCROLL.top, lower = SCROLL.foot - SCROLL.shaded }) do
		local new = not plate.pieces[name]
		local piece = plate:Piece(name, nil, nil, 3)
		if new then
			piece:AddMaskTexture(left)
			piece:AddMaskTexture(right)
		end
		plate:Hang(piece, "LEFT", 0, "RIGHT", 0, y, SCROLL.shaded)
		piece.from, piece.to, piece.part = name == "lower" and SCROLL.shade or 0, name == "upper" and SCROLL.shade or 0, nil
	end
	plate:Rod("upperRod", SCROLL.top, true)
	plate:Rod("lowerRod", SCROLL.foot)
	return 28.6
end

function DRAW.pressed(plate, _, color)
	plate:Stone("pressed", Part(color, "stone"), PRESSED, 0, 0, FOOT, { file = "TitleHollow", x = 0, width = PRESSED.corner })
	local near, far = PRESSED.wide - PRESSED.left, 1 - 0.5 / 64
	for index, place in ipairs({ { "LEFT", -PRESSED.left, "LEFT", near, 0, 1 }, { "LEFT", near, "RIGHT", -near, far, far },
		{ "RIGHT", -near, "RIGHT", PRESSED.left, 1, 0 } }) do
		local piece = plate:Piece("walls" .. index, "TitlePress", nil, 3)
		Paint.Crop(piece, place[5], place[6], 0, 1)
		plate:Hang(piece, place[1], place[2], place[3], place[4], -PRESSED.over, PRESSED.tall)
		Ink(piece, nil, 1)
	end
	return Pixel(plate.owner, FOOT) + 2 / T.PixelsPerUnit(plate.owner)
end

------------------------------------------------------------------------------------------------------------------------
-- The plate as a whole
------------------------------------------------------------------------------------------------------------------------
-- Draws a style of F.TITLE_STYLES in one of F.TITLE_COLORS, or nothing (nil).
function Plate:Paint(style, color)
	for _, piece in pairs(self.pieces) do
		piece.used = false
	end
	local Draw = style and DRAW[style.key]
	self.style = Draw and style or nil
	if Draw then
		local foot, alpha = Draw(self, 1 / T.PixelsPerUnit(self.owner), color)
		self:Soft("scrolled", SOFT.falls, 1, nil, 8, foot, SHADE.tall, Q.HexColor(BLACK), alpha or SHADE.alpha, "scrolled")
	end
	for _, piece in pairs(self.pieces) do
		Paint.Shown(piece, piece.used)
	end
	self:Fit()
	self:Ink()
end

-- What goes by the bar's width: which columns of the stone show, and how long the short line is.
function Plate:Fit()
	local width = self.style and self.area:GetWidth() or 0
	if width <= 0 then
		return
	end
	for _, piece in pairs(self.pieces) do
		local grain, runs = piece.used and piece.grain, piece.used and piece.runs
		if grain then
			local inner = STONE.middle / STONE.size
			local outer = inner - (width / 2 + grain.past) / STONE.size
			local top = STONE.top / STONE.size
			Paint.Crop(piece, grain.half == 1 and outer or inner, grain.half == 1 and inner or outer, top, top + grain.tall / STONE.size)
		elseif runs then
			local share = math.max(self.grown, self.scrolled)
			local half = SHORT.width / 2 + (width / 2 + SHORT.past - SHORT.width / 2) * share
			self:Hang(piece, "", -half, "", half, runs[1], runs[2])
		end
	end
end

-- Every piece's colour, by how far the short line has run out, whether the list is scrolled, and how far it has stepped back for the search box.
function Plate:Ink()
	local grown = math.max(self.grown, self.scrolled)
	local parts = { rest = 1 - grown, grown = grown, scrolled = self.scrolled }
	for _, piece in pairs(self.pieces) do
		if piece.used then
			local share = (parts[piece.part] or 1) * (1 - self.dim)
			if piece.from then
				Paint.Shade(piece, "VERTICAL", 0, 0, 0, piece.from * share, 0, 0, 0, piece.to * share)
			else
				local color = piece.color
				Paint.Tint(piece, color and math.min(1, color.r) or 1, color and math.min(1, color.g) or 1, color and math.min(1, color.b) or 1, piece.alpha * share)
			end
		end
	end
end

-- share: "grown", "scrolled" or "dim"; `value` from 0 to 1.
function Plate:To(share, value)
	if self[share] ~= value then
		self[share] = value
		if self.style then
			if share ~= "dim" and self.style.key == "short" then
				self:Fit()
			end
			self:Ink()
		end
	end
end

-- The stone alone, to choose a colour by: stone:Paint(key) with one of F.TITLE_COLORS. The faction's has both sides, so it is plain what it does.
local SWATCH = { light = 1.45, side = 0.42, layers = 3 } -- side: how much darker it gets towards its sides
function F.NewStone(owner, width, height)
	local halves = {}
	for half = 1, 2 do
		halves[half] = {}
		for layer = 1, SWATCH.layers do -- each adds what a colour can't in those before it
			local piece = owner:CreateTexture(nil, "BACKGROUND", nil, layer)
			piece:SetTexture(STONE.file, "REPEAT", "REPEAT")
			piece:SetDesaturated(true)
			piece:SetBlendMode(layer == 1 and "BLEND" or "ADD")
			local inner, top = STONE.middle / STONE.size, STONE.top / STONE.size
			local outer = inner - width / 2 / STONE.size
			piece:SetTexCoord(half == 1 and outer or inner, half == 1 and inner or outer, top, top + height / STONE.size)
			piece:SetPoint("TOPLEFT", (half - 1) * width / 2, 0)
			piece:SetSize(width / 2, height)
			halves[half][layer] = piece
		end
		-- Lighter in the middle, as it is behind the title.
		local shade = owner:CreateTexture(nil, "BACKGROUND", nil, SWATCH.layers + 1)
		shade:SetPoint("TOPLEFT", (half - 1) * width / 2, 0)
		shade:SetSize(width / 2, height)
		shade:SetColorTexture(1, 1, 1)
		local near, far = half == 1 and SWATCH.side or 0, half == 1 and 0 or SWATCH.side
		Paint.Gradient(shade, "HORIZONTAL", 0, 0, 0, near, 0, 0, 0, far)
	end
	return { Paint = function(_, key)
		local color = Find(F.TITLE_COLORS, key, "dark")
		for half, layers in ipairs(halves) do
			local side = color.sides and (half == 1 and color.sides.Alliance or color.sides.Horde) or color
			local ground = Lit(Q.HexColor(side.stone), SWATCH.light)
			for _, piece in ipairs(layers) do
				piece:SetVertexColor(math.min(1, ground.r), math.min(1, ground.g), math.min(1, ground.b))
				piece:SetShown(Most(ground) > 0)
				ground = Over(ground)
			end
		end
	end }
end

------------------------------------------------------------------------------------------------------------------------
-- The number of quests in your log
------------------------------------------------------------------------------------------------------------------------
local COUNT = { size = 11.5, right = 25, clear = 6, last = 2 } -- last: with so few places left it is amber
local AMBER, FULL = "ff9632", "ff6a4d"
local TITLE_FONT = "ObjectiveTrackerHeaderFont"
-- The soft dark edge round it on a theme's picture: rings of the same words, so many of them, each this far out and this faint.
local HALO = { { count = 8, out = 1.2, alpha = 0.17 }, { count = 10, out = 2.7, alpha = 0.085 }, ink = { 0.03, 0.02, 0.015 } }
F.COUNT_RIGHT = COUNT.right

-- A theme has a picture behind the number, and there it gets a shade (Title:ShadeCount in FrameTheme.lua) and that edge.
function F.CountShaded()
	return Q.db.questCount and Q.db.countShade and Q.Look() ~= nil and Q.Get("titlePicture") ~= "none"
end

function F.NewLogCount(owner)
	local count = owner:CreateFontString(nil, "ARTWORK", TITLE_FONT)
	count:SetWordWrap(false)
	count.halo = {}
	return count
end

-- Its opacity, and with it that of its edge.
function F.FadeLogCount(count, alpha)
	count:SetAlpha(alpha)
	for _, copy in ipairs(count.halo) do
		copy:SetAlpha(count.edged and alpha * copy.most or 0)
	end
end

local function DrawHalo(owner, count)
	count.edged = F.CountShaded()
	if count.edged and #count.halo == 0 then
		for _, ring in ipairs(HALO) do
			for index = 1, ring.count do
				local copy, angle = owner:CreateFontString(nil, "BORDER", TITLE_FONT), index / ring.count * 2 * math.pi
				copy:SetWordWrap(false)
				copy:SetPoint("CENTER", count, "CENTER", math.cos(angle) * ring.out, math.sin(angle) * ring.out)
				copy.most = ring.alpha
				count.halo[#count.halo + 1] = copy
			end
		end
	end
	for _, copy in ipairs(count.halo) do
		if count.edged then
			Q.Font(copy, COUNT.size, "FLAT")
			copy:SetText(count:GetText())
			copy:SetTextColor(HALO.ink[1], HALO.ink[2], HALO.ink[3])
		end
	end
	F.FadeLogCount(count, count:GetAlpha())
end

-- Writes it in the look in use, on a theme in the colour of the title: `most` is how many fit.
function F.PaintLogCount(count, number, most)
	Q.Font(count, COUNT.size, Q.TextEdge("titleEdge"))
	count:SetFormattedText("%d/%d", number, most)
	local left = most - number
	local color = left <= 0 and Q.HexColor(FULL) or left <= COUNT.last and Q.HexColor(AMBER) or Q.Color(Q.Look() and "colorHead" or "colorCount")
	count:SetTextColor(color.r, color.g, color.b)
	DrawHalo(count:GetParent(), count)
end

-- How many quests are in the log, tracked or not, and how many fit; nil while the game can't say.
function F.LogCount()
	local ok, number, most = pcall(function()
		local _, quests = C_QuestLog.GetNumQuestLogEntries()
		return quests, C_QuestLog.GetMaxNumQuestsCanAccept()
	end)
	if ok and Q.Readable(number) and Q.Readable(most) and type(number) == "number" and type(most) == "number" and most > 0 then
		return number, most
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own
------------------------------------------------------------------------------------------------------------------------
local header, plate, logCount
local busy, back = false, 0 -- whether the mouse has brought the buttons up; how far the title stepped back for the search box
local CATCH_UP = 0.18

function F.CreateTitlePlate(bar)
	header = bar
	plate = F.NewTitlePlate(bar, bar)
	logCount = F.NewLogCount(bar)
	logCount:SetAlpha(0)
	bar.plate, bar.logCount = plate, logCount
	bar:HookScript("OnSizeChanged", function()
		plate:Fit()
		F.PlaceLogCount()
	end)
end

-- The button that folds the list: clear of the style's edge, and in its usual place in the search box, which has none of that.
F.PlaceFoldButton = Q.InDrawnLook(function()
	header.minimize:SetPoint("RIGHT", -2 - F.TitleInset() * (1 - back), 0)
end)

-- In the look that is drawn (Frame.lua, PaintLook).
function F.PaintTitlePlate()
	local style = F.TitleStyle()
	plate:Paint(style, style and F.TitleColor(style))
	F.PlaceFoldButton()
	F.CountQuests()
end

-- Beside the buttons that stay up, or in their place while there are none; not where it would touch the title.
F.PlaceLogCount = Q.InDrawnLook(function()
	if not logCount then
		return
	end
	local taken = 0
	for index, button in ipairs({ header.lock, header.cog, header.target }) do
		if (not button.available or button.available()) and (Q.db.alwaysShowIcons or button.keepVisible and button.keepVisible()) then
			taken = index
		end
	end
	local right = COUNT.right + F.TitleInset() + taken * F.BUTTON_STEP
	logCount:SetPoint("RIGHT", -right, 0)
	local room = (header:GetWidth() or 0) / 2 - F.ExtraRight() / 2 - (header.title:GetStringWidth() or 0) / 2 - right - COUNT.clear
	local fits = Q.db.questCount and logCount.number ~= nil and room >= logCount:GetStringWidth()
	F.ShadeCount(fits and F.CountShaded() and taken or nil) -- it stays while the buttons are up
	local shown = fits and not (busy and not Q.db.alwaysShowIcons)
	local alpha = shown and back <= 0 and 1 or 0
	if (Q.Motion.Target(logCount) or logCount:GetAlpha()) ~= alpha then
		Q.Motion.Tween(logCount, logCount:GetAlpha(), alpha, Q.Motion.Duration() * 0.8, function(value)
			F.FadeLogCount(logCount, value)
		end)
	end
end)

local WriteCount = Q.InDrawnLook(function(number, most)
	F.PaintLogCount(logCount, number, most)
end)

-- After each change of the quest log (TrackerWatch.lua), and as the title is painted.
function F.CountQuests()
	if not logCount then
		return
	end
	local number, most = F.LogCount()
	logCount.number = number
	if number then
		WriteCount(number, most)
	end
	F.PlaceLogCount()
end

local function Run(share, value)
	if plate and (Q.Motion.Target(plate[share .. "Key"]) or plate[share]) ~= value then
		plate[share .. "Key"] = plate[share .. "Key"] or {}
		Q.Motion.Tween(plate[share .. "Key"], plate[share], value, math.min(CATCH_UP, Q.Motion.Duration()), function(now)
			plate:To(share, now)
		end)
	end
end

-- The mouse is on the title bar (its buttons are up), or left it.
function F.TitleHover(on)
	busy = on and true or false
	Run("grown", on and 1 or 0)
	F.PlaceLogCount()
end

-- The list is `offset` units down: the title throws a shade on it, and the short line runs out.
function F.TitleScrolled(offset)
	Run("scrolled", offset > 0.5 and not Q.db.minimized and 1 or 0)
end

-- How far the title has stepped back for the search box, 0 to 1.
function F.DimTitlePlate(share)
	back = share
	if plate then
		plate:To("dim", share)
		F.PlaceFoldButton()
		F.PlaceLogCount()
	end
end
