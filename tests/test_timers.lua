-- The time left on timed quests (TrackerTimers.lua): which quests get a timer, its bar's place and length, a
-- steady countdown through redraws, and running out. Its look and the bar beside the tracker are test_timer_bar.lua's.
local check = TEST.check
local Q, T = TEST.Q, TEST.T

local savedAllowed, savedTimers, savedClock = C_QuestLog.GetTimeAllowed, C_QuestLog.GetQuestTimers, SecondsToClock
local savedCheck, savedTheme = T.CheckQuests, Q.db.theme
Q.db.theme = "original"
SecondsToClock = function(seconds)
	if seconds >= 3600 then
		return ("%02d:%02d:%02d"):format(seconds / 3600, seconds / 60 % 60, seconds % 60)
	end
	return ("%02d:%02d"):format(seconds / 60, seconds % 60)
end

-- One quest's row and its timer, with just what they use. A character is 8 wide.
local allowed, listed = {}, nil
C_QuestLog.GetTimeAllowed = function(questID)
	return unpack(allowed[questID] or {})
end
C_QuestLog.GetQuestTimers = function()
	return listed
end
local savedGauge, savedHeight = Q.Frame.NewGauge, Q.Frame.GaugeHeight
Q.Frame.GaugeHeight = function() return 18 end
Q.Frame.NewGauge = function(owner)
	return {
		Layout = function(_, width) owner.wide = width end,
		Set = function(_, left, total) owner.said, owner.left, owner.of = T.Clock(left), left, total end,
	}
end
local function Timer()
	local timer = { Label = { Hide = function(self) self.hidden = true end }, Bar = { Hide = function(self) self.hidden = true end } }
	function timer:SetScript(_, fn) self.tick = fn end
	function timer:SetParent(parent) self.parent = parent end
	function timer:ClearAllPoints() end
	function timer:SetPoint(_, anchor, _, x) self.anchor, self.x = anchor, x end
	function timer:SetSize(width, height) self.width, self.height = width, height end
	return timer
end
local function Block(width)
	local block = { height = 13, HeaderText = {}, parentModule = { lineSpacing = 3 } }
	function block:GetWidth() return width or 260 end
	function block:OnAddedRegion() end
	function block.parentModule:GetTimerBar(key)
		key.timer = key.timer or Timer()
		return key.timer
	end
	return block
end
-- The game's list is read once per moment, so each look at it is a second after the last.
local function Add(block, questID, isComplete)
	WOW.now = WOW.now + 1
	block.height, block.lastRegion = 13, block.line
	return T.AddTimer(block, questID, isComplete)
end

local block = Block()
check("I1 a quest without a timer gets none", Add(block, 1) == nil and block.height == 13)

allowed[1] = { 7200, 2935 }
local timer = Add(block, 1)
check("I2 its time on our own bar, Blizzard's out of the way", timer.said == "1:11:05" and timer.of == 7200 and timer.Bar.hidden
	and timer.Label.hidden, timer.said)
check("I2b the row grows by the bar and the room round it, and it belongs to the quest", block.height == 13 + 7 + 18 + 3
	and block.lastRegion == timer and timer.parent == block, block.height)
check("I3 with no goals it starts at the title's left and ends 8 short of the row", timer.x == 0 and timer.width == 252 and timer.wide == 252,
	timer.width)
block.usedLines = { { Dash = { IsShown = function() return true end, GetStringWidth = function() return 7 end } } }
Add(block, 1)
check("I3b with goals, where their words start", timer.x == 8 and timer.width == 244, timer.width)
allowed[1] = { 900, 900 }
check("I4 a time that is up: none", Add(block, 1) == nil)

allowed[1] = { 300, 10 }
check("I5 a finished quest the game lists no timer for: none", Add(block, 1, true) == nil)
listed = { { questID = 1, questTimer = 290 } }
local delivery = Block()
timer = Add(delivery, 1, true)
check("I6 a delivery, finished from the start, shows its time under the title", timer and timer.said == "4:50"
	and timer.anchor == delivery.HeaderText)
listed = { { questID = 2, questTimer = 1500 } }
timer = Add(Block(), 2)
check("I7 a total the game doesn't tell: what there was at first counts as one", timer.said == "25:00" and timer.of == 1500)
listed = { { questID = 2, questTimer = 1000 } }
WOW.now = WOW.now + 499
timer = Add(Block(), 2)
check("I7b so its bar empties", timer.said == "16:40" and timer.of == 1500, timer.said .. " of " .. tostring(timer.of))
listed = { { questID = 2, questTimer = 1800 } }
timer = Add(Block(), 2)
check("I7c and starts again with a new timer", timer.said == "30:00" and timer.of == 1800)
allowed[2] = { 1800, 0 }
listed = { { questID = 2, questTimer = 600 } }
timer = Add(Block(), 2)
check("I7d the game's two sources differ: the time its own timer box shows", timer.said == "10:00" and timer.of == 1800, timer.said)
allowed[2] = nil
local narrow = Block(180)
narrow.rightEdgeOffset = -36
timer = Add(narrow, 2)
check("I8b it stops short of the item button and badge", timer.width == 180 - 36 - 8, timer.width)

-- The timer's frame is used again for another quest: nothing of the one before stays.
allowed[7], allowed[8] = { 4000, 100 }, { 3901, 0 }
block = Block()
timer = Add(block, 7)
local before = timer.qcEnds
timer = Add(block, 8)
check("I8d the next quest has its own end and length", timer.qcEnds ~= before and timer.of == 3901 and timer.duration == 3901)
listed = { { questID = 9, questTimer = 3900 } }
timer = Add(block, 9)
check("I8e and without a total, none of the last one's", timer.of == 3900 and timer.duration == 3900)

-- Whole seconds from the game: a redraw half a second later must not move the end.
allowed[3] = { 300, 0 }
block = Block()
timer = Add(block, 3)
local ends = timer.qcEnds
allowed[3] = { 300, 2 } -- one second on, the game has counted two
Add(block, 3)
check("I9 a redraw leaves the countdown as it was", timer.qcEnds == ends)
allowed[3] = { 300, 200 }
Add(block, 3)
check("I9b but follows a real change", timer.qcEnds ~= ends)

-- For the bar beside the tracker: all the game has, on the list or not.
WOW.now = WOW.now + 1
allowed[11], allowed[12], allowed[13] = { 900, 100 }, { 300, 250 }, { 300, 100 }
listed = { { questID = 11, questTimer = 800 }, { questID = 12, questTimer = 50 }, { questID = 13, questTimer = 200 } }
local all = {}
for index, quest in ipairs(T.TimedQuests()) do
	all[index] = quest.id .. ":" .. quest.ends - WOW.now .. "/" .. quest.total
end
check("I11 every timed quest, the soonest first", table.concat(all, " ") == "12:50/300 13:200/300 11:800/900", table.concat(all, " "))

local redraws = 0
T.CheckQuests = function() redraws = redraws + 1 end
WOW.now = timer.qcEnds + 0.5
timer.tick(timer, 0.2)
check("I10 at the end it holds at nought", timer.said == "0:00" and timer.left == 0 and redraws == 0)
WOW.now = timer.qcEnds + 1.5
timer.tick(timer, 0.2)
timer.tick(timer, 0.2)
check("I10b then has the list look again, not on every frame", redraws == 1, redraws)
T.CheckQuests = savedCheck

-- Which quests ask for a timer, in the row's own code (Tracker.lua), and the once-a-second check that redraws the list.
local asked = {}
local savedAdd, savedFailed = T.AddTimer, C_QuestLog.IsFailed
C_QuestLog.IsFailed = function() return false end
T.AddTimer = function(_, questID, isComplete) asked[#asked + 1] = questID .. (isComplete and " complete" or "") end
local module = setmetatable({}, { __index = function() return function() end end })
WOW.objectives = { [21] = { { 0, 1, false } }, [22] = {} }
for _, quest in ipairs({ { id = 21, complete = false }, { id = 22, complete = true } }) do
	local row = CreateFrame("Frame")
	row.HeaderText, row.height, row.usedLines = CreateFrame("Frame"), 13, {}
	module.GetBlock = function() return row end
	quest.logIndex, quest.info = 1, { title = "Quest", questID = quest.id, level = 5, difficultyLevel = 5 }
	local ok, why = pcall(T._internal.QCQuest, module, quest, true)
	check("I13 a quest's row is made", ok, why)
end
check("I13b a quest in progress and a finished one both ask", table.concat(asked, ", ") == "21, 22 complete",
	table.concat(asked, ", "))
T.AddTimer, C_QuestLog.IsFailed = savedAdd, savedFailed
WOW.watches, WOW.log = { 21 }, { { questID = 21 } }
WOW.now = WOW.now + 1
listed = {}
T.TakeSignature()
WOW.now = WOW.now + 1
listed = { { questID = 21, questTimer = 100 } }
check("I14 a timer the game adds late: redraw", T.SignatureChanged() == true)
T.TakeSignature()
WOW.now = WOW.now + 1
listed = { { questID = 21, questTimer = 99 } }
check("I14b counting down: no redraw", T.SignatureChanged() == false)
WOW.now = WOW.now + 1
listed = { { questID = 21, questTimer = 98 } }
allowed[21] = { 300, 202 }
check("I14c how long it has in all, told late (its bar needs it): redraw", T.SignatureChanged() == true)
allowed[21] = nil
WOW.now = WOW.now + 1
listed = {}
T.TakeSignature()

-- Every running timer, whichever of the game's two sources has it, on the list or not (the bar beside the tracker).
do
	local entries, idFor, complete = C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetQuestIDForLogIndex, C_QuestLog.IsComplete
	C_QuestLog.GetNumQuestLogEntries = function() return 4 end
	C_QuestLog.GetQuestIDForLogIndex = function(index) return ({ 0, 31, 32, 33 })[index] end
	C_QuestLog.IsComplete = function(questID) return questID == 33 end
	local function Timed()
		WOW.now = WOW.now + 1
		local said = {}
		for _, quest in ipairs(T.TimedQuests()) do
			said[#said + 1] = quest.id .. ":" .. math.floor(quest.ends - WOW.now + 0.5) .. "/" .. quest.total
		end
		return table.concat(said, " ")
	end
	allowed, listed = {}, {}
	check("I15 no timers: none", Timed() == "", Timed())
	listed = { { questID = 31, questTimer = 500 } }
	check("I15b only in the game's list", Timed() == "31:500/500", Timed())
	allowed[32] = { 300, 100 }
	check("I15c only the quest itself tells", Timed() == "32:200/300 31:500/500", Timed())
	allowed[33] = { 300, 200 }
	check("I15d but not once it is finished", Timed() == "32:200/300 31:500/500", Timed())
	listed[2] = { questID = 33, questTimer = 100 }
	check("I15e unless the list has it: hand it in before it runs out", Timed() == "33:100/300 32:200/300 31:500/500", Timed())
	listed[3] = { questID = 99, questTimer = 50 }
	check("I15f one that isn't in the quest log counts too", Timed():find("^99:50/50 ") ~= nil, Timed())
	C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetQuestIDForLogIndex, C_QuestLog.IsComplete = entries, idFor, complete
	allowed, listed = {}, {}
	T.TakeSignature()
end

WOW.now = WOW.now + 1
C_QuestLog.GetQuestTimers = nil
check("I12 a client without the list: no error", T.SignatureChanged() == false and select(2, T.SignatureChanged()) == true)

Q.Frame.NewGauge, Q.Frame.GaugeHeight = savedGauge, savedHeight
C_QuestLog.GetTimeAllowed, C_QuestLog.GetQuestTimers, SecondsToClock = savedAllowed, savedTimers, savedClock
Q.db.theme = savedTheme
