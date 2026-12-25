-- Clean Quest Tracker: every setting in the settings window, and the page it is on. Its texts are here and nowhere else: what a setting is
-- called, what its choices are called, and the line under its name that says what it does. OptionsChanges.lua reads and saves them,
-- OptionsRows.lua draws them, and OptionsSearch.lua finds them.
--
-- O.SETTINGS has each by its id, which is also the saved setting unless it says otherwise:
--   kind      "slider", "switch", "steps" (a few words, one at a time), "pictures", "colour" or "button"
--   name      what it is called: the usual term for it, one to four words ("Opacity", "Corner radius"), never a sentence. `long`: in Undo and
--             in the list of changes, where the name says too little away from its page
--   line      what stands under the name, always: what it does, in one plain line of WIDTH (OptionsRows.lua). Can be a function
--   more      what is said under the tracker while the mouse is on it, for the few that need more. Can be a function; `live`: as it changes
--             under the hand
--   asked     what another setting that waits for this one calls it, if not by its name
--   keys      the saved settings it is made of, when that isn't its id alone; get() is what is chosen now, and values(choice) the saved
--             settings for a choice. A few are two saved settings that are one choice to the player
--   key       a function, for one that is kept in two places: which of them counts now
--   home      the page the search and the list of changes put it on, if not the first below that isn't Colours
--   options   of steps and pictures: { choice, name } each, or a function that returns them (they can go by the theme)
--   min max step format   of a slider; min can be a function
--   shown     a function: whether it has a line at all. `with`: only while that line is open. `theme`: only with a theme on
--   needs     what has to be on first. The id of a switch, or a function that returns the words to say
--   follow    of a slider: draws the tracker between two steps, as what it changes goes with the hand
--   light     leaves the quests' own rows as they are, so they aren't drawn again at each step (tests/test_rows.lua)
--   hl        what is shaded on the real tracker while the mouse is on it (TrackerHighlight.lua)
--   show      what the tracker in the window shows meanwhile: `buttons` of its title bar, a quest under the mouse (`hover`)
--   words     what else people may call it, for the search
--
-- O.PAGES is the list at the left. A page's rows are ids; { "id", "Name" } where it goes by another name there; or { block = ... }, a
-- heading: "theme" (what follows changes only the theme that is on), "all" (it changes all of them), or its words.
-- A setting can be on two pages.

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local LIMITS = F.BACKDROP_LIMITS

local function Percent(value)
	return ("%d%%"):format(math.floor(value * 100 + 0.5))
end

local function Themed()
	return Q.ThemeKey() ~= "original"
end

-- Without a theme there are pictures to choose from, some of them moving: whether one of those is on.
local function Pictured()
	return not Themed() and Q.Get("backdrop") and Q.Background().layers ~= nil
end

-- What can be chosen from a list of looks ({ key, name, theme }) with the theme that is on, after `first`.
local function Named(list, first)
	return function()
		local options = { first }
		for _, entry in ipairs(list) do
			if not entry.theme or entry.theme == Q.ThemeKey() then
				options[#options + 1] = { entry.key, entry.name }
			end
		end
		return options
	end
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

------------------------------------------------------------------------------------------------------------------------
-- The settings
------------------------------------------------------------------------------------------------------------------------
local HARD = "difficulty" -- the choice for quest names in the colour of how hard a quest is
local ZONE_MOST = 24

-- Text size takes the zone names along, by as much as they are larger now. How much that was is kept, so that going to the end of the slider
-- and back changes nothing.
local together = {}
local function TextSize(size)
	local db = Q.db
	if together.font ~= db.fontSize or together.zone ~= db.zoneSize then
		together.more = db.zoneSize - db.fontSize
	end
	together.font, together.zone = size, math.max(size + 1, math.min(ZONE_MOST, size + together.more))
	return { fontSize = size, zoneSize = together.zone }
end

O.SETTINGS = {
	theme = { kind = "pictures", name = "Theme", options = Listed(Q.THEMES), columns = 2, height = 88, gap = 20, picture = "theme",
		get = Q.ThemeKey, words = "themes look skin style" },

	-- Background
	background = { kind = "pictures", light = true, name = "Background picture", keys = { "background", "backdrop" },
		line = "Shown behind your quests", picture = "background", columns = 3,
		height = function()
			return Themed() and 58 or 50
		end,
		options = function()
			local options = { { "none", "None" } }
			for _, background in ipairs(Q.BackgroundsOf(Q.ThemeKey())) do
				options[#options + 1] = { background.key, background.theme and "Theme default" or background.name }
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
			if not Q.Get("backdrop") then -- as dark as the theme has it, so it shows however faint the last one was made
				local darkness = Q.OpacityKey(Q.FindBackground(choice))
				values[darkness] = Q.Own(darkness)
			end
			return values
		end, words = "wallpaper panel animated sky transparent off" },
	opacity = { kind = "slider", light = true, name = "Opacity", long = "Background opacity",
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
		end, follow = F.ApplyPanel, words = "how dark darkness background transparency transparent alpha see through brightness dim" },
	effect = { kind = "pictures", name = "Background effect", theme = true, line = "An animated scene behind your quests, hidden in combat",
		light = true, options = Named(Q.EFFECTS, { "none", "None" }), picture = "effect", height = 58,
		columns = function(count)
			return count > 6 and 4 or 3
		end, needs = "animSpeed", words = "moving scene effects animated animation motion" },
	effectPlace = { kind = "switch", name = "Foreground effect", theme = true, with = "effect",
		light = true, line = "Draws the effect over your quests instead of behind them",
		shown = function()
			local effect = Q.Effect()
			return effect ~= nil and effect.front == true
		end,
		get = function()
			return Q.Get("effectPlace") == "front"
		end,
		values = function(on)
			return { effectPlace = on and "front" or "behind" }
		end, words = "background effects in front over behind text words" },
	effectStrength = { kind = "slider", name = "Effect intensity", long = "Background effect intensity", theme = true, with = "effect",
		line = "How strongly the effect shows", light = true, min = 0.3, max = 1.5, step = 0.01, format = Percent,
		shown = function()
			return Q.Effect() ~= nil
		end, follow = F.ApplyPanel, words = "background effects strength fade faint bright visible" },
	headMap = { kind = "slider", name = "Zone heading map", theme = true, line = "Opacity of the zone's map behind its heading. 0% is off",
		light = true, min = 0, max = 1, step = 0.01, format = Percent, needs = "grouping", follow = T.LayoutTheme,
		words = "background picture headings behind zones strength" },
	questMap = { kind = "slider", light = true, name = "Quest map", theme = true,
		line = "Opacity of the zone's map behind its quests. 0% is off", min = 0, max = 1, step = 0.01, format = Percent,
		needs = "grouping", follow = T.LayoutTheme, words = "background picture zones behind strength" },
	backgroundStrength = { kind = "slider", light = true, name = "Background intensity", shown = Pictured, line = "How strongly the picture shows",
		min = LIMITS.backgroundStrength[1], max = LIMITS.backgroundStrength[2], step = 0.01, format = Percent, follow = F.ApplyPanel,
		words = "background picture strength fade faint bright visible" },
	backgroundSpeed = { kind = "slider", name = "Background speed", shown = Pictured, line = "How fast the picture moves. 0% is still",
		min = 0, max = 2, step = 0.01, light = true, format = Percent, needs = "animSpeed", words = "picture movement animated animation motion still slow fast" },

	-- Border
	borderFinish = { kind = "pictures", light = true, name = "Border style", keys = { "borderFinish", "border" },
		line = "The frame around the tracker", options = Named(F.BORDERS, { "none", "None" }), picture = "border", columns = 3, height = 62,
		get = function()
			return Q.Get("border") and F.BorderFinish() or "none"
		end,
		values = function(choice)
			return choice == "none" and { border = false } or { border = true, borderFinish = choice }
		end, words = "outline frame edge metal finish off" },
	borderWeight = { kind = "slider", name = "Border thickness", line = "Width of the border line", min = LIMITS.borderWeight[1],
		light = true, max = LIMITS.borderWeight[2], step = 0.1, needs = NoBorder, follow = F.ApplyPanel, words = "border weight thick thin width" },
	cornerSize = { kind = "slider", light = true, name = "Corner radius", line = "How rounded the corners are. 0 is square", min = LIMITS.cornerSize[1],
		max = LIMITS.cornerSize[2], needs = NoFrame, follow = F.ApplyPanel, words = "border round corners rounded size" },
	padding = { kind = "slider", name = "Padding", line = "Space between the border and your quests",
		min = LIMITS.padding[1], max = LIMITS.padding[2], needs = NoFrame, follow = F.ApplyPanel, words = "border gap inside spacing margin space" },

	-- Colours
	colorHead = { kind = "colour", name = "Title", long = "Title colour", hl = "title",
		line = 'The word "Quests" in the title bar', words = "header top" },
	colorZone = { kind = "colour", name = "Zone headings", long = "Zone heading colour", hl = "zfs",
		line = function() -- a theme has the others a shade darker
			return Themed() and "The zone names. Your current zone is the brightest" or "The zone names above your quests"
		end, needs = "grouping", words = "names" },
	colorCount = { kind = "colour", name = "Quest count", long = "Quest count colour", hl = "zcount",
		line = "The number of quests beside each zone heading", needs = "grouping", words = "zone number" },
	colorTitle = { kind = "colour", name = "Quest titles", long = "Quest title colour", keys = { "colorTitle", "difficulty" }, hl = "diff",
		line = "Coloured by difficulty, or all in one colour", first = { HARD, "By difficulty" },
		more = "By difficulty: green is easy, yellow is your level, red is too hard",
		get = function()
			return Q.Get("difficulty") and HARD or Q.Get("colorTitle")
		end,
		values = function(choice)
			return choice == HARD and { difficulty = true } or { difficulty = false, colorTitle = choice }
		end, words = "names difficulty level yellow red green grey gray" },
	colorObjective = { kind = "colour", name = "Objectives", long = "Objective colour", hl = "obj",
		line = "The lines under each quest title", words = "goals what to do" },
	colorDone = { kind = "colour", name = "Completed quests", long = "Completed quest colour", hl = "done",
		line = "Titles of quests that are ready to hand in", words = "complete finished ready done turn in" },
	colorBar = { kind = "colour", name = "Progress bars", long = "Progress bar colour", hl = "bars", line = "The filled part of each bar",
		needs = "bars" },
	colorUntracked = { kind = "colour", name = "Untracked quests", long = "Untracked quest colour", hl = "untracked",
		line = "Their icon and marker, not their title", needs = "showUntracked" },
	colorBadge = { kind = "colour", name = "Party badge", long = "Party badge colour", hl = "party",
		line = "The badge and its icon or text, not the number", needs = "party", words = "group" },
	colorSearch = { kind = "colour", name = "Search highlight", long = "Search highlight colour", hl = "search",
		line = "Matching letters while you search the tracker", words = "find filter match" },

	-- Title bar
	titlePicture = { kind = "pictures", name = "Title bar artwork", theme = true, line = "The picture behind the title",
		light = true, options = { { "none", "None" }, { "adventurer", "Old map" }, { "thunder", "Mulgore" }, { "darnassus", "Moonlit temple" } },
		picture = "title", columns = 3, height = 40, words = "top bar header picture image off" },
	alwaysShowIcons = { kind = "switch", light = true, name = "Always show buttons", long = "Always show title bar buttons",
		line = "When off, they appear as you hover over the title bar", show = { buttons = true },
		words = "top header icons cog magnifying glass padlock fade mouseover" },
	superFocus = { kind = "switch", light = true, name = "Focus mode button", hl = "target", show = { buttons = true },
		line = "Collapses every quest except the one you focus",
		more = "Adds a button to the title bar that turns focus mode on and off",
		values = function(on)
			-- It starts unlit each time, so that the list never folds before the button is clicked.
			return on and { superFocus = true, focusQuest = false } or { superFocus = false }
		end, words = "super fold the rest target single one hide others" },
	searchZones = { kind = "switch", light = true, name = "Search zone names", hl = "search",
		line = "The tracker's search also finds quests by their zone", needs = "grouping", words = "find filter match" },

	-- Zone headings
	boldZones = { kind = "switch", name = "Bold headings", long = "Bold zone headings", line = "Heavier letters for zone names",
		needs = function()
			if not Q.db.grouping then
				return O.TurnOn("grouping")
			end
			return Q.TextEdge() == "OUTLINE" and "Not available with the Outline text shadow (Quest text page)" or nil
		end, words = "zone names font text thick" },
	grouping = { kind = "switch", name = "Group quests by zone", hl = "group", line = "Lists quests under a heading for each zone",
		words = "category names" },
	zoneSize = { kind = "slider", name = "Heading size", long = "Zone heading size", hl = "zfs", light = true,
		line = "Font size of zone names, always larger than the quest text", max = ZONE_MOST,
		min = function()
			return Q.db.fontSize + 1
		end, needs = "grouping", words = "zone names headings font text bigger smaller letters" },
	zoneLanguage = { kind = "steps", name = "Heading language", long = "Zone heading language", line = "Translates zone names only", needs = "grouping",
		options = function()
			local options = { { "auto", "Game language" } }
			for _, locale in ipairs(Q.ZoneLocales) do
				options[#options + 1] = { locale, Q.LocaleName(locale) }
			end
			return options
		end, words = "zone names locale translate translation" },

	-- Quest text
	textEdge = { kind = "steps", name = "Text shadow", line = "A shadow or outline that keeps text readable",
		options = Listed(Q.TEXT_EDGES), words = "edge outline drop font words letters dark readable" },
	fontSize = { kind = "slider", name = "Text size", hl = "fs", home = "place", line = "Font size of quests, taking the zone headings along",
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
	questHover = { kind = "steps", name = "Hover style", long = "Quest hover style", hl = "fs", line = "How a quest lights up under the mouse",
		show = { hover = true },
		options = Listed(T.HOVER_STYLES), get = T.HoverStyle, words = "mouseover highlight glow point" },

	-- Quest icons
	poiStyle = { kind = "pictures", name = "Icon style", long = "Quest icon style", hl = "poi", needs = "showFocusIcons",
		line = "Design of the icon beside each quest", options = Named(T.POI_STYLES), picture = "icon",
		columns = 2, height = 54, get = T.PoiStyle, words = "quest icons focus poi" },
	focusEffect = { kind = "pictures", light = true, name = "Focus effect", theme = true,
		line = "A short animation when you focus a quest",
		more = "Click a quest's icon to focus it: the game's arrow then leads you there",
		options = Named(Q.FOCUS_EFFECTS, { "none", "None" }), picture = "focusEffect", columns = 3, height = 54,
		needs = function()
			return O.WaitsFor("showFocusIcons") or O.WaitsFor("animSpeed")
		end, words = "quest effects animated animation supertrack click icon" },
	showFocusIcons = { kind = "switch", name = "Show quest icons", hl = "poi",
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
			return Q.db.barStyle == "segmented"
		end,
		values = function(on)
			return { barStyle = on and "segmented" or "smooth" }
		end, words = "progress segments pieces smooth style" },

	-- Party badge
	party = { kind = "switch", name = "Show party badge", hl = "party",
		line = "How many others in your party are on the quest",
		more = "Party members far away only count if you both use Questie", words = "group friends members count share how many" },
	partyShare = { kind = "switch", name = "Click to share", long = "Click the party badge to share", hl = "party",
		line = "Clicking the badge shares the quest with your party",
		light = true, needs = "party", words = "group send badge" },
	partyStyle = { kind = "steps", name = "Badge label", long = "Party badge label", hl = "party",
		line = "Shown beside the number: an icon, or the word Party",
		options = { { "icon", "Icon" }, { "text", "Text" } }, needs = "party", words = "group person word shows" },
	badgeStyle = { kind = "pictures", name = "Badge style", long = "Party badge style", hl = "party", line = "Shape and fill of the badge",
		needs = "party", picture = "badge", columns = 3, height = 44,
		options = function()
			return Listed(Q.Party.STYLES)
		end,
		get = Q.Party.Style, words = "party group icon text pill" },

	-- Size and position
	preset = { kind = "steps", name = "Layout preset", keys = Q.PRESET_KEYS, line = "Sets text, icon and spacing sizes together",
		more = "Custom: you changed one of those sizes yourself",
		options = { { "comfortable", "Comfortable" }, { "compact", "Compact" }, { "custom", "Custom", alone = true } },
		values = function(choice)
			local values = {}
			for key, value in pairs(Q.PRESETS[choice]) do
				values[key] = value
			end
			return values
		end, words = "density spacing roomy tight size" },
	scale = { kind = "slider", light = true, name = "Scale", long = "Tracker scale", min = 0.7, max = 1.6, step = 0.01, format = Percent, live = true,
		line = "Size of the whole tracker, text and icons included",
		more = function()
			return Q.db.scale > 1 and "The preview is cut off at this scale" or nil
		end,
		words = "size zoom letters bigger smaller" },
	place = { kind = "button", name = "Position", long = "Tracker position", keys = {}, words = "lock unlock place move drag resize",
		line = function()
			return Q.db.locked and "Unlock to move or resize the tracker" or "Drag it on your screen, then lock it"
		end },
	width = { kind = "slider", name = "Width", long = "Tracker width", line = "Long quest titles wrap to fit", min = 220, max = 700,
		more = "The preview keeps its width: look at your tracker", words = "wide narrow size" },
	maxHeight = { kind = "slider", name = "Maximum height", light = true, line = "The list scrolls when your quests don't fit", min = 120, max = 1200,
		words = "max tall long scroll size" },
	autoHeight = { kind = "switch", name = "Auto height", line = "Shrinks to fit your quests. Off keeps the maximum height",
		words = "automatic shorter grow fit size" },

	-- Spacing
	questGap = { kind = "slider", name = "Quest spacing", hl = "qg", line = "Space between one quest and the next", max = 20,
		min = function()
			return Themed() and F.LeastQuestGap() or 0 -- a theme keeps that much room for its light
		end, words = "gap between" },
	spacing = { kind = "slider", name = "Line spacing", hl = "lg",
		line = "Space between a quest's title and its objectives", min = 0, max = 10, words = "gap under lines" },
	zoneGap = { kind = "slider", name = "Zone spacing", hl = "zg", light = true, max = 20,
		line = function() -- a theme has as much under it
			return Themed() and "Space above and below each zone heading" or "Space above each zone heading"
		end,
		min = function()
			return Themed() and 4 or 0
		end, needs = "grouping", words = "gap names" },
	barGap = { kind = "slider", name = "Progress bar spacing", hl = "bars", line = "Space between an objective and its bar",
		min = 0, max = 10, needs = "bars", words = "gap above" },
	indent = { kind = "slider", name = "Quest indent", hl = "ind", line = "Distance of quests from the left edge", min = 0, max = 40,
		-- Kept apart with icons (from the list's left edge to the icon) and without (from the zone name).
		key = function()
			return T.PoiShown() and "poiIndent" or "indent"
		end, words = "gap space spacing left offset margin" },

	-- Quest list
	questSort = { kind = "steps", name = "Sort order", hl = "diff", line = "Order of quests within each zone",
		options = { { "none", "Recently tracked" }, { "easy", "Easiest first" }, { "hard", "Hardest first" } }, words = "sorting level difficulty" },
	currentFirst = { kind = "switch", name = "Current zone first", hl = "first", line = "Moves the zone you're in to the top of the list",
		needs = "grouping",
		words = "order sort" },
	completeOrder = { kind = "steps", name = "Position in zone", long = "Completed quest position", hl = "done",
		line = "Where quests go once they are ready to hand in",
		options = { { "top", "Top" }, { "none", "With the rest" }, { "bottom", "Bottom" } },
		words = "finished quests sort order done complete turn in" },
	foldComplete = { kind = "switch", name = "Collapse to title", long = "Collapse completed quests", hl = "done",
		line = "Hides the objectives of completed quests", words = "finished quests fold hide done ready only name" },
	showUntracked = { kind = "switch", name = "Show untracked quests", hl = "untracked",
		line = "Adds the rest of your quest log to the list",
		more = "They stay untracked: only this tracker lists them", words = "all hidden missing limit" },
	untrackedMarker = { kind = "steps", name = "Untracked marker", keys = { "untrackedMarker", "markerStyle" },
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
	enabled = { kind = "switch", name = "Enable Clean Quest Tracker", line = "Turn off to go back to Blizzard's tracker", words = "disable show" },
	hideBlizzard = { kind = "switch", name = "Show Blizzard's tracker", line = "Keeps both on screen, for scenarios or achievements",
		get = function()
			return not Q.db.hideBlizzard
		end,
		values = function(on)
			return { hideBlizzard = not on }
		end, words = "default original game's own hide" },
	animSpeed = { kind = "steps", name = "Animation speed", asked = "animations", hl = "anim", options = { { "off", "Off" }, { "snappy", "Fast" },
		{ "smooth", "Slow" } },
		light = true, line = "How quickly the list folds and fades", more = "Off also stops background and focus effects",
		words = "motion performance disable" },
	reset = { kind = "button", name = "Reset all settings", keys = {}, line = "Restores every default setting",
		more = "The tracker's position is reset too", words = "reset everything defaults put back" },
}
for id, spec in pairs(O.SETTINGS) do
	spec.id, spec.long = id, spec.long or spec.name
	spec.keys = spec.keys or id == "indent" and { "indent", "poiIndent" } or { id }
end

------------------------------------------------------------------------------------------------------------------------
-- The pages
------------------------------------------------------------------------------------------------------------------------
-- `sub`: what stands under its name; "theme" and "all" as for a block. `first`: the line that is open when you come to it from the list.
-- `row`: how tall its lines are, if not as usual.
O.PAGES = {
	{ group = "Appearance" },
	{ id = "theme", name = "Theme", sub = "Hover to preview, click to apply", rows = { "theme" } },
	{ id = "background", name = "Background", sub = "theme", first = "background",
		rows = { "background", "opacity", "effect", "effectPlace", "effectStrength", "headMap", "questMap", "backgroundStrength", "backgroundSpeed" } },
	{ id = "border", name = "Border", sub = "theme", first = "borderFinish", rows = { "borderFinish", "borderWeight", "cornerSize", "padding" } },
	{ id = "colours", name = "Colours", sub = "theme", row = 56, rows = { "colorHead", "colorZone", "colorCount", "colorTitle", "colorObjective",
		"colorDone", "colorBar", "colorUntracked", "colorBadge", "colorSearch" }, words = "color hex tint" },
	{ group = "Elements" },
	{ id = "top", name = "Title bar", first = "titlePicture", rows = { { block = "theme" }, "titlePicture", { "colorHead", "Title colour" },
		{ block = "all" }, "alwaysShowIcons", "superFocus", "searchZones" } },
	{ id = "zones", name = "Zone headings", rows = { { block = "theme" }, { "colorZone", "Heading colour" }, "boldZones", { block = "all" },
		"grouping", "zoneSize", "zoneLanguage" } },
	{ id = "quests", name = "Quest text", rows = { { block = "theme" }, { "colorTitle", "Quest title colour" }, "textEdge", { block = "all" },
		"fontSize", "levels", "questHover" } },
	{ id = "icons", name = "Quest icons", first = "poiStyle", rows = { { block = "theme" }, "poiStyle", "focusEffect", { block = "all" },
		"showFocusIcons", "poiSize" } },
	{ id = "bars", name = "Progress bars", rows = { { block = "theme" }, { "colorBar", "Bar colour" }, { block = "all" }, "bars", "barHeight",
		"barStyle" } },
	{ id = "party", name = "Party badge", rows = { { block = "theme" }, { "colorBadge", "Badge colour" }, { block = "all" }, "party", "partyShare",
		"partyStyle", "badgeStyle" } },
	{ group = "Tracker" },
	{ id = "place", name = "Size & position", sub = "all", rows = { { block = "Size" }, "preset", "scale", "fontSize", { block = "Frame" }, "place",
		"width", "maxHeight", "autoHeight" } },
	{ id = "spacing", name = "Spacing", sub = "all", rows = { "questGap", "spacing", "zoneGap", "barGap", "indent" } },
	{ id = "which", name = "Quest list", sub = "all", rows = { { block = "Sorting" }, "questSort", "currentFirst", { block = "Completed quests" },
		"completeOrder", "foldComplete", { block = "Untracked quests" }, "showUntracked", "untrackedMarker" } },
	{ id = "general", name = "General", sub = "all", rows = { "enabled", "hideBlizzard", "animSpeed", "reset" } },
}

-- Where a click on a part of the tracker leads, by the setting whose place it is (OptionsSample.lua): the page and the line that opens
-- there, what the part is called, and `colour` where the click is for that alone.
O.PARTS = {
	effect = { page = "background", name = "Background effect" },
	borderFinish = { page = "border", name = "Border" },
	background = { page = "background", name = "Background" },
	titlePicture = { page = "top", name = "Title bar" },
	colorHead = { page = "top", name = "Title bar" },
	colorZone = { page = "zones", name = "Zone headings" },
	colorCount = { page = "colours", name = "Quest count", colour = true },
	colorTitle = { page = "quests", name = "Quest text" },
	colorObjective = { page = "colours", name = "Objectives", colour = true },
	colorDone = { page = "colours", name = "Completed quests", colour = true },
	colorBar = { page = "bars", name = "Progress bars" },
	colorUntracked = { page = "colours", name = "Untracked quests", colour = true },
	colorBadge = { page = "party", name = "Party badge" },
	poiStyle = { page = "icons", name = "Quest icons" },
}
