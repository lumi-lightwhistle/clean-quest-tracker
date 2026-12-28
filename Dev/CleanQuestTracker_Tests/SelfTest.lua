-- Clean Quest Tracker's in-game self-test: /cqttest. For developers; never packaged (.github/pkgmeta.yml ignores Dev).
--
-- Checks what needs the real client and the real quest list: zones as drawn, the game briefly untracking and
-- re-tracking a quest (as it does when one completes), focus mode, difficulty sorting and zone actions. The tests in
-- tests/ cover pure logic offline. This needs at least two tracked quests in one zone (and a second zone for the focus checks),
-- zones turned on, out of combat. It takes about 30 seconds.
--
-- It changes the watch list, grouping, folds, focus mode, Show untracked quests and sorting while it runs, then restores the
-- watch list (in its order), folds, focus state, settings and this character's saved quest order afterwards: also
-- when a check errors or combat starts, and after a /reload or logout mid-run (what to put back is saved in
-- CleanQuestTrackerTestsDB until the run finishes). It only replaces functions on Clean Quest Tracker's own table,
-- never a game global, so it can't taint Blizzard's code.

local Q = CleanQuestTracker
local T = Q and Q.Tracker
local I = T and T._internal
local ZoneLabel = Q and Q.ZoneLabel or tostring

------------------------------------------------------------------------------------------------------------------------
-- Results
------------------------------------------------------------------------------------------------------------------------
local results = { pass = 0, fail = 0 }

local function Say(message)
	print("|cff80c0ffCQT self-test:|r " .. message)
end

local function Check(name, ok, detail)
	if ok then
		results.pass = results.pass + 1
	else
		results.fail = results.fail + 1
		Say("|cffff4040FAIL|r " .. name .. (detail ~= nil and (" :: " .. tostring(detail)) or ""))
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The watch list and what is drawn
------------------------------------------------------------------------------------------------------------------------
local function WatchList()
	local out = {}
	for index = 1, C_QuestLog.GetNumQuestWatches() do
		out[#out + 1] = C_QuestLog.GetQuestIDForQuestWatchIndex(index)
	end
	return out
end

local watchTypes = {}
local function WatchSet()
	local set = {}
	for _, id in ipairs(WatchList()) do
		set[id] = true
	end
	return set
end

local function Watch(questID)
	if watchTypes[questID] ~= nil then
		C_QuestLog.AddQuestWatch(questID, watchTypes[questID])
	else
		C_QuestLog.AddQuestWatch(questID)
	end
end

local function Unwatch(questID)
	C_QuestLog.RemoveQuestWatch(questID)
end

-- Each call on its own, so one quest that can't be (un)tracked any more (handed in mid-run) doesn't stop the rest.
local function UnwatchAll()
	for _, questID in ipairs(WatchList()) do
		pcall(Unwatch, questID)
	end
end

-- This client puts a newly tracked quest first, so re-adding from last to first gives back the same order.
local function WatchInOrder(list)
	for index = #list, 1, -1 do
		pcall(Watch, list[index])
	end
end

-- Zone keys and quest IDs as drawn, top to bottom. Show labels in chat but check identity by key.
local function DrawnRows()
	local rows = {}
	T.module:EnumerateActiveBlocks(function(block)
		if block:IsVisible() and block:GetTop() and not block.cached then
			rows[#rows + 1] = { top = block:GetTop(), zone = block.qcZone, id = block.id }
		end
	end)
	table.sort(rows, function(a, b)
		return a.top > b.top
	end)
	return rows
end

local function Drawn()
	local out = {}
	for _, row in ipairs(DrawnRows()) do
		out[#out + 1] = row.zone and ("Z:" .. row.zone) or tostring(row.id)
	end
	return table.concat(out, ",")
end

local function ZonesDrawn()
	local out, first = {}, nil
	for _, row in ipairs(DrawnRows()) do
		if row.zone then
			first = first or row.zone
			out[#out + 1] = ZoneLabel(row.zone)
		end
	end
	return table.concat(out, ","), first
end

local function ZoneDrawn(name)
	for _, row in ipairs(DrawnRows()) do
		if row.zone == name then
			return true
		end
	end
	return false
end

local function Copy(t)
	local copy = {}
	for key, value in pairs(t or {}) do
		copy[key] = value
	end
	return copy
end

local function Same(a, b)
	for key, value in pairs(a) do
		if b[key] ~= value then
			return false
		end
	end
	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end
	return true
end

------------------------------------------------------------------------------------------------------------------------
-- What a run changes, saved before it starts and put back after it (or at the next login if the run was cut short)
------------------------------------------------------------------------------------------------------------------------
local function Character()
	return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

local function Snapshot()
	local db = Q.db
	local snapshot = {
		character = Character(),
		watches = WatchList(),
		watchTypes = {},
		rank = Copy(I.Ranks()),
		collapsed = Copy(db.collapsed),
		collapsedBeforeFocus = db.collapsedBeforeFocus and Copy(db.collapsedBeforeFocus) or nil,
		focusZone = db.focusZone,
		completeOrder = db.completeOrder,
		questSort = db.questSort,
		showUntracked = db.showUntracked,
		grouping = db.grouping,
		alsoHere = db.alsoHere,
	}
	for _, questID in ipairs(snapshot.watches) do
		snapshot.watchTypes[questID] = C_QuestLog.GetQuestWatchType and C_QuestLog.GetQuestWatchType(questID)
	end
	return snapshot
end

local function RestoreSettings(snapshot)
	local db = Q.db
	db.completeOrder = snapshot.completeOrder
	db.questSort = snapshot.questSort or db.questSort -- nil in a snapshot from before the setting
	if snapshot.showUntracked ~= nil then
		db.showUntracked = snapshot.showUntracked
	end
	if snapshot.grouping ~= nil then
		db.grouping = snapshot.grouping
	end
	if snapshot.alsoHere ~= nil then
		db.alsoHere = snapshot.alsoHere
	end
	db.focusZone = snapshot.focusZone
	db.collapsedBeforeFocus = snapshot.collapsedBeforeFocus and Copy(snapshot.collapsedBeforeFocus) or nil
	wipe(db.collapsed)
	for name, folded in pairs(snapshot.collapsed) do
		db.collapsed[name] = folded
	end
end

-- Puts the saved places back. Run after the watch list is whole again: every quest then has its place, so the next
-- redraw changes nothing. Times of quests that left before the run are dropped, so they can't be forgotten by it.
local function RestoreRanks(snapshot)
	local rank = I.Ranks()
	wipe(rank)
	for questID, place in pairs(snapshot.rank) do
		rank[questID] = place
	end
	wipe(I.goneAt)
end

------------------------------------------------------------------------------------------------------------------------
-- Steps: each runs after a delay. An error or combat skips straight to the restore steps.
------------------------------------------------------------------------------------------------------------------------
local steps, restoreAt, stepIndex = {}, nil, 0
local running = false
local saved -- the snapshot this run puts back
local realReadWhere -- T.ReadWhere while L3 counts its calls

local function Next(delay)
	C_Timer.After(delay or 0.6, function()
		if InCombatLockdown() and stepIndex < restoreAt then
			Say("combat started: stopping the checks and putting everything back")
			stepIndex = restoreAt - 1
		end
		stepIndex = stepIndex + 1
		local step = steps[stepIndex]
		if not step then
			return
		end
		local ok, err = pcall(step)
		if not ok then
			Check("step " .. stepIndex .. " ran without error", false, err)
			if stepIndex < restoreAt then
				stepIndex = restoreAt - 1
			end
			Next(0.2)
		end
	end)
end

local function Add(fn)
	steps[#steps + 1] = fn
end

-- Check the actual screen order against the game, independently of the tracker's sorting function.
local function SortKey(quest, direction, position)
	local info = quest.info
	local get = C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer
	local ok, rating = pcall(get, quest.id)
	local level = Q.Readable(info.difficultyLevel) and info.difficultyLevel or info.level
	local finished = 0
	if quest.complete and position ~= "none" then
		finished = position == "top" and -1 or 1
	end
	return { finished, direction * (ok and Q.Readable(rating) and rating or 2),
		direction * (Q.Readable(level) and level or 0), quest.order }
end

local function Ordered(previous, current)
	for index, value in ipairs(current) do
		if previous[index] ~= value then
			return previous[index] < value
		end
	end
	return true
end

local function AddSortCheck(mode, grouped, position)
	Add(function()
		local db = Q.db
		db.grouping, db.questSort, db.completeOrder = grouped, mode, position
		db.showUntracked, db.focusZone, db.alsoHere = true, false, false -- each quest under its own zone
		wipe(db.collapsed)
		T.MarkDirty(true)
		Next()
	end)
	Add(function()
		local quests, records = I.Collect(), {}
		for _, quest in ipairs(quests) do
			records[quest.id] = quest
		end
		local previous, zone, count, ok = nil, nil, 0, true
		for _, row in ipairs(DrawnRows()) do
			if row.zone then
				zone, previous = row.zone, nil
				ok = ok and grouped
			else
				local quest = records[row.id]
				if not quest or (grouped and zone ~= quest.zone) then
					ok = false
					break
				end
				local key = SortKey(quest, mode == "easy" and 1 or -1, position)
				ok = ok and (not previous or Ordered(previous, key))
				previous, count, records[row.id] = key, count + 1, nil
			end
		end
		local label = mode .. (grouped and " by zone" or " across zones") .. ", finished " .. position
		Check("L9 " .. label, ok and count == #quests and count > 0, Drawn())
		Say(label .. " checked " .. count .. " rows")
		Next(0.1)
	end)
end

-- A fully watched zone lets us undo the bulk change exactly, even with a full watch list.
local function AddZoneCheck()
	local name, ids, before, changed
	Add(function()
		local db = Q.db
		db.grouping, db.showUntracked, db.questSort, db.completeOrder, db.alsoHere = true, false, "none", "none", false
		before = WatchSet()
		for _, group in ipairs((I.Group(I.Collect()))) do
			local tracked, other = T.ZoneQuests(group.name)
			if #tracked >= 2 and #tracked == #group.quests and #other == 0 then
				name, ids = group.name, tracked
				break
			end
		end
		if name then
			changed = T.UntrackZone(name)
		else
			Say("L10 skipped: needs a fully tracked zone with at least two visible quests")
		end
		T.MarkDirty(true)
		Next()
	end)
	Add(function()
		if name then
			local expected = Copy(before)
			for _, id in ipairs(ids) do
				expected[id] = nil
			end
			Check("L10a untrack only this zone and hide its heading", changed == #ids and Same(expected, WatchSet())
				and not ZoneDrawn(name), ZoneLabel(name))
			Q.db.showUntracked = true
			T.MarkDirty(true)
		end
		Next()
	end)
	Add(function()
		if name then
			Check("L10b Show untracked quests brings the heading back", ZoneDrawn(name), ZoneLabel(name))
			changed = T.TrackZone(name)
		end
		Next()
	end)
	Add(function()
		if name then
			Check("L10c Track zone restores the original set", changed == #ids and Same(before, WatchSet()), ZoneLabel(name))
			Say("Checked zone actions in " .. ZoneLabel(name) .. " (" .. #ids .. " quests)")
		end
		Next(0.1)
	end)
end

-- At the limit, leave one space in a mixed zone. The regular restore steps follow this check.
local function AddLimitCheck()
	Add(function()
		local room = T.MAX_WATCHES - C_QuestLog.GetNumQuestWatches()
		for _, zone in ipairs(T.zoneNames) do
			local tracked, other = T.ZoneQuests(zone)
			if room == 0 and #tracked > 0 and #other > 0 then
				Unwatch(tracked[1])
				room = T.MAX_WATCHES - C_QuestLog.GetNumQuestWatches()
				tracked, other = T.ZoneQuests(zone)
			end
			if room > 0 and #other > room then
				local expected = WatchSet()
				for index = 1, room do
					expected[other[index]] = true
				end
				local added = T.TrackZone(zone)
				Check("L10d at the limit: count and first quests match", added == room and Same(expected, WatchSet()), ZoneLabel(zone))
				return Next()
			end
		end
		Say("L10d skipped: needs more untracked quests in one zone than free slots")
		Next(0.1)
	end)
end

------------------------------------------------------------------------------------------------------------------------
-- The run
------------------------------------------------------------------------------------------------------------------------
local function Build()
	local db = Q.db
	local here, hereFirst
	local zonesOn = db.grouping and true or false
	local before, target, targetZone, drop, readCalls, l6At
	wipe(steps)

	-- L1 your zone is drawn first
	Add(function()
		db.focusZone = false
		db.questSort = "none" -- the checks expect the tracked order
		db.completeOrder = "none"
		db.showUntracked = false -- L2 and L4 need unwatched quests to leave the list
		wipe(db.collapsed)
		T.MarkDirty(true)
		Next()
	end)
	Add(function()
		local zones, first = ZonesDrawn()
		here = T.CurrentZone()
		hereFirst = zonesOn and db.currentFirst and here
		Say("zones drawn: " .. zones .. " | you are in: " .. tostring(ZoneLabel(here)))
		if hereFirst then
			Check("L1 current zone drawn first", first == here, zones)
		else
			Say("L1 skipped: needs zones on, your zone first on, and a tracked quest in this zone")
		end
		before = Drawn()
		for _, group in ipairs((I.Group(I.Collect()))) do
			if #group.quests >= 2 then
				target = group.quests[2].id
				targetZone = group.name
				break
			end
		end
		if not target then
			Say("L2 skipped: track at least two quests in one zone")
			Next(0.1)
			return
		end
		-- L2 the game's untrack and re-track (as a quest completes): nothing moves
		Unwatch(target)
		Next(0.3)
	end)
	Add(function()
		if not target then
			return Next(0.1)
		end
		Watch(target)
		Next(1.2)
	end)
	Add(function()
		if not target then
			return Next(0.1)
		end
		local list = WatchList()
		Check("L2a game puts the re-tracked quest first", list[1] == target, table.concat(list, ","))
		Check("L2b drawn order unchanged after quick drop and re-add", Drawn() == before, Drawn() .. " vs " .. before)
		-- L2c tracked again by hand after the grace: it goes where the game puts it (first)
		Unwatch(target)
		Next(4)
	end)
	Add(function()
		if not target then
			return Next(0.1)
		end
		Watch(target)
		Next(1.2)
	end)
	Add(function()
		if not target then
			return Next(0.1)
		end
		-- Re-tracking puts the quest first in its own zone. Earlier zones stay above it.
		local first, zone
		for _, row in ipairs(DrawnRows()) do
			if row.zone then
				zone = row.zone
			elseif zone == targetZone then
				first = row.id
				break
			end
		end
		Check("L2c late re-track moves to the top of its group", first == target, Drawn())
		-- put the watch list and the places back for the rest of the run
		UnwatchAll()
		WatchInOrder(saved.watches)
		RestoreRanks(saved)
		T.MarkDirty(true)
		Next(1.2)
	end)
	-- L3 a redraw for any other reason (a quest completing) never re-reads where you are, so zones can't move
	Add(function()
		before = Drawn()
		readCalls = 0
		realReadWhere = T.ReadWhere
		T.ReadWhere = function(...)
			readCalls = readCalls + 1
			return realReadWhere(...)
		end
		T.MarkDirty(true)
		Next(0.3)
	end)
	Add(function()
		T.ReadWhere, realReadWhere = realReadWhere, nil
		Check("L3a a redraw doesn't re-read where you are", readCalls == 0, readCalls)
		Check("L3b a redraw without a zone event keeps zone order", Drawn() == before, Drawn())
		Next(0.1)
	end)
	-- L4 focus mode: a zone that joins the list later is folded too
	Add(function()
		if zonesOn then
			for _, group in ipairs((I.Group(I.Collect()))) do
				if group.name and group.name ~= here and group.name ~= I.OTHER_ZONE then
					drop = { name = group.name, ids = {} }
					for _, quest in ipairs(group.quests) do
						drop.ids[#drop.ids + 1] = quest.id
					end
				end
			end
		end
		if not drop then
			Say("L4-L8 skipped: needs zones on and tracked quests in a second zone")
			stepIndex = l6At - 1
		else
			T.FocusCurrentZone()
		end
		Next(0.4)
	end)
	Add(function()
		Check("L4a focus on: other zone folded", db.collapsed[drop.name] == true)
		for _, questID in ipairs(drop.ids) do
			Unwatch(questID)
		end
		Next(0.6)
	end)
	Add(function()
		Check("L4b zone gone from the list", not ZoneDrawn(drop.name), ZonesDrawn())
		-- before the fix, a fold was forgotten while its zone was not listed
		db.collapsed[drop.name] = nil
		for _, questID in ipairs(drop.ids) do
			Watch(questID)
		end
		Next(1.0)
	end)
	Add(function()
		Check("L4c zone that joins later is folded", db.collapsed[drop.name] == true)
		local shown = false
		for _, questID in ipairs(drop.ids) do
			local block = T.module:GetExistingBlock(questID)
			if block and block:IsVisible() and not block.cached then
				shown = true
			end
		end
		Check("L4d its quests are hidden", not shown)
		if here then
			Check("L4e your zone stays open", not db.collapsed[here])
		end
		-- L5 opening a zone by hand in focus mode ends focus mode, and it stays open
		T.ToggleZone(drop.name)
		Next(0.6)
	end)
	Add(function()
		Check("L5a opening a zone by hand ends focus mode", db.focusZone == false)
		T.MarkDirty()
		Next(0.4)
	end)
	Add(function()
		Check("L5b hand-opened zone stays open after a redraw", not db.collapsed[drop.name])
		-- L8 turning focus on fades first; a redraw mid-fade must not fold early
		local on = T.ToggleFocus()
		local midFade = T.IsFolding()
		T.Update()
		if midFade then
			Check("L8a redraw mid-fade leaves the zone to the fade", not db.collapsed[drop.name])
		else
			Say("L8a skipped: no fade (animations are off)")
		end
		Check("L8b focus is on", on == true and db.focusZone == true)
		Next(1.0)
	end)
	Add(function()
		Check("L8c after the fade the zone is folded", db.collapsed[drop.name] == true)
		if here then
			Check("L8d your zone stays open", not db.collapsed[here])
		end
		Check("L8e focus off again", T.ToggleFocus() == false and not db.focusZone)
		Next(0.6)
	end)
	-- L6 finished quests at the bottom: zone order holds
	l6At = #steps + 1
	Add(function()
		db.completeOrder = "bottom"
		T.Rebuild()
		Next(0.6)
	end)
	Add(function()
		local zones, first = ZonesDrawn()
		if hereFirst then
			Check("L6 bottom mode: zone order holds", first == here, zones)
		else
			Say("L6 skipped: needs zones on, your zone first on, and a tracked quest in this zone")
		end
		Next(0.1)
	end)

	AddSortCheck("easy", true, "none")
	AddSortCheck("hard", true, "none")
	AddSortCheck("easy", false, "top")
	AddSortCheck("hard", false, "bottom")
	AddZoneCheck()
	AddLimitCheck()

	-- Restore: always runs, also after an error or combat.
	restoreAt = #steps + 1
	Add(function()
		if realReadWhere then
			T.ReadWhere, realReadWhere = realReadWhere, nil
		end
		-- A fold still fading would fold zones again after they are put back: finish it now.
		if T.IsFolding() then
			Q.Motion.Finish("qc-fold")
		end
		RestoreSettings(saved)
		UnwatchAll()
		Next(0.5)
	end)
	Add(function()
		WatchInOrder(saved.watches)
		Next(1.0)
	end)
	Add(function()
		local now = table.concat(WatchList(), ",")
		Check("L7a your tracked quests and their order are restored", now == table.concat(saved.watches, ","), now)
		RestoreRanks(saved)
		T.Rebuild()
		Next(1.0)
	end)
	Add(function()
		Check("L7b your saved quest order is restored", Same(I.Ranks(), saved.rank))
		Check("L7c folds and focus are restored", db.focusZone == saved.focusZone and Same(db.collapsed, saved.collapsed))
		Check("L7d visibility and sorting are restored", db.grouping == saved.grouping and db.showUntracked == saved.showUntracked
			and db.questSort == saved.questSort and db.completeOrder == saved.completeOrder)
		CleanQuestTrackerTestsDB.pending = nil
		running = false
		local color = results.fail == 0 and "|cff80ff80" or "|cffff4040"
		Say(("%sdone: %d passed, %d failed|r"):format(color, results.pass, results.fail))
	end)
end

local function Ready()
	if not (I and T.module and Q.ready and Q.db) then
		Say("Clean Quest Tracker isn't running on this character (paused, or an older version without test hooks)")
		return false
	end
	return true
end

local function Run()
	if running then
		Say("already running")
		return
	end
	if not Ready() then
		return
	end
	if not Q.Active() then
		Say("Clean Quest Tracker is turned off or paused on this character")
		return
	end
	if T.SearchActive() then
		Say("clear the quest search first")
		return
	end
	if Q.db.minimized then
		Say("expand the tracker first")
		return
	end
	if QuestUtil and QuestUtil.CanRemoveQuestWatch and not QuestUtil.CanRemoveQuestWatch() then
		Say("the game doesn't allow untracking quests right now")
		return
	end
	CleanQuestTrackerTestsDB = type(CleanQuestTrackerTestsDB) == "table" and CleanQuestTrackerTestsDB or {}
	if InCombatLockdown() then
		Say("leave combat first")
		return
	end
	if CleanQuestTrackerTestsDB.pending then
		Say("a cut-short run still has to be put back on " .. tostring(CleanQuestTrackerTestsDB.pending.character))
		return
	end
	saved = Snapshot()
	local hidden = 0
	for _, id in ipairs(saved.watches) do
		local index = C_QuestLog.GetLogIndexForQuestID(id)
		local info = index and C_QuestLog.GetInfo(index)
		if info and info.isHidden then
			hidden = hidden + 1
		end
	end
	Say(("%d tracked quests, %d marked hidden"):format(#saved.watches, hidden))
	if #saved.watches == 0 then
		Say("track some quests first")
		return
	end
	watchTypes = saved.watchTypes
	CleanQuestTrackerTestsDB.pending = saved
	results.pass, results.fail = 0, 0
	running = true
	stepIndex = 0
	Say("running (about 30 seconds; your tracked quests and settings are put back afterwards)...")
	Build()
	Next(0.2)
end

------------------------------------------------------------------------------------------------------------------------
-- A run cut short by /reload or logout is put back at the next login on the same character, once the quest log has
-- had time to load. The saved copy is only dropped once the watch list really matches it.
------------------------------------------------------------------------------------------------------------------------
local function Recover(tries)
	local pending = CleanQuestTrackerTestsDB.pending
	if not pending or pending.character ~= Character() or running or not Ready() then
		return
	end
	watchTypes = pending.watchTypes or {}
	RestoreSettings(pending)
	UnwatchAll()
	WatchInOrder(pending.watches)
	RestoreRanks(pending)
	T.MarkDirty(true)
	if table.concat(WatchList(), ",") == table.concat(pending.watches, ",") then
		CleanQuestTrackerTestsDB.pending = nil
		Say("put back your tracked quests, folds and settings from a run that was cut short")
	elseif tries < 5 then
		C_Timer.After(3, function()
			Recover(tries + 1)
		end)
	else
		Say("|cffff4040couldn't put back all of your tracked quests from a cut-short run|r; they were: "
			.. table.concat(pending.watches, ", ") .. ". The copy is kept and tried again at the next login.")
	end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
loader:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_ENTERING_WORLD")
	CleanQuestTrackerTestsDB = type(CleanQuestTrackerTestsDB) == "table" and CleanQuestTrackerTestsDB or {}
	if CleanQuestTrackerTestsDB.pending then
		C_Timer.After(2, function()
			Recover(1)
		end)
	end
end)

SLASH_CQTTEST1 = "/cqttest"
SlashCmdList.CQTTEST = Run
