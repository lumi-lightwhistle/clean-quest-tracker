-- Clean Quest Tracker: the time left on timed quests, under the quest (called from Tracker.lua).
--
-- WoW Forever shows timers in a box on Blizzard's tracker, which goes away with it, so the list has its own: a bar in the tracker's own
-- metal (UI/FrameTimer.lua) on Blizzard's timer frame, whose own bar and time stay hidden. What is different from Blizzard's:
--   - A quest that is only a delivery counts as finished from the start, and has no lines. It gets its timer too.
--   - It belongs to the quest rather than to its last line, so it moves with the quest, and running out under a progress
--     bar is no error.

local _, Q = ...
local T = Q.Tracker

local ABOVE, BELOW = 7, 3 -- the room over the bar and under it
local SHORT = 8 -- how far it stops before the row's right side, as progress bars do
local TICK = 0.1

------------------------------------------------------------------------------------------------------------------------
-- How long a quest has left
------------------------------------------------------------------------------------------------------------------------
-- The game's list of running timers: seconds left by quest. Read once per redraw (time stands still within a frame).
local running, readAt = {}, nil
local function Running()
	if readAt ~= GetTime() then
		readAt = GetTime()
		wipe(running)
		local list = C_QuestLog.GetQuestTimers and C_QuestLog.GetQuestTimers()
		for _, entry in ipairs(Q.Readable(list) and list or {}) do
			if Q.Readable(entry.questID) and Q.Readable(entry.questTimer) and entry.questID and entry.questTimer then
				running[entry.questID] = entry.questTimer
			end
		end
	end
	return running
end

-- Seconds left and in all. Nil without a running timer; the total alone is nil when the game doesn't tell it. A
-- finished quest counts only while the game itself still lists its timer: that is one to hand in before it runs out.
local function TimeLeft(questID, isComplete)
	local listed = Running()[questID]
	if isComplete and not listed then
		return nil
	end
	local total, elapsed = C_QuestLog.GetTimeAllowed(questID)
	if not (Q.Readable(total) and Q.Readable(elapsed) and total and elapsed) then
		total, elapsed = nil, nil
	end
	-- The list goes first: it is what the game's own timer box shows.
	local left = listed or total and total - elapsed
	if left and left > 0 then
		return left, total and total >= left and total or nil
	end
end

-- When a quest's time runs out, and how long it has in all, as TimeLeft. The game counts in whole seconds, so the end
-- found before stands while it agrees: the time would skip about otherwise. Without a total, the most there was left counts as one.
local ends, most = {}, {}
function T.TimerEnds(questID, isComplete)
	local left, total = TimeLeft(questID, isComplete)
	local at = left and GetTime() + left
	if not at or not ends[questID] or math.abs(at - ends[questID]) > 1.5 then
		if not at or not ends[questID] or at > ends[questID] then
			most[questID] = left -- a new timer, or more time on this one
		end
		ends[questID] = at
	end
	return ends[questID], at and (total or most[questID])
end

-- Every quest the game runs a timer for, on the list or not, the soonest first: { id, ends, total } each. The whole quest log is asked too,
-- so that one either of the game's two sources knows of counts.
local quests = {} -- used again each time: this runs every second
function T.TimedQuests()
	local list = {}
	wipe(quests)
	for questID in pairs(Running()) do
		quests[questID] = true
	end
	for logIndex = 1, C_QuestLog.GetNumQuestLogEntries() do
		local questID = C_QuestLog.GetQuestIDForLogIndex(logIndex)
		if Q.Readable(questID) and questID and questID > 0 then
			quests[questID] = true
		end
	end
	for questID in pairs(quests) do
		local complete = C_QuestLog.IsComplete(questID)
		local at, total = T.TimerEnds(questID, Q.Readable(complete) and complete or false)
		if at then
			list[#list + 1] = { id = questID, ends = at, total = total }
		end
	end
	table.sort(list, function(a, b)
		return a.ends < b.ends or a.ends == b.ends and a.id < b.id
	end)
	return list
end

function T.TimedName(questID)
	local title = C_QuestLog.GetTitleForQuestID(questID)
	return Q.Readable(title) and title or ""
end

-- 12:34, with no nought in front.
function T.Clock(seconds)
	return (SecondsToClock(math.max(0, math.floor(seconds))):gsub("^0(%d:)", "%1"))
end

------------------------------------------------------------------------------------------------------------------------
-- Its bar
------------------------------------------------------------------------------------------------------------------------
local function OnUpdate(timer, elapsed)
	timer.qcWait = timer.qcWait - elapsed
	if timer.qcWait > 0 then
		return
	end
	timer.qcWait = TICK
	local left = timer.qcEnds - GetTime()
	timer.qcGauge:Set(math.max(0, left), timer.duration)
	if left < -1 then -- held at 0 for a moment, then the quest shows what became of it
		timer.qcWait = 1
		T.CheckQuests()
	end
end

-- Where a quest's goals start, past their dash.
local function Indent(block)
	for _, line in pairs(block.usedLines or {}) do
		if line.Dash and line.Dash:IsShown() then
			return (line.Dash:GetStringWidth() or 0) + 1
		end
	end
	return 0
end

-- Adds the timer under what the quest has so far, when it has one.
function T.AddTimer(block, questID, isComplete)
	local at, total = T.TimerEnds(questID, isComplete)
	if not at then
		return
	end
	local timer = block.parentModule:GetTimerBar(block)
	if not timer.qcGauge then
		timer.Bar:Hide()
		timer.Label:Hide()
		timer.qcGauge = Q.Frame.NewGauge(timer)
		timer:SetScript("OnUpdate", OnUpdate)
	end
	timer:SetParent(block)
	local indent, height = Indent(block), Q.Frame.GaugeHeight()
	timer:ClearAllPoints() -- the template has one of its own
	timer:SetPoint("TOPLEFT", block.lastRegion or block.HeaderText, "BOTTOMLEFT", indent, -ABOVE)
	local width = math.max(1, (block:GetWidth() or 0) + (block.rightEdgeOffset or 0) - indent - SHORT)
	timer:SetSize(width, height)
	timer.duration, timer.qcEnds, timer.qcWait = total, at, TICK
	timer.qcGauge:Layout(width)
	timer.qcGauge:Set(math.max(0, at - GetTime()), total)
	block.height = block.height + ABOVE + height + BELOW
	block.lastRegion = timer
	block:OnAddedRegion(timer, true)
	return timer
end

-- Whether a quest's timer is in sight on the list.
function T.TimerSeen(questID)
	local module = T.module
	local block = module and not Q.db.minimized and module:GetExistingBlock(questID)
	local timer = block and module.usedTimerBars and module.usedTimerBars[block]
	return timer and timer:IsVisible() and Q.Frame.InView(timer) or false
end
