-- Clean Quest Tracker: the time left on timed quests, under the quest (called from Tracker.lua).
--
-- WoW Forever shows timers in a box on Blizzard's tracker, which goes away with it, so the list has its own: Blizzard's
-- timer bar, on frames of this add-on's (TrackerPools.lua). What is different from Blizzard's:
--   - Its bar is a fixed length, so a time with hours in it ran under the bar. Here the bar gives way to the time.
--   - A quest that is only a delivery counts as finished from the start, and has no lines. It gets its timer too.
--   - It belongs to the quest rather than to its last line, so it moves with the quest, and running out under a progress
--     bar is no error.

local _, Q = ...
local T = Q.Tracker

local FONT = "GameFontHighlightMedium" -- the template's
local WIDTH, BAR_WIDTH, BAR_RIGHT = 192, 128, 4 -- the template's size, its bar's, and the bar's distance from the right
local GAP = 8 -- at least this much between the time and its bar
local BAR_MIN = 24 -- with less room than this the time stands alone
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
	if Q.Readable(total) and Q.Readable(elapsed) and total and elapsed and elapsed < total then
		return total - elapsed, total
	end
	if listed and listed > 0 then
		return listed, nil
	end
end

-- When a quest's time runs out, and how long it has in all, as TimeLeft. The game counts in whole seconds, so the end
-- found before stands while it agrees: the time would skip about otherwise.
local ends = {}
function T.TimerEnds(questID, isComplete)
	local left, total = TimeLeft(questID, isComplete)
	local at = left and GetTime() + left
	if not at or not ends[questID] or math.abs(at - ends[questID]) > 1.5 then
		ends[questID] = at
	end
	return ends[questID], total
end

------------------------------------------------------------------------------------------------------------------------
-- The time and its bar
------------------------------------------------------------------------------------------------------------------------
-- Gives the bar what the time leaves of the row. Measured in noughts, so it only changes when the time gets shorter.
local function Fit(timer, text)
	timer.Label:SetText((text:gsub("%d", "0")))
	local room = timer:GetWidth() - BAR_RIGHT - GAP - (timer.Label:GetStringWidth() or 0)
	timer.Bar:SetWidth(math.max(1, math.min(BAR_WIDTH, room)))
	timer.Bar:SetShown(timer.duration ~= nil and room >= BAR_MIN)
	timer.qcLength = #text
end

local function Show(timer)
	local left = timer.qcEnds - GetTime()
	timer.Bar:SetValue(math.max(0, left))
	local second = math.max(0, math.floor(left))
	if second ~= timer.qcSecond then
		timer.qcSecond = second
		local text = SecondsToClock(second)
		if #text ~= timer.qcLength then
			Fit(timer, text)
		end
		timer.Label:SetText(text)
		if timer.duration then
			timer.Label:SetTextColor(timer:GetTextColor(second)) -- white, then yellow, then red
		else
			timer.Label:SetTextColor(1, 1, 1)
		end
	end
	return left
end

local function OnUpdate(timer, elapsed)
	timer.qcWait = timer.qcWait - elapsed
	if timer.qcWait > 0 then
		return
	end
	timer.qcWait = TICK
	if Show(timer) < -1 then -- held at 0 for a moment, then the quest shows what became of it
		timer.qcWait = 1
		T.CheckQuests()
	end
end

-- Adds the timer under what the quest has so far, when it has one.
function T.AddTimer(block, questID, isComplete)
	local at, total = T.TimerEnds(questID, isComplete)
	if not at then
		return
	end
	local module = block.parentModule
	local timer = module:GetTimerBar(block)
	if not timer.qcWait then
		timer:SetScript("OnUpdate", OnUpdate)
	end
	timer:SetParent(block)
	local gap = module.lineSpacing
	timer:ClearAllPoints() -- the template has one of its own
	timer:SetPoint("TOPLEFT", block.lastRegion or block.HeaderText, "BOTTOMLEFT", 0, -gap)
	local room = (block:GetWidth() or 0) + (block.rightEdgeOffset or 0)
	timer:SetWidth(room > 0 and math.min(WIDTH, room) or WIDTH)
	timer.duration = total
	timer.Bar:SetMinMaxValues(0, total or 1)
	timer.qcEnds = at
	Q.PaintEdge(timer.Label, FONT)
	timer.qcWait, timer.qcSecond, timer.qcLength = TICK, nil, nil
	Show(timer)
	block.height = block.height + timer.height + gap
	block.lastRegion = timer
	block:OnAddedRegion(timer, true)
	return timer
end
