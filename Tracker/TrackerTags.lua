-- Clean Quest Tracker: the tags at the right of a quest's name: the shape of the party badge (Party.lua) and the untracked marker, where
-- each stands, Spoken's button too, and the untracked marker itself (docs/decisions/party-badge.md).

local _, Q = ...
local T = Q.Tracker
local MEDIA = Q.MEDIA
local SnapToPixels = T.SnapToPixels

T.TAG_GAP = 4 -- between one tag and the next

-- About as tall as the party badge is meant to be, in an even number of whole pixels: the round ends are halves of a disc.
function T.TagHeight(frame)
	local perUnit = T.PixelsPerUnit(frame)
	return math.max(4, 2 * math.floor((Q.Party.BadgeHeight() * perUnit + 0.7) / 2)) / perUnit
end

-- Puts `tag`, its right end `offsetX` from its quest's, on the middle of the first line of the quest's name and on whole screen pixels, so
-- its outline is equally sharp all round. Nothing to do while its quest hasn't moved, unless it was drawn again (qcRight nil).
function T.PlaceTag(tag, block, offsetX)
	local right, top, perUnit = block:GetRight(), block:GetTop(), T.PixelsPerUnit(tag)
	if right and tag.qcRight == right and tag.qcTop == top and tag.qcPer == perUnit then
		return
	end
	tag.qcRight, tag.qcTop, tag.qcPer, tag.qcOffset = right, top, perUnit, offsetX -- qcPer: what its sizes are whole pixels for, too
	local name = block.HeaderText or block.qcName -- qcName: the settings window's, on a stand-in for a quest
	local x, y = offsetX, tag:GetHeight() / 2 - (name and Q.Party.Middle(name) or block:GetHeight() / 2)
	if right and top then
		x, y = SnapToPixels(tag, right + x) - right, SnapToPixels(tag, top + y) - top
	end
	tag:ClearAllPoints()
	tag:SetPoint("TOPRIGHT", block, "TOPRIGHT", x, y)
end

------------------------------------------------------------------------------------------------------------------------
-- The shape: round ends and an outline. Its straight edges are solid lines a whole number of screen pixels thick, its ends halves of a disc with
-- a disc-shaped hole masked out of it, so the outline is as thick round them at any size.
------------------------------------------------------------------------------------------------------------------------
local PILL, HOLE = MEDIA .. "PoiPill", MEDIA .. "PoiPillHole"
local HOLE_SHARE = 0.75 -- the hole's width in PoiPillHole (PILL_HOLE in tools/poi_icons.py)

-- The left (or right) half of the disc on `frame`.
local function HalfDisc(frame, layer, level, right)
	local half = frame:CreateTexture(nil, layer, nil, level)
	Q.Paint.Crisp(half)
	half:SetTexture(PILL)
	half:SetTexCoord(right and 0.5 or 0, right and 1 or 0.5, 0, 1)
	return half
end
T.HalfDisc = HalfDisc

-- The same shape as a faint light, for the mouse on it.
function T.NewLight(frame)
	local light = { HalfDisc(frame, "HIGHLIGHT"), HalfDisc(frame, "HIGHLIGHT", nil, true), frame:CreateTexture(nil, "HIGHLIGHT") }
	light[3]:SetColorTexture(1, 1, 1, 1)
	for _, piece in ipairs(light) do
		piece:SetVertexColor(1, 1, 1, 0.1)
	end
	light[1]:SetPoint("TOPLEFT")
	light[2]:SetPoint("TOPRIGHT")
	return light
end

function T.LayLight(light, h)
	for side = 1, 2 do
		light[side]:SetSize(h / 2, h)
	end
	light[3]:SetPoint("TOPLEFT", h / 2, 0)
	light[3]:SetPoint("BOTTOMRIGHT", -h / 2, 0)
end

-- layer, level: the outline's.
function T.NewPill(frame, layer, level)
	local pill = { frame = frame }
	for _, key in ipairs({ "TOP", "BOTTOM", "fill" }) do
		pill[key] = frame:CreateTexture(nil, key == "fill" and "BACKGROUND" or layer, nil, key ~= "fill" and level or nil)
		Q.Paint.Crisp(pill[key])
	end
	pill.fill:SetColorTexture(1, 1, 1, 1)
	pill.endL, pill.endR = HalfDisc(frame, "BACKGROUND"), HalfDisc(frame, "BACKGROUND", nil, true)
	pill.capL, pill.capR = HalfDisc(frame, layer, level), HalfDisc(frame, layer, level, true)
	-- No masks: the ends' outline is left out.
	if frame.CreateMaskTexture and pill.capL.AddMaskTexture then
		for _, side in ipairs({ "L", "R" }) do
			local hole = frame:CreateMaskTexture()
			hole:SetTexture(HOLE, "CLAMP", "CLAMP")
			Q.Paint.Crisp(hole)
			pill["cap" .. side]:AddMaskTexture(hole)
			pill["hole" .. side] = hole
		end
	end
	return pill
end

-- A colour's share of light.
function T.Shade(color, share)
	return { r = math.min(1, color.r * share), g = math.min(1, color.g * share), b = math.min(1, color.b * share) }
end

-- The finish of the quest icons at the left of the names: nearly black, and an outline that darkens downwards.
local CORE_TOP, CORE_FOOT = { r = 0.11, g = 0.086, b = 0.07 }, { r = 0.02, g = 0.016, b = 0.012 }

-- Lays it out over its frame, `h` tall. line, low: the outline's colours at its top and foot; top, foot: the fill's, or nil for the finish's own.
function T.DrawPill(pill, h, line, low, top, foot)
	local frame, r, t = pill.frame, h / 2, SnapToPixels(pill.frame, 1, true)
	top, foot = top or CORE_TOP, foot or CORE_FOOT
	for _, side in ipairs({ "L", "R" }) do
		local left = side == "L"
		local cap, disc, hole, corner = pill["cap" .. side], pill["end" .. side], pill["hole" .. side], left and "TOPLEFT" or "TOPRIGHT"
		disc:ClearAllPoints()
		disc:SetPoint(corner, left and t or -t, -t)
		disc:SetSize(r - t, h - 2 * t)
		cap:ClearAllPoints()
		cap:SetPoint(corner)
		cap:SetSize(r, h)
		cap:SetShown(hole ~= nil)
		Q.Paint.Gradient(cap, "VERTICAL", low.r, low.g, low.b, 1, line.r, line.g, line.b, 1)
		if hole then
			hole:ClearAllPoints()
			hole:SetPoint("CENTER", frame, left and "LEFT" or "RIGHT", left and r or -r, 0)
			hole:SetSize((h - 2 * t) / HOLE_SHARE, (h - 2 * t) / HOLE_SHARE)
		end
	end
	for key, color in pairs({ TOP = line, BOTTOM = low }) do
		local edge = pill[key]
		edge:SetPoint(key .. "LEFT", r, 0)
		edge:SetPoint(key .. "RIGHT", -r, 0)
		edge:SetHeight(t)
		edge:SetColorTexture(color.r, color.g, color.b, 1)
		edge:Show()
	end
	pill.fill:SetPoint("TOPLEFT", r, -t)
	pill.fill:SetPoint("BOTTOMRIGHT", -r, t)
	for _, key in ipairs({ "fill", "endL", "endR" }) do
		Q.Paint.Gradient(pill[key], "VERTICAL", foot.r, foot.g, foot.b, 1, top.r, top.g, top.b, 1)
		pill[key]:Show()
	end
end

local PIECES = { "TOP", "BOTTOM", "fill", "endL", "endR", "capL", "capR" }
function T.HidePill(pill)
	for _, key in ipairs(PIECES) do
		pill[key]:Hide()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The untracked marker (Show untracked quests). Its colour is the theme's Untracked quests; its style a setting. It takes no mouse, so the
-- mouse on it counts as on the quest's goals (T.WatchGoals): it lights the quest and takes its clicks, without the title's tooltip.
------------------------------------------------------------------------------------------------------------------------
-- In the order the settings window shows them.
T.MARKER_STYLES = {
	{ key = "outline", name = "Chip" },
	{ key = "dot", name = "Dot" },
	{ key = "eye", name = "Eye" },
	{ key = "dim", name = "Dimmed title" },
}
local KNOWN = {}
for _, style in ipairs(T.MARKER_STYLES) do
	KNOWN[style.key] = true
end

-- The marker's style, or nil while the marker is switched off (`evenOff`: the style all the same).
function T.MarkerStyle(evenOff)
	if not Q.Get("untrackedMarker") and not evenOff then
		return nil
	end
	local style = Q.Get("markerStyle")
	return KNOWN[style] and style or "outline"
end

local LIT, LOW = 0.84, 0.5 -- the colour's share at the outline's top, as the quest icon's ring and dots have it, and at its foot
local CHIP_TEXT = "untracked"
local CHIP_FONT, CHIP_LEAST, CHIP_PAD = 9 / 13, 8, 5 / 13 -- the word and the clear space either side of it: shares of the quest name's size

local function NewMarker(block, key)
	local marker = CreateFrame("Frame", nil, block)
	block[key] = marker
	return marker
end

-- Outline: the word in a small pill.
local function Chip(block)
	local chip = block.qcChip
	if not chip then
		chip = NewMarker(block, "qcChip")
		chip.pill = T.NewPill(chip, "BORDER")
		chip.label = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	end
	local title = Q.Get("fontSize")
	if chip.title ~= title then
		Q.Font(chip.label, math.max(CHIP_LEAST, math.floor(CHIP_FONT * title + 0.5)))
		chip.label:SetText(CHIP_TEXT)
		local word = chip.label:GetStringWidth() or 0
		-- The measured width includes the space after the last letter, so one unit less keeps the sides even.
		chip.qcWidth = math.ceil(word) + 2 * CHIP_PAD * title - 1
		chip.title = word > 0 and title or nil -- the font isn't ready yet: measured again the next time
	end
	return chip
end

local function PaintChip(chip, color, height)
	chip:SetSize(math.max(SnapToPixels(chip, chip.qcWidth, true), height), height)
	local lit = T.Shade(color, LIT)
	T.DrawPill(chip.pill, height, lit, T.Shade(color, LOW))
	-- One screen pixel right of centre leaves equal clear space either side of the letters and their shadow (measured in game).
	chip.label:ClearAllPoints()
	chip.label:SetPoint("CENTER", 1 / T.PixelsPerUnit(chip), 0)
	chip.label:SetTextColor(lit.r, lit.g, lit.b)
end

-- Dot: the untracked dot (TrackerIcons.lua: a ring with a dot in it) in a narrow slot.
local DOT_SLOT = 10 -- the slot's width
local DOT_SIZE = 9 -- the dot's texture; the dot itself is 7/8 of it
local function MarkerDot(block)
	local dot = block.qcMarkerDot
	if not dot then
		dot = NewMarker(block, "qcMarkerDot")
		dot.dot = T.NewDot(dot, "ARTWORK")
		dot.dot:SetPoint("CENTER")
	end
	return dot
end

local function PaintDot(dot, color, height)
	dot:SetSize(DOT_SLOT, height)
	T.PaintDot(dot.dot, DOT_SIZE, color)
end

-- Eye: a crossed-out eye (Media\PoiEye) in a round of the same shape.
local EYE = 0.8 -- its share of the round
local function MarkerEye(block)
	local eye = block.qcMarkerEye
	if not eye then
		eye = NewMarker(block, "qcMarkerEye")
		eye.pill = T.NewPill(eye, "BORDER")
		eye.glyph = eye:CreateTexture(nil, "ARTWORK")
		eye.glyph:SetTexture(MEDIA .. "PoiEye")
		eye.glyph:SetPoint("CENTER")
	end
	return eye
end

local function PaintEye(eye, color, height)
	eye:SetSize(height, height)
	local lit = T.Shade(color, LIT)
	T.DrawPill(eye.pill, height, lit, T.Shade(color, LOW))
	eye.glyph:SetSize(EYE * height, EYE * height)
	eye.glyph:SetVertexColor(lit.r, lit.g, lit.b, 1)
end

local MARKERS = {
	outline = { key = "qcChip", make = Chip, paint = PaintChip },
	dot = { key = "qcMarkerDot", make = MarkerDot, paint = PaintDot },
	eye = { key = "qcMarkerEye", make = MarkerEye, paint = PaintEye },
}

-- How wide the marker is (a fainter name takes no room).
function T.MarkerWidth(block, style)
	if style == "outline" then
		local chip = Chip(block)
		return math.max(chip.qcWidth, T.TagHeight(chip)) -- the pill is never narrower than tall
	end
	return style == "dot" and DOT_SLOT or style == "eye" and T.TagHeight(MarkerEye(block)) or 0
end

local function Paint(marker, kind)
	marker.qcRight = nil -- to be placed again
	kind.paint(marker, Q.Color("colorUntracked"), T.TagHeight(marker))
end

-- Shows the marker in `style`, its right end `offsetX` from the block's; a nil offset hides every marker. Remembers what shows
-- (block.qcMarker: the marker, or the title for a fainter name) for the settings' hover shading.
function T.PlaceMarker(block, offsetX, style)
	local kind = offsetX and MARKERS[style]
	for _, other in pairs(MARKERS) do
		if other ~= kind and block[other.key] then
			block[other.key]:Hide()
		end
	end
	block.qcMarker = style == "dim" and block.HeaderText or nil
	if not kind then
		return
	end
	local marker = kind.make(block)
	Paint(marker, kind)
	marker:SetFrameLevel(block:GetFrameLevel() + 3)
	T.PlaceTag(marker, block, offsetX)
	marker:Show()
	block.qcMarker = marker
end

-- Places the tags whose quest has moved, or that have another scale, again: a quest that hasn't changed isn't drawn again when it moves.
function T.SnapChips()
	if not T.module then
		return -- the frame is scrolled before there is a list
	end
	T.module:EnumerateActiveBlocks(function(block)
		for _, kind in pairs(MARKERS) do
			local marker = block[kind.key]
			if marker and marker:IsShown() then
				if marker.qcPer ~= T.PixelsPerUnit(marker) then
					Paint(marker, kind)
				end
				T.PlaceTag(marker, block, marker.qcOffset)
			end
		end
		local spoken = block.qcSpoken
		if spoken and spoken:IsShown() then
			T.PlaceTag(spoken, block, spoken.qcOffset)
		end
		Q.Party.Place(block)
	end)
end
