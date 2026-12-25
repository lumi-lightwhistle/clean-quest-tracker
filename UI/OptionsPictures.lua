-- Clean Quest Tracker: the small pictures to choose from in the settings window. Each is drawn by the tracker's own code, so it shows what the
-- tracker will: a small tracker, a piece of one with an effect on it, or only the part itself.
--
-- O.PICTURES has one for each kind of picture (`picture` in OptionsPages.lua): draw(tile, choice, width, height) draws on tile.face, once. It can
-- leave a tile.paint(), which draws again what follows the settings, and a tile.art with a Hover(on), for what moves under the mouse.

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local D = O.Draw
local C, At, Solid = D.C, D.At, D.Solid

local PICTURES = {}
O.PICTURES = PICTURES

-- A small tracker, `scale` times its size, in look(choice), on the part of the tile that starts at `x`, `y` and is `width` by `height`.
local function Small(tile, choice, scale, margin, look, lines, x, y, width, height)
	local view = At(CreateFrame("Frame", nil, tile.face), tile.face, x, y, width, height)
	local small = O.NewSample(view, lines, scale, margin)
	small.stale = true
	function tile.paint()
		small:Paint(look(choice))
	end
	return small
end

function PICTURES.theme(tile, choice, width, height)
	Small(tile, choice, 0.65, 13, Q.Resolve, O.SHORT, 0, 0, width, height)
end

function PICTURES.background(tile, choice, width, height)
	if choice == "none" then
		O.Scene(tile.face, 0.33, 0.59, 0.6, 0.835) -- the game's world: ferns beside the path
		return
	end
	tile.art = At(F.BackgroundSample(tile.face, width, height), tile.face, 0, 0)
	tile.art:ShowStyle(choice)
end

-- An effect is a piece of a whole tracker with it on: { x, y, width } of its list, in the tracker's own units. Those on a quest you click
-- are all as wide, so its words are as large in every picture.
local PIECES = {
	coast = { 95, 70, 215 }, compass = { 140, 205, 173 }, gryphon = { 110, 50, 203 }, spyglass = { 113, 28, 200 },
	undiscovered = { 110, 30, 200 }, windmill = { 113, 160, 200 }, kite = { 165, 60, 148 }, kodo = { 130, 290, 183 },
	grass = { 140, 294, 172 }, pipe = { 120, 105, 190 }, thunder = { 10, 30, 180 },
	coin = { 0, 20, 150 }, ink = { 0, 20, 150 }, written = { 0, 20, 150 }, pin = { 156, 20, 150 }, wolf = { 156, 20, 150 },
	lightning = { 0, 4, 150 }, feather = { 102, 8, 150 }, sun = { 0, 20, 150 }, ping = { 0, 20, 150 },
	level = { 0, 20, 150 }, seal = { 88, 16, 150 },
	wisp = { 126, 166, 144 }, pond = { 61, 257, 252 }, butterflies = { 185, 15, 110 }, boughs = { 120, 6, 190 }, nightsaber = { 128, 284, 182 },
	wispfall = { 0, 20, 150 }, star = { 0, 4, 150 }, lily = { 0, 20, 150 }, stag = { 66, 4, 150 }, portal = { 0, 20, 150 },
}
local NO_PIECE = { effect = { 151, 26, 161 }, focusEffect = { 0, 20, 150 } }
local LIST_X, LIST_Y = 5, 32 -- where the list of that tracker starts, from its own top left
local BARE = { { "zone", 28, here = true, count = 4 } } -- no quests over an effect on the list, so it can be seen
local FOCUSED = { { "zone", 28, here = true }, { "quest", 969, 57, rate = 2, focused = true }, { "goal", 12334, 1, 4 } }

-- Where one shows on the window's own tracker, to be clicked there: { x, y, width, height } from the list's top left, or with a `y` below 0
-- from its foot. Those that wander have the part they are mostly on.
local PLACES = {
	coast = { 108, 37, 208, 300 }, compass = { 152, -165, 165, 165 }, gryphon = { 90, 55, 226, 110 }, spyglass = { 195, 56, 105, 95 },
	undiscovered = { 188, 57, 130, 68 }, windmill = { 190, 130, 126, 215 }, kite = { 202, 84, 102, 236 }, kodo = { 12, -36, 300, 36 },
	grass = { 20, -50, 286, 50 }, pipe = { 208, 112, 66, 214 }, thunder = { 98, 27, 204, 70 },
	wisp = { 178, 86, 138, 260 }, pond = { 20, -110, 296, 110 }, butterflies = { 190, 96, 110, 245 }, boughs = { 153, 28, 164, 108 },
	nightsaber = { 169, 59, 147, 260 },
}
function O.PlaceOf(effect, tall)
	local place = PLACES[effect]
	if place then
		return place[1], place[2] + (place[2] < 0 and tall or 0), place[3], place[4]
	end
	return 0, 0, 0, 0
end

local function Effect(key)
	return function(tile, choice, width)
		local piece = PIECES[choice] or NO_PIECE[key]
		local scale = width / piece[3]
		local small = Small(tile, choice, scale, 4, function()
			return Q.Resolve(Q.ThemeKey(), { effect = key == "effect" and choice or "none", effectStrength = 1, effectPlace = "behind",
				focusEffect = key == "focusEffect" and choice or "none" })
		end, key == "effect" and BARE or FOCUSED, -(piece[1] + LIST_X) * scale, -(piece[2] + LIST_Y) * scale, 326 * scale, 416 * scale)
		small.shows = key
		small.lines[1].list:SetAlpha(0) -- only the heading's band
		if key == "effect" then
			tile.art = small
		end
	end
end
PICTURES.effect, PICTURES.focusEffect = Effect("effect"), Effect("focusEffect")

-- A small panel with that border, on the background in use.
function PICTURES.border(tile, choice, width, height)
	O.World(tile.face)
	local owner = CreateFrame("Frame", nil, tile.face) -- over the world
	owner:SetAllPoints()
	local backdrop, drawn = F.NewBackdrop(owner), nil
	function tile.paint()
		local background = Q.Get("backdrop") and Q.Background().key or "plain"
		local now = Q.ThemeKey() .. background
		if now == drawn then
			return
		end
		drawn = now
		local trying = O.Values(O.SETTINGS.borderFinish, choice)
		for key, value in pairs({ backdrop = true, background = background, backgroundStrength = 1, pictureOpacity = 1, opacity = 1,
			borderWeight = 2.5, cornerSize = 10 }) do
			trying[key] = value
		end
		Q.WithLook(Q.Resolve(Q.ThemeKey(), trying), function()
			backdrop:Read(1)
			backdrop:Layout(14, 14, width - 28, height - 28)
		end)
	end
end

-- The top of a small tracker: its bar and a zone's.
local BAND = { { "head" }, { "zone", 618, here = true, count = 1 } }
function PICTURES.title(tile, choice, width)
	Small(tile, choice, 0.62, 4, function()
		return Q.Resolve(Q.ThemeKey(), { titlePicture = choice, cornerSize = 0 }) -- round ones would leave specks in the picture's corners
	end, BAND, -4, -5, width + 8, 96)
end

-- A quest icon: still to do, ready to hand in, and the quest you clicked.
local STATES = { {}, { complete = true }, { focused = true } }
function PICTURES.icon(tile, choice, width)
	local step = math.min(46, width * 0.31)
	Solid(tile.face, "BACKGROUND", { 0.03, 0.045, 0.085 }):SetAllPoints()
	for spot, state in ipairs(STATES) do
		local slot = CreateFrame("Frame", nil, tile.face)
		slot:SetSize(26, 26)
		slot:SetPoint("CENTER", (spot - 2) * step, 0)
		local icon = T.NewPoiArt(slot)
		icon:Draw(choice, state, 26)
		icon:Show()
	end
end

function PICTURES.badge(tile, choice)
	Solid(tile.face, "BACKGROUND", C.black, 0.35):SetAllPoints()
	local badge = Q.Party.CreatePreview(tile.face)
	badge:SetPoint("CENTER")
	function tile.paint()
		badge:ShowStyle(choice)
	end
end
