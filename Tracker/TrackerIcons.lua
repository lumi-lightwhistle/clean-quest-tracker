-- Clean Quest Tracker: the quest icon's styles and the blue icon that untracked quests wear in
-- every style.

local _, Q = ...
local T = Q.Tracker

------------------------------------------------------------------------------------------------------------------------
-- Styles (saved keys in brackets). The game's own (game) is Blizzard's. Clean (button) and Glyph only
-- (glyph) are our own art (Media\PoiIcons and PoiMarks, drawn from exact shapes by tools/poi_icons.py): the game's look, in the same
-- 32-unit square as its art, but with every piece centred exactly (the game's own dots sit a little high). A theme
-- brings its own: Clean's gold dots and "?", always as big and as bright, in something that belongs to the theme and
-- opens round the quest you focus (HOUSED). Adventurer's is the Compass (compass), Thunder Bluff's the Floating stones (stones),
-- and Darnassus's the Moon and wisp (wispmoon).
-- Untracked quests use the same art, desaturated and tinted with the Untracked quests colour, so their icon is the
-- style's icon in blue (Clean's centre stays black), and one you focus has its style's focused look in blue, glow included.
-- Only what lights up in a theme's own icon (the gold light, the one under the stones, the wisp) keeps its colours there (LIGHTS).
------------------------------------------------------------------------------------------------------------------------
-- In the order the settings window shows them; one with a `theme` is only there while that is on.
T.POI_STYLES = {
	{ key = "game", name = "Blizzard's" },
	{ key = "button", name = "Clean" },
	{ key = "glyph", name = "Glyph only" },
	{ key = "compass", name = "Compass", theme = "adventurer" },
	{ key = "stones", name = "Floating stones", theme = "thunder" },
	{ key = "wispmoon", name = "Moon and wisp", theme = "darnassus" },
}

-- The saved style, checked against the list. One that isn't there gives way to the theme's own (Blizzard's in the plain tracker).
function T.PoiStyle()
	local key = Q.Get("poiStyle")
	for _, style in ipairs(T.POI_STYLES) do
		if style.key == key and (not style.theme or style.theme == Q.ThemeKey()) then
			return key
		end
	end
	return Q.Own("poiStyle")
end

-- The game's own art, as the quest icon template uses it (atlas names read from the template in game, 2026-12-03).
-- Each is 32x32 (64x64 for the outer glow).
local ATLAS = {
	disc = "UI-QuestPoi-QuestNumber",
	discFocused = "UI-QuestPoi-QuestNumber-SuperTracked",
	dots = "Quest-In-Progress-Icon-yellow",
	dotsFocused = "Quest-In-Progress-Icon-Brown", -- dark dots, for a lit (cream) icon
	turnIn = "UI-QuestIcon-TurnIn-Normal", -- the "?"
	glow = "UI-QuestPoi-OuterGlow", -- behind the focused icon
	hover = "UI-QuestPoi-InnerGlow", -- the template's own highlight
}
-- Measured on the template: the button is 20 units (its visible ring), the disc and glyph art 32, the glow 64.
local ART_SCALE, GLOW_SCALE = 1.6, 3.2

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"
-- Our art: four 64x64 cells, each the same square as the game's 32-unit art and centred like it (tools/poi_icons.py).
local ICONS = MEDIA .. "PoiIcons"
-- Glyph only has no ring round its marks, so draws them larger (about the game's own size).
local GLYPH_ONLY_SCALE = 1.25
-- The marks with something round them have cells of their own, in the same order: bigger, to be read at a glance. A theme's own icon shows
-- them as wide as what is round them (Housed), and Clean, which leaves less room, a little smaller.
local MARKS = MEDIA .. "PoiMarks"
local CLEAN_MARKS_SCALE = 1.11
local CELLS = { ring = 0, dots = 1, dotsFocused = 2, turnIn = 3 }
-- A theme's own: file is what is round the dots and the "?" (four cells: in progress, focused, ready, both; under them the same for an
-- untracked quest, to be coloured; then both rows once more, as it looks under the mouse: part of the way to focused), and light the
-- soft one behind the icon under the mouse. `reach` is how far a focused one goes from its centre, up or down, and `rest` how far any
-- other does, under the mouse too, in texels of its picture (64 across): a style that goes further than the game's own icon says so here,
-- and the list has to have the room for it (ROOM, below).
local HOUSED = {
	compass = { file = MEDIA .. "PoiCompass", light = { 1, 0.82, 0.56 }, reach = 29.6, rest = 24.8 },
	stones = { file = MEDIA .. "PoiStones", light = { 0.80, 0.93, 0.87 }, reach = 29.2, rest = 25.2 },
	wispmoon = { file = MEDIA .. "PoiWispMoon", light = { 0.64, 1, 0.95 }, reach = 28.8, rest = 24 },
}
-- What lights up in each of them, on its own (focused, and in the row below under the mouse): over the blue of an untracked quest's, in
-- the colours it has on any other.
local LIGHTS, LIGHT_CELLS = MEDIA .. "PoiLights", { compass = 0, stones = 1, wispmoon = 2 }
-- The room a theme's list has for its quest icons, in widths of the game's own: from the middle of a title to the next quest, and from one title
-- to the next. The same for all icons there are, the game's too, so that nothing moves when you choose others: no HOUSED one goes further than
-- the first, nor two of them, one focused and one not, further than the second.
local ROOM = { quest = 12.5 / 24, title = 22.5 / 24 }
local OUTLINE_CLEAR = 1 -- units between an icon and the outline of the mouse round it
-- How wide their picture is beside the game's, in the same icon: they then look as big as the game's own. That one is a filled disc with its
-- ring at the very edge; these are dark inside with a dim rim, so what shows of them is as wide, and the picture's edge a unit or two wider.
-- The one number for their size: the room for them, their marks and the light behind them (which ends inside the outline of the mouse) go by it.
local HOUSED_SCALE = 1.1
local HOUSED_TURN_IN = 1.07 -- the "?" is this much larger than the dots beside it would have it: as tall as the game's
local HOUSED_LIGHT = 0.42 -- how strong that light is
local PRESSED_SCALE, PRESSED_SHADE = 0.94, 0.8 -- under the pressed mouse: a little smaller and darker
local POI_RING = 20 -- the game's visible ring, in the button's units, if its width can't be read

-- How wide a theme's own picture is where the game's is `size` wide (the setting's, if not given).
local function Housed(size)
	return (size or T.PoiSize()) * HOUSED_SCALE
end

-- How far the focused quest's icon goes from its centre, in a style that goes further than the game's own; nil in the others. `size` is how
-- wide the icon is drawn, if not as the setting has it.
function T.PoiReach(size)
	local housed = T.PoiShown() and HOUSED[T.PoiStyle()]
	if housed then
		return housed.reach / 64 * Housed(size)
	end
end

-- How far the light behind a focused quest has to go past its top and its bottom to have such an icon inside it. The icon stands on the
-- middle of the title's first line, `middle` below the top of the quest, which is `height` tall.
function T.PoiPast(middle, height, size)
	if not T.PoiReach(size) then
		return 0, 0
	end
	local reach = ROOM.quest * (size or T.PoiSize())
	return math.max(0, reach - middle), math.max(0, reach - (height - middle))
end

-- The same for a quest on the list; and for the outline of the mouse round one that isn't focused (0 in the other styles).
function T.PoiPastBlock(block)
	return T.PoiPast(T.FirstLineHeight(block.HeaderText) / 2, block:GetHeight())
end
function T.PoiOutline(block)
	local housed = T.PoiShown() and HOUSED[T.PoiStyle()]
	if not housed then
		return 0, 0
	end
	local reach, middle = housed.rest / 64 * Housed() + OUTLINE_CLEAR, T.FirstLineHeight(block.HeaderText) / 2
	return math.max(0, reach - middle), math.max(0, reach - (block:GetHeight() - middle))
end

-- The room a theme's list has for its icons, whichever they are: how far apart two quests are at least, whose titles are `line` tall, and the
-- middles of two titles. Which quest is focused changes nothing, so none moves when you focus one. 0 without a theme or icons.
function T.PoiSpace(line, size)
	if not (Q.Look() and T.PoiShown()) then
		return 0, 0
	end
	size = size or T.PoiSize()
	return math.max(0, ROOM.quest * size - line / 2), ROOM.title * size
end

local function RGB(hex)
	return { r = tonumber(hex:sub(1, 2), 16) / 255, g = tonumber(hex:sub(3, 4), 16) / 255, b = tonumber(hex:sub(5, 6), 16) / 255 }
end
-- The focused (lit) centre and the dots on it (their cells are white). Clean's is a soft gold, deeper than the game's cream
-- (ffffc4 to f2dd64), with near-black dots; in Thunder Bluff it is sage with the theme's darkest blue-green.
-- The ring, the "?" and the glow keep the game's colours (docs/decisions/icons.md). An untracked quest's is blue
-- (LitTint), as light as the other: `pale` and `deep`.
local LIT = {
	usual = { top = RGB("f2d67c"), bottom = RGB("d0a038"), dots = RGB("1a1005"), pale = 0.44, deep = 0.7 },
	thunder = { top = RGB("bccb9c"), bottom = RGB("86a67e"), dots = RGB("0a3a3c"), pale = 0.3, deep = 0.62 },
}
local GLYPH_DOTS = RGB("4a2a22") -- Glyph only's have no centre under them: the game's brown, on its glow
-- The focused icon of an untracked quest, worked out from the Untracked quests colour: the centre, from a paler shade to a
-- deeper one, and the very dark dots.
local function LitTint(color, usual)
	local r, g, b = color.r, color.g, color.b
	local function Pale(value)
		return value + (1 - value) * usual.pale
	end
	return {
		top = { r = Pale(r), g = Pale(g), b = Pale(b) },
		bottom = { r = r * usual.deep, g = g * usual.deep, b = b * usual.deep },
		dots = { r = r * 0.14, g = g * 0.14, b = b * 0.26 },
	}
end
local MINIMAP_FILL = { top = RGB("1c1612"), bottom = RGB("050403") } -- the minimap buttons' black centre

-- A top-to-bottom shade.
local function Shade(texture, top, bottom)
	Q.Paint.Gradient(texture, "VERTICAL", bottom.r, bottom.g, bottom.b, 1, top.r, top.g, top.b, 1)
end

-- Shows a piece of the game's art as it is, or (with `tint`) greyed and tinted: the untracked blue.
local function Tint(texture, tint)
	texture:SetDesaturated(tint and true or false)
	if tint then
		texture:SetVertexColor(tint.r, tint.g, tint.b, 1)
	else
		texture:SetVertexColor(1, 1, 1, 1)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Sharpness. A unit is rarely a whole number of screen pixels, and this client doesn't snap textures to the pixel
-- grid, so small art drawn at an in-between size or place comes out soft, with a faint fringe where its edge falls
-- between pixels. Every texture here is sized in whole screen pixels and snapped to the grid as it is drawn (it stays
-- snapped while its row moves), with no texel snapping (that would make it blocky).
------------------------------------------------------------------------------------------------------------------------
local function Crisp(texture)
	if texture.SetSnapToPixelGrid then
		texture:SetSnapToPixelGrid(true)
		texture:SetTexelSnappingBias(0)
	end
end

-- Sizes a square texture to `size` units, rounded to whole screen pixels of its parent.
local function SetSquare(texture, size)
	size = T.SnapToPixels(texture:GetParent(), size, true)
	texture:SetSize(size, size)
	Crisp(texture)
end

local function Atlas(texture, name, size)
	-- Drop any crop left from our own art first (the pool reuses textures across styles): SetAtlas keeps it.
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetAtlas(name)
	SetSquare(texture, size)
end

-- One of our own cells (CELLS), in the same square as the game's art. `share`: that much wider than the square, by as many whole pixels
-- on one side as on the other, or it sits half a pixel off the middle of what is in the square.
local function Cell(texture, cell, size, file, share)
	texture:SetTexture(file or ICONS)
	texture:SetTexCoord(cell / 4, (cell + 1) / 4, 0, 1)
	if share then
		local parent = texture:GetParent()
		size = T.SnapToPixels(parent, size, true)
		size = size + 2 * T.SnapToPixels(parent, size * (share - 1) / 2, true)
	end
	SetSquare(texture, size)
end

-- What a theme's icon has round the marks, as it is now.
local function DrawHousing(art, style, tint)
	local housed, state, size, pressed = art.housed, art.state, art.size, art.pressed
	local base, shade = art.base, pressed and PRESSED_SHADE or 1
	local wide = Housed(size * ART_SCALE) * (pressed and PRESSED_SCALE or 1)
	local cell, row = (state.focused and 1 or 0) + (state.complete and 2 or 0), (tint and 1 or 0) + (art.hovered and 2 or 0)
	base:SetTexture(housed.file)
	base:SetTexCoord(cell / 4, (cell + 1) / 4, row / 4, (row + 1) / 4)
	SetSquare(base, wide)
	base:SetDesaturated(false)
	local r, g, b = 1, 1, 1
	if tint then
		r, g, b = tint.r, tint.g, tint.b
	end
	base:SetVertexColor(r * shade, g * shade, b * shade, 1)
	local lit = tint and (state.focused or art.hovered) or false
	art.shine:SetShown(lit)
	if lit then
		local own, below = LIGHT_CELLS[style], state.focused and 0 or 1
		art.shine:SetTexture(LIGHTS)
		art.shine:SetTexCoord(own / 4, (own + 1) / 4, below / 2, (below + 1) / 2)
		SetSquare(art.shine, wide)
		art.shine:SetVertexColor(shade, shade, shade, 1)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The untracked dot: a ring with a dot in its centre, flat, in one colour, with no dark outline: the Dot marker beside
-- a title.
------------------------------------------------------------------------------------------------------------------------
function T.NewDot(parent, layer, sublevel)
	local dot = parent:CreateTexture(nil, layer, nil, sublevel)
	dot:SetTexture(MEDIA .. "PoiDot")
	Crisp(dot)
	return dot
end

-- Sizes the dot's texture (the dot itself is 7/8 of it: DOT_OUT in tools/poi_icons.py) and colours it.
function T.PaintDot(dot, size, color)
	SetSquare(dot, size)
	dot:SetVertexColor(color.r, color.g, color.b, 1)
end

------------------------------------------------------------------------------------------------------------------------
-- The art: a frame of layered textures, drawn for a style and a state. The tracker lays one over each of its own quest
-- icons; the settings window draws its style cards with the same code, so they show what the tracker draws (the Game
-- card included: it is the game's own art).
------------------------------------------------------------------------------------------------------------------------
local Art = {}

-- `state` holds complete, focused and untracked. `size` is the button's width (its visible ring).
function Art.Draw(art, style, state, size)
	local focused = state.focused
	-- Untracked: every piece in blue, focused or not.
	local tint = state.untracked and Q.Color("colorUntracked") or nil
	local usual = LIT[Q.ThemeKey()] or LIT.usual
	local lit = tint and focused and LitTint(tint, usual) or usual
	local housed = HOUSED[style]
	art.housed, art.style, art.state, art.size = housed, style, state, size

	-- The shape behind the glyph.
	local base, ring = art.base, art.ring
	base:SetShown(style ~= "glyph")
	ring:SetShown(style == "button")
	art.shine:Hide()
	if style == "game" then
		Atlas(base, focused and ATLAS.discFocused or ATLAS.disc, size * ART_SCALE)
		Tint(base, tint)
	elseif style == "button" then
		-- The gold ring, and under it a centre reaching the middle of its gold (both in the same square, so they are
		-- the same size and centred on the same pixel).
		Cell(ring, CELLS.ring, size * ART_SCALE)
		Tint(ring, tint)
		base:SetTexture(MEDIA .. "PoiDiscFill")
		base:SetTexCoord(0, 1, 0, 1)
		SetSquare(base, size * ART_SCALE)
		base:SetDesaturated(false)
		local fill = focused and lit or MINIMAP_FILL
		Shade(base, fill.top, fill.bottom)
	elseif housed then
		DrawHousing(art, style, tint)
	end

	-- The glyph: dots in progress, a "?" when finished; dark dots when focused, on the lit shape (or, for Glyph only,
	-- on the glow), as the game's own focused icon has them. A theme's own icon keeps the gold ones.
	local glyph = art.glyph
	local glyphKey = state.complete and "turnIn" or "dots"
	if focused and not state.complete and not housed then
		glyphKey = "dotsFocused"
	end
	if style == "game" then
		Atlas(glyph, ATLAS[glyphKey], size * ART_SCALE)
	elseif style == "glyph" then
		Cell(glyph, CELLS[glyphKey], size * ART_SCALE * GLYPH_ONLY_SCALE)
	elseif housed then
		Cell(glyph, CELLS[glyphKey], Housed(size * ART_SCALE), MARKS, state.complete and HOUSED_TURN_IN or nil)
	else
		Cell(glyph, CELLS[glyphKey], size * ART_SCALE, MARKS, CLEAN_MARKS_SCALE)
	end
	Tint(glyph, tint)
	if style ~= "game" and glyphKey == "dotsFocused" then
		local dots = style == "glyph" and not tint and GLYPH_DOTS or lit.dots
		glyph:SetVertexColor(dots.r, dots.g, dots.b, 1) -- after Tint, which sets every glyph's colour afresh
	end

	-- Focused: the game's light behind the icon; a theme's own shines by itself. Under the mouse: the game's highlight over it (a bright
	-- ring, which would lie over what a theme's icon has round it), or that one's soft light, behind it.
	local glow, hover = art.glow, art.hover
	glow:SetShown(focused and not housed)
	if housed then
		local light = housed.light
		hover:SetTexture(MEDIA .. "BackdropGlow")
		hover:SetTexCoord(0, 1, 0, 1)
		SetSquare(hover, Housed(size * ART_SCALE))
		hover:SetDesaturated(false)
		hover:SetVertexColor(light[1], light[2], light[3], HOUSED_LIGHT) -- an untracked quest's too
		hover:SetDrawLayer("BACKGROUND", 2)
	else
		Atlas(glow, ATLAS.glow, size * GLOW_SCALE)
		Tint(glow, tint)
		Atlas(hover, ATLAS.hover, size * ART_SCALE)
		Tint(hover)
		hover:SetDrawLayer("OVERLAY", 2)
	end
	hover:Hide()
end

-- Under the mouse (`hovered`) or `pressed`, or no longer: what a theme's icon has round the marks is drawn again if that changes it.
local function Answer(art, what, on)
	on = on and true or nil
	if art[what] ~= on then
		art[what] = on
		if art.housed then
			DrawHousing(art, art.style, art.state.untracked and Q.Color("colorUntracked") or nil)
		end
	end
end

function Art.SetHover(art, on)
	on = on and art:IsShown() and true or false
	art.hover:SetShown(on)
	Answer(art, "hovered", on)
end

-- The mouse is pressed on it, or let go: what is round the marks sinks a little.
function Art.SetPressed(art, pressed)
	Answer(art, "pressed", pressed)
end

-- Makes an art frame on `parent`, filling it. It takes no mouse, so clicks reach whatever is under it.
function T.NewPoiArt(parent)
	local art = CreateFrame("Frame", nil, parent)
	art:SetAllPoints()
	art.glow = art:CreateTexture(nil, "BACKGROUND")
	art.base = art:CreateTexture(nil, "BORDER")
	art.shine = art:CreateTexture(nil, "BORDER", nil, 1)
	art.ring = art:CreateTexture(nil, "ARTWORK")
	art.glyph = art:CreateTexture(nil, "OVERLAY")
	art.hover = art:CreateTexture(nil, "OVERLAY", nil, 2)
	art.hover:SetBlendMode("ADD")
	for _, region in ipairs({ art.glow, art.base, art.shine, art.ring, art.glyph, art.hover }) do
		region:SetPoint("CENTER")
	end
	art.Draw, art.SetHover, art.SetPressed = Art.Draw, Art.SetHover, Art.SetPressed
	return art
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's quest icons (called by GetPOIButton in TrackerPools.lua after the game has styled the button).
--
-- The button stays the game's (it focuses the quest, shows the tooltip and opens the menu as before). For every look
-- but the game's own (and for the blue Blizzard's icon), its art is made see-through, part by part, and ours
-- is drawn over it. The button itself keeps full alpha, so our art still fades with its row and with the list (folding a zone,
-- minimising). The pool reuses buttons, so both ways are set on every call. Each part's own alpha is kept when it is
-- hidden and given back when the game's art returns, and a button that was never hidden is never touched, so the
-- Blizzard's style is exactly as before.
------------------------------------------------------------------------------------------------------------------------
local function HidePart(part)
	-- Saved again whenever the game has set it since (a restyle while hidden), so the latest value comes back.
	local alpha = part:GetAlpha()
	if part.qcAlpha == nil or alpha > 0 then
		part.qcAlpha = alpha
	end
	part:SetAlpha(0)
end

local function RestorePart(part)
	if part.qcAlpha ~= nil then
		part:SetAlpha(part.qcAlpha)
		part.qcAlpha = nil
	end
end

local function SetNativeShown(button, shown)
	if shown and not button.qcNativeHidden then
		return
	end
	button.qcNativeHidden = not shown
	local apply = shown and RestorePart or HidePart
	for _, region in ipairs({ button:GetRegions() }) do
		apply(region)
	end
	for _, child in ipairs({ button:GetChildren() }) do
		if child ~= button.qcArt then
			apply(child)
		end
	end
end

-- The game restyles the button itself at times (another quest focused, being pressed, its add animation); hide its art
-- again.
local function Reapply(button)
	if button.qcNativeHidden then
		SetNativeShown(button, false)
	end
end

local function Prepare(button)
	if button.qcArt then
		return button.qcArt
	end
	-- On a child frame above the button's own: the icon's dots sit on a child frame of the template, which draws over
	-- any texture of the button itself.
	local art = T.NewPoiArt(button)
	button.qcArt = art
	-- Hooks on this button only (never the game's shared mixin), run after its own handlers.
	button:HookScript("OnEnter", function(self)
		Reapply(self)
		self.qcArt:SetHover(true)
	end)
	button:HookScript("OnLeave", function(self)
		Reapply(self)
		self.qcArt:SetHover(false)
	end)
	for script, pressed in pairs({ OnMouseDown = true, OnMouseUp = false, OnHide = false }) do
		button:HookScript(script, function(self)
			Reapply(self)
			self.qcArt:SetPressed(pressed)
		end)
	end
	hooksecurefunc(button, "UpdateButtonStyle", Reapply)
	if button.AddAnim and button.AddAnim.HookScript then
		local function AfterAnim()
			Reapply(button)
		end
		button.AddAnim:HookScript("OnFinished", AfterAnim)
		button.AddAnim:HookScript("OnStop", AfterAnim)
	end
	return art
end

local function PoiState(block)
	return {
		complete = block.poiIsComplete and true or false,
		focused = block.poiIsSuperTracked and true or false,
		untracked = block.qcUntracked and true or false,
	}
end

-- For an effect on a quest you focus (UI/FrameFocus.lua), which moves a copy of its icon: draws that, focused or not, `size`
-- units wide.
function T.DrawPoi(block, art, focused, size)
	local state = PoiState(block)
	state.focused = focused
	art:Draw(T.PoiStyle(), state, size)
end

-- The real icon can't be seen while the copy moves (`borrowed`), and is back as it was after that. It can be clicked all along.
function T.BorrowPoi(button, borrowed)
	local art = button.qcArt
	if not art then
		if not borrowed then
			return
		end
		art = Prepare(button)
		art:Hide()
		button.qcNative = true -- never dressed: it is the game's own
	end
	button.qcBorrowed = borrowed or nil
	art:SetAlpha(borrowed and 0 or 1)
	if button.qcNative then
		SetNativeShown(button, not borrowed)
	end
end

function T.DressPoi(block, button)
	local style, state = T.PoiStyle(), PoiState(block)
	-- The game's own art shows for Blizzard's style, except on an untracked quest (that one is blue).
	local native = style == "game" and not state.untracked
	-- A tracked quest in Blizzard's style on a button this has never changed: nothing to do, nothing made.
	if native and not button.qcArt then
		return
	end
	local art = Prepare(button)
	art:SetFrameLevel(button:GetFrameLevel() + 10)
	button.qcNative = native
	if native or not button.qcNativeHidden then -- else the restyle just before this has hidden it again (Prepare)
		SetNativeShown(button, native and not button.qcBorrowed)
	end
	if native then
		art:Hide()
		return
	end
	-- The game sizes the button's visible ring to the button's own frame (measured in game).
	local width = button:GetWidth()
	art:Draw(style, state, (width and width > 0) and width or POI_RING)
	art:Show()
	-- A redraw while the mouse is over the icon (clicking it to focus the quest redraws) keeps it lit.
	art:SetHover(button:IsMouseOver())
end
