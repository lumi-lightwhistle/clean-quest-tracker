-- Which quest log a click on a quest opens (T.ShowOnMap): Clean Quest Log's own window straight away when it is on, and
-- the game's otherwise. With the gamepad UI on, neither: test_gamepad.lua.
local check = TEST.check
local T = TEST.T

local saved = {
	log = CleanQuestLog, window = CleanQuestLogFrame, popup = QuestLogPopupDetailFrame, map = WorldMapFrame,
	open = QuestMapFrame_OpenToQuestDetails,
}
local function Window(shown)
	return { IsShown = function()
		return shown
	end }
end
local opened
QuestMapFrame_OpenToQuestDetails = function(questID)
	opened = opened .. "game" .. questID
end
local function Click()
	opened = ""
	T.ShowOnMap(7)
	return opened
end
local function Log(answer)
	return { OpenQuest = function(questID)
		opened = opened .. "clean" .. questID
		if answer == "error" then
			error("broken")
		end
		return answer
	end }
end
WorldMapFrame, CleanQuestLogFrame, QuestLogPopupDetailFrame = Window(false), nil, nil

CleanQuestLog = nil
check("O1 without Clean Quest Log: the game's", Click() == "game7", opened)
CleanQuestLog = {}
check("O2 a version that can't be asked: the game's", Click() == "game7", opened)
CleanQuestLog = Log(true)
check("O3 with it: its own window, and the game's isn't touched", Click() == "clean7", opened)
CleanQuestLogFrame = Window(false)
check("O3b the same while that window is shut", Click() == "clean7", opened)
CleanQuestLog = Log(false)
check("O4 it couldn't show the quest: the game's", Click() == "clean7game7", opened)
CleanQuestLog = Log("error")
check("O5 it broke: the game's, without an error", Click() == "clean7game7", opened)

CleanQuestLog = Log(true)
CleanQuestLogFrame = Window(true)
check("O6 its window has lost its map: the game's way, which brings the map back", Click() == "game7", opened)
WOW.combat = true
check("O6b not in a fight, when no map can open", Click() == "clean7", opened)
WOW.combat = nil
WorldMapFrame = Window(true)
check("O7 its window is open with its map", Click() == "clean7", opened)
QuestLogPopupDetailFrame = Window(true)
check("O8 the quest popup is up: the game's way, which shuts it", Click() == "game7", opened)

CleanQuestLog, CleanQuestLogFrame, QuestLogPopupDetailFrame = saved.log, saved.window, saved.popup
WorldMapFrame, QuestMapFrame_OpenToQuestDetails = saved.map, saved.open
