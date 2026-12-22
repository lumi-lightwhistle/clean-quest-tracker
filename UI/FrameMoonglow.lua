-- Clean Quest Tracker: the Moonglow theme's border (Core/Themes.lua): plain silver, with its light on the dark beside
-- it, or with no border a hairline of light along the panel's top. The panel's colour and what moves over it are the
-- Background's (FrameBorder.lua, FrameSky.lua); the pictures are Media\Moon* (tools/moonglow.py).
--
-- The light only shows while Background is on and the silver only while Border is on.

local _, Q = ...
local F = Q.Frame

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local Place = F.Place

F.MOON_RADIUS = 10 -- the silver border's corners; its art is drawn for this radius only

------------------------------------------------------------------------------------------------------------------------
-- The pieces. A kit is one set of them on one frame: the tracker's own, and one for each theme card in the settings.
------------------------------------------------------------------------------------------------------------------------
local Kit = {}
Kit.__index = Kit

function F.NewMoonglow(owner)
	local kit = setmetatable({ owner = owner, light = {}, lip = {}, corners = {}, rails = {} }, Kit)
	local function Piece(list, key, layer, sublevel, file)
		local texture = owner:CreateTexture(nil, layer, nil, sublevel)
		if file then
			texture:SetTexture(MEDIA .. file)
		end
		texture:Hide()
		list[key] = texture
		return texture
	end
	for index = 1, 8 do
		Piece(kit.light, index, "BACKGROUND", 2, "MoonEdge")
	end
	Piece(kit.lip, 1, "BACKGROUND", 2)
	Piece(kit.lip, 2, "BACKGROUND", 2)
	for corner = 1, 4 do
		Piece(kit.corners, corner, "BORDER", 2, "MoonCorners")
	end
	Piece(kit.rails, "top", "BORDER", 1, "MoonRailTop")
	Piece(kit.rails, "bottom", "BORDER", 1, "MoonRailBottom")
	Piece(kit.rails, "left", "BORDER", 1, "MoonRailSide")
	Piece(kit.rails, "right", "BORDER", 1, "MoonRailSide"):SetTexCoord(1, 0, 0, 1)
	return kit
end

-- The silver's light on the panel just inside it: the soft edge of one square picture, in eight pieces.
local LIGHT = { art = 64, reach = 17, alpha = 0.15 }
function Kit:PaintLight(x0, y0, width, height)
	local rule = self.rule
	local reach = math.min(LIGHT.reach, width / 2, height / 2)
	local cut = LIGHT.reach / LIGHT.art
	local columns = { { 0, reach, 0, cut }, { reach, width - 2 * reach, cut, 1 - cut }, { width - reach, reach, 1 - cut, 1 } }
	local rows = { { 0, reach, 0, cut }, { reach, height - 2 * reach, cut, 1 - cut }, { height - reach, reach, 1 - cut, 1 } }
	local index = 0
	for r, row in ipairs(rows) do
		for c, column in ipairs(columns) do
			if not (r == 2 and c == 2) then
				index = index + 1
				local texture = self.light[index]
				texture:SetTexCoord(column[3], column[4], row[3], row[4])
				texture:SetVertexColor(rule.r, rule.g, rule.b, LIGHT.alpha)
				Place(texture, x0 + column[1], y0 + row[1], column[2], row[2], self.owner)
			end
		end
	end
end

-- With no border, a hairline of light along the panel's top edge, fading out before its corners.
local LIP = { inset = 10, height = 0.8, alpha = 0.42 }
function Kit:PaintLip(x0, y0, width)
	local rule = self.rule
	local half = width / 2 - LIP.inset
	for side = 1, 2 do
		local texture = self.lip[side]
		Q.Fade(texture, "HORIZONTAL", { rule.r, rule.g, rule.b }, side == 1 and 0 or LIP.alpha, side == 1 and LIP.alpha or 0)
		Place(texture, x0 + LIP.inset + (side - 1) * half, y0, half, LIP.height, self.owner)
	end
end

-- The silver border: straight runs along the sides, and the corners over their ends.
local CORNER = { size = 57, before = 17 } -- each corner's picture, and how far outside the panel's corner it starts
local RAIL = { width = 14, from = 13 } -- the runs' pictures, centred on the panel's edge, and where they start
function Kit:PaintSilver(x0, y0, width, height)
	local owner, rails = self.owner, self.rails
	local half = RAIL.width / 2
	local down = math.min(RAIL.from, height / 2)
	Place(rails.top, x0 + RAIL.from, y0 - half, width - 2 * RAIL.from, RAIL.width, owner)
	Place(rails.bottom, x0 + RAIL.from, y0 + height - half, width - 2 * RAIL.from, RAIL.width, owner)
	Place(rails.left, x0 - half, y0 + down, RAIL.width, height - 2 * down, owner)
	Place(rails.right, x0 + width - half, y0 + down, RAIL.width, height - 2 * down, owner)
	-- On a short frame (minimised, say) the corners above and below meet halfway instead of crossing.
	local tall = math.min(CORNER.size, CORNER.before + height / 2)
	local share = tall / CORNER.size
	for corner, texture in ipairs(self.corners) do
		local right, bottom = corner % 2 == 0, corner > 2
		-- The picture holds the top left corner, then the bottom left; the right-hand ones mirror them.
		local left, edge = bottom and 0.5 or 0, bottom and 1 or 0.5
		if right then
			left, edge = edge, left
		end
		texture:SetTexCoord(left, edge, bottom and 1 - share or 0, bottom and 1 or share)
		Place(texture, x0 + (right and width + CORNER.before - CORNER.size or -CORNER.before),
			y0 + (bottom and height + CORNER.before - tall or -CORNER.before), CORNER.size, tall, owner)
	end
end

function Kit:Hide()
	for _, list in ipairs({ self.light, self.lip, self.corners, self.rails }) do
		for _, texture in pairs(list) do
			texture:Hide()
		end
	end
end

-- Lays the kit out over a panel at (x0, y0) from the owner's top-left corner. `lit`: the panel shows, so there is
-- something for the light to fall on; `border`: the silver shows.
function Kit:Layout(x0, y0, width, height, lit, border)
	self:Hide()
	-- The frame can change size between leaving the theme and being painted again; until then the theme's colour stays.
	self.rule = Q.HasThemeColor("rule") and Q.Color("rule") or self.rule
	if lit and border then
		self:PaintLight(x0, y0, width, height)
	elseif lit then
		self:PaintLip(x0, y0, width)
	end
	if border then
		self:PaintSilver(x0, y0, width, height)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own, for FrameBorder.lua. A tracker that never had the theme on never makes any of it.
------------------------------------------------------------------------------------------------------------------------
local kit

function F.LayoutMoonglow(host, x0, y0, width, height, lit, border)
	if not kit then
		if not (lit or border) then
			return
		end
		kit = F.NewMoonglow(host)
	end
	kit:Layout(x0, y0, width, height, lit, border)
end
