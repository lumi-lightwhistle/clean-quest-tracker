-- Settings: Clean Quest Tracker's own window (/cqt, the header cog, or Esc > Options > AddOns) and slash
-- commands.
--
-- The window is drawn by the add-on itself in WoW Forever's modern style, the same palette EllesmereUI Forever uses:
-- warm charcoal panels, thin bronze edges, a faint teal rim light and a bronze accent. Every page follows one pattern:
-- small section labels, then rows of settings in a bordered list, each with a short note. Hovering over a row shades
-- the part of the real tracker that setting changes (Tracker.SetHighlight).
-- The side column has a search box (OptionsSearch.lua) and lists the pages; under the open one, links to its sections
-- jump the page to them (the Show sections switch at the column's foot turns them off). Teal links lead to a setting on
-- another page (O.GoTo). A page is built when it is first opened (ShowPage); what is on the others is read from their
-- lists (ReadPages).

local _, Q = ...
local O = {}
Q.Options = O

local WIDTH, HEIGHT = 790, 640
local SIDE_WIDTH, TOP_HEIGHT, FOOT_HEIGHT = 180, 56, 52
-- Side column: the search box under the name, page buttons, section links, the switch at the foot. Seven pages leave
-- room for nine links; the longest page has seven.
local FIND_HEIGHT, FIND_GAP = 30, 10 -- the box, and the room above and below it
local NAV_TOP = TOP_HEIGHT + FIND_GAP + FIND_HEIGHT + FIND_GAP
local NAV_STEP, LINK_HEIGHT, PIN_HEIGHT = 34, 20, 40
local SCROLL_TWEEN = "qc-options-scroll"
local PAD = 20
local PAGE_WIDTH = WIDTH - SIDE_WIDTH - PAD * 2 - 10 -- 10 for the page scrollbar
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
local TEXT, NOTE, LABEL = 0.9, 0.53, 0.41 -- white alphas: settings, notes, section labels

-- Colours offered on the Colours page. The setting's default is always offered too, marked with a bronze dot.
local PALETTE = {
	{ "d9b04a", "Classic gold" }, { "ffd100", "Bright gold" }, { "f2dfa0", "Pale gold" }, { "dca77f", "Bronze" },
	{ "c27a4a", "Copper" }, { "e89b2e", "Amber" }, { "ede6d6", "Ivory" }, { "cccccc", "Silver grey" },
	{ "8ec9f0", "Ice blue" }, { "1f9eff", "Blue" }, { "4fd1b5", "Teal" }, { "1aff1a", "Bright green" },
	{ "e88fa0", "Rose" }, { "b79cf0", "Violet" },
}

local panel, scroll, child, thumb, pageTitle, pageNote
local navButtons, controls, pages = {}, {}, {}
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

-- Clips a texture to a circle (toggle tracks, knobs, slider thumbs).
local function Round(texture, owner)
	pcall(function()
		local mask = owner:CreateMaskTexture()
		mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(texture)
		texture:AddMaskTexture(mask)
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

local function Hex(hex)
	local r, g, b = hex:match("^(%x%x)(%x%x)(%x%x)$")
	return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
end

------------------------------------------------------------------------------------------------------------------------
-- Applying a change
------------------------------------------------------------------------------------------------------------------------
local PRESET_KEY = {}
for _, key in ipairs(Q.PRESET_KEYS) do
	PRESET_KEY[key] = true
end

local function Changed(key, rebuild)
	if PRESET_KEY[key] then
		Q.UpdatePresetName()
	end
	if rebuild then
		Q.Tracker.Rebuild()
	end
	Q.Apply(true)
	O.Refresh()
end

------------------------------------------------------------------------------------------------------------------------
-- Rows. A group is a bordered list of rows with alternating shades. Each row is a button: hovering it, or any control
-- in it, marks it with a bronze edge and shades the part of the tracker it changes.
------------------------------------------------------------------------------------------------------------------------
local CloseCards -- colour cards, defined with them below

-- `lift` moves the label down that much below the section's top, to make room for a group button beside it. `also` are
-- links at the right of the label line, to settings on other pages.
local function GroupLabel(page, title, side, lift, also)
	CloseCards(page)
	page.cardsInGroup = nil
	if page.y < -4 then
		page.y = page.y - 18
	end
	local top = page.y
	page.y = page.y - (lift or 0)
	if title and title ~= "" then
		-- Where the section starts, for its link in the side column.
		page.section = page.section + 1
		sections[page.index][page.section].offset = -top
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
	row.tint:Hide()
	row.edge:Hide()
	function row.Enter()
		row.tint:Show()
		row.edge:Show()
		Q.Tracker.SetHighlight(highlightKey)
	end
	function row.Leave()
		if row:IsMouseOver() then
			return
		end
		row.Unlight()
		Q.Tracker.SetHighlight(nil)
	end
	function row.Unlight()
		row.tint:Hide()
		row.edge:Hide()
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
-- solid colours (see TRACK_ON). Returns the button; switch:SetOn(on) paints it.
local function Pill(parent, width, height, inset)
	local switch = CreateFrame("Button", nil, parent)
	switch:SetSize(width, height)
	local parts = {}
	for index, point in ipairs({ "LEFT", "RIGHT" }) do
		parts[index] = Solid(switch, "ARTWORK", C.toggleOff)
		parts[index]:SetSize(height, height)
		parts[index]:SetPoint(point)
		Round(parts[index], switch)
	end
	parts[3] = Solid(switch, "ARTWORK", C.toggleOff)
	parts[3]:SetPoint("TOPLEFT", height / 2, 0)
	parts[3]:SetPoint("BOTTOMRIGHT", -height / 2, 0)
	local knob = Solid(switch, "OVERLAY", C.white)
	knob:SetSize(height - 2 * inset, height - 2 * inset)
	Round(knob, switch)
	function switch:SetOn(on)
		local color = on and TRACK_ON or TRACK_OFF
		for _, part in ipairs(parts) do
			part:SetColorTexture(color[1], color[2], color[3], 1)
		end
		knob:ClearAllPoints()
		knob:SetPoint(on and "RIGHT" or "LEFT", on and -inset or inset, 0)
		-- Off: a dimmed knob, also solid so it can't show the track through it.
		if on then
			knob:SetColorTexture(1, 1, 1, 1)
		else
			knob:SetColorTexture(0.6, 0.59, 0.585, 1)
		end
	end
	return switch
end

-- Pill switch.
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
	switch:SetScript("OnClick", Flip)
	row:SetScript("OnClick", Flip)
	function row:Refresh()
		switch:SetOn(Q.db[spec.k])
	end
	controls[#controls + 1] = row
end

local function StepButton(row, direction, onClick)
	local button = CreateFrame("Button", nil, row)
	button:SetSize(20, 22)
	Solid(button, "BACKGROUND", C.black, 0.2):SetAllPoints()
	local edges = Outline(button, C.white, 0.08)
	local arrow = Arrow(button, 10, direction < 0)
	arrow:SetPoint("CENTER")
	arrow:SetVertexColor(1, 1, 1, NOTE)
	button:SetScript("OnEnter", function()
		arrow:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
		Recolor(edges, C.accent, 0.4)
	end)
	button:SetScript("OnLeave", function()
		arrow:SetVertexColor(1, 1, 1, NOTE)
		Recolor(edges, C.white, 0.08)
	end)
	button:SetScript("OnClick", onClick)
	PassHover(row, button)
	return button
end

-- Slider with step buttons either side and a value box.
local function Slider(page, spec)
	local row = Row(page, RowHeight(spec.note), spec.hl)
	Labels(page, row, spec.label, spec.note)
	local step = spec.step or 1
	local format = spec.format or function(value)
		return tostring(value)
	end
	local trackWidth = CONTROL_WIDTH - 20 - 20 - 46 - 24

	local box = CreateFrame("Frame", nil, row)
	box:SetSize(46, 24)
	box:SetPoint("RIGHT", -14, 0)
	Solid(box, "BACKGROUND", { 0.03, 0.023, 0.018 }, 0.5):SetAllPoints()
	Outline(box, C.white, 0.12)
	local value = Text(box, "GameFontHighlight", 12, TEXT)
	value:SetPoint("CENTER")
	value:SetJustifyH("CENTER")

	-- Which saved setting the slider edits can depend on another setting too (spec.kFn): the indent is kept separately
	-- for quests with and without icons.
	local function Key()
		return spec.kFn and spec.kFn() or spec.k
	end

	-- The saved value, held inside the slider's range (a setting edited by hand in the saved file can lie outside it).
	local function Shown()
		return math.max(spec.min, math.min(spec.max, Q.db[Key()] or spec.min))
	end

	local function Set(raw)
		local snapped = math.floor(math.max(spec.min, math.min(spec.max, raw)) / step + 0.5) * step
		snapped = tonumber(("%.2f"):format(snapped))
		-- Against the saved value, not the one shown: a value outside the range (edited by hand in the saved file) still
		-- has to be replaceable by the end of the range.
		local saved = Q.db[Key()]
		if type(saved) == "number" and math.abs(saved - snapped) < step / 4 then
			return
		end
		Q.db[Key()] = snapped
		Changed(Key(), spec.rebuild)
	end

	local more = StepButton(row, 1, function()
		Set(Shown() + step)
	end)
	more:SetPoint("RIGHT", box, "LEFT", -8, 0)

	local slider = CreateFrame("Slider", nil, row)
	slider:SetOrientation("HORIZONTAL")
	slider:SetSize(trackWidth, 16)
	slider:SetPoint("RIGHT", more, "LEFT", -8, 0)
	slider:SetMinMaxValues(spec.min, spec.max)
	slider:SetValueStep(step)
	slider:SetObeyStepOnDrag(true)
	local track = Solid(slider, "BACKGROUND", C.white, 0.16)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	local filled = Solid(slider, "BORDER", C.accent, 0.75)
	filled:SetPoint("LEFT")
	filled:SetHeight(4)
	local knob = slider:CreateTexture(nil, "OVERLAY", nil, 2)
	knob:SetColorTexture(1, 1, 1, 1)
	knob:SetSize(12, 12)
	Round(knob, slider)
	slider:SetThumbTexture(knob)
	local ring = slider:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.9)
	ring:SetSize(16, 16)
	ring:SetPoint("CENTER", knob)
	Round(ring, slider)
	PassHover(row, slider)

	local less = StepButton(row, -1, function()
		Set(Shown() - step)
	end)
	less:SetPoint("RIGHT", slider, "LEFT", -8, 0)

	local loading = false
	slider:SetScript("OnValueChanged", function(_, raw)
		if not loading then
			Set(raw)
		end
	end)
	function row:Refresh()
		local shown = Shown()
		loading = true
		slider:SetValue(shown)
		loading = false
		value:SetText(format(shown))
		filled:SetWidth(math.max(1, trackWidth * (shown - spec.min) / (spec.max - spec.min)))
	end
	controls[#controls + 1] = row
end

-- Segmented buttons in a row: get() returns the current value, set(value) stores a new one. Returns the outlined holder
-- (placed by the caller) and its Refresh, which lights the current segment.
-- Every segment is the same width: at least `segmentWidth`, and wider when a label needs it, so the longest word keeps
-- SEGMENT_PAD of clear space either side.
local SEGMENT_PAD = 14
local function Segments(row, options, segmentWidth, get, set)
	local holder = CreateFrame("Frame", nil, row)
	Outline(holder, C.white, 0.18)
	local segments = {}
	for index, option in ipairs(options) do
		local segment = CreateFrame("Button", nil, holder)
		segment.fill = Solid(segment, "BACKGROUND", C.accent, 0.18)
		segment.fill:SetAllPoints()
		Solid(segment, "HIGHLIGHT", C.white, 0.05):SetAllPoints()
		segment.label = Text(segment, "GameFontHighlight", 13, NOTE)
		segment.label:SetPoint("CENTER")
		segment.label:SetJustifyH("CENTER")
		segment.label:SetText(option[2])
		segmentWidth = math.max(segmentWidth, math.ceil(segment.label:GetStringWidth()) + SEGMENT_PAD * 2)
		if index > 1 then
			local divider = Solid(segment, "BORDER", C.white, 0.12)
			divider:SetPoint("TOPLEFT")
			divider:SetPoint("BOTTOMLEFT")
			divider:SetWidth(1)
		end
		segment:SetScript("OnClick", function()
			set(option[1])
		end)
		PassHover(row, segment)
		segment.value = option[1]
		segments[index] = segment
	end
	holder:SetSize(segmentWidth * #segments, 26)
	for index, segment in ipairs(segments) do
		segment:SetSize(segmentWidth, 26)
		segment:SetPoint("LEFT", (index - 1) * segmentWidth, 0)
	end
	local function Refresh()
		local value = get()
		for _, segment in ipairs(segments) do
			local selected = value == segment.value
			segment.fill:SetShown(selected)
			if selected then
				segment.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1)
			else
				segment.label:SetTextColor(1, 1, 1, NOTE)
			end
		end
	end
	return holder, Refresh
end

local function Choice(page, spec)
	local row = Row(page, RowHeight(spec.note), spec.hl)
	local holder, refresh = Segments(row, spec.options, 76, function()
		return Q.db[spec.k]
	end, function(value)
		Q.db[spec.k] = value
		Changed(spec.k, spec.rebuild)
	end)
	holder:SetPoint("RIGHT", -14, 0)
	-- The label and note wrap clear of the buttons, however wide their words made them.
	local room = LabelRoom(holder:GetWidth())
	Labels(page, row, spec.label, spec.note, math.min(LABEL_WIDTH, room), nil, room)
	function row:Refresh()
		refresh()
	end
	controls[#controls + 1] = row
end

-- The game's five difficulty colours, easiest first, for the Quest titles card while By difficulty is picked. Read from
-- the client when it can say (the RelativeContentDifficulty values 0 to 4); otherwise the quest log's usual colours.
local DIFFICULTIES = {
	{ "Trivial", { 0.5, 0.5, 0.5 } },
	{ "Easy", { 0.25, 0.75, 0.25 } },
	{ "Fair", { 1, 0.82, 0 } },
	{ "Hard", { 1, 0.5, 0.25 } },
	{ "Very hard", { 1, 0.1, 0.1 } },
}
local function DifficultyColour(index)
	local fallback = DIFFICULTIES[index][2]
	if not GetDifficultyColor then
		return fallback
	end
	local ok, color = pcall(GetDifficultyColor, index - 1)
	if ok and type(color) == "table" and Q.Readable(color.r) and Q.Readable(color.g) and Q.Readable(color.b) then
		return { color.r, color.g, color.b }
	end
	return fallback
end

-- A colour card's palette. The colour in use has a white ring standing off it with a
-- tick inside (dark on pale colours, white on dark ones); the setting's default has a bronze dot with a dark rim on its
-- top-right corner.
-- place(index, swatch, count) positions each swatch. Returns a function that marks the colour in use and returns its
-- name.
local TICK = "Interface\\AddOns\\CleanQuestTracker\\Media\\Tick"
local RING_OFF = 4 -- the ring's outer edge, out from the swatch (two pixels of ring, two of gap)
local BADGE_SIZE = 10 -- the default's dot, inside a two-pixel dark rim

local function Swatches(parent, row, spec, size, place)
	local default = Q.defaults[spec.k]
	local options = {}
	local hasDefault = false
	for _, entry in ipairs(PALETTE) do
		options[#options + 1] = entry
		hasDefault = hasDefault or entry[1] == default
	end
	if not hasDefault then
		table.insert(options, 1, { default, "Default" })
	end
	local swatches = {}
	for index, entry in ipairs(options) do
		-- The name shown for it: "Bronze (default)", or just "Default" for a default that isn't in the palette.
		entry = { entry[1], label = entry[1] == default and entry[2] ~= "Default" and entry[2] .. " (default)" or entry[2] }
		local swatch = CreateFrame("Button", nil, parent)
		swatch:SetSize(size, size)
		place(index, swatch, #options)
		local rgb = Hex(entry[1])
		Solid(swatch, "ARTWORK", rgb):SetAllPoints()
		Outline(swatch, C.black, 0.6, "OVERLAY")
		local ring = CreateFrame("Frame", nil, swatch)
		ring:SetPoint("TOPLEFT", -RING_OFF, RING_OFF)
		ring:SetPoint("BOTTOMRIGHT", RING_OFF, -RING_OFF)
		Outline(ring, C.white, 1, "OVERLAY")
		local inner = CreateFrame("Frame", nil, ring)
		inner:SetPoint("TOPLEFT", 1, -1)
		inner:SetPoint("BOTTOMRIGHT", -1, 1)
		Outline(inner, C.white, 1, "OVERLAY")
		ring:Hide()
		local tick = swatch:CreateTexture(nil, "OVERLAY", nil, 2)
		tick:SetTexture(TICK)
		tick:SetSize(size - 6, size - 6)
		tick:SetPoint("CENTER")
		if 0.299 * rgb[1] + 0.587 * rgb[2] + 0.114 * rgb[3] > 0.6 then
			tick:SetVertexColor(C.window[1], C.window[2], C.window[3])
		end
		tick:Hide()
		if entry[1] == default then
			-- On its own frame above the ring, so the ring doesn't cut across it when the default is in use.
			local badge = CreateFrame("Frame", nil, swatch)
			badge:SetSize(BADGE_SIZE + 4, BADGE_SIZE + 4)
			badge:SetPoint("CENTER", swatch, "TOPRIGHT")
			badge:SetFrameLevel(swatch:GetFrameLevel() + 3)
			local rim = Solid(badge, "ARTWORK", C.card, 1)
			rim:SetAllPoints()
			Round(rim, badge)
			local dot = Solid(badge, "OVERLAY", C.accent, 1)
			dot:SetSize(BADGE_SIZE, BADGE_SIZE)
			dot:SetPoint("CENTER")
			Round(dot, badge)
		end
		swatch:SetScript("OnClick", function()
			Q.db[spec.k] = entry[1]
			Changed(spec.k)
		end)
		swatch:SetScript("OnEnter", function(self)
			row.Enter()
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(entry.label)
			GameTooltip:Show()
		end)
		swatch:SetScript("OnLeave", function()
			GameTooltip:Hide()
			row.Leave()
		end)
		swatch.hex, swatch.label, swatch.ring, swatch.tick = entry[1], entry.label, ring, tick
		swatches[index] = swatch
	end
	return function()
		local hex = Q.db[spec.k] or default
		local name = ""
		for _, swatch in ipairs(swatches) do
			local selected = swatch.hex == hex
			swatch.ring:SetShown(selected)
			swatch.tick:SetShown(selected)
			if selected then
				name = swatch.label
			end
		end
		return name
	end
end

-- Colour cards: two to a line, or one across the whole line (`wide`). Every card puts its palette
-- at the same height, so the colours in each pair line up whatever the notes say.
local CARD_GAP = 8
local CARD_HEIGHT, WIDE_HEIGHT = 138, 100 -- two lines of colours, or one
local PALETTE_TOP, PALETTE_STEP = -62, 36 -- the first line of colours (clear of a two-line note, default dot
-- included), and from one line to the next
local CARD_SWATCH = 24

-- A left-hand card waits for a partner; a group label or the end of the page closes its line.
function CloseCards(page)
	if page.cardWaiting then
		page.cardWaiting = false
		page.y = page.y - CARD_HEIGHT
	end
end

-- Where the next card goes: its left edge, top and width.
local function PlaceCard(page, wide, height)
	local half = (PAGE_WIDTH - CARD_GAP) / 2
	if page.cardWaiting and not wide then
		page.cardWaiting = false
		local top = page.y
		page.y = page.y - height
		return half + CARD_GAP, top, half
	end
	CloseCards(page)
	if page.cardsInGroup then
		page.y = page.y - CARD_GAP
	end
	page.cardsInGroup = true
	local top = page.y
	if wide then
		page.y = page.y - height
		return 0, top, PAGE_WIDTH
	end
	page.cardWaiting = true
	return 0, top, half
end

-- A bordered card that shades the part of the tracker it changes while hovered, like a row.
local function Card(page, wide, height, highlightKey)
	local x, y, width = PlaceCard(page, wide, height)
	local card = CreateFrame("Button", nil, page)
	card.top = -y
	card:SetPoint("TOPLEFT", x, y)
	card:SetSize(width, height)
	Solid(card, "BACKGROUND", C.card, 1):SetAllPoints()
	local edges = Outline(card, C.white, 0.05)
	function card.Enter()
		Recolor(edges, C.accent, 0.4)
		Q.Tracker.SetHighlight(highlightKey)
	end
	function card.Leave()
		if card:IsMouseOver() then
			return
		end
		card.Unlight()
		Q.Tracker.SetHighlight(nil)
	end
	function card.Unlight()
		Recolor(edges, C.white, 0.05)
	end
	card:SetScript("OnEnter", card.Enter)
	card:SetScript("OnLeave", card.Leave)
	return card, width
end

-- spec.switch = { k = a saved switch, on = label, off = label, noteOn = note, noteOff = note } makes a wide card with a
-- two-way choice at the top right. While the switch is on the colour isn't used, so the card shows the difficulty
-- colours in place of the palette (only Quest titles has one: By difficulty / My colour).
local function ColourCard(page, spec)
	local switch = spec.switch
	local wide = switch ~= nil
	local card, width = Card(page, wide, wide and WIDE_HEIGHT or CARD_HEIGHT, spec.hl)
	local title = Text(card, "GameFontHighlight", 14, TEXT)
	title:SetPoint("TOPLEFT", 12, -10)
	title:SetWidth(width - 24) -- a wide card narrows it to clear its switch, below
	title:SetWordWrap(false)
	title:SetText(spec.label)
	-- Two lines at most, so the note never reaches the colours.
	local hint = Text(card, "GameFontHighlightSmall", 11, NOTE)
	hint:SetPoint("TOPLEFT", 12, -28)
	hint:SetWidth(width - 24)
	hint:SetMaxLines(2)
	hint:SetText(spec.note or "")
	card.hint, card.linkRoom, card.linkLines = hint, width - 24, 2
	-- The colour's name at the top right of a half card (the wide card has its switch there).
	local currentName
	if not wide then
		currentName = Text(card, "GameFontHighlightSmall", 11, NOTE)
		currentName:SetPoint("TOPRIGHT", -12, -12)
		currentName:SetJustifyH("RIGHT")
		currentName:SetWordWrap(false)
	end

	-- Everything that belongs to picking a colour, so the switch can hide it in one go.
	local picker = CreateFrame("Frame", nil, card)
	picker:SetAllPoints()
	-- The colours spread across the card, in one line on a wide card and two on a half one.
	local mark = Swatches(picker, card, spec, CARD_SWATCH, function(index, swatch, count)
		local columns = wide and count or math.ceil(count / 2)
		local step = (width - 2 * (12 + RING_OFF) - CARD_SWATCH) / (columns - 1)
		local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
		swatch:SetPoint("TOPLEFT", math.floor(12 + RING_OFF + column * step + 0.5), PALETTE_TOP - line * PALETTE_STEP)
	end)

	local refreshSwitch, scale
	if switch then
		local holder
		holder, refreshSwitch = Segments(card, { { true, switch.on }, { false, switch.off } }, 100, function()
			return Q.db[switch.k] and true or false
		end, function(value)
			Q.db[switch.k] = value
			Changed(switch.k)
		end)
		holder:SetPoint("TOPRIGHT", -12, -10)
		-- The title and note stop short of the switch, however wide its words made it.
		local room = width - 24 - holder:GetWidth() - 16
		title:SetWidth(room)
		hint:SetWidth(room)
		card.linkRoom = room
		-- The difficulty colours, shown for reference while the switch is on (not clickable).
		scale = CreateFrame("Frame", nil, card)
		scale:SetAllPoints()
		local x = 12 + RING_OFF
		for index, entry in ipairs(DIFFICULTIES) do
			local chip = Solid(scale, "ARTWORK", DifficultyColour(index))
			chip:SetSize(14, 14)
			chip:SetPoint("TOPLEFT", x, PALETTE_TOP - 5)
			local name = Text(scale, "GameFontHighlightSmall", 11, NOTE)
			name:SetPoint("LEFT", chip, "RIGHT", 6, 0)
			name:SetText(entry[1])
			x = x + 14 + 6 + math.ceil(name:GetStringWidth()) + 18
		end
	end

	function card:Refresh()
		local name = mark()
		if switch then
			refreshSwitch()
			local on = Q.db[switch.k] and true or false
			picker:SetShown(not on)
			scale:SetShown(on)
			hint:SetText(on and switch.noteOn or switch.noteOff)
		else
			currentName:SetText(name)
			title:SetWidth(width - 24 - math.ceil(currentName:GetStringWidth()) - 8)
		end
	end
	controls[#controls + 1] = card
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
	local cards = {}
	local function Enter()
		Q.Tracker.SetHighlight("qg")
	end
	local function Leave()
		Q.Tracker.SetHighlight(nil)
	end
	for index, info in ipairs(PRESET_CARDS) do
		local card = CreateFrame("Button", nil, holder)
		card:SetSize(width, 84)
		card:SetPoint("TOPLEFT", (index - 1) * (width + 10), 0)
		Solid(card, "BACKGROUND", C.card):SetAllPoints()
		card.edges = Outline(card, C.white, 0.08)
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
		card:SetScript("OnClick", function()
			if Q.PRESETS[info.key] then
				Q.ApplyPreset(info.key)
				O.Refresh()
			end
		end)
		card:SetScript("OnEnter", Enter)
		card:SetScript("OnLeave", Leave)
		card.key = info.key
		cards[index] = card
	end
	page.y = page.y - 84
	local row = { hover = holder, cards = cards }
	function row:Refresh()
		for _, card in ipairs(cards) do
			local selected = Q.db.preset == card.key
			Recolor(card.edges, selected and C.accent or C.white, selected and 0.75 or 0.08)
			if selected then
				card.name:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1)
			else
				card.name:SetTextColor(1, 1, 1, TEXT)
			end
			card:SetAlpha((card.key == "custom" and not selected) and 0.4 or 1)
			card:SetEnabled(card.key ~= "custom")
		end
	end
	controls[#controls + 1] = row
end

-- The quests and items in the samples. The game has their names in the player's language, once it has loaded them.
local SAMPLE_QUESTS = { [600] = "Venture Company Mining", [627] = "Favor for Krazek" }
local SAMPLE_ITEMS = { [2589] = "Linen Cloth", [3917] = "Singing Blue Crystal" }

local function PreviewQuest(id)
	local title = Q.Tracker.QuestName(id)
	return title ~= "" and title or SAMPLE_QUESTS[id]
end

local function PreviewItem(id)
	if C_Item and C_Item.GetItemNameByID then
		local ok, name = pcall(C_Item.GetItemNameByID, id)
		if ok and Q.ReadText(name) then
			return name
		end
	end
	return SAMPLE_ITEMS[id]
end

-- A stand-in for the game world, filling `stage`.
local WORLD = { { 0.13, 0.15, 0.09 }, { 0.33, 0.29, 0.17 } } -- its colours, bottom and top
local function World(stage)
	local world = stage:CreateTexture(nil, "BACKGROUND", nil, -8)
	world:SetAllPoints()
	world:SetColorTexture(1, 1, 1, 1)
	local bottom, top = WORLD[1], WORLD[2]
	if not (CreateColor and pcall(world.SetGradient, world, "VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], 1),
		CreateColor(top[1], top[2], top[3], 1))) then
		world:SetColorTexture(bottom[1], bottom[2], bottom[3], 1)
	end
end

-- A style picker: one card per style, each with a real sample drawn by the tracker's own code on a dark strip, so the
-- choice shows what the tracker will draw (in the player's colours; the Blizzard's original card is the game's own
-- art). `spec[1]` picks the entry below: the style list, the saved style read back as the tracker reads it, the sample,
-- and where they differ from the usual, how many cards stand side by side and how tall the sample's strip is. The row's
-- `k` (or `kFn`) is the setting it saves, `rebuild` and `hl` as for other rows, `turnsOn` a switch that choosing a card
-- also turns on.
local PICTURE_HEIGHT = 78 -- of a background's card
local EDGE_HEIGHT = 52 -- of a text edge's
local PICKERS = {
	-- The Background's pictures, one group of them (`set`) to a row. The card under the mouse moves.
	backgrounds = {
		stage = PICTURE_HEIGHT,
		styles = function(spec)
			local styles = {}
			for _, background in ipairs(Q.BACKGROUNDS) do
				if background.set == spec.set then
					styles[#styles + 1] = background
				end
			end
			return styles
		end,
		current = function()
			return Q.db.backdrop and Q.Background().key or nil -- none while there is no background to show it on
		end,
		sample = function(card, width)
			return Q.Frame.BackgroundSample(card, width - 2, PICTURE_HEIGHT)
		end,
	},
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
	-- The edge of the tracker's words: a quest and a goal in each, over the ground the theme samples stand on, since that
	-- is where an edge counts.
	edges = {
		stage = EDGE_HEIGHT,
		styles = function()
			return Q.TEXT_EDGES
		end,
		current = function()
			return Q.ChosenEdge().key
		end,
		sample = function(card, width)
			local sample = CreateFrame("Frame", nil, card)
			sample:SetSize(width - 2, EDGE_HEIGHT)
			World(sample)
			local function Words(x, y)
				local text = Text(sample, "GameFontHighlight")
				text:SetWordWrap(false)
				text:SetPoint("TOPLEFT", x, y)
				text:SetPoint("RIGHT", -8, 0)
				return text
			end
			local title, goal = Words(11, -9), Words(19, -27)
			function sample:ShowStyle(style)
				local color, words = Q.Color("colorTitle"), Q.Color("colorObjective")
				for _, edge in ipairs(Q.TEXT_EDGES) do
					if edge.key == style then
						Q.Font(title, Q.db.fontSize, edge.flags)
						Q.Font(goal, Q.db.fontSize, edge.flags)
					end
				end
				title:SetText(PreviewQuest(600))
				title:SetTextColor(color.r, color.g, color.b, 1)
				goal:SetText("7/10 " .. PreviewItem(2589))
				goal:SetTextColor(words.r, words.g, words.b, 1)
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
	-- Quest icons: in progress, finished, focused and untracked, side by side.
	poiStyles = {
		styles = function()
			return Q.Tracker.POI_STYLES
		end,
		current = function()
			return Q.Tracker.PoiStyle()
		end,
		sample = function(card)
			local sample = CreateFrame("Frame", nil, card)
			local size, gap = 18, 12
			local states = {
				{},
				{ complete = true },
				{ focused = true },
				{ untracked = true },
			}
			sample:SetSize(#states * size + (#states - 1) * gap, size)
			local arts = {}
			for index in ipairs(states) do
				local slot = CreateFrame("Frame", nil, sample)
				slot:SetSize(size, size)
				slot:SetPoint("LEFT", (index - 1) * (size + gap), 0)
				arts[index] = Q.Tracker.NewPoiArt(slot)
			end
			function sample:ShowStyle(style)
				for index, state in ipairs(states) do
					arts[index]:Draw(style, state, size)
					arts[index]:Show()
				end
			end
			return sample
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
	local styles = picker.styles(spec)
	local columns, gap, strip = picker.columns or 3, 10, picker.stage or 38
	local height = strip + (styles[1].note and 54 or 32)
	local width = (PAGE_WIDTH - gap * (columns - 1)) / columns
	local rows = math.ceil(#styles / columns)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetPoint("TOPLEFT", 0, page.y)
	holder:SetSize(PAGE_WIDTH, rows * height + (rows - 1) * gap)
	local cards = {}
	local row = { hover = holder, cards = cards }
	for index, style in ipairs(styles) do
		local column, line = (index - 1) % columns, math.floor((index - 1) / columns)
		local card = CreateFrame("Button", nil, holder)
		card:SetSize(width, height)
		card:SetPoint("TOPLEFT", column * (width + gap), -line * (height + gap))
		Solid(card, "BACKGROUND", C.card):SetAllPoints()
		card.edges = Outline(card, C.white, 0.08)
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
		card:SetScript("OnClick", function()
			local key = spec.kFn and spec.kFn() or spec.k
			Q.db[key] = style.key
			local switch = spec.turnsOn and not Q.db[spec.turnsOn] and places[spec.turnsOn].spec
			if switch then
				Q.db[switch.k] = true
				if switch.onEnable then
					switch.onEnable()
				end
			end
			Changed(key, spec.rebuild)
		end)
		card:SetScript("OnEnter", function()
			Q.Tracker.SetHighlight(spec.hl)
			if card.preview.Hover then
				card.preview:Hover(true)
			end
			if picker.current() ~= style.key then
				Recolor(card.edges, C.accent, 0.35)
			end
		end)
		card:SetScript("OnLeave", function()
			Q.Tracker.SetHighlight(nil)
			if card.preview.Hover then
				card.preview:Hover(false)
			end
			row:Refresh()
		end)
		card.key, card.top = style.key, line * (height + gap)
		cards[index] = card
	end
	page.y = page.y - holder:GetHeight()
	row.linkTop = (rows == 1 and strip or holder:GetHeight()) / 2 -- on the samples, or between two lines of cards
	-- Hovering the picker while it is greyed out still shades the part of the tracker it would change, where it shows.
	function row.Enter()
		Q.Tracker.SetHighlight(spec.hl)
	end
	function row.Leave()
		Q.Tracker.SetHighlight(nil)
	end
	function row.Unlight()
		for _, card in ipairs(cards) do
			if card.preview.Hover then
				card.preview:Hover(false)
			end
		end
		row:Refresh()
	end
	function row:Refresh()
		local current = picker.current()
		for _, card in ipairs(cards) do
			local selected = current == card.key
			Recolor(card.edges, selected and C.accent or C.white, selected and 0.75 or 0.08)
			if selected then
				card.name:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1)
			else
				card.name:SetTextColor(1, 1, 1, TEXT)
			end
			card.preview:ShowStyle(card.key)
		end
	end
	controls[#controls + 1] = row
end

local function Button(parent, label, primary, onClick)
	local button = CreateFrame("Button", nil, parent)
	local text = Text(button, "GameFontHighlight", 13, primary and 1 or 0.55, primary and C.accent or C.white)
	text:SetPoint("CENTER")
	text:SetText(label)
	button:SetSize(math.max(100, math.ceil(text:GetStringWidth()) + 36), 30)
	local fill = Solid(button, "BACKGROUND", { 0.089, 0.08, 0.072 }, 0.6)
	fill:SetAllPoints()
	local edges = Outline(button, primary and C.accent or C.white, primary and 0.6 or 0.3)
	button:SetScript("OnEnter", function()
		fill:SetColorTexture(0.089, 0.08, 0.072, 0.65)
		Recolor(edges, primary and C.accent or C.white, primary and 0.8 or 0.45)
	end)
	button:SetScript("OnLeave", function()
		fill:SetColorTexture(0.089, 0.08, 0.072, 0.6)
		Recolor(edges, primary and C.accent or C.white, primary and 0.6 or 0.3)
	end)
	button:SetScript("OnClick", onClick)
	return button, text
end

-- Eleven choices are too many for a row of segments. Use the same menu as the tracker, including on gamepad.
local function Language(page, spec)
	local row = Row(page, RowHeight(spec.note))
	Labels(page, row, spec.label, spec.note)
	local button, text = Button(row, "", true, function(owner)
		Q.Frame.OpenMenu(owner, function(_, root)
			O.ZoneLanguageMenu(root, spec)
		end)
	end)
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
	controls[#controls + 1] = row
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
			Q.db[spec.k] = value
			Changed(spec.k)
		end)
	end
	Add("auto")
	for _, locale in ipairs(Q.ZoneLocales) do
		Add(locale)
	end
end

-- A button's action, then the tracker and this window catch up.
local function RunAction(spec)
	spec.run()
	Q.Apply(true)
	O.Refresh()
end

-- A short tinted notice with a small moonlit diamond (under the theme cards): spec.lead in pale blue,
-- then spec.text.
local MOON = { 0.725, 0.812, 0.941 }

local function Notice(page, spec)
	local box = CreateFrame("Frame", nil, page)
	box:SetPoint("TOPLEFT", 0, page.y)
	box:SetWidth(PAGE_WIDTH)
	local fill = box:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	Fade(fill, "HORIZONTAL", MOON, 0.07, 0.02)
	Outline(box, MOON, 0.16)
	local mark = Solid(box, "ARTWORK", MOON, 0.85)
	mark:SetSize(7, 7)
	mark:SetRotation(math.rad(45))
	local line = Text(box, "GameFontHighlight", 12, NOTE)
	line:SetWidth(PAGE_WIDTH - 60)
	line:SetSpacing(2)
	local hex = ("%02x%02x%02x"):format(math.floor(MOON[1] * 255 + 0.5), math.floor(MOON[2] * 255 + 0.5),
		math.floor(MOON[3] * 255 + 0.5))
	line:SetText(("|cff%s%s|r %s"):format(hex, spec.lead, spec.text))
	line:SetPoint("TOPLEFT", 38, -11)
	local height = math.ceil(line:GetStringHeight()) + 22
	mark:SetPoint("CENTER", box, "TOPLEFT", 20, -height / 2)
	box:SetHeight(height)
	page.y = page.y - height - 10
end

------------------------------------------------------------------------------------------------------------------------
-- The theme cards: one per theme (Q.THEMES), each a small tracker drawn in that theme by the tracker's own code
------------------------------------------------------------------------------------------------------------------------
local SAMPLE = { scale = 0.78, edge = 16, pad = 6 }
-- Builds a sample on `stage` (width by height): a stand-in for the game world, and a tracker on it in the tracker's own
-- units, scaled down. sample:Paint() draws it in the theme `key`; for Original that is with the player's own colours.
local function ThemeSample(stage, key, width, height)
	World(stage)
	local sample = CreateFrame("Frame", nil, stage)
	sample:SetScale(SAMPLE.scale)
	sample:SetAllPoints()
	local x0, y0 = SAMPLE.edge, SAMPLE.edge
	local w, h = width / SAMPLE.scale - 2 * SAMPLE.edge, height / SAMPLE.scale - 2 * SAMPLE.edge
	local left, right, headTop = x0 + SAMPLE.pad, x0 + w - SAMPLE.pad, y0 + SAMPLE.pad
	local panel = Q.Frame.PanelSample(sample, x0, y0, w, h)

	-- The words, on a frame above the panel.
	local list = CreateFrame("Frame", nil, sample)
	list:SetAllPoints()
	local function Words(size, x, y, stop)
		local text = Text(list, "GameFontHighlight")
		text:SetWordWrap(false)
		text:SetPoint("TOPLEFT", x, -y)
		text:SetWidth(stop - x)
		text.size = size
		return text
	end
	local function Line(y, thick)
		local line = list:CreateTexture(nil, "ARTWORK")
		line:SetPoint("TOPLEFT", left, -y)
		line:SetSize(right - left, thick)
		return line
	end
	local title = Words(15, left, headTop + 5, right)
	title:SetJustifyH("CENTER")
	local headLine = Line(headTop + 21.4, 6)
	local headArt = list:CreateTexture(nil, "BACKGROUND")
	headArt:SetPoint("TOPLEFT", left - 4, -headTop)
	headArt:SetSize(right - left + 8, 26)
	local zones, y = {}, headTop + 31
	for index, zone in ipairs({ { "zone:33", 2 }, { "zone:10", 4 } }) do
		-- With the names the tracker's own headings have, for T.PaintZone.
		zones[index] = { name = zone[1], qcHere = index == 1, HeaderText = Words(15, left + 18, y, right - 20), y = y,
			line = Line(y, 1), count = Words(10, right - 20, y + 2, right - 2) }
		local arrow = Arrow(list, 10)
		arrow:SetRotation(-math.pi / 2)
		arrow:SetPoint("CENTER", zones[index].HeaderText, "LEFT", -9, 0)
		zones[index].qcChevron = arrow
		zones[index].count:SetJustifyH("RIGHT")
		zones[index].count:SetText(zone[2])
		y = y + (index == 1 and 86 or 0)
	end
	local first = Words(13, left + 28, headTop + 57, right)
	local goal = Words(13, left + 38, headTop + 73, right)
	local dash = Words(13, left + 28, headTop + 73, left + 38)
	dash:SetText("-")
	local second = Words(13, left + 28, headTop + 97, right)
	local bar = Q.NewProgressBar(list)
	bar.sample = key
	bar:SetPoint("TOPLEFT", left + 38, -(headTop + 90))
	bar:SetSize(right - left - 46, 3)
	local icons = {}
	for index, text in ipairs({ first, second }) do
		local slot = CreateFrame("Frame", nil, list)
		slot:SetSize(15, 15)
		slot:SetPoint("CENTER", text, "LEFT", -15, 0)
		icons[index] = Q.Tracker.NewPoiArt(slot)
	end

	local function Tint(text, colour, size)
		if size then
			Q.Font(text, size, Q.TextEdge())
		end
		text:SetTextColor(colour.r, colour.g, colour.b, 1)
	end
	local function Paint()
		local look = Q.Look()
		panel:Paint()
		title:SetText(Q.Text("TRACKER_HEADER_QUESTS", Q.Text("QUESTS_LABEL", "Quests")))
		Tint(title, look and Q.Color("title") or { r = 1, g = 0.82, b = 0 }, 15)
		headLine:SetShown(look ~= nil)
		headLine:SetTexture("Interface\\AddOns\\CleanQuestTracker\\Media\\MoonHeaderLine")
		local hasArt = Q.HasAtlas("UI-QuestTracker-Secondary-Objective-Header")
		headArt:SetShown(not look and hasArt)
		if hasArt then
			headArt:SetAtlas("UI-QuestTracker-Secondary-Objective-Header")
		end
		for _, zone in ipairs(zones) do
			local colour = Q.Tracker.ZoneColor(zone)
			Q.ZoneFont(zone.HeaderText, 15, Q.TextEdge(), GameFontHighlight)
			zone.HeaderText:SetText(Q.ZoneLabel(zone.name))
			Q.Tracker.PaintZone(zone, colour)
			Tint(zone.count, Q.Color("colorCount"), 10)
			zone.line:ClearAllPoints()
			if look then
				local rule = Q.Tracker.THEME_RULE
				zone.line:SetTexture(rule.file)
				zone.line:SetVertexColor(1, 1, 1, zone.qcHere and 1 or rule.shade)
				zone.line:SetPoint("TOPLEFT", left + 2, -(zone.y + 14.5))
				zone.line:SetHeight(rule.height)
			else
				zone.line:SetColorTexture(colour.r, colour.g, colour.b, Q.Tracker.RULE_ALPHA)
				zone.line:SetPoint("TOPLEFT", left + 2, -(zone.y + 18))
			end
		end
		-- A quest in progress (one of fair difficulty, when titles are coloured by it) and one ready to hand in.
		local ordinary = Q.Color("colorTitle")
		if Q.db.difficulty then
			local fair = DifficultyColour(3)
			ordinary = look and Q.Color("difficulty2") or { r = fair[1], g = fair[2], b = fair[3] }
		end
		Tint(first, ordinary, 13)
		first:SetText("[41] " .. PreviewQuest(600))
		Tint(second, Q.CompleteColor(), 13)
		second:SetText("[37] " .. PreviewQuest(627))
		Tint(goal, Q.Color("colorObjective"), 13)
		goal:SetText(Q.Tracker.MarkGoal("7/10 " .. PreviewItem(3917), true))
		Tint(dash, Q.Color("colorObjective"), 13)
		Q.SetBarProgress(bar, "sample", 7, 10, false)
		for index, icon in ipairs(icons) do
			icon:Draw(look and "moon" or Q.Tracker.PoiStyle(), { focused = index == 1, complete = index == 2 }, 15)
			icon:Show()
		end
	end
	function sample:Paint()
		Q.WithTheme(key, Paint)
	end
	return sample
end

local function Themes(page, spec)
	local gap, art, caption = 12, 150, 46
	local width = math.floor((PAGE_WIDTH - gap) / 2)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetPoint("TOPLEFT", 0, page.y)
	local lines = math.ceil(#Q.THEMES / 2)
	holder:SetSize(PAGE_WIDTH, lines * (art + caption) + (lines - 1) * gap)
	local cards = {}
	local function Rims()
		for _, card in ipairs(cards) do
			local selected = Q.ThemeKey() == card.key
			Recolor(card.edges, selected and C.accent or C.white, selected and 0.75 or 0.12)
		end
	end
	for index, info in ipairs(Q.THEMES) do
		local card = CreateFrame("Button", nil, holder)
		card:SetSize(width, art + caption)
		card:SetPoint("TOPLEFT", (index - 1) % 2 * (width + gap), -math.floor((index - 1) / 2) * (art + caption + gap))
		Solid(card, "BACKGROUND", C.card):SetAllPoints()
		card.edges = Outline(card, C.white, 0.12)
		local stage = CreateFrame("Frame", nil, card)
		stage:SetPoint("TOPLEFT", 6, -6)
		stage:SetSize(width - 12, art - 6)
		stage:SetClipsChildren(true)
		card.sample = ThemeSample(stage, info.key, width - 12, art - 6)
		card.name = Text(card, "GameFontHighlight", 14, TEXT)
		card.name:SetPoint("TOPLEFT", stage, "BOTTOMLEFT", 6, -8)
		card.name:SetText(info.name)
		card.note = Text(card, "GameFontHighlightSmall", 11, NOTE)
		card.note:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -3)
		card.note:SetText(info.note)
		-- The chosen card's dot fills in.
		card.ring = Solid(card, "ARTWORK", C.white, 0.3)
		card.ring:SetSize(12, 12)
		card.ring:SetPoint("BOTTOMRIGHT", -14, 17)
		Round(card.ring, card)
		card.hole = Solid(card, "ARTWORK", C.card, 1, 1)
		card.hole:SetSize(10, 10)
		card.hole:SetPoint("CENTER", card.ring)
		Round(card.hole, card)
		card.dot = Solid(card, "ARTWORK", C.accent, 1, 2)
		card.dot:SetSize(6, 6)
		card.dot:SetPoint("CENTER", card.ring)
		Round(card.dot, card)
		card:SetScript("OnClick", function()
			Q.db[spec.k] = info.key
			Changed(spec.k)
		end)
		card:SetScript("OnEnter", function()
			if Q.ThemeKey() ~= info.key then
				Recolor(card.edges, C.white, 0.28)
			end
		end)
		card:SetScript("OnLeave", Rims)
		-- Quest and item names may still be loading when the page is built, so they are read again on showing.
		card:SetScript("OnShow", function()
			card.sample:Paint()
		end)
		card.key, card.top = info.key, math.floor((index - 1) / 2) * (art + caption + gap)
		cards[index] = card
	end
	page.y = page.y - holder:GetHeight()
	local row = { hover = holder, cards = cards, Unlight = Rims }
	function row:Refresh()
		local chosen = Q.ThemeKey()
		Rims()
		for _, card in ipairs(cards) do
			if card:IsVisible() then
				card.sample:Paint()
			end
			local selected = chosen == card.key
			if selected then
				card.name:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1)
				card.ring:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
			else
				card.name:SetTextColor(1, 1, 1, TEXT)
				card.ring:SetColorTexture(1, 1, 1, 0.3)
			end
			card.dot:SetShown(selected)
		end
	end
	controls[#controls + 1] = row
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
-- and `needs` in OptionsPages.lua; a setting the theme decides (Q.ThemeSets) waits for the theme.
local function WaitsFor(spec)
	if Q.ThemeSets(spec.k) then
		return "Set by the theme", "theme"
	end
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
	local needs = spec.needs
	if needs and not needs[3]() then
		return "Needs " .. needs[1], needs[2]()
	end
end

-- Greys a row out while it waits: dimmed, deaf to the mouse, with a link to what it waits for where its note was. A
-- style picker has no note, so its link sits on the cards, clear of their names (`linkTop`); one whose switch is in the
-- same section just says so in a tooltip. Hovering the row still shades the part of the tracker it would change.
local function Gate(row, spec, place)
	local frame, hint = row.hover or row, row.hint
	local blocker = CreateFrame("Frame", nil, frame)
	blocker:SetAllPoints()
	blocker:SetFrameLevel(frame:GetFrameLevel() + 30)
	blocker:EnableMouse(true)
	blocker:Hide()
	local link = Link(blocker, row.linkLines)
	link:SetIgnoreParentAlpha(true)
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
		local words, key = WaitsFor(spec)
		if key == "theme" then
			words = spec.themed or "The theme you're using draws this in its own way. Choose Original to use your own"
		elseif link:IsShown() then
			words = nil
		end
		if words then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(words)
			GameTooltip:Show()
		end
	end)
	blocker:SetScript("OnLeave", function()
		GameTooltip:Hide()
		if row.Leave then
			row.Leave()
		end
	end)
	local refresh = row.Refresh
	function row:Refresh()
		refresh(self)
		local words, key = WaitsFor(spec)
		frame:SetAlpha(words and 0.4 or 1)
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
	card = ColourCard,
	presets = Presets,
	backgrounds = StylePicker,
	badges = StylePicker,
	edges = StylePicker,
	hovers = StylePicker,
	poiStyles = StylePicker,
	markerStyles = StylePicker,
	inset = Inset,
	notice = Notice,
	themes = Themes,
}

-- For the search (OptionsSearch.lua): how things are drawn, a setting's name, and the choices a setting offers, each
-- with a key and a name.
O.Draw = { C = C, NOTE = NOTE, Solid = Solid, Outline = Outline, Recolor = Recolor, Text = Text, Cross = Cross }

function O.NameOf(spec)
	return spec.label or spec.name
end

function O.Choices(spec)
	if spec.options then
		local choices = {}
		for index, option in ipairs(spec.options) do
			choices[index] = { key = option[1], name = option[2] }
		end
		return choices
	end
	local picker = PICKERS[spec[1]]
	return picker and picker.styles(spec) or spec[1] == "presets" and PRESET_CARDS or spec[1] == "themes" and Q.THEMES or {}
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
	lit = jumpedTo or lit
	for index, link in ipairs(links) do
		local on = index == lit
		link.tick:SetShown(on)
		if on then
			link.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1)
		else
			link.label:SetTextColor(1, 1, 1, NOTE)
		end
	end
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

-- Stacks the page buttons down the side column, with the open page's section links (while Show sections is on)
-- between its button and the next.
local function LayoutNav()
	local y = -NAV_TOP
	for index, button in ipairs(navButtons) do
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", 0, y)
		y = y - NAV_STEP
		local links = button.links
		if links then
			local open = Q.db.showSections and index == current
			links.guide:SetShown(open)
			for _, link in ipairs(links) do
				link:SetShown(open)
				if open then
					link:ClearAllPoints()
					link:SetPoint("TOPLEFT", 0, y)
					y = y - LINK_HEIGHT
				end
			end
			if open then
				y = y - 8
			end
		end
	end
end

-- A row under the mouse gets no OnLeave when its page or the window goes: clear its shading and the tracker's.
local function Unlight()
	for _, control in ipairs(controls) do
		if control.Unlight then
			control.Unlight()
		end
	end
	Q.Tracker.SetHighlight(nil)
end

-- What is on each page, without building it: the side column's links and the "Needs" links lead to pages not opened yet.
local function ReadPages()
	for index, info in ipairs(O.PAGES) do
		local list = {}
		sections[index] = list
		for _, group in ipairs(info.groups) do
			if group[1] and group[1] ~= "" then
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

-- Opens a page, building it the first time: all of them at once would hold the game up as the window first opens.
local function ShowPage(index)
	if not pages[index] then
		scroll:SetVerticalScroll(0) -- the samples settle on whole pixels where they are built
		BuildPage(index)
	end
	current = index
	Q.Motion.Stop(SCROLL_TWEEN) -- a jump still easing on the page before
	jumpedTo = nil
	LayoutNav()
	for pageIndex, page in pairs(pages) do -- some may not be built yet
		page:SetShown(pageIndex == index)
	end
	child:SetHeight(pages[index].height)
	scroll:SetVerticalScroll(0)
	UpdateSections()
	pageTitle:SetText(O.PAGES[index].name)
	pageNote:SetText(O.PAGES[index].note or "")
	for buttonIndex, button in ipairs(navButtons) do
		local selected = buttonIndex == index
		button.fill:SetShown(selected)
		button.accent:SetShown(selected)
		if selected then
			button.label:SetTextColor(C.accent[1], C.accent[2], C.accent[3], 1)
		else
			button.label:SetTextColor(1, 1, 1, 0.7)
		end
	end
	Unlight()
	C_Timer.After(0, UpdateThumb)
end

function O.Refresh()
	if not panel then
		return
	end
	for _, control in ipairs(controls) do
		control:Refresh()
	end
end

O.GoToPage = ShowPage

-- A teal light over what the player was taken to, fading after a moment.
local light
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
	light:SetAlpha(1)
	light:Show()
	local turn = {}
	light.turn = turn
	C_Timer.After(LIGHT_HOLD, function()
		if light.turn == turn then
			Q.Motion.Tween(LIGHT_TWEEN, 1, 0, Q.Motion.On() and LIGHT_FADE or 0, function(value)
				light:SetAlpha(value)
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
	if place.page ~= current then
		ShowPage(place.page) -- which builds the row
	end
	local frame, top = place.row.hover or place.row, place.top
	for _, card in ipairs(choice and place.row.cards or {}) do
		if card.key == choice then
			frame, top = card, top + (card.top or 0)
		end
	end
	jumpedTo = place.section
	UpdateSections()
	LightUp(frame)
	JumpTo(top - math.max(30, (scroll:GetHeight() - frame:GetHeight()) / 3)) -- a third of the way down the view
end

function BuildPage(index)
	local page = CreateFrame("Frame", nil, child)
	page:SetPoint("TOPLEFT")
	page:SetSize(PAGE_WIDTH, 10)
	page:Hide() -- until ShowPage: an error on the way must not leave half a page over the others
	page.y = 0
	page.index, page.section = index, 0
	local built = #controls
	for _, group in ipairs(O.PAGES[index].groups) do
		-- group.button: a small button at the right of the group's label line (Reset colours), so it's in view without
		-- scrolling. It stands 6 above the label, which moves down to make room.
		GroupLabel(page, group[1], group[2], group.button and 6, group.also)
		if group.button then
			local spec = group.button
			local button = Button(page, spec.label, false, function()
				RunAction(spec)
			end)
			button:SetHeight(24)
			button:SetPoint("TOPRIGHT", page, "TOPLEFT", PAGE_WIDTH, page.y + 26)
			page.y = page.y - 4
		end
		for _, spec in ipairs(group[3]) do
			if spec[1] ~= "card" then
				CloseCards(page)
			end
			local before, top = #controls, -page.y
			BUILD[spec[1]](page, spec)
			if #controls > before then
				local row, place = controls[#controls], places[spec.k]
				place.row, place.top = row, row.top or top
				if spec.enabledBy or spec.needs or Q.ThemeCanSet(spec.k) then
					Gate(row, spec, place)
				end
			end
		end
	end
	CloseCards(page)
	page.height = -page.y + 12
	page:SetHeight(page.height)
	pages[index] = page
	for control = built + 1, #controls do
		controls[control]:Refresh()
	end
end

-- Indented links to a page's sections, on a faint bronze guide line; the lit one gets a tick on the line.
local function SectionLinks(side, list)
	local links = {}
	for index, section in ipairs(list) do
		local link = CreateFrame("Button", nil, side)
		link:SetSize(SIDE_WIDTH - 1, LINK_HEIGHT)
		Solid(link, "HIGHLIGHT", C.white, 0.04):SetAllPoints()
		link.label = Text(link, "GameFontHighlight", 12, NOTE)
		link.label:SetPoint("LEFT", 34, 0)
		link.label:SetWidth(SIDE_WIDTH - 1 - 34 - 8)
		link.label:SetWordWrap(false)
		link.label:SetText(section.title)
		link.tick = Solid(link, "ARTWORK", C.accent)
		link.tick:SetSize(3, LINK_HEIGHT - 10)
		link.tick:SetPoint("LEFT", 23, 0)
		link.section = section
		link:SetScript("OnClick", function()
			jumpedTo = index
			JumpTo(section.offset)
		end)
		link:Hide()
		links[index] = link
	end
	links.guide = Solid(side, "BORDER", C.accent, 0.18)
	links.guide:SetWidth(1)
	links.guide:SetPoint("TOPLEFT", links[1], "TOPLEFT", 24, -2)
	links.guide:SetPoint("BOTTOMLEFT", links[#links], "BOTTOMLEFT", 24, 2)
	links.guide:Hide()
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
	row:SetScript("OnClick", Flip)
	switch:SetScript("OnClick", Flip)
	function row:Refresh()
		switch:SetOn(Q.db.showSections and true or false)
		LayoutNav()
		UpdateSections()
	end
	-- Refreshed with the settings rows, so Reset to defaults puts it back too.
	controls[#controls + 1] = row
end

local function Create()
	panel = CreateFrame("Frame", "CleanQuestTrackerOptions", UIParent)
	panel:SetSize(WIDTH, HEIGHT)
	panel:SetPoint("CENTER")
	panel:SetFrameStrata("DIALOG")
	panel:SetToplevel(true)
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	Solid(panel, "BACKGROUND", C.window, 0.98):SetAllPoints()
	Outline(panel, C.accent, 0.32, "OVERLAY")
	tinsert(UISpecialFrames, "CleanQuestTrackerOptions")

	-- Teal rim light in the lower corners, as on the Forever window art.
	for _, corner in ipairs({ "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local glow = panel:CreateTexture(nil, "BORDER")
		glow:SetSize(180, 70)
		glow:SetPoint(corner, 1, 1)
		Fade(glow, "VERTICAL", C.teal, 0.12, 0)
	end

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
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		panel:StartMoving()
	end)
	bar:SetScript("OnDragStop", function()
		panel:StopMovingOrSizing()
	end)
	local barRule = Solid(bar, "BORDER", C.accent, 0.28)
	barRule:SetPoint("BOTTOMLEFT")
	barRule:SetPoint("BOTTOMRIGHT")
	barRule:SetHeight(1)
	local rim = bar:CreateTexture(nil, "ARTWORK")
	rim:SetPoint("BOTTOMRIGHT")
	rim:SetPoint("BOTTOMLEFT", bar, "BOTTOM", -80, 0)
	rim:SetHeight(1)
	Fade(rim, "HORIZONTAL", C.teal, 0, 0.75)
	pageTitle = Text(bar, "GameFontHighlight", 19, TEXT)
	pageTitle:SetPoint("LEFT", PAD, 0)
	pageNote = Text(bar, "GameFontHighlightSmall", 11, LABEL)
	pageNote:SetPoint("BOTTOMLEFT", pageTitle, "BOTTOMRIGHT", 12, 2)

	local close = CreateFrame("Button", nil, bar)
	close:SetSize(28, 28)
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

	-- Page area: one scroll frame; each page is a child shown on its own.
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
	-- Each notch glides 44px; notches that come quickly add up. The wheel takes over from a section jump still gliding.
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local from, range = self:GetVerticalScroll(), ScrollRange()
		local base = math.max(0, math.min(range, Q.Motion.Target(SCROLL_TWEEN) or from))
		local target = math.max(0, math.min(range, base - delta * 44))
		jumpedTo = nil
		Q.Motion.Tween(SCROLL_TWEEN, from, target, Q.Motion.SCROLL, function(value)
			self:SetVerticalScroll(value)
			UpdateThumb()
		end)
	end)
	thumb = Solid(panel, "ARTWORK", C.accent, 0.7)
	thumb:SetWidth(3)
	thumb:Hide()

	ReadPages()
	for index, info in ipairs(O.PAGES) do
		local button = CreateFrame("Button", nil, side)
		button:SetSize(SIDE_WIDTH - 1, 34)
		button.fill = button:CreateTexture(nil, "BACKGROUND", nil, 2)
		button.fill:SetAllPoints()
		Fade(button.fill, "HORIZONTAL", C.accent, 0.16, 0)
		button.accent = Solid(button, "ARTWORK", C.accent)
		button.accent:SetPoint("TOPLEFT", 0, -6)
		button.accent:SetPoint("BOTTOMLEFT", 0, 6)
		button.accent:SetWidth(2)
		Solid(button, "HIGHLIGHT", C.white, 0.05):SetAllPoints()
		button.label = Text(button, "GameFontHighlight", 14, 0.7)
		button.label:SetPoint("LEFT", 18, 0)
		button.label:SetText(info.name)
		button:SetScript("OnClick", function()
			ShowPage(index)
		end)
		navButtons[index] = button
		if #sections[index] > 1 then
			button.links = SectionLinks(side, sections[index])
		end
	end
	ShowSectionsSwitch(side)

	-- Footer.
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
		Q.ResetSettings()
		Q.Tracker.Rebuild()
		O.Refresh()
	end)
	reset:SetPoint("LEFT", 16, 0)
	local done = Button(foot, DONE or "Done", true, function()
		panel:Hide()
	end)
	done:SetPoint("RIGHT", -16, 0)

	panel:SetScript("OnShow", O.Refresh)
	panel:SetScript("OnHide", function()
		Q.Motion.Stop(SCROLL_TWEEN)
		O.CloseSearch()
		if light then
			light.turn = nil
			Q.Motion.Stop(LIGHT_TWEEN)
			light:Hide()
		end
		Unlight()
	end)
	-- Names the samples on other pages show: asked for now, so the game has loaded them by the time a page is opened.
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
		Q.ApplyPreset(command)
		O.Refresh()
		Q.Print(("%s layout."):format(command == "compact" and "Compact" or "Comfortable"))
	elseif command == "reset" then
		Q.ResetSettings()
		Q.Tracker.Rebuild()
		Q.Print("All settings reset.")
	elseif command == "help" then
		Q.Print("/cqt opens settings (/sqt and /qc work too). /cqt lock, unlock, compact, comfortable, reset, preview, party, fakeparty 1-4.")
	else
		O.Toggle()
	end
end
