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

db.showUntracked, db.superFocus, db.focusQuest = saved.showUntracked, saved.superFocus, saved.focusQuest
