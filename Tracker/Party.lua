-- Party badge: how many other members of your party have each quest, who they are, and one-click sharing.

local _, Q = ...
local P = {}
Q.Party = P

local ICON = "Interface\\AddOns\\CleanQuestTracker\\Media\\PartyIcon"
local FULL = { r = 1, g = 0.82, b = 0 }
local GREY = { r = 0.55, g = 0.55, b = 0.55 }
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
	-- `full` is "Name-Realm" for someone from another realm; Questie files its party data under it.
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

-- Names (full and short) of players Questie says have the quest, or nil when Questie has nothing for it.
local function QuestieNames(questID)
	local comms = QuestieComms()
	if not comms then
		return nil
	end
	local ok, players = pcall(comms.GetQuest, comms, questID)
	if not ok or type(players) ~= "table" then
		return nil
	end
	local names
	for name in pairs(players) do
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
	local comms = QuestieComms()
	if not comms then
		return nil
	end
	local ok, players = pcall(comms.GetQuest, comms, questID)
	if not ok or type(players) ~= "table" then
		return nil
	end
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

-- GUIDs of the party members listed in the quest's party-progress data, or nil when it can't be read. The second result
-- is true when some member's line couldn't be read, so the set may be missing someone.
local function ProgressGUIDs(questID)
	local info = C_TooltipInfo and C_TooltipInfo.GetQuestPartyProgress
	local lineTypes = Enum and Enum.TooltipDataLineType
	if not (info and lineTypes and lineTypes.QuestPlayer) then
		return nil
	end
	-- The whole read is guarded: any field of tooltip data can come back restricted.
	local ok, guids, partial = pcall(function()
		local data = info(questID, true, true)
		if type(data) ~= "table" or not Q.Readable(data.lines) or type(data.lines) ~= "table" then
			return nil
		end
		local found, missed = nil, false
		for _, line in ipairs(data.lines) do
			local lineType = type(line) == "table" and Readable(line.type)
			if type(line) == "table" and not lineType then
				missed = true
			elseif lineType == lineTypes.QuestPlayer then
				local guid = Readable(line.guid)
				if type(guid) == "string" then
					found = found or {}
					found[guid] = true
				else
					missed = true
				end
			end
		end
		return found, missed
	end)
	if not ok then
		return nil
	end
	return guids, partial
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

-- Other members of your party (your raid subgroup in a raid) who have the quest, and how many others are in it.
function P.Members(questID)
	if P.fake then -- /cqt fakeparty
		local fakes = {}
		for index = 1, P.fake do
			fakes[index] = { unit = "party" .. index, name = "Tester" .. index, class = "WARRIOR" }
		end
		return fakes, 4
	end
	if not (Q.db.party and IsInGroup()) then
		return nil
	end
	local size = GetNumSubgroupMembers()
	if size == 0 then
		return nil
	end
	local logIndex = C_QuestLog.GetLogIndexForQuestID(questID)
	local cache = {}
	local members = {}
	for index = 1, size do
		local unit = "party" .. index
		if UnitExists(unit) and Check(unit, questID, logIndex, cache) then
			members[#members + 1] = Member(unit)
		end
	end
	if #members == 0 then
		return nil
	end
	return members, size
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

local function Missing(members)
	local have = {}
	for _, member in ipairs(members) do
		have[member.unit] = true
	end
	local missing = {}
	for index = 1, GetNumSubgroupMembers() do
		local unit = "party" .. index
		if UnitExists(unit) and not have[unit] then
			local name = Readable(UnitName(unit))
			if name then
				missing[#missing + 1] = name
			end
		end
	end
	return missing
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
	gap = 0.15, -- between the person and the number
	wordPad = 0.42, -- the same beside a word, and between it and the number
	wordGap = 0.31,
}
local LABEL, LABEL_WORD = 0.92, 0.85 -- the number; with the word, both a little smaller
local LEAST_LABEL, LEAST_ICON = 9, 8 -- as small as they can be read
local HIGH = 0.035 -- the game sets letters this share of their size above the middle of their line

-- How big a quest's name is written (Tracker.lua, QCQuest): a theme's stands out more.
local function TitleSize()
	return Q.Get("fontSize") + (Q.Look() and 1 or 0)
end

local sizes = {}
local function Sizes()
	local title, written = TitleSize(), Word() ~= nil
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
	return Q.Tracker.FirstLineHeight(name) / 2 - HIGH * TitleSize()
end

function P.BadgeHeight()
	return Sizes().height
end

------------------------------------------------------------------------------------------------------------------------
-- Badge styles. All but Plain draw the count in a small container, so it can't be mistaken for the zone's quest
-- count. The containers are rounded images, nine-sliced so their corners keep their shape at any width. Every style
-- takes the theme's Party badge colour, the same however many members share the quest. Each has a little person before
-- the number, or the word Party in its place and its colour (partyStyle).
------------------------------------------------------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
local BADGE_GAP = 3 -- clear space kept between badges on neighbouring rows
local SHAPES = {
	round = { file = MEDIA .. "BadgeRound", edge = MEDIA .. "BadgeRoundEdge", margin = 6 },
	pill = { file = MEDIA .. "BadgePill", edge = MEDIA .. "BadgePillEdge", margin = 9 },
}
local DARK = { r = 0.055, g = 0.043, b = 0.035 }
local INK = { r = 0.11, g = 0.075, b = 0.05 } -- icon and text on a light fill
local LIGHT_TEXT = { r = 0.94, g = 0.9, b = 0.81 }
local TEAL = { r = 0.247, g = 0.663, b = 0.788 }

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

local function Shade(color, amount)
	return { r = color.r * amount, g = color.g * amount, b = color.b * amount }
end

-- Points a texture at a container shape and nine-slices it. Where slicing isn't available it falls back to a plain
-- rectangle, which still takes the colour.
local function SetShape(texture, shape, edge)
	local info = SHAPES[shape]
	texture:SetTexture(edge and info.edge or info.file)
	local sliced = texture.SetTextureSliceMargins
		and pcall(texture.SetTextureSliceMargins, texture, info.margin, info.margin, info.margin, info.margin)
	if sliced and texture.SetTextureSliceMode and Enum and Enum.UITextureSliceMode then
		pcall(texture.SetTextureSliceMode, texture, Enum.UITextureSliceMode.Stretched)
	elseif not sliced then
		texture:SetColorTexture(1, 1, 1, 1)
	end
end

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

-- Room for the widest label the badge can show at the current size and mode. Digits aren't all the same width in the
-- game font ("1" is narrower than "2"), so sizing the badge to its own count would make badges differ in size and the
-- layout shift whenever a count changed. Every badge uses this width, with its number centred in it. A party has at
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
-- Tooltip
------------------------------------------------------------------------------------------------------------------------

-- The game's own party-progress tooltip lists each member close by with their objectives. Their names are recoloured to
-- class colours afterwards so the list reads like the raid frames; members it leaves out are added after it.
local function RecolorNames(members)
	local classes = {}
	for _, member in ipairs(members) do
		if member.name then
			classes[member.name] = member.class
		end
	end
	for index = 1, GameTooltip:NumLines() do
		local line = _G["GameTooltipTextLeft" .. index]
		local text = line and Readable(line:GetText())
		if text then
			local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			local class = classes[plain] or classes[plain:match("^([^%-]+)") or ""]
			local color = ClassColor(class)
			if color then
				line:SetTextColor(color.r, color.g, color.b)
			end
		end
	end
end

-- Whether the game's own tooltip already lists this member (it only lists members close by). Read from the same
-- party-progress data the tooltip is built from (`guids`) when it can be; otherwise from the tooltip's text. If any line
-- can't be read, the member counts as listed, since a second copy of someone is worse than a missing one.
local function Listed(member, guids)
	local guid = guids and Readable(UnitGUID(member.unit))
	if guid then
		return guids[guid] and true or false
	end
	local unreadable = false
	for index = 1, GameTooltip:NumLines() do
		local line = _G["GameTooltipTextLeft" .. index]
		local text = line and Readable(line:GetText())
		if text then
			local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if plain == member.name or plain == member.full or ShortName(plain) == member.name then
				return true
			end
		elseif line then
			unreadable = true
		end
	end
	return unreadable
end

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
		label = Q.Trim(label:gsub("[ \t]*:?[ \t]*%d+[ \t]*/[ \t]*%d+[ \t]*", " ", 1))
	end
	if type(label) ~= "string" or label == "" then
		label = ("%s %d"):format(Q.Text("OBJECTIVES_LABEL", "Objective"), index)
	end
	if have and need then
		local text, replaced = label:gsub("%d+(" .. Q.Tracker.COUNT_SLASH .. ")%d+", function(separator)
			return have .. separator .. need
		end, 1)
		return replaced > 0 and text or ("%d/%d %s"):format(have, need, label), finished
	end
	return label .. (finished and "" or (" (" .. Q.Text("INCOMPLETE", "not done") .. ")")), finished
end

-- A member's name in their class colour, then their progress on each objective as Questie reports it, laid out like
-- the game's own party-progress lines. Without Questie data the name stands alone, with a note when `nearbyNote` says
-- the game's own list would show them once they come close.
local function AddMemberProgress(member, questID, own, nearbyNote)
	local color = ClassColor(member.class) or HIGHLIGHT_FONT_COLOR
	GameTooltip:AddLine(member.name or Q.Text("UNKNOWN", "Unknown"), color.r, color.g, color.b)
	local objectives = QuestieObjectives(questID, member)
	if not objectives then
		if nearbyNote then
			GameTooltip:AddLine("  Progress shows when they're nearby", GREY.r, GREY.g, GREY.b)
		end
		return
	end
	local indexes = {}
	for index in pairs(objectives) do
		if type(index) == "number" then
			indexes[#indexes + 1] = index
		end
	end
	table.sort(indexes)
	local done = Q.CompleteColor()
	for _, index in ipairs(indexes) do
		local objective = objectives[index]
		if Q.Readable(objective) and type(objective) == "table" then
			local text, finished = P.ProgressText(index, own[index], objective)
			local tint = finished and done or HIGHLIGHT_FONT_COLOR
			GameTooltip:AddLine("  - " .. text, tint.r, tint.g, tint.b)
		end
	end
	if #indexes == 0 then
		GameTooltip:AddLine("  - " .. Q.Text("QUEST_WATCH_QUEST_READY", "Ready for turn-in"), done.r, done.g, done.b)
	end
end

local function CanShare(questID, missing)
	return Q.db.partyShare and #missing > 0 and C_QuestLog.IsPushableQuest(questID)
end

local function ShowTooltip(badge)
	local questID = badge.questID
	-- Read again: the badge itself is only redrawn when someone takes or drops the quest.
	local now, sizeNow = P.Members(questID)
	if now then
		badge.members, badge.size = now, sizeNow
	end
	local members, size = badge.members, badge.size
	local missing = Missing(members)
	local onQuest = Q.Text("QUEST_PROGRESS_TOOLTIP_QUEST_ON_QUEST")
	local summary = onQuest and ("%s: %d/%d"):format(onQuest, #members, size)
		or ("Shared with %d of %d party members"):format(#members, size)
	GameTooltip:SetOwner(badge, Q.Frame.TooltipAnchor())
	local native = false
	if GameTooltip.SetQuestPartyProgress then
		native = pcall(GameTooltip.SetQuestPartyProgress, GameTooltip, questID) and GameTooltip:NumLines() > 0
	end
	local ok, own = pcall(C_QuestLog.GetQuestObjectives, questID)
	if not ok or not Q.Readable(own) or type(own) ~= "table" then
		own = {}
	end
	if native then
		RecolorNames(members)
		-- The game lists only members close by; anyone else on the quest is added with Questie's copy of their progress.
		-- A set with an unreadable line may be missing someone, so the text check (which errs towards "listed") decides.
		local guids, partial = ProgressGUIDs(questID)
		if partial then
			guids = nil
		end
		for _, member in ipairs(members) do
			if not Listed(member, guids) then
				AddMemberProgress(member, questID, own, true)
			end
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(summary, FULL.r, FULL.g, FULL.b)
	else
		GameTooltip:SetText(Q.Tracker.QuestName(questID), FULL.r, FULL.g, FULL.b)
		GameTooltip:AddLine(summary, 1, 1, 1)
		for _, member in ipairs(members) do
			AddMemberProgress(member, questID, own, false)
		end
	end
	if #missing > 0 then
		local label = Q.Text("QUEST_PROGRESS_TOOLTIP_NOT_ON_QUEST", "Not on this quest")
		GameTooltip:AddLine(label .. ": " .. table.concat(missing, ", "), GREY.r, GREY.g, GREY.b, true)
	end
	if CanShare(questID, missing) then
		GameTooltip:AddLine(Q.Text("SHARE_QUEST", "Click to share this quest with them"), 0.1, 1, 0.1)
	end
	GameTooltip:Show()
end

------------------------------------------------------------------------------------------------------------------------
-- Badge
------------------------------------------------------------------------------------------------------------------------
local function OnClick(badge, mouseButton)
	local block = badge:GetParent()
	-- Shift-click passes through to the title, which links the quest in chat.
	if mouseButton == "LeftButton" and not IsModifiedClick("CHATLINK") and CanShare(badge.questID, Missing(badge.members)) then
		Q.Tracker.ShareQuest(badge.questID)
		GameTooltip:Hide()
		return
	end
	if block and block.OnHeaderClick then
		block:OnHeaderClick(mouseButton)
	end
end

-- The layers every style draws from; each style shows the ones it needs.
local function Build(badge)
	badge.fill = badge:CreateTexture(nil, "BACKGROUND")
	badge.fill:SetAllPoints()
	badge.edge = badge:CreateTexture(nil, "OVERLAY", nil, 6) -- over the letters, or the tail of a "y" breaks it
	badge.edge:SetAllPoints()
	badge.block = badge:CreateTexture(nil, "BORDER", nil, 1) -- Split: the icon's own block
	badge.block:SetPoint("TOPLEFT")
	badge.block:SetPoint("BOTTOMLEFT")
	badge.rim = badge:CreateTexture(nil, "OVERLAY", nil, 7) -- Forever rim: the teal line along the bottom
	badge.rim:SetPoint("BOTTOMLEFT", 4, 0)
	badge.rim:SetPoint("BOTTOMRIGHT", -4, 0)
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
	local fill, edge, block, rim, label = badge.fill, badge.edge, badge.block, badge.rim, badge.label
	local icon, word = badge.icon, badge.word

	-- Dark letters on a light fill take no edge: a black outline would fill them in, and a shadow smudge them.
	Q.Font(label, size.label, style == "solid" and "FLAT" or Q.TextEdge())
	label:SetText(count)
	word:SetShown(written ~= nil)
	if written then
		Q.Font(word, size.label, (style == "solid" or style == "split") and "FLAT" or Q.TextEdge())
		word:SetText(written)
		word:ClearAllPoints()
	end
	local width = Snap(badge, P.BadgeWidth())
	badge:SetSize(width, Snap(badge, size.height))
	badge.perUnit = Q.Tracker.PixelsPerUnit(badge) -- what its sizes were made whole pixels for
	fill:Hide()
	edge:Hide()
	block:Hide()
	rim:Hide()
	icon:SetShown(not written)
	icon:ClearAllPoints()
	label:ClearAllPoints()

	local iconColor, textColor = tint, Q.HasThemeColor("badgeNumber") and Q.Color("badgeNumber") or LIGHT_TEXT
	if style ~= "plain" then
		SetShape(fill, style == "pill" and "pill" or "round")
		fill:Show()
	end
	if style == "pill" then
		fill:SetVertexColor(tint.r, tint.g, tint.b, 0.18)
		SetShape(edge, "pill", true)
		edge:SetVertexColor(tint.r, tint.g, tint.b, 0.6)
		edge:Show()
	elseif style == "chip" then
		fill:SetVertexColor(DARK.r, DARK.g, DARK.b, 0.82)
		SetShape(edge, "round", true)
		edge:SetVertexColor(1, 1, 1, 0.14)
		edge:Show()
	elseif style == "solid" then
		-- A gentle top-to-bottom shade.
		local top, bottom = tint, Shade(tint, 0.82)
		Q.Paint.Gradient(fill, "VERTICAL", bottom.r, bottom.g, bottom.b, 1, top.r, top.g, top.b, 1)
		iconColor, textColor = INK, INK
	elseif style == "rim" then
		fill:SetVertexColor(0.078, 0.063, 0.051, 0.9)
		SetShape(edge, "round", true)
		edge:SetVertexColor(tint.r, tint.g, tint.b, 0.35)
		edge:Show()
		rim:SetColorTexture(TEAL.r, TEAL.g, TEAL.b, 0.75)
		rim:SetHeight(Snap(badge, 0.8, true))
		rim:Show()
	elseif style == "split" then
		fill:SetVertexColor(DARK.r, DARK.g, DARK.b, 0.85)
		SetShape(edge, "round", true)
		edge:SetVertexColor(tint.r, tint.g, tint.b, 0.5)
		edge:Show()
		SetShape(block, "round")
		block:SetVertexColor(tint.r, tint.g, tint.b, 0.9)
		block:Show()
		iconColor = INK
	end

	icon:SetVertexColor(iconColor.r, iconColor.g, iconColor.b)
	word:SetTextColor(iconColor.r, iconColor.g, iconColor.b)
	label:SetTextColor(textColor.r, textColor.g, textColor.b)
	icon:SetSize(size.icon, size.icon)
	-- Letters sit high in their line and the person low in its picture; these bring both to the badge's middle.
	local drop, lift = -HIGH * size.label, 0.02 * size.icon
	local slot -- where the number's place starts; Plain has all of it where the Pill does, just without the container
	if style == "split" then
		local shut = Snap(badge, written and WordWidth() + 2 * (size.wordPad - 1.5) or size.icon + 4)
		block:SetWidth(shut)
		icon:SetPoint("CENTER", block, "CENTER", 0, lift)
		word:SetPoint("CENTER", block, "CENTER", 0, drop)
		slot = shut + (width - shut - SlotWidth()) / 2
	elseif written then
		word:SetPoint("LEFT", size.wordPad - 0.3, drop)
		slot = size.wordPad + WordWidth() + size.wordGap
	else
		icon:SetPoint("LEFT", size.pad + 0.8 - 0.1 * size.icon, lift) -- its picture has clear space of its own at the sides
		slot = size.pad + size.icon + size.gap
	end
	-- In the middle of the place that fits every count; the game font's "1" stands a touch left in its own.
	label:SetPoint("CENTER", badge, "LEFT", slot + SlotWidth() / 2 + (count == 1 and 0.02 * size.label or 0), drop)
end

local hovered -- the badge under the mouse
local function Create(block)
	local badge = CreateFrame("Button", nil, block)
	badge:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	badge:SetHitRectInsets(-2, 0, -BADGE_GAP / 2, -BADGE_GAP / 2) -- easier to hit than it is big: up to the name, and halfway to the next one
	Build(badge)
	local highlight = badge:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.1)
	badge:SetScript("OnEnter", function(self)
		hovered = self
		ShowTooltip(self)
	end)
	badge:SetScript("OnLeave", function()
		hovered = nil
		GameTooltip:Hide()
	end)
	badge:SetScript("OnClick", OnClick)
	block.qcBadge = badge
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

-- Level with the first line of its quest's name, and on whole screen pixels, so its outline is equally sharp all round. Again whenever its
-- quest has moved or the tracker has another scale (T.SnapChips), which don't draw the quest again.
function P.Place(block)
	local badge, snap = block.qcBadge, Q.Tracker.SnapToPixels
	if not badge or not badge:IsShown() then
		return
	end
	if badge.perUnit ~= Q.Tracker.PixelsPerUnit(badge) then
		Paint(badge, #badge.members, CurrentStyle())
		badge.right = nil
	end
	local right, top = block:GetRight(), block:GetTop()
	if right and badge.right == right and badge.top == top then
		return
	end
	badge.right, badge.top = right, top
	local x, y = badge.offsetX, badge:GetHeight() / 2 - P.Middle(block.HeaderText)
	if right and top then
		x, y = snap(badge, right + x) - right, snap(badge, top + y) - top
	end
	badge:ClearAllPoints()
	badge:SetPoint("TOPRIGHT", block, "TOPRIGHT", x, y)
end

function P.Attach(block, members, size, offsetX)
	if not members then
		P.Detach(block)
		return
	end
	local badge = block.qcBadge or Create(block)
	local count = #members
	badge.questID, badge.members, badge.size = block.id, members, size
	Paint(badge, count, CurrentStyle())
	badge:SetFrameLevel(block:GetFrameLevel() + 3)
	badge.offsetX, badge.right = offsetX, nil
	badge:Show()
	P.Place(block)
end

-- A quest event that changes nothing on the list can still be a member's progress, which an open tooltip lists.
function P.RefreshTooltip()
	if hovered and hovered:IsVisible() and GameTooltip:IsOwned(hovered) then
		ShowTooltip(hovered)
	end
end

function P.Detach(block)
	if block.qcBadge then
		block.qcBadge:Hide()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Redraw as soon as Questie receives or drops party quest data: the same hook points Kerzo's quest log uses. These
-- are post-hooks (hooksecurefunc), so Questie's own code runs exactly as before. Anything they miss, the tracker's
-- once-a-second check picks up.
------------------------------------------------------------------------------------------------------------------------
local QUESTIE_METHODS = {
	"InsertQuestDataPacket",
	"InsertQuestDataPacketV2",
	"InsertQuestDataPacketV2_noclass_RenameMe",
	"RemoveRemotePlayer",
	"ResetAll",
}

local function HookQuestie()
	local comms = QuestieComms()
	if not comms or P.questieHooked then
		return
	end
	P.questieHooked = true
	local function Changed()
		Q.Debounce("party", 0.25, Q.Tracker.CheckQuests)
	end
	for _, method in ipairs(QUESTIE_METHODS) do
		if type(comms[method]) == "function" then
			hooksecurefunc(comms, method, Changed)
		end
	end
end

-- Questie finishes setting up its modules after login, so the hooks go in a moment later.
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
	C_Timer.After(2, HookQuestie)
end)
