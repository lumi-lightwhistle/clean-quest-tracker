-- The quest list: Clean Quest Tracker's own objective tracker module, built from Blizzard's module and block templates.
--
-- The module is a private instance. Its methods are overridden on this instance only; Blizzard's QuestObjectiveTracker
-- and ObjectiveTrackerFrame are never written to. Layout runs in combat unless a secure item button is attached, in
-- which case the list holds its last layout and catches up when combat ends.
--
-- This file owns the list: what it shows, its layout, zone folding, clicks and the update cycle. The rest of the
-- tracker lives beside it, loaded after it, and shares state through the Q.Tracker table (T):
--   TrackerZones.lua      zone heading rows and the zone tools (fold, focus, expand all)
--   TrackerPools.lua      private frame and POI-button pools (keeps Blizzard's tracker untainted)
--   TrackerIcons.lua      the quest icon's styles
--   TrackerItems.lua      secure quest item buttons
--   TrackerTimers.lua     the time left on timed quests
--   TrackerSpoken.lua     Spoken's play button
--   TrackerMotion.lua     animations: glide, fade, fold, completion glow
--   TrackerHover.lua      the light behind the hovered quest, and clicks anywhere on it
--   TrackerHighlight.lua  gold shading for the setting hovered in the settings window
--   TrackerSearch.lua     quest search: matching, highlighted letters and marker strips
--   TrackerWatch.lua      progress safety nets: extra events and the once-a-second check

local _, Q = ...
local T = {}
Q.Tracker = T

-- The item's border art draws a few pixels outside the button: ITEM_GAP clears it on the left, and ITEM_INSET keeps it
-- inside the list on the right.
local ITEM_SIZE, ITEM_GAP, ITEM_INSET = 26, 7, 3
local SPOKEN_SIZE, SPOKEN_GAP = 14, 4
local ZONE_OFFSET_X = 18 -- room for the zone chevron
local UNGROUPED_OFFSET_X = 6 -- where quest titles start (before the indent) when quests aren't grouped by zone
-- Shared with the files beside this one.
T.ITEM_SIZE, T.SPOKEN_SIZE, T.ZONE_OFFSET_X, T.UNGROUPED_OFFSET_X = ITEM_SIZE, SPOKEN_SIZE, ZONE_OFFSET_X, UNGROUPED_OFFSET_X
T.ITEM_INSET = ITEM_INSET
local ZONE_TEMPLATE = "ObjectiveTrackerBlockTemplate"
T.ZONE_TEMPLATE = ZONE_TEMPLATE
local OTHER_ZONE = Q.OTHER_ZONE
-- Quest icons. The icon is poiSize wide and its right edge sits POI_GAP left of the title. With an indent of 0 it
-- starts POI_OVERHANG left of the list's edge, about where it was before the size became a setting. "Room" is how far
-- in the title starts at that point. TrackerPools.lua anchors the icon with T.PoiGap.
local POI_GAP = 7
local POI_OVERHANG = 3

-- A theme's own icon goes further than its width (T.PoiReach), so one bigger than usual has its title a little further off.
local POI_USUAL, POI_GAP_GROWS = 24, 3 / 16
function T.PoiGap()
	if not T.PoiReach() then
		return POI_GAP
	end
	return POI_GAP + math.floor(math.max(0, T.PoiSize() - POI_USUAL) * POI_GAP_GROWS + 0.5)
end

-- The tracker controls both the buttons and the room kept for them, even with world map objectives hidden.
function T.PoiShown()
	return Q.Get("showFocusIcons")
end

-- Focus mode is on when the Super focus mode setting is on and the Quests bar's target button is lit.
function T.FocusModeOn()
	return Q.db and Q.db.superFocus and Q.db.focusQuest and true or false
end

-- The target button: lights focus mode on or off and redraws.
function T.ToggleFocusMode()
	Q.db.focusQuest = not Q.db.focusQuest
	T.MarkDirty()
end

-- Show untracked quests from the Quests bar's right-click menu (the settings row sets the same key and redraws the
-- same way): every quest in the log, or only tracked ones.
function T.SetShowUntracked(on)
	Q.db.showUntracked = on and true or false
	T.MarkDirty(true)
	if Q.Options and Q.Options.Refresh then
		Q.Options.Refresh()
	end
end

-- The icon's width in pixels: the setting, whole and never tiny. The one place that reads it.
function T.PoiSize()
	local size = tonumber(Q.db and Q.Get("poiSize")) or Q.defaults.poiSize
	return math.floor(math.max(8, size) + 0.5)
end

-- `size` is only passed by the settings migration, which has a saved size that is not the current one yet.
function T.PoiRoom(size)
	if size then
		return size + POI_GAP - POI_OVERHANG
	end
	return T.PoiSize() + T.PoiGap() - POI_OVERHANG
end

-- Two neighbouring icons may overlap by this many pixels before a row is stretched: the ring's art has a margin of
-- empty pixels, so a small overlap of the frames is not seen. It is wide enough that the preset sizes (Comfortable 24,
-- Compact 20) keep their row heights exactly; a custom icon size, quest gap or text size that brings two icons closer
-- than this stretches the rows.
local POI_OVERLAP = 8

-- The shortest a quest's row may be so icons do not run into each other: the distance between two icons' centres is a
-- row's height plus the gap below it. A theme's own icons have the gap grow instead (T.PoiApart), so that the title stays in the middle of
-- what lights up round it.
function T.PoiMinRow()
	if T.PoiReach() then
		return 0
	end
	return T.PoiSize() - POI_OVERLAP - (Q.Get("questGap") or 0)
end

local module, container -- also T.module and T.container once created
local instantNext = false -- the next redraw skips the glide
local completeSeen = {} -- questID -> complete at the last redraw, for the completion glow
local focusID -- while focus mode folds the other quests: the one quest that keeps its objectives
local Motion = Q.Motion

------------------------------------------------------------------------------------------------------------------------
-- Small helpers
------------------------------------------------------------------------------------------------------------------------
-- Shared with TrackerSearch.lua.
local function Hex(color)
	return ("|cff%02x%02x%02x"):format(
		math.floor(color.r * 255 + 0.5),
		math.floor(color.g * 255 + 0.5),
		math.floor(color.b * 255 + 0.5)
	)
end

T.Hex = Hex

local function Lighten(color, amount)
	return {
		r = color.r + (1 - color.r) * amount,
		g = color.g + (1 - color.g) * amount,
		b = color.b + (1 - color.b) * amount,
	}
end

local function Darken(color, amount)
	return { r = color.r * amount, g = color.g * amount, b = color.b * amount }
end
local TITLE_DIM = 0.6 -- a dimmed title's share of its colour

-- A title colour as the marker "A fainter name" shows it (also used by the settings window's sample).
function T.DimTitle(color)
	return Darken(color, TITLE_DIM)
end

-- Puts the quest's link in chat: into the chat box if it's open, otherwise opens it with the link ready to send. With
-- the gamepad UI on it only fills a box that is already open: opening chat from here taints the gamepad UI.
function T.LinkQuest(questID)
	local link = GetQuestLink and GetQuestLink(questID)
	if not link then
		return false
	end
	local util = ChatFrameUtil
	local active = (util and util.GetActiveWindow and util.GetActiveWindow())
		or (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow())
	if active then
		local insert = (util and util.InsertLink) or ChatEdit_InsertLink
		if insert and insert(link) then
			return true
		end
	end
	if Q.GamepadUI() then
		return false
	end
	local open = (util and util.OpenChat) or ChatFrame_OpenChat
	if open then
		open(link)
		return true
	end
	return false
end

function T.ShareQuest(questID)
	if QuestUtil and QuestUtil.ShareQuest then
		QuestUtil.ShareQuest(questID)
	elseif C_QuestLog.SetSelectedQuest and QuestLogPushQuest then
		C_QuestLog.SetSelectedQuest(questID)
		QuestLogPushQuest()
	end
end

-- Clean Quest Log, when it is on, opens the quest itself; true when it did. Asked by way of the game's quest log (which
-- that add-on answers too), the game first opens its map and builds its whole quest log twice, all in the frame of the
-- click, only for the other window to take their place. Only that way puts two things right, so they still go it: the
-- quest popup is open, or that window has lost its map (which nothing can open in combat).
local function OpenInCleanQuestLog(questID)
	local log, popup = _G.CleanQuestLog, _G.QuestLogPopupDetailFrame
	if type(log) ~= "table" or type(log.OpenQuest) ~= "function" or popup and popup:IsShown() then
		return false
	end
	local window, map = _G.CleanQuestLogFrame, _G.WorldMapFrame
	if window and window:IsShown() and not (map and map:IsShown()) and not InCombatLockdown() then
		return false
	end
	local ok, opened = pcall(log.OpenQuest, questID)
	return ok and opened == true
end

-- Opens the map at the quest. With the gamepad UI on, the map's own gamepad setup would run from this add-on and taint
-- it, so the quest is selected and the client is asked to open the map on its zone: the map then opens itself, clean.
-- That route can't open the details page, and the map doesn't open in combat.
function T.ShowOnMap(questID)
	if not Q.GamepadUI() then
		if not OpenInCleanQuestLog(questID) then
			QuestMapFrame_OpenToQuestDetails(questID)
		end
		return
	end
	if C_Map.OpenWorldMap and not InCombatLockdown() then
		C_QuestLog.SetSelectedQuest(questID)
		local mapID = GetQuestUiMapID and GetQuestUiMapID(questID)
		C_Map.OpenWorldMap(mapID and mapID > 0 and mapID or nil)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Watched quests (and, with Show untracked quests on, the rest of the log), grouped by quest-log zone
------------------------------------------------------------------------------------------------------------------------
-- Also returns each log entry's info by log index, so one redraw reads the log once: C_QuestLog.GetInfo builds a
-- fresh table per call (about 4 KB each). The third result is false when the game wouldn't say of one.
local function ReadZones()
	local zones, infos, header = {}, {}
	local whole = true
	Q.BeginZoneScan()
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(index)
		if Q.Readable(info) and info then
			infos[index] = info
			if info.isHeader then
				header = Q.LogZone(info.title, info.headerSortKey)
			elseif Q.Readable(info.questID) and info.questID and header then
				zones[info.questID] = header
			end
		else
			header, whole = nil, false
		end
	end
	return zones, infos, whole
end

local function Displayable(questID, info)
	if not Q.Readable(info) or not info or info.isHeader then
		return false
	end
	if C_QuestLog.IsQuestDisabledForSession and C_QuestLog.IsQuestDisabledForSession(questID) then
		return false
	end
	return not info.isTask and not info.isBounty
end

-- The most quests the game tracks at once (25 on this client).
T.MAX_WATCHES = (Constants and Constants.QuestWatchConsts and Constants.QuestWatchConsts.MAX_QUEST_WATCHES)
	or MAX_WATCHABLE_QUESTS or 25

-- Calls fn(questID, logIndex, info) for each quest in the log the tracker could show, in log order. Collect walks the
-- log for Show untracked quests with this, passing the infos ReadZones already read.
function T.EachLogQuest(fn, infos)
	for logIndex = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = infos and infos[logIndex] or C_QuestLog.GetInfo(logIndex)
		local questID = Q.Readable(info) and info and not info.isHidden and info.questID
		if Q.Readable(questID) and questID and questID > 0 and Displayable(questID, info) then
			fn(questID, logIndex, info)
		end
	end
end

-- Tracked order. The game's watch list is the source (on this client a newly tracked quest goes to the front, so the
-- newest sits on top), but the game can drop a quest from it and add it straight back at the front (as a quest
-- completes), which would jump it to the top of its zone. So each quest keeps the place it had: a quest back within
-- RETURN_GRACE seconds keeps its old place. A quest new to the list goes right after the quest before it in the watch
-- list, or above everything when it is first. An untracked quest (Show untracked quests) new to the list goes below
-- everything instead, so turning the switch on never shuffles the tracked quests; tracking one later keeps its place.
-- Places are saved per character, so a /reload doesn't undo them.
local RETURN_GRACE = 3
local goneAt = {}
local sessionRanks = {}

-- This character's saved places: { [questID] = place }.
local function Ranks()
	local db = Q.db
	local name, realm = UnitName("player"), GetRealmName()
	if not (db and db.questOrder and Q.Readable(name) and name and Q.Readable(realm) and realm) then
		return sessionRanks
	end
	local key = name .. "-" .. realm
	db.questOrder[key] = db.questOrder[key] or {}
	return db.questOrder[key]
end

local function Rank(list)
	local rank = Ranks()
	local now = GetTime()
	local present = {}
	for _, quest in ipairs(list) do
		present[quest.id] = true
		if goneAt[quest.id] then
			if now - goneAt[quest.id] > RETURN_GRACE then
				rank[quest.id] = nil
			end
			goneAt[quest.id] = nil
		end
	end
	-- An empty list is often the quest log not loaded yet (at login), so nothing is forgotten then.
	if #list > 0 then
		for questID in pairs(rank) do
			if not present[questID] then
				goneAt[questID] = goneAt[questID] or now
				if now - goneAt[questID] > RETURN_GRACE then
					rank[questID], goneAt[questID] = nil, nil
				end
			end
		end
	end
	for index, quest in ipairs(list) do
		if not rank[quest.id] then
			local before = list[index - 1] and rank[list[index - 1].id]
			if quest.untracked then
				local highest
				for _, value in pairs(rank) do
					highest = math.max(highest or value, value)
				end
				rank[quest.id] = (highest or 0) + 1
			elseif before then
				-- Halfway to the next place up, so it lands right after `before`.
				local nextUp
				for _, value in pairs(rank) do
					if value > before and (not nextUp or value < nextUp) then
						nextUp = value
					end
				end
				rank[quest.id] = nextUp and (before + nextUp) / 2 or before + 1
			else
				local lowest
				for _, value in pairs(rank) do
					lowest = math.min(lowest or value, value)
				end
				rank[quest.id] = (lowest or 1) - 1
			end
		end
	end
	-- Renumber 1, 2, 3... so halving never runs out, keeping ties in watch-list order.
	local ids, watchPos = {}, {}
	for index, quest in ipairs(list) do
		watchPos[quest.id] = index
	end
	for questID in pairs(rank) do
		ids[#ids + 1] = questID
	end
	table.sort(ids, function(a, b)
		if rank[a] ~= rank[b] then
			return rank[a] < rank[b]
		end
		return (watchPos[a] or math.huge) < (watchPos[b] or math.huge)
	end)
	for position, questID in ipairs(ids) do
		rank[questID] = position
	end
	for _, quest in ipairs(list) do
		quest.order = rank[quest.id]
	end
end

-- One record per watched quest (and, with Show untracked quests on, per untracked one). The zone comes from the quest
-- log; when a header is folded in the log the last zone seen for that quest is used, so folding the log never moves
-- quests into "Other Quests".
-- With Show untracked quests on (or right-click the Quests bar), every other quest the log lists follows,
-- marked `untracked`, in log order: the game tracks T.MAX_WATCHES at most, so this is how the rest can be seen.
-- version: of the log and the watch list as they are now (T.ListVersion), when that is known. A goal that moves on changes neither, so the
-- list that was made from the same ones is still right but for what is finished; with `anew` it is made again all the same.
local kept -- { version, the list }
local function Collect(version, anew)
	local db = Q.db
	if version and not anew and kept and kept.version == version then
		for _, quest in ipairs(kept.list) do
			quest.complete = C_QuestLog.IsComplete(quest.id) and true or false
		end
		return kept.list
	end
	local zones, infos, whole = ReadZones()
	local list, seen = {}, {}
	local function Add(questID, logIndex, info, untracked)
		if not Displayable(questID, info) then
			return
		end
		local zone = zones[questID]
		if zone then
			db.zoneOf[questID] = zone
		else
			zone = db.zoneOf[questID] or OTHER_ZONE
		end
		list[#list + 1] = {
			id = questID,
			logIndex = logIndex,
			info = info,
			zone = zone,
			complete = C_QuestLog.IsComplete(questID) and true or false,
			untracked = untracked,
		}
	end
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		if Q.Readable(questID) and questID and not seen[questID] then
			seen[questID] = true
			local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
			if Q.Readable(logIndex) and logIndex then
				Add(questID, logIndex, infos[logIndex] or C_QuestLog.GetInfo(logIndex), false)
			end
		end
	end
	if db.showUntracked then
		T.EachLogQuest(function(questID, logIndex, info)
			if not seen[questID] then
				seen[questID] = true
				Add(questID, logIndex, info, true)
			end
		end, infos)
	end
	for questID in pairs(db.zoneOf) do
		local index = C_QuestLog.GetLogIndexForQuestID(questID)
		if not (issecretvalue and issecretvalue(index)) and not index then
			db.zoneOf[questID] = nil
		end
	end
	Rank(list)
	kept = version and whole and { version = version, list = list } or nil
	return list
end

-- How hard the game rates a quest for your level, 0 (trivial) to 4 (impossible), or nil when it won't say.
function T.Rating(questID)
	if C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer then
		local ok, rating = pcall(C_PlayerInfo.GetContentDifficultyQuestForPlayer, questID)
		return ok and Q.Readable(rating) and rating or nil
	end
end

-- Sort by difficulty: the game's rating (the one behind the title colours) and the quest's level, which orders quests
-- with the same rating. A quest the game won't rate counts as fair.
local FAIR = 2
local function Difficulty(quest)
	local info = quest.info or {}
	local level = Q.Readable(info.difficultyLevel) and info.difficultyLevel or info.level
	return T.Rating(quest.id) or FAIR, Q.Readable(level) and level or 0
end

-- Within a zone (or the whole list without zones), finished quests can sit above or below the rest. Each part is
-- sorted by difficulty when that is on, and otherwise (and between equals) keeps the tracked order (see Rank).
local function SortFinished(quests)
	local where = Q.db.completeOrder
	local moves = where == "top" or where == "bottom"
	local top = where == "top"
	local easy = Q.db.questSort == "easy"
	local byDifficulty = easy or Q.db.questSort == "hard"
	if byDifficulty then
		for _, quest in ipairs(quests) do
			quest.rating, quest.level = Difficulty(quest)
		end
	end
	table.sort(quests, function(a, b)
		if moves and a.complete ~= b.complete then
			return a.complete == top
		end
		if byDifficulty then
			if a.rating ~= b.rating then
				return (a.rating < b.rating) == easy
			elseif a.level ~= b.level then
				return (a.level < b.level) == easy
			end
		end
		return a.order < b.order
	end)
end

local sortKeys = {} -- [a zone's name] = where the client's alphabet puts it
local function Group(list)
	local db = Q.db
	if not db.grouping then
		SortFinished(list)
		return { { quests = list } }
	end
	local byZone, groups = {}, {}
	for _, quest in ipairs(list) do
		local group = byZone[quest.zone]
		if not group then
			group = { name = quest.zone, label = Q.ZoneLabel(quest.zone), quests = {} }
			byZone[quest.zone] = group
			groups[#groups + 1] = group
		end
		group.quests[#group.quests + 1] = quest
	end
	for _, group in ipairs(groups) do
		SortFinished(group.quests)
	end
	local names = {}
	local strength = Enum and Enum.CollationStrength and Enum.CollationStrength.Tertiary
	local collate = strength and C_Intl and C_Intl.GetSortKey
	for _, group in ipairs(groups) do
		names[#names + 1] = group.name
		-- Use the client's alphabetical order for the displayed names, including accented letters.
		-- If any lookup fails, compare plain labels for the entire sort.
		if collate then
			if not sortKeys[group.label] then
				local ok, key = pcall(collate, group.label, strength)
				sortKeys[group.label] = ok and Q.Readable(key) and type(key) == "string" and key or nil
			end
			group.sortKey = sortKeys[group.label]
			collate = group.sortKey and collate
		end
	end
	local here = T.CurrentZone(names)
	table.sort(groups, function(a, b)
		if db.currentFirst then
			local aHere, bHere = a.name == here, b.name == here
			if aHere ~= bHere then
				return aHere
			end
		end
		local aOther, bOther = a.name == OTHER_ZONE, b.name == OTHER_ZONE
		if aOther ~= bOther then
			return bOther
		end
		if collate and a.sortKey ~= b.sortKey then
			return a.sortKey < b.sortKey
		end
		if a.label ~= b.label then
			return a.label < b.label
		end
		return a.name < b.name -- two different groups can have the same translation
	end)
	return groups, here
end

-- Bulk actions only touch visible log entries, even if a hidden quest is already watched. Use the same zone fallback
-- as Collect and keep the log order for new watches.
function T.ZoneQuests(zone)
	zone = Q.ZoneKey(zone)
	local zones, infos = ReadZones()
	local tracked, untracked, seen = {}, {}, {}
	T.EachLogQuest(function(questID)
		if not seen[questID] and (zones[questID] or Q.db.zoneOf[questID] or OTHER_ZONE) == zone then
			seen[questID] = true
			local list = C_QuestLog.GetQuestWatchType(questID) ~= nil and tracked or untracked
			list[#list + 1] = questID
		end
	end, infos)
	return tracked, untracked
end

-- For the regression tests only (tests/ offline, Dev/CleanQuestTracker_Tests in game): the file-local pieces they
-- check, so the tests run this code rather than a copy of it. Nothing in the add-on reads this table.
T._internal = {
	Rank = Rank,
	Ranks = Ranks,
	Collect = Collect,
	SortFinished = SortFinished,
	Group = Group,
	sortKeys = sortKeys,
	goneAt = goneAt,
	sessionRanks = sessionRanks,
	OTHER_ZONE = OTHER_ZONE,
}

------------------------------------------------------------------------------------------------------------------------
-- The untracked marker (Show untracked quests). Its colour is the theme's Untracked quests; its style a setting.
------------------------------------------------------------------------------------------------------------------------
-- In the order the settings window shows them.
T.MARKER_STYLES = {
	{ key = "outline", name = "Chip" },
	{ key = "dot", name = "Dot" },
	{ key = "eye", name = "Eye" },
	{ key = "dim", name = "Dimmed title" },
}
local MARKER_KNOWN = {}
for _, style in ipairs(T.MARKER_STYLES) do
	MARKER_KNOWN[style.key] = true
end

-- The marker's style, or nil while the marker is switched off (`evenOff`: the style all the same).
function T.MarkerStyle(evenOff)
	local db = Q.db or Q.defaults
	if not db.untrackedMarker and not evenOff then
		return nil
	end
	return MARKER_KNOWN[db.markerStyle] and db.markerStyle or "outline"
end

local CHIP_TEXT = "untracked"
-- The chip is a pill as tall as Spoken's play button, level with it. Its straight edges are solid lines a whole number
-- of screen pixels thick, on whole pixels (a border drawn from an image is one texel thick, which at most UI scales is
-- not a whole number of pixels, so one side looked softer than another; measured in game). Its round ends are a smooth
-- disc (Media\PoiPill), half at each end, with a disc-shaped hole masked out of it (PoiPillHole), so the outline round
-- the ends is exactly as thick as along the sides at any size. Its height is an even number of pixels, so the ends meet
-- the straight part on a whole pixel.
local CHIP_HEIGHT = SPOKEN_SIZE
local CHIP_FONT = 9
local CHIP_PAD = 5 -- clear space either side of the text
local CHIP_GAP = 4 -- between the marker and whatever sits right of it
local CHIP_TEXT_Y = 0 -- the label's vertical nudge: none needed (measured in game: equal clear rows above and below)
local CHIP_PIECES = { "top", "bottom", "fill", "capL", "capR", "endL", "endR" } -- see DrawChip
local PILL = "Interface\\AddOns\\CleanQuestTracker\\Media\\PoiPill"
local PILL_HOLE = PILL .. "Hole"
local PILL_HOLE_SHARE = 0.75 -- the hole's width in PoiPillHole (PILL_HOLE in tools/poi_icons.py)

-- Outline: a small chip in the right-hand column, left of the party badge. It takes no mouse, so the mouse on it counts
-- as on the quest's goals (T.WatchGoals): it lights the quest and takes its clicks, without the title's tooltip.
local function Chip(block)
	local chip = block.qcChip
	if not chip then
		chip = CreateFrame("Frame", nil, block)
		-- No two pieces overlap, so the see-through fill doesn't darken anywhere. Coloured in PlaceMarker, so a new
		-- colour reaches chips that already exist.
		for _, key in ipairs(CHIP_PIECES) do
			chip[key] = chip:CreateTexture(nil, "BORDER")
			if chip[key].SetSnapToPixelGrid then
				chip[key]:SetSnapToPixelGrid(true)
				chip[key]:SetTexelSnappingBias(0)
			end
		end
		chip.fill:SetDrawLayer("BACKGROUND")
		chip.endL:SetDrawLayer("BACKGROUND")
		chip.endR:SetDrawLayer("BACKGROUND")
		for _, key in ipairs({ "capL", "capR", "endL", "endR" }) do
			chip[key]:SetTexture(PILL)
		end
		chip.capL:SetTexCoord(0, 0.5, 0, 1)
		chip.endL:SetTexCoord(0, 0.5, 0, 1)
		chip.capR:SetTexCoord(0.5, 1, 0, 1)
		chip.endR:SetTexCoord(0.5, 1, 0, 1)
		-- The holes that leave only a ring of each end's outline (no masks: the ends' outline is left out).
		if chip.CreateMaskTexture and chip.capL.AddMaskTexture then
			for _, side in ipairs({ "L", "R" }) do
				local hole = chip:CreateMaskTexture()
				hole:SetTexture(PILL_HOLE, "CLAMP", "CLAMP")
				if hole.SetSnapToPixelGrid then
					hole:SetSnapToPixelGrid(true)
					hole:SetTexelSnappingBias(0)
				end
				chip["cap" .. side]:AddMaskTexture(hole)
				chip["hole" .. side] = hole
			end
		end
		chip.label = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		Q.Font(chip.label, CHIP_FONT)
		chip.label:SetText(CHIP_TEXT)
		-- The measured width includes the space after the last letter, so one unit less keeps the side gaps at CHIP_PAD.
		chip.qcWidth = math.ceil(chip.label:GetStringWidth() or 0) + CHIP_PAD * 2 - 1
		block.qcChip = chip
	end
	return chip
end

local CHIP_FILL, CHIP_LINE = 0.16, 0.7 -- the fill's and the outline's opacity
local function ColourChip(chip, color)
	chip.fill:SetColorTexture(color.r, color.g, color.b, CHIP_FILL)
	chip.top:SetColorTexture(color.r, color.g, color.b, CHIP_LINE)
	chip.bottom:SetColorTexture(color.r, color.g, color.b, CHIP_LINE)
	chip.endL:SetVertexColor(color.r, color.g, color.b, CHIP_FILL)
	chip.endR:SetVertexColor(color.r, color.g, color.b, CHIP_FILL)
	local line = chip.holeL and CHIP_LINE or 0
	chip.capL:SetVertexColor(color.r, color.g, color.b, line)
	chip.capR:SetVertexColor(color.r, color.g, color.b, line)
	chip.label:SetTextColor(color.r, color.g, color.b)
end

-- Dot: the untracked dot (TrackerIcons.lua: a ring with a dot in it) in a narrow slot.
local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local DOT_SLOT = 10 -- the slot's width
local DOT_SIZE = 9 -- the dot's texture; the dot itself is 7/8 of it
local function MarkerDot(block)
	local dot = block.qcMarkerDot
	if not dot then
		dot = CreateFrame("Frame", nil, block)
		dot.dot = T.NewDot(dot, "ARTWORK")
		dot.dot:SetPoint("CENTER")
		block.qcMarkerDot = dot
	end
	return dot
end

-- Eye: a crossed-out eye (Media\PoiEye) in a square framed like Spoken's play button, the same size.
local function MarkerEye(block)
	local eye = block.qcMarkerEye
	if not eye then
		eye = CreateFrame("Frame", nil, block)
		local back = eye:CreateTexture(nil, "BACKGROUND", nil, -1) -- the same back as Spoken's button (TrackerSpoken.lua)
		back:SetPoint("TOPLEFT", 1, -1)
		back:SetPoint("BOTTOMRIGHT", -1, 1)
		back:SetColorTexture(0, 0, 0, 0.6)
		local frame = eye:CreateTexture(nil, "BORDER")
		frame:SetAllPoints()
		if not (Q.HasAtlas("QuestLog-icon-ticksquare") and pcall(frame.SetAtlas, frame, "QuestLog-icon-ticksquare")) then
			-- No atlas: a faint grey square behind the dark back, so a 1-unit edge shows round it.
			frame:SetColorTexture(0.5, 0.5, 0.5, 0.6)
			frame:SetDrawLayer("BACKGROUND", -2)
		end
		eye.glyph = eye:CreateTexture(nil, "ARTWORK")
		eye.glyph:SetTexture(MEDIA .. "PoiEye")
		eye.glyph:SetPoint("CENTER")
		eye.glyph:SetSize(SPOKEN_SIZE - 1, SPOKEN_SIZE - 1)
		block.qcMarkerEye = eye
	end
	return eye
end

-- Room the marker takes in the right-hand column, gap included (a fainter name takes none).
local function MarkerRoom(block, style)
	if style == "outline" then
		return math.max(Chip(block).qcWidth, CHIP_HEIGHT) + CHIP_GAP -- the pill is never narrower than tall
	elseif style == "dot" then
		return DOT_SLOT + CHIP_GAP
	elseif style == "eye" then
		return SPOKEN_SIZE + CHIP_GAP
	end
	return 0
end

local MARKER_FRAMES = { "qcChip", "qcMarkerDot", "qcMarkerEye" }
local function HideMarkers(block)
	for _, key in ipairs(MARKER_FRAMES) do
		if block[key] then
			block[key]:Hide()
		end
	end
end

-- Screen pixels per unit of `frame`. At most UI scales a unit is not a whole number of pixels.
local function PixelsPerUnit(frame)
	local _, height = GetPhysicalScreenSize()
	return (height or 768) / 768 * frame:GetEffectiveScale()
end

-- Rounds a length or a screen position in `frame`'s units to whole screen pixels (at least one, for a length).
local function SnapToPixels(frame, value, isLength)
	local perUnit = PixelsPerUnit(frame)
	local pixels = math.floor(value * perUnit + 0.5)
	if isLength then
		pixels = math.max(1, pixels)
	end
	return pixels / perUnit
end
T.PixelsPerUnit, T.SnapToPixels = PixelsPerUnit, SnapToPixels -- also for the quest icons' art (TrackerIcons.lua)

-- Lays out the pill, `h` units tall with an outline `t` units thick: a half disc of outline at each end (capL, capR),
-- with a hole masked out of it leaving `t` all round, and a half disc of fill inside it (endL, endR); between the ends,
-- the outline's top and bottom lines and the fill.
local function DrawChip(chip, h, t)
	local r = h / 2
	for _, key in ipairs(CHIP_PIECES) do
		chip[key]:ClearAllPoints()
	end
	chip.capL:SetPoint("TOPLEFT")
	chip.capR:SetPoint("TOPRIGHT")
	chip.endL:SetPoint("TOPLEFT", t, -t)
	chip.endR:SetPoint("TOPRIGHT", -t, -t)
	for _, side in ipairs({ "L", "R" }) do
		chip["cap" .. side]:SetSize(r, h)
		chip["end" .. side]:SetSize(r - t, h - 2 * t)
		local hole = chip["hole" .. side]
		if hole then
			hole:ClearAllPoints()
			hole:SetPoint("CENTER", chip, side == "L" and "LEFT" or "RIGHT", side == "L" and r or -r, 0)
			hole:SetSize((h - 2 * t) / PILL_HOLE_SHARE, (h - 2 * t) / PILL_HOLE_SHARE)
		end
	end
	chip.top:SetPoint("TOPLEFT", r, 0)
	chip.top:SetPoint("TOPRIGHT", -r, 0)
	chip.top:SetHeight(t)
	chip.bottom:SetPoint("BOTTOMLEFT", r, 0)
	chip.bottom:SetPoint("BOTTOMRIGHT", -r, 0)
	chip.bottom:SetHeight(t)
	chip.fill:SetPoint("TOPLEFT", r, -t)
	chip.fill:SetPoint("BOTTOMRIGHT", -r, t)
end

-- Shows the chip `offsetX` in from the block's right edge, level with Spoken's button (TrackerSpoken.lua). Its edges
-- are put on whole screen pixels so the outline is equally sharp all round (T.SnapChips keeps them there).
local function PlaceChip(block, offsetX, color)
	local chip = Chip(block)
	ColourChip(chip, color)
	local x, y = offsetX - CHIP_GAP, -1
	local right, top = block:GetRight(), block:GetTop()
	chip.qcOffset, chip.qcRight, chip.qcTop = offsetX, right, top
	if right and top then
		x = SnapToPixels(chip, right + x) - right
		y = SnapToPixels(chip, top + y) - top
	end
	local perUnit = PixelsPerUnit(chip)
	local height = math.max(2, 2 * math.floor(CHIP_HEIGHT * perUnit / 2 + 0.5)) / perUnit -- even, in whole pixels
	chip:SetSize(math.max(SnapToPixels(chip, chip.qcWidth, true), height), height)
	DrawChip(chip, height, SnapToPixels(chip, 1, true))
	-- One screen pixel right of centre: measured in game, that leaves equal clear space either side of the letters and
	-- their shadow (8 and 9 pixels when centred).
	chip.label:ClearAllPoints()
	chip.label:SetPoint("CENTER", 1 / PixelsPerUnit(chip), CHIP_TEXT_Y)
	chip:SetFrameLevel(block:GetFrameLevel() + 3)
	chip:ClearAllPoints()
	chip:SetPoint("TOPRIGHT", block, "TOPRIGHT", x, y)
	chip:Show()
end

-- Shows the marker in `style` `offsetX` in from the block's right edge; a nil offset hides every marker. Remembers
-- what shows (block.qcMarker: the marker frame, or the title for a fainter name) for the settings' hover shading.
local function PlaceMarker(block, offsetX, style)
	HideMarkers(block)
	block.qcMarker = style == "dim" and block.HeaderText or nil
	if not offsetX then
		return
	end
	local color = Q.Color("colorUntracked")
	if style == "outline" then
		PlaceChip(block, offsetX, color)
		block.qcMarker = block.qcChip
		return
	end
	local marker, width
	if style == "dot" then
		marker, width = MarkerDot(block), DOT_SLOT
		T.PaintDot(marker.dot, DOT_SIZE, color)
	elseif style == "eye" then
		marker, width = MarkerEye(block), SPOKEN_SIZE
		marker.glyph:SetVertexColor(color.r, color.g, color.b, 1)
	else
		return
	end
	marker:SetSize(width, SPOKEN_SIZE)
	marker:SetFrameLevel(block:GetFrameLevel() + 3)
	marker:ClearAllPoints()
	marker:SetPoint("TOPRIGHT", block, "TOPRIGHT", offsetX - CHIP_GAP, -1)
	marker:Show()
	block.qcMarker = marker
end

-- The settings window's marker samples use the same code, on a frame standing in for a quest.
T.PlaceMarker = PlaceMarker

-- Places the chips and party badges whose quest has moved again: a quest that hasn't changed isn't drawn again when it moves.
function T.SnapChips()
	module:EnumerateActiveBlocks(function(block)
		local chip = block.qcChip
		if chip and chip:IsShown() and (chip.qcRight ~= block:GetRight() or chip.qcTop ~= block:GetTop()) then
			PlaceChip(block, chip.qcOffset, Q.Color("colorUntracked"))
		end
		Q.Party.Place(block)
	end)
end

-- The letter after the level, in Questie's style: D for dungeon quests, R for raid quests and + for group (Elite)
-- quests. Other tags (PvP, class, escort...) get none here. Keys are the game's quest tag IDs (Enum.QuestTag).
local TYPE_LETTERS = { [81] = "D", [62] = "R", [88] = "R", [89] = "R", [1] = "+" }
-- A quest's tag never changes, so each letter is read once: [questID] = letter. Only answers the game gave in full
-- are kept, so a quest whose data hasn't loaded yet gets its letter on a later redraw.
local typeLetters = {}
T._internal.typeLetters = typeLetters

-- The quest's type letter, or "" when it has none or the game won't say.
function T.TypeLetter(questID)
	local letter = typeLetters[questID]
	if letter then
		return letter
	end
	if not (C_QuestLog and C_QuestLog.GetQuestTagInfo) then
		return ""
	end
	local ok, info = pcall(C_QuestLog.GetQuestTagInfo, questID)
	if not ok or type(info) ~= "table" then
		return ""
	end
	-- Not Q.Readable: a missing tagID is a real answer (no tag), only a secret one is unknown.
	local tagID = info.tagID
	if issecretvalue and issecretvalue(tagID) then
		return ""
	end
	if tagID and tagID ~= 0 then
		letter = TYPE_LETTERS[tagID] or ""
	else
		local elite = info.isElite
		if issecretvalue and issecretvalue(elite) then
			return "" -- secret isElite: don't keep it
		end
		-- No tag but marked Elite: a group quest. Questie keys on the tag alone; this is our own addition.
		letter = elite == true and "+" or ""
	end
	typeLetters[questID] = letter
	return letter
end

-- Finished titles use the player's completion colour. For active quests, use the difficulty that Forever's quest
-- log assigns to this quest ID. The numeric quest level is only for the optional prefix, with the quest's type letter
-- (Show quest type) inside its brackets: [60D].
-- Returns normal and hover text. Search matches are marked in the name, never in the level. `dim` (the fainter name
-- marker of an untracked quest) darkens both.
function T.Title(questID, info, isComplete, dim)
	local db = Q.db
	local name = T.QuestName(questID, info, isComplete)
	local level = Q.Readable(info.difficultyLevel) and info.difficultyLevel or info.level
	local prefix = ""
	if Q.Get("levels") and Q.Readable(level) and level > 0 then
		prefix = ("[%d%s] "):format(level, Q.Get("questType") and T.TypeLetter(questID) or "")
	end
	local color, highlight
	if isComplete then
		color = Q.CompleteColor()
	elseif Q.Get("difficulty") and GetDifficultyColor then
		local difficulty = T.Rating(questID)
		if difficulty and Q.HasThemeColor("difficulty" .. difficulty) then
			color = Q.Color("difficulty" .. difficulty)
		elseif difficulty then
			color, highlight = GetDifficultyColor(difficulty)
		end
	end
	if not color then
		color = Q.Color("colorTitle")
		highlight = color.reverse
	end
	highlight = highlight or Lighten(color, 0.3)
	if dim then
		color, highlight = T.DimTitle(color), T.DimTitle(highlight)
	end
	local normal, hover = Hex(color), Hex(highlight)
	return normal .. prefix .. T.MarkSearch(name, normal) .. "|r", hover .. prefix .. T.MarkSearch(name, hover) .. "|r"
end

------------------------------------------------------------------------------------------------------------------------
-- Lines and progress bars
------------------------------------------------------------------------------------------------------------------------

-- In a theme the dash before a goal has the colour of its words, and gets its own back (line.qcDash) after one. Blizzard
-- colours it on hovering, so this runs again after that.
local function PaintDash(line)
	local dash = line.Dash
	if dash and Q.Look() then
		line.qcDash = line.qcDash or { dash:GetTextColor() }
		local color = line.Text.colorStyle
		dash:SetTextColor(color.r, color.g, color.b)
	elseif line.qcDash then
		dash:SetTextColor(unpack(line.qcDash))
		line.qcDash = nil
	end
end
-- When the mouse comes or goes, after Blizzard's block has done its part (UpdateHighlight), which it only does for a
-- quest that shows its icon: without one the words change here, the same way.
local function PaintLines(block)
	for _, line in pairs(block.usedLines) do
		local color = not block.poiQuestID and line.Text.colorStyle and line.Text.colorStyle.reverse
		if color then
			line.Text:SetTextColor(color.r, color.g, color.b)
			line.Text.colorStyle = color
		end
		PaintDash(line)
	end
end

-- Acquires the line first so its font size is right before Blizzard measures the text. Lines without a colour of
-- their own use the colour for what to do.
local function AddLine(block, key, text, dashStyle, color)
	local line = block:GetLine(key)
	Q.Font(line.Text, Q.Get("fontSize"), Q.TextEdge())
	Q.Font(line.Dash, Q.Get("fontSize"), Q.TextEdge())
	line = block:AddObjective(key, text, nil, true, dashStyle, color or Q.Color("colorObjective"))
	PaintDash(line)
	return line
end

local function MarkBarsUnused(block)
	for _, bar in pairs(block.qcBars or {}) do
		bar.qcUsed = false
	end
end

local function HideUnusedBars(block)
	for _, bar in pairs(block.qcBars or {}) do
		if not bar.qcUsed then
			bar:Hide()
		end
	end
end

-- A thin bar under a counted objective, lined up with the objective text. The bar object stays with its block and
-- key, so the fill animates from the old value whenever the count changes.
local function AddBar(block, line, key, done, total)
	block.qcBars = block.qcBars or {}
	local bar = block.qcBars[key]
	if not bar then
		bar = Q.NewProgressBar(block)
		block.qcBars[key] = bar
	end
	bar.qcUsed = true
	bar:SetHeight(Q.Get("barHeight"))
	local gap = Q.Get("barGap") or 2
	block:AddCustomRegion(bar, 0, -gap)
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -gap)
	bar:SetPoint("RIGHT", line, "RIGHT", 0, 0)
	local inset = 0
	if line.Dash and line.Dash:IsShown() then
		inset = line.Dash:GetStringWidth() or 0
	end
	Q.SetBarInset(bar, inset + 1, 8)
	Q.SetBarProgress(bar, tostring(block.id) .. ":" .. tostring(key), done, total, false)
end

------------------------------------------------------------------------------------------------------------------------
-- Quest menu (right-click), matching Blizzard's entries, and abandoning
------------------------------------------------------------------------------------------------------------------------
-- Abandoning with the gamepad UI on. Blizzard's confirmation shown from add-on code taints the gamepad UI, and its Yes
-- button only calls C_QuestLog.AbandonQuest, which add-ons may call. So the add-on asks in its own popup (Frame.lua),
-- naming the items that will be destroyed as Blizzard does, and then runs the same steps. Blizzard's own confirmation,
-- if open (from the quest log), is never touched: staging a quest would change what it abandons.
local function StockAbandonShown()
	if StaticPopup_Visible then
		return (StaticPopup_Visible("ABANDON_QUEST") or StaticPopup_Visible("ABANDON_QUEST_WITH_ITEMS")) and true or false
	end
	return false
end

-- Whether the quest can be abandoned from here now.
local function Abandonable(questID)
	if InCombatLockdown() or StockAbandonShown() or not C_QuestLog.IsOnQuest(questID) then
		return false
	end
	return not (C_QuestLog.CanAbandonQuest and not C_QuestLog.CanAbandonQuest(questID))
end

-- Runs fn with the quest selected in the log, then puts the selection back, even if fn errors. Returns pcall's results.
local function WithSelected(questID, fn)
	local old = C_QuestLog.GetSelectedQuest()
	C_QuestLog.SetSelectedQuest(questID)
	local ok, a, b, c = pcall(fn)
	C_QuestLog.SetSelectedQuest(old or 0)
	return ok, a, b, c
end

-- The items abandoning the staged quest would destroy, as names for the question: item IDs (newer clients) or names. An
-- ID whose name isn't loaded yet is asked for and shown as "...". Also returns those IDs, and a key built from the items
-- that changes when they do.
local function AbandonItems()
	local list = C_QuestLog.GetAbandonQuestItems and C_QuestLog.GetAbandonQuestItems()
	local items, keys, missing = {}, {}, {}
	if type(list) == "string" and list ~= "" then
		items[1], keys[1] = list, list
	elseif type(list) == "table" then
		for _, item in ipairs(list) do
			local name = item
			if type(item) == "number" then
				name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
				if not name then
					missing[#missing + 1] = item
					if C_Item and C_Item.RequestLoadItemDataByID then
						C_Item.RequestLoadItemDataByID(item)
					end
				end
			end
			items[#items + 1] = name or "..."
			keys[#keys + 1] = tostring(item)
		end
	end
	table.sort(keys)
	return items, missing, table.concat(keys, "\n")
end

local function AllNamed(itemIDs)
	if not (C_Item and C_Item.GetItemNameByID) then
		return false
	end
	for _, itemID in ipairs(itemIDs) do
		if not C_Item.GetItemNameByID(itemID) then
			return false
		end
	end
	return true
end

-- Stages the quest (as Blizzard does before asking) and reads its items. Nothing when the game staged another quest.
local function StageAbandon(questID)
	local ok, items, missing, key = WithSelected(questID, function()
		C_QuestLog.SetAbandonQuest()
		if C_QuestLog.GetAbandonQuest() == questID then
			return AbandonItems()
		end
	end)
	if ok and items then
		return items, missing, key
	end
end

local function AbandonText(title, items)
	if #items > 0 and ABANDON_QUEST_CONFIRM_WITH_ITEMS then
		local ok, text = pcall(string.format, ABANDON_QUEST_CONFIRM_WITH_ITEMS, title, table.concat(items, ", "))
		if ok then
			return text
		end
	end
	return (ABANDON_QUEST_CONFIRM or 'Abandon "%s"?'):format(title)
end

local NAME_WAIT, NAME_TRIES = 0.3, 10 -- item names still loading: look again every 0.3 s, for 3 s at most

function T.AbandonQuest(questID, owner)
	if not Q.GamepadUI() then
		if QuestMapQuestOptions_AbandonQuest then
			QuestMapQuestOptions_AbandonQuest(questID)
		end
		return
	end
	if not Abandonable(questID) then
		return
	end
	local items, missing, key = StageAbandon(questID)
	if not items then
		return
	end
	-- Abandon only what the player was shown: the same items, each named. A name that never loads (the wait below runs
	-- out) doesn't block it for good.
	local settled = #missing == 0
	local title = T.QuestName(questID)
	local asking = Q.Frame.Confirm(owner, AbandonText(title, items), ABANDON_QUEST_ABBREV or "Abandon", function()
		-- Checked again: the quest, Blizzard's own confirmation and the items can all change while the popup is open.
		if not Abandonable(questID) then
			return
		end
		local ok, result = WithSelected(questID, function()
			C_QuestLog.SetAbandonQuest()
			if C_QuestLog.GetAbandonQuest() ~= questID then
				return "other"
			end
			local _, _, keyNow = AbandonItems()
			if not settled or keyNow ~= key then
				return "changed"
			end
			C_QuestLog.AbandonQuest()
			return "done"
		end)
		if not ok then
			local report = geterrorhandler and geterrorhandler()
			if report then
				report(result)
			end
		elseif result == "changed" then
			-- Ask again, naming what would be destroyed now.
			T.AbandonQuest(questID, owner)
		elseif result == "done" and PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_ABANDON_QUEST then
			PlaySound(SOUNDKIT.IG_QUEST_LOG_ABANDON_QUEST)
		end
	end)
	if not asking or settled then
		return
	end
	-- Item names still loading: ask again once they have all arrived (the question is rebuilt only then, so the gamepad
	-- cursor isn't moved meanwhile).
	local tries = 0
	local function Wait()
		if not Q.Frame.PopupShowing(asking) then
			return
		end
		if AllNamed(missing) then
			T.AbandonQuest(questID, owner)
		elseif tries < NAME_TRIES then
			tries = tries + 1
			C_Timer.After(NAME_WAIT, Wait)
		else
			settled = true
		end
	end
	C_Timer.After(NAME_WAIT, Wait)
end

local function OpenQuestMenu(block)
	local questID = block.id
	local gamepad = Q.GamepadUI()
	Q.Frame.OpenMenu(block, function(_, root)
		root:CreateTitle(T.QuestName(questID))
		if C_SuperTrack.GetSuperTrackedQuestID() ~= questID then
			root:CreateButton(SUPER_TRACK_QUEST or "Focus", function()
				C_SuperTrack.SetSuperTrackedQuestID(questID)
			end)
		else
			root:CreateButton(STOP_SUPER_TRACK_QUEST or "Stop focusing", function()
				C_SuperTrack.SetSuperTrackedQuestID(0)
			end)
		end
		-- With the gamepad UI on there is no clean way to open the details page itself (T.ShowOnMap).
		if not gamepad then
			root:CreateButton(OBJECTIVES_VIEW_IN_QUESTLOG or "Open quest details", function()
				if OpenInCleanQuestLog(questID) then
					return
				end
				if QuestUtil and QuestUtil.OpenQuestDetails then
					QuestUtil.OpenQuestDetails(questID)
				else
					QuestMapFrame_OpenToQuestDetails(questID)
				end
			end)
		end
		root:CreateButton(OBJECTIVES_SHOW_QUEST_MAP or "Show on map", function()
			T.ShowOnMap(questID)
		end)
		if IsInGroup() and C_QuestLog.IsPushableQuest(questID) then
			root:CreateButton(SHARE_QUEST or "Share quest", function()
				T.ShareQuest(questID)
			end)
		end
		if block.qcUntracked then
			-- Shown by Show untracked quests: offer to track it instead. The game refuses silently once it tracks its
			-- maximum, so the entry says so and is greyed out then.
			local full = C_QuestLog.GetNumQuestWatches() >= T.MAX_WATCHES
			local label = TRACK_QUEST or "Track quest"
			if full then
				label = T.WatchLimitLabel(label)
			end
			local track = root:CreateButton(label, function()
				C_QuestLog.AddQuestWatch(questID)
			end)
			if full and track and track.SetEnabled then
				track:SetEnabled(false)
			end
		elseif not (QuestUtil and QuestUtil.CanRemoveQuestWatch) or QuestUtil.CanRemoveQuestWatch() then
			root:CreateButton(OBJECTIVES_STOP_TRACKING or "Stop tracking", function()
				C_QuestLog.RemoveQuestWatch(questID)
			end)
		end
		if gamepad or QuestMapQuestOptions_AbandonQuest then
			local abandon = root:CreateButton(ABANDON_QUEST_ABBREV or "Abandon", function()
				T.AbandonQuest(questID, block)
			end)
			-- Blizzard's own entry checks this when clicked; the add-on's question greys the entry out instead.
			if gamepad and C_QuestLog.CanAbandonQuest and not C_QuestLog.CanAbandonQuest(questID) and abandon then
				abandon:SetEnabled(false)
			end
		end
	end)
end
-- Y on a quest, with the controller (UI/FrameGamepad.lua).
T.OpenQuestMenu = OpenQuestMenu

------------------------------------------------------------------------------------------------------------------------
-- Module overrides (this instance only)
------------------------------------------------------------------------------------------------------------------------
local M = {}

function M:InitModule()
	self:WatchMoney(false)
end

-- A layout moves blocks; with a secure item button attached that is refused in combat.
function M:CanUpdate()
	return not InCombatLockdown() or T.ItemCount() == 0
end

function M:GetContextMenuParent()
	return Q.Frame.host
end

-- As Blizzard's, which anchors every block again on every layout, but leaves a block that is already in its place alone:
-- anchoring it has the game work out the place of everything in it again.
function M:AnchorBlock(block)
	local anchor, offsetY = self:GetNextBlockAnchoring()
	local offsetX = block.offsetX or self.blockOffsetX
	if block.qcAnchor ~= anchor or block.qcAnchorY ~= offsetY or block.qcAnchorX ~= offsetX then
		block.qcAnchor, block.qcAnchorY, block.qcAnchorX = anchor, offsetY, offsetX
		ObjectiveTrackerModuleMixin.AnchorBlock(self, block)
	end
	return offsetY
end

-- The module's frame lifecycle, routed to the private pools (TrackerPools.lua).
function M:AcquireFrame(template)
	local frame, isNew = T.Pools.Acquire(self, template)
	frame:SetParent(self.ContentsFrame)
	if frame.GetLine then
		T.PatchBlock(frame)
	end
	return frame, isNew
end

function M:FreeBlock(block)
	self:RemoveBlockFromCache(block, true)
	block:Free()
	self.usedBlocks[block.template][block.id] = nil
	T.Pools.Release(block)
	self:OnFreeBlock(block)
end

function M:FreeUnusedTimerBars()
	for key, timerBar in pairs(self.usedTimerBars or {}) do
		if not timerBar.used then
			self.usedTimerBars[key] = nil
			-- A quest that was handed in keeps its row a moment longer. When that goes, it lets go of all it lists, and by
			-- then the timer may be another quest's.
			if key.addedRegions then
				key.addedRegions[timerBar] = nil
			end
			T.Pools.Release(timerBar)
		end
	end
end

function M:FreeUnusedProgressBars()
	for key, progressBar in pairs(self.usedProgressBars or {}) do
		if not progressBar.used then
			self.usedProgressBars[key] = nil
			if progressBar.OnFree then
				progressBar:OnFree()
			end
			T.Pools.Release(progressBar)
		end
	end
end

function M:FreeUnusedRightEdgeFrames()
	for key, frame in pairs(self.usedRightEdgeFrames or {}) do
		if not frame.used then
			self.usedRightEdgeFrames[key] = nil
			T.Pools.Release(frame)
		end
	end
end

-- A turned-in or removed quest is held on screen for its fade-out ("cached") and released when the animation reports
-- back. If that report never comes (the block was hidden, folded or re-used mid-animation), the quest would stay until
-- the next unrelated redraw. Each layout first releases any held block that no longer has an animation running.
function M:BeginLayout()
	local stale
	self:EnumerateActiveBlocks(function(block)
		if block.cached and not block.activeAnim and not block.pendingAnim then
			stale = stale or {}
			stale[#stale + 1] = block
		end
	end)
	for _, block in ipairs(stale or {}) do
		self:RemoveBlockFromCache(block, true)
		block:SetAlpha(1)
	end
	ObjectiveTrackerModuleMixin.BeginLayout(self)
end

-- Quest log changes that arrive in several steps (turn-in, abandon, accept) get one more redraw once the server and
-- the fade-out have both settled.
local SETTLE_EVENTS = {
	QUEST_TURNED_IN = true,
	QUEST_REMOVED = true,
	QUEST_ACCEPTED = true,
	QUEST_WATCH_LIST_CHANGED = true,
}
-- Events that come by the dozen and seldom mean anything new for the list, which only has a look (T.CheckQuests).
local CHATTY_EVENTS = {
	QUEST_LOG_UPDATE = true,
	QUEST_LOG_CRITERIA_UPDATE = true,
	QUEST_POI_UPDATE = true,
	UNIT_QUEST_LOG_CHANGED = true,
	SUPER_TRACKING_CHANGED = true,
	SUPER_TRACKING_PATH_UPDATED = true,
	PLAYER_MONEY = true,
}

function M:OnEvent(event, ...)
	if CHATTY_EVENTS[event] then
		T.CheckQuests()
		return
	end
	if SETTLE_EVENTS[event] then
		Q.Debounce("tracker-settle", 0.9, T.MarkChanged)
	end
	if event == "QUEST_WATCH_LIST_CHANGED" then
		local questID, added = ...
		if added and questID and not self:GetExistingBlock(questID) then
			self:SetNeedsFanfare(questID)
		end
	elseif event == "QUEST_TURNED_IN" then
		local questID = ...
		local block = questID and self:GetExistingBlock(questID)
		if block and block.PlayTurnInAnimation then
			block:PlayTurnInAnimation()
		end
	end
	self:MarkDirty()
end

function M:OnBlockHeaderClick(block, mouseButton)
	if block.qcZone then
		if mouseButton == "RightButton" then
			T.OpenZoneMenu(block)
			return
		end
		-- While searching, zones with matches stay open; folding one would change nothing on screen.
		if mouseButton == "LeftButton" and not T.SearchActive() then
			T.ToggleZone(block.qcZone)
		end
		return
	end
	local questID = block.id
	-- Shift-click links the quest in chat, opening the chat box if it isn't already. (Blizzard's tracker only links
	-- when the box is open and otherwise untracks the quest; "Stop tracking" stays in the right-click menu.) With the
	-- gamepad UI on, a closed chat box stays closed and the click does nothing else (T.LinkQuest).
	if mouseButton ~= "RightButton" and IsModifiedClick("CHATLINK") then
		if T.LinkQuest(questID) or Q.GamepadUI() then
			return
		end
	end
	if mouseButton == "RightButton" then
		OpenQuestMenu(block)
	else
		local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
		local info = logIndex and C_QuestLog.GetInfo(logIndex)
		if info and info.isAutoComplete and C_QuestLog.IsComplete(questID) and ShowQuestComplete then
			ShowQuestComplete(questID)
		else
			T.ShowOnMap(questID)
		end
	end
end

-- For the offline tests (see T._internal above): a click on a quest title or zone heading.
function T._internal.ClickHeader(block, mouseButton)
	M:OnBlockHeaderClick(block, mouseButton)
end

local Enter = Q.InDrawnLook(function(block)
	if block.qcZone then
		T.PaintZone(block, T.ZoneColor(block).reverse)
		Q.Frame.HoverThemeZone(block)
		return
	end
	if block.qcTitleHi then
		block.HeaderText:SetText(block.qcTitleHi)
	end
	PaintLines(block)
	T.ShowHover(block)
	if block.qcOnGoals then
		return
	end
	-- Blizzard also fires an EventRegistry event here. It is left out on purpose: firing it from add-on code would run
	-- other listeners tainted.
	if IsInGroup() and GameTooltip.SetQuestPartyProgress then
		GameTooltip:SetOwner(block, Q.Frame.TooltipAnchor())
		GameTooltip:SetQuestPartyProgress(block.id)
	end
	-- Untracked quests say why they're here (below the party lines when in a group).
	if block.qcUntracked then
		local color = Q.Color("colorUntracked")
		if not GameTooltip:IsOwned(block) then
			GameTooltip:SetOwner(block, Q.Frame.TooltipAnchor())
			GameTooltip:SetText(T.QuestName(block.id))
		end
		GameTooltip:AddLine("Untracked", color.r, color.g, color.b)
		GameTooltip:AddLine("The game isn't tracking this quest. It shows because Show untracked quests is on. Right-click to track it.", 1, 1, 1, true)
		GameTooltip:Show()
	end
end)
function M:OnBlockHeaderEnter(block)
	Enter(block)
end

local Leave = Q.InDrawnLook(function(block)
	if block.qcZone then
		T.PaintZone(block, T.ZoneColor(block))
		Q.Frame.HoverThemeZone(block)
		return
	end
	if block.qcTitle then
		block.HeaderText:SetText(block.qcTitle)
	end
	PaintLines(block)
	T.HideHover(block)
	if not block.qcOnGoals then
		GameTooltip:Hide()
	end
end)
function M:OnBlockHeaderLeave(block)
	Leave(block)
end

function M:OnFreeBlock(block)
	for _, bar in pairs(block.qcBars or {}) do
		bar:Hide()
	end
	if block.qcSpoken then
		block.qcSpoken:Hide()
	end
	Q.Party.Detach(block)
	if block.qcRule then
		block.qcRule:Hide()
	end
	block.qcItemIndex = nil
	block.qcAnchor = nil -- the pool has cleared its anchors
	block.qcTitle, block.qcTitleHi, block.qcZone, block.qcGroup = nil, nil, nil, nil
	block.qcUntracked, block.qcMarker, block.qcLinesKept = nil, nil, nil
	HideMarkers(block)
	T.HideSearchMarks(block)
	T.DropHover(block)
	T.StopMotion(block)
	if block.qcChevron then
		Motion.Finish(block.qcChevron)
		block.qcChevronZone, block.qcChevronTarget = nil, nil
	end
end

-- Adapted from Blizzard's QuestObjectiveTrackerMixin:DoQuestObjectives, with progress bars and the option to keep
-- finished objectives on screen.
function M:QCObjectives(block, questID, logIndex, isComplete, isSequenced, isExisting)
	local db = Q.db
	local S = ObjectiveTrackerAnimLineState
	-- Finished quests sorted to the top or bottom move as they complete. The move is their only animation: they fold to
	-- their title at once, since Blizzard's check-mark flash is drawn stretched and oversized on a row that is moving.
	local moves = db.completeOrder == "top" or db.completeOrder == "bottom"
	local done = Q.CompleteColor()
	-- A finished goal in a quest still under way: a theme fades its words beside the tick, so green means a whole quest.
	local ticked = Q.HasThemeColor("goalDone") and Q.Color("goalDone") or done
	local hideDash = OBJECTIVE_DASH_STYLE_HIDE
	local completing = false
	local objectives = C_QuestLog.GetQuestObjectives(questID)
	for index = 1, GetNumQuestLeaderBoards(logIndex) or 0 do
		local text, objectiveType, finished = GetQuestLogLeaderBoard(index, logIndex, true)
		if Q.Readable(text) and text then
			text = (isComplete or finished) and T.MarkSearch(text) or T.MarkGoal(text)
			local line = block:GetExistingLine(index)
			if isComplete then
				if not db.foldComplete then
					line = AddLine(block, index, text, hideDash, done)
				elseif moves or block.qcLinesKept then
					-- Folded at once, also when it is the setting that changed and not the quest: the line is not added, so it is
					-- released at the end of this layout.
					line = nil
				elseif line and line.state ~= S.Faded then
					line = AddLine(block, index, text, hideDash, done)
					if not line.state or line.state == S.Present then
						line:SetState(S.Completing)
					end
				end
			elseif finished then
				if line and line.state == S.Faded then
					line = nil
				elseif line then
					line = AddLine(block, index, text, hideDash, ticked)
					if not line.state or line.state == S.Present then
						line:SetState(S.Completing)
					end
				elseif not isSequenced then
					line = AddLine(block, index, text, hideDash, ticked)
					line:SetState(S.Completed)
				end
			elseif not (not line and isSequenced and completing) then
				if isSequenced and isExisting and not line then
					line = AddLine(block, index, text)
					line:SetState(S.Adding)
					if SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then
						PlaySound(SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01)
					end
				else
					line = AddLine(block, index, text)
					if line.state == S.Completed then
						line:SetState(S.Present)
					end
				end
				if objectiveType == "progressbar" then
					local bar = block:AddProgressBar(questID)
					if bar and bar.Bar then
						bar.Bar:EnableMouse(false) -- it lies over the quest and would stop the hover (T.WatchGoals)
					end
					if bar and GetQuestProgressBarPercent then
						bar:SetPercent(GetQuestProgressBarPercent(questID))
					end
				elseif Q.Get("bars") then
					local objective = objectives and objectives[index]
					local required = objective and objective.numRequired or 0
					local fulfilled = objective and objective.numFulfilled or 0
					if objective and not objective.finished and required > 1 and fulfilled > 0 then
						AddBar(block, line, index, fulfilled, required)
					end
				end
			end
			if line and line.state == S.Completing then
				completing = true
			end
		end
	end
	if isComplete and db.foldComplete and not completing then
		block:ForEachUsedLine(function(line)
			if line.state == S.Completed then
				line:SetState(S.Fading)
			end
		end)
	end
	block.qcLinesKept = isComplete and not db.foldComplete or nil
	return completing
end

-- The copper a quest asks for on handing in; 0 for none.
function T.RequiredMoney(questID, logIndex)
	local money
	if C_QuestLog.GetRequiredMoney then
		money = C_QuestLog.GetRequiredMoney(questID)
	elseif GetQuestLogRequiredMoney then
		money = GetQuestLogRequiredMoney(logIndex)
	end
	return Q.Readable(money) and money or 0
end

-- Focus mode shows this quest's title alone.
local function Folded(questID)
	return focusID ~= nil and questID ~= focusID
end

-- Whether a quest's row still shows what it should, so it needn't be drawn again: nothing it is drawn from has changed
-- (TrackerWatch.lua), focus mode shows it the same way, and Blizzard's animations have left its lines as they were
-- (a line that has finished its check mark or its fade is drawn differently).
local function UpToDate(block, questID)
	if not block or block.cached or T.RowStale(questID) or block.qcFolded ~= Folded(questID) then
		return false
	end
	for _, line in pairs(block.usedLines) do
		if line.state ~= line.qcDrawnState then
			return false
		end
	end
	return true
end

-- Gives a row that is up to date its place in the new layout: what LayoutBlock does, less the drawing.
function M:KeepQuest(block, quest, grouped)
	block.qcGroup = grouped and quest.zone or nil
	block.qcItemIndex = block.qcItemIndex and quest.logIndex -- the quest's place in the log can change
	for region, isManaged in pairs(block.addedRegions or {}) do
		if isManaged then
			region.used = true
		end
	end
	self:CheckCachedBlocks(block)
	block.used = self:AddBlock(block)
	return block.used
end

-- Adapted from Blizzard's QuestObjectiveTrackerMixin:UpdateSingle. The right-hand column (item button, party badge,
-- untracked marker and Spoken's play button) is reserved before any text is set, so titles wrap clear of it.
-- Whatever this reads about the quest is read in TrackerWatch.lua too, or the row won't follow it.
function M:QCQuest(quest, grouped)
	local drawn = self:GetExistingBlock(quest.id)
	if UpToDate(drawn, quest.id) then
		return self:KeepQuest(drawn, quest, grouped)
	end
	local db = Q.db
	local questID, logIndex, info = quest.id, quest.logIndex, quest.info
	local isComplete = quest.complete
	local isSuperTracked = C_SuperTrack.GetSuperTrackedQuestID() == questID
	local showWaypoint = isSuperTracked
		or (QuestMapFrame_GetFocusedQuestID and QuestMapFrame_GetFocusedQuestID() == questID)
	local isSequenced = IsQuestSequenced and IsQuestSequenced(questID) or false
	T.RowsStart(questID, logIndex, quest.untracked)
	local block, isExisting = self:GetBlock(questID)
	T.WatchGoals(block)
	local folded = Folded(questID)
	-- A block folded by focus mode has no lines, so opening it again is not a new objective arriving (which would
	-- play the sequenced-quest sound).
	isExisting = isExisting and not block.qcFolded
	block.qcFolded = folded
	block.offsetX = T.QuestOffset(grouped)
	block.qcGroup = grouped and quest.zone or nil
	self:AnchorBlock(block)
	MarkBarsUnused(block)

	-- The right-hand column, from the edge inward, most wanted first: the quest item, the party badge, the untracked
	-- marker, then Spoken's play button. Spoken shows only on quests its voice packs cover, so it goes last: its
	-- coming and going never moves the badges, which line up on every quest without an item.
	local right = 0
	local spare = 0 -- the clear space already left of the last piece placed (each piece's own gap)
	local hasItem = T.QuestShowsItem(logIndex, isComplete)
	block.qcItemIndex = hasItem and logIndex or nil
	if hasItem then
		right = right + ITEM_INSET + ITEM_SIZE + ITEM_GAP
		spare = ITEM_GAP
	end
	local members, partySize = Q.Party.Members(questID)
	local badgeX
	if members then
		badgeX = -right
		right = right + Q.Party.BadgeWidth() + 2
		spare = 2
	end
	-- Read by the quest icon (TrackerIcons.lua), the right-click menu and the tooltip.
	block.qcUntracked = quest.untracked or nil
	local markerStyle = quest.untracked and T.MarkerStyle() or nil
	local chipX
	if markerStyle and markerStyle ~= "dim" then
		chipX = -right
		right = right + MarkerRoom(block, markerStyle)
		spare = 0 -- the marker's gap is on its right
	end
	local spokenX
	if T.SpokenShows(questID) then
		if right > 0 then
			right = right + math.max(0, SPOKEN_GAP - spare) -- at least SPOKEN_GAP from whatever is right of it
		end
		spokenX = -right
		right = right + SPOKEN_SIZE + SPOKEN_GAP
	end
	if right > 0 then
		block:AdjustRightEdgeOffset(-right)
	end

	block.qcTitle, block.qcTitleHi = T.Title(questID, info, isComplete, markerStyle == "dim")
	Q.Font(block.HeaderText, Q.Get("fontSize") + (Q.Look() and 1 or 0), Q.TextEdge()) -- a theme's titles stand out more
	block:SetHeader(block.isHighlighted and block.qcTitleHi or block.qcTitle)
	local measured = block.height > 0 and (not members or Q.Party.Measured())
	-- Flare once when a quest seen in progress turns complete (not for quests already complete at login).
	local wasComplete = completeSeen[questID]
	completeSeen[questID] = isComplete
	block.qcComplete = isComplete
	-- A quest that moves as it completes (finished quests sorted to the top or bottom) only glides; see QCObjectives.
	local moves = db.completeOrder == "top" or db.completeOrder == "bottom"
	if isComplete and wasComplete == false and not moves then
		T.Glow(block)
	end

	local waypoint = showWaypoint and C_QuestLog.GetNextWaypointText and C_QuestLog.GetNextWaypointText(questID)
	if folded then
		-- Focus mode: every quest but the focused one shows its title alone. Nothing is added, so the objective lines,
		-- bars and timers it had are released at the end of this layout.
	elseif isComplete then
		-- Finished: the objectives play Blizzard's check-and-fade, then the quest collapses to its title. Quests that
		-- complete from the tracker keep their "click to complete" line, since that is how they are turned in.
		local completing = self:QCObjectives(block, questID, logIndex, true, isSequenced, isExisting)
		if not completing and info.isAutoComplete then
			AddLine(block, "ClickComplete", QUEST_WATCH_CLICK_TO_COMPLETE, OBJECTIVE_DASH_STYLE_HIDE, Q.CompleteColor())
		end
		T.AddTimer(block, questID, true)
	elseif C_QuestLog.IsFailed(questID) then
		AddLine(block, "Failed", FAILED, OBJECTIVE_DASH_STYLE_HIDE, OBJECTIVE_TRACKER_COLOR["Failed"])
	else
		if Q.Readable(waypoint) and waypoint and WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL then
			AddLine(block, "Waypoint", WAYPOINT_OBJECTIVE_FORMAT_OPTIONAL:format(waypoint))
		end
		self:QCObjectives(block, questID, logIndex, false, isSequenced, isExisting)
		local required = T.RequiredMoney(questID, logIndex)
		if required > 0 then
			self:WatchMoney(true)
			local money = GetMoney()
			if required > money then
				AddLine(block, "Money", GetMoneyString(money) .. " / " .. GetMoneyString(required))
			end
		end
		T.AddTimer(block, questID)
	end
	HideUnusedBars(block)

	if hasItem then
		block.height = math.max(block.height, ITEM_SIZE)
	end
	-- A row with a party badge is at least as tall as the badge plus a gap, so badges never touch the one above or below.
	if members then
		block.height = math.max(block.height, Q.Party.MinRow())
	end
	-- Stretch short rows (a finished quest folded to its title) to hold the icon so neighbouring icons never overlap.
	if T.PoiShown() then
		block.height = math.max(block.height, T.PoiMinRow())
		block:SetPOIInfo(questID, isComplete, isSuperTracked)
	else
		block:SetPOIInfo()
	end
	if not self:LayoutBlock(block) then
		return false
	end
	Q.Party.Attach(block, members, partySize, badgeX)
	PlaceMarker(block, chipX, markerStyle)
	if spokenX then
		T.DressSpoken(block, spokenX)
	elseif block.qcSpoken then
		block.qcSpoken:Hide()
	end
	for _, line in pairs(block.usedLines) do
		line.qcDrawnState = line.state
	end
	T.RowDrawn(questID, measured)
	return true
end

function M:LayoutContents()
	self:WatchMoney(false)
	local db = Q.db
	local list = Collect(self.qcListVersion, self.qcAnew)
	self.qcCount, self.qcTotal = #list, #list
	-- Focus mode needs the focused quest to be in the list; otherwise nothing is folded.
	focusID = nil
	if T.FocusModeOn() then
		local superTracked = C_SuperTrack.GetSuperTrackedQuestID()
		for _, quest in ipairs(list) do
			if quest.id == superTracked then
				focusID = superTracked
				break
			end
		end
	end
	local groups, here = Group(list)
	-- Zone keys come from the whole list, so the zone tools (focus, expand all) see every zone while searching.
	local names = {}
	for _, group in ipairs(groups) do
		names[#names + 1] = group.name
	end
	T.zoneNames = names
	-- Collapse every zone but yours, also for zones that join the list later (a follow-up quest elsewhere). Turning it
	-- on fades the other zones first (T.ToggleFocus); folding mid-fade would cut that short, so it waits.
	if db.focusZone and db.grouping and not T.IsFolding() then
		for _, name in ipairs(names) do
			db.collapsed[name] = (name ~= here) or nil
		end
	end
	local searching = T.SearchActive()
	if searching then
		local kept, shown = {}, 0
		for _, group in ipairs(groups) do
			local zoneHit = group.label and db.searchZones and T.Matches(group.label)
			local quests = {}
			for _, quest in ipairs(group.quests) do
				if zoneHit or T.QuestMatches(quest) then
					quests[#quests + 1] = quest
				end
			end
			if #quests > 0 then
				kept[#kept + 1] = { name = group.name, label = group.label, quests = quests, total = #group.quests }
				shown = shown + #quests
			end
		end
		groups = kept
		self.qcCount = shown
	end
	-- Blizzard's module puts one fixed gap (fromBlockOffsetY) above every block. Setting it just before each block
	-- gives zone headings and quests their own gaps; GetBlock and LayoutBlock both read it at that moment. With a theme, a
	-- border or a background the headings are bands, which touch each other and the title, with room above and below the quests between them.
	local spacing = Q.Frame.ThemeArt() and Q.Frame.ThemeSpacing()
	self.fromHeaderOffsetY = -6
	if spacing then
		self.fromHeaderOffsetY = groups[1] and groups[1].name and 0 or -spacing.zone
	end
	local open = false -- the zone above shows its quests
	for _, group in ipairs(groups) do
		if group.name then
			self.fromBlockOffsetY = -(not spacing and Q.Get("zoneGap") or open and spacing.after or 0)
			local block = self:GetBlock("qczone:" .. group.name, ZONE_TEMPLATE)
			block.offsetX = ZONE_OFFSET_X
			self:AnchorBlock(block)
			T.StyleZone(block, group, group.name == here)
			if not self:LayoutBlock(block) then
				return
			end
		end
		if not (group.name and db.collapsed[group.name] and not searching) then
			self.fromBlockOffsetY = -(spacing and spacing.zone or Q.Get("questGap"))
			for _, quest in ipairs(group.quests) do
				if not self:QCQuest(quest, group.name ~= nil) then
					return
				end
				local gap = Q.Get("questGap")
				if spacing then -- a quest of one line leaves room for its icon and the next
					gap = math.max(spacing.quest, spacing.apart - self:GetExistingBlock(quest.id).height)
				end
				self.fromBlockOffsetY = -gap
			end
			open = true
		else
			for _, quest in ipairs(group.quests) do
				T.RowAway(quest.id)
			end
			open = false
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Public
------------------------------------------------------------------------------------------------------------------------
T._internal.LayoutContents = M.LayoutContents
T._internal.QCQuest = M.QCQuest
-- Where quest titles start. With quest icons off, the indent (indent) counts from the zone name, so 0 lines titles
-- up under it; without zones it counts from a small margin. With icons on, the icon comes first and the title follows
-- it: the indent (poiIndent, kept separately) is the space from the list's left edge to the icon.
function T.QuestOffset(grouped)
	if T.PoiShown() then
		return T.PoiRoom() + (tonumber(Q.Get("poiIndent")) or 0)
	end
	return (grouped and ZONE_OFFSET_X or UNGROUPED_OFFSET_X) + Q.Get("indent")
end

-- Redraws come in three sizes, and at most once a frame: the largest asked for. A whole list takes thousands of calls to
-- draw, and the game sends quest events by the dozen (opening the quest log, looting, every party member's kill), so an
-- event only ever asks for one of the first two.
local CHECK = 1 -- see whether anything the list shows has changed, and do nothing if not
local CHANGED = 2 -- lay the list out again, drawing only the quests that changed
local ALL = 3 -- draw every quest again
local queued -- the size of the redraw that is coming, if one is

function T.RunQueued()
	if queued then
		T.Update(queued)
	end
end

local function Queue(size)
	if not queued then
		C_Timer.After(0, T.RunQueued)
	end
	queued = math.max(queued or size, size)
end

-- A redraw is already queued.
function T.IsDirty()
	return queued ~= nil
end

-- For events that may mean nothing new.
function T.CheckQuests()
	Queue(CHECK)
end

-- For what changes the list itself: a quest coming or going, zones folding, a goal's animation finishing. `instant` skips
-- the glide for that redraw (settings changes, resizing).
function T.MarkChanged(instant)
	if instant == true then
		instantNext = true
	end
	Queue(CHANGED)
end

-- For what changes how quests are drawn, which T.CheckQuests doesn't look at: settings, sizes, searching.
function T.MarkDirty(instant)
	if instant == true then
		instantNext = true
	end
	Queue(ALL)
end

-- Redraws now; without a `size`, everything.
function T.Update(size)
	size = size or ALL
	queued = nil
	if not module then
		return
	end
	if not Q.Active() then
		if not (InCombatLockdown() and T.ItemsInUse()) then
			module:Hide()
			T.ReleaseItems()
		end
		Q.Frame.SetContent(0, 0)
		return
	end
	queued = size -- drawn along with a change that was still to come, not instead of it
	if Q.ApplyOwed() then
		return
	end
	queued = nil
	local changed, readable = T.SignatureChanged()
	if size == CHECK and readable and not changed then
		Q.Party.RefreshTooltip()
		return
	end
	if not module:CanUpdate() then
		T.waitingForCombat = math.max(T.waitingForCombat or size, size)
		T.DimItems(true)
		return
	end
	if size == ALL or not readable then
		T.RowsStart()
	end
	container.isCollapsed = Q.db.minimized and true or false
	module.lineSpacing = Q.Get("spacing")
	local instant = instantNext
	instantNext = false
	local before = not instant and not Q.db.minimized and Motion.On() and T.Snapshot() or nil
	T.HoldGlide()
	module.qcListVersion, module.qcAnew = readable and T.ListVersion() or nil, size == ALL
	module:Update(100000, false)
	module.qcListVersion = nil
	T.ApplySearchMarks()
	local count = module.qcCount or 0
	-- A search with no matches shows a single "No quests match" line instead of an empty list.
	local height = Q.Frame.ShowNoMatch(T.SearchActive() and count == 0, module:GetContentsHeight())
	-- The frame hides only when no quests are tracked at all, never because a search matched nothing.
	local total = module.qcTotal or count
	Q.Frame.SetContent(height, total, T.EndsFolded(), instant)
	T.LayoutTheme()
	local row = module.firstBlock
	while row do
		T.FitHover(row)
		row = row.nextBlock
	end
	Q.Frame.SetSearchCount(count, total)
	Q.Frame.UpdateZoneTools()
	T.RestoreFaded()
	T.PlaceItems() -- by where the rows end up, so before they start gliding there
	T.Glide(before)
	if T.HighlightActive() then
		T.ApplyHighlight()
	end
	Q.Party.RefreshTooltip()
	T.TakeSignature(readable)
end

-- A fight is starting, and nothing is locked yet: what is still moving goes to its place, since the rows can't be moved
-- in combat with an item button on screen, and quests half faded out would stay unseen until it is over.
function T.OnCombatStarting()
	T.FinishFold()
	T.RunQueued() -- the fade may have ended just now, its layout still to come
	T.FinishGlide()
end

function T.OnCombatEnded()
	T.ApplyNativeVisibility()
	T.WatchLateGoals()
	if T.waitingForCombat then
		Queue(T.waitingForCombat)
		T.waitingForCombat = nil
		T.DimItems(false)
	else
		-- What changed in combat is drawn already; only the item buttons had to wait.
		T.PlaceItems()
		T.CheckQuests()
	end
end

-- Blizzard's tracker is hidden only through the secure state driver, never with addon Show/Hide calls, which would
-- taint the managed-frame layout. In combat the driver cannot change, so a native Show is muted with alpha instead.
local nativeDriver = false
local nativeHooked = false
local function WantNativeHidden()
	return Q.Active() and Q.db.hideBlizzard
end

function T.ApplyNativeVisibility()
	local frame = ObjectiveTrackerFrame
	if not frame then
		return
	end
	if not nativeHooked then
		nativeHooked = true
		frame:HookScript("OnShow", function(self)
			if WantNativeHidden() then
				self:SetAlpha(0)
			end
		end)
	end
	if InCombatLockdown() then
		if WantNativeHidden() then
			frame:SetAlpha(0)
		end
		return
	end
	if WantNativeHidden() then
		frame:SetAlpha(0)
		if not nativeDriver then
			RegisterStateDriver(frame, "visibility", "hide")
			nativeDriver = true
		end
	elseif nativeDriver then
		RegisterStateDriver(frame, "visibility", "show")
		UnregisterStateDriver(frame, "visibility")
		nativeDriver = false
		frame:SetAlpha(1)
	end
end

function T.Create(parent)
	container = parent
	T.container = container
	container.isCollapsed = false
	function container:IsCollapsed()
		return self.isCollapsed
	end
	function container:ForceExpand()
		if Q.db.minimized then
			Q.Frame.SetMinimized(false)
		end
	end
	function container:MarkDirty()
		T.MarkChanged()
	end

	module = CreateFrame("Frame", "CleanQuestTrackerQuests", parent, "ObjectiveTrackerModuleTemplate")
	Mixin(module, QuestObjectiveTrackerMixin, M)
	module.events = {
		"QUEST_LOG_UPDATE",
		"QUEST_WATCH_LIST_CHANGED",
		"QUEST_AUTOCOMPLETE",
		"QUEST_TURNED_IN",
		"QUEST_POI_UPDATE",
		"SUPER_TRACKING_CHANGED",
		"PLAYER_LEVEL_UP",
		"PLAYER_MONEY",
	}
	module.headerHeight = 0
	module.fromHeaderOffsetY = -6
	module.blockOffsetX = ZONE_OFFSET_X -- only a fallback: every block sets its own offset
	-- Makes Blizzard's POI block show its button without asking ObjectiveTrackerManager:CanShowPOIs, which would
	-- write this module into the manager's shared state.
	module.showWorldQuests = true
	module.Header:Hide()
	module.ContentsFrame:ClearAllPoints()
	module.ContentsFrame:SetPoint("TOPLEFT")
	module.ContentsFrame:SetPoint("BOTTOMRIGHT")
	module:SetContainer(parent)
	-- Extra quest-log events beyond Blizzard's list, so accepting, abandoning, finishing and objective progress always
	-- redraw. Registered one by one with pcall, since not every client has every event.
	for _, event in ipairs({ "QUEST_REMOVED", "QUEST_ACCEPTED", "QUEST_LOG_CRITERIA_UPDATE", "SUPER_TRACKING_PATH_UPDATED" }) do
		pcall(module.RegisterEvent, module, event)
	end
	pcall(module.RegisterUnitEvent, module, "UNIT_QUEST_LOG_CHANGED", "player")
	module:SetPoint("TOPRIGHT", parent, "TOPRIGHT")
	T.module = module
	T.StartWatching()
end
