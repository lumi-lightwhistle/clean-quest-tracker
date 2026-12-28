-- Clean Quest Tracker: shading on the quest list for the setting hovered in the settings window.

local _, Q = ...
local T = Q.Tracker

------------------------------------------------------------------------------------------------------------------------
-- Settings highlight: while a row in the settings window is hovered, the part of the list it changes is shaded gold.
-- Overlays only; nothing in the layout moves. Redrawn after each layout so it follows a slider being dragged.
------------------------------------------------------------------------------------------------------------------------
local ZONE_OFFSET_X = T.ZONE_OFFSET_X
local HL_COLOR = { r = 1, g = 0.82, b = 0, a = 0.3 }
local highlightKey
local overlay, overlayTextures = nil, {}
local strength = 1 -- how much of the shading shows, as the settings window fades it in and out

local function Shade(index)
	local texture = overlayTextures[index]
	if not texture then
		texture = overlay:CreateTexture(nil, "OVERLAY")
		texture:SetColorTexture(HL_COLOR.r, HL_COLOR.g, HL_COLOR.b, HL_COLOR.a)
		overlayTextures[index] = texture
	end
	texture:ClearAllPoints()
	texture:Show()
	return texture
end

-- What each highlight key shades, per block. Returns how many textures it used.
local SHADERS = {}
-- Band shades a stretch of a region going down (offsets from its top); Strip, below, a stretch going across (offsets
-- from its left).
local function Band(index, region, top, bottom, left, right)
	local texture = Shade(index)
	texture:SetPoint("TOPLEFT", region, "TOPLEFT", left or 0, top)
	texture:SetPoint("BOTTOMRIGHT", region, "TOPRIGHT", right or 0, bottom)
	return 1
end
local function Around(index, region, pad)
	local texture = Shade(index)
	pad = pad or 2
	texture:SetPoint("TOPLEFT", region, "TOPLEFT", -pad, pad)
	texture:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", pad, -pad)
	return 1
end
-- Shades each shown frame in a table of them. Returns how many textures it used.
local function EachShown(index, frames, pad)
	local used = 0
	for _, frame in pairs(frames or {}) do
		if frame:IsShown() then
			used = used + Around(index + used, frame, pad)
		end
	end
	return used
end

-- A strip of the block's height, between two distances from its left edge (negative is leftwards).
local function Strip(index, block, left, right)
	local texture = Shade(index)
	texture:SetPoint("TOPLEFT", block, "TOPLEFT", left, 0)
	texture:SetPoint("BOTTOMRIGHT", block, "BOTTOMLEFT", right, 0)
	return 1
end
function SHADERS.qg(block, index)
	return not block.qcZone and Band(index, block, Q.Get("questGap"), 0) or 0
end
function SHADERS.zg(block, index)
	return block.qcZone and Band(index, block, Q.Get("zoneGap"), 0, -ZONE_OFFSET_X) or 0
end
-- Over a zone's first quest, and as much under its last one, where a heading follows it or the list ends (`last`). In the plain list the room over
-- it is counted from the heading's line down, and what is under it is part of the next heading's room, as some of it is in a theme whose
-- headings show no edge (F.PlainSpacing, F.ThemeSpacing).
function SHADERS.zp(block, index, last)
	local before, plain, pad = block.qcAnchor, not Q.Frame.ThemeArt(), Q.Get("zonePad")
	local between = before and before.id and block.qcAnchorY and (before.qcZone == nil) ~= (block.qcZone == nil)
	local gap, used = between and -block.qcAnchorY or 0, 0
	local function Under(quest, tall)
		local texture = Shade(index + used)
		texture:SetPoint("TOPLEFT", quest, "BOTTOMLEFT")
		texture:SetPoint("BOTTOMRIGHT", quest, "BOTTOMRIGHT", 0, -tall)
		used = used + 1
	end
	if between and block.qcZone then
		Under(before, plain and math.min(gap, pad) or math.max(gap, pad))
	elseif between then
		used = Band(index, block, gap + (plain and Q.Frame.UNDER_LINE or 0), 0)
	end
	if last and not block.qcZone and Q.db.grouping then
		Under(block, math.min(pad, Q.Frame.ListFoot(nil, false)))
	end
	return used
end
function SHADERS.lg(block, index)
	if block.qcZone or not next(block.usedLines or {}) then
		return 0
	end
	local top = -(block.HeaderText:GetHeight() or 0)
	return Band(index, block, top, top - math.max(Q.Get("spacing"), 1))
end
function SHADERS.ind(block, index)
	if block.qcZone then
		return 0
	end
	local offset = block.offsetX or 0
	if T.PoiShown() then
		-- With quest icons on, the indent is the space from the list's left edge to the icon, so the shading
		-- sits to the left of the icon (always a sliver, so it can be seen at 0).
		local icon = T.POI_GAP + T.PoiSize()
		return Strip(index, block, -offset, math.max(-offset + 4, -icon))
	end
	-- Otherwise from where zone names start (or the left edge, without zones) to where the quest starts.
	local width = math.max(4, offset - (Q.db.grouping and ZONE_OFFSET_X or 0))
	return Strip(index, block, -width, -2)
end
function SHADERS.fs(block, index)
	return not block.qcZone and Around(index, block, 1) or 0
end
function SHADERS.lvl(block, index)
	return not block.qcZone and Around(index, block.HeaderText) or 0
end
SHADERS.diff = SHADERS.lvl
-- The lines under a quest's title (its objectives, and the waypoint and completion lines).
function SHADERS.obj(block, index)
	return not block.qcZone and EachShown(index, block.usedLines, 1) or 0
end
-- The number at the right of a zone heading.
function SHADERS.zcount(block, index)
	return (block.qcZone and block.qcCount and block.qcCount:IsShown()) and Around(index, block.qcCount, 2) or 0
end
-- The quest icon beside each title.
function SHADERS.poi(block, index)
	local button = block.poiButton
	return (not block.qcZone and button and button:IsShown()) and Around(index, button, 1) or 0
end
function SHADERS.done(block, index)
	return (not block.qcZone and block.qcComplete) and Around(index, block.HeaderText) or 0
end
-- The untracked marker beside a title (or the title itself, for a fainter name); with the marker off, the title.
function SHADERS.untrackedMarker(block, index)
	if block.qcZone or not block.qcUntracked then
		return 0
	end
	local marker = block.qcMarker
	if marker and marker:IsShown() then
		return Around(index, marker, marker == block.HeaderText and 2 or 1)
	end
	return Around(index, block.HeaderText)
end
-- Quests shown by Show untracked quests.
function SHADERS.untracked(block, index)
	return (not block.qcZone and block.qcUntracked) and Around(index, block, 1) or 0
end
function SHADERS.zfs(block, index)
	return block.qcZone and Around(index, block.HeaderText) or 0
end
function SHADERS.group(block, index)
	return block.qcZone and Around(index, block, 1) or 0
end
function SHADERS.first(block, index)
	return (block.qcZone and T.zoneNames and block.qcZone == T.zoneNames[1]) and Around(index, block, 1) or 0
end
-- Quests from other zones, under the one you're in.
function SHADERS.also(block, index)
	return (not block.qcZone and block.qcVisitor) and Around(index, block, 1) or 0
end
function SHADERS.party(block, index)
	return (block.qcBadge and block.qcBadge:IsShown()) and Around(index, block.qcBadge, 1) or 0
end
function SHADERS.bars(block, index)
	return EachShown(index, block.qcBars, 2)
end

function T.HighlightActive()
	return highlightKey ~= nil
end

function T.ApplyHighlight()
	local container, module = T.container, T.module
	if not overlay then
		if not container then
			return
		end
		overlay = CreateFrame("Frame", nil, container)
		overlay:SetAllPoints()
		overlay:SetFrameLevel(container:GetFrameLevel() + 40)
		overlay:SetAlpha(strength)
	end
	for _, texture in ipairs(overlayTextures) do
		texture:Hide()
	end
	local shader = highlightKey and SHADERS[highlightKey]
	if not shader or not module then
		return
	end
	local used, followed = 0, {}
	module:EnumerateActiveBlocks(function(block)
		if block.qcAnchor and block:IsVisible() then
			followed[block.qcAnchor] = true
		end
	end)
	module:EnumerateActiveBlocks(function(block)
		if block:IsVisible() then
			used = used + shader(block, used + 1, not followed[block])
		end
	end)
end

-- Shades the part of the list a setting changes, or clears it with nil. Keys the list doesn't own (the focus mode
-- button, the search box) go to the frame.
function T.SetHighlight(key)
	highlightKey = key
	T.ApplyHighlight()
	local frameKey = nil
	if key and not SHADERS[key] then
		frameKey = key
	end
	Q.Frame.SetHighlight(frameKey)
end

function T.FadeHighlight(alpha)
	strength = alpha
	if overlay then
		overlay:SetAlpha(alpha)
	end
	Q.Frame.FadeHighlight(alpha)
end
