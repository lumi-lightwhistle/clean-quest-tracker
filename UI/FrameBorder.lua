-- Clean Quest Tracker: the frame's backdrop. The dark panel behind the list (square or with rounded corners, padded out
-- from the list) and its border, a metal line. The background chosen (Core/Backgrounds.lua) shades the panel and moves over it
-- (FrameSky.lua). What else a theme draws on it is in FrameTheme.lua.
--
-- A backdrop is one set of these pieces on one frame: the tracker's own, and one for each sample in the settings window.
-- They are the add-on's own textures (Media\Border*, made by tools/border.py), never on Blizzard's tracker. The padding
-- grows the panel and border outward, so the list itself never moves. Each piece is placed from the frame's current size,
-- so it follows the height while it eases. These are plain textures, not secure frames, so repainting them in combat is
-- safe.

local _, Q = ...
local F = Q.Frame

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local PANEL = { 0.03, 0.04, 0.06 }

-- The ranges of the sliders for these settings (the settings window reads them from here).
F.BACKDROP_LIMITS = { padding = { 0, 16 }, cornerSize = { 0, 14 }, borderWeight = { 1, 4 }, backgroundStrength = { 0.1, 1 } }

-- The padding and rounded corners belong to the background and the border, so they apply only while one shows.
function F.Framed()
	return (Q.Get("backdrop") or Q.Get("border")) and true or false
end

-- How dark the settings have the panel: 0 while there is no background.
function F.Darkness()
	return Q.Get("backdrop") and Q.Get(Q.OpacityKey()) or 0
end

------------------------------------------------------------------------------------------------------------------------
-- The metal: finishes and the layers of the line
------------------------------------------------------------------------------------------------------------------------
-- Each finish's five colours, as the approved preview has them. Two come with a theme only (F.BORDERS).
local FINISHES = {
	polished = { "f6e0ac", "c99456", "7b4b23", "d9a86a", "6a4120" },
	aged = { "dcc79b", "a7884f", "5d4a2f", "a18a5a", "463624" },
	dark = { "c48e5c", "80552f", "3a2412", "704828", "24160a" },
	silver = { "e6edfb", "bcc9e8", "8294c2", "b4c2e4", "6f80ad" },
	bluff = { "e6f7ec", "7fcfc0", "24666f", "8ed08a", "2a5a40" },
	darnassus = { "e4d2fa", "9c74d6", "1f1830", "36b0a8", "1c7470" },
}

-- In the order the settings show them, after None. `theme`: only with that one.
F.BORDERS = {
	{ key = "polished", name = "Bronze" },
	{ key = "bluff", name = "Blue-green", theme = "thunder" },
	{ key = "darnassus", name = "Violet", theme = "darnassus" },
	{ key = "silver", name = "Silver" },
	{ key = "aged", name = "Aged bronze" },
	{ key = "dark", name = "Dark bronze" },
}

-- The finish of the border: the saved one, unless this version doesn't know it or it belongs to another theme.
function F.BorderFinish()
	local key = Q.Get("borderFinish")
	for _, border in ipairs(F.BORDERS) do
		if border.key == key and (not border.theme or border.theme == Q.ThemeKey()) then
			return key
		end
	end
	return Q.defaults.borderFinish
end

-- The line's metal runs diagonally across the frame, light at the top left: which finish colour, and where. Darnassus's two colours meet in
-- the dark: blended into each other they would make a third, blue.
local STOPS = { { 1, 0 }, { 2, 0.18 }, { 3, 0.42 }, { 4, 0.6 }, { 2, 0.8 }, { 5, 1 } }
local OWN_STOPS = { darnassus = { { 1, 0 }, { 2, 0.18 }, { 2, 0.46 }, { 3, 0.62 }, { 4, 0.78 }, { 5, 1 } } }
local METAL = 2 -- which of the line's layers is the metal (Layers)
local SEGMENTS = 6 -- pieces per edge, each shaded from one point of that gradient to the next

-- The quarter-ring atlas (see tools/border.py): 32 rings in 64px cells, 8 across; cell i has inner/outer radius i/32.
local RING = { file = MEDIA .. "BorderRing", width = 512, height = 256, cell = 64, margin = 2, region = 60, across = 8, steps = 32 }

-- What fills the panel for the Plain dark background: one flat colour, top to bottom.
local PLAIN = { top = PANEL, bottom = PANEL }

local function Hex(value)
	local function Byte(from)
		return tonumber(value:sub(from, from + 1), 16) / 255
	end
	return { Byte(1), Byte(3), Byte(5) }
end

-- The line is four layers, centred on the panel's edge (offset: towards the outside, in pixels). A dark seat under
-- the metal, the metal, a dark bevel along its outside and a soft catch-light along its inside.
local function Layers(weight)
	local bevel = weight / 2 + 0.2
	return {
		weight = weight,
		{ offset = 0, width = weight + 3, color = { 10 / 255, 6 / 255, 2 / 255, 0.85 } },
		{ offset = 0, width = weight, metal = true },
		{ offset = bevel, width = 1.1, color = { 20 / 255, 12 / 255, 4 / 255, 0.9 } },
		{ offset = -bevel, width = 1.1, color = { 1, 232 / 255, 186 / 255, 0.3 } },
	}
end

-- Worked out once: a line's layers by its weight, and its metal's gradient by its finish.
local LAYERS, METALS = {}, {}
for key, finish in pairs(FINISHES) do
	METALS[key] = {}
	for index, stop in ipairs(OWN_STOPS[key] or STOPS) do
		METALS[key][index] = { Hex(finish[stop[1]]), stop[2] }
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Drawing helpers
------------------------------------------------------------------------------------------------------------------------
local Paint = Q.Paint
local Place, Hide, HideAll = Paint.Place, Paint.Hide, Paint.HideAll

-- Corners in the order top-left, top-right, bottom-left, bottom-right. Mirroring the texture coordinates turns the
-- top-left art into the others.
local FLIP = { { false, false }, { true, false }, { false, true }, { true, true } }

local function Mirror(texture, corner, left, right, top, bottom)
	local flip = FLIP[corner]
	if flip[1] then
		left, right = right, left
	end
	if flip[2] then
		top, bottom = bottom, top
	end
	Paint.Crop(texture, left, right, top, bottom)
end

-- Points a corner texture at the quarter ring with the nearest inner/outer ratio.
local function SetRing(texture, corner, ratio)
	local index = math.max(0, math.min(RING.steps - 1, math.floor(ratio * RING.steps + 0.5)))
	local left = (index % RING.across) * RING.cell + RING.margin
	local top = math.floor(index / RING.across) * RING.cell + RING.margin
	Mirror(texture, corner, left / RING.width, (left + RING.region) / RING.width, top / RING.height,
		(top + RING.region) / RING.height)
end

-- Fills a piece of the panel that runs from `from` to `to` (shares of the panel's height), as a background shades it from top to
-- bottom. The plain panel stays one flat colour, exactly as before themes.
local function FillPanel(texture, colors, alpha, from, to)
	if colors == PLAIN then
		Paint.Flat(texture, PANEL[1], PANEL[2], PANEL[3], alpha)
		return
	end
	local top, bottom = colors.top, colors.bottom
	local r, g, b = bottom[1] - top[1], bottom[2] - top[2], bottom[3] - top[3]
	Paint.Shade(texture, "VERTICAL", top[1] + r * to, top[2] + g * to, top[3] + b * to, alpha,
		top[1] + r * from, top[2] + g * from, top[3] + b * from, alpha)
end

-- The metal's colour at a point of the panel (x, y from its top-left corner; it is width by height). `stops`: the
-- finish's gradient.
local function Metal(stops, x, y, width, height)
	local t = (x * width + y * height) / (width * width + height * height)
	t = math.max(0, math.min(1, t))
	for index = 2, #stops do
		local stop = stops[index]
		if t <= stop[2] then
			local before = stops[index - 1]
			local k = (t - before[2]) / math.max(stop[2] - before[2], 1e-6)
			local a, b = before[1], stop[1]
			return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
		end
	end
	local last = stops[#stops][1]
	return last[1], last[2], last[3]
end
F.MetalAt = Metal -- also for the line under Framed's titles (FramedTitle.lua)

-- The gradient of the finish in use, also with no border on.
function F.BorderMetal()
	return METALS[F.BorderFinish()]
end

------------------------------------------------------------------------------------------------------------------------
-- A backdrop's pieces: `panel` (middle, left, right, corners = { 4 }), and those of the rest once they first show. `look`
-- is what to draw, from the settings (Backdrop:Read).
------------------------------------------------------------------------------------------------------------------------
local Backdrop = {}
Backdrop.__index = Backdrop

local function Piece(owner, layer, sublevel, file)
	local texture = owner:CreateTexture(nil, layer, nil, sublevel)
	if file then
		texture:SetTexture(file)
	end
	Hide(texture)
	return texture
end

function F.NewBackdrop(owner)
	local panel = { corners = {} }
	for corner = 1, 4 do
		panel.corners[corner] = Piece(owner, "BACKGROUND", -8, RING.file)
	end
	for _, key in ipairs({ "middle", "left", "right" }) do
		panel[key] = Piece(owner, "BACKGROUND", -8)
	end
	return setmetatable({ owner = owner, panel = panel,
		look = { darkness = 0, sky = 0, pad = 0, drop = 0, radius = 0, border = false } }, Backdrop)
end

-- The metal line, one entry per layer (only the metal one is shaded along an edge, so the others have one piece for each): { corners = { 4 }, edges = { top, bottom, left, right = { pieces } } }.
local function NewLine(owner)
	local line = {}
	for index = 1, 4 do
		local layer = { corners = {}, edges = {} }
		for corner = 1, 4 do
			layer.corners[corner] = Piece(owner, "BORDER", index, RING.file)
		end
		for _, side in ipairs({ "top", "bottom", "left", "right" }) do
			local pieces = {}
			for piece = 1, index == METAL and SEGMENTS or 1 do
				pieces[piece] = Piece(owner, "BORDER", index)
			end
			layer.edges[side] = pieces
		end
		line[index] = layer
	end
	return line
end

------------------------------------------------------------------------------------------------------------------------
-- Painting: the panel and the line. x0, y0 is the panel's top-left corner (below and right of the frame's own), width and
-- height its size, radius its corners (0 for square).
------------------------------------------------------------------------------------------------------------------------
function Backdrop:PaintPanel(x0, y0, width, height, radius)
	local owner, panel = self.owner, self.panel
	local alpha, colors = self.look.darkness, self.look.colors
	if alpha <= 0 then
		Hide(panel.middle)
		Hide(panel.left)
		Hide(panel.right)
		HideAll(panel.corners)
		return
	end
	if radius <= 0 then
		FillPanel(panel.middle, colors, alpha, 0, 1)
		Place(panel.middle, x0, y0, width, height, owner)
		Hide(panel.left)
		Hide(panel.right)
		HideAll(panel.corners)
		return
	end
	local inner = radius / height -- where the side strips start and end, as shares of the height
	FillPanel(panel.middle, colors, alpha, 0, 1)
	FillPanel(panel.left, colors, alpha, inner, 1 - inner)
	FillPanel(panel.right, colors, alpha, inner, 1 - inner)
	Place(panel.middle, x0 + radius, y0, width - 2 * radius, height, owner)
	Place(panel.left, x0, y0 + radius, radius, height - 2 * radius, owner)
	Place(panel.right, x0 + width - radius, y0 + radius, radius, height - 2 * radius, owner)
	local right, bottom = x0 + width - radius, y0 + height - radius
	local top, foot = colors.top, colors.bottom
	for corner, texture in ipairs(panel.corners) do
		SetRing(texture, corner, 0)
		local share = corner <= 2 and inner / 2 or 1 - inner / 2
		Paint.Tint(texture, top[1] + (foot[1] - top[1]) * share, top[2] + (foot[2] - top[2]) * share,
			top[3] + (foot[3] - top[3]) * share, alpha)
		Place(texture, corner % 2 == 1 and x0 or right, corner <= 2 and y0 or bottom, radius, radius, owner)
	end
end

-- One straight run of a layer. The metal is cut into pieces, each shaded along the frame's diagonal gradient; the
-- other layers are one flat piece. `frame` (the backdrop's owner, its look's stops, and the panel's x0, y0, width and
-- height) places a point on the gradient.
local function Run(pieces, layer, x, y, width, height, vertical, frame)
	local owner, stops = frame.owner, frame.stops
	if not layer.metal then
		local color = layer.color
		Paint.Flat(pieces[1], color[1], color[2], color[3], color[4])
		Place(pieces[1], x, y, width, height, owner)
		return
	end
	local length = vertical and height or width
	local step = length / #pieces
	for index, texture in ipairs(pieces) do
		local from = (index - 1) * step
		if vertical then
			local cx = x + width / 2 - frame.x0
			local r, g, b = Metal(stops, cx, y + from + step - frame.y0, frame.width, frame.height)
			local r2, g2, b2 = Metal(stops, cx, y + from - frame.y0, frame.width, frame.height)
			Paint.Shade(texture, "VERTICAL", r, g, b, 1, r2, g2, b2, 1)
			Place(texture, x, y + from, width, step, owner)
		else
			local cy = y + height / 2 - frame.y0
			local r, g, b = Metal(stops, x + from - frame.x0, cy, frame.width, frame.height)
			local r2, g2, b2 = Metal(stops, x + from + step - frame.x0, cy, frame.width, frame.height)
			Paint.Shade(texture, "HORIZONTAL", r, g, b, 1, r2, g2, b2, 1)
			Place(texture, x + from, y, step, height, owner)
		end
	end
end

function Backdrop:PaintLine(x0, y0, width, height, radius)
	local owner, look = self.owner, self.look
	local drawn = self.drawn -- what the line that is there was drawn for; nil while there is none
	if not look.border then
		if drawn then
			self.drawn = nil
			for _, layer in ipairs(self.line) do
				HideAll(layer.corners)
				for _, pieces in pairs(layer.edges) do
					HideAll(pieces)
				end
			end
		end
		return
	end
	if drawn and drawn.layers == look.layers and drawn.stops == look.stops and drawn.radius == radius and drawn.x0 == x0
		and drawn.y0 == y0 and drawn.width == width and drawn.height == height then
		return -- most changes are to something else
	end
	self.line = self.line or NewLine(owner)
	local frame = drawn and wipe(drawn) or {}
	self.drawn = frame
	frame.owner, frame.layers, frame.stops, frame.radius = owner, look.layers, look.stops, radius
	frame.x0, frame.y0, frame.width, frame.height = x0, y0, width, height
	for index, layer in ipairs(self.line) do
		local spec = look.layers[index]
		-- a: how far the layer reaches outside the panel's edge; b: where it starts (negative is inside).
		local a, b = spec.offset + spec.width / 2, spec.offset - spec.width / 2
		local thick = a - b
		local edges = layer.edges
		if radius > 0 then
			local outer = radius + a
			local ratio = math.max(0, radius + b) / outer
			for corner, texture in ipairs(layer.corners) do
				local onLeft, above = corner % 2 == 1, corner <= 2
				SetRing(texture, corner, ratio)
				if spec.metal then
					local r, g, b = Metal(look.stops, onLeft and 0 or width, above and 0 or height, width, height)
					Paint.Tint(texture, r, g, b, 1)
				else
					Paint.Tint(texture, spec.color[1], spec.color[2], spec.color[3], spec.color[4])
				end
				Place(texture, onLeft and x0 - a or x0 + width - radius, above and y0 - a or y0 + height - radius, outer, outer, owner)
			end
			Run(edges.top, spec, x0 + radius, y0 - a, width - 2 * radius, thick, false, frame)
			Run(edges.bottom, spec, x0 + radius, y0 + height + b, width - 2 * radius, thick, false, frame)
			Run(edges.left, spec, x0 - a, y0 + radius, thick, height - 2 * radius, true, frame)
			Run(edges.right, spec, x0 + width + b, y0 + radius, thick, height - 2 * radius, true, frame)
		else
			HideAll(layer.corners)
			Run(edges.top, spec, x0 - a, y0 - a, width + 2 * a, thick, false, frame)
			Run(edges.bottom, spec, x0 - a, y0 + height + b, width + 2 * a, thick, false, frame)
			Run(edges.left, spec, x0 - a, y0 - b, thick, height + 2 * b, true, frame)
			Run(edges.right, spec, x0 + width + b, y0 - b, thick, height + 2 * b, true, frame)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- What to draw, from the settings (of the look in use: a sample's is read and laid out inside Q.WithLook)
------------------------------------------------------------------------------------------------------------------------
-- A slider setting, held inside its range; a missing or hand-edited value falls back to the default.
local function Setting(key)
	local limits = F.BACKDROP_LIMITS[key]
	return math.max(limits[1], math.min(limits[2], tonumber(Q.Get(key)) or Q.defaults[key]))
end

-- Reads into `look` which of them show (`shown`, the background, and `border`), and how far they go: `pad`, from the list to the
-- panel's edge, its corners' `radius`, and `inside` and `outside`, how far the border reaches either side of that edge. Of Framed's own
-- title styles (FramedTitle.lua): `title`, the one in use, and `drop`, how much lower the panel starts for it.
function F.ReadShape(look)
	look.shown = Q.Get("backdrop") and true or false
	look.border = Q.Get("border") and true or false
	local framed = look.shown or look.border
	look.pad = framed and Setting("padding") or 0
	look.radius = framed and Setting("cornerSize") or 0
	look.inside, look.outside = 0, 0
	if look.border then
		local weight = Setting("borderWeight")
		LAYERS[weight] = LAYERS[weight] or Layers(weight)
		look.layers = LAYERS[weight]
		look.stops = F.BorderMetal()
		look.inside, look.outside = look.layers.weight / 2 + 0.75, look.layers.weight / 2 + 1.5
	end
	local title = F.FramedTitle()
	look.title, look.drop = title, F.TitleDrop(title, look)
	return look
end

-- `darkness` is the panel's opacity (0 hides it).
function Backdrop:Read(darkness)
	local look = F.ReadShape(self.look)
	local shown = look.shown
	-- The chosen background colours the panel; the panel shown only while unlocked stays plain. Its pictures show in full
	-- at their default darkness or more, and fade with the panel below that.
	look.background = Q.Background()
	look.colors = shown and look.background.layers and look.background or PLAIN
	look.sky = look.colors ~= PLAIN and Setting("backgroundStrength") * math.min(1, darkness / Q.defaults.pictureOpacity) or 0
	look.darkness = darkness
end

local own -- the tracker's backdrop

-- Draws it round a panel at (x0, y0) from the owner's top-left corner, width by height.
function Backdrop:Layout(x0, y0, width, height)
	local look = self.look
	local visible = look.darkness > 0 or look.border
	if not visible and self.blank then
		return -- every piece is already hidden
	end
	self.blank = not visible
	local radius = math.min(look.radius, width / 2, height / 2)
	self:PaintPanel(x0, y0, width, height, radius)
	self:PaintLine(x0, y0, width, height, radius)
	if self == own then
		F.LayoutSky(self.owner, look.background, x0, y0, width, height, radius, look.sky)
	elseif self.sky or look.sky > 0 then
		self.sky = self.sky or F.NewSky(self.owner)
		self.sky:Layout(look.background, x0, y0, width, height, radius, look.sky)
	end
end

-- A small box in the border's metal, filling its owner from the top left corner: a timer's (FrameTimer.lua). It has the metal with no border on too.
local BOX = { top = { 0.035, 0.035, 0.05 }, bottom = { 0.085, 0.08, 0.095 } }
function Backdrop:Box(width, height, radius, weight)
	LAYERS[weight] = LAYERS[weight] or Layers(weight)
	local look = self.look
	look.darkness, look.colors, look.radius, look.border, look.layers, look.stops = 0.92, BOX, radius, true, LAYERS[weight], F.BorderMetal()
	self:Layout(0, 0, width, height)
end

-- For a sample: moves its background as fast as the settings have it, or stops it. The tracker's own moves by itself
-- (FrameSky.lua).
function Backdrop:Move()
	local speed = Q.BackgroundSpeed()
	if speed <= 0 then
		self:Rest()
	elseif self.sky then
		self.sky:Move(speed)
	end
end

function Backdrop:Rest()
	if self.sky then
		self.sky:Stop()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The search strip: the dark band behind the Quests bar while a search is open (FrameSearch.lua fades it in and out).
-- With the panel or the border showing, it fills the top of the panel inside the line and its rounded corners, tinted
-- from the panel's colour, so it reads as part of the frame. With neither, it is the plain band players have always
-- had, as wide as the bar's own artwork. It is drawn on the header, so the bar's icons and the search box sit above it. A theme has
-- its title picture there, which is dimmed instead (FrameTheme.lua).
------------------------------------------------------------------------------------------------------------------------
local STRIP_PLAIN = { 0.071, 0.059, 0.047, 0.93 }
local STRIP_RULE = { 0.863, 0.655, 0.498, 0.6 }
local strip -- { header, middle, left, right, corners = { top-left, top-right, and the lower two }, rule, all }
local stripAlpha = 0

-- The strip's colour inside a frame: the panel's top colour lifted a little, and more opaque than the panel, so the bar stays
-- solid over a bright world even when the panel is faint.
local function StripColor(colors, darkness)
	local top = colors.top
	local function Lift(value)
		return math.min(1, value * 1.6 + 6 / 255)
	end
	return Lift(top[1]), Lift(top[2]), Lift(top[3]), math.max(0.72, math.min(0.93, darkness + 0.3))
end

function F.CreateSearchStrip(header)
	local function Piece(sublevel, ring)
		local texture = header:CreateTexture(nil, "BACKGROUND", nil, sublevel)
		if ring then
			texture:SetTexture(RING.file)
		end
		Hide(texture)
		return texture
	end
	strip = { header = header, middle = Piece(3), left = Piece(3), right = Piece(3), rule = Piece(4) }
	strip.corners = { Piece(3, true), Piece(3, true), Piece(3, true), Piece(3, true) }
	strip.all = { strip.middle, strip.left, strip.right, strip.rule, unpack(strip.corners) }
end

-- Lays the strip out for the current look and frame size, at its current opacity (hidden at 0).
local LayoutStrip = Q.InDrawnLook(function()
	if not (strip and own) then
		return
	end
	F.DimTheme(stripAlpha)
	if stripAlpha <= 0 or Q.Look() or own.look.title then -- those keep what they have, and only the box is dark
		HideAll(strip.all)
		return
	end
	local header, middle, rule, look = strip.header, strip.middle, strip.rule, own.look
	local width, height = header:GetWidth(), header:GetHeight()
	local frameHeight = own.owner:GetHeight()
	if not width or width <= 0 or not frameHeight or frameHeight <= 0 then
		return -- the frame has no size yet; it is laid out again as it gets one
	end
	Paint.Flat(rule, STRIP_RULE[1], STRIP_RULE[2], STRIP_RULE[3], STRIP_RULE[4])
	if not (look.darkness > 0 or look.border) then
		local overhang = 10 -- as far as the shade behind the title goes
		Paint.Flat(middle, STRIP_PLAIN[1], STRIP_PLAIN[2], STRIP_PLAIN[3], STRIP_PLAIN[4])
		Place(middle, -overhang, 0, width + 2 * overhang, height, header)
		Place(rule, -overhang, height - 1, width + 2 * overhang, 1, header)
		Hide(strip.left)
		Hide(strip.right)
		HideAll(strip.corners)
	else
		-- Inside the border, from the panel's top down to the bar's line. With a border or a background of its own the bar starts at that top
		-- and has its line (FrameTheme.lua); the panel shown only while unlocked goes `pad` over it.
		local pad = look.pad
		local inset = look.border and look.inside or 0
		local framed = F.ThemeArt() ~= nil
		local x0, y0 = inset - pad, framed and 0 or inset - pad
		local w, h = width + 2 * (pad - inset), height - y0
		local radius = math.min(look.radius, width / 2 + pad, frameHeight / 2 + pad)
		local alone = framed and F.BarAlone() -- it is all there is of the frame, and rounded below as well
		local r = math.max(0, math.min(radius - inset, alone and h / 2 or h, w / 2))
		local foot = alone and r or 0
		local red, green, blue, alpha = StripColor(look.colors, look.darkness)
		for _, texture in ipairs({ middle, strip.left, strip.right }) do
			Paint.Flat(texture, red, green, blue, alpha)
		end
		Place(middle, x0 + r, y0, w - 2 * r, h, header)
		Place(strip.left, x0, y0 + r, r, h - r - foot, header)
		Place(strip.right, x0 + w - r, y0 + r, r, h - r - foot, header)
		for corner, texture in ipairs(strip.corners) do
			SetRing(texture, corner, 0)
			Paint.Tint(texture, red, green, blue, alpha)
			local size = corner <= 2 and r or foot
			Place(texture, corner % 2 == 1 and x0 or x0 + w - r, corner <= 2 and y0 or y0 + h - size, size, size, header)
		end
		if framed then
			Hide(rule)
		else
			Place(rule, x0, height - 1, w, 1, header)
		end
	end
	for _, texture in ipairs(strip.all) do
		texture:SetAlpha(stripAlpha)
	end
end)

-- Sets the strip's opacity (0 hides it). FrameSearch.lua calls this every frame while it fades, so only showing or
-- hiding it lays it out again; the frame's own changes reach it through F.LayoutBackdrop.
function F.SetSearchStrip(alpha)
	if not strip then
		return
	end
	local relayout = stripAlpha <= 0 or alpha <= 0
	stripAlpha = alpha
	if relayout then
		LayoutStrip()
		return
	end
	F.DimTheme(alpha)
	for _, texture in ipairs(strip.all) do
		texture:SetAlpha(alpha)
	end
end

function F.SearchStripAlpha()
	return stripAlpha
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own
------------------------------------------------------------------------------------------------------------------------
function F.CreateBackdrop(frame)
	own = F.NewBackdrop(frame)
end

function F.BackdropLook()
	return own.look
end

-- Lays every piece out for the frame's current size. Runs after each setting change and whenever the frame resizes.
function F.LayoutBackdrop()
	if not own then
		return
	end
	local width, height = own.owner:GetWidth(), own.owner:GetHeight()
	if width and width > 0 and height and height > 0 then
		local pad = own.look.pad
		F.LayoutTheme(own.look)
		local drop = own.look.drop
		own:Layout(-pad, drop - pad, width + 2 * pad, height + 2 * pad - drop)
	end
	LayoutStrip()
end

-- Reads the settings and repaints. Frame.lua decides the darkness, since the panel also shows while the frame is
-- unlocked.
function F.PaintBackdrop(darkness)
	if not own then
		return
	end
	own:Read(darkness or 0)
	-- Clamp to the screen by the panel and line, not the bare frame, so neither is cut off at a screen edge. Frame.lua
	-- calls this only when the frame may move (no quest item button on screen in combat; see Locked() there).
	local host, look = own.owner, own.look
	local reach = look.pad + (look.border and look.outside + 0.5 or 0)
	if host.qcReach ~= reach then
		host.qcReach = reach
		host:SetClampRectInsets(-reach, reach, reach, -reach)
	end
	F.LayoutBackdrop()
end

------------------------------------------------------------------------------------------------------------------------
-- A window onto a background for its picture in the settings, width by height, drawn on a panel as wide as the default
-- tracker. sample:ShowStyle(key) draws that background, once it can be seen, so that its pictures aren't loaded before;
-- sample:Hover(on) moves it while the mouse is on the picture.
------------------------------------------------------------------------------------------------------------------------
local WINDOW = { width = 320, height = 420 }
function F.BackgroundSample(parent, width, height)
	local sample = CreateFrame("Frame", nil, parent)
	sample:SetSize(width, height)
	sample:SetClipsChildren(true)
	local owner = CreateFrame("Frame", nil, sample)
	owner:SetScale(width / WINDOW.width)
	owner:SetSize(WINDOW.width, WINDOW.height)
	local fill = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
	fill:SetAllPoints()
	local sky = F.NewSky(owner, false, true)
	local wanted, drawn
	local function Draw()
		if drawn == wanted or not sample:IsVisible() then
			return
		end
		drawn = wanted
		local background = Q.FindBackground(wanted)
		owner:SetPoint("TOPLEFT", 0, background.view or 0)
		FillPanel(fill, background.layers and background or PLAIN, 1, 0, 1)
		sky:Layout(background, 0, 0, WINDOW.width, WINDOW.height, 0, 1)
	end
	sample:SetScript("OnShow", Draw)
	function sample:ShowStyle(key)
		wanted = key
		Draw()
	end
	function sample:Hover(on)
		local speed = Q.BackgroundSpeed()
		if on and speed > 0 then
			sky:Move(speed)
		elseif sky.moving then
			sky:Hold()
		end
	end
	sample:SetScript("OnHide", function() -- the mouse never leaves a picture when the window closes under it
		sample:Hover(false)
	end)
	return sample
end

------------------------------------------------------------------------------------------------------------------------
-- For the unlocked controls (Frame.lua): where the panel and border end, the corner radius, and rounded shapes drawn
-- from the same quarter-ring art
------------------------------------------------------------------------------------------------------------------------
-- How far the panel and the border's line reach outside the frame, the panel's corner radius (0 for square), and its
-- padding (how far the panel alone reaches).
function F.BackdropReach()
	local look = own.look
	return look.pad + (look.border and look.outside or 0), look.radius, look.pad
end

-- Draws `texture` as the quarter ring of `corner` (1 top-left .. 4 bottom-right) whose inner radius is `ratio` of its
-- outer one; 0 fills the quarter.
function F.SetRingTexture(texture, corner, ratio)
	texture:SetTexture(RING.file)
	SetRing(texture, corner, ratio)
end

-- A box with rounded corners on `frame`, filling it: a fill and a 1-unit outline. Unlike the panel (PaintPanel), which is
-- placed by number each time the frame changes size, every piece is anchored to the frame, so the box follows its size
-- by itself. `lines`: another frame of the same size for the outline, to show it apart from the fill. box:Paint(radius, fill, edge) colours it ({ r, g, b, a } each); radius 0 draws it square.
local CORNER_POINTS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
function F.RoundedBox(frame, lines)
	local box = { fill = {}, edge = {} }
	lines = lines or frame
	for corner = 1, 4 do
		box.fill[corner] = frame:CreateTexture(nil, "BACKGROUND")
		box.edge[corner] = lines:CreateTexture(nil, "BORDER")
	end
	box.middle, box.left, box.right = frame:CreateTexture(nil, "BACKGROUND"), frame:CreateTexture(nil, "BACKGROUND"),
		frame:CreateTexture(nil, "BACKGROUND")
	box.top, box.bottom = lines:CreateTexture(nil, "BORDER"), lines:CreateTexture(nil, "BORDER")
	box.sideL, box.sideR = lines:CreateTexture(nil, "BORDER"), lines:CreateTexture(nil, "BORDER")

	function box:Paint(radius, fill, edge)
		local r = radius > 0 and math.max(1, radius) or 0
		for corner = 1, 4 do
			self.fill[corner]:SetShown(r > 0)
			self.edge[corner]:SetShown(r > 0)
			local point = CORNER_POINTS[corner]
			for _, texture in ipairs({ self.fill[corner], self.edge[corner] }) do
				texture:ClearAllPoints()
				texture:SetPoint(point, frame, point)
				texture:SetSize(r, r)
			end
			F.SetRingTexture(self.fill[corner], corner, 0)
			F.SetRingTexture(self.edge[corner], corner, (r - 1) / r)
			self.fill[corner]:SetVertexColor(fill[1], fill[2], fill[3], fill[4])
			self.edge[corner]:SetVertexColor(edge[1], edge[2], edge[3], edge[4])
		end
		-- Each run is anchored at both ends along one edge and given its thickness (nil: it stretches across).
		local function Span(texture, from, fromX, fromY, to, toX, toY, color, width, height)
			texture:ClearAllPoints()
			texture:SetPoint(from, frame, from, fromX, fromY)
			texture:SetPoint(to, frame, to, toX, toY)
			if width then
				texture:SetWidth(width)
			end
			if height then
				texture:SetHeight(height)
			end
			texture:SetColorTexture(color[1], color[2], color[3], color[4])
		end
		-- The fill: a middle column the full height, and the sides between the corners. The outline: straight runs
		-- between the corners, 1 unit thick, drawn over the fill's edge.
		Span(self.middle, "TOPLEFT", r, 0, "BOTTOMRIGHT", -r, 0, fill)
		Span(self.left, "TOPLEFT", 0, -r, "BOTTOMLEFT", 0, r, fill, r)
		Span(self.right, "TOPRIGHT", 0, -r, "BOTTOMRIGHT", 0, r, fill, r)
		Span(self.top, "TOPLEFT", r, 0, "TOPRIGHT", -r, 0, edge, nil, 1)
		Span(self.bottom, "BOTTOMLEFT", r, 0, "BOTTOMRIGHT", -r, 0, edge, nil, 1)
		local side = r > 0 and r or 1 -- square: the sides run between the top and bottom lines
		Span(self.sideL, "TOPLEFT", 0, -side, "BOTTOMLEFT", 0, side, edge, 1)
		Span(self.sideR, "TOPRIGHT", 0, -side, "BOTTOMRIGHT", 0, side, edge, 1)
		self.left:SetShown(r > 0)
		self.right:SetShown(r > 0)
	end
	-- Shows or hides every piece (Paint again after showing: a square box leaves its corner pieces hidden).
	function box:SetShown(shown)
		for _, list in ipairs({ self.fill, self.edge }) do
			for _, texture in ipairs(list) do
				texture:SetShown(shown)
			end
		end
		for _, key in ipairs({ "middle", "left", "right", "top", "bottom", "sideL", "sideR" }) do
			self[key]:SetShown(shown)
		end
	end
	return box
end
