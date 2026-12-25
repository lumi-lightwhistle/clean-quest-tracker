-- Clean Quest Tracker: the settings window. The pages are listed at the left; the middle is a tracker with the settings in use, where every
-- part can be clicked to come to its settings; the open page is at the right, and Undo and Done are along the bottom.
--
-- What is on the pages is in OptionsPages.lua, how they are drawn in OptionsRows.lua, the tracker in OptionsSample.lua, making and undoing
-- a change in OptionsDraw.lua. Here is what holds them together: which page and line are open, what the mouse is on, and what is tried.

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local D, M = O.Draw, O.Motion
local C, At, Solid, Outline, Recolor, Text, Say = D.C, D.At, D.Solid, D.Outline, D.Recolor, D.Text, D.Say

local WIDTH, HEIGHT = 980, 720
local LIST, STAGE, FOOT = 184, 366, 56 -- how wide the list and the middle are, and how tall the bottom
local PAGE_X = LIST + STAGE + 16
local SAMPLE = 346 -- the tracker in the middle, with room for its border
local SCROLL = M.SCROLL

local panel, sample, box
local pages = {} -- by id, and `changes` and `found`
local showing, shown -- the page on show, and which it is
local on = D.on -- on.control: what the mouse is on

------------------------------------------------------------------------------------------------------------------------
-- The line under the tracker
------------------------------------------------------------------------------------------------------------------------
local HINT, STEP = 60, 20 -- how tall its place is, and a line of it
local BACK = 0.14 -- seconds before it goes back to what it says by itself: between two things there can be a gap
local hint, hintLines = nil, {}
local pointed -- what is said of what the mouse is on: { words, lit, live }

local function Idle()
	if not Q.db.locked then
		return "This is a preview. Drag your tracker by its title bar, or resize it by a corner"
	elseif not Q.db.enabled then
		return "The tracker is disabled. Enable it on the General page"
	end
	return "Click a part of the preview to open its settings"
end

local function WriteHint()
	local said = pointed and (pointed.live and pointed.live() or pointed.words)
	local words, color, alpha = said or Idle(), C.white, said and 1 or 0.85
	if InCombatLockdown() and T.ItemCount() > 0 then -- a fight holds the list back only for its item buttons
		words, alpha = "In combat: your tracker updates once it ends", 1
	elseif pointed and pointed.lit then
		color = C.accent
	end
	local lines = D.Lines(hint.probe, STAGE - 40, words)
	for index = 1, math.max(#lines, #hintLines) do
		local line = hintLines[index]
		if not line then
			line = Text(hint, "GameFontHighlight", 13.5)
			line:SetWordWrap(false)
			line:SetJustifyH("CENTER")
			hintLines[index] = line
		end
		line:SetPoint("CENTER", hint, "CENTER", 0, ((#lines + 1) / 2 - index) * STEP)
		line:SetText(lines[index] or "")
		line:SetTextColor(color[1], color[2], color[3], alpha)
	end
end

-- Says something of what the mouse is on, or with nothing goes back. `lit`: it is a part of the tracker. `live`: a function, for words that
-- go by the setting.
local function Hint(words, lit, live)
	if words or live then
		M.Drop(hint)
		pointed = { words = words, lit = lit, live = live }
		WriteHint()
	else
		M.After(hint, BACK, function()
			pointed = nil
			WriteHint()
		end)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker in the middle: what is chosen, or what the mouse is on
------------------------------------------------------------------------------------------------------------------------
local trial -- a choice under the mouse: { spec, choice }

function O.PaintSample()
	if not (panel and panel:IsVisible()) then -- the mouse can leave a choice after the window closed under it
		return
	end
	local values, other = {}, nil
	if trial and trial.spec.id ~= "theme" then
		for key, value in pairs(O.Values(trial.spec, trial.choice)) do
			if Q.IsLook(key) then
				values[key] = value
			else
				other = other or {}
				other[key] = value
			end
		end
	end
	local spec = showing.looked
	local show = spec and spec.show
	sample:Paint(Q.Resolve(trial and trial.spec.id == "theme" and trial.choice or Q.ThemeKey(), values), { other = other,
		searched = O.open == "colorSearch" or spec and spec.id == "colorSearch" or nil, hover = show and show.hover and T.HoverStyle() or nil,
		buttons = show and show.buttons })
end

-- Scale is seen on it too. Larger than usual, it starts at the same place and is cut off at the right.
local function ScaleSample()
	local scale = Q.db.scale
	if sample.scale ~= scale then
		At(box, box:GetParent(), (STAGE - SAMPLE * math.min(1, scale)) / 2, 0, SAMPLE * scale, HEIGHT - FOOT - 40)
		O.ScaleSample(sample, scale)
	end
end

-- Shows a choice on it, once the mouse has rested on it a moment.
local looking = M.Rest(function(_, try)
	trial = try
	O.PaintSample()
	if trial and trial.spec.id == "focusEffect" then
		sample:Play()
	end
end, M.TRY)

function O.Try(spec, choice)
	looking.Point(spec.id .. ":" .. tostring(choice), { spec = spec, choice = choice })
end

function O.Untry()
	looking.Point(nil)
end

-- Takes a choice.
function O.Choose(spec, choice)
	trial = nil
	looking.Forget()
	O.Set(spec, choice)
	if spec.id == "focusEffect" then
		sample:Play()
	end
end

-- What a setting shows on it while the mouse is on its line: where its colour is, the buttons of the title bar, letters that match.
local lookingAt = M.Rest(function(spec)
	showing.looked = spec
	sample:Ring(spec and spec.kind == "colour" and spec.id or nil)
	O.PaintSample()
end, { 0, 0, BACK })

------------------------------------------------------------------------------------------------------------------------
-- What the mouse is on
------------------------------------------------------------------------------------------------------------------------
-- `control` is a line, or the pictures or colours under one; control.spec is the setting. `words` is what a part of it says for itself;
-- a line has under its name what it does, so here it says only what is more to know, if anything.
function O.PointAt(control, words)
	local spec = control.spec
	D.Point(control, spec.hl)
	local more = not words and not control.waits and spec.more or nil
	if spec.live then
		Hint(words, false, more)
	else
		Hint(words or type(more) == "function" and more() or more)
	end
	lookingAt.Point((spec.show or spec.kind == "colour") and spec or nil)
end

function O.PointAway(control)
	if on.control == control then
		D.Point(nil)
		Hint(nil)
		lookingAt.Point(nil)
	end
end

-- A part of the tracker in the middle, by the setting it is the place of; nil when the mouse leaves it.
local function PointPart(key)
	M.Later("part", function()
		local part = key and O.PARTS[key]
		D.Point(nil, key and O.SETTINGS[key].hl)
		lookingAt.Now(nil)
		sample:Ring(key)
		Hint(part and (part.colour and "%s: click to change the colour" or "%s: click to open settings"):format(part.name), true)
	end)
end

-- Nothing says that the mouse left something that goes from under it.
local function LetBe()
	trial = nil
	looking.Forget()
	if on.control then
		O.PointAway(on.control)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Which page is open
------------------------------------------------------------------------------------------------------------------------
-- One page takes another's place.
local turn = M.Turn(function(frame, alpha, drop)
	frame:SetPoint("TOPLEFT", PAGE_X, -drop)
	frame:SetAlpha(alpha)
end)

local before = { "theme" } -- what was open before something was searched for: the page and its line

-- Built the first time it is wanted: all of them at once would hold the game up as the window first opens.
local function Ready(key)
	if not pages[key] then
		local width, height = WIDTH - PAGE_X - 1, HEIGHT - FOOT
		if key == "changes" then
			pages[key] = O.NewChangesPage(panel, PAGE_X, width, height)
		elseif key == "found" then
			pages[key] = O.NewFoundPage(panel, PAGE_X, width, height, function()
				return O.Typed(), O.FindSettings(O.Typed())
			end)
		else
			pages[key] = O.NewSettingsPage(panel, O.PAGE[key], PAGE_X, width, height)
		end
	end
	return pages[key]
end

local items = {} -- the pages in the list: { button, label, y } by id
local mark, marked, listed -- where the mark of the open one is, how much of it shows, and its two pieces

-- Opens a page with that line open, or none. `line` can be on the page that is open.
local function Show(key, line)
	local page = Ready(key)
	if page == showing then
		if line then
			O.open, page.opened = line, true
			O.Refresh()
		else
			page:Roll(1, page.offset) -- back to its top
		end
		return
	end
	LetBe()
	showing, shown, O.open = page, key, line
	O.page = O.PAGE[key] and key or nil
	page.opened = line ~= nil
	page:ToTop()
	M.Still(page.Refresh, page, true) -- it isn't kept up to date while it is hidden
	turn:To(page.frame)
	local item = items[key]
	if item then
		mark:Go(item.y, marked.x == 0)
	end
	marked:Go(item and 1 or 0)
	O.PaintSample()
end

-- As the list at the left opens it.
local function Open(key)
	O.CloseSearch()
	local first = O.PAGE[key].first
	local spec = first and O.SETTINGS[first]
	Show(key, showing ~= pages[key] and spec and not (spec.theme and not Q.Look()) and not O.Why(spec) and first or nil)
end
O.Open = Open

-- Opens the line of a setting, or closes the one that is open. `row` is what was clicked for it.
function O.OpenLine(id, row)
	O.open, showing.opened = id, id ~= nil
	M.Wait(row)
	O.Refresh()
end

-- Takes the player to a setting: opens its page and its line, or lights that a moment. `page`: another of its pages.
local LIGHT = 1.2 -- seconds
function O.GoTo(id, page)
	local spec = O.SETTINGS[id]
	local opens = spec.kind == "pictures" or spec.kind == "colour"
	O.CloseSearch()
	local line = opens and id or spec.with
	if line and O.Why(O.SETTINGS[line]) then
		line = nil
	end
	Show(page or O.HOME[id].id, line)
	local row = showing.rows[id]
	if row and row.hot and line ~= id then
		row.hot:Go(1)
		M.After(row.hot, LIGHT, function()
			if on.control ~= row then
				row.hot:Go(0)
			end
		end)
	end
end

function O.ShowChanges()
	O.CloseSearch()
	Show("changes")
end

-- The page on show, for the offline tests.
function O.Showing()
	return showing, shown
end

-- There is something else in the search box.
local function Searched()
	if O.Typed() ~= "" then
		if shown ~= "found" then
			before = { shown, O.open }
			if pages.found then
				pages.found:Forget()
			end
			Show("found")
		else
			O.open = nil
			O.Refresh()
		end
	elseif shown == "found" then
		Show(before[1], before[2])
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The bottom: Undo and the last change, Changed settings, and Done
------------------------------------------------------------------------------------------------------------------------
local foot

local function PaintFoot()
	if not foot then
		return
	end
	local last, any, older, undone = D.LastChange()
	local wide = older and 138 or 100
	foot.word:SetText(older and "Undo older" or "Undo")
	foot.undo:SetWidth(wide)
	foot.undo:SetEnabled(any)
	foot.lit:Go(any and 1 or 0)
	foot.last:SetPoint("TOPLEFT", 30 + wide, -21)
	foot.last:SetText(last and "Last change: " .. last or undone and "Back to how it was when you opened this window" or "")
	local mine, all = O.Changes()
	local count = #mine + #all
	if count > 0 then
		foot.count:SetText(("Changed settings (%d)"):format(count))
		foot.all:SetWidth(foot.count:GetStringWidth() + 20)
	end
	foot.some:Go(count > 0 and 1 or 0)
end
D.WhenChanged(PaintFoot)

local function CreateFoot()
	foot = At(CreateFrame("Frame", nil, panel), panel, 0, HEIGHT - FOOT, WIDTH, FOOT)
	Solid(foot, "BACKGROUND", C.side, 1, 1):SetAllPoints()
	At(Solid(foot, "BORDER", C.accent, 0.22), foot, 0, 0, WIDTH, 1)
	local undo = D.Button(foot, 16, 13, 100, 30, "", nil, D.Undo)
	D.Back(undo, 18, 8, 14, C.white, 0.85)
	foot.undo, foot.word = undo, Say(undo, 13.5, 41, 8, 0.9)
	foot.lit = M.Spring(function(share)
		undo:SetAlpha(0.45 + 0.55 * share)
	end, 0.01)
	foot.last = Say(foot, 13.5, 130, 21, 0.75)
	foot.last:SetWidth(LIST + STAGE - 150)

	local all = At(CreateFrame("Button", nil, foot), foot, PAGE_X + 4, 13, 160, 30)
	foot.all, foot.count = all, Say(all, 13.5, 10, 8, 0.9, "", C.teal)
	local hot = M.Spring(function(share)
		local r, g, b = D.Mix(C.teal, C.tealLit, share)
		foot.count:SetTextColor(r, g, b, 0.9 + 0.1 * share)
	end, 0.01, 0)
	all:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		all:SetScript(script, function()
			hot:Go(0)
		end)
	end
	M.Press(all, O.ShowChanges)
	foot.some = M.Spring(function(alpha)
		all:SetAlpha(alpha)
		all:SetShown(alpha > 0)
	end, 0.01)

	local done = D.Button(foot, WIDTH - 134, 13, 104, 30, "Done", C.accent, function()
		panel:Hide()
	end)
	done:HookScript("OnEnter", function()
		Hint("Changes are saved as you make them")
	end)
	done:HookScript("OnLeave", function()
		Hint(nil)
	end)
	foot.done = done
end

-- Brings the window up to date with the settings; the pages that don't show are when they are opened.
function O.Refresh()
	if panel and panel:IsShown() and showing then
		showing:Refresh()
		ScaleSample()
		O.PaintSample()
		PaintFoot()
		WriteHint()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The wheel, and the arrow keys
------------------------------------------------------------------------------------------------------------------------
-- The wheel rolls the open page. While something is held down it does nothing: the page would go from under the hand.
local rolledX, rolledY -- where the mouse was
function O.Wheel(delta)
	if not M.Holding() then
		rolledX, rolledY = GetCursorPosition()
		showing:Roll(delta)
	end
end

-- Whether the page is being rolled with the mouse lying still: what comes under it then isn't what the wheel is for.
function O.Rolling()
	local x, y = GetCursorPosition()
	return x == rolledX and y == rolledY and (showing.range or 0) > 0
end

-- The arrow keys turn the setting the mouse is on: a slider a step, a choice or a picture to the next, a switch off and on. Every other key
-- goes on to the game, and so do these with nothing to turn. The game doesn't let add-ons decide that in combat, so there the keyboard
-- isn't listened to at all.
local ARROWS = { LEFT = { -1, 0 }, RIGHT = { 1, 0 }, UP = { 0, -1 }, DOWN = { 0, 1 } }
local REPEAT_FIRST, REPEAT = 0.35, 0.06 -- seconds: held down, it goes on
local keys

function O.Listen(fighting)
	if keys then
		local wanted = on.control ~= nil and on.control.Nudge ~= nil and panel:IsShown()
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
	local control = on.control
	if not control or not control.Nudge or control.waits or M.Holding() then
		return false
	end
	return control.Nudge(arrow[1], arrow[2]) and true or false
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
		local arrow, control = ARROWS[key], on.control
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
			if on.control == control and IsKeyDown(key) and not Typing() and not InCombatLockdown() and Turn(arrow) then
				M.After("arrow", REPEAT, Again)
			end
		end
		M.After("arrow", REPEAT_FIRST, Again)
	end)
	keys:RegisterEvent("PLAYER_REGEN_DISABLED")
	keys:RegisterEvent("PLAYER_REGEN_ENABLED")
	keys:SetScript("OnEvent", function(_, event)
		O.Listen(event == "PLAYER_REGEN_DISABLED")
		if panel:IsShown() then
			WriteHint()
		end
	end)
end

------------------------------------------------------------------------------------------------------------------------
-- Any colour there is, from the game's own wheel
------------------------------------------------------------------------------------------------------------------------
-- With the gamepad interface on, the game's own dialogs can't be opened from here (docs/agents/quirks.md).
function O.HasWheel()
	return ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow and not Q.GamepadUI() and true or false
end

-- The tracker in the window follows it as it moves, the real one a moment later. Its Cancel, Esc and a click beside it put back what was
-- there.
local lent -- the strata the wheel had
function O.OpenWheel(spec)
	local wheel, start, moved = ColorPickerFrame, Q.Color(spec.id), false
	local was, run = {}, {} -- all it changes, until it closes, is one change for Undo
	for key in pairs(O.Values(spec, "")) do
		was[key] = Q.Get(key)
	end
	local function Words()
		return O.ChangeInWords(spec)
	end
	local function Byte(value)
		return math.floor(math.max(0, math.min(1, value)) * 255 + 0.5)
	end
	wheel:SetupColorPickerAndShow({
		r = start.r, g = start.g, b = start.b,
		swatchFunc = function()
			local r, g, b = wheel:GetColorRGB()
			-- It also tells of the colour it starts with, a hair off for its rounding: nothing was picked yet.
			moved = moved or math.max(math.abs(r - start.r), math.abs(g - start.g), math.abs(b - start.b)) > 0.006
			if moved then
				D.Change(function()
					Q.SetAll(O.Values(spec, ("%02x%02x%02x"):format(Byte(r), Byte(g), Byte(b))))
				end, Words, run)
				Q.ApplySoon()
				O.Refresh()
			end
		end,
		cancelFunc = function()
			if moved then
				D.Change(function()
					Q.SetAll(was)
					D.Changed()
				end, Words, run)
			end
		end,
	})
	-- Low on the page, so the tracker stays in view, and over all of the window. It goes back to its own place when it closes.
	if not lent then
		lent = wheel:GetFrameStrata()
	end
	wheel:ClearAllPoints()
	wheel:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, FOOT + 14)
	wheel:SetFrameStrata("FULLSCREEN_DIALOG")
	wheel:Raise()
	if not O.watching then
		O.watching = true
		wheel:HookScript("OnHide", function()
			if lent then
				wheel:SetFrameStrata(lent)
				lent = nil
				wheel:ClearAllPoints()
				wheel:SetPoint("CENTER", UIParent, "CENTER")
			end
		end)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Where the window is
------------------------------------------------------------------------------------------------------------------------
local BESIDE = 14 -- between it and the tracker
local FAINT = 0.15 -- how much of it shows while the tracker is dragged

-- How far right of the middle of the screen it leaves the tracker in view, if there is room for both: the real one follows what is chosen.
-- And whether it does.
local function Aside()
	local tracker, screen = _G.CleanQuestTrackerFrame, UIParent:GetWidth()
	local middle = (screen - WIDTH) / 2 -- clear at each side of the window
	if tracker and tracker:IsShown() and tracker:GetLeft() then
		local scale = tracker:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local left, right = tracker:GetLeft() * scale - BESIDE - WIDTH, screen - tracker:GetRight() * scale - BESIDE - WIDTH
		if left >= 0 then -- room for the window left of the tracker
			return math.min(0, left - middle), true
		elseif right >= 0 then
			return math.max(0, middle - right), true
		end
	end
	return 0, false
end

local function Covers()
	local tracker = _G.CleanQuestTrackerFrame
	if not (tracker and tracker:IsShown() and tracker:GetLeft()) then
		return false
	end
	local scale = tracker:GetEffectiveScale() / panel:GetEffectiveScale()
	return tracker:GetLeft() * scale < panel:GetRight() and tracker:GetRight() * scale > panel:GetLeft()
		and tracker:GetBottom() * scale < panel:GetTop() and tracker:GetTop() * scale > panel:GetBottom()
end

local faint = M.Spring(function(alpha)
	panel:SetAlpha(alpha)
end, 0.01, 1)
local glide, height = nil, 0
glide = M.Spring(function(x)
	panel:ClearAllPoints()
	panel:SetPoint("CENTER", UIParent, "CENTER", x, height)
end, 0.15, 0)

-- The real tracker is being dragged or resized (Frame.lua), or was let go: the window makes way, and doesn't come back over it.
function O.Dragging(dragging)
	if not (panel and panel:IsShown()) then
		return
	end
	faint:Go(dragging and FAINT or 1)
	if not dragging and Covers() then
		local aside, clear = Aside()
		if clear then
			local x, y = panel:GetCenter()
			local wide, tall = UIParent:GetWidth(), UIParent:GetHeight()
			height = y - tall / 2
			glide:Go(x - wide / 2, true)
			glide:Go(aside)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Building it
------------------------------------------------------------------------------------------------------------------------
local ITEM = 32

-- The list at the left: the search box, and the pages under the names of their groups. The mark of the open one glides from one to the
-- next, and a name is as bronze as the mark is near.
local function CreateList()
	local side = At(CreateFrame("Frame", nil, panel), panel, 0, 0, LIST, HEIGHT - FOOT)
	Solid(side, "BACKGROUND", C.side, 1, 1):SetAllPoints()
	At(Solid(side, "BORDER", C.accent, 0.18), side, LIST - 1, 0, 1, HEIGHT - FOOT)
	O.box = At(O.CreateSearch(side, Searched), side, 16, 20, LIST - 33, 32)
	listed = { At(Solid(side, "BACKGROUND", C.accent, 0.13, 2), side, 0, 0, LIST - 1, ITEM), At(Solid(side, "ARTWORK", C.accent), side, 0, 0, 3, ITEM) }
	local function Paint()
		if not mark or not marked or not mark.x then
			return
		end
		for _, piece in ipairs(listed) do
			piece:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -mark.x)
			piece:SetAlpha(marked.x or 0)
		end
		for _, item in pairs(items) do
			local near = math.max(0, 1 - math.abs(mark.x - item.y) / ITEM) * (marked.x or 0)
			local r, g, b = D.Mix(C.white, C.accent, near)
			item.label:SetTextColor(r, g, b, 0.82 + 0.18 * math.max(near, item.hot.x))
			item.lit:SetAlpha(item.hot.x * (1 - near))
		end
	end
	local y = 58
	for _, info in ipairs(O.PAGES) do
		if info.group then
			Say(side, 12, 20, y + 18, 0.5, info.group)
			y = y + 38
		else
			local button = At(CreateFrame("Button", nil, side), side, 0, y, LIST - 1, ITEM)
			local item = { button = button, y = y, label = Say(button, 14.5, 20, 8.5, 0.82, info.name) }
			item.lit = Solid(button, "BACKGROUND", C.white, 0.045, 3)
			item.lit:SetAllPoints()
			item.hot = M.Spring(Paint, 0.01, 0)
			items[info.id] = item
			button:SetScript("OnEnter", function()
				item.hot:Go(1)
			end)
			for _, script in ipairs({ "OnLeave", "OnHide" }) do
				button:SetScript(script, function()
					item.hot:Go(0)
				end)
			end
			M.Press(button, function()
				Open(info.id)
			end)
			y = y + ITEM
		end
	end
	mark, marked = M.Spring(Paint, 0.15), M.Spring(Paint, 0.01, 0)
	O.items = items
end

-- The middle: the tracker on the game's world, and the line that says what the mouse is on.
local function CreateStage()
	local stage = At(CreateFrame("Frame", nil, panel), panel, LIST, 1, STAGE, HEIGHT - FOOT - 1)
	stage:SetClipsChildren(true)
	O.Scene(stage, 0.27, 0.67)
	Solid(stage, "BACKGROUND", C.black, 0.12):SetAllPoints()
	box = At(CreateFrame("Frame", nil, stage), stage, (STAGE - SAMPLE) / 2, 0, SAMPLE, HEIGHT - FOOT - 40)
	box:SetFrameLevel(panel:GetFrameLevel() + 5)
	sample = O.NewSample(box, O.LINES, 1, 14, PointPart, function(key)
		local part = O.PARTS[key]
		O.CloseSearch()
		Show(part.page, key)
	end)
	O.sample = sample
	hint = At(CreateFrame("Frame", nil, stage), stage, 0, HEIGHT - FOOT - 1 - HINT, STAGE, HINT)
	hint:SetFrameLevel(panel:GetFrameLevel() + 60)
	Solid(hint, "BACKGROUND", C.side, 0.6):SetAllPoints()
	hint:EnableMouse(true) -- what is under it can't be clicked
	hint.probe = Text(hint, "GameFontHighlight", 13.5, 0)
	hint.probe:SetWordWrap(false)
	hint.lines = hintLines
	O.hint = hint
	At(Solid(panel, "ARTWORK", C.accent, 0.18), panel, LIST + STAGE, 0, 1, HEIGHT - FOOT)
end

local function CreateClose()
	local close = At(CreateFrame("Button", nil, panel), panel, WIDTH - 56, 24, 26, 26)
	close:SetFrameLevel(panel:GetFrameLevel() + 80) -- over the pages
	local strokes = D.Cross(close, 13, 0.75)
	local hot = M.Spring(function(share)
		Recolor(strokes, C.white, 0.75 + 0.25 * share)
	end, 0.01, 0)
	close:SetScript("OnEnter", function()
		hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		close:SetScript(script, function()
			hot:Go(0)
		end)
	end
	D.Pressable(close, hot, function()
		panel:Hide()
	end)
	O.close = close
end

local function Create()
	panel = CreateFrame("Frame", "CleanQuestTrackerOptions", UIParent)
	panel:SetSize(WIDTH, HEIGHT)
	panel:SetPoint("CENTER", (Aside()), 0)
	panel:SetFrameStrata("DIALOG")
	panel:SetToplevel(true)
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton") -- by any place that isn't something else
	panel:SetScript("OnDragStart", function()
		glide:Go(glide.x, true)
		panel:StartMoving()
	end)
	panel:SetScript("OnDragStop", function()
		panel:StopMovingOrSizing()
	end)
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", function(_, delta)
		if GetCursorPosition() / panel:GetEffectiveScale() - panel:GetLeft() > LIST + STAGE then
			O.Wheel(delta)
		end
	end)
	Solid(panel, "BACKGROUND", C.window, 1):SetAllPoints()
	local rim = CreateFrame("Frame", nil, panel)
	rim:SetAllPoints()
	rim:SetFrameLevel(panel:GetFrameLevel() + 90)
	Outline(rim, C.accent, 0.32, "OVERLAY")
	tinsert(UISpecialFrames, "CleanQuestTrackerOptions")
	CreateStage()
	CreateList()
	CreateClose()
	CreateFoot()
	CreateKeys()

	panel:SetScript("OnShow", function()
		D.Opened() -- what was changed while it was open before is older
		M.Still(O.Refresh)
	end)
	panel:SetScript("OnHide", function()
		M.LetGo()
		Q.Motion.Stop(SCROLL)
		O.CloseSearch()
		Searched() -- the game may say so only a frame after it is opened again
		M.Still(function()
			LetBe()
			lookingAt.Now(nil)
			D.shading.Now()
			faint:Go(1)
			M.Drop(hint)
			pointed = nil
		end)
		sample:Rest()
	end)
	-- Names the samples show: asked for now, so the game has loaded them soon.
	for id in pairs(D.SAMPLE_QUESTS) do
		D.PreviewQuest(id)
	end
	for id in pairs(D.SAMPLE_ITEMS) do
		D.PreviewItem(id)
	end
	D.Opened()
	Show("theme")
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
		D.Change(function()
			Q.ApplyPreset(command)
			O.Refresh()
		end, "Layout preset, " .. (command == "compact" and "Compact" or "Comfortable"))
		Q.Print("Layout preset: " .. (command == "compact" and "Compact." or "Comfortable."))
	elseif command == "reset" then
		D.Change(function()
			Q.ResetSettings()
			O.Refresh()
		end, "All settings, reset")
		Q.Print("All settings reset.")
	elseif command == "help" then
		Q.Print("/cqt opens settings (/sqt and /qc work too). /cqt lock, unlock, compact, comfortable, reset, preview, party, fakeparty 1-4.")
	else
		O.Toggle()
	end
end
