-- What the list was drawn from (TrackerWatch.lua): T.TakeSignature remembers it, and T.SignatureChanged says whether
-- anything differs from it, so the list redraws only when it must. Which rows, and the redraws: test_redraws.lua.
local check = TEST.check
local Q, T = TEST.Q, TEST.T
local db = Q.db

local saved = { showUntracked = db.showUntracked, superFocus = db.superFocus, focusQuest = db.focusQuest }
db.showUntracked, db.superFocus, db.focusQuest = false, false, false
WOW.log = {
	{ title = "Westfall", isHeader = true },
	{ questID = 1 },
	{ questID = 2 },
	{ title = "Duskwood", isHeader = true },
	{ questID = 3 },
}
WOW.watches = { 1, 2 }
WOW.complete = {}
WOW.objectives = {
	[1] = { { 0, 10, false }, { 2, 5, false } },
	[2] = { { 0, 1, false } },
	[3] = { { 3, 8, false } },
}

T.TakeSignature()
check("W1 nothing changed: no redraw", T.SignatureChanged() == false)
check("W1b asking again changes nothing", T.SignatureChanged() == false)

WOW.objectives[1][1][1] = 1
check("W2 an objective's count went up: redraw", T.SignatureChanged() == true)
T.TakeSignature()
check("W2b after the redraw: no redraw", T.SignatureChanged() == false)

WOW.objectives[2][1][3] = true
check("W3 an objective finished: redraw", T.SignatureChanged() == true)
T.TakeSignature()

WOW.complete[2] = true
check("W4 a quest turned complete: redraw", T.SignatureChanged() == true)
T.TakeSignature()

WOW.objectives[1][3] = { 0, 1, false }
check("W5 a quest gained an objective (the record grew): redraw", T.SignatureChanged() == true)
T.TakeSignature()
WOW.objectives[1][3] = nil
check("W5b and lost it again (it shrank): redraw", T.SignatureChanged() == true)
T.TakeSignature()

WOW.watches = { 2, 1 }
check("W6 the watch order changed: redraw", T.SignatureChanged() == true)
T.TakeSignature()

WOW.objectives[3][1][1] = 4
check("W7 an untracked quest moved while Show untracked is off: no redraw", T.SignatureChanged() == false)
db.showUntracked = true
check("W8 Show untracked switched on: redraw", T.SignatureChanged() == true)
T.TakeSignature()
WOW.objectives[3][1][1] = 5
check("W9 an untracked quest moved while Show untracked is on: redraw", T.SignatureChanged() == true)
T.TakeSignature()

WOW.log[#WOW.log + 1] = { questID = 4 }
check("W10 a quest was added to the log: redraw", T.SignatureChanged() == true)
T.TakeSignature()

WOW.superTracked = 2
check("W11a a quest was focused (its icon and hint change): redraw", T.SignatureChanged() == true)
T.TakeSignature()
db.superFocus, db.focusQuest = true, true
check("W11 focus mode switched on: redraw", T.SignatureChanged() == true)
T.TakeSignature()
WOW.superTracked = 3
check("W12 focus moved to another quest in focus mode: redraw", T.SignatureChanged() == true)
T.TakeSignature()
db.superFocus, db.focusQuest = false, false
T.TakeSignature()
WOW.superTracked = 1
check("W12b focus moved with focus mode off: redraw", T.SignatureChanged() == true)
T.TakeSignature()
WOW.superTracked = 99
T.TakeSignature()
WOW.superTracked = 0
check("W12c focus left a quest that isn't on the list: no redraw", T.SignatureChanged() == false)

-- Nothing drawn yet (the record couldn't be read when the list was drawn): the next readable one redraws.
local getWatches = C_QuestLog.GetNumQuestWatches
C_QuestLog.GetNumQuestWatches = function()
	error("not ready")
end
T.TakeSignature()
check("W13 the record can't be read: no redraw", T.SignatureChanged() == false)
C_QuestLog.GetNumQuestWatches = getWatches
check("W14 nothing was drawn and now it can be read: redraw", T.SignatureChanged() == true)
T.TakeSignature()
check("W14b after that redraw: no redraw", T.SignatureChanged() == false)

WOW.secret[2], WOW.secret[3] = true, true
T.TakeSignature()
WOW.complete[2], WOW.complete[3] = false, true
check("W15 restricted watched and untracked IDs are skipped", T.SignatureChanged() == false)
WOW.secret[2], WOW.secret[3] = nil, nil
check("W16 readable IDs rejoin the signature", T.SignatureChanged() == true)

------------------------------------------------------------------------------------------------------------------------
-- A quest whose zone is folded has no row: only what the list is made from is read of it
------------------------------------------------------------------------------------------------------------------------
db.showUntracked = false
WOW.watches, WOW.complete, WOW.superTracked = { 1, 2 }, {}, 0
WOW.objectives[2] = { { 0, 9, false } }
T.TakeSignature()
T.RowAway(2)
check("W20 a zone is folded: no second redraw for that", T.SignatureChanged() == false)
local asked, goals = 0, GetQuestObjectiveInfo
GetQuestObjectiveInfo = function(questID, ...)
	asked = asked + (questID == 2 and 1 or 0)
	return goals(questID, ...)
end
WOW.objectives[2][1][1] = 1
check("W20b a goal moves behind a folded heading: nothing to draw, and it isn't even asked for", T.SignatureChanged() == false and asked == 0, asked)
local searching = T.SearchActive
T.SearchActive = function() return true end
T.TakeSignature()
WOW.objectives[2][1][1] = 2
check("W20b2 while searching it is followed, as its goals can match", T.SignatureChanged() == true)
T.SearchActive, asked = searching, 0
T.RowAway(2)
T.TakeSignature()
WOW.complete[2] = true
check("W20c one is finished there, which can change the order: redraw", T.SignatureChanged() == true)
T.TakeSignature()
check("W20d its row is always drawn when it comes back", T.RowStale(2))
T.RowsStart(2, 3, nil)
T.RowDrawn(2, true)
T.TakeSignature(true)
check("W20e and was read before that, so once will do", asked > 0 and T.SignatureChanged() == false and not T.RowStale(2), asked)
WOW.objectives[2][1][1] = 3
check("W20f from then on it is followed again", T.SignatureChanged() == true)
T.TakeSignature()
GetQuestObjectiveInfo = goals

------------------------------------------------------------------------------------------------------------------------
-- The list's version: the same quests in the same order aren't read and ranked again (Collect in Tracker.lua)
------------------------------------------------------------------------------------------------------------------------
local Collect, reads, getInfo = T._internal.Collect, 0, C_QuestLog.GetInfo
C_QuestLog.GetInfo = function(...)
	reads = reads + 1
	return getInfo(...)
end
local function Reads(anew) -- how often the log is read for the list as it is now
	T.SignatureChanged()
	reads = 0
	local list = Collect(T.ListVersion(), anew)
	return reads, list
end
Reads()
check("W21 nothing changed: the same list", Reads() == 0)
WOW.objectives[1][1][1], WOW.complete[1] = 7, true
local again, list = Reads()
check("W21b a goal moved and its quest is finished: the same list, which knows that", again == 0 and list[1].id == 1 and list[1].complete == true)
WOW.complete[1] = nil
check("W21c and no longer", select(2, Reads())[1].complete == false)
check("W21d a full redraw always reads the log", Reads(true) > 0 and Reads() == 0)
WOW.watches = { 2, 1 }
check("W21e the order of the watch list changed: read again", Reads() > 0 and Reads() == 0)
WOW.log[#WOW.log + 1] = { questID = 5 }
check("W21f a quest came: read again", Reads() > 0 and Reads() == 0)
WOW.log[#WOW.log] = nil
check("W21g and went", Reads() > 0 and Reads() == 0)
local count = C_QuestLog.GetNumQuestWatches
WOW.log[1].title = "Another zone"
C_QuestLog.GetNumQuestWatches = function()
	error("refused")
end
local refused = select(2, T.SignatureChanged())
C_QuestLog.GetNumQuestWatches = count
check("W21k a change the game refused to have read to the end: read again as soon as it can be", refused == false and Reads() > 0 and Reads() == 0)
WOW.log[1].title = "Westfall"
Reads()
db.showUntracked = true
check("W21h Show untracked: read again", Reads() > 0 and #select(2, Reads()) > 2)
db.showUntracked = false
T.RowAway(1)
for name, get in pairs({ GetTitleForQuestID = function() return "Another name" end, GetQuestDifficultyLevel = function() return 61 end,
	IsQuestDisabledForSession = function(questID) return questID == 1 end }) do
	Reads()
	local before = C_QuestLog[name]
	C_QuestLog[name] = get
	check("W21i a quest's name, level or whether it counts changed, also behind a folded heading: read again, " .. name, Reads() > 0)
	C_QuestLog[name] = before
end
C_QuestLog.GetInfo = getInfo
Collect() -- lets go of the kept list
check("W21j without a version nothing is kept", T.SignatureChanged() ~= nil and Collect() ~= Collect())

db.showUntracked, db.superFocus, db.focusQuest = saved.showUntracked, saved.superFocus, saved.focusQuest
