-- Clean Quest Tracker: the pages of the settings window. A page is a column of parts one under the other: headings, lines with a control at
-- the right, and what opens under a line, its pictures or colours. O.NewPage makes one; which settings are on it is in OptionsPages.lua.
--
-- What opens, comes and goes: each part has a height on its way to what it should be, all of them in one movement (page.heights), and a part
-- stands where the ones above it end. So nothing ever overlaps or jumps, however quickly one thing follows another.

local _, Q = ...
local O = Q.Options
local D, M = O.Draw, O.Motion
local C, At, Solid, Outline, Recolor, Text, Say = D.C, D.At, D.Solid, D.Outline, D.Recolor, D.Text, D.Say
local INK, SOFT, VALUE, DIM = D.INK, D.SOFT, D.VALUE, D.DIM

local WIDTH = 370 -- of a line, from its name to where its control ends
local SIDE = 14 -- what is lit under the mouse goes this far past both
local ROW = 48
local X, R = SIDE, SIDE + WIDTH
local CONTROL = 188 -- the room for a control
local CATCH = 26 -- how large the place for the mouse is, of the small signs
O.PAGE_WIDTH = WIDTH + 2 * SIDE

------------------------------------------------------------------------------------------------------------------------
-- The small signs beside a control
------------------------------------------------------------------------------------------------------------------------
-- A button of that size with its middle at a place. sign:Shade(end) dims what is on it, at the end of the choices; draw(alpha) does it.
local function Sign(parent, x, y, alpha, draw)
	local sign = At(CreateFrame("Button", nil, parent), parent, x - CATCH / 2, y - CATCH / 2, CATCH, CATCH)
	local ended = false
	local function Paint()
		draw(ended and 0.25 or alpha + (1 - alpha) * math.max(sign.hot.x, sign.press.x))
	end
	sign.hot, sign.press = M.Spring(Paint, 0.01, 0), M.Spring(Paint, 0.01, 0)
	Paint()
	function sign:Shade(last)
		if ended ~= last then
			ended = last
			Paint()
		end
	end
	sign:SetScript("OnEnter", function()
		sign.hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		sign:SetScript(script, function()
			sign.hot:Go(0)
		end)
	end
	return sign
end

-- One that takes a step as it is pressed, and goes on while it is held.
local FIRST, NEXT = 0.35, 0.06 -- seconds
local function Repeats(sign, step)
	local function Again()
		step()
		M.After(sign.press, NEXT, Again)
	end
	local function Stop()
		sign.press:Go(0)
		M.Drop(sign.press)
	end
	M.Press(sign, function()
		sign.press:Go(1)
		step()
		M.After(sign.press, FIRST, Again)
	end, Stop, Stop)
end

local function Strokes(parent, x, y, plus)
	local strokes = { Solid(parent, "OVERLAY", C.white), plus and Solid(parent, "OVERLAY", C.white) or nil }
	At(strokes[1], parent, x - 4.5, y - 0.75, 9, 1.5)
	if plus then
		At(strokes[2], parent, x - 0.75, y - 4.5, 1.5, 9)
	end
	return function(alpha)
		Recolor(strokes, C.white, alpha)
	end
end

local function Arrow(parent, x, y, turn)
	local arrow = D.Chevron(parent, x, y, turn)
	return function(alpha)
		arrow:SetVertexColor(1, 1, 1, alpha)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The controls. Each is made on row.control for row.spec, and returns what brings it up to date. row:Hover(button) makes a button count as
-- on the line; row.Nudge(across, down) is what the arrow keys do there, and says whether it did anything.
------------------------------------------------------------------------------------------------------------------------
local CONTROLS = {}

-- What a slider says can be typed too: a click on it.
local function Typing(row, slider, value, y)
	local spec, parent = row.spec, row.control
	local field = At(CreateFrame("Button", nil, parent), parent, R - 41, y - 12, 47, 24)
	local edges = Outline(field, C.white, 0)
	local hot = M.Spring(function(x)
		Recolor(edges, C.white, 0.4 * x)
	end, 0.01, 0)
	local edit = CreateFrame("EditBox", nil, field)
	edit:SetAllPoints()
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(6)
	edit:SetFontObject(GameFontHighlight)
	Q.Font(edit, 14)
	edit:SetJustifyH("RIGHT")
	edit:SetTextInsets(2, 6, 0, 0)
	Solid(edit, "BACKGROUND", C.field, 1):SetAllPoints()
	Outline(edit, C.teal, 1)
	edit:Hide()
	field:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		field:SetScript(script, function()
			hot:Go(0)
		end)
	end
	row:Hover(field, "Click to type a number")
	M.Press(field, function() end)
	field:HookScript("OnClick", function()
		if not edit:IsShown() then
			edit:SetText(value:GetText())
			value:Hide()
			edit:Show()
			edit:SetFocus()
			edit:HighlightText()
		end
	end)
	local function Close(keep)
		if edit:IsShown() then
			local number = keep and tonumber((edit:GetText():gsub(",", "."):gsub("[%%%s]", "")))
			edit:Hide()
			value:Show()
			if number then
				slider:Take(spec.format and number / 100 or number)
			end
		end
	end
	edit:SetScript("OnEnterPressed", function()
		edit.keep = true
		edit:ClearFocus()
	end)
	edit:SetScript("OnEscapePressed", function()
		edit.keep = false
		edit:ClearFocus()
	end)
	edit:SetScript("OnEditFocusGained", function()
		edit.keep = true -- a click elsewhere takes what was typed, as Enter does
	end)
	edit:SetScript("OnEditFocusLost", function()
		Close(edit.keep)
	end)
	edit:SetScript("OnHide", function()
		Close(false)
	end)
	Q.Frame.EndTypingOutside(edit, function()
		return edit:IsMouseOver()
	end)
	row.edit = edit
end

function CONTROLS.slider(row)
	local spec, parent, y = row.spec, row.control, row.middle
	local left = R - CONTROL
	local value = D.SayRight(parent, 14, R, y - 7.5, VALUE)
	local range = { step = spec.step or 1, format = spec.format or function(number)
		return ("%g"):format(number)
	end }
	local function Range()
		range.min = type(spec.min) == "function" and spec.min() or spec.min
		range.max = spec.max
	end
	Range()
	local function Get()
		return O.Get(spec)
	end
	local slider = D.SliderBar(parent, range, CONTROL - 86, { get = Get, usual = function()
		return O.Usual(spec)
	end, set = function(number)
		O.Set(spec, number)
	end, write = function(words)
		value:SetText(words)
	end, words = function()
		return O.ChangeInWords(spec)
	end, follow = spec.follow and function(number)
		Q.SetAll(O.Values(spec, number))
		spec.follow()
		O.PaintSample()
	end })
	At(slider, parent, left + 19, y - 8.7)
	M.Reach(slider, 1, 1, row.height / 2 - 9, row.height / 2 - 9) -- as tall as the line
	row:Hover(slider)
	local less, more = Sign(parent, left + 4.5, y, 0.6, Strokes(parent, left + 4.5, y)), nil
	more = Sign(parent, left + CONTROL - 52.5, y, 0.6, Strokes(parent, left + CONTROL - 52.5, y, true))
	for index, sign in ipairs({ less, more }) do
		Repeats(sign, function()
			slider:Nudge(index == 1 and -1 or 1)
		end)
		row:Hover(sign)
	end
	Typing(row, slider, value, y)
	row.slider, row.less, row.more, row.value = slider, less, more, value
	function row.Nudge(across)
		if across ~= 0 then
			slider:Nudge(across)
		end
		return across ~= 0
	end
	return function()
		Range()
		slider:Refresh()
		less:Shade(Get() <= range.min)
		more:Shade(Get() >= range.max)
	end
end

function CONTROLS.switch(row)
	local spec = row.spec
	local pill = D.Pill(row.control, 38, 20, 3)
	At(pill, row.control, R - 38, row.middle - 10)
	local function Flip()
		O.Set(spec, not O.Get(spec))
	end
	local function Words()
		return O.ChangeInWords(spec)
	end
	for _, part in ipairs({ row.frame, pill }) do
		D.Pick(part, Flip, pill.press, Words, row.frame)
	end
	row:Hover(pill)
	row.pill = pill
	function row.Nudge(across)
		if across ~= 0 and O.Get(spec) ~= (across > 0) then
			D.Change(Flip, Words, row)
		end
		return across ~= 0
	end
	return function()
		pill:SetOn(O.Get(spec))
	end
end

-- A few words, one at a time: an arrow to either side steps through them, a click on the word lists them all.
function CONTROLS.steps(row)
	local spec, parent, y = row.spec, row.control, row.middle
	local left = R - CONTROL
	local word = Text(parent, "GameFontHighlight", 14, VALUE)
	word:SetPoint("CENTER", parent, "TOPLEFT", left + CONTROL / 2, -y)
	word:SetWordWrap(false)
	word:SetJustifyH("CENTER")
	local fresh = M.Spring(function(alpha)
		word:SetAlpha(alpha)
	end, 0.01, 1)
	local function At_()
		local options, chosen = O.Options(spec), O.Get(spec)
		for index, option in ipairs(options) do
			if option[1] == chosen then
				return index, options
			end
		end
		return nil, options
	end
	-- The next one that way that can be chosen.
	local function Next(across)
		local at, options = At_()
		local to = (at or 0) + across
		while options[to] and options[to].alone do
			to = to + across
		end
		return options[to]
	end
	local function Words()
		return O.ChangeInWords(spec)
	end
	local signs = {}
	for index, across in ipairs({ -1, 1 }) do
		local x = index == 1 and left + 5 or R - 5
		local sign = Sign(parent, x, y, 0.75, Arrow(parent, x, y, index == 1 and 180 or 0))
		D.Pick(sign, function()
			local option = Next(across)
			if option then
				O.Set(spec, option[1])
			end
		end, sign.press, Words, nil, row)
		row:Hover(sign)
		signs[index] = sign
	end
	local list = At(CreateFrame("Button", nil, parent), parent, left + 5 + CATCH / 2, y - 14, CONTROL - 10 - CATCH, 28)
	row:Hover(list)
	list:SetScript("OnClick", function()
		if M.Dead(list) then
			return
		end
		Q.Frame.OpenMenu(list, function(_, root)
			root:CreateTitle(spec.name)
			local now = O.Get(spec)
			for _, option in ipairs(O.Options(spec)) do
				if not option.alone then
					root:CreateButton(option[1] == now and "|cffdca77f" .. option[2] .. "|r" or option[2], function()
						D.Change(function()
							O.Set(spec, option[1])
						end, Words)
					end)
				end
			end
		end)
	end)
	M.Watch(list, function() end)
	row.word, row.signs, row.list = word, signs, list
	function row.Nudge(across)
		local option = across ~= 0 and Next(across)
		if option then
			D.Change(function()
				O.Set(spec, option[1])
			end, Words, row)
		end
		return across ~= 0
	end
	local said
	return function()
		local at, options = At_()
		local words = at and options[at][2] or O.InWords(spec)
		if words ~= said then
			word:SetText(words)
			if said then
				fresh:Start(0.25, 1)
			end
			said = words
		end
		signs[1]:Shade(Next(-1) == nil)
		signs[2]:Shade(Next(1) == nil)
	end
end

-- A line that opens: a press on any of it. What it says while it is closed goes as it opens. One that is open when its switch goes off stays
-- open, dimmed: folding up, it would take the switch away from under the mouse.
local function Opens(row)
	local spec, parent, y = row.spec, row.control, row.middle
	local arrow = D.Chevron(parent, R - 5, y, -90)
	local turned = M.Spring(function(x)
		arrow:SetRotation(math.rad(-90 + 180 * x))
	end, 0.004, 0)
	local held = false
	M.Press(row.frame, function()
		if not held and not O.Why(spec) then
			O.OpenLine(O.open ~= spec.id and spec.id or nil, row.frame)
		end
		held = true
	end, nil, function()
		held = false
	end)
	return turned
end

function CONTROLS.pictures(row)
	local spec, turned = row.spec, Opens(row)
	local name = D.SayRight(row.control, 14, R - 20, row.middle - 7.5, 0.75)
	local seen = M.Spring(function(alpha)
		name:SetAlpha(alpha)
	end, 0.01, 1)
	row.word = name
	return function()
		local open = O.open == spec.id
		turned:Go(open and 1 or 0)
		seen:Go(open and 0 or 1)
		name:SetText(O.InWords(spec))
	end
end

-- A square of colour. square:Paint(color) fills it, or with no colour shows the ones quests have by how hard they are.
local function Square(parent, x, y, width, height, kind)
	local square = At(CreateFrame(kind or "Frame", nil, parent), parent, x, y, width, height)
	local fill, stripes = Solid(square, "ARTWORK", C.black), nil
	fill:SetAllPoints()
	Outline(square, C.black, 0.6, "OVERLAY")
	function square:Paint(color)
		if color then
			fill:SetColorTexture(color.r, color.g, color.b, 1)
		elseif not stripes then
			stripes = {}
			for index = 1, 3 do
				stripes[index] = At(Solid(square, "ARTWORK", C.white, 1, 1), square, (index - 1) * width / 3, 0, width / 3, height)
			end
		end
		for index, stripe in ipairs(stripes or {}) do
			stripe:SetShown(not color)
			local shade = D.DifficultyColor(index)
			stripe:SetColorTexture(shade.r, shade.g, shade.b, 1)
		end
	end
	return square
end

-- What a colour setting's square shows.
local function ColorOf(spec)
	return not (spec.first and O.Get(spec) == spec.first[1]) and Q.Color(spec.id) or nil
end

function CONTROLS.colour(row)
	local spec, turned = row.spec, Opens(row)
	local square = Square(row.control, R - 42, row.middle - 10, 20, 20)
	local words = spec.first and D.SayRight(row.control, 14, R - 54, row.middle - 7.5, 0.75, spec.first[2])
	row.square = square
	return function()
		turned:Go(O.open == spec.id and 1 or 0)
		local color = ColorOf(spec)
		square:Paint(color)
		if words then
			words:SetShown(color == nil)
		end
	end
end

-- The two that do something other than change a setting: the tracker's place, and Reset everything.
local BUTTONS = {
	place = function(row)
		local move = D.Button(row.control, R - 118, row.middle - 15, 118, 30, "Move it", nil, function()
			Q.SetLocked(false)
		end)
		local keep = D.Button(row.control, R - 118, row.middle - 15, 118, 30, "Keep it here", C.accent, function()
			Q.SetLocked(true)
		end)
		row:Hover(move)
		row:Hover(keep)
		row.buttons = { move, keep }
		return function()
			row:Name(Q.db.locked and row.spec.name or "Drag your real tracker")
			move:SetShown(Q.db.locked)
			keep:SetShown(not Q.db.locked)
		end
	end,
	reset = function(row)
		local ask = D.Button(row.control, R - 150, row.middle - 15, 150, 30, "Reset everything...", nil, function()
			O.OpenLine("reset")
		end)
		row:Hover(ask)
		row.buttons = { ask }
		return function()
			row:Name(O.open == "reset" and "Reset everything?" or row.spec.name)
			ask:SetShown(O.open ~= "reset")
		end
	end,
}
function CONTROLS.button(row)
	return BUTTONS[row.spec.id](row)
end

------------------------------------------------------------------------------------------------------------------------
-- A line
------------------------------------------------------------------------------------------------------------------------
-- `name` is what it goes by on this page.
local function NewRow(page, spec, name)
	local height = page.info.row or ROW
	local frame = page:Part("Button", height)
	local row = { frame = frame, spec = spec, full = height, height = height, middle = height / 2 }
	row.rule = At(Solid(frame, "ARTWORK", C.white, 0.055), frame, X, 0, WIDTH, 1)
	row.hot = D.Glow({ At(Solid(frame, "BACKGROUND", C.white, 0.045, 3), frame, 0, 2, O.PAGE_WIDTH, height - 3) })
	local label = Say(frame, 14.5, X, height / 2 - 7.2, INK)
	row.label = label
	row.control = CreateFrame("Frame", nil, frame)
	row.control:SetAllPoints()

	-- Whether the mouse is on the line, by any of its parts. `words` is what one of them has to say for itself.
	local function Enter(words)
		M.Later(row, function()
			row.hot:Go(1)
			O.PointAt(row, words)
		end)
	end
	local function Leave()
		M.Later(row, function()
			row.hot:Go(0)
			O.PointAway(row)
		end)
	end
	function row:Hover(part, words)
		part:HookScript("OnEnter", function()
			Enter(words)
		end)
		part:HookScript("OnLeave", Leave)
	end
	row:Hover(frame)
	frame:SetScript("OnHide", function() -- nothing says that the mouse left something that went from under it
		row.hot:Go(0, true)
		O.PointAway(row)
	end)

	-- The blue arrow after the name of what was changed: it puts that back.
	local back = CreateFrame("Button", nil, frame)
	back:SetSize(CATCH, CATCH)
	local sign = D.Back(back, 6, 6, 14, C.teal, 1)
	local lit = M.Spring(function(x)
		sign:SetVertexColor(D.Mix(C.teal, C.tealLit, x))
	end, 0.01, 0)
	local seen = M.Spring(function(alpha)
		back:SetAlpha(alpha)
		back:SetShown(alpha > 0 or back.pressed == true)
	end, 0.01)
	seen:Go(0)
	back:SetScript("OnEnter", function()
		lit:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		back:SetScript(script, function()
			lit:Go(0)
		end)
	end
	row:Hover(back, "Resets only this one")
	back:SetFrameLevel(frame:GetFrameLevel() + 25) -- over the cover: what can do nothing now can still be put back
	D.Pressable(back, lit, function()
		if row.changed then
			O.Reset({ spec }, spec.long .. ", reset")
		end
	end)
	row.back = back

	local called
	function row:Name(words)
		if words ~= called then
			called = words
			label:SetText(words)
			At(back, frame, X + math.ceil(label:GetStringWidth()) + 3, height / 2 - 13)
		end
	end
	row:Name(name or spec.name)
	local Control = CONTROLS[spec.kind](row)
	row.waiting = M.Spring(function(x) -- for a switch that is off
		label:SetAlpha(1 - (1 - DIM / INK) * x)
		row.control:SetAlpha(1 - 0.65 * x)
		if row.body then
			row.body:Dim(x)
		end
	end, 0.01)

	-- The control of a line that waits is out of reach of the mouse, but the line still says why.
	local cover = CreateFrame("Button", nil, frame)
	cover:SetAllPoints()
	cover:SetFrameLevel(frame:GetFrameLevel() + 20)
	cover:Hide()
	row:Hover(cover)
	function row:Refresh()
		row.waits = O.Why(spec)
		row.waiting:Go(row.waits and 1 or 0)
		cover:SetShown(row.waits ~= nil)
		if row.body then
			row.body.cover:SetShown(row.waits ~= nil)
		end
		Control()
		row.changed = O.IsChanged(spec)
		seen:Go(row.changed and 1 or 0)
	end
	-- Whether it is on the page now.
	function row:Wanted()
		return O.Applies(spec) and (not spec.with or page.found or O.open == spec.with)
	end
	return row
end

------------------------------------------------------------------------------------------------------------------------
-- Pictures to choose from
------------------------------------------------------------------------------------------------------------------------
-- Some of them on `parent`, `options` in lines of `columns`, `height` tall and `gap` apart, for the setting of `row`. tiles.height is the
-- room they take, from `lead` down. The names stand under them, and count as on them.
local UNDER, LINE = 9, 38 -- from a picture down to its name, and to the next one
local function Tiles(parent, row, options, columns, height, gap, lead)
	local spec, width = row.spec, (WIDTH - gap * (columns - 1)) / columns
	local tiles = { marker = D.Marker(parent), height = math.ceil(#options / columns) * (height + LINE) }
	local function Picked()
		local chosen = O.Get(spec)
		for index, tile in ipairs(tiles) do
			if tile.choice == chosen then
				return index
			end
		end
	end
	local function Words()
		return O.ChangeInWords(spec)
	end
	row.tiles = tiles
	for index, option in ipairs(options) do
		local x = X + (index - 1) % columns * (width + gap)
		local y = lead + math.floor((index - 1) / columns) * (height + LINE)
		local tile = At(CreateFrame("Button", nil, parent), parent, x, y, width, height)
		tile.choice, tile.x, tile.y = option[1], x, y
		M.Reach(tile, 0, 0, 0, UNDER + 14)
		tile.face = At(CreateFrame("Frame", nil, tile), tile, 0, 0, width, height)
		tile.face:SetClipsChildren(true)
		local rim = CreateFrame("Frame", nil, tile)
		rim:SetAllPoints()
		rim:SetFrameLevel(tile:GetFrameLevel() + 30) -- over a small tracker's words
		local edges = Outline(rim, C.white, 0.1, "OVERLAY")
		local name = Text(tile, "GameFontHighlight", columns > 3 and 12 or 13)
		name:SetPoint("TOP", tile, "BOTTOM", 0, -UNDER)
		name:SetJustifyH("CENTER")
		name:SetWordWrap(false)
		name:SetText(option[2])
		tile.name = name
		local function Shade() -- bronze when it is the one in use, brighter under the mouse
			local lit, hot = tile.lit.x or 0, tile.hot.x
			local r, g, b = D.Mix(C.white, C.accent, lit)
			name:SetTextColor(r, g, b, 0.75 + 0.25 * math.max(lit, hot))
			Recolor(edges, C.white, (1 - lit) * (0.1 + 0.45 * hot))
		end
		tile.hot, tile.lit = M.Spring(Shade, 0.01, 0), M.Spring(Shade, 0.01)
		local function Hot(on, now)
			tile.hot:Go(on and 1 or 0, now)
			if tile.art then
				tile.art:Hover(on)
			end
		end
		tile:SetScript("OnEnter", function()
			M.Later(tile, function()
				Hot(true)
				O.PointAt(tiles, option[2])
				O.Try(spec, option[1])
			end)
		end)
		tile:SetScript("OnLeave", function()
			M.Later(tile, function()
				Hot(false)
				O.PointAway(tiles)
				O.Untry()
			end)
		end)
		tile:SetScript("OnHide", function()
			Hot(false, true)
			O.PointAway(tiles)
		end)
		D.Pick(tile, function()
			if O.Get(spec) ~= option[1] then
				O.Choose(spec, option[1])
			end
		end, D.Sinking(tile, tiles.marker), Words)
		O.PICTURES[spec.picture](tile, option[1], width, height)
		tiles[index] = tile
	end
	tiles.spec = spec
	tiles.Nudge = D.Steps(tiles, columns, Picked, function(index)
		O.Choose(spec, tiles[index].choice)
	end, Words)
	function tiles:Refresh()
		local at = Picked()
		for index, tile in ipairs(tiles) do
			tile.lit:Go(index == at and 1 or 0)
			if tile.paint then
				tile.paint()
			end
		end
		local tile = tiles[at]
		if tile then
			tiles.marker:To(tile.x, tile.y, width, height)
		else
			tiles.marker:To()
		end
	end
	return tiles
end

------------------------------------------------------------------------------------------------------------------------
-- What opens under a line
------------------------------------------------------------------------------------------------------------------------
-- Each returns a body: body.full is how tall it is now, body:Fill() makes and refreshes what is on it.
local BODIES = {}

-- The pictures of a setting. What there is to choose from can go by the theme, so each has its own. More than nine come in two sets, with a
-- button from one to the other; it opens at the set of the one in use.
local MOST = 9
function BODIES.pictures(row, body)
	local spec, made, shown = row.spec, {}, nil
	local set, last -- which of the two sets is on show, and what was chosen when that was last looked at
	local turn = M.Turn(function(holder, alpha, drop)
		At(holder, body.frame, 0, drop)
		holder:SetAlpha(alpha)
	end)
	local function Make(options, key)
		local holder = At(CreateFrame("Frame", nil, body.frame), body.frame, 0, 0, O.PAGE_WIDTH, 10)
		holder:Hide()
		local columns, height = spec.columns, spec.height
		columns = type(columns) == "function" and columns(#options) or columns
		height = type(height) == "function" and height() or height
		holder.tiles = Tiles(holder, row, options, columns, height, spec.gap or 16, row.frame and 4 or body.over)
		holder.height = holder.tiles.height + 8
		holder:SetHeight(holder.height)
		made[key] = holder
		return holder
	end
	function body:Fill(now)
		local options, first = O.Options(spec), nil
		local key = Q.ThemeKey()
		if spec.id == "theme" then
			key = "all"
		end
		if #options > MOST then
			local chosen = O.Get(spec)
			if not set or chosen ~= last then
				for index, option in ipairs(options) do
					set = option[1] == chosen and (index > MOST and 2 or 1) or set or 1
				end
				last = chosen
			end
			key, first = key .. set, (set - 1) * MOST
		end
		local holder = made[key]
		if not holder then
			local some = {}
			for index = first and first + 1 or 1, first and math.min(first + MOST, #options) or #options do
				some[#some + 1] = options[index]
			end
			holder = Make(some, key)
			if first then
				local other = D.Button(holder, X + WIDTH / 2 - 90, holder.tiles.height + 8, 180, 30,
					set == 1 and "Show the other " .. #options - MOST or "No picture and 8 more", nil, function()
						set = 3 - set
						M.Wait()
						O.Refresh()
					end)
				row:Hover(other)
				holder.other = other
				holder.height = holder.height + 44
			end
		end
		if holder ~= shown then
			M.Still(holder.tiles.Refresh, holder.tiles) -- it wasn't kept up to date while it was hidden
		else
			holder.tiles:Refresh()
		end
		shown, body.tiles, body.other = holder, holder.tiles, holder.other
		turn:To(holder, now)
		body.full = holder.height
	end
	function body:Closed() -- it opens at the one in use again
		set = nil
	end
end

-- The colours for a setting: the theme's own (for quest names, after the one by how hard they are), some to pick from, and any at all.
local PALETTE = { "d9b04a", "ffd100", "f2dfa0", "dca77f", "c27a4a", "e89b2e", "ede6d6", "cccccc", "8ec9f0", "1f9eff", "4fd1b5", "1aff1a",
	"e88fa0", "b79cf0", "2f7fe0", "a96be0" }
local HUES = { { 1, 0.2, 0.2 }, { 1, 0.85, 0.2 }, { 0.3, 0.95, 0.35 }, { 0.2, 0.85, 0.95 }, { 0.35, 0.45, 1 },
	{ 0.95, 0.35, 0.9 }, { 1, 0.2, 0.2 } } -- across the one for any colour
local ACROSS, SWATCH, BETWEEN, DOWN = 9, 28, 10, 40 -- to a line, how tall, between two, and from one line to the next
function BODIES.colour(row, body)
	local spec, squares = row.spec, nil
	body.full = 6 + SWATCH + DOWN - SWATCH + SWATCH + 20
	local marker
	local control = { spec = spec }
	local function OwnHex()
		return Q.Own(spec.id)
	end
	-- Which square is the one in use: the first is the own colour's even where the palette has the same.
	local function Picked()
		local chosen = O.Get(spec)
		for index, square in ipairs(squares) do
			if square.choice == "own" then
				if chosen == OwnHex() then
					return index
				end
			elseif square.choice == chosen then
				return index
			end
		end
		return squares.any and #squares or nil
	end
	local function Hex(square)
		return square.choice == "own" and OwnHex() or square.choice
	end
	local function Words()
		return O.ChangeInWords(spec)
	end
	local function Make()
		squares, marker = {}, D.Marker(body.frame)
		body.squares = squares
		local choices = { "own" }
		if spec.first then
			table.insert(choices, 1, spec.first[1])
		end
		for _, hex in ipairs(PALETTE) do
			if #choices < 2 * ACROSS - 1 then
				choices[#choices + 1] = hex
			end
		end
		squares.any = O.HasWheel()
		choices[#choices + 1] = squares.any and "any" or nil
		local width = (WIDTH - (ACROSS - 1) * BETWEEN) / ACROSS
		for index, choice in ipairs(choices) do
			local x, y = X + (index - 1) % ACROSS * (width + BETWEEN), 6 + math.floor((index - 1) / ACROSS) * DOWN
			local square = Square(body.frame, x, y, width, SWATCH, "Button")
			square.choice, square.x, square.y, square.width = choice, x, y, width
			M.Reach(square, BETWEEN / 2, BETWEEN / 2, 6, 6) -- no gap between two of them
			local rim = CreateFrame("Frame", nil, square)
			rim:SetPoint("TOPLEFT", -3, 3)
			rim:SetPoint("BOTTOMRIGHT", 3, -3)
			local hot = D.Glow(Outline(rim, C.white, 0.7, "OVERLAY"))
			local hint = choice == "own" and "own" or choice == "any" and "Mix any colour you like" or nil
			square:SetScript("OnEnter", function()
				M.Later(square, function()
					hot:Go(Picked() ~= index and 1 or 0)
					O.PointAt(control, hint == "own" and (Q.Look() and "The theme's own colour" or "The colour it came with") or hint)
					if choice ~= "any" then
						O.Try(spec, Hex(square))
					end
				end)
			end)
			square:SetScript("OnLeave", function()
				M.Later(square, function()
					hot:Go(0)
					O.PointAway(control)
					O.Untry()
				end)
			end)
			square:SetScript("OnHide", function()
				hot:Go(0, true)
				O.PointAway(control)
			end)
			local press = D.Sinking(square, marker)
			if choice == "any" then
				for piece = 1, #HUES - 1 do
					local from, to = HUES[piece], HUES[piece + 1]
					local texture = At(Solid(square, "ARTWORK", C.white, 1, 1), square, (piece - 1) * width / 6, 0, width / 6, SWATCH)
					Q.Paint.Gradient(texture, "HORIZONTAL", from[1], from[2], from[3], 1, to[1], to[2], to[3], 1)
				end
				D.Pressable(square, press, function()
					O.OpenWheel(spec)
				end)
			else
				D.Pick(square, function()
					hot:Go(0)
					if O.Get(spec) ~= Hex(square) then
						O.Choose(spec, Hex(square))
					end
				end, press, Words)
			end
			squares[index] = square
		end
		control.Nudge = D.Steps(squares, ACROSS, Picked, function(index)
			if squares[index].choice ~= "any" then
				O.Choose(spec, Hex(squares[index]))
			end
		end, Words)
	end
	function body:Fill(now)
		if not squares then
			Make()
		end
		for _, square in ipairs(squares) do
			if square.choice ~= "any" then
				square:Paint(not (spec.first and square.choice == spec.first[1]) and Q.HexColor(Hex(square)) or nil)
			end
		end
		local square = squares[Picked() or 0]
		local function Mark()
			if square then
				marker:To(square.x, square.y, square.width, SWATCH)
			else
				marker:To()
			end
		end
		if now then
			M.Still(Mark)
		else
			Mark()
		end
	end
end

-- Before everything is reset.
local SURE = "Everything goes back to how it first came, even the tracker's place. Afterwards you can bring your old settings back here."
function BODIES.reset(row, body)
	body.full, body.over = 118, 8 -- its first words stand close under the line's name
	function body:Fill()
		if body.keep then
			return
		end
		local probe = Text(body.frame, "GameFontHighlight", 13.5, 0)
		probe:SetWordWrap(false)
		for index, words in ipairs(D.Lines(probe, WIDTH, SURE)) do
			Say(body.frame, 13.5, X, 8 - 24 + index * 20, 0.75, words)
		end
		probe:Hide()
		body.keep = D.Button(body.frame, X, 86, 160, 32, "Keep my settings", C.accent, function()
			O.OpenLine(nil)
		end)
		body.reset = D.Button(body.frame, X + 176, 86, 160, 32, "Reset everything", nil, function()
			O.OpenLine(nil)
			D.Change(function()
				Q.ResetSettings()
				D.Changed()
			end, "Everything, reset")
		end)
	end
end

-- What is under `row`, shown while that line is open (`always`: all the time).
local function NewBody(page, row, always)
	local spec = row.spec
	local body = { frame = page:Part("Frame", 1), full = 0, over = 0 }
	body.frame:SetClipsChildren(true)
	body.frame:Hide()
	BODIES[spec.id == "reset" and "reset" or spec.kind](row, body)
	function body:Wanted()
		return always or O.open == spec.id
	end
	-- While the line waits for its switch, what is under it is out of reach too.
	local cover = CreateFrame("Button", nil, body.frame)
	cover:SetAllPoints()
	cover:SetFrameLevel(body.frame:GetFrameLevel() + 20)
	cover:Hide()
	row:Hover(cover)
	body.cover, body.seen, body.dim = cover, 1, 0
	function body:Dim(x)
		body.dim = x
		body.frame:SetAlpha(body.seen * (1 - 0.65 * x))
	end
	local filled = false
	function body:Refresh(now)
		body:Fill(now or not filled)
		filled = true
	end
	function body:Gone()
		filled = false
		if body.Closed then
			body:Closed()
		end
	end
	return body
end

------------------------------------------------------------------------------------------------------------------------
-- A heading over what belongs together
------------------------------------------------------------------------------------------------------------------------
-- What a page or a block changes.
local function Says(words)
	if words == "theme" then
		return Q.Look() and ("Changes only the %s theme"):format(O.ThemeName()) or 'Changes only "No theme"'
	elseif words == "all" then
		return Q.Look() and "Changes all themes together" or "Changes all themes too"
	end
	return words
end

local function NewHeading(page, words)
	local frame = page:Part("Frame", 22)
	local heading = { frame = frame, heading = true, full = 22 }
	local text = Text(frame, "GameFontHighlight", 12.5, 0.9, C.accent)
	text:SetWordWrap(false)
	heading.text = text
	function heading:Refresh(_, first)
		heading.full = first and 22 or 46
		frame:SetSize(O.PAGE_WIDTH, heading.full)
		At(text, frame, X, first and 0 or 24)
		text:SetText(Says(type(words) == "function" and words() or words))
	end
	function heading:Wanted()
		return true
	end
	return heading
end

------------------------------------------------------------------------------------------------------------------------
-- A page
------------------------------------------------------------------------------------------------------------------------
local TOP = 88 -- where its parts start to show, from the window's top; the first stands LEAD further down
local LEAD = 8
local BOTTOM = 14 -- under the last one, where there is more than fits
local SCROLL, NOTCH = M.SCROLL, 96 -- one step of the wheel goes two lines

-- On `parent`, `width` by `height`, as `info` in O.PAGES has it. Its name and what is under that stand still; the rest can be rolled.
function O.NewPage(parent, info, x, width, height)
	local page = { info = info, offset = 0, items = {}, rows = {} }
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(width, height)
	frame:SetPoint("TOPLEFT", x, 0)
	frame:Hide()
	page.frame = frame
	page.title = Say(frame, 23, X, 26, 1, info.name)
	page.sub = Say(frame, 13, X, 58, SOFT)
	local view = At(CreateFrame("Frame", nil, frame), frame, 0, TOP, width, height - TOP)
	view:SetClipsChildren(true)
	page.view, page.room = view, height - TOP - LEAD
	page.inner = CreateFrame("Frame", nil, view)
	page.inner:SetSize(O.PAGE_WIDTH, 10)
	-- A frame for a part of it. It has a place from the start, since what is on it has no size without one.
	function page:Part(kind, tall)
		return At(CreateFrame(kind, nil, page.inner), page.inner, 0, 0, O.PAGE_WIDTH, tall)
	end
	local thumb = Solid(frame, "OVERLAY", C.accent, 0.7)
	thumb:SetWidth(3)
	thumb:Hide()

	local function Place(offset)
		page.offset = offset
		page.inner:SetPoint("TOPLEFT", view, "TOPLEFT", 0, offset - LEAD)
		local range = page.range or 0
		thumb:SetShown(range > 0)
		if range > 0 then
			local track = page.room
			local size = math.max(24, track * track / (track + range))
			thumb:SetHeight(size)
			thumb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -TOP - LEAD - (track - size) * math.min(1, offset / range))
		end
	end
	Place(0)

	-- One step of the wheel; steps that come quickly add up.
	function page:Roll(delta, by)
		local range = page.range or 0
		local target = math.max(0, math.min(range, (Q.Motion.Target(SCROLL) or page.offset) - delta * (by or NOTCH)))
		if target ~= page.offset or Q.Motion.Target(SCROLL) then
			Q.Motion.Tween(SCROLL, page.offset, target, Q.Motion.SCROLL, Place)
		end
	end
	function page:ToTop()
		Q.Motion.Stop(SCROLL)
		Place(0)
	end

	local heights = M.Springs(function(...)
		local y = 0
		for index, item in ipairs(page.items) do
			local now = select(index, ...)
			local shown, part = now > 0.01, item.frame
			local over = item.over or 0
			part:SetShown(shown)
			if shown then
				local at = y > 0 and Q.Tracker.SnapToPixels(part, y, true) or 0
				part:SetPoint("TOPLEFT", page.inner, "TOPLEFT", 0, over - at)
				if item.Fill then -- a body shows as much as it has room for
					part:SetHeight(now + over)
				end
				item.seen = item.full > 0 and M.Seen(now / item.full) or 0
				part:SetAlpha(item.seen * (1 - 0.65 * (item.dim or 0)))
			elseif item.shown and item.Gone then
				item:Gone()
			end
			item.shown = shown
			y = y + now
		end
	end, 0.15)
	page.heights = heights

	-- What is on it, from the top down.
	function page:SetItems(items)
		local on = {}
		for _, item in ipairs(items) do
			on[item] = true
		end
		for _, item in ipairs(page.items) do
			if not on[item] then
				item.frame:Hide()
				item.shown = false
			end
		end
		page.items, heights.x = items, nil
	end

	-- The line for a setting and what opens under it, made when they are first wanted.
	function page:Row(id, name)
		local row = page.rows[id]
		if not row then
			local spec = O.SETTINGS[id]
			row = NewRow(page, spec, name)
			if spec.kind == "pictures" or spec.kind == "colour" or id == "reset" then
				row.body = NewBody(page, row)
			end
			page.rows[id] = row
		end
		return row
	end
	function page:Heading(words)
		return NewHeading(page, words)
	end

	-- Brings it up to date with the settings; with `now` everything is at once in its place.
	function page:Refresh(now)
		if page.Arrange then
			page:Arrange(now)
		end
		page.sub:SetText(Says(type(info.sub) == "function" and info.sub() or info.sub) or "")
		local wanted, first, top = {}, true, true -- no rule above the first line under a heading; nothing is above it yet
		local tall, last = 0, nil
		for index, item in ipairs(page.items) do
			local on = item:Wanted()
			if on then
				item:Refresh(now, top)
				if item.rule then
					item.rule:SetShown(not first)
				end
				first, top = item.heading == true, false
				tall = tall + item.full
				if item.Fill then
					last = tall
				end
			end
			wanted[index] = on and item.full or 0
		end
		heights:Go(wanted, now)
		local range = tall > page.room and tall + BOTTOM - page.room or 0
		page.range = range
		-- What opened comes into view, and nothing is left past the end.
		local at = Q.Motion.Target(SCROLL) or page.offset
		local to = math.min(range, page.opened and last and math.max(at, last + BOTTOM - page.room) or at)
		local moved = to ~= at and not page.opened and not now
		page.opened = nil
		if moved and M.Holding() then -- not from under the hand
			M.Later(page, function()
				page:Refresh()
			end)
			Place(page.offset)
		elseif now then
			Q.Motion.Stop(SCROLL)
			Place(math.max(0, to))
		elseif to ~= at then
			Q.Motion.Tween(SCROLL, page.offset, math.max(0, to), Q.Motion.SCROLL, Place)
		else
			Place(page.offset)
		end
	end
	return page
end

-- One of O.PAGES.
function O.NewSettingsPage(parent, info, x, width, height)
	local page = O.NewPage(parent, info, x, width, height)
	local items = {}
	for _, entry in ipairs(info.rows) do
		if type(entry) == "table" and entry.block then
			items[#items + 1] = page:Heading(entry.block)
		elseif entry == "theme" then -- nothing but pictures
			local row = { spec = O.SETTINGS.theme, Hover = function() end }
			row.body = NewBody(page, row, true)
			row.body.over = LEAD -- the frame round the picked one stands out over the first line of them
			page.rows.theme = row
			items[1] = row.body
		else
			local row = page:Row(type(entry) == "table" and entry[1] or entry, type(entry) == "table" and entry[2] or nil)
			items[#items + 1] = row
			items[#items + 1] = row.body
		end
	end
	page:SetItems(items)
	return page
end

------------------------------------------------------------------------------------------------------------------------
-- All your changes: what is different from how it came, each with an arrow that puts it back
------------------------------------------------------------------------------------------------------------------------
local CHANGE_ROW = 42
local function NewChange(page, spec)
	local frame = page:Part("Button", CHANGE_ROW)
	local change = { frame = frame, full = CHANGE_ROW, spec = spec }
	change.rule = At(Solid(frame, "ARTWORK", C.white, 0.055), frame, X, 0, WIDTH, 1)
	local hot = D.Glow({ At(Solid(frame, "BACKGROUND", C.white, 0.045, 3), frame, 0, 2, O.PAGE_WIDTH, CHANGE_ROW - 3) })
	local name = Say(frame, 14.5, X, CHANGE_ROW / 2 - 7.2, INK, spec.long)
	local value = D.SayRight(frame, 14, R - 32, CHANGE_ROW / 2 - 7.5, 0.75)
	local square = spec.kind == "colour" and Square(frame, R - 50, CHANGE_ROW / 2 - 9, 18, 18)
	local back = At(CreateFrame("Button", nil, frame), frame, R - 7.5 - CATCH / 2, (CHANGE_ROW - CATCH) / 2, CATCH, CATCH)
	local sign = D.Back(back, 5.5, 5.5, 15, C.teal, 1)
	local lit = M.Spring(function(x)
		sign:SetVertexColor(D.Mix(C.teal, C.tealLit, x))
	end, 0.01, 0)
	for _, part in ipairs({ frame, back }) do
		part:SetScript("OnEnter", function()
			hot:Go(1)
			lit:Go(part == back and 1 or 0)
			O.PointAt(change, part == back and "Resets only this one" or nil)
		end)
		for _, script in ipairs({ "OnLeave", "OnHide" }) do
			part:SetScript(script, function()
				hot:Go(0)
				lit:Go(0)
				O.PointAway(change)
			end)
		end
	end
	D.Pressable(back, lit, function()
		M.Wait() -- the next one comes under the mouse
		O.Reset({ spec }, spec.long .. ", reset")
	end)
	M.Press(frame, function() end)
	frame:HookScript("OnClick", function() -- to where it is changed
		O.GoTo(spec.id)
	end)
	change.back, change.value = back, value
	function change:Refresh()
		local color = square and ColorOf(spec)
		if square then
			square:Paint(color)
			value:SetText(color == nil and O.InWords(spec) or "")
			value:SetPoint("TOPRIGHT", frame, "TOPLEFT", R - 62, -(CHANGE_ROW / 2 - 7.5))
		else
			value:SetText(O.InWords(spec))
		end
		value:SetWidth(0)
		value:SetWidth(math.min(math.ceil(value:GetStringWidth()) + 1, WIDTH - 32 - 12 - math.ceil(name:GetStringWidth())))
	end
	function change:Wanted()
		return O.IsChanged(spec)
	end
	return change
end

-- The button under a group of them.
local function NewResetAll(page, theme)
	local frame = page:Part("Frame", 44)
	local all = { frame = frame, full = 44, list = {} }
	all.button = D.Button(frame, X, 8, 250, 32, "", C.teal, function()
		M.Wait()
		O.Reset(all.list, (theme and O.ThemeName() or "All themes together") .. ", reset", theme)
	end)
	function all:Refresh()
		local count = #all.list
		local words = count == 1 and "Undo this change" or ("Undo these %d changes"):format(count)
		if theme and count > 1 then
			words = Q.Look() and ("Undo your %d changes to %s"):format(count, O.ThemeName()) or ("Undo your %d changes"):format(count)
		end
		all.button:Say(words)
	end
	function all:Wanted()
		return #all.list > 0
	end
	return all
end

function O.NewChangesPage(parent, x, width, height)
	local page
	page = O.NewPage(parent, { name = "All your changes", sub = function()
		return #page.mine.list + #page.all.list > 0 and "A blue arrow resets only that one" or "Nothing. Everything is as it came"
	end }, x, width, height)
	page.mine, page.all = NewResetAll(page, true), NewResetAll(page, false)
	local heads = { page:Heading(function()
		return "Your changes to " .. O.ThemeName()
	end), page:Heading("Your changes to all themes together") }
	for index, group in ipairs({ page.mine, page.all }) do
		heads[index].Wanted = group.Wanted
		heads[index].list = group.list
	end
	local changes, theme = {}, nil
	-- A line that goes fades where it stood; one that comes (Undo) needs a place of its own.
	function page:Arrange(now)
		local lists = { O.Changes() }
		local on, missing = {}, now or theme ~= Q.ThemeKey()
		for _, item in ipairs(page.items) do
			on[item.spec or item] = true
		end
		for index, group in ipairs({ page.mine, page.all }) do
			group.list, heads[index].list = lists[index], lists[index]
			for _, spec in ipairs(lists[index]) do
				missing = missing or not on[spec]
			end
		end
		if not missing then
			return
		end
		theme = Q.ThemeKey()
		local items = {}
		for index, group in ipairs({ page.mine, page.all }) do
			items[#items + 1] = heads[index]
			for _, spec in ipairs(group.list) do
				changes[spec] = changes[spec] or NewChange(page, spec)
				items[#items + 1] = changes[spec]
			end
			items[#items + 1] = group
		end
		page:SetItems(items)
	end
	page.changes = changes
	return page
end

------------------------------------------------------------------------------------------------------------------------
-- What was found: the settings themselves, to be changed on the spot
------------------------------------------------------------------------------------------------------------------------
-- found() returns what was typed, and groups of settings: { page, spec, spec, ... } each.
function O.NewFoundPage(parent, x, width, height, found)
	local page, count
	page = O.NewPage(parent, { name = "", sub = function()
		return count == 0 and "Nothing found" or count == 1 and "1 setting" or count .. " settings"
	end }, x, width, height)
	page.found = true
	local heads, last = {}, nil
	function page:Arrange()
		local typed, groups = found()
		if typed == last then
			return
		end
		last, count = typed, 0
		page.title:SetText('"' .. typed .. '"')
		local items = {}
		for _, group in ipairs(groups) do
			local head = heads[group.page] or page:Heading(group.page.name)
			heads[group.page] = head
			items[#items + 1] = head
			for _, spec in ipairs(group) do
				local row = page:Row(spec.id, O.NameOn(spec.id, group.page))
				count = count + 1
				items[#items + 1] = row
				items[#items + 1] = row.body
			end
		end
		page:SetItems(items)
		page:ToTop()
	end
	function page:Forget()
		last = nil
	end
	return page
end

-- What a setting is called on a page.
function O.NameOn(id, info)
	for _, entry in ipairs(info.rows) do
		if type(entry) == "table" and entry[1] == id then
			return entry[2]
		end
	end
	return O.SETTINGS[id].name
end
