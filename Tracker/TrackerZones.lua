-- Clean Quest Tracker: zone heading rows (arrow, name, quest count and the line under it), which zone you're in, and
-- the zone tools: folding a zone, focus on the current zone, and expand or collapse all. The list (Tracker.lua) lays
-- out a heading row for each zone with T.StyleZone and sorts your zone first with T.CurrentZone. With a theme, a border or a background a heading is a band
-- with its words in the middle; what is behind them and the line under them is drawn by UI/FrameTheme.lua.

local _, Q = ...
local T = Q.Tracker

local Motion = Q.Motion
local HasAtlas = Q.HasAtlas
local ZONE_OFFSET_X = T.ZONE_OFFSET_X
local ZONE_TEMPLATE = T.ZONE_TEMPLATE
local ZONE_COUNT_WIDTH = 24
local COUNT_FONT = "GameFontDisableSmall"
local RULE_ALPHA = 0.35 -- the line under a zone heading, in the zone colour
local ARROW_LIFT = 1.25 -- how much lighter a theme's arrows are than their colour, at most
T.RULE_ALPHA = RULE_ALPHA -- also for the settings window's tracker (OptionsSample.lua)

------------------------------------------------------------------------------------------------------------------------
-- Zone heading rows
------------------------------------------------------------------------------------------------------------------------
local CHEVRON_OPEN, CHEVRON_FOLDED = -math.pi / 2, 0

-- Points the zone arrow right (folded) or down (open), turning it when `animate` is set and it already had a direction.
local function SetChevron(block, folded, animate)
	local target = folded and CHEVRON_FOLDED or CHEVRON_OPEN
	if block.qcChevronTarget == target then
		return
	end
	local from = block.qcChevronTarget
	block.qcChevronTarget = target
	local chevron = block.qcChevron
	local duration = (animate and from) and Motion.Duration() or 0
	Motion.Tween(chevron, from or target, target, duration, function(angle)
		chevron:SetRotation(angle)
	end)
end

local function ZoneParts(block)
	if block.qcRule then
		return
	end
	local chevron = block:CreateTexture(nil, "ARTWORK")
	if HasAtlas("common-dropdown-icon-next") then
		chevron:SetAtlas("common-dropdown-icon-next")
	else
		chevron:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	end
	chevron:SetSize(10, 10)
	block.qcChevron = chevron

	local count = block:CreateFontString(nil, "ARTWORK", COUNT_FONT)
	count:SetJustifyH("RIGHT")
	block.qcCount = count

	local rule = block:CreateTexture(nil, "BACKGROUND")
	Q.Paint.Crisp(rule)
	block.qcRule = rule

	-- The whole row toggles, not just the words.
	local button = block.HeaderButton
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", block, "TOPLEFT", -ZONE_OFFSET_X, 0)
	button:SetPoint("BOTTOMRIGHT", block, "BOTTOMRIGHT")
end

-- A zone heading's colour. A theme lights the zone you're in and leaves the others in shade.
function T.ZoneColor(block)
	return Q.Color(Q.Look() and not block.qcHere and "zoneShade" or "colorZone")
end

-- Colours a zone heading and its arrow. Bold zone headings use a shadow in the text's own colour, shifted one pixel
-- across, which thickens the letters; the game font has no bold. Under an outline it would only show as a coloured rim,
-- so there it waits. Without bold, the heading keeps the dark shadow of the text's edge.
function T.PaintZone(block, color)
	local text, edge = block.HeaderText, Q.TextEdge("zoneEdge")
	text:SetTextColor(color.r, color.g, color.b)
	if Q.Get("boldZones") and edge ~= "OUTLINE" then
		Q.Shadow(text, "bold", color)
	else
		Q.Shadow(text, edge == "SHADOW" and "deep" or nil)
	end
	-- The arrow is the game's gold art: a theme greys it before tinting it, and has every zone's alike.
	local look = Q.Look()
	local arrow = look and Q.Color("zoneShade") or color
	-- Greyed it is darker than the tint is meant to be, so that is as light as the client takes it.
	local lift = look and math.min(ARROW_LIFT, 1 / math.max(arrow.r, arrow.g, arrow.b, 0.01)) or 1
	block.qcChevron:SetDesaturated(look ~= nil)
	block.qcChevron:SetVertexColor(arrow.r * lift, arrow.g * lift, arrow.b * lift)
end

-- While searching, every zone in the list is open (it has matches) and its count reads matches/total. `here`: it is the
-- zone you're in.
function T.StyleZone(block, group, here)
	local db = Q.db
	local searching = T.SearchActive()
	local folded = (db.collapsed[group.name] and not searching) and true or false
	ZoneParts(block)
	block.qcZone, block.qcHere = group.name, here
	-- "3/12" is wider than a plain count.
	block:AdjustRightEdgeOffset(-ZONE_COUNT_WIDTH - (searching and 16 or 0))
	block:SetHeader(db.searchZones and T.MarkSearch(group.label) or group.label)
	-- Changing scripts can switch the font and reset its height. Size the new text, then measure it.
	Q.ZoneFont(block.HeaderText, math.max(Q.Get("zoneSize"), Q.Get("fontSize") + 1), Q.TextEdge("zoneEdge"))
	local height = block.HeaderText:GetHeight()
	T.RowDrawn(block.id, height > 0)
	local zoneColor = T.ZoneColor(block)
	local color = block.isHighlighted and zoneColor.reverse or zoneColor
	local banded = Q.Frame.ThemeArt() ~= nil -- on a band of its own (UI/FrameTheme.lua), which has the lines
	local middle = height / 2 -- of the words, down from the row's top
	block.height = height + 7
	if banded then
		block.height = math.max(height, Q.Frame.ThemeSpacing().band)
		middle = block.height / 2
	end
	block.HeaderText:SetPoint("TOPLEFT", 0, height / 2 - middle)

	block.qcChevron:ClearAllPoints()
	block.qcChevron:SetPoint("RIGHT", block.HeaderText, "LEFT", -4, 0)
	SetChevron(block, folded, block.qcChevronZone == group.name)
	block.qcChevronZone = group.name
	T.PaintZone(block, color)

	Q.PaintEdge(block.qcCount, COUNT_FONT, "zoneEdge")
	block.qcCount:ClearAllPoints()
	block.qcCount:SetPoint("RIGHT", block, "TOPRIGHT", -2, -middle)
	if searching and group.total then
		block.qcCount:SetFormattedText("%d/%d", #group.quests, group.total)
	else
		block.qcCount:SetText(#group.quests)
	end
	local countColor = Q.Color("colorCount")
	block.qcCount:SetTextColor(countColor.r, countColor.g, countColor.b)

	-- One unit, rounded up to whole screen pixels: a part pixel would draw some lines thinner than others, depending on
	-- where each row lands. The small allowance keeps a scale that is a hair over a whole pixel from adding another.
	block.qcRule:SetShown(not banded)
	if banded then
		return
	end
	local perUnit = T.PixelsPerUnit(block)
	block.qcRule:SetColorTexture(zoneColor.r, zoneColor.g, zoneColor.b, RULE_ALPHA)
	block.qcRule:SetHeight(math.max(1, math.ceil(perUnit - 0.01)) / perUnit)
	block.qcRule:ClearAllPoints()
	block.qcRule:SetPoint("TOPLEFT", block.HeaderText, "BOTTOMLEFT", -ZONE_OFFSET_X + 4, -4)
	block.qcRule:SetPoint("RIGHT", block, "RIGHT")
end

-- Whether the list ends with a zone's heading, and not with quests.
function T.EndsFolded()
	local row, last = T.module.firstBlock, nil
	while row do
		last, row = row, row.nextBlock
	end
	return last ~= nil and last.template == ZONE_TEMPLATE
end

-- What is behind the list, for the rows as they were just laid out: bands and lines (UI/FrameTheme.lua), or where the headings only have
-- their own rule the zones' maps on that (UI/FrameLineMap.lua).
function T.LayoutTheme()
	if not T.module then -- the settings can ask for it while the tracker is off
		return
	end
	local banded, plain = Q.Frame.ThemeArt() ~= nil, Q.Frame.HasPlainList()
	if not plain then
		Q.Frame.LayoutLineMaps()
	end
	if not (banded or plain) then
		return
	end
	local zones, last, focused = {}, nil, nil
	local target = C_SuperTrack.GetSuperTrackedQuestID()
	local row = T.module.firstBlock
	while row do
		if row.template == ZONE_TEMPLATE then
			zones[#zones + 1] = { row = row, rule = row.qcRule, name = row.qcZone, here = row.qcHere }
		else
			if not zones[1] then -- a list that isn't grouped by zone
				zones[1] = { top = row, gap = Q.Frame.ThemeSpacing().zone }
			end
			zones[#zones].open = true
			if Q.Readable(target) and row.id == target then
				focused = row
			end
		end
		last, row = row, row.nextBlock
	end
	-- Which quest that is: 0 for none, nil when the client won't say.
	local quest = Q.Readable(target) and target or type(target) == "nil" and 0 or nil
	local Lay = banded and Q.Frame.LayoutThemeList or Q.Frame.LayoutLineMaps
	Lay(zones, last, focused, quest)
end

------------------------------------------------------------------------------------------------------------------------
-- Where you are
------------------------------------------------------------------------------------------------------------------------
-- The names your current place goes by, best first: the dungeon, raid or battleground you're in, the zone the game reports,
-- the zone-level map you're on (a cave, mine or building can report its own name while its map still sits in Westfall), and
-- the zone text. They are read on zone events only, so a redraw for any other reason (a quest completing, an objective
-- ticking) never re-sorts zones.
local places = {}

local function ZoneText(get)
	local ok, value = pcall(get)
	return ok and Q.ReadText(value) or false
end

-- The zone-level map that the map `mapID` is or is in, climbing out of dungeon, building and sub-area maps: its ID and its name.
function T.ZoneMap(mapID)
	local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
	for _ = 1, 8 do
		if not Q.Readable(mapID) or not mapID then
			return nil
		end
		local ok, info = pcall(C_Map.GetMapInfo, mapID)
		if not ok or not Q.Readable(info) or not info or not Q.Readable(info.mapType) or not info.mapType then
			return nil
		end
		if info.mapType == zoneType then
			return mapID, Q.ReadText(info.name)
		elseif info.mapType < zoneType then
			return nil -- climbed past the zone to a continent
		end
		mapID = info.parentMapID
	end
	return nil
end

-- That of the map you're on.
local function YourMap()
	local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	if ok then
		return T.ZoneMap(mapID)
	end
end

-- Instances that the quest log spells otherwise, in at least one language: their map's ID and the log's area.
local INSTANCE_AREAS = {
	[34] = 717, [36] = 1581, [43] = 718, [47] = 491, [109] = 1477, [129] = 722, [189] = 796, [249] = 2159, [469] = 2677,
	[529] = 3358, [531] = 3428, [2789] = 15531, [2804] = 15825, [2806] = 16362, [2807] = 15828, [2817] = 15938,
	[2856] = 16236, [2999] = 16611,
}

-- The instance you're in: its zone key, for those above, and its name. All of it has these; the zone's name follows the ground
-- you stand on (docs/agents/quirks.md).
local function YourInstance()
	local ok, name, kind, _, _, _, _, _, id = pcall(GetInstanceInfo)
	if not ok or not Q.Readable(kind) or not kind or kind == "none" then
		return false, false
	end
	local area = Q.Readable(id) and id and INSTANCE_AREAS[id]
	return area and "zone:" .. area or false, Q.ReadText(name) or false
end

-- Reads where you are again. Returns true when any of the names changed, or the map that quests from other zones are looked for on. During a loading screen the game has no zone
-- yet; the last place is kept.
function T.ReadWhere()
	local real = ZoneText(GetRealZoneText)
	local key, instance = YourInstance()
	if not (real or key or instance) then
		return false
	end
	local mapID, mapName = YourMap()
	local moved = T.SetHere(mapID, mapName)
	local fresh, known = {}, {}
	for _, name in ipairs({ key, instance, real, mapName or false, ZoneText(GetZoneText) }) do
		if name and not known[name] then
			known[name] = true
			fresh[#fresh + 1] = name
		end
	end
	local changed = moved or table.concat(fresh, "|") ~= table.concat(places, "|")
	places = fresh
	return changed
end

-- The zone heading you're in: the first of your place's names that is a zone in `names` (default: the zones listed in
-- the last layout), or nil when none of your quests are in this zone.
function T.CurrentZone(names)
	if not places[1] then
		T.ReadWhere()
	end
	for _, place in ipairs(places) do
		local key = Q.ZoneKey(place)
		for _, name in ipairs(names or T.zoneNames or {}) do
			if name == place or name == key then
				return name
			end
		end
	end
	return nil
end

------------------------------------------------------------------------------------------------------------------------
-- Zone tools: fold one zone, focus the current zone, expand or collapse all
------------------------------------------------------------------------------------------------------------------------
local function TurnZoneArrow(name, folded)
	-- While searching every listed zone stays open, so the arrow would only swing and swing back.
	if T.SearchActive() then
		return
	end
	local block = T.module and T.module:GetExistingBlock("qczone:" .. name, ZONE_TEMPLATE)
	if block and block.qcChevron then
		SetChevron(block, folded, true)
	end
end

-- Folding a zone by hand ends focus mode, so the list doesn't undo the player's choice on the next zone change.
-- Folding fades the zone's quests out first; the rows below then glide up in the layout that follows.
function T.ToggleZone(name)
	T.FinishFold()
	local closing = not Q.db.collapsed[name]
	TurnZoneArrow(name, closing)
	local function Apply()
		Q.db.collapsed[name] = closing or nil
		Q.db.focusZone = false
		Q.db.collapsedBeforeFocus = nil
		T.MarkChanged()
		Q.Frame.UpdateHeader()
	end
	if closing then
		T.FadeOutThen({ [name] = true }, Apply)
	else
		Apply()
	end
end

-- A menu's entry that tracks something. The game refuses silently once it tracks its maximum, so then the entry says so and is greyed out.
function T.TrackEntry(root, label, act)
	local full = C_QuestLog.GetNumQuestWatches() >= T.MAX_WATCHES
	if full then -- a translated one leaves less room in a narrow popup
		label = (Q.locale and Q.locale ~= "enUS" and "%s (%d/%d)" or "%s (%d already tracked)"):format(label, T.MAX_WATCHES, T.MAX_WATCHES)
	end
	local track = root:CreateButton(label, act)
	if full and track and track.SetEnabled then
		track:SetEnabled(false)
	end
end

-- WoW puts new watches first. Take the first quests that fit and add them backwards for quest log order.
-- Both watch APIs return whether the quest changed. Report that count when only part of the zone changed.
function T.TrackZone(name)
	local _, untracked = T.ZoneQuests(name)
	local room = T.MAX_WATCHES - C_QuestLog.GetNumQuestWatches()
	local added = 0
	for index = math.min(room, #untracked), 1, -1 do
		if C_QuestLog.AddQuestWatch(untracked[index]) then
			added = added + 1
		end
	end
	if added < #untracked then
		local label = Q.ZoneLabel(name)
		local action = Q.Text("QUEST_LOG_TRACK_ALL")
		local message = action and ("%s · %s · %d/%d"):format(label, action, added, #untracked)
			or ("Tracked %d of %d quests in %s."):format(added, #untracked, label)
		if C_QuestLog.GetNumQuestWatches() >= T.MAX_WATCHES then
			message = message .. " " .. Q.Text("OBJECTIVES_WATCH_TOO_MANY", ("The game tracks %d quests at most."):format(T.MAX_WATCHES))
		end
		Q.Print(message)
	end
	return added
end

function T.CanUntrack()
	return not (QuestUtil and QuestUtil.CanRemoveQuestWatch) or QuestUtil.CanRemoveQuestWatch()
end

function T.UntrackZone(name)
	if not T.CanUntrack() then
		return 0
	end
	local tracked = T.ZoneQuests(name)
	local removed = 0
	for _, questID in ipairs(tracked) do
		if C_QuestLog.RemoveQuestWatch(questID) then
			removed = removed + 1
		end
	end
	if removed < #tracked then
		local label = Q.ZoneLabel(name)
		local action = Q.Text("QUEST_LOG_UNTRACK_ALL")
		Q.Print(action and ("%s · %s · %d/%d"):format(label, action, removed, #tracked)
			or ("Untracked %d of %d quests in %s."):format(removed, #tracked, label))
	end
	return removed
end

-- Right-click a zone heading: track or untrack all its quests. Each entry shows only when it has quests to change.
function T.OpenZoneMenu(block)
	local zone = block.qcZone
	local tracked, untracked = T.ZoneQuests(zone)
	local untrack = #tracked > 0 and T.CanUntrack()
	if #untracked == 0 and not untrack then
		return
	end
	Q.Frame.OpenMenu(block, function(_, root)
		root:CreateTitle(Q.ZoneLabel(zone))
		if #untracked > 0 then
			T.TrackEntry(root, Q.Text("QUEST_LOG_TRACK_ALL", "Track zone"), function()
				T.TrackZone(zone)
			end)
		end
		if untrack then
			root:CreateButton(Q.Text("QUEST_LOG_UNTRACK_ALL", "Untrack zone"), function()
				T.UntrackZone(zone)
			end)
		end
	end)
end

-- Folds every zone group except the one you're in, and keeps doing so as you travel: the list does the folding on each
-- redraw while focus is on (Tracker.lua, M:LayoutContents). Returns whether your zone has a heading.
function T.FocusCurrentZone()
	Q.db.focusZone = true
	T.MarkChanged()
	return T.CurrentZone() ~= nil
end

-- The pin button: on, remember how the zones were folded and keep only the current zone open; off, put them back.
function T.ToggleFocus()
	local db = Q.db
	T.FinishFold()
	if db.focusZone then
		db.focusZone = false
		wipe(db.collapsed)
		for name, folded in pairs(db.collapsedBeforeFocus or {}) do
			db.collapsed[name] = folded
		end
		db.collapsedBeforeFocus = nil
		T.MarkChanged()
		return false
	end
	local saved = {}
	for name, folded in pairs(db.collapsed) do
		saved[name] = folded
	end
	db.collapsedBeforeFocus = saved
	-- The pin lights up straight away; the other zones fade, then fold.
	local here = T.CurrentZone()
	local closing = {}
	for _, name in ipairs(T.zoneNames or {}) do
		if name ~= here and not db.collapsed[name] then
			closing[name] = true
			TurnZoneArrow(name, true)
		end
	end
	db.focusZone = true
	T.FadeOutThen(closing, T.FocusCurrentZone)
	return true
end

-- True when every zone in the list is open.
function T.AllExpanded()
	for _, name in ipairs(T.zoneNames or {}) do
		if Q.db.collapsed[name] then
			return false
		end
	end
	return true
end

-- The arrows button: opens every zone, or folds them all when they're all open already. Either way it ends focus mode.
function T.ToggleAll()
	local db = Q.db
	T.FinishFold()
	db.focusZone = false
	db.collapsedBeforeFocus = nil
	if not T.AllExpanded() then
		wipe(db.collapsed)
		T.MarkChanged()
		return
	end
	local closing = {}
	for _, name in ipairs(T.zoneNames or {}) do
		closing[name] = true
		TurnZoneArrow(name, true)
	end
	T.FadeOutThen(closing, function()
		for name in pairs(closing) do
			db.collapsed[name] = true
		end
		T.MarkChanged()
		Q.Frame.UpdateHeader()
	end)
end

-- A new zone (or, with `minor`, a new sub-area) re-reads where you are. A sub-area that leaves every name the same
-- changes nothing, so walking around a zone doesn't redraw the list.
function T.OnZoneChanged(minor)
	local changed = T.ReadWhere()
	if Q.db.alsoHere and not minor then -- the map can follow a moment after the zone's name
		Q.Debounce("where-late", 1, function()
			T.OnZoneChanged(true)
		end)
	end
	if minor and not changed then
		return
	end
	if Q.db.focusZone and Q.db.grouping then
		T.FocusCurrentZone()
	else
		T.MarkChanged()
	end
end
