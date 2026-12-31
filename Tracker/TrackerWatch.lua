-- Clean Quest Tracker: progress safety nets, so the list is always up to date, and what the list was drawn from, so it is
-- drawn again only when that changed.

local _, Q = ...
local T = Q.Tracker

------------------------------------------------------------------------------------------------------------------------
-- What the list was drawn from
--
-- The game sends quest events by the dozen that change nothing: opening the quest log, every coin, every party member's
-- kill. Drawing a full list for each of them is what made the game stutter. So everything a quest's row is drawn from is
-- read first (its row's record) and everything that decides the order and the headings (the list's record). An event
-- with nothing new in them ends there, and a redraw leaves the rows whose record is the same as they are.
--
-- Whatever a row is drawn from in Tracker.lua (M:QCQuest and what it calls) must be read here too, or the row won't
-- follow it. Settings needn't be: those a row is drawn from redraw everything (T.MarkDirty). Nor what comes with the
-- title and stays: whether the quest completes from the tracker, or shows its goals one after the other.
--
-- It runs on every quest event and once a second, so it makes no throwaway tables: C_QuestLog.GetInfo and
-- GetQuestObjectives build a fresh table per call (about 80 KB a second with a full log, which showed as tens of MB in
-- the add-on memory list). The calls used here return plain values, but for the game's short list of running timers and,
-- after an event, its list of the quests here (TrackerHere.lua), and
-- the records are reused.
------------------------------------------------------------------------------------------------------------------------
local rows = {} -- [questID] = its record: the values, `n` how many, `stale` when the row must be drawn again
local list = { n = 0 }
local watched, logIndexes = {}, {} -- of the read under way
local behind = true -- something has changed since the list was last drawn
local version = 0 -- goes up as the list's record changes, or a quest's name, level or whether it counts: which quests there are, in which order
local away = {} -- quests on the list whose row isn't, since their zone is folded
local textSize -- Edit Mode's
local unmeasured = false -- a title or heading just drawn has no height yet (its font is still loading): draw it again

-- Values are compared with the record as they are read, and take the old ones' place.
local record, count
local function Begin(into)
	record, count = into, 0
end

local function Add(value)
	if issecretvalue and issecretvalue(value) then
		value = "secret" -- it can't be compared
	end
	count = count + 1
	if record[count] ~= value then
		record[count] = value
		record.stale, behind = true, true
		return true
	end
end

local function Finish()
	if record.n ~= count then
		for index = count + 1, record.n do
			record[index] = nil
		end
		record.n = count
		record.stale, behind = true, true
	end
end

-- Of a quest whose zone is folded only what the list itself is made from: which quests there are and in which order. It has no row, and
-- most quests in a full log haven't. A search finds the words of its goals too, so then they are read.
local PLACE = 5 -- so many values are that
local function ReadQuest(questID, logIndex, untracked, focused, opened)
	rows[questID] = rows[questID] or { n = 0 }
	Begin(rows[questID])
	local complete = C_QuestLog.IsComplete(questID) and true or false
	Add(complete)
	Add(untracked)
	local other = Add(C_QuestLog.IsQuestDisabledForSession and C_QuestLog.IsQuestDisabledForSession(questID))
	other = Add(T.QuestName(questID)) or other
	other = Add(C_QuestLog.GetQuestDifficultyLevel(questID)) or other
	if other then
		version = version + 1
	end
	if away[questID] and not T.SearchActive() then
		Finish()
		return
	end
	-- The title's colour and its icon.
	Add(C_QuestLog.IsFailed(questID))
	Add(T.TypeLetter(questID))
	Add(T.Rating(questID))
	Add(C_QuestInfoSystem and C_QuestInfoSystem.GetQuestClassification(questID))
	-- How to get there: only the focused quest, and the one open in the game's quest log, say so.
	Add(questID == focused)
	local waypoint
	if (questID == focused or questID == opened) and C_QuestLog.GetNextWaypointText then
		waypoint = C_QuestLog.GetNextWaypointText(questID)
	end
	Add(waypoint)
	-- The goals: their words, then the counts behind the bars.
	for index = 1, GetNumQuestLeaderBoards(logIndex) or 0 do
		local text, kind, finished = GetQuestLogLeaderBoard(index, logIndex, true)
		Add(text)
		Add(finished)
		if Q.Readable(kind) and kind == "progressbar" and GetQuestProgressBarPercent then
			Add(GetQuestProgressBarPercent(questID))
		end
	end
	for index = 1, C_QuestLog.GetNumQuestObjectives(questID) or 0 do
		local _, _, finished, fulfilled, required = GetQuestObjectiveInfo(questID, index, false)
		Add(finished)
		Add(fulfilled)
		Add(required)
	end
	local money = T.RequiredMoney(questID, logIndex)
	Add(money)
	Add(money > 0 and math.min(GetMoney(), money))
	local ends, total = T.TimerEnds(questID, complete)
	Add(ends)
	Add(total)
	-- The right-hand column.
	local link, picture, _, showWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
	Add(link)
	Add(picture)
	Add(showWhenComplete)
	Add(Q.Party.MemberKey(questID))
	Add(T.SpokenShows(questID))
	Finish()
end

-- The quest your arrow points to, and the one open in the game's quest log.
local function Chosen()
	return C_SuperTrack.GetSuperTrackedQuestID(), QuestMapFrame_GetFocusedQuestID and QuestMapFrame_GetFocusedQuestID()
end

local function Read()
	wipe(watched)
	wipe(logIndexes)
	T.RecheckSpoken()
	local focused, opened = Chosen()
	Begin(list)
	-- Focus mode folds every quest but the focused one, so a change of focus changes the list.
	Add(T.FocusModeOn() and focused or 0)
	Add(Q.db.showUntracked)
	Add(T.HereVersion()) -- which quests of other zones can be done here
	-- Edit Mode's text size: headings take it until laid out again, and any words that follow it change height.
	local size = select(2, ObjectiveTrackerLineFont:GetFont())
	Add(size)
	if size ~= textSize then
		textSize = size
		T.RowsStart()
	end
	-- The quests under each heading. An entry the game hides is in here too: at worst one redraw too many.
	for logIndex = 1, C_QuestLog.GetNumQuestLogEntries() do
		local questID = C_QuestLog.GetQuestIDForLogIndex(logIndex)
		if Q.Readable(questID) and questID > 0 then
			Add(questID)
			logIndexes[questID] = logIndex
		else
			Add(C_QuestLog.GetTitleForLogIndex(logIndex)) -- a heading
		end
	end
	for index = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
		Add(questID)
		if Q.Readable(questID) then
			local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
			watched[questID] = Q.Readable(logIndex) and logIndex or nil
		end
	end
	Finish()
	if list.stale then -- also from a read that failed on its way here
		version, list.stale = version + 1, nil
	end
	for questID, logIndex in pairs(watched) do
		ReadQuest(questID, logIndex, nil, focused, opened)
	end
	if Q.db.showUntracked then
		for questID, logIndex in pairs(logIndexes) do
			if not watched[questID] then
				ReadQuest(questID, logIndex, true, focused, opened)
			end
		end
	end
	for questID in pairs(rows) do
		if not (watched[questID] or Q.db.showUntracked and logIndexes[questID]) then
			rows[questID], away[questID] = nil, nil
			T.ForgetSpoken(questID)
			behind = true
		end
	end
end

-- Whether anything the list is drawn from has changed since it was last drawn; the second result is false when it can't
-- be read right now, and the third is then why.
function T.SignatureChanged()
	local ok, problem = pcall(Read)
	if not ok then
		behind = true
		return false, false, problem
	end
	return behind, true
end

-- As long as this is the same, so are the quests on the list, their zones and their order (Collect in Tracker.lua).
function T.ListVersion()
	return version
end

-- The list now shows what was last read (the end of T.Update). Without `read`, reads it first.
function T.TakeSignature(read)
	if read or select(2, T.SignatureChanged()) then
		behind, unmeasured = unmeasured, false
	end
end

-- A quest is on the list, but its zone is folded: its row isn't drawn, so what that would show needn't be read.
function T.RowAway(questID)
	local row = rows[questID]
	away[questID] = true
	if row and row.n > PLACE then
		for index = PLACE + 1, row.n do
			row[index] = nil
		end
		row.n = PLACE
	end
end

-- Rows are about to be drawn: this quest's, or all of them. Until T.RowDrawn says one is done it isn't, nor is the list
-- before T.TakeSignature, so what an error cuts short is drawn the next time. One whose zone was folded is read first.
function T.RowsStart(questID, logIndex, untracked)
	behind = true
	if questID and away[questID] then
		away[questID] = nil
		pcall(ReadQuest, questID, logIndex, untracked or nil, Chosen())
	end
	if questID and rows[questID] then
		rows[questID].stale = true
	elseif not questID then
		for _, row in pairs(rows) do
			row.stale = true
		end
	end
end

-- A quest's row must be drawn again.
function T.RowStale(questID)
	return not rows[questID] or away[questID] or rows[questID].stale
end

-- A quest's row, or a heading, has been drawn; `measured` is false when its words have no height yet.
function T.RowDrawn(id, measured)
	unmeasured = unmeasured or not measured
	if rows[id] then
		rows[id].stale = not measured
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Progress safety nets, as ForeverCore and EllesmereUI's trackers use.
--
-- 1. A plain event frame of our own, so redraws never depend on the borrowed Blizzard module's event plumbing. It
--    includes QUEST_WATCH_UPDATE, the event for a watched quest's objective changing. That event fires before the
--    quest log holds the new count, so it and loot events also ask for a second look a moment later.
-- 2. A once-a-second watchdog that redraws whenever something differs from what was last drawn, to catch progress that
--    arrived without a usable event. It does nothing in combat, while the list is rolled up, or when nothing changed.
------------------------------------------------------------------------------------------------------------------------
local WATCH_EVENTS = {
	"QUEST_LOG_UPDATE",
	"QUEST_WATCH_UPDATE",
	"QUEST_WATCH_LIST_CHANGED",
	"QUEST_ACCEPTED",
	"QUEST_REMOVED",
	"QUEST_TURNED_IN",
	"BAG_UPDATE_DELAYED",
	"SUPER_TRACKING_CHANGED", -- clicking a quest's icon; focus mode folds the other quests
}
local FOLLOW_UP = { QUEST_WATCH_UPDATE = true, BAG_UPDATE_DELAYED = true, UNIT_QUEST_LOG_CHANGED = true }

function T.StartWatching()
	local watcher = CreateFrame("Frame")
	for _, event in ipairs(WATCH_EVENTS) do
		pcall(watcher.RegisterEvent, watcher, event)
	end
	pcall(watcher.RegisterUnitEvent, watcher, "UNIT_QUEST_LOG_CHANGED", "player")
	watcher:SetScript("OnEvent", function(_, event)
		if not Q.Active() then
			return
		end
		if event ~= "BAG_UPDATE_DELAYED" then
			Q.Frame.CountQuests() -- the number in the title bar
			T.CheckQuests()
		end
		if FOLLOW_UP[event] then
			Q.Debounce("progress-follow-up", 0.4, T.CheckQuests)
		end
	end)

	if C_Timer.NewTicker then
		C_Timer.NewTicker(1, function()
			if Q.Active() then
				Q.Frame.CheckTimers() -- always: a timer also starts in a fight, in a closed zone, or on a quest that isn't on the list
				pcall(Q.Party.Watch) -- always too: what a member has is learnt while they are close by
			end
			-- Nothing to look after while the list is rolled up either: opening it draws what is new (F.SetMinimized).
			if T.IsDirty() or InCombatLockdown() or not Q.Active() or Q.db.minimized then
				return
			end
			if T.SignatureChanged() then
				T.MarkChanged()
			end
		end)
	end
end
