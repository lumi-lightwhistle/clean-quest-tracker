-- How the quest list's rows get to a new place (Tracker/TrackerMotion.lua), frame by frame, on rows that hang from one
-- another as they do in the game: from where they were without a jump, all of them together, and never over a quest that
-- can be seen. The list's own drawing is in test_rows.lua.
local check = TEST.check

local Q, env = TEST.Client({}, function() end)
local T, Motion, WOW = Q.Tracker, Q.Motion, env.WOW
local FRAME = 1 / 60

------------------------------------------------------------------------------------------------------------------------
-- A list of rows: "A" is a zone heading, "a1" a quest in it
------------------------------------------------------------------------------------------------------------------------
local scrolled, chipsSnapped, items = 0, 0, 0
local LIST_TOP = 700
local contents = { GetTop = function() return LIST_TOP + scrolled end }
local module = { ContentsFrame = contents, GetTop = contents.GetTop }
local blocks = {}

local Row = {}
Row.__index = Row
function Row:GetTop()
	return (self.anchor == contents and contents:GetTop() or self.anchor:GetTop() - self.anchor.height) + self.at
end
function Row:SetPoint(point, anchor, _, _, y)
	assert(point == "TOP" and anchor == self.qcAnchor, "a glide only changes a row's gap")
	self.anchor, self.at = anchor, y
end
function Row:IsVisible() return true end
function Row:SetAlpha(alpha) self.alpha = alpha end
function Row:GetAlpha() return self.alpha end

function module:EnumerateActiveBlocks(callback)
	for _, block in pairs(blocks) do
		callback(block)
	end
end

T.module = module
Q.Frame.ScrollOffset = function() return scrolled end
T.SnapChips = function() chipsSnapped = chipsSnapped + 1 end
T.ItemCount = function() return items end

-- Lays the list out as T.Update does. Headings are 20 high with 10 above them, quests 30 with 4.
local function Layout(ids, instant)
	local before = not instant and T.Snapshot() or nil
	T.HoldGlide()
	local last
	local used = {}
	module.firstBlock = nil
	for id in ids:gmatch("%S+") do
		local heading = #id == 1
		local block = blocks[id] or setmetatable({ id = id, alpha = 1, height = heading and 20 or 30 }, Row)
		if not heading then
			block.qcGroup = id:sub(1, 1):upper()
		end
		local anchor, y = last or contents, heading and -10 or -4
		if block.qcAnchor ~= anchor or block.qcAnchorY ~= y then -- as M:AnchorBlock, which leaves a row in its place alone
			block.qcAnchor, block.qcAnchorY, block.anchor, block.at = anchor, y, anchor, y
		end
		block.nextBlock = nil
		if last then
			last.nextBlock = block
		end
		module.firstBlock, last = module.firstBlock or block, block
		blocks[id], used[id] = block, true
	end
	for id, block in pairs(blocks) do
		if not used[id] then
			blocks[id], block.qcAnchor = nil, nil
			T.StopMotion(block)
		end
	end
	T.RestoreFaded()
	T.Glide(before)
end

-- The frame that runs the movements: the one a tween shows.
local driver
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
local function Tick()
	driver:GetScript("OnUpdate")(driver, FRAME)
end
local function Settle()
	for _ = 1, 60 do
		Tick()
	end
end
local function Near(a, b)
	return math.abs(a - b) < 0.01
end
local function InPlace()
	local block = module.firstBlock
	while block do
		if not Near(block.at, block.qcAnchorY) or block.alpha ~= 1 then
			return false
		end
		block = block.nextBlock
	end
	return true
end
-- Whether a quest that can be seen is under the row below it.
local function Overlap()
	local block = module.firstBlock
	while block and block.nextBlock do
		if block.alpha > 0 and block.nextBlock:GetTop() > block:GetTop() - block.height + 2.01 then
			return block.id
		end
		block = block.nextBlock
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Folding a zone
------------------------------------------------------------------------------------------------------------------------
Layout("A a1 a2 B b1 C", true)
local wasB, wasC, wasQuest = blocks.B:GetTop(), blocks.C:GetTop(), blocks.b1:GetTop()
Layout("A B b1 C")
check("G1 at first every row is where it was", Near(blocks.B:GetTop(), wasB) and Near(blocks.C:GetTop(), wasC))
local together, upwards, last = true, true, wasB
for _ = 1, 30 do
	Tick()
	local now = blocks.B:GetTop()
	together = together and Near(now - blocks.b1:GetTop(), wasB - wasQuest) and Near(now - blocks.C:GetTop(), wasB - wasC)
	upwards = upwards and now >= last - 0.01
	last = now
end
check("G2 the rows below move as one", together)
check("G3 straight there, never back", upwards)
check("G4 and end in their places", InPlace() and Near(blocks.B:GetTop(), LIST_TOP - 10 - 20 - 10))

-- Another fold while the rows are still on their way.
Layout("A a1 a2 B b1 C", true)
Layout("A B b1 C")
Tick()
Tick()
local onTheWay, headingC = blocks.B:GetTop(), blocks.C:GetTop()
check("G5 (still on the way)", onTheWay > wasB and onTheWay < LIST_TOP - 40)
Layout("A B C")
check("G6 a fold in the middle of another goes on from there", Near(blocks.B:GetTop(), onTheWay)
	and Near(blocks.C:GetTop(), headingC))
Settle()
check("G7 and ends in place", InPlace())

-- A redraw that moves nothing doesn't start the glide again.
Layout("A a1 a2 B b1 C", true)
Layout("A B b1 C")
local frames = 0
for _ = 1, 60 do
	if Motion.Target("qc-list-glide") then
		frames = frames + 1
		Layout("A B b1 C")
		Tick()
	end
end
check("G8 redraws on the way don't slow it", frames <= math.ceil(Motion.Duration() / FRAME) + 1, frames)
check("G9 nor leave a row out of place", InPlace())

-- The list scrolls back as it gets shorter: that is part of the way too.
Layout("A a1 a2 B b1 C", true)
scrolled = 50
local screenB = blocks.B:GetTop()
local before = T.Snapshot()
scrolled = 0
T.HoldGlide()
T.Glide(before)
check("G10 a list that scrolls back glides there", Near(blocks.B:GetTop(), screenB))
Settle()
check("G11 and stops in place", InPlace())

------------------------------------------------------------------------------------------------------------------------
-- Opening a zone
------------------------------------------------------------------------------------------------------------------------
Layout("A B b1 C", true)
Layout("A a1 a2 a3 B b1 C")
local over = Overlap()
local seen = {}
for _ = 1, 60 do
	Tick()
	over = over or Overlap()
	for _, id in ipairs({ "a1", "a3" }) do
		seen[id] = (seen[id] or 0) + (blocks[id].alpha > 0 and 1 or 0)
	end
end
check("O1 no row slides over a quest that can be seen", not over, over)
check("O2 the quests appear from the top down", seen.a1 > seen.a3)
check("O3 and all are there at the end", InPlace())
Layout("A a1 a2 a3 B b1 C c1")
check("O4 at the end of the list there is nothing to wait for", blocks.c1.alpha == 0 and not blocks.c1.qcHidden)
Settle()
check("O5 it fades in", InPlace())
Layout("A a1 a2 a3 B b1 b2 C c1")
Layout("A a1 a2 a3 B b1 b2 C c1", true)
check("O6 a redraw without motion shows everything at once", InPlace())
Settle()

-- A quest that gains goals (focus mode opening it, a new step): the row below still covers those.
Layout("A a1 a2 B b1 C", true)
local function Line(depth)
	return {
		alpha = 1,
		IsShown = function() return true end,
		GetBottom = function() return blocks.a1:GetTop() - depth end,
		SetAlpha = Row.SetAlpha,
	}
end
local kept, gained, last2 = Line(28), Line(42), Line(60)
local tall
do
	local before = T.Snapshot()
	T.HoldGlide()
	tall = blocks.a1
	tall.usedLines, tall.height = { kept, gained, last2 }, 60
	T.Glide(before)
end
check("O7 goals it had stay in sight, new ones wait", kept.alpha == 1 and gained.alpha == 0 and last2.alpha == 0)
local shownOver, first, second
for index = 1, 60 do
	Tick()
	local room = tall:GetTop() - blocks.a2:GetTop() - 4
	shownOver = shownOver or gained.alpha > 0 and room < 42 - 6.01 or last2.alpha > 0 and room < 60 - 6.01
	first = first or gained.alpha > 0 and index
	second = second or last2.alpha > 0 and index
end
check("O8 none shows under the row below", not shownOver)
check("O9 they come one after the other, and all of them", first and second and first < second and gained.alpha == 1
	and last2.alpha == 1 and InPlace())
do
	local before = T.Snapshot()
	tall.height = 90
	tall.usedLines[4] = Line(90)
	T.Glide(before)
	check("O10 (waiting)", tall.usedLines[4].alpha == 0)
	T.HoldGlide()
	T.Glide(nil)
	check("O11 a redraw without motion shows those at once too", tall.usedLines[4].alpha == 1)
	tall.usedLines, tall.height = nil, 30
end

-- The same on the last row, where nothing below has to move, and while a glide is already running.
local function Gain(id)
	local before = T.Snapshot()
	T.HoldGlide()
	local block = blocks[id]
	local line = Line(45)
	line.GetBottom = function() return block:GetTop() - 45 end
	block.usedLines, block.height = { line }, 47
	T.Glide(before)
	return line
end
Layout("A a1", true)
local lone = Gain("a1")
check("O12 (waiting)", lone.alpha < 1)
Settle()
Layout("A a1")
Settle()
check("O13 a new goal on the last quest shows", lone.alpha == 1 and InPlace())
Layout("A a1 a2 B b1", true)
Layout("A B b1")
Tick()
lone = Gain("b1")
Settle()
check("O14 and one that comes during a glide", lone.alpha == 1 and InPlace())
blocks.b1.usedLines, blocks.b1.height = nil, 30

------------------------------------------------------------------------------------------------------------------------
-- The fade before a fold
------------------------------------------------------------------------------------------------------------------------
Layout("A a1 a2 B b1 C", true)
local folded = 0
T.FadeOutThen({ A = true }, function() folded = folded + 1 end)
Tick()
Tick()
local faded = blocks.a1.alpha
check("F1 (fading)", faded > 0 and faded < 1 and T.IsFolding())
Layout("A a1 a2 B b1 C")
check("F2 a redraw meanwhile doesn't flash the quests back", blocks.a1.alpha == faded)
T.FinishFold()
check("F3 a click meanwhile finishes the fold", folded == 1 and not T.IsFolding() and blocks.a1.alpha == 0)
Layout("A a1 a2 B b1 C")
check("F4 a fold that was undone brings them back", blocks.a1.alpha == 1 and InPlace())
-- A row let go while it fades draws another quest by the next frame.
T.FadeOutThen({ A = true }, function() end)
local reused = blocks.a1
Layout("A a2 B b1 C", true)
Tick()
check("F5 a row let go stops fading", reused.alpha == 1)
Settle()

------------------------------------------------------------------------------------------------------------------------
-- Fights
------------------------------------------------------------------------------------------------------------------------
do
	local runQueued, calls = T.RunQueued, ""
	T.RunQueued = function() calls = calls .. "layout " end
	T.FadeOutThen({ A = true }, function() calls = calls .. "fold " end)
	T.FinishFold()
	check("F6 a fold that is hurried is laid out at once, so the click goes by it", calls == "fold layout ", calls)
	calls = ""
	T.OnCombatStarting()
	check("C0 a fight lays out a fold whose fade has just ended", calls == "layout ", calls)
	T.RunQueued = runQueued
	T.RestoreFaded()
end
Layout("A a1 a2 B b1 C", true)
Layout("A B b1 C")
Tick()
chipsSnapped = 0
T.FinishGlide()
check("C1 a fight puts the rows in their places at once", InPlace() and chipsSnapped == 1)
Layout("A a1 a2 B b1 C", true)
Layout("A B b1 C")
local held = blocks.B:GetTop()
items, env.InCombatLockdown = 1, function() return true end
Tick()
check("C2 no row moves in a fight with an item button showing", Near(blocks.B:GetTop(), held))
items, env.InCombatLockdown = 0, function() return false end
Settle()
check("C3 it goes on after", InPlace())

-- Animation speed off: this is what it is for. A fold, the rows' new places and a zone's arrow are at once there.
do
	local speed, calls = Q.db.animSpeed, 0
	local arrow, turns = env.CreateFrame("Frame"), 0
	arrow.HeaderText, arrow.qcRule, arrow.qcCount, arrow.qcChevron = env.CreateFrame("Frame"), arrow, arrow, arrow
	function arrow.HeaderText:GetHeight() return 12 end
	function arrow:SetHeader() end
	function arrow:GetEffectiveScale() return 1 end
	function arrow:SetRotation(angle) turns, self.angle = turns + 1, angle end
	local zone = { name = "Hyjal", label = "Mount Hyjal", quests = {} }
	local function Fold(folded)
		Q.db.collapsed.Hyjal = folded or nil
		turns = 0
		T.StyleZone(arrow, zone)
		return turns == 1 and arrow.angle == (folded and 0 or -math.pi / 2) and not driver:IsShown()
	end
	Settle()
	Fold(false)
	local turned = not Fold(true) -- with animations it is on its way
	Settle()
	Q.db.animSpeed = "off"
	Layout("A a1 a2 B b1 C", true)
	T.FadeOutThen({ A = true }, function() calls = calls + 1 end)
	Layout("A B b1 C")
	check("O1 with animations off the arrow, the fold and the rows are there at once", turned and Fold(false) and Fold(true) and calls == 1 and not T.IsFolding()
		and InPlace() and not driver:IsShown(), tostring(turned) .. " " .. calls)
	Fold(false)
	Q.db.animSpeed = speed
end

------------------------------------------------------------------------------------------------------------------------
-- The driver
------------------------------------------------------------------------------------------------------------------------
local ran, started = 0, 0
for index = 1, 20 do
	Motion.Tween("d" .. index, 0, 1, 0.1, function()
		ran = ran + 1
		if index % 2 == 0 then
			started = started + 1
			Motion.Tween("more" .. started, 0, 1, 0.05, function() end)
		else
			Motion.Stop("d" .. index + 1)
		end
	end)
end
local ok, err = pcall(Settle)
check("D1 a movement may start and stop others", ok and not driver:IsShown(), err)
