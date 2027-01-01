-- Clean Quest Tracker: quests from other zones ("Also here"). The quest log files a quest under one zone, often where it was given, though it is
-- done or handed in elsewhere. With the setting on (alsoHere), the zone you're in lists those too, after its own, under a line that says so.
-- Which they are and how that line looks is known here; the list (Tracker.lua, Group) puts them there.
--
-- Where a quest can be done is asked of the game for the map of your zone, whichever map is open (C_QuestLog.GetQuestsOnMap): a goal's place, or
-- the hand-in's once the quest is finished. Checked in the game (26 Dec 2026): it answers for any zone and with the map's Quest Objectives off, and
-- it also names places just over the border, which are left out here. Its border is a little off, so a quest that the log files under the zone next
-- door stays there when its place is close to that one: at Sven's camp in Duskwood the game says Westfall.

local _, Q = ...
local T = Q.Tracker

------------------------------------------------------------------------------------------------------------------------
-- Which quests can be done where you are
------------------------------------------------------------------------------------------------------------------------
local mapID, mapName -- the zone you're in; nil in a dungeon, raid or battleground, where the headings alone decide
local here = {} -- [questID] = the zones next door that are close to its place, for each quest with one in it. It stays until you leave: a goal done
-- here must not take its quest away. Of more than one place, those close to all of them
local asked = {} -- [questID] = the place it had: looked at again only once it has another
local under = {} -- [questID] = the heading it was last put under, for those of other zones
local stale = true -- the game may have something new to say
local version = 0

-- Whether it is on, with zones to work with.
local function On()
	return Q.db.alsoHere and Q.db.grouping
end

-- T.ReadWhere has read where you are: the zone-level map, if there is one. Whether that is another one than before.
function T.SetHere(id, name)
	if IsInInstance then
		local ok, inside = pcall(IsInInstance)
		if ok and Q.Readable(inside) and inside then
			id, name = nil, nil
		end
	end
	if id == mapID then
		return false
	end
	mapID, mapName, stale = id, name, true
	wipe(here)
	wipe(asked)
	return On() and true or false
end

-- All on a city's map counts as in the city: the game gives places at its edge to the zone round it (docs/agents/quirks.md).
local CITIES = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }

-- The zone that a place on your zone's map is in, and its name. Yours when the game won't say.
local function Ground(x, y)
	local ok, info = pcall(C_Map.GetMapInfoAtPosition, mapID, x, y)
	if CITIES[mapID] or not ok or not Q.Readable(info) or not info or not Q.Readable(info.mapID) or info.mapID == mapID then
		return mapID
	end
	return T.ZoneMap(info.mapID)
end

-- The zones next door that are within 200 yards of a place, by their keys (Q.ZoneKey). Measured on 5,519 hand-ins: none that the log has right is then
-- listed next door but for the cities' rule, at 120 yards 32 still are. It keeps 23 back that are really there.
local function Near(x, y)
	local near = {}
	local ok, width, height = pcall(C_Map.GetMapWorldSize, mapID)
	if ok and Q.Readable(width) and Q.Readable(height) and width > 0 and height > 0 then
		for step = 1, 8 do
			local angle = step * math.pi / 4
			local zone, name = Ground(x + math.cos(angle) * 200 / width, y + math.sin(angle) * 200 / height)
			if zone and zone ~= mapID and name then
				near[Q.ZoneKey(name)] = true
			end
		end
	end
	return near
end

local function Look()
	local quests = C_QuestLog.GetQuestsOnMap(mapID)
	if not Q.Readable(quests) or type(quests) ~= "table" then
		return
	end
	for _, quest in ipairs(quests) do
		local id, x, y = quest.questID, quest.x, quest.y
		if Q.Readable(id) and id and Q.Readable(x) and Q.Readable(y) and x and y and asked[id] ~= x + y then
			asked[id] = x + y
			if Ground(x, y) == mapID then
				local near = Near(x, y)
				if not here[id] then
					here[id], version = near, version + 1
				end
				for zone in pairs(here[id]) do
					if not near[zone] then
						here[id][zone], version = nil, version + 1
					end
				end
			end
		end
	end
end

-- Goes up when what is listed here may have changed. Read with all the list is drawn from (TrackerWatch.lua), so it asks the game only after an event
-- that can change the answer: this runs every second.
function T.HereVersion()
	if not On() then
		stale = true
		return 0
	end
	if stale and mapID and C_QuestLog.GetQuestsOnMap then
		stale = false
		pcall(Look)
	end
	return version
end

-- A dungeon's quest has its place at the door, for some dungeons only: they stay under their own heading until finished.
local function InDungeon(quest)
	local letter = T.TypeLetter(quest.id)
	if letter == "D" or letter == "R" then
		return true
	end
	local art = Q.ZoneArt(quest.zone) -- a zone's is a piece of its map, a dungeon's a painting
	return art ~= nil and not art.map
end

-- Marks each quest in `list` that is to be listed under the zone you're in though the log has it elsewhere (quest.visitor). `heading`: the zone
-- in the list that you're in, if it is there. Returns the heading they go under, or `heading` when there are none.
function T.MarkVisitors(list, heading)
	local own = On() and mapID and Q.ZoneKey(mapName)
	local found = false
	wipe(under)
	for _, quest in ipairs(list) do
		local near = own and here[quest.id]
		quest.visitor = near and not near[quest.zone] and quest.zone ~= heading and quest.zone ~= own and (quest.complete or not InDungeon(quest)) or nil
		if quest.visitor then
			found, under[quest.id] = true, heading or own
		end
	end
	return heading or found and own or nil
end

-- The heading a quest is under when that isn't its own zone's.
function T.ShownUnder(questID)
	return under[questID]
end

------------------------------------------------------------------------------------------------------------------------
-- The line over them
------------------------------------------------------------------------------------------------------------------------
T.ALSO_ROOM = 24 -- how much further the first of them stands from the quest above
T.ALSO_MIDDLE = 11 -- of the words, up from that quest
local TALL, CLEAR = 18, 8 -- the place of the words for the mouse; from them to the line at each side

-- Words in the quest numbers' white and the line in the zones' colour, or all in a theme's title colour (`white`, Themes.lua). The line fades to the list's sides.
local function Draw(line)
	local look = Q.Look()
	local head = look and not look.white and Q.Color("colorHead")
	local words, rule = head or Q.Color("colorCount"), head or Q.Color(look and "zoneShade" or "colorZone")
	Q.Font(line.words, Q.Get("fontSize") - 1, Q.TextEdge())
	line.words:SetTextColor(words.r, words.g, words.b)
	local perUnit = T.PixelsPerUnit(line)
	local thick = math.max(1, math.floor(perUnit + 0.01)) / perUnit -- at most one unit: it says less than a heading's
	for index, texture in ipairs(line.sides) do
		local right = index % 2
		Q.Paint.Grade(texture, "HORIZONTAL", rule.r, rule.g, rule.b, 1 - right, rule.r, rule.g, rule.b, right)
		texture:SetHeight(index > 2 and 1 / perUnit or thick)
	end
end

-- Makes one on `parent`, also for the settings window's tracker (OptionsSample.lua).
function T.NewAlsoLine(parent)
	local line = CreateFrame("Frame", nil, parent)
	line:SetHeight(TALL)
	line.words = line:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	line.words:SetPoint("CENTER")
	line.words:SetText("Also here")
	line.sides = {} -- left and right, then a pixel more under the half of each beside the words, so the line tapers
	for index = 1, 4 do
		local texture, over = line:CreateTexture(nil, "ARTWORK"), line.sides[index - 2]
		local left = index % 2 == 1
		local out, by = left and "LEFT" or "RIGHT", left and "RIGHT" or "LEFT"
		texture:SetTexture("Interface\\Buttons\\WHITE8X8")
		if over then
			texture:SetPoint("TOP" .. out, over, "BOTTOM")
			texture:SetPoint("TOP" .. by, over, "BOTTOM" .. by)
		else
			texture:SetPoint(out)
			texture:SetPoint(by, line.words, out, left and -CLEAR or CLEAR, 0)
		end
		if texture.SetSnapToPixelGrid then
			texture:SetSnapToPixelGrid(false) -- snapped, so thin a line can go missing (docs/agents/quirks.md)
		end
		line.sides[index] = texture
	end
	line.Draw = Draw
	return line
end

-- The list's own. It is on the first of those quests, so it goes and fades with it. The words have a tooltip, and are nothing to click.
local own
local function Make(block)
	own = T.NewAlsoLine(block)
	local spot = CreateFrame("Frame", nil, own)
	spot:SetPoint("TOPLEFT", own.words, "LEFT", -CLEAR, TALL / 2)
	spot:SetPoint("BOTTOMRIGHT", own.words, "RIGHT", CLEAR, -TALL / 2)
	spot:SetScript("OnEnter", function()
		GameTooltip:SetOwner(own, Q.Frame.TooltipAnchor()) -- beside the list, not over it
		GameTooltip:SetText("Also here")
		GameTooltip:AddLine("Quests you can do or hand in here, though your quest log lists them under another zone.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	spot:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	spot:EnableMouse(true)
	if spot.SetMouseClickEnabled then
		spot:SetMouseClickEnabled(false)
	end
	T.alsoSpot = spot -- for the mouse only (UI/FrameGamepad.lua)
end

-- Whether `block` is the first of them, below `before`: only with one of the zone's own over it is there something to tell it from.
function T.StartsVisitors(before, block)
	return block.qcVisitor and before and not before.qcZone and not before.qcVisitor
end

-- Puts it in its place on the list that starts with the row `block`, or away. It hangs from the row above, so it stays put while the first of them
-- is handed in and the next takes its place.
function T.PlaceAlso(block)
	local before
	while block and not T.StartsVisitors(before, block) do
		before, block = block, block.nextBlock
	end
	if not block then
		if own then
			own:Hide()
			own.on = nil
		end
		return
	end
	if not own then
		Make(block)
	end
	if own.on ~= block then
		own.on = block
		own:SetParent(block)
	end
	own:SetFrameLevel(block:GetFrameLevel() + 2)
	own:ClearAllPoints()
	local down = T.ALSO_MIDDLE + (block.qcAnchorY or 0)
	own:SetPoint("LEFT", before, "BOTTOMLEFT", -(before.offsetX or 0), down)
	own:SetPoint("RIGHT", before, "BOTTOMRIGHT", Q.Frame.LIST_END, down)
	own:Draw()
	own:Show()
end

-- That quest's row leaves the list.
function T.DropAlso(block)
	if own and own.on == block then
		T.PlaceAlso()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- When to ask again
------------------------------------------------------------------------------------------------------------------------
-- The places come from the server, so they can be a moment late: the last two say that there is something new.
local watcher = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_POI_UPDATE" }) do
	pcall(watcher.RegisterEvent, watcher, event)
end
watcher:SetScript("OnEvent", function()
	stale = true
end)
