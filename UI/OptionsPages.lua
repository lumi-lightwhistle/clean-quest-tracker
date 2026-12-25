-- Clean Quest Tracker: what each page of the settings window holds. Options.lua draws the window and the controls;
-- this file only lists them, and OptionsSearch.lua finds settings from the same lists. Each page is a name, a short
-- note, and groups of rows: { label, side note, rows }. The side column lists the open page's groups as links.
-- A row's first entry picks the control (toggle, slider, choice, language, presets, badges, markerStyles, hovers, inset;
-- badges, markerStyles and hovers are style pickers, cards drawn by the tracker's own code); `k` is the setting it changes
-- and `hl` the part of the tracker shaded while it's hovered (rows that change the whole frame shade nothing).
-- Every setting has a name that reads on its own, since the search shows it away from its page: `label` on the row, or
-- `name` where the page shows another word or none. `words` are other words people may type for it, or for a page. A label
-- or page name that is in the client's language needs its English ones there.
-- Other row options:
--   rebuild      make every row anew after a change, for what a row is made of (toggle, slider, choice, the style pickers)
--   light        a slider that leaves the quests' own rows as they are, so they aren't drawn again at each step of it
--                (tests/test_rows.lua: nothing a quest's row is drawn from may be marked so)
--   min max step format   a slider's range, step and how its value is written
--   options      a choice's { value, label } pairs
--   onEnable     a toggle's extra work when it is switched on
--   icon         a toggle's texture, drawn before its label
--   kFn          a slider that edits one of two saved settings, chosen by a function (the quest indent, the darkness)
--   colour       a colour: "Progress bars" in the search is the bars themselves, so it goes by its `name` there
--   parts        an inset's labels, bullets and text
-- A row that only matters while other settings are on carries `enabledBy`: a saved switch, or a list of them that must
-- all be on, where a list inside the list needs only one of its own (and can carry `words` for the lot, where their
-- names are too long together). While it waits, the row is greyed out and a link names the switch and goes to it. For
-- anything a switch can't say there is `needs`, a list of { what, key, met }: the words after "Needs", the setting the link
-- goes to, and a function saying whether it is met.
--
-- A group can carry `also = { { word, key }, ... }`, small links at the right of its label line to the same thing's
-- settings on other pages; they take the side note's place.
--
-- The Look page draws itself (`draw`, in OptionsTheme.lua) and has a `hint` at the foot of the window. Each group is a tab: a
-- setting with `pictures` or, in Colours, one for each part, and then the tab's fine tuning. Its settings belong to the theme
-- that is on (Q.Get and Q.Set in Core/Themes.lua), and nothing on it is ever greyed out for a theme. Title & maps and
-- Effects are what only a theme has, so those tabs are there while one is on.
--
-- How the pages are split (docs/decisions/settings.md):
--   General          the add-on itself
--   Look             how it all looks: themes on or off, title and maps, background, effects, border, colours, quest icons, text edge
--   Quest list       which quests show, and in what order
--   Quest style      what each quest shows
--   Size & spacing   where the tracker sits, sizes and gaps; the preset sets the groups marked as such
--   Party            as the name says

local _, Q = ...
local O = Q.Options
local L = Q.Text

local function Decimal(value)
	return ("%.2f"):format(value)
end

local function Percent(value)
	return ("%d%%"):format(value * 100 + 0.5)
end

local function Pixels(value)
	return ("%dpx"):format(value)
end

-- The indent is kept separately with icons on (from the list's left edge to the icon) and off (from the zone name).
local function IndentKey()
	return Q.Tracker.PoiShown() and "poiIndent" or "indent"
end

local LIMITS = Q.Frame.BACKDROP_LIMITS

-- What the settings of the Background and Border tabs wait for.
local BACKGROUND = { "a background", "background", function()
	return Q.Get("backdrop")
end }
local PICTURE = { "a background picture", "background", function()
	return Q.Get("backdrop") and Q.Background().layers ~= nil
end }
local FRAMED = { "a background or a border", "background", Q.Frame.Framed }
local BORDER = { "a border", "borderFinish", function()
	return Q.Get("border")
end }

-- And of the Effects tab.
local EFFECT = { "a background effect", "effect", function()
	return Q.Effect() ~= nil
end }
local FRONT = { "an effect that can go in front", "effect", function()
	local effect = Q.Effect()
	return effect ~= nil and effect.front == true
end }

-- A list of looks ({ key, name }) as a choice's options, after `first`. One with a `theme` is only offered while that is on.
local function Named(list, first)
	local options = { first }
	for _, entry in ipairs(list) do
		options[#options + 1] = { entry.key, entry.name, theme = entry.theme }
	end
	return options
end

local TARGET_ICON = "Interface\\AddOns\\CleanQuestTracker\\Media\\FocusTarget" -- the Quests bar's focus mode button

O.PAGES = {
	{
		name = L("GENERAL", "General"),
		words = "general",
		note = "The add-on itself",
		groups = {
			{ "Tracker", nil, {
				{ "toggle", k = "enabled", label = "Enable Clean Quest Tracker", note = "Turn off to go back to Blizzard's tracker", words = "turn off disable on" },
				{ "toggle", k = "hideBlizzard", label = "Hide Blizzard's quest tracker", note = "Turn off to keep it too, for scenarios or tracked achievements", words = "default original game" },
			} },
			{ L("LANGUAGE", "Language"), Q.locale and (L("LOCALE_TEXT_LABEL", "WoW text") .. " · " .. Q.LocaleName(Q.locale)), {
				{ "language", k = "zoneLanguage", label = L("ZONE", "Language of zone names"), words = "language zone names",
					note = "Changes zone and category headings. Quest titles, objectives and unknown names stay in WoW's text language.", words = "locale translate translation" },
			} },
			{ "Quests bar", nil, {
				{ "toggle", k = "alwaysShowIcons", label = "Always show the Quests bar's icons", note = "Off: the icons on the Quests bar fade in when you hover it", words = "header buttons cog magnifying glass padlock fade mouseover" },
			} },
			{ "Animations", nil, {
				{ "choice", k = "animSpeed", hl = "anim", label = "Animation speed", note = "How quickly things move", options = { { "off", "None" }, { "snappy", "Snappy" }, { "smooth", "Smooth" } }, words = "motion performance disable turn off" },
			} },
			{ "", nil, {
				{ "inset", parts = {
					{ "label", "What animates" },
					{ "bullet", "Zones fold and unfold, with the rows below gliding into place" },
					{ "bullet", "The frame eases to its new height, and minimising rolls it up" },
					{ "bullet", "Zone arrows turn, and the Quests bar's icons fade in on hover" },
					{ "bullet", "Background pictures move, as fast as Background movement says" },
					{ "bullet", "New quests fade in, and finished quests flare green (or, when sorted to the top or bottom, fold and glide there)" },
					{ "label", "Always" },
					{ "text", "Nothing animates during combat; the list snaps to its new layout instead. Progress bars always ease to their new value, and scrolling always glides, even on None (in combat the list can't scroll while a quest item button shows)." },
				} },
			} },
		},
	},
	{
		name = "Look",
		words = "theme skin style appearance colours colors reset background border",
		hint = "Point at a choice to try it. Click to keep it.",
		draw = O.DrawTheme,
		groups = {
			{ "Themes", nil, {
				{ "pictures", k = "theme", label = "Theme", options = Named(Q.THEMES), words = "themes look skin style on off reset put back undo changes" },
			} },
			{ "Title & maps", nil, {
				{ "pictures", k = "titlePicture", label = "Title picture", options = { { "adventurer", "Old map" }, { "thunder", "Mulgore" }, { "darnassus", "Moonlit temple" }, { "none", "None" } }, words = "header top bar image off" },
				{ "slider", k = "headMap", label = "On headings", name = "Map on zone headings", min = 0, max = 1, step = 0.05, format = Percent, enabledBy = "grouping", words = "zone maps strength faint bright picture off" },
				{ "slider", k = "questMap", label = "Behind quests", name = "Map behind quests", min = 0, max = 1, step = 0.05, format = Percent, enabledBy = "grouping", words = "zone maps strength faint bright picture off" },
			} },
			{ L("BACKGROUND", "Background"), nil, {
				{ "pictures", k = "background", label = L("BACKGROUND", "Background"), options = Named(Q.BACKGROUNDS, { "none", "None" }), words = "background picture wallpaper panel animated sky transparent off" },
				{ "slider", k = "backgroundStrength", label = "Strength", name = "Background strength", min = LIMITS.backgroundStrength[1], max = LIMITS.backgroundStrength[2], step = 0.05, format = Percent, needs = { PICTURE }, words = "picture fade faint bright visible" },
				{ "slider", k = "opacity", kFn = Q.OpacityKey, label = "Darkness", name = "Background darkness", min = 0.05, max = 1, step = 0.05, format = Percent, needs = { BACKGROUND }, words = "opacity transparency alpha see through brightness dim" },
				{ "choice", k = "backgroundSpeed", label = "Movement", name = "Background movement", options = { { "still", "Still" }, { "slow", "Slow" }, { "normal", "Normal" }, { "lively", "Lively" } }, enabledBy = "animSpeed", needs = { PICTURE }, words = "animated animation speed motion" },
			} },
			{ "Effects", nil, {
				{ "pictures", k = "effect", label = "Background effect", options = Named(Q.EFFECTS, { "none", "None" }), enabledBy = "animSpeed", words = "effects animated animation moving motion behind quests off" },
				{ "slider", k = "effectStrength", label = "Strength", name = "Background effect strength", min = 0.3, max = 1.5, step = 0.05, format = Percent, needs = { EFFECT }, words = "effects fade faint bright visible" },
				{ "choice", k = "effectPlace", label = "Place", name = "Background effect place", options = { { "behind", "Behind the words" }, { "front", "In front" } }, needs = { FRONT }, words = "effects over under text" },
				{ "pictures", k = "focusEffect", label = "Quest focus effect", options = Named(Q.FOCUS_EFFECTS, { "none", "None" }), enabledBy = "animSpeed", words = "effects animated animation click arrow supertrack off" },
			} },
			{ "Border", nil, {
				{ "pictures", k = "borderFinish", label = "Border", options = Named(Q.Frame.BORDERS, { "none", "None" }), words = "outline frame edge line metal finish off" },
				{ "choice", k = "borderWeight", label = "Thickness", name = "Border thickness", options = { { "fine", "Fine" }, { "standard", "Standard" }, { "heavy", "Heavy" } }, needs = { BORDER }, words = "line weight thick thin width" },
				{ "slider", k = "cornerSize", label = "Corners", name = "Corner size", min = LIMITS.cornerSize[1], max = LIMITS.cornerSize[2], format = Pixels, needs = { FRAMED }, words = "round rounded square radius" },
				{ "slider", k = "padding", label = "Padding", min = LIMITS.padding[1], max = LIMITS.padding[2], format = Pixels, needs = { FRAMED }, words = "spacing margin gap space" },
			} },
			{ L("COLORS", "Colours"), nil, {
				{ "part", k = "colorHead", hl = "title", label = "Title", name = "Title colour", colour = true, note = "The word Quests at the top", words = "header" },
				{ "part", k = "colorZone", hl = "zfs", label = "Zone headings", name = "Zone heading colour", colour = true, note = "Names, arrows and their lines", enabledBy = "grouping" },
				{ "part", k = "colorCount", hl = "zcount", label = "Zone quest count", name = "Zone quest count colour", colour = true, note = "The number at the right of each zone", enabledBy = "grouping" },
				{ "part", k = "colorTitle", hl = "diff", label = "Quest titles", name = "Quest title colour", colour = true, note = "Every quest that isn't finished", options = { { "difficulty", "By difficulty" } }, words = "level yellow red green grey gray" },
				{ "part", k = "colorObjective", hl = "obj", label = "Objectives", name = "Objective colour", colour = true, note = "The lines under each quest", words = "goals" },
				{ "part", k = "colorBar", hl = "bars", label = "Progress bars", name = "Progress bar colour", colour = true, note = "Under counted objectives", enabledBy = "bars" },
				{ "part", k = "colorDone", hl = "done", label = "Finished quests", name = "Finished quest colour", colour = true, note = "Title, (Complete) and full bars", words = "complete ready done" },
				{ "part", k = "colorUntracked", hl = "untracked", label = "Untracked quests", name = "Untracked quest colour", colour = true, note = "Their marker and icon", enabledBy = "showUntracked" },
				{ "part", k = "colorBadge", hl = "party", label = "Party badge", name = "Party badge colour", colour = true, note = "The person and its number", enabledBy = "party", words = "group" },
				{ "part", k = "colorSearch", hl = "search", label = "Search highlight", name = "Search highlight colour", colour = true, note = "On the letters you typed", words = "find filter match" },
			} },
			{ "Icons", nil, {
				{ "pictures", k = "poiStyle", hl = "poi", rebuild = true, label = "Icons", name = "Quest icon style", options = Named(Q.Tracker.POI_STYLES), enabledBy = "showFocusIcons", words = "focus poi" },
			} },
			{ "Text", nil, {
				{ "pictures", k = "textEdge", label = "Text edge", options = Named(Q.TEXT_EDGES), words = "shadow outline drop font words letters readable default" },
				{ "toggle", k = "boldZones", label = "Bold zone headings", needs = { { "a text edge other than Outline", "textEdge", function()
					return Q.TextEdge() ~= "OUTLINE"
				end } }, words = "font text thick" },
			} },
		},
	},
	{
		name = "Quest list",
		note = "Which quests show, and in what order",
		groups = {
			{ "Zones", nil, {
				{ "toggle", k = "grouping", hl = "group", label = "Group quests by zone", note = "Click a zone heading to fold it, right-click it to track or untrack the whole zone", words = "category heading" },
				{ "toggle", k = "currentFirst", hl = "first", label = "Show my current zone first", note = "Re-sorts as you travel", enabledBy = "grouping", words = "top order sort" },
			}, also = { { "Size", "zoneSize" }, { "Spacing", "zoneGap" }, { "Colour", "colorZone" }, { "Language", "zoneLanguage" } } },
			{ "Untracked quests", nil, {
				{ "toggle", k = "showUntracked", hl = "untracked", label = "Show untracked quests", note = ("Also lists quests the game isn't tracking (it tracks %d at most). With quest icons on, their icon turns blue. Right-click the Quests bar to switch it."):format(Q.Tracker.MAX_WATCHES), words = "all hidden missing limit" },
				{ "toggle", k = "untrackedMarker", hl = "untrackedMarker", rebuild = true, label = "Untracked marker", note = "Marks each untracked quest at its title, in the style below: a chip, a dot, an eye, or a dimmed title", enabledBy = "showUntracked", words = "tag label" },
				{ "markerStyles", k = "markerStyle", rebuild = true, hl = "untrackedMarker", name = "Untracked marker style", enabledBy = { "showUntracked", "untrackedMarker" } },
			}, also = { { "Colour", "colorUntracked" } } },
			{ L("BAG_FILTER_TITLE_SORTING", "Sorting"), "Within each zone, or the whole list without zones", {
				{ "choice", k = "questSort", hl = "diff", label = "Sort by difficulty", note = "Easiest or hardest for your level first. Off keeps the order you tracked them in", options = { { "none", "Off" }, { "easy", "Easiest" }, { "hard", "Hardest" } }, words = "order level" },
			} },
			{ "Finished quests", "Within each zone, or the whole list without zones", {
				{ "choice", k = "completeOrder", hl = "done", rebuild = true, label = "Where finished quests go", note = "None sorts them with the rest; Top or Bottom moves quests you can hand in", options = { { "none", "None" }, { "top", "Top" }, { "bottom", "Bottom" } }, words = "position sort order done complete turn in ready" },
				{ "toggle", k = "foldComplete", hl = "done", rebuild = true, label = "Collapse finished quests to their title", note = "They turn green with (Complete) after the name", words = "fold hide done complete ready" },
			} },
			{ "Searching the list", nil, {
				{ "choice", k = "searchStyle", hl = "search", label = "Search highlight style", note = "Marker: a strip behind the letters, which turn white. Letters: the letters change colour.", options = { { "marker", "Marker" }, { "letters", "Letters" } }, words = "find filter match" },
				{ "toggle", k = "searchZones", hl = "search", label = "Search zone names too", note = "Typing the displayed zone name shows every quest in it", enabledBy = "grouping", words = "find filter match" },
			}, also = { { "Colour", "colorSearch" } } },
			{ "", nil, {
				{ "inset", parts = {
					{ "label", "Using search" },
					{ "bullet", "Hover the Quests bar and click the magnifying glass" },
					{ "bullet", "Type part of a quest title or objective; capitals don't matter" },
					{ "bullet", "Click away or press Enter to keep the filter; click the box to change it" },
					{ "bullet", "Click the X, or press Esc while typing, to clear it; your zones fold back how they were" },
					{ "label", "Not saved" },
					{ "text", "The search starts empty after /reload or logging in, so no quests stay hidden by mistake." },
				} },
			} },
		},
	},
	{
		name = "Quest style",
		note = "What each quest shows",
		groups = {
			{ "Titles", nil, {
				{ "toggle", k = "levels", hl = "lvl", label = "Show quest level", note = "The [37] in front of each title", words = "number" },
				{ "toggle", k = "questType", hl = "lvl", label = "Show quest type", note = "A letter after the level: D for dungeon, R for raid and + for group (Elite) quests, as in [60D]", enabledBy = "levels", words = "dungeon raid elite group letter" },
			}, also = { { "Text size", "fontSize" }, { "Text edge", "textEdge" }, { "Colour", "colorTitle" } } },
			{ "Quest icons", nil, {
				{ "toggle", k = "showFocusIcons", hl = "poi", rebuild = true, label = "Show quest icons", note = "Click the icon beside a quest to focus it. Works even when quest objectives are hidden on the world map", words = "focus supertrack arrow poi" },
				{ "toggle", k = "superFocus", hl = "target", icon = TARGET_ICON, onEnable = function()
					Q.db.focusQuest = false -- starts unlit each time, so the list never folds before the button is clicked
				end, label = "Super focus mode", note = "Adds a target button to the Quests bar. Click it to turn focus mode on or off. While on, every quest except the one you focus (its quest icon, or Focus in its right-click menu) folds down to its title", words = "target single one hide others" },
			}, also = { { "Style", "poiStyle" }, { "Size", "poiSize" }, { "Untracked colour", "colorUntracked" } } },
			{ "Progress bars", nil, {
				{ "toggle", k = "bars", hl = "bars", label = "Show progress bars", note = "A bar appears under an objective once it has some progress", words = "goal objective" },
				{ "choice", k = "barStyle", hl = "bars", label = "Progress bar style", note = "Segmented: one segment per item needed, so 4/18 shows 18. Bars needing more than 30, or too narrow, stay smooth", options = { { "smooth", "Smooth" }, { "segmented", "Segmented" } }, enabledBy = "bars", words = "segments" },
				{ "slider", k = "barHeight", hl = "bars", label = "Progress bar thickness", note = "How tall the bar is", min = 1, max = 6, format = Pixels, enabledBy = "bars", words = "thick thin height size" },
			}, also = { { "Spacing", "barGap" }, { "Colour", "colorBar" } } },
			{ "Hovering a quest", "Zone headings always light up", {
				{ "hovers", k = "questHover", hl = "fs", name = "Hover style", words = "mouseover highlight glow" },
			} },
		},
	},
	{
		name = "Size & spacing",
		note = "Where the tracker sits, sizes and gaps",
		groups = {
			{ "Position and size", nil, {
				{ "toggle", k = "locked", label = L("LOCK_FRAME", "Lock position and size"), note = "Unlock to drag the top strip to move, and the corner grip to resize", words = "lock position size move drag unlock" },
				{ "slider", k = "scale", label = L("HUD_EDIT_MODE_SETTING_SWING_TIMER_SCALE", "Tracker scale"), note = "Size of everything in the frame", min = 0.7, max = 1.6, step = 0.05, format = Decimal, words = "scale size bigger smaller zoom" },
				{ "slider", k = "width", label = L("HUD_EDIT_MODE_SETTING_CHAT_FRAME_WIDTH", "Tracker width"), note = "Long titles wrap to fit", min = 220, max = 700, step = 10, words = "width wide narrow size" },
				{ "toggle", k = "autoHeight", label = "Auto height", note = "Grow to fit your quests, up to the maximum height", words = "tall grow fit size" },
				{ "slider", k = "maxHeight", light = true, label = "Maximum height", note = "The list scrolls past this", min = 120, max = 1200, step = 10, words = "tall long scroll size" },
			} },
			{ "Preset", "Sets the groups marked Preset below", {
				{ "presets", k = "preset", name = "Layout preset", words = "density spacing" },
			} },
			{ "Sizes", "Preset", {
				{ "slider", k = "fontSize", hl = "fs", label = "Quest text size", note = "Titles and objectives", min = 10, max = 20, words = "font bigger smaller" },
				{ "slider", k = "zoneSize", hl = "zfs", light = true, label = "Zone heading size", note = "Zone names", min = 12, max = 24, enabledBy = "grouping", words = "font text bigger smaller" },
				{ "slider", k = "poiSize", hl = "poi", label = "Quest icon size", note = "Each layout preset sets its own size", min = 16, max = 40, format = Pixels, enabledBy = "showFocusIcons", words = "focus poi bigger smaller" },
			} },
			{ "Spacing", "Preset", {
				{ "slider", k = "questGap", hl = "qg", label = "Quest spacing", note = "Gap between one quest and the next", min = 0, max = 20, words = "gap space between" },
				{ "slider", k = "zoneGap", hl = "zg", light = true, label = "Zone spacing", note = "Gap above each zone heading", min = 0, max = 20, enabledBy = "grouping", words = "gap space" },
				{ "slider", k = "spacing", hl = "lg", label = "Line spacing", note = "Gap between a title and its objectives", min = 0, max = 10, words = "gap space objectives" },
				{ "slider", k = "barGap", hl = "bars", label = "Space above progress bar", note = "Gap between an objective and its bar", min = 0, max = 10, format = Pixels, enabledBy = "bars", words = "gap spacing" },
				{ "slider", k = "indent", hl = "ind", label = "Quest indent", note = "Icons off: from the zone name (or the left edge without zones); 0 lines titles up under it. Icons on: from the left edge to the icon", min = 0, max = 40, kFn = IndentKey, words = "left offset margin spacing" },
			} },
		},
	},
	{
		name = L("PARTY", "Party"),
		words = "party",
		note = "Who else is on each quest",
		groups = {
			{ "Party badge", nil, {
				{ "toggle", k = "party", hl = "party", label = "Show how many party members share each quest", note = "Counts the other members of your group of five", words = "group friends" },
				{ "choice", k = "partyStyle", hl = "party", rebuild = true, label = "Party badge shows", note = "Person icon and number, or [1 party]", options = { { "icon", "Icon" }, { "text", "Text" } }, enabledBy = "party", words = "group" },
				{ "toggle", k = "partyShare", hl = "party", label = "Click the badge to share the quest", note = "Shares with members who don't have it yet", enabledBy = "party", words = "group send" },
			}, also = { { "Colour", "colorBadge" } } },
			{ "Badge style", "Sets it apart from the zone's quest count", {
				{ "badges", k = "badgeStyle", hl = "party", name = "Party badge style", enabledBy = "party", words = "group" },
			} },
			{ "", nil, {
				{ "inset", parts = {
					{ "label", "Far away" },
					{ "text", "Party members far away are seen through Questie when you both run it. Otherwise the game only reports members close by. /cqt party shows what each source reports." },
				} },
			} },
		},
	},
}
