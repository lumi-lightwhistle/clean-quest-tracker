-- Clean Quest Tracker: what a theme draws besides colours and the border: the picture in the title bar and the line under it, a
-- band behind each zone heading, the ground under an open zone's quests, on which they can lie sunk in, and the light on the quest your arrow
-- points to. The plain tracker has the lines and the bands once it has a border or a background, and none of it without; nothing here is
-- made until then. The zone's map on a heading and
-- behind its quests is FrameMap.lua's; how strong it is, is decided here.
--
-- The title pictures are the game's own files, cropped and tinted here. What lies over them, the lines and the light are ours
-- (Media\Theme*, tools/theme_art.py). A theme's values are in Core/Themes.lua, under the same keys.
--
-- There are two ways to stand: with a background or a border, and with neither ("loose": every piece has soft ends of its own). The
-- tracker's own is at the end of this file; the settings window draws its samples with the same pieces.
--
-- Nothing here runs while the list scrolls: each zone's art hangs from its heading's row and goes where that goes. As quests glide to
-- their places, only the ground behind them changes size. They are plain textures, never secure frames, so all of it may change in combat.

local _, Q = ...
local F = Q.Frame
local Paint = Q.Paint
local Place = Paint.Place

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function RGB(hex)
	return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end

------------------------------------------------------------------------------------------------------------------------
-- The themes. picture: the game's files side by side, each `size` pixels wide and high. The crop is `wide` pixels round `middle`
-- in the usual tracker (USUAL units) and ends at `foot`; a wider tracker shows more of the sides, as far as `from` and `to`. tint: its
-- colour, or `tints`: which colour it has at which of its pixels across, from the left, each running into the next.
-- name: in those of its bars (F.TITLE_BARS). shade, lines, light: which piece of our own art. ink: the dark of the bands and of a panel with no background.
-- ledge, face: the light on what the quests are sunk in (SUNK).
------------------------------------------------------------------------------------------------------------------------
local USUAL = 315.2 -- the inside of a tracker 306 wide, which the art was drawn for
local VIOLET, WELL = RGB("a884f8"), RGB("6ff0ea")
local ART = {
	-- The Eastern Kingdoms on the loading screen's old map, between the two characters who stand on it.
	adventurer = {
		name = "Adventurer",
		picture = { files = { 1498773 }, size = { 2048, 1024 }, from = 656, to = 1540, wide = 600,
			middle = 1016, foot = 467.2, grey = 0.38, tint = { 0.98, 0.98 * 0.839, 0.98 * 0.643 } },
		shade = 0, line = 0, light = "ThemeLightA", ink = RGB("100c08"), dark = RGB("080604"), follow = 0.10,
		ledge = { 1, 0.84, 0.56 }, face = { 1, 0.78, 0.46 },
	},
	-- Mulgore, from the scene behind the Tauren as a character is made.
	thunder = {
		name = "Thunder",
		picture = { files = { 605334, 605333, 605332 }, size = { 512, 512 }, from = 0, to = 1536, wide = 1400,
			middle = 836, foot = 428.8, grey = 0.1, tint = { 0.56, 0.84, 0.94 } },
		shade = 1, line = 3, light = "ThemeLightT", ink = RGB("0c0c0e"), dark = RGB("050506"), follow = 0.11,
		ledge = { 0.66, 1, 0.86 }, face = { 0.42, 0.95, 0.92 },
	},
	-- A temple of Elune by night, from one of the game's loading screens: violet, and its two fires a moonwell's turquoise.
	darnassus = {
		name = "Darnassus",
		picture = { files = { 1472862 }, size = { 2048, 1024 }, from = 0, to = 2048, wide = 1500,
			middle = 1150, foot = 690, grey = 0.92, tints = { { 0, VIOLET }, { 700, VIOLET }, { 805, WELL }, { 880, WELL }, { 985, VIOLET },
				{ 1270, VIOLET }, { 1360, WELL }, { 1480, WELL }, { 1600, VIOLET }, { 2048, VIOLET } } },
		shade = 2, line = 6, light = "ThemeLightD", ink = RGB("0c0b0f"), dark = RGB("060508"), follow = 0.11,
		ledge = { 0.80, 0.74, 1 }, face = { 0.74, 0.56, 1 },
	},
}
-- The plain tracker's own, in its border or on its background: the headings' own rule (Tracker/TrackerZones.lua) from edge to edge, and nothing else. `clear`: nothing is
-- darkened between them, or a faint background would have stripes; only under a zone's map, so that a moving background isn't seen through
-- it (OVER_PICTURE). No light, not on the quest you focus either, and no picture (its
-- titlePicture is "none"; that one is only there to be measured).
local OVER_PICTURE = 0.94
local FRAMED = { clear = true, rule = true, picture = ART.adventurer.picture, shade = 0, line = 0, ink = RGB("0b0a09"), dark = RGB("050403"),
	ledge = { 1, 0.91, 0.73 }, face = { 1, 0.90, 0.74 } }
-- The zone's map (FrameMap.lua) by how strong the player has it, 0 to 1 (Q.MapStrength). Up to `usual` of a heading's it only gets stronger; from
-- there on it goes over to the map as it is: all of its colours, and closed zones nearly as strong as open ones. Each: { up to `usual`, at 1 }.
local HEAD_MAP = { usual = 0.6, open = { 0.8, 1 }, closed = { 0.46, 0.9 }, greyHere = { 0.1, 0 }, grey = { 0.42, 0 }, light = { 0.46, 0.62 },
	tint = RGB("efeae2") } -- of every zone but the one you're in
local QUEST_MAP = { grey = 0.25, light = 0.44 } -- behind the quests (questMap): only stronger
local COUNT_SHADE = { width = 62, here = 0.6, usual = 0.52 } -- on a map, under the heading's count
local LOOSE_INK = RGB("0c0c0e") -- under the headings with nothing round the list, in every theme

-- Our lines, in ThemeLines: strips of 32 px in 512, each 8 units high with the line in the middle: the title's, and a faint one at the foot of a
-- heading (the one between them in each theme isn't used any more). That one takes only the middle of its strip, stretched over whole rows of
-- pixels: headings lie anywhere between two rows, where a strip would come out thin under one zone and thick under the next. thick: how much of a unit it is.
local LINE = { title = 0, foot = 2, height = 8, share = 32 / 512, thick = 0.56 }
-- An open zone's quests sunk in between the headings (zoneStyle): a dark floor under the zone's map, the shadow that the heading over them and the
-- sides throw on it (ThemeSunkTop, ThemeSunkSide; `top` and `side` units of it, `shade` and `edge` at their darkest), and at the foot the edge of
-- the next heading, `ledge` units of it in the light with a dark hairline under it. face: how much lighter the headings get.
local SUNK = { floor = 0.5, top = 36, shade = 0.76, side = 22, edge = 0.42, ledge = 2.2, light = 0.32, hair = 0.3, face = 0.05 }
-- What a theme's title bar can have in the place of the picture, in the theme's colours. Each is a picture of the whole bar, which stretches
-- with it (tools/title_bars.py). rim: glass, with light along its edge.
F.TITLE_BARS = {
	{ key = "glass", name = "Frosted glass", file = "TitleGlass", rim = true },
	{ key = "silk", name = "Silk", file = "TitleSilk" },
	{ key = "two", name = "Two colours", file = "TitleTwo" },
}
for _, art in pairs(ART) do
	art.bars = {}
	for _, bar in ipairs(F.TITLE_BARS) do
		art.bars[bar.key] = { files = { MEDIA .. bar.file .. art.name }, rim = bar.rim }
	end
end
local BAR = { width = 256, height = 32 }
-- How bright the light on that edge is, from the upper left: from the left to the right of each piece. steady: how far along the top it stays as bright.
local RIM = { thick = 0.8, steady = 0.25, top = { 0.545, 0.27 }, steadyEnds = { 0.545, 0.545 }, bottom = { 0.14, 0.3 }, left = { 0.3, 0.3 }, right = { 0.18, 0.18 },
	corners = { { 0.3, 0.545 }, { 0.27, 0.18 }, { 0.3, 0.14 }, { 0.3, 0.18 } } } -- in the order of F.SetRingTexture
local LEAST = 0.62 -- how bright the strongest part of a colour is at least: a dark one of the player's own would hide the lines
local SHADES = 4 -- how many title shades ThemeShade has room for, one under the other
local FOOT_ALPHA = 0.8

local TITLE_FOOT = 24.4 -- where the picture ends, below the frame's top; its line lies just under that
local TITLE_LINE = TITLE_FOOT + 0.56
local LIGHT = { height = 480, alpha = 0.245 } -- the light under the title: its picture's height, and its brightest
local LIGHT_LOOSE = 0.8 -- under one zone's quests with no background, this much of it
local BAND, HAIR, SIDE = 0.45, 0.8, 0.12 -- how dark a band, the hairline at its foot and the sides of an open zone get
local SIDE_WIDTH = 22
local STRIP, BED = 0.86, 0.95 -- with nothing round the list: how solid the ground is under headings, and under quests
local EDGE = 0.2 -- the bands stop this much short of the border, which has a soft inside
local FOOT = 8 -- how far the frame goes past the last row, at a zonePad of 7 (PAD)
local LOOSE_FOOT = 8 -- with nothing round the list, how far below the frame its ground may go
local LOOSE_REACH = 14 -- and how far it goes past the list's sides; the light round the largest icon goes 10 past it
local SOFT = { width = 48, height = 24, corner = 13 } -- its picture, in units
-- How far a zone's ground then goes under the headings over and under it. Both end softly there: at 3 the two make up one solid ground,
-- and with less the world shows between them as a gap.
local JOIN = 3
local FOLLOW = 3 -- how far the light on a quest goes past it, up and down
local WHITE = { 1, 1, 1 }
local SEARCHING = { 0.30, 0.30, 0.34 } -- what the title picture is dimmed to behind the search box

-- What the list is drawn with: the theme's that is on; on the plain tracker FRAMED with a border or a background you can see, and nil
-- without either, where its headings only have their own rule (Tracker/TrackerZones.lua).
function F.ThemeArt()
	return ART[Q.ThemeKey()] or (Q.Get("border") or F.Darkness() > 0) and FRAMED or nil
end

-- Whether open zones' quests lie sunk in: only in a list with headings to be sunk under, on a background to be sunk into.
function F.Sunken()
	return Q.Get("zoneStyle") == "sunken" and Q.Get("backdrop") and Q.db.grouping
end

------------------------------------------------------------------------------------------------------------------------
-- Drawing helpers
------------------------------------------------------------------------------------------------------------------------
local function Flat(owner, sublevel)
	return owner:CreateTexture(nil, "BACKGROUND", nil, sublevel)
end

local function Picture(owner, sublevel, file)
	local texture = Flat(owner, sublevel)
	texture:SetTexture(MEDIA .. file)
	return texture
end

local function Mask(owner, file)
	local mask = owner:CreateMaskTexture()
	mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	return mask
end

-- Cuts a texture's ends soft with `mask`, or no longer (nil).
local function Cut(texture, mask)
	if texture.cut ~= mask then
		if texture.cut then
			texture:RemoveMaskTexture(texture.cut)
		end
		if mask then
			texture:AddMaskTexture(mask)
		end
		texture.cut = mask
	end
end

-- One of the lines, in its own colours or, once the player has changed the zones' colour, in theirs.
local function DrawLine(texture, art, kind, color, alpha)
	local top, share = (art.line + LINE[kind]) * LINE.share, LINE.share
	if kind == "foot" then
		top, share = top + share * 15.5 / 32, share / 32
	end
	Paint.Crop(texture, 0, 1, top, top + share)
	Paint.Grey(texture, color ~= nil)
	if color then
		Paint.Tint(texture, color.r, color.g, color.b)
	else
		Paint.Tint(texture, 1, 1, 1)
	end
	Paint.Alpha(texture, alpha)
end

-- `height` units, or as near to it as an odd number of screen pixels is: a line in the middle of that fills a row of them.
local function LineHeight(texture)
	local perUnit = Q.Tracker.PixelsPerUnit(texture:GetParent())
	return (2 * math.floor(LINE.height * perUnit / 2) + 1) / perUnit
end

-- The line under the title is placed to the pixel, or it would be sharp or soft by where it happens to fall.
local function Crisp(texture)
	if texture.SetSnapToPixelGrid then
		texture:SetSnapToPixelGrid(true)
		texture:SetTexelSnappingBias(0)
	end
end

-- From one side of a frame to the other, `up` over its foot and `thick` units high, in whole rows of pixels. Returns how solid to draw it: a line
-- of one and a half pixels takes two rows, each that much fainter.
local function PlaceLine(line, frame, thick, up, pixel)
	thick = thick / pixel
	local rows = math.max(1, math.floor(thick + 0.5))
	if line.up ~= up or line.pixel ~= pixel then
		line.up, line.pixel = up, pixel
		line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, up)
		line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, up)
		line:SetHeight(rows * pixel)
	end
	return math.min(1, thick / rows)
end

-- The player's own colour for the zones, light enough for a line. nil: the theme's, or the plain tracker's own.
local function ZoneTint()
	local own = Q.Look() and Q.IsFollowing("zoneLine") and "zoneLine" or not Q.Look() and Q.IsChanged("colorZone") and "colorZone"
	local color = own and Q.Color(own) or nil
	local most = color and math.max(color.r, color.g, color.b)
	if not most or most >= LEAST then
		return color
	elseif most == 0 then
		return { r = LEAST, g = LEAST, b = LEAST } -- black has no colour to keep
	end
	local up = LEAST / most
	return { r = color.r * up, g = color.g * up, b = color.b * up }
end

-- One dark colour, fading out from `from` to `to` (its opacity at either end).
local function Fade(texture, orientation, color, from, to)
	Paint.Shade(texture, orientation, color[1], color[2], color[3], from, color[1], color[2], color[3], to)
end

-- A soft-edged piece of ground: nine pieces of one picture that hang from the frame's sides.
local function Soft(owner)
	local ground = { pieces = {}, laid = {} }
	local cut = SOFT.corner
	local across = { { "LEFT", 0, cut / SOFT.width }, { nil, cut / SOFT.width, 1 - cut / SOFT.width }, { "RIGHT", 1 - cut / SOFT.width, 1 } }
	-- The picture is lower than two corners, so they meet in its middle.
	local down = { { "TOP", 0, 0.5 }, { nil, 0.5, 0.5 }, { "BOTTOM", 0.5, 1 } }
	for row, y in ipairs(down) do
		for column, x in ipairs(across) do
			local texture = Picture(owner, -8, "ThemeSoft")
			texture:SetTexCoord(x[2], x[3], y[2], y[3])
			ground.pieces[(row - 1) * 3 + column] = { texture = texture, x = x[1], y = y[1] }
		end
	end
	-- `height`: the least it is tall. Its corners shrink to fit that.
	function ground:Paint(color, alpha, height)
		if not Paint.Changed(self.laid, color[1], color[2], color[3], alpha, height) then
			return
		end
		local tall = math.min(SOFT.height / 2, height / 2)
		for _, piece in ipairs(self.pieces) do
			local texture = piece.texture
			texture:SetVertexColor(color[1], color[2], color[3], alpha)
			texture:ClearAllPoints()
			if piece.x and piece.y then
				texture:SetPoint(piece.y .. piece.x)
				texture:SetSize(cut, tall)
			elseif piece.y then
				texture:SetPoint(piece.y .. "LEFT", cut, 0)
				texture:SetPoint(piece.y .. "RIGHT", -cut, 0)
				texture:SetHeight(tall)
			elseif piece.x then
				texture:SetPoint("TOP" .. piece.x, 0, -tall)
				texture:SetPoint("BOTTOM" .. piece.x, 0, tall)
				texture:SetWidth(cut)
			else
				texture:SetPoint("TOPLEFT", cut, -tall)
				texture:SetPoint("BOTTOMRIGHT", -cut, tall)
			end
		end
	end
	function ground:SetShown(shown)
		for _, piece in ipairs(self.pieces) do
			Paint.Shown(piece.texture, shown)
		end
	end
	return ground
end

------------------------------------------------------------------------------------------------------------------------
-- The title: its picture, our shade over it, and the line under it
------------------------------------------------------------------------------------------------------------------------
local Title = {}
Title.__index = Title
local COUNT_REACH = 75 -- from where the shade behind the number of quests begins to the number's right end, where it is whole

-- How far it goes past the list on every side (to the inside of the border, or the panel's edge), whether nothing is round the list,
-- whether it has no background, and the radius of its corners. `look` is what a panel's shape was read into (FrameBorder.lua, F.ReadShape).
function F.ThemeStand(look)
	if not look.shown and not look.border then
		return LOOSE_REACH, true, true, 0
	end
	local inside = look.border and look.inside or 0
	return look.pad - inside, false, not look.shown, math.max(0, look.radius - inside)
end

-- `owner` carries it; its line is drawn over everything else of the owner's background.
function F.NewThemeTitle(owner)
	local title = setmetatable({ owner = owner, pieces = {}, masks = {}, laid = {}, dim = 0, shades = {}, shaded = {} }, Title)
	title.line = owner:CreateTexture(nil, "BORDER")
	title.line:SetTexture(MEDIA .. "ThemeLines")
	Crisp(title.line)
	title.line:Hide()
	return title
end

function Title:Piece(index, sublevel)
	local piece = self.pieces[index]
	if not piece then
		piece = Flat(self.owner, sublevel)
		self.pieces[index] = piece
	end
	return piece
end

-- A round corner: a quarter of a circle, cut out of the piece that lies there.
function Title:Corner(index, x, y, radius)
	local mask = self.masks[index] or Mask(self.owner, CIRCLE)
	self.masks[index] = mask
	Paint.Center(mask, x, y, self.owner)
	Paint.Size(mask, 2 * radius, 2 * radius)
	return mask
end

-- Where the title goes on a list `width` wide and `tall` from (x, y): from the inside of the panel's edge to its foot, `more` lower down.
function Title:Place(art, look, x, y, width, tall, more, folded, line)
	if look.title then
		self:Bare()
		self.framed = self.framed or F.NewFramedTitle(self.owner)
		self.framed:Layout(look.title, look, x, y, width, tall, 1 - (line or 1))
		return
	elseif self.framed then
		self.framed:Hide()
	end
	local reach, loose, _, radius = F.ThemeStand(look)
	local edge = loose and 0 or reach
	self.side = reach
	self:Layout(art, x - reach, y - edge, width + 2 * reach, TITLE_FOOT + edge + (more or 0), radius, folded, line or 1, loose)
end

-- The same as a minimised tracker has it, with nothing under it: from the list's top at y down over `height`, and to the border below.
function Title:Fold(art, look, x, y, width, height)
	local reach, loose = F.ThemeStand(look)
	self:Place(art, look, x, y, width, height, height - TITLE_FOOT + (loose and 0 or reach), true, 0)
end

-- The colour at pixel `x` of a picture, between the tint at `index` and the next.
local function Between(tints, index, x)
	local one, other = tints[index], tints[index + 1]
	local from, to = one[2], other[2]
	if from == to then
		return from
	end
	local share = (x - one[1]) / (other[1] - one[1])
	return { from[1] + (to[1] - from[1]) * share, from[2] + (to[2] - from[2]) * share, from[3] + (to[3] - from[3]) * share }
end

-- Lays it over `width` by `height` units from (x, y), counted from the owner's top-left corner. radius: its upper corners', and
-- with `folded` (nothing under it) the lower ones' too. line: how much of the line under it shows. `loose`: soft ends in the place
-- of corners. What is drawn is the player's choice: the art's picture with its shade, one of F.TITLE_BARS, or nothing.
function Title:Layout(art, x, y, width, height, radius, folded, line, loose)
	local owner, pick = self.owner, Q.Get("titlePicture")
	local picture, bar = art.picture, art.bars and art.bars[pick]
	if width <= 0 or height <= 0 then
		return
	end
	if not Paint.Changed(self.laid, art, pick, x, y, width, height, radius, folded, line, loose, Q.Tracker.PixelsPerUnit(owner)) then
		return
	end
	-- What of the game's picture shows: always the same height for the same bar, more of its sides on a wider tracker.
	local scale = picture.wide / USUAL -- pixels a unit
	local wide = math.min(width * scale, picture.to - picture.from)
	scale = wide / width
	local left = math.max(picture.from, math.min(picture.to - wide, picture.middle - wide / 2))
	local top = picture.foot - height * scale
	local rise = scale -- pixels a unit, down
	local files, across, down = picture.files, picture.size[1], picture.size[2]
	if bar then
		files, across, down = bar.files, BAR.width, BAR.height
		left, top, scale, rise = 0, 0, across / width, down / height
	end
	-- The bar in pieces: a column between its corners, and either side above, beside and below them.
	local r = loose and 0 or math.max(0, math.min(radius, width / 2, folded and height / 2 or height))
	local right = width - r
	local cuts = { { r, 0, right - r, height } }
	if r > 0 then
		local low = folded and height - r or height
		cuts[2], cuts[3] = { 0, r, r, low - r }, { right, r, r, low - r }
		cuts[4] = { 0, 0, r, r, self:Corner(1, x + r, y + r, r) }
		cuts[5] = { right, 0, r, r, self:Corner(2, x + right, y + r, r) }
		if folded then
			cuts[6] = { 0, low, r, r, self:Corner(3, x + r, y + low, r) }
			cuts[7] = { right, low, r, r, self:Corner(4, x + right, y + low, r) }
		end
	end
	if pick == "none" then
		cuts = {}
	end
	local ends
	if loose then
		self.ends = self.ends or Mask(owner, MEDIA .. "ThemeEnds")
		Place(self.ends, x, y, width, height, owner)
		ends = self.ends
	end
	local used = 0
	local function Lay(cut, from, to, sublevel)
		used = used + 1
		local piece = self:Piece(used, sublevel)
		piece:SetDrawLayer("BACKGROUND", sublevel)
		Cut(piece, cut[5] or ends)
		Place(piece, x + from, y + cut[2], to - from, cut[4], owner)
		return piece
	end
	local tints = not bar and picture.tints or nil
	for _, cut in ipairs(cuts) do
		for index, file in ipairs(files) do
			for stretch = 1, tints and #tints - 1 or 1 do
				-- What of this piece this file covers, and of that the stretch between two of its tints.
				local first, last = (index - 1) * across, index * across
				if tints then
					first, last = math.max(first, tints[stretch][1]), math.min(last, tints[stretch + 1][1])
				end
				local from, to = math.max(cut[1], (first - left) / scale), math.min(cut[1] + cut[3], (last - left) / scale)
				if to - from > 0.01 and cut[4] > 0.01 then
					local piece = Lay(cut, from, to, -4)
					piece:SetTexture(file)
					piece:SetTexCoord((left + from * scale) / across - index + 1, (left + to * scale) / across - index + 1,
						(top + cut[2] * rise) / down, (top + (cut[2] + cut[4]) * rise) / down)
					piece:SetDesaturation(bar and 0 or picture.grey)
					if tints then
						piece.tint, piece.goes = Between(tints, stretch, left + from * scale), Between(tints, stretch, left + to * scale)
					else
						piece.tint, piece.goes = bar and WHITE or picture.tint, nil
					end
				end
			end
		end
		if not bar and cut[3] > 0.01 and cut[4] > 0.01 then
			local piece = Lay(cut, cut[1], cut[1] + cut[3], -3)
			local inset = 0.5 / 64 / SHADES -- half a pixel, so the next theme's never blends in
			local first = art.shade / SHADES + inset
			local tall = 1 / SHADES - 2 * inset
			piece:SetTexture(MEDIA .. "ThemeShade")
			piece:SetTexCoord(cut[1] / width, (cut[1] + cut[3]) / width, first + cut[2] / height * tall,
				first + (cut[2] + cut[4]) / height * tall)
			piece:SetDesaturation(0)
			piece.tint, piece.goes = WHITE, nil
		end
	end
	for index = used + 1, #self.pieces do
		Paint.Hide(self.pieces[index])
	end
	self.used = used
	self:Rim(bar and bar.rim and not loose, x, y, width, height, r, folded)
	self:Dim(self.dim)
	self.at = { art = art, x = x, y = y, width = width, cuts = cuts, ends = ends }
	self:DrawCountShade()
	self.line:SetShown(line > 0)
	if line > 0 then
		DrawLine(self.line, art, "title", nil, line)
		Cut(self.line, loose and self:LineEnds() or nil)
		self.line:ClearAllPoints()
		self.line:SetPoint("LEFT", owner, "TOPLEFT", x, -(y + height + TITLE_LINE - TITLE_FOOT))
		self.line:SetSize(width, LineHeight(self.line))
	end
end

-- The light on a glass bar's edge, round its corners; it takes the pieces away when there is none (`shown`).
function Title:Rim(shown, x, y, width, height, radius, folded)
	local rim = self.rim
	if not shown then
		for _, piece in ipairs(rim or {}) do
			Paint.Hide(piece)
		end
		return
	end
	local owner = self.owner
	if not rim then
		rim = {}
		for index = 1, 9 do
			rim[index] = Flat(owner, -1)
			rim[index]:SetBlendMode("ADD")
		end
		self.rim = rim
	end
	local thick = math.max(RIM.thick, 1 / Q.Tracker.PixelsPerUnit(owner))
	local right, foot = x + width, y + height
	for corner = 1, 4 do
		local piece, round = rim[corner], (corner <= 2 or folded) and radius > thick and radius or 0
		piece.ends = RIM.corners[corner]
		local ratio = round > 0 and 1 - thick / round or 0
		if piece.ratio ~= ratio then -- not on every frame as the bar folds up
			piece.ratio = ratio
			F.SetRingTexture(piece, corner, ratio)
		end
		Place(piece, corner % 2 == 1 and x or right - round, corner <= 2 and y or foot - round, round, round, owner)
	end
	local upper = radius > thick and radius or 0
	local lower = folded and upper or 0
	local steady = math.max(upper, width * RIM.steady)
	local function Lay(index, ends, px, py, wide, tall)
		rim[index].ends = ends
		Place(rim[index], px, py, wide, tall, owner)
	end
	Lay(5, RIM.steadyEnds, x + upper, y, steady - upper, thick)
	Lay(6, RIM.top, x + steady, y, width - upper - steady, thick)
	Lay(7, RIM.bottom, x + lower, foot - thick, width - 2 * lower, thick)
	local from, to = math.max(upper, thick), math.max(lower, thick)
	Lay(8, RIM.left, x, y + from, thick, height - from - to)
	Lay(9, RIM.right, right - thick, y + from, thick, height - from - to)
end

-- A gentle shade behind the number of quests in your log, which stands beside `buttons` of the buttons at the right; nil for none.
function Title:ShadeCount(buttons)
	self.buttons = buttons
	self:DrawCountShade()
end

-- It has the title's own round corners and soft ends, so it is in as many pieces.
function Title:DrawCountShade()
	local at, buttons, shades = self.at, self.buttons, self.shades
	if not Paint.Changed(self.shaded, at, buttons) then
		return
	end
	local used = 0
	if at and buttons then
		local whole = at.width - self.side - F.COUNT_RIGHT - buttons * F.BUTTON_STEP
		local first = whole - COUNT_REACH
		local function Lay(cut, from, to, left, right)
			from, to = math.max(cut[1], from), math.min(cut[1] + cut[3], to)
			if to - from > 0.01 and cut[4] > 0.01 then
				used = used + 1
				local piece = shades[used] or Picture(self.owner, -2, "ThemeCount")
				shades[used] = piece
				Cut(piece, cut[5] or at.ends)
				Place(piece, at.x + from, at.y + cut[2], to - from, cut[4], self.owner)
				piece:SetTexCoord(left or (from - first) / COUNT_REACH, right or (to - first) / COUNT_REACH, 0, 1)
				piece:SetVertexColor(at.art.dark[1], at.art.dark[2], at.art.dark[3])
			end
		end
		for _, cut in ipairs(at.cuts) do
			Lay(cut, first, whole)
			Lay(cut, whole, at.width, 1, 1)
		end
	end
	for index = used + 1, #shades do
		Paint.Hide(shades[index])
	end
end

function Title:LineEnds()
	if not self.lineEnds then
		self.lineEnds = Mask(self.owner, MEDIA .. "ThemeEnds")
		self.lineEnds:SetAllPoints(self.line)
	end
	return self.lineEnds
end

-- How far the picture steps back for the search box: 0 not at all, 1 all the way.
function Title:Dim(share)
	self.dim = share
	local r, g, b = 1 + (SEARCHING[1] - 1) * share, 1 + (SEARCHING[2] - 1) * share, 1 + (SEARCHING[3] - 1) * share
	for index = 1, self.used or 0 do
		local piece = self.pieces[index]
		local tint, goes = piece.tint, piece.goes
		if goes then -- from one colour to another
			Paint.Gradient(piece, "HORIZONTAL", tint[1] * r, tint[2] * g, tint[3] * b, 1, goes[1] * r, goes[2] * g, goes[3] * b, 1)
		else
			piece:SetVertexColor(tint[1] * r, tint[2] * g, tint[3] * b)
		end
	end
	for index, piece in ipairs(self.rim or {}) do
		local ends = piece.ends
		local Draw = index <= 4 and Paint.Grade or Paint.Shade -- a corner is a picture
		Draw(piece, "HORIZONTAL", 1, 1, 1, ends[1] * r, 1, 1, 1, ends[2] * r)
	end
end

function Title:Hide()
	if self.framed then
		self.framed:Hide()
	end
	self:Bare()
end

-- Only its own pieces.
function Title:Bare()
	Paint.HideAll(self.pieces)
	self:Rim(false)
	self.line:Hide()
	wipe(self.laid)
	self.at = nil
	self:DrawCountShade()
end

------------------------------------------------------------------------------------------------------------------------
-- The list: bands behind the zone headings and the ground under the quests of the open ones. `field` is a frame as wide as they
-- are; every piece takes its width from that, and its height and place from the rows it belongs to.
------------------------------------------------------------------------------------------------------------------------
local List = {}
List.__index = List
F.ThemeList = List -- FrameLineMap.lua's is another of these

function F.NewThemeList(field)
	-- Its lower corners are as round as the border's: masks for everything on it. PlaceField sizes them.
	field.corners = {}
	for index, file in ipairs({ "FxCornerL", "FxCornerR" }) do
		local mask = field:CreateMaskTexture()
		mask:SetTexture(MEDIA .. file, "CLAMP", "CLAMP") -- past its picture it goes on as it is at the edge
		mask:SetPoint(index == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT")
		mask:SetSize(1, 1)
		field.corners[index] = mask
	end
	return setmetatable({ field = field, bands = {}, beds = {}, runs = {} }, List)
end

function List:Round(texture)
	for _, mask in ipairs(self.field.corners) do
		texture:AddMaskTexture(mask)
	end
	return texture
end

-- A frame on the field, the one at `index` of the pool `list`. zone: the key of the zone it is for, if any. The one that drew that zone
-- last is moved there, with its map still on it; else one whose zone isn't among the `wanted`, which would have to be drawn again.
function List:Take(list, index, make, zone, wanted)
	local from = index
	if zone then
		local spare
		from = nil
		for other = index, #list do
			local drew = list[other].drew
			if drew == zone then
				from = other
				break
			elseif not spare and not wanted[drew or ""] then
				spare = other
			end
		end
		from = from or spare or #list + 1
	end
	list[index], list[from] = list[from], list[index]
	local frame = list[index]
	if not frame then
		frame = CreateFrame("Frame", nil, self.field)
		frame:SetFrameLevel(self.field:GetFrameLevel())
		frame:SetPoint("LEFT")
		frame:SetPoint("RIGHT")
		make(frame, self)
		list[index] = frame
	end
	frame.drew = zone
	frame:Show()
	return frame
end

-- Hangs a frame between two rows: from `down` units below a side of the one to `further` below a side of the other.
local function Hang(frame, above, side, down, below, foot, further)
	frame.hung = frame.hung or {}
	if Paint.Changed(frame.hung, above, side, down, below, foot, further) then
		frame:SetPoint("TOP", above, side, 0, -down)
		frame:SetPoint("BOTTOM", below, foot, 0, -further)
	end
end

-- A frame that isn't needed goes off the rows it hung from, which are used again elsewhere.
local function Spare(list, used)
	for index = used + 1, #list do
		local frame = list[index]
		frame:Hide()
		if frame.hung and frame.hung[1] then
			wipe(frame.hung)
			frame:ClearAllPoints()
			frame:SetPoint("LEFT")
			frame:SetPoint("RIGHT")
		end
	end
end

-- Ties a frame to the row it belongs to, so that it fades with it (Tracker/TrackerMotion.lua), or to none.
local function Belong(frame, row)
	if frame.row and frame.row.qcBand == frame then
		frame.row.qcBand = nil
	end
	frame.row = row
	if row then
		row.qcBand = frame
		frame:SetAlpha(row:GetAlpha())
	end
end

List.Hang, List.Spare, List.Belong = Hang, Spare, Belong

local function MakeBand(band, list)
	band.list = list
	band.map = F.NewZoneMap(band, false, { corners = list.field.corners })
	band:SetScript("OnSizeChanged", function()
		band.map:Fit()
	end)
	band.ink = Flat(band, -7) -- the map is at -6 to -1 (FrameMap.lua)
	band.ink:SetAllPoints()
	band.hair = Flat(band, 0)
	band.hair:SetPoint("BOTTOMLEFT")
	band.hair:SetPoint("BOTTOMRIGHT")
	band.line = Picture(band, 2, "ThemeLines")
	list:Round(band.ink)
	list:Round(band.hair)
	list:Round(band.line)
end

local function MakeRun(run)
	run.soft = Soft(run)
end

-- The light under the title, on one zone's quests: how much of it depends on how tall that is.
local function LightHeight(light, height)
	light:SetTexCoord(0, 1, 0, math.min(1, height / LIGHT.height))
end

-- The shadow under a heading, on one zone's quests: of a zone lower than that only what there is room for.
local function ShadeHeight(shade, height)
	height = math.max(1, math.min(SUNK.top, height))
	shade:SetHeight(height)
	shade:SetTexCoord(0, 1, 0, height / SUNK.top)
end

local function MakeBed(bed, list)
	bed.map = F.NewZoneMap(bed, true, { corners = list.field.corners })
	bed:SetScript("OnSizeChanged", function(_, _, height)
		bed.map:Fit()
		if bed.light then
			LightHeight(bed.light, height)
		end
		if bed.sunk then
			ShadeHeight(bed.sunk.top, height)
		end
	end)
	bed.sides = {}
	for index, side in ipairs({ "LEFT", "RIGHT" }) do
		local shade = Flat(bed, 0)
		shade:SetPoint("TOP" .. side)
		shade:SetPoint("BOTTOM" .. side)
		shade:SetWidth(SIDE_WIDTH)
		bed.sides[index] = list:Round(shade)
	end
end

-- room: how far it goes past `region` above and below, for one so thin that the mask's soft top and foot would take some of it.
function List:Ends(frame, region, room)
	if not frame.ends then
		frame.ends = Mask(frame, MEDIA .. "ThemeEnds")
		frame.ends:SetPoint("TOPLEFT", region, 0, room or 0)
		frame.ends:SetPoint("BOTTOMRIGHT", region, 0, -(room or 0))
	end
	return frame.ends
end

-- How a zone's map is drawn on its heading: how strong, how grey, its tint and how light, for Map:Draw; and how far it is on its way to its
-- usual strength. A closed zone's is fainter, and as strong as an open one's while the mouse is on it.
function F.HeadMapLook(zone)
	local strength = Q.MapStrength("headMap")
	local usual = math.min(1, strength / HEAD_MAP.usual) -- how far it is on its way there, and past it
	local past = math.max(0, (strength - HEAD_MAP.usual) / (1 - HEAD_MAP.usual))
	local function Between(range)
		return range[1] + (range[2] - range[1]) * past
	end
	local lit = zone.here or zone.open or zone.row.isHighlighted
	return usual * Between(lit and HEAD_MAP.open or HEAD_MAP.closed), Between(zone.here and HEAD_MAP.greyHere or HEAD_MAP.grey),
		zone.here and WHITE or HEAD_MAP.tint, Between(HEAD_MAP.light), usual
end

-- Returns whether there is one.
function List:DrawHeadMap(band)
	local zone = band.zone
	local alpha, grey, tint, light = F.HeadMapLook(zone)
	return band.map:Draw(Q.ZoneArt(zone.name), zone.row:GetHeight(), alpha, grey, tint, light, band.loose)
end

-- closed: it ends at the border, which is its line; one of its own just over that would double it.
function List:DrawBand(band, art, zone, loose, closed)
	local ink, dark = art.ink, art.dark
	local over = art.clear and Q.MapStrength("headMap") > 0 and Q.PictureBehind()
	Paint.Shown(band.ink, not loose and (over or not art.clear))
	Paint.Flat(band.ink, ink[1], ink[2], ink[3], over and OVER_PICTURE or BAND)
	-- Quests that are sunk in under it have its shadow there, and no line.
	local ruled = art.rule and not self.sunk
	local lined = not (closed or ruled or self.sunk and zone.open)
	Paint.Shown(band.hair, lined and not loose)
	Paint.Shown(band.line, lined)
	Paint.Flat(band.hair, dark[1], dark[2], dark[3], HAIR)
	local pixel = 1 / Q.Tracker.PixelsPerUnit(band) -- the hairline takes the last row of them, and the faint line the next
	Paint.Size(band.hair, nil, pixel)
	DrawLine(band.line, art, "foot", self.tint, FOOT_ALPHA * PlaceLine(band.line, band, LINE.thick, pixel, pixel))
	Cut(band.line, loose and self:Ends(band, band.line, LINE.height / 2) or nil)
	if ruled and not band.rule then
		band.rule = self:Round(Flat(band, 2))
		band.rule:SetPoint("BOTTOMLEFT")
		band.rule:SetPoint("BOTTOMRIGHT")
	end
	if band.rule then -- as the plain tracker's own, but from edge to edge
		local color = Q.Color("colorZone")
		Paint.Shown(band.rule, ruled and not closed)
		Paint.Size(band.rule, nil, math.max(1, math.ceil(1 / pixel - 0.01)) * pixel)
		Paint.Flat(band.rule, color.r, color.g, color.b, Q.Tracker.RULE_ALPHA)
	end

	band.zone, band.loose = zone, loose
	-- Its count reads on any map. With nothing round the list the map ends before that.
	local shaded = self:DrawHeadMap(band) and not loose
	if shaded and not band.shade then
		band.shade = self:Round(Flat(band, 0))
		band.shade:SetPoint("TOPRIGHT")
		band.shade:SetPoint("BOTTOMRIGHT")
		band.shade:SetWidth(COUNT_SHADE.width)
	end
	if band.shade then
		Paint.Shown(band.shade, shaded)
		Fade(band.shade, "HORIZONTAL", ink, 0, zone.here and COUNT_SHADE.here or COUNT_SHADE.usual)
	end
end

-- How the map behind a zone's quests is drawn, for Map:Draw.
function F.QuestMapLook()
	return Q.MapStrength("questMap"), QUEST_MAP.grey, WHITE, QUEST_MAP.light
end

-- The zone's map behind its quests, unless an effect draws that (FrameEffects.lua).
local function DrawQuestMap(bed, hidden)
	local art = not hidden and bed.heading and Q.ZoneArt(bed.zone.name)
	local alpha, grey, tint, light = F.QuestMapLook()
	bed.map:Draw(art, bed.heading, alpha, grey, tint, light, bed.loose)
end

-- An effect draws the map on this one of its grounds itself (nil: on none).
function List:HideMap(bed)
	local before = self.mapless
	if before ~= bed then
		self.mapless = bed
		if before and before:IsShown() then
			DrawQuestMap(before)
		end
		if bed then
			DrawQuestMap(bed, true)
		end
	end
end

-- What a zone's quests are sunk in, or nothing of it. It is part of their ground, so it fades with that as the zone folds. The edge at its foot is the
-- next heading's (`followed`); the last zone goes into the border.
function List:DrawSunk(bed, art, followed)
	local sunk = bed.sunk
	if not sunk then
		if not self.sunk then
			return
		end
		sunk = { floor = Flat(bed, -7), top = Picture(bed, 0, "ThemeSunkTop"), left = Picture(bed, 0, "ThemeSunkSide"), right = Picture(bed, 0, "ThemeSunkSide"),
			ledge = Flat(bed, 1), hair = Flat(bed, 2) }
		bed.sunk = sunk
		sunk.floor:SetAllPoints() -- under the map, which stays as clear as it is set
		sunk.top:SetPoint("TOPLEFT")
		sunk.top:SetPoint("TOPRIGHT")
		for _, side in ipairs({ "left", "right" }) do
			sunk[side]:SetPoint("TOP" .. side:upper())
			sunk[side]:SetPoint("BOTTOM" .. side:upper())
			sunk[side]:SetWidth(SUNK.side)
		end
		sunk.right:SetTexCoord(1, 0, 0, 1)
		for _, texture in pairs(sunk) do
			self:Round(texture)
		end
	end
	for name, texture in pairs(sunk) do
		Paint.Shown(texture, self.sunk and (followed or name ~= "ledge" and name ~= "hair"))
	end
	if not self.sunk then
		return
	end
	Paint.Flat(sunk.floor, 0, 0, 0, SUNK.floor)
	Paint.Tint(sunk.top, 0, 0, 0, SUNK.shade)
	Paint.Tint(sunk.left, 0, 0, 0, SUNK.edge)
	Paint.Tint(sunk.right, 0, 0, 0, SUNK.edge)
	ShadeHeight(sunk.top, bed:GetHeight() or 0)
	if followed then
		local pixel, dark = 1 / Q.Tracker.PixelsPerUnit(bed), art.dark
		local r, g, b = art.ledge[1], art.ledge[2], art.ledge[3]
		if self.tint then
			r, g, b = self.tint.r, self.tint.g, self.tint.b
		end
		Paint.Flat(sunk.ledge, r, g, b, SUNK.light * PlaceLine(sunk.ledge, bed, SUNK.ledge, 0, pixel))
		PlaceLine(sunk.hair, bed, pixel, 0, pixel)
		Paint.Flat(sunk.hair, dark[1], dark[2], dark[3], SUNK.hair)
	end
end

-- The light on the headings that quests are sunk in between: over the whole list, under all that is on it.
function List:DrawFace(art)
	local face = self.face
	if self.sunk and not face then
		face = self:Round(Flat(self.field, -8))
		face:SetAllPoints()
		face:SetBlendMode("ADD")
		self.face = face
	end
	if face then
		Paint.Shown(face, self.sunk)
		Paint.Flat(face, art.face[1], art.face[2], art.face[3], SUNK.face)
	end
end

-- heading: how tall the zone's heading over it is. followed: another zone comes after it.
function List:DrawBed(bed, art, zone, heading, followed, loose, bare)
	local lit = bare and art.light ~= nil
	bed.zone, bed.heading, bed.loose = zone, heading, loose
	DrawQuestMap(bed, self.mapless == bed)
	self:DrawSunk(bed, art, followed)
	for index, shade in ipairs(bed.sides) do
		Paint.Shown(shade, not loose and not art.clear and not self.sunk)
		Fade(shade, "HORIZONTAL", art.dark, index == 1 and SIDE or 0, index == 1 and 0 or SIDE)
	end
	if loose then
		bed.soft = bed.soft or Soft(bed)
		bed.soft:Paint(art.ink, BED, SOFT.height)
	end
	if bed.soft then
		bed.soft:SetShown(loose)
	end
	-- A background of the theme's own has the light in it (Core/Backgrounds.lua); without one it is here.
	if lit and not bed.light then
		bed.light = self:Round(Flat(bed, -7))
	end
	if bed.light then
		bed.light:SetShown(lit)
		if lit then
			bed.light:SetTexture(MEDIA .. art.light)
			bed.light:SetAlpha(LIGHT.alpha * LIGHT_LOOSE)
			bed.light:ClearAllPoints()
			bed.light:SetPoint("TOPLEFT", 0, loose and -2 or 0)
			bed.light:SetPoint("BOTTOMRIGHT")
			Cut(bed.light, loose and self:Ends(bed, bed.light) or nil)
			LightHeight(bed.light, bed:GetHeight() or 0)
		end
	end
end

-- Draws it for `zones`, from the top: { row = the heading's region, open, name = the zone's key, here = you are in it }, or for a list
-- that isn't grouped one that is open with { top = its first row, gap = the space above that }. foot: what the last one's ground goes
-- down to, { region, side, how much further down, flush = the last heading, if its zone is closed, ends at the border }. `loose` and `bare` as F.ThemeStand has them.
function List:Layout(art, zones, foot, loose, bare)
	local bands, beds, runs = 0, 0, 0
	self.tint, self.sunk = ZoneTint(), not loose and F.Sunken() or false
	self:DrawFace(art)
	local from, to -- the soft strip under headings that touch: the row it starts at, and the last one so far
	local function EndRun()
		if from then
			runs = runs + 1
			local strip = self:Take(self.runs, runs, MakeRun)
			strip.soft:Paint(LOOSE_INK, STRIP, SOFT.height)
			Hang(strip, from, "TOP", -2, to, "BOTTOM", 2)
			from = nil
		end
	end
	local all, open = {}, {} -- the zones whose heading and whose quests are here
	for _, zone in ipairs(zones) do
		if zone.name then
			all[zone.name], open[zone.name] = true, zone.open
		end
	end
	for index, zone in ipairs(zones) do
		local heading
		if zone.row then
			bands = bands + 1
			local band = self:Take(self.bands, bands, MakeBand, zone.name, all)
			Hang(band, zone.row, "TOP", 0, zone.row, "BOTTOM", 0)
			self:DrawBand(band, art, zone, loose, foot.flush and index == #zones and not zone.open)
			heading = zone.row:GetHeight() -- the band's, which may only have its size a frame later
			band.wants = zone.row
			from, to = loose and (from or zone.row) or nil, zone.row
		end
		if zone.open then
			EndRun()
			beds = beds + 1
			local bed = self:Take(self.beds, beds, MakeBed, zone.name, open)
			local join = loose and JOIN or 0
			local above, side, down = zone.row or zone.top, zone.row and "BOTTOM" or "TOP", zone.row and -join or -zone.gap
			local nextZone = zones[index + 1]
			if nextZone then
				Hang(bed, above, side, down, nextZone.row, "TOP", join)
			else
				Hang(bed, above, side, down, foot[1], foot[2], foot[3] or 0)
			end
			self:DrawBed(bed, art, zone, heading, nextZone ~= nil, loose, bare)
			bed:SetAlpha(self.folding and self.folding[zone.name] and self.left or 1)
		end
	end
	EndRun()
	for index = 1, #self.bands do
		Belong(self.bands[index])
	end
	for index = 1, bands do
		Belong(self.bands[index], self.bands[index].wants)
	end
	Spare(self.bands, bands)
	Spare(self.beds, beds)
	Spare(self.runs, runs)
end

-- The ground of zones that fold goes as their quests fade out. zones: a set of their keys, and how much of it is left; nil once the list
-- is about to be laid out without them.
function List:Fold(zones, left)
	self.folding, self.left = zones, left
	for _, bed in ipairs(self.beds) do
		if zones and zones[bed.drew or ""] then
			bed:SetAlpha(left)
		end
	end
end

-- Lights the quest your arrow points to, from edge to edge; nil for none.
function List:Follow(art, row, loose)
	local glow = self.glow
	if not (row and art.follow) then
		if glow then
			Belong(glow)
			glow:Hide()
		end
		return
	end
	if not glow then
		glow = CreateFrame("Frame", nil, self.field)
		glow:SetFrameLevel(self.field:GetFrameLevel())
		glow:SetPoint("LEFT")
		glow:SetPoint("RIGHT")
		glow.light = self:Round(Picture(glow, 1, "ThemeGlow"))
		glow.light:SetAllPoints()
		self.glow = glow
	end
	local color, inset = Q.Color("hoverLight"), 0.5 / 32
	Paint.Crop(glow.light, 0, 1, (loose and 0.5 or 0) + inset, (loose and 1 or 0.5) - inset)
	Paint.Tint(glow.light, color.r, color.g, color.b, art.follow)
	Hang(glow, row, "TOP", -FOLLOW, row, "BOTTOM", FOLLOW)
	Belong(glow, row)
	glow:Show()
end

function List:Hide()
	for _, list in ipairs({ self.bands, self.beds, self.runs }) do
		for _, frame in ipairs(list) do
			Belong(frame)
			frame:Hide()
		end
	end
	if self.face then
		Paint.Shown(self.face, false)
	end
	self:Follow()
end

------------------------------------------------------------------------------------------------------------------------
-- Where it goes. `look` as for the title.
------------------------------------------------------------------------------------------------------------------------
-- Lays the frame that the bands are on (F.NewThemeList's `field`) round the list on `box`: from under the title down to the border.
local function PlaceField(frame, box, look)
	local reach, loose, _, radius = F.ThemeStand(look)
	reach = loose and reach or reach - EDGE
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", box, "TOPLEFT", -reach, -(TITLE_LINE + 0.56))
	local foot = loose and LOOSE_FOOT or reach
	frame:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", reach, -math.max(foot, TITLE_LINE + 1.56 - box:GetHeight())) -- minimised there is no list
	for _, mask in ipairs(frame.corners) do
		mask:SetSize(math.max(1, radius), math.max(1, radius))
	end
end
F.PlaceThemeField = PlaceField -- also for the settings window's samples

-- How far left of the list its view goes (F.PlaceList): the light round a focused icon goes as far as the bands, and as far without any.
function F.ThemeReach(look)
	return F.ThemeArt() and math.max(0, F.ThemeStand(look) - EDGE) or LOOSE_REACH
end

-- Whether nothing is round the tracker's list, no border and no background: a theme's or the plain one.
function F.ListLoose()
	return not F.ThemeArt() or select(2, F.ThemeStand(F.BackdropLook()))
end

-- How far below the frame's foot the list goes on: to the border. 0 with nothing round it.
function F.ThemeUnder(look)
	local reach, loose = F.ThemeStand(look)
	return F.ThemeArt() and not loose and math.max(0, reach - EDGE) or 0
end

-- The room over a zone's first quest and under its last: as set, and clear of the shadow over sunken quests and of the edge under them.
local PAD, SHADE = 7, 3 -- PAD: what FOOT and the headings' own room are drawn for, and the room where quests aren't by zone
local function Pad()
	return Q.db.grouping and Q.Get("zonePad") + (F.Sunken() and SHADE or 0) or PAD
end

-- The same in the plain list (Original), whose headings stand on a line of their own: over the first it is counted from that line, and under
-- the last one Zone spacing is there already. So there it is what is more than PAD that comes on top, or more than the quests are apart:
-- those of who had them further apart from before there was a padding stay where they were (Q.PadOriginal).
F.UNDER_LINE = 3 -- from the top of that line to where the heading's row ends
local function PlainMore()
	return Q.db.grouping and math.max(0, Q.Get("zonePad") - math.max(PAD, Q.Get("questGap") + F.UNDER_LINE)) or 0
end

-- How far the frame goes past the last quest: the last zone's room under it.
local function Foot()
	return FOOT + (F.ThemeArt() and Pad() - PAD or PlainMore())
end

-- How far the frame goes past the last row of its list. folded: that is a zone's heading, whose band then ends at the border.
function F.ListFoot(look, folded)
	local under = folded and F.ThemeUnder(look) or 0
	return under > 0 and -under or folded and FOOT or Foot()
end

-- The list's heights and gaps where its headings are bands, from the settings: a heading's band, the space above a zone's first quest (`zone`)
-- and under its last (`after`), under a zone that is folded (`folded`), and between quests.
--
-- They are the same in every module and with any quest icons, and at the usual Zone spacing nearly what the plain tracker has, so that the list hardly moves as another
-- one is put on (docs/decisions/themes.md). Less than the usual comes off the headings; what is more goes all round them.
local GAP = { usual = 10, band = 3, bare = 4 } -- bare: how much less `after` is where nothing shows where the heading's band starts
local MORE = { band = 0.3, zone = 0.3, after = 0.7 } -- how much of what is more than the usual goes where
function F.ThemeSpacing()
	local gap = math.max(4, Q.Get("zoneGap"))
	local more = math.max(0, gap - GAP.usual)
	local seen, pad = Q.Look() or F.Sunken() or Q.MapStrength("headMap") > 0, Pad()
	return { band = math.max(Q.Get("zoneSize"), Q.Get("fontSize") + 1) + math.min(gap, GAP.usual) + GAP.band + MORE.band * more,
		zone = pad + MORE.zone * more, after = (seen and pad or math.max(0, pad - GAP.bare)) + MORE.after * more,
		folded = 0, quest = Q.Get("questGap") }
end

-- How far a heading's map goes up over its row in the plain list, below a zone's quests (FrameLineMap.lua).
function F.PlainRise()
	return math.min(10, Q.Get("zoneGap") + 2)
end

-- And those of the plain list. All of a heading's room is over it, and with its map on that shows where it starts: the padding ends there.
function F.PlainSpacing()
	local gap = Q.Get("zoneGap")
	local after = gap + PlainMore()
	if Q.MapStrength("headMap") > 0 then
		after = math.max(after, F.PlainRise() + Q.Get("zonePad"))
	end
	return { zone = math.max(0, Q.Get("zonePad") - F.UNDER_LINE), after = after, folded = gap, quest = Q.Get("questGap") }
end

function F.Spacing()
	return (F.ThemeArt() and F.ThemeSpacing or F.PlainSpacing)()
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own
------------------------------------------------------------------------------------------------------------------------
local ROLL = 24 -- the bar becomes one that stands by itself over the last so many units of the frame rolling up

local host, header, scroll, headerHeight
local field, title, list -- the frame the bands are on, which cuts them off where the list is cut off; and the two kits
local on = false -- there is something to draw, and it is drawn
local countBeside -- Title:ShadeCount's, from before there is a title
local folding = 0 -- how far the bar is one that stands by itself: 0 to 1

-- `tall`: how tall the bar is.
function F.CreateTheme(frame, bar, view, tall)
	host, header, scroll, headerHeight = frame, bar, view, tall
end

-- The Quests bar covers what shows of its picture, so its words and icons stand in the middle of that.
local placed = {}
local function PlaceHeader(top, bottom)
	if Paint.Changed(placed, top, bottom) then
		header:SetPoint("TOPLEFT", 0, -top)
		header:SetPoint("TOPRIGHT", 0, -top)
		header:SetHeight(bottom - top)
	end
end

-- The frame is rolled up, or so nearly that the bar is in its lower corners too.
function F.BarAlone()
	return on and folding > 0.6
end

-- How tall a minimised tracker's frame is: with something round it the bar stays just as tall as it was over the list, so its picture ends
-- at the border below instead of at its line. The border goes past the frame on every side.
function F.BarHeight(look)
	local reach, loose = F.ThemeStand(look)
	return F.ThemeArt() and not loose and math.max(1, TITLE_FOOT - reach) or headerHeight
end

-- How far below the Quests bar its line ends: the search box stands on that.
function F.ThemeLineDrop()
	local style = on and F.BackdropLook().title
	return on and (style and style.rests or 2 * (TITLE_LINE - TITLE_FOOT)) * (1 - folding) or 0
end

local function LayoutTitle(art, look)
	local reach, loose = F.ThemeStand(look)
	folding = 1 - math.max(0, math.min(1, (host:GetHeight() - F.BarHeight(look)) / ROLL))
	local edge = loose and 0 or reach
	PlaceHeader(look.drop - edge, TITLE_FOOT)
	-- The title is drawn on the bar, whose top is the panel's own.
	title:Place(art, look, 0, edge - look.drop, host:GetWidth(), host:GetHeight(), 0, folding > 0.98, 1 - folding)
end

-- Lays the title and the bands' frame out for the look that is on and the frame's size, or takes them away (F.ThemeArt has none). `look` is
-- the tracker's own backdrop's. FrameBorder.lua calls it after each change, and whenever the frame changes size.
function F.LayoutTheme(look)
	local art = F.ThemeArt()
	if not art then
		if on then
			on, folding = false, 0
			title:Hide()
			list:Hide()
			F.SetEffect(host, field)
			F.ForgetFocus()
			PlaceHeader(0, headerHeight)
		end
		local reach = F.ThemeReach(look)
		F.PlaceList(reach, reach)
		return
	end
	if not title then
		field = CreateFrame("Frame", nil, host)
		field:SetClipsChildren(true)
		field:SetFrameLevel(host:GetFrameLevel() + 1)
		title, list = F.NewThemeTitle(header), F.NewThemeList(field)
		title:ShadeCount(countBeside)
		field.light = scroll
		F.FollowList()
	end
	on = true
	PlaceField(field, host, look)
	local _, loose, _, radius = F.ThemeStand(look)
	F.PlaceList(F.ThemeReach(look))
	LayoutTitle(art, look)
	F.SetEffect(host, field, loose, radius)
end

-- The number of quests was placed (FrameTitle.lua).
function F.ShadeCount(buttons)
	countBeside = buttons
	if title then
		title:ShadeCount(buttons)
	end
end

-- The title picture steps back for the search box as that opens (FrameSearch.lua, by way of F.SetSearchStrip).
function F.DimTheme(share)
	if title then
		title:Dim(share)
	end
	F.DimTitlePlate(share)
end

-- The bands come and go with the list as the frame rolls up and down: after each change to how much of it shows.
function F.FollowList()
	if field then
		field:SetAlpha(scroll:GetAlpha())
		field:SetShown(scroll:IsShown())
		F.FollowEffect(field)
		F.FollowFocus(field)
	end
	F.FollowLineMaps()
end

-- Zones fold: List:Fold, for the tracker's own (Tracker/TrackerMotion.lua).
function F.FoldThemeZones(zones, left)
	if on then
		list:Fold(zones, left)
	else
		F.FoldLineMaps(zones, left)
	end
end

-- The mouse came to a zone's heading, or left it.
function F.HoverThemeZone(row)
	local band = row.qcBand
	if band and band.zone then
		band.list:DrawHeadMap(band)
	end
end

-- After each layout of the list: its headings (`zones`, as List:Layout has them), its last row, the row of the quest your arrow
-- points to (nil for none) and that quest (0 for none, nil when the client won't say).
function F.LayoutThemeList(zones, last, focused, quest)
	local art = on and F.ThemeArt()
	if not art then
		return
	end
	local look = F.BackdropLook()
	local _, loose, bare, radius = F.ThemeStand(look)
	if not last then
		list:Hide()
		F.TieEffect(list)
		F.NoteFocus(host, field, list, quest)
		return
	end
	local room = F.SpareRoom()
	list:Layout(art, zones, { last, "BOTTOM", (zones[#zones].open and Foot() or FOOT) + room + (loose and 6 or F.ThemeUnder(look)), flush = F.ThemeUnder(look) > 0 and room < 1 }, loose, bare)
	list:Follow(art, focused, loose)
	F.TieEffect(list)
	F.NoteFocus(host, field, list, quest, focused, loose, radius)
end
