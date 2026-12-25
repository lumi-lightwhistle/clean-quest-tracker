-- Clean Quest Tracker: every setting in the settings window, and the page it is on. Its texts are here and nowhere else: what a setting is
-- called, what its choices are called, and the line under the tracker that says what it does. OptionsChanges.lua reads and saves them,
-- OptionsRows.lua draws them, and OptionsSearch.lua finds them.
--
-- O.SETTINGS has each by its id, which is also the saved setting unless it says otherwise:
--   kind      "slider", "switch", "steps" (a few words, one at a time), "pictures", "colour" or "button"
--   name      what it is called. `long`: in Undo and in the list of changes, where the name says too little away from its page
--   line      what it does. One reading, no more than two lines. Can be a function, as it is when the mouse comes to it; `live`: and as it
--             changes under the hand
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
--   show      what the tracker in the window shows meanwhile: `buttons` of its top bar, a quest under the mouse (`hover`)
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
	return not Q.Get("border") and "First choose a border" or nil
end

local function NoFrame() -- the corners and the gap are also a background's
	return not F.Framed() and "First choose a border or a background" or nil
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
	background = { kind = "pictures", light = true, name = "Picture", long = "Background picture", keys = { "background", "backdrop" },
		line = "What is behind your quests. No picture: you see the game there", picture = "background", columns = 3,
		height = function()
			return Themed() and 58 or 50
		end,
		options = function()
			local options = { { "none", "No picture" } }
			for _, background in ipairs(Q.BackgroundsOf(Q.ThemeKey())) do
				options[#options + 1] = { background.key, background.theme and "The theme's own" or background.name }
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
	opacity = { kind = "slider", light = true, name = "How dark",
		line = function()
			if not Q.Get("backdrop") then
				return "This puts Plain dark behind your quests: at 0% all of the game shows through, at 100% nothing"
			end
			return "How much the game shows through: at 0% all of it, at 100% nothing"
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
		end, follow = F.ApplyPanel, words = "darkness background opacity transparency transparent alpha see through brightness dim" },
	effect = { kind = "pictures", name = "Moving scene", theme = true, line = "Something that moves behind your quests. It hides while you fight",
		light = true, options = Named(Q.EFFECTS, { "none", "No scene" }), picture = "effect", height = 58,
		columns = function(count)
			return count > 6 and 4 or 3
		end, needs = "animSpeed", words = "background effects animated animation motion" },
	effectPlace = { kind = "switch", name = "In front of the words", long = "Moving scene in front of the words", theme = true, with = "effect",
		light = true, line = "On: the moving scene passes in front of your quests",
		shown = function()
			local effect = Q.Effect()
			return effect ~= nil and effect.front == true
		end,
		get = function()
			return Q.Get("effectPlace") == "front"
		end,
		values = function(on)
			return { effectPlace = on and "front" or "behind" }
		end, words = "background effects over behind text" },
	effectStrength = { kind = "slider", name = "Scene strength", theme = true, with = "effect", line = "How clearly you see the moving scene",
		light = true, min = 0.3, max = 1.5, step = 0.01, format = Percent,
		shown = function()
			return Q.Effect() ~= nil
		end, follow = F.ApplyPanel, words = "background effects fade faint bright visible" },
	headMap = { kind = "slider", name = "Map behind zones", theme = true, line = "How clearly you see each zone's map, behind its name. 0% is off",
		light = true, min = 0, max = 1, step = 0.01, format = Percent, needs = "grouping", follow = T.LayoutTheme, words = "background picture headings" },
	questMap = { kind = "slider", light = true, name = "Map behind quests", theme = true,
		line = "How clearly you see each zone's map, behind its quests. 0% is off", min = 0, max = 1, step = 0.01, format = Percent,
		needs = "grouping", follow = T.LayoutTheme, words = "background picture zones" },
	backgroundStrength = { kind = "slider", light = true, name = "Picture strength", shown = Pictured, line = "How clearly you see the picture",
		min = LIMITS.backgroundStrength[1], max = LIMITS.backgroundStrength[2], step = 0.01, format = Percent, follow = F.ApplyPanel,
		words = "background fade faint bright visible" },
	backgroundSpeed = { kind = "slider", name = "Picture speed", shown = Pictured, line = "At 0% the picture stands still", min = 0, max = 2, step = 0.01,
		light = true, format = Percent, needs = "animSpeed", words = "background movement animated animation motion still slow fast" },

	-- Border
	borderFinish = { kind = "pictures", light = true, name = "Style", long = "Border style", keys = { "borderFinish", "border" },
		line = "The line round the whole tracker", options = Named(F.BORDERS, { "none", "No border" }), picture = "border", columns = 3, height = 62,
		get = function()
			return Q.Get("border") and F.BorderFinish() or "none"
		end,
		values = function(choice)
			return choice == "none" and { border = false } or { border = true, borderFinish = choice }
		end, words = "outline frame edge metal finish off" },
	borderWeight = { kind = "slider", name = "Thickness", long = "Border thickness", line = "How thick that line is", min = LIMITS.borderWeight[1],
		light = true, max = LIMITS.borderWeight[2], step = 0.1, needs = NoBorder, follow = F.ApplyPanel, words = "border weight thick thin width" },
	cornerSize = { kind = "slider", light = true, name = "Round corners", line = "At 0 the corners are square", min = LIMITS.cornerSize[1],
		max = LIMITS.cornerSize[2], needs = NoFrame, follow = F.ApplyPanel, words = "border rounded radius" },
	padding = { kind = "slider", name = "Gap inside", long = "Gap inside the border", line = "The gap between the border and your quests",
		min = LIMITS.padding[1], max = LIMITS.padding[2], needs = NoFrame, follow = F.ApplyPanel, words = "border padding spacing margin space" },

	-- Colours
	colorHead = { kind = "colour", name = 'The word "Quests"', long = 'Colour of the word "Quests"', hl = "title",
		line = "The word at the top of the tracker", words = "title header" },
	colorZone = { kind = "colour", name = "Zone names", long = "Colour of zone names", hl = "zfs",
		line = function() -- a theme has the others a shade darker
			return Themed() and "All zone names. The zone you're in is the brightest" or "All zone names"
		end, needs = "grouping", words = "headings" },
	colorCount = { kind = "colour", name = "Number beside zone names", long = "Colour of the number beside zone names", hl = "zcount",
		line = "How many quests are listed under that zone", needs = "grouping", words = "count" },
	colorTitle = { kind = "colour", name = "Quest names", long = "Colour of quest names", keys = { "colorTitle", "difficulty" }, hl = "diff",
		line = "Green is easy, yellow fits you, red is too hard. Or pick one colour for all", first = { HARD, "By how hard it is" },
		get = function()
			return Q.Get("difficulty") and HARD or Q.Get("colorTitle")
		end,
		values = function(choice)
			return choice == HARD and { difficulty = true } or { difficulty = false, colorTitle = choice }
		end, words = "titles difficulty level yellow red green grey gray" },
	colorObjective = { kind = "colour", name = "What to do", long = "Colour of what to do", hl = "obj",
		line = "The lines under a quest that say what to do", words = "objectives goals" },
	colorDone = { kind = "colour", name = "Finished quests", long = "Colour of finished quests", hl = "done",
		line = "Their names, once you can hand them in", words = "complete ready done" },
	colorBar = { kind = "colour", name = "Progress bars", long = "Colour of progress bars", hl = "bars", line = "The part that is full", needs = "bars" },
	colorUntracked = { kind = "colour", name = "Quests you don't track", long = "Colour of quests you don't track", hl = "untracked",
		line = "Their icon and their mark (a dot, an eye...), not their names", needs = "showUntracked", words = "untracked" },
	colorBadge = { kind = "colour", name = "Party badge", long = "Colour of the party badge", hl = "party",
		line = "The little person and the box beside a quest, not the number", needs = "party", words = "group" },
	colorSearch = { kind = "colour", name = "Letters that match your search", long = "Colour of letters that match your search", hl = "search",
		line = "Type in the tracker's own search, and the letters it finds light up like this", words = "highlight find filter" },

	-- Top bar
	titlePicture = { kind = "pictures", name = "Picture", long = "Picture on the top bar", theme = true, line = 'The picture behind the word "Quests"',
		light = true, options = { { "none", "No picture" }, { "adventurer", "Old map" }, { "thunder", "Mulgore" }, { "darnassus", "Moonlit temple" } },
		picture = "title", columns = 3, height = 40, words = "title header image off" },
	alwaysShowIcons = { kind = "switch", light = true, name = "Always show the buttons", long = "Always show the top bar's buttons",
		line = "Off: they show when you point at the top bar", show = { buttons = true }, words = "header icons cog magnifying glass padlock fade mouseover" },
	superFocus = { kind = "switch", light = true, name = '"Fold the rest" button', hl = "target", show = { buttons = true },
		line = "On: a top bar button folds every quest to its name, but not the one whose icon you clicked",
		values = function(on)
			-- It starts unlit each time, so that the list never folds before the button is clicked.
			return on and { superFocus = true, focusQuest = false } or { superFocus = false }
		end, words = "super focus mode target single one hide others" },
	searchZones = { kind = "switch", light = true, name = "The tracker's search finds zones too", hl = "search",
		line = "On: type a zone's name to see all your quests there", needs = "grouping", words = "find filter match" },

	-- Zone names
	boldZones = { kind = "switch", name = "Bold", long = "Bold zone names", line = "Thicker letters for zone names",
		needs = function()
			if not Q.db.grouping then
				return O.TurnOn("grouping")
			end
			return Q.TextEdge() == "OUTLINE" and "Bold doesn't show with Outline. Change that on the page Quest text: Dark edge of letters" or nil
		end, words = "zone font text thick headings" },
	grouping = { kind = "switch", name = "Group quests by zone", hl = "group", line = "Quests stand under the zone they are in. Off: one plain list",
		words = "category heading" },
	zoneSize = { kind = "slider", name = "Size", long = "Size of zone names", hl = "zfs", light = true,
		line = "Only the zone names. They never get smaller than your quests", max = ZONE_MOST,
		min = function()
			return Q.db.fontSize + 1
		end, needs = "grouping", words = "zone names headings font text bigger smaller letters" },
	zoneLanguage = { kind = "steps", name = "Language", long = "Language of zone names", line = "Only the zone names change language", needs = "grouping",
		options = function()
			local options = { { "auto", "The game's" } }
			for _, locale in ipairs(Q.ZoneLocales) do
				options[#options + 1] = { locale, Q.LocaleName(locale) }
			end
			return options
		end, words = "zone locale translate translation" },

	-- Quest text
	textEdge = { kind = "steps", name = "Dark edge of letters", line = "Makes letters easier to read on a bright background",
		options = Listed(Q.TEXT_EDGES), words = "shadow outline drop font text words readable" },
	fontSize = { kind = "slider", name = "Text size", hl = "fs", home = "place", line = "All letters: quests and zone names together", min = 10, max = 20,
		values = TextSize, words = "font bigger smaller letters quests" },
	levels = { kind = "steps", name = "Level before names", keys = { "levels", "questType" }, hl = "lvl",
		line = "The quest's level. D is a dungeon, R a raid, + needs a group", options = { { "none", "Nothing" }, { "level", "[60]" }, { "type", "[60D]" } },
		get = function()
			return not Q.db.levels and "none" or Q.db.questType and "type" or "level"
		end,
		values = function(choice)
			return choice == "none" and { levels = false } or { levels = true, questType = choice == "type" }
		end, words = "number quest type dungeon raid elite group letter" },
	questHover = { kind = "steps", name = "Quest you point at", hl = "fs", line = "How it lights up under your mouse", show = { hover = true },
		options = Listed(T.HOVER_STYLES), get = T.HoverStyle, words = "hover mouseover highlight glow" },

	-- Quest icons
	poiStyle = { kind = "pictures", name = "Style", long = "Icon style", hl = "poi", needs = "showFocusIcons",
		line = "The icon before each quest: still to do, finished, and the one you clicked", options = Named(T.POI_STYLES), picture = "icon",
		columns = 2, height = 54, get = T.PoiStyle, words = "quest icons focus poi" },
	focusEffect = { kind = "pictures", light = true, name = "When you click an icon", theme = true,
		line = "A short effect on that quest, here on the tracker. The game's arrow then leads you there",
		options = Named(Q.FOCUS_EFFECTS, { "none", "Nothing extra" }), picture = "focusEffect", columns = 3, height = 54,
		needs = function()
			return O.WaitsFor("showFocusIcons") or O.WaitsFor("animSpeed")
		end, words = "quest focus effects animated animation supertrack" },
	showFocusIcons = { kind = "switch", name = "Show quest icons", hl = "poi",
		line = "The icons before quests. Click one: the game's arrow leads you there", words = "focus supertrack poi" },
	poiSize = { kind = "slider", name = "Size", long = "Size of quest icons", hl = "poi", line = "Only the icons", min = 16, max = 40,
		needs = "showFocusIcons", words = "quest icons focus poi bigger smaller" },

	-- Progress bars
	bars = { kind = "switch", name = "Show progress bars", hl = "bars", line = "For things you count, like 9/15. Off: only the numbers stay",
		words = "goal objective" },
	barHeight = { kind = "slider", name = "Thickness", long = "Thickness of progress bars", hl = "bars", line = "How thick the bars are",
		min = 1, max = 6, needs = "bars", words = "progress bars thick thin height size" },
	barStyle = { kind = "switch", name = "Bars in pieces", hl = "bars", line = "On: 3/8 is a bar in 8 pieces, 3 of them full. Over 30 stays in one piece",
		needs = "bars",
		get = function()
			return Q.db.barStyle == "segmented"
		end,
		values = function(on)
			return { barStyle = on and "segmented" or "smooth" }
		end, words = "progress segments segmented smooth" },

	-- Party badge
	party = { kind = "switch", name = "How many in your party have the quest", hl = "party",
		line = "The others, not you. Players far away count only if you both use the add-on Questie", words = "group friends badge share" },
	partyShare = { kind = "switch", name = "A click on the badge shares the quest", hl = "party", line = "With those in your party who don't have it",
		light = true, needs = "party", words = "group send" },
	partyStyle = { kind = "steps", name = "Beside the number", long = "Party badge shows", hl = "party", line = "What the badge says beside its number",
		options = { { "icon", "A little person" }, { "text", "The word Party" } }, needs = "party", words = "party group icon text words" },
	badgeStyle = { kind = "pictures", name = "Style", long = "Badge style", hl = "party", line = "How the badge beside a quest looks",
		needs = "party", picture = "badge", columns = 3, height = 44,
		options = function()
			return Listed(Q.Party.STYLES)
		end,
		get = Q.Party.Style, words = "party group icon text pill" },

	-- Size and place
	preset = { kind = "steps", name = "Roomy or tight", keys = Q.PRESET_KEYS, line = "Text, icons and all gaps in one go. Your own: you set one of them yourself",
		options = { { "comfortable", "Roomy" }, { "compact", "Tight" }, { "custom", "Your own", alone = true } },
		values = function(choice)
			local values = {}
			for key, value in pairs(Q.PRESETS[choice]) do
				values[key] = value
			end
			return values
		end, words = "preset layout density spacing compact comfortable" },
	scale = { kind = "slider", light = true, name = "Whole tracker", min = 0.7, max = 1.6, step = 0.01, format = Percent, live = true,
		line = function()
			local line = "Everything on it bigger or smaller"
			return Q.db.scale > 1 and line .. ". This picture is cut off: look at your real tracker" or line
		end,
		words = "scale size zoom text letters bigger smaller" },
	place = { kind = "button", name = "Place", keys = {}, line = "Lets you drag your real tracker to another spot", words = "lock unlock position move drag" },
	width = { kind = "slider", name = "Width", long = "Width of the tracker", line = "Your real tracker gets wider, this picture doesn't", min = 220, max = 700,
		words = "wide narrow size" },
	maxHeight = { kind = "slider", name = "Tallest it gets", light = true, line = "More quests than fit? Then you scroll", min = 120, max = 1200,
		words = "maximum height tall long scroll size" },
	autoHeight = { kind = "switch", name = "Shorter with few quests", line = "Off: always as tall as it gets", words = "auto height grow fit size" },

	-- Spacing
	questGap = { kind = "slider", name = "Between quests", long = "Gap between quests", hl = "qg", line = "The gap between two quests", max = 20,
		min = function()
			return Themed() and F.LeastQuestGap() or 0 -- a theme keeps that much room for its light
		end, words = "gap space spacing" },
	spacing = { kind = "slider", name = "Under quest names", long = "Gap under quest names", hl = "lg",
		line = "The gap under a quest's name, and between the things to do", min = 0, max = 10, words = "gap space line spacing objectives" },
	zoneGap = { kind = "slider", name = "Above zone names", long = "Gap above zone names", hl = "zg", light = true, max = 20,
		line = function() -- a theme has as much under it
			return Themed() and "The gap above every zone name, and the one below it" or "The gap above every zone name"
		end,
		min = function()
			return Themed() and 4 or 0
		end, needs = "grouping", words = "gap space spacing" },
	barGap = { kind = "slider", name = "Above progress bars", long = "Gap above progress bars", hl = "bars", line = "The gap between what to do and its bar",
		min = 0, max = 10, needs = "bars", words = "gap space spacing" },
	indent = { kind = "slider", name = "Left of quests", long = "Gap left of quests", hl = "ind", line = "How far quests move in from the left edge", min = 0, max = 40,
		-- Kept apart with icons (from the list's left edge to the icon) and without (from the zone name).
		key = function()
			return T.PoiShown() and "poiIndent" or "indent"
		end, words = "gap space spacing indent offset margin" },

	-- Which quests
	questSort = { kind = "steps", name = "Sort quests", hl = "diff", line = "Inside each zone. As you tracked them: the newest is at the top",
		options = { { "none", "As you tracked them" }, { "easy", "Easiest first" }, { "hard", "Hardest first" } }, words = "order level difficulty" },
	currentFirst = { kind = "switch", name = "The zone you're in goes first", hl = "first", line = "It moves to the top as you travel", needs = "grouping",
		words = "current order sort" },
	completeOrder = { kind = "steps", name = "Where they go", long = "Finished quests go", hl = "done", line = "Finished means: ready to hand in",
		options = { { "top", "Top of their zone" }, { "none", "With the others" }, { "bottom", "Bottom of their zone" } },
		words = "finished quests position sort order done complete turn in" },
	foldComplete = { kind = "switch", name = "Show only their name", long = "Only the name of finished quests", hl = "done",
		line = "What you had to do is hidden", words = "finished quests collapse fold hide done complete ready" },
	showUntracked = { kind = "switch", name = "Show them too", long = "Show quests you don't track", hl = "untracked",
		line = "Adds the rest of your quest log to the list. They stay untracked", words = "untracked all hidden missing limit" },
	untrackedMarker = { kind = "steps", name = "Marked with", long = "Mark of untracked quests", keys = { "untrackedMarker", "markerStyle" },
		hl = "untrackedMarker", line = "How you tell them from the others", needs = "showUntracked",
		options = function()
			local options = Listed(T.MARKER_STYLES)
			options[#options + 1] = { "none", "Nothing" }
			return options
		end,
		get = function()
			return T.MarkerStyle() or "none"
		end,
		values = function(choice)
			return choice == "none" and { untrackedMarker = false } or { untrackedMarker = true, markerStyle = choice }
		end, words = "untracked marker tag label chip" },

	-- General
	enabled = { kind = "switch", name = "Show Clean Quest Tracker", line = "Off: the game's own tracker comes back", words = "enable disable turn off on" },
	hideBlizzard = { kind = "switch", name = "Show the game's own tracker too", line = "Both trackers at once",
		get = function()
			return not Q.db.hideBlizzard
		end,
		values = function(on)
			return { hideBlizzard = not on }
		end, words = "blizzard default original hide" },
	animSpeed = { kind = "steps", name = "Animations", hl = "anim", options = { { "off", "Off" }, { "snappy", "Fast" }, { "smooth", "Slow" } },
		light = true, line = "How fast quests fold and fade, not moving scenes. Off stops scenes too", words = "animation speed motion performance disable" },
	reset = { kind = "button", name = "All settings", keys = {}, line = "It asks you first", words = "reset everything defaults put back" },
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
	{ group = "Look" },
	{ id = "theme", name = "Theme", sub = "Point at one to see it here. Click to put it on your tracker.", rows = { "theme" } },
	{ id = "background", name = "Background", sub = "theme", first = "background",
		rows = { "background", "opacity", "effect", "effectPlace", "effectStrength", "headMap", "questMap", "backgroundStrength", "backgroundSpeed" } },
	{ id = "border", name = "Border", sub = "theme", first = "borderFinish", rows = { "borderFinish", "borderWeight", "cornerSize", "padding" } },
	{ id = "colours", name = "Colours", sub = "theme", row = 46, rows = { "colorHead", "colorZone", "colorCount", "colorTitle", "colorObjective",
		"colorDone", "colorBar", "colorUntracked", "colorBadge", "colorSearch" }, words = "color hex tint" },
	{ group = "Parts" },
	{ id = "top", name = "Top bar", first = "titlePicture", rows = { { block = "theme" }, "titlePicture", { "colorHead", 'Colour of the word "Quests"' },
		{ block = "all" }, "alwaysShowIcons", "superFocus", "searchZones" } },
	{ id = "zones", name = "Zone names", rows = { { block = "theme" }, { "colorZone", "Colour" }, "boldZones", { block = "all" }, "grouping", "zoneSize",
		"zoneLanguage" } },
	{ id = "quests", name = "Quest text", rows = { { block = "theme" }, { "colorTitle", "Colour of quest names" }, "textEdge", { block = "all" }, "fontSize",
		"levels", "questHover" } },
	{ id = "icons", name = "Quest icons", first = "poiStyle", rows = { { block = "theme" }, "poiStyle", "focusEffect", { block = "all" }, "showFocusIcons",
		"poiSize" } },
	{ id = "bars", name = "Progress bars", rows = { { block = "theme" }, { "colorBar", "Colour" }, { block = "all" }, "bars", "barHeight", "barStyle" } },
	{ id = "party", name = "Party badge", rows = { { block = "theme" }, { "colorBadge", "Colour" }, { block = "all" }, "party", "partyShare",
		"partyStyle", "badgeStyle" } },
	{ group = "Tracker" },
	{ id = "place", name = "Size and place", sub = "all", rows = { { block = "Size" }, "preset", "scale", "fontSize", { block = "On your screen" }, "place",
		"width", "maxHeight", "autoHeight" } },
	{ id = "spacing", name = "Spacing", sub = "all", rows = { "questGap", "spacing", "zoneGap", "barGap", "indent" } },
	{ id = "which", name = "Which quests", sub = "all", rows = { { block = "Order" }, "questSort", "currentFirst", { block = "Finished quests" },
		"completeOrder", "foldComplete", { block = "Quests you don't track" }, "showUntracked", "untrackedMarker" } },
	{ id = "general", name = "General", sub = "all", rows = { "enabled", "hideBlizzard", "animSpeed", "reset" } },
}

-- Where a click on a part of the tracker leads, by the setting whose place it is (OptionsSample.lua): the page and the line that opens
-- there, what the part is called, and what the click is for.
O.PARTS = {
	effect = { page = "background", name = "Moving scene", what = "its settings" },
	borderFinish = { page = "border", name = "Border", what = "its settings" },
	background = { page = "background", name = "Background", what = "its settings" },
	titlePicture = { page = "top", name = "Top bar", what = "its settings" },
	colorHead = { page = "top", name = "Top bar", what = "its settings" },
	colorZone = { page = "zones", name = "Zone names", what = "their settings" },
	colorCount = { page = "colours", name = "Number beside zone names", what = "its colour" },
	colorTitle = { page = "quests", name = "Quest text", what = "its settings" },
	colorObjective = { page = "colours", name = "What to do", what = "its colour" },
	colorDone = { page = "colours", name = "Finished quests", what = "their colour" },
	colorBar = { page = "bars", name = "Progress bars", what = "their settings" },
	colorUntracked = { page = "colours", name = "Quests you don't track", what = "their colour" },
	colorBadge = { page = "party", name = "Party badge", what = "its settings" },
	poiStyle = { page = "icons", name = "Quest icons", what = "their settings" },
}
