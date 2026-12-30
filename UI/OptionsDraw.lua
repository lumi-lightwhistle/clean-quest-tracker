-- Clean Quest Tracker: what the settings window is drawn with, and how a change is made. The colours, the small drawing helpers and the
-- controls (switch, slider, buttons, the mark round a picture) are here; what they are for is in the files after this one:
--
--   OptionsSample.lua    the tracker in the window, drawn by the tracker's own code
--   OptionsPages.lua     every setting: its name, its texts, what it changes, and which page it is on
--   OptionsChanges.lua   what the player changed: values in words, and putting them back
--   OptionsPictures.lua  the pictures of the choices, and the samples beside the colours
--   OptionsRows.lua      a page: lines with a control at the right, blocks of pictures, and what opens under a colour
--   OptionsSearch.lua    finding a setting
--   OptionsSave.lua      what isn't saved yet: the bar at the foot that saves it, and what is asked as the window closes
--   OptionsShelf.lua     the modules along the top, and the panel the one in use opens into
--   Options.lua          the window round all that
--
-- How it answers the hand (OptionsMotion.lua has the movement itself): settings change as the mouse goes down, and change back if it slides
-- off before it is let go (Pick); what marks the one in use glides from one to the next; a slider's knob goes with the hand. The arrow
-- keys turn the setting the mouse is on. The wheel only ever rolls the page, over a slider too. Every change can be taken back, the last one
-- first (Keep). All of that is on the window's own tracker, until it is saved.

local _, Q = ...
local O = Q.Options
local CreateFrame = O.CreateFrame
local M = O.Motion

local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local MEDIA = Q.MEDIA

-- Nearly neutral, so the tracker and the modules' art are the only colours. Gold is only for what is chosen.
local function Hex(hex)
	return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end
local C = {
	window = Hex("0c0b09"),
	rim = Hex("332d25"),
	panel = Hex("1c1915"),
	tracker = Hex("1a242e"), -- the same for what every module shares, and the button that leads there
	page = Hex("100e0b"), -- under the cards, darker so they stand out
	trackerPage = Hex("0d1318"),
	card = Hex("26231c"), -- what a part of a page stands on; a setting that is the same in every module has `tracker`
	trackerCard = Hex("222e3a"), -- and on the pages of Tracker settings this one
	newCard = Hex("2f2717"), -- and under what is new
	edge = Hex("453d31"), -- round the panel and the tabs
	group = Hex("cc9f70"), -- what stands over some settings, or beside them, and says what they are about
	gold = Hex("ecc05a"),
	on = Hex("b08f49"), -- a switch that is on: there can be many of them
	white = { 1, 1, 1 },
	black = { 0, 0, 0 },
	title = Hex("f3ece0"),
	ink = Hex("dcd5c8"), -- names
	soft = Hex("a39a88"), -- what stands under them
	item = Hex("b9b4aa"), -- a page's name, a picture's
	field = Hex("0a0908"),
	button = Hex("161616"),
	buttonEdge = Hex("363533"),
	track = Hex("050403"),
	trackEdge = Hex("45413a"),
	unsaved = Hex("6db9f5"), -- what isn't saved, and nothing else
	inkOnGold = Hex("1c1405"),
	filled = Hex("9d907a"),
	knob = Hex("e8dfcc"),
	thumb = Hex("5c564c"),
	switchOff = Hex("080706"),
	switchEdge = Hex("665f54"),
	switchKnob = Hex("9b9284"),
	switchLit = Hex("1d1708"), -- the knob of one that is on
}
local LINE = 0.07 -- how white the lines are: they fit warm and cool grounds
local DIM = 0.5 -- how much shows of a line that can do nothing now

------------------------------------------------------------------------------------------------------------------------
-- Drawing helpers
------------------------------------------------------------------------------------------------------------------------
local Solid = Q.Frame.Solid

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
local Mix = Q.Paint.Mix

-- Clips a texture to a circle (toggle tracks, knobs). One that `glides` is let stand between two pixels: the game would
-- move it by whole ones, which shows as steps when it is slow. `half`, "LEFT" or "RIGHT": it is only that half of one.
local function Round(texture, owner, glides, half)
	pcall(function()
		local mask = owner:CreateMaskTexture()
		mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		if half then
			mask:SetPoint(half, texture)
			mask:SetSize(texture:GetHeight(), texture:GetHeight())
		else
			mask:SetAllPoints(texture)
		end
		texture:AddMaskTexture(mask)
		for _, part in ipairs(glides and { texture, mask } or {}) do
			part:SetSnapToPixelGrid(false)
			part:SetTexelSnappingBias(0)
		end
	end)
end

-- Words. The window's own have no shadow; those of the tracker, on it and in the pictures, have the one the game's letters come with.
local function TrackerText(parent, template, size, alpha, color)
	local fontString = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
	if size then
		Q.Font(fontString, size)
	end
	color = color or C.white
	fontString:SetTextColor(color[1], color[2], color[3], alpha or 1)
	fontString:SetJustifyH("LEFT")
	return fontString
end
local function Text(...)
	local fontString = TrackerText(...)
	fontString:SetShadowColor(0, 0, 0, 0)
	return fontString
end

-- A line with round corners just inside a frame's edges, `thick` units wide, with nothing within it. ring:Color(color, alpha) colours it.
local POINTS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local function Ring(frame, radius, thick, layer)
	local ring = {}
	for corner = 1, 4 do
		local texture = frame:CreateTexture(nil, layer or "OVERLAY")
		texture:SetPoint(POINTS[corner])
		texture:SetSize(radius, radius)
		ring[corner] = texture
		local across, vertical = corner % 2 == 1, corner > 2
		local side = frame:CreateTexture(nil, layer or "OVERLAY")
		local from, to = POINTS[vertical and corner - 2 or across and 1 or 3], POINTS[vertical and corner or across and 2 or 4]
		if vertical then -- the left and the right one
			side:SetPoint(from, 0, -radius)
			side:SetPoint(to, 0, radius)
			side:SetWidth(thick)
		else
			side:SetPoint(from, radius, 0)
			side:SetPoint(to, -radius, 0)
			side:SetHeight(thick)
		end
		ring[corner + 4] = side
	end
	function ring:Color(color, alpha)
		for index, texture in ipairs(ring) do
			if index <= 4 then
				Q.Frame.SetRingTexture(texture, index, (radius - thick) / radius)
				texture:SetVertexColor(color[1], color[2], color[3], alpha or 1)
			else
				texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
			end
		end
	end
	return ring
end

-- A box with round corners that fills a frame: what fills it, and a line of one unit round it. Paint colours it anew.
local function Box(frame, radius, fill, edge, fillAlpha, edgeAlpha)
	local box = Q.Frame.RoundedBox(frame)
	function box:Color(inside, line, insideAlpha, lineAlpha)
		box:Paint(radius, { inside[1], inside[2], inside[3], insideAlpha or 1 }, { line[1], line[2], line[3], lineAlpha or 1 })
	end
	box:Color(fill, edge, fillAlpha, edgeAlpha)
	return box
end

-- Makes the corners of a picture round: pieces in the colour of what it lies on (Media\Corner, drawn by tools/ui_icons.py: a square
-- without the quarter of a disc). `frame` lies over the picture and is as large.
local TURNS = { { 0, 1, 0, 1 }, { 1, 0, 0, 1 }, { 0, 1, 1, 0 }, { 1, 0, 1, 0 } }
local function Corner(parent, corner, radius, color, layer)
	local texture = parent:CreateTexture(nil, layer or "ARTWORK")
	texture:SetTexture(MEDIA .. "Corner")
	texture:SetTexCoord(unpack(TURNS[corner]))
	texture:SetSize(radius, radius)
	texture:SetVertexColor(color[1], color[2], color[3], 1)
	return texture
end
local function RoundOff(frame, radius, color)
	local corners = {}
	for corner = 1, 4 do
		corners[corner] = Corner(frame, corner, radius, color)
		corners[corner]:SetPoint(POINTS[corner])
	end
	return function(r, g, b) -- what it lies on changed colour
		for _, corner in ipairs(corners) do
			corner:SetVertexColor(r, g, b, 1)
		end
	end
end

-- Some textures or frames that fade in and out as one, hidden to start with: glow:Go(1) and glow:Go(0). They are solid colours, whose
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

-- The arrow that goes back (Media\Back): Undo's, Redo's the other way round, and the one that resets a setting.
local function Back(parent, x, y, size, color, alpha)
	local arrow = At(parent:CreateTexture(nil, "OVERLAY"), parent, x, y, size, size)
	arrow:SetTexture(MEDIA .. "Back")
	arrow:SetVertexColor(color[1], color[2], color[3], alpha)
	return arrow
end

-- The round mark of what isn't saved.
local function Dot(parent, x, y)
	local dot = At(Solid(parent, "OVERLAY", C.unsaved), parent, x, y, 7, 7)
	Round(dot, parent)
	return dot
end

-- A square of colour with round corners, in the colour of what it lies on (`ground`): square.Ground(r, g, b) says another. square:Paint(color)
-- fills it, or with no colour shows the ones quests have by how hard they are.
local function Square(parent, ground, x, y, width, height, kind)
	local square = At(CreateFrame(kind or "Frame", nil, parent), parent, x, y, width, height)
	local fill, stripes = Solid(square, "BACKGROUND", C.black), nil
	fill:SetAllPoints()
	square.Ground = RoundOff(square, 2, ground)
	Ring(square, 2, 1):Color(C.black, 0.6)
	function square:Paint(color)
		if color then
			fill:SetColorTexture(color.r, color.g, color.b, 1)
		elseif not stripes then
			stripes = {}
			for index = 1, 4 do
				stripes[index] = Solid(square, "BACKGROUND", C.white, 1, 1)
			end
		end
		local wide = square:GetWidth() / 4
		for index, stripe in ipairs(stripes or {}) do
			At(stripe, square, (index - 1) * wide, 0, wide, height)
			stripe:SetShown(not color)
			local shade = O.Draw.DifficultyColor(4 - index)
			stripe:SetColorTexture(shade.r, shade.g, shade.b, 1)
		end
	end
	return square
end

-- Makes a card stand out, on two frames as large as it: a gold line with corners of `round`, and a soft light outside it, which slowly breathe
-- together. They are brightest first, and stay so without animations. The light is lines round each other, each
-- fainter: it reaches less far than the gap between two cards.
-- glow:Point() shows it only for a while: `left` is for how long still, in seconds.
local LIGHT = { reach = 7, strength = 0.32, falls = 1.6, seconds = 3, line = 0.5, glow = 0.31, -- those two: how much of each is left at its faintest
	points = 9, fades = 0.6 } -- seconds: how long it points somebody to a card, and how long the end of that takes
local function LightUp(ground, rim, round)
	local glow, line = CreateFrame("Frame", nil, ground), CreateFrame("Frame", nil, rim)
	glow:SetAllPoints()
	line:SetAllPoints()
	Ring(line, round, 1):Color(C.gold)
	for out = 1, LIGHT.reach do
		local around = CreateFrame("Frame", nil, glow)
		around:SetPoint("TOPLEFT", -out, out)
		around:SetPoint("BOTTOMRIGHT", out, -out)
		Ring(around, round + out, 1):Color(C.gold, LIGHT.strength * (1 - out / (LIGHT.reach + 1)) ^ LIGHT.falls)
	end
	local at = 0
	glow:SetScript("OnUpdate", function(_, elapsed)
		at = Q.Motion.On() and (at + elapsed / LIGHT.seconds) % 1 or 0
		local share, all = 0.5 + 0.5 * math.cos(2 * math.pi * at), 1
		if glow.left then
			glow.left = glow.left - elapsed
			if glow.left <= 0 then
				glow:Hide()
				return
			end
			all = Q.Motion.On() and math.min(1, glow.left / LIGHT.fades) or 1
		end
		line:SetAlpha((LIGHT.line + (1 - LIGHT.line) * share) * all)
		glow:SetAlpha((LIGHT.glow + (1 - LIGHT.glow) * share) * all)
	end)
	function glow:Point()
		at, self.left = 0, LIGHT.points
		line:Show()
		self:Show()
	end
	glow:SetScript("OnHide", function() -- its time is over, or its page is left
		if glow.left then
			glow.left = nil
			glow:Hide()
			line:Hide()
		end
	end)
	return line, glow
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

-- A button `size` wide and tall with an X, brighter under the mouse, that closes something.
local function Closer(parent, x, y, size, length, act)
	local close = At(CreateFrame("Button", nil, parent), parent, x, y, size, size)
	local strokes = Cross(close, length, 1)
	local hot = M.Spring(function(share)
		Recolor(strokes, { Mix(C.item, C.white, share) }, 1)
	end, 0.01)
	hot:Go(0, true)
	close:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		close:SetScript(script, function()
			hot:Go(0)
		end)
	end
	Pressable(close, hot, act)
	return close
end

------------------------------------------------------------------------------------------------------------------------
-- Making a change, and taking it back
------------------------------------------------------------------------------------------------------------------------
-- Draws the window again after a setting was changed. The real tracker stays as it is until that is saved, but for the few settings that can
-- only be seen there (Core/Draft.lua).
local dragging = false -- a slider's knob is on its way with the hand
local function Changed()
	if Q.TakeTried() then
		if dragging then
			Q.InSaved(Q.ApplySoon)
		else
			Q.Apply(true)
		end
	end
	O.Refresh()
end

-- What Undo steps back through, and Redo on again: every change that isn't saved yet, the last one at the end: { was, run, words, whose, spec,
-- from, to }. `words` say what it was; of a setting there is that (`spec`) and what it was changed `from` and `to`, in words. `whose`: the
-- module it is in, or "tracker" for what all of them share. As with Discard, only the open module's and the shared ones are in reach; no two
-- modules touch the same setting. `over`: all was put back by hand, so it is no step; the next change drops it, unless it is of the same `run`.
local changes, undone = {}, {}
local dropped -- what Discard dropped last, until anything else is done: { was, changes, whose }

-- What is begun and not over: a number being typed, or the game's colour wheel. ends() is what finishes it, and does nothing once it is. The
-- next press on anything, change of anything else, or other page finishes it first, so it is saved where it belongs and has its own place in
-- the list. (The game ends both as the mouse goes down anywhere, but nothing says whether before the press is ours or after it.)
local open -- { ends, run }
local function Begin(ends, run)
	open = { ends = ends, run = run }
end
local function Settle(run)
	local one = open
	if one and not (run and one.run == run) then
		open = nil
		one.ends()
	end
end
M.pressed = Settle
local tookBack -- when something last took itself back, by GetTime(), which is the same all through one picture

local function Whose(was)
	for key in pairs(was.settings) do
		if key ~= "theme" and not Q.IsLook(key) then
			return "tracker"
		end
	end
	return Q.ThemeKey()
end

local function InReach(one, module)
	return one.whose == "tracker" or one.whose == (module or Q.ThemeKey())
end

-- Those of a list that aren't out(one).
local function Without(list, out)
	local rest = {}
	for _, one in ipairs(list) do
		rest[#rest + 1] = not out(one) and one or nil
	end
	return rest
end
local function Drop(out)
	changes, undone, dropped = Without(changes, out), Without(undone, out), nil
end

-- A setting was saved from outside the window, as by dragging the tracker's corner: no step touches it any more.
function Q.SavedElsewhere(key)
	local function Empty(one)
		one.was.settings[key] = nil
		return not (next(one.was.settings) or next(one.was.themes))
	end
	changes, undone, dropped = Without(changes, Empty), Without(undone, Empty), Without({ dropped }, Empty)[1]
	if dropped then
		dropped.changes = Without(dropped.changes, Empty)
	end
end

-- How many settings of the open module, and of what all of them share, aren't saved.
local function Unsaved()
	return #O.Unsaved(Q.ThemeKey()) + #O.Unsaved("tracker")
end

-- Notes a change that is over, for Undo. `before` is Q.Snapshot() from before it, and `words` says what it was ("Border style, Silver"), or
-- is a function that does, asked now that it is made; that can say too which setting it was (O.ChangeInWords). Without words it is only
-- another module that is shown. A `run` is what is turned step by step (the arrow keys, the buttons beside a slider): all its
-- steps together are one change, and what happened between two of them is not part of it.
local function Keep(before, words, run)
	local was = words and Q.ChangedSince(before)
	if was then
		local last, whose = changes[#changes], Whose(was)
		undone, dropped = Without(undone, InReach), nil
		if run and last and last.run == run and last.whose == whose then
			changes[#changes] = nil
			was = Q.JoinChanges(last.was, was) -- nil: back where it started
			tookBack = was == nil and GetTime() or tookBack
		else
			changes = Without(changes, function(one) return one.over end)
		end
		if was then
			local one, spec = { was = was, run = run, words = words, whose = whose }, nil
			if type(words) == "function" then
				one.words, spec = words()
			end
			if spec then
				one.spec, one.to = spec, O.InWords(spec, true)
				Q.AsBefore(was, function()
					one.from = O.InWords(spec, true)
				end)
			end
			changes[#changes + 1] = one
		end
		O.ReadUnsaved()
		local over = Unsaved() == 0
		for _, one in ipairs(changes) do
			if InReach(one) then
				one.over = over
			end
		end
		O.bar:Refresh()
	end
end

-- Makes a change that is over at once.
local function Change(act, words, run)
	Settle(run)
	local before = Q.Snapshot()
	act()
	Keep(before, words, run)
end

-- Saves what is changed in `modules` and in what they share, and has the real tracker use `use`. That ends their steps.
local function Save(modules, use)
	Settle()
	Q.SaveDraft(modules, use)
	Drop(function(one) return one.whose == "tracker" or modules[one.whose] end)
	Q.Apply(true)
	O.Refresh()
end

-- The window closes, and what isn't saved goes.
local function Forget()
	changes, undone, dropped = {}, {}, nil
end

-- The bar goes with nothing left to save in `module`, and its steps too.
local function Lapse(module)
	Drop(function(one) return InReach(one, module) end)
end

-- Makes a change that is saved at once, and ends what there was to take back: a command, and Reset all settings. `all`: what wasn't saved
-- goes too. It is typed in the chat, so it can come from outside the draft.
local Command = O.Own(function(act, all)
	Settle()
	if all and Q.HasDraft() then
		Q.DropDrafts()
	end
	Q.InSaved(act)
	Forget()
	if O.bar then
		O.bar:Forget()
	end
	O.Refresh()
end)

-- Whether what is under the mouse button now was taken back by this same press: a press beside the colour wheel cancels that, so on Undo it
-- has done what the click is for.
local function TookBack()
	return tookBack == GetTime()
end

-- The last one in reach of a list that isn't over, and where that is in it.
local function Last(list)
	for index = #list, 1, -1 do
		if InReach(list[index]) and not list[index].over then
			return list[index], index
		end
	end
end

-- What Undo takes back next, and what Redo does again.
local function LastChange()
	return dropped and InReach(dropped) and dropped or Last(changes)
end
local function LastUndone()
	return (Last(undone))
end

-- Takes the last one of `from` back. On `to` it is what takes this back again.
local function Turn(from, to)
	local one, index = Last(from)
	if one then
		local before = Q.Snapshot()
		Q.PutBack(one.was)
		one.was = Q.ChangedSince(before)
		table.remove(from, index)
		to[#to + 1] = one.was and one or nil
		Changed()
	end
	return one
end

-- Takes the last change back, and returns it.
local function Undo()
	Settle()
	local last = LastChange()
	if dropped and last == dropped then
		changes, dropped = last.changes, nil
		Q.PutBack(last.was)
		Changed()
		return last
	end
	return Turn(changes, undone)
end

-- Makes that change again, and returns it.
local function Redo()
	Settle()
	return Turn(undone, changes)
end

-- Drops what isn't saved and in reach.
local function Discard()
	Settle()
	local before = Q.Snapshot()
	Q.DropDraft(Q.ThemeKey())
	dropped = { was = Q.ChangedSince(before), changes = changes, whose = Q.ThemeKey() }
	changes, undone = Without(changes, InReach), Without(undone, InReach)
	Changed()
end

-- Makes a button change a setting: act() as the mouse goes down on it. Sliding off before letting go takes that back, and sliding on again
-- does it again. `press` shows that it is held (press:Go(1) and Go(0)), `area` is what counts as on it when that is more than the button,
-- `words` and `run` are as for Keep. act() can return what takes back more than settings do.
local function Pick(button, act, press, words, area, run)
	local before, back
	M.Press(button, function()
		if not before then
			before = Q.Snapshot()
		end
		press:Go(1)
		back = act()
	end, function()
		press:Go(0)
		local was = Q.ChangedSince(before)
		if was then
			Q.PutBack(was)
			Changed()
		end
		if back then
			back()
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
	Q.InSaved(Q.Tracker.FadeHighlight, alpha)
end, 0.01, 0)
function shade.done()
	if shade.to == 0 then
		Q.InSaved(Q.Tracker.SetHighlight, nil)
	end
end
local shading = M.Rest(function(key)
	if key then
		Q.InSaved(Q.Tracker.SetHighlight, key)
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

------------------------------------------------------------------------------------------------------------------------
-- Controls
------------------------------------------------------------------------------------------------------------------------
-- A switch with its knob. Its track is two round ends and a middle beside each other, and in it the same a unit smaller: where pieces lie
-- one on the other they show as patches once the line they are on is dimmed. Returns the button; switch:SetOn(on) sends the knob there, and
-- switch.press:Go(1) shows it held: the knob gets longer. The knob is two round ends and a middle too, one on the other while it isn't.
local SWITCH, HIGH, INSET = 44, 24, 4
local function Pill(parent)
	local switch = CreateFrame("Button", nil, parent)
	switch:SetSize(SWITCH, HIGH)
	local function Shape(layer, less)
		local pieces, tall = {}, HIGH - 2 * less
		for index, point in ipairs({ "LEFT", "RIGHT" }) do
			pieces[index] = Solid(switch, layer, C.black)
			pieces[index]:SetSize(tall / 2, tall)
			pieces[index]:SetPoint(point, index == 1 and less or -less, 0)
			Round(pieces[index], switch, nil, point)
		end
		pieces[3] = Solid(switch, layer, C.black)
		pieces[3]:SetPoint("TOPLEFT", HIGH / 2, -less)
		pieces[3]:SetPoint("BOTTOMRIGHT", -HIGH / 2, less)
		return pieces
	end
	local edge, track, knob = Shape("BORDER", 0), Shape("ARTWORK", 1), {}
	local size = HIGH - 2 * INSET
	for index = 1, 3 do
		knob[index] = Solid(switch, "OVERLAY", C.white)
		knob[index]:SetSize(size, size)
		if index < 3 then
			Round(knob[index], switch, true)
		end
	end
	knob[3]:Hide()
	local at, press
	local function Paint()
		local on, longer = at.x or 0, press.x * size / 3
		for index = 1, 3 do
			edge[index]:SetColorTexture(Mix(C.switchEdge, C.on, on))
			track[index]:SetColorTexture(Mix(C.switchOff, C.on, on))
			knob[index]:SetColorTexture(Mix(C.switchKnob, C.switchLit, on))
		end
		local left = INSET + on * (SWITCH - 2 * INSET - size - longer)
		knob[1]:SetPoint("LEFT", left, 0)
		knob[2]:SetPoint("LEFT", left + longer, 0)
		knob[3]:SetShown(longer > 0.5)
		if longer > 0.5 then
			knob[3]:SetPoint("LEFT", left + size / 2, 0)
			knob[3]:SetWidth(longer)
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
-- saved value, set(value) stores a new one, usual() is the one it has before the player changes it,
-- write(words) shows the value, `words` says what the change was (Keep), and with follow(value, stepped) what it changes goes with the hand
-- between two steps too; `stepped`: it came to another step.
-- The knob goes where the hand does, from where it was taken hold of, or to the hand from elsewhere; it settles on a step when it is let go.
-- By the usual value it catches lightly, and a double click goes there. slider:Step(1) moves it one step on,
-- slider:Nudge(1) as well but as a change for Undo, slider:Take(number) is a number that was typed, slider:Refresh() shows what is saved.
local KNOB, RING = 16, 18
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
	local groove = CreateFrame("Frame", nil, slider)
	groove:SetPoint("LEFT", -1, 0)
	groove:SetPoint("RIGHT", 1, 0)
	groove:SetHeight(6)
	Box(groove, 3, C.track, C.trackEdge)
	local front = CreateFrame("Frame", nil, slider) -- what lies in the groove, and the knob over it
	front:SetAllPoints()
	front:SetFrameLevel(groove:GetFrameLevel() + 1)
	for index, corner in ipairs({ 1, 3 }) do -- the round end of what is filled
		local round = front:CreateTexture(nil, "BORDER")
		Q.Frame.SetRingTexture(round, corner, 0)
		round:SetVertexColor(C.filled[1], C.filled[2], C.filled[3], 1)
		round:SetSize(2, 2)
		round:SetPoint(index == 1 and "BOTTOMLEFT" or "TOPLEFT", slider, "LEFT")
	end
	local filled = Solid(front, "BORDER", C.filled)
	filled:SetPoint("LEFT", 2, 0)
	filled:SetHeight(4)
	local ring = front:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetColorTexture(0, 0, 0, 1)
	Round(ring, front, true)
	local knob = front:CreateTexture(nil, "OVERLAY", nil, 2)
	knob:SetColorTexture(C.knob[1], C.knob[2], C.knob[3], 1)
	knob:SetPoint("CENTER", ring)
	Round(knob, front, true)

	local function Knob(share)
		local x = KNOB / 2 + share * span
		ring:SetPoint("CENTER", slider, "LEFT", x, 0)
		filled:SetWidth(x - 2)
	end
	local at = M.Spring(Knob, 0.15 / span)
	function slider:Fit(wide) -- another width, at once
		if wide ~= width then
			width, span = wide, wide - KNOB
			slider:SetWidth(width)
			Knob(at.x or 0)
		end
	end
	local hot, press
	local function Grow() -- the knob, under the mouse and in the hand
		knob:SetSize(KNOB + 1.5 * press.x, KNOB + 1.5 * press.x)
		ring:SetSize(RING + 1.5 * press.x, RING + 1.5 * press.x)
		knob:SetColorTexture(Mix(C.knob, C.white, hot.x))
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
			local stepped = not followed or Snap(raw) ~= Snap(followed)
			followed = raw
			how.follow(raw, stepped)
		end
		Write(Snap(raw))
	end

	local last -- the press before: { time, hand, run }; a double click is one change with it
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
			Keep(before, how.words, first.run)
			return
		end
		local run = {}
		last = { time = now, hand = hand, run = run }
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
	function slider:Refresh()
		if not held then
			local shown = Shown()
			at:Go(Share(shown))
			Write(shown)
		end
	end
	return slider
end

------------------------------------------------------------------------------------------------------------------------
-- Pictures to pick from
------------------------------------------------------------------------------------------------------------------------
-- The mark round what is in use, on `parent`: a thin gold line, which goes from one picture to the next. marker:To(x, y, width,
-- height) puts it round what is there, from the parent's top-left corner; with nothing, there is none. `radius` is of the corners of what it
-- is round, and MARK how far out it reaches.
local MARK = 2
local function Marker(parent, radius)
	local marker, frame = {}, CreateFrame("Frame", nil, parent)
	frame:SetFrameLevel(parent:GetFrameLevel() + 43) -- over a small tracker
	Ring(frame, radius + MARK, 1.5):Color(C.gold)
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

-- What shows that a picture is held down: it darkens, and the mark round it goes in a little. For Pick's `press`. The window has one of
-- these, since only one can be held; it goes to the one that is.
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
			sunk.depth = M.Spring(function(depth)
				sunk.shade:SetAlpha(0.3 * depth)
				if sunk.marker then
					sunk.marker:Inset(1.5 * depth)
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
			sunk:SetFrameLevel(card:GetFrameLevel() + 40) -- over a small tracker, under its rim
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
		while to and to ~= at and list[to] and list[to].why do -- past those that can't be taken now
			to = to + across + down * columns
		end
		if to and to ~= at and list[to] and list[to]:IsShown() then
			Change(function()
				pick(to)
			end, words, list)
		end
		return across ~= 0 or #list > columns
	end
end

-- A button with words. It acts when the mouse is let go on it, but shows the press. button:Say(words) writes others, and
-- button:Choose(on) has it gold while what it opens is open. `icon` makes a sign on it: icon(button) returns how to colour that, and the
-- words then start `lead` from its left. `ground`: its colour, if not the usual one; with gold it is the one thing to click.
local function Button(parent, x, y, width, height, words, act, icon, lead, ground)
	ground = ground or C.button
	local gold = ground == C.gold
	local button = At(CreateFrame("Button", nil, parent), parent, x, y, width, height)
	local box = Box(button, 4, ground, C.buttonEdge)
	button.label = Text(button, "GameFontHighlight", height < 30 and 13 or 14.5, 1, C.ink)
	if icon then
		button.label:SetPoint("LEFT", lead, 0)
	else
		button.label:SetPoint("CENTER")
	end
	button.label:SetText(words)
	local Ink = icon and icon(button) or function() end
	local chosen = false
	local lit, press
	local function Paint()
		local ink = gold and C.inkOnGold or chosen and C.gold or C.ink
		local up = lit.x
		box:Color({ Mix({ Mix(ground, gold and C.white or C.buttonEdge, (gold and 0.25 or 0.35) * up) }, C.black, 0.5 * press.x) }, -- the press lies over the light of the mouse
			chosen and C.gold or { Mix(C.buttonEdge, C.soft, 0.5 * up) })
		button.label:SetTextColor(ink[1], ink[2], ink[3], 1)
		Ink(ink)
	end
	lit, press = M.Spring(Paint, 0.01, 0), M.Spring(Paint, 0.01, 0)
	Paint()
	button.hot, button.press = lit, press
	button:SetScript("OnEnter", function()
		lit:Go(1)
	end)
	button:SetMotionScriptsWhileDisabled(true) -- the mouse can be on Undo as it goes out
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		button:SetScript(script, function()
			lit:Go(0)
		end)
	end
	Pressable(button, press, act)
	function button:Say(other)
		button.label:SetText(other)
	end
	function button:Choose(on)
		if chosen ~= on then
			chosen = on
			Paint()
		end
	end
	return button
end

-- The quests and items in the samples, by their names in English. In another language the game has them, once it has
-- loaded them (asked for as the window is made).
local SAMPLE_QUESTS = { [211] = "Alas, Andorhal", [969] = "Luck Be With You",
	[5537] = "Skeletal Fragments", [5846] = "Of Love and Family", [6026] = "That's Asking A Lot", [6028] = "The Everlook Report", [97986] = "Argent Arbiter" }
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

O.Draw = { C = C, DIM = DIM, LINE = LINE, MEDIA = MEDIA, Hex = Hex, Ring = Ring, Box = Box, Corner = Corner, RoundOff = RoundOff, Square = Square, LightUp = LightUp,
	Solid = Solid, Outline = Outline, Recolor = Recolor, Mix = Mix, Text = Text, TrackerText = TrackerText, Glow = Glow, At = At, Say = Say, SayRight = SayRight,
	Pressable = Pressable, Chevron = Chevron, Back = Back, Cross = Cross, Closer = Closer, Pill = Pill, SliderBar = SliderBar, Marker = Marker,
	Sinking = Sinking, Steps = Steps, Button = Button, Changed = Changed, Change = Change, Undo = Undo, Redo = Redo, LastChange = LastChange,
	LastUndone = LastUndone, Discard = Discard, Unsaved = Unsaved, Save = Save, Command = Command, Forget = Forget, Lapse = Lapse, Dot = Dot,
	Begin = Begin, Settle = Settle, TookBack = TookBack, Pick = Pick, Point = Point, on = on, shading = shading, PreviewQuest = PreviewQuest,
	PreviewItem = PreviewItem, SAMPLE_QUESTS = SAMPLE_QUESTS, SAMPLE_ITEMS = SAMPLE_ITEMS }

