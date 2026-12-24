-- Clean Quest Tracker: finding a setting. A box at the top of the settings window's side column; typing in it drops down
-- a list of the settings that fit, page by page. Choosing one opens its page and lights it there (O.GoTo).
--
-- What can be found is read from O.PAGES (OptionsPages.lua): pages, settings, and the single cards and buttons of a
-- setting ("Milky Way", "Segmented"). A section's name finds the settings in it. A new setting is found without anything
-- to do here; give it `words` there for what people may call it.

local _, Q = ...
local O = Q.Options
local D = O.Draw
local C = D.C

------------------------------------------------------------------------------------------------------------------------
-- What can be found
------------------------------------------------------------------------------------------------------------------------
local Lower = Q.Tracker.Lower

local function Words(text)
	local words = {}
	for word in Lower(text):gmatch("[%w\128-\255]+") do
		words[#words + 1] = word
	end
	return words
end

-- Of entries that fit equally well: the setting itself first, then a thing's colour, then the page, then one of a
-- setting's choices.
local BEHIND = { setting = 0, colour = 1, page = 3, choice = 12 }
local INSIDE = 25 -- how well a choice fits the name of its setting; not enough by itself, or it would bring them all

local entries

-- `path` is where it is, from the page down; `under` the part of it that also finds the entry. A page's name doesn't
-- find everything on the page, but a section's does, and a setting's name finds its choices. One with a `theme` is only
-- found while that is on, since it isn't on its page without it.
local function Entry(kind, label, path, under, page, more)
	local entry = more or {}
	entry.kind, entry.label, entry.path, entry.page, entry.order = kind, label, path, page, #entries + 1
	entry.low, entry.names, entry.under = Lower(label), Words(label), Words(under or "")
	entry.others, entry.note = Words(entry.others or ""), Words(entry.note or "")
	entries[#entries + 1] = entry
end

local function ReadPages()
	entries = {}
	for page, info in ipairs(O.PAGES) do
		Entry("page", info.name, {}, nil, page)
		entries[#entries].names = Words(info.name .. " " .. (info.words or "")) -- as good as its name
		for _, group in ipairs(info.groups) do
			local title = group[1]
			for _, spec in ipairs(group[3]) do
				if spec.k then -- the others are only words
					local name = O.NameOf(spec)
					local path = { info.name }
					if title ~= "" and title ~= name and title ~= info.name then
						path[2] = title
					end
					local others = (spec.words or "") .. (spec.colour and " colour color hex tint" or "")
					Entry("setting", name, path, path[2], page, { spec = spec, others = others, note = spec.note })
					for _, choice in ipairs(O.Choices(spec)) do
						local inside = { path[1], path[2] or name, path[2] and name }
						-- The backgrounds that move are the plain tracker's (Q.BACKGROUND_SETS).
						local theme = choice.theme or spec.k == "background" and Q.FindBackground(choice.key).layers and "original" or nil
						Entry("choice", choice.name, inside, name, page, { spec = spec, choice = choice.key, theme = theme })
					end
				end
			end
		end
	end
end

local function Starts(words, typed)
	for _, word in ipairs(words) do
		if word:sub(1, #typed) == typed then
			return true
		end
	end
	return false
end

-- Whether `word` is `typed` with a slip or two in it: a letter wrong, missing, extra, or two swapped ("boarder",
-- "opactiy").
local function Slip(typed, word)
	local most = #typed > 6 and 2 or 1
	if #word < 4 or math.abs(#typed - #word) > most then
		return false
	end
	local before, last = nil, {}
	for column = 0, #word do
		last[column] = column
	end
	for line = 1, #typed do
		local now = { [0] = line }
		local letter = typed:byte(line)
		for column = 1, #word do
			local same = letter == word:byte(column)
			now[column] = math.min(last[column] + 1, now[column - 1] + 1, last[column - 1] + (same and 0 or 1))
			if before and column > 1 and letter == word:byte(column - 1) and typed:byte(line - 1) == word:byte(column) then
				now[column] = math.min(now[column], before[column - 2] + 1)
			end
		end
		before, last = last, now
	end
	return last[#word] <= most
end

local function AnySlip(typed, words)
	for _, word in ipairs(words) do
		if Slip(typed, word) then
			return true
		end
	end
	return false
end

-- How well one typed word fits an entry; nil when it doesn't.
local function Score(entry, typed, loose)
	if Starts(entry.names, typed) then
		return 100
	elseif #typed > 2 and entry.low:find(typed, 1, true) then
		return 60
	elseif Starts(entry.under, typed) then
		return entry.kind == "choice" and INSIDE or 45
	elseif Starts(entry.others, typed) then
		return 40
	elseif #typed > 3 and Starts(entry.note, typed) then
		return 15
	elseif loose and #typed > 3 and (AnySlip(typed, entry.names) or AnySlip(typed, entry.others)) then
		return 10
	end
end

local function Fitting(typed, whole, loose)
	local found, scores = {}, {}
	for _, entry in ipairs(entries) do
		local sum, named = -BEHIND[entry.kind == "setting" and entry.spec.colour and "colour" or entry.kind], false
		local there = not entry.theme or entry.theme == Q.ThemeKey()
		for _, word in ipairs(typed) do
			local score = there and Score(entry, word, loose)
			if not score then
				sum = nil
				break
			end
			sum = sum + score
			named = named or score ~= INSIDE
		end
		if sum and named then
			-- What was typed is all of the name, starts it, or stands in it as typed. Not for the cards and buttons: "icon"
			-- and "dark" are two of them, and people mean the settings.
			local at = entry.kind ~= "choice" and entry.low:find(whole, 1, true)
			if at then
				sum = sum + (entry.low == whole and 60 or at == 1 and 30 or #typed > 1 and 15 or 0)
			end
			scores[entry] = sum
			found[#found + 1] = entry
		end
	end
	table.sort(found, function(a, b)
		if scores[a] ~= scores[b] then
			return scores[a] > scores[b]
		end
		return a.order < b.order
	end)
	return found
end

-- The entries that fit what was typed (every word of it), best first, and the words. Slips count only when nothing
-- fits as typed.
function O.FindSettings(text)
	if not entries then
		ReadPages()
	end
	local typed, whole = Words(text), Lower(Q.Trim(text))
	if #typed == 0 then
		return {}, typed
	end
	local found = Fitting(typed, whole, false)
	return #found > 0 and found or Fitting(typed, whole, true), typed
end

-- The text with the letters that were typed in bronze.
local MARK = Q.Tracker.Hex({ r = C.accent[1], g = C.accent[2], b = C.accent[3] })
local function Marked(text, typed)
	local low, on = Lower(text), {}
	for _, word in ipairs(typed) do
		local from, to = low:find(word, 1, true)
		while from do
			for index = from, to do
				on[index] = true
			end
			from, to = low:find(word, from + 1, true)
		end
	end
	local out, start = {}, 1
	for index = 2, #text + 1 do
		if index > #text or on[index] ~= on[start] then
			local piece = text:sub(start, index - 1)
			out[#out + 1] = on[start] and MARK .. piece .. "|r" or piece
			start = index
		end
	end
	return table.concat(out)
end
O.MarkTyped = Marked

------------------------------------------------------------------------------------------------------------------------
-- The box and its list. The list is set out like the side column it drops from: a page's name once, on the line of the
-- magnifying glass, and what was found on it under the typed words, with its section at the right.
------------------------------------------------------------------------------------------------------------------------
local LIST_WIDTH, MOST_HEIGHT = 330, 330
local ROW_HEIGHT, HEAD_HEIGHT, PAD = 25, 24, 4
local PAGE_LEFT, NAME_LEFT, RIGHT = 6, 22, 14 -- from the box's left edge; the side column's names and sections line up
local FADE_HEIGHT = 34
local NOTCH = 2 * ROW_HEIGHT -- how far one step of the wheel goes
local GLIDE = "qc-find-scroll"
local FILL = { 0.063, 0.051, 0.043 }

local box, edit, clear, placeholder, list, scroll, content, nothing, thumb, above, below
local rows, lines = {}, {} -- the list's rows, and what each shows: see Arrange
local typed = {}
local picked = 1 -- the line Enter opens
local view, range = 0, 0 -- how much of the list shows, and how far it scrolls
local restX, restY -- where the mouse was when a key was last pressed

function O.CloseSearch()
	edit:SetText("")
	edit:ClearFocus()
	list:Hide()
end

local function Open(line)
	O.CloseSearch()
	local entry = line.entry
	if entry and entry.spec then
		O.GoTo(entry.spec.k, entry.choice)
	else
		O.GoToPage(line.page)
	end
end

-- What was found, line by line: each page once, those with the best results first, then its results. A page's own line
-- can be clicked like any other, but the keys only stop there when the page itself was found (`entry`). Returns the
-- lines, which of them is the best result, and the height of them all.
local function Arrange(found)
	local pages, byPage, out, best = {}, {}, {}, 1
	for _, entry in ipairs(found) do
		local page = byPage[entry.page]
		if not page then
			page = { head = true, page = entry.page }
			byPage[entry.page] = page
			pages[#pages + 1] = page
		end
		if entry.kind == "page" then
			page.entry = entry
		else
			page[#page + 1] = entry
		end
	end
	local y = PAD
	local function Add(line)
		line.y, line.height = y, line.head and HEAD_HEIGHT or ROW_HEIGHT
		y = y + line.height
		out[#out + 1] = line
		if line.entry and line.entry == found[1] then
			best = #out
		end
	end
	for index, page in ipairs(pages) do
		y = y + (index > 1 and PAD or 0)
		Add(page)
		for _, entry in ipairs(page) do
			Add({ page = entry.page, entry = entry })
		end
	end
	return out, best, y + PAD
end
O.ArrangeFound = Arrange -- for the offline tests

local function PaintPick()
	for index, row in ipairs(rows) do
		local on = index == picked
		row.fill:SetShown(on)
		row.edge:SetShown(on)
		row.section:SetAlpha(on and 0.85 or 0.42)
	end
end

-- Puts the list `offset` down. Where it goes on, its rows fade out at that edge; the fade itself goes near the end.
local function Place(offset)
	scroll:SetVerticalScroll(offset)
	above:SetAlpha(math.min(1, offset / FADE_HEIGHT))
	below:SetAlpha(math.min(1, (range - offset) / FADE_HEIGHT))
	thumb:SetShown(range > 0)
	if range > 0 then
		local track = view - 2 * PAD
		local size = math.max(24, track * view / (view + range))
		thumb:SetHeight(size)
		thumb:ClearAllPoints()
		thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -3, -PAD - (track - size) * offset / range)
	end
end

local function GlideTo(offset)
	Q.Motion.Tween(GLIDE, scroll:GetVerticalScroll(), math.max(0, math.min(range, offset)), Q.Motion.SCROLL, Place)
end

-- A press on the list that chose nothing (let go beside the row) goes back to typing: see OnEditFocusLost below.
local function TypeOn()
	if list:IsShown() then
		edit:SetFocus()
	end
end

-- One line of the list.
local function CreateRow(index)
	local row = CreateFrame("Button", nil, content)
	row.fill = D.Solid(row, "BACKGROUND", C.accent, 0.14)
	row.fill:SetAllPoints()
	row.edge = D.Solid(row, "BORDER", C.accent)
	row.edge:SetPoint("TOPLEFT")
	row.edge:SetPoint("BOTTOMLEFT")
	row.edge:SetWidth(2)
	row.rule = D.Solid(row, "BORDER", C.white, 0.07) -- between one page and the next
	row.rule:SetPoint("TOPLEFT", 0, PAD / 2)
	row.rule:SetPoint("TOPRIGHT", 0, PAD / 2)
	row.rule:SetHeight(1)
	row.label = D.Text(row, "GameFontHighlight", 13)
	row.label:SetWordWrap(false)
	row.section = D.Text(row, "GameFontHighlightSmall", 11)
	row.section:SetPoint("RIGHT", -RIGHT, 0)
	row.section:SetWordWrap(false)
	row.section:SetJustifyH("RIGHT")
	row:SetScript("OnEnter", function()
		-- Rows also come under a mouse that lies still, as the list opens or the keys move it: that is no choice.
		local x, y = GetCursorPosition()
		if x ~= restX or y ~= restY then
			picked = index
			PaintPick()
		end
	end)
	row:SetScript("OnClick", function()
		Open(lines[index])
	end)
	row:SetScript("OnMouseUp", TypeOn)
	return row
end

local function FillRow(row, line, first)
	local entry, head = line.entry, line.head
	row:SetPoint("TOPLEFT", 0, -line.y)
	row:SetSize(content:GetWidth(), line.height)
	row.rule:SetShown(head and not first)
	local name = entry and Marked(entry.label, typed) or O.PAGES[line.page].name
	Q.Font(row.label, head and 11 or 13)
	local color = head and C.accent or C.white
	row.label:SetTextColor(color[1], color[2], color[3], 0.95)
	row.label:SetPoint("LEFT", head and PAGE_LEFT or NAME_LEFT, 0)
	row.label:SetWidth(0) -- its own width, to measure it
	row.label:SetText(name)
	local room = content:GetWidth() - (head and PAGE_LEFT or NAME_LEFT) - RIGHT
	local width = math.min(room, math.ceil(row.label:GetStringWidth()) + 1)
	row.label:SetWidth(width)
	-- Where on the page: the last step of the way there.
	local where = not head and #entry.path > 1 and entry.path[#entry.path] or ""
	room = room - width - 12
	row.section:SetText(room > 40 and where or "") -- a long name leaves no room for it
	row.section:SetWidth(math.max(1, room))
end

-- Up and Down move the pick, round from one end to the other, keeping it clear of the faded edges.
local function MovePick(step)
	if #lines == 0 or not list:IsShown() then
		return
	end
	restX, restY = GetCursorPosition()
	repeat
		picked = (picked - 1 + step) % #lines + 1
	until lines[picked].entry
	PaintPick()
	local line, at = lines[picked], Q.Motion.Target(GLIDE) or scroll:GetVerticalScroll()
	GlideTo(math.max(line.y + line.height + FADE_HEIGHT - view, math.min(at, line.y - FADE_HEIGHT)))
end

local function Update()
	local text = edit:GetText() or ""
	placeholder:SetShown(text == "")
	clear:SetShown(text ~= "")
	if Q.Trim(text) == "" then
		list:Hide()
		return
	end
	restX, restY = GetCursorPosition()
	local found
	found, typed = O.FindSettings(text)
	local height
	lines, picked, height = Arrange(found)
	for index, line in ipairs(lines) do
		rows[index] = rows[index] or CreateRow(index)
		FillRow(rows[index], line, index == 1)
		rows[index]:Show()
	end
	for index = #lines + 1, #rows do
		rows[index]:Hide()
	end
	PaintPick()
	nothing:SetShown(#lines == 0)
	if #lines == 0 then
		nothing:SetText(('Nothing called "%s"'):format(Q.Frame.TypedText(edit)))
		height = HEAD_HEIGHT + 2 * PAD
	end
	view = math.min(MOST_HEIGHT, height)
	range = height - view
	content:SetHeight(height)
	list:SetHeight(view + 2)
	Q.Motion.Stop(GLIDE)
	Place(0)
	list:Show()
end

-- The edge where the list goes on: its rows fade into the background. A frame of its own, since a gradient's alpha is
-- its colours'.
local function Edge(parent, side, fromAlpha, toAlpha)
	local edge = CreateFrame("Frame", nil, parent)
	edge:SetPoint(side .. "LEFT")
	edge:SetPoint(side .. "RIGHT", -7, 0) -- clear of the thumb
	edge:SetHeight(FADE_HEIGHT)
	local fade = edge:CreateTexture(nil, "OVERLAY")
	fade:SetAllPoints()
	Q.Fade(fade, "VERTICAL", FILL, fromAlpha, toAlpha)
	return edge
end

local function CreateList(panel)
	list = CreateFrame("Frame", nil, panel)
	list:SetFrameStrata("FULLSCREEN_DIALOG") -- over everything on the page
	list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -4)
	list:SetWidth(LIST_WIDTH)
	list:EnableMouse(true)
	list:SetScript("OnMouseUp", TypeOn)
	D.Solid(list, "BACKGROUND", FILL):SetAllPoints()
	D.Outline(list, C.accent, 0.45)
	scroll = CreateFrame("ScrollFrame", nil, list)
	scroll:SetPoint("TOPLEFT", 1, -1)
	scroll:SetPoint("BOTTOMRIGHT", -1, 1)
	scroll:SetClipsChildren(true)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(LIST_WIDTH - 2, 10)
	scroll:SetScrollChild(content)
	-- Notches that come quickly add up, as on the pages.
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(_, delta)
		restX = nil -- the rows gliding past the mouse are picked
		GlideTo((Q.Motion.Target(GLIDE) or scroll:GetVerticalScroll()) - delta * NOTCH)
	end)
	local cover = CreateFrame("Frame", nil, list)
	cover:SetAllPoints(scroll)
	cover:SetFrameLevel(scroll:GetFrameLevel() + 20)
	above, below = Edge(cover, "TOP", 0, 1), Edge(cover, "BOTTOM", 1, 0)
	thumb = D.Solid(cover, "ARTWORK", C.accent, 0.7)
	thumb:SetWidth(3)
	nothing = D.Text(cover, "GameFontHighlight", 12, D.NOTE)
	nothing:SetPoint("LEFT", NAME_LEFT, 0)
	nothing:SetPoint("RIGHT", -RIGHT, 0)
	nothing:SetWordWrap(false)
	-- Pressing the mouse button takes the cursor out of the box before the click reaches a row (the game does this for
	-- every text box), so the list waits for the click, and goes with one anywhere else.
	list:SetScript("OnShow", function()
		pcall(list.RegisterEvent, list, "GLOBAL_MOUSE_DOWN")
	end)
	list:SetScript("OnHide", function()
		pcall(list.UnregisterEvent, list, "GLOBAL_MOUSE_DOWN")
		Q.Motion.Stop(GLIDE)
	end)
	list:SetScript("OnEvent", function()
		if not list:IsMouseOver() and not box:IsMouseOver() then
			list:Hide()
		end
	end)
	list:Hide()
end

-- Builds the box on `side`, the list on `panel` (it drops over the page). The caller places and sizes the box.
function O.CreateSearch(panel, side)
	box = CreateFrame("Frame", nil, side)
	D.Solid(box, "BACKGROUND", C.black, 0.45, 2):SetAllPoints()
	local edges = D.Outline(box, C.accent, 0.32)
	local glass = box:CreateTexture(nil, "ARTWORK")
	glass:SetTexture("Interface\\AddOns\\CleanQuestTracker\\Media\\Search")
	glass:SetSize(12, 12)
	glass:SetPoint("LEFT", PAGE_LEFT, 0)
	glass:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])

	-- The whole box takes the click, the magnifying glass and the edges too.
	edit = CreateFrame("EditBox", nil, box)
	edit:SetAllPoints()
	edit:SetTextInsets(NAME_LEFT, 26, 0, 0)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(40)
	edit:SetFontObject(GameFontHighlight)
	Q.Font(edit, 13)
	placeholder = D.Text(edit, "GameFontHighlight", 13, 0.5)
	placeholder:SetPoint("LEFT", NAME_LEFT, 0)
	placeholder:SetText(Q.Text("SEARCH", "Search settings"))

	clear = CreateFrame("Button", nil, edit)
	clear:SetSize(24, 24)
	clear:SetPoint("RIGHT", -2, 0)
	local strokes = D.Cross(clear, 9, 0.7)
	clear:SetScript("OnClick", function()
		edit:SetText("")
		edit:SetFocus()
	end)

	local function Light()
		if edit:HasFocus() then
			D.Recolor(edges, C.teal, 1)
		else
			D.Recolor(edges, C.accent, box:IsMouseOver() and 0.6 or 0.32)
		end
	end
	for _, part in ipairs({ edit, clear }) do
		part:SetScript("OnEnter", function()
			Light()
			D.Recolor(strokes, C.white, part == clear and 1 or 0.7)
		end)
		part:SetScript("OnLeave", function()
			Light()
			D.Recolor(strokes, C.white, 0.7)
		end)
	end
	CreateList(panel)

	edit:SetScript("OnTextChanged", Update)
	edit:SetScript("OnEditFocusGained", function()
		Light()
		if not list:IsShown() then
			Update()
		end
	end)
	edit:SetScript("OnEditFocusLost", function()
		Light()
		if not list:IsMouseOver() then
			list:Hide()
		end
	end)
	edit:SetScript("OnKeyDown", function(_, key)
		if key == "UP" then
			MovePick(-1)
		elseif key == "DOWN" then
			MovePick(1)
		end
	end)
	edit:SetScript("OnEnterPressed", function()
		if list:IsShown() and lines[picked] then
			Open(lines[picked])
		end
	end)
	-- The first Esc clears the box, the next leaves it; only then does Esc reach the window and close it.
	edit:SetScript("OnEscapePressed", function()
		if edit:GetText() ~= "" then
			edit:SetText("")
		else
			edit:ClearFocus()
			list:Hide()
		end
	end)
	Q.Frame.EndTypingOutside(edit, function()
		return box:IsMouseOver() or (list:IsShown() and list:IsMouseOver())
	end)
	clear:Hide()
	return box
end
