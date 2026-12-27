-- Clean Quest Tracker: the few calls that what moves and what is drawn again and again is painted with. Each remembers, on the texture,
-- what it said last, and tells the game only what is new. So drawing code can go over all of its pieces every time (each frame that the
-- list's height eases, each setting, each redraw), and what stays as it is costs nothing.
--
-- A texture that is placed, shown or coloured here has that done here only, or what is remembered is wrong.

local _, Q = ...
local Paint = {}
Q.Paint = Paint

function Paint.Mix(from, to, share)
	return from[1] + (to[1] - from[1]) * share, from[2] + (to[2] - from[2]) * share, from[3] + (to[3] - from[3]) * share
end

-- Whether any of these is other than it was when this was last asked with that `memory`, a table kept for it.
local function Changed(memory, ...)
	local changed = false
	for index = 1, select("#", ...) do
		local value = (select(index, ...))
		if memory[index] ~= value then
			memory[index], changed = value, true
		end
	end
	return changed
end
Paint.Changed = Changed

-- The table a region keeps for one kind of thing.
local function Memory(region, kind)
	local memory = region[kind]
	if not memory then
		memory = {}
		region[kind] = memory
	end
	return memory
end

------------------------------------------------------------------------------------------------------------------------
-- Whether it shows, and where
------------------------------------------------------------------------------------------------------------------------
function Paint.Show(region)
	if region.paintShown ~= true then
		region.paintShown = true
		region:Show()
	end
end

function Paint.Hide(region)
	if region.paintShown ~= false then
		region.paintShown = false
		region:Hide()
	end
end

function Paint.Shown(region, shown)
	if shown then
		Paint.Show(region)
	else
		Paint.Hide(region)
	end
end

function Paint.HideAll(list)
	for _, region in pairs(list) do
		Paint.Hide(region)
	end
end

function Paint.Size(region, width, height)
	local wide, high = region.paintWidth ~= width, region.paintHeight ~= height
	region.paintWidth, region.paintHeight = width, height
	if wide and high then
		region:SetSize(width, height)
	elseif wide then
		region:SetWidth(width)
	elseif high then
		region:SetHeight(height)
	end
end

-- Its top-left corner x right of and y below the top-left corner of `anchor`. Hidden with no size.
function Paint.Place(region, x, y, width, height, anchor)
	if width <= 0.01 or height <= 0.01 then
		Paint.Hide(region)
		return
	end
	if Changed(Memory(region, "paintAt"), x, y, anchor) then
		region:SetPoint("TOPLEFT", anchor, "TOPLEFT", x, -y)
	end
	Paint.Size(region, width, height)
	Paint.Show(region)
end

-- Its middle there. A region is placed by one of the two, never both.
function Paint.Center(region, x, y, anchor)
	if Changed(Memory(region, "paintAt"), x, y, anchor) then
		region:SetPoint("CENTER", anchor, "TOPLEFT", x, -y)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Its colours
------------------------------------------------------------------------------------------------------------------------
-- A picture's one colour.
function Paint.Tint(texture, r, g, b, a)
	a = a or 1
	if Changed(Memory(texture, "paintInk"), "tint", r, g, b, a) then
		texture:SetVertexColor(r, g, b, a)
	end
end

-- One flat colour, with no picture.
function Paint.Flat(texture, r, g, b, a)
	a = a or 1
	if Changed(Memory(texture, "paintInk"), "flat", r, g, b, a) then
		texture:SetVertexColor(1, 1, 1, 1) -- a gradient stays on the texture otherwise
		texture:SetColorTexture(r, g, b, a)
	end
end

-- A picture's colours, from one to another, without remembering it: for a texture that is coloured elsewhere too. way: "HORIZONTAL", from
-- the left, or "VERTICAL", from the foot. A client that refuses gives the one half way. Every gradient goes through here: the
-- game's CreateColor makes some 2 KB each time, so the same two are used for all of them.
local low, high
function Paint.Gradient(texture, way, r, g, b, a, r2, g2, b2, a2)
	if not low and CreateColor then
		low, high = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)
	end
	if low then
		low.r, low.g, low.b, low.a, high.r, high.g, high.b, high.a = r, g, b, a, r2, g2, b2, a2
	end
	if not (low and pcall(texture.SetGradient, texture, way, low, high)) then
		texture:SetVertexColor((r + r2) / 2, (g + g2) / 2, (b + b2) / 2, (a + a2) / 2)
	end
end

function Paint.Grade(texture, way, ...)
	if Changed(Memory(texture, "paintInk"), way, ...) then
		Paint.Gradient(texture, way, ...)
	end
end

-- The same with no picture.
function Paint.Shade(texture, way, ...)
	local was = Memory(texture, "paintInk")[1]
	if was ~= "HORIZONTAL" and was ~= "VERTICAL" then
		texture:SetColorTexture(1, 1, 1, 1)
	end
	Paint.Grade(texture, way, ...)
end

function Paint.Alpha(texture, alpha)
	if texture.paintAlpha ~= alpha then
		texture.paintAlpha = alpha
		texture:SetAlpha(alpha)
	end
end

function Paint.Grey(texture, grey)
	if texture.paintGrey ~= grey then
		texture.paintGrey = grey
		texture:SetDesaturated(grey)
	end
end

-- The part of its picture that shows.
function Paint.Crop(texture, left, right, top, bottom)
	if Changed(Memory(texture, "paintCrop"), left, right, top, bottom) then
		texture:SetTexCoord(left, right, top, bottom)
	end
end

-- Lands on the screen's pixels, or it is sharp here and soft there.
function Paint.Crisp(texture)
	if texture.SetSnapToPixelGrid then
		texture:SetSnapToPixelGrid(true)
		texture:SetTexelSnappingBias(0)
	end
end
