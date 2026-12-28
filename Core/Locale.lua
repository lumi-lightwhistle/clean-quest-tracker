-- Clean Quest Tracker: Blizzard's text language, quest-log headings and their display names.
-- ZoneNames.lua contains Forever's AreaTable, UiMap and QuestSort names, by ID. Use the log heading
-- for grouping. A quest's map can be somewhere else entirely, so never regroup it by destination.

local _, Q = ...

-- Byte-wise whitespace classes on Windows can treat the last byte of a UTF-8 letter as a space.
function Q.ReadText(value)
	if Q.Readable(value) and type(value) == "string" and value:find("[^ \t\n\r]") then
		return value
	end
end

local Text = Q.ReadText

function Q.Trim(value)
	return Text(value) and (value:gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", "")) or ""
end

local function ClientLocale()
	if GetLocale then
		local ok, locale = pcall(GetLocale)
		if ok and Text(locale) and locale:match("^%l%l%u%u$") then
			return locale == "enGB" and "enUS" or locale
		end
	end
end

-- WoW loads one text language per session. Never infer it from the realm, OS, speech or social preferences.
Q.locale = ClientLocale()

-- Use Blizzard's matching UI terms where available. English keeps the add-on's existing wording.
function Q.Text(key, fallback)
	if Q.locale ~= "enUS" then
		return Text(_G[key]) or fallback
	end
	return fallback
end

-- "a||b" is a, a and b (tools/zone_names.py).
local function Unpack(words)
	local names = {}
	for name in (words .. "|"):gmatch("([^|]*)|") do
		names[#names + 1] = name ~= "" and name or names[#names]
	end
	return names
end
for _, list in ipairs({ Q.ZoneNames, Q.ZoneMapNames }) do
	for id, words in pairs(list) do
		list[id] = Unpack(words)
	end
end
Q.ZoneLocales, Q.LegacyOtherZones = Unpack(Q.ZoneLocales), Unpack(Q.LegacyOtherZones)

local column = {}
for index, locale in ipairs(Q.ZoneLocales) do
	column[locale] = index
end

function Q.ZoneLanguage(value)
	if value == "enGB" then
		return "enUS"
	end
	return column[value] and value or "auto"
end

-- The client's language names are readable in its own font. Some languages have only the group finder label.
function Q.LocaleName(locale)
	if not locale then
		return "WoW"
	end
	local code = locale:upper()
	local label = Text(_G["LOCALE_DISPLAY_NAME_" .. code]) or Text(_G[code])
	if label then
		return label
	end
	-- The generic labels alone don't distinguish both Spanish or both Chinese choices.
	local language = Text(_G["LFG_LIST_LANGUAGE_" .. code])
	return language and (language .. " (" .. locale .. ")") or locale
end

------------------------------------------------------------------------------------------------------------------------
-- Stable keys for groups, folds and the last known zone of a quest
------------------------------------------------------------------------------------------------------------------------
-- Keep keys distinct from numeric quest IDs (controller focus and animations use both). Unknown or ambiguous
-- names stay as the original strings. A spelling from another locale can turn up in an old saved setting.
local byName, byClient, byKey, headers = {}, {}, {}, {}
local shared = {}
local function Alias(index, name, key)
	if index[name] == nil then
		index[name] = key
	elseif index[name] ~= key then
		index[name] = false
	end
end

local function Index(id, names)
	local key = "zone:" .. id
	byKey[key] = id
	for index, name in ipairs(names) do
		if Text(name) then
			-- Remember all possible area IDs, including matches through a map alias.
			local previous = byName[name]
			if previous ~= nil and previous ~= key then
				shared[name] = shared[name] or { [byKey[previous]] = true }
				shared[name][id] = true
			end
			Alias(byName, name, key)
			if Q.ZoneLocales[index] == Q.locale then
				Alias(byClient, name, key)
			end
		end
	end
end

Q.OTHER_ZONE = "zone:0"
byKey[Q.OTHER_ZONE] = 0
for id, names in pairs(Q.ZoneNames) do
	if id ~= 0 then
		Index(id, names)
	end
end
for id, names in pairs(Q.ZoneMapNames) do
	Index(id, names)
end

function Q.ZoneKey(name)
	if Text(name) then
		-- "La Masacre" identifies one place in esMX, but two in esES.
		return byClient[name] or byName[name] or name
	end
end

local resolved = {}
function Q.BeginZoneScan()
	wipe(resolved)
end

function Q.LogZone(name, sortKey)
	local key = Q.ZoneKey(name)
	if key and byKey[key] then
		headers[key] = name
	elseif shared[key] then
		-- Forever area headers use 0x40000000 + area ID in game. That encoding is undocumented.
		-- Accept only an area that also matches this spelling. Conflicting or incomplete headers
		-- leave the group unresolved for this scan, even if it has no visible quests.
		local area = Q.Readable(sortKey) and type(sortKey) == "number" and sortKey - 0x40000000
		Alias(resolved, key, area and area > 0 and shared[key][area] and area or false)
	end
	return key
end

-- The area ID of a zone's key; nil for a name that is no area's, or that several have and the quest log doesn't say which.
function Q.ZoneArea(key)
	return byKey[key] or resolved[key] or nil
end

-- The areas (as keys) that share a name, while the quest log doesn't say which one it means; nil for any other key.
function Q.SharedAreas(key)
	return not resolved[key] and shared[key] or nil
end

function Q.MigrateZones(saved)
	local function Folds(old)
		if type(old) ~= "table" then
			return nil
		end
		local folds = {}
		for name, folded in pairs(old) do
			local key = Q.ZoneKey(name)
			for _, other in ipairs(Q.LegacyOtherZones) do
				if name == other then
					key = Q.OTHER_ZONE
					break
				end
			end
			if key and folded then
				folds[key] = true
			end
		end
		return folds
	end
	saved.collapsed = Folds(saved.collapsed)
	saved.collapsedBeforeFocus = Folds(saved.collapsedBeforeFocus)
	if type(saved.zoneOf) == "table" then
		for questID, name in pairs(saved.zoneOf) do
			saved.zoneOf[questID] = Q.ZoneKey(name)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Distinguish shared spellings for display only. Folds, focus and bulk actions keep the original log group.
------------------------------------------------------------------------------------------------------------------------
local function SharedLabel(key, index)
	if not shared[key] or not index then
		return key
	end
	local area = resolved[key]
	if area then
		return Text(Q.ZoneNames[area][index]) or key
	end
	-- Without a unique ID, a translation is still safe if every candidate spells it the same way.
	local agreed
	for id in pairs(shared[key]) do
		local label = Text(Q.ZoneNames[id][index])
		if not label or (agreed and agreed ~= label) then
			return key
		end
		agreed = label
	end
	return agreed or key
end

------------------------------------------------------------------------------------------------------------------------
-- Headings, menus, search and settings previews all use the same label
------------------------------------------------------------------------------------------------------------------------
local areaNames = {}
local function AreaName(id)
	if id > 0 and not areaNames[id] and C_Map and C_Map.GetAreaInfo then
		local ok, name = pcall(C_Map.GetAreaInfo, id)
		if ok then
			areaNames[id] = Text(name)
		end
	end
	return areaNames[id]
end

function Q.ZoneLabel(key)
	local id = byKey[key]
	local chosen = Q.db and Q.db.zoneLanguage
	local client = column[Q.locale]
	if not id then
		return SharedLabel(key, column[chosen] or client)
	end
	local names = Q.ZoneNames[id]
	if column[chosen] and chosen ~= Q.locale and Text(names[column[chosen]]) then
		return names[column[chosen]]
	end
	if id == 0 then
		return Q.Text("OTHER", client and Q.locale ~= "enUS" and names[client] or "Other Quests")
	end
	local header = headers[key]
	local map = Q.ZoneMapNames[id]
	if header and (not client or header == names[client] or (map and header == map[client])) then
		return header
	end
	-- A cached heading from another language, a log still showing English, or a preview without a live quest.
	return AreaName(id) or Text(names[client]) or header or names[column.enUS]
end

-- One of the game's fonts in another size or with an outline, made once: SetFont could do that too, but would leave a single font file, and
-- words in the other scripts would show as boxes. `size` nil: its own. nil if the client can't make it.
local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }
local families = {}
function Q.FontFamily(name, base, size, flags, vertical)
	if families[name] == nil then
		local ok, family = pcall(function()
			local members = {}
			for index, alphabet in ipairs(ALPHABETS) do
				local file, height = base:GetFontObjectForAlphabet(alphabet):GetFont()
				members[index] = { alphabet = alphabet, file = file, height = size or height, flags = flags }
			end
			local made = CreateFontFamily(name, members)
			made:SetJustifyH("LEFT")
			made:SetJustifyV(vertical)
			made:SetShadowOffset(1, -1)
			made:SetShadowColor(0, 0, 0, 1)
			return made
		end)
		families[name] = ok and family or false
	end
	return families[name] or nil
end

-- The tracker's own with an outline. Without it those names keep their shadow.
local function OutlinedFamily()
	return Q.FontFamily("CleanQuestTrackerOutlinedFont", ObjectiveTrackerLineFont, nil, "OUTLINE", "TOP")
end

-- A zone can be in a different script from the rest of the interface. Size the inherited font family in
-- place so WoW can choose glyphs for each alphabet. Older clients can still use the normal sizing helper.
-- `edge` is the text's edge (Q.TextEdge): an outline swaps in an outlined family, and leaving it out later gives the text
-- its own back: `own`, or a zone heading's. A bold heading keeps its shadow, which is what thickens it (T.PaintZone).
function Q.ZoneFont(text, size, edge, own)
	local family = edge == "OUTLINE" and OutlinedFamily() or nil
	if text.qcFamily ~= family then
		text.qcFamily, text.qcSize = family, nil
		Q.Shadow(text) -- the font's own again, before the font is
		text:SetFontObject(family or own or ObjectiveTrackerLineFont)
	end
	if text.qcShadowKind ~= "bold" then
		Q.Shadow(text, edge == "SHADOW" and "deep" or nil)
	end
	if text.SetFontHeight and pcall(text.SetFontHeight, text, size) then
		return
	end
	Q.Font(text, size, edge == "SHADOW" and edge or nil)
end
