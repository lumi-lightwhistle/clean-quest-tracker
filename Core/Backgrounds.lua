-- Clean Quest Tracker: what the Background can show, and which one is on. Plain dark is the panel the add-on always had, and Charcoal is plain
-- too. Each theme has one of its own besides: a dark ground with a light under the title. What was picked and why: docs/decisions/themes.md.
-- Something that moves is a background effect (Effects.lua), never one of these.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- The list, in the order the settings show it. A background has:
--   key, name     as saved, and as shown under its picture
--   top, bottom   the panel's colour at its top and its bottom; Plain dark's is in UI\FrameBorder.lua
--   theme         the theme it was made for: no other has it
--   light         the picture of the light under its title, which stands still (UI\FrameSky.lua). A plain one has none
------------------------------------------------------------------------------------------------------------------------
local function RGB(r, g, b)
	return { r / 255, g / 255, b / 255 }
end

local CHARCOAL = RGB(24, 24, 26)

Q.BACKGROUNDS = {
	{ key = "lamplight", name = "Adventurer", theme = "adventurer", top = RGB(26, 19, 12), bottom = RGB(11, 9, 7), light = "ThemeLightA" },
	{ key = "plains", name = "Thunder Bluff", theme = "thunder", top = RGB(18, 18, 20), bottom = RGB(9, 9, 11), light = "ThemeLightT" },
	{ key = "grove", name = "Darnassus", theme = "darnassus", top = RGB(18, 18, 20), bottom = RGB(9, 9, 11), light = "ThemeLightD" },
	-- Plain: one flat colour, with Plain dark's Opacity
	{ key = "plain", name = "Plain dark" },
	{ key = "charcoal", name = "Charcoal", top = CHARCOAL, bottom = CHARCOAL },
}

local BY_KEY = {}
for _, background in ipairs(Q.BACKGROUNDS) do
	BY_KEY[background.key] = background
end

------------------------------------------------------------------------------------------------------------------------
-- Which one is on, and its settings
------------------------------------------------------------------------------------------------------------------------
-- A background's entry in Q.BACKGROUNDS. One this version doesn't know shows as Plain dark.
function Q.FindBackground(key)
	return BY_KEY[key or ""] or BY_KEY.plain
end

-- The chosen one's. A theme's own shows in no other: there it is Plain dark.
function Q.Background()
	local background = Q.FindBackground(Q.Get("background"))
	if background.theme and background.theme ~= Q.ThemeKey() then
		return BY_KEY.plain
	end
	return background
end

-- Those to choose from with `theme` on: its own first, if it has one, and the plain ones.
function Q.BackgroundsOf(theme)
	local list = {}
	for _, background in ipairs(Q.BACKGROUNDS) do
		if not background.theme or background.theme == theme then
			list[#list + 1] = background
		end
	end
	return list
end

-- The setting for how dark the Background is with `background`, or the one that is on: kept apart for the plain ones and for
-- the themes' own, which need more of it.
function Q.OpacityKey(background)
	return (background or Q.Background()).light and "pictureOpacity" or "opacity"
end
