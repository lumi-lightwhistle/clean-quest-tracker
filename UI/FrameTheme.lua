-- Clean Quest Tracker: what a theme draws besides colours and the border: the picture in the title bar and the line under it, a
-- band behind each zone heading, the ground under an open zone's quests and the light on the quest your arrow points to. The
-- plain tracker has none of it, and nothing here is made until a theme is turned on. The zone's map on a heading and behind its quests
-- is FrameMap.lua's; how strong it is, is decided here.
--
-- The title pictures are the game's own files, cropped and tinted here. What lies over them, the lines and the light are ours
-- (Media\Theme*, tools/theme_art.py). A theme's values are in Core/Themes.lua, under the same keys.
--
-- There are three ways to stand: with a background, with a border and no background (the panel is filled in the theme's dark,
-- FrameBorder.lua), and with neither ("loose": every piece has soft ends of its own). The tracker's own is at the end of this file;
-- the settings window draws its samples with the same pieces.
--
-- Nothing here runs while the list scrolls: each zone's art hangs from its heading's row and goes where that goes. As quests glide to
-- their places, only the ground behind them changes size. They are plain textures, never secure frames, so all of it may change in combat.

local _, Q = ...
local F = Q.Frame
local Place = F.Place

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function RGB(hex)
	return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end

------------------------------------------------------------------------------------------------------------------------
-- The two themes. picture: the game's files side by side, each `size` pixels wide and high. The crop is `wide` pixels round `middle`
-- in the usual tracker (USUAL units) and ends at `foot`; a wider tracker shows more of the sides, as far as `from` and `to`.
-- shade, lines, light: which piece of our own art. ink: the dark of the bands and of a panel with no background.
------------------------------------------------------------------------------------------------------------------------
local USUAL = 315.2 -- the inside of a tracker 306 wide, which the art was drawn for
local ART = {
	-- The Eastern Kingdoms on the loading screen's old map, between the two characters who stand on it.
	adventurer = {
		picture = { files = { 1498773 }, size = { 2048, 1024 }, from = 656, to = 1540, wide = 600,
			middle = 1016, foot = 467.2, grey = 0.38, tint = { 0.98, 0.98 * 0.839, 0.98 * 0.643 } },
		shade = 0, line = 0, light = "ThemeLightA", ink = RGB("100c08"), dark = RGB("080604"), follow = 0.10,
	},
	-- Mulgore, from the scene behind the Tauren as a character is made.
	thunder = {
		picture = { files = { 605334, 605333, 605332 }, size = { 512, 512 }, from = 0, to = 1536, wide = 1400,
			middle = 836, foot = 428.8, grey = 0.1, tint = { 0.56, 0.84, 0.94 } },
		shade = 1, line = 3, light = "ThemeLightT", ink = RGB("0c0c0e"), dark = RGB("050506"), follow = 0.11,
	},
}
-- The zone's map (FrameMap.lua) by how strong the player has it, 0 to 1 (headMap). Up to `usual` of a heading's it only gets stronger; from
-- there on it goes over to the map as it is: all of its colours, and closed zones nearly as strong as open ones. Each: { up to `usual`, at 1 }.
local HEAD_MAP = { usual = 0.6, open = { 0.8, 1 }, closed = { 0.46, 0.9 }, greyHere = { 0.1, 0 }, grey = { 0.42, 0 }, light = { 0.46, 0.62 },
	tint = RGB("efeae2") } -- of every zone but the one you're in
local QUEST_MAP = { grey = 0.25, light = 0.44 } -- behind the quests (questMap): only stronger
local COUNT_SHADE = { width = 62, here = 0.6, usual = 0.52 } -- on a map, under the heading's count
local LOOSE_INK = RGB("0c0c0e") -- under the headings with nothing round the list, in both

-- Our lines, in ThemeLines: strips of 32 px in 256, each 8 units high with the line in the middle.
local LINE = { title = 0, open = 1, folded = 2, height = 8, share = 32 / 256 }
local FOLDED_ALPHA = 0.8

local TITLE_FOOT = 24.4 -- where the picture ends, below the frame's top; its line lies just under that
local TITLE_LINE = TITLE_FOOT + 0.56
local LIGHT = { height = 480, alpha = 0.245 } -- the light under the title: its picture's height, and its brightest
local LIGHT_LOOSE = 0.8 -- under one zone's quests with no background, this much of it
local BAND, HAIR, SIDE = 0.45, 0.8, 0.12 -- how dark a band, the hairline at its foot and the sides of an open zone get
local SIDE_WIDTH, HAIR_HEIGHT = 22, 0.56
local STRIP, BED = 0.86, 0.95 -- with nothing round the list: how solid the ground is under headings, and under quests
local EDGE = 0.2 -- the bands stop this much short of the border, which has a soft inside
local FOOT = 8 -- how far the frame goes past the last row
local LOOSE_FOOT = 8 -- with nothing round the list, how far below the frame its ground may go
local LOOSE_REACH = 14 -- and how far it goes past the list's sides
local SOFT = { width = 48, height = 24, corner = 13 } -- its picture, in units
-- How far a zone's ground then goes under the headings over and under it. Both end softly there: at 3 the two make up one solid ground,
-- and with less the world shows between them as a gap.
local JOIN = 3
local FOLLOW = 3 -- how far the light on a quest goes past it, up and down
local WHITE = { 1, 1, 1 }
local SEARCHING = { 0.30, 0.30, 0.34 } -- what the title picture is dimmed to behind the search box

-- A border with no background: how solid the panel in it is.
F.THEME_PANEL = 0.95

for _, art in pairs(ART) do
	art.panel = { top = art.ink, bottom = art.ink } -- as a background's colours
end

-- What the theme that is on draws with; nil on the plain tracker.
function F.ThemeArt()
	return ART[Q.ThemeKey()]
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
	local top = (art.line + LINE[kind]) * LINE.share
	texture:SetTexCoord(0, 1, top, top + LINE.share)
	texture:SetDesaturated(color ~= nil)
	if color then
		texture:SetVertexColor(color.r, color.g, color.b)
	else
		texture:SetVertexColor(1, 1, 1)
	end
	texture:SetAlpha(alpha)
end

-- `height` units, or as near to it as an odd number of screen pixels is: a line in the middle of that fills a row of them.
local function LineHeight(texture)
	local perUnit = Q.Tracker.PixelsPerUnit(texture:GetParent())
	return (2 * math.floor(LINE.height * perUnit / 2) + 1) / perUnit
end

-- Thin lines are placed to the pixel, or each would be sharp or soft by where it happens to fall.
local function Crisp(texture)
	if texture.SetSnapToPixelGrid then
		texture:SetSnapToPixelGrid(true)
		texture:SetTexelSnappingBias(0)
	end
end

local function ZoneTint()
	return Q.IsFollowing("zoneLine") and Q.Color("zoneLine") or nil
end

-- One dark colour, fading out from `from` to `to` (its opacity at either end).
local function Fade(texture, orientation, color, from, to)
	texture:SetColorTexture(1, 1, 1, 1)
	local ok = CreateColor and pcall(texture.SetGradient, texture, orientation, CreateColor(color[1], color[2], color[3], from),
		CreateColor(color[1], color[2], color[3], to))
	if not ok then
		texture:SetColorTexture(color[1], color[2], color[3], (from + to) / 2)
	end
end

-- A soft-edged piece of ground: nine pieces of one picture that hang from the frame's sides.
local function Soft(owner)
	local ground = { pieces = {} }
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
			piece.texture:SetShown(shown)
		end
	end
	return ground
end

------------------------------------------------------------------------------------------------------------------------
-- The title: its picture, our shade over it, and the line under it
------------------------------------------------------------------------------------------------------------------------
local Title = {}
Title.__index = Title

-- `owner` carries it; its line is drawn over everything else of the owner's background.
function F.NewThemeTitle(owner)
	local title = setmetatable({ owner = owner, pieces = {}, masks = {}, dim = 0 }, Title)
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
	mask:ClearAllPoints()
	mask:SetPoint("CENTER", self.owner, "TOPLEFT", x, -y)
	mask:SetSize(2 * radius, 2 * radius)
	return mask
end

-- Where the title goes on a list `width` wide from (x, y): from the inside of the panel's edge to its foot, `more` lower down.
function Title:Place(art, look, x, y, width, more, folded, line)
	local reach, loose, _, radius = F.ThemeStand(look)
	local edge = loose and 0 or reach
	self:Layout(art, x - reach, y - edge, width + 2 * reach, TITLE_FOOT + edge + (more or 0), radius, folded, line or 1, loose)
end

-- Lays it over `width` by `height` units from (x, y), counted from the owner's top-left corner. radius: its upper corners', and
-- with `folded` (nothing under it) the lower ones' too. line: how much of the line under it shows. `loose`: soft ends in the place
-- of corners.
function Title:Layout(art, x, y, width, height, radius, folded, line, loose)
	local owner, pick = self.owner, Q.Get("titlePicture")
	local from = ART[pick] or art -- whose picture and shade
	local picture = from.picture
	if width <= 0 or height <= 0 then
		return
	end
	-- What of the game's picture shows: always the same height for the same bar, more of its sides on a wider tracker.
	local scale = picture.wide / USUAL -- pixels a unit
	local wide = math.min(width * scale, picture.to - picture.from)
	scale = wide / width
	local left = math.max(picture.from, math.min(picture.to - wide, picture.middle - wide / 2))
	local top = picture.foot - height * scale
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
	local used, across, down = 0, picture.size[1], picture.size[2]
	local function Lay(cut, from, to, sublevel)
		used = used + 1
		local piece = self:Piece(used, sublevel)
		piece:SetDrawLayer("BACKGROUND", sublevel)
		Cut(piece, cut[5] or ends)
		Place(piece, x + from, y + cut[2], to - from, cut[4], owner)
		return piece
	end
	for _, cut in ipairs(cuts) do
		for index, file in ipairs(picture.files) do
			-- The stretch of this piece that this file covers.
			local from = math.max(cut[1], ((index - 1) * across - left) / scale)
			local to = math.min(cut[1] + cut[3], (index * across - left) / scale)
			if to - from > 0.01 and cut[4] > 0.01 then
				local piece = Lay(cut, from, to, -4)
				piece:SetTexture(file)
				piece:SetTexCoord((left + from * scale) / across - index + 1, (left + to * scale) / across - index + 1,
					(top + cut[2] * scale) / down, (top + (cut[2] + cut[4]) * scale) / down)
				piece:SetDesaturation(picture.grey)
				piece.tint = picture.tint
			end
		end
		if cut[3] > 0.01 and cut[4] > 0.01 then
			local piece = Lay(cut, cut[1], cut[1] + cut[3], -3)
			local inset = 0.5 / 128 -- half a pixel, so the other theme's half never blends in
			local first = from.shade / 2 + inset
			local tall = 0.5 - 2 * inset
			piece:SetTexture(MEDIA .. "ThemeShade")
			piece:SetTexCoord(cut[1] / width, (cut[1] + cut[3]) / width, first + cut[2] / height * tall,
				first + (cut[2] + cut[4]) / height * tall)
			piece:SetDesaturation(0)
			piece.tint = WHITE
		end
	end
	for index = used + 1, #self.pieces do
		self.pieces[index]:Hide()
	end
	self.used = used
	self:Dim(self.dim)
	self.line:SetShown(line > 0)
	if line > 0 then
		DrawLine(self.line, art, "title", nil, line)
		Cut(self.line, loose and self:LineEnds() or nil)
		self.line:ClearAllPoints()
		self.line:SetPoint("LEFT", owner, "TOPLEFT", x, -(y + height + TITLE_LINE - TITLE_FOOT))
		self.line:SetSize(width, LineHeight(self.line))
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
	for index = 1, self.used or 0 do
		local piece = self.pieces[index]
		local tint = piece.tint
		piece:SetVertexColor(tint[1] * (1 + (SEARCHING[1] - 1) * share), tint[2] * (1 + (SEARCHING[2] - 1) * share),
			tint[3] * (1 + (SEARCHING[3] - 1) * share))
	end
end

function Title:Hide()
	for _, piece in ipairs(self.pieces) do
		piece:Hide()
	end
	self.line:Hide()
end

------------------------------------------------------------------------------------------------------------------------
-- The list: bands behind the zone headings and the ground under the quests of the open ones. `field` is a frame as wide as they
-- are; every piece takes its width from that, and its height and place from the rows it belongs to.
------------------------------------------------------------------------------------------------------------------------
local List = {}
List.__index = List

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

-- Hangs a frame between two rows: `above` and `below` are { region, its side, how much further down }.
local function Hang(frame, above, below)
	frame:SetPoint("TOP", above[1], above[2], 0, -(above[3] or 0))
	frame:SetPoint("BOTTOM", below[1], below[2], 0, -(below[3] or 0))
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

local function MakeBand(band, list)
	band.map = F.NewZoneMap(band, false, { corners = list.field.corners })
	band:SetScript("OnSizeChanged", function()
		band.map:Fit()
	end)
	band.ink = Flat(band, -7) -- the map is at -6 to -1 (FrameMap.lua)
	band.ink:SetAllPoints()
	band.hair = Flat(band, 0)
	band.hair:SetPoint("BOTTOMLEFT")
	band.hair:SetPoint("BOTTOMRIGHT")
	band.hair:SetHeight(HAIR_HEIGHT)
	band.line = Picture(band, 2, "ThemeLines")
	band.line:SetPoint("LEFT", band, "BOTTOMLEFT", 0, 0.5)
	band.line:SetPoint("RIGHT", band, "BOTTOMRIGHT", 0, 0.5)
	Crisp(band.line)
	Crisp(band.hair)
	list:Round(band.ink)
	list:Round(band.hair)
	list:Round(band.line)
end

-- The light under the title, on one zone's quests: how much of it depends on how tall that is.
local function LightHeight(light, height)
	light:SetTexCoord(0, 1, 0, math.min(1, height / LIGHT.height))
end

local function MakeBed(bed, list)
	bed.map = F.NewZoneMap(bed, true, { corners = list.field.corners })
	bed:SetScript("OnSizeChanged", function(_, _, height)
		bed.map:Fit()
		if bed.light then
			LightHeight(bed.light, height)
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

function List:Ends(frame, region)
	if not frame.ends then
		frame.ends = Mask(frame, MEDIA .. "ThemeEnds")
		frame.ends:SetAllPoints(region)
	end
	return frame.ends
end

-- The zone's map on its heading. A closed zone's is fainter, and as strong as an open one's while the mouse is on it. Returns whether
-- there is one.
function List:DrawHeadMap(band)
	local zone, strength = band.zone, Q.Get("headMap")
	local usual = math.min(1, strength / HEAD_MAP.usual) -- how far it is on its way there, and past it
	local past = math.max(0, (strength - HEAD_MAP.usual) / (1 - HEAD_MAP.usual))
	local function Between(range)
		return range[1] + (range[2] - range[1]) * past
	end
	local lit = zone.here or zone.open or zone.row.isHighlighted
	return band.map:Draw(Q.ZoneArt(zone.name), zone.row:GetHeight(), usual * Between(lit and HEAD_MAP.open or HEAD_MAP.closed),
		Between(zone.here and HEAD_MAP.greyHere or HEAD_MAP.grey), zone.here and WHITE or HEAD_MAP.tint, Between(HEAD_MAP.light), band.loose)
end

function List:DrawBand(band, art, zone, loose)
	local ink, dark = art.ink, art.dark
	band.ink:SetShown(not loose)
	band.ink:SetColorTexture(ink[1], ink[2], ink[3], BAND)
	band.hair:SetShown(not loose)
	band.hair:SetColorTexture(dark[1], dark[2], dark[3], HAIR)
	DrawLine(band.line, art, zone.open and "open" or "folded", ZoneTint(), zone.open and 1 or FOLDED_ALPHA)
	band.line:SetHeight(LineHeight(band.line))
	Cut(band.line, loose and self:Ends(band, band.line) or nil)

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
		band.shade:SetShown(shaded)
		Fade(band.shade, "HORIZONTAL", ink, 0, zone.here and COUNT_SHADE.here or COUNT_SHADE.usual)
	end
end

-- The zone's map behind its quests, unless an effect draws that (FrameEffects.lua).
local function DrawQuestMap(bed, hidden)
	local art = not hidden and bed.heading and Q.ZoneArt(bed.zone.name)
	bed.map:Draw(art, bed.heading, Q.Get("questMap"), QUEST_MAP.grey, WHITE, QUEST_MAP.light, bed.loose)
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

-- heading: how tall the zone's heading over it is.
function List:DrawBed(bed, art, zone, heading, loose, bare)
	bed.zone, bed.heading, bed.loose = zone, heading, loose
	DrawQuestMap(bed, self.mapless == bed)
	for index, shade in ipairs(bed.sides) do
		shade:SetShown(not loose)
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
	if bare and not bed.light then
		bed.light = self:Round(Flat(bed, -7))
	end
	if bed.light then
		bed.light:SetShown(bare)
		if bare then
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
-- down to, { region, side, how much further down }. `loose` and `bare` as F.ThemeStand has them.
function List:Layout(art, zones, foot, loose, bare)
	local bands, beds, runs = 0, 0, 0
	local run -- the soft strip under headings that touch: the row it starts at, and the last one so far
	local function EndRun()
		if run then
			runs = runs + 1
			local strip = self:Take(self.runs, runs, function(frame)
				frame.soft = Soft(frame)
			end)
			strip.soft:Paint(LOOSE_INK, STRIP, SOFT.height)
			Hang(strip, { run[1], "TOP", -2 }, { run[2], "BOTTOM", 2 })
			run = nil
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
			Hang(band, { zone.row, "TOP" }, { zone.row, "BOTTOM" })
			self:DrawBand(band, art, zone, loose)
			heading = zone.row:GetHeight() -- the band's, which may only have its size a frame later
			band.wants = zone.row
			run = loose and { run and run[1] or zone.row, zone.row } or nil
		end
		if zone.open then
			EndRun()
			beds = beds + 1
			local bed = self:Take(self.beds, beds, MakeBed, zone.name, open)
			local join = loose and JOIN or 0
			local above = zone.row and { zone.row, "BOTTOM", -join } or { zone.top, "TOP", -zone.gap }
			Hang(bed, above, zones[index + 1] and { zones[index + 1].row, "TOP", join } or foot)
			self:DrawBed(bed, art, zone, heading, loose, bare)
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
	for list, used in pairs({ [self.bands] = bands, [self.beds] = beds, [self.runs] = runs }) do
		for index = used + 1, #list do
			local frame = list[index]
			frame:Hide()
			frame:ClearAllPoints() -- the rows it hung from are used again elsewhere
			frame:SetPoint("LEFT")
			frame:SetPoint("RIGHT")
		end
	end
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

-- Lights the quest your arrow points to, from edge to edge; nil for none. `above` and `below` are how far it has to go past the quest for
-- its icon, where that is further than usual (T.PoiPast).
function List:Follow(art, row, loose, above, below)
	local glow = self.glow
	if not row then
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
	glow.light:SetTexCoord(0, 1, (loose and 0.5 or 0) + inset, (loose and 1 or 0.5) - inset)
	glow.light:SetVertexColor(color.r, color.g, color.b, art.follow)
	Hang(glow, { row, "TOP", -math.max(FOLLOW, above or 0) }, { row, "BOTTOM", math.max(FOLLOW, below or 0) })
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
	self:Follow()
end

------------------------------------------------------------------------------------------------------------------------
-- Where it goes. `look` is what a panel's shape was read into (FrameBorder.lua, F.ReadShape).
------------------------------------------------------------------------------------------------------------------------
-- How far the theme's art goes past the list on every side (to the inside of the border, or the panel's edge), whether nothing is
-- round the list, whether it has no background, and the radius of the art's corners.
function F.ThemeStand(look)
	if not look.shown and not look.border then
		return LOOSE_REACH, true, true, 0
	end
	local inside = look.border and look.inside or 0
	return look.pad - inside, false, not look.shown, math.max(0, look.radius - inside)
end

-- Lays the frame that the bands are on (F.NewThemeList's `field`) round the list on `box`: from under the title down to the border.
local function PlaceField(frame, box, look)
	local reach, loose, _, radius = F.ThemeStand(look)
	reach = loose and reach or reach - EDGE
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", box, "TOPLEFT", -reach, -(TITLE_LINE + 0.56))
	frame:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", reach, loose and -LOOSE_FOOT or -reach)
	for _, mask in ipairs(frame.corners) do
		mask:SetSize(math.max(1, radius), math.max(1, radius))
	end
end
F.PlaceThemeField = PlaceField -- also for the settings window's samples

-- How far below the frame's foot a theme's list goes on: to the border. 0 with nothing round it, and without a theme.
function F.ThemeUnder(look)
	local reach, loose = F.ThemeStand(look)
	return F.ThemeArt() and not loose and math.max(0, reach - EDGE) or 0
end

-- How far the frame goes past the last row of its list. folded: that is a zone's heading. In a theme its band then ends at the border.
function F.ListFoot(look, folded)
	local under = folded and F.ThemeUnder(look) or 0
	return under > 0 and -under or FOOT
end

-- The list's heights and gaps, as a theme spaces them, from the settings: a heading's band, the space above a heading that follows
-- quests and above a zone's first quest (`zone`), and between quests. `size` is how wide the quest icons are, if not as the setting has it.
function F.ThemeSpacing(size)
	local db = Q.db
	local gap = math.max(4, db.zoneGap)
	-- The light on the quest you focus stays off its neighbours, also where it makes room for a big icon.
	local past = Q.Tracker.PoiPast((db.fontSize + 1) / 2, db.fontSize + 1, size)
	return { band = math.max(db.zoneSize, db.fontSize + 1) + gap + 5, zone = math.max(gap, past), quest = math.max(db.questGap + 4, past) }
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own
------------------------------------------------------------------------------------------------------------------------
local ROLL = 24 -- the bar becomes one that stands by itself over the last so many units of the frame rolling up

local host, header, scroll, headerHeight
local field, title, list -- the frame the bands are on, which cuts them off where the list is cut off; and the two kits
local on = false -- a theme is on, and drawn
local folding = 0 -- how far the bar is one that stands by itself: 0 to 1

function F.CreateTheme(frame, bar, view)
	host, header, scroll, headerHeight = frame, bar, view, bar:GetHeight()
end

-- The Quests bar covers what shows of its picture, so its words and icons stand in the middle of that.
local function PlaceHeader(top, bottom)
	header:ClearAllPoints()
	header:SetPoint("TOPLEFT", 0, -top)
	header:SetPoint("TOPRIGHT", 0, -top)
	header:SetHeight(bottom - top)
end

-- How far below the Quests bar its line ends: the search box stands on that.
function F.ThemeLineDrop()
	return on and 2 * (TITLE_LINE - TITLE_FOOT) * (1 - folding) or 0
end

local function LayoutTitle(art, look)
	local reach, loose = F.ThemeStand(look)
	folding = 1 - math.max(0, math.min(1, (host:GetHeight() - headerHeight) / ROLL))
	local edge = loose and 0 or reach
	local bottom = TITLE_FOOT + (headerHeight + edge - TITLE_FOOT) * folding
	PlaceHeader(-edge, bottom)
	-- The title is drawn on the bar, whose top is the panel's own.
	title:Place(art, look, 0, edge, host:GetWidth(), bottom - TITLE_FOOT, folding > 0.98, 1 - folding)
end

-- Lays the title and the bands' frame out for the theme that is on and the frame's size, or takes a theme's art away. `look` is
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
			F.PlaceList(0)
		end
		return
	end
	if not title then
		field = CreateFrame("Frame", nil, host)
		field:SetClipsChildren(true)
		field:SetFrameLevel(host:GetFrameLevel() + 1)
		title, list = F.NewThemeTitle(header), F.NewThemeList(field)
		F.FollowList()
	end
	on = true
	PlaceField(field, host, look)
	local stand, loose, _, radius = F.ThemeStand(look)
	F.PlaceList(math.max(0, stand - EDGE)) -- the light round a focused icon goes as far to the left as the bands
	LayoutTitle(art, look)
	F.SetEffect(host, field, loose, radius)
end

-- The title picture steps back for the search box as that opens (FrameSearch.lua, by way of F.SetSearchStrip).
function F.DimTheme(share)
	if title then
		title:Dim(share)
	end
end

-- The bands come and go with the list as the frame rolls up and down: after each change to how much of it shows.
function F.FollowList()
	if field then
		field:SetAlpha(scroll:GetAlpha())
		field:SetShown(scroll:IsShown())
		F.FollowEffect(field)
		F.FollowFocus(field)
	end
end

-- Zones fold: List:Fold, for the tracker's own (Tracker/TrackerMotion.lua).
function F.FoldThemeZones(zones, left)
	if on then
		list:Fold(zones, left)
	end
end

-- The mouse came to a zone's heading, or left it.
function F.HoverThemeZone(row)
	local band = on and row.qcBand
	if band and band.zone then
		list:DrawHeadMap(band)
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
	list:Layout(art, zones, { last, "BOTTOM", FOOT + F.SpareRoom() + (loose and 6 or F.ThemeUnder(look)) }, loose, bare)
	local above, below
	if focused then
		above, below = Q.Tracker.PoiPastBlock(focused)
	end
	list:Follow(art, focused, loose, above, below)
	F.TieEffect(list)
	F.NoteFocus(host, field, list, quest, focused, loose, radius)
end
