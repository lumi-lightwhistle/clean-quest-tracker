-- Clean Quest Tracker: the tabs of the settings window, side by side along the top. First, set apart from the others, is Tracker settings,
-- what is the same in every module; then the modules, each in its own art. The one that is open opens into the panel under them: one line in
-- its colours goes round the panel and its tab.
--
-- A sixth module needs a second row here: Place says where each stands, and the panel starts under the last row.

local _, Q = ...
local O, F = Q.Options, Q.Frame
local CreateFrame = O.CreateFrame
local D, M = O.Draw, O.Motion
local C, At, Solid, Say = D.C, D.At, D.Solid, D.Say
local Paint = Q.Paint

local HIGH, ART = 56, 32 -- how tall a tab is, and how much of that is its picture
local X, Y = 32, 56 -- where the first one stands
local FIRST, TAB, GAP, APART = 164, 156, 12, 24 -- how wide it and a module's are, and what is between two of them and after the first
local COUNT = 1 + #Q.THEMES

-- Where a tab starts, and how wide it is.
local function Place(index)
	if index == 1 then
		return X, FIRST
	end
	return X + FIRST + APART + (index - 2) * (TAB + GAP), TAB
end
local PANEL = { left = 9, right = 1071, top = 120, foot = 711 } -- the middle of the line round it
O.SHELF = { PANEL = PANEL }

------------------------------------------------------------------------------------------------------------------------
-- The lines: a module's colours, which run from the top left to the foot at the right
------------------------------------------------------------------------------------------------------------------------
local function Stops(list)
	for _, stop in ipairs(list) do
		stop[1] = D.Hex(stop[1])
	end
	return list
end
local PLAIN = Stops({ { "5a5044", 0 }, { "5a5044", 1 } })
local STEEL = Stops({ { "a9c4d6", 0 }, { "56778d", 0.3 }, { "3f5a6c", 0.55 }, { "7d9db1", 0.8 }, { "4c697c", 1 } })
local BRONZE = Stops({ { "f6e0ac", 0 }, { "a8743f", 0.22 }, { "835228", 0.42 }, { "d4a163", 0.7 }, { "a87844", 0.88 }, { "8b5e33", 1 } })
local BLACK = Stops({ { "000000", 0 }, { "000000", 1 } })
local RIMS = {
	tracker = STEEL,
	original = PLAIN,
	framed = BRONZE,
	adventurer = BRONZE,
	thunder = Stops({ { "e6f7ec", 0 }, { "61aca5", 0.18 }, { "2d6f73", 0.38 }, { "89d09c", 0.68 }, { "79c6b4", 0.86 }, { "47826c", 1 } }),
	darnassus = Stops({ { "e4d2fa", 0 }, { "a680db", 0.16 }, { "9c74d6", 0.46 }, { "5a4c88", 0.62 }, { "33a9a2", 0.82 }, { "248782", 1 } }),
}

local function ColorAt(stops, share)
	for index = 2, #stops do
		local before, stop = stops[index - 1], stops[index]
		if share <= stop[2] or index == #stops then
			local part = (share - before[2]) / math.max(stop[2] - before[2], 1e-6)
			return D.Mix(before[1], stop[1], math.max(0, math.min(1, part)))
		end
	end
end

-- Draws a line `thick` units wide on `frame` through the corners { x, y, radius }, clockwise, every run of it level or upright. It is closed,
-- or when `open` it starts and ends at the first and the last of them. Its colours go from the place { x, y } `from` to the place `to`,
-- exactly: a run is cut where one colour ends and the next starts.
local function Line(frame, corners, thick, stops, from, to, open, layer)
	layer = layer or "ARTWORK"
	local across, down = to[1] - from[1], to[2] - from[2]
	local whole = across * across + down * down
	local function Share(x, y)
		return ((x - from[1]) * across + (y - from[2]) * down) / whole
	end
	local function Way(one, other)
		local x, y = other[1] - one[1], other[2] - one[2]
		return x > 0 and 1 or x < 0 and -1 or 0, y > 0 and 1 or y < 0 and -1 or 0
	end
	local function Run(x1, y1, x2, y2) -- from the left or the top to the other end
		local cuts, first, last = { 0 }, Share(x1, y1), Share(x2, y2)
		for _, stop in ipairs(stops) do
			local at = last ~= first and (stop[2] - first) / (last - first) or 0
			if at > 0.001 and at < 0.999 then
				cuts[#cuts + 1] = at
			end
		end
		cuts[#cuts + 1] = 1
		table.sort(cuts)
		for index = 1, #cuts - 1 do
			local a, b = cuts[index], cuts[index + 1]
			local r, g, bl = ColorAt(stops, first + (last - first) * a)
			local r2, g2, b2 = ColorAt(stops, first + (last - first) * b)
			local piece = frame:CreateTexture(nil, layer)
			if y1 == y2 then
				Paint.Shade(piece, "HORIZONTAL", r, g, bl, 1, r2, g2, b2, 1)
				At(piece, frame, x1 + (x2 - x1) * a, y1 - thick / 2, (x2 - x1) * (b - a), thick)
			else
				Paint.Shade(piece, "VERTICAL", r2, g2, b2, 1, r, g, bl, 1)
				At(piece, frame, x1 - thick / 2, y1 + (y2 - y1) * a, thick, (y2 - y1) * (b - a))
			end
		end
	end
	for index, corner in ipairs(corners) do
		local before, after = corners[(index - 2) % #corners + 1], corners[index % #corners + 1]
		local first, last = open and index == 1, open and index == #corners
		if last then
			return
		end
		local inX, inY = Way(before, corner)
		local outX, outY = Way(corner, after)
		local x, y, radius = corner[1], corner[2], corner[3]
		-- The middle of its circle, and on which side of that the corner lies.
		local midX, midY = x + (outX - inX) * radius, y + (outY - inY) * radius
		local left, above = inX - outX < 0, inY - outY < 0
		local reach = radius + thick / 2
		if not first then
			local arc = frame:CreateTexture(nil, layer)
			F.SetRingTexture(arc, (above and 1 or 3) + (left and 0 or 1), (radius - thick / 2) / reach)
			arc:SetVertexColor(ColorAt(stops, Share(x, y)))
			At(arc, frame, left and midX - reach or midX, above and midY - reach or midY, reach, reach)
		end
		local x1, y1 = x + outX * radius, y + outY * radius
		local x2, y2 = after[1] - outX * after[3], after[2] - outY * after[3]
		Run(math.min(x1, x2), math.min(y1, y2), math.max(x1, x2), math.max(y1, y2))
	end
end

-- A quarter of a disc, for a corner of what is filled.
local function Disc(frame, layer, corner, x, y, radius, color)
	local disc = At(frame:CreateTexture(nil, layer), frame, x, y, radius, radius)
	F.SetRingTexture(disc, corner, 0)
	disc:SetVertexColor(color[1], color[2], color[3], 1)
	return disc
end

------------------------------------------------------------------------------------------------------------------------
-- The panel
------------------------------------------------------------------------------------------------------------------------
local ROUND, NECK = 9, 8 -- the corners of the panel, and those of the tab that opens into it

-- Fills the panel with a colour.
local function Fill(frame, layer, color)
	local pieces = {}
	local x, y, right, foot = PANEL.left, PANEL.top, PANEL.right, PANEL.foot
	pieces[1] = At(Solid(frame, layer, color), frame, x + ROUND, y, right - x - 2 * ROUND, foot - y)
	for corner = 1, 4 do
		local left, above = corner % 2 == 1, corner <= 2
		pieces[#pieces + 1] = Disc(frame, layer, corner, left and x or right - ROUND, above and y or foot - ROUND, ROUND, color)
		if above then
			pieces[#pieces + 1] = At(Solid(frame, layer, color), frame, left and x or right - ROUND, y + ROUND, ROUND, foot - y - 2 * ROUND)
		end
	end
	return pieces
end

-- The ground of the panel: the same with every module, and another for Tracker settings. ground.tracker: how much of that one shows.
local function Ground(window)
	local frame = CreateFrame("Frame", nil, window)
	frame:SetAllPoints()
	Fill(frame, "BACKGROUND", C.panel)
	local other = Fill(frame, "BORDER", C.tracker)
	frame.tracker = M.Spring(function(share)
		for _, piece in ipairs(other) do
			piece:SetAlpha(share)
			piece:SetShown(share > 0)
		end
	end, 0.004)
	return frame
end

-- Where the tab `index` opens into the panel: from where its line leaves the panel's to where it is back.
local function Mouth(index)
	local x, wide = Place(index)
	return x + 1 - NECK, x + wide - 1 + NECK
end

-- The panel's line in the colours of the tab at `own`. It is in parts, each with a spring for how much of it shows, since from one tab to the
-- next most of it stays: rim.base is all but the places of the tabs, rim[index] is the line where one of those isn't open, and rim.neck
-- goes round its own.
local function NewRim(window, stops, own)
	local left, right, top, foot = PANEL.left, PANEL.right, PANEL.top, PANEL.foot
	local from, to = { 0, Y + 4 }, { window:GetWidth(), window:GetHeight() }
	local rim = { own = own, frames = {} }
	local function Part(fill)
		local frame = CreateFrame("Frame", nil, window)
		frame:SetAllPoints()
		rim.frames[#rim.frames + 1] = frame
		local shown = M.Spring(function(alpha)
			for _, one in ipairs({ frame, fill }) do
				one:SetAlpha(alpha)
				one:SetShown(alpha > 0)
			end
		end, 0.01)
		shown:Go(0)
		return shown, function(corners)
			Line(frame, corners, 4, BLACK, from, to, true, "BORDER")
			Line(frame, corners, 2, stops, from, to, true)
		end
	end
	local base, Draw = Part()
	local _, last = Mouth(COUNT)
	Draw({ { last, top, 0 }, { right, top, ROUND }, { right, foot, ROUND }, { left, foot, ROUND }, { left, top, ROUND }, { (Mouth(1)), top, 0 } })
	for index = 2, COUNT do
		local _, before = Mouth(index - 1)
		Draw({ { before, top, 0 }, { (Mouth(index)), top, 0 } })
	end
	rim.base = base
	for index = 1, COUNT do
		local one, other = Mouth(index)
		if index ~= own then
			rim[index], Draw = Part()
			Draw({ { one, top, 0 }, { other, top, 0 } })
		else
			local fill = CreateFrame("Frame", nil, window)
			fill:SetAllPoints()
			fill:SetFrameLevel(window:GetFrameLevel() + 2)
			rim.neck, Draw = Part(fill)
			local x, x2, high = one + NECK, other - NECK, Y + 1
			local color = own == 1 and C.tracker or C.panel
			Draw({ { one, top, 0 }, { x, top, NECK }, { x, high, NECK }, { x2, high, NECK }, { x2, top, NECK }, { other, top, 0 } })
			At(Solid(fill, "BACKGROUND", color), fill, x, high + ART, x2 - x, top - high - ART)
			for corner, side in ipairs({ one, x2 }) do -- where it widens into the panel
				At(D.Corner(fill, corner == 1 and 4 or 3, NECK, color, "BACKGROUND"), fill, side, top - NECK)
			end
		end
	end
	return rim
end

-- Which of the lines shows. The next one comes over the one there is, which stays as it is until it is covered: so the line round the panel is
-- never thinner than either. Only what the next one hasn't got goes: the way round the tab that was open, and the line where the new one opens.
local function NewRims(window)
	local rims, order, now = {}, {}, nil -- order: those that show, the lowest first
	local function Each(rim, act)
		act("base", rim.base)
		for index = 1, COUNT do
			act(index ~= rim.own and index or "neck", index ~= rim.own and rim[index] or rim.neck)
		end
	end
	local function Covered()
		for _, rim in ipairs(order) do
			if rim ~= now then
				Each(rim, function(_, part)
					part:Go(0, true)
				end)
			end
		end
		order = { now }
	end
	function rims:To(key, stops, own)
		local rim = rims[key]
		if not rim then
			rim = NewRim(window, stops, own)
			rims[key] = rim
			function rim.base.done()
				if now == rim and rim.base.x == 1 and order[#order] == rim then
					Covered()
				end
			end
		end
		if rim == now then
			return
		end
		now = rim
		local under = false -- it is still whole under the others: those go
		for _, one in ipairs(order) do
			under = under or one == rim and rim.base.x == 1 and not rim.base:Moving()
		end
		if not under then
			for index = #order, 1, -1 do
				if order[index] == rim then
					table.remove(order, index)
				end
			end
			order[#order + 1] = rim
			for index, one in ipairs(order) do
				for _, frame in ipairs(one.frames) do
					frame:SetFrameLevel(window:GetFrameLevel() + 11 + index)
				end
			end
		end
		for _, one in ipairs(order) do
			if one ~= rim then
				Each(one, function(name, part)
					local both = name ~= "neck" and (name == "base" or rim[name] ~= nil)
					part:Go(both and not under and part.x or 0)
				end)
			end
		end
		Each(rim, function(_, part)
			part:Go(1)
		end)
	end
	return rims
end

------------------------------------------------------------------------------------------------------------------------
-- A tab
------------------------------------------------------------------------------------------------------------------------
-- What a color shades to, from the top of `face` down.
local function Shade(face, high, low)
	local all = Solid(face, "BACKGROUND", C.white, 1, -8)
	all:SetAllPoints()
	Paint.Gradient(all, "VERTICAL", low[1], low[2], low[3], 1, high[1], high[2], high[3], 1)
end

-- A module's picture: the theme's own title picture, or how the title bar of the plain ones looks. Tracker settings has none: it shades into
-- the ground of its pages.
local function DrawArt(clip, module, stops)
	local face = CreateFrame("Frame", nil, clip) -- a frame cuts off what is on the ones on it, not what is its own
	face:SetAllPoints()
	if module == "tracker" then
		Shade(face, D.Hex("22303a"), C.tracker)
		return
	elseif module == "original" then
		Solid(face, "BACKGROUND", D.Hex("14110e"), 1, -8):SetAllPoints()
		F.NewTitlePlate(face, At(CreateFrame("Frame", nil, face), face, 2, ART - 28, TAB - 8, 26)):Paint(F.TITLE_STYLES[1])
	else
		Solid(face, "BACKGROUND", D.Hex("0b0c10"), 1, -8):SetAllPoints()
		if module ~= "framed" then
			Q.WithLook(Q.Resolve(module, { titlePicture = module }), function()
				F.NewThemeTitle(face):Layout(F.ThemeArt(), -5, -2, 350, ART + 2, 0, false, 0)
			end)
		end
		for index = 2, #stops do -- the line under it
			local before, stop = stops[index - 1], stops[index]
			local one, other, wide = before[1], stop[1], TAB - 4
			local piece = At(Solid(face, "ARTWORK", C.white), face, before[2] * wide, ART, (stop[2] - before[2]) * wide, 1)
			Paint.Gradient(piece, "HORIZONTAL", one[1], one[2], one[3], 1, other[1], other[2], other[3], 1)
		end
	end
	local function Dark(from, to, alpha, alpha2) -- under the name
		local piece = At(Solid(face, "BORDER", C.white), face, from, 0, to - from, ART)
		Paint.Gradient(piece, "HORIZONTAL", 0, 0, 0, alpha, 0, 0, 0, alpha2)
	end
	Dark(0, 84, 0.45, 0.3)
	Dark(84, 130, 0.3, 0)
end

local function NewTab(shelf, module, name, index)
	local window, stops, first = shelf.window, RIMS[module], module == "tracker"
	local x, wide = Place(index)
	local tab = At(CreateFrame("Button", nil, window), window, x, Y, wide, HIGH)
	tab:SetFrameLevel(window:GetFrameLevel() + 4)
	-- Closed it has a ground and a line of its own; open, the panel's.
	local ground, line = CreateFrame("Frame", nil, tab), CreateFrame("Frame", nil, tab)
	ground:SetAllPoints()
	ground:SetFrameLevel(tab:GetFrameLevel())
	line:SetAllPoints()
	line:SetFrameLevel(tab:GetFrameLevel() + 3)
	D.Box(ground, NECK, first and C.tracker or D.Hex("14110e"), C.black)
	local low, high = wide * 0.03, wide * 0.97
	Line(line, { { 1, 1, NECK - 1 }, { wide - 1, 1, NECK - 1 }, { wide - 1, HIGH - 1, NECK - 1 }, { 1, HIGH - 1, NECK - 1 } }, 2, stops,
		{ low, -9 }, { high, HIGH + 9 })
	local face = At(CreateFrame("Frame", nil, tab), tab, 2, 2, wide - 4, ART + 1)
	face:SetFrameLevel(tab:GetFrameLevel() + 1)
	face:SetClipsChildren(true)
	DrawArt(face, module, stops)
	local over = CreateFrame("Frame", nil, tab) -- its corners, over the picture and under the line
	over:SetAllPoints()
	over:SetFrameLevel(tab:GetFrameLevel() + 2)
	for corner = 1, 2 do
		At(D.Corner(over, corner, NECK - 2, C.window), over, corner == 1 and 2 or wide - NECK, 2)
	end
	local light = Solid(over, "OVERLAY", C.white)
	light:SetPoint("TOPLEFT", 3, -3)
	light:SetPoint("BOTTOMRIGHT", -3, 3)
	local words = CreateFrame("Frame", nil, tab)
	words:SetAllPoints()
	words:SetFrameLevel(tab:GetFrameLevel() + 4)
	local label = Say(words, 14.5, first and 36 or 12, 10.7, 1, name, C.title)
	Q.Shadow(label, "deep")
	if first then
		local sign = At(words:CreateTexture(nil, "ARTWORK"), words, 12, 10, 16, 16)
		sign:SetTexture(D.MEDIA .. "Sliders")
		sign:SetVertexColor(C.gold[1], C.gold[2], C.gold[3])
	end
	local use = D.SayRight(words, 12.5, wide - 12, 37.8, 1, "In use", C.gold)
	local status = Say(words, 12.5, 12, 37.8, 1, nil, C.soft)
	local dot = D.Dot(words, 12, 41.5)

	local open, hot, press
	local function Light() -- what is held down is darker, over the light of the mouse
		local bright, dim = 0.06 * hot.x * (1 - (open.x or 0)), 0.3 * press.x -- the open one has nothing more to open
		local all = dim + bright * (1 - dim)
		local shade = all > 0 and bright * (1 - dim) / all or 0
		light:SetColorTexture(shade, shade, shade, all)
	end
	open = M.Spring(function(share)
		ground:SetAlpha(1 - share)
		line:SetAlpha(1 - share)
		label:SetTextColor(D.Mix(C.title, C.gold, share))
		Light()
	end, 0.01)
	hot, press = M.Spring(Light, 0.01, 0), M.Spring(Light, 0.01, 0)
	open:Go(0)
	local using = M.Spring(function(share)
		use:SetAlpha(share)
		use:SetShown(share > 0)
	end, 0.01)
	tab:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		tab:SetScript(script, function()
			hot:Go(0)
		end)
	end
	D.Pick(tab, function()
		return shelf.choose(module)
	end, press, function()
		return O.ChangeInWords(O.MODULE)
	end)
	tab.module, tab.index, tab.label, tab.status, tab.use, tab.open, tab.dot = module, index, label, status, use, open, dot

	-- used: whether the real tracker uses it; opened: whether the panel is its. changed: whether the player changed any of its settings, and
	-- unsaved: how many that aren't saved yet. found: how many fit what is searched for, where what is open has none.
	function tab:Refresh(used, opened, changed, unsaved, found)
		using:Go(used and 1 or 0)
		open:Go(opened and 1 or 0)
		found = found and found > 0 and found .. " found"
		local marked = unsaved > 0 and not found
		dot:SetShown(marked)
		At(status, words, marked and 22 or 12, 37.8)
		status:SetTextColor(unpack(found and C.gold or marked and C.unsaved or C.soft))
		status:SetText(found or marked and unsaved .. " not saved" or first and "For every module" or changed and "Your settings" or "Default")
	end
	return tab
end

------------------------------------------------------------------------------------------------------------------------
-- All of it, on the window. choose(key) is what a press on one does, a module's key or "tracker"; it can return what takes that back.
------------------------------------------------------------------------------------------------------------------------
function O.NewShelf(window, choose)
	local shelf = { window = window, choose = choose, tabs = {}, rims = NewRims(window) }
	local ground = Ground(window)
	shelf.tracker = NewTab(shelf, "tracker", O.TRACKER, 1)
	At(Solid(window, "ARTWORK", C.rim), window, X + FIRST + APART / 2, Y + 7, 1, HIGH - 14)
	for index, theme in ipairs(Q.THEMES) do
		shelf.tabs[index] = NewTab(shelf, theme.key, theme.name, 1 + index)
		shelf.tabs[theme.key] = shelf.tabs[index]
	end
	-- `opened`: a module's key, or nil for Tracker settings. `found`: O.CountFound(), or nil. shelf.changed: whether the player changed
	-- any setting of the one that is open.
	function shelf:Refresh(opened, found)
		local key = opened or "tracker"
		ground.tracker:Go(opened and 0 or 1)
		shelf.rims:To(key, RIMS[key], (shelf.tabs[key] or shelf.tracker).index)
		shelf.tracker:Refresh(false, not opened, false, #O.Unsaved("tracker"), found and found.tracker)
		for _, tab in ipairs(shelf.tabs) do
			local changed = O.IsModuleChanged(tab.module)
			tab:Refresh(tab.module == Q.SavedTheme(), tab.module == opened, changed, #O.Unsaved(tab.module), found and found[tab.module])
			if tab.module == Q.ThemeKey() then
				shelf.changed = changed
			end
		end
	end
	return shelf
end
