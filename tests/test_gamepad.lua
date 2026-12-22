-- The gamepad UI (GitHub #57). With it on (InputUtil.IsGamepadUIEnabled), the right-click menus and the abandon question
-- are drawn in the add-on's own popup (Frame.lua), the map opens through C_Map and shift-click never opens chat, because
-- Blizzard's menu, dialog, map and chat code run from an add-on taints the gamepad UI. With it off, nothing changes.
local check = TEST.check
local Q, T = TEST.Q, TEST.T
local F = Q.Frame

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
	return Count(text) > 0
end

local function Popup()
	return _G.CleanQuestTrackerPopup
end
local function Shown()
	return Popup() ~= nil and Popup():IsShown()
end
local function Click(index)
	local button = Popup().rows[index]
	button:GetScript("OnClick")(button)
end
-- Clicks the popup's row with this text.
local function ClickRow(text)
	for index, row in ipairs(Popup().current) do
		if row.text == text then
			Click(index)
			return true
		end
	end
	return false
end

local function Run()
	check("P1 a client without the gamepad UI: off", Q.GamepadUI() == false)

	local gamepad = false
	Stub(_G, "InputUtil", {
		IsGamepadUIEnabled = function()
			return gamepad
		end,
	})
	Stub(_G, "GamepadMode", {
		FrameControlsManager = {
			HandlePopupShown = function()
				Log("handed to the gamepad UI")
			end,
			HandlePopupHide = function()
				Log("handed back")
			end,
		},
	})
	-- Blizzard's menu: records the entries the generator makes.
	local blizzardRows = {}
	local function Element()
		return { SetEnabled = function() end }
	end
	Stub(_G, "MenuUtil", {
		CreateContextMenu = function(owner, generator)
			Log("blizzard menu")
			blizzardRows = {}
			local root = {}
			function root:CreateTitle() end
			function root:CreateButton(text)
				blizzardRows[#blizzardRows + 1] = text
				return Element()
			end
			function root:CreateCheckbox(text)
				blizzardRows[#blizzardRows + 1] = text
				return Element()
			end
			function root:CreateDivider() end
			generator(owner, root)
		end,
	})
	Stub(_G, "QuestMapFrame_OpenToQuestDetails", function(questID)
		Log("details " .. questID)
	end)
	Stub(_G, "QuestMapQuestOptions_AbandonQuest", function(questID)
		Log("blizzard abandon " .. questID)
	end)
	Stub(_G, "GetQuestUiMapID", function()
		return 52
	end)
	Stub(_G, "GetQuestLink", function(questID)
		return "[Quest " .. questID .. "]"
	end)
	Stub(_G, "ChatFrameUtil", {
		GetActiveWindow = function() end,
		OpenChat = function()
			Log("chat opened")
		end,
	})
	Stub(_G, "StaticPopup_Visible", function() end)
	Stub(C_Map, "OpenWorldMap", function(mapID)
		Log("map " .. tostring(mapID))
	end)

	local selected, staged, abandoned, items = 0, 0, nil, nil
	local onQuest = { [7] = true }
	Stub(C_QuestLog, "GetSelectedQuest", function()
		return selected
	end)
	Stub(C_QuestLog, "SetSelectedQuest", function(questID)
		selected = questID
	end)
	Stub(C_QuestLog, "IsOnQuest", function(questID)
		return onQuest[questID] or false
	end)
	Stub(C_QuestLog, "CanAbandonQuest", function()
		return true
	end)
	Stub(C_QuestLog, "SetAbandonQuest", function()
		staged = selected
	end)
	Stub(C_QuestLog, "GetAbandonQuest", function()
		return staged
	end)
	Stub(C_QuestLog, "GetAbandonQuestItems", function()
		return items
	end)
	Stub(C_QuestLog, "AbandonQuest", function()
		abandoned = staged
	end)

	--------------------------------------------------------------------------------------------------------------------
	-- Menus
	--------------------------------------------------------------------------------------------------------------------
	local owner = CreateFrame("Frame")
	local function Generator(_, root)
		root:CreateTitle("Quest 7")
		root:CreateButton("Focus", function()
			Log("focus")
		end)
		root:CreateButton("Track quest", function()
			Log("tracked")
		end):SetEnabled(false)
		local on = true
		root:CreateCheckbox("Show zones", function()
			return on
		end, function()
			on = not on
			Log("toggled")
		end)
	end

	local rows = F.OpenMenu(owner, Generator)
	check("P2 off: Blizzard's menu, as before", Called("blizzard menu") and rows == nil and not Shown())

	gamepad = true
	calls = {}
	check("P3 on: Q.GamepadUI says so", Q.GamepadUI() == true)
	local titles
	rows, titles = F.OpenMenu(owner, Generator)
	check("P4 on: the add-on's popup, not Blizzard's menu", Shown() and not Called("blizzard menu"))
	check("P5 the popup is handed to the gamepad UI", Called("handed to the gamepad UI"))
	check("P6 the entries and title are recorded", rows and #rows == 3 and titles[1] == "Quest 7", rows and #rows)
	check("P7 a greyed-out entry stays greyed out", rows[1].enabled == true and rows[2].enabled == false)
	Click(2)
	check("P8 clicking a greyed-out entry does nothing", Shown() and not Called("tracked"))
	Click(3)
	check("P9 a check box toggles and the popup stays open", Called("toggled") and Shown() and rows[3].isSelected() == false)
	Click(1)
	check("P10 any other entry closes the popup, then runs", Called("focus") and not Shown())
	check("P11 closing hands the popup back to the gamepad UI, once", Count("handed back") == 1, Count("handed back"))
	F.OpenMenu(owner, Generator)
	local keyDown = Popup():GetScript("OnKeyDown")
	keyDown(Popup(), "W")
	check("P11b other keys leave the popup open (they go on to the game)", Shown())
	keyDown(Popup(), "ESCAPE")
	check("P11c Esc closes it", not Shown())

	Stub(_G, "InCombatLockdown", function()
		return true
	end)
	calls = {}
	F.OpenMenu(owner, Generator)
	check("P12 in combat: no popup, and not Blizzard's menu either", not Shown() and not Called("blizzard menu"))
	check("P13 in combat: no question either", F.Confirm(owner, "Sure?", "Yes", function() end) == nil)
	Stub(_G, "InCombatLockdown", function()
		return false
	end)

	local handle = F.Confirm(owner, "Sure?", "Yes", function() end)
	check("P14 a question: Cancel first, so a stray A press changes nothing",
		handle and handle[1].onClick == nil and handle[2].text == "Yes")
	check("P15 the question is showing", F.PopupShowing(handle))
	F.OpenMenu(owner, Generator)
	check("P16 a menu opened over it: the question is gone", not F.PopupShowing(handle))
	WOW.Fire("PLAYER_REGEN_DISABLED")
	check("P17 combat starting closes the popup", not Shown())

	local locale, cancel = Q.locale, CANCEL
	Stub(Q, "locale", "deDE")
	Stub(_G, "CANCEL", "Abbrechen")
	handle = F.Confirm(owner, "?", "OK", function() end)
	check("P14a a localized question still puts Cancel first", handle and handle[1].text == "Abbrechen"
		and handle[1].onClick == nil)
	F.ClosePopup()
	Q.locale, CANCEL = locale, cancel

	local zone = CreateFrame("Frame")
	zone.qcZone = "Westfall"
	Stub(WOW, "log", { { isHeader = true, title = zone.qcZone }, { questID = 1 }, { questID = 2 } })
	Stub(WOW, "watches", { 1 })
	gamepad, calls = false, {}
	TEST.I.ClickHeader(zone, "RightButton")
	check("P17a mouse: native zone menu", Called("blizzard menu") and table.concat(blizzardRows, ",") == "Track zone,Untrack zone")
	gamepad, calls = true, {}
	TEST.I.ClickHeader(zone, "RightButton")
	check("P17b gamepad: zone popup tracks the rest", Shown() and not Called("blizzard menu") and ClickRow("Track zone")
		and not Shown() and table.concat(WOW.watches, ",") == "2,1")
	Stub(_G, "QuestUtil", { CanRemoveQuestWatch = function() return false end })
	TEST.I.ClickHeader(zone, "RightButton")
	check("P17c nothing allowed: no popup or focus handoff", not Shown() and Count("handed to the gamepad UI") == 1)
	Stub(_G, "QuestUtil", nil)
	Stub(_G, "InCombatLockdown", function() return true end)
	TEST.I.ClickHeader(zone, "RightButton")
	check("P17d combat: no zone popup", not Shown() and not Called("blizzard menu"))
	Stub(_G, "InCombatLockdown", function() return false end)
	TEST.I.ClickHeader(zone, "RightButton")
	check("P17e gamepad: Untrack zone closes the popup", Shown() and ClickRow("Untrack zone") and not Shown() and #WOW.watches == 0)

	--------------------------------------------------------------------------------------------------------------------
	-- Map and chat
	--------------------------------------------------------------------------------------------------------------------
	gamepad = false
	calls = {}
	T.ShowOnMap(7)
	check("P18 off: the map opens through the quest log, as before", Called("details 7") and not Called("map 52"))
	gamepad = true
	calls, selected = {}, 0
	Stub(_G, "CleanQuestLog", { OpenQuest = function()
		calls[#calls + 1] = "clean quest log"
		return true
	end })
	T.ShowOnMap(7)
	check("P19 on: the quest is selected and the map opens on its zone", selected == 7 and Called("map 52")
		and not Called("details 7"))
	check("P19c on: Clean Quest Log isn't asked", not Called("clean quest log"))
	Stub(_G, "CleanQuestLog", nil)

	Stub(_G, "InCombatLockdown", function()
		return true
	end)
	calls, selected = {}, 0
	T.ShowOnMap(7)
	check("P19b on, in combat: no map, and the selection is left alone", not Called("map 52") and selected == 0)
	Stub(_G, "InCombatLockdown", function()
		return false
	end)

	calls = {}
	check("P20 on, chat shut: shift-click leaves it shut", T.LinkQuest(7) == false and not Called("chat opened"))
	gamepad = false
	calls = {}
	check("P21 off, chat shut: chat opens with the link, as before", T.LinkQuest(7) == true and Called("chat opened"))

	--------------------------------------------------------------------------------------------------------------------
	-- The quest menu and abandoning
	--------------------------------------------------------------------------------------------------------------------
	local block = CreateFrame("Frame")
	block.id = 7
	block.qcUntracked = false
	local function MenuText()
		local texts = {}
		for _, row in ipairs(Popup().current) do
			texts[#texts + 1] = row.text
		end
		return table.concat(texts, " | ")
	end

	gamepad = false
	calls = {}
	T.OpenQuestMenu(block)
	local blizzardMenu = table.concat(blizzardRows, " | ")
	check("P22 off: the quest menu is Blizzard's, with Open quest details", Called("blizzard menu")
		and blizzardMenu:find("Open quest details", 1, true) ~= nil, blizzardMenu)
	gamepad = true
	T.OpenQuestMenu(block)
	local menu = MenuText()
	check("P23 on: no quest details entry (it can't open cleanly)", Shown()
		and not menu:find("Open quest details", 1, true), menu)
	check("P24 on: Show on map and Abandon are offered", menu:find("Show on map", 1, true) ~= nil
		and menu:find("Abandon", 1, true) ~= nil, menu)
	calls = {}
	ClickRow("Show on map")
	check("P25 on: the menu's Show on map opens the map cleanly", Called("map 52") and not Called("details 7"))
	T.OpenQuestMenu(block)
	selected, items = 3, { "Gem" }
	ClickRow("Abandon")
	check("P26 on: the menu's Abandon asks in the popup, Cancel first", Shown()
		and Popup().current[1].text == "Cancel" and not Called("blizzard abandon 7"))
	F.ClosePopup()

	gamepad = false
	calls = {}
	T.AbandonQuest(7, block)
	check("P27 off: Blizzard's own abandon, as before", Called("blizzard abandon 7") and not Shown())

	gamepad = true
	T.AbandonQuest(7, block)
	local ask = Popup().current
	check("P28 on: asks in the popup, Cancel first", Shown() and ask[1].onClick == nil and ask[2].onClick ~= nil)
	check("P29 asking puts the quest log's selection back", selected == 3)
	Click(1)
	check("P30 Cancel: closes and abandons nothing", not Shown() and abandoned == nil)

	T.AbandonQuest(7, block)
	Click(2)
	check("P31 Abandon: that quest, and the selection put back", abandoned == 7 and selected == 3, abandoned)

	abandoned = nil
	T.AbandonQuest(7, block)
	items = { "Gem", "Rope" }
	Click(2)
	check("P32 the items changed while it asked: asks again, abandons nothing", abandoned == nil and Shown())
	F.ClosePopup()

	Stub(_G, "StaticPopup_Visible", function(which)
		return which == "ABANDON_QUEST"
	end)
	T.AbandonQuest(7, block)
	check("P33 Blizzard's own abandon question is open: no second one", not Shown())
	Stub(_G, "StaticPopup_Visible", function() end)

	-- Newer clients list item IDs, whose names may not be loaded yet.
	local names = {}
	Stub(_G, "C_Item", {
		GetItemNameByID = function(itemID)
			return names[itemID]
		end,
		RequestLoadItemDataByID = function(itemID)
			Log("load " .. itemID)
		end,
	})
	calls, items, abandoned = {}, { 101 }, nil
	T.AbandonQuest(7, block)
	check("P34 an item name still loading: it is asked for and the question opens", Shown() and Called("load 101"))
	Click(2)
	check("P35 Abandon before the name loaded: asks again, abandons nothing", abandoned == nil and Shown())
	names[101] = "Gem"
	calls = {}
	WOW.Advance(1)
	WOW.RunTimers()
	check("P36 the name loaded: asked again with it, once", Count("handed to the gamepad UI") == 1,
		Count("handed to the gamepad UI"))
	Click(2)
	check("P36b and Abandon works", abandoned == 7, abandoned)

	-- A name that never loads: the question stays as it is (the cursor isn't moved), then Abandon works.
	calls, items, abandoned = {}, { 202 }, nil
	T.AbandonQuest(7, block)
	for _ = 1, 15 do
		WOW.Advance(0.5)
		WOW.RunTimers()
	end
	check("P36c a name that never loads: the question isn't rebuilt while waiting", Shown()
		and Count("handed to the gamepad UI") == 1, Count("handed to the gamepad UI"))
	Click(2)
	check("P36d after the wait, Abandon works", abandoned == 7, abandoned)

	abandoned = nil
	Stub(C_QuestLog, "SetAbandonQuest", function()
		staged = 99
	end)
	T.AbandonQuest(7, block)
	check("P37 the game staged another quest: no question", not Shown())
	Stub(C_QuestLog, "SetAbandonQuest", function()
		staged = selected
	end)

	Stub(C_QuestLog, "CanAbandonQuest", function()
		return false
	end)
	T.AbandonQuest(7, block)
	check("P38 a quest the game won't let go: no question", not Shown())
	T.OpenQuestMenu(block)
	local abandonRow
	for _, row in ipairs(Popup().current) do
		if row.text == "Abandon" then
			abandonRow = row
		end
	end
	check("P39 and its Abandon entry is greyed out", abandonRow ~= nil and abandonRow.enabled == false)
	F.ClosePopup()
	Stub(C_QuestLog, "CanAbandonQuest", function()
		return true
	end)

	onQuest[7] = nil
	T.AbandonQuest(7, block)
	check("P40 not on the quest: no question", not Shown())
end

local ok, err = pcall(Run)
if Popup() then
	Popup():Hide()
end
for index = #saved, 1, -1 do
	local entry = saved[index]
	entry[1][entry[2]] = entry[3]
end
if not ok then
	error(err, 0)
end
