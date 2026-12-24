-- Clean Quest Tracker: the quest icon's styles (Quest style page > Quest icons, the style cards) and the blue icon
-- that untracked quests wear in every style. A theme brings an icon of its own in their place (MOON, below).

local _, Q = ...
local T = Q.Tracker

------------------------------------------------------------------------------------------------------------------------
-- Styles (saved keys in brackets). Blizzard's original (game) is the game's own icon. Clean (button) and Glyph only
-- (glyph) are our own art (Media\PoiIcons, drawn from exact shapes by tools/poi_icons.py): the game's look, in the same
-- 32-unit square as its art, but with every piece centred exactly (the game's own dots sit a little high). Untracked
-- quests use the same art, desaturated and tinted with the Untracked icon colour, so their icon is the style's icon in
-- blue (Clean's centre stays black). One you focus has its style's focused look with a small blue dot, or in Clean
-- the whole focused look in blue.
------------------------------------------------------------------------------------------------------------------------
-- In the order the settings window shows them.
T.POI_STYLES = {
	{ key = "game", name = "Blizzard's original", note = "The game's own icon" },
	{ key = "button", name = "Clean", note = "Clean Quest Tracker's own ring, sharp at any size" },
	{ key = "glyph", name = "Glyph only", note = "Just the dots or the ?" },
}
local POI_KNOWN = {}
for _, style in ipairs(T.POI_STYLES) do
	POI_KNOWN[style.key] = true
end

-- The saved style, checked against the list.
function T.PoiStyle()
	local key = Q.db and Q.db.poiStyle
	return POI_KNOWN[key] and key or "game"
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
-- Our glyphs leave room inside the ring; Glyph only has no ring, so draws them larger (about the game's own size).
local GLYPH_ONLY_SCALE = 1.25
local CELLS = { ring = 0, dots = 1, dotsFocused = 2, turnIn = 3 }
local POI_RING = 20 -- the game's visible ring, in the button's units, if its width can't be read
-- The Moonglow theme's icon (Media\MoonIcons, tools/moonglow.py): three silver dots; the quest you focus gets a full
-- moon behind them, in a soft halo. The "?" stays Clean Quest Tracker's gold one: gold means ready to hand in. Sizes are
-- shares of the button's width; `onMoon` is a glyph's size on the moon.
local MOON = { file = MEDIA .. "MoonIcons", dots = 0, full = 1, dotsOnFull = 2, dotsSize = 1.667, fullSize = 1.5,
	onMoon = 1.458, turnInSize = 2, halo = 2, haloAlpha = 0.52 }

local function RGB(hex)
	return { r = tonumber(hex:sub(1, 2), 16) / 255, g = tonumber(hex:sub(3, 4), 16) / 255, b = tonumber(hex:sub(5, 6), 16) / 255 }
end
-- Clean's focused (lit) centre: a soft gold, deeper than the game's cream (ffffc4 to f2dd64), with near-black dots
-- on it; the ring, the "?" and the glow keep the game's colours (docs/decisions/icons.md). An untracked quest's is blue:
-- LitTint.
local LIT = { top = RGB("f2d67c"), bottom = RGB("d0a038") }
-- The focused dots' colour in each of our styles (their cell is white): Glyph only has the game's brown.
local LIT_DOTS = { button = RGB("1a1005"), glyph = RGB("4a2a22") }
-- Clean's focused icon for an untracked quest, worked out from the Untracked icon colour: the centre from a paler shade
-- to a deeper one, and very dark dots of the same colour.
local function LitTint(color)
	local r, g, b = color.r, color.g, color.b
	local function Pale(value)
		return value + (1 - value) * 0.44
	end
	return {
		top = { r = Pale(r), g = Pale(g), b = Pale(b) },
		bottom = { r = r * 0.7, g = g * 0.7, b = b * 0.7 },
		dots = { r = r * 0.14, g = g * 0.14, b = b * 0.26 },
	}
end
local MINIMAP_FILL = { top = RGB("1c1612"), bottom = RGB("050403") } -- the minimap buttons' black centre

-- A top-to-bottom shade; plain vertex colour where gradients aren't available (as Party.lua's badges do).
local function Shade(texture, top, bottom)
	local ok = CreateColor and texture.SetGradient and pcall(texture.SetGradient, texture, "VERTICAL",
		CreateColor(bottom.r, bottom.g, bottom.b, 1), CreateColor(top.r, top.g, top.b, 1))
	if not ok then
		texture:SetVertexColor(top.r, top.g, top.b, 1)
	end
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

-- One of our own cells (CELLS, or a theme's in its own `file`), in the same square as the game's art.
local function Cell(texture, cell, size, file)
	texture:SetTexture(file or ICONS)
	texture:SetTexCoord(cell / 4, (cell + 1) / 4, 0, 1)
	SetSquare(texture, size)
end

------------------------------------------------------------------------------------------------------------------------
-- The untracked dot: a ring with a dot in its centre, flat, in one colour, with no dark outline. The Dot marker beside
-- a title and the corner of a focused untracked icon (in every style but Clean) are the same dot.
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

-- The Moonglow theme's icon (see MOON). An untracked quest's is greyed and tinted like any other style's.
local function DrawMoon(art, state, size, tint)
	local focused = state.focused
	art.base:SetShown(focused)
	art.ring:Hide()
	if focused then
		Cell(art.base, MOON.full, size * MOON.fullSize, MOON.file)
		Tint(art.base)
	end
	art.glyph:Show()
	if state.complete then
		Cell(art.glyph, CELLS.turnIn, size * (focused and MOON.onMoon or MOON.turnInSize))
	elseif focused then
		Cell(art.glyph, MOON.dotsOnFull, size * MOON.onMoon, MOON.file)
	else
		Cell(art.glyph, MOON.dots, size * MOON.dotsSize, MOON.file)
	end
	Tint(art.glyph, tint)
	art.glow:SetShown(focused)
	art.glow:SetTexture(MEDIA .. "BackdropGlow")
	art.glow:SetTexCoord(0, 1, 0, 1)
	art.glow:SetDesaturated(false)
	art.glow:SetSize(size * MOON.halo, size * MOON.halo)
	local halo = Q.Color("rule")
	art.glow:SetVertexColor(halo.r, halo.g, halo.b, MOON.haloAlpha)
end

-- `state` holds complete, focused and untracked. `size` is the button's width (its visible ring). With `cornerOnly`,
-- only the small untracked dot shows (laid over the game's own focused icon).
function Art.Draw(art, style, state, size, cornerOnly)
	local focused = state.focused
	-- The blue is for untracked quests. One that is focused has the lit look instead, but in Clean the lit look is blue.
	local tint = state.untracked and (style == "button" or not focused) and Q.Color("colorUntrackedIcon") or nil
	local lit = tint and focused and LitTint(tint) or LIT

	if style == "moon" then
		DrawMoon(art, state, size, tint)
		Art.Finish(art, state, size, cornerOnly, tint)
		return
	end

	-- The shape behind the glyph.
	local base, ring = art.base, art.ring
	base:SetShown(not cornerOnly and style ~= "glyph")
	ring:SetShown(not cornerOnly and style == "button")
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
	end

	-- The glyph: dots in progress, a "?" when finished; dark dots when focused, on the lit shape (or, for Glyph only,
	-- on the glow), as the game's own focused icon has them.
	local glyph = art.glyph
	glyph:SetShown(not cornerOnly)
	local glyphKey = state.complete and "turnIn" or "dots"
	if focused and not state.complete then
		glyphKey = "dotsFocused"
	end
	if style == "game" then
		Atlas(glyph, ATLAS[glyphKey], size * ART_SCALE)
	else
		Cell(glyph, CELLS[glyphKey], size * ART_SCALE * (style == "glyph" and GLYPH_ONLY_SCALE or 1))
	end
	Tint(glyph, tint)
	if style ~= "game" and glyphKey == "dotsFocused" then
		local dots = lit.dots or LIT_DOTS[style]
		glyph:SetVertexColor(dots.r, dots.g, dots.b, 1) -- after Tint, which sets every glyph's colour afresh
	end

	-- Focused: the game's light behind the icon.
	art.glow:SetShown(not cornerOnly and focused)
	Atlas(art.glow, ATLAS.glow, size * GLOW_SCALE)
	Tint(art.glow, tint)
	Art.Finish(art, state, size, cornerOnly, tint)
end

-- What every style shares: the hover light and the untracked dot. `tint`: the icon is blue already.
function Art.Finish(art, state, size, cornerOnly, tint)
	-- Hover: the game's own highlight.
	Atlas(art.hover, ATLAS.hover, size * ART_SCALE)
	art.qcHoverable = not cornerOnly
	art.hover:Hide()

	-- Focused and untracked: the lit look, plus the untracked dot at the top right (not in Clean, which is all blue).
	local corner = state.focused and state.untracked and not tint and true or false
	art.corner:SetShown(corner)
	if corner then
		T.PaintDot(art.corner, size * 0.5, Q.Color("colorUntrackedIcon"))
		art.corner:ClearAllPoints()
		art.corner:SetPoint("CENTER", art, "CENTER", size * 0.4, size * 0.4)
	end
end

function Art.SetHover(art, on)
	art.hover:SetShown(on and art.qcHoverable and art:IsShown() and true or false)
end

-- Makes an art frame on `parent`, filling it. It takes no mouse, so clicks reach whatever is under it.
function T.NewPoiArt(parent)
	local art = CreateFrame("Frame", nil, parent)
	art:SetAllPoints()
	art.glow = art:CreateTexture(nil, "BACKGROUND")
	art.base = art:CreateTexture(nil, "BORDER")
	art.ring = art:CreateTexture(nil, "ARTWORK")
	art.glyph = art:CreateTexture(nil, "OVERLAY")
	art.hover = art:CreateTexture(nil, "OVERLAY", nil, 2)
	art.hover:SetBlendMode("ADD")
	art.corner = T.NewDot(art, "OVERLAY", 4)
	for _, region in ipairs({ art.glow, art.base, art.ring, art.glyph, art.hover }) do
		region:SetPoint("CENTER")
	end
	art.Draw, art.SetHover = Art.Draw, Art.SetHover
	return art
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's quest icons (called by GetPOIButton in TrackerPools.lua after the game has styled the button).
--
-- The button stays the game's (it focuses the quest, shows the tooltip and opens the menu as before). For every look
-- but the game's own (and for the blue Blizzard's original icon), its art is made see-through, part by part, and ours
-- is drawn over it. The button itself keeps full alpha, so our art still fades with its row and with the list (folding a zone,
-- minimising). The pool reuses buttons, so both ways are set on every call. Each part's own alpha is kept when it is
-- hidden and given back when the game's art returns, and a button that was never hidden is never touched, so the
-- Blizzard's original style is exactly as before.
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
	button:HookScript("OnMouseDown", Reapply)
	button:HookScript("OnMouseUp", Reapply)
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

function T.DressPoi(block, button)
	local style = Q.Look() and "moon" or T.PoiStyle()
	local state = {
		complete = block.poiIsComplete and true or false,
		focused = block.poiIsSuperTracked and true or false,
		untracked = block.qcUntracked and true or false,
	}
	-- The game's own art shows for the Blizzard's original style, except on an untracked quest that isn't focused
	-- (that one is blue).
	local native = style == "game" and (not state.untracked or state.focused)
	-- A tracked quest in the Blizzard's original style on a button this has never changed: nothing to do, nothing made.
	if native and not state.untracked and not button.qcArt then
		return
	end
	local art = Prepare(button)
	art:SetFrameLevel(button:GetFrameLevel() + 10)
	if native or not button.qcNativeHidden then -- else the restyle just before this has hidden it again (Prepare)
		SetNativeShown(button, native)
	end
	if native and not state.untracked then
		art:Hide()
		return
	end
	-- The game sizes the button's visible ring to the button's own frame (measured in game).
	local width = button:GetWidth()
	art:Draw(style, state, (width and width > 0) and width or POI_RING, native)
	art:Show()
	-- A redraw while the mouse is over the icon (clicking it to focus the quest redraws) keeps it lit.
	art:SetHover(button:IsMouseOver())
end
