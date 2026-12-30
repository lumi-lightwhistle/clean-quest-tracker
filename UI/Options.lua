-- Clean Quest Tracker: the settings window. Along the top are Tracker settings, what is the same in every module, and then the modules
-- (OptionsShelf.lua): a click on one shows it and its settings. In the panel under them the left side has a tracker with the settings in use,
-- where every part can be clicked to come to its settings, and the list of pages; the open page is at the right, with the search box over it.
--
-- What is on the pages is in OptionsPages.lua, how they are drawn in OptionsRows.lua, the tracker in OptionsSample.lua, making and undoing
-- a change in OptionsDraw.lua. Here is what holds them together: which page and line are open, what the mouse is on, and what is tried.
--
-- What is changed here is on the window's own tracker only, until it is saved: Core/Draft.lua, and the bar that saves it in OptionsSave.lua.

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local CreateFrame = O.CreateFrame
local D, M = O.Draw, O.Motion
local C, At, Solid, Say = D.C, D.At, D.Solid, D.Say

local WIDTH, HEIGHT = 1080, 720
local LEFT, TOP, RIGHT, FOOT = 10, O.SHELF.PANEL.top, 1070, 710 -- the inside of the panel
local COLUMN = 380 -- its left side
local HEAD = O.PAGE_HEAD -- how tall the names over both sides are
local ITEM, LIST = 28, 204 -- a page in the list, and how tall the list is
local STAGE = FOOT - LIST - TOP - HEAD -- how tall the place of the tracker is
local SAMPLE = 348 -- the tracker on it, with room for its border
local PAGE_X = LEFT + COLUMN

local panel, sample, box, shelf, bar, card, pad
local head -- what stands over the pages (O.NewHead)
local pages = {} -- by id, and what was found, by whose settings those are
local showing, shown -- the page on show, and which it is
local group = "tracker" -- whose pages are listed: those of Tracker settings, or "module"
local last = { tracker = "general", module = "title" } -- the page of each that was open last
local on = D.on -- on.control: what the mouse is on

------------------------------------------------------------------------------------------------------------------------
-- The two names at the left: whose settings these are, and what to know
------------------------------------------------------------------------------------------------------------------------
local HINT = 354 -- how wide it can be: beside it is the page's own line
local BACK = 0.14 -- seconds before it goes back to what it says by itself: between two things there can be a gap
local name, hint
local pointed -- what is said of what the mouse is on: { words, live }

local function Idle()
	if not Q.db.locked then
		return "Drag your tracker by its title bar or a corner"
	elseif not Q.db.enabled then
		return "The tracker is disabled: enable it in " .. O.TRACKER
	elseif group == "tracker" then
		return "Shown with " .. O.ModuleName()
	end
	return "Click a part to change it"
end

-- `fighting`: a fight is about to start, which the game doesn't say yet when asked.
local function WriteHint(fighting)
	local words = pointed and (pointed.live and pointed.live() or pointed.words)
	if (fighting or InCombatLockdown()) and T.ItemCount() > 0 then -- a fight holds the list back only for its item buttons
		words = "In combat: your tracker updates once it ends"
	end
	hint:SetText(words or Idle())
end

-- Says something of what the mouse is on, or with nothing goes back. `live`: a function, for words that go by the setting.
local function Hint(words, live)
	if words or live then
		M.Drop(hint)
		pointed = { words = words, live = live }
		WriteHint()
	else
		M.After(hint, BACK, function()
			pointed = nil
			WriteHint()
		end)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker at the left: what is chosen, or what the mouse is on
------------------------------------------------------------------------------------------------------------------------
local trial -- a choice under the mouse: { spec, choice }

function O.PaintSample()
	if not (panel and panel:IsVisible()) then -- the mouse can leave a choice after the window closed under it
		return
	end
	local values, other = {}, nil
	if trial then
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
	local look = Q.Resolve(Q.ThemeKey(), values)
	sample:Paint(look, { other = other,
		searched = O.open == "colorSearch" or spec and spec.id == "colorSearch" or nil, hover = show and show.hover and Q.WithLook(look, T.HoverStyle) or nil,
		buttons = show and show.buttons, scroll = show and show.scroll })
end

-- Scale is seen on it too. Larger than usual, it starts at the same place and is cut off at the right.
local function ScaleSample()
	local scale = Q.db.scale
	if sample.scale ~= scale then
		At(box, box:GetParent(), (COLUMN - SAMPLE * math.min(1, scale)) / 2, 0, SAMPLE * scale, STAGE)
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

-- What a setting shows on it while the mouse is on its line: the buttons of the title bar, a quest under the mouse, letters that match. No line
-- round its places: that is for picking a part, and would hide what is being tried.
local lookingAt = M.Rest(function(spec)
	showing.looked = spec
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
	if control.brief and not words then -- beside others there is no room for it under its name
		Hint(nil, function()
			local says = type(spec.more) == "function" and spec.more() or type(spec.more) == "string" and spec.more or nil
			if control.waits then
				return control.waits
			elseif control.cell then -- nothing stands under its name
				return O.Line(spec) .. (says and ". " .. says or "")
			end
			return says or O.Line(spec)
		end)
	elseif spec.live then
		Hint(words, more)
	else
		Hint(words or type(more) == "function" and more() or more)
	end
	lookingAt.Point((spec.show or spec.id == "colorSearch") and spec or nil)
end

function O.PointAway(control)
	if on.control == control then
		D.Point(nil)
		Hint(nil)
		lookingAt.Point(nil)
	end
end

-- A part of the tracker in the window, by the setting it is the place of; nil when the mouse leaves it. The page it leads to is lit in the
-- list.
local items = {} -- the pages in the list, by id: { button, label, x, y }
local function PointPart(key)
	M.Later("part", function()
		local part = key and O.PARTS[key]
		D.Point(nil, key and O.SETTINGS[key].hl)
		lookingAt.Now(nil)
		sample:Ring(key)
		Hint(part and part.name .. ": click to change")
		for id, item in pairs(items) do
			item.lit:Go(part and part.page == id and 1 or 0)
		end
	end)
end

-- Nothing says that the mouse left something that goes from under it.
local function LetBe()
	D.Settle()
	trial = nil
	looking.Forget()
	if on.control then
		O.PointAway(on.control)
	end
	if showing and showing.looked then
		lookingAt.Now(nil) -- at once: in a moment it would be another page's
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Which page is open
------------------------------------------------------------------------------------------------------------------------
-- One page takes another's place.
local turn = M.Turn(function(frame, alpha, drop)
	frame:SetPoint("TOPLEFT", PAGE_X, -TOP - HEAD - drop)
	frame:SetAlpha(alpha)
end)

-- Built the first time it is wanted: all of them at once would hold the game up as the window first opens.
local function Ready(key)
	local id = key == "found" and group or key
	if not pages[id] then
		local room = FOOT - TOP - HEAD
		if key == "found" then
			pages[id] = O.NewFoundPage(panel, PAGE_X, TOP + HEAD, room, head, group)
		else
			pages[id] = O.NewSettingsPage(panel, O.PAGE[key], PAGE_X, TOP + HEAD, room, head)
		end
	end
	return pages[id]
end

-- Whether a page has anything on it now: Original has no border.
local function Useful(info)
	for _, id in ipairs(info.ids) do
		if O.Applies(O.SETTINGS[id]) then
			return true
		end
	end
	return false
end

-- The page every module opens on.
local function FirstPage()
	return O.PAGE.title
end

-- And the one the window opens on, every time: what is the same in every module comes first.
local HOME = "general"

local mark, marked -- where the mark of the open page is in the list, and how much of it shows
local lines -- the names in the list (M.Rows)
local FadeInto -- (r, g, b) the colour that the foot of a tall tracker fades into: the panel's
local columns = {} -- what stands over them, by whose pages those are: a spring each
local OVER = 32 -- how far down the first of them is

-- The list has the pages of the module or those of the tracker, in two columns, and the mark is on the open one.
local function Arrange()
	local down, places = {}, {}
	for _, info in ipairs(O.PAGES) do
		if info.group == group and Useful(info) then
			local column = info.column
			places[info] = OVER + (down[column] or 0) * ITEM
			down[column] = (down[column] or 0) + 1
		end
	end
	lines:Go(places)
	for whose, seen in pairs(columns) do
		seen:Go(whose == group and 1 or 0)
	end
	local info = O.PAGE[shown]
	if info then
		mark:Go({ (info.column - 1) * COLUMN / 2, places[info] }, marked.x == 0)
	end
	marked:Go(info and 1 or 0)
end

-- Whose settings these are: over the tracker, in the search box, and on the shelf.
local reset -- the button
local function MarkPages() -- all the pages with something on them that isn't saved
	local marks = {}
	for _, whose in ipairs({ Q.ThemeKey(), "tracker" }) do
		for _, spec in ipairs(O.Unsaved(whose)) do
			for _, page in ipairs(O.PAGES) do
				marks[page.id] = marks[page.id] or page.has[spec.id]
			end
		end
	end
	for id, item in pairs(items) do
		item.dot:SetShown(marks[id] or false)
	end
end

local function Refer()
	local module = group == "module"
	local whose = module and O.ModuleName() or O.TRACKER
	name:SetText(whose)
	O.box:Name(whose)
	shelf:Refresh(module and Q.ThemeKey() or nil, showing.none and O.CountFound() or nil)
	local changed = shelf.changed
	MarkPages()
	reset:SetEnabled(module and changed)
	reset.seen:Go(module and (changed and 1 or D.DIM) or 0)
end

local PaintRest
-- Opens a page with that line open, or none. `line` can be on the page that is open. `side`: whose settings, for what was found. `to`: how far
-- it is rolled, and then the line isn't brought into view; without it the page starts at its top.
local function Show(key, line, side, to)
	O.ReadUnsaved()
	local info = O.PAGE[key]
	group = side or group
	if info then
		group, last[info.group] = info.group, key
		if not Useful(info) then -- the module in use has no such page
			info = FirstPage()
			key, line = info.id, nil
		end
	end
	local page = Ready(key)
	if page ~= showing then
		LetBe()
		showing, shown, O.open = page, key, line
		O.page = info and key or nil
		page.opened, page.to, head.page = line ~= nil and not to, to or 0, page
		M.Still(page.Refresh, page) -- it isn't kept up to date while it is hidden
		turn:To(page.frame)
	else
		if to then
			O.open, page.to = line, to
		elseif line then
			O.open, page.opened = line, true
		else
			page.to = 0 -- back to its top
		end
		page:Refresh()
	end
	PaintRest()
end

-- As the list opens it.
local function Open(key)
	O.CloseSearch()
	Show(key)
end
O.Open = Open

-- Opens the settings of a part of the tracker (O.PARTS).
function O.OpenPart(key)
	local part = O.PARTS[key]
	sample:Ring(nil) -- it is picked: from here on this is just what the tracker will be
	O.CloseSearch()
	Show(part.page)
	if part.bring then
		showing:Bring(key, part.bring == "top")
	end
	pad:To(key)
end

-- A click on a tab, `key`: "tracker" for Tracker settings, or a module's. It shows those settings, on the page of theirs that was open last; the
-- real tracker goes on with the module it has. What is searched for is searched for there, with no line open; on the one that is open already
-- the search ends. Returns what shows again what was open before: a press that slides off is taken back, all of it.
local function UseTab(key)
	local was, line, side, to, Type = shown, O.open, group, showing.to, nil
	local next = key == "tracker" and key or "module"
	if O.Typed() == "" or side == next and (next == "tracker" or key == Q.ThemeKey()) then
		Type = O.CloseSearch()
	end
	if next == "module" and key ~= Q.ThemeKey() then
		LetBe()
		Q.SetTheme(key)
	end
	if Type then
		Show(last[next])
	else
		Show("found", nil, next, side == next and to or 0)
	end
	return function()
		if Type then
			Type()
		end
		Show(was, line, side, to)
	end
end

-- Opens the line of a setting, or closes the one that is open. `row` is what was clicked for it.
function O.OpenLine(id, row)
	O.open, showing.opened = id, id ~= nil
	M.Wait(row)
	O.Refresh()
end

-- The page on show, for the offline tests.
function O.Showing()
	return showing, shown
end

-- There is something else in the search box.
local before -- what was open before something was searched for: the page and its line. The page is still the last one of its side
local function Searched()
	if O.Typed() ~= "" then
		if shown ~= "found" then
			before = { shown, O.open }
			Show("found")
		else
			O.open = nil
			O.Refresh()
		end
	elseif shown == "found" then
		local page = last[group]
		Show(page, before and page == before[1] and before[2] or nil)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Bringing it up to date
------------------------------------------------------------------------------------------------------------------------
local FLASH = 1.2 -- seconds
local flashing -- the line that is lit for a moment

local function Flash(row)
	local last = flashing
	flashing = row
	for _, one in ipairs({ last or row, row }) do
		one.flashes = one == row or nil
		one.Light()
	end
end

-- Has the line of a setting in view, on the page it is on, and lights it for a moment. `first`: at the top.
function O.GoTo(id, first)
	local page = shown and O.PAGE[shown]
	if not (page and page.has[id] or not page and showing.rows[id] and showing.rows[id].on) then
		O.CloseSearch()
		Show(O.HOME[id].id)
	end
	showing:Bring(id, first)
	pad:To(id)
	M.After("flash", 0.15, function() -- by then it is made
		local row = showing.foot and showing.foot.rows[id] or showing.rows[id]
		if row and row.there ~= false and row.Light then
			Flash(row)
			M.After("flash", FLASH, Flash)
		end
	end)
end

-- Undo, and with `again` Redo: also shows where that is.
function O.Undo(again)
	local one = O.Quietly(again and D.Redo or D.Undo)
	if one then
		O.bar:Turned(one, again)
	end
	if one and one.spec then
		O.GoTo(one.spec.id)
	end
end

-- All that isn't the page.
function PaintRest()
	ScaleSample()
	O.PaintSample()
	Arrange()
	Refer()
	WriteHint()
	bar:Refresh()
	card:Refresh()
end

-- Brings the window up to date with the settings; the pages that don't show are when they are opened.
O.Refresh = O.Own(function()
	if panel and panel:IsShown() and showing then
		O.ReadUnsaved()
		if O.PAGE[shown] and not Useful(O.PAGE[shown]) then -- the module has no such page any more
			Show(shown)
		else
			showing:Refresh()
			PaintRest()
		end
	end
end)

------------------------------------------------------------------------------------------------------------------------
-- The wheel, and the arrow keys
------------------------------------------------------------------------------------------------------------------------
-- The wheel rolls the open page, and nothing on it takes the wheel for itself. While something is held down it does nothing: the page would
-- go from under the hand.
function O.Wheel(delta)
	if not M.Holding() then
		showing:Roll(delta)
	end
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
		local fighting = event == "PLAYER_REGEN_DISABLED"
		O.Listen(fighting)
		if panel:IsShown() then
			WriteHint(fighting)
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

-- The tracker in the window follows it as it moves. Its Cancel, Esc and a click beside it put back what was
-- there.
local lent -- the strata the wheel had
local picking -- the setting it is open for
function O.OpenWheel(spec)
	local wheel, start, moved = ColorPickerFrame, Q.Color(spec.id), false
	picking = spec
	local was, run = {}, {} -- all it changes, until it closes, is one change for Undo
	for key in pairs(O.Values(spec, "")) do
		was[key] = Q.Get(key)
	end
	local Words = O.ToChange(spec)
	local function Byte(value)
		return math.floor(math.max(0, math.min(1, value)) * 255 + 0.5)
	end
	local function Cancel()
		if moved then
			moved = false
			D.Change(function()
				Q.SetAll(was)
				D.Changed()
			end, Words, run)
		end
	end
	wheel:SetupColorPickerAndShow({
		r = start.r, g = start.g, b = start.b,
		swatchFunc = O.Own(function()
			if picking ~= spec then -- it was closed
				return
			end
			local r, g, b = wheel:GetColorRGB()
			-- It also tells of the colour it starts with, a hair off for its rounding: nothing was picked yet.
			moved = moved or math.max(math.abs(r - start.r), math.abs(g - start.g), math.abs(b - start.b)) > 0.006
			if moved then
				D.Change(function()
					Q.SetAll(O.Values(spec, ("%02x%02x%02x"):format(Byte(r), Byte(g), Byte(b))))
				end, Words, run)
				O.Refresh()
			end
		end),
		cancelFunc = O.Own(Cancel),
	})
	-- Low on the page, so the tracker stays in view, and over all of the window. It goes back to its own place when it closes.
	if not lent then
		lent = wheel:GetFrameStrata()
	end
	wheel:ClearAllPoints()
	wheel:SetPoint("BOTTOMRIGHT", panel, "TOPRIGHT", -30, 24 - HEIGHT) -- from the top: the foot moves as the bar comes out
	wheel:SetFrameStrata("FULLSCREEN_DIALOG")
	wheel:Raise()
	D.Begin(function()
		if lent then
			Cancel()
			wheel:Hide()
		end
	end, run)
	if not O.watching then
		O.watching = true
		wheel:HookScript("OnHide", function()
			picking = nil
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
local CLEAR = 12 -- and between it and the edges of the screen, at least

-- Smaller than it is, where the screen has no room for all of it, with the bar at its foot.
local function Fit()
	return math.min(1, (UIParent:GetWidth() - 2 * CLEAR) / WIDTH, (UIParent:GetHeight() - 2 * CLEAR) / (HEIGHT + O.BAR))
end

-- How far right of the middle of the screen it leaves the tracker in view, if there is room for both: the real one follows what is chosen.
-- And whether it does. With `from` and `to` that much of the screen's width stays in view too.
local function Aside(from, to)
	local tracker, screen, width = _G.CleanQuestTrackerFrame, UIParent:GetWidth(), WIDTH * Fit()
	local middle = (screen - width) / 2 -- clear at each side of the window
	if tracker and tracker:IsShown() and tracker:GetLeft() then
		local scale = tracker:GetEffectiveScale() / UIParent:GetEffectiveScale()
		local first, last = tracker:GetLeft() * scale, tracker:GetRight() * scale
		local left, right = math.min(first, from or first) - BESIDE - width, screen - math.max(last, to or last) - BESIDE - width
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
-- It hangs from its top, so that the bar comes out under it. Both from the middle of the screen, in its units.
local glide, top = nil, 0
glide = M.Spring(function(x)
	panel:ClearAllPoints()
	local scale = panel:GetScale()
	panel:SetPoint("TOP", UIParent, "CENTER", x / scale, top / scale)
end, 0.15, 0)

-- It was put somewhere by hand: the game holds it by whichever corner is the nearest then.
local function Stay()
	local scale = panel:GetScale()
	top = panel:GetTop() * scale - UIParent:GetHeight() / 2
	glide:Go(panel:GetCenter() * scale - UIParent:GetWidth() / 2, true)
	glide.apply(glide.x)
end

-- The real tracker is being dragged or resized (Frame.lua), or was let go: the window makes way, and doesn't come back over it.
function O.Dragging(dragging)
	if not (panel and panel:IsShown()) then
		return
	end
	faint:Go(dragging and FAINT or 1)
	if not dragging and Covers() then
		local aside, clear = Aside()
		if clear then
			Stay()
			glide:Go(aside)
		end
	end
end

-- The messenger is there (Messenger.lua): the window isn't put over it and its words, where the screen has room for all. `now`: it only just opened.
local function MakeWay(now)
	local left, right, bottom, high = Q.Messenger.Room()
	if not left then
		return
	end
	local scale = panel:GetScale()
	if left < panel:GetRight() * scale and right > panel:GetLeft() * scale and bottom < panel:GetTop() * scale and high > panel:GetBottom() * scale then
		local aside, clear = Aside(left, right)
		if clear then
			Stay()
			glide:Go(aside, now)
			if now then
				glide.apply(aside)
			end
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Building it
------------------------------------------------------------------------------------------------------------------------
-- The top: whose window it is, and the cross.
local function CreateTop()
	Say(panel, 16.5, 32, 11.5, 1, "Clean Quest Tracker", C.title)
	Say(panel, 13, 32, 32.5, 1, "Each module is a look for your tracker. Click one to preview it", C.soft)
	O.close = D.Closer(panel, 1024, 12, 32, 14, O.Close)
end

-- The tracker on the game's world, under whose settings these are.
local function CreateStage()
	local level = panel:GetFrameLevel() + 3
	local inside = CreateFrame("Frame", nil, panel) -- of the panel: what is drawn on its ground
	inside:SetAllPoints()
	inside:SetFrameLevel(level)
	name = Say(inside, 20, 32, TOP + 16, 1, nil, C.title)
	hint = Say(inside, 13, 32, TOP + 41.5, 1, nil, C.soft)
	hint:SetWidth(HINT)
	O.name, O.hint = name, hint
	reset = D.Button(inside, LEFT + COLUMN - 22 - 118, TOP + 16, 118, 24, "Reset to default", O.ResetModule)
	reset.seen = M.Spring(function(alpha)
		reset:SetAlpha(alpha)
		reset:SetShown(alpha > 0)
	end, 0.01)
	O.reset = reset
	head = O.NewHead(inside, PAGE_X, TOP, FOOT - TOP - HEAD)
	O.head = head
	O.box = At(O.CreateSearch(inside, Searched), inside, RIGHT - 24 - O.SEARCH, TOP + 16, O.SEARCH, 32)
	O.box:SetFrameLevel(level + 80) -- over the pages
	At(Solid(inside, "BORDER", C.white, D.LINE), inside, PAGE_X, TOP, 1, FOOT - TOP)
	local stage = At(CreateFrame("Frame", nil, inside), inside, LEFT, TOP + HEAD, COLUMN, STAGE)
	stage:SetClipsChildren(true)
	M.Area(stage)
	O.Scene(stage, 0.367, 0.755, 0.41, 0.983)
	Solid(stage, "BORDER", C.window, 0.5):SetAllPoints() -- the world steps back; the tracker is as it is
	for _, y in ipairs({ 0, STAGE - 1 }) do
		At(Solid(stage, "BORDER", C.black), stage, 0, y, COLUMN, 1)
	end
	box = At(CreateFrame("Frame", nil, stage), stage, (COLUMN - SAMPLE) / 2, 0, SAMPLE, STAGE)
	sample = O.NewSample(box, O.LINES, 1, 8, PointPart, O.OpenPart)
	O.sample = sample
	-- Where it has no room for its foot, it fades into the list under it.
	local fade = At(CreateFrame("Frame", nil, stage), stage, 0, STAGE - 30, COLUMN, 30)
	fade:SetFrameLevel(stage:GetFrameLevel() + 55)
	local shade = Solid(fade, "ARTWORK", C.white)
	shade:SetAllPoints()
	function FadeInto(r, g, b)
		Q.Paint.Gradient(shade, "VERTICAL", r, g, b, 1, r, g, b, 0)
	end
	function sample.Fits(fits)
		fade:SetShown(not fits)
	end
end

-- The list of pages, in two columns. The mark of the open one glides from one to the next, and a name is as gold as the mark is near.
local function CreateList()
	local list = At(CreateFrame("Frame", nil, panel), panel, LEFT, FOOT - LIST, COLUMN, LIST)
	list:SetFrameLevel(panel:GetFrameLevel() + 60) -- over the places on the tracker: with large text those reach further down than it shows
	local wide = COLUMN / 2
	local ground = At(Solid(list, "BORDER", C.white, 0.06), list, 0, 0, wide, ITEM)
	local edge = Solid(list, "ARTWORK", C.gold) -- at its left
	edge:SetPoint("TOPLEFT", ground)
	edge:SetPoint("BOTTOMLEFT", ground)
	edge:SetWidth(2)
	At(Solid(list, "BORDER", C.white, D.LINE), list, wide, 0, 1, LIST) -- between the two columns, and under what stands over them
	At(Solid(list, "BORDER", C.white, D.LINE), list, 0, OVER - 5, COLUMN, 1)
	local function PaintList()
		if not (mark and mark.x) then
			return
		end
		local x, y = unpack(mark.x)
		At(ground, list, x, y)
		ground:SetAlpha(marked.x)
		edge:SetAlpha(marked.x)
		for _, item in pairs(items) do
			local near = math.max(0, 1 - math.abs(x - item.x) / wide - math.abs(y - item.y) / ITEM) * marked.x
			local hot = math.max(item.hot.x, item.lit.x)
			item.wash:SetAlpha(0.035 * hot * (1 - near))
			item.label:SetTextColor(D.Mix({ D.Mix(C.item, C.white, hot) }, C.gold, near))
		end
	end
	for _, info in ipairs(O.PAGES) do
		local button = At(CreateFrame("Button", nil, list), list, 0, 0, wide, ITEM)
		local wash = Solid(button, "BACKGROUND", C.white) -- under the mouse
		wash:SetAllPoints()
		local item = { button = button, wash = wash, x = (info.column - 1) * wide, y = 0, label = Say(button, 14.5, 22, ITEM / 2 - 7.2, 1, info.name, C.item) }
		item.dot = D.Dot(button, 31 + math.ceil(item.label:GetStringWidth()), ITEM / 2 - 3)
		item.hot, item.lit = M.Spring(PaintList, 0.01, 0), M.Spring(PaintList, 0.01, 0)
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
	end
	for whose, names in pairs(O.COLUMNS) do
		local texts = {}
		for index, words in ipairs(names) do
			texts[index] = Say(list, 14.5, (index - 1) * wide + 22, 6.3, 1, words, C.group)
		end
		columns[whose] = M.Spring(function(share)
			if whose == "tracker" then
				FadeInto(D.Mix(C.panel, C.tracker, share))
			end
			for _, text in ipairs(texts) do
				text:SetAlpha(M.Seen(share)) -- one is gone before the other comes
				text:SetShown(share > 0)
			end
		end, 0.01)
	end
	mark, marked = M.Springs(PaintList, 0.15), M.Spring(PaintList, 0.01, 0)
	lines = M.Rows(O.PAGES, function(info, y, alpha)
		local item = items[info.id]
		item.y = y
		At(item.button, list, item.x, y)
		item.button:SetAlpha(alpha)
		item.button:SetShown(alpha > 0)
	end, PaintList)
	O.items = items
end

-- Closes the window, unless there is something to save: then it asks.
local leaving = false -- that was asked
local function Leave()
	leaving = true
	panel:Hide()
	leaving = false
end

function O.Close()
	D.Settle()
	if card.on then
		card:Keep()
	elseif O.AnyUnsaved() then
		LetBe()
		card:Ask()
	else
		Leave()
	end
end

local function Create()
	panel = CreateFrame("Frame", "CleanQuestTrackerOptions", UIParent)
	panel:Hide() -- so that it comes as any other time it is opened
	panel:SetSize(WIDTH, HEIGHT)
	panel:SetScale(Fit())
	top = (HEIGHT + O.BAR) / 2 * Fit()
	glide:Go((Aside()), true)
	glide.apply(glide.x)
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
		Stay()
	end)
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", function(_, delta)
		if GetCursorPosition() / panel:GetEffectiveScale() - panel:GetLeft() > PAGE_X then
			O.Wheel(delta)
		end
	end)
	D.Box(panel, 4, C.window, C.rim)
	tinsert(UISpecialFrames, "CleanQuestTrackerOptions")
	shelf = O.NewShelf(panel, UseTab)
	O.shelf = shelf
	CreateTop()
	CreateStage()
	CreateList()
	CreateKeys()
	bar = O.NewBar(panel, WIDTH, HEIGHT, function(share)
		panel:SetHeight(HEIGHT + T.SnapToPixels(panel, O.BAR * share))
	end)
	card = O.NewCard(panel, WIDTH, Leave)
	pad = O.NewPad(panel, { card = card, close = O.Close, page = function()
		return showing
	end, start = function()
		return items[shown].button
	end, line = function(id)
		return showing.foot and showing.foot.rows[id] or showing.rows[id]
	end })

	panel:SetScript("OnShow", function()
		panel:SetScale(Fit()) -- the screen or its scale can be another by now
		glide.apply(glide.x)
		O.Refresh()
		M.Awake(true)
		pad:Open()
	end)
	panel:SetScript("OnHide", function()
		M.LetGo()
		if not leaving and not panel:IsShown() then -- Esc: the game hides it, and here it is again before the next picture
			D.Settle()
			if O.AnyUnsaved() then
				panel:Show()
				O.Close()
				return
			end
		end
		pad:Close()
		M.Awake(false)
		O.CloseSearch()
		LetBe()
		lookingAt.Now(nil)
		sample:Ring(nil)
		D.shading.Now()
		faint:Go(1)
		M.Drop(hint)
		pointed = nil
		sample:Rest()
		if not panel:IsShown() then -- and not only all of the game's own interface with it
			card:Keep()
			bar:Forget()
			D.Forget()
			if Q.EndDraft() then
				Q.Apply(true)
			end
		end
	end)
	-- Names the samples show: asked for now, so the game has loaded them soon.
	for id in pairs(D.SAMPLE_QUESTS) do
		D.PreviewQuest(id)
	end
	for id in pairs(D.SAMPLE_ITEMS) do
		D.PreviewItem(id)
	end
	M.taken = function()
		showing:Stay()
	end
	M.Awake(false) -- until it shows
end

function O.Toggle()
	if not Q.db then
		return
	end
	if panel and panel:IsShown() then
		Q.InDraft(O.Close)
		return
	end
	Q.BeginDraft()
	Q.InDraft(function()
		if not panel then
			Create()
		end
		O.NewsAgain()
		Show(HOME)
		panel:Show()
		MakeWay(true)
	end)
end

-- The window at one setting, from the tracker itself (TrackerHere.lua).
function O.ShowSetting(id)
	if not Q.db then
		return
	end
	if not (panel and panel:IsShown()) then
		O.Toggle()
	end
	Q.InDraft(function()
		if card.on then -- it asks whether to save
			return
		end
		LetBe()
		O.GoTo(id)
	end)
end

function O.IsOpen()
	return panel ~= nil and panel:IsShown()
end

-- To what a card of what is new is about (`part`), with the card that is on lit for a while; and that one is told.
function O.FollowNews(part)
	O.Told(part)
	if O.PARTS[part] then
		O.OpenPart(part)
	else
		O.GoTo(part)
	end
	showing:Point(part)
end

-- The window at what is new, all of it: the messenger's Show me (Messenger.lua). Or at the one of it that was clicked, `part`: the messenger stays,
-- and the cards of the others are on General.
function O.ShowNews(part)
	if not Q.db then
		return
	end
	if not O.IsOpen() then
		O.Toggle()
	end
	Q.InDraft(function()
		if card.on then -- it asks whether to save
			card:Keep()
		end
		LetBe()
		O.TellAll(part)
		if part then
			MakeWay()
			O.FollowNews(part)
		else
			Open(HOME)
		end
	end)
end

-- Reset all settings, by its command: the window opens at it, and asks as it does for a click.
local AskReset = O.Own(function()
	if not (panel and panel:IsShown()) then
		O.Toggle()
	end
	Q.InDraft(function()
		if card.on then
			card:Keep()
		end
		LetBe()
		O.CloseSearch()
		Show("general", "reset")
	end)
end)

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
		D.Command(function()
			Q.ApplyPreset(command)
		end)
		Q.Print("Layout preset: " .. (command == "compact" and "Compact." or "Comfortable."))
	elseif command == "messenger" then
		Q.Messenger.Again()
	elseif command == "reset" then
		AskReset()
	elseif command == "help" then
		Q.Print("/cqt opens settings (/sqt and /qc work too). /cqt lock, unlock, compact, comfortable, reset, preview, messenger, party, fakeparty 1-4.")
	else
		O.Toggle()
	end
end
