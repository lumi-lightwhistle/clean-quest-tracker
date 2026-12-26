-- Clean Quest Tracker: finding a setting. The box stands in the panel of what is searched, a module or Tracker settings, and says so; while
-- there is something in it, the right side has the settings that fit, ready to be changed (O.NewFoundPage in OptionsRows.lua): those of the
-- module first, then those that are the same in every module. Another module searches for the same.
--
-- What can be found is read from O.PAGES and O.SETTINGS (OptionsPages.lua): a setting is found once, by its name, the pages and headings it is
-- under, its choices ("Silver"), and its `words`. A new one is found without anything to do here.

local _, Q = ...
local O = Q.Options
local CreateFrame = O.CreateFrame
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

-- One for each setting, under the page it belongs to (O.HOME). The other pages it is on, on the same side, are in `pages` by their names.
local function ReadPages()
	entries = {}
	local known = {}
	for _, page in ipairs(O.PAGES) do
		for _, id in ipairs(page.ids) do
			local spec = O.SETTINGS[id]
			if page.group == O.HOME[id].group then
				local name, entry = spec.name, known[id]
				if not entry then
					entry = { spec = spec, page = O.HOME[id], pages = {}, order = #entries, low = Lower(name), long = Lower(spec.long), names = Words(name, spec.long),
						under = {}, line = Words(type(spec.line) == "string" and spec.line or ""),
						others = Words(spec.words or "", spec.kind == "colour" and "colour color hex tint" or "") }
					known[id], entries[#entries + 1] = entry, entry
				end
				entry.pages[Lower(page.name)] = page
				for _, word in ipairs(Words(page.name, page.under[id])) do
					entry.under[#entry.under + 1] = word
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

local slips = {} -- by what is typed and then the word: the same ones are asked for each setting, in each module
local function AnySlip(typed, words)
	local known = slips[typed]
	for _, word in ipairs(words) do
		if known[word] == nil then
			known[word] = Slip(typed, word)
		end
		if known[word] then
			return true
		end
	end
	return false
end

-- How well one typed word fits a setting; nil when it doesn't. `choices` are the words of what can be chosen there now. How much is let
-- through, `loose`: 0 what starts a word, 1 also what stands inside its name, 2 also slips.
local function Score(entry, choices, typed, loose)
	local more = Starts(entry.line, typed) and 5 or 0
	if Starts(entry.names, typed) then
		return 100
	elseif loose > 0 and #typed > 2 and entry.long:find(typed, 1, true) then
		return 60
	elseif Starts(choices, typed) then
		return 50
	elseif Starts(entry.under, typed) then
		return 45
	elseif Starts(entry.others, typed) then
		return 40 + more
	elseif #typed > 3 and more > 0 then
		return 15
	elseif loose > 1 and #typed > 3 then
		return AnySlip(typed, entry.names) and 20 or (AnySlip(typed, entry.others) or AnySlip(typed, choices)) and 10 or nil
	end
end

local labels = {} -- the words of each choice's name
local function Label(name)
	labels[name] = labels[name] or Words(name)
	return labels[name]
end

local function Fitting(typed, whole, loose)
	local found, scores = {}, {}
	for _, entry in ipairs(entries) do
		if O.Applies(entry.spec) then
			local choices, sum = {}, 0
			for _, option in ipairs(entry.spec.options and O.Options(entry.spec) or {}) do
				for _, word in ipairs(Label(option[2])) do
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
				if entry.pages[whole] then -- all of that page, before what others have of the same name
					sum = sum + 70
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
		if a.spec.leads ~= b.spec.leads then
			return a.spec.leads == true
		end
		return a.order < b.order
	end)
	return found
end

-- The settings that fit what is typed, every word of it: .module and .tracker, by whose they are, and in each { page, spec, spec, ... } for
-- each page they are on, the best first, and `count`, how many. Letters inside a word count only when nothing starts with them, on either side,
-- and slips only when there is nothing else.
local asked -- what was asked for last
function O.FindSettings(text)
	if not entries then
		ReadPages()
	end
	local typed, whole = Words(text), Lower(Q.Trim(text))
	if asked ~= text then
		asked, slips = text, {}
		for _, word in ipairs(typed) do
			slips[word] = {}
		end
	end
	local sides, byPage, found = { module = { count = 0 }, tracker = { count = 0 } }, {}, {}
	for loose = 0, #typed > 0 and 2 or -1 do
		found = Fitting(typed, whole, loose)
		if #found > 0 then
			break
		end
	end
	for _, entry in ipairs(found) do
		local page = entry.pages[whole] or entry.page
		local side, group = sides[page.group], byPage[page]
		if not group then
			group = { page = page }
			byPage[page] = group
			side[#side + 1] = group
		end
		group[#group + 1], side.count = entry.spec, side.count + 1
	end
	return sides
end

-- How many settings of each module fit what is typed, by its key.
function O.CountFound()
	local counts = { tracker = O.FindSettings(O.Typed()).tracker.count }
	for _, theme in ipairs(Q.THEMES) do
		Q.WithLook(Q.Resolve(theme.key), function()
			counts[theme.key] = O.FindSettings(O.Typed()).module.count
		end)
	end
	return counts
end

------------------------------------------------------------------------------------------------------------------------
-- The box
------------------------------------------------------------------------------------------------------------------------
local edit
local Told -- what there is to do when there is something else in it

-- What is in it, safe to show.
function O.Typed()
	return edit and Q.Frame.TypedText(edit) or ""
end

-- Puts something else in it. The game tells of a change only a picture later (OnTextChanged), so what goes by it is told here. `quiet`: who
-- does this sees to that.
local function Put(text, quiet)
	edit:SetText(text)
	Told(quiet)
end

-- Returns what puts back what was in it, for the caller to show what was found again.
function O.CloseSearch()
	local was = edit:GetText() or ""
	Put("")
	edit:ClearFocus()
	return function()
		Put(was, true)
	end
end

-- Builds it on `side`, for the caller to place and size. changed() is called when there is something else in it.
function O.CreateSearch(side, changed)
	local box = CreateFrame("Frame", nil, side)
	local ground = D.Box(box, 4, C.field, C.buttonEdge)
	edit = CreateFrame("EditBox", nil, box)
	edit:SetAllPoints() -- all of it takes the click
	M.Stop(edit)
	edit.padTypes = true
	edit:SetTextInsets(32, 28, 0, 0)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(40)
	edit:SetFontObject(GameFontHighlight)
	Q.Font(edit, 13)
	local glass = edit:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(D.MEDIA .. "Search")
	glass:SetSize(14, 14)
	glass:SetPoint("LEFT", 11, 0)
	glass:SetVertexColor(C.soft[1], C.soft[2], C.soft[3])
	local empty = D.Text(edit, "GameFontHighlight", 13, 1, C.soft)
	empty:SetPoint("LEFT", 32, 0)

	local clear = CreateFrame("Button", nil, edit)
	clear:SetSize(26, 26)
	clear:SetPoint("RIGHT", -3, 0)
	local strokes = D.Cross(clear, 9, 0.7)
	M.Press(clear, function()
		Put("")
	end, nil, function() -- the game takes the keyboard from the box as the mouse goes down
		edit:SetFocus()
	end)
	clear:Hide()

	local hot, typing = nil, nil
	local function Light()
		ground:Color(C.field, { D.Mix(C.buttonEdge, C.soft, math.max(0.5 * hot.x, typing.x)) })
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
	local told = ""
	function Told(quiet)
		local text = edit:GetText() or ""
		if text == told then -- the game tells it again
			return
		end
		told = text
		empty:SetShown(text == "")
		clear:SetShown(text ~= "")
		if not quiet then
			changed()
		end
	end
	edit:SetScript("OnTextChanged", function()
		Told()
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
			Put("")
		else
			edit:ClearFocus()
		end
	end)
	Q.Frame.EndTypingOutside(edit, function()
		return box:IsMouseOver()
	end)
	-- Says what is searched: a name.
	function box:Name(name)
		empty:SetText("Search " .. name)
	end
	box.edit, box.clear, box.empty = edit, clear, empty
	return box
end
