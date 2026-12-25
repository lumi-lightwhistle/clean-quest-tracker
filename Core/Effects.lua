-- Clean Quest Tracker: the effects a theme can have (Moving scene and When you click an icon in the settings): something that moves behind the quests or in front of them,
-- and what happens on a quest as you focus it. This is the list of them and which one is on; UI/FrameEffects.lua and
-- UI/FrameFocus.lua draw them. What was picked and why: docs/decisions/themes.md.
--
-- Each theme has its own. The plain tracker has none.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- The lists, in the order the settings show them. `theme`: whose it is (nil: every theme's). front: it can also go in front of the words, where
-- that is plain to see (thin gold lines over gold words are not).
------------------------------------------------------------------------------------------------------------------------
Q.EFFECTS = {
	{ key = "coast", name = "Coastline", theme = "adventurer" },
	{ key = "compass", name = "Compass", theme = "adventurer" },
	{ key = "gryphon", name = "Gryphon", theme = "adventurer" },
	{ key = "spyglass", name = "Spyglass", theme = "adventurer" },
	{ key = "undiscovered", name = "Map fills in", theme = "adventurer" },
	{ key = "windmill", name = "Windmill", theme = "thunder" },
	{ key = "kite", name = "Eagle kite", theme = "thunder" },
	{ key = "kodo", name = "Kodo caravan", theme = "thunder" },
	{ key = "grass", name = "Prairie grass", theme = "thunder", front = true },
	{ key = "pipe", name = "Pipe smoke", theme = "thunder", front = true },
	{ key = "thunder", name = "Distant thunder", theme = "thunder" },
	{ key = "wisp", name = "Wisp", theme = "darnassus" },
	{ key = "pond", name = "Temple pond", theme = "darnassus" },
	{ key = "butterflies", name = "Butterflies", theme = "darnassus" },
	{ key = "boughs", name = "Violet branches", theme = "darnassus" },
	{ key = "nightsaber", name = "Nightsaber", theme = "darnassus" },
}

Q.FOCUS_EFFECTS = {
	{ key = "coin", name = "Coin flip", theme = "adventurer" },
	{ key = "ink", name = "Red ink", theme = "adventurer" },
	{ key = "written", name = "Handwriting", theme = "adventurer" },
	{ key = "pin", name = "Pin drop", theme = "adventurer" },
	{ key = "wolf", name = "Spirit wolf", theme = "thunder" },
	{ key = "lightning", name = "Lightning", theme = "thunder" },
	{ key = "feather", name = "Feather", theme = "thunder" },
	{ key = "sun", name = "Sun rays", theme = "thunder" },
	{ key = "wispfall", name = "Wisp", theme = "darnassus" },
	{ key = "star", name = "Falling star", theme = "darnassus" },
	{ key = "lily", name = "Moon lily", theme = "darnassus" },
	{ key = "stag", name = "White stag", theme = "darnassus" },
	{ key = "portal", name = "Portal", theme = "darnassus" },
	{ key = "ping", name = "Map ping" },
	{ key = "level", name = "Level-up glow" },
	{ key = "seal", name = "Wax seal", theme = "adventurer" },
}

------------------------------------------------------------------------------------------------------------------------
-- Which one is on
------------------------------------------------------------------------------------------------------------------------
-- The entry with this key that `theme` has, or nil: none, one this version doesn't know, or another theme's.
local function Find(list, key, theme)
	for _, effect in ipairs(list) do
		if effect.key == key then
			return (not effect.theme or effect.theme == theme) and effect or nil
		end
	end
end

-- Those a theme can choose from: Q.EFFECTS or Q.FOCUS_EFFECTS.
function Q.EffectsOf(list, theme)
	local own = {}
	for _, effect in ipairs(list) do
		if not effect.theme or effect.theme == theme then
			own[#own + 1] = effect
		end
	end
	return own
end

-- The effect on the list, how strong it is, and whether it is in front of the words; nil for none.
function Q.Effect()
	local effect = Q.Look() and Find(Q.EFFECTS, Q.Get("effect"), Q.ThemeKey())
	if not effect then
		return nil
	end
	return effect, Q.Get("effectStrength"), effect.front and Q.Get("effectPlace") == "front" or false
end

-- What plays on a quest you focus; nil for none.
function Q.FocusEffect()
	return Q.Look() and Find(Q.FOCUS_EFFECTS, Q.Get("focusEffect"), Q.ThemeKey()) or nil
end
