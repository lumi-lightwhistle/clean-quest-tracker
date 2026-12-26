-- Clean Quest Tracker: the modules, and the look the tracker is drawn in. A module is a whole look of its own: background, border, colours,
-- text, icons, bars and spacing. The player puts one on and changes what they like in it, and none of that touches the others.
--
-- Original is the plain tracker: its settings are the plain ones in Q.db, and it starts from Q.defaults. Every other module has an entry in
-- LOOKS, with what it starts from, and one in Q.db.themes once something was changed in it: `changes`, by the same keys. What a module has
-- no say in is as in Q.defaults, whatever the player has in another.
--
-- Three of them are themes (Adventurer, Thunder Bluff, Darnassus): they bring art of their own, and Q.Look() has the one that is on. Framed is
-- the plain tracker in a border and on a background (`plain` in LOOKS), so there Q.Look() is nil as on Original.
--
-- Drawing works none of that out. The look in use is one ready table, made again only when a setting changes
-- (Q.ReadLook). Ask Q.Get(key) for a setting and Q.Color(key) for a colour; the settings window draws its samples in other
-- looks with Q.WithLook.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- What belongs to a look: each module has its own of these. Every other setting is the same in all of them.
------------------------------------------------------------------------------------------------------------------------
local COLORS = { "colorHead", "colorZone", "colorCount", "colorTitle", "colorObjective", "colorBar", "colorDone", "colorUntracked",
	"colorBadge" }
local OTHERS = { "titleStyle", "bandColor", "scrollColor", "pressedColor", "titlePicture", "titleIcons", "framedTitle", "framedFill", "zoneStyle", "zonePad", "headMap", "showHeadMap", "questMap", "showQuestMap", "difficulty", "boldZones", "poiStyle", "untrackedMarker", "markerStyle", "textEdge", "titleEdge", "zoneEdge", "backdrop", "background",
	"opacity", "pictureOpacity", "backgroundStrength", "backgroundSpeed", "border", "borderFinish", "borderWeight", "cornerSize", "padding",
	"effect", "effectStrength", "effectPlace", "focusEffect" }
-- Until schema 13 these were the same in all of them (Q.MoveToModules).
local SIZES = { "fontSize", "zoneSize", "questHover", "showFocusIcons", "poiSize", "bars", "barHeight", "barStyle",
	"partyStyle", "badgeStyle", "spacing", "questGap", "zoneGap", "barGap", "indent", "poiIndent" }
local KEYS, IN_LOOK = {}, {}
for _, list in ipairs({ COLORS, OTHERS, SIZES }) do
	for _, key in ipairs(list) do
		KEYS[#KEYS + 1], IN_LOOK[key] = key, true
	end
end
Q.SIZE_KEYS = SIZES

-- Every setting that no quest's own row is drawn from: with one of these changed the list is only laid out again, a quarter of the work
-- (Q.RowsChanged; tests/test_rows.lua has them all looked for). Any other counts as one the rows are drawn from.
Q.NOT_ON_ROWS = {}
for _, key in ipairs({ "colorHead", "colorZone", "colorCount", "titleEdge", "zoneEdge", "boldZones", "zoneSize", "zoneGap", "questHover", "titleStyle", "bandColor", "scrollColor", "pressedColor",
	"questCount", "titlePicture", "titleIcons", "framedTitle", "framedFill", "zoneStyle", "zonePad", "headMap",
	"showHeadMap", "questMap", "showQuestMap", "backdrop", "background", "opacity", "pictureOpacity", "backgroundStrength", "backgroundSpeed", "border", "borderFinish",
	"borderWeight", "cornerSize", "padding", "effect", "effectStrength", "effectPlace", "focusEffect", "alwaysShowIcons", "superFocus",
	"searchZones", "partyShare", "scale", "maxHeight", "autoHeight", "locked", "minimized", "timerFolded", "animSpeed", "point", "x", "y" }) do
	Q.NOT_ON_ROWS[key] = true
end

-- Settings that are one choice to the player together with another: a title colour or by difficulty, a background or none, a
-- border or none. At that value of the other, this one doesn't count.
local TOGETHER = { colorTitle = { "difficulty", true }, background = { "backdrop", false }, borderFinish = { "border", false } }

------------------------------------------------------------------------------------------------------------------------
-- The modules. What was picked and why: docs/decisions/themes.md. The pictures and lines that come with a theme (title, headings,
-- light) are in UI/FrameTheme.lua, by the same keys.
--
-- `starts` are a module's own values for the settings above; what it leaves out is as in Q.defaults. `colors` answer Q.Color too, but only a
-- theme has them: they aren't settings. `follows`: see FOLLOWS. `plain`: the plain tracker with other settings to start from.
------------------------------------------------------------------------------------------------------------------------
local LOOKS = {
	framed = {
		plain = true,
		starts = { backdrop = true, background = "plain", opacity = 0.93, border = true, headMap = 0.6, questMap = 0.25 },
	},
	-- An old map of the world: gold on near-black brown.
	adventurer = {
		starts = {
			titlePicture = "adventurer",
			zoneStyle = "sunken",
			headMap = 0.6, -- both maps are off until switched on, and this strong then
			showHeadMap = false,
			questMap = 0.25,
			showQuestMap = false,
			colorHead = "ffd100",
			colorZone = "ffd100", -- the zone you're in
			colorCount = "ede6d6",
			colorTitle = "ffd100",
			colorObjective = "cccccc",
			colorBar = "1f9eff",
			colorBadge = "d9b86e",
			difficulty = true,
			boldZones = false,
			poiStyle = "button", -- Clean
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
			effect = "compass",
			effectStrength = 1,
			effectPlace = "behind",
			focusEffect = "coin",
		},
		colors = {
			zoneShade = "d9b04a", -- every other zone, and the arrows
			zoneLine = "ffffff", -- the line under a heading, over a picture in its own colours, and the edge its quests are sunk in
			goalCount = "cccccc", -- the 3/9 in a goal
			goalDone = "1aff1a", -- a finished goal's words, beside the game's tick
			badgeNumber = "ffffff",
			fold = "ffd100", -- the words over the list while the tracker is unlocked
			icon = "f0dcae", -- the unlock controls
			rule = "d9b04a", -- thin lines: the search box and the scrollbar
			barStart = "1f9eff", -- a progress bar goes from this, through colorBar, to barTip
			barTip = "1f9eff",
			barTrack = "14202c",
			timer = "c99730", -- a timed quest's bar (UI/FrameTimer.lua)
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
			zoneStyle = "sunken",
			headMap = 0.6,
			showHeadMap = false,
			questMap = 0.25,
			showQuestMap = false,
			colorHead = "fffbe6",
			colorZone = "fff7d9",
			colorCount = "b2e4cc",
			colorTitle = "ffe354",
			colorObjective = "dcebe2",
			colorBar = "45c6b4",
			colorBadge = "9fdcc8",
			difficulty = true,
			boldZones = false,
			poiStyle = "button", -- Clean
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
			effect = "thunder",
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
			rule = "b4e07c",
			barStart = "1c7fd0",
			barTip = "dcf98c",
			barTrack = "06222c",
			timer = "c29b36",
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
			zoneStyle = "sunken",
			headMap = 0.6,
			showHeadMap = false,
			questMap = 0.25,
			showQuestMap = false,
			colorHead = "f6f0fe",
			colorZone = "e2d2fa",
			colorCount = "bfaae2",
			colorTitle = "ffe354",
			colorObjective = "e6e6ea",
			colorBar = "8a62d8",
			colorBadge = "bfaae2",
			difficulty = true,
			boldZones = false,
			poiStyle = "button", -- Clean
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
			effect = "pond",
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
			rule = "7cd8d8",
			barStart = "5428a4",
			barTip = "a4fff2",
			barTrack = "150c26",
			timer = "26968e",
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
	{ key = "original", name = "Original" },
	{ key = "framed", name = "Framed" },
	{ key = "adventurer", name = "Adventurer" },
	{ key = "thunder", name = "Thunder Bluff" },
	{ key = "darnassus", name = "Darnassus" },
}

-- The edges text can have, in the order the settings show them. `flags` is what Q.Font and Q.ZoneFont take; the
-- first leaves each font as it is.
Q.TEXT_EDGES = {
	{ key = "game", name = "Light shadow" },
	{ key = "shadow", name = "Deep shadow", flags = "SHADOW" },
	{ key = "outline", name = "Outline", flags = "OUTLINE" },
}
local EDGES = {}
for _, edge in ipairs(Q.TEXT_EDGES) do
	EDGES[edge.key] = edge
end
local EDGE_KEYS = { "textEdge", "titleEdge", "zoneEdge" }

------------------------------------------------------------------------------------------------------------------------
-- Making a look
------------------------------------------------------------------------------------------------------------------------
local NOTHING = {}

-- What the player changed in a module.
local function Changes(theme)
	local entry = Q.db and Q.db.themes and Q.db.themes[theme]
	return entry and entry.changes or NOTHING
end

-- A setting as the plain tracker has it.
local function Plain(key)
	local value = Q.db and Q.db[key]
	if value == nil then
		value = Q.defaults[key]
	end
	return value
end

-- A setting as the module `theme` has it before the player changes it there.
local function Start(theme, key)
	local own = LOOKS[theme]
	local value = own and own.starts[key]
	if value == nil then
		value = Q.defaults[key]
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
-- nil for the plain tracker, and for Framed), and `colors`, tables as Q.Color hands them out. `trial` is a table of
-- settings to try in it.
function Q.Resolve(theme, trial)
	local own = LOOKS[theme or ""]
	theme = own and theme or "original"
	local changes = own and Changes(theme)
	own = own and not own.plain and own or nil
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
	for _, key in ipairs(EDGE_KEYS) do
		look[key] = EDGES[look[key]] and look[key] or Start(theme, key)
	end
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

-- Whether a setting belongs to a look, so that each module has its own.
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

-- Puts another look (Q.Resolve) in its place, and returns the one there was (Draft.lua).
function Q.SwapLook(look)
	local before = now
	now = look
	return before
end

-- A setting, as the module in use has it.
function Q.Get(key)
	local value = now[key]
	if value == nil then
		return Q.db[key]
	end
	return value
end

-- How strongly the zone's map shows, 0 to 1: `key` is headMap, on its heading, or questMap, behind its quests. 0 while it is off.
local SHOWN = { headMap = "showHeadMap", questMap = "showQuestMap" }
function Q.MapStrength(key)
	return Q.Get(SHOWN[key]) and not (key == "questMap" and Q.PictureBehind()) and Q.Get(key) or 0
end

-- Whether Framed has a picture behind the quests. There is only ever one of those: with it on, their zone's map waits. (A theme's own
-- background is drawn to have the map on it.)
function Q.PictureBehind()
	return now.own == nil and Q.Get("backdrop") and Q.Background().layers ~= nil
end

-- The colour for a colour setting (colorZone, colorBar...) or one of a theme's own: r, g, b and a `reverse`, the lighter
-- shade Blizzard's line code uses while the mouse is over a quest. A colour that is the same in every module is read as it is saved.
function Q.Color(key)
	return now.colors[key] or Q.defaults[key] and (Q.HexColor(Q.Get(key)) or Q.HexColor(Q.defaults[key]))
end

-- The theme that is on, or nil for the plain tracker, Framed or not (and for a name this version doesn't know). Its `colors` say what it draws in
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

-- The edge of the tracker's text: what Q.Font and Q.ZoneFont take as `flags`. The quests' without a `key`.
function Q.TextEdge(key)
	return EDGES[now[key or "textEdge"]].flags
end

-- Runs `draw` as if `look` (Q.Resolve) were in use: the settings window's samples are drawn with the tracker's own code.
function Q.WithLook(look, draw, ...)
	local before = now
	now = look
	local ok, result = pcall(draw, ...)
	now = before
	if not ok then
		error(result, 0)
	end
	return result
end

-- The tracker can't always be drawn again at once: not in a fight with a quest item's button on it, and while a slider is dragged only as
-- often as there is time. Until then it is in the look it was last drawn in. Q.TakeLook notes that as frame and list are drawn, and returns
-- the one before; what paints a part of the tracker in between (the mouse on it, the search box) is made with Q.InDrawnLook.
local drawn
function Q.TakeLook()
	local before = drawn
	drawn = now
	return before
end

function Q.InDrawnLook(paint)
	return function(...)
		if not drawn or drawn == now then
			return paint(...)
		end
		return Q.WithLook(drawn, paint, ...)
	end
end

-- Whether a setting that quests' rows are drawn from is another than when this was last asked.
local rows = {}
function Q.RowsChanged()
	local changed = rows.module ~= now.theme
	rows.module = now.theme
	for key in pairs(Q.defaults) do
		if not Q.NOT_ON_ROWS[key] then
			local value = Q.Get(key)
			changed = changed or rows[key] ~= value
			rows[key] = value
		end
	end
	return changed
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
-- What a setting is in the module in use before the player changes it there: the module's own.
function Q.Own(key)
	return Start(now.theme, key)
end

-- The saved entry of a module, made when it is first needed.
local function Entry(theme)
	local themes = Q.db.themes
	themes[theme] = themes[theme] or {}
	themes[theme].changes = themes[theme].changes or {}
	return themes[theme]
end

-- Puts a module on.
function Q.SetTheme(theme)
	Q.db.theme = theme
	Q.ReadLook()
end

local function Put(key, value)
	if LOOKS[now.theme] and IN_LOOK[key] then
		if value == Start(now.theme, key) then
			value = nil -- as the theme has it: no change
		end
		Entry(now.theme).changes[key] = value
	else
		Q.db[key] = value
	end
end

-- The modules' saved entries without anything that can't be one (the file can be damaged, or edited by hand).
function Q.SoundModules(themes)
	local sound = {}
	for theme, entry in pairs(type(themes) == "table" and themes or NOTHING) do
		if type(entry) == "table" and type(entry.changes) == "table" then
			local changes = {}
			for key, value in pairs(entry.changes) do
				local another = key == "titlePicture" and LOOKS[value] and value ~= theme -- until 26 Dec 2026 a theme could have another's
				if not another and (Q.defaults[key] == nil or type(value) == type(Q.defaults[key])) then
					changes[key] = value
				end
			end
			sound[theme] = { changes = changes }
		end
	end
	return sound
end

-- What belonged to a module once and doesn't now, with what the themes came with where that wasn't the default. The steps from that time
-- still give a player's own to them, for the later step that takes it away to find there (Q.ShareSearchColor).
local WAS_LOOK = { colorSearch = { thunder = "8fdcff", darnassus = "8fdcff" } }
local LOOK_THEN = { unpack(KEYS) }
for key in pairs(WAS_LOOK) do
	LOOK_THEN[#LOOK_THEN + 1] = key
end

local function StartThen(theme, key)
	local was = WAS_LOOK[key]
	if was then
		return was[theme] or Q.defaults[key]
	end
	return Start(theme, key)
end

-- For settings from before Framed (Core.lua, Migrate): a plain tracker with a border or a background is that now, just as it was, and
-- Original is without either again.
function Q.MoveToFramed(saved)
	if not (saved.border or saved.backdrop) then
		return
	end
	local changes = {}
	for _, key in ipairs(LOOK_THEN) do
		local value = saved[key]
		if value == nil then
			value = Q.defaults[key]
		end
		if value ~= StartThen("framed", key) then
			changes[key] = value
		end
	end
	saved.themes = type(saved.themes) == "table" and saved.themes or {}
	saved.themes.framed = { changes = changes }
	saved.border, saved.backdrop = false, false
	if not LOOKS[saved.theme or ""] then
		saved.theme = "framed"
	end
end

-- For settings from before every module had all of its own (Core.lua, Migrate). Text, icons, bars, badge and spacing were the same in all of
-- them, so each has what the player had; and a theme had `base`, what it took over from Original the first time it was put on.
-- "words" for a hovered quest is no choice of theirs for the others: it was everybody's until schema 19, and saved whether they had picked it or
-- not. It stays where they had it, on Original (and Framed, if theirs is that: Q.MoveToFramed).
function Q.MoveToModules(saved)
	saved.themes = type(saved.themes) == "table" and saved.themes or {}
	for theme in pairs(LOOKS) do
		local entry = type(saved.themes[theme]) == "table" and saved.themes[theme] or {}
		local changes = type(entry.changes) == "table" and entry.changes or {}
		local function Take(keys, from)
			for _, key in ipairs(keys) do
				local usual = key == "questHover" and from[key] == "words"
				if changes[key] == nil and from[key] ~= nil and from[key] ~= StartThen(theme, key) and not usual then
					changes[key] = from[key]
				end
			end
		end
		Take(LOOK_THEN, type(entry.base) == "table" and entry.base or NOTHING)
		Take(SIZES, saved)
		saved.themes[theme] = next(changes) and { changes = changes } or nil
	end
end

-- Until schema 14 a zone's map was off at a strength of 0. Now that has a switch of its own, and the strength stays what it was.
function Q.MoveMapSwitches(saved)
	for _, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		local changes = type(entry) == "table" and entry.changes
		for key, shown in pairs(type(changes) == "table" and SHOWN or NOTHING) do
			if type(changes[key]) == "number" and changes[key] < 0.05 then -- the least the slider goes down to now
				changes[key], changes[shown] = nil, false
			end
		end
	end
end

-- Until schema 15 Original could have a border and a background too. Framed is what has those: one that had is that now, unless the player
-- already has a Framed of their own, and Original is without them.
function Q.PlainOriginal(saved)
	if type(saved.themes) == "table" and saved.themes.framed then
		saved.border, saved.backdrop = false, false
	else
		Q.MoveToFramed(saved)
	end
end

-- Until schema 16 the themes came with both maps on. One whose strength the player had set stays on, as strong as it was. Original and
-- Framed had none, saved as one that is on at no strength.
function Q.MoveMapStarts(saved)
	local framed = type(saved.themes) == "table" and saved.themes.framed
	for key, shown in pairs(SHOWN) do
		for _, values in ipairs({ saved, type(framed) == "table" and type(framed.changes) == "table" and framed.changes or nil }) do
			values[key], values[shown] = nil, nil
		end
	end
	for theme, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		local changes = type(entry) == "table" and entry.changes
		for key, shown in pairs(type(changes) == "table" and LOOKS[theme] and SHOWN or NOTHING) do
			if changes[key] ~= nil and changes[shown] == nil then
				changes[shown] = true
			end
			for _, one in ipairs({ key, shown }) do
				if changes[one] == Start(theme, one) then
					changes[one] = nil -- how it comes now
				end
			end
		end
	end
end

-- Until schema 17 Framed's title could have the list sunk into it. That has the usual title now; what it was made of stays for the others.
function Q.DropSunkenList(saved)
	for _, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		local changes = type(entry) == "table" and entry.changes
		if type(changes) == "table" and changes.framedTitle == "sunk" then
			changes.framedTitle = nil
		end
	end
end

-- Until schema 18 there were seven more backgrounds. Who has one of them has the plain dark one, as dark as they had made it, and a theme
-- its own.
local GONE = { firelight = true, golddust = true, fireflies = true, sunset = true, milkyway = true, northern = true, wisps = true }
function Q.DropBackgrounds(saved)
	local function Drop(values, theme)
		if type(values) == "table" and GONE[values.background] then
			values.background = nil
			if not theme or Start(theme, "background") == "plain" then
				-- A picture's darkness that was never changed isn't saved with a module (Q.MoveToFramed): it is the usual one, not Plain dark's.
				values.opacity = values.pictureOpacity or values.opacity and Start(theme or "original", "pictureOpacity")
			end
		end
	end
	Drop(saved)
	for theme, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		Drop(type(entry) == "table" and entry.changes, theme)
	end
end

-- Until schema 19 only the words of a hovered quest brightened unless the player chose otherwise. Every module comes with a card now, so one
-- where they had picked that has no change there. Original has what is saved for it, which was written there for everybody.
function Q.DropCardHover(saved)
	for theme, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		local changes = type(entry) == "table" and entry.changes
		if type(changes) == "table" and changes.questHover == Start(theme, "questHover") then
			changes.questHover = nil
		end
	end
end

-- Until schema 20 the three themes had a quest icon each of their own. They come with Clean now, whatever was chosen there; the other modules
-- keep their icon.
function Q.DropThemeIcons(saved)
	for theme, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		local changes = type(entry) == "table" and entry.changes
		if type(changes) == "table" and LOOKS[theme] and not LOOKS[theme].plain then
			changes.poiStyle = nil
		end
	end
end

-- Until schema 21 Quest area padding wasn't part of a layout preset, and with sunken quests it counted the room for their shadow, which is
-- drawn on top of it now (F.ThemeSpacing). A list stays as tall as it was; one on Compact, which had Comfortable's, gets closer,
-- and sunken quests with less than their shadow takes get that.
local SHADE = 3
function Q.MovePadding(saved)
	local compact = Q.PRESETS.compact
	local function Moved(values, theme)
		local function Is(key)
			local value = values[key]
			if value == nil then
				value = Start(theme, key)
			end
			return value
		end
		local all = true
		for _, key in ipairs(Q.PRESET_KEYS) do
			all = all and (key == "zonePad" or Is(key) == compact[key])
		end
		local pad = tonumber(values.zonePad)
		if pad and Is("zoneStyle") == "sunken" and Is("backdrop") then
			pad = math.max(0, pad - SHADE)
		end
		pad = pad or all and compact.zonePad or nil
		return pad ~= Start(theme, "zonePad") and pad or nil
	end
	for theme, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		if LOOKS[theme] and type(entry) == "table" and type(entry.changes) == "table" then
			entry.changes.zonePad = Moved(entry.changes, theme)
		end
	end
end

-- Until schema 21 each module had a colour for what the tracker's search finds. There is one now: that of the module in use.
local SEARCH_WAS = WAS_LOOK.colorSearch
function Q.ShareSearchColor(saved)
	for theme, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		local changes = type(entry) == "table" and type(entry.changes) == "table" and entry.changes or {}
		if theme == saved.theme and LOOKS[theme] then
			saved.colorSearch = changes.colorSearch or SEARCH_WAS[theme]
		end
		changes.colorSearch = nil
	end
	if LOOKS[saved.theme] and not (type(saved.themes) == "table" and saved.themes[saved.theme]) then
		saved.colorSearch = SEARCH_WAS[saved.theme]
	end
end

-- Until schema 22 Quest level was each module's own, and the marker of untracked quests the same in all of them. There is one Quest level now,
-- that of the module in use, and each module has the marker the player had.
function Q.SwapLevelAndMarker(saved)
	local themes = type(saved.themes) == "table" and saved.themes or {}
	saved.themes = themes
	for theme in pairs(LOOKS) do
		local entry = type(themes[theme]) == "table" and themes[theme] or {}
		local changes = type(entry.changes) == "table" and entry.changes or {}
		for _, key in ipairs({ "levels", "questType" }) do
			if theme == saved.theme and (saved.modulesSchema or saved.schema or 1) >= 13 then -- before that there was one
				saved[key] = changes[key]
			end
			changes[key] = nil
		end
		for _, key in ipairs({ "untrackedMarker", "markerStyle" }) do
			if changes[key] == nil and saved[key] ~= Start(theme, key) then
				changes[key] = saved[key]
			end
		end
		themes[theme] = next(changes) and { changes = changes } or nil
	end
end

-- Until schema 23 Original's maps started at 80% and 65%.
function Q.MovePlainMaps(saved)
	for key, was in pairs({ headMap = 0.8, questMap = 0.65 }) do
		if saved[key] == was then
			saved[key] = nil
		end
	end
end

-- Until schema 27 the quests' text shadow was the others' too: who had chosen one keeps it there.
function Q.SplitEdge(saved)
	local function Split(values, usual)
		for _, key in ipairs({ "titleEdge", "zoneEdge" }) do
			local edge = values[key] or values.textEdge
			values[key] = edge ~= usual and edge ~= Q.defaults[key] and edge or nil
		end
	end
	Split(saved, Q.defaults.textEdge)
	for _, entry in pairs(type(saved.themes) == "table" and saved.themes or NOTHING) do
		if type(entry) == "table" and type(entry.changes) == "table" then
			Split(entry.changes)
		end
	end
end

-- Until schema 24 Original had no Quest area padding: its zones' first quests stood as far under the heading as Quest spacing is. They stay
-- there, however far that is (F.PlainSpacing).
function Q.PadOriginal(saved)
	local pad = math.min(20, (tonumber(saved.questGap) or Q.defaults.questGap) + Q.Frame.UNDER_LINE)
	saved.zonePad = pad ~= Q.defaults.zonePad and pad or nil
end

-- Every setting of the module in use as it comes.
function Q.ResetModule()
	if LOOKS[now.theme] then
		Q.db.themes[now.theme] = nil
	else
		for _, key in ipairs(KEYS) do
			Q.db[key] = Q.defaults[key]
		end
	end
	Q.ReadLook()
end

-- Saves a setting: one that belongs to a look, in the module in use. (The module itself: Q.SetTheme.)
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

-- Whether the player changed a setting of the look from how the module has it; for one that is a choice together with another,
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

------------------------------------------------------------------------------------------------------------------------
-- Taking a change back (Undo in the settings window)
------------------------------------------------------------------------------------------------------------------------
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
	for theme, entry in pairs(Q.db.themes) do
		themes[theme] = { changes = Copy(entry.changes) }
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
	one, other = one and one.changes, other and other.changes -- no entry is one without a change
	return Same(one, other) and Same(other, one)
end

-- The same for what is saved under one name.
local function SameValue(one, other)
	return one == other or type(one) == "table" and type(other) == "table" and Same(one, other) and Same(other, one)
end

Q.CopyValue, Q.SameTheme = Copy, SameTheme

-- What was changed since a snapshot was taken, as it was then; nil when nothing was. Q.PutBack puts just that back, and
-- leaves alone whatever else happened (the tracker moved, a zone folded).
local UNSET = {} -- stands for a setting that had no value
function Q.ChangedSince(snapshot)
	local was = { settings = {}, themes = {} }
	local function Compare(key)
		local before = snapshot.settings[key]
		if not SameValue(before, Q.db[key]) then
			was.settings[key] = before == nil and UNSET or before
		end
	end
	for key in pairs(Q.defaults) do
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
		local now = Q.db[key]
		if value == UNSET and now == nil or value ~= UNSET and SameValue(value, now) then
			was.settings[key] = nil
		end
	end
	for theme, entry in pairs(was.themes) do
		local now = Q.db.themes[theme]
		if SameTheme(entry, now) then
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
		Q.db[key] = type(value) == "table" and Copy(value) or value
	end
	for theme, entry in pairs(was.themes) do
		Q.db.themes[theme] = entry and { changes = Copy(entry.changes) } or nil
	end
	Q.ReadLook()
end

-- Runs act() with the settings as they were before a change (what Q.ChangedSince returned), for what is to be said about it.
function Q.AsBefore(was, act)
	local now = Q.Snapshot()
	Q.PutBack(was)
	local ok, problem = pcall(act)
	now = Q.ChangedSince(now)
	if now then
		Q.PutBack(now)
	end
	if not ok then
		error(problem, 0)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The text edge on text that is drawn as its font is, at no size of ours (the Quests title, a zone's count): gives it the
-- chosen edge or, after one, its font back. `font` names that font. The title's can change size while playing (Edit Mode's
-- text size for the game's tracker), and the edge follows. A font brings its colour along, so set the colour after this.
------------------------------------------------------------------------------------------------------------------------
function Q.PaintEdge(text, font, key)
	local edge = Q.TextEdge(key)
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
