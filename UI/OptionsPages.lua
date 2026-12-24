-- Clean Quest Tracker: what each page of the settings window holds. Options.lua draws the window and the controls;
-- this file only lists them, and OptionsSearch.lua finds settings from the same lists. Each page is a name, a short
-- note, and groups of rows: { label, side note, rows }. The side column lists the open page's groups as links.
-- A row's first entry picks the control (toggle, slider, choice, language, card, presets, badges, poiStyles,
-- markerStyles, hovers, edges, backgrounds, themes, inset, notice; `card` is a colour as a card, two to a line, on the
-- Colours page; badges, poiStyles, markerStyles, hovers, edges and backgrounds are style pickers, cards drawn by the
-- tracker's own code); `k` is the setting it changes and `hl` the part of the tracker shaded while it's hovered (rows that
-- change the whole frame shade nothing).
-- Every setting has a name that reads on its own, since the search shows it away from its page: `label` on the row, or
-- `name` for a picker, whose cards show no label. `words` are other words people may type for it, or for a page. A label
-- or page name that is in the client's language needs its English ones there. `find` is a colour card's name in the
-- search, where "Progress bars" alone would be taken for the bars themselves.
-- Other row options:
--   rebuild      redraw the whole list after a change (toggle, slider, choice, the style pickers)
--   min max step format   a slider's range, step and how its value is written
--   options      a choice's { value, label } pairs
--   onEnable     a toggle's extra work when it is switched on
--   icon         a toggle's texture, drawn before its label
--   kFn          a slider or style picker that edits one of two saved settings, chosen by a function (the quest indent,
--                the text edge, the background and its darkness)
--   set          backgrounds: which group of them the row shows
--   turnsOn      a style picker: a switch that choosing a card also turns on
--   themed       the tooltip shown when a theme greys the row out, where the usual one would not be true
--   parts        an inset's labels, bullets and text
--   lead, text   a notice's opening words (pale blue) and the rest
--   switch       a colour card's two-way choice bound to a saved switch: { k, on, off, noteOn, noteOff }, the labels
--                and the note for each side (`note` is not used). While it's on, the palette gives way to the
--                difficulty colours (Quest titles only)
-- A row that only matters while other settings are on carries `enabledBy`: a saved switch, or a list of them that must
-- all be on, where a list inside the list needs only one of its own (and can carry `words` for the lot, where their
-- names are too long together). While it waits, the row is greyed out and a link names the switch and goes to it. For anything a switch can't say there is `needs = { what, key, met }`: the words
-- after "Needs", a function giving the setting the link goes to, and one saying whether it is met.
--
-- A group can carry `also = { { word, key }, ... }`, small links at the right of its label line to the same thing's
-- settings on other pages; they take the side note's place. Or `button = { label, run }`, a small button there (Reset
-- colours).
--
-- How the pages are split (docs/decisions/settings.md):
--   General             the add-on itself
--   Theme & background  everything about the frame: a finished look over the player's own (the rows it sets elsewhere
--                       grey out by themselves, Q.ThemeSets), what moves behind the list, corners and border
--   Quest list          which quests show, and in what order
--   Quest style         how each quest looks
--   Size & spacing      where the tracker sits, sizes and gaps; the preset sets the groups marked as such
--   Colours, Party      as the names say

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
local FRAMED = { { "backdrop", "border" } } -- the padding and rounded corners need the background or the border on
local OpacityKey = Q.OpacityKey -- Plain dark and the pictures each keep their own darkness

local function ResetDarkness()
	Q.db[OpacityKey()] = Q.defaults[OpacityKey()]
end

local TARGET_ICON = "Interface\\AddOns\\CleanQuestTracker\\Media\\FocusTarget" -- the Quests bar's focus mode button

local COLOUR_KEYS = { "colorZone", "colorCount", "colorTitle", "colorObjective", "colorDone", "colorBar", "colorBadge", "colorSearch", "colorUntracked", "colorUntrackedIcon" }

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
		name = "Theme & background",
		note = "The frame, and what moves behind the list",
		groups = {
			{ "Theme", nil, {
				{ "themes", k = "theme", name = "Theme", words = "look skin style moon silver" },
			} },
			{ "", nil, {
				{ "notice", lead = "Your own look is kept.", text = "A theme is laid over your colours, border and quest icons without changing them: choose Original and they are back. Background and Border stay on or off as you set them, and each look remembers its own text edge and background." },
			} },
			{ "Text edge", "Each look remembers its own", {
				{ "edges", k = "textEdge", kFn = Q.EdgeKey, hl = "fs", name = "Text edge", words = "shadow outline drop font words letters readable default" },
			} },
			{ L("BACKGROUND", "Background"), nil, {
				{ "toggle", k = "backdrop", label = L("BACKGROUND", "Background"), note = "A panel behind the list. Choosing a picture below turns it on", onEnable = ResetDarkness, words = "background panel transparent picture" },
				{ "slider", k = "opacity", kFn = OpacityKey, label = "Background darkness", note = "How dark the panel is", min = 0.05, max = 1, step = 0.05, format = Percent, enabledBy = "backdrop", words = "opacity transparency alpha see through brightness dim" },
				{ "choice", k = "backgroundSpeed", label = "Background movement", note = "How fast the pictures move. They hold still in combat", options = { { "still", "Still" }, { "slow", "Slow" }, { "normal", "Normal" }, { "lively", "Lively" } }, enabledBy = { "backdrop", "animSpeed" }, needs = { "a background picture", Q.BackgroundKey, function()
					return Q.Background().layers ~= nil
				end }, words = "animated animation speed motion" },
			}, also = { { "Animation speed", "animSpeed" } } },
			{ "Warm backgrounds", "Made for Original", {
				{ "backgrounds", set = "warm", k = "background", kFn = Q.BackgroundKey, turnsOn = "backdrop", name = "Warm backgrounds", words = "picture wallpaper animated" },
			} },
			{ "Night backgrounds", "Made for Moonglow", {
				{ "backgrounds", set = "night", k = "themeBackground", kFn = Q.BackgroundKey, turnsOn = "backdrop", name = "Night backgrounds", words = "picture wallpaper animated sky stars moon" },
			} },
			{ "Corners and padding", nil, {
				{ "toggle", k = "rounded", label = "Rounded corners", note = "The border follows them", enabledBy = FRAMED, words = "round square radius" },
				{ "slider", k = "cornerSize", label = "Corner size", note = "How round the corners are", min = LIMITS.cornerSize[1], max = LIMITS.cornerSize[2], format = Pixels, enabledBy = { FRAMED[1], "rounded" }, words = "round radius" },
				{ "slider", k = "padding", label = "Padding", note = "Room between the list and the edge of the background or border", min = LIMITS.padding[1], max = LIMITS.padding[2], format = Pixels, enabledBy = FRAMED, words = "spacing margin gap space" },
			} },
			{ "Border", nil, {
				{ "toggle", k = "border", label = "Border", note = "Original: a bronze line. Moonglow: a plain silver frame", words = "outline frame edge" },
				{ "choice", k = "borderWeight", label = "Border thickness", note = "How thick the bronze line is", options = { { "fine", "Fine" }, { "standard", "Standard" }, { "heavy", "Heavy" } }, enabledBy = "border", words = "line weight thick thin width" },
				{ "choice", k = "borderFinish", label = "Border finish", note = "Polished, aged or dark bronze", options = { { "polished", "Polished" }, { "aged", "Aged" }, { "dark", "Dark" } }, enabledBy = "border", words = "bronze metal colour color" },
				{ "toggle", k = "borderFlourish", label = "Border corner flourishes", note = "Curls and leaves at each corner, reaching outward", enabledBy = "border", words = "ornament decoration" },
				{ "toggle", k = "borderCrest", label = "Border crest", note = "A small bronze diamond centred on the top edge", enabledBy = "border", words = "ornament diamond header" },
				{ "slider", k = "flourishSize", label = "Flourish size", note = "Also sizes the crest", min = LIMITS.flourishSize[1], max = LIMITS.flourishSize[2], step = 0.05, format = Percent, enabledBy = { "border", { "borderFlourish", "borderCrest", words = "flourishes or a crest" } }, words = "ornament border" },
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
				{ "toggle", k = "boldZones", hl = "zfs", label = "Bold zone headings", note = "Thicker letters on zone names", enabledBy = "grouping", needs = { "a text edge other than Outline", function()
					return "textEdge"
				end, function()
					return Q.TextEdge() ~= "OUTLINE"
				end }, words = "font text thick" },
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
		note = "How each quest looks",
		groups = {
			{ "Titles", nil, {
				{ "toggle", k = "levels", hl = "lvl", label = "Show quest level", note = "The [37] in front of each title", words = "number" },
				{ "toggle", k = "questType", hl = "lvl", label = "Show quest type", note = "A letter after the level: D for dungeon, R for raid and + for group (Elite) quests, as in [60D]", enabledBy = "levels", words = "dungeon raid elite group letter" },
				{ "toggle", k = "difficulty", hl = "diff", label = "Colour titles by difficulty", note = "Unfinished quests use the quest log's colours. Off: one colour for them all", words = "color yellow red green grey gray" },
			}, also = { { "Text size", "fontSize" }, { "Text edge", "textEdge" }, { "Colour", "colorTitle" } } },
			{ "Quest icons", nil, {
				{ "toggle", k = "showFocusIcons", hl = "poi", rebuild = true, label = "Show quest icons", note = "Click the icon beside a quest to focus it. Works even when quest objectives are hidden on the world map", words = "focus supertrack arrow poi" },
				{ "poiStyles", k = "poiStyle", rebuild = true, hl = "poi", name = "Quest icon style", enabledBy = "showFocusIcons", words = "focus poi" },
				{ "toggle", k = "superFocus", hl = "target", icon = TARGET_ICON, onEnable = function()
					Q.db.focusQuest = false -- starts unlit each time, so the list never folds before the button is clicked
				end, label = "Super focus mode", note = "Adds a target button to the Quests bar. Click it to turn focus mode on or off. While on, every quest except the one you focus (its quest icon, or Focus in its right-click menu) folds down to its title", words = "target single one hide others" },
			}, also = { { "Size", "poiSize" }, { "Untracked colour", "colorUntrackedIcon" } } },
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
				{ "slider", k = "maxHeight", label = "Maximum height", note = "The list scrolls past this", min = 120, max = 1200, step = 10, words = "tall long scroll size" },
			} },
			{ "Preset", "Sets the groups marked Preset below", {
				{ "presets", k = "preset", name = "Layout preset", words = "density spacing" },
			} },
			{ "Sizes", "Preset", {
				{ "slider", k = "fontSize", hl = "fs", label = "Quest text size", note = "Titles and objectives", min = 10, max = 20, words = "font bigger smaller" },
				{ "slider", k = "zoneSize", hl = "zfs", label = "Zone heading size", note = "Zone names", min = 12, max = 24, enabledBy = "grouping", words = "font text bigger smaller" },
				{ "slider", k = "poiSize", hl = "poi", rebuild = true, label = "Quest icon size", note = "Each layout preset sets its own size", min = 16, max = 40, format = Pixels, enabledBy = "showFocusIcons", words = "focus poi bigger smaller" },
			} },
			{ "Spacing", "Preset", {
				{ "slider", k = "questGap", hl = "qg", label = "Quest spacing", note = "Gap between one quest and the next", min = 0, max = 20, words = "gap space between" },
				{ "slider", k = "zoneGap", hl = "zg", label = "Zone spacing", note = "Gap above each zone heading", min = 0, max = 20, enabledBy = "grouping", words = "gap space" },
				{ "slider", k = "spacing", hl = "lg", label = "Line spacing", note = "Gap between a title and its objectives", min = 0, max = 10, words = "gap space objectives" },
				{ "slider", k = "barGap", hl = "bars", label = "Space above progress bar", note = "Gap between an objective and its bar", min = 0, max = 10, format = Pixels, enabledBy = "bars", words = "gap spacing" },
				{ "slider", k = "indent", hl = "ind", label = "Quest indent", note = "Icons off: from the zone name (or the left edge without zones); 0 lines titles up under it. Icons on: from the left edge to the icon", min = 0, max = 40, kFn = IndentKey, words = "left offset margin spacing" },
			} },
		},
	},
	{
		name = L("COLORS", "Colours"),
		words = "colours colors reset",
		note = "The tick marks your colour, the bronze dot the default",
		groups = {
			{ "Text", nil, {
				{ "card", k = "colorZone", hl = "zfs", label = "Zone headings", find = "Zone heading colour", note = "Zone names, their arrows and the line under them", enabledBy = "grouping" },
				{ "card", k = "colorCount", hl = "zcount", label = "Zone quest count", find = "Zone quest count colour", note = "The number at the right of each zone heading", enabledBy = "grouping" },
				{ "card", k = "colorTitle", hl = "diff", label = "Quest titles", find = "Quest title colour", themed = "The theme you're using has its own title colours. Colour titles by difficulty still works", switch = { k = "difficulty", on = "By difficulty", off = "My colour", noteOn = "Each unfinished quest in its quest log colour", noteOff = "One colour for every unfinished quest" } },
				{ "card", k = "colorObjective", hl = "obj", label = "Objectives", find = "Objective colour", note = "The lines under each quest", words = "goals" },
				{ "card", k = "colorDone", hl = "done", label = "Finished quests", find = "Finished quest colour", note = "Title, (Complete) and full bars", words = "complete ready done" },
			}, button = { label = "Reset colours", run = function()
				for _, key in ipairs(COLOUR_KEYS) do
					-- Not the ones a theme stands in for: they are out of sight, and kept for Original.
					if not Q.ThemeSets(key) then
						Q.db[key] = Q.defaults[key]
					end
				end
				-- The Quest titles card's By difficulty / My colour choice lives on this page too.
				if not Q.ThemeSets("colorTitle") then
					Q.db.difficulty = Q.defaults.difficulty
				end
			end } },
			{ "Bars, badges and search", nil, {
				{ "card", k = "colorBar", hl = "bars", label = "Progress bars", find = "Progress bar colour", note = "The fill under counted objectives", enabledBy = "bars" },
				{ "card", k = "colorBadge", hl = "party", label = "Party badge", find = "Party badge colour", note = "The person icon and its container", enabledBy = "party", words = "group" },
				{ "card", k = "colorSearch", hl = "search", label = "Search highlight", find = "Search highlight colour", note = "The marker strip, or the letters themselves", words = "find filter match" },
			} },
			{ "Untracked quests", nil, {
				{ "card", k = "colorUntracked", hl = "untrackedMarker", label = "Untracked marker", find = "Untracked marker colour", note = "The chip, dot or eye at the title, and the tooltip's Untracked line", enabledBy = "showUntracked" },
				{ "card", k = "colorUntrackedIcon", hl = "untrackedPoi", label = "Untracked icon", find = "Untracked icon colour", note = "The icon of quests the game isn't tracking (blue by default). Focused: its dot, or in Clean all of it", enabledBy = { "showUntracked", "showFocusIcons" } },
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
