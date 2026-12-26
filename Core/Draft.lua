-- Clean Quest Tracker: what the settings window changes before it is saved. While the window is open it works on a draft: the saved settings
-- with the player's changes laid over them. The tracker in the window shows the draft; the real one reads what is saved, and gets the changes
-- with Q.SaveDraft. Closing the window without that drops them.
--
-- Everything the window runs is run in the draft (Q.InDraft): there Q.db is the draft's, and Q.Get, Q.Color, Q.Set and the rest go by it.
-- Everything else, the tracker's own events and drawing, never sees it. What the window does to the real tracker it does with Q.InSaved.
-- Of its frames that is seen to where they are made (O.CreateFrame in OptionsMotion.lua).
--
-- How large the tracker is on the screen can't be shown on a picture, so those settings (LIVE) are tried on the real tracker, and put back if
-- they aren't saved.

local _, Q = ...

local LIVE = { scale = true, width = true, maxHeight = true, autoHeight = true }

local draft -- nil while there is none:
--   saved    the saved settings
--   over     what is changed of those, by key; `themes`, the modules' changes, it has a copy of
--   lent     how the LIVE ones are saved, while another value is tried; `shows`: those the real tracker was last drawn with
--   base     a snapshot of what is saved, to tell what a command or the tracker itself saves meanwhile (Sync)
--   look     the look it is in (Q.Resolve)
local inside = false -- what runs now runs in the draft
local outside -- the look of the real tracker, meanwhile

local function Entry(themes, theme)
	local entry = themes[theme]
	return entry and next(entry.changes) and { changes = Q.CopyValue(entry.changes) } or nil
end

local function CopyThemes(themes)
	local copy = {}
	for theme in pairs(themes) do
		copy[theme] = Entry(themes, theme)
	end
	return copy
end

local db = setmetatable({}, {
	__index = function(_, key)
		if key == "themes" then
			return draft.themes
		end
		local value = draft.over[key]
		if value == nil then
			return draft.saved[key]
		end
		return value
	end,
	__newindex = function(_, key, value)
		local saved, lent = draft.saved, draft.lent
		if key == "themes" then
			draft.themes = value
		elseif LIVE[key] then
			if lent[key] == nil then
				lent[key] = saved[key]
			end
			if lent[key] == value then
				lent[key] = nil
			end
			saved[key], draft.base.settings[key] = value, value
		elseif Q.defaults[key] == nil then -- no setting: a zone that is folded
			saved[key] = value
		elseif value == saved[key] then
			draft.over[key] = nil
		else
			draft.over[key] = value
		end
	end,
})

-- What something else saved meanwhile (a command, the tracker's own menu, its corner that was dragged) is so in the draft as well. Returns
-- whether there was any.
local function Sync()
	local base, found = draft.base, false
	for key in pairs(Q.defaults) do
		local value = draft.saved[key]
		if base.settings[key] ~= value then
			base.settings[key], draft.over[key], draft.lent[key], found = value, nil, nil, true
		end
	end
	local themes = draft.saved.themes
	for _, list in ipairs({ themes, base.themes }) do
		for theme in pairs(list) do
			local was, is = base.themes[theme], themes[theme]
			if not Q.SameTheme(was, is) then
				was, is, found = was and was.changes or {}, is and is.changes or {}, true
				local entry = draft.themes[theme] or { changes = {} }
				draft.themes[theme] = entry
				for _, changes in ipairs({ was, is }) do
					for key in pairs(changes) do
						if was[key] ~= is[key] then
							entry.changes[key] = is[key]
						end
					end
				end
			end
		end
	end
	if found then
		base.themes = CopyThemes(themes)
	end
	return found
end

------------------------------------------------------------------------------------------------------------------------
-- In it and out of it
------------------------------------------------------------------------------------------------------------------------
local function Enter()
	local other = Sync()
	outside = Q.SwapLook(draft.look)
	Q.db, inside = db, true
	if other then
		Q.ReadLook()
	end
end

local function Leave()
	draft.look = Q.SwapLook(outside)
	Q.db, inside, outside = draft.saved, false, nil
end

-- Runs act(...) in the draft, and returns what it does. Without one it is simply run.
function Q.InDraft(act, ...)
	if inside or not draft then
		return act(...)
	end
	Enter()
	local ok, result = pcall(act, ...)
	if inside then -- act can end it
		Leave()
	end
	if not ok then
		error(result, 0)
	end
	return result
end

-- The other way round: what is for the real tracker.
function Q.InSaved(act, ...)
	if not inside then
		return act(...)
	end
	Leave()
	local ok, result = pcall(act, ...)
	if draft then
		Enter()
	end
	if not ok then
		error(result, 0)
	end
	return result
end

------------------------------------------------------------------------------------------------------------------------
-- Its beginning and end
------------------------------------------------------------------------------------------------------------------------
local function Shows()
	local shows = {}
	for key in pairs(LIVE) do
		shows[key] = draft.saved[key]
	end
	return shows
end

function Q.BeginDraft()
	if not draft then
		draft = { saved = Q.db, over = {}, lent = {}, themes = CopyThemes(Q.db.themes), base = Q.Snapshot() }
		draft.look, draft.shows = Q.Resolve(Q.db.theme), Shows()
	end
end

-- Whether the real tracker has to be drawn again for what is tried on it, or no longer is.
function Q.TakeTried()
	if not draft then
		return false
	end
	local shows, other = Shows(), false
	for key, value in pairs(shows) do
		other = other or draft.shows[key] ~= value
	end
	draft.shows = shows
	return other
end

-- What was tried on the real tracker goes back.
local function PutBackTried()
	for key, value in pairs(draft.lent) do
		draft.saved[key], draft.base.settings[key] = value, value
	end
	draft.lent = {}
end

-- Drops what isn't saved. Returns whether the real tracker has to be drawn again.
function Q.EndDraft()
	if not draft then
		return false
	end
	if inside then
		Leave()
	end
	PutBackTried()
	local other = Q.TakeTried()
	draft = nil
	return other
end

------------------------------------------------------------------------------------------------------------------------
-- What is in it that isn't saved
------------------------------------------------------------------------------------------------------------------------
function Q.HasDraft()
	return draft ~= nil
end

-- The module that the real tracker uses.
function Q.SavedTheme()
	return Q.InSaved(Q.ThemeKey)
end

-- Runs act() with what is saved of `module`.
function Q.WithSaved(module, act)
	Q.InSaved(function()
		local look = Q.Resolve(module)
		Q.WithSettings(draft and draft.lent or {}, Q.WithLook, look, act)
	end)
end

-- Whether something of a module isn't saved, and whether something is not that all of them share.
function Q.IsDrafted(module)
	if draft and module == "original" then
		for key in pairs(draft.over) do
			if Q.IsLook(key) then
				return true
			end
		end
	end
	return draft ~= nil and not Q.IsSameModule(module, draft.themes[module], draft.saved.themes[module])
end

function Q.IsSharedDrafted()
	for key in pairs(draft and draft.over or {}) do
		if key ~= "theme" and not Q.IsLook(key) then
			return true
		end
	end
	return draft ~= nil and next(draft.lent) ~= nil
end

-- Whether a setting is one of those that the real tracker shows already.
function Q.IsTried(key)
	return LIVE[key] == true
end

------------------------------------------------------------------------------------------------------------------------
-- Saving it, and dropping it. All of this in the draft, and the caller draws the real tracker.
------------------------------------------------------------------------------------------------------------------------
-- What of the settings themselves belongs to one of `modules` (by their keys), or to all of them: Original's are there too.
local function Belongs(key, modules)
	return key ~= "theme" and (not Q.IsLook(key) or modules.original)
end

local function Keys(values)
	local keys = {}
	for key in pairs(values) do
		keys[#keys + 1] = key
	end
	return keys
end

-- Saves what is changed in `modules` ({ key = true }) and in what they share, and has the real tracker use `use`. The draft stays as it is.
-- Returns what Q.TakeSaveBack needs.
function Q.SaveDraft(modules, use)
	local saved, over, module = draft.saved, draft.over, Q.ThemeKey()
	local before = { lent = draft.lent }
	local snapshot = Q.InSaved(Q.Snapshot)
	for _, key in ipairs(Keys(over)) do
		if Belongs(key, modules) then
			saved[key] = over[key]
		end
	end
	draft.lent = {}
	for theme in pairs(modules) do
		if theme ~= "original" then
			saved.themes[theme] = Entry(draft.themes, theme)
		end
	end
	saved.theme = use
	Q.InSaved(function()
		Q.ReadLook()
		before.was = Q.ChangedSince(snapshot)
	end)
	Q.SetTheme(module)
	return before
end

-- What is saved is as it was before that, and the draft stays as it is: so it isn't saved again.
function Q.TakeSaveBack(before)
	local now = Q.Snapshot()
	if before.was then
		Q.InSaved(Q.PutBack, before.was)
	end
	Q.Restore(now)
	for key, value in pairs(before.lent) do
		if draft.saved[key] ~= value then
			draft.lent[key] = value
		end
	end
end

-- What is changed in the draft, for Q.PutBackDraft: that and nothing of what is saved, so what the tracker saves meanwhile (its place, a zone
-- that is folded) stays.
function Q.CopyDraft()
	local own = { themes = CopyThemes(draft.themes) }
	for key, value in pairs(draft.over) do
		own[key] = value
	end
	for key in pairs(draft.lent) do
		own[key] = draft.saved[key]
	end
	return own
end

function Q.PutBackDraft(own)
	draft.over = {}
	PutBackTried()
	for key, value in pairs(own) do
		db[key] = value
	end
	Q.ReadLook()
end

-- Drops what is changed in a module and in what they share.
function Q.DropDraft(module)
	for _, key in ipairs(Keys(draft.over)) do
		if Belongs(key, { [module] = true }) then
			draft.over[key] = nil
		end
	end
	PutBackTried()
	if module ~= "original" then
		draft.themes[module] = Entry(draft.saved.themes, module)
	end
	Q.ReadLook()
end

-- Drops all there is, and returns whether that was anything.
function Q.DropDrafts()
	local any = next(draft.over) ~= nil or next(draft.lent) ~= nil
	for _, theme in ipairs(Q.THEMES) do
		any = any or Q.IsDrafted(theme.key)
	end
	draft.over = {}
	PutBackTried()
	draft.themes = CopyThemes(draft.saved.themes)
	Q.ReadLook()
	return any
end

-- The settings are written as the game is left: what was only tried isn't among them.
local leaving = CreateFrame("Frame")
leaving:RegisterEvent("PLAYER_LOGOUT")
leaving:SetScript("OnEvent", Q.EndDraft)
