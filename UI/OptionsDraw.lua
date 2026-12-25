-- Clean Quest Tracker: what the settings window is drawn with, and how a change is made. The colours, the small drawing helpers and the
-- controls (switch, slider, buttons, the mark round a picture) are here; what they are for is in the files after this one:
--
--   OptionsSample.lua    the tracker in the window's middle, drawn by the tracker's own code
--   OptionsPages.lua     every setting: its name, its texts, what it changes, and which page it is on
--   OptionsChanges.lua   what the player changed: values in words, and putting them back
--   OptionsPictures.lua  the pictures of the choices
--   OptionsRows.lua      a page: lines with a control at the right, and the pictures and colours that open under them
--   OptionsSearch.lua    finding a setting
--   Options.lua          the window round all that
--
-- How it answers the hand (OptionsMotion.lua has the movement itself): settings change as the mouse goes down, and change back if it slides
-- off before it is let go (Pick); what marks the one in use glides from one to the next; a slider's knob goes with the hand. The arrow
-- keys, and the wheel right on a slider, turn the setting the mouse is on. Every change can be taken back, the last one first (Keep).

local _, Q = ...
local O = Q.Options
local M = O.Motion

local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"

-- The Forever palette. Text and lines are white at an alpha, so they sit right on the warm background.
local C = {
	window = { 0.069, 0.058, 0.047 },
	side = { 0.055, 0.043, 0.035 },
	accent = { 0.863, 0.655, 0.498 },
	teal = { 0.247, 0.663, 0.788 },
	tealLit = { 0.663, 0.89, 0.961 }, -- under the mouse
	white = { 1, 1, 1 },
	black = { 0, 0, 0 },
	toggleOff = { 0.267, 0.267, 0.267 },
	field = { 0.03, 0.023, 0.018 }, -- where something is typed
	button = { 0.089, 0.08, 0.072 },
}

-- The switch's track is drawn as two round ends and a middle that overlap, so it uses solid colours: see-through
-- pieces would stack where they overlap and show as darker patches. These are the Forever track colours (bronze at
-- 75%, grey at 65%) already blended over the window background.
local TRACK_ON = { 0.665, 0.506, 0.385 }
local TRACK_OFF = { 0.198, 0.194, 0.190 }
local KNOB_OFF = { 0.6, 0.59, 0.585 }

-- White alphas: a setting's name, what is said under it, a control's own words, and a line that can do nothing now.
local INK, SOFT, VALUE, DIM = 0.92, 0.62, 0.9, 0.42

------------------------------------------------------------------------------------------------------------------------
-- Drawing helpers
------------------------------------------------------------------------------------------------------------------------
local function Solid(parent, layer, color, alpha, sublevel)
	local texture = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel)
	texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
	return texture
end

-- A one-pixel outline inside a frame's edges; returns the four edges.
local function Outline(frame, color, alpha, layer)
	local edges = {}
	for index = 1, 4 do
		edges[index] = Solid(frame, layer or "BORDER", color, alpha)
	end
	edges[1]:SetPoint("TOPLEFT") edges[1]:SetPoint("TOPRIGHT") edges[1]:SetHeight(1)
	edges[2]:SetPoint("BOTTOMLEFT") edges[2]:SetPoint("BOTTOMRIGHT") edges[2]:SetHeight(1)
	edges[3]:SetPoint("TOPLEFT") edges[3]:SetPoint("BOTTOMLEFT") edges[3]:SetWidth(1)
	edges[4]:SetPoint("TOPRIGHT") edges[4]:SetPoint("BOTTOMRIGHT") edges[4]:SetWidth(1)
	return edges
end

local function Recolor(edges, color, alpha)
	for _, edge in ipairs(edges) do
		edge:SetColorTexture(color[1], color[2], color[3], alpha)
	end
end

-- The colour `share` of the way from one to another: three numbers.
local function Mix(from, to, share)
	return from[1] + (to[1] - from[1]) * share, from[2] + (to[2] - from[2]) * share, from[3] + (to[3] - from[3]) * share
end

-- Clips a texture to a circle (toggle tracks, knobs). One that `glides` is let stand between two pixels: the game would
-- move it by whole ones, which shows as steps when it is slow.
local function Round(texture, owner, glides)
	pcall(function()
		local mask = owner:CreateMaskTexture()
		mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(texture)
		texture:AddMaskTexture(mask)
		for _, part in ipairs(glides and { texture, mask } or {}) do
			part:SetSnapToPixelGrid(false)
			part:SetTexelSnappingBias(0)
		end
	end)
end

local function Text(parent, template, size, alpha, color)
	local fontString = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	if size then
		Q.Font(fontString, size)
	end
	color = color or C.white
	fontString:SetTextColor(color[1], color[2], color[3], alpha or 1)
	fontString:SetJustifyH("LEFT")
	return fontString
end

-- Some textures that fade in and out as one, hidden to start with: glow:Go(1) and glow:Go(0). They are solid colours, whose
-- own alpha stays.
local function Glow(parts)
	local glow = M.Spring(function(alpha)
		for _, part in ipairs(parts) do
			part:SetAlpha(alpha)
			part:SetShown(alpha > 0)
		end
	end, 0.01)
	glow:Go(0)
	return glow
end

-- Places a region `x` right of and `y` below its parent's top-left corner.
local function At(region, parent, x, y, width, height)
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then
		region:SetSize(width, height)
	end
	return region
end

-- One line of words at a place.
local function Say(parent, size, x, y, alpha, words, color)
	local text = At(Text(parent, "GameFontHighlight", size, alpha, color), parent, x, y)
	text:SetWordWrap(false)
	text:SetText(words or "")
	return text
end

-- The same, ending at `x`.
local function SayRight(parent, size, x, y, alpha, words, color)
	local text = Text(parent, "GameFontHighlight", size, alpha, color)
	text:SetWordWrap(false)
	text:SetPoint("TOPRIGHT", parent, "TOPLEFT", x, -y)
	text:SetJustifyH("RIGHT")
	text:SetText(words or "")
	return text
end

-- Words on as many lines as they need in `width`, broken where the game would. `probe` is a text of the size they will have.
local function Lines(probe, width, words)
	local lines, now = {}, ""
	for word in words:gmatch("%S+") do
		local longer = now == "" and word or now .. " " .. word
		probe:SetText(longer)
		if now ~= "" and probe:GetStringWidth() > width then
			lines[#lines + 1], now = now, word
		else
			now = longer
		end
	end
	lines[#lines + 1] = now
	return lines
end

-- Shows that a button which acts when it is let go is held down: `press` as for Pick. act() is what it does.
local function Pressable(button, press, act)
	local function Up()
		press:Go(0)
	end
	M.Watch(button, function()
		press:Go(1)
	end, Up, Up)
	button:SetScript("OnClick", function()
		if not M.Dead(button) then
			act()
		end
	end)
end

-- A small arrow (Media\Chevron, drawn by tools/ui_icons.py) with its middle at a place, pointing right, or turned by so many degrees.
local function Chevron(parent, x, y, turn, alpha)
	local arrow = parent:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture(MEDIA .. "Chevron")
	arrow:SetSize(13, 13)
	arrow:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
	arrow:SetRotation(math.rad(turn or 0))
	arrow:SetVertexColor(1, 1, 1, alpha or 0.75)
	return arrow
end

-- The arrow that goes back (Media\Back): Undo's, and the blue one that resets a setting.
local function Back(parent, x, y, size, color, alpha)
	local arrow = At(parent:CreateTexture(nil, "OVERLAY"), parent, x, y, size, size)
	arrow:SetTexture(MEDIA .. "Back")
	arrow:SetVertexColor(color[1], color[2], color[3], alpha)
	return arrow
end

-- A button's X: two crossed strokes, recoloured together.
local function Cross(button, length, alpha)
	local strokes = {}
	for index, angle in ipairs({ 45, -45 }) do
		local stroke = Solid(button, "ARTWORK", C.white, alpha)
		stroke:SetSize(length, 1.5)
		stroke:SetPoint("CENTER")
		stroke:SetRotation(math.rad(angle))
		strokes[index] = stroke
	end
	return strokes
end

------------------------------------------------------------------------------------------------------------------------
-- Making a change, and taking it back
------------------------------------------------------------------------------------------------------------------------
-- Draws the tracker and the window again after a setting was saved; `light` as in OptionsPages.lua.
local dragging = false -- a slider's knob is on its way with the hand
local function Changed(light)
	Q.UpdatePresetName()
	if dragging then
		Q.ApplySoon(light)
	else
		Q.Apply(true, light)
	end
	O.Refresh()
end

-- Every change since you logged in, the last one at the end: { was, run, words }. `opened` is how many of them there were when the window
-- was opened: those are "older".
local changes, opened = {}, 0
local MOST = 200
local told = function() end -- the window is told that the list is another one (D.WhenChanged)

-- Notes a change that is over, for Undo. `before` is Q.Snapshot() from before it, and `words` says what it was ("Border style, Silver"), or
-- is a function that does, asked now that it is made. A `run` is what is turned step by step (the arrow keys, the wheel, the buttons beside
-- a slider): all its steps together are one change, and what happened between two of them is not part of it.
local function Keep(before, words, run)
	local was = Q.ChangedSince(before)
	if was then
		local last = changes[#changes]
		if run and last and last.run == run and #changes > opened then
			changes[#changes] = nil
			was = Q.JoinChanges(last.was, was) -- nil: back where it started
		end
		if was then
			if #changes == MOST then
				table.remove(changes, 1)
				opened = math.max(0, opened - 1)
			end
			changes[#changes + 1] = { was = was, run = run, words = type(words) == "function" and words() or words }
		end
	end
	told()
end

-- Makes a change that is over at once.
local function Change(act, words, run)
	local before = Q.Snapshot()
	act()
	Keep(before, words, run)
end

local function PutBack(was)
	Q.PutBack(was)
	Q.Apply(true)
	O.Refresh()
end

-- Takes the last change back.
local undone, deeper = false, false -- something was, since the window was opened; one from before that
local function Undo()
	local last = changes[#changes]
	changes[#changes] = nil
	undone, deeper = true, deeper or #changes < opened
	opened = math.min(opened, #changes)
	told()
	if last then
		PutBack(last.was)
	end
end

-- For the button: the last change in words, or nil when all is as it was when the window was opened; whether there is anything to take back,
-- whether that is from before then, and whether something was taken back since.
local function LastChange()
	local last, older = changes[#changes], #changes <= opened
	return last and (deeper or not older) and last.words or nil, last ~= nil, last ~= nil and older, undone and not deeper
end

-- The window was opened: what was changed before is older.
local function Opened()
	opened, undone, deeper = #changes, false, false
end

-- Makes a button change a setting: act() as the mouse goes down on it. Sliding off before letting go takes that back, and sliding on again
-- does it again. `press` shows that it is held (press:Go(1) and Go(0)), `area` is what counts as on it when that is more than the button,
-- `words` and `run` are as for Keep.
local function Pick(button, act, press, words, area, run)
	local before
	M.Press(button, function()
		before = before or Q.Snapshot()
		press:Go(1)
		act()
	end, function()
		press:Go(0)
		local was = Q.ChangedSince(before)
		if was then
			PutBack(was)
		end
	end, function()
		press:Go(0)
		Keep(before, words, run)
		before = nil
	end, area)
end

------------------------------------------------------------------------------------------------------------------------
-- What the mouse is on: the part of the tracker it shades, and the setting the arrow keys turn
------------------------------------------------------------------------------------------------------------------------
-- The shading fades in and out, and goes from one part to the next without a flash of none in the gap between two rows.
local shade = M.Spring(function(alpha)
	Q.Tracker.FadeHighlight(alpha)
end, 0.01, 0)
function shade.done()
	if shade.to == 0 then
		Q.Tracker.SetHighlight(nil)
	end
end
local shading = M.Rest(function(key)
	if key then
		Q.Tracker.SetHighlight(key)
	end
	shade:Go(key and 1 or 0)
end, M.TRY)

-- What the mouse is on: a line, or a group of pictures or colours. Its Nudge(across, down) turns it by the arrow keys.
local on = {}

-- The mouse came to a control, which shades `key` on the tracker (nil: nothing).
local function Point(control, key)
	on.control = control
	shading.Point(key)
	O.Listen()
end

local function Unpoint(control)
	if on.control == control then
		Point(nil)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Controls
------------------------------------------------------------------------------------------------------------------------
-- A pill switch `width` by `height` with its knob `inset` from the ends. The track is two round ends and a middle in
-- solid colours (see TRACK_ON). Returns the button; switch:SetOn(on) sends the knob there, and switch.press:Go(1) shows it
-- held: the knob gets longer. The knob is two round ends and a middle too, one on the other while it isn't.
local function Pill(parent, width, height, inset)
	local switch = CreateFrame("Button", nil, parent)
	switch:SetSize(width, height)
	local track, knob = {}, {}
	for index, point in ipairs({ "LEFT", "RIGHT" }) do
		track[index] = Solid(switch, "ARTWORK", C.toggleOff)
		track[index]:SetSize(height, height)
		track[index]:SetPoint(point)
		Round(track[index], switch)
	end
	track[3] = Solid(switch, "ARTWORK", C.toggleOff)
	track[3]:SetPoint("TOPLEFT", height / 2, 0)
	track[3]:SetPoint("BOTTOMRIGHT", -height / 2, 0)
	local size = height - 2 * inset
	for index = 1, 2 do
		knob[index] = Solid(switch, "OVERLAY", C.white)
		knob[index]:SetSize(size, size)
		Round(knob[index], switch, true)
	end
	knob[3] = Solid(switch, "OVERLAY", C.white)
	knob[3]:SetHeight(size)
	knob[3]:Hide()
	local at, press
	local function Paint()
		local on, longer = at.x or 0, press.x * size / 3
		for _, part in ipairs(track) do
			part:SetColorTexture(Mix(TRACK_OFF, TRACK_ON, on))
		end
		local left = inset + on * (width - 2 * inset - size - longer)
		knob[1]:SetPoint("LEFT", left, 0)
		knob[2]:SetPoint("LEFT", left + longer, 0)
		knob[3]:SetShown(longer > 0.5)
		if longer > 0.5 then
			knob[3]:SetPoint("LEFT", left + size / 2, 0)
			knob[3]:SetWidth(longer)
		end
		-- Off: a dimmed knob, also solid so it can't show the track through it.
		for _, part in ipairs(knob) do
			part:SetColorTexture(Mix(KNOB_OFF, C.white, on))
		end
	end
	at, press = M.Spring(Paint), M.Spring(Paint, 0.01, 0)
	switch.press = press
	function switch:SetOn(on)
		at:Go(on and 1 or 0)
	end
	return switch
end

-- A slider's track, `width` wide, for the caller to place. `spec` has its min, max, step and format. `how` is a table: get() returns the
-- saved value, set(value) stores a new one, usual() is the one it has before the player changes it, which gets a small mark under the track,
-- write(words) shows the value, `words` says what the change was (Keep), and with follow(value) what it changes goes with the hand between
-- two steps too.
-- The knob goes where the hand does, from where it was taken hold of, or to the hand from elsewhere; it settles on a step when it is let go.
-- By the usual value it catches lightly, and a double click goes there. The wheel turns it, right on it. slider:Step(1) moves it one step on,
-- slider:Nudge(1) as well but as a change for Undo, slider:Take(number) is a number that was typed, slider:Refresh() shows what is saved.
local KNOB, RING = 12, 16
local GRAB = 18 -- how near the knob counts as on it
local DOUBLE_TIME, DOUBLE_NEAR = 0.36, 9 -- a second click this soon after the first and this near it
local function SliderBar(parent, spec, width, how)
	local step = spec.step or 1
	local format = spec.format or tostring
	local span = width - KNOB -- how far the knob goes

	local function Inside(number)
		return math.max(spec.min, math.min(spec.max, number))
	end

	-- The saved value, held inside the slider's range (a setting edited by hand in the saved file can lie outside it).
	local function Shown()
		return Inside(how.get() or spec.min)
	end

	local function Share(number)
		return (Inside(number) - spec.min) / (spec.max - spec.min)
	end

	local function Snap(raw)
		return tonumber(("%.2f"):format(math.floor(Inside(raw) / step + 0.5) * step))
	end

	local function Store(raw)
		local snapped, usual = Snap(raw), how.usual and how.usual()
		if usual and usual ~= Inside(usual) and snapped == Inside(usual) then
			snapped = usual -- the end nearest to the usual value stands for it: a theme's least gap is more than Tight's
		end
		-- Against the saved value, not the one shown: a value outside the range (edited by hand in the saved file) still
		-- has to be replaceable by the end of the range.
		local saved = how.get()
		if type(saved) == "number" and math.abs(saved - snapped) < step / 4 then
			return
		end
		how.set(snapped)
	end

	local slider = CreateFrame("Frame", nil, parent)
	slider:SetSize(width, 16)
	slider:EnableMouse(true)
	local track = Solid(slider, "BACKGROUND", C.white, 0.16)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	local filled = Solid(slider, "BORDER", C.accent, 0.75)
	filled:SetPoint("LEFT")
	filled:SetHeight(4)
	local mark = Solid(slider, "BACKGROUND", C.white, 0.34)
	mark:SetSize(2, 5)
	local ring = slider:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.9)
	Round(ring, slider, true)
	local knob = slider:CreateTexture(nil, "OVERLAY", nil, 2)
	knob:SetColorTexture(1, 1, 1, 1)
	knob:SetPoint("CENTER", ring)
	Round(knob, slider, true)

	local at = M.Spring(function(share)
		local x = KNOB / 2 + share * span
		ring:SetPoint("CENTER", slider, "LEFT", x, 0)
		filled:SetWidth(x)
	end, 0.15 / span)
	local hot, press
	local function Grow() -- the knob, under the mouse and in the hand
		knob:SetSize(KNOB + 1.5 * press.x, KNOB + 1.5 * press.x)
		ring:SetSize(RING + hot.x + 2 * press.x, RING + hot.x + 2 * press.x)
	end
	hot, press = M.Spring(Grow, 0.01, 0), M.Spring(Grow, 0.01, 0)
	Grow()

	local written
	local function Write(number)
		if number ~= written then
			written = number
			how.write(format(number))
		end
	end

	-- How far along the knob's way the mouse is, in the slider's own units.
	local function Hand()
		return GetCursorPosition() / slider:GetEffectiveScale() - slider:GetLeft() - KNOB / 2
	end

	local held = false
	local from -- where the hand took hold of the knob, until it moves: so far nothing changes, by the usual value either
	local grip = 0 -- from the hand to the knob, where it was taken hold of
	local fall = M.Spring(function() end, 0.2, 0) -- the same, dying away: the knob on its way to the hand
	local pull = math.max(3, math.min(8, step / (spec.max - spec.min) * span * 0.9)) -- how near the usual value catches

	-- The place the hand means, `off` from it.
	local function Place(off)
		local place = math.max(0, math.min(span, Hand() + off))
		local usual = not from and how.usual and how.usual()
		if usual then
			local away = place - Share(usual) * span
			if math.abs(away) < pull then
				place = place - away + (away < 0 and -1 or 1) * away * away / pull
			end
		end
		return place / span
	end

	-- The knob may still be on its way to the hand. What goes with it (how.follow) does so then too; a setting has the value
	-- it goes to at once, and none of those on the way.
	local followed
	local function Follow()
		if from and math.abs(Hand() - from) > 1 then
			from = nil
		end
		local place = Place(grip + fall.x)
		at:Go(place, true)
		if from then
			return
		end
		local raw = spec.min + (how.follow and place or Place(grip)) * (spec.max - spec.min)
		if not how.follow then
			dragging = true
			Store(raw)
			dragging = false
		elseif raw ~= followed then
			followed = raw
			how.follow(raw)
		end
		Write(Snap(raw))
	end

	local last -- the press before: { time, hand, before, run }; a double click is one change with it
	slider:SetScript("OnMouseDown", function(_, which)
		if not M.Counts(slider, which) then
			return
		end
		local hand, now, before = Hand(), GetTime(), Q.Snapshot()
		if last and how.usual and now - last.time < DOUBLE_TIME and math.abs(hand - last.hand) < DOUBLE_NEAR then
			local first = last
			last = nil
			Store(how.usual())
			slider:Refresh()
			Keep(first.before, how.words, first.run)
			return
		end
		local run = {}
		last = { time = now, hand = hand, before = before, run = run }
		local away = at.x * span - hand
		local on = math.abs(away) <= GRAB
		from, grip = on and hand or nil, on and away or 0
		fall:Go(on and 0 or away, true)
		fall:Go(0)
		held, followed = true, nil
		press:Go(1)
		M.Hold(Follow, function()
			held = false
			press:Go(0)
			if not from then
				local raw = spec.min + Place(grip) * (spec.max - spec.min)
				if how.follow then
					how.set(Snap(raw))
				else
					Store(raw)
				end
			end
			slider:Refresh()
			Keep(before, how.words, run)
		end)
		Follow()
	end)
	slider:SetScript("OnMouseUp", function(_, which)
		if (which or "LeftButton") == "LeftButton" then
			M.LetGo()
		end
	end)
	slider:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		slider:SetScript(script, function()
			hot:Go(0)
		end)
	end
	function slider:Step(direction)
		local to = Snap(Shown() + direction * step)
		if to ~= Snap(Shown()) then -- at its end there is nothing further
			Store(to)
		end
	end
	function slider:Nudge(direction)
		Change(function()
			slider:Step(direction)
		end, how.words, parent)
	end
	function slider:Take(number)
		Change(function()
			Store(number)
		end, how.words)
		slider:Refresh()
	end
	slider:EnableMouseWheel(true)
	slider:SetScript("OnMouseWheel", function(_, delta)
		-- Only right on it, which its place for the mouse is more than: elsewhere, and while the page is being rolled past under a mouse
		-- that lies still, the wheel is the page's.
		if not slider:IsMouseOver() or O.Rolling() or M.Waiting() then
			O.Wheel(delta)
		elseif not M.Holding() then
			slider:Nudge(delta > 0 and 1 or -1)
		end
	end)
	function slider:Refresh()
		if not held then
			local shown = Shown()
			at:Go(Share(shown))
			Write(shown)
		end
		if how.usual then
			mark:SetPoint("TOP", slider, "LEFT", KNOB / 2 + Share(how.usual()) * span, -4)
		else
			mark:Hide()
		end
	end
	return slider
end

------------------------------------------------------------------------------------------------------------------------
-- Pictures to pick from
------------------------------------------------------------------------------------------------------------------------
-- The mark round what is in use, on `parent`: a bronze line two units thick, which goes from one picture to the next. marker:To(x, y, width,
-- height) puts it round what is there, from the parent's top-left corner; with nothing, there is none. MARK is how far out it reaches, two
-- units clear of what it is round.
local MARK = 4
local function Marker(parent)
	local marker, frame = {}, CreateFrame("Frame", nil, parent)
	frame:SetFrameLevel(parent:GetFrameLevel() + 40) -- over a small tracker's words
	Outline(frame, C.accent, 1, "OVERLAY")
	local inner = CreateFrame("Frame", nil, frame)
	inner:SetPoint("TOPLEFT", 1, -1)
	inner:SetPoint("BOTTOMRIGHT", -1, 1)
	Outline(inner, C.accent, 1, "OVERLAY")
	frame:Hide()
	local inset, place = 0, nil
	local function Paint(x, y, width, height)
		frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x + inset, -y - inset)
		frame:SetSize(width - 2 * inset, height - 2 * inset)
	end
	place = M.Springs(Paint, 0.15)
	function marker:To(x, y, width, height)
		if x then
			place:Go({ x - MARK, y - MARK, width + 2 * MARK, height + 2 * MARK }, not frame:IsShown())
		end
		frame:SetShown(x ~= nil)
	end
	function marker:Inset(units) -- what it is round is held down
		if inset ~= units then
			inset = units
			if place.x then
				Paint(unpack(place.x))
			end
		end
	end
	return marker
end

-- What shows that a picture is held down: it sinks in, its edge by a pixel or two, and darkens. For Pick's `press`. The window has one of
-- these, since only one can be held; it goes to the one that is. `marker` is the mark that goes in with it.
local sunk
local function Sinking(card, marker)
	local press = {}
	function press:Go(to, now)
		if to == 0 and not (sunk and sunk.card == card) then
			return
		end
		if not sunk then
			sunk = CreateFrame("Frame", nil, card)
			sunk:Hide()
			sunk.shade = Solid(sunk, "BACKGROUND", C.black)
			sunk.shade:SetAllPoints()
			sunk.sides = Outline(sunk, C.window, 1, "ARTWORK")
			sunk.inner = CreateFrame("Frame", nil, sunk)
			Outline(sunk.inner, C.white, 0.1)
			sunk.depth = M.Spring(function(depth)
				local width, height = sunk.card:GetWidth(), sunk.card:GetHeight()
				local inset = depth * (math.min(width, height) * 0.018 + 0.6)
				sunk.shade:SetAlpha(0.2 * depth)
				for index, side in ipairs(sunk.sides) do
					local along = index < 3 and side.SetHeight or side.SetWidth
					along(side, math.max(0.01, inset))
				end
				sunk.inner:SetPoint("TOPLEFT", inset, -inset)
				sunk.inner:SetPoint("BOTTOMRIGHT", -inset, inset)
				if sunk.marker then
					sunk.marker:Inset(inset)
				end
				sunk:SetShown(depth > 0)
			end, 0.01, 0)
		end
		if sunk.card ~= card then
			if sunk.card then
				sunk.depth:Go(0, true) -- the one before, still coming up
			end
			sunk.card, sunk.marker = card, marker
			sunk:SetParent(card)
			sunk:ClearAllPoints()
			sunk:SetAllPoints(card)
			sunk:SetFrameLevel(card:GetFrameLevel() + 13)
		end
		sunk.depth:Go(to, now)
	end
	return press
end

-- For a group of pictures or colours by the arrow keys: `list` is in the order they stand, `columns` to a line, pick(index) picks one and
-- picked() is the index of the one in use; `words` as for Keep. Returns its Nudge.
local function Steps(list, columns, picked, pick, words)
	return function(across, down)
		local at = picked()
		local to = at and at + across + down * columns
		if to and to ~= at and list[to] and list[to]:IsShown() then
			Change(function()
				pick(to)
			end, words, list)
		end
		return across ~= 0 or #list > columns
	end
end

-- A button with words, in a colour or white. It acts when the mouse is let go on it, but shows the press. button:Say(words) writes others.
local function Button(parent, x, y, width, height, words, color, act)
	local button = At(CreateFrame("Button", nil, parent), parent, x, y, width, height)
	Solid(button, "BACKGROUND", C.button, 0.6):SetAllPoints()
	local dark = Solid(button, "BORDER", C.black, 0.35)
	dark:SetAllPoints()
	local edges = Outline(button, color or C.white, color and 0.6 or 0.28, "ARTWORK")
	button.label = Text(button, "GameFontHighlight", 13.5, color and 1 or 0.88, color)
	button.label:SetPoint("CENTER")
	button.label:SetText(words)
	button.hot = M.Spring(function(share)
		Recolor(edges, color or C.white, (color and 0.6 or 0.28) + 0.25 * share)
	end, 0.01, 0)
	button:SetScript("OnEnter", function()
		button.hot:Go(1)
	end)
	button:SetMotionScriptsWhileDisabled(true) -- the mouse can be on Undo as it goes out
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		button:SetScript(script, function()
			button.hot:Go(0)
		end)
	end
	Pressable(button, Glow({ dark }), act)
	function button:Say(other)
		button.label:SetText(other)
	end
	return button
end

-- The quests and items in the samples, by their names in English. In another language the game has them, once it has
-- loaded them (asked for as the window is made).
local SAMPLE_QUESTS = { [211] = "Alas, Andorhal", [969] = "Luck Be With You",
	[5537] = "Skeletal Fragments", [5846] = "Of Love and Family", [6026] = "That's Asking A Lot", [97986] = "Argent Arbiter" }
local SAMPLE_ITEMS = { [8170] = "Rugged Leather", [12334] = "Frostmaul Shards", [14047] = "Runecloth",
	[14619] = "Skeletal Fragments", [17114] = "Araj's Phylactery Shard" }

local function PreviewQuest(id)
	local title = Q.locale ~= "enUS" and Q.Tracker.QuestName(id) or ""
	return title ~= "" and title or SAMPLE_QUESTS[id]
end

local function PreviewItem(id)
	if Q.locale ~= "enUS" and C_Item and C_Item.GetItemNameByID then
		local ok, name = pcall(C_Item.GetItemNameByID, id)
		if ok and Q.ReadText(name) then
			return name
		end
	end
	return SAMPLE_ITEMS[id]
end

O.Draw = { C = C, INK = INK, SOFT = SOFT, VALUE = VALUE, DIM = DIM, MEDIA = MEDIA,
	Solid = Solid, Outline = Outline, Recolor = Recolor, Mix = Mix, Round = Round, Text = Text, Glow = Glow, At = At, Say = Say, SayRight = SayRight,
	Lines = Lines, Pressable = Pressable, Chevron = Chevron, Back = Back, Cross = Cross, Pill = Pill, SliderBar = SliderBar, Marker = Marker,
	Sinking = Sinking, Steps = Steps, Button = Button, Changed = Changed, Change = Change, Keep = Keep, Undo = Undo, LastChange = LastChange,
	Opened = Opened, Pick = Pick, Point = Point, Unpoint = Unpoint, on = on, shading = shading, PreviewQuest = PreviewQuest,
	PreviewItem = PreviewItem, SAMPLE_QUESTS = SAMPLE_QUESTS, SAMPLE_ITEMS = SAMPLE_ITEMS }

-- What to call when a change was made or taken back.
function O.Draw.WhenChanged(act)
	told = act
end
