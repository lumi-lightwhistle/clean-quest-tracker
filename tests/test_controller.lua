-- Reaching the tracker with a controller (UI/FrameGamepad.lua, GitHub #57). With the gamepad UI on, the Shortcuts
-- bar's D-pad Up hands the tracker to the gamepad UI's frame manager; the D-pad moves quest to quest, A, Y and X act
-- on the quest, B gives the tracker back. Everything goes through the calls Blizzard wraps for add-ons, never in
-- combat. With the gamepad UI off, nothing is set up.
local check = TEST.check
local Q, T = TEST.Q, TEST.T
local F = Q.Frame
local G = F._gamepad

-- The stand-ins this suite adds; put back at the end (even if a check errors) so no other suite sees them.
local saved = {}
local function Stub(owner, key, value)
	saved[#saved + 1] = { owner, key, owner[key] }
	owner[key] = value
end

local calls = {}
local function Log(text)
	calls[#calls + 1] = text
end
local function Index(text)
	for index, call in ipairs(calls) do
		if call == text then
			return index
		end
	end
end
local function Count(text)
	local count = 0
	for _, call in ipairs(calls) do
		if call == text then
			count = count + 1
		end
	end
	return count
end
local function Called(text)
	return Index(text) ~= nil
end
local function Before(first, second)
	local a, b = Index(first), Index(second)
	return a ~= nil and b ~= nil and a < b
end

-- Plain-table frames. The stub frames in tests/wow.lua answer any field with a function, which this code would take
-- for a map icon or a parent.
local function Region(parent, fields)
	local region = fields or {}
	region._parent, region._shown, region._scripts = parent, true, {}
	function region:GetParent()
		return self._parent
	end
	function region:IsShown()
		return self._shown
	end
	function region:GetCenter()
		return self._x, self._x and 0
	end
	function region:IsVisible()
		local at = self
		while at do
			if not at._shown then
				return false
			end
			at = at._parent
		end
		return true
	end
	function region:Show()
		self._shown = true
	end
	function region:Hide()
		local was = self._shown
		self._shown = false
		if was and self._scripts.OnHide then
			self._scripts.OnHide(self)
		end
	end
	function region:SetScript(handler, fn)
		self._scripts[handler] = fn
	end
	function region:GetScript(handler)
		return self._scripts[handler]
	end
	function region:HookScript(handler, fn)
		local old = self._scripts[handler]
		self._scripts[handler] = function(...)
			if old then
				old(...)
			end
			return fn(...)
		end
	end
	function region:GetFrameLevel()
		return 1
	end
	function region:GetBottom() end
	function region:IsMouseOver()
		return false
	end
	function region:EnableGamePadButton(on)
		self.padOn = on
	end
	function region:SetPropagateKeyboardInput(on)
		self.propagate = on
	end
	return region
end

local function Run()
	G.Reset()
	local gamepad = false
	Stub(_G, "InputUtil", {
		IsGamepadUIEnabled = function()
			return gamepad
		end,
	})

	-- The tracker frame and its parts.
	local host = Region(nil)
	local header = Region(host)
	for _, key in ipairs({ "focus", "expand", "target", "cog", "minimize", "lock", "find", "box", "guardLeft",
		"guardRight" }) do
		header[key] = Region(header)
	end
	-- Left to right on the bar: focus mode, the zone tools, the title (the bar's middle), the cog; no party target.
	header.focus._x, header.expand._x, header._x, header.cog._x = 10, 20, 50, 90
	header.target:Hide()
	local scroll = Region(host)
	local strip, grip = Region(host), Region(host)
	Stub(F, "host", host)
	Stub(F, "parts", { header = header, strip = strip, grip = grip })
	Stub(F, "ShowControls", function(show)
		Log("bar icons " .. tostring(show))
	end)
	Stub(F, "InView", function(region)
		return not region.offscreen
	end)
	Stub(F, "ScrollIntoView", function(region)
		Log("scroll to " .. tostring(region.qcZone or region.id))
	end)
	Stub(F, "Layout", function()
		Log("layout")
	end)

	-- The list: a zone heading, two quests with map icons, one without, one untracked.
	local module = Region(Region(scroll))
	function module:OnBlockHeaderClick(block, mouseButton)
		Log("header click " .. tostring(block.qcZone or block.id) .. " " .. mouseButton)
	end
	local function Block(fields)
		local block = Region(module, fields)
		block.HeaderButton = Region(block)
		return block
	end
	local zone = Block({ qcZone = "Elwynn Forest" })
	local q1, q2 = Block({ id = 101, qcWatched = true }), Block({ id = 102 })
	q1.poiButton, q2.poiButton = Region(q1), Region(q2)
	local q3 = Block({ id = 103 })
	local q4 = Block({ id = 104, qcUntracked = true })
	module.firstBlock, zone.nextBlock, q1.nextBlock, q2.nextBlock, q3.nextBlock = zone, q1, q2, q3, q4
	Stub(T, "module", module)
	local items = {}
	Stub(T, "ItemButtonFor", function(block)
		local item = items[block]
		return item and item:IsVisible() and item or nil
	end)
	Stub(T, "OpenQuestMenu", function(block)
		Log("menu " .. block.id)
	end)
	Stub(T, "ShowOnMap", function(questID)
		Log("map " .. questID)
	end)
	Stub(C_QuestLog, "RemoveQuestWatch", function(questID)
		Log("untrack " .. questID)
	end)
	Stub(_G, "ObjectiveTrackerFrame", Region(nil))
	ObjectiveTrackerFrame:Hide()
	Stub(_G, "UIErrorsFrame", {
		AddMessage = function(_, text)
			Log("error " .. text)
		end,
	})

	-- The gamepad UI: its frame manager, the cursor and the setters Blizzard lets add-ons call.
	local manager = { shownFrames = {} }
	local function Held(frame)
		for index, shown in ipairs(manager.shownFrames) do
			if shown == frame then
				return index
			end
		end
	end
	function manager:FrameShown(frame)
		Log("FrameShown")
		if Held(frame) then
			return false
		end
		table.insert(self.shownFrames, frame)
		frame.OnSmartNavFocus(frame)
		frame.FocusGamepad(frame)
		return true
	end
	function manager:FrameHidden(frame)
		Log("FrameHidden")
		local index = Held(frame)
		if index then
			table.remove(self.shownFrames, index)
			frame.UnfocusGamepad(frame)
		end
	end
	Stub(_G, "GamepadMode", { FrameControlsManager = manager })
	local nav = {}
	function nav:SetTargetButtonForFrame(frame, button)
		Log("target")
		self.current = button
		frame.SmartNavigationOnSelect(frame, button)
	end
	function nav:RemovePanelInfo()
		Log("forget")
	end
	function nav.RefreshButtonGroups()
		Log("refresh groups")
	end
	function nav:GetCurrentButton()
		return self.current
	end
	Stub(_G, "SmartNavigation", nav)
	local ignored, jumps, writes = {}, {}, 0
	Stub(_G, "SMART_NAV_INPUT_DIRECTION", {
		UP = { dirKey = "up" },
		DOWN = { dirKey = "down" },
		LEFT = { dirKey = "left" },
		RIGHT = { dirKey = "right" },
	})
	Stub(_G, "SmartNavigation_MarkFrameIgnored", function(frame, alone)
		writes = writes + 1
		ignored[frame] = alone and "alone" or true
	end)
	Stub(_G, "SmartNavigation_ClearIgnoreStatus", function(frame)
		writes = writes + 1
		ignored[frame] = false
	end)
	Stub(_G, "SmartNavigation_AddJumpNavigationOverride", function(button, direction, target)
		writes = writes + 1
		jumps[button] = jumps[button] or {}
		jumps[button][direction.dirKey] = target
	end)
	Stub(_G, "SmartNavigation_ClearJumpNavigationOverridesInDirection", function(button, direction)
		writes = writes + 1
		jumps[button] = jumps[button] or {}
		jumps[button][direction.dirKey] = nil
	end)

	-- The Shortcuts bar: D-pad Up sits on the left side's second button unless the sides are swapped.
	local left2, right2 = Region(nil), Region(nil)
	local bar = { Left = { ActionButton2 = left2 }, Right = { ActionButton2 = right2 }, dpadTopButton = left2 }
	Stub(_G, "GamepadMainActionBarFrame", { PageUnit = { ShortcutsActionBar = bar } })
	local function Press(button)
		local post = button:GetScript("PostClick")
		if post then
			post(button, "LeftButton", true)
			post(button, "LeftButton", false)
		end
	end
	local function Holds()
		return G.State().holds
	end
	-- A press on the frame: true when it is passed on to the gamepad UI.
	local pad = function(key)
		host:GetScript("OnGamePadButtonDown")(host, key)
		return host.propagate
	end

	--------------------------------------------------------------------------------------------------------------------
	-- Off
	--------------------------------------------------------------------------------------------------------------------
	F.SetUpGamepad()
	check("C1 gamepad UI off: nothing is set up", not G.State().set and host.OnSmartNavFocus == nil
		and left2:GetScript("PostClick") == nil and writes == 0)
	calls = {}
	F.GamepadRefresh()
	WOW.RunTimers()
	check("C2 off: the refresh every layout asks for calls nothing of the gamepad UI", #calls == 0, #calls)

	--------------------------------------------------------------------------------------------------------------------
	-- Set up, and the way in
	--------------------------------------------------------------------------------------------------------------------
	gamepad = true
	F.SetUpGamepad()
	check("C3 on: the frame answers the gamepad UI as Blizzard's tracker does", host.OnSmartNavFocus
		and host.SmartNavigationCloseHandler and host.SmartNavigationOnSelect and host.FocusGamepad and host.UnfocusGamepad
		and host:GetScript("OnGamePadButtonDown") and writes == 0 and true)
	check("C4 both buttons that can hold D-pad Up are hooked", left2:GetScript("PostClick") ~= nil
		and right2:GetScript("PostClick") ~= nil)
	local before = writes
	F.SetUpGamepad()
	check("C6 set up once (again after a loading screen changes nothing)", writes == before)

	calls = {}
	Press(right2)
	check("C7 the other side's button does nothing", not Called("FrameShown"))
	Press(left2)
	check("C8 D-pad Up hands the tracker to the gamepad UI, once", Count("FrameShown") == 1 and Holds())
	check("C9 the cursor starts on the first quest's map icon, not the zone heading", nav.current == q1.poiButton)
	check("C5 the cursor skips what needs a mouse or a keyboard", ignored[header.lock] and ignored[header.minimize]
		and ignored[header.find] and ignored[header.box] and ignored[strip] and ignored[grip]
		and not ignored[header] and not ignored[header.cog])
	check("C10 the frame takes the pad's buttons while it has the cursor, passing them on", G.State().focused
		and host.padOn == true and host.propagate == true)
	check("C11 the list follows the cursor", Called("scroll to 101"))

	--------------------------------------------------------------------------------------------------------------------
	-- Moving
	--------------------------------------------------------------------------------------------------------------------
	local function Jump(button, dir)
		return (jumps[button] or {})[dir]
	end
	check("C12 Up and Down go row to row", Jump(q1.poiButton, "up") == zone.HeaderButton
		and Jump(q1.poiButton, "down") == q2.poiButton and Jump(q2.poiButton, "down") == q3.HeaderButton
		and Jump(q3.HeaderButton, "up") == q2.poiButton)
	check("C13 the first row's Up goes to the Quests bar, the bar's Down to the first row",
		Jump(zone.HeaderButton, "up") == header and Jump(header, "down") == zone.HeaderButton
		and Jump(header.cog, "down") == zone.HeaderButton)
	check("C46 the bar's controls in a line, left to right; nowhere past the ends or above",
		Jump(header.focus, "left") == true and Jump(header.focus, "right") == header.expand
		and Jump(header.expand, "right") == header and Jump(header, "left") == header.expand
		and Jump(header, "right") == header.cog and Jump(header.cog, "right") == true and Jump(header, "up") == true
		and Jump(header.target, "right") == nil)
	check("C14 the last row's Down, and Left and Right without an item, go nowhere", Jump(q4.HeaderButton, "down") == true
		and Jump(q1.poiButton, "left") == true and Jump(q1.poiButton, "right") == true)
	check("C15 a quest with a map icon stops there, its title is skipped; without one, the title is the stop",
		ignored[q1.HeaderButton] == true and ignored[q3.HeaderButton] == false and ignored[zone.HeaderButton] == false)
	check("C15b a quest that takes clicks all over is skipped itself, not what is in it", ignored[q1] == "alone")
	before = writes
	G.Refresh()
	check("C16 a refresh with nothing changed writes nothing", writes == before, writes - before)

	local item = Region(q2)
	items[q2] = item
	F.GamepadRefresh()
	WOW.RunTimers()
	check("C17 an item: Right from the icon, Left back, Up and Down to the rows around it",
		Jump(q2.poiButton, "right") == item and Jump(item, "left") == q2.poiButton and Jump(item, "up") == q1.poiButton
		and Jump(item, "down") == q3.HeaderButton)

	calls = {}
	host.SmartNavigationOnSelect(host, header)
	host.SmartNavigationOnSelect(host, q1.poiButton)
	check("C18 the cursor on the Quests bar shows its icons, and hides them again off it",
		Before("bar icons true", "bar icons false"))
	host.SmartNavigationOnSelect(host, q2.poiButton)
	nav.current = nil
	host.OnSmartNavFocus(host)
	check("C50 back from the quest menu: back on the quest it was on",
		nav.current == q2.poiButton)
	host.UnfocusGamepad(host)
	host.SmartNavigationOnSelect(host, q1.poiButton)
	nav.current = q1.poiButton
	host.OnSmartNavFocus(host)
	host.FocusGamepad(host)
	check("C57 coming back, the gamepad UI's own first pick (its last button, maybe another quest's by now) is not "
		.. "taken for where the cursor was", nav.current == q2.poiButton)

	--------------------------------------------------------------------------------------------------------------------
	-- Button prompts
	--------------------------------------------------------------------------------------------------------------------
	local poi, title, untracked = G.Labels(q1.poiButton), G.Labels(q3.HeaderButton), G.Labels(q4.HeaderButton)
	check("C19 on a map icon: A Focus, Y Options, X Show on map, B Back", poi.PAD1 == "Focus" and poi.PAD4 == "Options"
		and poi.PAD3 == "Show on map" and poi.PAD2 == "Back")
	check("C20 on a title: A Show on map, X Stop tracking (not on an untracked quest)", title.PAD1 == "Show on map"
		and title.PAD3 == "Stop tracking" and untracked.PAD3 == nil)
	local heading = G.Labels(zone.HeaderButton)
	check("C21 on a zone heading: A only; on an item: A Use", heading.PAD1 == "Collapse" and heading.PAD4 == nil
		and heading.PAD3 == nil and G.Labels(item).PAD1 == "Use")
	local locale, collapse, expand = Q.locale, CONTEXT_ACTION_LABEL_COLLAPSE, CONTEXT_ACTION_LABEL_EXPAND
	Stub(Q, "locale", "deDE")
	Stub(_G, "CONTEXT_ACTION_LABEL_COLLAPSE", "Ausblenden")
	Stub(_G, "CONTEXT_ACTION_LABEL_EXPAND", "Erweitern")
	Stub(Q.db.collapsed, zone.qcZone, true)
	check("C21a zone and tracker prompts use the game's labels for the right action",
		G.Labels(zone.HeaderButton).PAD1 == "Erweitern" and G.Labels(header).PAD1 == "Ausblenden")
	Q.db.collapsed[zone.qcZone], Q.locale = nil, locale
	CONTEXT_ACTION_LABEL_COLLAPSE, CONTEXT_ACTION_LABEL_EXPAND = collapse, expand
	Stub(T, "SearchActive", function()
		return true
	end)
	check("C49 while searching, A on a zone heading does nothing, so it has no prompt",
		G.Labels(zone.HeaderButton).PAD1 == nil)
	Stub(T, "SearchActive", function()
		return false
	end)
	Stub(_G, "QuestUtil", {
		CanRemoveQuestWatch = function()
			return false
		end,
	})
	check("C56 X offers Stop tracking only where the quest menu would", G.Labels(q3.HeaderButton).PAD3 == nil)
	Stub(_G, "QuestUtil", {
		CanRemoveQuestWatch = function()
			return true
		end,
	})

	--------------------------------------------------------------------------------------------------------------------
	-- A, Y, X, B
	--------------------------------------------------------------------------------------------------------------------
	calls = {}
	nav.current = q1.poiButton
	check("C22 Y on a quest opens its menu and keeps the press", pad("PAD4") == false and Called("menu 101"))
	WOW.RunTimers()
	check("C48 after a kept press, the next ones pass on again", host.propagate == true)
	check("C23 A, B and the rest pass on to the gamepad UI", pad("PAD1") == true and pad("PAD2") == true)
	calls = {}
	check("C24 X on a map icon: gives the tracker back, then opens the map", pad("PAD3") == false
		and Before("FrameHidden", "map 101") and not Holds())
	check("C25 given back: the frame stops taking the pad's buttons", host.padOn == false and pad("PAD4") == true)

	Press(left2)
	nav.current = q3.HeaderButton
	calls = {}
	check("C26 X on a title: stops tracking it, as Blizzard's tracker does", pad("PAD3") == false
		and Called("untrack 103") and not Holds())
	Press(left2)
	nav.current = q4.HeaderButton
	check("C27 X on an untracked quest passes on", pad("PAD3") == true and Holds())
	nav.current = zone.HeaderButton
	check("C28 Y and X on a zone heading pass on", pad("PAD4") == true and pad("PAD3") == true)

	calls = {}
	q3.HeaderButton.OnSmartNavClick(q3.HeaderButton)
	check("C29 A on a title gives the tracker back, then shows the quest on the map (not the title's own click)",
		Before("FrameHidden", "map 103") and not Called("header click 103 LeftButton"))
	Press(left2)
	calls = {}
	zone.HeaderButton.OnSmartNavClick(zone.HeaderButton)
	check("C30 A on a zone heading folds it and keeps the cursor", Called("header click Elwynn Forest LeftButton")
		and not Called("FrameHidden") and Holds())
	Q.db.collapsed["Elwynn Forest"] = true
	nav.current = zone.HeaderButton
	host.SmartNavigationOnSelect(host, zone.HeaderButton)
	G.Refresh()
	local shown = G.State().footer
	check("C47 the prompts follow the list: a zone folded under the cursor says Expand", shown and shown.PAD1 == "Expand")
	Q.db.collapsed["Elwynn Forest"] = nil
	calls = {}
	check("C31 B gives the tracker back, and the prompts go", host.SmartNavigationCloseHandler(host) == true
		and Called("FrameHidden") and not Holds() and G.State().footer == nil)

	--------------------------------------------------------------------------------------------------------------------
	-- The list changing under the cursor
	--------------------------------------------------------------------------------------------------------------------
	Press(left2)
	nav.current = q2.poiButton
	host.SmartNavigationOnSelect(host, q2.poiButton)
	q2:Hide()
	F.GamepadRefresh()
	WOW.RunTimers()
	check("C32 the quest under the cursor goes away: the cursor moves to the row that took its place",
		nav.current == q3.HeaderButton and Jump(q1.poiButton, "down") == q3.HeaderButton)
	q2:Show()
	F.GamepadRefresh()
	WOW.RunTimers()

	nav.current = item
	host.SmartNavigationOnSelect(host, item)
	items[q2], item._parent, items[q3] = nil, q3, item
	F.GamepadRefresh()
	WOW.RunTimers()
	check("C33 an item button handed to another quest: the cursor stays with its quest", nav.current == q2.poiButton)
	items[q3] = nil

	nav.current = q3.HeaderButton
	host.SmartNavigationOnSelect(host, q3.HeaderButton)
	q3.poiButton = Region(q3)
	F.GamepadRefresh()
	WOW.RunTimers()
	check("C51 a title whose quest gains a map icon: the cursor moves to the icon", nav.current == q3.poiButton)
	q3.poiButton = nil
	F.GamepadRefresh()
	WOW.RunTimers()

	calls = {}
	Press(left2)
	check("C34 already handed over (left with the shoulder buttons): taken back and handed over again",
		Before("FrameHidden", "FrameShown") and Holds())

	local first = module.firstBlock
	module.firstBlock = nil
	F.GamepadRefresh()
	WOW.RunTimers()
	check("C35 the list empties: the tracker is given back", not Holds())
	calls = {}
	Press(left2)
	check("C36 an empty list: D-pad Up does nothing", not Called("FrameShown"))
	module.firstBlock = first

	Press(left2)
	host.UnfocusGamepad(host)
	module.firstBlock = nil
	host.OnSmartNavFocus(host)
	host.FocusGamepad(host)
	WOW.RunTimers()
	check("C58 back to an empty list: given back once the gamepad UI has finished focusing the tracker", not Holds()
		and not G.State().focused and G.State().footer == nil)
	module.firstBlock = first

	Press(left2)
	calls = {}
	host:Hide()
	check("C37 the frame hiding while handed over gives it back", Called("FrameHidden") and not Holds())
	WOW.RunTimers()
	check("C38 and the tracker comes back at the next layout (it is part of the screen, not a panel)",
		Called("layout"))
	host:Show()

	q1.poiButton.offscreen = true
	Press(left2)
	check("C53 the way in starts on the first quest in view", nav.current == q2.poiButton)
	host.SmartNavigationCloseHandler(host)
	q1.poiButton.offscreen = nil

	Stub(Q.db, "minimized", true)
	Press(left2)
	check("C39 the list folded: the cursor goes to the Quests bar, where A opens it", Holds()
		and nav.current == header and G.Labels(header).PAD1 == "Expand")
	host.SmartNavigationCloseHandler(host)
	Q.db.minimized = false

	--------------------------------------------------------------------------------------------------------------------
	-- Refused, and combat
	--------------------------------------------------------------------------------------------------------------------
	ObjectiveTrackerFrame:Show()
	calls = {}
	Press(left2)
	check("C40 Blizzard's own tracker is up: its button already handles that one", not Called("FrameShown"))
	ObjectiveTrackerFrame:Hide()
	host:Hide()
	Press(left2)
	check("C41 the tracker hidden: nothing", not Called("FrameShown"))
	host:Show()

	Press(left2)
	calls = {}
	WOW.Fire("PLAYER_REGEN_DISABLED")
	WOW.Fire("PLAYER_REGEN_DISABLED")
	check("C42 combat starting gives the tracker back, once", Count("FrameHidden") == 1 and not Holds())
	check("C61 and has the cursor forget it, which would look it over in the fight for each new row in it", Count("forget") == 1)

	Press(left2)
	Stub(Enum, "AddOnRestrictionType", { Combat = 0 })
	Stub(Enum, "AddOnRestrictionState", { Inactive = 0, Activating = 1, Active = 2 })
	WOW.Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 2)
	local kept = Holds()
	-- Whether or not the lockdown has started by then: the restriction itself isn't enforced during the event.
	Stub(_G, "InCombatLockdown", function()
		return true
	end)
	WOW.Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 1)
	Stub(_G, "InCombatLockdown", function()
		return false
	end)
	check("C54 the game announcing its combat restriction gives the tracker back before it starts", kept
		and not Holds())
	host:SetPropagateKeyboardInput(false) -- a kept press whose pass-on combat held back
	Stub(_G, "C_RestrictedActions", {
		IsAddOnRestrictionActive = function()
			return true
		end,
	})
	WOW.Fire("PLAYER_REGEN_ENABLED")
	local held = host.padOn == true and host.propagate == false
	Stub(_G, "C_RestrictedActions", {
		IsAddOnRestrictionActive = function()
			return false
		end,
	})
	WOW.Fire("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
	check("C59 combat over (the restriction outlasting the lockdown): the frame given back during it stops taking the "
		.. "pad's buttons, and passes presses on", held and host.padOn == false and host.propagate == true)
	host:SetPropagateKeyboardInput(false)
	WOW.Fire("PLAYER_REGEN_ENABLED")
	check("C60 combat over (the lockdown ending last): caught up all the same", host.propagate == true)
	Stub(_G, "C_RestrictedActions", {
		IsAddOnRestrictionActive = function()
			return true
		end,
	})
	calls = {}
	Press(left2)
	check("C55 the combat restriction on before the lockdown: refused all the same",
		Called("error You can't do that while in combat") and not Called("FrameShown"))
	Stub(_G, "C_RestrictedActions", {
		IsAddOnRestrictionActive = function()
			return false
		end,
	})

	Press(left2)
	Stub(_G, "InCombatLockdown", function()
		return true
	end)
	calls = {}
	before = writes
	local padOn, propagate = host.padOn, host.propagate
	Press(left2)
	G.Refresh()
	F.GamepadRefresh()
	WOW.RunTimers()
	host.SmartNavigationCloseHandler(host)
	pad("PAD3")
	host:Hide()
	host:Show()
	check("C43 in combat: D-pad Up says so", Called("error You can't do that while in combat"))
	check("C44 in combat: nothing calls the gamepad UI's wrapped functions", not Called("FrameShown")
		and not Called("FrameHidden") and not Called("refresh groups") and not Called("forget") and not Called("target") and writes == before
		and host.padOn == padOn and host.propagate == propagate)
	Stub(_G, "InCombatLockdown", function()
		return false
	end)
	host.SmartNavigationCloseHandler(host)
	check("C45 out of combat again: B gives it back", not Holds())
end

local ok, err = pcall(Run)
WOW.RunTimers()
G.Reset()
for index = #saved, 1, -1 do
	local entry = saved[index]
	entry[1][entry[2]] = entry[3]
end
if not ok then
	error(err, 0)
end
