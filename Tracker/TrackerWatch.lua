-- Clean Quest Tracker: progress safety nets, so the list is always up to date.

local _, Q = ...
local T = Q.Tracker

-- A compact fingerprint of what the list shows: each watched quest (and, with Show untracked quests on, every quest
-- in the log), whether it's complete, and every objective's count. The watchdog compares it with the last redraw to
-- catch progress that arrived without a usable event.
--
-- It runs every second, so it makes no throwaway tables: C_QuestLog.GetInfo and GetQuestObjectives build a fresh
-- table per call (about 80 KB a second with a full log, which showed as tens of MB in the add-on memory list). The
-- quest ID and objective calls used here return plain values (in a group, the party fallbacks in Party.lua may still
-- build a small table when the game hides who has a quest). The untracked walk takes every quest ID in the log,
-- including ones the list skips; an extra ID only means an extra redraw when that quest changes.
local signatureParts, seen = {}, {}
local GetQuestIDForLogIndex = C_QuestLog.GetQuestIDForLogIndex
local GetNumQuestObjectives = C_QuestLog.GetNumQuestObjectives
local GetQuestObjectiveInfo = GetQuestObjectiveInfo

local function Add(value)
	signatureParts[#signatureParts + 1] = value
end

local function AddQuest(questID)
	Add(questID)
	Add(C_QuestLog.IsComplete(questID) and 1 or 0)
	if GetNumQuestObjectives and GetQuestObjectiveInfo then
		for index = 1, GetNumQuestObjectives(questID) or 0 do
			local _, _, finished, fulfilled = GetQuestObjectiveInfo(questID, index, false)
			Add(fulfilled or 0)
			Add(finished and 1 or 0)
		end
	else
		for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
			Add(objective.numFulfilled or 0)
			Add(objective.finished and 1 or 0)
		end
	end
	-- Party members on the quest, so a share accepted far away still shows once their log syncs.
	Add(Q.Party.Count(questID))
end

local function AddUntracked(questID)
	if not seen[questID] then
		AddQuest(questID)
	end
end

local function Build()
	for index = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
		if questID then
			seen[questID] = true
			AddQuest(questID)
		end
	end
	if Q.db.showUntracked then
		Add("u")
		if GetQuestIDForLogIndex then
			for logIndex = 1, C_QuestLog.GetNumQuestLogEntries() do
				local questID = GetQuestIDForLogIndex(logIndex)
				if questID and questID > 0 then -- headers are 0
					AddUntracked(questID)
				end
			end
		else
			T.EachLogQuest(AddUntracked)
		end
	end
	Add(C_QuestLog.GetNumQuestLogEntries())
	-- Focus mode folds every quest but the focused one, so a change of focus changes the list.
	Add(T.FocusModeOn() and C_SuperTrack.GetSuperTrackedQuestID() or 0)
end

-- Remembers the fingerprint of what was just drawn (the end of T.Update).
local drawn, drawnOk = {}, false
function T.TakeSignature()
	wipe(signatureParts)
	wipe(seen)
	drawnOk = pcall(Build)
	wipe(drawn)
	for index = 1, #signatureParts do
		drawn[index] = signatureParts[index]
	end
end

-- True when the quests' progress differs from what was last drawn. Compares value by value, so it builds no string.
function T.SignatureChanged()
	wipe(signatureParts)
	wipe(seen)
	if not pcall(Build) then
		return false
	end
	if not drawnOk or #signatureParts ~= #drawn then
		return true
	end
	for index = 1, #drawn do
		if signatureParts[index] ~= drawn[index] then
			return true
		end
	end
	return false
end
-- Progress safety nets, as ForeverCore and EllesmereUI's trackers use.
--
-- 1. A plain event frame of our own, so redraws never depend on the borrowed Blizzard module's event plumbing. It
--    includes QUEST_WATCH_UPDATE, the event for a watched quest's objective changing. That event fires before the
--    quest log holds the new count, so it and loot events also ask for a second redraw a moment later.
-- 2. A once-a-second watchdog that redraws whenever the quests' progress differs from what was last drawn. It does
--    nothing in combat or when nothing changed.
local WATCH_EVENTS = {
	"QUEST_LOG_UPDATE",
	"QUEST_WATCH_UPDATE",
	"QUEST_WATCH_LIST_CHANGED",
	"QUEST_ACCEPTED",
	"QUEST_REMOVED",
	"QUEST_TURNED_IN",
	"BAG_UPDATE_DELAYED",
	"CVAR_UPDATE", -- the quest map icon setting changes how much room titles get
	"SUPER_TRACKING_CHANGED", -- clicking a quest's icon; focus mode folds the other quests
}
local FOLLOW_UP = { QUEST_WATCH_UPDATE = true, BAG_UPDATE_DELAYED = true, UNIT_QUEST_LOG_CHANGED = true }

function T.StartWatching()
	local watcher = CreateFrame("Frame")
	for _, event in ipairs(WATCH_EVENTS) do
		pcall(watcher.RegisterEvent, watcher, event)
	end
	pcall(watcher.RegisterUnitEvent, watcher, "UNIT_QUEST_LOG_CHANGED", "player")
	watcher:SetScript("OnEvent", function(_, event, arg1)
		if event == "CVAR_UPDATE" then
			if Q.Readable(arg1) and arg1 == "questPOI" then
				if Q.Active() then
					T.MarkDirty(true)
				end
				-- The settings window shows this setting too (and the indent that depends on it), even while the
				-- add-on is switched off.
				if Q.Options and Q.Options.Refresh then
					Q.Options.Refresh()
				end
			end
			return
		end
		if not Q.Active() then
			return
		end
		if event ~= "BAG_UPDATE_DELAYED" then
			T.MarkDirty()
		end
		if FOLLOW_UP[event] then
			Q.Debounce("progress-follow-up", 0.4, T.MarkDirty)
		end
	end)

	if C_Timer.NewTicker then
		C_Timer.NewTicker(1, function()
			if T.IsDirty() or InCombatLockdown() or not Q.Active() then
				return
			end
			if T.SignatureChanged() then
				T.MarkDirty()
			end
		end)
	end
end
