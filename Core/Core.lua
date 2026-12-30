-- Clean Quest Tracker: core namespace, saved settings, migration, compatibility and events.
--
-- Design rule for the whole add-on: Blizzard's objective tracker is never modified. Clean Quest Tracker draws its own
-- quest list from Blizzard's templates (Tracker.lua) inside its own frame (Frame.lua), and the native tracker is
-- hidden only through the game's secure visibility driver. Replacing Blizzard methods spreads taint into the
-- managed-frame layout, which is what produced Lua errors in earlier builds.

local ADDON, Q = ...
CleanQuestTracker = Q

Q.name = ADDON
Q.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "dev"
Q.SCHEMA = 28

Q.defaults = {
	enabled = true,
	-- The module in use: "original" is the plain tracker, and "framed" that in a border; "adventurer", "thunder" and "darnassus" are themes.
	-- Themes.lua lists the settings that make up a look: here they are Original's, and each module keeps its own of them. Read those with
	-- Q.Get and Q.Color, and save them with Q.Set.
	theme = "original",
	zoneLanguage = "auto", -- follow WoW's text locale, or use one of Q.ZoneLocales for zone names
	-- quests
	grouping = true,
	currentFirst = true,
	alsoHere = true, -- the zone you're in also lists the quests of other zones that can be done or handed in there (TrackerHere.lua)
	focusZone = false, -- keep only the current zone open, following you as you travel
	levels = true,
	questType = true, -- while levels is on: D, R or + after the level for dungeon, raid and group quests ([60D])
	difficulty = true,
	foldComplete = true,
	completeOrder = "bottom", -- finished quests: "none" (sort with the rest), "top" or "bottom"
	questSort = "easy", -- order within each zone: "none" (tracked order), "easy" (easiest first) or "hard" (hardest first)
	showUntracked = false, -- also list quests in the log that the game isn't tracking; their quest icon turns blue
	untrackedMarker = true, -- while showUntracked is on: also mark untracked quests by their title
	markerStyle = "outline", -- that marker: "outline", "dot", "eye" or "dim" (see T.MARKER_STYLES)
	showFocusIcons = true, -- clickable icons beside quest titles, independent of the world map
	questHover = "card", -- behind the quest under the mouse: "words" (nothing), "edge", "band" or "card" (see T.HOVER_STYLES)
	poiStyle = "game", -- the quest icon's look: "game", "button", "glyph" (see T.POI_STYLES)
	hideBlizzard = true,
	-- party
	party = true,
	partyStyle = "icon", -- "icon" or "text"
	partyShare = true,
	badgeStyle = "pill", -- "pill", "chip", "solid", "rim", "split" or "plain" (see Party.STYLES)
	-- text sizes and spacing (Q.PRESETS sets them together)
	fontSize = 13,
	zoneSize = 15,
	indent = 8, -- from the zone name to the quest title; 0 lines them up
	poiIndent = 0, -- the same, while quest icons are on: from the list's left edge to the icon
	spacing = 3, -- between a quest title and its objective lines
	questGap = 4, -- between one quest and the next
	zoneGap = 10, -- above each zone heading
	zonePad = 8, -- above a zone's first quest and under its last (F.Spacing)
	poiSize = 24, -- width of the quest icon left of each title
	-- bars
	bars = true,
	barHeight = 3,
	barGap = 4, -- space between an objective and its progress bar (part of the preset)
	barStyle = "smooth", -- "smooth" or "segmented" (one segment per item the objective needs; see Progress.lua)
	-- motion: "off", "snappy" or "smooth"
	animSpeed = "snappy",
	-- frame
	locked = true,
	autoHeight = true,
	minimized = false,
	timerFolded = false, -- the bar beside the tracker for a timed quest that is out of sight shows its time alone
	scale = 1,
	width = 320, -- this, maxHeight and the place below only until Blizzard's tracker can be read (UI/FramePlace.lua)
	maxHeight = 520,
	titleIcons = "polished", -- the title bar's icons: "polished", "soft" or "run" (F.TITLE_ICONS)
	questCount = true, -- how many quests are in the log, at the right of the title bar
	countShade = true, -- in the themes: a soft shadow behind that number
	framedTitle = "usual", -- Framed's title: "usual", or one of F.FRAMED_TITLES (UI/FramedTitle.lua)
	framedFill = "stone", -- and what is behind it then: "stone", "slate" or "faction"
	zoneStyle = "flat", -- how an open zone's quests are told from its heading: "flat" (a line under that) or "sunken" (they lie lower; F.Sunken)
	scrollBar = "polished", -- the scroll bar beside the list: "polished", "groove", "tube" or "wisp" (F.SCROLLBARS)
	alwaysShowIcons = false, -- keep the Quests bar's icons on screen; off, they fade in when the mouse is over the bar
	-- Original's title (UI/FrameTitle.lua): what it stands on, and the colour of each style that has one (F.TITLE_COLORS)
	titleStyle = "line", -- "line", "short", "band", "scroll" or "pressed"
	bandColor = "dark",
	scrollColor = "dark",
	pressedColor = "dark",
	-- background: a panel behind the list (UI/FrameBorder.lua), and what it shows (Core/Backgrounds.lua)
	backdrop = false,
	background = "plain", -- its key in Q.BACKGROUNDS; "plain" is the dark panel by itself
	opacity = 0.6, -- how dark the plain panel is
	pictureOpacity = 0.84, -- and a theme's own
	-- the zone's map (UI/FrameMap.lua), in every module: on its heading and behind its quests
	headMap = 0.6, -- how strongly it shows on a heading, 0 to 1
	showHeadMap = false, -- and whether it does (Q.MapStrength)
	questMap = 0.25, -- the same behind the quests
	showQuestMap = false,
	-- a theme's own (UI/FrameTheme.lua); the plain tracker has none of it
	titlePicture = "none", -- behind the Quests title: "none", or in a theme its key, for its own picture, or one of F.TITLE_BARS
	effect = "none", -- what moves behind the quests or in front of them: a key in Q.EFFECTS (Core/Effects.lua), or "none"
	effectStrength = 1, -- how strongly it shows
	effectPlace = "behind", -- "behind" the words, or in "front" of them, for one that can be
	focusEffect = "none", -- what happens on a quest as you focus it: a key in Q.FOCUS_EFFECTS, or "none"
	-- border, and what it shares with the background (ranges in FrameBorder.lua, F.BACKDROP_LIMITS)
	border = false,
	borderFinish = "polished", -- its metal: "polished", "aged", "dark", "silver" or "bluff" (F.BORDERS in FrameBorder.lua)
	borderWeight = 1.5, -- how thick it is, in pixels
	cornerSize = 10, -- the corners' radius, 0 for square
	padding = 6, -- extra room between the list and the edge of the background or border (only while one shows)
	textEdge = "game", -- the edge of the quests' text: "game", "shadow" or "outline" (Q.TEXT_EDGES)
	titleEdge = "shadow", -- the title bar's
	zoneEdge = "shadow", -- the zone headings'
	-- colours (hex, without #); the defaults are the game's own tracker colours
	colorHead = "ffd100", -- the Quests title
	colorZone = "d9b04a",
	colorCount = "ede6d6", -- the number of quests at the right of a zone heading
	colorTitle = "ffd100", -- titles while difficulty is off
	colorObjective = "cccccc",
	colorDone = "1aff1a",
	colorBar = "1f9eff",
	colorBadge = "d9b86e",
	colorUntracked = "74c4ff", -- untracked quests: their marker, icon (the art greyed and tinted), and the tooltip's "Untracked" line
	boldZones = false,
	-- search (the search text itself is never saved; it starts empty each session)
	searchStyle = "marker", -- "marker" (a strip behind the matched letters, which turn white) or "letters"
	colorSearch = "4fd1b5", -- the marker strip, or the letters in Letters style; the same in every module
	searchZones = false, -- a zone name that matches shows all of that zone's quests
	-- super focus mode (off until a player turns it on)
	superFocus = false, -- show the focus mode target button in the Quests bar
	focusQuest = false, -- the target button is lit (focus mode; only counts while superFocus is on)
	point = "TOPRIGHT",
	x = -70,
	y = -220,
}

-- Layout presets. Each sets every spacing, text-size and quest icon size value of the module in use together; with one of them changed by
-- hand it is "custom" (Q.PresetName). They are the same numbers in every module: what one draws differently (the shadow of sunken quests,
-- F.ThemeSpacing) is added there. Width, height, scale and background are never part of a preset, so picking one doesn't move or resize the frame.
Q.PRESETS = {
	comfortable = { fontSize = 13, zoneSize = 15, spacing = 3, questGap = 4, zoneGap = 10, zonePad = 8, indent = 8, poiIndent = 0, barGap = 4, poiSize = 24 },
	compact = { fontSize = 12, zoneSize = 14, spacing = 1, questGap = 2, zoneGap = 6, zonePad = 5, indent = 2, poiIndent = 0, barGap = 2, poiSize = 20 },
}
-- The values a preset decides, in a fixed order.
Q.PRESET_KEYS = { "fontSize", "zoneSize", "spacing", "questGap", "zoneGap", "zonePad", "indent", "poiIndent", "barGap", "poiSize" }

local db

local function Print(message)
	print("|cffd9b24aClean Quest Tracker:|r " .. message)
end
Q.Print = Print

-- Coalesced timers: several calls with one key inside the delay run the callback once.
local timers = {}
function Q.Debounce(key, delay, callback)
	if timers[key] then
		return
	end
	timers[key] = true
	C_Timer.After(delay, function()
		timers[key] = nil
		callback()
	end)
end

-- Value is safe to read in addon code. Newer clients can hand out secret values in restricted contexts.
function Q.Readable(value)
	if issecretvalue and issecretvalue(value) then
		return false
	end
	return value ~= nil
end

-- WoW Forever's gamepad interface is on (a controller as the interface style). Its Blizzard code keeps shared focus and
-- button-binding state; Blizzard menus, dialogs, chat or the map opened from add-on code leave that state tainted, and the
-- game then blocks the gamepad interface's own actions (GitHub #57). Those few places take a clean route while this is
-- true. Changing the interface style reloads the UI, so asking at click time is enough.
function Q.GamepadUI()
	if not (InputUtil and InputUtil.IsGamepadUIEnabled and GamepadMode and GamepadMode.FrameControlsManager) then
		return false
	end
	local ok, on = pcall(InputUtil.IsGamepadUIEnabled)
	return ok and on == true
end

-- Paints a texture with a gradient in one colour, from one opacity to another. Falls back to the average opacity if
-- the client refuses the gradient call.
function Q.Fade(texture, orientation, color, fromAlpha, toAlpha)
	local r, g, b = color[1], color[2], color[3]
	texture:SetColorTexture(1, 1, 1, 1)
	Q.Paint.Gradient(texture, orientation, r, g, b, fromAlpha, r, g, b, toAlpha)
end

-- True when the client has a texture atlas by this name (atlases differ between game versions).
function Q.HasAtlas(name)
	return type(name) == "string" and name ~= "" and C_Texture and C_Texture.GetAtlasInfo
		and C_Texture.GetAtlasInfo(name) ~= nil or false
end

-- The shadow under text: its font's own (`kind` nil), "deep" (the same, further out; at twice as far the
-- letters look doubled), "none" (for dark letters on a light ground, which a dark shadow smudges) or "bold" (in the text's own
-- `color`, one pixel across, which thickens the letters). Only touches it when that changes, but for bold, whose colour can.
function Q.Shadow(text, kind, color)
	if text.qcShadowKind == kind and kind ~= "bold" then
		return
	end
	text.qcShadowKind = kind
	local own = text.qcShadow
	if not own then
		local x, y = text:GetShadowOffset()
		local r, g, b, a = text:GetShadowColor()
		own = { x = x or 1, y = y or -1, r = r or 0, g = g or 0, b = b or 0, a = a or 1 }
		text.qcShadow = own
	end
	if kind == "bold" then
		text:SetShadowColor(color.r, color.g, color.b, 1)
		text:SetShadowOffset(1, 0)
	else
		local far = kind == "deep" and 1.5 or 1
		text:SetShadowColor(own.r, own.g, own.b, kind == "none" and 0 or own.a)
		text:SetShadowOffset(own.x * far, own.y * far)
	end
end

-- Sets a FontString's size while keeping its font file. `flags` ("OUTLINE", or "SHADOW" for the deeper shadow and "FLAT" for
-- none, which are ours and not a font's) replaces the flags it had first; leave it out to keep them. Only touches the font when
-- something changes.
function Q.Font(fontString, size, flags)
	if not fontString then
		return
	end
	if fontString.qcBaseFlags == nil then
		local _, _, baseFlags = fontString:GetFont()
		fontString.qcBaseFlags = baseFlags or ""
	end
	Q.Shadow(fontString, flags == "SHADOW" and "deep" or flags == "FLAT" and "none" or nil)
	flags = flags ~= "SHADOW" and flags ~= "FLAT" and flags or fontString.qcBaseFlags
	if fontString.qcSize == size and fontString.qcFlags == flags then
		return
	end
	local file = fontString:GetFont()
	if file then
		fontString:SetFont(file, size, flags)
		fontString.qcSize, fontString.qcFlags = size, flags
	end
end

Q.MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\" -- where our own pictures are

------------------------------------------------------------------------------------------------------------------------
-- Colours. Saved as hex strings; drawn with as { r, g, b } tables. One hex is one table for as long as anything uses it:
-- Blizzard's line code only recolours text when it is handed a different table.
------------------------------------------------------------------------------------------------------------------------
local colors = setmetatable({}, { __mode = "v" })

-- The table for a hex string: r, g, b and a `reverse`, the lighter shade Blizzard's line code uses while the mouse is over
-- a quest. nil for anything that isn't a colour. The one for a setting is Q.Color (Themes.lua).
function Q.HexColor(hex)
	local color = colors[hex or ""]
	if color then
		return color
	end
	local r, g, b = tostring(hex):match("^#?(%x%x)(%x%x)(%x%x)$")
	if not r then
		return nil
	end
	r, g, b = tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255
	color = { r = r, g = g, b = b }
	-- Each leads to the other: Blizzard's code also takes the `reverse` when the mouse leaves, to go back.
	color.reverse = { r = r + (1 - r) * 0.35, g = g + (1 - g) * 0.35, b = b + (1 - b) * 0.35, reverse = color }
	colors[hex] = color
	return color
end

-- { red, green, blue } of six hex digits, for the colours in the code.
function Q.RGB(hex)
	local color = Q.HexColor(hex)
	return { color.r, color.g, color.b }
end

------------------------------------------------------------------------------------------------------------------------
-- Motion: one speed setting for every transition, and a small tween driver.
--
-- That setting (Animation speed) is for how the tracker itself feels: folding, gliding, fading, the light of a quest under the mouse. An effect
-- behind the quests or on one is an animation the player has chosen, and plays whatever it says.
--
-- Transitions only ever change how frames look on the way to their final state (alpha, rotation, a temporary
-- translation, the host frame's height); the layout itself is always applied at once. They are skipped in combat, so
-- nothing moves while secure quest item buttons are locked in place. Scrolling is the exception: mouse-wheel scrolls
-- always glide, at a fixed speed whatever the animation setting (the quest list itself still refuses to scroll in
-- combat while an item button is on screen).
------------------------------------------------------------------------------------------------------------------------
local Motion = {}
Q.Motion = Motion

Motion.SPEEDS = { off = 0, snappy = 0.15, smooth = 0.25 }
Motion.SCROLL = 0.2 -- seconds for a scroll to glide to where the wheel (or a section link) sends it

-- Seconds for one transition at the chosen speed; 0 means snap.
function Motion.Duration()
	if not Q.db or InCombatLockdown() then
		return 0
	end
	return Motion.SPEEDS[Q.db.animSpeed] or Motion.SPEEDS.smooth
end

function Motion.On()
	return Motion.Duration() > 0
end

-- Whether a light may fade: in combat too, since that moves nothing.
function Motion.Fades()
	return Q.db ~= nil and Motion.SPEEDS[Q.db.animSpeed] ~= 0
end

local function EaseOut(t)
	return 1 - (1 - t) ^ 3
end

local tweens = {}
local running = {} -- the keys of one frame's tweens: an apply() may start or stop others, which would upset a walk of `tweens`
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self, elapsed)
	local finished
	wipe(running)
	for key in pairs(tweens) do
		running[#running + 1] = key
	end
	for _, key in ipairs(running) do
		local tween = tweens[key]
		if tween then
			tween.time = tween.time + elapsed
			local progress = math.min(1, tween.time / tween.duration)
			tween.apply(tween.from + (tween.to - tween.from) * EaseOut(progress))
			if progress >= 1 and tweens[key] == tween then
				tweens[key] = nil
				finished = finished or {}
				finished[#finished + 1] = tween
			end
		end
	end
	for _, tween in ipairs(finished or {}) do
		if tween.done then
			tween.done()
		end
	end
	if not next(tweens) then
		self:Hide()
	end
end)

-- Eases a number from `from` to `to`, calling apply(value) every frame and done() at the end. One tween per key: a
-- new tween on the same key replaces the old one. With no duration it applies the end value at once.
function Motion.Tween(key, from, to, duration, apply, done)
	tweens[key] = nil
	if not duration or duration <= 0 or from == to then
		apply(to)
		if done then
			done()
		end
		return
	end
	tweens[key] = { from = from, to = to, duration = duration, time = 0, apply = apply, done = done }
	apply(from)
	driver:Show()
end

-- The value a running tween is heading to, or nil.
function Motion.Target(key)
	local tween = tweens[key]
	return tween and tween.to
end

-- Drops a tween where it is, without applying its end value.
function Motion.Stop(key)
	tweens[key] = nil
end

-- Ends a tween at once, at its end value.
function Motion.Finish(key)
	local tween = tweens[key]
	if tween then
		tweens[key] = nil
		tween.apply(tween.to)
		if tween.done then
			tween.done()
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Compatibility: another add-on that replaces the quest tracker owns it. Clean Quest Tracker steps aside rather than fight.
------------------------------------------------------------------------------------------------------------------------
local OWNERS = {
	{ addon = "EllesmereUIQuestTracker", label = "EllesmereUI Quest Tracker" },
	{ addon = "!KalielsTracker", label = "Kaliel's Tracker" },
}

local function FindOwner()
	for _, owner in ipairs(OWNERS) do
		if C_AddOns.IsAddOnLoaded(owner.addon) then
			return owner.label
		end
	end
	local questie = rawget(_G, "Questie")
	local profile = questie and questie.db and questie.db.profile
	if profile and profile.trackerEnabled then
		return "Questie's tracker"
	end
end

-- True when Clean Quest Tracker should draw the quest list on this character.
function Q.Active()
	return db ~= nil and db.enabled and not Q.pausedBy
end

------------------------------------------------------------------------------------------------------------------------
-- Saved settings
------------------------------------------------------------------------------------------------------------------------

-- Older versions stored a different shape. Each step carries over what still means the same thing.
local function MigrateFrom05(saved)
	if saved.transparent == true then
		saved.opacity = 0
	end
	if type(saved.height) == "number" then
		saved.maxHeight = math.floor(saved.height + 0.5)
	end
	-- The old settings button cycled icon > text > hidden, which left the party count off by accident.
	if saved.partyStyle == "hidden" then
		saved.party = true
		saved.partyStyle = "icon"
	end
	-- Old positions were TOPLEFT offsets from the screen's bottom-left. Frame.lua converts them once at login.
	if saved.relativePoint == "BOTTOMLEFT" and type(saved.x) == "number" and type(saved.y) == "number" then
		saved.legacyPosition = { x = saved.x, y = saved.y, width = saved.width, scale = saved.scale or 1 }
		saved.point, saved.x, saved.y = nil, nil, nil
	end
	for _, key in ipairs({ "transparent", "height", "centerHeaders", "hideAllHeader", "relativePoint" }) do
		saved[key] = nil
	end
end

local function MigrateFrom06(saved)
	-- The Quests heading is always centred now.
	saved.centerHeader = nil
	-- Background became a switch plus a darkness.
	if type(saved.opacity) == "number" and saved.opacity > 0 then
		saved.backdrop = true
	else
		saved.backdrop, saved.opacity = nil, nil
	end
	-- Indent is now measured from the zone name. Before, quests also sat behind a gutter kept for quest map icons (30,
	-- or 6 in Compact). A preset takes its refined values; a hand-tuned indent is converted so it looks the same.
	local preset = saved.preset and Q.PRESETS[saved.preset]
	if preset then
		for key, value in pairs(preset) do
			saved[key] = value
		end
	elseif type(saved.indent) == "number" then
		local gutter = type(saved.gutter) == "number" and saved.gutter or 30
		saved.indent = math.max(0, math.min(40, saved.indent + gutter - 18))
	end
	saved.gutter = nil
end

-- In 1.0.0 a theme was laid over the settings, with a background and text edge that all themes shared. Now each theme has
-- a look of its own (Themes.lua).
local function MigrateFrom100(saved)
	-- Corners are one size now, 0 for square, and the untracked colours are one: whichever the player had changed, the
	-- marker's if they had changed both.
	if saved.rounded == false then
		saved.cornerSize = 0
	end
	local blue = Q.defaults.colorUntracked
	if (saved.colorUntracked or blue) == blue then
		saved.colorUntracked = saved.colorUntrackedIcon
	end
	-- The border's flourishes and crest went.
	for _, key in ipairs({ "themeBackground", "themeTextEdge", "rounded", "colorUntrackedIcon", "borderFlourish", "borderCrest",
		"flourishSize" }) do
		saved[key] = nil
	end
end

-- Moonglow, the theme of 1.0.0, made way for two others. Themes are off until they are turned on, so whoever had it on is back
-- to their own tracker as they left it, Original or Framed, and hears about it once (Start).
local function MigrateFromMoonglow(saved)
	if saved.theme == "moonglow" then
		saved.moonglowNote = true
		saved.theme = nil
	end
	if type(saved.themes) == "table" then
		saved.themes.moonglow = nil
	end
	if saved.poiStyle == "moon" then -- its quest icon, which any look could have
		saved.poiStyle = nil
	end
end

-- The border's thickness was a few words to choose from; now it is a number.
local NUMBERS = { borderWeight = { fine = 1.5, standard = 2.5, heavy = 3.5 } }
local function MigrateFromWords(saved)
	local function Read(settings)
		for key, numbers in pairs(NUMBERS) do
			if type(settings) == "table" and settings[key] ~= nil and type(settings[key]) ~= "number" then
				settings[key] = numbers[settings[key]]
			end
		end
	end
	Read(saved)
	for _, entry in pairs(type(saved.themes) == "table" and saved.themes or {}) do
		if type(entry) == "table" then
			Read(entry.changes)
			Read(entry.base) -- until schema 13
		end
	end
	saved.showSections, saved.lastTheme = nil, nil -- for the switches of the settings window as it was then
end

local function Migrate(saved)
	local modules = tonumber(saved.modulesSchema)
	local schema = tonumber(saved.schema) or modules or 1
	if schema < Q.SCHEMA and next(saved) ~= nil then
		if schema < 2 then
			MigrateFrom05(saved)
		end
		if schema < 3 then
			MigrateFrom06(saved)
		end
		if schema < 4 then
			-- 0.8.1 tightened both presets' indent (Comfortable 20 to 8, Compact 14 to 2). Anyone still on a preset
			-- moves with it; a hand-set indent stays.
			if saved.preset == "comfortable" and saved.indent == 20 then
				saved.indent = 8
			elseif saved.preset == "compact" and saved.indent == 14 then
				saved.indent = 2
			end
			-- Space above bars joined the presets (Comfortable 4, Compact 2).
			local preset = saved.preset and Q.PRESETS[saved.preset]
			if preset then
				saved.barGap = preset.barGap
			end
		end
		if schema < 5 then
			-- The quest icon's size joined the presets (Comfortable 24; Compact 20, so the icons no longer
			-- overlap). Only someone still on Compact is moved here; everyone else gets the default from the defaults above.
			if saved.preset == "compact" and saved.poiSize == nil then
				saved.poiSize = Q.PRESETS.compact.poiSize
			end
		end
		if schema < 6 then
			-- With quest icons on, the indent became its own setting, measured from the list's left edge to the
			-- icon. Titles used to sit at the larger of the zone indent and 32 (a 28px icon plus 4); now they sit at the
			-- icon's room plus this value. A long indent converts so its titles stay where they were; a shorter one
			-- converts to 0, and those titles move left with the smaller icon.
			if saved.poiIndent == nil and type(saved.indent) == "number" then
				local T = Q.Tracker
				local room = T.PoiRoom(tonumber(saved.poiSize) or Q.defaults.poiSize)
				local start = saved.grouping == false and T.UNGROUPED_OFFSET_X or T.ZONE_OFFSET_X
				saved.poiIndent = math.max(0, start + saved.indent - room)
			end
		end
		if schema < 8 then
			-- The experimental Moonglow background is one of the backgrounds now. It only showed with Background on, so only
			-- those players had it on screen; everyone else stays on the look they see.
			if saved.bgTheme == "moonglow" and saved.backdrop then
				saved.background = "stardust"
				-- A darkness other than the default is kept for the pictures (their own, or 50%, the default before 0.8.8).
				-- The default itself gives way to the pictures' darker one.
				if type(saved.opacity) == "number" and saved.opacity ~= Q.defaults.opacity then
					saved.pictureOpacity = saved.opacity
				end
			end
			saved.bgTheme = nil
			-- Before 1.0.0 only the words of a hovered quest brightened. Card is what new players get; this tracker stays as it was.
			if saved.questHover == nil then
				saved.questHover = "words"
			end
		end
		if schema < 9 then
			MigrateFrom100(saved)
		end
		if schema < 10 then
			MigrateFromMoonglow(saved)
		end
		if schema < 11 then
			MigrateFromWords(saved)
		end
		-- What the modules hold has a number of its own: a version from before them, gone back to for a while, writes its own `schema` but leaves
		-- this one and the modules alone, and these steps would then write over them.
		modules = modules or schema
		saved.modulesSchema = modules
		if modules < 12 then
			Q.MoveToFramed(saved)
		end
		if modules < 13 then
			Q.MoveToModules(saved)
		end
		if modules < 14 then
			Q.MoveMapSwitches(saved)
		end
		Q.PlainOriginal(saved) -- always: 1.1.1 can put a border or a background on it again
		if modules < 16 then
			Q.MoveMapStarts(saved)
		end
		if modules < 17 then
			Q.DropSunkenList(saved)
		end
		if modules < 19 then
			Q.DropCardHover(saved)
		end
		if modules < 20 then
			Q.DropThemeIcons(saved)
		end
		if modules < 21 then
			Q.MovePadding(saved)
			Q.ShareSearchColor(saved)
		end
		if modules < 22 then
			Q.SwapLevelAndMarker(saved)
		end
		if modules < 23 then
			Q.MovePlainMaps(saved)
		end
		if modules < 24 then
			Q.PadOriginal(saved)
		end
		-- Until schema 25 Quest area padding started at 7. Original's is saved also where nobody touched it; one that was set to something else stays.
		if modules < 25 and saved.zonePad == 7 then
			saved.zonePad = nil
		end
		if modules < 27 then
			Q.SplitEdge(saved)
		end
		Q.DropBackgrounds(saved) -- and one that is gone
		saved.preset = nil -- until schema 13; it is read from the sizes now (Q.PresetName)
	end
	-- Schema 7 uses IDs. Recheck raw headings on every load as a later data update may now know them.
	Q.MigrateZones(saved)
	saved.schema, saved.modulesSchema = Q.SCHEMA, Q.SCHEMA
end

local function LoadSettings()
	-- The add-on was called Quest Companion, then Simple Quest Tracker, and saved its settings under those names. If
	-- one of those tables is around (its settings file was carried over under the new name), it becomes this one.
	if type(CleanQuestTrackerDB) ~= "table" then
		for _, older in ipairs({ "SimpleQuestTrackerDB", "QuestCompanionDB" }) do
			if type(rawget(_G, older)) == "table" then
				CleanQuestTrackerDB = rawget(_G, older)
				break
			end
		end
	end
	CleanQuestTrackerDB = type(CleanQuestTrackerDB) == "table" and CleanQuestTrackerDB or {}
	db = CleanQuestTrackerDB
	Q.isNew = next(db) == nil -- the first time this player has it, until the tracker has its place (UI/FramePlace.lua)
	Migrate(db)
	if not Q.isNew then -- how a new player's quests are sorted; a list from before there was a choice stays in its order
		db.questSort, db.completeOrder = db.questSort or "none", db.completeOrder or "none"
	end
	for key, value in pairs(Q.defaults) do
		if type(db[key]) ~= type(value) then -- not there yet, or damaged
			db[key] = value
		end
	end
	-- The first animation build saved Smooth as everyone's speed before Snappy became the default. Move those over
	-- once; a speed picked after this keeps.
	if not db.animDefaultSet then
		if db.animSpeed == "smooth" then
			db.animSpeed = "snappy"
		end
		db.animDefaultSet = true
	end
	-- Relaxed was removed; anyone who picked it gets the slowest speed left.
	if db.animSpeed == "relaxed" or not Q.Motion.SPEEDS[db.animSpeed] then
		db.animSpeed = "smooth"
	end
	db.collapsed = type(db.collapsed) == "table" and db.collapsed or {}
	db.zoneOf = type(db.zoneOf) == "table" and db.zoneOf or {}
	db.zoneLanguage = Q.ZoneLanguage(db.zoneLanguage)
	-- Each character's quest order (Tracker.lua, Rank): name-realm -> { [questID] = place }.
	db.questOrder = type(db.questOrder) == "table" and db.questOrder or {}
	db.schema = Q.SCHEMA
	-- What the player changed in each module but Original (Themes.lua).
	db.themes = Q.SoundModules(db.themes)
	Q.db = db
	Q.SetTheme(db.theme)
end

-- What choosing a layout preset sets.
function Q.PresetValues(name)
	local values = {}
	for key, value in pairs(Q.PRESETS[name]) do
		values[key] = value
	end
	return values
end

-- Applies a layout preset's values and redraws.
function Q.ApplyPreset(name)
	if not Q.PRESETS[name] then
		return
	end
	Q.SetAll(Q.PresetValues(name))
	Q.Apply(true)
end

-- The preset that the sizes and gaps in use are those of, or "custom".
function Q.PresetName()
	for name, preset in pairs(Q.PRESETS) do
		local same = true
		for _, key in ipairs(Q.PRESET_KEYS) do
			same = same and Q.Get(key) == preset[key]
		end
		if same then
			return name
		end
	end
	return "custom"
end

-- Restores every setting, including frame size and position, every module's look, and unfolds every zone.
function Q.ResetSettings()
	Q.Frame.ReadStart()
	for key, value in pairs(Q.defaults) do
		db[key] = value
	end
	db.themes = {}
	db.collapsed = {}
	db.collapsedBeforeFocus = nil
	Q.Apply(true)
end

-- Applies every setting: frame geometry and look, native tracker visibility, and the quests: each of them drawn again when a setting changed
-- that they are drawn from, else only laid out. All of it at once, frame and list together: the game may show a picture before a timer
-- runs, and in it the one would be new and the other old. The settings window passes `fromPanel`, as it brings itself up to date.
-- It is always the saved ones that are applied (Draft.lua).
local soon = false -- a change is still to be drawn
local function Apply(fromPanel)
	soon = false
	if Q.ready then
		Q.ReadLook()
		Q.Tracker.ApplyNativeVisibility()
		Q.Frame.Apply()
		-- Settings changes re-flow the list at once; gliding every row on each slider step would only get in the way.
		Q.Tracker[Q.RowsChanged() and "MarkDirty" or "MarkChanged"](true)
		Q.Tracker.RunQueued()
	end
	if not fromPanel and Q.Options and Q.Options.Refresh then
		Q.Options.Refresh()
	end
end
function Q.Apply(fromPanel)
	Q.InSaved(Apply, fromPanel)
end

-- The same for what is dragged. A long list takes longer to draw than the game has for one picture, and the hand's own part would
-- stutter: so the tracker rests between two of them, for REST times as long as the last one took.
local REST = 3
local ready = 0 -- when it has rested enough, by the game's clock for measuring (ms)
function Q.ApplySoon()
	Q.ReadLook() -- what the window draws meanwhile goes by it too
	if soon then
		return
	end
	soon = true
	C_Timer.After(math.max(0, ready - debugprofilestop()) / 1000, function()
		if soon then
			local start = debugprofilestop()
			Q.Apply(true)
			local now = debugprofilestop()
			ready = now + REST * (now - start)
		end
	end)
end

-- When the list has something else to draw meanwhile, it all comes at once: half a list in the new look would stand out. Returns whether it did.
function Q.ApplyOwed()
	if soon then
		Q.Apply(true)
		return true
	end
	return false
end

function Q.Refresh()
	if Q.ready then
		Q.Tracker.MarkDirty()
	end
end

function Q.SetLocked(locked)
	db.locked = locked and true or false
	Q.Apply()
end

------------------------------------------------------------------------------------------------------------------------
-- Startup
------------------------------------------------------------------------------------------------------------------------
local function Start()
	if not ObjectiveTrackerFrame and C_AddOns.LoadAddOn then
		C_AddOns.LoadAddOn("Blizzard_ObjectiveTracker")
	end
	if not (ObjectiveTrackerFrame and QuestObjectiveTrackerMixin and ObjectiveTrackerManager) then
		Print("Blizzard's quest tracker code is not available on this client, so Clean Quest Tracker is off.")
		return
	end
	Q.pausedBy = FindOwner()
	Q.Frame.Create()
	Q.Tracker.Create(Q.Frame.content)
	Q.Frame.ReadStart(Q.isNew)
	Q.ready = true
	Q.Apply()
	Q.Messenger.Start(Q.isNew)
	-- With the gamepad interface on, the Shortcuts bar's D-pad Up reaches the tracker (UI/FrameGamepad.lua).
	Q.Frame.SetUpGamepad()
	if Q.pausedBy then
		Print(("Paused because %s is enabled on this character. Turn one of them off in the AddOns list."):format(Q.pausedBy))
	end
	if db.moonglowNote then
		db.moonglowNote = nil
		Print("The Moonglow theme is gone, so your tracker looks as it did before you turned it on. New themes are along the top of the settings.")
	end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
	"PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "UNIT_QUEST_LOG_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	events:RegisterEvent(event)
end
-- A party member coming online can bring their quest log with them. Registered with pcall: not every client has it.
pcall(events.RegisterEvent, events, "UNIT_CONNECTION")
pcall(events.RegisterEvent, events, "EDIT_MODE_LAYOUTS_UPDATED") -- where the player has Blizzard's tracker is known
events:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == ADDON then
			LoadSettings()
		end
		return
	elseif event == "PLAYER_LOGIN" then
		Start()
		return
	end
	if not Q.ready then
		return
	end
	if event == "PLAYER_REGEN_ENABLED" then
		-- Frame and list in one go, as in Q.Apply.
		Q.Tracker.OnCombatEnded()
		Q.Frame.OnCombatEnded()
		Q.Tracker.RunQueued()
	elseif event == "UNIT_QUEST_LOG_CHANGED" then
		-- Your own log changes already arrive as QUEST_LOG_UPDATE; only party members matter here.
		-- A party member's quest log can arrive in pieces, so check again a little later too.
		-- The unit can arrive restricted ("secret"); then it can't be read, so look anyway.
		local unit = Q.Readable(arg1) and arg1 or nil
		-- In a raid the same change can arrive as "raidN" rather than "partyN".
		if not unit or (type(unit) == "string" and (unit:find("^party") or unit:find("^raid"))) then
			Q.Debounce("party", 0.25, Q.Tracker.CheckQuests)
			Q.Debounce("party-late", 1.5, Q.Tracker.CheckQuests)
		end
	elseif event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION" then
		Q.Debounce("party", 0.25, Q.Tracker.CheckQuests)
		Q.Debounce("party-late", 1.5, Q.Tracker.CheckQuests)
	elseif event == "EDIT_MODE_LAYOUTS_UPDATED" then
		Q.Frame.ReadStart(Q.isNew)
	elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
		Q.Frame.Apply()
		Q.Refresh() -- the lines under zone headings are sized in screen pixels
	elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
		-- A new zone re-sorts the list (current zone first) and, in focus mode, opens the new zone instead.
		Q.Tracker.OnZoneChanged()
		if event == "PLAYER_ENTERING_WORLD" then
			Q.Frame.ReadStart(Q.isNew)
			Q.Frame.SetUpGamepad()
			-- Right after a loading screen the map can still be missing; look again once it has settled.
			C_Timer.After(1, function()
				Q.Frame.ReadStart(Q.isNew) -- the action bars at the right have come too
				Q.isNew = false
				Q.Tracker.OnZoneChanged(true)
			end)
		end
	elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
		-- Walking into a cave or building can change the zone name the game reports without a new area.
		Q.Tracker.OnZoneChanged(true)
	else
		Q.Refresh()
	end
end)
