-- Clean Quest Tracker: what lights up behind a quest while the mouse is on it (the Hover style setting), and where that is: all that
-- lights up, its margins and its icon, badge and item too, though those keep their own clicks and tooltips. Zone headings and the Quests bar
-- keep their own hover. The words always brighten too (M:OnBlockHeaderEnter in Tracker.lua); "words" is that alone. Nothing here moves the list.

local _, Q = ...
local T = Q.Tracker
local Motion = Q.Motion

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"

-- In the order the settings show them.
T.HOVER_STYLES = {
	{ key = "words", name = "Brighter text" },
	{ key = "edge", name = "Lit edge" },
	{ key = "band", name = "Soft band" },
	{ key = "card", name = "Card" },
}

-- The plain tracker's colours; a theme has its own.
local GOLD = { light = { r = 1, g = 0.784, b = 0.235 }, bright = { r = 1, g = 0.878, b = 0.541 } }
local ALPHA = { light = 0.225, edge = 0.66, fill = 0.112, line = 0.515, dark = 0.6 }
local LEAST, LEAST_OWN, MOST = 2, 1, 6 -- units above and below the quest; LEAST_OWN beside a theme's own icons
local ZONE_CLEAR = 2 -- and clear of the zone's name above it, and of the next one's below
local BAR = 8 -- the bright edge's width, and the height of each of its ends
local CARD = { inset = 1, radius = 5 } -- its sides stand this far inside the space the others fill
local FADE_IN, FADE_OUT = 0.09, 0.16 -- seconds

------------------------------------------------------------------------------------------------------------------------
-- The art: a frame behind one quest's words. art:Draw(style, open) paints it; `open` is a tracker with no background,
-- where the light needs some dark of its own under it to be seen on bright ground. art:Cover places it.
------------------------------------------------------------------------------------------------------------------------
-- A picture stretched over the frame, or its left `width` units, with its top and bottom ends, `cap` units each, kept in
-- shape.
local function Slices(frame, file, sublevel, cap, width)
	local slices = {}
	for index, rows in ipairs({ { 0, 0.5 }, { 0.5, 0.5 }, { 0.5, 1 } }) do
		local texture = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
		texture:SetTexture(MEDIA .. file)
		texture:SetTexCoord(0, 1, rows[1], rows[2])
		slices[index] = texture
	end
	local top, middle, bottom = slices[1], slices[2], slices[3]
	top:SetPoint("TOPLEFT")
	bottom:SetPoint("BOTTOMLEFT")
	if not width then
		top:SetPoint("TOPRIGHT")
		bottom:SetPoint("BOTTOMRIGHT")
	end
	for _, texture in ipairs({ top, bottom }) do
		texture:SetSize(width or 1, cap)
	end
	middle:SetPoint("TOPLEFT", top, "BOTTOMLEFT")
	middle:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT")
	function slices.Paint(color, alpha)
		for _, texture in ipairs(slices) do
			texture:SetShown(color ~= nil)
			if color then
				texture:SetVertexColor(color.r, color.g, color.b)
				texture:SetAlpha(alpha)
			end
		end
	end
	return slices
end

-- How far the light goes past a quest, above and below: as far as there is room, and LEAST (LEAST_OWN) where there is none. Halfway to the next quest,
-- so that two of them don't cross as the mouse goes from one to the other, and not onto a theme's own icon beside it, which stands out over its quest while
-- focused. The quests stand where they stood.
function T.HoverReach()
	local spacing = Q.Frame.ThemeArt() and Q.Frame.ThemeSpacing()
	local quests = spacing and spacing.quest or Q.Get("questGap")
	local zones = spacing and spacing.zone or Q.db.grouping and Q.Get("zoneGap") or math.huge -- the plain list has no zones when not by zone
	local line = Q.Get("fontSize")
	local past = T.PoiPast(line / 2, line)
	return math.max(past > 0 and LEAST_OWN or LEAST, math.min(MOST, quests / 2, quests - past, zones - ZONE_CLEAR))
end

-- That is for beside a focused quest. Below a quest with a theme's own icons it goes on to LEAST where the icon there leaves room for it: `gap`
-- units on is the next quest, whose icon stands `past` over it. So the line is clear of the last words.
function T.HoverBelow(gap, past)
	return math.min(LEAST, gap - past)
end

local BLACK = { r = 0, g = 0, b = 0 }

local Art = {}

function Art.Draw(art, style, open)
	local themed = Q.HasThemeColor("hoverLight")
	local light, bright = themed and Q.Color("hoverLight") or GOLD.light, themed and Q.Color("hoverBright") or GOLD.bright
	art.dark.Paint(open and BLACK or nil, ALPHA.dark)
	art.band.Paint(style == "band" and light or nil, ALPHA.light)
	art.edge.Paint(style == "edge" and bright or nil, ALPHA.edge)
	art.across:SetShown(style == "edge")
	art.across:SetVertexColor(light.r, light.g, light.b)
	art.across:SetAlpha(ALPHA.light)
	art.card:SetShown(style == "card")
	if style == "card" then
		art.card:Paint(CARD.radius, { light.r, light.g, light.b, ALPHA.fill }, { light.r, light.g, light.b, ALPHA.line })
	end
end

-- How far it goes past the four sides of what it is behind, where the list has `left` and `right` units beside that, and its icon needs `above`
-- and `below` if that is more than usual. `out` is T.HoverReach().
local function Sides(style, out, left, right, above, below)
	local inset = style == "card" and CARD.inset or 0
	return left - inset, right - inset, math.max(out, above or 0), math.max(out, below or 0)
end

-- Lays it behind `region`.
function Art.Cover(art, region, left, right, style, above, below)
	local out = T.HoverReach()
	left, right, above, below = Sides(style, out, left, right, above, below)
	art:ClearAllPoints()
	art:SetPoint("TOPLEFT", region, "TOPLEFT", -left, above)
	art:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", right, -below)
	if style == "edge" then -- a one-line quest in small text is shorter than the bar's two ends
		local cap = math.min(BAR, region:GetHeight() / 2 + out)
		art.edge[1]:SetHeight(cap)
		art.edge[3]:SetHeight(cap)
	end
end

-- Makes the art on `parent`, under the parent's own words and everything above them.
function T.NewHover(parent)
	local art = CreateFrame("Frame", nil, parent)
	art.dark = Slices(art, "HoverDark", -8, 3)
	art.band = Slices(art, "HoverBand", -7, 3)
	art.across = art:CreateTexture(nil, "BACKGROUND", nil, -7)
	art.across:SetTexture(MEDIA .. "HoverEdge")
	art.across:SetAllPoints()
	art.edge = Slices(art, "HoverBar", -6, BAR, BAR)
	art.card = Q.Frame.RoundedBox(art)
	art.Draw, art.Cover = Art.Draw, Art.Cover
	return art
end

------------------------------------------------------------------------------------------------------------------------
-- On the list (called by Tracker.lua). Each block makes its own the first time it is hovered, and keeps it.
------------------------------------------------------------------------------------------------------------------------
-- Blizzard's block only notices the mouse on its title. This makes the rest of it (goals, bars and margins: T.FitMouse) light the quest and
-- take its clicks too; the title keeps its tooltip to itself (block.qcOnGoals). The controller's cursor skips the block
-- (FrameGamepad.lua, SetUpRows), which would otherwise look like one more button. Called whenever a quest is drawn, first
-- before the block has a quest item: with one it is protected, and this would be blocked in combat.
-- The mouse's other buttons go on to the game, for players with spells or push to talk on them. Add-ons may ask for that
-- only out of combat, so a block made in combat gets it when the fight is over (T.WatchLateGoals).
local late = {} -- blocks made in combat
local OTHERS = { "MiddleButton" }
for number = 4, 31 do -- as many as the game can bind
	OTHERS[#OTHERS + 1] = "Button" .. number
end

local function Enter(block)
	block.qcOnGoals = true
	block:OnHeaderEnter()
end

local function Leave(block)
	block:OnHeaderLeave()
	block.qcOnGoals = nil
end

-- A button on a quest (its icon, item, party badge or Spoken's): the mouse on it is on the quest too, which stays lit. The button has its
-- own clicks and tooltip as before.
function T.WatchPart(button)
	if button.qcWatchedPart then
		return
	end
	button.qcWatchedPart = true
	local on -- the quest it lit: the button can be another's by the time it is let go
	button:HookScript("OnEnter", function(self)
		on = self:GetParent()
		Enter(on)
	end)
	button:HookScript("OnLeave", function()
		if on then
			Leave(on)
			on = nil
		end
	end)
end

function T.WatchGoals(block)
	if not block.qcPasses then
		if InCombatLockdown() then
			late[block] = true
		else
			late[block] = nil
			block.qcPasses = true
			-- A client that knows fewer would refuse them all, and stop the quest from being drawn.
			if not pcall(block.SetPassThroughButtons, block, unpack(OTHERS)) then
				block:SetPassThroughButtons("MiddleButton", "Button4", "Button5")
			end
		end
	end
	if block.qcWatched then
		return
	end
	block.qcWatched = true
	block:SetScript("OnEnter", Enter)
	block:SetScript("OnLeave", Leave)
	block:SetScript("OnMouseUp", function(_, mouseButton, inside)
		-- The title is a button that takes these two; the same here, and not a press that ends off the quest.
		if inside and (mouseButton == "LeftButton" or mouseButton == "RightButton") then
			block:OnHeaderClick(mouseButton)
		end
	end)
	block:SetMouseMotionEnabled(true)
	block:SetMouseClickEnabled(true)
end

-- A fight is over.
function T.WatchLateGoals()
	for block in pairs(late) do
		T.WatchGoals(block)
	end
end

-- The chosen style, or the default for one this version doesn't know.
function T.HoverStyle()
	for _, style in ipairs(T.HOVER_STYLES) do
		if style.key == Q.Get("questHover") then
			return style.key
		end
	end
	return Q.defaults.questHover
end

local function Fade(art, to, seconds, done)
	Motion.Tween(art, art:GetAlpha(), to, Motion.On() and seconds or 0, function(alpha)
		art:SetAlpha(alpha)
	end, done)
end

-- The room a quest on the list has for it: `left`, `right`, `above` and `below` for Sides.
local function Room(block)
	local left, above, below = block.offsetX or 0, nil, nil -- from the list's left edge, where the icon is
	if T.PoiReach() then -- icons that need room made for them
		left = left + math.max(0, Q.Frame.ListReach() - 1)
		if block.poiIsSuperTracked then -- as far as the theme's light
			above, below = T.PoiPastBlock(block)
		else
			above, below = T.PoiOutline(block)
		end
		local after, past = block.nextBlock, 0
		if after and after.qcWatched then
			past = (after.poiIsSuperTracked and T.PoiPastBlock or T.PoiOutline)(after)
		end
		below = math.max(below, T.HoverBelow(after and -(after.qcAnchorY or 0) or math.huge, past))
	end
	return left, Q.Frame.LIST_GAP, above, below
end

local function Fit(block, art, style)
	local left, right, above, below = Room(block)
	art:Cover(block, left, right, style, above, below)
end

-- How far past its four sides the mouse is on a quest.
local function SetReach(block, left, right, above, below)
	local at = block.qcReach
	if not at then
		at = {}
		block.qcReach = at
	end
	if at[1] ~= left or at[2] ~= right or at[3] ~= above or at[4] ~= below then
		at[1], at[2], at[3], at[4] = left, right, above, below
		block:SetHitRectInsets(-left, -right, -above, -below)
	end
end

-- After the list is laid out, from its first `row` on: the mouse is on a quest wherever that would light up. Two that are too close for it share
-- the space between them, so that no place belongs to both, and none has any of a zone's heading. A row with a quest item's button on it is
-- protected, so this is only for when the rows can be moved (T.Update).
function T.FitMouse(row)
	local style, out, first = T.HoverStyle(), T.HoverReach(), row
	local over, left, right, above, below -- the quest above, and what it has so far
	while row do
		local gap = math.max(0, -(row.qcAnchorY or 0))
		local ownLeft, ownRight, ownAbove, ownBelow
		if row.qcWatched then
			ownLeft, ownRight, ownAbove, ownBelow = Sides(style, out, Room(row))
		end
		if over then
			local both = below + (ownAbove or 0)
			if both > gap then
				below, ownAbove = below * gap / both, ownAbove and ownAbove * gap / both
			end
			SetReach(over, left, right, above, below)
		elseif ownAbove and row ~= first then -- below a heading
			ownAbove = math.min(ownAbove, gap)
		end
		over, left, right, above, below = row.qcWatched and row or nil, ownLeft, ownRight, ownAbove, ownBelow
		row = row.nextBlock
	end
	if over then
		SetReach(over, left, right, above, below)
	end
end

-- After the list is laid out again: a quest that was focused with the mouse on it needs more room than it did, and another look has a light of
-- its own.
function T.FitHover(block)
	local art, style = block.qcHover, T.HoverStyle()
	if not (art and art:IsShown()) then
		return
	elseif style == "words" then
		T.DropHover(block)
	else
		Fit(block, art, style)
		art:Draw(style, not Q.Get("backdrop"))
	end
end

function T.ShowHover(block)
	local style = T.HoverStyle()
	local art = block.qcHover
	if style == "words" then
		T.DropHover(block)
		return
	end
	if not art then
		art = T.NewHover(block)
		art:SetAlpha(0)
		block.qcHover = art
	end
	-- Below the block, so under the quest's words, icon and lines.
	art:SetFrameLevel(math.max(0, block:GetFrameLevel() - 1))
	Fit(block, art, style)
	art:Draw(style, not Q.Get("backdrop"))
	art:Show()
	Fade(art, 1, FADE_IN)
end

function T.HideHover(block)
	local art = block.qcHover
	if art and art:IsShown() then
		Fade(art, 0, FADE_OUT, function()
			art:Hide()
		end)
	end
end

-- At once, for a block that leaves the list.
function T.DropHover(block)
	local art = block.qcHover
	if art then
		Motion.Stop(art)
		art:SetAlpha(0)
		art:Hide()
	end
end
