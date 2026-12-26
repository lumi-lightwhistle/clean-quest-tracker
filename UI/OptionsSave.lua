-- Clean Quest Tracker: what isn't saved yet, in the settings window. A change is only on the window's own tracker (Core/Draft.lua). With the
-- first one a bar comes out at the foot of the window, which says what isn't saved yet and saves it, and it goes again once there is nothing
-- to save. Saving and using are two things: another module, which a click only shows, can be saved and is not on the tracker for it, and only
-- "Use" there puts it on. Its arrows, Undo and Redo, go through what isn't saved. Closing the window with
-- something unsaved asks first.

local _, Q = ...
local O = Q.Options
local CreateFrame = O.CreateFrame
local D, M = O.Draw, O.Motion
local C, At, Solid, Say = D.C, D.At, D.Solid, D.Say

O.BAR = 66 -- how much taller the window is with it
local THANKS = 4 -- seconds that it says it is saved
local STAYS = 6 -- and once the last change was undone or dropped, to take that back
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

-- What Undo, or with `again` Redo, does with that change. Without a setting it is Reset to default.
local function Step(one, again)
	local spec, name = one.spec, O.ModuleName()
	if one.changes then
		return "Undo brings them back"
	elseif not spec then
		return again and "Redo resets " .. name .. " to default" or "Undo brings your " .. name .. " settings back"
	elseif one.from == one.to then -- one colour for another
		return again and "Redo changes " .. spec.long .. " again" or "Undo puts " .. spec.long .. " back as it was"
	end
	return again and "Redo sets " .. spec.long .. " to " .. one.to or "Undo puts " .. spec.long .. " back to " .. one.from
end

-- "2 changes in other modules are still not saved": what is left in those that aren't open.
local function Remains(left)
	return Changes(left.count) .. " in " .. Whole(left, "other modules") .. (left.count == 1 and " is" or " are") .. " still not saved"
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
		local title = "Preview of " .. O.ModuleName()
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
	local thanks -- what was just done with nothing left to save, in words. `turned`: it was undone or dropped, and that can be taken back
	local pointed -- the arrow that the mouse is on

	-- A click does what the button said as the mouse went down on it, or nothing. That press first finishes a number that is typed or the
	-- colour wheel, and with it the button can say something else or be on its way out, as after the first of a double click.
	local function Offer(width, words, act, ground, icon)
		local button
		button = D.Button(frame, 0, 0, width, 38, words, function()
			D.Settle()
			local pressed = button.wentDown or GetTime()
			button.wentDown = nil
			if button.offered and button.since < pressed then
				act()
			end
		end, icon, icon and 0, ground)
		button.fits = width
		button:HookScript("OnMouseDown", function()
			button.wentDown = GetTime() -- the same all through one picture
		end)
		return button
	end
	-- Undo, and the same the other way round for Redo. While the mouse is on one, the bar says what that does.
	local function Arrow(act, x, again)
		local arrow = Offer(38, "", act, nil, function(button)
			local sign = D.Back(button, x, 8.7, 18, C.ink, 1)
			if again then
				sign:SetTexCoord(1, 0, 0, 1)
			end
			return function(ink)
				sign:SetVertexColor(ink[1], ink[2], ink[3])
			end
		end)
		arrow:HookScript("OnEnter", function()
			pointed = arrow
			bar:Refresh()
		end)
		for _, script in ipairs({ "OnLeave", "OnHide" }) do
			arrow:HookScript(script, function()
				if pointed == arrow then
					pointed = nil
					bar:Refresh()
				end
			end)
		end
		return arrow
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
		O.Quietly(D.Discard)
		bar:Thank("Changes discarded", "Undo brings them back", false, true)
	end)
	local undo
	undo = Arrow(function()
		if not undo.done then -- the press itself took something back: the colour wheel's
			O.Undo()
		end
	end, 10.8)
	undo:HookScript("OnMouseDown", function()
		undo.done = D.TookBack()
	end)
	undo:HookScript("OnClick", function()
		undo.done = nil
	end)
	local redo = Arrow(function()
		O.Undo(true)
	end, 9.6, true)
	local seen = M.Spring(function(share)
		grow(share)
		clip:SetHeight(math.max(1, O.BAR * share))
		clip:SetShown(share > 0)
		frame:SetAlpha(share)
	end, 0.004)
	seen:Go(0)
	local offers = {} -- the buttons, which come and go by themselves too
	for _, button in ipairs({ save, keep, discard, redo, undo }) do
		offers[button] = M.Spring(function(alpha)
			button:SetAlpha(alpha)
			button:SetShown(alpha > 0)
		end, 0.01)
	end

	-- The buttons stand from the right: `on` puts one there, as wide as its words, and returns where the next one ends. One that goes stays
	-- where it is and as it is. `idle`: it is there, dimmed, and does nothing.
	local function Stand(button, on, right, words, idle)
		local offered = on and not idle
		if button.offered ~= offered or on and words and button.says ~= words then
			button.offered, button.since = offered, GetTime()
		end
		button.on = on
		offers[button]:Go(on and (idle and D.DIM or 1) or 0)
		button:SetEnabled(not (on and idle))
		if not on then
			return right
		end
		if words and button.says ~= words then
			button.says = words
			button:Say(words)
			button.fits = math.max(150, 44 + math.ceil(button.label:GetStringWidth()))
		end
		At(button, frame, right - button.fits, 14, button.fits, 38)
		return right - button.fits - 10
	end

	-- What was done is said until another module is open, there is more or less to save, or it isn't the last thing done. What can be taken
	-- back stays while something is only pressed: slid off, that changes nothing.
	local function Over(state)
		return thanks.module ~= Q.ThemeKey() or not thanks.turned and thanks.left ~= (state and state.all or 0)
			or thanks.save ~= D.LastChange() or thanks.redo ~= D.LastUndone()
	end

	function bar:Refresh()
		if bar.waits then
			return
		end
		local state = State()
		if thanks and Over(state) then
			if thanks.turned and thanks.module ~= Q.ThemeKey() then
				D.Lapse(thanks.module)
			end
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
			local marked, turned = not thanks and state.all > 0, thanks and thanks.turned
			local last, following = D.LastChange(), D.LastUndone()
			if pointed == undo and last then
				line:SetText(Step(last))
			elseif pointed == redo and following then
				line:SetText(Step(following, true))
			end
			dot:SetShown(marked)
			At(title, frame, marked and 50 or 32, 15)
			At(line, frame, marked and 50 or 32, 36)
			-- What is left is offered where the click just was, so not before that is over. With all of it undone or dropped nothing moves.
			local gold, other = state and state.gold, state and state.keep
			local right
			if turned then
				right = Stand(save, true, 1048, nil, gold ~= save.says)
				right = Stand(keep, keep.on, right, nil, other ~= keep.says)
				right = Stand(discard, true, right, nil, true)
			else
				right = Stand(save, state ~= nil and not (thanks and state.rest), 1048, gold)
				right = Stand(keep, other ~= nil, right, other)
				right = Stand(discard, state ~= nil and state.count > 0, right)
			end
			local steps = turned or state ~= nil and state.count > 0
			right = Stand(redo, steps, right, nil, not following)
			Stand(undo, steps, right + 6, nil, not last)
		else
			for button in pairs(offers) do
				button.offered = false
			end
		end
		seen:Go((state or thanks) and 1 or 0)
		bar.on, bar.rest = state ~= nil, state ~= nil and state.rest
	end
	-- For a moment it says that it is saved. `shown`: whether that is anything the real tracker shows. Or, `turned`, that nothing is left to
	-- save, with the arrows to take that back.
	function bar:Thank(head, under, shown, turned)
		local state = State()
		thanks = { title = head, line = under, shown = shown, turned = turned, module = Q.ThemeKey(), left = state and state.all or 0, save = D.LastChange(),
			redo = D.LastUndone() }
		local function Done()
			if turned and pointed then
				return M.After(bar, STAYS, Done)
			elseif turned then
				D.Lapse(thanks.module)
			end
			thanks = nil
			bar:Refresh()
		end
		M.After(bar, turned and STAYS or THANKS, Done)
		bar:Refresh()
	end
	-- After Undo, or with `again` Redo.
	function bar:Turned(one, again)
		if D.Unsaved() > 0 then
			return bar:Refresh()
		end
		local spec, left = one.spec, All()
		bar:Thank(spec and one.from ~= one.to and spec.long .. " is " .. (again and one.to or one.from) .. " again" or (spec and spec.long or O.ModuleName()) .. " is as it was",
			left.count > 0 and Remains(left) or "Nothing left to save", false, true)
	end
	function bar:Forget()
		thanks, pointed = nil, nil
		M.Drop(bar)
	end
	bar.frame, bar.title, bar.line, bar.save, bar.keep, bar.discard, bar.undo, bar.redo, bar.dot, bar.seen
		= frame, title, line, save, keep, discard, undo, redo, dot, seen
	O.bar = bar
	return bar
end

-- Runs act(...) and returns what it does. The bar says nothing meanwhile: the caller has it say what was done.
function O.Quietly(act, ...)
	O.bar.waits = true
	local ok, result = pcall(act, ...)
	O.bar.waits = nil
	if not ok then
		error(result, 0)
	end
	return result
end

-- What the gold button does: the open module, with what is changed in it, is on the real tracker from now on.
function O.Save()
	local module = Q.ThemeKey()
	local whole = module ~= Q.SavedTheme() or Q.IsDrafted(module)
	O.Quietly(D.Save, { [module] = true }, module)
	local left = All()
	O.bar:Thank(whole and "Saved. " .. O.ModuleName() .. " is on your tracker" or "Saved to your tracker",
		left.count > 0 and Remains(left) or "Your tracker is up to date", true)
end

-- Saves all there is, and the real tracker keeps the module it uses. Returns what it was.
local function KeepAll()
	local all = All()
	O.Quietly(D.Save, all.keys, Q.SavedTheme())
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
