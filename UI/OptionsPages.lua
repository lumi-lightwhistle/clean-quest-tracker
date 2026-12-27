-- Clean Quest Tracker: every setting in the settings window, and the page it is on. Its texts are here and nowhere else: what a setting is
-- called, what its choices are called, and the line under its name that says what it does. OptionsChanges.lua reads and saves them,
-- OptionsRows.lua draws them, and OptionsSearch.lua finds them.
--
-- O.SETTINGS has each by its id, which is also the saved setting unless it says otherwise:
--   kind      "slider", "switch", "steps" (a few words, one at a time), "pictures", "colour", "stone" (the colours of a title) or "button"
--   name      what it is called: the usual term for it, one to four words ("Opacity", "Corner radius"), never a sentence. `long`: in Undo and
--             in what is found, where the name says too little away from its page
--   line      what stands under the name, always: what it does, in one plain line of WIDTH (OptionsRows.lua). Can be a function
--   short     the same in a few words, for a switch or a colour that shares its line with another
--   more      what is said over the tracker while the mouse is on it, for the few that need more. Can be a function; `live`: as it changes
--             under the hand
--   asked     what another setting that waits for this one calls it, if not by its name
--   keys      the saved settings it is made of, when that isn't its id alone; get() is what is chosen now, and values(choice) the saved
--             settings for a choice. A few are two saved settings that are one choice to the player
--   key       a function, for one that is kept in two places: which of them counts now
--   options   of steps and pictures: { choice, name } each, or a function that returns them (they can go by the module)
--   min max step format   of a slider; min can be a function. `switch`: the saved setting that turns it on and off, at the slider itself
--   picture   which pictures (OptionsPictures.lua); `columns` how many in a row, `tall` how tall, `bare`: they have an edge of their own
--   shown     a function: whether it has a line at all. `theme`: only in a module that is a theme
--   needs     what has to be on first. The id of a switch, or a function that returns the words to say
--   blocks    of pictures: blocks(choice) says why one of them can't be taken now, what its link says and the setting that leads to (nil: the maps go on, and it is taken); nil when it can
--   follow    of a slider: what it changes goes with the hand, between two steps too
--   hl        what is shaded on the real tracker while the mouse is on it (TrackerHighlight.lua)
--   show      what the tracker in the window shows meanwhile: `buttons` of its title bar, a quest under the mouse (`hover`)
--   words     what else people may call it, for the search
--   leads     the search has it before others that fit as well
--
-- O.PAGES are the pages, in the order of the list. `group`: "module", for what each module keeps for itself, or "tracker", for what is the same
-- in all of them; `column`: which of the list's two. A page's rows are ids, or { block = "Words" }, a heading.
--
-- A module's page is about one part of the tracker, and has all that the module keeps for itself about it. So some settings are on two pages:
-- Colours and Sizes & spacing (`overview`) have those of all the parts once more. What is the same in every module is only on the pages of the
-- tracker. `pinned`: these stay in view at the foot, however far the page is rolled.
--
-- The pages and their order are the same in every module; only Original has no Border, so there the two under it stand one place higher, and of
-- Background only the zone maps. `called`: a shorter name for a setting on that page, under a heading that says the rest. What is on a page
-- stands in cards (`rows`):
--   "id"            a setting with a line to itself, or a block of pictures
--   { "id", "id" }  two side by side: switches, sliders and colours. Only the second can be missing in a module; { "id" } is one alone in the left half
--   CARD            the next card starts here; { block = words } the same with a heading
--   { side = words, line = words, "id", "id" }  two sliders at the right of what they are about; with side = true they go on with the one above
--   { maps = words, line = words, "id", "id" }  two sliders with a switch, a picture over each, and a name over both
--   { news = words, line = words, part = key }  what is new, until it was seen: it leads to that one of O.PARTS (O.IsNews)

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local LIMITS = F.BACKDROP_LIMITS

local function Percent(value)
	return ("%d%%"):format(math.floor(value * 100 + 0.5))
end

O.TRACKER = "Tracker settings" -- what the pages are called together that are the same in every module
local CARD = {}

local function Themed()
	return Q.Look() ~= nil
end

-- Original is the tracker with nothing round it: a border and a background are what Framed is for. Its title has styles of its own.
local function Plain()
	return Q.ThemeKey() == "original"
end

local function NotPlain()
	return not Plain()
end

-- Without a theme there are pictures to choose from, some of them moving: whether one of those is on.
local function Pictured()
	return NotPlain() and not Themed() and Q.Get("backdrop") and Q.Background().layers ~= nil
end

-- What can be chosen from a list of looks ({ key, name, theme }) with the theme that is on, after `first`.
local function OfTheme(_, entry)
	return not entry.theme or entry.theme == Q.ThemeKey()
end
local function Named(list, first, has)
	has = has or OfTheme
	return function()
		local options = { first }
		for _, entry in ipairs(list) do
			if has(list, entry) then
				options[#options + 1] = { entry.key, entry.name }
			end
		end
		return options
	end
end

-- What a theme can have behind the title: its own picture, and the bars that every theme has in its own colours.
local TITLES = {
	{ key = "adventurer", name = "Old map", theme = "adventurer" },
	{ key = "thunder", name = "Mulgore", theme = "thunder" },
	{ key = "darnassus", name = "Moonlit temple", theme = "darnassus" },
	unpack(F.TITLE_BARS),
}

-- Framed's titles (FramedTitle.lua), and whether one of them is on.
local function Framed()
	return Q.ThemeKey() == "framed"
end
local function FramedTitle()
	return F.FramedTitle() ~= nil
end

-- What can be chosen from a list that is the same with every theme.
local function Listed(list)
	local options = {}
	for index, entry in ipairs(list) do
		options[index] = { entry.key, entry.name }
	end
	return options
end

------------------------------------------------------------------------------------------------------------------------
-- What a line waits for
------------------------------------------------------------------------------------------------------------------------
local function NoBorder()
	return not Q.Get("border") and "Requires a border" or nil
end

local function NoFrame() -- the corners and the gap are also a background's
	return not F.Framed() and "Requires a border or a background" or nil
end

local function NoArt() -- what lies on the list needs one that can be seen
	return not F.ThemeArt() and "Requires a border or a background" or nil
end

-- An effect that plays with the zone's map needs that on.
local function NoMaps(choice)
	if not Q.NeedsMaps(choice) then
		return nil
	elseif not Q.Get("grouping") then
		return "Requires quests grouped by zone", "Go to the setting", "grouping"
	elseif Q.PictureBehind() then
		return "Requires zone maps on a plain background", "Go to backgrounds", "background"
	elseif Q.MapStrength("questMap") <= 0 then
		return "Requires zone maps turned on", "Turn them on"
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The settings
------------------------------------------------------------------------------------------------------------------------
local HARD = "difficulty" -- the choice for quest names in the colour of how hard a quest is
local ZONE_MOST = 24

-- Text size takes the zone names along, by as much as they are larger now. How much that was is kept, so that going to the end of the slider
-- and back changes nothing.
local together = {}
local function TextSize(size)
	if together.module ~= Q.ThemeKey() or together.font ~= Q.Get("fontSize") or together.zone ~= Q.Get("zoneSize") then
		together.more = Q.Get("zoneSize") - Q.Get("fontSize")
	end
	together.module, together.font, together.zone = Q.ThemeKey(), size, math.max(size + 1, math.min(ZONE_MOST, size + together.more))
	return { fontSize = size, zoneSize = together.zone }
end

local function Edge(shows, long, words, needs)
	return { kind = "pictures", name = "Text shadow", long = long, line = "A shadow or outline that keeps text readable", picture = shows, columns = 3, tall = 34,
		needs = needs, options = Listed(Q.TEXT_EDGES), words = "edge drop font letters dark " .. words }
end

O.SETTINGS = {
	-- Background
	background = { kind = "pictures", name = "Background picture", shown = NotPlain, keys = { "background", "backdrop" },
		line = "Shown behind your quests", picture = "background", tall = 56, -- so that the maps under them are in view too
		options = function()
			local options = { { "none", "None" } }
			for _, background in ipairs(Q.BackgroundsOf(Q.ThemeKey())) do
				options[#options + 1] = { background.key, background.theme and "Module default" or background.name }
			end
			return options
		end,
		get = function()
			return Q.Get("backdrop") and Q.Background().key or "none"
		end,
		values = function(choice)
			if choice == "none" then
				return { backdrop = false }
			end
			local values = { backdrop = true, background = choice }
			if not Q.Get("backdrop") then -- as dark as the module has it, so it shows however faint the last one was made
				local darkness = Q.OpacityKey(Q.FindBackground(choice))
				values[darkness] = Q.Own(darkness)
			end
			return values
		end, words = "wallpaper panel animated sky transparent off" },
	opacity = { kind = "slider", name = "Opacity", shown = NotPlain, long = "Background opacity",
		line = function()
			if not Q.Get("backdrop") then
				return "With no background, this adds a plain dark one"
			end
			return "0% is fully transparent, 100% is solid"
		end,
		keys = { "opacity", "pictureOpacity" }, min = 0, max = 1, step = 0.01, format = Percent,
		key = function() -- kept apart for Plain dark and for pictures
			return Q.OpacityKey()
		end,
		get = function()
			return Q.Get("backdrop") and Q.Get(Q.OpacityKey()) or 0
		end,
		values = function(value)
			if not Q.Get("backdrop") then -- there is nothing to darken yet
				return { backdrop = true, background = "plain", opacity = value }
			end
			return { [Q.OpacityKey()] = value }
		end, follow = true, words = "how dark darkness background transparency transparent alpha see through brightness dim" },
	effect = { kind = "pictures", name = "Background effect", shown = NotPlain, line = function()
			return NoMaps(Q.Get("effect")) or "An animated scene behind your quests, hidden in combat"
		end, blocks = NoMaps,
		options = Named(Q.EFFECTS, { "none", "None" }, Q.HasEffect), picture = "effect",
		needs = function()
			return O.WaitsFor("animSpeed") or NoArt()
		end, words = "moving scene effects animated animation motion behind combat" },
	effectPlace = { kind = "switch", name = "Foreground effect",
		line = "Draws the effect over your quests instead of behind them",
		shown = function()
			local effect = F.EffectOn()
			return effect ~= nil and effect.front == true
		end,
		get = function()
			return Q.Get("effectPlace") == "front"
		end,
		values = function(on)
			return { effectPlace = on and "front" or "behind" }
		end, words = "background effects in front over behind text words" },
	effectStrength = { kind = "slider", name = "Effect intensity", long = "Background effect intensity",
		line = "How strongly the effect shows", min = 0.3, max = 1.5, step = 0.01, format = Percent,
		shown = function()
			return F.EffectOn() ~= nil
		end, follow = true, words = "background effects strength fade faint bright visible" },
	zoneStyle = { kind = "pictures", name = "Zone style", long = "Zone heading style", shown = NotPlain, line = "How a zone's quests are set apart from its heading",
		options = function() -- the one the module starts with is first
			local flat, sunken = { "flat", "Flat" }, { "sunken", "Sunken" }
			return Framed() and { flat, sunken } or { sunken, flat }
		end, picture = "zoneStyle", columns = 2, tall = 102,
		needs = function()
			return O.WaitsFor("grouping") or not Q.Get("backdrop") and "Requires a background" or nil
		end, words = "sunk pressed inset lowered lines separate names" },
	headMap = { kind = "slider", name = "Heading map", long = "Zone heading map", line = "The zone's map behind its name",
		keys = { "headMap", "showHeadMap" }, switch = "showHeadMap", min = 0.05, max = 1, step = 0.01, format = Percent, needs = "grouping", follow = true,
		words = "background picture headings behind zones strength opacity transparent off" },
	questMap = { kind = "slider", name = "Quest map",
		line = "The zone's map behind its quests", keys = { "questMap", "showQuestMap" }, switch = "showQuestMap", min = 0.05, max = 1, step = 0.01, format = Percent,
		needs = function()
			return O.WaitsFor("grouping") or Q.PictureBehind() and "Requires the Plain dark background" or nil
		end, follow = true, words = "background picture zones behind strength opacity transparent off" },
	backgroundStrength = { kind = "slider", name = "Picture intensity", long = "Background intensity", shown = Pictured, line = "How strongly the picture shows",
		min = LIMITS.backgroundStrength[1], max = LIMITS.backgroundStrength[2], step = 0.01, format = Percent, follow = true,
		words = "background picture strength fade faint bright visible" },
	backgroundSpeed = { kind = "slider", name = "Picture speed", long = "Background speed", shown = Pictured, line = "How fast the picture moves. 0% is still",
		min = 0, max = 2, step = 0.01, format = Percent, needs = "animSpeed", words = "picture movement animated animation motion still slow fast" },

	-- Border
	borderFinish = { kind = "pictures", name = "Border style", leads = true, shown = NotPlain, keys = { "borderFinish", "border" },
		line = "The frame around the tracker", options = Named(F.BORDERS, { "none", "None" }), picture = "border",
		get = function()
			return Q.Get("border") and F.BorderFinish() or "none"
		end,
		values = function(choice)
			return choice == "none" and { border = false } or { border = true, borderFinish = choice }
		end, words = "outline frame edge metal finish off" },
	borderWeight = { kind = "slider", name = "Border thickness", shown = NotPlain, line = "Width of the border line", min = LIMITS.borderWeight[1],
		max = LIMITS.borderWeight[2], step = 0.1, needs = NoBorder, words = "border weight thick thin width" },
	cornerSize = { kind = "slider", name = "Corner radius", shown = NotPlain, line = "How rounded the corners are. 0 is square", min = LIMITS.cornerSize[1],
		max = LIMITS.cornerSize[2], needs = NoFrame, words = "border round corners rounded size" },
	padding = { kind = "slider", name = "Border padding", shown = NotPlain, line = "Space between the border and your quests",
		min = LIMITS.padding[1], max = LIMITS.padding[2], needs = NoFrame, words = "border gap inside spacing margin space" },

	-- Colours
	colorHead = { kind = "colour", name = "Title", long = "Title colour", hl = "title",
		line = function()
			return Themed() and 'The word "Quests" and the quest count' or 'The word "Quests" in the title bar'
		end, words = "header top count number" },
	colorZone = { kind = "colour", name = "Zone names", short = "Above your quests", long = "Zone heading colour", hl = "zfs",
		line = function() -- a theme has the others a shade darker
			return Themed() and "The zone names. Your current zone is the brightest" or "The zone names above your quests"
		end, needs = "grouping", words = "names" },
	colorCount = { kind = "colour", name = "Quest numbers", short = "Beside each zone name", long = "Quest number colour", hl = "zcount",
		line = function()
			return Themed() and "The numbers beside zone headings" or "The numbers in the title bar and beside zone headings"
		end,
		needs = function() -- in a theme the one in the title bar has the title's colour
			return (Themed() or not Q.db.questCount) and O.WaitsFor("grouping") or nil
		end, words = "zone number" },
	colorTitle = { kind = "colour", name = "Quest titles", short = "Difficulty or one colour", long = "Quest title colour", keys = { "colorTitle", "difficulty" }, hl = "diff",
		line = "Coloured by difficulty, or all in one colour", first = { HARD, "By difficulty" },
		more = "Green is easy, yellow is your level, red is too hard",
		get = function()
			return Q.Get("difficulty") and HARD or Q.Get("colorTitle")
		end,
		values = function(choice)
			return choice == HARD and { difficulty = true } or { difficulty = false, colorTitle = choice }
		end, words = "names difficulty level yellow red green grey gray" },
	colorObjective = { kind = "colour", name = "Objectives", short = "The lines under a title", long = "Objective colour", hl = "obj",
		line = "The lines under each quest title", words = "goals what to do" },
	colorDone = { kind = "colour", name = "Completed quests", short = "Titles ready to hand in", long = "Completed quest colour", hl = "done",
		line = "Titles of quests that are ready to hand in", words = "complete finished ready done turn in" },
	colorBar = { kind = "colour", name = "Progress bars", long = "Progress bar colour", hl = "bars", line = "The filled part of each bar",
		needs = "bars" },
	colorUntracked = { kind = "colour", name = "Untracked quests", long = "Untracked quest colour", hl = "untracked",
		line = "Their icon and marker, not their title", needs = "showUntracked" },
	colorBadge = { kind = "colour", name = "Party badge", long = "Party badge colour", hl = "party",
		line = "The badge and its icon or text, not the number", needs = "party", words = "group" },
	colorSearch = { kind = "colour", name = "Search highlight", short = "The letters found", long = "Search highlight colour", hl = "search",
		line = "Matching letters while you search the tracker", words = "find filter match" },

	-- Title bar
	titleStyle = { kind = "pictures", name = "Title style", shown = Plain, line = "What the title stands on",
		options = Listed(F.TITLE_STYLES), picture = "titleStyle", columns = 3, tall = 44,
		get = function()
			local style = F.TitleStyle()
			return style and style.key or "line"
		end, words = "top bar header heading line band scroll stone rods pressed hollow look" },
	titleColor = { kind = "stone", name = "Title bar background", long = "Title bar background colour", shown = Plain, line = "The colour behind the title",
		keys = { "bandColor", "scrollColor", "pressedColor" }, options = Listed(F.TITLE_COLORS),
		key = function() -- each style keeps its own
			local style = F.TitleStyle()
			return style and style.color or "bandColor"
		end,
		get = function()
			return F.TitleColor(F.TitleStyle() or {}).key
		end,
		needs = function()
			local style = F.TitleStyle()
			return not (style and style.color) and "Only for Band, Scroll and Pressed" or nil
		end, words = "top bar header stone colour color dark light brown slate blue faction alliance horde" },
	titlePicture = { kind = "pictures", name = "Title bar background", theme = true, line = "What is behind the title",
		options = Named(TITLES, { "none", "None" }),
		picture = "title", columns = 3, tall = 44, bare = true, words = "top bar header artwork picture image off frosted" },
	framedTitle = { kind = "pictures", name = "Title style", long = "Framed title style", shown = Framed, line = "The line under the title, and how tall its bar is",
		options = Named(F.FRAMED_TITLES, { "usual", "Line" }), picture = "framedTitle", columns = 3, tall = 54, bare = true,
		needs = NoFrame, words = "top bar header heading line point slim small" },
	framedFill = { kind = "pictures", name = "Title bar background", long = "Framed title bar background", shown = FramedTitle, line = "Faction is dark blue, or dark red for the Horde",
		options = { { "stone", "Stone" }, { "slate", "Slate" }, { "faction", "Faction" } }, picture = "framedFill", columns = 3, tall = 44, bare = true,
		words = "top bar header heading background colour color alliance horde blue red grey gray" },
	titleEdge = Edge("colorHead", "Title bar text shadow", "top bar header quest count"),
	titleIcons = { kind = "pictures", name = "Title bar icons", line = "Design of the buttons in the title bar", show = { buttons = true },
		options = Listed(F.TITLE_ICONS), picture = "titleIcons", columns = 3,
		get = function()
			return F.TitleIcons().key
		end, words = "top header buttons iconography style pin cog magnifying glass padlock" },
	questCount = { kind = "switch", name = "Quest count", short = "How many are in your log", long = "Quest count in the title bar",
		line = "How many quests are in your log, tracked or not", more = "Amber with two places left, red when your log is full",
		words = "top header number log full limit maximum how many total" },
	countShade = { kind = "switch", name = "Quest count shadow", theme = true, short = "Makes it easier to read",
		line = "A soft shadow that makes the quest count easier to read", needs = function()
			return O.WaitsFor("questCount") or Q.Get("titlePicture") == "none" and "Requires a title bar background" or nil
		end, words = "top header number shade dark darken readable contrast" },
	alwaysShowIcons = { kind = "switch", name = "Always show buttons", short = "Off: only on hover", long = "Always show title bar buttons",
		line = "When off, they appear as you hover over the title bar", show = { buttons = true },
		words = "top header icons cog magnifying glass padlock fade mouseover" },
	superFocus = { kind = "switch", name = "Focus mode button", short = "Folds the other quests", hl = "target", show = { buttons = true },
		line = "Collapses every quest except the one you focus",
		more = "Adds a button to the title bar to turn it on and off",
		values = function(on)
			-- It starts unlit each time, so that the list never folds before the button is clicked.
			return on and { superFocus = true, focusQuest = false } or { superFocus = false }
		end, words = "super fold the rest target single one hide others" },
	searchZones = { kind = "switch", name = "Search zone names", short = "Also finds quests by zone", hl = "search",
		line = "The tracker's search also finds quests by their zone", needs = "grouping", words = "find filter match" },

	-- Zone headings
	zoneEdge = Edge("colorZone", "Zone heading text shadow", "zone names headings", "grouping"),
	boldZones = { kind = "switch", name = "Bold headings", short = "Heavier letters", long = "Bold zone headings", line = "Heavier letters, in place of a deep shadow",
		needs = function()
			if not Q.db.grouping then
				return O.TurnOn("grouping")
			end
			return Q.TextEdge("zoneEdge") == "OUTLINE" and "Not available with outlined text (Text shadow)" or nil
		end, words = "zone names font text thick" },
	grouping = { kind = "switch", name = "Group quests by zone", short = "A heading for each zone", hl = "group", line = "Lists quests under a heading for each zone",
		words = "category names" },
	zoneSize = { kind = "slider", name = "Heading size", long = "Zone heading size", hl = "zfs",
		line = "Font size of zone names, always larger than quest text", max = ZONE_MOST,
		min = function()
			return Q.Get("fontSize") + 1
		end, needs = "grouping", words = "zone names headings font text bigger smaller letters" },
	zoneLanguage = { kind = "steps", name = "Zone heading language", line = "Translates zone names only", needs = "grouping",
		options = function()
			local options = { { "auto", "Game language" } }
			for _, locale in ipairs(Q.ZoneLocales) do
				options[#options + 1] = { locale, Q.LocaleName(locale) }
			end
			return options
		end, words = "zone names locale translate translation" },

	-- Quest text
	textEdge = Edge("colorTitle", "Quest text shadow", "quests"),
	fontSize = { kind = "slider", name = "Text size", leads = true, hl = "fs", line = "Font size of quests, taking the zone headings along",
		min = 10, max = 20,
		values = TextSize, words = "font bigger smaller letters quests" },
	levels = { kind = "steps", name = "Quest level", keys = { "levels", "questType" }, hl = "lvl",
		line = "Shown before the title, with or without the quest type", options = { { "none", "Hidden" }, { "level", "Level [60]" },
		{ "type", "Level & type [60D]" } },
		more = "Quest types: D is dungeon, R is raid, + is group",
		get = function()
			return not Q.db.levels and "none" or Q.db.questType and "type" or "level"
		end,
		values = function(choice)
			return choice == "none" and { levels = false } or { levels = true, questType = choice == "type" }
		end, words = "number dungeon raid elite group letter before names" },
	questHover = { kind = "pictures", name = "Hover style", long = "Quest hover style", hl = "fs", line = "How a quest lights up under the mouse",
		picture = "questHover", columns = 2, tall = 60,
		show = { hover = true },
		options = Listed(T.HOVER_STYLES), get = T.HoverStyle, words = "mouseover highlight glow point" },

	-- Quest icons
	poiStyle = { kind = "pictures", name = "Icon style", long = "Quest icon style", hl = "poi", needs = "showFocusIcons",
		line = "Design of the icon beside each quest", options = Named(T.POI_STYLES), picture = "icon",
		get = T.PoiStyle, words = "quest icons focus poi" },
	focusEffect = { kind = "pictures", name = "Focus effect",
		line = function()
			return NoMaps(Q.Get("focusEffect")) or "A short animation when you focus a quest"
		end, blocks = NoMaps,
		more = "You focus a quest by clicking its icon",
		options = Named(Q.FOCUS_EFFECTS, { "none", "None" }, Q.HasEffect), picture = "focusEffect",
		needs = function()
			return O.WaitsFor("showFocusIcons") or O.WaitsFor("animSpeed")
		end, words = "quest effects animated animation supertrack click icon" },
	showFocusIcons = { kind = "switch", name = "Show quest icons", short = "Click one to focus that quest", hl = "poi",
		line = "Click an icon to focus that quest", words = "focus supertrack poi" },
	poiSize = { kind = "slider", name = "Icon size", long = "Quest icon size", hl = "poi", line = "Size of the icon beside each quest", min = 16,
		max = 40,
		needs = "showFocusIcons", words = "quest icons focus poi bigger smaller" },

	-- Progress bars
	bars = { kind = "switch", name = "Show progress bars", hl = "bars", line = "Under objectives with a count, such as 9/15",
		words = "goal objective" },
	barHeight = { kind = "slider", name = "Bar thickness", long = "Progress bar thickness", hl = "bars", line = "Height of each progress bar",
		min = 1, max = 6, needs = "bars", words = "progress bars thick thin height size" },
	barStyle = { kind = "switch", name = "Segmented bars", long = "Segmented progress bars", hl = "bars", line = "One segment for each item needed",
		more = "Objectives that need more than 30 keep a smooth bar",
		needs = "bars",
		get = function()
			return Q.Get("barStyle") == "segmented"
		end,
		values = function(on)
			return { barStyle = on and "segmented" or "smooth" }
		end, words = "progress segments pieces smooth style" },

	-- Party badge
	party = { kind = "switch", name = "Show party badge", short = "How many others are on a quest", hl = "party",
		line = "How many others in your party are on the quest",
		more = "Far away, they only count if you both use Questie", words = "group friends members count share how many" },
	partyShare = { kind = "switch", name = "Click to share", short = "Shares the quest with your party", long = "Click the party badge to share", hl = "party",
		line = "Clicking the badge shares the quest with your party",
		needs = "party", words = "group send badge" },
	partyStyle = { kind = "steps", name = "Badge label", long = "Party badge label", hl = "party",
		line = "Shown beside the number: an icon, or the word Party",
		options = { { "icon", "Icon" }, { "text", "Text" } }, needs = "party", words = "group person word shows" },
	badgeStyle = { kind = "pictures", name = "Badge style", long = "Party badge style", hl = "party", line = "Shape and fill of the badge",
		needs = "party", picture = "badge", tall = 50,
		options = function()
			return Listed(Q.Party.STYLES)
		end,
		get = Q.Party.Style, words = "party group icon text pill" },

	-- Size and position
	preset = { kind = "steps", name = "Layout preset", keys = Q.PRESET_KEYS, get = Q.PresetName, live = true,
		line = "Sets text, icon and spacing sizes together",
		more = function()
			return Q.PresetName() == "custom" and "Custom: you changed one of those sizes yourself" or nil
		end,
		options = { { "comfortable", "Comfortable" }, { "compact", "Compact" }, { "custom", "Custom", alone = true } },
		values = Q.PresetValues, words = "density spacing roomy tight size" },
	scale = { kind = "slider", name = "Scale", long = "Tracker scale", min = 0.7, max = 1.6, step = 0.01, format = Percent, live = true,
		line = "Size of the whole tracker",
		more = function()
			return Q.db.scale > 1 and "The preview is cut off" or nil
		end,
		words = "size zoom letters bigger smaller" },
	place = { kind = "button", name = "Position", long = "Tracker position", keys = {}, words = "lock unlock place move drag resize",
		line = function()
			return Q.db.locked and "Unlock to move or resize the tracker" or "Drag it on your screen, then lock it"
		end },
	width = { kind = "slider", name = "Width", long = "Tracker width", line = "Long quest titles wrap to fit", min = 220, max = 700,
		more = "This preview keeps its width", words = "wide narrow size" },
	maxHeight = { kind = "slider", name = "Maximum height", line = "The list scrolls when your quests don't fit", min = 120, max = 1200,
		words = "max tall long scroll size" },
	autoHeight = { kind = "switch", name = "Auto height", short = "Shrinks to fit your quests", line = "Shrinks to fit your quests. Off keeps the maximum height",
		words = "automatic shorter grow fit size" },

	-- Spacing
	questGap = { kind = "slider", name = "Quest spacing", hl = "qg", line = "Space between one quest and the next", min = 0, max = 20,
		words = "gap between" },
	spacing = { kind = "slider", name = "Line spacing", hl = "lg",
		line = "Space between a quest's title and its objectives", min = 0, max = 10, words = "gap under lines" },
	zoneGap = { kind = "slider", name = "Zone spacing", hl = "zg", max = 20,
		line = function() -- where it is a band there is as much under it
			return F.ThemeArt() and "Space above and below each zone heading" or "Space above each zone heading"
		end,
		min = function()
			return F.ThemeArt() and 4 or 0
		end, needs = "grouping", words = "gap names" },
	zonePad = { kind = "slider", name = "Quest area padding", hl = "zp", line = "Space above and below the quests in each zone", max = 20,
		min = function() -- closer than that and the first quest's icon is on the heading's line
			return Plain() and F.UNDER_LINE or 0
		end,
		needs = function()
			return O.WaitsFor("grouping") or not Plain() and NoArt() or nil
		end,
		words = "zone gap top bottom margin room inside container" },
	barGap = { kind = "slider", name = "Bar spacing", long = "Progress bar spacing", hl = "bars", line = "Space between an objective and its bar",
		min = 0, max = 10, needs = "bars", words = "gap above" },
	indent = { kind = "slider", name = "Quest indent", hl = "ind", line = "Distance of quests from the left edge", min = 0, max = 40,
		-- Kept apart with icons (from the list's left edge to the icon) and without (from the zone name).
		key = function()
			return T.PoiShown() and "poiIndent" or "indent"
		end, words = "gap space spacing left offset margin" },

	-- Quest list
	questSort = { kind = "steps", name = "Sort order", hl = "diff", line = "Order of quests within each zone",
		options = { { "none", "Recently tracked" }, { "easy", "Easiest first" }, { "hard", "Hardest first" } }, words = "sorting level difficulty" },
	currentFirst = { kind = "switch", name = "Current zone first", short = "Your zone at the top of the list", hl = "first", line = "Moves the zone you're in to the top of the list",
		needs = "grouping",
		words = "order sort" },
	completeOrder = { kind = "steps", name = "Completed quests", long = "Completed quest position", hl = "done",
		line = "Where quests go once they are ready to hand in",
		options = { { "top", "Top" }, { "none", "With the rest" }, { "bottom", "Bottom" } },
		words = "finished quests sort order done complete turn in" },
	foldComplete = { kind = "switch", name = "Collapse completed quests", hl = "done",
		line = "Hides the objectives of completed quests", words = "finished quests fold hide done ready only name" },
	showUntracked = { kind = "switch", name = "Show untracked quests", hl = "untracked",
		line = "Adds the rest of your quest log to the list",
		more = "They stay untracked: only this tracker lists them", words = "all hidden missing limit" },
	untrackedMarker = { kind = "pictures", name = "Untracked marker", keys = { "untrackedMarker", "markerStyle" }, picture = "marker", columns = 3, tall = 28,
		hl = "untrackedMarker", line = "Sets untracked quests apart from the rest", needs = "showUntracked",
		options = function()
			local options = Listed(T.MARKER_STYLES)
			options[#options + 1] = { "none", "None" }
			return options
		end,
		get = function()
			return T.MarkerStyle() or "none"
		end,
		values = function(choice)
			return choice == "none" and { untrackedMarker = false } or { untrackedMarker = true, markerStyle = choice }
		end, words = "mark tag label" },

	-- General
	enabled = { kind = "switch", name = "Enable the tracker", short = "Off goes back to Blizzard's", line = "Turn off to go back to Blizzard's tracker", words = "clean quest tracker disable show" },
	hideBlizzard = { kind = "switch", name = "Show Blizzard's tracker", short = "Keeps both on screen", line = "Keeps both on screen, for scenarios or achievements",
		get = function()
			return not Q.db.hideBlizzard
		end,
		values = function(on)
			return { hideBlizzard = not on }
		end, words = "default original game's own hide" },
	animSpeed = { kind = "steps", name = "Animation speed", asked = "animations", hl = "anim", options = { { "off", "Off" }, { "snappy", "Fast" },
		{ "smooth", "Slow" } },
		line = "How quickly the list folds and fades", more = "Off also stops background and focus effects",
		words = "motion performance disable" },
	reset = { kind = "button", name = "Reset all settings", keys = {}, line = "Restores the defaults of every module and of the tracker",
		more = "Saved at once, and moves the tracker back too", words = "reset everything defaults put back" },
}
for id, spec in pairs(O.SETTINGS) do
	spec.id, spec.long = id, spec.long or spec.name
	spec.keys = spec.keys or id == "indent" and { "indent", "poiIndent" } or { id }
end

------------------------------------------------------------------------------------------------------------------------
-- The pages
------------------------------------------------------------------------------------------------------------------------
local MODULE, TRACKER = "module", "tracker"
O.PAGES = {
	{ id = "title", group = MODULE, column = 1, name = "Title bar", rows = { "titleStyle", "titleColor", "titlePicture", "framedTitle", "framedFill",
		"colorHead", "titleEdge", CARD, "titleIcons" } },
	{ id = "background", group = MODULE, column = 1, name = "Background", rows = { "background",
		{ block = "Zones" }, "zoneStyle", { maps = "Maps", line = "Each zone's own map, behind its name and its quests", "headMap", "questMap" }, CARD, "effect", "effectPlace",
		"opacity", "effectStrength", "backgroundStrength", "backgroundSpeed" }, called = { zoneStyle = "Style" },
		pinned = { "opacity", "effectStrength", "backgroundStrength", "backgroundSpeed" } },
	{ id = "border", group = MODULE, column = 1, name = "Border", rows = { "borderFinish", CARD, "borderWeight", "cornerSize", "padding" } },
	{ id = "colours", group = MODULE, column = 1, name = "Colours", overview = true, rows = {
		{ side = "Title bar", line = "Above the list", "colorHead" },
		{ side = "Zone headings", line = "The name of each zone", "colorZone", "colorCount" },
		{ side = "Each quest", line = "Title and objectives", "colorTitle", "colorObjective" }, { side = true, "colorDone", "colorUntracked" },
		{ side = "Bar and badge", line = "On a quest", "colorBar", "colorBadge" } } },
	{ id = "spacing", group = MODULE, column = 1, name = "Sizes & spacing", overview = true, rows = {
		"preset", CARD, -- from the outside in, and what goes round all of it
		{ side = "Zone headings", line = "The name of each zone", "zoneSize", "zoneGap" },
		{ side = "Quests in a zone", line = "The list under a heading", "zonePad", "questGap" },
		{ side = "Each quest", line = "Icon, title and objectives", "fontSize", "poiSize" }, { side = true, "spacing", "indent" },
		{ side = "Progress bars", line = "Under an objective", "barHeight", "barGap" },
		{ side = "Border", line = "Round the whole tracker", "borderWeight", "padding" } } },
	{ id = "zones", group = MODULE, column = 2, name = "Zone headings", rows = { "zoneEdge", { side = "Text", line = "The name of each zone", "zoneSize", "boldZones" },
		{ side = "Colours", line = "Name and number", "colorZone", "colorCount" }, { side = "Zone maps", line = "Behind name and quests", "headMap", "questMap" },
		{ side = "Spacing", line = "Around the heading", "zoneGap", "zonePad" } } },
	{ id = "text", group = MODULE, column = 2, name = "Quest text", rows = { "textEdge", CARD, "questHover",
		CARD, { side = "Text", line = "Letters and lines", "fontSize", "spacing" }, { side = "Spacing", line = "Around each quest", "questGap", "indent" },
		{ side = "Colours", line = "Title and objectives", "colorTitle", "colorObjective" }, { side = true, "colorDone" } } },
	{ id = "icons", group = MODULE, column = 2, name = "Quest icons", rows = { { "showFocusIcons", "poiSize" }, "poiStyle", CARD, "focusEffect",
		{ block = "Untracked quests" }, "colorUntracked", "untrackedMarker" } },
	{ id = "bars", group = MODULE, column = 2, name = "Progress bars", rows = { "bars", "barStyle", CARD, "colorBar", "barHeight", "barGap" } },
	{ id = "badge", group = MODULE, column = 2, name = "Party badge", rows = { "badgeStyle", "colorBadge", "partyStyle" } },

	{ id = "general", group = TRACKER, column = 1, name = "General", rows = {
		{ news = "New: zone maps", line = "Behind zone names and quests", part = "headMap" },
		CARD, { "enabled", "hideBlizzard" }, CARD, "zoneLanguage", "animSpeed", CARD, "reset" } },
	{ id = "size", group = TRACKER, column = 1, name = "Size & position", rows = {
		"place", { block = "Size" }, { "scale", "width" }, { "maxHeight", "autoHeight" } } },
	{ id = "top", group = TRACKER, column = 1, name = "Title bar & search", rows = {
		{ side = "Title bar", line = "Beside the title", "questCount", "countShade" }, { side = "Buttons", line = "In the title bar", "alwaysShowIcons", "superFocus" },
		{ side = "Search", line = "The magnifying glass", "searchZones", "colorSearch" } } },
	{ id = "sorting", group = TRACKER, column = 2, name = "Sorting", rows = {
		{ block = "Quests" }, "questSort", "completeOrder", { block = "Zones" }, "currentFirst" } },
	{ id = "list", group = TRACKER, column = 2, name = "Quest list", rows = {
		{ block = "Zones" }, "grouping", { block = "Quests" }, "levels", "foldComplete", { block = "Untracked quests" }, "showUntracked" } },
	{ id = "share", group = TRACKER, column = 2, name = "Party badge", rows = { "party", "partyShare" } },
}
-- What stands over the two columns of their names.
O.COLUMNS = { [MODULE] = { "Look", "Quests" }, [TRACKER] = { "Tracker", "Quests" } }

-- page.ids: the settings on it, in their order. page.under[id]: the heading that one stands under, or "".
for _, page in ipairs(O.PAGES) do
	local block = ""
	page.ids, page.under = {}, {}
	for _, row in ipairs(page.rows) do
		block = type(row) == "table" and (row.block or row.maps or row.side ~= true and row.side or row == CARD and "") or block
		for _, id in ipairs(type(row) == "table" and row or { row }) do
			page.ids[#page.ids + 1], page.under[id] = id, block
		end
	end
end

-- Where a click on a part of the tracker leads, by the setting whose place it is (OptionsSample.lua): the page, and what the part is
-- called. `bring`: it isn't at the top of that page; "top": it goes there, with what is under it in view as well.
O.PARTS = {
	effect = { page = "background", name = "Background effect", bring = true },
	borderFinish = { page = "border", name = "Border" },
	background = { page = "background", name = "Background" },
	headMap = { page = "background", name = "Zone heading background", bring = true },
	questMap = { page = "background", name = "Quest background", bring = "top" },
	titlePicture = { page = "title", name = "Title bar" },
	colorHead = { page = "title", name = "Title", bring = true },
	colorZone = { page = "zones", name = "Zone heading" },
	colorCount = { page = "zones", name = "Quest numbers", bring = true },
	colorTitle = { page = "text", name = "Quest text" },
	colorObjective = { page = "text", name = "Objectives", bring = true },
	colorDone = { page = "text", name = "Completed quest", bring = true },
	colorBar = { page = "bars", name = "Progress bar" },
	colorUntracked = { page = "icons", name = "Untracked quest", bring = true },
	colorBadge = { page = "badge", name = "Party badge" },
	poiStyle = { page = "icons", name = "Quest icon" },
}
