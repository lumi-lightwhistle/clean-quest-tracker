-- Clean Quest Tracker: the search box in the Quests bar.
--
-- A magnifying glass sits right of the zone tools (or first, without zones). Clicking it grows a box out of the icon
-- while the Quests title fades. Typing filters the list (TrackerSearch.lua). Clicking away or Enter keeps the filter
-- and gives the box a quieter resting look; clicking it again carries on typing. Esc, the X, or leaving the box empty
-- clears the search and closes the box. Motion follows the Animations setting.

local _, Q = ...
local F = Q.Frame

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local ICON_SIZE = 18
local EDIT_HEIGHT = 20 -- the text field inside the box (the box itself is as tall as the bar)
local BOX_RIGHT = 68 -- the box stops short of the cog and padlock (and the target button, when on)
local CLOSED_WIDTH = ICON_SIZE + 4
-- The text field's room inside the box: it starts after the glass (4 in, 13 wide, 3 gap) and stops short of the count
-- (24 from the right) and the X (18 wide, 2 in), with room for a count like "12/25".
local EDIT_LEFT, EDIT_RIGHT = 20, 58
local WIDTH_TWEEN = "qc-search-width"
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

local header, box, edit, icon, placeholder, count, clear, noMatch
local lineState -- "typing" or "resting", and whose colour (the theme's or not): how the lit line is painted
local open = false

function F.SearchOpen()
	return open
end

local function Duration()
	return Q.Motion.Duration()
end

local function Solid(parent, layer, color, alpha)
	local texture = parent:CreateTexture(nil, layer)
	texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
	return texture
end

-- Where the box (and the icon under it) starts: after the pin and arrows, or first when zones are off.
local function LeftOffset()
	return (Q.db and Q.db.grouping) and 52 or 6
end

local function FullWidth()
	-- With focus mode's target button in the bar, the box stops one icon sooner.
	return math.max(60, header:GetWidth() - (LeftOffset() - 2) - BOX_RIGHT - F.ExtraRight())
end

local function FadeTitle(alpha)
	local title = header.title
	Q.Motion.Tween(title, title:GetAlpha(), alpha, Duration() * 0.8, function(value)
		title:SetAlpha(value)
	end)
end

local function SetWidth(width, done)
	Q.Motion.Tween(WIDTH_TWEEN, box:GetWidth(), width, Duration(), function(value)
		box:SetWidth(value)
	end, done)
end

-- The dark band behind the whole Quests bar while a search is open: it carries the bar's bronze rule, so the box reads
-- as part of the bar and not a separate widget. FrameBorder.lua draws it, fitted inside the background and border when
-- either shows.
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

-- The box is a well sitting on the bar's rule, with no underline of its own. Typing: the well is at full depth and the
-- lit line is teal. Resting (filter kept, not typing): the well is faded, the line turns bronze and the text
-- turns bronze; the band stays.
local Paint = Q.InDrawnLook(function()
	local focused = edit:HasFocus()
	local text = edit:GetText() or ""
	local accent, typing = Tones()
	icon:SetVertexColor(accent[1], accent[2], accent[3])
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
	edit:SetTextColor(color[1], color[2], color[3])
	placeholder:SetShown(focused and text == "")
	clear:SetShown(text ~= "")
	count:SetShown(text ~= "")
end)

function F.CloseSearch()
	if not open then
		return
	end
	open = false
	edit:SetText("")
	edit:ClearFocus()
	Q.Tracker.SetSearch("")
	FadeTitle(1)
	ShowBand(false)
	SetWidth(CLOSED_WIDTH, function()
		if not open then
			box:Hide()
		end
		F.ShowControls(header:IsMouseOver())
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
	if not box:IsShown() then
		box:SetWidth(CLOSED_WIDTH)
		box:Show()
	end
	F.ShowControls(header:IsMouseOver())
	FadeTitle(0)
	ShowBand(true)
	SetWidth(FullWidth())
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
	-- The box is as tall as the bar, so its bottom edge is the bar's own rule, or the line from edge to edge just under it.
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", header, "TOPLEFT", LeftOffset() - 2, 0)
	box:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", LeftOffset() - 2, -F.ThemeLineDrop())
	-- The text field keeps its full width while the box grows open around it (the box clips it). If it grew with the
	-- box, letters typed straight after the click would scroll the text sideways, and the game doesn't scroll it back,
	-- so "or" could show as "r".
	edit:SetWidth(math.max(1, FullWidth() - EDIT_LEFT - EDIT_RIGHT))
	if open and not Q.Motion.Target(WIDTH_TWEEN) then
		box:SetWidth(FullWidth())
	end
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
	clear = CreateFrame("Button", nil, box)
	clear:SetSize(18, 18)
	clear:SetPoint("RIGHT", -2, 0)
	local hover = Solid(clear, "BACKGROUND", RED, 0.22)
	hover:SetAllPoints()
	hover:Hide()
	local strokes = {}
	for _, angle in ipairs({ 45, -45 }) do
		local stroke = Solid(clear, "ARTWORK", RED, 1)
		stroke:SetSize(13, 2.5)
		stroke:SetPoint("CENTER")
		stroke:SetRotation(math.rad(angle))
		strokes[#strokes + 1] = stroke
	end
	clear:SetScript("OnEnter", function(self)
		hover:Show()
		for _, stroke in ipairs(strokes) do
			stroke:SetColorTexture(1, 0.5, 0.45, 1)
		end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(Q.Text("CLOSE", "Clear search"))
		GameTooltip:Show()
	end)
	clear:SetScript("OnLeave", function()
		hover:Hide()
		for _, stroke in ipairs(strokes) do
			stroke:SetColorTexture(RED[1], RED[2], RED[3], 1)
		end
		GameTooltip:Hide()
		HeaderLeave()
	end)
	clear:SetScript("OnClick", F.CloseSearch)
end

local function CreateEdit()
	edit = CreateFrame("EditBox", nil, box)
	edit:SetPoint("LEFT", EDIT_LEFT, 0) -- its width is set in PlaceSearch
	edit:SetHeight(EDIT_HEIGHT)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(40)
	-- Keep the entire font family for searches in the selected zone language.
	edit:SetFontObject(GameFontHighlight)
	edit:SetTextInsets(0, 0, 0, 0)

	placeholder = edit:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	Q.Font(placeholder, 12)
	placeholder:SetPoint("LEFT")
	placeholder:SetText(Q.Text("SEARCH", "Search quests"))
	placeholder:SetTextColor(1, 1, 1, 0.34)

	count = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	count:SetPoint("RIGHT", -24, 0)
	count:SetTextColor(1, 1, 1, 0.5)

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
	local find = F.HeaderButton(MEDIA .. "Search", function()
		return Q.Text("SEARCH", "Search quests")
	end, F.OpenSearch)
	-- The box takes the icon's place while it's open.
	find.available = function()
		return not open
	end
	header.find = find

	box = CreateFrame("Frame", nil, header)
	header.box = box
	box:SetWidth(CLOSED_WIDTH) -- its height comes from PlaceSearch: as tall as the bar
	box:SetFrameLevel(header:GetFrameLevel() + 5)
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
	-- The band behind the whole bar (FrameBorder.lua), drawn on the header itself so every icon and the box sit above it.
	F.CreateSearchStrip(header)
	icon = box:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(MEDIA .. "Search")
	icon:SetSize(13, 13)
	icon:SetPoint("LEFT", 4, 0)
	icon:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3])
	box:SetScript("OnMouseDown", F.OpenSearch)
	box:SetScript("OnLeave", HeaderLeave)

	CreateEdit()
	CreateClear()
	header:HookScript("OnSizeChanged", F.PlaceSearch)
	F.PlaceSearch()
	Paint()
end
