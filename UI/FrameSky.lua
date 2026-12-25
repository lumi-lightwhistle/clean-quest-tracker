-- Clean Quest Tracker: draws the moving backgrounds (Core/Backgrounds.lua lists them) over the Background's panel, whose
-- own colour is FrameBorder.lua's. A "sky" here is one set of pieces on one frame: the tracker's own, and one for each
-- card in the settings window. It only draws the background it is told to, at the size it is told.
--
-- Movement is the client's own animations, never per-frame code: pictures scroll, fade, turn or float. In the tracker,
-- combat holds everything where it is. It goes back to rest while the tracker is hidden, with Animation speed on
-- None and with Background movement on Still.

local _, Q = ...
local F = Q.Frame

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local Paint = Q.Paint
local Place = Paint.Place

-- Drawing order, all in the BACKGROUND layer over the panel's own -8: the pictures take one step each, from the first.
local FIRST, SPRITES, STAR, FALLING, SHADE = -7, -1, -1, 0, 1

local PIECES = 7 -- a picture behind the whole list (see Sky:Slot)

local Sky = {}
Sky.__index = Sky

local HideAll = Paint.HideAll

-- `falls`: a falling star crosses it now and then, on the backgrounds that have one. `square`: it is only ever drawn
-- with square corners, so each picture is a single piece.
function F.NewSky(owner, falls, square)
	return setmetatable({ owner = owner, falls = falls, count = square and 1 or PIECES, slots = {}, sprites = {}, groups = {}, panel = {} }, Sky)
end

function Sky:Texture(sublevel, file, wrapAcross, wrapDown)
	local texture = self.owner:CreateTexture(nil, "BACKGROUND", nil, sublevel)
	if file then
		texture:SetTexture(MEDIA .. file, wrapAcross, wrapDown)
	end
	Paint.Hide(texture)
	return texture
end

function Sky:Mask(file)
	local mask = self.owner:CreateMaskTexture()
	mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	return mask
end

------------------------------------------------------------------------------------------------------------------------
-- Pictures behind the whole list. Each is drawn in the panel's own seven pieces, which together show one picture: a
-- middle column, two sides and four corners, each corner cut round by a circle. A slot holds one picture's pieces and is
-- used again by the next background.
------------------------------------------------------------------------------------------------------------------------
function Sky:Slot(index, sublevel)
	local slot = self.slots[index]
	if slot then
		return slot
	end
	if not self.corners then
		self.corners = {} -- in the order of pieces 4 to 7
		for corner = 1, self.count - 3 do
			self.corners[corner] = self:Mask(CIRCLE)
		end
	end
	slot = { pieces = {}, scrolls = {} }
	for piece = 1, self.count do
		slot.pieces[piece] = self:Texture(sublevel)
		if piece > 3 then
			slot.pieces[piece]:AddMaskTexture(self.corners[piece - 3])
		end
	end
	self.slots[index] = slot
	return slot
end

-- The template in FrameSky.xml for a layer's `move`.
function F.ScrollTemplate(move)
	local left, up = move[1], move[2]
	return ("CleanQuestTrackerScroll%s%d%s%d"):format(left < 0 and "R" or "L", math.abs(left), up < 0 and "D" or "U", math.abs(up))
end

-- The animations that scroll a slot's pieces that way: one each, started together, so they stay in step. A client that
-- can't make them leaves the picture still.
function Sky:Scrolls(slot, template)
	local groups = slot.scrolls[template]
	if groups then
		return groups
	end
	groups = {}
	for _, texture in ipairs(slot.pieces) do
		self.owner.skyPiece = texture
		local made, group = pcall(self.owner.CreateAnimationGroup, self.owner, nil, template)
		local slide = made and group:GetAnimations()
		if slide then
			slide:SetTarget(texture)
			group.slide = slide
			groups[#groups + 1] = group
		end
	end
	self.owner.skyPiece = nil
	slot.scrolls[template] = groups
	return groups
end

-- Gives a slot its picture and the movement that goes with it.
function Sky:Fill(slot, layer)
	slot.layer, slot.light = layer, nil
	local color = layer.color or { 1, 1, 1 }
	local across, down = layer.tile and "REPEAT" or "CLAMP", layer.tile == "both" and "REPEAT" or "CLAMP"
	if layer.rise and not self.rise then
		self.rise = self:Mask(MEDIA .. "SkyRise")
	end
	for _, texture in ipairs(slot.pieces) do
		texture:SetTexture(MEDIA .. (layer.glow and "SkyGlow" or layer.art), across, down)
		texture:SetVertexColor(color[1], color[2], color[3])
		if slot.rises and not layer.rise then
			texture:RemoveMaskTexture(self.rise)
		elseif layer.rise and not slot.rises then
			texture:AddMaskTexture(self.rise)
		end
	end
	slot.rises = layer.rise
	local move, breathe = layer.move, layer.breathe
	if move then
		for _, group in ipairs(self:Scrolls(slot, F.ScrollTemplate(move))) do
			group.slide:SetDuration(move[3])
			self.groups[#self.groups + 1] = group
		end
	end
	if breathe then
		slot.breath = slot.breath or self:Breath(slot)
		for _, fade in ipairs(slot.breath.parts) do
			fade:SetDuration(breathe[2])
		end
		slot.breath.from = breathe[2] / 2 -- half way, which is how it looks while it holds still
		self.groups[#self.groups + 1] = slot.breath
	end
end

function Sky:Breath(slot)
	local group = self.owner:CreateAnimationGroup()
	group:SetLooping("BOUNCE")
	group.parts = {}
	for index, texture in ipairs(slot.pieces) do
		local fade = group:CreateAnimation("Alpha")
		fade:SetTarget(texture)
		fade:SetSmoothing("IN_OUT")
		group.parts[index] = fade
	end
	return group
end

-- Where a layer's picture lies over the panel: its left, top, width and height in units.
local function Spread(layer, width, height)
	local glow = layer.glow
	if glow then
		local rx, ry = layer.rx or layer.across * width, layer.ry
		return glow[1] * width + (layer.dx or 0) - rx, glow[2] * height + (layer.dy or 0) - ry, 2 * rx, 2 * ry
	end
	local w, h = layer.w or width, layer.h or height
	local zoom = layer.zoom and math.max(1, width / w, height / h) or 1
	w, h = w * zoom, h * zoom
	local top = layer.top or layer.down and layer.down * height or layer.bottom and height - layer.bottom - h or 0
	return width - (layer.right or 0) - w, top, w, h
end

function Sky:PaintSlot(slot)
	local layer, panel, pieces = slot.layer, self.panel, slot.pieces
	local left, top, w, h = Spread(layer, panel.width, panel.height)
	local from = layer.hold and 0 or top
	for index, cut in ipairs(panel.cuts) do
		local x, y, cutWidth, cutHeight = cut[1], cut[2], cut[3], cut[4]
		-- A piece the picture doesn't reach has nothing to draw. One that scrolls is clear past its ends, and its pieces
		-- all stay, so none can fall out of step with the others while it is hidden.
		if layer.tile or x < left + w and x + cutWidth > left and y < top + h and y + cutHeight > from then
			Paint.Crop(pieces[index], (x - left) / w, (x + cutWidth - left) / w, (y - top) / h, (y + cutHeight - top) / h)
			Place(pieces[index], panel.x + x, panel.y + y, cutWidth, cutHeight, self.owner)
		else
			Paint.Hide(pieces[index])
		end
	end
	for index = #panel.cuts + 1, self.count do
		Paint.Hide(pieces[index])
	end
	local light = (layer.alpha or 1) * panel.strength
	if slot.light ~= light then
		slot.light = light
		local breathe = layer.breathe
		if breathe then
			slot.breath:Stop()
			self.moving = nil
			for _, fade in ipairs(slot.breath.parts) do
				fade:SetFromAlpha(light * breathe[1])
				fade:SetToAlpha(light)
			end
			light = light * (1 + breathe[1]) / 2
		end
		for _, texture in ipairs(pieces) do
			texture:SetAlpha(light)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Single things that turn, wander or fall. They are made once for each background that has them; one mask in the shape of
-- the panel keeps them inside it.
------------------------------------------------------------------------------------------------------------------------
local Make = {}

local function Group(sky, sprite, from)
	local group = sky.owner:CreateAnimationGroup()
	group:SetLooping("REPEAT")
	group.from = from
	sprite.groups[#sprite.groups + 1] = group
	return group
end

-- Adds one step of a movement: `order` puts it after the steps before, `delay` later within the same order.
local function Step(group, kind, target, order, delay, seconds, smoothing)
	local step = group:CreateAnimation(kind)
	step:SetTarget(target)
	step:SetOrder(order)
	step:SetStartDelay(delay)
	step:SetDuration(seconds)
	step:SetSmoothing(smoothing or "NONE")
	return step
end

-- The turning sky is one quarter of a circle, drawn four times round its still point.
local QUARTERS = {
	{ point = "BOTTOMLEFT", 0, 0, 0, 1, 1, 0, 1, 1 },
	{ point = "BOTTOMRIGHT", 1, 0, 0, 0, 1, 1, 0, 1 },
	{ point = "TOPRIGHT", 1, 1, 1, 0, 0, 1, 0, 0 },
	{ point = "TOPLEFT", 0, 1, 1, 1, 0, 0, 1, 0 },
}
function Make.turn(sky, spec, sprite)
	local group = Group(sky, sprite)
	for index, quarter in ipairs(QUARTERS) do
		local texture = sky:Texture(SPRITES, spec.art)
		texture:SetTexCoord(quarter[1], quarter[2], quarter[3], quarter[4], quarter[5], quarter[6], quarter[7], quarter[8])
		texture:SetSize(spec.size, spec.size)
		local spin = Step(group, "Rotation", texture, 1, 0, spec.turn)
		spin:SetOrigin(quarter.point, 0, 0)
		spin:SetDegrees(360)
		sprite.textures[index] = texture
	end
	function sprite:Place(x, y)
		for index, texture in ipairs(self.textures) do
			texture:ClearAllPoints()
			texture:SetPoint(QUARTERS[index].point, sky.owner, "TOPLEFT", x, -y)
		end
	end
end

-- Round a loop: across and back once while going up, down past the middle and up again.
function Make.wander(sky, spec, sprite, index)
	local texture = sprite.textures[1]
	local across, up, seconds = spec.wander[1], spec.wander[2], spec.wander[3]
	local group = Group(sky, sprite, seconds * ((index * 0.37) % 1)) -- each starts elsewhere on its loop
	Step(group, "Translation", texture, 1, 0, seconds / 2, "IN_OUT"):SetOffset(across, 0)
	Step(group, "Translation", texture, 1, seconds / 2, seconds / 2, "IN_OUT"):SetOffset(-across, 0)
	Step(group, "Translation", texture, 1, 0, seconds / 4, "OUT"):SetOffset(0, up)
	Step(group, "Translation", texture, 1, seconds / 4, seconds / 2, "IN_OUT"):SetOffset(0, -2 * up)
	Step(group, "Translation", texture, 1, 3 * seconds / 4, seconds / 4, "IN"):SetOffset(0, up)
end

-- Lights up, holds a little and goes out again. While it holds still it is lit.
local BLINK = { { 0.06, 0.95, 0.30 }, { 0.95, 0.8, 0.18 }, { 0.8, 0.06, 0.24 }, { 0.06, 0.06, 0.28 } } -- from, to, share of the time
local function Blink(sky, spec, sprite, index)
	local group = Group(sky, sprite, spec.blink * ((index * 0.29) % 1))
	sprite.blink, sprite.blinks = group, {}
	for order, step in ipairs(BLINK) do
		sprite.blinks[order] = Step(group, "Alpha", sprite.textures[1], order, 0, spec.blink * step[3], "IN_OUT")
	end
end

-- Falls out of the panel's foot, comes in again at its top and falls to where it was, swinging to and fro and tilting
-- as it goes. How far that is depends on the panel's height.
local FALL_HEIGHT, TILT = 520, 75 -- a fall's seconds are for this height; degrees
local CALM = 2 -- a swing that takes fewer seconds than this is that much smaller, or a short panel's leaves would shake
function Make.fall(sky, spec, sprite)
	local texture = sprite.textures[1]
	local sideways, speed, share, margin = spec.fall[1], FALL_HEIGHT / spec.fall[2], spec.at[2], spec.size
	local group = Group(sky, sprite)
	local legs = {}
	for order, part in ipairs({ 1 - share, 0, share }) do -- below where it starts, the way back up, above it
		if order ~= 2 then
			local leg = { part = part, down = Step(group, "Translation", texture, order, 0, 0), swings = {} }
			for swing = 1, math.max(1, math.floor(part * 5 + 0.5)) do
				local way = (swing + order) % 2 == 0 and 1 or -1
				local slide = Step(group, "Translation", texture, order, 0, 0, "IN_OUT")
				local tilt = Step(group, "Rotation", texture, order, 0, 0, "IN_OUT")
				tilt:SetOrigin("CENTER", 0, 0)
				leg.swings[swing] = { way = way, slide = slide, tilt = tilt }
			end
			legs[#legs + 1] = leg
		end
	end
	local jump = Step(group, "Translation", texture, 2, 0, 0)
	local back = Step(group, "Rotation", texture, 2, 0, 0)
	back:SetOrigin("CENTER", 0, 0)
	-- Measured for the panel as it is now. When it was falling already, returns how many seconds in it is to go on from.
	function group.Fits()
		return sprite.height == sky.panel.height
	end
	function group.Fit()
		local height = sky.panel.height
		if group.Fits() then
			return
		end
		local done = (group:IsPlaying() or group:IsPaused()) and group:GetElapsed() / group:GetDuration() % 1 or 0
		group:Stop()
		sprite.height = height
		local sum = 0 -- the swings to one side less those to the other, in whole ones
		for _, leg in ipairs(legs) do
			local distance = leg.part * height + margin
			local seconds = distance / speed
			leg.down:SetOffset(0, -distance)
			leg.down:SetDuration(seconds)
			local each = seconds / #leg.swings
			local calm = math.min(1, each / CALM)
			for index, swing in ipairs(leg.swings) do
				for _, step in ipairs({ swing.slide, swing.tilt }) do
					step:SetStartDelay((index - 1) * each)
					step:SetDuration(each)
				end
				swing.slide:SetOffset(swing.way * sideways * calm, 0)
				swing.tilt:SetDegrees(swing.way * TILT * calm)
				sum = sum + swing.way * calm
			end
		end
		back:SetDegrees(-sum * TILT)
		jump:SetOffset(-sum * sideways, height + 2 * margin)
		return done * group:GetDuration()
	end
end

function Sky:Sprites(background)
	local made = self.sprites[background.key]
	if made or not background.sprites then
		return made or {}
	end
	made = {}
	self.outline = self.outline or self:Mask(MEDIA .. "SkyPanel")
	for index, spec in ipairs(background.sprites) do
		local sprite = { spec = spec, textures = {}, groups = {} }
		if spec.turn then
			Make.turn(self, spec, sprite)
		else
			local texture = self:Texture(SPRITES, spec.art)
			if spec.cell then
				texture:SetTexCoord((spec.cell - 1) / 4, spec.cell / 4, 0, 1)
			end
			texture:SetSize(spec.size, spec.size)
			sprite.textures[1] = texture
			Make[spec.fall and "fall" or "wander"](self, spec, sprite, index)
			if spec.blink then
				Blink(self, spec, sprite, index)
			end
		end
		for _, texture in ipairs(sprite.textures) do
			texture:AddMaskTexture(self.outline)
		end
		made[index] = sprite
	end
	self.sprites[background.key] = made
	return made
end

function Sky:PaintSprite(sprite)
	local panel, spec = self.panel, sprite.spec
	local x = panel.x + (spec.right and panel.width - spec.right or spec.at[1] * panel.width)
	local y = panel.y + (spec.top or spec.at[2] * panel.height)
	if sprite.Place then
		if sprite.x ~= x or sprite.y ~= y then
			sprite.x, sprite.y = x, y
			sprite:Place(x, y)
		end
	else
		Paint.Center(sprite.textures[1], x, y, self.owner)
	end
	local light = (spec.alpha or 1) * panel.strength
	if sprite.light ~= light and sprite.blinks then
		sprite.blink:Stop()
		self.moving = nil
		for index, fade in ipairs(sprite.blinks) do
			fade:SetFromAlpha(light * BLINK[index][1])
			fade:SetToAlpha(light * BLINK[index][2])
		end
	end
	for _, texture in ipairs(sprite.textures) do
		if sprite.light ~= light then
			texture:SetAlpha(light)
		end
		Paint.Show(texture)
	end
	sprite.light = light
end

------------------------------------------------------------------------------------------------------------------------
-- The stars, from `python tools/stars.py stars`: units left of the panel's right edge, units below its top, radius,
-- brightness, tint. Few, and away from the words: on the empty right-hand side and in the left margin.
------------------------------------------------------------------------------------------------------------------------
local STARS_WIDTH, STARS_HEIGHT = 330, 660 -- the size they were laid out for; a larger panel spreads them
local plain, warm, cool = { 0.87, 0.91, 1 }, { 1, 0.94, 0.84 }, { 0.73, 0.82, 1 }
local STARS = {
	still = {
		{ 113, 184, 0.70, 0.49, cool }, { 73, 441, 0.52, 0.34, cool }, { 69, 569, 0.58, 0.39, plain },
		{ 39, 284, 0.68, 0.47, warm }, { 102, 226, 0.58, 0.39, cool }, { 104, 41, 0.68, 0.48, cool },
		{ 55, 387, 0.59, 0.40, plain }, { 13, 617, 0.59, 0.40, cool }, { 76, 608, 0.67, 0.47, plain },
		{ 6, 99, 0.81, 0.58, warm }, { 35, 460, 0.58, 0.39, plain }, { 84, 199, 0.61, 0.42, cool },
		{ 50, 116, 0.94, 0.70, plain }, { 97, 357, 1.00, 0.74, warm }, { 15, 57, 0.98, 0.72, cool },
		{ 89, 401, 0.52, 0.34, cool }, { 29, 269, 0.60, 0.41, plain }, { 135, 264, 0.61, 0.41, plain },
		{ 26, 525, 0.82, 0.59, cool }, { 74, 17, 0.75, 0.54, cool },
	},
	first = {
		{ 103, 422, 0.63, 0.76, plain }, { 125, 488, 0.53, 0.71, warm }, { 25, 13, 0.53, 0.70, plain },
		{ 51, 329, 0.52, 0.70, cool }, { 92, 512, 0.93, 0.92, plain }, { 75, 113, 0.52, 0.70, plain },
		{ 27, 381, 0.52, 0.70, warm }, { 7, 296, 0.90, 0.91, plain },
	},
	second = {
		{ 318, 552, 0.62, 0.76, cool }, { 83, 155, 0.53, 0.71, plain }, { 96, 77, 0.61, 0.75, plain },
		{ 44, 244, 0.68, 0.79, plain }, { 10, 163, 1.02, 0.97, plain }, { 46, 606, 0.52, 0.70, plain },
		{ 73, 79, 0.81, 0.86, cool }, { 118, 89, 0.59, 0.74, warm },
	},
}
local STAR_ART = 12 -- the star picture's width, in star radii
local STAR_LIGHT = 0.6 -- every star's brightness, on top of its own
local STAR_STILL = 0.75 -- a twinkling star while nothing moves
-- The two twinkling sets: each fades between `dim` and full over so many seconds and back, out of step with the other.
local TWINKLE = { dim = 0.18, first = { seconds = 5.5, from = 0 }, second = { seconds = 7.5, from = 4 } }

function Sky:MakeStars()
	self.stars, self.twinkles = {}, {}
	for name, list in pairs(STARS) do
		self.stars[name] = {}
		for index, star in ipairs(list) do
			local texture = self:Texture(STAR, "MoonStar")
			texture:SetSize(star[3] * STAR_ART, star[3] * STAR_ART)
			self.stars[name][index] = texture
		end
	end
	for _, name in ipairs({ "first", "second" }) do
		local group = self.owner:CreateAnimationGroup()
		group:SetLooping("BOUNCE")
		group.from, group.parts = TWINKLE[name].from, {}
		for index, texture in ipairs(self.stars[name]) do
			group.parts[index] = Step(group, "Alpha", texture, 1, 0, TWINKLE[name].seconds, "IN_OUT")
		end
		self.twinkles[name] = group
	end
end

-- Whether a star `half` units across from its centre fits inside the panel, clear of its rounded corners.
local function Fits(x, y, half, width, height, radius)
	if x < half or y < half or x > width - half or y > height - half then
		return false
	end
	local dx = math.max(radius - x, x - (width - radius), 0)
	local dy = math.max(radius - y, y - (height - radius), 0)
	return dx * dx + dy * dy <= math.max(0, radius - half) ^ 2 or dx == 0 or dy == 0
end

function Sky:PaintStars(look)
	local panel = self.panel
	local width, height = panel.width, panel.height
	local zoom = math.max(1, width / STARS_WIDTH, height / STARS_HEIGHT)
	local light, fade = STAR_LIGHT * look.light * panel.strength, look.fade
	for name, list in pairs(STARS) do
		local textures, group = self.stars[name], self.twinkles[name]
		-- Where they show, and how bright each is. A background can fade them out between two distances from the top.
		local lit, changed = {}, self.starLook ~= look
		for index, star in ipairs(list) do
			local texture = textures[index]
			local x, y, half = width - star[1] * zoom, star[2] * zoom, star[3] * STAR_ART / 2
			local shows = Fits(x, y, half, width, height, panel.radius)
			lit[index] = star[4] * light
			if fade then
				-- By its place in a panel of the usual size: resizing one that is larger must not restart the twinkling.
				lit[index] = lit[index] * math.max(0, math.min(1, (fade[2] - star[2]) / (fade[2] - fade[1])))
			end
			changed = changed or texture.light ~= lit[index]
			if shows then
				Paint.Center(texture, panel.x + x, panel.y + y, self.owner)
				Paint.Show(texture)
			else
				Paint.Hide(texture)
			end
		end
		if changed then
			if group then
				group:Stop()
				self.moving = nil
			end
			for index, star in ipairs(list) do
				local texture, tint, bright = textures[index], look.tint, lit[index]
				texture.light = bright
				texture:SetVertexColor(star[5][1] * tint[1], star[5][2] * tint[2], star[5][3] * tint[3])
				texture:SetAlpha(bright * (group and STAR_STILL or 1))
				if group then
					group.parts[index]:SetFromAlpha(bright * TWINKLE.dim)
					group.parts[index]:SetToAlpha(bright)
				end
			end
		end
	end
	self.starLook = look
end

------------------------------------------------------------------------------------------------------------------------
-- A falling star: over in about a second, one at a time, some seconds apart
------------------------------------------------------------------------------------------------------------------------
local FALL = { seconds = 1.15, every = 5, height = 2.4, light = 0.53, margin = 4, room = 90 } -- room: the shortest panel it crosses

-- self.fall: { texture, group, slide, fades = { in, hold, out } } and, for the star on its way, fits, lowest and furthest.
function Sky:MakeFall()
	local texture = self:Texture(FALLING, "MoonStreak")
	texture:SetAlpha(0)
	local group = self.owner:CreateAnimationGroup()
	local slide = Step(group, "Translation", texture, 1, 0, FALL.seconds, "IN_OUT")
	local fades = {}
	for index, share in ipairs({ 0.28, 0.32, 0.4 }) do -- in, hold, out
		fades[index] = Step(group, "Alpha", texture, 1, 0, FALL.seconds * share)
	end
	group:SetScript("OnFinished", function()
		if self.moving then
			self:NextFall()
		end
	end)
	self.fall = { texture = texture, group = group, slide = slide, fades = fades }
end

-- Sends the next star: it waits its few seconds, then crosses a little of the sky, down and to the left, its tail behind
-- it. Its whole path stays inside the panel; where there is no room for one (minimised, say), only the wait happens.
function Sky:NextFall()
	local fall, panel = self.fall, self.panel
	local turn, place = math.random(), math.random()
	local length, distance = 22 + 18 * place, 48 + 40 * turn
	local angle = math.rad(24 + 12 * turn)
	local across, down = math.cos(angle), math.sin(angle)
	-- Its head, from the panel's top-left corner.
	local x = math.min(panel.width * (0.74 + 0.22 * turn), panel.width - length * across - FALL.margin)
	local y = math.max(panel.height * (0.03 + 0.42 * place), length * down + FALL.margin)
	fall.lowest = math.max(FALL.room, y + distance * down + FALL.margin)
	fall.furthest = x + length * across + FALL.margin
	fall.fits = fall.lowest <= panel.height and x - distance * across >= FALL.margin
	local texture = fall.texture
	Paint.Show(texture)
	texture:SetSize(length, FALL.height)
	texture:SetRotation(angle)
	texture:ClearAllPoints()
	texture:SetPoint("CENTER", self.owner, "TOPLEFT", panel.x + x + length / 2 * across, -(panel.y + y - length / 2 * down))
	local wait = FALL.every * (0.7 + 0.6 * math.random())
	-- With no room it is unlit, not hidden: the client may hold a hidden texture's animation still, and the wait with it.
	local light = fall.fits and FALL.light * panel.strength or 0
	fall.slide:SetOffset(-distance * across, -distance * down)
	fall.slide:SetStartDelay(wait)
	for index, fade in ipairs(fall.fades) do
		fade:SetStartDelay(wait)
		fade:SetFromAlpha(index == 1 and 0 or light)
		fade:SetToAlpha(index == 3 and 0 or light)
		wait = wait + fade:GetDuration()
	end
	fall.group:Play()
end

function Sky:StopFall()
	if self.fall then
		self.fall.group:Stop()
		Paint.Hide(self.fall.texture)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Drawing one background
------------------------------------------------------------------------------------------------------------------------
-- The panel in pieces, from its top-left corner: { x, y, width, height } each. A square one is a single piece.
local function Cuts(width, height, radius)
	if radius <= 0 then
		return { { 0, 0, width, height } }
	end
	local right, bottom, high = width - radius, height - radius, height - 2 * radius
	return { { radius, 0, width - 2 * radius, height }, { 0, radius, radius, high }, { right, radius, radius, high },
		{ 0, 0, radius, radius }, { right, 0, radius, radius }, { 0, bottom, radius, radius }, { right, bottom, radius, radius } }
end

-- The darkening behind the words, as a layer of its own over everything else.
local shades = {}
local function ShadeLayer(shade)
	shades[shade] = shades[shade] or { art = "SkyShade", alpha = shade }
	return shades[shade]
end

function Sky:Hide()
	self:Stop()
	self.background, self.groups = nil, {}
	for _, slot in pairs(self.slots) do
		HideAll(slot.pieces)
		slot.layer = nil
	end
	for _, made in pairs(self.sprites) do
		for _, sprite in ipairs(made) do
			HideAll(sprite.textures)
		end
	end
	for _, list in pairs(self.stars or {}) do
		HideAll(list)
	end
end

-- Takes up a background: its pictures and their movement, not yet placed.
function Sky:Use(background)
	self:Hide()
	self.background, self.groups = background, {}
	for index, layer in ipairs(background.layers) do
		self:Fill(self:Slot(index, FIRST + index - 1), layer)
	end
	if background.shade then
		self:Fill(self:Slot("shade", SHADE), ShadeLayer(background.shade))
	end
	for _, sprite in ipairs(self:Sprites(background)) do
		for _, group in ipairs(sprite.groups) do
			self.groups[#self.groups + 1] = group
		end
	end
	if background.stars then
		if not self.stars then
			self:MakeStars()
		end
		self.groups[#self.groups + 1] = self.twinkles.first
		self.groups[#self.groups + 1] = self.twinkles.second
	end
end

-- Draws `background` over a panel at (x, y) from the owner's top-left corner, with corners of `radius` (0 for square).
-- `strength` is how much of it shows, from 0 (nothing) to 1.
function Sky:Layout(background, x, y, width, height, radius, strength)
	if strength <= 0 or not background.layers then
		if self.background then
			self:Hide()
		end
		return
	end
	if self.background ~= background then
		self:Use(background)
	end
	local panel = self.panel
	panel.x, panel.y, panel.width, panel.height, panel.radius, panel.strength = x, y, width, height, radius, strength
	panel.cuts = Cuts(width, height, radius)
	for corner, mask in ipairs(self.corners or {}) do -- the circle each corner is a quarter of
		Paint.Center(mask, x + (corner % 2 == 0 and width - radius or radius), y + (corner > 2 and height - radius or radius), self.owner)
		Paint.Size(mask, math.max(0.01, 2 * radius), math.max(0.01, 2 * radius))
	end
	if self.rise then
		Place(self.rise, x, y, width, height, self.owner)
	end
	if self.outline then
		Place(self.outline, x, y, width, height, self.owner)
	end
	for _, slot in pairs(self.slots) do
		if slot.layer then
			self:PaintSlot(slot)
		end
	end
	for _, sprite in ipairs(self:Sprites(background)) do
		self:PaintSprite(sprite)
	end
	if background.stars then
		self:PaintStars(background.stars)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Moving it
------------------------------------------------------------------------------------------------------------------------
-- Everything back to how it looks at rest.
function Sky:Stop()
	self.moving = nil
	for _, group in ipairs(self.groups) do
		group:Stop()
	end
	self:StopFall()
end

-- Everything stays where it is; a falling star is dropped. What starts part of the way round (`from`) and hasn't started
-- yet goes there first, so it doesn't jump when it moves on. The client only puts it there once it has played a moment.
function Sky:Hold()
	self.moving = nil
	local fresh
	for _, group in ipairs(self.groups) do
		if group:IsPlaying() and not group.fresh then
			group:Pause()
		elseif group.from and not group:IsPlaying() and not group:IsPaused() then
			group:Play(false, group.from)
			group.fresh, fresh = true, fresh or {}
			fresh[#fresh + 1] = group
		end
	end
	if fresh then
		C_Timer.After(0.1, function()
			for _, group in ipairs(fresh) do
				group.fresh = nil
				if not self.moving and group:IsPlaying() then
					group:Pause()
				end
			end
		end)
	end
	self:StopFall()
end

-- Starts it, or carries on, `speed` times as fast as it was drawn for. Safe to call while it moves.
function Sky:Move(speed)
	local background = self.background
	if not background then
		return
	end
	-- What moves at this speed already carries on. Only what depends on the panel's height may have to fit it anew.
	local goes = self.moving == speed
	self.moving = speed
	for _, group in ipairs(self.groups) do
		if not goes then
			group:SetAnimationSpeedMultiplier(speed)
		end
		if goes and not group.Fit then
			-- nothing to do
		elseif group.Fit and group:IsPlaying() and not group.Fits() then
			-- The panel's height glides frame by frame, and each fit starts the fall anew: one is enough, when it is there.
			Q.Debounce(group, 0.3, function()
				if self.moving and group:IsPlaying() and not group.Fits() then
					group:Play(false, group.Fit())
				end
			end)
		else
			local from = group.Fit and group.Fit() or group.from or 0
			if group:IsPaused() then
				group:Play()
			elseif not group:IsPlaying() then
				group:Play(false, from)
			end
		end
	end
	if not (self.falls and background.falling) then
		self:StopFall()
		return
	end
	if not self.fall then
		self:MakeFall()
	end
	local fall, panel = self.fall, self.panel
	fall.group:SetAnimationSpeedMultiplier(speed)
	-- A star on its way when the frame got smaller would leave it: start over.
	if fall.group:IsPlaying() and fall.fits and (fall.lowest > panel.height or fall.furthest > panel.width) then
		self:StopFall()
	end
	if not fall.group:IsPlaying() then
		self:NextFall()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own, for FrameBorder.lua
------------------------------------------------------------------------------------------------------------------------
local sky
local fighting = false

-- Starts, holds or stops the movement for things as they are now. Combat holds everything where it is, so nothing jumps
-- as a fight starts.
local function UpdateMovement()
	local speed = Q.BackgroundSpeed()
	if speed <= 0 or not sky.owner:IsVisible() then
		sky:Stop()
	elseif fighting then
		sky:Hold()
	else
		sky:Move(speed)
	end
end

-- Draws the background over the tracker's panel (see Sky:Layout). A tracker that only ever had Plain dark never makes any
-- of it.
function F.LayoutSky(host, background, x, y, width, height, radius, strength)
	if not sky then
		if strength <= 0 or not background.layers then
			return
		end
		sky = F.NewSky(host, true)
		fighting = InCombatLockdown() and true or false
		host:HookScript("OnShow", UpdateMovement)
		host:HookScript("OnHide", UpdateMovement)
		local combat = CreateFrame("Frame")
		combat:RegisterEvent("PLAYER_REGEN_DISABLED")
		combat:RegisterEvent("PLAYER_REGEN_ENABLED")
		combat:SetScript("OnEvent", function(_, event)
			fighting = event == "PLAYER_REGEN_DISABLED"
			UpdateMovement()
		end)
	end
	sky:Layout(background, x, y, width, height, radius, strength)
	UpdateMovement()
end
