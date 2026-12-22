-- The time left on timed quests (TrackerTimers.lua): which quests get a timer, room for the time beside its bar, a
-- steady countdown through redraws, and running out.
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
local function Timer()
	local timer = { height = 20, Label = {}, Bar = {} }
	function timer:SetScript(_, fn) self.tick = fn end
	function timer:SetParent(parent) self.parent = parent end
	function timer:ClearAllPoints() end
	function timer:SetPoint(_, anchor) self.anchor = anchor end
	function timer:SetWidth(width) self.width = width end
	function timer:GetWidth() return self.width end
	function timer:GetTextColor() return 1, 1, 0 end
	function timer.Label:SetText(text) self.text = text end
	function timer.Label:GetStringWidth() return #self.text * 8 end
	function timer.Label:SetTextColor(...) self.color = table.concat({ ... }, " ") end
	function timer.Bar:SetWidth(width) self.width = width end
	function timer.Bar:SetShown(shown) self.shown = shown end
	function timer.Bar:SetMinMaxValues(_, most) self.most = most end
	function timer.Bar:SetValue(value) self.value = value end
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
check("I2 a long time: the bar gives way to it", timer.Label.text == "01:11:05" and timer.Bar.width == 192 - 4 - 8 - 64
	and timer.Bar.shown, timer.Bar.width)
check("I2b the row grows by the timer, and it belongs to the quest", block.height == 13 + 20 + 3
	and block.lastRegion == timer and timer.parent == block)
allowed[1] = { 900, 235 }
Add(block, 1)
check("I3 a short time: the bar has its full length", timer.Label.text == "11:05" and timer.Bar.width == 128, timer.Bar.width)
allowed[1] = { 900, 900 }
check("I4 a time that is up: none", Add(block, 1) == nil)

allowed[1] = { 300, 10 }
check("I5 a finished quest the game lists no timer for: none", Add(block, 1, true) == nil)
listed = { { questID = 1, questTimer = 290 } }
local delivery = Block()
timer = Add(delivery, 1, true)
check("I6 a delivery, finished from the start, shows its time under the title", timer and timer.Label.text == "04:50"
	and timer.anchor == delivery.HeaderText)
listed = { { questID = 2, questTimer = 1500 } }
timer = Add(Block(), 2)
check("I7 a total the game doesn't tell: the time alone, in white", timer.Label.text == "25:00" and timer.Bar.shown == false
	and timer.Label.color == "1 1 1")
allowed[2] = { 1600, 100 }
timer = Add(Block(60), 2)
check("I8 no room for a bar: the time alone", timer.Bar.shown == false and timer.width == 60)
local narrow = Block(180)
narrow.rightEdgeOffset = -36
timer = Add(narrow, 2)
check("I8b the timer stops short of the item button and badge", timer.width == 144 and timer.Bar.width == 144 - 4 - 8 - 40,
	timer.width .. " " .. timer.Bar.width)

-- The timer's frame is used again for another quest: nothing of the one before stays.
allowed[7], allowed[8] = { 4000, 100 }, { 3901, 0 }
block = Block()
timer = Add(block, 7)
check("I8c plenty of time left is in yellow", timer.Label.color ~= "1 1 1" and timer.Bar.most == 4000, timer.Label.color)
local before = timer.qcEnds
timer = Add(block, 8)
check("I8d the next quest has its own end and length", timer.qcEnds ~= before and timer.Bar.most == 3901
	and timer.Bar.width == 192 - 4 - 8 - 64, timer.Bar.width)
listed = { { questID = 9, questTimer = 3900 } }
timer = Add(block, 9)
check("I8e and without a total, white and no bar", timer.Label.color == "1 1 1" and timer.Bar.shown == false)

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

local redraws = 0
T.CheckQuests = function() redraws = redraws + 1 end
WOW.now = timer.qcEnds + 0.5
timer.tick(timer, 0.2)
check("I10 at the end it holds at nought", timer.Label.text == "00:00" and timer.Bar.value == 0 and redraws == 0)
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
WOW.now = WOW.now + 1
C_QuestLog.GetQuestTimers = nil
check("I12 a client without the list: no error", T.SignatureChanged() == false and select(2, T.SignatureChanged()) == true)

C_QuestLog.GetTimeAllowed, C_QuestLog.GetQuestTimers, SecondsToClock = savedAllowed, savedTimers, savedClock
Q.db.theme = savedTheme
