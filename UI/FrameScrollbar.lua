-- Clean Quest Tracker: the scroll bar beside the list, in the style each module has chosen (F.SCROLLBARS). The real one lies over a slider of the game's
-- (Frame.lua), which has the mouse; the settings window draws the same. bar:Set(value, range) says where the list is.
--
-- What marks that place is always exactly there. In two styles a light comes after it: `back` is how far off its far end is, so it is longer the
-- faster the list went. The clock runs only until it is there.
--
-- Lengths are points: a pixel of a 4K screen at the usual UI scale, POINT units. Sharp parts have an odd number of whole pixels to their width, round one middle.

local _, Q = ...
local F, T, Paint = Q.Frame, Q.Tracker, Q.Paint

F.SCROLLBARS = {
	{ key = "polished", name = "Polished" },
	{ key = "groove", name = "Groove" },
	{ key = "tube", name = "Filled tube" },
	{ key = "wisp", name = "Wisp" },
}
local POINT = 0.548
local GOLD = { r = 0.85, g = 0.67, b = 0.3 } -- where no theme has a colour for it
local WARM = { [0] = 0, 0.32, 0.62 } -- how much whiter a handle is: at rest, under the mouse, held

-- The parts, by where they are in Media\Scrollbar (tools/scroll_bar.py, 128 by 64). `ends`: the share of it that each of its round ends is.
local function Part(level, left, right, ends, soft, add, file)
	return { level = level, left = left / 128, right = right / 128, ends = ends, soft = soft, add = add, file = file or "Scrollbar" }
end
local GROOVE, TUBE, PILL, FILL = Part(0, 2, 20, 0.25), Part(0, 42, 60, 0.25), Part(2, 24, 38, 0.1875), Part(1, 64, 74, 0.09375)
local SHADOW, RAIL = Part(0, 79, 81), Part(1, 79, 81) -- lines that fade out at both ends
local GLOW = Part(3, 86, 96, nil, false, true) -- from nothing at its top to all of it at its foot
local TAIL, TRAIL = Part(3, 100, 118, nil, true, true), Part(2, 100, 118, nil, true, true) -- the same, from a point
local function Orb(level, ends)
	return Part(level, 0, 128, ends, true, true, "ScrollOrb")
end
local LIGHT, HALO, ORB, CORE = Orb(1, 0.5), Orb(4), Orb(5), Orb(6)

local Bar = {}
Bar.__index = Bar

function F.NewScrollbar(owner)
	local bar = setmetatable({ owner = owner, pieces = {}, high = 0, hot = 0, value = 0, range = 0, head = 0, mid = 0, back = 0, far = 0, gone = 0, speed = 0,
		flash = 0, swell = 0 }, Bar)
	local clock = CreateFrame("Frame", nil, owner)
	clock:Hide()
	clock:SetScript("OnUpdate", function(_, elapsed)
		bar:Step(math.min(elapsed, 0.05))
	end)
	clock:SetScript("OnHide", function()
		bar:Rest()
	end)
	owner:SetScript("OnSizeChanged", function()
		bar:Fit()
	end)
	owner:SetScript("OnHide", function() -- no button comes up on what is hidden while it is held
		bar:Heat(0, true)
	end)
	bar.clock = clock
	return bar
end

-- A share of the way from a colour to white (1) or black (0).
local function To(color, white, share)
	return color.r + (white - color.r) * share, color.g + (white - color.g) * share, color.b + (white - color.b) * share
end

-- The part's texture at `slot`, `y` down the bar and `wide` by `tall`, showing its picture from `top` to `foot`.
function Bar:Put(part, slot, y, wide, tall, top, foot)
	local slots = self.pieces[part]
	if not slots then
		slots = {}
		self.pieces[part] = slots
	end
	local piece = slots[slot]
	if not piece then
		piece = self.owner:CreateTexture(nil, "ARTWORK", nil, part.level)
		piece:SetTexture(Q.MEDIA .. part.file)
		if part.add then
			piece:SetBlendMode("ADD")
		end
		if not part.soft then
			Paint.Crisp(piece)
		elseif piece.SetSnapToPixelGrid then -- it moves by less than a pixel at a time
			piece:SetSnapToPixelGrid(false)
			piece:SetTexelSnappingBias(0)
		end
		slots[slot] = piece
	end
	local dots = self.dots -- pixels to a point
	local foots = (y + tall) * dots
	y, wide = y * dots, wide * dots
	if not part.soft then
		y, foots, wide = math.floor(y + 0.5), math.floor(foots + 0.5), math.max(1, 2 * math.floor((wide - 0.99) / 2) + 1)
	end
	local pixel = self.pixel
	Paint.Place(piece, self.x - wide / 2 * pixel, self.y + y * pixel, wide * pixel, (foots - y) * pixel, self.owner)
	Paint.Crop(piece, part.left, part.right, top, foot)
	return piece
end

-- One whose ends keep their shape, from one colour at its top to another at its foot.
function Bar:Long(part, y, tall, cap, wide, alpha, r, g, b, r2, g2, b2)
	local dots, ends = self.dots, part.ends
	y, tall = math.floor(y * dots + 0.5) / dots, math.floor(tall * dots + 0.5) / dots
	cap = math.min(tall / 2, math.max(1, math.floor(cap * dots + 0.5)) / dots)
	Paint.Tint(self:Put(part, 1, y, wide, cap, 0, ends), r, g, b, alpha)
	Paint.Grade(self:Put(part, 2, y + cap, wide, tall - 2 * cap, ends, 1 - ends), "VERTICAL", r2 or r, g2 or g, b2 or b, alpha, r, g, b, alpha)
	Paint.Tint(self:Put(part, 3, y + tall - cap, wide, cap, 1 - ends, 1), r2 or r, g2 or g, b2 or b, alpha)
end

-- The thin line that a handle or a light goes along.
function Bar:Line()
	self:Lit(SHADOW, 0, 3, self.tall, 0.38, false, 0, 0, 0)
	self:Lit(RAIL, 0, 1, self.tall, 0.42, false, To(self.rule, 1, 0))
end

-- A light or a line in one colour. `up`: the other way round.
function Bar:Lit(part, y, wide, tall, alpha, up, r, g, b)
	Paint.Tint(self:Put(part, 1, y, wide, alpha > 0.004 and tall or 0, up and 1 or 0, up and 0 or 1), r, g, b, alpha)
end

------------------------------------------------------------------------------------------------------------------------
-- The styles. HEAD, for those with a light: two lags in seconds, one behind the other, the least it does in a second, so that it ends with a snap, and
-- how far down the place is.
------------------------------------------------------------------------------------------------------------------------
local DRAW, HEAD = {}, {}
local LEAST = 44 -- how long a handle is at least

-- A round, shaded handle, as long as the part of the list that shows, with a light round it under the mouse. In `room` points, `edge` from the top.
function Bar:Handle(edge, room, glow, bright, wide)
	local lit, hot = self.lit[self.hot], self.hot
	local long = math.max(LEAST, self.share * room)
	local y = edge + self.at * (room - long)
	self:Long(LIGHT, y - glow, long + 2 * glow, glow, 2.6 * glow + 5, hot == 2 and bright or hot * 0.2, To(lit, 1, 0))
	local r, g, b = To(lit, 1, 0.12)
	self:Long(PILL, y, long, 6, wide, 1, r, g, b, To(lit, 0, 0.22))
end

function DRAW:polished()
	self:Line()
	self:Handle(0, self.tall, 8, 0.34, self.hot > 0 and 9 or 7)
end

function DRAW:groove()
	self:Long(GROOVE, 0, self.tall, 8, 9, 1, To(self.rule, 1, 0.25))
	self:Handle(1, self.tall - 2, 6, 0.36, 7)
end

HEAD.tube = { 0.12, 0.07, 150, function(self)
	return (self.tall - 4) * (self.at * (1 - self.share) + self.share)
end }
function DRAW:tube()
	local full, behind, quick, warm = self.head, self.back, math.min(1, self.speed / 1100), self.hot * 0.25
	self:Long(TUBE, 0, self.tall, 8, 9, 0.9, To(self.rule, 1, 0))
	local r, g, b = To(self.from, 1, warm / 2)
	self:Long(FILL, 2, full, 3, 5, 1, r, g, b, To(self.tip, 1, warm))
	-- Brightest at the tip and nothing at its far end, whichever side of the tip it is on. It ends 2 short of the tip, which is round.
	local gap = math.abs(behind)
	self:Lit(GLOW, full + math.min(0, behind), 5, gap, gap > 3 and (behind > 0 and 0.8 or 0.7) * math.min(1, gap / 40) or 0, behind > 0, To(self.tip, 0, 0.12))
	self:Lit(HALO, full - 17 - quick * 14, 20 + quick * 4, 34 + quick * 20, 0.5 + 0.4 * quick + warm / 2, false, To(self.tip, 1, 0.2))
	self:Lit(CORE, full - 5, 9, 11, 0.7, false, 1, 1, 1)
end

HEAD.wisp = { 0.115, 0.075, 220, function(self)
	return 9 + self.at * (self.tall - 18)
end }
function DRAW:wisp()
	local head, behind, quick, rule = self.head, self.back, math.min(1, self.speed / 1100), self.rule
	local pop = math.max(self.swell, self.hot * 0.4)
	self:Line()
	local from, long = head + math.min(0, behind), math.abs(behind)
	self:Lit(TRAIL, from, 15, long, 0.55, behind > 0, To(rule, 1, 0.12))
	self:Lit(TAIL, from, 8, long, 0.95, behind > 0, To(rule, 1, 0.3))
	local drawn = quick * 12 -- out by its own speed
	self:Lit(HALO, head - 17 - drawn - pop * 7, 27 + pop * 5, 34 + 2 * drawn + pop * 14, 0.62 + 0.25 * quick + 0.38 * pop, false, To(rule, 1, 0.12))
	self:Lit(ORB, head - 9.5 - drawn * 0.6 - pop * 3, 15 + pop * 2, 19 + 1.2 * drawn + pop * 6, 0.95, false, To(rule, 1, 0.3))
	self:Lit(CORE, head - 5.5 - drawn * 0.3, 9, 11 + 0.6 * drawn, 0.95, false, To(rule, 1, 0.65))
end

function Bar:Draw()
	if self.style and self.high > 0 then
		DRAW[self.style](self)
	end
end

-- The style and the colours of the look that is on.
function Bar:Paint()
	local style = Q.Get("scrollBar")
	style = DRAW[style] and style or "polished"
	local own = Q.HasThemeColor("rule") and Q.Color("rule")
	self.rule = own or GOLD
	self.lit = {}
	for hot = 0, 2 do
		local r, g, b = To(self.rule, 1, WARM[hot])
		self.lit[hot] = { r = r, g = g, b = b }
	end
	-- The tube is filled as the progress bars are, or where those have one colour, from a darker one to a lighter.
	local color = Q.Color("colorBar")
	self.from, self.tip = Q.Color("barStart"), Q.Color("barTip")
	if not Q.HasThemeColor("barTip") or self.tip.r == color.r and self.tip.g == color.g and self.tip.b == color.b then
		local r, g, b = To(color, 0, 0.45)
		self.from = { r = r, g = g, b = b }
		r, g, b = To(color, 1, 0.35)
		self.tip = { r = r, g = g, b = b }
	end
	if style ~= self.style then
		for _, slots in pairs(self.pieces) do
			Paint.HideAll(slots)
		end
		self.style = nil
		self:Rest()
		self.style = style
	end
	self:Fit()
end

-- Its size and place among the screen's pixels.
function Bar:Fit()
	local owner = self.owner
	local dots = T.PixelsPerUnit(owner)
	local left, top = (owner:GetLeft() or 0) * dots, (owner:GetTop() or 0) * dots
	self.high = owner:GetHeight() or 0
	self.pixel, self.dots = 1 / dots, POINT * dots
	self.x, self.y = (math.floor(left + 4 * dots) + 0.5 - left) / dots, (top - math.floor(top)) / dots
	self.tall = math.floor((self.high - self.y) * dots) / self.dots
	self:Place()
end

-- Where the list is. `scrolled`: it went there, so the light comes after; else only the bar or the list became another length.
function Bar:Place(scrolled)
	if not self.style then
		return
	end
	local view = self.high + 8 -- as much of the list as shows
	self.at, self.share = self.range > 0 and self.value / self.range or 0, view / (view + self.range)
	local head = HEAD[self.style]
	if head then
		local was = self.head
		self.head = head[4](self)
		if scrolled and self.owner:IsVisible() and Q.Motion.Fades() then
			local went = self.head - was
			self.mid, self.back, self.gone = self.mid - went, self.back - went, self.gone + math.abs(went)
			self.clock:Show()
		end
	end
	if self.thumb then -- what the mouse takes hold of is where the handle is
		Paint.Size(self.thumb, 8, self.style == "wisp" and 34 or math.max(LEAST * POINT, self.share * self.high))
	end
	self:Draw()
end

function Bar:Set(value, range)
	local scrolled = math.abs(value - self.value) > 0.01 -- the game rounds what it keeps
	if scrolled or range ~= self.range then
		self.value, self.range = value, range
		self:Place(scrolled)
	end
end

-- The mouse on it (1), holding it (2) or neither (0). One that is held stays so past the bar's side.
function Bar:Heat(hot, let)
	if self.hot ~= 2 or let then
		self.hot = hot
		self:Draw()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- How the light comes after
------------------------------------------------------------------------------------------------------------------------
-- The further behind, the faster, and never slower than `least`.
local function Follow(at, to, elapsed, lag, least)
	local gap = to - at
	local step = math.max(math.abs(gap) * (1 - math.exp(-elapsed / lag)), least * elapsed)
	return math.abs(gap) <= step and to or at + (gap > 0 and step or -step)
end

function Bar:Step(elapsed)
	local head = HEAD[self.style]
	if not head or elapsed <= 0 then
		return
	end
	self.speed = self.speed + (self.gone / elapsed - self.speed) * math.min(1, elapsed * 25)
	self.gone = 0
	self.mid = Follow(self.mid, 0, elapsed, head[1], 0)
	self.mid = math.abs(self.mid) < 0.5 and 0 or self.mid
	self.back = Follow(self.back, self.mid, elapsed, head[2], head[3])
	-- After a long way the wisp swells for a moment as its trail lands.
	local gap = math.abs(self.back)
	self.far = math.max(self.far, gap)
	if gap < 30 and self.far > 45 then
		self.flash, self.far = math.max(self.flash, math.min(1, self.far / 140)), 0
	end
	self.flash = math.max(0, self.flash - elapsed / 0.3)
	self.swell = self.swell + (math.min(1, self.flash * 1.4) - self.swell) * math.min(1, elapsed * 22)
	if gap == 0 and self.mid == 0 and self.flash == 0 and self.swell < 0.01 and self.speed < 5 then
		self.clock:Hide() -- and with that it rests
	else
		self:Draw()
	end
end

function Bar:Rest()
	self.mid, self.back, self.far, self.gone, self.speed, self.flash, self.swell = 0, 0, 0, 0, 0, 0, 0
	self.clock:Hide()
	self:Draw()
end

-- Shows how it moves, in the settings window: down a list, a moment there, and up again.
function Bar:Play()
	local Tween, low, high = Q.Motion.Tween, self.range * 0.08, self.range * 0.86
	local function Go(value)
		self:Set(value, self.range)
	end
	if Q.Motion.On() then
		Tween(self, self.value, high, 0.3, Go, function()
			Tween(self, 0, 1, 0.5, function() end, function()
				Tween(self, high, low, 0.3, Go)
			end)
		end)
	end
end
