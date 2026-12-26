-- Clean Quest Tracker: what isn't saved yet, in the settings window. A change is only on the window's own tracker (Core/Draft.lua). With the
-- first one a bar comes out at the foot of the window, which says what isn't saved yet and saves it, and it goes again once there is nothing
-- to save. Saving and using are two things: another module, which a click only shows, can be saved and is not on the tracker for it, and only
-- "Use" there puts it on. Closing the window with something unsaved asks first.

local _, Q = ...
local O = Q.Options
local CreateFrame = O.CreateFrame
local D, M = O.Draw, O.Motion
local C, At, Solid, Say = D.C, D.At, D.Solid, D.Say

O.BAR = 66 -- how much taller the window is with it
local THANKS = 4 -- seconds that it says it is saved
local NAMES = 3 -- how many settings it names, and one less beside three buttons: the longest would reach under them

------------------------------------------------------------------------------------------------------------------------
-- In words
------------------------------------------------------------------------------------------------------------------------
local function Changes(count)
	return count == 1 and "1 change" or count .. " changes"
end

-- "Text size, Border style and 4 more"
local function Names(lists, most)
	local names, more = {}, 0
	for _, list in ipairs(lists) do
		for _, spec in ipairs(list) do
			if #names < most then
				names[#names + 1] = spec.long
			else
				more = more + 1
			end
		end
	end
	if more > 0 then
		names[#names + 1] = more .. " more"
	end
	local last = table.remove(names)
	return #names > 0 and table.concat(names, ", ") .. " and " .. last or last or ""
end

-- Whether all of them can be seen on the real tracker already.
local function Tried(lists)
	for _, list in ipairs(lists) do
		for _, spec in ipairs(list) do
			if not Q.IsTried(spec.keys[1]) then
				return false
			end
		end
	end
	return true
end

-- All that isn't saved, wherever it is. names: the modules by their names; keys: by their keys; count: how many changes in all; now: how
-- many of them the real tracker shows once they are saved, with the module it uses; parts: how many modules they are in, and Tracker
-- settings is one too.
local function All()
	local shared = #O.Unsaved("tracker")
	local all = { names = {}, keys = {}, count = shared, now = shared + #O.Unsaved(Q.SavedTheme()) }
	for _, theme in ipairs(Q.THEMES) do
		if Q.IsDrafted(theme.key) then
			all.names[#all.names + 1], all.keys[theme.key] = theme.name, true
			all.count = all.count + #O.Unsaved(theme.key)
		end
	end
	all.parts = #all.names + (shared > 0 and 1 or 0)
	return all
end

-- What it is that is saved, "Thunder Bluff", when it is in one place, or `every`.
local function Whole(all, every)
	return all.parts > 1 and every or all.names[1] or O.TRACKER
end

-- What saving all of it does to the real tracker.
local function Keeps(all)
	return "Your tracker still uses " .. O.ModuleName(Q.SavedTheme()) .. ". " .. (all.now > 0 and "Saving updates it too" or "Saving won't change it")
end

-- What the bar has for what there is to save, or nil with nothing: `title` and `line`; `gold`, what its gold button is called; `keep`, what
-- the one beside it is called, which saves all there is and leaves the module on the tracker; `rest`: the gold one is that one, since the
-- open module has nothing to save. `count`: the changes of the open module and of what all of them share, and `all` of them everywhere.
-- Never more than Discard, `keep` and `gold`.
local function State()
	local module, used = Q.ThemeKey(), Q.SavedTheme()
	local lists = { O.Unsaved(module), O.Unsaved("tracker") }
	local all = All()
	local count = #lists[1] + #lists[2]
	local other = all.count - count -- in the modules that aren't open
	local keep = "Save " .. Whole(all, "all changes")
	local there = other > 0 and Changes(other) .. " in " .. (all.parts == 1 and all.names[1] or "other modules") .. (other == 1 and " is" or " are")
		.. " not saved yet"
	if module ~= used then
		local title = "This is a preview of " .. O.ModuleName()
		if count > 0 then
			title = title .. ", with " .. Changes(count) .. (#lists[1] == 0 and " in " .. O.TRACKER or "")
		elseif there then
			title = title .. ". " .. there
		end
		local some = all.count > 0
		return { count = count, all = all.count, title = title, line = some and Keeps(all) or "Your tracker still uses " .. O.ModuleName(used),
			gold = "Use " .. O.ModuleName(), keep = some and keep or nil }
	elseif count > 0 then
		local tried = Tried(lists)
		return { count = count, all = all.count, title = Changes(count) .. (count == 1 and " is" or " are") .. (tried and " not saved yet" or " not on your tracker yet"),
			line = Names(lists, there and NAMES - 1 or NAMES) .. (tried and ": your tracker shows it while you try" or ""), gold = "Save to tracker", keep = there and keep or nil }
	elseif there then
		return { count = 0, all = all.count, title = there, line = Keeps(all), gold = keep, rest = true }
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The bar
------------------------------------------------------------------------------------------------------------------------
-- On `window`, under what is `height` tall of it. grow(share) makes the window so much taller.
function O.NewBar(window, width, height, grow)
	local bar = {}
	local clip = At(CreateFrame("Frame", nil, window), window, 0, height - 4, width, 1)
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(window:GetFrameLevel() + 5)
	local frame = At(CreateFrame("Frame", nil, clip), clip, 0, 0, width, O.BAR)
	local dot = D.Dot(frame, 32, 22)
	local title, line = Say(frame, 16, 50, 15, 1, nil, C.title), Say(frame, 13, 50, 36, 1, nil, C.soft)
	local thanks -- what was just saved, in words

	-- A click does what the button said as the mouse went down on it, or nothing. That press first finishes a number that is typed or the
	-- colour wheel, and with it the button can say something else or be on its way out, as after the first of a double click.
	local function Offer(width, words, act, ground)
		local button
		button = D.Button(frame, 0, 0, width, 38, words, function()
			D.Settle()
			local pressed = button.wentDown or GetTime()
			button.wentDown = nil
			if button.offered and button.since < pressed then
				act()
			end
		end, nil, nil, ground)
		button:HookScript("OnMouseDown", function()
			button.wentDown = GetTime() -- the same all through one picture
		end)
		return button
	end
	local save = Offer(150, "", function()
		if bar.rest then
			O.SaveAll()
		else
			O.Save()
		end
	end, C.gold)
	local keep = Offer(150, "", function()
		O.SaveAll()
	end)
	local discard = Offer(86, "Discard", function()
		D.Change(function()
			Q.DropDraft(Q.ThemeKey())
			D.Changed()
		end, "Changes discarded")
	end)
	local seen = M.Spring(function(share)
		grow(share)
		clip:SetHeight(math.max(1, O.BAR * share))
		clip:SetShown(share > 0)
		frame:SetAlpha(share)
	end, 0.004)
	seen:Go(0)
	local offers = {} -- the buttons, which come and go by themselves too
	for _, button in ipairs({ save, keep, discard }) do
		offers[button] = M.Spring(function(alpha)
			button:SetAlpha(alpha)
			button:SetShown(alpha > 0)
		end, 0.01)
	end

	-- The buttons stand from the right: `on` puts one there, as wide as its words, and returns where the next one ends. One that goes stays
	-- where it is and as it is.
	local function Stand(button, on, right, words)
		if button.offered ~= on or on and button.says ~= words then
			button.offered, button.since = on, GetTime()
		end
		offers[button]:Go(on and 1 or 0)
		if not on then
			return right
		end
		if words and button.says ~= words then
			button.says = words
			button:Say(words)
			button.fits = math.max(150, 44 + math.ceil(button.label:GetStringWidth()))
		end
		local wide = button.fits or 86
		At(button, frame, right - wide, 14, wide, 38)
		return right - wide - 10
	end

	-- What was saved is said until something else is so: another module is open, there is more or less to save, or it isn't the last thing done.
	local function Over(state)
		return thanks.module ~= Q.ThemeKey() or thanks.left ~= (state and state.all or 0) or thanks.save ~= D.LastChange()
	end

	function bar:Refresh()
		if bar.saving then
			return
		end
		local state = State()
		if thanks and Over(state) then
			thanks = nil
			M.Drop(bar)
		end
		if thanks then
			title:SetText(thanks.title)
			line:SetText(thanks.shown and InCombatLockdown() and Q.InSaved(Q.Tracker.ItemCount) > 0 and "Your tracker updates once the fight ends" or thanks.line)
		elseif state then
			title:SetText(state.title)
			line:SetText(state.line)
		end
		if state or thanks then -- as it goes, it stays as it is
			local marked = not thanks and state.all > 0
			dot:SetShown(marked)
			At(title, frame, marked and 50 or 32, 15)
			At(line, frame, marked and 50 or 32, 36)
			-- What is left is offered in the same place as what was just clicked, so not before that is over.
			local right = Stand(save, state ~= nil and not (thanks and state.rest), 1048, state and state.gold)
			right = Stand(keep, state ~= nil and state.keep ~= nil, right, state and state.keep)
			Stand(discard, state ~= nil and state.count > 0, right)
		else
			for button in pairs(offers) do
				button.offered = false
			end
		end
		seen:Go((state or thanks) and 1 or 0)
		bar.on, bar.rest = state ~= nil, state ~= nil and state.rest
	end
	-- For a moment it says that it is saved. `shown`: whether that is anything the real tracker shows.
	function bar:Thank(head, under, shown)
		local state = State()
		thanks = { title = head, line = under, shown = shown, module = Q.ThemeKey(), left = state and state.all or 0, save = D.LastChange() }
		M.After(bar, THANKS, function()
			thanks = nil
			bar:Refresh()
		end)
		bar:Refresh()
	end
	function bar:Forget()
		thanks = nil
		M.Drop(bar)
	end
	bar.frame, bar.title, bar.line, bar.save, bar.keep, bar.discard, bar.dot, bar.seen = frame, title, line, save, keep, discard, dot, seen
	O.bar = bar
	return bar
end

-- Saves, without the bar saying what is left before it has said that it is saved. The caller brings it up to date.
local function Save(modules, use, words)
	O.bar.saving = true
	local ok, problem = pcall(D.Save, modules, use, words)
	O.bar.saving = nil
	if not ok then
		error(problem, 0)
	end
end

-- What the gold button does: the open module, with what is changed in it, is on the real tracker from now on.
function O.Save()
	local module = Q.ThemeKey()
	local whole = module ~= Q.SavedTheme() or Q.IsDrafted(module)
	Save({ [module] = true }, module, "Saved " .. (whole and O.ModuleName() or O.TRACKER))
	local left = All()
	O.bar:Thank(whole and "Saved. " .. O.ModuleName() .. " is on your tracker" or "Saved to your tracker",
		left.count > 0 and Changes(left.count) .. " in " .. Whole(left, "other modules") .. (left.count == 1 and " is" or " are") .. " still not saved"
		or "Undo takes the save back too", true)
end

-- Saves all there is, and the real tracker keeps the module it uses. Returns what it was.
local function KeepAll()
	local all = All()
	Save(all.keys, Q.SavedTheme(), "Saved " .. Whole(all, "all changes"))
	return all
end

-- What the button beside it does.
function O.SaveAll()
	local all = KeepAll()
	O.bar:Thank("Saved " .. Whole(all, "all changes"),
		"Your tracker still uses " .. O.ModuleName(Q.SavedTheme()) .. (all.now > 0 and " and is up to date" or ", as it was"), all.now > 0)
end

------------------------------------------------------------------------------------------------------------------------
-- Closing the window
------------------------------------------------------------------------------------------------------------------------
function O.AnyUnsaved()
	return next(All().keys) ~= nil or Q.IsSharedDrafted()
end

-- What is asked, over all of `window`. card:Ask() asks it, card:Keep() goes back to the window. leave() closes that.
function O.NewCard(window, width, leave)
	local card = {}
	local over = CreateFrame("Frame", nil, window)
	over:SetPoint("TOPLEFT", 4, -4)
	over:SetPoint("BOTTOMRIGHT", -4, 4)
	over:SetFrameLevel(window:GetFrameLevel() + 400)
	over:EnableMouse(true)
	over:EnableMouseWheel(true)
	over:SetScript("OnMouseWheel", function() end) -- the page under it stays
	Solid(over, "BACKGROUND", C.black, 0.62):SetAllPoints()
	local box = At(CreateFrame("Frame", nil, over), over, width / 2 - 224, 286, 440, 146)
	D.Box(box, 8, C.panel, C.buttonEdge)
	local title, line = Say(box, 19, 24, 20, 1, nil, C.title), Say(box, 13.5, 24, 50, 1, nil, C.soft)
	local seen = M.Spring(function(share)
		over:SetAlpha(share)
		over:SetShown(share > 0)
	end, 0.01)
	seen:Go(0)
	-- Says what there is to save: also when a command, meanwhile, saves or drops some of it. With nothing left it goes.
	function card:Refresh()
		if not card.on then
			return
		elseif not O.AnyUnsaved() then
			card:Keep()
			return
		end
		local all = All()
		local names, count = all.names, all.count
		title:SetText(#names == 1 and "Save your changes to " .. names[1] .. "?" or "Save your changes?")
		local are = count == 1 and " is" or " are"
		if #names > 1 then
			line:SetText(Changes(count) .. " in " .. table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names] .. are .. " not saved yet.")
		elseif all.now < count then
			line:SetText(Keeps(all) .. ".")
		else
			line:SetText(Changes(count) .. are .. " not on your tracker yet.")
		end
		card.save:Say(all.now < count and "Save " .. Whole(all, "all changes") or "Save to tracker")
		local wide = math.max(124, 40 + math.ceil(card.save.label:GetStringWidth()))
		At(card.save, box, 416 - wide, 92, wide, 34)
		At(card.discard, box, 416 - wide - 94, 92)
	end
	function card:Ask()
		card.on = true
		card:Refresh()
		seen:Go(1)
	end
	function card:Keep()
		card.on = false
		seen:Go(0)
	end
	card.keep = D.Button(box, 24, 92, 104, 34, "Keep editing", card.Keep)
	card.discard = D.Button(box, 198, 92, 86, 34, "Discard", leave)
	card.save = D.Button(box, 292, 92, 124, 34, "Save to tracker", function()
		KeepAll()
		O.bar:Refresh()
		leave()
	end, nil, nil, C.gold)
	card.title, card.line, card.seen, card.over = title, line, seen, over
	O.card = card
	return card
end
