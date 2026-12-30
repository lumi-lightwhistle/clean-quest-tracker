-- Clean Quest Tracker: the tabs of the settings window, side by side along the top. First, set apart from the others, is Tracker settings,
-- what is the same in every module; then the modules, each with its own art, dimmed until it is open. The one that is open opens into the panel
-- under them: one thin line goes round the panel and its tab, in the same quiet colour with all of them.
--
-- A sixth module needs a second row here: Place says where each stands, and the panel starts under the last row.

local _, Q = ...
local O, F = Q.Options, Q.Frame
local CreateFrame = O.CreateFrame
local D, M = O.Draw, O.Motion
local C, At, Solid, Say = D.C, D.At, D.Solid, D.Say
local Paint = Q.Paint

local HIGH = 56 -- how tall a tab is; its picture fills it, but for the line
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
local PANEL = { left = 10, right = 1070, top = 121, foot = 710 } -- the inside of the line round it
O.SHELF = { PANEL = PANEL }

------------------------------------------------------------------------------------------------------------------------
-- The line
------------------------------------------------------------------------------------------------------------------------
-- Draws a line one unit wide on `frame` through the corners { x, y, radius }, from the first to the last of them, every run of it level or
-- upright. They are its middle.
local function Line(frame, corners)
	local function Way(one, other)
		local x, y = other[1] - one[1], other[2] - one[2]
		return x > 0 and 1 or x < 0 and -1 or 0, y > 0 and 1 or y < 0 and -1 or 0
	end
	for index = 1, #corners - 1 do
		local corner, after = corners[index], corners[index + 1]
		local x, y, radius = corner[1], corner[2], corner[3]
		local outX, outY = Way(corner, after)
		if index > 1 then
			local inX, inY = Way(corners[index - 1], corner)
			-- The middle of its circle, and on which side of that the corner lies.
			local midX, midY = x + (outX - inX) * radius, y + (outY - inY) * radius
			local left, above = inX - outX < 0, inY - outY < 0
			local reach = radius + 0.5
			local arc = frame:CreateTexture(nil, "ARTWORK")
			F.SetRingTexture(arc, (above and 1 or 3) + (left and 0 or 1), (radius - 0.5) / reach)
			arc:SetVertexColor(C.edge[1], C.edge[2], C.edge[3], 1)
			At(arc, frame, left and midX - reach or midX, above and midY - reach or midY, reach, reach)
		end
		local x1, y1 = x + outX * radius, y + outY * radius
		local x2, y2 = after[1] - outX * after[3], after[2] - outY * after[3]
		local run = Solid(frame, "ARTWORK", C.edge)
		if outY == 0 then
			At(run, frame, math.min(x1, x2), y - 0.5, math.abs(x2 - x1), 1)
		else
			At(run, frame, x - 0.5, math.min(y1, y2), 1, math.abs(y2 - y1))
		end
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
local ROUND = 3 -- its corners, and those of the tabs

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
	local function Under(layer, color) -- the open page
		local x, y, right, foot = PANEL.left + 381, PANEL.top + O.PAGE_HEAD + 1, PANEL.right - ROUND, PANEL.foot - ROUND
		return At(Solid(frame, layer, color), frame, x, y, right + ROUND - x, foot - y),
			At(Solid(frame, layer, color), frame, x, foot, right - x, ROUND), Disc(frame, layer, 4, right, foot, ROUND, color)
	end
	Fill(frame, "BACKGROUND", C.panel)
	Under("BORDER", C.page)
	local other = Fill(frame, "ARTWORK", C.tracker)
	local count = #other
	other[count + 1], other[count + 2], other[count + 3] = Under("OVERLAY", C.trackerPage)
	frame.tracker = M.Spring(function(share)
		for _, piece in ipairs(other) do
			piece:SetAlpha(share)
			piece:SetShown(share > 0)
		end
	end, 0.004)
	return frame
end

-- Where the tab `index` opens into the panel: from where the line leaves the panel's top to where it is back.
local function Mouth(index)
	local x, wide = Place(index)
	return x + 0.5 - ROUND, x + wide - 0.5 + ROUND
end

-- The line round the panel and the open tab. Most of it stays from one tab to the next. What doesn't fades: under each tab it is closed or goes
-- round the tab, whose way is made the first time that is open. rim:Open(index)
local function NewRim(window)
	local left, right, top, foot = PANEL.left - 0.5, PANEL.right + 0.5, PANEL.top - 0.5, PANEL.foot + 0.5
	local round = ROUND + 0.5
	local rim = { closed = {}, necks = {} }
	local function Part(level)
		local frame = CreateFrame("Frame", nil, window)
		frame:SetAllPoints()
		frame:SetFrameLevel(window:GetFrameLevel() + level)
		return frame
	end
	local all = Part(12)
	local _, last = Mouth(COUNT)
	Line(all, { { last, top, 0 }, { right, top, round }, { right, foot, round }, { left, foot, round }, { left, top, round }, { (Mouth(1)), top, 0 } })
	for index = 1, COUNT do
		local one, other = Mouth(index)
		if index > 1 then
			local _, before = Mouth(index - 1)
			Line(all, { { before, top, 0 }, { one, top, 0 } })
		end
		local closed = Part(12)
		Line(closed, { { one, top, 0 }, { other, top, 0 } })
		rim.closed[index] = D.Glow({ closed })
	end
	local function NewNeck(index)
		local line, fill = Part(13), Part(2)
		local one, other = Mouth(index)
		local x, x2, high = one + ROUND, other - ROUND, Y + 0.5
		local color = index == 1 and C.tracker or C.panel
		Line(line, { { one, top, 0 }, { x, top, ROUND }, { x, high, ROUND }, { x2, high, ROUND }, { x2, top, ROUND }, { other, top, 0 } })
		At(Solid(fill, "BACKGROUND", color), fill, x, Y + HIGH - 1, x2 - x, PANEL.top - Y - HIGH + 1)
		for corner, side in ipairs({ one, x2 }) do -- where it widens into the panel
			At(D.Corner(fill, corner == 1 and 4 or 3, ROUND, color, "BACKGROUND"), fill, side, PANEL.top - ROUND)
		end
		return D.Glow({ line, fill })
	end
	function rim:Open(open)
		rim.necks[open] = rim.necks[open] or NewNeck(open)
		for index = 1, COUNT do
			rim.closed[index]:Go(index == open and 0 or 1)
			if rim.necks[index] then
				rim.necks[index]:Go(index == open and 1 or 0)
			end
		end
	end
	return rim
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
local function DrawArt(clip, module)
	local face = CreateFrame("Frame", nil, clip) -- a frame cuts off what is on the ones on it, not what is its own
	face:SetAllPoints()
	if module == "tracker" then
		Shade(face, D.Hex("22303a"), C.tracker)
		return
	elseif module == "original" then
		Shade(face, D.Hex("26211a"), D.Hex("15120e"))
		F.NewTitlePlate(face, At(CreateFrame("Frame", nil, face), face, 3, 24, TAB - 8, 26)):Paint(F.TITLE_STYLES[1])
	elseif module == "framed" then -- the slate its title bar can have, clear of the shading at its end
		local slate, wide, high = F.SLATE, unpack(F.SLATE.size)
		local art = At(face:CreateTexture(nil, "BACKGROUND"), face, 0, 0, TAB - 2, HIGH - 2)
		art:SetTexture(slate.file)
		art:SetTexCoord((slate.left + 23) / wide, (slate.left + 23 + 2 * (TAB - 2)) / wide, slate.top / high, (slate.top + slate.height) / high)
	else
		Solid(face, "BACKGROUND", D.Hex("0b0c10"), 1, -8):SetAllPoints()
		Q.WithLook(Q.Resolve(module, { titlePicture = module }), function()
			F.NewThemeTitle(face):Layout(F.ThemeArt(), -4, -1, 460, 71, 0, false, 0)
		end)
	end
	local deep = (module == "original" or module == "framed") and 0.25 or 1 -- those two are dark enough by themselves
	local function Dark(from, to, alpha, alpha2) -- under the name
		local piece = At(Solid(face, "BORDER", C.white), face, from, 0, to - from, HIGH - 2)
		Paint.Gradient(piece, "HORIZONTAL", 0, 0, 0, alpha * deep, 0, 0, 0, alpha2 * deep)
	end
	Dark(0, 104, 0.6, 0.5)
	Dark(104, TAB - 2, 0.5, 0.1)
end

local ALONE, OVER, UNDER = 20.5, 12, 31 -- how far down its name is by itself, and with a line under it; and that line
local function NewTab(shelf, module, name, index)
	local window, first = shelf.window, module == "tracker"
	local x, wide = Place(index)
	local left = first and 36 or 12 -- where its words start
	local tab = At(CreateFrame("Button", nil, window), window, x, Y, wide, HIGH)
	local function Layer(level) -- a frame as large as the tab
		local frame = CreateFrame("Frame", nil, tab)
		frame:SetAllPoints()
		frame:SetFrameLevel(tab:GetFrameLevel() + level)
		return frame
	end
	tab:SetFrameLevel(window:GetFrameLevel() + 4)
	-- Closed it has a line of its own; open, the panel's goes round it.
	local face, over, line, words = At(CreateFrame("Frame", nil, tab), tab, 1, 1, wide - 2, HIGH - 2), Layer(2), Layer(3), Layer(4)
	face:SetFrameLevel(tab:GetFrameLevel() + 1)
	face:SetClipsChildren(true)
	DrawArt(face, module)
	D.Ring(line, ROUND, 1):Color(C.edge)
	local veil = Solid(over, "ARTWORK", C.window) -- dims the picture of a closed one
	local melt = Solid(over, "ARTWORK", C.white, 1, 1) -- and here that of the open one goes into the panel
	local light = Solid(over, "OVERLAY", C.white)
	for _, part in ipairs({ veil, light }) do
		part:SetPoint("TOPLEFT", 1, -1)
		part:SetPoint("BOTTOMRIGHT", -1, 1)
	end
	At(melt, over, 1, HIGH - 24, wide - 2, 24)
	local ground = first and C.tracker or C.panel
	Paint.Gradient(melt, "VERTICAL", ground[1], ground[2], ground[3], 1, ground[1], ground[2], ground[3], 0)
	local corners = {} -- over the picture and under the line
	for corner, point in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		corners[corner] = D.Corner(over, corner, ROUND, C.window, "OVERLAY")
		corners[corner]:SetPoint(point)
	end
	local label = Say(words, 14.5, left, ALONE, 1, name, C.item)
	if first then
		local sign = At(words:CreateTexture(nil, "ARTWORK"), words, 12, 20, 16, 16)
		sign:SetTexture(D.MEDIA .. "Sliders")
		sign:SetVertexColor(unpack(C.item))
	end
	local use = Say(words, 13, left, UNDER, 1, "In use", C.ink)
	local status = Say(words, 13, left, UNDER, 1, nil, C.soft)
	local dot = D.Dot(words, left, UNDER + 3.5)

	local open, hot, press
	local function Light() -- what is held down is darker, over the light of the mouse
		local bright, dim = 0.06 * hot.x * (1 - (open.x or 0)), 0.3 * press.x -- the open one has nothing more to open
		local all = dim + bright * (1 - dim)
		local shade = all > 0 and bright * (1 - dim) / all or 0
		light:SetColorTexture(shade, shade, shade, all)
	end
	open = M.Spring(function(share)
		line:SetAlpha(1 - share)
		veil:SetAlpha(0.5 * (1 - share))
		melt:SetAlpha(share)
		corners[3]:SetAlpha(1 - share)
		corners[4]:SetAlpha(1 - share)
		label:SetTextColor(D.Mix(C.item, C.gold, share))
		Light()
	end, 0.01)
	hot, press = M.Spring(Light, 0.01, 0), M.Spring(Light, 0.01, 0)
	open:Go(0)
	local using = M.Spring(function(share)
		use:SetAlpha(share)
		use:SetShown(share > 0)
	end, 0.01)
	local lifted = M.Spring(function(share) -- its name makes room for the line under it
		At(label, words, left, ALONE + (OVER - ALONE) * share)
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
	end, press)
	tab.module, tab.index, tab.label, tab.status, tab.use, tab.open, tab.dot = module, index, label, status, use, open, dot

	-- used: whether the real tracker uses it; opened: whether the panel is its. unsaved: how many of its settings aren't saved yet. found: how
	-- many fit what is searched for, where what is open has none. With nothing to say there is only its name.
	function tab:Refresh(used, opened, unsaved, found)
		using:Go(used and 1 or 0)
		open:Go(opened and 1 or 0)
		found = found and found > 0 and found .. " found"
		local marked = unsaved > 0 and not found
		dot:SetShown(marked)
		At(status, words, left + (marked and 10 or 0), UNDER)
		status:SetTextColor(unpack(found and C.ink or C.unsaved))
		status:SetText(found or marked and unsaved .. " not saved" or "")
		local both = found or marked
		At(use, words, both and wide - 12 - math.ceil(use:GetStringWidth()) or left, UNDER)
		lifted:Go((used or both) and 1 or 0)
	end
	return tab
end

------------------------------------------------------------------------------------------------------------------------
-- All of it, on the window. choose(key) is what a press on one does, a module's key or "tracker"; it can return what takes that back.
------------------------------------------------------------------------------------------------------------------------
function O.NewShelf(window, choose)
	local shelf = { window = window, choose = choose, tabs = {}, rim = NewRim(window) }
	local ground = Ground(window)
	shelf.tracker = NewTab(shelf, "tracker", O.TRACKER, 1)
	At(Solid(window, "ARTWORK", C.rim), window, X + FIRST + APART / 2, Y + 7, 1, HIGH - 14)
	for index, theme in ipairs(Q.THEMES) do
		shelf.tabs[index] = NewTab(shelf, theme.key, theme.name, 1 + index)
		shelf.tabs[theme.key] = shelf.tabs[index]
	end
	-- `opened`: a module's key, or nil for Tracker settings. `found`: O.CountFound(), or nil. shelf.changed: whether the player changed
	-- any setting of the module that is in the window.
	function shelf:Refresh(opened, found)
		ground.tracker:Go(opened and 0 or 1)
		shelf.rim:Open((shelf.tabs[opened] or shelf.tracker).index)
		shelf.tracker:Refresh(false, not opened, #O.Unsaved("tracker"), found and found.tracker)
		for _, tab in ipairs(shelf.tabs) do
			tab:Refresh(tab.module == Q.SavedTheme(), tab.module == opened, #O.Unsaved(tab.module), found and found[tab.module])
		end
		shelf.changed = O.IsModuleChanged(Q.ThemeKey())
	end
	return shelf
end
