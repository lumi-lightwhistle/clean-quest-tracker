-- Settings: Clean Quest Tracker's own window (/cqt, the header cog, or Esc > Options > AddOns) and slash
-- commands.
--
-- The window is drawn by the add-on itself in WoW Forever's modern style, the same palette EllesmereUI Forever uses:
-- warm charcoal panels, thin bronze edges, a faint teal rim light and a bronze accent. Every page follows one pattern:
-- small section labels, then rows of settings in a bordered list, each with a short note. Hovering over a row shades
-- the part of the real tracker that setting changes (Tracker.SetHighlight). Only the Look page is set out in a way of
-- its own (OptionsTheme.lua).
-- The side column has a search box (OptionsSearch.lua) and lists the pages; under the open one, links to its sections
-- jump the page to them (the Show sections switch at the column's foot turns them off). Teal links lead to a setting on
-- another page (O.GoTo). A page is built when it is first opened (ShowPage); what is on the others is read from their
-- lists (ReadPages).
--
-- How it answers the hand (OptionsMotion.lua has the movement itself): settings change as the mouse goes down, and change
-- back if it slides off before it is let go (Pick); what marks the one in use glides from one to the next; a slider's knob
-- goes with the hand. The arrow keys, and the wheel right on a slider, turn the setting the mouse is on. The last change,
-- whole, can be taken back with Undo beside Done (Keep).

local _, Q = ...
local O = Q.Options
local M = O.Motion

local WIDTH, HEIGHT = 980, 720 -- as tall as the smallest screen takes (768 units)
local SIDE_WIDTH, TOP_HEIGHT, FOOT_HEIGHT = 180, 56, 52
-- Side column: the search box under the name, page buttons, section links, the switch at the foot. Six pages leave room
-- for ten links; the longest page has five.
local FIND_HEIGHT, FIND_GAP = 30, 10 -- the box, and the room above and below it
local NAV_TOP = TOP_HEIGHT + FIND_GAP + FIND_HEIGHT + FIND_GAP
local NAV_STEP, LINK_HEIGHT, PIN_HEIGHT = 34, 20, 40
local SCROLL_TWEEN = M.SCROLL
local PAD = 20
local PAGE_WIDTH = WIDTH - SIDE_WIDTH - PAD * 2 - 10 -- 10 for the page scrollbar
-- A page that draws itself has all the room right of the side column, the top bar's too, and doesn't scroll.
local ROOM_WIDTH, ROOM_HEIGHT = WIDTH - SIDE_WIDTH - 2, HEIGHT - FOOT_HEIGHT - 1
local CONTROL_WIDTH = 250
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local ARROW_ATLAS = "common-dropdown-icon-next"

-- Forever palette. Text and lines are white at an alpha, so they sit right on the warm background.
local C = {
	window = { 0.069, 0.058, 0.047 },
	side = { 0.055, 0.043, 0.035 },
	card = { 0.09, 0.075, 0.06 },
	accent = { 0.863, 0.655, 0.498 },
	teal = { 0.247, 0.663, 0.788 },
	tealLit = { 0.663, 0.89, 0.961 }, -- a link under the mouse
	white = { 1, 1, 1 },
	black = { 0, 0, 0 },
	toggleOff = { 0.267, 0.267, 0.267 },
}
-- The switch's track is drawn as two round ends and a middle that overlap, so it uses solid colours: see-through
-- pieces would stack where they overlap and show as darker patches. These are the Forever track colours (bronze at
-- 75%, grey at 65%) already blended over the window background.
local TRACK_ON = { 0.665, 0.506, 0.385 }
local TRACK_OFF = { 0.198, 0.194, 0.190 }
local KNOB_OFF = { 0.6, 0.59, 0.585 }
local TEXT, NOTE, LABEL = 0.9, 0.53, 0.41 -- white alphas: settings, notes, section labels

local panel, scroll, child, room, thumb, pageTitle, pageNote, pageHint
local navButtons, pages = {}, {}
local places = {} -- where each setting is, by key: its page and section, and once built its row and how far down it is
local sections = {} -- each page's sections: their titles, and once the page is built how far down it they start
local current = 1 -- opens on the first page (General)

------------------------------------------------------------------------------------------------------------------------
-- Drawing helpers
------------------------------------------------------------------------------------------------------------------------
local function Solid(parent, layer, color, alpha, sublevel)
	local texture = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel)
	texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
	return texture
end

-- A colour that fades from one alpha to another across a texture. Falls back to the average on clients without
-- colour gradients.
local Fade = Q.Fade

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

-- Words that turn from white, at an alpha, to bronze: tinted:Go(1) and tinted:Go(0).
local function Tinted(text, alpha)
	return M.Spring(function(lit)
		local r, g, b = Mix(C.white, C.accent, lit)
		text:SetTextColor(r, g, b, alpha + (1 - alpha) * lit)
	end, 0.01)
end

-- Shows that a button which acts when it is let go is held down: `press` as for Pick.
local function Pressable(button, press)
	local function Up()
		press:Go(0)
	end
	M.Watch(button, function()
		press:Go(1)
	end, Up, Up)
end

-- The game's small arrow, pointing right (left with `flip`).
local function Arrow(parent, size, flip)
	local arrow = parent:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(size, size)
	if Q.HasAtlas(ARROW_ATLAS) then
		arrow:SetAtlas(ARROW_ATLAS)
	else
		arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	end
	if flip then
		arrow:SetTexCoord(1, 0, 0, 1)
	end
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

-- A small teal link: words and an arrow, to another setting. link:Set(words, key, room) says which, in at most `room`.
local LINK_ARROW = 11 -- the arrow and the gap before it
local function Link(parent, lines)
	local link = CreateFrame("Button", nil, parent)
	local text = Text(link, "GameFontHighlightSmall", 11, 1, C.teal)
	text:SetPoint("LEFT")
	text:SetWordWrap((lines or 1) > 1)
	text:SetMaxLines(lines or 1)
	local arrow = Arrow(link, 8)
	arrow:SetPoint("RIGHT")
	local function Tint(color)
		text:SetTextColor(color[1], color[2], color[3], 1)
		arrow:SetVertexColor(color[1], color[2], color[3], 1)
	end
	Tint(C.teal)
	link:SetScript("OnEnter", function()
		Tint(C.tealLit)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		link:SetScript(script, function()
			Tint(C.teal)
		end)
	end
	link:SetScript("OnClick", function()
		O.GoTo(link.key)
	end)
	function link:Set(words, key, room)
		link.key = key
		text:SetWidth(0) -- its own width, to measure it
		text:SetText(words)
		local width = math.min(room - LINK_ARROW, math.ceil(text:GetStringWidth()) + 1)
		text:SetWidth(width)
		-- Words that take two lines end short of the room they were given: the arrow follows the longer line.
		local wide = math.min(width, math.ceil(text:GetWrappedWidth()) + 1)
		link:SetSize(wide + LINK_ARROW, math.ceil(text:GetStringHeight()) + 6)
	end
	return link
end

------------------------------------------------------------------------------------------------------------------------
-- Applying a change, and taking it back
------------------------------------------------------------------------------------------------------------------------
local PRESET_KEY = {}
for _, key in ipairs(Q.PRESET_KEYS) do
	PRESET_KEY[key] = true
end

local function Changed(key, rebuild, light)
	if PRESET_KEY[key] then
		Q.UpdatePresetName()
	end
	if rebuild then
		Q.Tracker.Rebuild()
	end
	Q.Apply(true, light)
	O.Refresh()
end

local undo -- the last change, while the window is open: { was, run }
local PlaceUndo -- lights the button for it, or dims it (the window's foot, below)

-- Notes a change that is over, for Undo. `before` is Q.Snapshot() from before it. A `run` is what is turned step by step
-- (the arrow keys, the wheel, the buttons beside a slider): all its steps together are one change, and what happened between
-- two of them is not part of it.
local function Keep(before, run)
	local was = Q.ChangedSince(before)
	if was then
		if run and undo and undo.run == run then
			was = Q.JoinChanges(undo.was, was)
		end
		undo = was and { was = was, run = run } -- nil: back where it started
	end
	PlaceUndo()
end

-- Makes a change that is over at once.
local function Change(act, run)
	local before = Q.Snapshot()
	act()
	Keep(before, run)
end

-- A change made from outside the window: one for Undo too while it is open.
local function Outside(act)
	if panel and panel:IsShown() then
		Change(act)
	else
		act()
	end
end

local function PutBack(was)
	Q.PutBack(was)
	Q.Tracker.Rebuild()
	Q.Apply(true)
	O.Refresh()
end

local function Undo()
	local last = undo
	undo = nil
	PlaceUndo()
	if last then
		PutBack(last.was)
	end
end

-- Makes a button change a setting: act() as the mouse goes down on it. Sliding off before letting go takes that back, and
-- sliding on again does it again. `press` shows that it is held (press:Go(1) and Go(0)), `area` is what counts as on it
-- when that is more than the button, and `run` as for Keep.
local function Pick(button, act, press, area, run)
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
		Keep(before, run)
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

local under -- what the mouse is on: a row, card or group of them. Its Nudge(across, down) turns it by the arrow keys
local Listen -- has the keyboard listened to while there is something for the arrow keys to turn (the keys, below)

-- The mouse came to a control, which shades `key` on the tracker (nil: nothing).
local function Point(control, key)
	under = control
	shading.Point(key)
	Listen()
end

local function Unpoint(control)
	if under == control then
		Point(nil)
	end
end

-- A tooltip once the mouse has rested on something: tip.Point(words, { owner }), and tip.Point() when it leaves.
local tip = M.Rest(function(words, more)
	if words then
		GameTooltip:SetOwner(more[1], "ANCHOR_TOP")
		GameTooltip:SetText(words)
		GameTooltip:Show()
	else
		GameTooltip:Hide()
	end
end, M.TIP)

------------------------------------------------------------------------------------------------------------------------
-- Rows. A group is a bordered list of rows with alternating shades. Each row is a button: hovering it, or any control
-- in it, marks it with a bronze edge and shades the part of the tracker it changes.
------------------------------------------------------------------------------------------------------------------------
-- `also` are links at the right of the label line, to settings on other pages.
local function GroupLabel(page, title, side, also)
	if page.y < -4 then
		page.y = page.y - 18
	end
	if title and title ~= "" then
		-- Where the section starts, for its link in the side column.
		page.section = page.section + 1
		sections[page.index][page.section].offset = -page.y
		local label = Text(page, "GameFontNormal", 11, LABEL)
		label:SetPoint("TOPLEFT", 4, page.y)
		-- Lua's byte-wise upper can break UTF-8. Leave localized headings in their original case.
		label:SetText(title:find("[\128-\255]") and title or title:upper())
		if side then
			local note = Text(page, "GameFontHighlightSmall", 11, LABEL)
			note:SetPoint("TOPRIGHT", page, "TOPLEFT", PAGE_WIDTH - 4, page.y)
			note:SetJustifyH("RIGHT")
			note:SetText(side)
		end
		local right = PAGE_WIDTH - 4
		for index = #(also or {}), 1, -1 do
			local link = Link(page)
			link:Set(also[index][1], also[index][2], PAGE_WIDTH)
			link:SetPoint("RIGHT", page, "TOPLEFT", right, page.y - 6)
			right = right - link:GetWidth() - 12
		end
		page.y = page.y - 20
	end
	page.list = nil
	page.rowIndex = 0
end

-- The bordered list rows go into; started by the first row after a group label.
local function List(page)
	if not page.list then
		local list = CreateFrame("Frame", nil, page)
		list:SetPoint("TOPLEFT", 0, page.y)
		list:SetWidth(PAGE_WIDTH)
		-- The border lives on its own frame above the rows; rows are child frames and would cover it otherwise.
		local border = CreateFrame("Frame", nil, page)
		border:SetAllPoints(list)
		border:SetFrameLevel(list:GetFrameLevel() + 10)
		Outline(border, C.white, 0.05, "OVERLAY")
		list.top = page.y
		page.list = list
	end
	return page.list
end

local function CloseList(page)
	local list = page.list
	if list then
		list:SetHeight(list.top - page.y)
	end
end

local function Row(page, height, highlightKey)
	local list = List(page)
	page.rowIndex = page.rowIndex + 1
	local row = CreateFrame("Button", nil, list)
	row:SetPoint("TOPLEFT", page, "TOPLEFT", 0, page.y)
	row:SetSize(PAGE_WIDTH, height)
	Solid(row, "BACKGROUND", C.black, page.rowIndex % 2 == 1 and 0.1 or 0.2):SetAllPoints()
	row.tint = Solid(row, "BACKGROUND", C.accent, 0.05, 1)
	row.tint:SetAllPoints()
	row.edge = Solid(row, "ARTWORK", C.accent, 0.55)
	row.edge:SetPoint("TOPLEFT")
	row.edge:SetPoint("BOTTOMLEFT")
	row.edge:SetWidth(2)
	local hot = Glow({ row.tint, row.edge })
	local function Light()
		if page:Open() then -- not one that is just fading away
			hot:Go(1)
			Point(row, highlightKey)
		end
	end
	local function Leave()
		if not row:IsMouseOver() then
			row.Unlight()
		end
	end
	function row.Enter()
		M.Later(row, Light)
	end
	function row.Leave()
		M.Later(row, Leave)
	end
	function row.Unlight()
		hot:Go(0)
		Unpoint(row)
	end
	row:SetScript("OnEnter", row.Enter)
	row:SetScript("OnLeave", row.Leave)
	page.y = page.y - height
	CloseList(page)
	return row
end

local function PassHover(row, widget)
	widget:HookScript("OnEnter", row.Enter)
	widget:HookScript("OnLeave", row.Leave)
end

-- Label and note on the left of a row. If they wrap onto more lines than the row was sized for, the row grows (and
-- the rows after it move down), so text never spills into the next row.
-- `icon` is a texture drawn before the label, in the accent colour, so a row can show the part of the tracker it
-- belongs to (Super focus mode uses the Quests bar's own icon). A greyed-out row shows a link where its note is (Gate),
-- as wide as `linkRoom` or the label's width.
local ICON_SIZE = 18
local ICON_ROOM = ICON_SIZE + 8 -- an icon's width plus the gap after it
-- How wide a label and note may run beside a control: the row's left inset (14), the control and its right inset (14),
-- and a 16 gap so wrapped text never touches the control.
local function LabelRoom(controlWidth)
	return PAGE_WIDTH - 14 - controlWidth - 14 - 16
end
local LABEL_WIDTH = LabelRoom(CONTROL_WIDTH)
local function Labels(page, row, label, note, width, icon, linkRoom)
	width = width or LABEL_WIDTH
	row.linkRoom = (linkRoom or width) - (icon and ICON_ROOM or 0)
	local left = icon and 14 + ICON_ROOM or 14
	if icon then
		width = width - ICON_ROOM
		local picture = row:CreateTexture(nil, "ARTWORK")
		picture:SetTexture(icon)
		picture:SetSize(ICON_SIZE, ICON_SIZE)
		picture:SetPoint("LEFT", 14, 0)
		picture:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
	end
	local title = Text(row, "GameFontHighlight", 14, TEXT)
	title:SetPoint("TOPLEFT", left, note and -9 or -15)
	title:SetWidth(width)
	title:SetText(label)
	local needed = 9 + math.ceil(title:GetStringHeight()) + 9
	if note then
		local hint = Text(row, "GameFontHighlightSmall", 11, NOTE)
		hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
		hint:SetWidth(width)
		hint:SetText(note)
		row.hint = hint
		needed = needed + 3 + math.ceil(hint:GetStringHeight())
	end
	local extra = needed - row:GetHeight()
	if extra > 0 then
		row:SetHeight(row:GetHeight() + extra)
		page.y = page.y - extra
		CloseList(page)
	end
	return title
end

local function RowHeight(note)
	return note and 52 or 44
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

-- Pill switch. All of its row works it.
local function Toggle(page, spec)
	local row = Row(page, RowHeight(spec.note), spec.hl)
	Labels(page, row, spec.label, spec.note, PAGE_WIDTH - 90, spec.icon)
	local switch = Pill(row, 38, 20, 3)
	switch:SetPoint("RIGHT", -14, 0)
	PassHover(row, switch)
	local function Flip()
		local value = not Q.db[spec.k]
		if spec.k == "locked" then
			Q.SetLocked(value)
			return
		end
		Q.db[spec.k] = value
		if value and spec.onEnable then
			spec.onEnable()
		end
		Changed(spec.k, spec.rebuild)
	end
	for _, part in ipairs({ row, switch }) do
		Pick(part, Flip, switch.press, row)
	end
	function row.Nudge(across) -- right is on
		if across ~= 0 and (Q.db[spec.k] and true or false) ~= (across > 0) then
			Change(Flip, row)
		end
		return across ~= 0
	end
	function row:Refresh()
		switch:SetOn(Q.db[spec.k])
	end
	page.controls[#page.controls + 1] = row
end

-- A small button that takes `row`'s setting a step on or back, with step(), as the mouse goes down on it.
local function StepButton(row, direction, step)
	local button = CreateFrame("Button", nil, row)
	button:SetSize(20, 22)
	Solid(button, "BACKGROUND", C.black, 0.2):SetAllPoints()
	local dark = Solid(button, "BORDER", C.black, 0.35)
	dark:SetAllPoints()
	local edges = Outline(button, C.white, 0.08, "ARTWORK")
	local arrow = Arrow(button, 10, direction < 0)
	arrow:SetPoint("CENTER")
	arrow:SetVertexColor(1, 1, 1, NOTE)
	button:SetScript("OnEnter", function()
		arrow:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
		Recolor(edges, C.accent, 0.4)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		button:SetScript(script, function()
			arrow:SetVertexColor(1, 1, 1, NOTE)
			Recolor(edges, C.white, 0.08)
		end)
	end
	Pick(button, step, Glow({ dark }), nil, row)
	PassHover(row, button)
	return button
end

-- A slider's track, `width` wide, and the box with its value, `boxHeight` tall; both are the caller's to place. `spec` has
-- its min, max, step and format. `how` is a table: get() returns the saved value, set(value) stores a new one, usual() is
-- the one it has before the player changes it, which gets a small mark under the track, and with follow(value) what it
-- changes goes with the hand between two steps too.
-- The knob goes where the hand does, from where it was taken hold of, or to the hand from elsewhere; it settles on a step
-- when it is let go. By the usual value it catches lightly, and a double click goes there. The wheel turns it, right on it
-- or on its value. With `how.bare` the value has no box round it. slider:Step(1) moves it one step on, slider:Nudge(1) as
-- well but as a change for Undo, slider:Refresh() shows what is saved.
local KNOB, RING = 12, 16
local GRAB = 18 -- how near the knob counts as on it
local DOUBLE_TIME, DOUBLE_NEAR = 0.36, 9 -- a second click this soon after the first and this near it
local function SliderBar(parent, spec, width, boxHeight, how)
	local step = spec.step or 1
	local format = spec.format or tostring
	local span = width - KNOB -- how far the knob goes
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(46, boxHeight)
	local edges, value = {}, Text(box, "GameFontHighlight", how.bare and 13 or 12, TEXT)
	if how.bare then
		value:SetPoint("RIGHT")
		value:SetJustifyH("RIGHT")
	else
		Solid(box, "BACKGROUND", { 0.03, 0.023, 0.018 }, 0.5):SetAllPoints()
		edges = Outline(box, C.white, 0.12)
		value:SetPoint("CENTER")
		value:SetJustifyH("CENTER")
	end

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
		local snapped = Snap(raw)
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
		Recolor(edges, C.white, 0.12 + 0.14 * press.x)
	end
	hot, press = M.Spring(Grow, 0.01, 0), M.Spring(Grow, 0.01, 0)
	Grow()

	local written
	local function Write(number)
		if number ~= written then
			written = number
			value:SetText(format(number))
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
			Store(raw)
		elseif raw ~= followed then
			followed = raw
			how.follow(raw)
		end
		Write(Snap(raw))
	end

	local last -- the press before: { time, hand, before }
	slider:SetScript("OnMouseDown", function(_, which)
		if not M.Counts(slider, which) then
			return
		end
		local hand, now, before = Hand(), GetTime(), Q.Snapshot()
		if last and how.usual and now - last.time < DOUBLE_TIME and math.abs(hand - last.hand) < DOUBLE_NEAR then
			before, last = last.before, nil
			Store(how.usual())
			Keep(before)
			return
		end
		last = { time = now, hand = hand, before = before }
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
			Keep(before)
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
		Store(Shown() + direction * step)
	end
	function slider:Nudge(direction)
		Change(function()
			slider:Step(direction)
		end, parent)
	end
	for _, part in ipairs({ slider, box }) do
		part:EnableMouseWheel(true)
		part:SetScript("OnMouseWheel", function(_, delta)
			-- Only right on it, which its place for the mouse is more than: elsewhere, and while the page is being rolled past
			-- under a mouse that lies still, the wheel is the page's.
			if not part:IsMouseOver() or O.Rolling() then
				O.Wheel(delta)
			elseif not M.Holding() then
				slider:Nudge(delta > 0 and 1 or -1)
			end
		end)
	end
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
	return slider, box
end

-- Slider with step buttons either side and a value box.
local function Slider(page, spec)
	local row = Row(page, RowHeight(spec.note), spec.hl)
	Labels(page, row, spec.label, spec.note)
	-- Which saved setting the slider edits can depend on another setting too (spec.kFn): the indent is kept separately
	-- for quests with and without icons.
	local function Key()
		return spec.kFn and spec.kFn() or spec.k
	end
	local slider, box = SliderBar(row, spec, CONTROL_WIDTH - 20 - 20 - 46 - 24, 24, {
		get = function()
			return Q.db[Key()]
		end,
		set = function(value)
			Q.db[Key()] = value
			Changed(Key(), spec.rebuild, spec.light)
		end,
		usual = function()
			return Q.defaults[Key()]
		end,
	})
	box:SetPoint("RIGHT", -14, 0)
	local more = StepButton(row, 1, function()
		slider:Step(1)
	end)
	more:SetPoint("RIGHT", box, "LEFT", -8, 0)
	slider:SetPoint("RIGHT", more, "LEFT", -8, 0)
	local room = (row:GetHeight() - 16) / 2
	M.Reach(slider, 4, 4, room, room) -- as tall as the row
	PassHover(row, slider)
	local less = StepButton(row, -1, function()
		slider:Step(-1)
	end)
	less:SetPoint("RIGHT", slider, "LEFT", -8, 0)
	function row.Nudge(across)
		if across ~= 0 then
			slider:Nudge(across)
		end
		return across ~= 0
	end
	function row:Refresh()
		slider:Refresh()
	end
	page.controls[#page.controls + 1] = row
end

-- Buttons side by side in one outline, with a light on the one in use that glides to the next. The mouse picks one as it
-- goes down, and with it held, each it slides along. get() returns the current value, set(value) stores a new one.
-- `how` says how wide they are: each at least `least`, and as wide as the longest word needs with SEGMENT_PAD of clear
-- space either side. Or with a `line` they are only words, no box: `gap` between them, white at `alpha`, and in place of the
-- light a bronze line `y` down, `thick`, that reaches `over` past the word at each side. It can also have a `height`, the
-- words' `size`, and enter(value) and leave() for the mouse. With `view` it is no setting but what is on show (tabs): sliding
-- off changes nothing back. Returns the holder (placed by the caller), its Refresh, which lights the current one, and the
-- buttons. holder.Nudge(1) picks the next one.
local SEGMENT_PAD = 14
local function Segments(parent, options, how, get, set)
	local holder, line = CreateFrame("Frame", nil, parent), how.line
	local light = Solid(holder, line and "ARTWORK" or "BACKGROUND", C.accent, line and 1 or 0.24)
	light:Hide()
	if not line then
		Outline(holder, C.white, 0.18)
	end
	local height, widest = how.height or 26, how.least
	local rest = line and line.alpha or NOTE -- the words that aren't in use
	local segments = {}
	for index, option in ipairs(options) do
		local segment = CreateFrame("Button", nil, holder)
		segment.label = Text(segment, "GameFontHighlight", how.size or 13, rest)
		segment.label:SetPoint("CENTER")
		segment.label:SetJustifyH("CENTER")
		segment.label:SetText(option[2])
		segment.word = segment.label:GetStringWidth()
		widest = widest and math.max(widest, math.ceil(segment.word) + SEGMENT_PAD * 2)
		if line then -- the word itself lights up under the mouse
			segment.hot = M.Spring(function()
				segment.Shade()
			end, 0.01, 0)
			segment:HookScript("OnHide", function()
				segment.hot:Go(0, true)
			end)
		else
			Solid(segment, "HIGHLIGHT", C.white, 0.05):SetAllPoints()
			if index > 1 then
				local divider = Solid(segment, "BORDER", C.white, 0.12)
				divider:SetPoint("TOPLEFT")
				divider:SetPoint("BOTTOMLEFT")
				divider:SetWidth(1)
			end
		end
		local lit = 0
		function segment.Shade(now)
			lit = now or lit
			local r, g, b = Mix(C.white, C.accent, lit)
			local alpha = math.max(lit, line and segment.hot.x or 0)
			segment.label:SetTextColor(r, g, b, rest + (1 - rest) * alpha)
		end
		if how.enter or line then
			segment:SetScript("OnEnter", function()
				M.Later(segment, function()
					if line then
						segment.hot:Go(1)
					end
					if how.enter then
						how.enter(option[1])
					end
				end)
			end)
			segment:SetScript("OnLeave", function()
				M.Later(segment, function()
					if line then
						segment.hot:Go(0)
					end
					if how.leave then
						how.leave()
					end
				end)
			end)
		end
		segment.value = option[1]
		segments[index] = segment
	end
	local x = 0
	for _, segment in ipairs(segments) do
		local width = line and segment.word + line.gap or widest
		segment:SetSize(width, height)
		segment:SetPoint("LEFT", x, 0)
		segment.x, segment.width = x, width
		x = x + width
	end
	holder:SetSize(x, height)

	-- The light, and each word as bronze as it is lit.
	local place, press
	local function Paint()
		local from, width = place.x[1], place.x[2]
		local inset = 2 * press.x
		light:SetShown(width > 0)
		if width > 0 and line then
			local edge = line.gap / 2 - line.over + inset
			light:SetPoint("TOPLEFT", from + edge, -line.y)
			light:SetSize(math.max(0.01, width - 2 * edge), line.thick)
		elseif width > 0 then
			light:SetPoint("TOPLEFT", from + inset, -inset)
			light:SetSize(math.max(0.01, width - 2 * inset), height - 2 * inset)
			light:SetAlpha(0.75 + 0.25 * press.x)
		end
		for _, segment in ipairs(segments) do
			local lit = math.min(from + width, segment.x + segment.width) - math.max(from, segment.x)
			segment.Shade(math.max(0, math.min(1, lit / segment.width)))
		end
	end
	place, press = M.Springs(Paint, 0.15), M.Spring(function()
		if place.x then
			Paint()
		end
	end, 0.01, 0)
	local function Refresh()
		local value = get()
		for _, segment in ipairs(segments) do
			if value == segment.value then
				-- From none to one, there at once: it has nowhere to come from.
				place:Go({ segment.x, segment.width }, not place.to or place.to[2] == 0)
				return
			end
		end
		place:Go({ 0, 0 }, true)
	end

	local before
	local function Take(segment)
		press:Go(1)
		local was = before and Q.ChangedSince(before) -- the one it slid here from
		if not how.view then
			before = before or Q.Snapshot()
		end
		if was then
			Q.PutBack(was)
		end
		if was or get() ~= segment.value then
			set(segment.value)
		end
	end
	for _, segment in ipairs(segments) do
		M.Press(segment, Take, function()
			press:Go(0)
			local was = before and Q.ChangedSince(before)
			if was then
				PutBack(was)
			end
		end, function()
			press:Go(0)
			if before then
				Keep(before)
				before = nil
			end
		end, nil, segments)
	end
	function holder.Nudge(across)
		local value = get()
		for index, segment in ipairs(segments) do
			local to = value == segment.value and across ~= 0 and segments[index + across]
			if to then
				Change(function()
					set(to.value)
				end, holder)
			end
		end
		return across ~= 0
	end
	return holder, Refresh, segments
end

local function Choice(page, spec)
	local row = Row(page, RowHeight(spec.note), spec.hl)
	local holder, refresh, segments = Segments(row, spec.options, { least = 76, enter = row.Enter, leave = row.Leave }, function()
		return Q.db[spec.k]
	end, function(value)
		Q.db[spec.k] = value
		Changed(spec.k, spec.rebuild)
	end)
	holder:SetPoint("RIGHT", -14, 0)
	-- The label and note wrap clear of the buttons, however wide their words made them.
	local room = LabelRoom(holder:GetWidth())
	Labels(page, row, spec.label, spec.note, math.min(LABEL_WIDTH, room), nil, room)
	local above = (row:GetHeight() - holder:GetHeight()) / 2
	for _, segment in ipairs(segments) do
		M.Reach(segment, 0, 0, above, above) -- as tall as the row
	end
	row.Nudge = holder.Nudge
	function row:Refresh()
		refresh()
	end
	page.controls[#page.controls + 1] = row
end

------------------------------------------------------------------------------------------------------------------------
-- Cards: pictures to pick from
------------------------------------------------------------------------------------------------------------------------
-- The mark round the card in use, on `parent`: draw(frame) puts it on a frame, which goes from one card to the next.
-- marker:To(x, y, width, height), from the parent's top-left corner; with nothing, there is none.
-- Without a `draw` it is a bronze line.
local function Marker(parent, draw)
	local marker, frame = {}, CreateFrame("Frame", nil, parent)
	frame:SetFrameLevel(parent:GetFrameLevel() + 16)
	if draw then
		draw(frame)
	else
		Outline(frame, C.accent, 0.75, "OVERLAY")
	end
	frame:Hide()
	local inset, place = 0, nil
	local function Paint(x, y, width, height)
		frame:SetPoint("TOPLEFT", parent, "TOPLEFT", x + inset, -y - inset)
		frame:SetSize(width - 2 * inset, height - 2 * inset)
	end
	place = M.Springs(Paint, 0.15)
	function marker:To(x, y, width, height)
		if x then
			place:Go({ x, y, width, height }, not frame:IsShown())
		end
		frame:SetShown(x ~= nil)
	end
	function marker:Inset(units) -- the card it is on is held down
		if inset ~= units then
			inset = units
			if place.x then
				Paint(unpack(place.x))
			end
		end
	end
	return marker
end

-- What shows a card is held down: it sinks in, its edge by a pixel or two, and darkens. For Pick's `press`. The window has
-- one of these, since only one card can be held; it goes to the card that is. `ground` is the colour behind the card,
-- `marker` the mark that goes in with it.
local sunk
local function Sinking(card, marker, ground)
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
			Recolor(sunk.sides, ground or C.window, 1)
		end
		sunk.depth:Go(to, now)
	end
	return press
end

-- For a group of cards or squares by the arrow keys: `list` is in the order they stand, `columns` to a line, pick(index)
-- picks one and picked() is the index of the one in use. Returns its Nudge.
local function Steps(list, columns, picked, pick, run)
	return function(across, down)
		local at = picked()
		local to = at and at + across + down * columns
		if to and to ~= at and list[to] and list[to]:IsShown() then
			Change(function()
				pick(to)
			end, run)
		end
		return across ~= 0 or #list > columns
	end
end

local PRESET_CARDS = {
	{ key = "comfortable", name = "Comfortable", note = "Clear and easy to read", gaps = { 5, 8, 5 } },
	{ key = "compact", name = "Compact", note = "More quests on screen", gaps = { 2, 4, 2 } },
	{ key = "custom", name = Q.Text("VIDEO_QUALITY_LABEL6", "Custom"), note = "Your own mix", gaps = { 3, 6, 3 } },
}

local function Presets(page)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetPoint("TOPLEFT", 0, page.y)
	holder:SetSize(PAGE_WIDTH, 84)
	local width = (PAGE_WIDTH - 20) / 3
	local cards, marker = {}, Marker(holder)
	local row = { hover = holder, cards = cards }
	local function Put(index)
		if Q.PRESETS[cards[index].key] then
			Q.ApplyPreset(cards[index].key)
			O.Refresh()
		end
	end
	for index, info in ipairs(PRESET_CARDS) do
		local card = CreateFrame("Button", nil, holder)
		card.x = (index - 1) * (width + 10)
		card:SetSize(width, 84)
		card:SetPoint("TOPLEFT", card.x, 0)
		Solid(card, "BACKGROUND", C.card):SetAllPoints()
		Outline(card, C.white, 0.08)
		-- Preview lines with clear space below them, then the name and note.
		local y = -14
		for line = 1, 4 do
			local bar = Solid(card, "ARTWORK", line % 2 == 1 and C.accent or C.white, line % 2 == 1 and 0.85 or 0.22)
			bar:SetSize(line % 2 == 1 and width * 0.55 or width * 0.38, 2)
			bar:SetPoint("TOPLEFT", line % 2 == 1 and 14 or 22, y)
			y = y - 2 - (info.gaps[line] or 0)
		end
		card.name = Text(card, "GameFontHighlight", 14, TEXT)
		card.name:SetPoint("TOPLEFT", 14, -44)
		card.name:SetText(info.name)
		card.note = Text(card, "GameFontHighlightSmall", 11, NOTE)
		card.note:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
		card.note:SetText(info.note)
		card.lit = Tinted(card.name, TEXT)
		Pick(card, function()
			Put(index)
		end, Sinking(card, marker))
		card:SetScript("OnEnter", function()
			M.Later(card, function()
				Point(row, "qg")
			end)
		end)
		card:SetScript("OnLeave", function()
			M.Later(card, function()
				Unpoint(row)
			end)
		end)
		card.key = info.key
		cards[index] = card
	end
	page.y = page.y - 84
	local function Picked()
		for index, card in ipairs(cards) do
			if Q.db.preset == card.key then
				return index
			end
		end
	end
	local Nudge = Steps(cards, #cards, Picked, Put, row)
	function row.Nudge(across, down)
		-- Custom comes about by changing the values, so it is no step to take.
		local to = cards[(Picked() or 0) + across]
		return Nudge(to and Q.PRESETS[to.key] and across or 0, down) or across ~= 0
	end
	function row:Refresh()
		for index, card in ipairs(cards) do
			local selected = index == Picked()
			if selected then
				marker:To(card.x, 0, width, 84)
			end
			card.lit:Go(selected and 1 or 0)
			card:SetAlpha((card.key == "custom" and not selected) and 0.4 or 1)
			card:SetEnabled(card.key ~= "custom")
		end
	end
	page.controls[#page.controls + 1] = row
end

-- The quests and items in the samples, by their names in English. In another language the game has them, once it has
-- loaded them (asked for in Create, below).
local SAMPLE_QUESTS = { [211] = "Alas, Andorhal", [600] = "Venture Company Mining", [627] = "Favor for Krazek", [969] = "Luck Be With You",
	[5537] = "Skeletal Fragments", [5846] = "Of Love and Family", [6026] = "That's Asking A Lot", [97986] = "Argent Arbiter" }
local SAMPLE_ITEMS = { [3917] = "Singing Blue Crystal", [8170] = "Rugged Leather", [12334] = "Frostmaul Shards", [14047] = "Runecloth",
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

-- A style picker: one card per style, each with a real sample drawn by the tracker's own code on a dark strip, so the
-- choice shows what the tracker will draw, in the player's colours. `spec[1]` picks the entry below: the style list, the
-- saved style read back as the tracker reads it, the sample, and where they differ from the usual, how many cards stand
-- side by side and how tall the sample's strip is. The row's `k` is the setting it saves, `rebuild` and `hl` as for other
-- rows.
local PICKERS = {
	-- The quest under the mouse: one as it is, and one hovered.
	hovers = {
		columns = 2,
		stage = 70,
		styles = function()
			return Q.Tracker.HOVER_STYLES
		end,
		current = function()
			return Q.Tracker.HoverStyle()
		end,
		sample = function(card, width)
			local sample = CreateFrame("Frame", nil, card)
			sample:SetSize(width - 24, 58)
			local hovered = CreateFrame("Frame", nil, sample)
			hovered:SetPoint("TOPLEFT", 0, -23)
			hovered:SetPoint("BOTTOMRIGHT")
			local art = Q.Tracker.NewHover(hovered)
			local function Words(parent, x, y)
				local text = Text(parent, "GameFontHighlight", 13, 1)
				text:SetWordWrap(false)
				text:SetPoint("TOPLEFT", x, y)
				text:SetPoint("RIGHT")
				return text
			end
			local before, title, goal = Words(sample, 8, -2), Words(hovered, 8, -2), Words(hovered, 16, -18)
			function sample:ShowStyle(style)
				local color, words = Q.Color("colorTitle"), Q.Color("colorObjective")
				before:SetText(PreviewQuest(627))
				before:SetTextColor(color.r, color.g, color.b, 1)
				title:SetText(PreviewQuest(600))
				title:SetTextColor(color.reverse.r, color.reverse.g, color.reverse.b, 1)
				goal:SetText("7/10 " .. PreviewItem(3917))
				goal:SetTextColor(words.reverse.r, words.reverse.g, words.reverse.b, 1)
				art:SetFrameLevel(math.max(0, hovered:GetFrameLevel() - 1))
				art:Cover(hovered, 0, 0, style)
				art:Draw(style)
			end
			return sample
		end,
	},
	badges = {
		styles = function()
			return Q.Party.STYLES
		end,
		current = function()
			return Q.db.badgeStyle or Q.defaults.badgeStyle
		end,
		sample = function(card)
			return Q.Party.CreatePreview(card)
		end,
	},
	-- Untracked marker: a quest title with the marker beside it, drawn by the tracker's own marker code.
	markerStyles = {
		styles = function()
			return Q.Tracker.MARKER_STYLES
		end,
		current = function()
			return Q.Tracker.MarkerStyle(true)
		end,
		sample = function(card, width)
			local sample = CreateFrame("Frame", nil, card)
			sample:SetSize(width - 24, Q.Tracker.SPOKEN_SIZE + 2)
			local title = Text(sample, "GameFontNormal", 13, 1)
			title:SetPoint("LEFT", 0, 0)
			title:SetText("A quest")
			function sample:ShowStyle(style)
				local color = Q.Color("colorTitle")
				if style == "dim" then
					color = Q.Tracker.DimTitle(color)
				end
				title:SetTextColor(color.r, color.g, color.b, 1)
				Q.Tracker.PlaceMarker(sample, style ~= "dim" and 0 or nil, style)
			end
			return sample
		end,
	},
}

local function StylePicker(page, spec)
	local picker = PICKERS[spec[1]]
	local styles = picker.styles()
	local columns, gap, strip = picker.columns or 3, 10, picker.stage or 38
	local height = strip + (styles[1].note and 54 or 32)
	local width = (PAGE_WIDTH - gap * (columns - 1)) / columns
	local rows = math.ceil(#styles / columns)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetPoint("TOPLEFT", 0, page.y)
	holder:SetSize(PAGE_WIDTH, rows * height + (rows - 1) * gap)
	local cards, marker = {}, Marker(holder)
	local row = { hover = holder, cards = cards }
	local function Put(index)
		Q.db[spec.k] = cards[index].key
		Changed(spec.k, spec.rebuild)
	end
	for index, style in ipairs(styles) do
		local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
		local card = CreateFrame("Button", nil, holder)
		card.x, card.top = column * (width + gap), line * (height + gap)
		card:SetSize(width, height)
		card:SetPoint("TOPLEFT", card.x, -card.top)
		Solid(card, "BACKGROUND", C.card):SetAllPoints()
		Outline(card, C.white, 0.08)
		local stage = Solid(card, "BORDER", C.black, 0.35)
		stage:SetPoint("TOPLEFT", 1, -1)
		stage:SetPoint("TOPRIGHT", -1, -1)
		stage:SetHeight(strip)
		card.preview = picker.sample(card, width)
		card.preview:SetPoint("CENTER", stage, "CENTER")
		card.name = Text(card, "GameFontHighlight", 13, TEXT)
		card.name:SetPoint("TOPLEFT", 12, -strip - 10)
		card.name:SetText(style.name)
		if style.note then
			card.note = Text(card, "GameFontHighlightSmall", 10, NOTE)
			card.note:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -3)
			card.note:SetWidth(width - 24)
			card.note:SetText(style.note)
		end
		card.lit = Tinted(card.name, TEXT)
		local rim = CreateFrame("Frame", nil, card)
		rim:SetAllPoints()
		card.hot = Glow(Outline(rim, C.accent, 0.35, "OVERLAY"))
		Pick(card, function()
			Put(index)
		end, Sinking(card, marker))
		card:SetScript("OnEnter", function()
			M.Later(card, function()
				card.hot:Go(1)
				Point(row, spec.hl)
			end)
		end)
		card:SetScript("OnLeave", function()
			M.Later(card, function()
				card.hot:Go(0)
				Unpoint(row)
			end)
		end)
		card.key = style.key
		cards[index] = card
	end
	page.y = page.y - holder:GetHeight()
	row.linkTop = (rows == 1 and strip or holder:GetHeight()) / 2 -- on the samples, or between two lines of cards
	-- Hovering the picker while it is greyed out still shades the part of the tracker it would change, where it shows.
	function row.Enter()
		Point(row, spec.hl)
	end
	function row.Leave()
		Unpoint(row)
	end
	function row.Unlight()
		for _, card in ipairs(cards) do
			card.hot:Go(0)
		end
		Unpoint(row)
	end
	row.Nudge = Steps(cards, columns, function()
		for index, card in ipairs(cards) do
			if picker.current() == card.key then
				return index
			end
		end
	end, Put, row)
	function row:Refresh()
		local current, found = picker.current(), false
		for _, card in ipairs(cards) do
			local selected = current == card.key
			if selected then
				found = true
				marker:To(card.x, card.top, width, height)
			end
			card.lit:Go(selected and 1 or 0)
			card.preview:ShowStyle(card.key)
		end
		if not found then
			marker:To()
		end
	end
	page.controls[#page.controls + 1] = row
end

-- A button with words. It acts when the mouse is let go on it, but shows the press.
local function Button(parent, label, primary, onClick)
	local button = CreateFrame("Button", nil, parent)
	local text = Text(button, "GameFontHighlight", 13, primary and 1 or 0.55, primary and C.accent or C.white)
	text:SetPoint("CENTER")
	text:SetText(label)
	button:SetSize(math.max(100, math.ceil(text:GetStringWidth()) + 36), 30)
	Solid(button, "BACKGROUND", { 0.089, 0.08, 0.072 }, 0.6):SetAllPoints()
	local dark = Solid(button, "BORDER", C.black, 0.35)
	dark:SetAllPoints()
	local edges = Outline(button, C.white, 0.3, "ARTWORK")
	local hot
	hot = M.Spring(function(x)
		Recolor(edges, primary and C.accent or C.white, (primary and 0.6 or 0.3) + (primary and 0.2 or 0.15) * x)
	end, 0.01)
	hot:Go(0)
	button:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	button:SetMotionScriptsWhileDisabled(true) -- the mouse can be on Undo as it goes out
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		button:SetScript(script, function()
			hot:Go(0)
		end)
	end
	Pressable(button, Glow({ dark }))
	button:SetScript("OnClick", onClick)
	return button, text
end

-- Eleven choices are too many for a row of segments. Use the same menu as the tracker, including on gamepad.
local function Language(page, spec)
	local row = Row(page, RowHeight(spec.note))
	Labels(page, row, spec.label, spec.note)
	local button, text
	local function Open()
		Q.Frame.OpenMenu(button, function(_, root)
			O.ZoneLanguageMenu(root, spec)
		end)
	end
	button, text = Button(row, "", true, Open)
	row:SetScript("OnClick", Open)
	button:SetWidth(CONTROL_WIDTH)
	button:SetPoint("RIGHT", -14, 0)
	text:SetWidth(CONTROL_WIDTH - 36)
	text:SetJustifyH("CENTER")
	text:SetWordWrap(false)
	local arrow = Arrow(button, 12)
	arrow:SetPoint("RIGHT", -8, 0)
	arrow:SetRotation(-math.pi / 2)
	PassHover(row, button)
	function row:Refresh()
		text:SetText(O.ZoneLanguageLabel(Q.db[spec.k]))
	end
	page.controls[#page.controls + 1] = row
end

function O.ZoneLanguageLabel(value)
	if value == "auto" then
		return Q.Text("SELF_CAST_AUTO", "Automatic") .. " · " .. Q.LocaleName(Q.locale)
	end
	return Q.LocaleName(value)
end

function O.ZoneLanguageMenu(root, spec)
	root:CreateTitle(spec.label)
	local function Add(value)
		local label = O.ZoneLanguageLabel(value)
		if value == Q.db[spec.k] then
			label = "|cffdca77f" .. label .. "|r"
		end
		root:CreateButton(label, function()
			Outside(function()
				Q.db[spec.k] = value
				Changed(spec.k)
			end)
		end)
	end
	Add("auto")
	for _, locale in ipairs(Q.ZoneLocales) do
		Add(locale)
	end
end

-- A boxed explanation: small labels, bullet points and paragraphs.
local function Inset(page, spec)
	local box = CreateFrame("Frame", nil, page)
	box:SetPoint("TOPLEFT", 0, page.y)
	box:SetWidth(PAGE_WIDTH)
	Solid(box, "BACKGROUND", C.black, 0.18):SetAllPoints()
	Outline(box, C.white, 0.05)
	local y = -14
	local width = PAGE_WIDTH - 36
	for _, part in ipairs(spec.parts) do
		local kind, content = part[1], part[2]
		if kind == "label" then
			if y < -14 then
				y = y - 8
			end
			local label = Text(box, "GameFontNormal", 11, LABEL)
			label:SetPoint("TOPLEFT", 18, y)
			label:SetText(content:upper())
			y = y - 20
		elseif kind == "bullet" or kind == "text" then
			local line = Text(box, "GameFontHighlight", 12, 0.7)
			line:SetWidth(kind == "bullet" and width - 14 or width)
			line:SetSpacing(2)
			line:SetText(content)
			if kind == "bullet" then
				local dot = Solid(box, "ARTWORK", C.accent, 0.8)
				dot:SetSize(4, 4)
				dot:SetPoint("TOPLEFT", 20, y - 6)
				line:SetPoint("TOPLEFT", 32, y)
			else
				line:SetPoint("TOPLEFT", 18, y)
			end
			y = y - math.ceil(line:GetStringHeight()) - 8
		end
	end
	box:SetHeight(-y + 6)
	page.y = page.y + y - 6
end

------------------------------------------------------------------------------------------------------------------------
-- Settings that wait on another
------------------------------------------------------------------------------------------------------------------------
-- The switch still to be turned on for `need` (a saved switch, or a list of which any one will do), or nil. Animation
-- speed counts as a switch: None is off.
local function Missing(need)
	local first
	for _, key in ipairs(type(need) == "table" and need or { need }) do
		local value = Q.db[key]
		if value and value ~= "off" then
			return nil
		end
		first = first or key
	end
	return first
end

-- What a setting is waiting for, in words, and the setting to change for it; nil when it can be used. See `enabledBy`
-- and `needs` in OptionsPages.lua.
local function WaitsFor(spec)
	for _, need in ipairs(type(spec.enabledBy) == "table" and spec.enabledBy or { spec.enabledBy }) do
		local key = Missing(need)
		if key then
			local names = {}
			for index, name in ipairs(type(need) == "table" and need or { need }) do
				names[index] = '"' .. O.NameOf(places[name].spec) .. '"'
			end
			return "Needs " .. (type(need) == "table" and need.words or table.concat(names, " or ")), key
		end
	end
	for _, need in ipairs(spec.needs or {}) do
		if not need[3]() then
			return "Needs " .. need[1], need[2]
		end
	end
end

-- Greys a row out while it waits: dimmed, deaf to the mouse, with a link to what it waits for where its note was. A
-- style picker has no note, so its link sits on the cards, clear of their names (`linkTop`); one whose switch is in the
-- same section just says so in a tooltip. Hovering the row still shades the part of the tracker it would change.
local function Gate(page, row, spec, place)
	local frame, hint = row.hover or row, row.hint
	local blocker = CreateFrame("Frame", nil, frame)
	blocker:SetAllPoints()
	blocker:SetFrameLevel(frame:GetFrameLevel() + 30)
	blocker:EnableMouse(true)
	blocker:EnableMouseWheel(true) -- else a slider under it would take it
	blocker:SetScript("OnMouseWheel", function(_, delta)
		O.Wheel(delta)
	end)
	blocker:Hide()
	local link = Link(blocker, row.linkLines)
	link:SetIgnoreParentAlpha(true) -- so not the page's either, as it fades: `turn` (below) gives it that
	page.bright[#page.bright + 1] = link
	if hint then
		link:SetPoint("TOPLEFT", hint, "TOPLEFT", 0, 3)
	else
		link:SetPoint("CENTER", blocker, "TOP", 0, -row.linkTop)
		local back = CreateFrame("Frame", nil, link)
		back:SetPoint("TOPLEFT", -12, 5)
		back:SetPoint("BOTTOMRIGHT", 12, -5)
		back:SetFrameLevel(math.max(0, link:GetFrameLevel() - 1))
		Solid(back, "BACKGROUND", C.window, 0.96):SetAllPoints()
		Outline(back, C.teal, 0.35)
	end
	if row.Enter then
		PassHover(row, link)
	end
	blocker:SetScript("OnEnter", function(self)
		if row.Enter then
			row.Enter()
		end
		tip.Point(not link:IsShown() and WaitsFor(spec) or nil, { self })
	end)
	blocker:SetScript("OnLeave", function()
		tip.Point()
		if row.Leave then
			row.Leave()
		end
	end)
	local dim = M.Spring(function(alpha)
		frame:SetAlpha(alpha)
	end, 0.01)
	local refresh = row.Refresh
	function row:Refresh()
		refresh(self)
		local words, key = WaitsFor(spec)
		row.waits = words ~= nil
		dim:Go(words and 0.4 or 1)
		blocker:SetShown(words ~= nil)
		if hint then
			hint:SetShown(not words)
		end
		if words then
			local there = places[key]
			link:SetShown(hint ~= nil or there.page ~= place.page or there.section ~= place.section)
			link:Set(words, key, row.linkRoom or PAGE_WIDTH - 60)
		end
	end
end

local BUILD = {
	toggle = Toggle,
	slider = Slider,
	choice = Choice,
	language = Language,
	presets = Presets,
	badges = StylePicker,
	hovers = StylePicker,
	markerStyles = StylePicker,
	inset = Inset,
}

-- For the Look page and the search (OptionsTheme.lua, OptionsSearch.lua): how things are drawn, what a setting is called
-- away from its page, and the choices it offers, each with a key, a name and the theme it comes with, if only with one.
O.Draw = { C = C, TEXT = TEXT, NOTE = NOTE, ROOM_WIDTH = ROOM_WIDTH, ROOM_HEIGHT = ROOM_HEIGHT,
	Solid = Solid, Outline = Outline, Recolor = Recolor,
	Round = Round, Mix = Mix, Text = Text, Glow = Glow, Arrow = Arrow, Cross = Cross, Link = Link, Pill = Pill,
	SliderBar = SliderBar, Segments = Segments, Marker = Marker, Sinking = Sinking, Pressable = Pressable, Steps = Steps,
	Changed = Changed, Change = Change, Pick = Pick, Point = Point, Unpoint = Unpoint, tip = tip,
	PreviewQuest = PreviewQuest, PreviewItem = PreviewItem, WaitsFor = WaitsFor }

function O.NameOf(spec)
	return spec.name or spec.label
end

function O.Choices(spec)
	if spec.options then
		local choices = {}
		for index, option in ipairs(spec.options) do
			choices[index] = { key = option[1], name = option[2], theme = option.theme }
		end
		return choices
	end
	local picker = PICKERS[spec[1]]
	return picker and picker.styles() or spec[1] == "presets" and PRESET_CARDS or {}
end

------------------------------------------------------------------------------------------------------------------------
-- Window
------------------------------------------------------------------------------------------------------------------------
-- The section links under the open page: the lit one is the last section whose heading is at or above the top of the
-- view (the last section once the page is scrolled to its end).
-- A section near the end of a page can't reach the top of the view, so the link last clicked stays lit until the page
-- is scrolled by hand.
local jumpedTo

-- How far the open page can scroll. Worked out here: the scroll frame's own answer is a frame late when a page has just
-- been opened.
local function ScrollRange()
	return math.max(0, child:GetHeight() - scroll:GetHeight())
end

local function UpdateSections()
	local button = navButtons[current]
	local links = button and button.links
	if not links or not Q.db.showSections then
		return
	end
	local top, range = scroll:GetVerticalScroll(), ScrollRange()
	local lit = 1
	for index, link in ipairs(links) do
		if link.section.offset <= top + 8 then
			lit = index
		end
	end
	if range > 1 and top >= range - 2 then
		lit = #links
	end
	links.lit:Go(((jumpedTo or lit) - 1) * LINK_HEIGHT)
end

local function UpdateThumb()
	UpdateSections()
	local range = ScrollRange()
	thumb:SetShown(range > 1)
	if range <= 1 then
		return
	end
	local view = scroll:GetHeight()
	local size = math.max(24, view * view / (view + range))
	thumb:SetHeight(size)
	thumb:ClearAllPoints()
	thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 8, -(view - size) * (scroll:GetVerticalScroll() / range))
end

-- Scrolls the page so what is `offset` down it sits at the top, gliding there like a wheel scroll.
local function JumpTo(offset)
	local target = math.max(0, math.min(ScrollRange(), offset))
	Q.Motion.Tween(SCROLL_TWEEN, scroll:GetVerticalScroll(), target, Q.Motion.SCROLL, function(value)
		scroll:SetVerticalScroll(value)
		UpdateThumb()
	end)
end

-- One notch of the wheel over the page: 44px, gliding; notches that come quickly add up. The wheel takes over from a
-- section jump still gliding. While something is held down it does nothing: the page would go from under the hand.
local rolledX, rolledY -- where the mouse was
function O.Wheel(delta)
	if M.Holding() then
		return
	end
	rolledX, rolledY = GetCursorPosition()
	local from, range = scroll:GetVerticalScroll(), ScrollRange()
	local base = math.max(0, math.min(range, Q.Motion.Target(SCROLL_TWEEN) or from))
	local target = math.max(0, math.min(range, base - delta * 44))
	jumpedTo = nil
	Q.Motion.Tween(SCROLL_TWEEN, from, target, Q.Motion.SCROLL, function(value)
		scroll:SetVerticalScroll(value)
		UpdateThumb()
	end)
end

-- Whether the page is being scrolled with the mouse lying still: what comes under it then isn't what the wheel is for.
function O.Rolling()
	local x, y = GetCursorPosition()
	return x == rolledX and y == rolledY and ScrollRange() > 1
end

-- The side column: the page buttons one under the other, and under the open page's the links to its sections (while Show
-- sections is on), which fold out and in. The mark of the open page glides from button to button, and a button is as
-- bronze as the mark is near. navPlace holds how far down the mark is, and how far out each page's links are.
local navMark -- its two pieces
local navPlace = M.Springs(function(mark, ...)
	navMark.fill:SetPoint("TOPLEFT", 0, -mark)
	navMark.edge:SetPoint("TOPLEFT", 0, -mark - 6)
	local y = NAV_TOP
	for index, button in ipairs(navButtons) do
		button:SetPoint("TOPLEFT", 0, -y)
		local near = math.max(0, 1 - math.abs(mark - y) / NAV_STEP)
		local r, g, b = Mix(C.white, C.accent, near)
		button.label:SetTextColor(r, g, b, 0.7 + 0.3 * near)
		y = y + NAV_STEP
		local links = button.links
		if links then
			local out = select(index, ...)
			links:SetPoint("TOPLEFT", 0, -y)
			links:SetHeight(math.max(0.01, out))
			links:SetShown(out > 0)
			links:SetAlpha(M.Seen(out / links.height))
			y = y + out
		end
	end
end, 0.15)

local function LayoutNav()
	local place = { NAV_TOP + (current - 1) * NAV_STEP }
	for index, button in ipairs(navButtons) do
		local out = button.links and Q.db.showSections and index == current
		place[index + 1] = out and button.links.height or 0
	end
	navPlace:Go(place)
end

-- A row under the mouse gets no OnLeave when its page or the window goes: clear its shading and the tracker's.
local function Unlight()
	for _, control in ipairs(pages[current] and pages[current].controls or {}) do
		if control.Unlight then
			control.Unlight()
		end
	end
	tip.Now()
	Point(nil)
end

-- What is on each page, without building it: the side column's links and the "Needs" links lead to pages not opened yet.
local function ReadPages()
	for index, info in ipairs(O.PAGES) do
		local list = {}
		sections[index] = list
		for _, group in ipairs(info.groups) do
			if group[1] and group[1] ~= "" and not info.draw then -- a page of its own making has no sections to jump to
				list[#list + 1] = { title = group[1] }
			end
			for _, spec in ipairs(group[3]) do
				if spec.k then -- notes have none: there is nothing to go to or grey out
					places[spec.k] = { spec = spec, page = index, section = #list }
				end
			end
		end
	end
end

local BuildPage

-- One page takes another's place (M.Turn). page.lift keeps the one that goes where it was scrolled to: the view is at once
-- where the one that comes wants it.
local light -- over what the player was taken to (LightUp, below)
local barLines -- the top bar's, which a page of its own making does without
local turn = M.Turn(function(page, alpha, drop)
	if page.own then -- it stays where it is
		barLines:SetAlpha(1 - alpha)
	else
		page:SetPoint("TOPLEFT", 0, page.lift - drop)
	end
	page:SetAlpha(alpha)
	for _, part in ipairs(page.bright) do
		part:SetAlpha(alpha)
	end
	if light and light.page == page then
		light:SetAlpha(light.strength * alpha)
	end
end)

-- The page's name, its note and the hint at the window's foot: they fade out, change, and fade in again.
local words = {} -- { frames, texts, next }: `next` is the page whose words come
local wordsTurn = M.Spring(function(x)
	if x >= 0.5 and words.next then
		local info = words.next
		words.next = nil
		pageTitle:SetText(info.name)
		pageNote:SetText(info.note or "")
		pageHint:SetText(info.hint or "")
	end
	for _, frame in ipairs(words) do
		frame:SetAlpha(math.abs(2 * x - 1))
	end
end, 0.004)
local function TurnWords(info)
	if words.next == nil and wordsTurn.x then
		wordsTurn.x = 1 - wordsTurn.x -- from where the words on show have got to
	end
	words.next = info
	wordsTurn:Go(1)
end

local function RefreshPage()
	for _, control in ipairs(pages[current].controls) do
		control:Refresh()
	end
end

-- Builds a page the first time it is wanted: all of them at once would hold the game up as the window first opens.
local function Ready(index)
	if not pages[index] then
		local top = scroll:GetVerticalScroll()
		scroll:SetVerticalScroll(0) -- the samples settle on whole pixels where they are built
		BuildPage(index)
		scroll:SetVerticalScroll(top)
	end
	return pages[index]
end

-- Opens a page, at its top or with what is `offset` down it at the top of the view, and the link to `section` lit. The
-- open page's own button takes it back to the top.
local function ShowPage(index, offset, section)
	local before = pages[current]
	if before and index == current then
		jumpedTo = nil
		JumpTo(0)
		return
	end
	local page = Ready(index)
	Unlight()
	Q.Motion.Stop(SCROLL_TWEEN) -- a jump still easing on the page before
	local top = scroll:GetVerticalScroll()
	current, jumpedTo = index, section
	child:SetHeight(page.own and 1 or page.height)
	offset = math.max(0, math.min(ScrollRange(), offset or 0))
	scroll:SetVerticalScroll(offset)
	page.lift = 0
	if before then
		before.lift = top - offset
	end
	LayoutNav()
	local links = navButtons[index].links
	if links then
		links.lit:Go(((section or 1) - 1) * LINK_HEIGHT, true)
	end
	TurnWords(O.PAGES[index])
	turn:To(page)
	M.Still(RefreshPage) -- it isn't kept up to date while it is hidden
	C_Timer.After(0, UpdateThumb)
end

-- Brings the open page up to date with the settings; the others are when they are opened.
function O.Refresh()
	if not panel or not panel:IsShown() then
		return
	end
	RefreshPage()
	panel.sections:Refresh()
end

function O.GoToPage(index)
	ShowPage(index)
end

-- A teal light over what the player was taken to, fading after a moment.
local LIGHT_TWEEN, LIGHT_HOLD, LIGHT_FADE = "qc-options-light", 1.1, 0.7
local function LightUp(frame)
	if not light then
		light = CreateFrame("Frame", nil, child)
		Solid(light, "OVERLAY", C.teal, 0.16):SetAllPoints()
		Outline(light, C.teal, 1, "OVERLAY")
		light:SetIgnoreParentAlpha(true) -- a greyed-out row's too
	end
	Q.Motion.Stop(LIGHT_TWEEN)
	light:SetParent(frame)
	light:ClearAllPoints()
	light:SetAllPoints(frame)
	light:SetFrameLevel(frame:GetFrameLevel() + 40)
	light.page, light.strength = pages[current], 1
	light:SetAlpha(light.page:GetAlpha()) -- it comes with the page
	light:Show()
	local lit = {}
	light.turn = lit
	C_Timer.After(LIGHT_HOLD, function()
		if light.turn == lit then
			Q.Motion.Tween(LIGHT_TWEEN, 1, 0, Q.Motion.On() and LIGHT_FADE or 0, function(value)
				light.strength = value
				light:SetAlpha(value * light.page:GetAlpha())
			end, function()
				light:Hide()
			end)
		end
	end)
end

-- Takes the player to a setting, by its key: opens its page, brings it into view and lights it for a moment. `choice` is
-- one card of a style picker.
function O.GoTo(key, choice)
	local place = places[key]
	if not place then
		return
	end
	Ready(place.page) -- with its rows
	if O.PAGES[place.page].draw then
		if place.page ~= current then
			ShowPage(place.page)
		end
		LightUp(pages[place.page].Find(key, choice))
		return
	end
	local frame, top = place.row.hover or place.row, place.top
	for _, card in ipairs(choice and place.row.cards or {}) do
		if card.key == choice then
			frame, top = card, top + (card.top or 0)
		end
	end
	local offset = top - math.max(30, (scroll:GetHeight() - frame:GetHeight()) / 3) -- a third of the way down the view
	if place.page ~= current then
		ShowPage(place.page, offset, place.section)
	else
		jumpedTo = place.section
		UpdateSections()
		JumpTo(offset)
	end
	LightUp(frame)
end

function BuildPage(index)
	local info = O.PAGES[index]
	local page = CreateFrame("Frame", nil, info.draw and room or child)
	page:SetPoint("TOPLEFT")
	page:SetSize(PAGE_WIDTH, 10)
	page.own = info.draw ~= nil
	page:Hide() -- until ShowPage: an error on the way must not leave half a page over the others
	page.y, page.lift = 0, 0
	page.index, page.section = index, 0
	page.controls = {} -- what is on it, each with a Refresh
	page.bright = {} -- what doesn't take its alpha from the page
	function page:Open() -- whether it is the page on show, not one that is just fading away
		return pages[current] == page
	end
	if page.own then
		page:SetSize(ROOM_WIDTH, ROOM_HEIGHT)
		page.controls[1] = info.draw(page, info)
		pages[index] = page
		return
	end
	for _, group in ipairs(info.groups) do
		GroupLabel(page, group[1], group[2], group.also)
		for _, spec in ipairs(group[3]) do
			local before, top = #page.controls, -page.y
			BUILD[spec[1]](page, spec)
			if #page.controls > before then
				local row, place = page.controls[#page.controls], places[spec.k]
				place.row, place.top = row, top
				if spec.enabledBy or spec.needs then
					Gate(page, row, spec, place)
				end
			end
		end
	end
	page.height = -page.y + 12
	page:SetHeight(page.height)
	pages[index] = page
end

-- Indented links to a page's sections, on a faint bronze guide line; the lit one has a tick on the line, which glides from
-- link to link. They are in a frame that clips them, so they fold out from under the page's button (LayoutNav).
local function SectionLinks(side, list)
	local links = CreateFrame("Frame", nil, side)
	links:SetClipsChildren(true)
	links:SetWidth(SIDE_WIDTH - 1)
	links.height = #list * LINK_HEIGHT + 8
	links:Hide()
	local inside = CreateFrame("Frame", nil, links) -- only what is in a child is clipped
	inside:SetPoint("TOPLEFT")
	inside:SetSize(SIDE_WIDTH - 1, links.height)
	for index, section in ipairs(list) do
		local link = CreateFrame("Button", nil, inside)
		link:SetSize(SIDE_WIDTH - 1, LINK_HEIGHT)
		link:SetPoint("TOPLEFT", 0, -(index - 1) * LINK_HEIGHT)
		Solid(link, "HIGHLIGHT", C.white, 0.04):SetAllPoints()
		link.label = Text(link, "GameFontHighlight", 12, NOTE)
		link.label:SetPoint("LEFT", 34, 0)
		link.label:SetWidth(SIDE_WIDTH - 1 - 34 - 8)
		link.label:SetWordWrap(false)
		link.label:SetText(section.title)
		link.section = section
		M.Press(link, function()
			jumpedTo = index
			UpdateSections()
			JumpTo(section.offset)
		end)
		links[index] = link
	end
	local guide = Solid(inside, "BORDER", C.accent, 0.18)
	guide:SetWidth(1)
	guide:SetPoint("TOPLEFT", links[1], "TOPLEFT", 24, -2)
	guide:SetPoint("BOTTOMLEFT", links[#links], "BOTTOMLEFT", 24, 2)
	links.tick = Solid(inside, "ARTWORK", C.accent)
	links.tick:SetSize(3, LINK_HEIGHT - 10)
	links.lit = M.Spring(function(y)
		links.tick:SetPoint("TOPLEFT", 23, -y - 5)
		for index, link in ipairs(links) do
			local near = math.max(0, 1 - math.abs(y / LINK_HEIGHT - index + 1))
			local r, g, b = Mix(C.white, C.accent, near)
			link.label:SetTextColor(r, g, b, NOTE + (1 - NOTE) * near)
		end
	end, 0.15)
	return links
end

-- Show sections: a small switch pinned to the foot of the side column (the saved setting showSections).
local function ShowSectionsSwitch(side)
	local row = CreateFrame("Button", nil, side)
	row:SetPoint("BOTTOMLEFT")
	row:SetPoint("BOTTOMRIGHT", -1, 0)
	row:SetHeight(PIN_HEIGHT)
	local rule = Solid(row, "BORDER", C.accent, 0.14)
	rule:SetPoint("TOPLEFT")
	rule:SetPoint("TOPRIGHT")
	rule:SetHeight(1)
	Solid(row, "HIGHLIGHT", C.white, 0.04):SetAllPoints()
	local label = Text(row, "GameFontHighlight", 12, NOTE)
	label:SetPoint("LEFT", 18, 0)
	label:SetText("Show sections")
	-- The same switch as the settings rows, smaller.
	local switch = Pill(row, 30, 16, 2)
	switch:SetPoint("RIGHT", -12, 0)
	local function Flip()
		Q.db.showSections = not Q.db.showSections
		row:Refresh()
	end
	for _, part in ipairs({ row, switch }) do
		Pick(part, Flip, switch.press, row)
	end
	function row:Refresh()
		switch:SetOn(Q.db.showSections and true or false)
		LayoutNav()
		UpdateSections()
	end
	return row
end

------------------------------------------------------------------------------------------------------------------------
-- The arrow keys turn the setting the mouse is on: a slider a step, a choice or a card to the next, a switch off and on.
-- Every other key goes on to the game, and so do these with nothing to turn. The game doesn't let add-ons decide that in
-- combat, so there the keyboard isn't listened to at all.
------------------------------------------------------------------------------------------------------------------------
local ARROWS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, -1 }, DOWN = { 0, 1 } }
local REPEAT_FIRST, REPEAT = 0.35, 0.06 -- seconds: held down, it goes on
local keys

function Listen(fighting)
	if keys then
		local wanted = under ~= nil and under.Nudge ~= nil and panel:IsShown()
		wanted = wanted and not fighting and not InCombatLockdown() and not Q.GamepadUI()
		if wanted then
			keys:SetPropagateKeyboardInput(true)
		else
			M.Drop("arrow")
		end
		keys:EnableKeyboard(wanted)
	end
end

local function Turn(arrow)
	if not under or not under.Nudge or under.waits or M.Holding() then
		return false
	end
	return under.Nudge(arrow[1], arrow[2]) and true or false
end

local function Typing()
	return GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
end

local function CreateKeys()
	keys = CreateFrame("Frame", nil, panel)
	keys:SetAllPoints()
	keys:EnableKeyboard(false)
	keys:SetScript("OnKeyDown", function(_, key)
		if InCombatLockdown() then
			return
		end
		local arrow, on = ARROWS[key], under
		local ours = arrow and not Typing() and not (IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()) and Turn(arrow)
		keys:SetPropagateKeyboardInput(not ours)
		if not ours then
			return
		end
		-- Only this press was ours: a key let go meanwhile is the game's again.
		M.After(keys, 0, function()
			if not InCombatLockdown() then
				keys:SetPropagateKeyboardInput(true)
			end
		end)
		local function Again() -- the same one: the mouse may be on another by now
			if under == on and IsKeyDown(key) and not Typing() and not InCombatLockdown() and Turn(arrow) then
				M.After("arrow", REPEAT, Again)
			end
		end
		M.After("arrow", REPEAT_FIRST, Again)
	end)
	keys:RegisterEvent("PLAYER_REGEN_DISABLED")
	keys:RegisterEvent("PLAYER_REGEN_ENABLED")
	keys:SetScript("OnEvent", function(_, event)
		Listen(event == "PLAYER_REGEN_DISABLED")
	end)
end

-- Dragging `frame` moves the window.
function O.Drags(frame)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function()
		panel:StartMoving()
	end)
	frame:SetScript("OnDragStop", function()
		panel:StopMovingOrSizing()
	end)
end

-- In the middle of the screen, or as far to the side as leaves the tracker in view where there is room for both: the real one
-- follows what is chosen.
local BESIDE = 14 -- between the two
local function Place()
	local tracker, screen, aside = _G.CleanQuestTrackerFrame, UIParent:GetWidth(), 0
	local middle = (screen - WIDTH) / 2 -- clear at each side of the window
	if tracker and tracker:IsShown() and tracker:GetLeft() then
		local scale = tracker:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local left, right = tracker:GetLeft() * scale - BESIDE - WIDTH, screen - tracker:GetRight() * scale - BESIDE - WIDTH
		if left >= 0 then -- room for the window left of the tracker
			aside = math.min(0, left - middle)
		elseif right >= 0 then
			aside = math.max(0, middle - right)
		end
	end
	panel:SetPoint("CENTER", aside, 0)
end

-- Along the bottom: Reset to defaults, the open page's hint, Undo and Done.
local function CreateFoot()
	local foot = CreateFrame("Frame", nil, panel)
	foot:SetPoint("BOTTOMLEFT", 1, 1)
	foot:SetPoint("BOTTOMRIGHT", -1, 1)
	foot:SetHeight(FOOT_HEIGHT - 1)
	Solid(foot, "BACKGROUND", C.side, 0.9):SetAllPoints()
	local footRule = Solid(foot, "BORDER", C.accent, 0.22)
	footRule:SetPoint("TOPLEFT")
	footRule:SetPoint("TOPRIGHT")
	footRule:SetHeight(1)
	local reset = Button(foot, Q.Text("RESET_ALL_BUTTON_TEXT", "Reset to defaults"), false, function()
		Change(function()
			Q.ResetSettings()
			Q.Tracker.Rebuild()
			O.Refresh()
		end)
	end)
	reset:SetPoint("LEFT", 16, 0)
	local done = Button(foot, DONE or "Done", true, function()
		panel:Hide()
	end)
	done:SetPoint("RIGHT", -16, 0)
	-- Undo: dimmed while there is nothing to take back.
	local back = Button(foot, Q.Text("UNDO", "Undo"), false, Undo)
	back:SetPoint("RIGHT", done, "LEFT", -10, 0)
	local lit = M.Spring(function(share)
		back:SetAlpha(0.45 + 0.55 * share)
	end, 0.01)
	function PlaceUndo()
		back:SetEnabled(undo ~= nil)
		lit:Go(undo and 1 or 0)
	end
	PlaceUndo()
	words[2] = CreateFrame("Frame", nil, foot)
	words[2]:SetAllPoints()
	pageHint = Text(words[2], "GameFontHighlight", 12, NOTE)
	pageHint:SetPoint("CENTER")
end

local ROOM_LEVEL, OVER_ROOM = 60, 160 -- the frame levels of `room`, and of what stands over it
local function Create()
	panel = CreateFrame("Frame", "CleanQuestTrackerOptions", UIParent)
	panel:SetSize(WIDTH, HEIGHT)
	Place()
	panel:SetFrameStrata("DIALOG")
	panel:SetToplevel(true)
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	Solid(panel, "BACKGROUND", C.window, 1):SetAllPoints()
	Outline(panel, C.accent, 0.32, "OVERLAY")
	tinsert(UISpecialFrames, "CleanQuestTrackerOptions")

	-- Side column: name and version on top, page list below.
	local side = CreateFrame("Frame", nil, panel)
	side:SetPoint("TOPLEFT", 1, -1)
	side:SetPoint("BOTTOMLEFT", 1, FOOT_HEIGHT)
	side:SetWidth(SIDE_WIDTH)
	Solid(side, "BACKGROUND", C.side, 1, 1):SetAllPoints()
	local sideEdge = Solid(side, "BORDER", C.accent, 0.18)
	sideEdge:SetPoint("TOPRIGHT")
	sideEdge:SetPoint("BOTTOMRIGHT")
	sideEdge:SetWidth(1)
	local brandRule = Solid(side, "BORDER", C.accent, 0.28)
	brandRule:SetPoint("TOPLEFT", 0, -TOP_HEIGHT)
	brandRule:SetPoint("TOPRIGHT", 0, -TOP_HEIGHT)
	brandRule:SetHeight(1)
	local name = Text(side, "GameFontNormal", 15, 1, C.accent)
	name:SetText("Clean Quest Tracker")
	-- Equal room either side of the name, between the window edge and the column's divider (the version sits under it).
	name:SetPoint("TOPLEFT", math.max(10, math.floor((SIDE_WIDTH - 1 - name:GetStringWidth()) / 2)), -14)
	local version = Text(side, "GameFontHighlightSmall", 11, LABEL)
	version:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
	version:SetText(Q.version)
	local find = O.CreateSearch(panel, side)
	find:SetPoint("TOPLEFT", 12, -TOP_HEIGHT - FIND_GAP)
	find:SetSize(SIDE_WIDTH - 1 - 24, FIND_HEIGHT)

	-- Top bar over the page: drag to move. Its bottom edge is bronze with a teal rim light toward the right.
	local bar = CreateFrame("Frame", nil, panel)
	bar:SetPoint("TOPLEFT", side, "TOPRIGHT", 0, 0)
	bar:SetPoint("TOPRIGHT", -1, -1)
	bar:SetHeight(TOP_HEIGHT)
	O.Drags(bar)
	barLines = CreateFrame("Frame", nil, bar)
	barLines:SetAllPoints()
	local barRule = Solid(barLines, "BORDER", C.accent, 0.28)
	barRule:SetPoint("BOTTOMLEFT")
	barRule:SetPoint("BOTTOMRIGHT")
	barRule:SetHeight(1)
	local rim = barLines:CreateTexture(nil, "ARTWORK")
	rim:SetPoint("BOTTOMRIGHT")
	rim:SetPoint("BOTTOMLEFT", bar, "BOTTOM", -80, 0)
	rim:SetHeight(1)
	Fade(rim, "HORIZONTAL", C.teal, 0, 0.75)
	words[1] = CreateFrame("Frame", nil, bar)
	words[1]:SetAllPoints()
	words[1]:SetFrameLevel(bar:GetFrameLevel() + OVER_ROOM)
	pageTitle = Text(words[1], "GameFontHighlight", 19, TEXT)
	pageTitle:SetPoint("LEFT", PAD, 0)
	pageNote = Text(words[1], "GameFontHighlightSmall", 11, LABEL)
	pageNote:SetPoint("BOTTOMLEFT", pageTitle, "BOTTOMRIGHT", 12, 2)

	local close = CreateFrame("Button", nil, bar)
	close:SetSize(28, 28)
	close:SetFrameLevel(bar:GetFrameLevel() + OVER_ROOM)
	close:SetPoint("RIGHT", -12, 0)
	local closeFill = Solid(close, "BACKGROUND", C.black, 0.25)
	closeFill:SetAllPoints()
	local closeEdges = Outline(close, C.white, 0.18)
	local strokes = Cross(close, 13, 0.7)
	close:SetScript("OnEnter", function()
		Recolor(closeEdges, C.accent, 0.6)
		Recolor(strokes, C.accent, 1)
	end)
	close:SetScript("OnLeave", function()
		Recolor(closeEdges, C.white, 0.18)
		Recolor(strokes, C.white, 0.7)
	end)
	close:SetScript("OnClick", function()
		panel:Hide()
	end)

	-- Page area: one scroll frame; each page is a child of what it scrolls.
	scroll = CreateFrame("ScrollFrame", nil, panel)
	scroll:SetPoint("TOPLEFT", side, "TOPRIGHT", PAD, -TOP_HEIGHT - 18)
	-- Anchored from the side column, so it is exactly PAGE_WIDTH wide. Any narrower and the
	-- right-hand border of every row, card and button on the page is cut off.
	scroll:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", PAD + PAGE_WIDTH, 8) -- the side column ends at the footer
	scroll:SetClipsChildren(true)
	child = CreateFrame("Frame", nil, scroll)
	child:SetSize(PAGE_WIDTH, 10)
	scroll:SetScrollChild(child)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(_, delta)
		O.Wheel(delta)
	end)
	thumb = Solid(panel, "ARTWORK", C.accent, 0.7)
	thumb:SetWidth(3)
	thumb:Hide()
	room = CreateFrame("Frame", nil, panel) -- over a page that is still fading out
	room:SetPoint("TOPLEFT", side, "TOPRIGHT")
	room:SetSize(ROOM_WIDTH, ROOM_HEIGHT)
	room:SetFrameLevel(panel:GetFrameLevel() + ROOM_LEVEL)

	ReadPages()
	navMark = { fill = side:CreateTexture(nil, "BACKGROUND", nil, 2), edge = Solid(side, "ARTWORK", C.accent) }
	navMark.fill:SetSize(SIDE_WIDTH - 1, NAV_STEP)
	Fade(navMark.fill, "HORIZONTAL", C.accent, 0.16, 0)
	navMark.edge:SetSize(2, NAV_STEP - 12)
	for index, info in ipairs(O.PAGES) do
		local button = CreateFrame("Button", nil, side)
		button:SetSize(SIDE_WIDTH - 1, NAV_STEP)
		Solid(button, "HIGHLIGHT", C.white, 0.05):SetAllPoints()
		button.label = Text(button, "GameFontHighlight", 14, 0.7)
		button.label:SetPoint("LEFT", 18, 0)
		button.label:SetText(info.name)
		M.Press(button, function()
			ShowPage(index)
		end)
		navButtons[index] = button
		if #sections[index] > 1 then
			button.links = SectionLinks(side, sections[index])
		end
	end
	panel.sections = ShowSectionsSwitch(side)

	CreateFoot()
	CreateKeys()

	panel:SetScript("OnShow", function()
		undo = nil -- what was changed while it was open before stays
		M.Still(function()
			PlaceUndo()
			O.Refresh()
		end)
	end)
	panel:SetScript("OnHide", function()
		M.LetGo()
		Q.Motion.Stop(SCROLL_TWEEN)
		O.CloseSearch()
		if light then
			light.turn = nil
			Q.Motion.Stop(LIGHT_TWEEN)
			light:Hide()
		end
		M.Still(function()
			Unlight()
			shading.Now()
		end)
	end)
	-- Names the samples on the pages show: asked for now, so the game has loaded them by the time a page is opened.
	for id in pairs(SAMPLE_QUESTS) do
		PreviewQuest(id)
	end
	for id in pairs(SAMPLE_ITEMS) do
		PreviewItem(id)
	end
	ShowPage(current)
	O.Refresh()
end

function O.Toggle()
	if not Q.db then
		return
	end
	if not panel then
		Create()
		panel:Show()
		return
	end
	panel:SetShown(not panel:IsShown())
end

------------------------------------------------------------------------------------------------------------------------
-- Esc > Options > AddOns entry
------------------------------------------------------------------------------------------------------------------------
local function RegisterWithSettings()
	if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
		return
	end
	local frame = CreateFrame("Frame")
	local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Clean Quest Tracker")
	local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	text:SetWidth(520)
	text:SetJustifyH("LEFT")
	text:SetText("Zone grouping, party counts and progress bars for your quest tracker. Settings open in their own window.")
	local open = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	open:SetSize(200, 26)
	open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -14)
	open:SetText(Q.Text("SETTINGS", "Open settings"))
	open:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() then
			HideUIPanel(SettingsPanel)
		end
		if not (panel and panel:IsShown()) then
			O.Toggle()
		end
	end)
	local category = Settings.RegisterCanvasLayoutCategory(frame, "Clean Quest Tracker")
	Settings.RegisterAddOnCategory(category)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
	pcall(RegisterWithSettings)
end)

------------------------------------------------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------------------------------------------------
-- /cqt is the command; /sqt and /qc, from the add-on's earlier names, keep working.
SLASH_CLEANQUESTTRACKER1 = "/cqt"
SLASH_CLEANQUESTTRACKER2 = "/sqt"
SLASH_CLEANQUESTTRACKER3 = "/qc"
SLASH_CLEANQUESTTRACKER4 = "/cleanquesttracker"
SlashCmdList.CLEANQUESTTRACKER = function(message)
	local command = strtrim(message or ""):lower()
	if not Q.ready then
		Q.Print("Not ready yet.")
	elseif command == "lock" or command == "unlock" then
		Q.SetLocked(command == "lock")
		Q.Print(command == "lock" and "Locked." or "Unlocked. Drag the top strip to move, and the corner grip to resize.")
	elseif command == "preview" then
		Q.PreviewProgress()
	elseif command == "party" then
		Q.Party.Report()
	elseif command:match("^fakeparty") then
		-- Pretends that many party members (1 to 4) have every tracked quest, to see the badges without a group.
		-- Not saved: /cqt fakeparty alone, or /reload, turns it off.
		local count = tonumber(command:match("%d+"))
		Q.Party.fake = count and count >= 1 and math.min(count, 4) or nil
		Q.Tracker.MarkDirty()
		Q.Print(Q.Party.fake and ("Pretending %d party member(s) have every quest."):format(Q.Party.fake) or "Fake party off.")
	elseif command == "compact" or command == "comfortable" then
		Outside(function()
			Q.ApplyPreset(command)
			O.Refresh()
		end)
		Q.Print(("%s layout."):format(command == "compact" and "Compact" or "Comfortable"))
	elseif command == "reset" then
		Outside(function()
			Q.ResetSettings()
			Q.Tracker.Rebuild()
			O.Refresh()
		end)
		Q.Print("All settings reset.")
	elseif command == "help" then
		Q.Print("/cqt opens settings (/sqt and /qc work too). /cqt lock, unlock, compact, comfortable, reset, preview, party, fakeparty 1-4.")
	else
		O.Toggle()
	end
end
