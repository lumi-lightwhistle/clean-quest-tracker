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
function Block:GetHeight()
	return self.height
end
function Block:GetExistingLine(key)
	return self.usedLines[key]
end
function Block:GetLine(key)
	local line = self.usedLines[key]
	if not line then
		line = Thing({ Text = Thing({ colorStyle = { r = 1, g = 1, b = 1 } }), Dash = Thing(), objectiveKey = key })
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
Q.db.grouping = false
Q.db.showUntracked = false
Q.Set("bars", false)
for _, name in ipairs({ "SetContent", "SetSearchCount", "UpdateZoneTools" }) do
	Q.Frame[name] = function() end
end
Q.Frame.GaugeHeight = function() return 18 end
Q.Frame.NewGauge = function()
	return Thing()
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
	block.template = template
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
	frame.SetSize = function(self, width, height)
		self.wide, self.tall = width, height
	end
	frame.GetWidth = function(self) return self.wide or 0 end
	frame.GetHeight = function(self) return self.tall or 0 end
	frame.CreateFontString = function() -- its words have a width, so a tag is measured
		return Thing({ GetStringWidth = function() return 40 end })
	end
	frame.SetPoint = function(self, _, _, _, x, y)
		self.qcX, self.qcY, self.qcTimes = x, y, (self.qcTimes or 0) + 1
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

-- All three tags on one quest: the party badge, the untracked marker and Spoken's button.
do
	local was = { Q.Party.Members, T.SpokenShows, T.DressSpoken, Q.Get("markerStyle"), T.PaintDot }
	T.PaintDot = function() end -- its picture has no parent here to be measured by
	Q.Party.Members = function(questID)
		if questID == 5 then
			return { {} }, 2
		end
	end
	T.SpokenShows = function(questID) return questID == 5 end
	T.DressSpoken = function(block, offsetX)
		local button = block.qcSpoken or env.CreateFrame("Button")
		block.qcSpoken, button.qcRight = button, nil
		button:SetSize(T.SPOKEN_SIZE, T.SPOKEN_SIZE)
		T.PlaceTag(button, block, offsetX)
	end
	local pixel, wrong = 768 / 1440, {}
	for _, style in ipairs({ "outline", "eye", "dot" }) do
		Q.Set("markerStyle", style)
		top = 700.3
		T.Update()
		local block = module:GetExistingBlock(5)
		local badge, marker, spoken = block.qcBadge, block.qcMarker, block.qcSpoken
		local function Gaps(when)
			local edge = T.TAG_GAP -- the first ends at the row's own edge
			for index, tag in ipairs({ badge, marker, spoken }) do
				if math.abs(edge - tag.qcX - T.TAG_GAP) > pixel then
					wrong[#wrong + 1] = ("%s %s gap %d: %.2f"):format(style, when, index, edge - tag.qcX)
				end
				edge = tag.qcX - tag:GetWidth()
				local middle = tag:GetHeight() / 2 - tag.qcY
				local on = (top + tag.qcY) / pixel
				if math.abs(middle - Q.Party.Middle(block.HeaderText)) > 0.51 * pixel or math.abs(on - math.floor(on + 0.5)) > 1e-6 then
					wrong[#wrong + 1] = ("%s %s place %d"):format(style, when, index)
				end
			end
		end
		Gaps("drawn")
		top = 688.7
		placeItems()
		Gaps("moved")
	end
	check("K15 the tags beside a name have even gaps, one middle and whole pixels, also once their row has moved", #wrong == 0, table.concat(wrong, ", "))
	Q.Party.Members, T.SpokenShows, T.DressSpoken, T.PaintDot = was[1], was[2], was[3], was[5]
	Q.Set("markerStyle", was[4])
	T.Update()
end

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
-- Where the mouse is on a quest: all that lights up (T.FitMouse; how far that is: test_styles.lua)
------------------------------------------------------------------------------------------------------------------------
do
	local row, sets, reach = module:GetExistingBlock(1), 0, ""
	row.qcReach = nil
	row.SetHitRectInsets = function(_, left, right, above, below)
		sets, reach = sets + 1, ("%g %g %g %g"):format(left, right, above, below)
	end
	T.Update()
	T.Update()
	check("K17 the mouse is on a quest at its icon and margins too, told once", sets == 1
		and reach == ("%g %g -2 -2"):format(1 - row.offsetX, 1 - Q.Frame.LIST_GAP), sets .. ": " .. reach)
	local count = T.ItemCount
	T.ItemCount = function() return 1 end
	WOW.combat = true
	Q.Set("questHover", "band")
	T.Update()
	local fight = sets
	WOW.combat, T.ItemCount = nil, count
	T.OnCombatEnded()
	WOW.Advance(0.01)
	WOW.RunTimers()
	check("K17b not in a fight with a quest item on the list, whose row is protected then, but after it", fight == 1 and sets == 2, fight .. " " .. sets)
	Q.Set("questHover", "card")
	row.SetHitRectInsets = nil
end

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

------------------------------------------------------------------------------------------------------------------------
-- Finished quests: only their name, or their goals too
------------------------------------------------------------------------------------------------------------------------
do
	local db = Q.db
	local place = db.completeOrder
	db.foldComplete, db.completeOrder = true, "none" -- where it is, not at the bottom
	WOW.objectives[1] = { { 9, 9, true } }
	WOW.complete[1] = true
	local glow = T.Glow
	T.Glow = function() end
	local row = module:GetExistingBlock(1)
	T.Update()
	local plays = row.usedLines[1] and row.usedLines[1].state == LINE.Completing
	row.usedLines[1].state = LINE.Faded -- the game's own has run
	T.Update()
	local gone = row.usedLines[1] == nil
	db.foldComplete = false
	T.Update()
	local there = row.usedLines[1] and row.usedLines[1].state ~= LINE.Completing
	db.foldComplete = true
	T.Update()
	check("K17c a quest's last goal plays its end, then goes", plays and gone, tostring(plays) .. " " .. tostring(gone))
	check("K17d the setting brings goals back and takes them away at once, in the same row", there and row.usedLines[1] == nil
		and module:GetExistingBlock(1) == row, tostring(there))
	T.Glow, WOW.complete[1], db.foldComplete, db.completeOrder = glow, nil, Q.defaults.foldComplete, place
	T.Update()
end

------------------------------------------------------------------------------------------------------------------------
-- Settings that leave the quests' own rows as they are (Q.NOT_ON_ROWS): changing one only lays the list out again
------------------------------------------------------------------------------------------------------------------------
-- Every setting read while a quest's row is drawn. Where the row goes is worked out again for the ones that stay too, so what
-- is read for that alone (AnchorBlock) doesn't count.
local read, drawing = {}, false
local saved = Q.db
Q.db = setmetatable({}, { __newindex = saved, __index = function(_, key)
	if drawing then
		read[key] = true
	end
	return saved[key]
end })
local get = Q.Get
Q.Get = function(key) -- what a module has of its own
	if drawing then
		read[key] = true
	end
	return get(key)
end
local quest, anchor = module.QCQuest, module.AnchorBlock
module.QCQuest = function(...)
	drawing = true
	local fits = quest(...)
	drawing = false
	return fits
end
module.AnchorBlock = function(...)
	local was = drawing
	drawing = false
	local gap = anchor(...)
	drawing = was
	return gap
end
T.StyleZone = function(block) -- the headings are always drawn again
	block.height = 20
	T.RowDrawn(block.id, true)
end
Q.PaintEdge = function() end -- there are no fonts here
Q.db.grouping = true
Q.db.showUntracked = true
Q.Set("bars", true)
Q.Set("showFocusIcons", true)
for _, theme in ipairs({ "original", "framed", "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(theme)
	Q.ReadLook()
	T.Update()
end
Q.SetTheme("original")
Q.ReadLook()
T.Update()
local wrong, seen = {}, 0
for key in pairs(Q.NOT_ON_ROWS) do
	wrong[#wrong + 1] = (read[key] or Q.defaults[key] == nil) and key or nil
end
for key in pairs(read) do
	seen = seen + (Q.defaults[key] ~= nil and 1 or 0)
end
check("K17 no quest's row is drawn from a setting said to leave them alone", #wrong == 0, table.concat(wrong, " "))
check("K17b which the settings that do change a row would fail", seen >= 5 and read.fontSize and read.questGap and read.poiSize, seen)
module.QCQuest, module.AnchorBlock, Q.db = quest, anchor, saved
T.Update()
Q.ready, Q.Frame.Apply = true, function() end
Q.Apply(true)
Q.Set("zoneSize", Q.Get("zoneSize") + 1)
Expect("K18 such a slider draws no quest", "", Q.Apply, true)
drawn = ""
Q.Set("spacing", Q.Get("spacing") + 1)
Q.Apply(true)
WOW.Advance(0.01)
WOW.RunTimers()
check("K18b and any other setting draws them all", #drawn == 6, drawn)
drawn = ""
Q.Set("zoneSize", Q.Get("zoneSize") + 1)
Q.ApplySoon() -- dragged
T.MarkDirty()
T.RunQueued()
check("K18c when all is to be drawn anyway while such a slider is dragged, all of it is", #drawn == 6, drawn)
Q.Set("zoneSize", Q.Own("zoneSize"))
Q.Set("spacing", Q.Own("spacing"))

-- The quests stand where they do in Framed, whatever the icons are and whichever is focused, also under one that is only its title.
local goals = WOW.objectives[1]
WOW.objectives[1] = {}
local off, kept = {}, true
Q.SetTheme("framed")
local framed = Q.Get("poiStyle")
for _, theme in ipairs({ "framed", "adventurer", "thunder", "darnassus" }) do
	for _, style in ipairs({ "game", "button" }) do
		Q.SetTheme(theme)
		Q.Set("poiStyle", style)
		for _, focused in ipairs({ 1, 2 }) do
			env.C_SuperTrack.GetSuperTrackedQuestID = function() return focused end
			T.Update()
			drawn = ""
			T.Update(2) -- laid out again, every row kept: they stay where they are
			kept = kept and drawn == ""
			local first = module:GetExistingBlock(1)
			local under, usual = -module:GetExistingBlock(2).qcAnchorY, -module:GetExistingBlock(3).qcAnchorY
			if first.height ~= math.max(13, T.PoiMinRow()) or under ~= Q.Get("questGap") or usual ~= under then
				off[#off + 1] = ("%s %s %d: %s high, %s and %s apart"):format(theme, style, focused, first.height, under, usual)
			end
		end
	end
end
Q.SetTheme("framed")
Q.Set("poiStyle", framed)
check("K19 in a theme the quests stand as far apart as in Framed, with any icons", #off == 0, table.concat(off, "; "))
check("K19c also when its row is kept as it was", kept)
Q.SetTheme("original")
T.Update()
check("K19b without a theme the gap is the setting's", -module:GetExistingBlock(2).qcAnchorY == Q.Get("questGap"), module:GetExistingBlock(2).qcAnchorY)
-- A quest's name is written at the size the setting says, in every module.
local write, written, wrong = Q.Font, nil, {}
Q.Font = function(text, size, ...)
	local first = module:GetExistingBlock(1)
	written = first and text == first.HeaderText and size or written
	return write(text, size, ...)
end
for _, theme in ipairs({ "original", "framed", "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(theme)
	written = nil
	T.Update()
	if written ~= Q.Get("fontSize") then
		wrong[#wrong + 1] = theme .. " " .. tostring(written)
	end
end
Q.Font = write
check("K19d a quest's name is as large as Text size says in every module", #wrong == 0, table.concat(wrong, ", "))
Q.SetTheme("original")
T.Update()
-- In a theme a heading's band has as much room over it as under it; where nothing shows where it starts there is less.
local log = WOW.log
WOW.log = { { title = "Westfall", isHeader = true }, { questID = 1 }, { title = "Duskwood", isHeader = true }, { questID = 2 }, { questID = 3 } }
local gaps, before = {}, nil
for _, theme in ipairs({ "adventurer", "original" }) do
	Q.SetTheme(theme)
	T.Update()
	local own, block = Q.Frame.ThemeSpacing(), module.firstBlock
	local usual = theme == "original" and { Q.Frame.PlainSpacing().after, Q.Frame.PlainSpacing().zone } or { own.after, own.zone }
	while block do
		local heading = tostring(block.id):find("^qczone:") ~= nil
		if block ~= module.firstBlock and (heading or before) then
			gaps[#gaps + 1] = (-block.qcAnchorY == usual[heading and 1 or 2]) and "yes" or ("%s %s"):format(tostring(block.id), tostring(block.qcAnchorY))
		end
		before, block = heading, block.nextBlock
	end
	before = nil
	gaps[#gaps + 1] = own.zone == (theme == "adventurer" and 11 or 8) and own.after == (theme == "adventurer" and 11 or 4) and "yes" or "room"
end
check("K20 the gaps round a zone's quests, with a theme and without", table.concat(gaps, " ") == "yes yes yes yes yes yes yes yes", table.concat(gaps, " "))
WOW.log = log
Q.SetTheme("original")
T.Update()
WOW.objectives[1] = goals
