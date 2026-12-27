-- Clean Quest Tracker: draws the light under a theme's title (`light` in Core/Backgrounds.lua) over the Background's panel, whose own colour is
-- FrameBorder.lua's. A "sky" here is one set of pieces on one frame: the tracker's own, and one for each picture in the settings window.

local _, Q = ...
local F = Q.Frame

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local Paint = Q.Paint

local LAYER = -7 -- in BACKGROUND, over the panel's own -8
-- The picture (tools/theme_art.py) is as wide as the panel, `height` units tall and starts `top` units under the panel's top, at the title
-- picture's foot. Above that its first row carries on.
local HEIGHT, TOP, STRENGTH = 480, 30.4, 0.245

local Sky = {}
Sky.__index = Sky

-- `square`: it is only ever drawn with square corners, so it is a single piece. Else it has the panel's own seven, which together show one
-- picture: a middle column, two sides and four corners, each corner cut round by a circle.
function F.NewSky(owner, square)
	local sky = setmetatable({ owner = owner, pieces = {}, corners = {} }, Sky)
	for index = 1, square and 1 or 7 do
		local piece = owner:CreateTexture(nil, "BACKGROUND", nil, LAYER)
		Paint.Hide(piece)
		if index > 3 then
			local corner = owner:CreateMaskTexture()
			corner:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			piece:AddMaskTexture(corner)
			sky.corners[index - 3] = corner
		end
		sky.pieces[index] = piece
	end
	return sky
end

-- The panel in those pieces, from its top-left corner: { x, y, width, height } each. A square one is a single piece.
local function Cuts(width, height, radius)
	if radius <= 0 then
		return { { 0, 0, width, height } }
	end
	local right, bottom, high = width - radius, height - radius, height - 2 * radius
	return { { radius, 0, width - 2 * radius, height }, { 0, radius, radius, high }, { right, radius, radius, high },
		{ 0, 0, radius, radius }, { right, 0, radius, radius }, { 0, bottom, radius, radius }, { right, bottom, radius, radius } }
end

-- Draws `background`'s light over a panel at (x, y) from the owner's top-left corner, with corners of `radius` (0 for square).
-- `strength` is how much of it shows, from 0 (nothing) to 1.
function Sky:Layout(background, x, y, width, height, radius, strength)
	local art = strength > 0 and background.light
	if not art then
		if self.art then
			Paint.HideAll(self.pieces)
			self.art = nil
		end
		return
	end
	if self.art ~= art then
		self.art = art
		for _, piece in ipairs(self.pieces) do
			piece:SetTexture(MEDIA .. art, "CLAMP", "CLAMP")
		end
	end
	if self.strength ~= strength then
		self.strength = strength
		for _, piece in ipairs(self.pieces) do
			piece:SetAlpha(STRENGTH * strength)
		end
	end
	for corner, mask in ipairs(self.corners) do -- the circle each corner is a quarter of
		Paint.Center(mask, x + (corner % 2 == 0 and width - radius or radius), y + (corner > 2 and height - radius or radius), self.owner)
		Paint.Size(mask, math.max(0.01, 2 * radius), math.max(0.01, 2 * radius))
	end
	local cuts = Cuts(width, height, radius)
	for index, piece in ipairs(self.pieces) do
		local cut = cuts[index]
		if cut and cut[2] < TOP + HEIGHT then
			local left, top, wide, tall = cut[1], cut[2], cut[3], cut[4]
			Paint.Crop(piece, left / width, (left + wide) / width, (top - TOP) / HEIGHT, (top + tall - TOP) / HEIGHT)
			Paint.Place(piece, x + left, y + top, wide, tall, self.owner)
		else -- the picture doesn't reach it
			Paint.Hide(piece)
		end
	end
end
