-- Clean Quest Tracker: themes (the Theme & background page). A theme is a finished look laid over the player's own settings: while it
-- is on, its colours, border, lines and quest icons are drawn instead, and nothing the player saved is changed, so
-- going back to Original brings their tracker back exactly as it was. A theme never turns the Background or the Border
-- on or off; it has to look right with both, either or neither.
--
-- Original has no entry here: it is the add-on as the player set it up. The drawing code asks Q.Look() and takes its
-- usual path when that is nil.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- Moonglow: moonlight on silver over a night sky. Its art is Media\Moon* (tools/moonglow.py). What was picked and why:
-- docs/decisions/themes.md.
--
-- `colors` answers Q.Color for the theme. The first group stands in for the player's own colour settings; the second
-- exists only in a theme. Finished quests, untracked quests and search keep the player's colours: they carry meaning.
------------------------------------------------------------------------------------------------------------------------
local LOOKS = {
	moonglow = {
		colors = {
			colorZone = "f1f5ff", -- the zone you're in, lit
			colorCount = "aab8d8",
			colorTitle = "e6ecfb",
			colorObjective = "b9c3da",
			colorBar = "a9bff5",
			colorBadge = "b7c6ea",

			zoneShade = "b4c2e4", -- every other zone, in shade
			goalCount = "eef3ff", -- the 3/9 in a goal, brighter than its words
			goalDone = "767e92", -- a finished goal's words, beside the game's tick
			badgeNumber = "eef3ff",
			title = "f1f5ff", -- the Quests title
			icon = "c3d0f0", -- the Quests bar's icons, the scrollbar and the unlock controls
			iconLit = "ffffff",
			rule = "bed0f5", -- thin lines, halos and the border's light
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

-- Settings a theme draws in its own way (Q.ThemeSets).
local THEME_SETS = {}
for _, key in ipairs({ "colorZone", "colorCount", "colorTitle", "colorObjective", "colorBar", "colorBadge", "boldZones",
	"poiStyle", "borderWeight", "borderFinish", "borderFlourish", "borderCrest", "flourishSize" }) do
	THEME_SETS[key] = true
end
local THEME_CORNERS = { rounded = true, cornerSize = true } -- and these while its border shows, which has its own corners

-- In the order the settings show them.
Q.THEMES = {
	{ key = "original", name = "Original", note = "Your own colours and quest icons" },
	{ key = "moonglow", name = "Moonglow", note = "Moonlit silver and a quiet night sky" },
}

local sampling -- the theme a settings card is being drawn in, whichever one is on

-- The theme that is on, or nil for Original (and for a name this version doesn't know).
function Q.Look()
	return LOOKS[Q.ThemeKey()]
end

-- Its key in Q.THEMES.
function Q.ThemeKey()
	local key = sampling or Q.db and Q.db.theme
	return LOOKS[key or ""] and key or "original"
end

-- Runs `draw` as if the theme `key` were on: the settings' theme cards show each theme with the tracker's own code.
function Q.WithTheme(key, draw, ...)
	local before = sampling
	sampling = key
	local ok, problem = pcall(draw, ...)
	sampling = before
	if not ok then
		error(problem, 0)
	end
end

-- Whether a theme could decide this setting.
function Q.ThemeCanSet(key)
	return THEME_SETS[key] or THEME_CORNERS[key] or false
end

-- Whether the theme that is on decides this setting, so the settings window greys it out.
function Q.ThemeSets(key)
	if not Q.Look() then
		return false
	end
	return THEME_SETS[key] or (Q.db.border and THEME_CORNERS[key]) or false
end

-- Whether the theme that is on has its own colour for `key`.
function Q.HasThemeColor(key)
	local look = Q.Look()
	return look ~= nil and look.colors[key] ~= nil
end

-- The edge of the tracker's text, in the order the settings show them. `flags` is what Q.Font and Q.ZoneFont take; the
-- first leaves each font as the game made it. Each look has its own (Q.EdgeKey), as with the backgrounds.
Q.TEXT_EDGES = {
	{ key = "game", name = "Game default", note = "Blizzard's own thin shadow" },
	{ key = "shadow", name = "Deep shadow", note = "A heavier drop shadow", flags = "SHADOW" },
	{ key = "outline", name = "Outline", note = "A dark line round every letter", flags = "OUTLINE" },
}

-- The setting that holds it: Original's own, or the one for themes.
function Q.EdgeKey()
	return Q.Look() and "themeTextEdge" or "textEdge"
end

-- The chosen one; this look's default for one this version doesn't know.
function Q.ChosenEdge()
	local key, standard = Q.EdgeKey(), nil
	for _, edge in ipairs(Q.TEXT_EDGES) do
		if edge.key == Q.db[key] then
			return edge
		elseif edge.key == Q.defaults[key] then
			standard = edge
		end
	end
	return standard
end

function Q.TextEdge()
	return Q.ChosenEdge().flags
end

-- For text drawn as its font is, at no size of ours (the Quests title, a zone's count): gives it the chosen edge or, after
-- one, its font back. `font` names that font. The title's can change size while playing (Edit Mode's text size for the
-- game's tracker), and the edge follows. A font brings its colour along, so set the colour after this.
function Q.PaintEdge(text, font)
	local edge = Q.TextEdge()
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
