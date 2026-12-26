-- How the light of the quest under the mouse comes and goes (Tracker/TrackerHover.lua), frame by frame: there at once, its bright lines only
-- where the mouse rests, and never left half way. Which quest the mouse is on, and how far, is in test_theme.lua and
-- test_styles.lua.
local check = TEST.check

local Q, env = TEST.Client({}, function() end)
local T, Motion, db, WOW = Q.Tracker, Q.Motion, Q.db, env.WOW
local FRAME = 1 / 60

local driver -- the frame that runs the movements: the one a tween shows
do
	local shown = {}
	for _, frame in ipairs(WOW.frames) do
		shown[frame] = frame:IsShown()
	end
	Motion.Tween("find", 0, 1, 1, function() end)
	for _, frame in ipairs(WOW.frames) do
		if frame:IsShown() and not shown[frame] then
			driver = frame
		end
	end
	Motion.Stop("find")
end
local function Tick(count)
	for _ = 1, count or 1 do
		driver:GetScript("OnUpdate")(driver, FRAME)
	end
end

-- A quest: a title and one goal, coloured as Blizzard's block does it when the mouse comes and goes (UpdateHighlight).
local LOW, HIGH = { r = 0.2, g = 0.4, b = 0.6 }, { r = 0.8, g = 1, b = 0.9 }
LOW.reverse, HIGH.reverse = HIGH, LOW
env.OBJECTIVE_TRACKER_COLOR = { Normal = LOW, NormalHighlight = HIGH }
local function Words()
	local words = {}
	function words:SetText(text) self.text = text end
	function words:SetTextColor(r, g, b) self.r, self.g, self.b = r, g, b end
	function words:GetTextColor() return self.r, self.g, self.b end
	words:SetTextColor(LOW.r, LOW.g, LOW.b)
	return words
end
local function Quest(id)
	local quest = env.CreateFrame("Frame")
	quest.id, quest.poiQuestID, quest.offsetX = id, id, 18
	function quest:GetFrameLevel() return 5 end
	quest.HeaderText = Words()
	quest.qcTitle, quest.qcTitleHi = "|cff102030Name|r", "|cff708090Name|r"
	quest.line = { Text = Words(), Dash = Words() }
	quest.line.Text.colorStyle = LOW
	quest.usedLines = { goal = quest.line }
	return quest
end
local function Turn(quest, on)
	local color = on and HIGH or LOW
	quest.isHighlighted = on
	for _, part in ipairs({ quest.line.Text, quest.line.Dash }) do
		part:SetTextColor(color.r, color.g, color.b)
	end
	quest.line.Text.colorStyle = color
	if on then
		T._internal.HoverStart(nil, quest)
	else
		T._internal.HoverEnd(nil, quest)
	end
end
local function Alpha(quest) return quest.qcHover and quest.qcHover:IsShown() and quest.qcHover:GetAlpha() or 0 end
local function Shows(quest, color)
	return quest.line.Text.r == color.r and quest.line.Dash.g == color.g and quest.HeaderText.text == (color == HIGH and quest.qcTitleHi or quest.qcTitle)
end
env.GameTooltip = env.CreateFrame("Frame")
local make = T.NewHover
local function KeepsAlpha(frame)
	local alpha = 1
	function frame:SetAlpha(to) alpha = to end
	function frame:GetAlpha() return alpha end
end
function T.NewHover(...)
	local art = make(...)
	KeepsAlpha(art)
	KeepsAlpha(art.lines)
	return art
end
local tips = 0
T.TitleTooltip = function() tips = tips + 1 end
local function Lines(quest) return Alpha(quest) * (quest.qcHover and quest.qcHover.lines:GetAlpha() or 0) end

------------------------------------------------------------------------------------------------------------------------
-- Coming and going
------------------------------------------------------------------------------------------------------------------------
local quest = Quest(1)
Turn(quest, true)
check("H1 the light is there at once, and the words, without the lines", Alpha(quest) == 1 and Lines(quest) == 0 and Shows(quest, HIGH), Alpha(quest))
Tick(4)
local early = Lines(quest)
Tick(9)
check("H2 the lines come where the mouse rests, within a fifth of a second, and the light stays as it is", early == 0 and Lines(quest) == 1
	and Alpha(quest) == 1, early .. " " .. Lines(quest))
Turn(quest, false)
Tick(3)
local half = Alpha(quest)
Tick(5)
check("H3 it is gone in 0.12 seconds, and the words at once", half > 0 and half < 0.6 and Alpha(quest) == 0 and not quest.qcHover:IsShown()
	and Shows(quest, LOW), half)
Turn(quest, true)
check("H4 the next time its lines wait again", Alpha(quest) == 1 and Lines(quest) == 0)
Tick(13)
Turn(quest, false)
quest.qcOnGoals = true
Turn(quest, true)
local least = Lines(quest)
for _ = 1, 13 do
	Tick()
	least = math.min(least, Lines(quest))
end
check("H5 from the title to the goals it stays lit, lines and all", least == 1, least)
Turn(quest, false)
quest.qcOnGoals = nil
Turn(quest, true)
T.DropHover(quest)
Tick(30)
check("H6 a quest that leaves the list takes its light with it", Alpha(quest) == 0 and quest.qcHover.lines:GetAlpha() == 0)

------------------------------------------------------------------------------------------------------------------------
-- Down the list, and the list moving under a still mouse
------------------------------------------------------------------------------------------------------------------------
local list, lit, drawn = { Quest(2), Quest(3), Quest(4) }, true, 0
for index, one in ipairs(list) do
	Turn(one, true)
	lit = lit and Alpha(one) == 1
	for _ = 1, 4 do
		Tick()
		drawn = math.max(drawn, Lines(one))
	end
	if index < #list then
		Turn(one, false)
	end
end
check("H7 every quest the mouse passes is wholly lit, and no lines flash", lit and drawn == 0, drawn)
Tick(9)
check("H8 only the one it stops on is left, with its lines", Lines(list[3]) == 1 and Alpha(list[1]) == 0 and Alpha(list[2]) == 0, Lines(list[3]))
Turn(list[3], false)
for name, moves in pairs({ glide = function(on)
	if on then
		Motion.Tween("qc-list-glide", 0, 1, 10, function() end)
	else
		Motion.Stop("qc-list-glide")
	end
end, wheel = function(on)
	Q.Frame.Scrolling = function() return on end
end }) do
	moves(true)
	Turn(list[1], true)
	Tick(30)
	lit, drawn = Alpha(list[1]), Lines(list[1])
	moves(false)
	Tick(13)
	check("H9 while the list moves the light is there and the lines wait (" .. name .. ")", lit == 1 and drawn == 0 and Lines(list[1]) == 1, lit .. " " .. drawn)
	Turn(list[1], false)
	Tick(30)
end

------------------------------------------------------------------------------------------------------------------------
-- The tooltip
------------------------------------------------------------------------------------------------------------------------
tips = 0
for _, one in ipairs(list) do
	Turn(one, true)
	Tick(4)
	Turn(one, false)
end
Tick(30)
check("H10 no tooltip of a quest the mouse only passes", tips == 0, tips)
Turn(quest, true)
Tick(12)
check("H11 it comes where the mouse rests, once", tips == 1, tips)
Turn(quest, false)
quest.qcOnGoals = true
Turn(quest, true)
Tick(30)
Turn(quest, false)
check("H12 and not over the goals", tips == 1, tips)
quest.qcOnGoals = nil
Tick(30)

------------------------------------------------------------------------------------------------------------------------
-- Without animations, and the other styles
------------------------------------------------------------------------------------------------------------------------
local speed = db.animSpeed
db.animSpeed = "off"
Turn(quest, true)
local on = Lines(quest) == 1
Turn(quest, false)
check("H13 with animations off all of it is there and gone at once", on and Alpha(quest) == 0 and Shows(quest, LOW))
db.animSpeed = speed
Q.Set("questHover", "edge")
Turn(quest, true)
early = Lines(quest)
Tick(13)
check("H14 the bright edge waits as the card's outline does", Alpha(quest) == 1 and early == 0 and Lines(quest) == 1, early)
Turn(quest, false)
Tick(9)
Q.Set("questHover", "words")
local plain = Quest(5)
Turn(plain, true)
Tick(12)
check("H15 brighter words alone draw no light", Shows(plain, HIGH) and plain.qcHover == nil)
Turn(plain, false)
