-- Clean Quest Tracker: zone heading rows (arrow, name, quest count and the line under it), which zone you're in, and
-- the zone tools: folding a zone, focus on the current zone, and expand or collapse all. The list (Tracker.lua) lays
-- out a heading row for each zone with T.StyleZone and sorts your zone first with T.CurrentZone.

local _, Q = ...
local T = Q.Tracker

local Motion = Q.Motion
local HasAtlas = Q.HasAtlas
local ZONE_OFFSET_X = T.ZONE_OFFSET_X
local ZONE_TEMPLATE = T.ZONE_TEMPLATE
local ZONE_COUNT_WIDTH = 24
local COUNT_FONT = "GameFontDisableSmall"
local RULE_ALPHA = 0.35 -- the line under a zone heading, in the zone colour
-- A theme's line: a picture (its own colours) reaching from just left of the zone arrow to the list's right edge, its
-- line 3.5 units below the name. Fainter under a zone you're not in.
local THEME_RULE = { file = "Interface\\AddOns\\CleanQuestTracker\\Media\\MoonZoneLine", height = 7, shade = 0.55 }
T.RULE_ALPHA, T.THEME_RULE = RULE_ALPHA, THEME_RULE -- also for the theme cards (Options.lua)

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
	if rule.SetSnapToPixelGrid then
		rule:SetSnapToPixelGrid(true)
		rule:SetTexelSnappingBias(0)
	end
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
	local text, edge = block.HeaderText, Q.TextEdge()
	text:SetTextColor(color.r, color.g, color.b)
	if Q.db.boldZones and not Q.Look() and edge ~= "OUTLINE" then
		Q.Shadow(text, "bold", color)
	else
		Q.Shadow(text, edge == "SHADOW" and "deep" or nil)
	end
	-- The arrow is the game's gold art: a theme greys it before tinting it, and lights every zone's alike.
	local look = Q.Look()
	local arrow = look and Q.Color("colorZone") or color
	block.qcChevron:SetDesaturated(look ~= nil)
	block.qcChevron:SetVertexColor(arrow.r, arrow.g, arrow.b)
end

local function ThemeRule(block)
	local rule = block.qcRule
	block.qcThemeRule = true
	rule:SetTexture(THEME_RULE.file)
	rule:SetVertexColor(1, 1, 1, block.qcHere and 1 or THEME_RULE.shade)
	rule:SetHeight(THEME_RULE.height)
	rule:ClearAllPoints()
	rule:SetPoint("TOPLEFT", block.HeaderText, "BOTTOMLEFT", -ZONE_OFFSET_X + 2.6, 0.5)
	rule:SetPoint("RIGHT", block, "RIGHT", 1, 0)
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
	Q.ZoneFont(block.HeaderText, math.max(db.zoneSize, db.fontSize + 1), Q.TextEdge())
	local height = block.HeaderText:GetHeight()
	T.RowDrawn(block.id, height > 0)
	local zoneColor = T.ZoneColor(block)
	local color = block.isHighlighted and zoneColor.reverse or zoneColor
	block.qcRule:SetColorTexture(zoneColor.r, zoneColor.g, zoneColor.b, RULE_ALPHA)
	if block.qcThemeRule then -- a theme's picture was here
		block.qcThemeRule = nil
		block.qcRule:SetVertexColor(1, 1, 1, 1)
	end
	block.height = height + 7

	block.qcChevron:ClearAllPoints()
	block.qcChevron:SetPoint("RIGHT", block.HeaderText, "LEFT", -4, 0)
	SetChevron(block, folded, block.qcChevronZone == group.name)
	block.qcChevronZone = group.name
	T.PaintZone(block, color)

	Q.PaintEdge(block.qcCount, COUNT_FONT)
	block.qcCount:ClearAllPoints()
	block.qcCount:SetPoint("RIGHT", block, "TOPRIGHT", -2, -(height / 2))
	if searching and group.total then
		block.qcCount:SetFormattedText("%d/%d", #group.quests, group.total)
	else
		block.qcCount:SetText(#group.quests)
	end
	local countColor = Q.Color("colorCount")
	block.qcCount:SetTextColor(countColor.r, countColor.g, countColor.b)

	-- One unit, rounded up to whole screen pixels: a part pixel would draw some lines thinner than others, depending on
	-- where each row lands. The small allowance keeps a scale that is a hair over a whole pixel from adding another.
	local perUnit = T.PixelsPerUnit(block)
	block.qcRule:SetHeight(math.max(1, math.ceil(perUnit - 0.01)) / perUnit)
	block.qcRule:ClearAllPoints()
	block.qcRule:SetPoint("TOPLEFT", block.HeaderText, "BOTTOMLEFT", -ZONE_OFFSET_X + 4, -4)
	block.qcRule:SetPoint("RIGHT", block, "RIGHT")
	if Q.Look() then
		ThemeRule(block)
	end
	block.qcRule:Show()
end

------------------------------------------------------------------------------------------------------------------------
-- Where you are
------------------------------------------------------------------------------------------------------------------------
-- The names your current place goes by, best first: the zone the game reports, the zone-level map you're on (a cave,
-- mine or building can report its own name while its map still sits in Westfall), and the zone text. They are read on
-- zone events only, so a redraw for any other reason (a quest completing, an objective ticking) never re-sorts zones.
local places = {}

local function ZoneText(get)
	if get then
		local ok, value = pcall(get)
		return ok and Q.ReadText(value)
	end
end

-- The name of the zone-level map you're on, climbing out of dungeon, building and sub-area maps.
local function ZoneMapName()
	if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo) then
		return nil
	end
	local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
	local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
	for _ = 1, 8 do
		if not ok or not Q.Readable(mapID) or not mapID then
			return nil
		end
		local info
		ok, info = pcall(C_Map.GetMapInfo, mapID)
		if not ok or not Q.Readable(info) or not info or not Q.Readable(info.mapType) or not info.mapType then
			return nil
		end
		if info.mapType == zoneType then
			return Q.ReadText(info.name)
		elseif info.mapType < zoneType then
			return nil -- climbed past the zone to a continent
		end
		mapID = info.parentMapID
	end
	return nil
end

-- Reads where you are again. Returns true when any of the names changed. During a loading screen the game has no zone
-- yet; the last place is kept.
function T.ReadWhere()
	local real = ZoneText(GetRealZoneText)
	if not real then
		return false
	end
	local fresh = { real }
	for _, extra in ipairs({ ZoneMapName() or false, ZoneText(GetZoneText) or false }) do
		if extra and extra ~= real then
			fresh[#fresh + 1] = extra
		end
	end
	local changed = #fresh ~= #places
	for index, name in ipairs(fresh) do
		changed = changed or places[index] ~= name
	end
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
	if T.IsFolding() then
		return
	end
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

-- Leave enough room for a translated action in a narrow popup.
function T.WatchLimitLabel(label)
	if Q.locale and Q.locale ~= "enUS" then
		return ("%s (%d/%d)"):format(label, T.MAX_WATCHES, T.MAX_WATCHES)
	end
	return ("%s (%d already tracked)"):format(label, T.MAX_WATCHES)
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

local function CanUntrack()
	return not (QuestUtil and QuestUtil.CanRemoveQuestWatch) or QuestUtil.CanRemoveQuestWatch()
end

function T.UntrackZone(name)
	if not CanUntrack() then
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
	local untrack = #tracked > 0 and CanUntrack()
	if #untracked == 0 and not untrack then
		return
	end
	Q.Frame.OpenMenu(block, function(_, root)
		root:CreateTitle(Q.ZoneLabel(zone))
		if #untracked > 0 then
			-- As in the quest menu: at the game's maximum the entry says so and is greyed out.
			local full = C_QuestLog.GetNumQuestWatches() >= T.MAX_WATCHES
			local label = Q.Text("QUEST_LOG_TRACK_ALL", "Track zone")
			if full then
				label = T.WatchLimitLabel(label)
			end
			local track = root:CreateButton(label, function()
				T.TrackZone(zone)
			end)
			if full and track and track.SetEnabled then
				track:SetEnabled(false)
			end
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
	if T.IsFolding() then
		return db.focusZone
	end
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
	if T.IsFolding() then
		return
	end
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
	if minor and not changed then
		return
	end
	if Q.db.focusZone and Q.db.grouping then
		T.FocusCurrentZone()
	else
		T.MarkChanged()
	end
end
