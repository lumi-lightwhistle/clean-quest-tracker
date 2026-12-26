-- Clean Quest Tracker: the zones' maps on the tracker with nothing round it. Its headings have a line of their own there and no bands
-- (Tracker/TrackerZones.lua), so a map stands on that line: on the heading it fills the room up to the closed zone's line above it, or ends softly below
-- quests, and thins out towards the name; behind the quests it hangs from the line and is gone at their foot. Only lines are edges.
--
-- The map itself is FrameMap.lua's and how strong it is FrameTheme.lua's, as in a theme. This is another of that file's lists: a frame for
-- each heading and one for each open zone's quests, which hang from the rows and fold and fade with them. Under each map lies a little
-- darkness, so that it doesn't get lost on snow or sand; more of it would be a dark box there.
--
-- What plays on a quest you focus (FrameFocus.lua) is on this list too, as it is on a theme's.
--
-- Nothing here is made until one of the two maps is on, or such an effect. A texture takes three masks at most: the side's, a map's own foot, and the list's.

local _, Q = ...
local F = Q.Frame
local Paint = Q.Paint
local max, min = math.max, math.min

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"

local RISE = 10 -- how far a heading's map goes up over its row at most, below a zone's quests
local UNDER = 2 -- how much further down the row goes than its line
local PAST = 6 -- how far the maps go past the line's end, on the right
local FOOT = 8 -- and past the last quest
local INK, INKED = { 12 / 255, 11 / 255, 9 / 255 }, 0.3 -- what lies under a map, and how dark it is at most
local CLOSED = 0.85 -- under a closed zone's, this much of it
-- Where the list goes on below the tracker's foot the maps fade out towards that, and no longer once it is scrolled to its end. ThemeMapFoot
-- does so in the last part of its height.
local END, FADE = 80, 30

------------------------------------------------------------------------------------------------------------------------
-- The list
------------------------------------------------------------------------------------------------------------------------
local Lines = setmetatable({}, { __index = F.ThemeList })
Lines.__index = Lines

local function Mask(owner, file)
	local mask = owner:CreateMaskTexture()
	mask:SetTexture(MEDIA .. file, "CLAMP", "CLAMP") -- past its picture it goes on as it is at the edge
	return mask
end

-- `field` is a frame as wide as the headings' lines and PAST further.
function F.NewLineMaps(field)
	local list = setmetatable({ field = field, bands = {}, beds = {}, runs = {} }, Lines)
	list.foot = Mask(field, "ThemeMapFoot")
	list.foot:SetHeight(END)
	list:Left(0)
	return list
end

-- How much more of the list there is below its field.
function Lines:Left(more)
	local down = FADE - max(0, min(FADE, more))
	if self.down ~= down then
		self.down = down
		self.foot:SetPoint("BOTTOMLEFT", 0, -down)
		self.foot:SetPoint("BOTTOMRIGHT", 0, -down)
	end
end

-- The darkness under a map: as strong across as that is.
local function LayInk(frame)
	local width = frame:GetWidth()
	if not frame.inked or width <= 0 then
		return
	end
	local stops = frame.stops
	for index, ink in ipairs(frame.inks) do
		local from, to = stops[index], stops[index + 1]
		if frame.map.foot and not ink.foot then -- a map has its foot once there is one to draw
			ink.foot = true
			ink:AddMaskTexture(frame.map.foot)
		end
		Paint.Shown(ink, frame.inked > 0)
		Paint.Place(ink, from[1] * width, 0, (to[1] - from[1]) * width, frame:GetHeight())
		Paint.Shade(ink, "HORIZONTAL", INK[1], INK[2], INK[3], from[2] * frame.inked, INK[1], INK[2], INK[3], to[2] * frame.inked)
	end
end

local function Make(frame, list, behind)
	local side = Mask(frame, "LineMapSide")
	side:SetAllPoints()
	frame.side = side
	frame.list, frame.stops, frame.inks = list, behind and F.QUEST_STOPS or F.HEAD_STOPS, {}
	frame.map = F.NewZoneMap(frame, behind, { masks = { side, list.foot } })
	for index = 1, #frame.stops - 1 do
		local ink = frame:CreateTexture(nil, "BACKGROUND", nil, -8) -- the map is at -6 to -1 (FrameMap.lua)
		ink:SetColorTexture(1, 1, 1, 1)
		ink:AddMaskTexture(side)
		ink:AddMaskTexture(list.foot)
		frame.inks[index] = ink
	end
	frame:SetScript("OnSizeChanged", function()
		frame.map:Fit()
		LayInk(frame)
	end)
end

-- Whether a heading's map ends softly at its top: with no line there.
local function Soften(band, soft)
	if band.soft ~= soft then
		band.soft = soft
		band.side:SetTexture(MEDIA .. (soft and "LineMapHead" or "LineMapSide"), "CLAMP", "CLAMP")
	end
end

local function MakeHead(frame, list)
	Make(frame, list, false)
end

local function MakeBed(frame, list)
	Make(frame, list, true)
end

-- Also when the mouse comes to a closed zone's heading, or leaves it (F.HoverThemeZone).
function Lines:DrawHeadMap(band)
	local zone = band.zone
	local alpha, grey, tint, light, usual = F.HeadMapLook(zone)
	local shown = band.map:Draw(Q.ZoneArt(zone.name), band.heading, alpha, grey, tint, light, false)
	band.inked = shown and INKED * (0.35 + 0.65 * usual) * (zone.open and 1 or CLOSED) or 0
	LayInk(band)
end

function Lines:DrawQuestMap(bed)
	local alpha, grey, tint, light = F.QuestMapLook()
	local shown = bed.map:Draw(Q.ZoneArt(bed.zone.name), bed.heading, alpha, grey, tint, light, false)
	bed.inked = shown and INKED * min(1, 0.4 + 2 * alpha) or 0
	LayInk(bed)
end

-- Draws them for `zones`, from the top: { row = the heading's region, rule = its line, open, name = the zone's key, here = you are in it }.
-- `last`: what the last one's quests end at, or `foot` below it.
function Lines:Layout(zones, last, foot)
	local heads, beds = 0, 0
	local all, open = {}, {} -- the zones whose heading and whose quests are here
	for _, zone in ipairs(zones) do
		if zone.rule then
			all[zone.name], open[zone.name] = true, zone.open
		end
	end
	local gap = Q.Get("zoneGap") + UNDER -- from a zone's line to the next one's row
	for index, zone in ipairs(zones) do
		if zone.rule then -- not of a list that isn't grouped
			local above = zones[index - 1]
			local closed = above and not above.open or false
			local rise = closed and gap or min(RISE, gap)
			local heading = zone.row:GetHeight() + rise - UNDER -- the same behind the quests: there it goes on where this ends
			heads = heads + 1
			local band = self:Take(self.bands, heads, MakeHead, zone.name, all)
			self.Hang(band, zone.row, "TOP", -rise, zone.rule, "BOTTOM", 0)
			band.zone, band.heading, band.wants = zone, heading, zone.row
			Soften(band, not closed)
			self:DrawHeadMap(band)
			if zone.open then
				beds = beds + 1
				local bed, nextZone = self:Take(self.beds, beds, MakeBed, zone.name, open), zones[index + 1]
				if nextZone then
					self.Hang(bed, zone.rule, "BOTTOM", 0, nextZone.row, "TOP", 0)
				else
					self.Hang(bed, zone.rule, "BOTTOM", 0, last, "BOTTOM", foot or FOOT)
				end
				bed.zone, bed.heading = zone, heading
				self:DrawQuestMap(bed)
				bed:SetAlpha(self.folding and self.folding[zone.name] and self.left or 1)
			end
		end
	end
	for _, band in ipairs(self.bands) do
		self.Belong(band)
	end
	for index = 1, heads do
		self.Belong(self.bands[index], self.bands[index].wants)
	end
	self.Spare(self.bands, heads)
	self.Spare(self.beds, beds)
end

-- On another tracker than the player's (OptionsSample.lua), whose headings' lines go from `left` to `right` on `parent`: its field, where its
-- list goes from `top` down to `foot`.
function F.PlaceLineField(own, parent, left, top, right, foot)
	own:SetPoint("TOPLEFT", parent, left, -top)
	own:SetPoint("BOTTOMRIGHT", parent, "TOPLEFT", right + PAST, -foot)
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker's own
------------------------------------------------------------------------------------------------------------------------
local LEFT = 4 -- where the headings' lines begin, in from the side of the list's view (T.StyleZone); they end F.LIST_GAP before the other
local ICON_LIGHT = 16 -- how much further out an effect on a quest may go, so that the light round its icon isn't cut off

local host, scroll, listView
local field, list
local play -- what the effects on a quest are on
local watched = false -- whether it was this list last time that anything was on
local below = 0 -- how much more of the list there is below its view

-- `view`: where the list shows, which `list` holds and may go past.
function F.CreateLineMaps(frame, list, view)
	host, scroll, listView = frame, list, view
end

-- Whether the headings stand on their own lines, and there are maps to put on those.
function F.HasLineMaps()
	return not F.ThemeArt() and Q.db.grouping and (Q.MapStrength("headMap") > 0 or Q.MapStrength("questMap") > 0)
end

-- Whether the list is the plain one, and has anything of this on it.
function F.HasPlainList()
	return not F.ThemeArt() and (Q.FocusEffect() ~= nil or F.HasLineMaps())
end

local function Field(left)
	local frame = CreateFrame("Frame", nil, host)
	frame:SetClipsChildren(true) -- where the list is cut off
	frame:SetFrameLevel(host:GetFrameLevel() + 1)
	frame:SetPoint("TOPLEFT", listView, left, 0)
	frame:SetPoint("BOTTOMRIGHT", listView, PAST - F.LIST_GAP, -FOOT)
	return frame
end

-- After each layout of the list: its headings (as Lines:Layout has them), its last row, the row of the quest your arrow points to and that
-- quest (as F.LayoutThemeList has them). Without any of it there is nothing to draw.
function F.LayoutLineMaps(zones, last, focused, quest)
	if not last then
		if list then
			list:Hide()
		end
		if zones then
			F.NoteFocus(host, play, list, quest)
		elseif watched then
			F.ForgetFocus()
		end
		watched = zones ~= nil
		return
	end
	watched = true
	if not list then
		field, play = Field(LEFT), Field(LEFT - ICON_LIGHT)
		play.light = scroll
		list = F.NewLineMaps(field)
		list:Left(below)
		F.FollowLineMaps()
	end
	list:Layout(zones, last, F.ListFoot(nil, false))
	F.NoteFocus(host, play, list, quest, focused, true, 0)
end

-- The list was scrolled, or became another length: so much of it is still below.
function F.LineMapsScrolled(more)
	below = more
	if list then
		list:Left(more)
	end
end

-- They come and go with the list as the frame rolls up and down (F.FollowList).
function F.FollowLineMaps()
	if field then
		for _, frame in ipairs({ field, play }) do
			frame:SetAlpha(scroll:GetAlpha())
			frame:SetShown(scroll:IsShown())
		end
		F.FollowFocus(play)
	end
end

-- Zones fold (F.FoldThemeZones).
function F.FoldLineMaps(zones, left)
	if list then
		list:Fold(zones, left)
	end
end
