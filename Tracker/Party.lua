-- Party badge: how many other members of your party have each quest, who they are, and one-click sharing.

local _, Q = ...
local P = {}
Q.Party = P

local ICON = "Interface\\AddOns\\CleanQuestTracker\\Media\\PartyIcon"
local GREY = { r = 0.59, g = 0.59, b = 0.61 }
local SOFT = { r = 0.92, g = 0.92, b = 0.92 } -- a goal still to do
local HEAT = { { 255, 120, 90 }, { 255, 214, 80 }, { 150, 230, 90 } } -- its count: none yet, half, nearly all
local LIGHTER = { SHAMAN = { r = 0.29, g = 0.60, b = 1 }, WARLOCK = { r = 0.62, g = 0.62, b = 0.97 } } -- too dark for words on a tooltip
local measure

local function Readable(value)
	return Q.Readable(value) and value or nil
end

local function ClassColor(class)
	if not class then
		return nil
	end
	if C_ClassColor and C_ClassColor.GetClassColor then
		return C_ClassColor.GetClassColor(class)
	end
	return RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
end

local function Member(unit)
	local name = Readable(UnitName(unit))
	local _, class = UnitClass(unit)
	-- `name` is the first name alone; `full` has the surname too ("First Last"), and Questie files its party data under it.
	return { unit = unit, name = name, full = Readable(GetUnitName(unit, true)), class = Readable(class) }
end

------------------------------------------------------------------------------------------------------------------------
-- Who is on a quest. Forever has more than one way to ask, and they don't always agree, so a member counts when any
-- source says yes:
--   1. IsUnitOnQuest(questLogIndex, unit), the older global. Forever's own quest log (and Kerzo's) uses this, and it
--      is the one that sees members wherever they are.
--   2. C_QuestLog.IsUnitOnQuest(unit, questID), the newer API, which Blizzard's retail code uses.
--   3. The quest's party-progress data, which the game's party tooltip is built from. Read only when neither call
--      above gave a readable answer (a restricted "secret" value), since it is the most expensive.
--   4. Questie's party sync, when Questie is installed. Questie members send each other their quest logs by add-on
--      message, so this works at any distance, where the game's own sources only see nearby members. Kerzo's quest
--      log reads the same data (QuestieComms:GetQuest), read-only.
------------------------------------------------------------------------------------------------------------------------

-- Questie's comms module, or nil. Looked up through Questie's own loader, and only once Questie has loaded, so the
-- loader never creates an empty module on our behalf. A miss is retried next time; a hit is kept.
local questieComms
local function QuestieComms()
	if questieComms then
		return questieComms
	end
	local loader = rawget(_G, "QuestieLoader")
	if type(loader) ~= "table" or type(loader.ImportModule) ~= "function" then
		return nil
	end
	if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Questie")) then
		return nil
	end
	local ok, module = pcall(loader.ImportModule, loader, "QuestieComms")
	if ok and type(module) == "table" and type(module.GetQuest) == "function" then
		questieComms = module
	end
	return questieComms
end

local function ShortName(name)
	return type(name) == "string" and (name:match("^[^%-]+") or name) or nil
end

-- Who Questie says has the quest, by their names, or nil.
local function QuestiePlayers(questID)
	local comms = QuestieComms()
	if comms then
		local ok, players = pcall(comms.GetQuest, comms, questID)
		return ok and type(players) == "table" and players or nil
	end
end

-- Their names, full and short, or nil when Questie has nothing for it.
local function QuestieNames(questID)
	local names
	for name in pairs(QuestiePlayers(questID) or {}) do
		if Readable(name) and type(name) == "string" then
			names = names or {}
			names[name] = true
			names[ShortName(name)] = true
		end
	end
	return names
end

-- One member's objectives on a quest as Questie last received them ({ [index] = { fulfilled, required, finished } }),
-- or nil when Questie has nothing from them. This is what lets the tooltip show progress for members too far away
-- for the game's own party-progress data.
local function QuestieObjectives(questID, member)
	local players = QuestiePlayers(questID) or {}
	-- The full "Name-Realm" first, so two members who share a name on different realms can't be mixed up.
	local exact = member.full and players[member.full]
	if type(exact) == "table" then
		return exact
	end
	for name, objectives in pairs(players) do
		if Readable(name) and type(name) == "string" and type(objectives) == "table" and ShortName(name) == member.name then
			return objectives
		end
	end
	return nil
end

-- A source's answer: true, false, or "secret" when the client won't let add-on code read it.
local function Answer(ok, value)
	if not ok then
		return false
	end
	if issecretvalue and issecretvalue(value) then
		return "secret"
	end
	return value and value ~= 0 and true or false
end

local function Number(count) -- "1,200"
	return tonumber((count:gsub("%D", "")))
end

-- One goal of a member, as the game's party-progress data says it: { text, done }, or nil when it can't be read.
local function NearGoal(line)
	local text = Readable(line.leftText)
	if type(text) ~= "string" then
		return nil
	end
	local have, need = text:match("(%d[%d.,]*)" .. Q.Tracker.COUNT_SLASH .. "(%d[%d.,]*)")
	local full = have and Number(have) >= Number(need)
	return { text = Q.Trim((text:gsub("^[%s%-]+", ""))), done = Readable(line.completed) == true or full or false }
end

-- The members the quest's party-progress data lists (those close by), by GUID, each with their goals ({ text, done }; `unread` when one
-- can't be read), or nil when there is nobody or it can't be read.
local function ProgressGUIDs(questID)
	local info = C_TooltipInfo and C_TooltipInfo.GetQuestPartyProgress
	local lineTypes = Enum and Enum.TooltipDataLineType
	if not (info and lineTypes and lineTypes.QuestPlayer) then
		return nil
	end
	-- The whole read is guarded: any field of tooltip data can come back restricted.
	local ok, guids = pcall(function()
		local data = info(questID, true, true) -- without the quest's name, and without you
		if type(data) ~= "table" or not Q.Readable(data.lines) or type(data.lines) ~= "table" then
			return nil
		end
		local found, goals
		for _, line in ipairs(data.lines) do
			local lineType = type(line) == "table" and Readable(line.type)
			if lineType == lineTypes.QuestPlayer then
				local guid = Readable(line.guid)
				goals = nil -- those of someone who can't be told aren't the last one's
				if type(guid) == "string" then
					found, goals = found or {}, {}
					found[guid] = goals
				end
			elseif goals and lineType == lineTypes.QuestObjective then
				local goal = NearGoal(line)
				goals[#goals + 1] = goal
				goals.unread = goals.unread or not goal
			end
		end
		return found
	end)
	return ok and guids or nil
end

-- What each source says about one unit: whether they count, then each source's answer. `cache.guids` holds the
-- quest's party-progress GUIDs once read ("none" when unreadable), so it is read at most once per quest per pass.
-- `cache.always` reads it even when the calls answered plainly (for /cqt party).
local function Check(unit, questID, logIndex, cache)
	local legacy, modern = false, false
	if IsUnitOnQuest and logIndex then
		legacy = Answer(pcall(IsUnitOnQuest, logIndex, unit))
	end
	if C_QuestLog.IsUnitOnQuest then
		modern = Answer(pcall(C_QuestLog.IsUnitOnQuest, unit, questID))
	end
	local progress = false
	if legacy ~= true and modern ~= true and (legacy == "secret" or modern == "secret" or cache.always) then
		if cache.guids == nil then
			cache.guids = ProgressGUIDs(questID) or "none"
		end
		local guid = cache.guids ~= "none" and Readable(UnitGUID(unit))
		progress = guid and cache.guids[guid] and true or false
	end
	local questie = false
	if (legacy ~= true and modern ~= true and not progress) or cache.always then
		if cache.questie == nil then
			cache.questie = QuestieNames(questID) or "none"
		end
		if cache.questie ~= "none" then
			local full = Readable(GetUnitName(unit, true))
			local short = Readable(UnitName(unit))
			questie = (full and cache.questie[full]) or (short and cache.questie[short]) or false
		end
	end
	return legacy == true or modern == true or progress or questie, legacy, modern, progress, questie
end

local FAKES = { { "Anna", "MAGE" }, { "Bram", "WARRIOR" }, { "Cora", "DRUID" }, { "Dain", "PRIEST" } }

-- Other members of your party (your raid subgroup in a raid) who have the quest, never you, or nil. `always`: also while the badges are off.
function P.Members(questID, always)
	if P.fake then -- /cqt fakeparty
		local fakes = {}
		for index = 1, P.fake do
			fakes[index] = { unit = "party" .. index, name = FAKES[index][1], full = FAKES[index][1] .. " Tester", class = FAKES[index][2], fake = true }
		end
		return fakes
	end
	if not ((Q.db.party or always) and IsInGroup()) then
		return nil
	end
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	local cache = {}
	local members = {}
	for index = 1, GetNumSubgroupMembers() do
		local unit = "party" .. index
		if UnitExists(unit) and Check(unit, questID, logIndex, cache) then
			members[#members + 1] = Member(unit)
		end
	end
	return #members > 0 and members or nil
end

-- A number that changes when a member takes or drops the quest, without building member records. It is read on every
-- quest event and once a second (TrackerWatch.lua), so it reuses one cache table and the unit names rather than making
-- new ones for every quest. (Questie answers with a copy, but only for the quests it knows a member has.)
local PARTY_UNITS = { "party1", "party2", "party3", "party4" }
local keyCache = {}
function P.MemberKey(questID)
	if P.fake then
		return P.fake
	end
	if not (Q.db.party and IsInGroup()) then
		return 0
	end
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	wipe(keyCache)
	local cache, key = keyCache, 0
	for index = 1, GetNumSubgroupMembers() do
		local unit = PARTY_UNITS[index] or ("party" .. index)
		if UnitExists(unit) and Check(unit, questID, logIndex, cache) then
			key = key + 2 ^ index
		end
	end
	return key
end

-- /cqt party: what every source reports for each tracked quest and party member, to see which one the client answers.
function P.Report()
	if not IsInGroup() or GetNumSubgroupMembers() == 0 then
		Q.Print(Q.Text("ERR_NOT_IN_GROUP", "You're not in a party."))
		return
	end
	local function Show(value)
		if value == "secret" then
			return "|cffff8040hidden|r"
		end
		return value and ("|cff20ff20" .. Q.Text("YES", "yes") .. "|r")
			or ("|cff808080" .. Q.Text("NO", "no") .. "|r")
	end
	Q.Print(("Party check (setting %s). Sources: old API / new API / tooltip data / Questie%s."):format(
		Q.db.party and "on" or "OFF",
		QuestieComms() and "" or " (not installed)"
	))
	local any = false
	for watchIndex = 1, C_QuestLog.GetNumQuestWatches() do
		local questID = C_QuestLog.GetQuestIDForQuestWatchIndex(watchIndex)
		local logIndex = questID and C_QuestLog.GetLogIndexForQuestID(questID)
		if logIndex then
			local cache = { always = true }
			local parts = {}
			for index = 1, GetNumSubgroupMembers() do
				local unit = "party" .. index
				if UnitExists(unit) then
					local has, legacy, modern, progress, questie = Check(unit, questID, logIndex, cache)
					any = any or has
					parts[#parts + 1] = ("%s %s/%s/%s/%s"):format(
						Readable(UnitName(unit)) or unit,
						Show(legacy),
						Show(modern),
						Show(progress),
						Show(questie)
					)
				end
			end
			-- Whether the tracker actually has a badge on screen for it, to tell a detection problem from a drawing one.
			local module = Q.Tracker.module
			local block = module and module:GetExistingBlock(questID)
			local badge
			if not block then
				badge = "not drawn (zone folded?)"
			else
				badge = (block.qcBadge and block.qcBadge:IsVisible()) and "badge shown" or "no badge"
			end
			local title = Q.Tracker.QuestName(questID)
			print(("  %s [%s]: %s"):format(
				title ~= "" and title or questID,
				badge,
				table.concat(parts, ", ")
			))
		end
	end
	if not any then
		Q.Print("No source reports a party member on any tracked quest.")
	end
end

-- Whether anyone else in the party is without the quest.
local function SomeoneWithout(questID)
	local others = 0
	for index = 1, GetNumSubgroupMembers() do
		others = others + (UnitExists("party" .. index) and 1 or 0)
	end
	return others > #(P.Members(questID) or {})
end

-- The word that stands in the little person's place ("Party", in the game's language), or nil for the person.
local function Word()
	return Q.Get("partyStyle") == "text" and Q.Text("PARTY", "Party") or nil
end

------------------------------------------------------------------------------------------------------------------------
-- Sizes. All of the badge is a share of its quest's name, so it is as big beside small text as beside large
-- (docs/decisions/party-badge.md).
------------------------------------------------------------------------------------------------------------------------
local SHARES = {
	height = 1.15,
	icon = 0.85, -- the little person's picture, which fills most of it
	pad = 0.31, -- clear space at each end, beside the person and the number
	gap = 0.06, -- between the person and the number
	wordPad = 0.4, -- the same beside a word, and between it and the number
	wordGap = 0.14,
}
local LABEL, LABEL_WORD = 0.92, 0.85 -- the number; with the word, both a little smaller
local LEAST_LABEL, LEAST_ICON = 9, 8 -- as small as they can be read
local THIN = { before = 0.11, after = 0.15 } -- the game's digits all have the same room, and a "1" stands in it with this share of its size more clear at each side
local HIGH = 0.035 -- the game sets letters this share of their size above the middle of their line

local sizes = {}
local function Sizes()
	local title, written = Q.Get("fontSize"), Word() ~= nil
	if sizes.title ~= title or sizes.written ~= written then
		sizes.title, sizes.written = title, written
		for key, share in pairs(SHARES) do
			sizes[key] = share * title
		end
		sizes.label = math.max(LEAST_LABEL, math.floor((written and LABEL_WORD or LABEL) * title + 0.5))
		sizes.height = math.max(sizes.height, sizes.label + (written and 2.5 or 1)) -- a word has letters that hang down
		sizes.icon = math.max(LEAST_ICON, sizes.icon)
	end
	return sizes
end

-- How far under the top of a quest its badge has its middle: on the capitals of the first line of its name.
function P.Middle(name)
	return Q.Tracker.FirstLineHeight(name) / 2 - HIGH * Q.Get("fontSize")
end

function P.BadgeHeight()
	return Sizes().height
end

------------------------------------------------------------------------------------------------------------------------
-- Badge styles. All but Plain draw the count in the pill the untracked marker has too (TrackerTags.lua), so it can't be mistaken for the
-- zone's quest count. Every style takes the theme's Party badge colour, the same however many members share the quest. Each has a little person
-- before the number, or the word Party in its place and its colour (partyStyle).
------------------------------------------------------------------------------------------------------------------------
local BADGE_GAP = 3 -- clear space kept between badges on neighbouring rows
local INK = { r = 0.11, g = 0.075, b = 0.05 } -- icon and text on a light fill
local QUIET = { r = 0.36, g = 0.33, b = 0.3 } -- the Dark chip's outline
local LIGHT_TEXT = { r = 0.94, g = 0.9, b = 0.81 }
local TEAL = { r = 0.198, g = 0.53, b = 0.63 }

-- In the order the settings window shows them.
P.STYLES = {
	{ key = "pill", name = "Pill" },
	{ key = "chip", name = "Dark chip" },
	{ key = "solid", name = "Solid" },
	{ key = "rim", name = "Teal rim" },
	{ key = "split", name = "Split" },
	{ key = "plain", name = "Plain" },
}
local KNOWN = {}
for _, style in ipairs(P.STYLES) do
	KNOWN[style.key] = true
end

local function CurrentStyle()
	local key = Q.db and Q.Get("badgeStyle")
	return KNOWN[key] and key or "pill"
end
P.Style = CurrentStyle

local function TextWidth(text)
	if not measure then
		local frame = CreateFrame("Frame", nil, UIParent)
		frame:Hide()
		measure = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	end
	Q.Font(measure, Sizes().label, Q.TextEdge())
	measure:SetText(text)
	return math.ceil(measure:GetStringWidth() or 0)
end

-- Room for the widest label the badge can show at the current size and mode. Sizing the badge to its own count
-- would make badges differ in size, and what stands beside them would no longer line up from quest to quest. Every badge uses this width; round
-- a "1", which is thinner (THIN), the clear space is the same at both ends of the badge. A party has at
-- most four other members, so only 1 to 4 are measured. A zero (the font not ready yet) is never kept.
local slotKey, slotWidth
local function SlotWidth()
	local key = Sizes().label .. (Q.TextEdge() or "")
	if key ~= slotKey then
		local widest = 0
		for count = 1, 4 do
			widest = math.max(widest, TextWidth(count))
		end
		if widest <= 0 then
			return slotWidth or 0
		end
		slotKey, slotWidth = key, widest
	end
	return slotWidth
end

-- The word's, kept the same way.
local wordKey, wordWidth
local function WordWidth()
	local word = Word()
	local key = word and Sizes().label .. word .. (Q.TextEdge() or "")
	if key and key ~= wordKey then
		local width = TextWidth(word)
		if width <= 0 then
			return wordWidth or 0
		end
		wordKey, wordWidth = key, width
	end
	return wordWidth
end

-- Whether those widths are known yet.
function P.Measured()
	return SlotWidth() > 0 and (not Word() or WordWidth() > 0)
end

-- The shortest a quest's row may be, with a badge on it, so badges on neighbouring rows keep BADGE_GAP between them. A
-- row of one line (a finished quest, or any quest folded by focus mode) is shorter than the badge, so stacked badges
-- would otherwise touch or overlap. The distance between two badges' tops is a row's height plus the gap below it.
function P.MinRow()
	return Sizes().height + BADGE_GAP - (Q.Get("questGap") or 0)
end

-- How wide the badge is. Every style and every count uses the Pill's width, so switching styles never moves the
-- titles or the badge. The tracker reserves this much room so titles wrap clear of it.
function P.BadgeWidth()
	local size = Sizes()
	if Word() then
		return size.wordPad + WordWidth() + size.wordGap + SlotWidth() + size.wordPad - 0.5
	end
	return size.pad + size.icon + size.gap + SlotWidth() + size.pad
end

------------------------------------------------------------------------------------------------------------------------
-- What the tooltip says: who is on the quest, you first, and how far each is. PartyTooltip.lua draws it.
------------------------------------------------------------------------------------------------------------------------
-- Questie sends counts, in log order. Substitute them in the game's own line. The count can go at the start
-- (English), at the end (German), or in the middle (French kill objectives).
function P.ProgressText(index, own, member)
	local have, need = tonumber(Readable(member.fulfilled)), tonumber(Readable(member.required))
	local finished = Readable(member.finished) or (have and need and have >= need)
	local label = Q.Readable(own) and type(own) == "table" and Readable(own.text)
	if type(label) == "string" and not (have and need) then
		-- Don't show your own count for a party member whose count is unknown.
		-- French puts a non-breaking space before the colon. Strip complete characters only.
		label = label:gsub("\194\160", " "):gsub("\226\128\175", " ")
		label = Q.Trim(label:gsub("[ \t]*:?[ \t]*%d[%d.,]*[ \t]*/[ \t]*[%d.,]*%d[ \t]*", " ", 1))
	end
	if type(label) ~= "string" or label == "" then
		label = ("%s %d"):format(Q.Text("OBJECTIVES_LABEL", "Objective"), index)
	end
	if have and need then
		local text, replaced = label:gsub("%d[%d.,]*(" .. Q.Tracker.COUNT_SLASH .. ")[%d.,]*%d", function(separator)
			return have .. separator .. need
		end, 1)
		return replaced > 0 and text or ("%d/%d %s"):format(have, need, label), finished
	end
	return label .. (finished and "" or (" (" .. Q.Text("INCOMPLETE", "not done") .. ")")), finished
end

-- How far one member is: { { text, done } ... }, {} for a quest with nothing to do but hand it in, or nil when nothing is known. The game
-- knows members close by, in its own words (`near`, ProgressGUIDs); Questie any that have it, in counts for the words of your own goals.
local function Goals(questID, member, own, near)
	local goals = {}
	if member.fake or member.unit == "player" then
		for index, goal in ipairs(own or {}) do
			goals[index] = { text = Readable(goal.text) or P.ProgressText(index, nil, goal), done = Readable(goal.finished) }
		end
		return goals
	end
	local guid = near and Readable(UnitGUID(member.unit))
	local close = guid and near[guid]
	if close and #close > 0 and not close.unread then
		return close
	end
	local sent, indexes = QuestieObjectives(questID, member) or {}, {}
	for index, goal in pairs(sent) do
		if type(index) == "number" and Q.Readable(goal) and type(goal) == "table" then
			indexes[#indexes + 1] = index
		end
	end
	table.sort(indexes)
	for _, index in ipairs(indexes) do
		local text, done = P.ProgressText(index, own and own[index], sent[index])
		goals[#goals + 1] = { text = text, done = done }
	end
	return (#goals > 0 or own and #own == 0) and goals or nil
end

-- `color` with less of it, for what is done while other goals aren't.
local function Quiet(color)
	local r, g, b = Q.Paint.Mix({ color.r, color.g, color.b }, { 0.54, 0.57, 0.54 }, 0.7)
	return { r = r, g = g, b = b }
end

-- "4/15 Gnoll Paw" as "Gnoll Paw 4/15": what it is first, then how far. One whose count isn't at its start stays as the game has it.
local function CountLast(text)
	local count, words = text:match("^(%d[%d.,]*" .. Q.Tracker.COUNT_SLASH .. "%d[%d.,]*)[ \t]+(.+)$")
	return count and words .. " " .. count or text
end

-- The count in a goal's words coloured by how far it is.
local function HeatCount(text)
	return (text:gsub("((%d[%d.,]*)" .. Q.Tracker.COUNT_SLASH .. "(%d[%d.,]*))", function(count, have, need)
		local far = math.min(1, Number(have) / math.max(1, Number(need)))
		local from = far < 0.5 and 1 or 2
		return ("|cff%02x%02x%02x"):format(Q.Paint.Mix(HEAT[from], HEAT[from + 1], far * 2 - from + 1)) .. count .. "|r"
	end, 1))
end

-- What the tooltip says of you and `members`, if any (PartyTooltip.lua): { name, colour, lines = { { text, colour } ... } } each.
function P.People(questID, members)
	local ok, own = pcall(C_QuestLog.GetQuestObjectives, questID)
	own = ok and Q.Readable(own) and type(own) == "table" and own or nil
	local near, done, people = ProgressGUIDs(questID), Q.CompleteColor(), {}
	local quiet = Quiet(done)
	for index, member in ipairs(members[1] and { Member("player"), unpack(members) } or {}) do
		local goals, lines, left = Goals(questID, member, own, near), {}, false
		for place, goal in ipairs(goals or {}) do
			left = left or not goal.done
			local text = CountLast(goal.text)
			lines[place] = goal.done and { text, quiet } or { HeatCount(text), SOFT }
		end
		if not goals then
			lines = { { "Progress shows when they're nearby", GREY } }
		elseif #goals > 0 and not left then
			lines = { { Q.Text("QUEST_WATCH_QUEST_READY", "Ready for turn-in"), done } }
		end
		people[index] = { name = member.full or member.name or Q.Text("UNKNOWN", "Unknown"),
			color = LIGHTER[member.class] or ClassColor(member.class) or HIGHLIGHT_FONT_COLOR, lines = lines }
	end
	return people
end

------------------------------------------------------------------------------------------------------------------------
-- Badge
------------------------------------------------------------------------------------------------------------------------
local function OnClick(badge, mouseButton)
	local block = badge:GetParent()
	-- Shift-click passes through to the title, which links the quest in chat.
	if mouseButton == "LeftButton" and not IsModifiedClick("CHATLINK") and Q.db.partyShare and C_QuestLog.IsPushableQuest(badge.questID)
		and SomeoneWithout(badge.questID) then
		Q.Tracker.ShareQuest(badge.questID)
		P.HideTooltip()
		return
	end
	if block and block.OnHeaderClick then
		block:OnHeaderClick(mouseButton)
	end
end

-- The layers every style draws from; each style shows the ones it needs.
local function Build(badge)
	badge.pill = Q.Tracker.NewPill(badge, "OVERLAY", 6) -- its outline over the letters, or the tail of a "y" breaks it
	badge.block = badge:CreateTexture(nil, "BORDER", nil, 1) -- Split: the icon's own block, and its round end
	badge.block:SetColorTexture(1, 1, 1, 1)
	badge.blockEnd = Q.Tracker.HalfDisc(badge, "BORDER", 1)
	badge.icon = badge:CreateTexture(nil, "ARTWORK", nil, 2)
	badge.icon:SetTexture(ICON)
	badge.word = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	badge.label = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
end

-- Draws a badge for `count` party members in a style. It looks the same whatever the count: only the number changes.
local function Paint(badge, count, style)
	local written = Word()
	local tint = Q.Color("colorBadge")
	local size, Snap = Sizes(), Q.Tracker.SnapToPixels
	local block, blockEnd, label, icon, word = badge.block, badge.blockEnd, badge.label, badge.icon, badge.word

	-- Dark letters on a light fill take no edge: a black outline would fill them in, and a shadow smudge them.
	Q.Font(label, size.label, style == "solid" and "FLAT" or Q.TextEdge())
	label:SetText(count)
	word:SetShown(written ~= nil)
	if written then
		Q.Font(word, size.label, (style == "solid" or style == "split") and "FLAT" or Q.TextEdge())
		word:SetText(written)
		word:ClearAllPoints()
	end
	local width, height = Snap(badge, P.BadgeWidth()), Q.Tracker.TagHeight(badge)
	badge:SetSize(width, height)
	badge.qcRight = nil -- to be placed again
	Q.Tracker.HidePill(badge.pill)
	block:Hide()
	blockEnd:Hide()
	icon:SetShown(not written)
	icon:ClearAllPoints()
	label:ClearAllPoints()

	local iconColor, textColor = tint, Q.HasThemeColor("badgeNumber") and Q.Color("badgeNumber") or LIGHT_TEXT
	local Shade = Q.Tracker.Shade
	local lit, low, top, foot = Shade(tint, 0.95), Shade(tint, 0.55), nil, nil
	if style == "chip" then
		lit, low = QUIET, Shade(QUIET, 0.47)
	elseif style == "solid" then
		lit, low, top, foot = Shade(tint, 1.12), Shade(tint, 0.5), lit, Shade(tint, 0.62)
		iconColor, textColor = INK, INK
	elseif style == "rim" then -- gold that turns to teal downwards, round the ends too
		lit, low = Shade(tint, 0.6), TEAL
	elseif style == "split" then
		iconColor = INK
	end
	if style ~= "plain" then
		Q.Tracker.DrawPill(badge.pill, height, lit, low, top, foot)
	end
	if badge.light then
		Q.Tracker.LayLight(badge.light, height)
	end

	icon:SetVertexColor(iconColor.r, iconColor.g, iconColor.b)
	word:SetTextColor(iconColor.r, iconColor.g, iconColor.b)
	label:SetTextColor(textColor.r, textColor.g, textColor.b)
	icon:SetSize(size.icon, size.icon)
	-- Letters sit high in their line and the person low in its picture; these bring both to the badge's middle.
	local drop, lift = -HIGH * size.label, 0.02 * size.icon
	local before, after = count == 1 and THIN.before * size.label or 0, count == 1 and THIN.after * size.label or 0
	local shift = (before + after) / 2 -- what a "1" leaves over goes to both ends
	local slot -- where the number's place starts; Plain has all of it where the Pill does, just without the container
	if style == "split" then
		local shut = Snap(badge, written and WordWidth() + 2 * (size.wordPad - 1.9) or size.icon + 4)
		local line, round = Snap(badge, 1, true), height / 2 -- inside the outline, square where it meets the number's part
		blockEnd:SetPoint("TOPLEFT", line, -line)
		blockEnd:SetSize(round - line, height - 2 * line)
		block:SetPoint("TOPLEFT", round, -line)
		block:SetSize(shut - round, height - 2 * line)
		foot = Shade(tint, 0.62)
		for _, part in ipairs({ block, blockEnd }) do
			Q.Paint.Gradient(part, "VERTICAL", foot.r, foot.g, foot.b, 1, lit.r, lit.g, lit.b, 1)
			part:Show()
		end
		icon:SetPoint("CENTER", badge, "LEFT", shut / 2, lift)
		word:SetPoint("CENTER", badge, "LEFT", shut / 2, drop)
		slot = shut + (width - shut - SlotWidth() + after - before) / 2 - 0.4 -- a touch off the round end
	elseif written then
		word:SetPoint("LEFT", size.wordPad - 0.3 + shift, drop)
		slot = size.wordPad + shift + WordWidth() + size.wordGap - before
	else
		icon:SetPoint("LEFT", size.pad + 0.8 - 0.1 * size.icon + shift, lift) -- its picture has clear space of its own at the sides
		slot = size.pad + shift + size.icon + size.gap - before
	end
	label:SetPoint("CENTER", badge, "LEFT", slot + SlotWidth() / 2, drop)
end

local hovered -- the badge under the mouse
local badges = {} -- every one made; one without a questID is out of use
local function Create(block)
	local badge = CreateFrame("Button", nil, block)
	badge:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	badge:SetHitRectInsets(-2, 0, -BADGE_GAP / 2, -BADGE_GAP / 2) -- easier to hit than it is big: up to the name, and halfway to the next one
	Build(badge)
	badge.light = Q.Tracker.NewLight(badge)
	badge:SetScript("OnEnter", function(self)
		hovered = self
		P.RefreshTooltip()
	end)
	badge:SetScript("OnLeave", function()
		hovered = nil
		P.HideTooltip()
	end)
	badge:SetScript("OnClick", OnClick)
	Q.Tracker.WatchPart(badge)
	block.qcBadge = badge
	badges[#badges + 1] = badge
	return badge
end

-- A sample badge for the settings window's style picker: drawn exactly like the real one, but not clickable.
function P.CreatePreview(parent)
	local preview = CreateFrame("Frame", nil, parent)
	Build(preview)
	function preview:ShowStyle(style)
		Paint(self, 1, style)
	end
	return preview
end

-- Level with the first line of its quest's name (T.PlaceTag). Again whenever its quest has moved or the tracker has another scale
-- (T.SnapChips), which don't draw the quest again.
function P.Place(block)
	local badge = block.qcBadge
	if not badge or not badge:IsShown() then
		return
	end
	if badge.qcPer ~= Q.Tracker.PixelsPerUnit(badge) then
		Paint(badge, #badge.members, CurrentStyle())
	end
	Q.Tracker.PlaceTag(badge, block, badge.qcOffset)
end

function P.Attach(block, members, offsetX)
	if not members then
		P.Detach(block)
		return
	end
	local badge = block.qcBadge or Create(block)
	badge.questID, badge.members = block.id, members
	Paint(badge, #members, CurrentStyle())
	badge:SetFrameLevel(block:GetFrameLevel() + 3)
	badge:Show()
	Q.Tracker.PlaceTag(badge, block, offsetX)
end

-- Asks again who is on a badge's quest, and has its number say so. With nobody left it goes, but its quest's name keeps the room beside it until
-- the quest is drawn again, so it can come back meanwhile. In the look the list was drawn in: a setting changed in a fight waits for its end.
local Recount = Q.InDrawnLook(function(badge)
	local members, before = P.Members(badge.questID) or {}, #badge.members
	badge.members = members
	if #members ~= before and #members > 0 then
		Paint(badge, #members, CurrentStyle())
	end
	badge:SetShown(#members > 0)
	P.Place(badge:GetParent())
end)

-- While a fight keeps the list from being drawn (T.Update): the numbers already on it still follow. This moves no quest.
function P.Recount()
	for _, badge in ipairs(badges) do
		if badge.questID then
			Recount(badge)
		end
	end
end

-- Shows the hovered badge's tooltip. Also after a quest event that changes nothing on the list: it can be a member's progress. The number is
-- asked for along with it, so the two always agree. The same for the one beside a quest whose title is hovered.
function P.RefreshTooltip()
	if not (hovered and hovered.questID and hovered:IsVisible()) then
		local title = P.TooltipOwner()
		if title and title:IsVisible() then
			P.HideTooltip()
			Q.Tracker.TitleTooltip(title)
		end
		return
	end
	local badge = hovered
	local before = #badge.members
	Recount(badge)
	if #badge.members ~= before then -- the list doesn't know of it, and would leave a badge that went away hidden
		Q.Tracker.RowsStart(badge.questID)
		Q.Tracker.CheckQuests()
	end
	if #badge.members > 0 then
		P.ShowTooltip(badge, badge.questID, badge.members)
	else
		P.HideTooltip()
	end
end

function P.Detach(block)
	if block.qcBadge then
		block.qcBadge.questID = nil
		block.qcBadge:Hide()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Redraw as soon as Questie receives or drops party quest data. These are post-hooks (hooksecurefunc), so Questie's own code runs exactly as
-- before. Anything they miss, the tracker's once-a-second check picks up, but not in a fight.
------------------------------------------------------------------------------------------------------------------------
local QUESTIE_METHODS = { "InsertQuestDataPacket", "InsertQuestDataPacketV2", "ResetAll" }
-- On its `data`: every way a member's quest goes ends here (handed in, dropped, or they left the party), after Questie has let go of it.
local QUESTIE_DATA_METHODS = { "RemoveQuestFromPlayer" }

function P.HookQuestie()
	local comms = QuestieComms()
	if not comms or P.questieHooked then
		return
	end
	P.questieHooked = true
	local function Changed()
		Q.Debounce("party", 0.25, Q.Tracker.CheckQuests)
	end
	local function Hook(object, methods)
		for _, method in ipairs(methods) do
			if type(object[method]) == "function" then
				hooksecurefunc(object, method, Changed)
			end
		end
	end
	Hook(comms, QUESTIE_METHODS)
	if type(comms.data) == "table" then
		Hook(comms.data, QUESTIE_DATA_METHODS)
	end
end

-- Questie finishes setting up its modules after login, so the hooks go in a moment later.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
	C_Timer.After(2, P.HookQuestie)
end)
