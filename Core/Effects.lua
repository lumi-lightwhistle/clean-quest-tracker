-- Clean Quest Tracker: the effects (Background effect and Focus effect in the settings): something that moves behind the quests or in front of them,
-- and what happens on a quest as you focus it. This is the list of them and which one is on; UI/FrameEffects.lua and
-- UI/FrameFocus.lua draw them. What was picked and why: docs/decisions/themes.md.
--
-- Each was made for a theme, and a theme has only its own. Framed has all of them. Original has the ones on a focused quest: with nothing round
-- the list, half of the others are lost over the world.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- The lists, in the order the settings show them. `theme`: which one it was made for (nil: none, and every module has it). front: it can also go in front of the words, where
-- that is plain to see (thin gold lines over gold words are not). maps: it plays with the zone's map behind the quests, and waits
-- while that is off, as the only map there is it would stand in the middle of nothing (F.EffectOn).
------------------------------------------------------------------------------------------------------------------------
Q.EFFECTS = {
	{ key = "compass", name = "Compass", theme = "adventurer" },
	{ key = "gryphon", name = "Gryphon", theme = "adventurer" },
	{ key = "spyglass", name = "Spyglass", theme = "adventurer", maps = true },
	{ key = "undiscovered", name = "Undiscovered", theme = "adventurer", maps = true },
	{ key = "windmill", name = "Windmill", theme = "thunder" },
	{ key = "kite", name = "Eagle kite", theme = "thunder" },
	{ key = "kodo", name = "Kodo caravan", theme = "thunder" },
	{ key = "grass", name = "Prairie grass", theme = "thunder", front = true },
	{ key = "pipe", name = "Peace pipe", theme = "thunder", front = true },
	{ key = "thunder", name = "Distant thunder", theme = "thunder" },
	{ key = "wisp", name = "Wisp", theme = "darnassus" },
	{ key = "pond", name = "Temple pond", theme = "darnassus" },
	{ key = "butterflies", name = "Butterflies", theme = "darnassus" },
	{ key = "boughs", name = "Violet boughs", theme = "darnassus" },
	{ key = "nightsaber", name = "Nightsaber", theme = "darnassus" },
}

Q.FOCUS_EFFECTS = {
	{ key = "coin", name = "Coin flip", theme = "adventurer" },
	{ key = "ink", name = "Red ink", theme = "adventurer" },
	{ key = "written", name = "Handwriting", theme = "adventurer" },
	{ key = "pin", name = "Pin drop", theme = "adventurer", maps = true },
	{ key = "wolf", name = "Spirit wolf", theme = "thunder" },
	{ key = "lightning", name = "Lightning", theme = "thunder" },
	{ key = "feather", name = "Feather", theme = "thunder" },
	{ key = "sun", name = "An'she's rays", theme = "thunder" },
	{ key = "wispfall", name = "Wisp", theme = "darnassus" },
	{ key = "star", name = "Falling star", theme = "darnassus" },
	{ key = "lily", name = "Moon lily", theme = "darnassus" },
	{ key = "stag", name = "White stag", theme = "darnassus" },
	{ key = "portal", name = "Portal", theme = "darnassus" },
	{ key = "ping", name = "Map ping" },
	{ key = "level", name = "Level up" },
	{ key = "seal", name = "Wax seal", theme = "adventurer" },
}

------------------------------------------------------------------------------------------------------------------------
-- Which one is on
------------------------------------------------------------------------------------------------------------------------
-- Whether the module in use has an entry of these lists.
function Q.HasEffect(list, effect)
	if Q.Look() then
		return not effect.theme or effect.theme == Q.ThemeKey()
	end
	return list == Q.FOCUS_EFFECTS or Q.ThemeKey() == "framed"
end

-- The entry with this key, or nil: none, one this version doesn't know, or one the module hasn't got.
local function Find(list, key)
	for _, effect in ipairs(list) do
		if effect.key == key then
			return Q.HasEffect(list, effect) and effect or nil
		end
	end
end

-- The effect on the list, how strong it is, and whether it is in front of the words; nil for none.
function Q.Effect()
	local effect = Find(Q.EFFECTS, Q.Get("effect"))
	if not effect then
		return nil
	end
	return effect, Q.Get("effectStrength"), effect.front and Q.Get("effectPlace") == "front" or false
end

-- Whether the effect with this key plays with the zone's map.
function Q.NeedsMaps(key)
	local effect = Find(Q.EFFECTS, key) or Find(Q.FOCUS_EFFECTS, key)
	return effect ~= nil and effect.maps == true
end

-- What plays on a quest you focus; nil for none, and while the map it plays with is off.
function Q.FocusEffect()
	local effect = Find(Q.FOCUS_EFFECTS, Q.Get("focusEffect"))
	return effect and not (effect.maps and Q.MapStrength("questMap") <= 0) and effect or nil
end
