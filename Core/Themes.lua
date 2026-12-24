-- Clean Quest Tracker: themes, and the look the tracker is drawn in (the Theme page). A theme is a starting point: its own
-- colours, border, background, text edge and quest icons. The player can change any of it, and each theme keeps what was
-- changed in it, so trying another never loses anything. Choosing one never turns the Background or the Border on or off:
-- a theme has to look right with both, either or neither.
--
-- Original is the add-on itself: its settings are the plain ones in Q.db, and it starts from Q.defaults. Another theme has
-- an entry in LOOKS, and one in Q.db.themes once it is used: `changes`, what the player changed in it, and `base`, what it
-- took over from Original the first time it was chosen, for everything it has no say in itself.
--
-- Drawing works none of that out. The look in use is one ready table, made again only when a setting changes
-- (Q.ReadLook). Ask Q.Get(key) for a setting and Q.Color(key) for a colour; the settings window draws its samples in other
-- looks with Q.WithLook.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- What belongs to a look: each theme has its own of these. Every other setting is the same in all of them.
------------------------------------------------------------------------------------------------------------------------
local COLORS = { "colorZone", "colorCount", "colorTitle", "colorObjective", "colorBar", "colorDone", "colorUntracked",
	"colorBadge", "colorSearch" }
local OTHERS = { "difficulty", "boldZones", "poiStyle", "textEdge", "backdrop", "background", "opacity", "pictureOpacity",
	"backgroundStrength", "backgroundSpeed", "border", "borderFinish", "borderWeight", "cornerSize", "padding" }
local KEYS, IN_LOOK = {}, {}
for _, list in ipairs({ COLORS, OTHERS }) do
	for _, key in ipairs(list) do
		KEYS[#KEYS + 1], IN_LOOK[key] = key, true
	end
end

-- Settings that are one choice to the player together with another: a title colour or by difficulty, a background or none, a
-- border or none (at that value of the other, this one doesn't count), and the darkness of plain dark and of pictures.
local TOGETHER = { colorTitle = { "difficulty", true }, background = { "backdrop", false }, borderFinish = { "border", false },
	opacity = { "pictureOpacity" } }

------------------------------------------------------------------------------------------------------------------------
-- Moonglow: moonlight on silver over a night sky. Its art is Media\Moon* (tools/moonglow.py). What was picked and why:
-- docs/decisions/themes.md.
--
-- `starts` are its own values for the settings above. The colours that carry meaning (finished, untracked and searched
-- for) it leaves as the player had them. `colors` answer Q.Color too, but only a theme has them: they aren't settings.
------------------------------------------------------------------------------------------------------------------------
local LOOKS = {
	moonglow = {
		starts = {
			colorZone = "f1f5ff", -- the zone you're in, lit
			colorCount = "aab8d8",
			colorTitle = "e6ecfb",
			colorObjective = "b9c3da",
			colorBar = "a9bff5",
			colorBadge = "b7c6ea",
			boldZones = false,
			poiStyle = "moon",
			textEdge = "outline",
			background = "stardust",
			borderFinish = "silver",
		},
		colors = {
			zoneShade = "b4c2e4", -- every other zone, in shade
			zoneLine = "ffffff", -- the line under a zone, over a silver picture
			goalCount = "eef3ff", -- the 3/9 in a goal, brighter than its words
			goalDone = "767e92", -- a finished goal's words, beside the game's tick
			badgeNumber = "eef3ff",
			title = "f1f5ff", -- the Quests title
			icon = "c3d0f0", -- the Quests bar's icons, the scrollbar and the unlock controls
			iconLit = "ffffff",
			rule = "bed0f5", -- thin lines, halos and the silver border's light
			barStart = "4a68c4", -- a progress bar rises from this, through colorBar, to barTip
			barTip = "ffffff",
			barTrack = "03060f",
			strip = "0e162c", -- behind the Quests bar while searching
			hoverLight = "a9c0f8", -- behind the quest under the mouse (TrackerHover.lua)
			hoverBright = "e6eeff",
			-- Quest names, by the game's own difficulty (Enum.RelativeContentDifficulty, 0 to 4).
			difficulty0 = "9aa0ad",
			difficulty1 = "8fd9a4",
			difficulty2 = "f5e08e",
			difficulty3 = "ffab78",
			difficulty4 = "ff8088",
		},
	},
}

-- Theme colours that go with one of the player's. While that one is the theme's own, so are these; once it is changed
-- they are made from it: { which, a colour to mix in, how much of that }.
local FOLLOWS = {
	zoneShade = { "colorZone", "1a2038", 0.26 },
	zoneLine = { "colorZone", "ffffff", 0 },
	goalCount = { "colorObjective", "ffffff", 0.75 },
	goalDone = { "colorObjective", "0e162c", 0.4 },
	badgeNumber = { "colorBadge", "ffffff", 0.75 },
	barStart = { "colorBar", "060a18", 0.45 },
	barTip = { "colorBar", "ffffff", 0.7 },
}

-- In the order the settings show them; `note` is what a card says while nothing is changed.
Q.THEMES = {
	{ key = "original", name = "Original", note = "Gold and bronze" },
	{ key = "moonglow", name = "Moonglow", note = "Moonlit silver" },
}

-- The edge of the tracker's text, in the order the settings show them. `flags` is what Q.Font and Q.ZoneFont take; the
-- first leaves each font as the game made it.
Q.TEXT_EDGES = {
	{ key = "game", name = "Game default" }, -- Blizzard's own thin shadow
	{ key = "shadow", name = "Deep shadow", flags = "SHADOW" },
	{ key = "outline", name = "Outline", flags = "OUTLINE" },
}
local EDGES = {}
for _, edge in ipairs(Q.TEXT_EDGES) do
	EDGES[edge.key] = edge
end

------------------------------------------------------------------------------------------------------------------------
-- Making a look
------------------------------------------------------------------------------------------------------------------------
local NOTHING = {}

-- What is saved for a theme: its `changes` or its `base`.
local function Saved(theme, part)
	local entry = Q.db and Q.db.themes and Q.db.themes[theme]
	return entry and entry[part] or NOTHING
end

-- A setting as it is in Original.
local function Plain(key)
	local value = Q.db and Q.db[key]
	if value == nil then
		value = Q.defaults[key]
	end
	return value
end

-- A setting as `theme` has it before the player changes it there.
local function Start(theme, key)
	local own = LOOKS[theme]
	if not own then
		return Q.defaults[key]
	end
	local value = own.starts[key]
	if value == nil then
		value = Saved(theme, "base")[key]
	end
	if value == nil then
		value = Plain(key) -- a theme never chosen yet
	end
	return value
end

-- `color` with some of another colour in it.
local function Mix(color, hex, share)
	local other = Q.HexColor(hex)
	local function Part(channel)
		return math.floor((color[channel] + (other[channel] - color[channel]) * share) * 255 + 0.5)
	end
	return Q.HexColor(("%02x%02x%02x"):format(Part("r"), Part("g"), Part("b")))
end

-- The look of `theme`, ready to draw with: every setting above by its key, `theme` (its key), `own` (its entry in LOOKS;
-- nil for Original), `flags` (the text edge's) and `colors`, tables as Q.Color hands them out. `trial` is a table of
-- settings to try in it.
function Q.Resolve(theme, trial)
	local own = LOOKS[theme or ""]
	theme = own and theme or "original"
	local changes = own and Saved(theme, "changes")
	local look, colors = { theme = theme, own = own }, {}
	for _, key in ipairs(KEYS) do
		local value = trial and trial[key]
		if value == nil then
			if changes then
				value = changes[key]
			else
				value = Plain(key)
			end
		end
		if value == nil then
			value = Start(theme, key)
		end
		look[key] = value
	end
	local edge = EDGES[look.textEdge] or EDGES[Start(theme, "textEdge")] or EDGES.game
	look.textEdge, look.flags = edge.key, edge.flags
	for _, key in ipairs(COLORS) do
		colors[key] = Q.HexColor(look[key]) or Q.HexColor(Start(theme, key)) or Q.HexColor(Q.defaults[key])
	end
	if own then
		for key, hex in pairs(own.colors) do
			local follow = FOLLOWS[key]
			if follow and look[follow[1]] ~= own.starts[follow[1]] then
				colors[key] = Mix(colors[follow[1]], follow[2], follow[3])
			else
				colors[key] = Q.HexColor(hex)
			end
		end
	else
		colors.rule = Q.HexColor(LOOKS.moonglow.colors.rule) -- for the silver border and the moon icons, which any theme can have
	end
	look.colors = colors
	return look
end

------------------------------------------------------------------------------------------------------------------------
-- The look in use
------------------------------------------------------------------------------------------------------------------------
local now = Q.Resolve()

-- Makes it again from the saved settings. Q.Set and Q.Apply do it by themselves.
function Q.ReadLook()
	now = Q.Resolve(Q.db and Q.db.theme)
end

-- A setting, as the theme that is on has it.
function Q.Get(key)
	local value = now[key]
	if value == nil then
		return Q.db[key]
	end
	return value
end

-- The colour for a colour setting (colorZone, colorBar...) or one of a theme's own: r, g, b and a `reverse`, the lighter
-- shade Blizzard's line code uses while the mouse is over a quest.
function Q.Color(key)
	return now.colors[key]
end

-- The theme that is on, or nil for Original (and for a name this version doesn't know). Its `colors` say what it draws in
-- a way of its own; everything else about a look is a setting.
function Q.Look()
	return now.own
end

-- Its key in Q.THEMES.
function Q.ThemeKey()
	return now.theme
end

-- Whether a theme is on that has a colour of its own for `key`.
function Q.HasThemeColor(key)
	return now.own ~= nil and now.own.colors[key] ~= nil
end

-- The edge of the tracker's text: what Q.Font and Q.ZoneFont take as `flags`.
function Q.TextEdge()
	return now.flags
end

-- Runs `draw` as if `look` (Q.Resolve) were in use: the settings window's samples are drawn with the tracker's own code.
function Q.WithLook(look, draw, ...)
	local before = now
	now = look
	local ok, problem = pcall(draw, ...)
	now = before
	if not ok then
		error(problem, 0)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Changing it
------------------------------------------------------------------------------------------------------------------------
-- What a setting is in the theme that is on before the player changes it there: the theme's own.
function Q.Own(key)
	return Start(now.theme, key)
end

-- The saved entry of a theme, made when it is first needed.
local function Entry(theme)
	local themes = Q.db.themes
	themes[theme] = themes[theme] or {}
	themes[theme].changes = themes[theme].changes or {}
	return themes[theme]
end

-- Puts a theme on. The first time, it takes over from Original what it has no say in itself, such as the Background and
-- the Border being on or off. From then on neither changes the other.
function Q.SetTheme(theme)
	if LOOKS[theme or ""] then
		local entry = Entry(theme)
		if not entry.base then
			entry.base = {}
			for _, key in ipairs(KEYS) do
				if LOOKS[theme].starts[key] == nil then
					entry.base[key] = Plain(key)
				end
			end
		end
	end
	Q.db.theme = theme
	Q.ReadLook()
end

local function Put(key, value)
	if now.own and IN_LOOK[key] then
		if value == Start(now.theme, key) then
			value = nil -- as the theme has it: no change
		end
		Entry(now.theme).changes[key] = value
	else
		Q.db[key] = value
	end
end

-- Saves a setting: one that belongs to a look, with the theme that is on. (The theme itself: Q.SetTheme.)
function Q.Set(key, value)
	Put(key, value)
	if IN_LOOK[key] then
		Q.ReadLook()
	end
end

-- The same for several at once.
function Q.SetAll(values)
	for key, value in pairs(values) do
		Put(key, value)
	end
	Q.ReadLook()
end

-- Whether the player changed a setting of the look from how the theme has it; for one that is a choice together with another,
-- whether that choice is a different one.
function Q.IsChanged(key)
	local with = TOGETHER[key]
	if with then
		local is = Q.Get(with[1])
		if is ~= Q.Own(with[1]) then
			return true
		elseif is == with[2] then
			return false
		end
	end
	return Q.Get(key) ~= Q.Own(key)
end

-- Settings as the theme has them (for Q.SetAll), with those they are one choice with.
function Q.OwnValues(keys)
	local values = {}
	for _, key in ipairs(keys) do
		values[key] = Q.Own(key)
		if TOGETHER[key] then
			values[TOGETHER[key][1]] = Q.Own(TOGETHER[key][1])
		end
	end
	return values
end

------------------------------------------------------------------------------------------------------------------------
-- Taking a change back (Undo in the settings window)
------------------------------------------------------------------------------------------------------------------------
local WITH = { "collapsed", "collapsedBeforeFocus" } -- what Reset to defaults changes that isn't a setting

local function Copy(values)
	local copy = {}
	for key, value in pairs(values or NOTHING) do
		copy[key] = value
	end
	return copy
end

-- Every setting as it is now, for Q.ChangedSince.
function Q.Snapshot()
	local settings, themes = {}, {}
	for key in pairs(Q.defaults) do
		settings[key] = Q.db[key]
	end
	for _, key in ipairs(WITH) do
		settings[key] = Q.db[key]
	end
	for theme, entry in pairs(Q.db.themes) do
		themes[theme] = { changes = Copy(entry.changes), base = entry.base and Copy(entry.base) }
	end
	return { settings = settings, themes = themes }
end

local function Same(one, other)
	for key, value in pairs(one or NOTHING) do
		if (other or NOTHING)[key] ~= value then
			return false
		end
	end
	return true
end

local function SameTheme(one, other)
	return one and other and Same(one.changes, other.changes) and Same(other.changes, one.changes)
		and Same(one.base, other.base) and Same(other.base, one.base)
end

-- What was changed since a snapshot was taken, as it was then; nil when nothing was. Q.PutBack puts just that back, and
-- leaves alone whatever else happened (the tracker moved, a zone folded).
local UNSET = {} -- stands for a setting that had no value
function Q.ChangedSince(snapshot)
	local was = { settings = {}, themes = {} }
	local function Compare(key)
		local before = snapshot.settings[key]
		if before ~= Q.db[key] then
			was.settings[key] = before == nil and UNSET or before
		end
	end
	for key in pairs(Q.defaults) do
		Compare(key)
	end
	for _, key in ipairs(WITH) do
		Compare(key)
	end
	for _, list in ipairs({ snapshot.themes, Q.db.themes }) do
		for theme in pairs(list) do
			local before = snapshot.themes[theme]
			if not SameTheme(before, Q.db.themes[theme]) then
				was.themes[theme] = before or false
			end
		end
	end
	return (next(was.settings) or next(was.themes)) and was or nil
end

-- Two changes, one after the other, as one: how it all was before the first; nil when it is so again.
function Q.JoinChanges(first, second)
	local was = { settings = {}, themes = {} }
	for _, one in ipairs({ second, first }) do -- so the first one's have the last word
		for key, value in pairs(one.settings) do
			was.settings[key] = value
		end
		for theme, entry in pairs(one.themes) do
			was.themes[theme] = entry
		end
	end
	for key, value in pairs(was.settings) do
		if value == Q.db[key] or value == UNSET and Q.db[key] == nil then
			was.settings[key] = nil
		end
	end
	for theme, entry in pairs(was.themes) do
		local now = Q.db.themes[theme]
		if SameTheme(entry, now) or not entry and not now then
			was.themes[theme] = nil
		end
	end
	return (next(was.settings) or next(was.themes)) and was or nil
end

function Q.PutBack(was)
	for key, value in pairs(was.settings) do
		if value == UNSET then
			value = nil
		end
		Q.db[key] = value
	end
	for theme, entry in pairs(was.themes) do
		Q.db.themes[theme] = entry and { changes = Copy(entry.changes), base = entry.base and Copy(entry.base) } or nil
	end
	Q.ReadLook()
end

------------------------------------------------------------------------------------------------------------------------
-- The text edge on text that is drawn as its font is, at no size of ours (the Quests title, a zone's count): gives it the
-- chosen edge or, after one, its font back. `font` names that font. The title's can change size while playing (Edit Mode's
-- text size for the game's tracker), and the edge follows. A font brings its colour along, so set the colour after this.
------------------------------------------------------------------------------------------------------------------------
function Q.PaintEdge(text, font)
	local edge = now.flags
	if not edge and not text.qcEdge then
		return -- never had one: as the game made it
	end
	local _, size = _G[font]:GetFont()
	if text.qcEdge == edge and text.qcEdgeSize == size then
		return
	end
	text.qcEdge, text.qcEdgeSize = edge, size
	Q.Shadow(text) -- the font's own again, before the font is
	-- By way of another font: the text still names this one, so the client could take setting it again for no change.
	text:SetFontObject("GameFontNormal")
	text:SetFontObject(font)
	if edge then
		text.qcSize = nil -- not the size Q.Font last gave it
		Q.Font(text, size, edge)
	end
end
