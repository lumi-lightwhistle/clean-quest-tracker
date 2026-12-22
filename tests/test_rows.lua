-- Which rows a redraw draws, which it leaves as they are, and that those stay whole: M:LayoutContents, M:QCQuest,
-- M:KeepQuest and M:AnchorBlock (Tracker.lua), on a small copy of the rules Blizzard's tracker module goes by: a row is
-- kept for its quest, and a row, line or timer that a layout doesn't use is let go. What makes the list look or draw at
-- all is in test_redraws.lua.
local check = TEST.check

------------------------------------------------------------------------------------------------------------------------
-- Blizzard's side
------------------------------------------------------------------------------------------------------------------------
local drawn, placed = "", "" -- quests drawn and rows put in a new place, since the last Expect

-- A frame whose methods do nothing unless given. The stand-in's own (tests/wow.lua) has a function for every field
-- nobody set, and these rows are told apart by the fields that aren't.
local function Thing(fields)
	return setmetatable(fields or {}, { __index = function(_, key)
		return type(key) == "string" and key:find("^%u") and function() end or nil
	end })
end

local Block = {}
function Block:Reset()
	self.used, self.nextBlock, self.height, self.lastRegion, self.addedRegions = false, nil, 0, nil, nil
	for _, line in pairs(self.usedLines) do
		line.used = nil
	end
end
function Block:SetHeader()
	self.height = 13
	drawn = drawn .. self.id
end
function Block:GetExistingLine(key)
	return self.usedLines[key]
end
function Block:GetLine(key)
	local line = self.usedLines[key]
	if not line then
		line = Thing({ Text = Thing(), Dash = Thing(), objectiveKey = key })
		function line:SetState(state)
			self.state = state
		end
		self.usedLines[key] = line
	end
	line.used = true
	return line
end
function Block:AddObjective(key)
	self.lastRegion, self.height = self:GetLine(key), self.height + 10
	return self.lastRegion
end
function Block:OnAddedRegion(region, isManaged)
	self.addedRegions = self.addedRegions or {}
	self.addedRegions[region] = isManaged
end
function Block:ForEachUsedLine(callback)
	for key, line in pairs(self.usedLines) do
		if line.used then
			callback(line, key)
		end
	end
end
function Block:FreeUnusedLines()
	for key, line in pairs(self.usedLines) do
		if not line.used then
			self.usedLines[key] = nil
		end
	end
end
function Block:Free()
	self.usedLines = {}
end

local Module = {}
function Module:SetContainer(container)
	self.parentContainer, self.usedBlocks, self.usedTimerBars = container, {}, {}
	self.blockTemplate, self.lineSpacing = "Quest", 3
end
function Module:MarkDirty()
	self.parentContainer:MarkDirty()
end
function Module:EnumerateActiveBlocks(callback)
	for _, blocks in pairs(self.usedBlocks) do
		for _, block in pairs(blocks) do
			callback(block)
		end
	end
end
function Module:BeginLayout()
	self.firstBlock, self.lastBlock, self.contentsHeight = nil, nil, 0
	self:EnumerateActiveBlocks(function(block)
		block.used = nil
	end)
	for _, timer in pairs(self.usedTimerBars) do
		timer.used = nil
	end
end
function Module:Update()
	self:BeginLayout()
	self:LayoutContents()
	local unused = {}
	self:EnumerateActiveBlocks(function(block)
		unused[#unused + 1] = not block.used and block or nil
	end)
	for _, block in ipairs(unused) do
		self:FreeBlock(block)
	end
	self:FreeUnusedTimerBars()
end
function Module:GetContentsHeight()
	return self.contentsHeight
end
function Module:GetExistingBlock(id, template)
	return (self.usedBlocks[template or self.blockTemplate] or {})[id]
end
function Module:GetBlock(id, template)
	template = template or self.blockTemplate
	local block, isExisting = self:GetExistingBlock(id, template), true
	if not block then
		isExisting = false
		block = self:AcquireFrame(template)
		block.parentModule, block.id = self, id
		self.usedBlocks[template] = self.usedBlocks[template] or {}
		self.usedBlocks[template][id] = block
	end
	block:Reset()
	self:AnchorBlock(block)
	return block, isExisting
end
function Module:GetNextBlockAnchoring()
	return self.lastBlock or self.ContentsFrame, self.lastBlock and self.fromBlockOffsetY or self.fromHeaderOffsetY
end
function Module:AnchorBlock(block)
	block.below = self.lastBlock and self.lastBlock.id or "top"
	placed = placed .. block.id
end
function Module:AddBlock(block)
	block.nextBlock = nil
	local gap = self:AnchorBlock(block)
	if self.lastBlock then
		self.lastBlock.nextBlock = block
	end
	self.firstBlock, self.lastBlock = self.firstBlock or block, block
	self.contentsHeight = self.contentsHeight + block.height - gap
	return true
end
function Module:LayoutBlock(block)
	self:AddBlock(block)
	block.used = true
	block:FreeUnusedLines()
	return true
end
function Module:GetTimerBar(key)
	local timer = self.usedTimerBars[key]
	if not timer then
		timer = Thing({ height = 20, Label = Thing({ GetStringWidth = function() return 40 end }), Bar = Thing() })
		timer.GetWidth = function() return 190 end
		timer.GetTextColor = function() return 1, 1, 1 end
		self.usedTimerBars[key] = timer
	end
	timer.used = true
	return timer
end

------------------------------------------------------------------------------------------------------------------------
-- A session of its own, with three quests on the list
------------------------------------------------------------------------------------------------------------------------
local LINE = { Present = 1, Adding = 2, Completing = 3, Completed = 4, Fading = 5, Faded = 6 }
local top = 700.3 -- where every row is, a part of a pixel off
local Q, env = TEST.Client({}, function(api)
	api.QuestObjectiveTrackerMixin, api.ObjectiveTrackerModuleMixin = Module, Module
	api.ObjectiveTrackerAnimLineState = LINE
	api.SecondsToClock = tostring
	api.GetPhysicalScreenSize = function() return 2560, 1440 end
end)
local T, WOW = Q.Tracker, env.WOW
WOW.watches = { 1, 2, 3 }
WOW.log = { { title = "Westfall", isHeader = true }, { questID = 1 }, { questID = 2 }, { questID = 3 }, { questID = 4 },
	{ questID = 5 } }
WOW.objectives = { { { 0, 9, false } }, { { 0, 9, false } }, { { 0, 9, false } }, { { 0, 9, false } }, { { 0, 9, false } } }
env.C_QuestLog.GetTimeAllowed = function(questID)
	if questID == 2 then
		return 300, WOW.now - 1000
	end
end
Q.Active = function()
	return true
end
Q.db.grouping, Q.db.showUntracked, Q.db.bars = false, false, false
for _, name in ipairs({ "SetContent", "SetSearchCount", "UpdateZoneTools" }) do
	Q.Frame[name] = function() end
end
Q.Frame.ShowNoMatch = function(_, height)
	return height
end
local placeItems = T.PlaceItems
for _, name in ipairs({ "ApplySearchMarks", "RestoreFaded", "Glide", "PlaceItems", "Snapshot" }) do
	T[name] = function() end
end
-- Rows come from the add-on's own pool, which hands a row that was let go to the next quest, its anchors gone.
local pool = {}
T.Pools.Acquire = function(_, template)
	local block = table.remove(pool)
	if not block then
		block = Thing({ usedLines = {}, height = 0, HeaderText = Thing(), template = template })
		block.GetFrameLevel = function() return 1 end
		block.GetRight = function() return 1500 end
		block.GetTop = function() return top end
		for name, method in pairs(Block) do
			block[name] = method
		end
	end
	return block, true
end
T.Pools.Release = function(block)
	block.below = nil
	pool[#pool + 1] = block
end
T.PatchBlock = function() end -- the lines' own pool
local newFrame = env.CreateFrame
env.CreateFrame = function(kind, name, parent, template)
	if template == "ObjectiveTrackerModuleTemplate" then
		return Thing({ Header = Thing(), ContentsFrame = Thing() })
	end
	local frame = newFrame(kind, name)
	frame.GetEffectiveScale = function() return 1 end
	frame.SetPoint = function(self, _, _, _, _, y)
		self.qcY, self.qcTimes = y, (self.qcTimes or 0) + 1
	end
	return frame
end
T.Create(newFrame("Frame"))
local module = T.module

-- The list from top to bottom, each row with what it hangs below: "1<top 2<1 3<2".
local function Rows()
	local out, block = {}, module.firstBlock
	while block do
		out[#out + 1] = block.id .. "<" .. tostring(block.below)
		block = block.nextBlock
	end
	return table.concat(out, " ")
end
-- What `action` leads to on the next frame: the quests drawn.
local function Expect(name, want, action, ...)
	drawn, placed = "", ""
	action(...)
	WOW.Advance(0.01)
	WOW.RunTimers()
	check(name, drawn == want, ("drew '%s' instead of '%s'"):format(drawn, want))
end
local function Order(name, want)
	check(name, Rows() == want, Rows() .. " instead of " .. want)
end

------------------------------------------------------------------------------------------------------------------------
-- Drawn or kept
------------------------------------------------------------------------------------------------------------------------
Expect("K1 the first time every quest is drawn", "123", T.MarkChanged)
Order("K1b in order", "1<top 2<1 3<2")
local height = module:GetContentsHeight()
Expect("K2 laid out again, nothing new: every row is kept", "", T.MarkChanged)
Order("K2b and still there, in order", "1<top 2<1 3<2")
check("K2c the list as tall as before", module:GetContentsHeight() == height, module:GetContentsHeight())
check("K2d and no row anchored again", placed == "", placed)
Expect("K3 a setting draws them all", "123", T.MarkDirty)
WOW.objectives[2][1][1] = 4
Expect("K4 one quest's goal: that one", "2", T.CheckQuests)
Order("K4b the others keep their places", "1<top 2<1 3<2")

local timer = module.usedTimerBars[module:GetExistingBlock(2)]
check("K5 a quest's timer", timer ~= nil)
Expect("K5b its row kept", "", T.MarkChanged)
check("K5c the timer stays with it", timer ~= nil and module.usedTimerBars[module:GetExistingBlock(2)] == timer)

------------------------------------------------------------------------------------------------------------------------
-- A row that can't be kept, though nothing about its quest is new
------------------------------------------------------------------------------------------------------------------------
module:GetExistingBlock(3).usedLines[1].state = LINE.Faded -- Blizzard's animation has ended
Expect("K6 a goal's animation has ended: its quest is drawn", "3", module.MarkDirty, module)
Expect("K6b once", "", module.MarkDirty, module)
module:GetExistingBlock(1).cached = true
module:GetExistingBlock(1).activeAnim = true
Expect("K7 a row Blizzard is holding for its fade is drawn as before", "1", T.MarkChanged)
module:GetExistingBlock(1).cached = nil
Q.db.superFocus, Q.db.focusQuest, WOW.superTracked = true, true, 2
Expect("K8 focus mode on: they fold", "123", T.MarkChanged)
Expect("K8b and then stay", "", T.MarkChanged)
Q.db.focusQuest, WOW.superTracked = false, 0
Expect("K8c off: they open", "123", T.MarkChanged)

------------------------------------------------------------------------------------------------------------------------
-- Places
------------------------------------------------------------------------------------------------------------------------
WOW.watches = { 4, 1, 2, 3 }
Expect("K9 a quest on top: only it is drawn", "4", T.CheckQuests)
Order("K9b and the rest move down one", "4<top 1<4 2<1 3<2")
WOW.watches = { 5, 1, 2, 3 }
Expect("K10 another in its stead", "5", T.CheckQuests)
Order("K10b", "5<top 1<5 2<1 3<2")
WOW.watches = { 1, 2, 3 }
Expect("K11 a quest leaves: nothing is drawn", "", T.CheckQuests)
Order("K11b", "1<top 2<1 3<2")
check("K11c its row is let go", module:GetExistingBlock(5) == nil and #pool > 0)
WOW.watches = { 4, 1, 2, 3 }
Expect("K12 a row used before", "4", T.CheckQuests)
Order("K12b gets its place, though it is the one it had", "4<top 1<4 2<1 3<2")

------------------------------------------------------------------------------------------------------------------------
-- The untracked chip keeps to whole screen pixels wherever its row goes, drawn again or not
------------------------------------------------------------------------------------------------------------------------
Q.db.showUntracked = true
T.Update()
local chip = module:GetExistingBlock(5).qcChip
local function Sharp()
	local pixels = (top + chip.qcY) * 1440 / 768
	return math.abs(pixels - math.floor(pixels + 0.5)) < 1e-6
end
check("K13 an untracked quest's chip is on whole pixels", chip and Sharp())
top = 688.7
local off = not Sharp()
WOW.combat = true -- the chips are no buttons: they follow in a fight too
placeItems()
check("K13b its row has moved: it follows", off and Sharp())
local times = chip.qcTimes
placeItems()
check("K13c its row hasn't: it is left alone", chip.qcTimes == times, chip.qcTimes - times)
WOW.combat = nil

------------------------------------------------------------------------------------------------------------------------
-- A quest first drawn in a fight: add-ons may only pass mouse buttons on to the game out of combat (T.WatchGoals)
------------------------------------------------------------------------------------------------------------------------
Q.db.showUntracked = false
T.Update()
pool = {}
WOW.combat = true
WOW.log[#WOW.log + 1] = { questID = 6 }
WOW.watches = { 6, 1, 2, 3 }
Expect("K14 a quest accepted in a fight is drawn", "6", T.CheckQuests)
local passed = 0
module:GetExistingBlock(6).SetPassThroughButtons = function() passed = passed + 1 end
WOW.combat = nil
Expect("K14b when it is over, nothing is drawn again", "", T.OnCombatEnded)
check("K14c but its row lets the other mouse buttons through", passed == 1, passed)

------------------------------------------------------------------------------------------------------------------------
-- Cut short
------------------------------------------------------------------------------------------------------------------------
local title = T.Title
T.Title = function(questID, ...)
	return questID ~= 2 and title(questID, ...) or error("a title that can't be read")
end
check("K15 an error stops a redraw half-way", not pcall(T.Update))
T.Title = title
Expect("K15b the next look draws what it missed", "23", T.CheckQuests)
Order("K15c and the list is whole", "6<top 1<6 2<1 3<2")
Expect("K15d once", "", T.CheckQuests)

local gone, bar = { addedRegions = {} }, Thing()
gone.addedRegions[bar], module.usedTimerBars[gone] = true, bar
module:FreeUnusedTimerBars()
check("K16 a timer let go is no longer its old quest's", gone.addedRegions[bar] == nil and module.usedTimerBars[gone] == nil)
