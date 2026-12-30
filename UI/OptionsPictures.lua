-- Clean Quest Tracker: the small pictures to choose from in the settings window, and what stands beside a colour there. Each is drawn by the tracker's own code, so it shows what the
-- tracker will: a small tracker, a piece of one with an effect on it, or only the part itself.
--
-- O.PICTURES has one for each kind of picture (`picture` in OptionsPages.lua): draw(tile, choice, width, height) draws on tile.face, once. It can
-- leave a tile.paint(), which draws again what follows the settings, and a tile.art with a Hover(on), for what moves under the mouse.

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local CreateFrame = O.CreateFrame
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
		small:Paint(look(choice), small.more)
	end
	return small
end

function PICTURES.background(tile, choice, width, height)
	if choice == "none" then
		O.Scene(tile.face, 0.33, 0.59, 0.62, 0.814) -- the game's world: ferns beside the path
		return
	end
	At(F.BackgroundSample(tile.face, width, height), tile.face, 0, 0):ShowStyle(choice)
end

-- An effect is a piece of a whole tracker with it on: { x, y, width } of its list, in the tracker's own units. Those on a quest you click
-- are all as wide, so its words are as large in every picture.
local PIECES = {
	compass = { 140, 205, 173 }, gryphon = { 110, 50, 203 }, spyglass = { 113, 28, 200 },
	undiscovered = { 110, 30, 200 }, windmill = { 113, 160, 200 }, kite = { 165, 60, 148 }, kodo = { 130, 290, 183 },
	grass = { 140, 294, 172 }, pipe = { 120, 105, 190 }, thunder = { 10, 30, 180 },
	coin = { 0, 20, 150 }, ink = { 0, 20, 150 }, written = { 0, 20, 150 }, pin = { 156, 20, 150 }, wolf = { 156, 20, 150 },
	lightning = { 0, 4, 150 }, feather = { 102, 8, 150 }, sun = { 0, 20, 150 }, ping = { 0, 20, 150 },
	level = { 0, 20, 150 }, seal = { 88, 16, 150 },
	wisp = { 126, 166, 144 }, pond = { 61, 257, 252 }, butterflies = { 185, 15, 110 }, boughs = { 120, 6, 190 }, nightsaber = { 128, 284, 182 },
	wispfall = { 0, 20, 150 }, star = { 0, 4, 150 }, lily = { 0, 20, 150 }, stag = { 130, 20, 150 }, portal = { 0, 20, 150 },
}
local NO_PIECE = { effect = { 151, 26, 161 }, focusEffect = { 0, 20, 150 } }
local LIST_X, LIST_Y = 5, 32 -- where the list of that tracker starts, from its own top left
local BARE = { { "zone", 28, here = true, count = 4, bare = true } } -- no quests over an effect on the list, so it can be seen
local FOCUSED = { { "zone", 28, here = true, bare = true }, { "quest", 969, 57, rate = 2, focused = true }, { "goal", 12334, 1, 4 } }

-- Where one shows on the window's own tracker, to be clicked there: { x, y, width, height } from the list's top left, or with a `y` below 0
-- from its foot. Those that wander have the part they are mostly on.
local PLACES = {
	compass = { 152, -165, 165, 165 }, gryphon = { 90, 55, 226, 110 }, spyglass = { 195, 56, 105, 95 },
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
			local border = Q.Get("border") and (key == "effect" or not Q.Get("backdrop")) or false -- these are the middle of a tracker
			local values = { border = border, effect = key == "effect" and choice or "none", effectStrength = 1, effectPlace = "behind",
				focusEffect = key == "focusEffect" and choice or "none" }
			if Q.NeedsMaps(choice) then -- as it is once it has what it waits for
				values.showQuestMap, values.questMap = true, Q.Own("questMap")
				if Q.ThemeKey() == "framed" then -- there is no map over one of Framed's pictures
					values.backdrop, values.background, values.opacity = true, "plain", Q.Own("opacity")
				end
			end
			return O.UsualLook(values)
		end, key == "effect" and BARE or FOCUSED, -(piece[1] + LIST_X) * scale, -(piece[2] + LIST_Y) * scale, 326 * scale, 416 * scale)
		small.shows = key
		if key == "effect" then
			tile.art = small
		end
	end
end
PICTURES.effect, PICTURES.focusEffect = Effect("effect"), Effect("focusEffect")

-- That border round the picture, on the background in use.
function PICTURES.border(tile, choice, width, height)
	local owner = CreateFrame("Frame", nil, tile.face)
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
		for key, value in pairs({ backdrop = true, background = background, pictureOpacity = 1, opacity = 1,
			borderWeight = 2.5, cornerSize = 10 }) do
			trying[key] = value
		end
		Q.WithLook(Q.Resolve(Q.ThemeKey(), trying), function()
			backdrop:Read(1)
			local edge = choice == "none" and 0 or 3
			backdrop:Layout(edge, edge, width - 2 * edge, height - 2 * edge)
		end)
	end
end

-- The title bar alone, as a minimised tracker has it, with no buttons on it.
local FOLDED = { { "head", folded = true } }
function PICTURES.title(tile, choice, width, height)
	Small(tile, choice, 1, 3, function()
		return O.UsualLook({ titlePicture = choice })
	end, FOLDED, 0, 0, width, height)
end

-- What Original's title can stand on, with its word and the button at its right, on the ground of a dark place in the world.
local PLACE = { from = { 0.19, 0.17, 0.11 }, to = { 0.115, 0.105, 0.07 }, side = 12, tall = 26 }
function PICTURES.titleStyle(tile, choice, width, height)
	local face = tile.face
	local ground = Solid(face, "BACKGROUND", C.white, 1, -8)
	ground:SetAllPoints()
	local from, to = PLACE.from, PLACE.to
	Q.Paint.Gradient(ground, "VERTICAL", to[1], to[2], to[3], 1, from[1], from[2], from[3], 1)
	local bar = At(CreateFrame("Frame", nil, face), face, PLACE.side, (height - PLACE.tall) / 2, width - 2 * PLACE.side, PLACE.tall)
	local style
	for _, one in ipairs(F.TITLE_STYLES) do
		style = one.key == choice and one or style
	end
	local plate = F.NewTitlePlate(face, bar)
	local word = D.TrackerText(face, "GameFontHighlight", 14, 1, C.gold)
	word:SetPoint("CENTER", bar)
	word:SetText(Q.Text("TRACKER_HEADER_QUESTS", Q.Text("QUESTS_LABEL", "Quests")))
	local minus = face:CreateTexture(nil, "ARTWORK")
	minus:SetSize(F.TITLE_ART_SIZE, F.TITLE_ART_SIZE)
	minus:SetPoint("CENTER", bar, "RIGHT", -10 - (style.inset or 0), 0)
	function tile.paint()
		plate:Paint(style, F.TitleColor(style))
		F.DrawTitleIcon(minus, "minus")
		local color = Q.Color("colorHead")
		Q.Font(word, 14, Q.TextEdge("titleEdge"))
		word:SetTextColor(color.r, color.g, color.b)
	end
end

-- Framed's: the title with its line, open over an empty list (minimised it has none), and what the one in use can be made of.
local OPEN = { { "head" } }
function PICTURES.framedTitle(tile, choice, width, height)
	local small
	small = Small(tile, choice, 1, 3, function()
		local look = O.UsualLook({ framedTitle = choice })
		Q.WithLook(look, function() -- a frame that starts lower: here all of them fill their picture
			local above = F.ReadShape({}).drop
			At(small.window, tile.face, 0, -above, width, height + above)
			small.room = height + above
		end)
		return look
	end, OPEN, 0, 0, width, height)
end
function PICTURES.framedFill(tile, choice, width, height)
	Small(tile, choice, 1, 3, function()
		return O.UsualLook({ framedFill = choice })
	end, FOLDED, 0, 0, width, height)
end

-- The middle of a tracker: a zone with two quests, and the closed one after it. Its title and its border are past the picture's edge.
local ZONES = { { "zone", 28, here = true, count = 2 }, { "quest", 5537, 57, rate = 2 }, { "quest", 97986, 57, rate = 2, complete = true },
	{ "zone", 139, closed = true, count = 2 } }
local ZONES_UP, ZONES_DOWN = 30, 8
function PICTURES.zoneStyle(tile, choice, width, height)
	local small
	small = Small(tile, choice, 1, -5, function()
		At(small.window, tile.face, 0, -ZONES_UP, width, height + ZONES_UP + ZONES_DOWN)
		small.room = height + ZONES_UP + ZONES_DOWN
		return O.UsualLook({ zoneStyle = choice, border = false, showHeadMap = false, showQuestMap = false })
	end, ZONES, 0, 0, width, height)
end

-- The right of a tracker, with its scroll bar: that goes down and up again under the mouse.
function PICTURES.scrollBar(tile, choice, width, height)
	local small
	small = Small(tile, choice, 1, -2, function()
		At(small.window, tile.face, 0, -ZONES_UP, width, height + ZONES_UP + ZONES_DOWN)
		small.room = height + ZONES_UP + ZONES_DOWN
		return O.UsualLook({ scrollBar = choice, border = false, showHeadMap = false, showQuestMap = false })
	end, ZONES, 0, 0, width, height)
	small.more = { scroll = true }
	tile.art = { Hover = function(_, on)
		if on then
			small.bar:Play()
		end
	end }
end

-- A zone and a quest of it with its map: behind its name ("headMap"), behind the quest ("questMap"), or "both". As strong as that is set, also while
-- it is switched off or waits: it is what a click gives.
local MAPPED = { { "zone", 28, here = true, count = 1 }, { "quest", 5537, 57, rate = 2 }, { "goal", 14619, 9, 15 } }
local MAPS_DOWN = 20
function PICTURES.zoneMap(tile, choice, width, height, scale)
	local small
	small = Small(tile, choice, scale, -5, function()
		local up = (F.ThemeArt() and 27 or 26) * scale -- its title is over the picture's edge
		At(small.window, tile.face, 0, -up, width, height + up + MAPS_DOWN)
		small.room = (height + up + MAPS_DOWN) / scale
		-- With no background a border is what gives headings their bands (F.ThemeArt); else it only takes room.
		return O.UsualLook({ border = not Q.Get("backdrop") and Q.Get("border"), showHeadMap = choice ~= "questMap", showQuestMap = choice ~= "headMap" })
	end, MAPPED, 0, 0, width, height)
end

-- Quests of the list, in look(choice), the first of them `top` units from the picture's top edge: the title and the zone's heading are over it.
-- How far down the list a quest stands goes by the module, so it is put there once it is drawn. `scale`: at another size than the tracker's.
local OVER = 90 -- more than there is over a quest in any of them
local function Quests(tile, choice, lines, top, margin, width, height, look, scale)
	scale = scale or 1
	local small
	small = Small(tile, choice, scale, margin, function()
		At(small.window, tile.face, 0, 0, width, height + OVER * scale)
		small.room = height / scale + OVER
		local values = look and look(choice) or {}
		values.border, values.zoneStyle, values.showHeadMap, values.showQuestMap = false, "flat", false, false
		return O.UsualLook(values)
	end, lines, 0, 0, width, height)
	local Draw = tile.paint
	function tile.paint()
		Draw()
		small.window:SetPoint("TOPLEFT", 0, T.SnapToPixels(tile.face, (small.lines[2].y - top) * scale, true))
	end
	return small
end
local ZONE = { "zone", 28, here = true, count = 2 }

-- How a quest lights up: two of them, with the game's own mouse pointer on the second.
local HOVERED = { ZONE, { "quest", 5537, 57, rate = 2 }, { "quest", 211, 60, rate = 3, letter = "+", pointed = true }, { "goal", 17114, 0, 1, pointed = true } }
function PICTURES.questHover(tile, choice, width, height)
	Quests(tile, choice, HOVERED, 6, 0, width, height).more = { hover = choice }
	local over = CreateFrame("Frame", nil, tile.face)
	over:SetAllPoints()
	over:SetFrameLevel(tile:GetFrameLevel() + 40) -- over the small tracker
	local pointer = At(over:CreateTexture(nil, "OVERLAY"), over, 226, 28, 26, 26)
	pointer:SetTexture("Interface\\CURSOR\\Point")
end

-- An untracked quest with its marker, on a tracker that lists those.
local LOOSE = { ZONE, { "quest", 211, 60, rate = 3, untracked = true, letter = "+" } }
function PICTURES.marker(tile, choice, width, height)
	local small = Quests(tile, choice, LOOSE, 8, -5, width, height, function()
		return O.Values(O.SETTINGS.untrackedMarker, choice)
	end)
	local other = Q.CopyValue(small.other)
	other.showUntracked = true
	small.other = other
end

-- The line over the quests from other zones, with one of the zone's own over it and one of them under it.
local ALSO = { { "zone", 28, here = true, unseen = true }, { "quest", 97986, 57, rate = 2, complete = true }, { "also" }, { "quest", 6028, 52, rate = 1, complete = true, visitor = true } }
function PICTURES.alsoHere(tile, choice, width, height, scale)
	Quests(tile, choice, ALSO, 15, -5, width, height, nil, scale)
end

-- Icons stand on a plain dark ground, with nothing else to look at.
local GROUND = { 0.03, 0.045, 0.085 }

-- The title bar's icons, a little larger than there, in the module's colours.
local SIGNS = { "pin", "expand", "search", "focus", "cog", "lock" }
function PICTURES.titleIcons(tile, choice)
	Solid(tile.face, "BACKGROUND", GROUND):SetAllPoints()
	local icons, drawn = {}, nil
	for spot, sign in ipairs(SIGNS) do
		local icon = tile.face:CreateTexture(nil, "ARTWORK")
		icon:SetSize(28, 28)
		icon:SetPoint("CENTER", (spot - (#SIGNS + 1) / 2) * 30, 0)
		icons[sign] = icon
	end
	function tile.paint()
		local theme = Q.ThemeKey()
		if theme == drawn then
			return
		end
		drawn = theme
		Q.WithLook(Q.Resolve(theme, { titleIcons = choice }), function()
			for sign, icon in pairs(icons) do
				F.DrawTitleIcon(icon, sign)
			end
		end)
	end
end

-- A quest icon: still to do, ready to hand in, and the quest you clicked.
local STATES = { {}, { complete = true }, { focused = true } }
function PICTURES.icon(tile, choice, width)
	local step = math.min(46, width * 0.31)
	Solid(tile.face, "BACKGROUND", GROUND):SetAllPoints()
	for spot, state in ipairs(STATES) do
		local slot = CreateFrame("Frame", nil, tile.face)
		slot:SetSize(26, 26)
		slot:SetPoint("CENTER", (spot - 2) * step, 0)
		local icon = T.NewPoiArt(slot)
		icon:Draw(choice, state, 26)
		icon:Show()
	end
end

local BADGE = 29 -- how tall it is there, larger than on the tracker: its shape is what there is to see
function PICTURES.badge(tile, choice)
	Solid(tile.face, "BACKGROUND", C.black, 0.35):SetAllPoints()
	local badge = Q.Party.CreatePreview(tile.face)
	badge:SetPoint("CENTER")
	function tile.paint()
		badge:SetScale(BADGE / Q.Party.BadgeHeight())
		badge:ShowStyle(choice)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- What a colour is for, beside it: a few words, a bar or an icon of the tracker in its own colours, on the module's own ground
------------------------------------------------------------------------------------------------------------------------
local LEFT, SIZE = 12, 14 -- where it starts, and how large the words are

-- For a colour of words: say() returns them, with their colours in them where they have several.
local function Coloured(color, words)
	return T.Hex(color) .. words .. "|r"
end
local EDGES = { colorHead = "titleEdge", colorZone = "zoneEdge", colorCount = "zoneEdge" }
local WORDS = {
	colorHead = function()
		return Q.Text("TRACKER_HEADER_QUESTS", Q.Text("QUESTS_LABEL", "Quests"))
	end,
	colorZone = function()
		return Q.ZoneLabel("zone:618")
	end,
	colorCount = function()
		return "3"
	end,
	colorTitle = function()
		if not Q.Get("difficulty") then
			return "[57] " .. D.PreviewQuest(5537)
		end
		local words = {}
		for rate, level in pairs({ [3] = "[60]", [2] = "[57]", [1] = "[52]", [0] = "[41]" }) do
			words[4 - rate] = Coloured(D.DifficultyColor(rate), level)
		end
		return table.concat(words, "  ")
	end,
	colorObjective = function()
		return "- 14/20 " .. D.PreviewItem(14047)
	end,
	colorDone = function()
		return "[57] " .. D.PreviewQuest(97986)
	end,
	colorSearch = function()
		local first, rest = D.Split(D.PreviewItem(14619), 4)
		return Coloured(Q.Color("colorSearch"), first) .. Coloured(Q.Color("colorObjective"), rest)
	end,
}

-- Text shadow: only the words, on a ground a dark edge shows on.
local PALE = { 0.235, 0.222, 0.2 }
for id, size in pairs({ colorHead = 17, colorZone = 17, colorTitle = 15 }) do
	local quest = id == "colorTitle"
	PICTURES[id] = function(tile, choice)
		Solid(tile.face, "BACKGROUND", PALE):SetAllPoints()
		local text = D.TrackerText(tile.face, "GameFontHighlight", size)
		text:SetPoint("CENTER")
		function tile.paint()
			Q.Font(text, size, Q.WithLook({ textEdge = choice }, Q.TextEdge))
			local color = quest and Q.Get("difficulty") and D.DifficultyColor(2) or Q.Color(id)
			text:SetText(quest and "[57] " .. D.PreviewQuest(5537) or WORDS[id]())
			text:SetTextColor(color.r, color.g, color.b)
		end
	end
end

-- The others draw on `frame`, and return what draws that again.
local THINGS = {
	colorBar = function(frame, width)
		local bar = At(Q.NewProgressBar(frame), frame, LEFT, 14, width - 2 * LEFT, 4)
		return function()
			bar:SetSize(width - 2 * LEFT, 4)
			bar.sample = Q.Resolve(Q.ThemeKey())
			Q.SetBarProgress(bar, "sample", 3, 5, false)
		end
	end,
	colorUntracked = function(frame)
		local slot = CreateFrame("Frame", nil, frame)
		slot:SetSize(20, 20)
		slot:SetPoint("LEFT", LEFT, 0)
		local icon = T.NewPoiArt(slot)
		local row = CreateFrame("Frame", nil, frame)
		row:SetSize(40, 16)
		row:SetPoint("LEFT", LEFT + 26, 0)
		return function()
			icon:Draw(T.PoiStyle(), { untracked = true }, 20)
			icon:Show()
			local style = T.MarkerStyle()
			T.PlaceMarker(row, style and style ~= "dim" and 0 or nil, style)
			if row.qcMarker then -- it ends where its row does: as wide as itself, or it would lie over the icon
				row:SetWidth(row.qcMarker:GetWidth())
			end
		end
	end,
	colorBadge = function(frame)
		local badge = Q.Party.CreatePreview(frame)
		badge:SetPoint("LEFT", LEFT, 0)
		return function()
			badge:ShowStyle(Q.Get("badgeStyle") or Q.defaults.badgeStyle)
		end
	end,
}

-- For the colour setting `spec`: a frame for the caller to place, with a Paint() that draws it as the settings are now. `on`: the colour it lies on.
function O.ColorSample(parent, spec, width, height, on)
	local shows = CreateFrame("Frame", nil, parent)
	shows:SetSize(width, height)
	local ground = At(F.BackgroundSample(shows, width, height), shows, 0, 0)
	local front = CreateFrame("Frame", nil, shows) -- over the ground
	front:SetAllPoints()
	front:SetFrameLevel(shows:GetFrameLevel() + 12)
	shows.Ground = D.RoundOff(front, 4, on)
	D.Ring(front, 4, 1):Color(C.black)
	local text, Draw
	if WORDS[spec.id] then
		text = D.TrackerText(front, "GameFontHighlight", SIZE)
		text:SetPoint("LEFT", LEFT, 0)
		text:SetWidth(width - 2 * LEFT)
		text:SetWordWrap(false)
	else
		Draw = THINGS[spec.id](front, width)
	end
	function shows:Paint()
		ground:ShowStyle(Q.Get("backdrop") and Q.Background().key or "plain")
		if text then
			local color = Q.Color(spec.id == "colorSearch" and "colorObjective" or spec.id)
			Q.Font(text, SIZE, Q.TextEdge(EDGES[spec.id]))
			text:SetText(WORDS[spec.id]())
			text:SetTextColor(color.r, color.g, color.b, 1)
		else
			Draw()
		end
	end
	return shows
end
