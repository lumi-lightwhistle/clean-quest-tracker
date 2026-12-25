-- Clean Quest Tracker: finding a setting. The box at the top of the settings window's list; while there is something in it, the right side
-- has the settings that fit, under the names of their pages and ready to be changed (O.NewFoundPage in OptionsRows.lua).
--
-- What can be found is read from O.PAGES and O.SETTINGS (OptionsPages.lua): a setting is found by its name, the page and heading it is
-- under, its choices ("Silver"), and its `words`. A new one is found without anything to do here.

local _, Q = ...
local O = Q.Options
local D, M = O.Draw, O.Motion
local C = D.C

------------------------------------------------------------------------------------------------------------------------
-- What can be found
------------------------------------------------------------------------------------------------------------------------
local Lower = Q.Tracker.Lower

local function Words(...)
	local words = {}
	for index = 1, select("#", ...) do
		for word in Lower(select(index, ...)):gmatch("[%w\128-\255]+") do
			words[#words + 1] = word
		end
	end
	return words
end

local entries

local function ReadPages()
	entries = {}
	local seen = {}
	for _, page in ipairs(O.PAGES) do
		local block = ""
		for _, row in ipairs(page.rows or {}) do
			local id = type(row) == "table" and row[1] or row
			local spec = O.SETTINGS[id]
			if not spec then
				block = (row.block == "theme" or row.block == "all") and "" or row.block
			elseif O.HOME[id] == page and not seen[id] then
				seen[id] = true
				local name = O.NameOn(id, page)
				entries[#entries + 1] = { spec = spec, page = page, pageName = Lower(page.name), order = #entries, low = Lower(name), long = Lower(spec.long),
					names = Words(name, spec.long), under = Words(page.name, block), line = Words(type(spec.line) == "string" and spec.line or ""),
					others = Words(spec.words or "", page.words or "", spec.kind == "colour" and "colour color hex tint" or "") }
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

-- Whether `word` is `typed` with a slip or two in it: a letter wrong, missing, extra, or two swapped ("boarder", "opactiy").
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

-- How well one typed word fits a setting; nil when it doesn't. `choices` are the words of what can be chosen there now.
local function Score(entry, choices, typed, loose)
	local more = Starts(entry.line, typed) and 5 or 0
	if Starts(entry.names, typed) then
		return 100
	elseif #typed > 2 and entry.long:find(typed, 1, true) then
		return 60
	elseif Starts(choices, typed) then
		return 50
	elseif Starts(entry.under, typed) then
		return 45
	elseif Starts(entry.others, typed) then
		return 40 + more
	elseif #typed > 3 and more > 0 then
		return 15
	elseif loose and #typed > 3 and (AnySlip(typed, entry.names) or AnySlip(typed, entry.others) or AnySlip(typed, choices)) then
		return 10
	end
end

local function Fitting(typed, whole, loose)
	local found, scores = {}, {}
	for _, entry in ipairs(entries) do
		if O.Applies(entry.spec) then
			local choices, sum = {}, 0
			for _, option in ipairs(entry.spec.options and O.Options(entry.spec) or {}) do
				for _, word in ipairs(Words(option[2])) do
					choices[#choices + 1] = word
				end
			end
			for _, word in ipairs(typed) do
				local score = Score(entry, choices, word, loose)
				if not score then
					sum = nil
					break
				end
				sum = sum + score
			end
			if sum then -- what was typed is all of the name, starts it, or stands in it as typed
				for _, name in ipairs({ entry.low, entry.long }) do
					local at = name:find(whole, 1, true)
					if at then
						sum = sum + (name == whole and 60 or at == 1 and 30 or #typed > 1 and 15 or 0)
						break
					end
				end
				if whole == entry.pageName then -- all of that page, before what others have of the same name
					sum = sum + 20
				end
				scores[entry] = sum
				found[#found + 1] = entry
			end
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

-- The settings that fit what was typed, every word of it: { page, spec, spec, ... } for each page they are on, the best first. Slips count
-- only when nothing fits as typed.
function O.FindSettings(text)
	if not entries then
		ReadPages()
	end
	local typed, whole = Words(text), Lower(Q.Trim(text))
	local groups, byPage = {}, {}
	if #typed == 0 then
		return groups
	end
	local found = Fitting(typed, whole, false)
	if #found == 0 then
		found = Fitting(typed, whole, true)
	end
	for _, entry in ipairs(found) do
		local group = byPage[entry.page]
		if not group then
			group = { page = entry.page }
			byPage[entry.page] = group
			groups[#groups + 1] = group
		end
		group[#group + 1] = entry.spec
	end
	return groups
end

------------------------------------------------------------------------------------------------------------------------
-- The box
------------------------------------------------------------------------------------------------------------------------
local edit

-- What is in it, safe to show.
function O.Typed()
	return edit and Q.Frame.TypedText(edit) or ""
end

function O.CloseSearch()
	edit:SetText("")
	edit:ClearFocus()
end

-- Builds it on `side`, for the caller to place and size. changed() is called when there is something else in it.
function O.CreateSearch(side, changed)
	local box = CreateFrame("Frame", nil, side)
	D.Solid(box, "BACKGROUND", C.field, 0.6, 2):SetAllPoints()
	local edges = D.Outline(box, C.white, 0.14)
	edit = CreateFrame("EditBox", nil, box)
	edit:SetAllPoints() -- all of it takes the click
	edit:SetTextInsets(12, 28, 0, 0)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(40)
	edit:SetFontObject(GameFontHighlight)
	Q.Font(edit, 13.5)
	local empty = D.Text(edit, "GameFontHighlight", 13.5, D.SOFT)
	empty:SetPoint("LEFT", 12, 0)
	empty:SetText("Search settings")

	local clear = CreateFrame("Button", nil, edit)
	clear:SetSize(26, 26)
	clear:SetPoint("RIGHT", -3, 0)
	local strokes = D.Cross(clear, 9, 0.7)
	M.Press(clear, function()
		edit:SetText("")
	end, nil, function() -- the game takes the keyboard from the box as the mouse goes down
		edit:SetFocus()
	end)
	clear:Hide()

	local hot, typing = nil, nil
	local function Light()
		local r, g, b = D.Mix(C.white, C.teal, typing.x)
		D.Recolor(edges, { r, g, b }, 0.14 + 0.2 * hot.x * (1 - typing.x) + 0.76 * typing.x)
	end
	hot, typing = M.Spring(Light, 0.01, 0), M.Spring(Light, 0.01, 0)
	for _, part in ipairs({ edit, clear }) do
		part:SetScript("OnEnter", function()
			hot:Go(1)
			D.Recolor(strokes, C.white, part == clear and 1 or 0.7)
		end)
		for _, script in ipairs({ "OnLeave", "OnHide" }) do
			part:SetScript(script, function()
				hot:Go(0)
				D.Recolor(strokes, C.white, 0.7)
			end)
		end
	end
	edit:SetScript("OnTextChanged", function()
		local text = edit:GetText() or ""
		empty:SetShown(text == "")
		clear:SetShown(text ~= "")
		changed()
	end)
	edit:SetScript("OnEditFocusGained", function()
		typing:Go(1)
	end)
	edit:SetScript("OnEditFocusLost", function()
		typing:Go(0)
	end)
	edit:SetScript("OnEnterPressed", function()
		edit:ClearFocus()
	end)
	-- The first Esc clears the box, the next leaves it; only then does Esc reach the window and close it.
	edit:SetScript("OnEscapePressed", function()
		if edit:GetText() ~= "" then
			edit:SetText("")
		else
			edit:ClearFocus()
		end
	end)
	Q.Frame.EndTypingOutside(edit, function()
		return box:IsMouseOver()
	end)
	box.edit, box.clear = edit, clear
	return box
end
