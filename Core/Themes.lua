-- Clean Quest Tracker: themes, and the look the tracker is drawn in. A theme is a ready-made kit: a title
-- picture, headings, colours, a border, a background and quest icons that belong together. The player can change any part of it,
-- and each theme keeps what was changed in it, so trying another never loses anything.
--
-- Themes are off until the player turns one on. Without one it is the plain tracker ("original" in the saved settings): its
-- settings are the plain ones in Q.db, it starts from Q.defaults, and no theme changes them. A theme has an entry in LOOKS, and
-- one in Q.db.themes once it is used: `changes`, what the player changed in it, and `base`, what it took over from the plain
-- tracker the first time it was chosen, for everything it has no say in itself.
--
-- Drawing works none of that out. The look in use is one ready table, made again only when a setting changes
-- (Q.ReadLook). Ask Q.Get(key) for a setting and Q.Color(key) for a colour; the settings window draws its samples in other
-- looks with Q.WithLook.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- What belongs to a look: each theme has its own of these. Every other setting is the same in all of them.
------------------------------------------------------------------------------------------------------------------------
local COLORS = { "colorHead", "colorZone", "colorCount", "colorTitle", "colorObjective", "colorBar", "colorDone", "colorUntracked",
	"colorBadge", "colorSearch" }
local OTHERS = { "titlePicture", "headMap", "questMap", "difficulty", "boldZones", "poiStyle", "textEdge", "backdrop", "background",
	"opacity", "pictureOpacity", "backgroundStrength", "backgroundSpeed", "border", "borderFinish", "borderWeight", "cornerSize", "padding",
	"effect", "effectStrength", "effectPlace", "focusEffect" }
local KEYS, IN_LOOK = {}, {}
for _, list in ipairs({ COLORS, OTHERS }) do
	for _, key in ipairs(list) do
		KEYS[#KEYS + 1], IN_LOOK[key] = key, true
	end
end
Q.LOOK_KEYS = KEYS

-- Settings that are one choice to the player together with another: a title colour or by difficulty, a background or none, a
-- border or none. At that value of the other, this one doesn't count.
local TOGETHER = { colorTitle = { "difficulty", true }, background = { "backdrop", false }, borderFinish = { "border", false } }

------------------------------------------------------------------------------------------------------------------------
-- The themes. What was picked and why: docs/decisions/themes.md. The pictures and lines that come with them (title, headings,
-- light) are in UI/FrameTheme.lua, by the same keys.
--
-- `starts` are a theme's own values for the settings above; the colours it leaves out stay as the player had them. `colors`
-- answer Q.Color too, but only a theme has them: they aren't settings. `follows`: see FOLLOWS.
------------------------------------------------------------------------------------------------------------------------
local LOOKS = {
	-- An old map of the world: gold on near-black brown.
	adventurer = {
		starts = {
			titlePicture = "adventurer",
			headMap = 0.6,
			questMap = 0.3,
			colorHead = "ffd100",
			colorZone = "ffd100", -- the zone you're in
			colorCount = "ede6d6",
			colorTitle = "ffd100",
			colorObjective = "cccccc",
			colorBar = "1f9eff",
			colorBadge = "d9b86e",
			colorSearch = "4fd1b5",
			difficulty = true,
			boldZones = false,
			poiStyle = "compass", -- only there with this theme (TrackerIcons.lua)
			textEdge = "shadow",
			backdrop = true,
			background = "lamplight",
			pictureOpacity = 0.86,
			backgroundStrength = 1,
			border = true,
			borderFinish = "polished",
			borderWeight = 2.5,
			cornerSize = 10,
			padding = 6,
			effect = "undiscovered",
			effectStrength = 1,
			effectPlace = "behind",
			focusEffect = "coin",
		},
		colors = {
			zoneShade = "d9b04a", -- every other zone, and the arrows
			zoneLine = "ffffff", -- the lines where a zone's quests end and under its heading, over a picture in its own colours
			goalCount = "cccccc", -- the 3/9 in a goal
			goalDone = "1aff1a", -- a finished goal's words, beside the game's tick
			badgeNumber = "ffffff",
			fold = "ffd100", -- the minimise button, and the words over the list while the tracker is unlocked
			icon = "f0dcae", -- the Quests bar's icons and the unlock controls
			iconLit = "fff0b8",
			rule = "d9b04a", -- thin lines: the search box and the scrollbar
			barStart = "1f9eff", -- a progress bar goes from this, through colorBar, to barTip
			barTip = "1f9eff",
			barTrack = "14202c",
			strip = "050506", -- the bar that shows while the tracker is unlocked
			hoverLight = "ffd98a", -- behind the quest under the mouse (TrackerHover.lua), and the one your arrow points to
			hoverBright = "ffffff",
			-- Quest names, by the game's own difficulty (Enum.RelativeContentDifficulty, 0 to 4).
			difficulty0 = "808080",
			difficulty1 = "40bf40",
			difficulty2 = "ffd100",
			difficulty3 = "ff8040",
			difficulty4 = "ff1a1a",
		},
		-- One colour through a bar and through a goal, as the plain tracker has them.
		follows = {
			goalCount = { "colorObjective", "ffffff", 0 },
			goalDone = { "colorDone", "ffffff", 0 },
			barStart = { "colorBar", "ffffff", 0 },
			barTip = { "colorBar", "ffffff", 0 },
		},
	},
	-- Mulgore: blue and green on near-black.
	thunder = {
		starts = {
			titlePicture = "thunder",
			headMap = 0.6,
			questMap = 0.3,
			colorHead = "fffbe6",
			colorZone = "fff7d9",
			colorCount = "b2e4cc",
			colorTitle = "ffe354",
			colorObjective = "dcebe2",
			colorBar = "45c6b4",
			colorBadge = "9fdcc8",
			colorSearch = "8fdcff",
			difficulty = true,
			boldZones = false,
			poiStyle = "stones", -- only there with this theme (TrackerIcons.lua)
			textEdge = "shadow",
			backdrop = true,
			background = "plains",
			pictureOpacity = 0.86,
			backgroundStrength = 1,
			border = true,
			borderFinish = "bluff",
			borderWeight = 2.5,
			cornerSize = 10,
			padding = 6,
			effect = "kite",
			effectStrength = 1,
			effectPlace = "behind",
			focusEffect = "lightning",
		},
		colors = {
			zoneShade = "d3eee2",
			zoneLine = "ffffff",
			goalCount = "ffffff",
			goalDone = "97c0ab",
			badgeNumber = "ffffff",
			fold = "fffbe6",
			icon = "d5f2e4",
			iconLit = "ffffff",
			rule = "b4e07c",
			barStart = "1c7fd0",
			barTip = "dcf98c",
			barTrack = "06222c",
			strip = "03161f",
			hoverLight = "e4f79a",
			hoverBright = "ffffff",
			difficulty0 = "c6d4cc",
			difficulty1 = "9ff05e",
			difficulty2 = "ffe354",
			difficulty3 = "ffa84a",
			difficulty4 = "ff907c",
		},
	},
	-- The night elves' city: violet on near-black, with a moonwell's light where Thunder Bluff has its green.
	darnassus = {
		starts = {
			titlePicture = "darnassus",
			headMap = 0.6,
			questMap = 0.3,
			colorHead = "f6f0fe",
			colorZone = "e2d2fa",
			colorCount = "bfaae2",
			colorTitle = "ffe354",
			colorObjective = "e6e6ea",
			colorBar = "8a62d8",
			colorBadge = "bfaae2",
			colorSearch = "8fdcff",
			difficulty = true,
			boldZones = false,
			poiStyle = "wispmoon", -- only there with this theme (TrackerIcons.lua)
			textEdge = "shadow",
			backdrop = true,
			background = "grove",
			pictureOpacity = 0.86,
			backgroundStrength = 1,
			border = true,
			borderFinish = "darnassus",
			borderWeight = 2.5,
			cornerSize = 10,
			padding = 6,
			effect = "wisp",
			effectStrength = 1,
			effectPlace = "behind",
			focusEffect = "wispfall",
		},
		colors = {
			zoneShade = "bfaae2",
			zoneLine = "ffffff",
			goalCount = "ffffff",
			goalDone = "9a90b0",
			badgeNumber = "ffffff",
			fold = "f6f0fe",
			icon = "bfaae2",
			iconLit = "ffffff",
			rule = "7cd8d8",
			barStart = "5428a4",
			barTip = "a4fff2",
			barTrack = "150c26",
			strip = "03161f",
			hoverLight = "a4fff2",
			hoverBright = "ffffff",
			difficulty0 = "c6d4cc",
			difficulty1 = "9ff05e",
			difficulty2 = "ffe354",
			difficulty3 = "ffa84a",
			difficulty4 = "ff907c",
		},
	},
}

-- Theme colours that go with one of the player's. While that one is the theme's own, so are these; once it is changed
-- they are made from it: { which, a colour to mix in, how much of that }. A theme can have its own way for some (`follows`).
local FOLLOWS = {
	zoneShade = { "colorZone", "0c0c0e", 0.2 },
	zoneLine = { "colorZone", "ffffff", 0 },
	goalCount = { "colorObjective", "ffffff", 0.75 },
	goalDone = { "colorObjective", "0c0c0e", 0.4 },
	badgeNumber = { "colorBadge", "ffffff", 0.75 },
	barStart = { "colorBar", "0c0c0e", 0.45 },
	barTip = { "colorBar", "ffffff", 0.7 },
}

-- In the order the settings show them.
Q.THEMES = {
	{ key = "original", name = "No theme" },
	{ key = "adventurer", name = "Adventurer" },
	{ key = "thunder", name = "Thunder Bluff" },
	{ key = "darnassus", name = "Darnassus" },
}

-- The edge of the tracker's text, in the order the settings show them. `flags` is what Q.Font and Q.ZoneFont take; the
-- first leaves each font as the game made it.
Q.TEXT_EDGES = {
	{ key = "game", name = "Thin shadow" }, -- Blizzard's own thin shadow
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

-- A setting as the plain tracker has it.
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

-- How a theme's own colour is made (FOLLOWS) in `look`, once the player changed the one it goes with; nil until then.
local function Followed(look, key)
	local own = look.own
	local follow = own and (own.follows and own.follows[key] or FOLLOWS[key])
	return follow and look[follow[1]] ~= own.starts[follow[1]] and follow or nil
end

-- The look of `theme`, ready to draw with: every setting above by its key, `theme` (its key), `own` (its entry in LOOKS;
-- nil for the plain tracker), `flags` (the text edge's) and `colors`, tables as Q.Color hands them out. `trial` is a table of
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
			local follow = Followed(look, key)
			colors[key] = follow and Mix(colors[follow[1]], follow[2], follow[3]) or Q.HexColor(hex)
		end
	end
	look.colors = colors
	return look
end

-- Whether a setting belongs to a look, so that each theme has its own.
function Q.IsLook(key)
	return IN_LOOK[key] == true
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

-- The theme that is on, or nil for the plain tracker (and for a name this version doesn't know). Its `colors` say what it draws in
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

-- Whether a theme's colour is made from one the player changed (FOLLOWS), so its art in its own colours no longer fits.
function Q.IsFollowing(key)
	return Followed(now, key) ~= nil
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

-- Runs `draw` as if the settings in `other` were the saved ones, for the same samples.
function Q.WithSettings(other, draw, ...)
	local before, db = {}, Q.db
	for key, value in pairs(other) do
		before[key] = db[key]
		db[key] = value
	end
	local ok, problem = pcall(draw, ...)
	for key in pairs(other) do
		db[key] = before[key]
	end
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

-- Puts a theme on. The first time, it takes over from the plain tracker what it has no say in itself, such as the colours of
-- finished and untracked quests. From then on neither changes the other.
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
