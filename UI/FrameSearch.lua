-- Clean Quest Tracker: the search box in the Quests bar.
--
-- A magnifying glass sits right of the zone tools (or first, without zones). Clicking it grows a box out of the icon
-- while the Quests title fades. Typing filters the list (TrackerSearch.lua). Clicking away or Enter keeps the filter
-- and gives the box a quieter resting look; clicking it again carries on typing. Esc, the X, or leaving the box empty
-- clears the search and closes the box. Motion follows the Animations setting.
--
-- With something round the tracker (a border, a background, a theme) the box is a well in the bar, right of the zone tools. With nothing
-- round it the box takes the whole bar, in place of the title and its buttons, whatever the title's style (`wide`; FrameSearchBox.lua draws it).

local _, Q = ...
local F = Q.Frame

local MEDIA = Q.MEDIA
local ICON_SIZE = 18
local EDIT_HEIGHT = 20 -- the text field inside the box (the box itself is as tall as the bar)
local BOX_RIGHT = 68 -- the box stops short of the cog and padlock (and the target button, when on)
local CLOSED_WIDTH = ICON_SIZE + 4
-- The text field's room inside the box: it starts after the glass (4 in, 13 wide, 3 gap) and stops short of the count
-- (24 from the right) and the X (18 wide, 2 in), with room for a count like "12/25".
local EDIT_LEFT, EDIT_RIGHT = 20, 58
-- The box that takes the whole bar: how far it goes past the bar's sides, and from its left end the middle of the glass and the text, from
-- its right one the count, the middle of the X, and the text's end. `font`: the text's size; `count`: the count's, as the number of quests in the title.
local WIDE = { past = 1, glass = 16, text = 30.5, countRight = 46, clear = 33.5, textEnd = 86, font = 13.5, count = 11.5 }
local WIDE_COUNT, WIDE_HINT = { 0.929, 0.902, 0.839 }, 0.45
local GROW_TWEEN = "qc-search-grow"
-- Forever palette, as in the settings window.
local ACCENT = { 0.863, 0.655, 0.498 }
local TEAL = { 0.247, 0.663, 0.788 }
local INK = { 0.95, 0.93, 0.88 }

local BAND_TWEEN = "qc-search-band"
local RED = { 0.93, 0.32, 0.29 }

-- The lit line along the bottom of the box. It covers the bar's own rule (and the pixel above it), so the bar keeps a
-- single line.
-- It is brightest across the middle of the box and fades to nothing at both ends, where the plain rule shows through.
-- Each stop is { share of the box's width, opacity }; textures can only blend between two colours, so one piece is
-- drawn between each pair of stops.
local LINE_HEIGHT = 2
local LINE_STOPS = { { 0, 0 }, { 0.14, 0.38 }, { 0.32, 0.9 }, { 0.68, 0.9 }, { 0.86, 0.38 }, { 1, 0 } }
local WELL_REST_ALPHA = 0.42 -- how much of the well stays while a filter is kept and the box isn't being typed in

-- Its X, by whether the box is wide: at rest and under the mouse, and its strokes.
local CROSS = {
	[false] = { rest = RED, over = { 1, 0.5, 0.45 }, long = 13, thick = 2.5 },
	[true] = { rest = { 0.93, 0.76, 0.42 }, over = { 1, 0.42, 0.36 }, long = 10, thick = 1.8 },
}

local header, box, front, edit, icon, placeholder, count, clear, noMatch
local wide -- whether the box takes the whole bar, as it was last painted
local grown = 0 -- how far the box has opened, from 0 to 1
local lineState -- "typing" or "resting", and whose colour (the theme's or not): how the lit line is painted
local open = false

function F.SearchOpen()
	return open
end

-- Whether the box lies over the whole bar, the title's buttons too.
function F.SearchCovers()
	return open and wide or false
end

local function Duration()
	return Q.Motion.Duration()
end

local function Solid(parent, layer, color, alpha, sublevel)
	local texture = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel)
	texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
	return texture
end
F.Solid = Solid

-- Where the box (and the icon under it) starts: after the pin and arrows, or first when zones are off.
local function LeftOffset()
	return (Q.db and Q.db.grouping) and 52 or 6
end

local function FullWidth()
	if wide then
		return header:GetWidth() + 2 * WIDE.past
	end
	-- With focus mode's target button in the bar, the box stops one icon sooner.
	return math.max(60, header:GetWidth() - (LeftOffset() - 2) - BOX_RIGHT - F.ExtraRight())
end

local function FadeTitle(alpha)
	local title = header.title
	Q.Motion.Tween(title, title:GetAlpha(), alpha, Duration() * 0.8, function(value)
		title:SetAlpha(value)
	end)
end

-- Places the box as far open as it is: from just round the glass to its full width. The wide one opens to both sides, and the glass goes with it.
local function PlaceBox()
	local left, width = LeftOffset() - 2, CLOSED_WIDTH
	local full = left
	if wide then
		left, width, full = LeftOffset() + ICON_SIZE / 2 - WIDE.glass, 2 * WIDE.glass, -WIDE.past
	end
	left, width = left + (full - left) * grown, width + (FullWidth() - width) * grown
	-- As tall as the bar, so its bottom edge is the bar's own rule, or the line from edge to edge just under it.
	box:SetPoint("TOPLEFT", header, "TOPLEFT", left, 0)
	box:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", left, -F.ThemeLineDrop())
	box:SetWidth(width)
	if wide then
		box.bar:Fit(width, math.min(1, grown * 3))
	end
end

local function Grow(share, done)
	Q.Motion.Tween(GROW_TWEEN, grown, share, Duration(), function(value)
		grown = value
		PlaceBox()
	end, done)
end

-- The dark band behind the whole Quests bar while a search is open, inside the background and border: the box reads as part of the bar and
-- not a separate widget. FrameBorder.lua draws it. With nothing round the tracker there is none, and the title only steps back for the box.
local function ShowBand(show)
	Q.Motion.Tween(BAND_TWEEN, F.SearchStripAlpha(), show and 1 or 0, Duration(), F.SetSearchStrip)
end

-- The search box's bronze and its typing teal; a theme draws both in its own light (Themes.lua, "rule").
local function Tones()
	if Q.HasThemeColor("rule") then
		local rule = Q.Color("rule")
		local light = { rule.r, rule.g, rule.b }
		return light, light
	end
	return ACCENT, TEAL
end

-- Paints the lit line in one colour: teal while typing, bronze while a filter is kept (a theme has one for both).
local function PaintLine(color)
	for index, piece in ipairs(box.line) do
		Q.Fade(piece, "HORIZONTAL", color, LINE_STOPS[index][2], LINE_STOPS[index + 1][2])
	end
end

-- Sizes the pieces of the lit line to the box as it grows and shrinks. They are chained edge to edge (see CreateSearch),
-- so rounding can never leave a seam or an overlap between them.
local function LayoutLine(width)
	for index, piece in ipairs(box.line) do
		piece:SetWidth(math.max(0.01, (LINE_STOPS[index + 1][1] - LINE_STOPS[index][1]) * width))
	end
end

local function PaintClear()
	local look = CROSS[wide]
	local color = clear.over and look.over or look.rest
	for index, stroke in ipairs(clear.strokes) do
		stroke:SetColorTexture(color[1], color[2], color[3], 1)
		stroke:SetSize(look.long, look.thick)
		clear.shades[index]:SetSize(look.long, look.thick)
		clear.shades[index]:SetShown(wide)
	end
	clear.hover:SetShown(clear.over and not wide or false)
end

-- Dresses the box as the well in the bar, or as the one that takes the whole bar.
local function Dress()
	for _, piece in ipairs(box.well) do
		piece:SetShown(not wide)
	end
	box.bar:SetShown(wide)
	icon:ClearAllPoints()
	edit:ClearAllPoints()
	count:ClearAllPoints()
	clear:ClearAllPoints()
	if wide then
		icon:SetSize(F.TITLE_ART_SIZE, F.TITLE_ART_SIZE)
		icon:SetPoint("CENTER", box, "LEFT", WIDE.glass, 0)
		icon:SetVertexColor(1, 1, 1)
		edit:SetPoint("LEFT", WIDE.text, 0)
		-- A family, for searches in every alphabet; without one the text keeps its size.
		edit:SetFontObject(Q.FontFamily("CleanQuestTrackerSearchFont", GameFontHighlight, WIDE.font, "", "MIDDLE") or GameFontHighlight)
		count:SetFontObject("ObjectiveTrackerHeaderFont")
		count:SetPoint("RIGHT", -WIDE.countRight, 0)
		count:SetTextColor(WIDE_COUNT[1], WIDE_COUNT[2], WIDE_COUNT[3])
		clear:SetPoint("CENTER", box, "RIGHT", -WIDE.clear, 0)
	else
		icon:SetTexture(MEDIA .. "Search")
		icon:SetTexCoord(0, 1, 0, 1)
		icon:SetSize(13, 13)
		icon:SetPoint("LEFT", 4, 0)
		edit:SetPoint("LEFT", EDIT_LEFT, 0)
		-- Keep the entire font family for searches in the selected zone language.
		edit:SetFontObject(GameFontHighlight)
		count:SetFontObject(GameFontDisableSmall)
		count:SetPoint("RIGHT", -24, 0)
		count:SetTextColor(1, 1, 1, 0.5)
		clear:SetPoint("RIGHT", -2, 0)
	end
	count.qcSize = nil -- not the size Q.Font last gave it
	if wide then
		Q.Font(count, WIDE.count)
	end
	Q.Font(placeholder, wide and WIDE.font or 12)
	placeholder:SetTextColor(1, 1, 1, wide and WIDE_HINT or 0.34)
	PaintClear()
end

-- The box is a well sitting on the bar's rule, with no underline of its own. Typing: the well is at full depth and the
-- lit line is teal. Resting (filter kept, not typing): the well is faded, the line turns bronze and the text
-- turns bronze; the band stays. The wide one has its own light, and once kept the text is in the title's colour.
local Paint = Q.InDrawnLook(function()
	local focused = edit:HasFocus()
	local text = edit:GetText() or ""
	placeholder:SetShown(focused and text == "")
	clear:SetShown(text ~= "")
	count:SetShown(text ~= "")
	local whole = F.TitleStyle() ~= nil
	if wide ~= whole then
		wide = whole
		Dress()
		PlaceBox()
	end
	if wide then
		F.DrawTitleIcon(icon, "search", false)
		if open then -- closing, it keeps the light it has
			box.bar:SetTyping(focused)
		end
		local color = Q.Color("colorHead")
		if focused then
			edit:SetTextColor(unpack(INK))
		else
			edit:SetTextColor(color.r, color.g, color.b)
		end
		return
	end
	local accent, typing = Tones()
	icon:SetVertexColor(unpack(accent))
	box.fill:SetAlpha(focused and 1 or WELL_REST_ALPHA)
	for _, edge in ipairs(box.edges) do
		edge:SetColorTexture(accent[1], accent[2], accent[3], 0.16)
		edge:SetAlpha(focused and 1 or WELL_REST_ALPHA)
	end
	local state = (focused and "typing" or "resting") .. Q.ThemeKey()
	if lineState ~= state then
		lineState = state
		PaintLine(focused and typing or accent)
	end
	local color = focused and INK or accent
	edit:SetTextColor(unpack(color))
end)

function F.CloseSearch()
	if not open then
		return
	end
	open = false
	edit:SetText("")
	edit:ClearFocus()
	placeholder:Hide()
	Q.Tracker.SetSearch("")
	FadeTitle(1)
	ShowBand(false)
	Grow(0, function()
		if not open then
			box:Hide()
		end
		F.ShowControls(header:IsMouseOver())
		F.GamepadRefresh() -- the wide box had hidden the bar's icons, and a controller goes by what is shown
	end)
	-- With no quests tracked the frame hides again once the box is gone.
	F.Layout()
end

function F.OpenSearch()
	if open then
		edit:SetFocus()
		return
	end
	open = true
	F.PlaceSearch()
	if grown <= 0 then
		box.bar:Shine(1)
	end
	box:Show()
	F.ShowControls(header:IsMouseOver())
	FadeTitle(0)
	ShowBand(true)
	Grow(1)
	edit:SetFocus()
	Paint()
end

-- Keeps the icon and box beside the zone tools, and the box full width as the frame is resized.
function F.PlaceSearch()
	if not box then
		return
	end
	local find = header.find
	find:ClearAllPoints()
	find:SetPoint("LEFT", LeftOffset(), 0)
	-- The text field keeps its full width while the box grows open around it (the box clips it). If it grew with the
	-- box, letters typed straight after the click would scroll the text sideways, and the game doesn't scroll it back,
	-- so "or" could show as "r".
	edit:SetWidth(math.max(1, FullWidth() - (wide and WIDE.text + WIDE.textEnd or EDIT_LEFT + EDIT_RIGHT)))
	PlaceBox()
end

-- Repaints the box when the theme changes (FrameBorder.lua's F.PaintBackdrop does the band behind it).
F.PaintSearch = Paint

-- "3/9": quests shown out of quests tracked.
function F.SetSearchCount(shown, total)
	if count then
		count:SetFormattedText("%d/%d", shown or 0, total or 0)
	end
end

-- What was typed in a search box, safe to show: a "|" would otherwise start a colour code. Also for the settings window's.
function F.TypedText(field)
	return (Q.Trim(field:GetText()):gsub("||", "|"):gsub("|", "||"))
end

-- The line shown in place of the list when nothing matches. Returns the list height to use.
function F.ShowNoMatch(show, height)
	if not show then
		if noMatch then
			noMatch:Hide()
		end
		return height
	end
	if not noMatch then
		noMatch = F.content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		noMatch:SetJustifyH("LEFT")
		noMatch:SetPoint("TOPLEFT", 26, -8)
		noMatch:SetPoint("RIGHT", F.content, "RIGHT", -8, 0)
	end
	Q.ZoneFont(noMatch, Q.Get("fontSize"), Q.TextEdge(), GameFontHighlight)
	local color = Q.Color("colorObjective")
	noMatch:SetTextColor(color.r, color.g, color.b, 0.8)
	local typed = F.TypedText(edit)
	local message = Q.Text("QUEST_LOG_NO_RESULTS")
	if message then
		noMatch:SetFormattedText("%s \"%s\"", message, typed)
	else
		noMatch:SetFormattedText("No quests match \"%s\"", typed)
	end
	noMatch:Show()
	return 8 + math.ceil(noMatch:GetStringHeight()) + 6
end

-- Settings highlight for the search settings: the box, or the icon when the box is closed.
function F.SearchRegion()
	return open and box or header.find
end

-- A click anywhere else on screen, where inside() is false, ends typing in `field` (the game itself does so only for a
-- plain left click). Call it once, after the field's own focus scripts are set. Also for the settings window's
-- search box.
function F.EndTypingOutside(field, inside)
	local watch = CreateFrame("Frame")
	watch:SetScript("OnEvent", function()
		if field:HasFocus() and not inside() then
			field:ClearFocus()
		end
	end)
	field:HookScript("OnEditFocusGained", function()
		pcall(watch.RegisterEvent, watch, "GLOBAL_MOUSE_DOWN")
	end)
	field:HookScript("OnEditFocusLost", function()
		pcall(watch.UnregisterEvent, watch, "GLOBAL_MOUSE_DOWN")
	end)
end

-- The box, its text and its X take the mouse from the header, so leaving any of them runs the header's own check:
-- once the mouse is off the Quests bar, its icons fade out again.
local function HeaderLeave()
	if not header:IsMouseOver() then
		F.ShowControls(false)
	end
end

local function CreateClear()
	clear = CreateFrame("Button", nil, front)
	clear:SetSize(18, 18)
	clear.hover = Solid(clear, "BACKGROUND", RED, 0.22)
	clear.hover:SetAllPoints()
	clear.strokes, clear.shades = {}, {}
	for index, angle in ipairs({ 45, -45 }) do
		local stroke, shade = Solid(clear, "ARTWORK", RED, 1, 1), Solid(clear, "ARTWORK", { 0, 0, 0 }, 0.55)
		stroke:SetPoint("CENTER")
		shade:SetPoint("CENTER", 0.6, -0.8)
		stroke:SetRotation(math.rad(angle))
		shade:SetRotation(math.rad(angle))
		clear.strokes[index], clear.shades[index] = stroke, shade
	end
	clear:SetScript("OnEnter", function(self)
		self.over = true
		PaintClear()
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(Q.Text("CLOSE", "Clear search"))
		GameTooltip:Show()
	end)
	clear:SetScript("OnLeave", function(self)
		self.over = false
		PaintClear()
		GameTooltip:Hide()
		HeaderLeave()
	end)
	clear:SetScript("OnClick", F.CloseSearch)
end

local function CreateEdit()
	edit = CreateFrame("EditBox", nil, front)
	edit:SetHeight(EDIT_HEIGHT) -- its place and font: Dress; its width: PlaceSearch
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(40)
	edit:SetFontObject(GameFontHighlight)
	edit:SetTextInsets(0, 0, 0, 0)

	placeholder = edit:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	placeholder:SetPoint("LEFT")
	placeholder:SetText(Q.Text("SEARCH", "Search quests"))

	count = front:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")

	edit:SetScript("OnTextChanged", function()
		Paint()
		Q.Debounce("qc-search", 0.05, function()
			if open then
				Q.Tracker.SetSearch(edit:GetText())
			end
		end)
	end)
	edit:SetScript("OnLeave", HeaderLeave)
	edit:SetScript("OnEscapePressed", F.CloseSearch)
	edit:SetScript("OnEnterPressed", edit.ClearFocus)
	edit:SetScript("OnEditFocusGained", function()
		-- Clicked while the box was still shrinking shut: open it again rather than type into a closing box.
		if not open then
			F.OpenSearch()
		end
		Paint()
	end)
	edit:SetScript("OnEditFocusLost", function()
		if Q.Trim(edit:GetText()) == "" then
			F.CloseSearch()
		elseif open then
			Paint()
		end
	end)
	F.EndTypingOutside(edit, function()
		return box:IsMouseOver()
	end)
end

function F.CreateSearch(parent)
	header = parent
	local find = F.HeaderButton("search", function()
		return Q.Text("SEARCH", "Search quests")
	end, F.OpenSearch)
	-- The box takes the icon's place while it's open.
	find.available = function()
		return not open
	end
	header.find = find

	box = CreateFrame("Frame", nil, header)
	header.box = box
	box:SetFrameLevel(header:GetFrameLevel() + 5)
	header.minimize:SetFrameLevel(header:GetFrameLevel() + 11) -- it folds the list from in the wide one too
	box:SetClipsChildren(true)
	box:EnableMouse(true)
	box:Hide()
	-- The well: darker toward the top, ending just above the bar's rule, with a faint edge down each side.
	box.fill = box:CreateTexture(nil, "BACKGROUND")
	box.fill:SetPoint("TOPLEFT")
	box.fill:SetPoint("BOTTOMRIGHT", 0, LINE_HEIGHT)
	Q.Fade(box.fill, "VERTICAL", { 0, 0, 0 }, 0.3, 0.58)
	box.edges = {}
	for _, side in ipairs({ "LEFT", "RIGHT" }) do
		local edge = Solid(box, "BACKGROUND", ACCENT, 0.16)
		edge:SetDrawLayer("BACKGROUND", 1) -- above the well
		edge:SetPoint("TOP" .. side)
		edge:SetPoint("BOTTOM" .. side, 0, LINE_HEIGHT)
		edge:SetWidth(1)
		box.edges[#box.edges + 1] = edge
	end
	-- The lit line on the bar's rule (see LINE_STOPS): one piece after another from the left, painted by Paint (bronze
	-- until the box is typed in).
	box.line = {}
	for index = 1, #LINE_STOPS - 1 do
		local piece = box:CreateTexture(nil, "ARTWORK")
		piece:SetHeight(LINE_HEIGHT)
		if index == 1 then
			piece:SetPoint("BOTTOMLEFT")
		else
			piece:SetPoint("BOTTOMLEFT", box.line[index - 1], "BOTTOMRIGHT")
		end
		box.line[index] = piece
	end
	box:SetScript("OnSizeChanged", function(_, width)
		LayoutLine(width)
	end)
	LayoutLine(CLOSED_WIDTH)
	box.well = { box.fill, unpack(box.edges) }
	for _, piece in ipairs(box.line) do
		box.well[#box.well + 1] = piece
	end
	box.bar = F.NewSearchBox(box)
	-- The band behind the whole bar (FrameBorder.lua), drawn on the header itself so every icon and the box sit above it.
	F.CreateSearchStrip(header)
	front = CreateFrame("Frame", nil, box) -- what is in the box, over what it is drawn with
	front:SetAllPoints()
	front:SetFrameLevel(box:GetFrameLevel() + 3)
	icon = front:CreateTexture(nil, "ARTWORK")
	box:SetScript("OnMouseDown", function(_, button)
		if not (wide and button == "RightButton") then
			F.OpenSearch()
		end
	end)
	box:SetScript("OnLeave", HeaderLeave)

	CreateEdit()
	CreateClear()
	-- Over the whole bar it takes the bar's right-clicks, so it opens its menu.
	for _, part in ipairs({ box, edit }) do
		part:HookScript("OnMouseUp", function(_, button)
			if wide and button == "RightButton" then
				F.OpenHeaderMenu(header)
			end
		end)
	end
	header:HookScript("OnSizeChanged", F.PlaceSearch)
	Paint()
	F.PlaceSearch()
end
