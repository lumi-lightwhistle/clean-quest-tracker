-- Clean Quest Tracker: what isn't saved yet, in the settings window. A change is only on the window's own tracker (Core/Draft.lua). With the
-- first one a bar comes out at the foot of the window, which says what isn't on the real tracker yet and saves it, and it goes again once
-- there is nothing to save. It is also where another module, which a click only shows, is put on the tracker. Closing the window with
-- something unsaved asks first.

local _, Q = ...
local O = Q.Options
local CreateFrame = O.CreateFrame
local D, M = O.Draw, O.Motion
local C, At, Solid, Say = D.C, D.At, D.Solid, D.Say

O.BAR = 66 -- how much taller the window is with it
local THANKS = 4 -- seconds that it says it is saved
local NAMES = 3 -- how many settings it names

------------------------------------------------------------------------------------------------------------------------
-- In words
------------------------------------------------------------------------------------------------------------------------
local function Changes(count)
	return count == 1 and "1 change" or count .. " changes"
end

-- "Text size, Border style and 4 more"
local function Names(lists)
	local names, more = {}, 0
	for _, list in ipairs(lists) do
		for _, spec in ipairs(list) do
			if #names < NAMES then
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

-- What there is to save on the open module and what all of them share: how many, what the bar says, its two lines, and what its gold button
-- does; nil with nothing to save.
local function State()
	local module, used = Q.ThemeKey(), Q.SavedTheme()
	local lists = { O.Unsaved(module), O.Unsaved("tracker") }
	local count = #lists[1] + #lists[2]
	if module ~= used then
		local title = "This is a preview of " .. O.ModuleName()
		return count, count > 0 and title .. ", with " .. Changes(count) or title, "Your tracker still uses " .. O.ModuleName(used),
			"Use " .. O.ModuleName()
	elseif count > 0 then
		local verb = count == 1 and " is" or " are"
		if Tried(lists) then
			return count, Changes(count) .. verb .. " not saved yet", Names(lists) .. ": your tracker shows it while you try", "Save to tracker"
		end
		return count, Changes(count) .. verb .. " not on your tracker yet", Names(lists), "Save to tracker"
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

	local save = D.Button(frame, 0, 0, 150, 38, "", function()
		O.Save()
	end, nil, nil, C.gold)
	local discard = D.Button(frame, 0, 0, 86, 38, "Discard", function()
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
	local offers = {} -- the two buttons, which come and go by themselves too
	for _, button in ipairs({ save, discard }) do
		offers[button] = M.Spring(function(alpha)
			button:SetAlpha(alpha)
			button:SetShown(alpha > 0)
		end, 0.01)
	end

	function bar:Refresh()
		local count, head, under, act = State()
		if count then
			thanks = nil
			M.Drop(bar)
			if save.says ~= act then
				save.says = act
				save:Say(act)
				local wide = math.max(150, 44 + math.ceil(save.label:GetStringWidth()))
				At(save, frame, 1048 - wide, 14, wide, 38)
				At(discard, frame, 1048 - wide - 96, 14)
			end
			title:SetText(head)
			line:SetText(under)
		elseif thanks then
			title:SetText(thanks)
			line:SetText(InCombatLockdown() and Q.InSaved(Q.Tracker.ItemCount) > 0 and "Your tracker updates once the fight ends"
				or "Undo takes the save back too")
		end
		local marked = count ~= nil and count > 0
		if count or thanks then -- as it goes, it stays as it is
			dot:SetShown(marked)
			At(title, frame, marked and 50 or 32, 15)
			At(line, frame, marked and 50 or 32, 36)
			offers[save]:Go(count and 1 or 0)
			offers[discard]:Go(marked and 1 or 0)
		end
		seen:Go((count or thanks) and 1 or 0)
		bar.on = count ~= nil
	end
	-- For a moment it says that it is saved.
	function bar:Thank(words)
		thanks = words
		M.After(bar, THANKS, function()
			thanks = nil
			bar:Refresh()
		end)
	end
	function bar:Forget()
		thanks = nil
		M.Drop(bar)
	end
	bar.frame, bar.title, bar.line, bar.save, bar.discard, bar.dot, bar.seen = frame, title, line, save, discard, dot, seen
	O.bar = bar
	return bar
end

-- What the gold button does: the open module, with what is changed in it, is on the real tracker from now on.
function O.Save()
	local module = Q.ThemeKey()
	local whole = module ~= Q.SavedTheme() or Q.IsDrafted(module)
	O.bar:Thank(whole and "Saved. " .. O.ModuleName() .. " is on your tracker" or "Saved to your tracker")
	D.Save({ [module] = true }, module)
end

------------------------------------------------------------------------------------------------------------------------
-- Closing the window
------------------------------------------------------------------------------------------------------------------------
-- The modules with something unsaved, by their names, and how many changes there are in all.
local function All()
	local names, keys, count = {}, {}, #O.Unsaved("tracker")
	for _, theme in ipairs(Q.THEMES) do
		if Q.IsDrafted(theme.key) then
			names[#names + 1], keys[theme.key] = theme.name, true
			count = count + #O.Unsaved(theme.key)
		end
	end
	return names, keys, count
end

function O.AnyUnsaved()
	return next((select(2, All()))) ~= nil or Q.IsSharedDrafted()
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
		local names, _, count = All()
		local module, used = Q.ThemeKey(), Q.SavedTheme()
		title:SetText(#names == 1 and "Save your changes to " .. names[1] .. "?" or "Save your changes?")
		local are = count == 1 and " is" or " are"
		if #names > 1 then
			line:SetText(Changes(count) .. " in " .. table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names] .. are .. " not saved yet.")
		elseif module ~= used and Q.IsDrafted(module) then
			line:SetText("Saving also puts " .. O.ModuleName() .. " on your tracker.")
		else
			line:SetText(Changes(count) .. are .. " not on your tracker yet.")
		end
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
		local _, keys = All()
		D.Save(keys, Q.IsDrafted(Q.ThemeKey()) and Q.ThemeKey() or Q.SavedTheme())
		leave()
	end, nil, nil, C.gold)
	card.title, card.line, card.seen, card.over = title, line, seen, over
	O.card = card
	return card
end
