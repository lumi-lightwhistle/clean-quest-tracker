-- The scroll bar's styles (UI/FrameScrollbar.lua): what marks the place is always there at once, the light behind it is longer the faster the list went, fades
-- away from the tip on both sides, and is gone soon after; and nothing runs, or is drawn, that shouldn't be.
local check = TEST.check
local Q, env = TEST.Client({}, function(e)
	e.GetPhysicalScreenSize = function() return 3840, 1401.6 end -- 1.825 pixels to a unit
end)
local F, Motion = Q.Frame, Q.Motion
local FRAME = 1 / 60

-- A frame that keeps what is said to it and to its textures.
local clock, textures
local function Owner(high, left)
	local owner = { scripts = {}, visible = true }
	textures = {}
	function owner:SetScript(name, act) self.scripts[name] = act end
	function owner:GetHeight() return high end
	function owner:GetLeft() return left or 100 end
	function owner:GetTop() return 700.3 end
	function owner:GetEffectiveScale() return 1 end
	function owner:IsVisible() return self.visible end
	function owner:CreateTexture()
		local piece = { shown = true }
		function piece:SetPoint(_, _, _, x, y) self.x, self.y = x, -y end
		function piece:SetSize(w, h) self.w, self.h = w, h end
		function piece:SetWidth(w) self.w = w end
		function piece:SetHeight(h) self.h = h end
		function piece:Show() self.shown = true end
		function piece:Hide() self.shown = false end
		function piece:SetTexCoord(_, _, top, foot) self.top, self.foot = top, foot end
		function piece:SetVertexColor(r, g, b, a) self.color = { r, g, b, a } end
		function piece:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
		setmetatable(piece, { __index = function(_, name) return name:find("^%u") and function() end or nil end })
		textures[#textures + 1] = piece
		return piece
	end
	return owner
end
local function New(style, theme, high)
	Q.SetTheme(theme or "original")
	Q.Set("scrollBar", style)
	local make = env.CreateFrame
	env.CreateFrame = function()
		clock = { shown = true, scripts = {}, SetScript = function(self, name, act) self.scripts[name] = act end }
		function clock:Show() self.shown = true end
		function clock:Hide()
			local was = self.shown
			self.shown = false
			if was and self.scripts.OnHide then self.scripts.OnHide() end
		end
		return clock
	end
	local owner = Owner(high or 300)
	local bar = F.NewScrollbar(owner)
	env.CreateFrame = make
	bar:Set(0, 600)
	bar:Paint()
	return bar, owner
end
local function Tick(count)
	for _ = 1, count or 1 do
		if clock.shown then clock.scripts.OnUpdate(clock, FRAME) end
	end
end
-- Scrolls to `to` in `frames`, evenly. Returns how long the light behind it got.
local function Go(bar, to, frames)
	local from, long = bar.value, 0
	for step = 1, frames do
		bar:Set(from + (to - from) * step / frames, bar.range)
		Tick()
		long = math.max(long, math.abs(bar.back))
	end
	return long
end
local function Seen()
	local count = 0
	for _, piece in ipairs(textures) do count = count + (piece.shown and 1 or 0) end
	return count
end

check("B1 every module starts with the polished one", (function()
	for _, theme in ipairs({ "original", "framed", "adventurer", "thunder", "darnassus" }) do
		if Q.Resolve(theme, {}).scrollBar ~= "polished" then return false end
	end
	return true
end)())
do
	local bar = New("polished")
	local function Handle() -- from its top end to its lower one, and how wide
		local top, foot, wide = 999, 0, 0
		for _, piece in ipairs(textures) do
			if piece.shown and math.abs(piece.x + piece.w / 2 - 4) < 0.3 and piece.w > 3 and piece.w < 5 then
				top, foot, wide = math.min(top, piece.y), math.max(foot, piece.y + piece.h), piece.w
			end
		end
		return top, foot, wide
	end
	local top, foot, wide = Handle()
	bar:Set(600, 600)
	local last, stop = Handle()
	local long = 300 * 308 / 908 -- as much of the bar as shows of the list
	check("B2 its handle is slim, as long as what shows of the list, and goes from one end to the other", top < 0.6 and math.abs(foot - top - long) < 1
		and math.abs(stop - 300) < 1.2 and math.abs(stop - last - long) < 1 and math.abs(wide * 1.825 - 7) < 0.01 and not clock.shown,
		table.concat({ top, foot, last, stop, wide }, " "))
end

local wrong = {}
for _, theme in ipairs({ "original", "framed", "adventurer", "thunder", "darnassus" }) do
	for _, style in ipairs(F.SCROLLBARS) do
		for _, at in ipairs({ 0, 1, 299, 600 }) do
			local bar = New(style.key, theme)
			bar:Set(at, 600)
			Tick(120)
			for _, piece in ipairs(textures) do
				-- Sharp parts are within 5 units, soft light within the bar's 8 and a little; nothing past either end but light.
				if piece.shown and (piece.w > 17 or piece.y < -20 or piece.y + piece.h > 320 or piece.w <= 0 or piece.h <= 0) then
					wrong[#wrong + 1] = theme .. " " .. style.key .. " " .. at
				end
			end
			if clock.shown or Seen() == 0 then wrong[#wrong + 1] = theme .. " " .. style.key .. " runs or is empty" end
		end
	end
end
check("B3 each style in each module, at both ends: something is drawn, in its place, and at rest nothing runs", #wrong == 0, table.concat(wrong, ", "))

for _, style in ipairs({ "wisp", "tube" }) do
	local bar = New(style)
	local slow = Go(bar, 40, 12)
	Tick(60)
	bar:Set(0, 600)
	Tick(60)
	local fast = Go(bar, 500, 12)
	check("B4 " .. style .. ": the faster, the longer the light behind", slow > 1 and fast > 4 * slow, slow .. " " .. fast)
	local head = bar.head
	local last, frames, inside = math.abs(bar.back), 0, nil -- `inside`: when it is no longer than the light at rest is
	local shrinks = true
	while bar.back ~= 0 and frames < 100 do
		Tick()
		shrinks = shrinks and math.abs(bar.back) < last
		last, frames = math.abs(bar.back), frames + 1
		inside = inside or last < 14 and frames or nil
	end
	check("B5 " .. style .. ": it comes after without a stop and is in it within 0.4 seconds, and what it follows hasn't moved",
		shrinks and inside >= 6 and inside <= 24 and frames < 50 and bar.head == head, tostring(shrinks) .. " " .. inside .. " " .. frames)
	Tick(60)
	check("B6 " .. style .. ": and then nothing runs", not clock.shown)
	bar:Set(500.00001, 900) -- as the game gives it back, rounded
	check("B7 " .. style .. ": a list that gets longer moves the place, with no light behind it", bar.head ~= head and bar.back == 0 and not clock.shown)
	-- Without animations.
	local speed = Q.db.animSpeed
	Q.db.animSpeed = "off"
	bar:Set(100, 900)
	check("B8 " .. style .. ": none with animations off", bar.back == 0 and not clock.shown)
	Q.db.animSpeed = speed
	bar.owner.visible = false
	bar:Set(700, 900)
	check("B9 " .. style .. ": nor while it isn't seen", bar.back == 0 and not clock.shown)
end

-- The tube's light, from its tip: all of it at the tip and none at its far end, whichever way it went.
do
	local bar = New("tube")
	local function Glow() -- the one that is 5 pixels wide and whole
		for _, piece in ipairs(textures) do
			if piece.shown and math.abs(piece.w * 1.825 - 5) < 0.01 and piece.h > 5 and (piece.top == 0 and piece.foot == 1 or piece.top == 1 and piece.foot == 0) then
				return piece
			end
		end
	end
	Go(bar, 500, 8)
	local tip, down = bar.head * 0.548, Glow()
	local above = down and down.top == 0 and math.abs(down.y + down.h - tip) < 2 and down.color[4] > 0.5
	Tick(90)
	local rest = Glow()
	Go(bar, 50, 8)
	tip = bar.head * 0.548
	local up = Glow()
	check("B10 the tube's light fades away from its tip, going down and going up, and is gone at rest", above and not rest and up and up.top == 1
		and math.abs(up.y - tip) < 2 and up.color[4] > 0.5, tostring(above) .. " " .. tostring(rest) .. " " .. tostring(up and up.top))
end

do
	local bar = New("groove")
	bar.thumb = bar.owner:CreateTexture()
	bar:Fit()
	local long = bar.thumb.paintHeight
	bar:Heat(1)
	bar:Heat(2)
	bar:Heat(0)
	local held = bar.hot
	bar:Heat(0, true)
	check("B11 what is taken hold of is as long as the handle and as wide as the bar, and stays lit while it is held", math.abs(long - 300 * 308 / 908) < 0.1
		and bar.thumb.paintWidth == 8 and held == 2 and bar.hot == 0, long)
	bar:Heat(2)
	bar.owner.scripts.OnHide()
	check("B16 hidden while it is held, it is let go of", bar.hot == 0)
	local before = #textures
	Q.Set("scrollBar", "wisp")
	bar:Paint()
	local shown = 0
	for index = 1, before do shown = shown + (textures[index].shown and textures[index] ~= bar.thumb and 1 or 0) end
	check("B12 of a style that was changed nothing stays", shown == 0, shown)
	bar.owner.scripts.OnSizeChanged()
	Q.Set("scrollBar", "gone")
	bar:Paint()
	check("B13 one that this version doesn't know is the usual one", bar.style == "polished")
end
-- Sharp at any size of the screen: the handle's sides are on whole pixels, and as many of them to the left of the middle as to the right.
do
	local blurred = {}
	local screen = env.GetPhysicalScreenSize
	for _, high in ipairs({ 768, 1080, 1200, 1440, 2160 }) do
		env.GetPhysicalScreenSize = function() return high * 16 / 9, high end
		for _, style in ipairs({ "polished", "groove", "tube", "wisp" }) do
			local bar = New(style)
			bar:Set(200, 600)
			local dots, sharp = high / 768, 0
			for _, piece in ipairs(textures) do
				local wide = piece.w * dots
				if piece.shown and piece.w < 6 and math.abs(wide - math.floor(wide + 0.5)) < 0.001 then
					sharp = sharp + 1
					local left = (100 + piece.x) * dots
					if math.abs(left - math.floor(left + 0.5)) > 0.01 or math.floor(wide + 0.5) % 2 == 0 then
						blurred[#blurred + 1] = high .. " " .. style .. " " .. wide
					end
				end
			end
			if sharp == 0 then blurred[#blurred + 1] = high .. " " .. style .. " has nothing sharp" end
		end
	end
	env.GetPhysicalScreenSize = screen
	check("B14 it is sharp at every size of the screen", #blurred == 0, table.concat(blurred, ", "))
end

-- In the settings window: there while the mouse is on its setting, beside the lines and not over them, and gone after.
do
	local Window = dofile((rawget(_G, "CQT_ROOT") or ".") .. "/tests/window.lua")
	local W = Window({ schema = Q.SCHEMA, theme = "original" })
	W.Show()
	W.Page("bars")
	W.Off()
	W.Settle(0.5)
	local sample = W.O.sample
	local before, full = sample.bar and sample.bar.owner:IsVisible(), sample.last
	W.On(W.Row("scrollBar").frame)
	W.Settle(0.5)
	local during, less = sample.bar and sample.bar.owner:IsVisible(), sample.last
	W.Off()
	W.Settle(2)
	local after = sample.bar.owner:IsVisible()
	check("B15 the preview shows it while the mouse is on the setting, with its lines ending sooner, and not before or after", not before and during
		and less == full - 12 and not after and sample.last == full, table.concat({ tostring(before), tostring(during), tostring(after), full, less, sample.last }, " "))
	W.O.Toggle()
end
Q.Set("scrollBar", "polished")
