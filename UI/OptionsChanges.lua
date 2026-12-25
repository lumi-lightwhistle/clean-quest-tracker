-- Clean Quest Tracker: reading and saving a setting of the settings window (OptionsPages.lua), what it was before the player changed it,
-- and putting it back. Everything here takes a setting's entry in O.SETTINGS.
--
-- Which settings belong to the theme that is on is Themes.lua's to know (Q.IsLook); the others are the same with every theme. What the
-- player hasn't changed is the theme's own, or as the add-on comes. The sizes and gaps of a layout preset are measured from the nearer of the
-- two, so that choosing Tight is one change and not nine.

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

-- The choices of pictures or steps, as they are with the theme that is on: { choice, name } each.
function O.Options(spec)
	return type(spec.options) == "function" and spec.options() or spec.options
end

-- Whether there is such a setting now: some are only a theme's, and some only go with a choice of another.
function O.Applies(spec)
	return not (spec.theme and not Q.Look()) and (not spec.shown or spec.shown()) and true or false
end

function O.Set(spec, choice)
	if spec.id == "theme" then
		Q.SetTheme(choice)
	else
		Q.SetAll(O.Values(spec, choice))
	end
	D.Changed(spec.light)
end

------------------------------------------------------------------------------------------------------------------------
-- In words
------------------------------------------------------------------------------------------------------------------------
-- The theme that is on, by its name on the Theme page.
function O.ThemeName()
	for _, theme in ipairs(Q.THEMES) do
		if theme.key == Q.ThemeKey() then
			return theme.name
		end
	end
end

local function Number(value)
	return ("%g"):format(value)
end

-- What is chosen now, as Undo and the list of changes say it.
function O.InWords(spec)
	local value = O.Get(spec)
	if spec.kind == "slider" then -- as the slider shows it: a theme can need more than what is saved
		local least = type(spec.min) == "function" and spec.min() or spec.min
		return (spec.format or Number)(math.max(least, math.min(spec.max, value)))
	elseif spec.kind == "switch" then
		return value and "On" or "Off"
	elseif spec.kind == "colour" then
		if spec.first and value == spec.first[1] then
			return spec.first[2]
		end
		return O.IsChanged(spec) and "Custom colour" or Q.Look() and "Theme default" or "Default"
	end
	for _, option in ipairs(O.Options(spec)) do
		if option[1] == value then
			return option[2]
		end
	end
	return spec.id == "background" and Q.FindBackground(value).name or tostring(value)
end

-- "Border style, Silver", for Undo.
function O.ChangeInWords(spec)
	local words = O.InWords(spec)
	if spec.kind == "colour" or spec.kind == "switch" then
		words = words:sub(1, 1):lower() .. words:sub(2)
	end
	return spec.long .. ", " .. words
end

------------------------------------------------------------------------------------------------------------------------
-- What a line waits for
------------------------------------------------------------------------------------------------------------------------
local PAGE, HOME = {}, {} -- a page by its id; the page a setting belongs to, by the setting's id
for _, page in ipairs(O.PAGES) do
	if page.id then
		PAGE[page.id] = page
		for _, row in ipairs(page.rows) do
			local id = type(row) == "table" and row[1] or row
			if type(id) == "string" and page.id ~= "colours" then
				HOME[id] = HOME[id] or page
			end
		end
	end
end
for _, page in ipairs(O.PAGES) do
	for _, id in ipairs(page.id == "colours" and page.rows or {}) do
		HOME[id] = HOME[id] or page
	end
end
for id, spec in pairs(SETTINGS) do
	HOME[id] = spec.home and PAGE[spec.home] or HOME[id]
end
O.PAGE, O.HOME = PAGE, HOME

-- "Requires Show quest icons", and where that is when it isn't on this page.
function O.TurnOn(id)
	local words = "Requires " .. (SETTINGS[id].asked or SETTINGS[id].name)
	for _, row in ipairs(O.page and PAGE[O.page] and PAGE[O.page].rows or {}) do
		if row == id then
			return words
		end
	end
	return ("%s (%s page)"):format(words, HOME[id].name)
end

-- The same while that switch is off, else nil.
function O.WaitsFor(id)
	local value = O.Get(SETTINGS[id])
	return (not value or value == "off") and O.TurnOn(id) or nil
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

------------------------------------------------------------------------------------------------------------------------
-- What the player changed
------------------------------------------------------------------------------------------------------------------------
-- Comfortable or Compact: the one more of the sizes and gaps are as in.
local function Nearest()
	local best, most
	for _, option in ipairs(SETTINGS.preset.options) do
		local preset, same = Q.PRESETS[option[1]], 0
		for key, value in pairs(preset or {}) do
			same = same + (Q.db[key] == value and 1 or 0)
		end
		if preset and (not best or same > most) then
			best, most = option[1], same
		end
	end
	return best
end

-- A saved setting as it was before the player changed it.
local function Own(key)
	if Q.IsLook(key) then
		return Q.Own(key)
	elseif key == "zoneSize" then -- as much larger than the quests as it comes, since Text size takes it along
		return math.min(SETTINGS.zoneSize.max, Q.db.fontSize + Q.defaults.zoneSize - Q.defaults.fontSize)
	elseif IN_PRESET[key] then
		return Q.PRESETS[Nearest()][key]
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
	if spec.id == "theme" then
		return false
	elseif spec.id == "preset" then
		return Nearest() == "compact"
	elseif spec.id == "opacity" and not Q.Get("backdrop") then -- there is nothing it darkens
		return false
	end
	for _, key in ipairs(InUse(spec)) do
		if Q.IsLook(key) then
			if Q.IsChanged(key) then
				return true
			end
		elseif Q.db[key] ~= Own(key) then
			return true
		end
	end
	return false
end

-- The settings the player changed, in the order of the pages: those of the theme that is on, and those of all themes.
function O.Changes()
	local mine, all, seen = {}, {}, {}
	for _, page in ipairs(O.PAGES) do
		for _, row in ipairs(page.rows or {}) do
			local id = type(row) == "table" and row[1] or row
			local spec = SETTINGS[id]
			if spec and HOME[id] == page and not seen[id] and O.Applies(spec) and O.IsChanged(spec) then
				local list = Q.IsLook(spec.keys[1]) and mine or all
				list[#list + 1], seen[id] = spec, true
			end
		end
	end
	return mine, all
end

-- Puts settings back to what they were, as one change that Undo calls `words`. With `theme` all of the theme's go back, also those that have
-- no line just now: nothing of what the player changed in it comes up again later.
function O.Reset(specs, words, theme)
	D.Change(function()
		local wanted = {}
		for _, spec in ipairs(specs) do
			wanted[spec.id] = true
		end
		if wanted.preset then -- what the player set apart from it stays
			for key, value in pairs(Q.PRESETS.compact) do
				if Q.db[key] == value then
					Q.db[key] = Q.PRESETS.comfortable[key]
				end
			end
		end
		if wanted.fontSize then
			Q.SetAll(O.Values(SETTINGS.fontSize, Own("fontSize")))
		end
		for _, spec in ipairs(specs) do
			if spec.id ~= "preset" and spec.id ~= "fontSize" then
				local look, values = {}, {}
				for _, key in ipairs(InUse(spec)) do
					if Q.IsLook(key) then
						look[#look + 1] = key
					else
						values[key] = Own(key)
					end
				end
				Q.SetAll(Q.OwnValues(look))
				Q.SetAll(values)
			end
		end
		if theme then
			Q.SetAll(Q.OwnValues(Q.LOOK_KEYS))
		end
		D.Changed()
	end, words)
end
