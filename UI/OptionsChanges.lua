-- Clean Quest Tracker: reading and changing a setting of the settings window (OptionsPages.lua), what it was before the player changed it,
-- and which are changed but not saved yet (Core/Draft.lua). Everything here takes a setting's entry in O.SETTINGS.
--
-- What is on the pages of a module belongs to the one in use (Themes.lua, Q.IsLook); the rest is the same in all of them. What the player
-- hasn't changed is the module's own, or as the add-on comes. The sizes and gaps of a layout preset are measured from the nearer of the two,
-- so that choosing Compact is one change and not nine.

local _, Q = ...
local O = Q.Options
local D = O.Draw

local SETTINGS = O.SETTINGS
local IN_PRESET = {}
for _, key in ipairs(Q.PRESET_KEYS) do
	IN_PRESET[key] = true
end

------------------------------------------------------------------------------------------------------------------------
-- What is chosen
------------------------------------------------------------------------------------------------------------------------
function O.Get(spec)
	if spec.get then
		return spec.get()
	end
	local value = Q.Get(spec.key and spec.key() or spec.id)
	if spec.kind == "switch" then
		return value and true or false
	end
	return value
end

-- The saved settings for a choice, by their keys.
function O.Values(spec, choice)
	if spec.values then
		return spec.values(choice)
	end
	return { [spec.key and spec.key() or spec.id] = choice }
end

-- The choices of pictures or steps, as they are in the module in use: { choice, name } each.
function O.Options(spec)
	return type(spec.options) == "function" and spec.options() or spec.options
end

-- Whether there is such a setting now: some are only a theme's, and some only go with a choice of another.
function O.Applies(spec)
	return not (spec.theme and not Q.Look()) and (not spec.shown or spec.shown()) and true or false
end

function O.Set(spec, choice)
	Q.SetAll(O.Values(spec, choice))
	D.Changed()
end

------------------------------------------------------------------------------------------------------------------------
-- In words
------------------------------------------------------------------------------------------------------------------------
-- A module by its name; without a key, the one in use.
function O.ModuleName(key)
	key = key or Q.ThemeKey()
	for _, theme in ipairs(Q.THEMES) do
		if theme.key == key then
			return theme.name
		end
	end
end

local function Number(value)
	return ("%g"):format(value)
end

-- What the colour that one comes with is called.
function O.OwnColor(spec)
	return Q.IsLook(spec.id) and "Module default" or "Default"
end

-- What is chosen now, as it is said by itself; `within` a sentence, "off" and "module default" are in small letters.
local function InWords(spec)
	local value = O.Get(spec)
	if spec.switch and not Q.Get(spec.switch) then
		return "Off"
	elseif spec.kind == "slider" then -- as the slider shows it: a module can need more than what is saved
		local least = type(spec.min) == "function" and spec.min() or spec.min
		return (spec.format or Number)(math.max(least, math.min(spec.max, value)))
	elseif spec.kind == "switch" then
		return value and "On" or "Off"
	elseif spec.kind == "colour" then
		if spec.first and value == spec.first[1] then
			return spec.first[2]
		end
		return O.IsChanged(spec) and "Custom colour" or O.OwnColor(spec)
	end
	for _, option in ipairs(O.Options(spec)) do
		if option[1] == value then
			return option[2]
		end
	end
	return spec.id == "background" and Q.FindBackground(value).name or tostring(value)
end

function O.InWords(spec, within)
	local words = InWords(spec)
	if within and (spec.kind == "colour" or spec.kind == "switch" or words == "Off") then
		words = words:sub(1, 1):lower() .. words:sub(2)
	end
	return words
end

-- "Border style, Silver", and the setting: for Undo.
function O.ChangeInWords(spec)
	return spec.long .. ", " .. O.InWords(spec, true), spec
end

-- That, for when a change is made: how it is by then.
function O.ToChange(spec)
	return function()
		return O.ChangeInWords(spec)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- What is new, until the player has seen it
------------------------------------------------------------------------------------------------------------------------
-- By the setting it leads to: the mark that it was told of, and whether the player has found it already: switched one that is on at first off, or
-- one that is off on.
local NEWS = {
	alsoHere = { "toldAlso", function()
		return not Q.db.alsoHere
	end },
	headMap = { "toldMaps", function()
		return Q.Get("showHeadMap") or Q.Get("showQuestMap")
	end },
	scrollBar = { "toldBars", function()
		return Q.Get("scrollBar") ~= Q.defaults.scrollBar
	end },
}
local told = false -- one of them, since the window was opened: the next one waits until it is again
local asked -- [part] = true for each that shows, whatever was told before: the messenger has sent the player to all of them (Messenger.lua)

-- Whether this one (O.PAGES, `news`) is still to be told of: not once it was followed or closed, for good, nor who has found it, and only
-- one at a time, the first on the page.
function O.IsNews(entry)
	if asked then
		return asked[entry.part] or false
	end
	if told then
		return false
	end
	for _, row in ipairs(O.PAGE.general.rows) do
		local news = type(row) == "table" and row.news and NEWS[row.part]
		if news and not (Q.db[news[1]] or news[2]()) then
			return row == entry
		end
	end
	return false
end

function O.Told(part)
	Q.db[NEWS[part][1]] = true -- no setting, so it is saved at once (Draft.lua)
	told = true
	if asked then
		asked[part] = nil
	end
	O.Refresh()
end

function O.NewsAgain()
	told, asked = false, nil
end

-- `more`: those that were followed already since the window opened stay away.
function O.TellAll(more)
	if more and asked then
		return
	end
	asked = {}
	for part in pairs(NEWS) do
		asked[part] = true
	end
end

------------------------------------------------------------------------------------------------------------------------
-- What a line waits for
------------------------------------------------------------------------------------------------------------------------
local PAGE, HOME = {}, {} -- a page by its id; the page a setting belongs to, by the setting's id
-- Of the pages that have it: the one of its part, before an overview.
local function Closer(page, than)
	return not than or than.overview and not page.overview
end
for _, page in ipairs(O.PAGES) do
	PAGE[page.id], page.has = page, {}
	for _, id in ipairs(page.ids) do
		page.has[id] = true
		HOME[id] = Closer(page, HOME[id]) and page or HOME[id]
	end
end
O.PAGE, O.HOME = PAGE, HOME

-- "Requires Show quest icons", and where that is when it isn't on this page.
function O.TurnOn(id)
	local words, home, page = "Requires " .. SETTINGS[id].name, HOME[id], PAGE[O.page]
	if page and page.has[id] then
		return words
	elseif home.group == "tracker" and not (page and page.group == "tracker") then
		return ("%s (%s)"):format(words, O.TRACKER)
	end
	return ("%s (%s page)"):format(words, home.name)
end

-- The same while that switch is off, else nil.
function O.WaitsFor(id)
	return not O.Get(SETTINGS[id]) and O.TurnOn(id) or nil
end

-- What a setting does, as it stands under its name.
function O.Line(spec)
	return type(spec.line) == "function" and spec.line() or spec.line or ""
end

-- Why a setting can do nothing now, or nil.
function O.Why(spec)
	if type(spec.needs) == "function" then
		return spec.needs()
	end
	return spec.needs and O.WaitsFor(spec.needs) or nil
end

-- Whether the open page says that at its top already, for all of it (O.PAGES, `off`).
function O.SaidWhy(spec)
	local page = PAGE[O.page]
	return page ~= nil and page.off ~= nil and page.off == spec.needs
end

------------------------------------------------------------------------------------------------------------------------
-- What the player changed
------------------------------------------------------------------------------------------------------------------------
-- Comfortable or Compact: the one more of the sizes and gaps are as in. `values`: settings by their keys, if not those of the open module.
local function Nearest(values)
	local best, most
	for _, option in ipairs(SETTINGS.preset.options) do
		local preset, same = Q.PRESETS[option[1]], 0
		for key, value in pairs(preset or {}) do
			local is
			if values then
				is = values[key]
			else
				is = Q.Get(key)
			end
			same = same + (is == value and 1 or 0)
		end
		if preset and (not best or same > most) then
			best, most = option[1], same
		end
	end
	return best
end

-- A saved setting as it was before the player changed it.
local function Own(key)
	if key == "zoneSize" then -- as much larger than the quests as it comes, since Text size takes it along
		return math.min(SETTINGS.zoneSize.max, Q.Get("fontSize") + Q.defaults.zoneSize - Q.defaults.fontSize)
	elseif IN_PRESET[key] then
		return Q.PRESETS[Nearest()][key]
	elseif Q.IsLook(key) then
		return Q.Own(key)
	end
	return Q.defaults[key]
end

-- What a slider had before the player moved it.
function O.Usual(spec)
	return Own(spec.key and spec.key() or spec.id)
end

-- The saved settings that one stands for now: Opacity is kept apart for Plain dark and for pictures, and Quest indent with icons and without.
local function InUse(spec)
	return spec.key and { spec.key() } or spec.keys
end

function O.IsChanged(spec)
	if spec.id == "preset" then
		return Nearest() == "compact"
	elseif spec.id == "opacity" and not Q.Get("backdrop") then -- there is nothing it darkens
		return false
	end
	for _, key in ipairs(InUse(spec)) do
		if Q.IsLook(key) and not IN_PRESET[key] then
			if Q.IsChanged(key) then
				return true
			end
		elseif Q.Get(key) ~= Own(key) then
			return true
		end
	end
	return false
end

-- Whether the player changed any setting of a module.
function O.IsModuleChanged(module)
	local changed = false
	Q.WithLook(Q.Resolve(module), function()
		for id, spec in pairs(SETTINGS) do
			changed = changed or HOME[id].group == "module" and O.IsChanged(spec)
		end
	end)
	return changed
end

-- Puts the open module back as it comes, also what has no line just now.
function O.ResetModule()
	D.Change(function()
		Q.ResetModule()
		D.Changed()
	end, O.ModuleName() .. ", reset to default")
end

------------------------------------------------------------------------------------------------------------------------
-- What isn't saved yet
------------------------------------------------------------------------------------------------------------------------
-- By a module's key, and as "tracker" what all of them share: a list of settings, the first on the pages first, in which each is by its id too.
local unsaved = {}
local NOTHING = {}

-- Every setting by its key, as it is now.
local function Values()
	local values = {}
	for key in pairs(Q.defaults) do
		values[key] = Q.Get(key)
	end
	return values
end

-- The settings that differ between `was` and `is`. What was changed by one setting is one change: those that only went along with a layout
-- preset or with the text size aren't in it.
local function Differ(was, is)
	local before, after = Nearest(was), Nearest(is)
	local text = is.fontSize - was.fontSize
	local function Along(key)
		if IN_PRESET[key] and before ~= after and was[key] == Q.PRESETS[before][key] and is[key] == Q.PRESETS[after][key] then
			return true
		end
		return key == "zoneSize" and text ~= 0 and is.zoneSize - was.zoneSize == text
	end
	local module, tracker, seen = {}, {}, {}
	for _, page in ipairs(O.PAGES) do
		for _, id in ipairs(page.ids) do
			local spec = SETTINGS[id]
			if not seen[id] and HOME[id] == page then
				local differs = id == "preset" and before ~= after
				for _, key in ipairs(id == "preset" and NOTHING or spec.keys) do
					differs = differs or was[key] ~= is[key] and not Along(key)
				end
				seen[id] = true
				if differs then
					local list = page.group == "module" and module or tracker
					list[#list + 1], list[id] = spec, true
				end
			end
		end
	end
	return module, tracker
end

-- Finds them anew, after any change. What isn't changed at all costs nothing.
function O.ReadUnsaved()
	unsaved = {}
	local shared = Q.IsSharedDrafted()
	for _, theme in ipairs(Q.THEMES) do
		local key = theme.key
		if Q.IsDrafted(key) or shared then
			local was, is
			Q.WithSaved(key, function()
				was = Values()
			end)
			Q.WithLook(Q.Resolve(key), function()
				is = Values()
				unsaved[key], unsaved.tracker = Differ(was, is)
			end)
			shared = false
		end
	end
end

function O.Unsaved(whose)
	return unsaved[whose] or NOTHING
end

function O.IsUnsaved(spec)
	return O.Unsaved(HOME[spec.id].group == "module" and Q.ThemeKey() or "tracker")[spec.id] == true
end

-- How a setting is saved, in words; and of a colour that colour, if it is one, or that it is those by how hard a quest is.
function O.SavedInWords(spec)
	local words, color, hard
	Q.WithSaved(Q.ThemeKey(), function()
		words = O.InWords(spec, true)
		hard = spec.first and O.Get(spec) == spec.first[1]
		if spec.kind == "colour" and not hard then
			color = Q.Color(spec.id)
		end
	end)
	return words, color, hard
end

-- Puts a setting back to how it is saved, as one change for Undo. What was changed by itself after a layout preset stays, and the text size
-- takes the zone headings along.
function O.PutBackSaved(spec)
	D.Change(function()
		local preset, was, size = spec.id == "preset" and Q.PRESETS[Nearest()], {}, nil
		local keys = {}
		for _, key in ipairs(spec.keys) do
			keys[#keys + 1] = (not preset or preset[key] == Q.Get(key)) and key or nil
		end
		Q.WithSaved(Q.ThemeKey(), function()
			for _, key in ipairs(keys) do
				was[key] = Q.Get(key)
			end
			size = spec.id == "fontSize" and O.Get(spec)
		end)
		Q.SetAll(size and O.Values(spec, size) or was)
		D.Changed()
	end, O.ToChange(spec))
end
