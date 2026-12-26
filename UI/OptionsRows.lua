-- Clean Quest Tracker: the pages of the settings window. A page is a column of parts one under the other: headings, lines with a control at
-- the right, blocks of pictures, and the colours that open under a line. O.NewPage makes one; which settings are on it is in OptionsPages.lua.
--
-- What opens, comes and goes: each part has a height and how much of it shows, on their way to what they should be, and a part stands where
-- the ones above it end. How far the page is rolled goes in the same movement (page.moves), so nothing ever overlaps, jumps or wobbles,
-- however quickly one thing follows another.
--
-- A part is made as it first comes into view, and is brought up to date only while it is there: until then it is only a table that knows how
-- tall it is (part.full), whether it belongs on the page now (part:Wanted()) and how to make itself (part:Make()).

local _, Q = ...
local O = Q.Options
local CreateFrame = O.CreateFrame
local F = Q.Frame
local D, M = O.Draw, O.Motion
local C, At, Solid, Outline, Recolor, Text, Say = D.C, D.At, D.Solid, D.Outline, D.Recolor, D.Text, D.Say

local PAGE = 680 -- how wide a page is; its rules, and what is lit under the mouse, go from side to side
local X, R = 24, 656 -- where a line's name starts, and where its control ends
local WIDTH = R - X
local ROW = 56
local NAME, UNDER = -8, 10 -- from a line's middle to that of its name, and of what stands under it
local CONTROL = 216 -- how wide a slider with its number is, and a choice of words
local CELL = { tall = 60, name = 20, bar = 41, gap = 30 } -- a slider beside others: how tall, the middles of its name and of its bar
local CATCH = 26 -- how large the place for the mouse is, of the small signs

------------------------------------------------------------------------------------------------------------------------
-- The small signs beside a control
------------------------------------------------------------------------------------------------------------------------
-- A button of that size with its middle at a place. sign:Shade(end) dims what is on it, at the end of the choices; draw(alpha) does it.
local function Sign(parent, x, y, alpha, draw)
	local sign = At(CreateFrame("Button", nil, parent), parent, x - CATCH / 2, y - CATCH / 2, CATCH, CATCH)
	local ended, offered = false, true
	local function Paint()
		draw(not offered and 0 or ended and 0.25 or alpha + (1 - alpha) * math.max(sign.hot.x, sign.press.x))
	end
	sign.hot, sign.press = M.Spring(Paint, 0.01, 0), M.Spring(Paint, 0.01, 0)
	Paint()
	function sign:Shade(last)
		if ended ~= last then
			ended = last
			Paint()
		end
	end
	function sign:Offer(on)
		sign:SetShown(on)
		if on ~= offered then
			offered = on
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
		arrow:SetVertexColor(C.ink[1], C.ink[2], C.ink[3], alpha)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The controls. Each is made on row.control for row.spec, and returns what brings it up to date. row:Hover(button) makes a button count as
-- on the line; row.Nudge(across, down) is what the arrow keys do there, and says whether it did anything.
------------------------------------------------------------------------------------------------------------------------
local CONTROLS = {}

-- What a slider says can be typed too: a click on it.
local function Typing(row, slider, value)
	local spec, parent = row.spec, row.control
	local field = At(CreateFrame("Button", nil, parent), parent, row.right - 42, row.valueY - 12, 48, 24)
	local edges = Outline(field, C.white, 0)
	local hot = M.Spring(function(x)
		Recolor(edges, C.soft, 0.6 * x)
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
	Outline(edit, C.gold, 1)
	edit:Hide()
	field:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		field:SetScript(script, function()
			hot:Go(0)
		end)
	end
	row:Hover(field, "Click to enter a value")
	M.Press(field, function() end)
	field:HookScript("OnClick", function()
		if not edit:IsShown() then
			edit:SetText(value:GetText())
			value:Hide()
			edit:Show()
			edit:SetFocus()
			edit:HighlightText()
			D.Begin(function()
				edit:ClearFocus()
			end)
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

-- The switch of a slider that has one, left of it. While it is off the slider is dimmed and out of reach.
local function SliderSwitch(row, left)
	local spec, parent = row.spec, row.control
	local pill = D.Pill(parent)
	local cover = CreateFrame("Button", nil, parent)
	cover:SetFrameLevel(row.frame:GetFrameLevel() + 18) -- under the one of all the line, over the slider
	cover:EnableMouseWheel(true)
	cover:SetScript("OnMouseWheel", function(_, delta)
		O.Wheel(delta)
	end)
	row:Hover(cover)
	row:Hover(pill)
	D.Pick(pill, function()
		Q.SetAll({ [spec.switch] = not Q.Get(spec.switch) })
		D.Changed()
	end, pill.press, function()
		return O.ChangeInWords(spec)
	end, row.frame)
	row.pill, row.off = pill, cover
	local lit = M.Spring(function(share)
		for _, part in ipairs({ row.slider, row.value }) do
			part:SetAlpha(D.DIM + (1 - D.DIM) * share)
		end
	end, 0.01)
	return function()
		local on = Q.Get(spec.switch) and true or false
		pill:SetOn(on)
		local from = left - (Q.GamepadUI() and 62 or 20) -- clear of the two signs, which are out of reach with the slider
		At(pill, parent, from - pill:GetWidth(), (row.height - pill:GetHeight()) / 2)
		At(cover, parent, from + 4, 0, R + 6 - from - 4, row.height)
		cover:SetShown(not on)
		lit:Go(on and 1 or 0)
	end
end

function CONTROLS.slider(row)
	local spec, parent, cell = row.spec, row.control, row.cell
	local y = cell and CELL.bar or row.height / 2
	local left, long = cell and row.left or R - CONTROL, cell and row.right - row.left or CONTROL - 56
	row.valueY = cell and CELL.name or y
	local value = D.SayRight(parent, 14.5, row.right, row.valueY - 7.2, 1, nil, C.ink)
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
	local slider = D.SliderBar(parent, range, long, { get = Get, usual = function()
		return O.Usual(spec)
	end, set = function(number)
		O.Set(spec, number)
	end, write = function(words)
		value:SetText(words)
	end, words = function()
		return O.ChangeInWords(spec)
	end, follow = spec.follow and function(number, stepped)
		Q.SetAll(O.Values(spec, number))
		if stepped then
			O.Refresh()
		else
			O.PaintSample()
		end
	end })
	At(slider, parent, left, y - 8)
	if cell then
		M.Reach(slider, 4, 4, 0, 8) -- no higher than itself: the number to type in, and the two signs, are over it
	else
		M.Reach(slider, 4, 4, y - 9, y - 9) -- as tall as the line
	end
	row:Hover(slider)
	-- A controller has no wheel and no arrow keys here, and can't drag: it gets two signs to click.
	local signs = cell and row.right - 54 or left - 18
	local less = Sign(parent, signs - 26, row.valueY, 0.7, Strokes(parent, signs - 26, row.valueY))
	local more = Sign(parent, signs, row.valueY, 0.7, Strokes(parent, signs, row.valueY, true))
	for index, sign in ipairs({ less, more }) do
		Repeats(sign, function()
			row.Nudge(index == 1 and -1 or 1)
		end)
		row:Hover(sign)
	end
	Typing(row, slider, value)
	local Switch = spec.switch and SliderSwitch(row, left) or function()
		return true
	end
	row.slider, row.less, row.more, row.value = slider, less, more, value
	function row.Nudge(across)
		if across ~= 0 and (not spec.switch or Q.Get(spec.switch)) then
			slider:Nudge(across)
		end
		return across ~= 0
	end
	return function()
		Switch()
		Range()
		slider:Refresh()
		local off = spec.switch and not Q.Get(spec.switch)
		less:Shade(off or Get() <= range.min)
		more:Shade(off or Get() >= range.max)
		less:Offer(Q.GamepadUI())
		more:Offer(Q.GamepadUI())
	end
end

function CONTROLS.switch(row)
	local spec = row.spec
	local pill = D.Pill(row.control)
	At(pill, row.control, R - pill:GetWidth(), (row.height - pill:GetHeight()) / 2)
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
	local spec, parent, y = row.spec, row.control, row.height / 2
	local left = R - CONTROL
	D.Box(At(CreateFrame("Frame", nil, parent), parent, left, y - 16, CONTROL, 32), 4, C.field, C.fieldEdge)
	parent = At(CreateFrame("Frame", nil, parent), parent, 0, 0, PAGE, row.height)
	local word = Text(parent, "GameFontHighlight", 14.5, 1, C.ink)
	word:SetPoint("CENTER", parent, "TOPLEFT", left + CONTROL / 2, -y)
	word:SetWordWrap(false)
	word:SetJustifyH("CENTER")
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
		local x = index == 1 and left + 16 or R - 16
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
	local list = At(CreateFrame("Button", nil, parent), parent, left + 32, y - 16, CONTROL - 64, 32)
	row:Hover(list)
	local menu -- the game's own, while it lists them; the game uses its few menus again for others
	local function Listed()
		return menu ~= nil and menu.GetOwnerRegion ~= nil and menu:GetOwnerRegion() == list and menu:IsShown()
	end
	function list:HandlesGlobalMouseEvent(button, event) -- the game asks: else it closes its menu as the mouse goes down, and the click opens it again
		return event == "GLOBAL_MOUSE_DOWN" and button == "LeftButton" and Listed()
	end
	list:SetScript("OnClick", function()
		if M.Dead(list) then
			return
		elseif Listed() then -- a second click closes it
			menu:Close()
			return
		end
		menu = Q.Frame.OpenMenu(list, O.Own(function(_, root)
			root:CreateTitle(spec.name)
			local now = O.Get(spec)
			for _, option in ipairs(O.Options(spec)) do
				if not option.alone then
					root:CreateButton(option[1] == now and "|cfff2c14e" .. option[2] .. "|r" or option[2], O.Own(function()
						D.Change(function()
							O.Set(spec, option[1])
						end, Words)
					end))
				end
			end
		end))
	end)
	M.Watch(list, function() end)
	list:HookScript("OnHide", function() -- what is picked in it belongs to this window, open
		if Listed() then
			menu:Close()
		end
	end)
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
	return function()
		local at, options = At_()
		word:SetText(at and options[at][2] or O.InWords(spec))
		signs[1]:Shade(Next(-1) == nil)
		signs[2]:Shade(Next(1) == nil)
	end
end

-- A square of colour with round corners, in the colour of what it lies on: square.Ground(r, g, b) says another. square:Paint(color) fills it, or
-- with no colour shows the ones quests have by how hard they are.
local function Square(parent, x, y, width, height, kind)
	local square = At(CreateFrame(kind or "Frame", nil, parent), parent, x, y, width, height)
	local fill, stripes = Solid(square, "BACKGROUND", C.black), nil
	fill:SetAllPoints()
	square.Ground = D.RoundOff(square, 4, C.panel)
	D.Ring(square, 4, 1):Color(C.white, 0.35)
	function square:Paint(color)
		if color then
			fill:SetColorTexture(color.r, color.g, color.b, 1)
		elseif not stripes then
			stripes = {}
			for index = 1, 4 do
				stripes[index] = At(Solid(square, "BACKGROUND", C.white, 1, 1), square, (index - 1) * width / 4, 0, width / 4, height)
			end
		end
		for index, stripe in ipairs(stripes or {}) do
			stripe:SetShown(not color)
			local shade = D.DifficultyColor(4 - index)
			stripe:SetColorTexture(shade.r, shade.g, shade.b, 1)
		end
	end
	return square
end

-- What a colour setting's square shows.
local function ColorOf(spec)
	return not (spec.first and O.Get(spec) == spec.first[1]) and Q.Color(spec.id) or nil
end

-- What it colours, on the module's own ground, and the colour. A press on any of the line opens the colours under it, or closes them again.
-- They stay when its switch goes off, dimmed: folding up, they would take the switch away from under the mouse.
function CONTROLS.colour(row)
	local spec, y = row.spec, row.height / 2
	local square = Square(row.control, R - 44, y - 12, 44, 24)
	row.square, row.shows = square, O.ColorSample(row.control, spec, 200, 32)
	At(row.shows, row.control, R - 260, y - 16)
	row.corners = { square.Ground, row.shows.Ground }
	local held = false
	M.Press(row.frame, function()
		if not held and not O.Why(spec) then
			O.OpenLine(O.open ~= spec.id and spec.id or nil, row.frame)
		end
		held = true
	end, nil, function()
		held = false
	end)
	return function()
		square:Paint(ColorOf(spec))
		row.shows:Paint()
	end
end

-- A colour of the title's background: its name, and the stone in it. What there is to choose from is always open under it (BODIES.stone).
function CONTROLS.stone(row)
	local spec, y = row.spec, row.height / 2
	local square = Square(row.control, R - 44, y - 12, 44, 24)
	local stone = F.NewStone(square, 44, 24)
	local word = Text(row.control, "GameFontHighlight", 14.5, 1, C.ink)
	word:SetPoint("RIGHT", row.control, "TOPLEFT", R - 56, -y)
	row.corners, row.word = { square.Ground }, word
	return function()
		stone:Paint(O.Get(spec))
		word:SetText(O.InWords(spec))
	end
end

-- The two that do something other than change a setting, at once: the tracker's place, and Reset everything.
local BUTTONS = {
	place = function(row)
		local move = D.Button(row.control, R - 120, ROW / 2 - 16, 120, 32, "Unlock", function()
			Q.InSaved(Q.SetLocked, false)
		end)
		local keep = D.Button(row.control, R - 120, ROW / 2 - 16, 120, 32, "Lock", function()
			Q.InSaved(Q.SetLocked, true)
		end)
		keep:Choose(true)
		row:Hover(move)
		row:Hover(keep)
		row.buttons = { move, keep }
		return function()
			move:SetShown(Q.db.locked)
			keep:SetShown(not Q.db.locked)
		end
	end,
	reset = function(row)
		local ask = D.Button(row.control, R - 120, ROW / 2 - 16, 120, 32, "Reset...", function()
			O.OpenLine("reset")
		end)
		row:Hover(ask)
		row.buttons = { ask }
		return function()
			ask:SetShown(O.open ~= "reset")
		end
	end,
}
function CONTROLS.button(row)
	return BUTTONS[row.spec.id](row)
end

------------------------------------------------------------------------------------------------------------------------
-- A setting's name, and what it does or waits for
------------------------------------------------------------------------------------------------------------------------
-- On `frame`, round a middle `y` down. row:Hover(part) makes a part of it count as on it, `words` is what that has to say for itself.
-- Returns what brings it up to date.
local function Name(row, frame, y)
	local spec = row.spec
	local label = Say(frame, 14.5, row.left, y + NAME - 7.2, 1, row.name or spec.name, C.ink)
	local under = not row.cell and Say(frame, 13, row.left, y + UNDER - 6.5, 1, nil, C.soft) or nil -- in a cell the hint says it
	row.label, row.under = label, under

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
	frame:SetScript("OnHide", function() -- nothing says that the mouse left something that went from under it
		row.hot:Go(0, true)
		O.PointAway(row)
	end)

	-- After the name of what isn't saved yet: how it is saved, and an arrow that puts it back to that.
	local back = CreateFrame("Button", nil, frame)
	back:SetSize(CATCH, CATCH)
	local sign = D.Back(back, 6, 6, 14, C.unsaved, 1)
	local lit = M.Spring(function(x)
		sign:SetVertexColor(D.Mix(C.unsaved, C.white, x))
	end, 0.01, 0)
	local after = CreateFrame("Frame", nil, frame)
	after:SetAllPoints()
	local backX = row.left + math.ceil(label:GetStringWidth()) + 3
	local was = Say(after, 13, backX + 25, y + NAME - 6.2, 1, nil, C.unsaved)
	local colour -- of a colour, that one instead of words
	local seen = M.Spring(function(alpha)
		for _, part in ipairs({ back, after }) do
			part:SetAlpha(alpha)
			part:SetShown(alpha > 0 or part.pressed == true)
		end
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
	row:Hover(back, "Back to how it is saved")
	back:SetFrameLevel(frame:GetFrameLevel() + 25) -- over the cover: what can do nothing now can still be put back
	D.Pressable(back, lit, function()
		if row.changed then
			O.PutBackSaved(spec)
		end
	end)
	At(back, frame, backX, y + NAME - CATCH / 2)
	row.back, row.was = back, was

	-- What waits is dimmed and out of reach of the mouse, but still says why.
	local cover = CreateFrame("Button", nil, frame)
	cover:SetAllPoints()
	cover:SetFrameLevel(frame:GetFrameLevel() + 20)
	cover:Hide()
	cover:EnableMouseWheel(true) -- it would turn the slider under it
	cover:SetScript("OnMouseWheel", function(_, delta)
		O.Wheel(delta)
	end)
	row:Hover(cover)
	row.waiting = M.Spring(function(x)
		local alpha = 1 - (1 - D.DIM) * x
		label:SetAlpha(alpha) -- what it waits for stays as clear as ever
		row.control:SetAlpha(alpha)
		if row.body then
			row.body:Dim(alpha)
		end
	end, 0.01)
	return function()
		row.waits = O.Why(spec)
		if under then
			under:SetText(row.waits or O.Line(spec))
		end
		row.waiting:Go(row.waits and 1 or 0)
		cover:SetShown(row.waits ~= nil)
		row.changed = O.IsUnsaved(spec)
		if row.changed then -- as it goes, it says so still
			local words, saved = O.SavedInWords(spec)
			was:SetText(saved and "was" or "was " .. words)
			if saved and not colour then
				colour = Square(after, backX + 25 + math.ceil(was:GetStringWidth()) + 5, y + NAME - 6.5, 22, 13)
				row.corners[#row.corners + 1] = colour.Ground
			end
			if saved then
				colour:Paint(saved)
			end
			if colour then
				colour:SetShown(saved ~= nil)
			end
		end
		seen:Go(row.changed and 1 or 0)
	end
end

-- A line: that, and its control at the right.
local LIT = 0.07 -- how much whiter it is under the mouse
local function MakeRow(page, row)
	local spec, height = row.spec, row.full
	local frame = page:Part("Button", height)
	row.frame, row.height = frame, height
	row.left, row.right = row.left or X, row.right or R
	if not row.cell then
		row.rule = At(Solid(frame, "ARTWORK", C.line), frame, 0, 0, PAGE, 1)
	end
	local light = Solid(frame, "BACKGROUND", C.white, LIT)
	light:SetAllPoints()
	light:Hide()
	row.hot = M.Spring(function(share)
		light:SetAlpha(share)
		light:SetShown(share > 0)
		for _, Ground in ipairs(row.corners or {}) do -- what is round on it has its corners in the colour of the line
			Ground(D.Mix(C.panel, C.white, LIT * share))
		end
	end, 0.01, 0)
	row.control = CreateFrame("Frame", nil, frame)
	row.control:SetAllPoints()
	local Write = Name(row, frame, row.cell and CELL.name - NAME or height / 2)
	row:Hover(frame)
	local Control = CONTROLS[spec.kind](row)
	function row:Refresh()
		Write()
		Control()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Pictures to choose from
------------------------------------------------------------------------------------------------------------------------
local BETWEEN = 12 -- the gap between two
local FIRST, NAMED = 56, 40 -- from the top of the block to the first row of them, and from the foot of one row to the next
local ROUND = 6 -- their corners

-- Of a setting's pictures: how many in a row, how wide and how tall they are, and from one row to the next.
local function Grid(spec)
	local columns, tall = spec.columns or 4, spec.tall or 68
	return columns, (WIDTH - (columns - 1) * BETWEEN) / columns, tall, tall + NAMED
end

-- How tall the block of a setting is, with as many as there are to choose from now.
local function TallOf(spec)
	local columns, _, _, down = Grid(spec)
	return FIRST + math.ceil(#O.Options(spec) / columns) * down
end

-- Some of them on `parent`, for the setting of `row`. Their names stand under them, and count as on them. tiles:Look(from, to, spare) says
-- which part of the block is in view: only the pictures there are drawn and kept up to date.
local function Tiles(parent, row, options)
	local spec = row.spec
	local columns, wide, tall, down = Grid(spec)
	local framed = spec.picture == "border" or spec.bare -- those have an edge and corners of their own
	local round = framed and 13 or ROUND
	local tiles = { marker = D.Marker(parent, round), spec = spec }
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
	for index, option in ipairs(options) do
		local x = X + (index - 1) % columns * (wide + BETWEEN)
		local y = FIRST + math.floor((index - 1) / columns) * down
		local tile = At(CreateFrame("Button", nil, parent), parent, x, y, wide, tall)
		tile.choice, tile.x, tile.y = option[1], x, y
		M.Reach(tile, 0, 0, 0, 24)
		tile.face = At(CreateFrame("Frame", nil, tile), tile, 0, 0, wide, tall)
		tile.face:SetClipsChildren(true)
		local rim = CreateFrame("Frame", nil, tile)
		rim:SetAllPoints()
		rim:SetFrameLevel(tile:GetFrameLevel() + 41) -- over a small tracker
		if not spec.bare then
			D.RoundOff(rim, round, C.panel)
		end
		local edge = D.Ring(rim, round, 1)
		local name = Text(tile, "GameFontHighlight", 13, 1, C.item)
		name:SetPoint("CENTER", tile, "BOTTOM", 0, -16)
		name:SetJustifyH("CENTER")
		name:SetWordWrap(false)
		name:SetText(option[2])
		tile.name = name
		local function Shade() -- its name is gold when it is the one in use, brighter under the mouse
			local lit, hot = tile.lit.x or 0, tile.hot.x
			name:SetTextColor(D.Mix({ D.Mix(C.item, C.white, hot) }, C.gold, lit))
			edge:Color({ D.Mix(C.black, C.soft, hot * (1 - lit)) }, framed and hot * (1 - lit) or 1)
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
				O.PointAt(tiles)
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
		tiles[index] = tile
	end
	tiles.Nudge = D.Steps(tiles, columns, Picked, function(index)
		O.Choose(spec, tiles[index].choice)
	end, Words)
	local first, last = 0, 0 -- what is in view
	local function Draw(tile)
		tile.stale = nil
		if not tile.drawn then
			tile.drawn = true
			O.PICTURES[spec.picture](tile, tile.choice, wide, tall)
		end
		if tile.paint then
			tile.paint()
		end
	end
	function tiles:Look(from, to)
		first, last = from, to
		for _, tile in ipairs(tiles) do
			if tile.stale and tile.y < to and tile.y + tall > from then
				Draw(tile)
			end
		end
	end
	function tiles:Ahead() -- draws one that isn't in view yet; says whether there was any
		for _, tile in ipairs(tiles) do
			if not tile.drawn then
				Draw(tile)
				return true
			end
		end
	end
	function tiles:Refresh()
		local at = Picked()
		for index, tile in ipairs(tiles) do
			tile.lit:Go(index == at and 1 or 0)
			tile.stale = true
		end
		tiles:Look(first, last)
		local tile = tiles[at]
		if tile then
			tiles.marker:To(tile.x, tile.y, wide, tall)
		else
			tiles.marker:To()
		end
	end
	return tiles
end

-- A setting with its pictures. What there is to choose from goes by the module, so each has pictures of its own.
local function MakePictures(page, row)
	local spec, frame = row.spec, page:Part("Frame", FIRST)
	frame:SetClipsChildren(true) -- with another module it can be on its way to being taller, or less so
	if frame.SetMouseMotionEnabled then -- it says what it is under the mouse, and is nothing to click
		frame:SetMouseMotionEnabled(true)
		frame:SetMouseClickEnabled(false)
	end
	row.frame, row.clips, row.left = frame, true, X
	row.rule = At(Solid(frame, "ARTWORK", C.line), frame, 0, 0, PAGE, 1)
	row.hot = M.Spring(function() end, 0.01, 0) -- the pictures light up, not all of it
	row.control = CreateFrame("Frame", nil, frame)
	row.control:SetAllPoints()
	local Write = Name(row, frame, 26)
	row:Hover(frame)
	local made, shown = {}, nil
	local turn = M.Turn(function(holder, alpha, drop)
		At(holder, row.control, 0, drop)
		holder:SetAlpha(alpha)
	end)
	function row:Refresh()
		Write()
		local key = Q.ThemeKey()
		local holder = made[key]
		if not holder then
			holder = At(CreateFrame("Frame", nil, row.control), row.control, 0, 0, PAGE, TallOf(spec))
			holder:Hide()
			holder.tiles = Tiles(holder, row, O.Options(spec))
			made[key] = holder
		end
		if holder ~= shown then -- it wasn't kept up to date while it was hidden
			M.Still(holder.tiles.Refresh, holder.tiles)
		else
			holder.tiles:Refresh()
		end
		shown, row.tiles = holder, holder.tiles
		turn:To(holder)
	end
	function row:Look(from, to)
		row.tiles:Look(from, to)
	end
	function row:Ahead()
		return row.tiles:Ahead()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- What opens under a line
------------------------------------------------------------------------------------------------------------------------
-- Each gives a body its Refresh(), which makes and refreshes what is on it. FULL is how tall they are.
local BODIES, FULL = {}, {}

-- The colours for a setting: the module's own (for quest names, after the one by how hard they are), some to pick from, and any at all.
local PALETTE = { "d9b04a", "ffd100", "f2dfa0", "dca77f", "c27a4a", "e89b2e", "ede6d6", "cccccc", "8ec9f0", "1f9eff", "4fd1b5", "1aff1a",
	"e88fa0", "b79cf0", "2f7fe0", "a96be0" }
local HUES = { { 1, 0.2, 0.2 }, { 1, 0.85, 0.2 }, { 0.3, 0.95, 0.35 }, { 0.2, 0.85, 0.95 }, { 0.35, 0.45, 1 },
	{ 0.95, 0.35, 0.9 }, { 1, 0.2, 0.2 } } -- across the one for any colour
local MOST, SWATCH, APART = 18, 28, 8 -- how many in the line, how tall they are, and between two
FULL.colour = SWATCH + 20
function BODIES.colour(row, body)
	local spec, squares = row.spec, nil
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
		squares, marker = {}, D.Marker(body.frame, 4)
		body.squares = squares
		local choices = { "own" }
		if spec.first then
			table.insert(choices, 1, spec.first[1])
		end
		for _, hex in ipairs(PALETTE) do
			if #choices < MOST - 1 then
				choices[#choices + 1] = hex
			end
		end
		squares.any = O.HasWheel()
		choices[#choices + 1] = squares.any and "any" or nil
		local width = (WIDTH - (MOST - 1) * APART) / MOST
		for index, choice in ipairs(choices) do
			local x, y = X + (index - 1) * (width + APART), 5
			local square = Square(body.frame, x, y, width, SWATCH, "Button")
			square.choice, square.x, square.y, square.width = choice, x, y, width
			M.Reach(square, APART / 2, APART / 2, 5, 12) -- no gap between two of them
			local hot -- a thin line round it, made the first time the mouse is on it
			local function Hot(on, now)
				if on and not hot then
					local rim = CreateFrame("Frame", nil, square)
					rim:SetPoint("TOPLEFT", -3, 3)
					rim:SetPoint("BOTTOMRIGHT", 3, -3)
					local line = D.Ring(rim, 7, 1)
					line:Color(C.soft)
					hot = D.Glow(line)
				end
				if hot then
					hot:Go(on and 1 or 0, now)
				end
			end
			local hint = choice == "own" and "own" or choice == "any" and "Custom colour" or nil
			square:SetScript("OnEnter", function()
				M.Later(square, function()
					Hot(Picked() ~= index)
					O.PointAt(control, hint == "own" and "Module default" or hint)
					if choice ~= "any" then
						O.Try(spec, Hex(square))
					end
				end)
			end)
			square:SetScript("OnLeave", function()
				M.Later(square, function()
					Hot(false)
					O.PointAway(control)
					O.Untry()
				end)
			end)
			square:SetScript("OnHide", function()
				Hot(false, true)
				O.PointAway(control)
			end)
			local press = D.Sinking(square, marker)
			if choice == "any" then
				for piece = 1, #HUES - 1 do
					local from, to = HUES[piece], HUES[piece + 1]
					local texture = At(Solid(square, "BACKGROUND", C.white, 1, 1), square, (piece - 1) * width / 6, 0, width / 6, SWATCH)
					Q.Paint.Gradient(texture, "HORIZONTAL", from[1], from[2], from[3], 1, to[1], to[2], to[3], 1)
				end
				D.Pressable(square, press, function()
					O.OpenWheel(spec)
				end)
			else
				D.Pick(square, function()
					Hot(false)
					if O.Get(spec) ~= Hex(square) then
						O.Choose(spec, Hex(square))
					end
				end, press, Words)
			end
			squares[index] = square
		end
		control.Nudge = D.Steps(squares, MOST, Picked, function(index)
			if squares[index].choice ~= "any" then
				O.Choose(spec, Hex(squares[index]))
			end
		end, Words)
	end
	function body:Refresh()
		if not squares then
			Make()
		end
		for _, square in ipairs(squares) do
			if square.choice ~= "any" then
				square:Paint(not (spec.first and square.choice == spec.first[1]) and Q.HexColor(Hex(square)) or nil)
			end
		end
		local square = squares[Picked() or 0]
		if square then
			marker:To(square.x, square.y, square.width, SWATCH)
		else
			marker:To()
		end
	end
end

-- The colours a title can have, each on its stone, with their names.
local STONES = { columns = 7, tall = 26, gap = 10, down = 52, top = 4 }
FULL.stone = 2 * STONES.down + 12
function BODIES.stone(row, body)
	local spec, tiles, marker = row.spec, nil, nil
	local control = { spec = spec }
	local wide = (WIDTH - (STONES.columns - 1) * STONES.gap) / STONES.columns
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
	local function Make()
		tiles, marker = {}, D.Marker(body.frame, 4)
		body.tiles = tiles
		for index, option in ipairs(O.Options(spec)) do
			local x = X + (index - 1) % STONES.columns * (wide + STONES.gap)
			local y = STONES.top + math.floor((index - 1) / STONES.columns) * STONES.down
			local tile = Square(body.frame, x, y, wide, STONES.tall, "Button")
			tile.choice, tile.x, tile.y = option[1], x, y
			M.Reach(tile, STONES.gap / 2, STONES.gap / 2, 4, 20)
			F.NewStone(tile, wide, STONES.tall):Paint(option[1])
			local name = Text(tile, "GameFontHighlight", 12, 1, C.item)
			name:SetPoint("CENTER", tile, "BOTTOM", 0, -11)
			name:SetText(option[2])
			local function Shade()
				name:SetTextColor(D.Mix({ D.Mix(C.item, C.white, tile.hot.x) }, C.gold, tile.lit.x or 0))
			end
			tile.hot, tile.lit = M.Spring(Shade, 0.01, 0), M.Spring(Shade, 0.01)
			tile:SetScript("OnEnter", function()
				M.Later(tile, function()
					tile.hot:Go(1)
					O.PointAt(control)
					O.Try(spec, tile.choice)
				end)
			end)
			tile:SetScript("OnLeave", function()
				M.Later(tile, function()
					tile.hot:Go(0)
					O.PointAway(control)
					O.Untry()
				end)
			end)
			tile:SetScript("OnHide", function()
				tile.hot:Go(0, true)
				O.PointAway(control)
			end)
			D.Pick(tile, function()
				if O.Get(spec) ~= tile.choice then
					O.Choose(spec, tile.choice)
				end
			end, D.Sinking(tile, marker), Words)
			tiles[index] = tile
		end
		control.Nudge = D.Steps(tiles, STONES.columns, Picked, function(index)
			O.Choose(spec, tiles[index].choice)
		end, Words)
	end
	function body:Refresh()
		if not tiles then
			Make()
		end
		local at = Picked()
		for index, tile in ipairs(tiles) do
			tile.lit:Go(index == at and 1 or 0)
		end
		local tile = tiles[at or 0]
		if tile then
			marker:To(tile.x, tile.y, wide, STONES.tall)
		else
			marker:To()
		end
	end
end

-- Before everything is reset.
FULL.reset = 52
function BODIES.reset(_, body)
	function body:Refresh()
		if body.keep then
			return
		end
		Say(body.frame, 14.5, X, 13, 1, "This resets your tracker right away. You can undo it.", C.ink)
		body.reset = D.Button(body.frame, R - 120, 4, 120, 32, "Reset", function()
			O.OpenLine(nil)
			D.Command(Q.ResetSettings, "All settings, reset", true)
		end)
		body.keep = D.Button(body.frame, R - 248, 4, 120, 32, "Cancel", function()
			O.OpenLine(nil)
		end)
	end
end

-- What is under `row`, shown while that line is open. It shows as much as it has room for.
local function MakeBody(page, row)
	local body = row.body
	body.frame, body.clips = page:Part("Frame", 1), true
	body.frame:SetClipsChildren(true)
	-- While the line waits for its switch, what is under it is out of reach too.
	local cover = CreateFrame("Button", nil, body.frame)
	cover:SetAllPoints()
	cover:SetFrameLevel(body.frame:GetFrameLevel() + 45)
	body.cover = cover
	row:Hover(cover)
	BODIES[body.kind](row, body)
	local Refresh = body.Refresh
	function body:Refresh()
		cover:SetShown(row.waits ~= nil)
		Refresh(body)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- A heading over what belongs together, or with a note at its right over a whole part of the page
------------------------------------------------------------------------------------------------------------------------
local function MakeHeading(page, heading)
	local frame = page:Part("Frame", heading.full)
	heading.frame = frame
	heading.rule = At(Solid(frame, "ARTWORK", C.line), frame, 0, 0, PAGE, 1)
	if heading.tracker then -- the sign of the button that leads to all of them
		local sign = At(frame:CreateTexture(nil, "ARTWORK"), frame, X, 23.2, 16, 16)
		sign:SetTexture(D.MEDIA .. "Sliders")
		sign:SetVertexColor(C.gold[1], C.gold[2], C.gold[3])
	end
	if heading.note then
		Say(frame, 14.5, heading.tracker and X + 24 or X, 24, 1, heading.words, C.gold)
		D.SayRight(frame, 13, PAGE - 24, 25, 1, heading.note, C.soft)
	else
		Say(frame, 13, X, 19.5, 1, heading.words, C.soft)
	end
	function heading:Refresh() end
end

------------------------------------------------------------------------------------------------------------------------
-- What stands over the pages, the same for all of them: the name of the open one and what is under that. And the bar at their right, for
-- how far that one is rolled.
------------------------------------------------------------------------------------------------------------------------
O.PAGE_HEAD = 64 -- how tall it is
O.SEARCH = 236 -- how wide the search box in it is
local BOTTOM = 8 -- under the last part, where there is more than fits
local OVER = 70 -- how many levels what lies over a page is above it

-- On `parent`, `x` right and `y` down, over pages `room` tall. head.page is the one it is for: only that says anything to it.
function O.NewHead(parent, x, y, room)
	local frame, head = At(CreateFrame("Frame", nil, parent), parent, x, y, PAGE, O.PAGE_HEAD), {}
	head.title = Say(frame, 20, X, 16, 1, nil, C.title)
	head.title:SetWidth(PAGE - X - 24 - O.SEARCH - 16) -- the search box is at its right
	head.sub = Say(frame, 13, X, 41.5, 1, nil, C.soft)
	At(Solid(frame, "BORDER", C.line), frame, 0, O.PAGE_HEAD, PAGE, 1)
	local track = At(CreateFrame("Frame", nil, frame), frame, PAGE - 12, O.PAGE_HEAD + 8, 4, room - 16)
	Solid(track, "BACKGROUND", C.field):SetAllPoints()
	local thumb = Solid(track, "ARTWORK", C.thumb)
	thumb:SetWidth(4)
	track:SetFrameLevel(frame:GetFrameLevel() + OVER + 10)
	track:Hide()
	-- share: how much of it shows, of a page `tall` units long that is rolled `offset` down, with `room` of it in view.
	function head:Bar(offset, tall, share, room)
		local long = room - 16
		track:SetHeight(long)
		track:SetAlpha(share)
		track:SetShown(share > 0)
		local range = math.max(0, tall - room)
		local size = math.max(24, long * room / (room + range))
		thumb:SetHeight(size)
		thumb:SetPoint("TOPLEFT", 0, range > 0 and -(long - size) * math.min(1, offset / range) or 0)
	end
	return head
end

------------------------------------------------------------------------------------------------------------------------
-- A page
------------------------------------------------------------------------------------------------------------------------
local NOTCH = 2 * ROW -- one step of the wheel goes two lines
local SPARE = ROW -- how far past what is in view parts are made: a controller goes to the next one there is

-- What stays in view under a page, however far that is rolled: `ids`, one with a whole line, more of them side by side. Which of them there are
-- goes by the module and the background, and the two take each other's place where they stand.
local function NewFoot(page, ids)
	local frame = At(CreateFrame("Frame", nil, page.frame), page.frame, 0, page.room, PAGE, CELL.tall)
	frame:SetFrameLevel(page.frame:GetFrameLevel() + OVER) -- what is rolled past the foot lies under it, and must not get its clicks
	frame:SetClipsChildren(true)
	At(Solid(frame, "ARTWORK", C.line), frame, 0, 0, PAGE, 1)
	local foot, made, shown = { frame = frame }, {}, nil
	local turn = M.Turn(function(holder, alpha, drop)
		At(holder, frame, 0, drop)
		holder:SetAlpha(alpha)
	end)
	local function Make(list)
		local holder = At(CreateFrame("Frame", nil, frame), frame, 0, 0, PAGE, CELL.tall)
		holder:Hide()
		holder.rows = {}
		local wide = (WIDTH - (#list - 1) * CELL.gap) / #list
		for index, spec in ipairs(list) do
			local left = X + (index - 1) * (wide + CELL.gap)
			local from, to = index == 1 and 0 or left - CELL.gap / 2, index == #list and PAGE or left + wide + CELL.gap / 2
			local row = { spec = spec, full = CELL.tall, cell = #list > 1, left = left - from, right = left - from + wide }
			MakeRow({ Part = function(_, kind, tall)
				return At(CreateFrame(kind, nil, holder), holder, from, 0, to - from, tall)
			end }, row)
			if row.rule then
				row.rule:Hide() -- there is one already
			end
			holder.rows[spec.id] = row
		end
		return holder
	end
	function foot:Refresh()
		local list, key = {}, ""
		for _, id in ipairs(ids) do
			if O.Applies(O.SETTINGS[id]) then
				list[#list + 1], key = O.SETTINGS[id], key .. " " .. id
			end
		end
		made[key] = made[key] or Make(list)
		local holder = made[key]
		for _, row in pairs(holder.rows) do
			if holder ~= shown then -- it wasn't kept up to date while it was hidden
				M.Still(row.Refresh, row)
			else
				row:Refresh()
			end
		end
		shown, foot.rows = holder, holder.rows
		turn:To(holder)
	end
	return foot
end

-- The end of a page that has more past it: there it fades into its ground. `below`: at its foot. fade:To(share, tint): how much of it shows,
-- and how much of the ground there is that of Tracker settings.
local FADE = 40 -- how tall, and over how much rolling it comes and goes
local function NewFade(over, y, below)
	local fade = At(over:CreateTexture(nil, "ARTWORK"), over, 0, y, PAGE, FADE)
	fade:SetColorTexture(1, 1, 1, 1)
	return { texture = fade, To = function(_, share, tint)
		fade:SetShown(share > 0)
		if share > 0 then
			local r, g, b = D.Mix(C.panel, C.tracker, tint)
			local foot, top = below and share or 0, below and 0 or share
			Q.Paint.Gradient(fade, "VERTICAL", r, g, b, foot, r, g, b, top)
		end
	end }
end

local function Within(share)
	return math.max(0, math.min(1, share))
end

-- On `parent`, `x` right and `y` down, `room` tall, as `info` in O.PAGES has it. sub() says what stands under its name, in `head`.
function O.NewPage(parent, info, x, y, room, head, sub)
	local page = { info = info, name = info.name, room = room, offset = 0, range = 0, to = 0, items = {}, rows = {} }
	local frame = At(CreateFrame("Frame", nil, parent), parent, x, y, PAGE, room)
	frame:SetFrameLevel(parent:GetFrameLevel() + 3)
	frame:SetClipsChildren(true)
	frame:Hide()
	page.frame = frame
	if info.pinned then
		room = room - CELL.tall
		page.room = room
	end
	local view = At(CreateFrame("Frame", nil, frame), frame, 0, 0, PAGE, room)
	view:SetClipsChildren(true)
	local inner = CreateFrame("Frame", nil, view)
	inner:SetSize(PAGE, 10)
	-- Under what is the same in every module there is the ground of Tracker settings, down to the end.
	local ground = Solid(inner, "BACKGROUND", C.tracker)
	ground:Hide()
	page.ground = ground
	local over = CreateFrame("Frame", nil, view)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + OVER)
	page.fades = { NewFade(over, 0), NewFade(over, room - FADE, true) }
	local function Edges(offset, tall, from)
		local shared = info.group == "tracker"
		ground:SetShown(from ~= nil)
		if from then
			At(ground, inner, 0, from, PAGE, math.max(tall, offset + room) - from + 1)
		end
		page.fades[1]:To(Within(offset / FADE), shared and 1 or from and Within((offset - from) / FADE) or 0)
		page.fades[2]:To(Within((tall - room - offset) / FADE), shared and 1 or from and Within((offset + room - from) / FADE) or 0)
	end
	-- A frame for a part of it. It has a place from the start, since what is on it has no size without one.
	function page:Part(kind, tall)
		return At(CreateFrame(kind, nil, inner), inner, 0, 0, PAGE, tall)
	end

	-- Makes what isn't in view yet, one thing in each picture, while nothing else is going on: so it is there when it comes into view.
	local function Ahead()
		if head.page ~= page or not frame:IsVisible() or page.moves:Moving() or M.Holding() then
			return
		end
		for _, item in ipairs(page.items) do
			local new = item.on and not item.frame
			if new then
				item:Make()
				item.frame:Hide()
				M.Still(item.Refresh, item)
			end
			if new or item.on and item.Ahead and item:Ahead() then
				M.After(page, 0, Ahead)
				return
			end
		end
	end

	-- How far it is rolled and how much of its bar shows, and then for each part how tall it is now and how much of it shows.
	page.moves = M.Springs(function(offset, bar, ...)
		offset = math.max(0, offset)
		page.offset = offset
		inner:SetPoint("TOPLEFT", 0, Q.Tracker.SnapToPixels(inner, offset, true))
		local y, from = 0, nil
		for index, item in ipairs(page.items) do
			local tall, share = select(2 * index - 1, ...), M.Seen(select(2 * index, ...) / M.WHOLE)
			from = from or item.tracker and share > 0 and y or nil
			local shows = share > 0 and y + tall > offset - SPARE and y < offset + room + SPARE
			if shows then
				if not item.frame then
					item:Make()
				end
				local part = item.frame
				part:SetPoint("TOPLEFT", inner, "TOPLEFT", 0, y > 0 and -Q.Tracker.SnapToPixels(part, y, true) or 0)
				if item.clips then
					part:SetHeight(math.max(1, tall))
				end
				item.share = share
				part:SetAlpha(share * (item.dim or 1))
				part:Show()
				if item.stale and item.on then -- it comes into view as it is by now
					item.stale = nil
					M.Still(item.Refresh, item)
				end
				if item.rule then
					item.rule:SetShown(not item.first)
				end
				if item.Look then
					item:Look(offset - SPARE - y, offset + room + SPARE - y)
				end
			elseif item.frame then
				item.frame:Hide()
				item.stale = true
			end
			item.there = shows
			y = y + tall
		end
		if head.page == page then
			head:Bar(offset, y + BOTTOM, M.Seen(bar / M.WHOLE), room)
		end
		Edges(offset, y + (page.range > 0 and BOTTOM or 0), from)
		M.After(page, 0.1, Ahead)
	end, 0.05)

	local wanted = {}
	local function Send()
		wanted[1], wanted[2] = page.to, page.range > 0 and M.WHOLE or 0
		page.moves:Go(wanted)
	end

	-- One step of the wheel; steps that come quickly add up.
	function page:Roll(delta, by)
		page.to = math.max(0, math.min(page.range, page.to - delta * (by or NOTCH)))
		Send()
	end
	-- It stays where it is on its way.
	function page:Stay()
		if page.to ~= page.offset and page.moves.x then
			page.to = page.offset
			page.moves:Put(1, page.offset)
			Send()
			if page.to > page.range then -- a line was closing
				M.Later(page, function()
					page:Refresh()
				end)
			end
		end
	end
	-- Has a part of it in view, clear of where the page fades, `under` with it. Returns where that is, to be sent for.
	local function Reach(part, under)
		local top, foot
		local y = 0
		for index, item in ipairs(page.items) do
			top = item == part and y or top
			y = y + wanted[2 * index + 1]
			foot = (item == part or item == under) and y or foot
		end
		return top and math.max(0, math.min(top - FADE, page.range, math.max(page.to, foot + FADE - room))) or page.to
	end
	function page:Bring(id)
		page.to = Reach(page.rows[id])
		Send()
	end

	-- What is on it, from the top down.
	function page:SetItems(items)
		local on = {}
		for _, item in ipairs(items) do
			on[item] = true
		end
		for _, item in ipairs(page.items) do
			if not on[item] then
				item.on = nil
				if item.frame then
					item.frame:Hide()
					item.there, item.stale = false, true
				end
			end
		end
		page.items, page.moves.x, wanted = items, nil, {}
	end

	-- The line for a setting, and what opens under it.
	function page:Row(id)
		local row = page.rows[id]
		if not row then
			local spec = O.SETTINGS[id]
			local pictures = spec.kind == "pictures"
			row = { spec = spec, name = spec.kind == "colour" and not info.overview and spec.long or nil, full = info.row or ROW, Make = function(self)
				(pictures and MakePictures or MakeRow)(page, self)
			end }
			function row:Wanted() -- whether it is on the page now
				if pictures then
					row.full = TallOf(spec)
				end
				return O.Applies(spec, info)
			end
			local kind = id == "reset" and "reset" or spec.kind
			if BODIES[kind] then
				local body = { kind = kind, full = FULL[kind], share = 1, Make = function()
					MakeBody(page, row)
				end }
				body.always = kind == "stone" -- with nothing to press: it is there while its setting counts
				function body:Wanted()
					return O.open == id or body.always and O.Applies(spec, info) and not O.Why(spec)
				end
				function body:Dim(alpha)
					body.dim = alpha
					if body.frame then
						body.frame:SetAlpha(body.share * alpha)
					end
				end
				row.body, body.row = body, row
			end
			page.rows[id] = row
		end
		return row
	end
	-- `tracker`: over what is the same in every module, on a page of one.
	function page:Heading(words, note, tracker)
		return { words = words, note = note, tracker = tracker, heading = true, full = note and 44 or 36, Wanted = function()
			return true
		end, Make = function(heading)
			MakeHeading(page, heading)
		end }
	end

	-- Brings it up to date with the settings.
	function page:Refresh()
		if page.Arrange then
			page:Arrange()
		end
		if head.page == page then
			head.title:SetText(page.name)
			head.sub:SetText(sub())
		end
		if page.foot then
			page.foot:Refresh()
		end
		local tall, first, opened = 0, true, nil -- no rule above the first line under a heading, nor at the top, where there is one
		for index, item in ipairs(page.items) do
			item.on, item.stale = item:Wanted(), true
			if item.on then
				item.first, first = first, item.heading == true
				tall = tall + item.full
				opened = item.row and not item.always and item or opened
				if item.there and page.moves.x then
					item.stale = nil
					item:Refresh()
				end
			end
			wanted[2 * index + 1], wanted[2 * index + 2] = item.on and item.full or 0, item.on and M.WHOLE or 0
		end
		page.range = tall > room and tall + BOTTOM - room or 0
		-- What opened comes into view, and nothing is left past the end.
		if page.opened and opened then
			page.to = Reach(opened.row, opened)
		elseif page.to > page.range then
			if M.Holding() then -- not from under the hand
				M.Later(page, function()
					page:Refresh()
				end)
			else
				page.to = page.range
			end
		end
		page.opened = nil
		Send()
		page.moves.apply(unpack(page.moves.x)) -- what came or changed without anything having to move
	end
	if info.pinned then
		page.foot = NewFoot(page, info.pinned)
	end
	return page
end

-- One of O.PAGES.
function O.NewSettingsPage(parent, info, x, y, room, head)
	local shared = false -- whether something on it is the same in every module
	local page = O.NewPage(parent, info, x, y, room, head, function()
		return info.group == "tracker" and "Changes here are the same in every module"
			or shared and "Only changes " .. O.ModuleName() .. ", except under " .. O.TRACKER or "Changes here stay in " .. O.ModuleName()
	end)
	local items, pinned = {}, {}
	for _, id in ipairs(info.pinned or {}) do
		pinned[id] = true
	end
	for _, entry in ipairs(info.rows) do
		if type(entry) == "table" then
			items[#items + 1], shared = page:Heading(entry.block, entry.note, entry.tracker), shared or entry.tracker
		elseif not pinned[entry] then
			local row = page:Row(entry)
			items[#items + 1] = row
			items[#items + 1] = row.body
		end
	end
	page:SetItems(items)
	return page
end

------------------------------------------------------------------------------------------------------------------------
-- What was found: the settings themselves, to be changed on the spot
------------------------------------------------------------------------------------------------------------------------
-- `open`: whose settings are searched, "module" or "tracker"; a module's page has those of the tracker after its own. page.none: whether
-- what is open has nothing that fits.
function O.NewFoundPage(parent, x, y, room, head, open)
	local page, sub
	page = O.NewPage(parent, { name = "", group = open }, x, y, room, head, function()
		return sub
	end)
	local heads, last, shown = {}, nil, nil
	local function Head(key, ...)
		heads[key] = heads[key] or page:Heading(...)
		return heads[key]
	end
	function page:Arrange()
		local typed = O.Typed()
		local module, sides = O.ModuleName(), O.FindSettings(typed)
		local items, list, said, count = {}, {}, {}, 0
		page.none = false
		for _, side in ipairs(open == "module" and { "module", "tracker" } or { "tracker" }) do
			local name = side == "module" and module or O.TRACKER
			local groups = sides[side]
			local many = groups.count
			page.none = page.none or side == open and many == 0
			count = count + many
			said[#said + 1] = (many > 0 or side == open) and (many > 0 and many or "None") .. " in " .. name or nil
			if many > 0 then
				items[#items + 1] = Head(name, name, side == "module" and "Changes only " .. name or "The same in every module",
					side == "tracker" and open == "module")
				list[#list + 1] = name
			end
			for _, group in ipairs(groups) do
				items[#items + 1] = Head(group.page, group.page.name)
				for _, spec in ipairs(group) do
					local row = page:Row(spec.id)
					list[#list + 1] = spec.id
					items[#items + 1] = row
					items[#items + 1] = row.body
				end
			end
		end
		sub = count > 0 and table.concat(said, ", ") or "No settings found in " .. (open == "module" and module or O.TRACKER)
		local all = table.concat(list, " ")
		if typed == last and all == shown then -- another module, or another choice, can have other settings
			return
		end
		page.to = typed == last and page.to or 0
		last, shown = typed, all
		page.name = '"' .. typed .. '"'
		page:SetItems(items)
	end
	return page
end
