-- Clean Quest Tracker: what lights up behind a quest while the mouse is on its title or its goals (the Hovering a quest
-- setting). Zone headings, the Quests bar and party badges keep their own hover. The words always brighten too
-- (M:OnBlockHeaderEnter in Tracker.lua); "words" is that alone. Nothing here moves the list.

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
local LEAST, MOST = 2, 6 -- units above and below the quest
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

-- How far the light goes past a quest, above and below: as far as there is room, and LEAST where there is none. Halfway to the next quest,
-- so that two of them don't cross as the mouse goes from one to the other, and not onto a theme's own icon beside it, which stands out over its quest while
-- focused. Only the light: the quests stand where they stood, and the mouse is on a quest where it was.
function T.HoverReach()
	local spacing = Q.Frame.ThemeArt() and Q.Frame.ThemeSpacing()
	local quests = spacing and spacing.quest or Q.Get("questGap")
	local zones = spacing and spacing.zone or Q.db.grouping and Q.Get("zoneGap") or math.huge -- the plain list has no zones when not by zone
	local line = Q.Get("fontSize") + 1
	local room = math.min(quests / 2, quests - T.PoiPast(line / 2, line), zones - ZONE_CLEAR)
	return math.max(LEAST, math.min(MOST, room))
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

-- Lays it behind `region`, reaching `left` and `right` units past its sides, and `above` and `below` it where its icon needs more than usual.
function Art.Cover(art, region, left, right, style, above, below)
	local inset, out = style == "card" and CARD.inset or 0, T.HoverReach()
	art:ClearAllPoints()
	art:SetPoint("TOPLEFT", region, "TOPLEFT", inset - left, math.max(out, above or 0))
	art:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", right - inset, -math.max(out, below or 0))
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
-- Blizzard's block only notices the mouse on its title. This makes the rest of it (goals and bars) light the quest and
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
	block:SetScript("OnEnter", function()
		block.qcOnGoals = true
		block:OnHeaderEnter()
	end)
	block:SetScript("OnLeave", function()
		block:OnHeaderLeave()
		block.qcOnGoals = nil
	end)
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

local function Fit(block, art, style)
	local left, above, below = block.offsetX or 0, nil, nil -- from the list's left edge, where the icon is
	if T.PoiReach() then -- icons that need room made for them
		left = left + math.max(0, Q.Frame.ListReach() - 1)
		if block.poiIsSuperTracked then -- just inside the theme's light
			above, below = T.PoiPastBlock(block)
			above, below = above - 1, below - 1
		else
			above, below = T.PoiOutline(block)
		end
	end
	art:Cover(block, left, Q.Frame.LIST_GAP, style, above, below)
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
