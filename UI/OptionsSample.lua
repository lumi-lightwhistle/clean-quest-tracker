-- Clean Quest Tracker: the tracker in the settings window. It stands at the left at its real size, drawn by the tracker's own code, and
-- shows what every setting does: which lines there are and in what order, how large they are, what they look like, and what moves behind
-- them. What can't show on a picture (where the real one stands, how wide and how tall it is) only shows there.
--
-- Pointing at a choice shows it on this tracker only; the real one follows when it is clicked. The words' colours blend from one look to the
-- next, the lines glide to where they go, and one background dissolves into another. Clicking a part of it opens its settings.
--
-- The small pictures to choose from are drawn by the same code, on fewer lines (O.NewSample without `open`).

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local CreateFrame = O.CreateFrame
local D, M = O.Draw, O.Motion
local C, At = D.C, D.At
local Solid, Text = D.Solid, D.TrackerText
local MEDIA = D.MEDIA

------------------------------------------------------------------------------------------------------------------------
-- What it stands on
------------------------------------------------------------------------------------------------------------------------
-- A picture that stands in for the game world, filling `stage` (tools/scene.py), or the piece of it with these edges.
local function Scene(stage, left, right, top, bottom)
	local scene = stage:CreateTexture(nil, "BACKGROUND", nil, -8)
	scene:SetAllPoints()
	scene:SetTexture(MEDIA .. "Scene")
	scene:SetTexCoord(left or 0, right or 1, top or 0, bottom or 1)
end

-- Plain ground in the world's colours, for the small pictures: leaves would vie with the borders and words shown there.
local WORLD = { { 0.075, 0.085, 0.055 }, { 0.17, 0.155, 0.1 } } -- bottom and top
local function World(stage)
	local world = stage:CreateTexture(nil, "BACKGROUND", nil, -8)
	world:SetAllPoints()
	world:SetColorTexture(1, 1, 1, 1)
	local bottom, top = WORLD[1], WORLD[2]
	Q.Paint.Gradient(world, "VERTICAL", bottom[1], bottom[2], bottom[3], 1, top[1], top[2], top[3], 1)
end

-- The colour of a quest's title by its difficulty (Enum.RelativeContentDifficulty, 0 to 4): the theme's own, the game's,
-- or where the client can't say, the quest log's usual one.
local DIFFICULTIES = { [0] = { r = 0.5, g = 0.5, b = 0.5 }, { r = 0.25, g = 0.75, b = 0.25 }, { r = 1, g = 0.82, b = 0 },
	{ r = 1, g = 0.5, b = 0.25 }, { r = 1, g = 0.1, b = 0.1 } }
local function DifficultyColor(rate)
	if Q.HasThemeColor("difficulty" .. rate) then
		return Q.Color("difficulty" .. rate)
	end
	local ok, color = pcall(GetDifficultyColor, rate)
	if ok and type(color) == "table" and Q.Readable(color.r) and Q.Readable(color.g) and Q.Readable(color.b) then
		return color
	end
	return DIFFICULTIES[rate]
end
O.Scene, D.DifficultyColor = Scene, DifficultyColor

------------------------------------------------------------------------------------------------------------------------
-- The lines
------------------------------------------------------------------------------------------------------------------------
-- The tracker in the window, short enough to stand over the list of pages. Every part there is a setting for shows at least once. Zones are area ids, quests and items go by the names
-- D.PreviewQuest and D.PreviewItem have for them. `rate` is a quest's difficulty, and `letter` what stands behind its level;
-- a zone's `count` is only for one whose quests aren't here.
O.LINES = {
	{ "head" },
	{ "zone", 28, here = true },
	{ "quest", 5537, 57, rate = 2, focused = true, searched = true },
	{ "goal", 14619, 9, 15, searched = true },
	{ "quest", 211, 60, rate = 3, party = true, letter = "+", pointed = true },
	{ "goal", 17114, 0, 1, pointed = true },
	{ "quest", 97986, 57, rate = 2, complete = true },
	{ "goal", "Skeletal Flayer", 8, 8, complete = true }, -- there while finished quests aren't only their name
	{ "quest", 5846, 58, rate = 2, untracked = true, letter = "D" },
	{ "also" }, -- with Quests from other zones on, and then this one is no longer in its own (`visitor`)
	{ "quest", 6028, 52, rate = 1, complete = true, visitor = 618 },
	{ "zone", 139, closed = true, count = 2 },
	{ "zone", 618, closed = true, count = 2 }, -- two, so it stays when one of them is under "Also here": Zone spacing shows only between folded zones
}
local HEADER = 26 -- how tall the title bar is on the tracker (Frame.lua)
local PAD = 6 -- between the list and the edge of the panel, at the usual padding
local TOP = 23 -- how far down its place in the window its own list starts: always there, whatever is changed, but for one that is taller
local LIFT = 8 -- than usual: that goes up by as much as this, to stay in the middle
local EDGE = 3 -- how much room its border needs outside the panel
-- The Quests title, from the top of the list: its middle, and where the first line starts; on its own, and with a line from edge to edge.
local HEAD = { 13, 32 }
local THEME_HEAD = { 10.2, 26 }
local MATCHED = 4 -- the letters marked while the colour for them is open, as if they were being searched for
local ICON = 0.625 -- how wide the ring of a quest icon is, for the setting's number
local LIGHTER = 0.35 -- how much whiter the words of a quest under the mouse are

-- What the background and the border are drawn from (Sample:DrawPanel), and what else is only a theme's art (Sample:DrawDress). Everything
-- else in a look is for the lines on them.
local PANEL, ART = {}, { titlePicture = true, framedTitle = true, framedFill = true, headMap = true, showHeadMap = true, questMap = true, showQuestMap = true, effect = true, effectStrength = true, effectPlace = true,
	focusEffect = true }
for _, key in ipairs({ "backdrop", "background", "opacity", "pictureOpacity", "border",
	"borderFinish", "borderWeight", "cornerSize", "padding", "framedTitle" }) do
	PANEL[key] = true
end
-- Of those, what the lines stand by: they go to the border, and the last heading ends at it; and a heading with a map has more room over it.
local SHAPE = { backdrop = true, border = true, borderWeight = true, cornerSize = true, padding = true, framedTitle = true, showHeadMap = true }
-- The other settings that the lines are drawn from. (Scale is how large all of it is, and Animation speed shows nothing on it.)
local LINE_KEYS = { "grouping", "currentFirst", "alsoHere", "questSort", "completeOrder", "foldComplete", "showUntracked", "levels", "questType",
	"party", "zoneLanguage", "searchStyle", "colorSearch", "questCount", "countShade", "alwaysShowIcons", "superFocus" }
-- The small pictures are of the usual tracker: they show a look, and not the sizes and gaps the player gave theirs.
local USUAL = {}
for _, key in ipairs(LINE_KEYS) do
	USUAL[key] = Q.defaults[key]
end
function O.UsualLook(values)
	for _, list in ipairs({ Q.SIZE_KEYS, Q.PRESET_KEYS }) do
		for _, key in ipairs(list) do
			values[key] = Q.defaults[key]
		end
	end
	return Q.Resolve(Q.ThemeKey(), values)
end

local Sample = {}
Sample.__index = Sample

-- How far each part of it is over its frame, in levels: two panels one over the other, two sets of a theme's art, each with the effects on it
-- between its bands and its title picture; the effect on a quest, the lines, what goes over their words, and the places to click.
local PANELS, DRESS, DRESSES, TITLE, FOCUS = 1, 3, 5, 4, 13
local LIST, OVER_WORDS, OVER_EFFECT, SPOTS = 20, 28, 31, 36

------------------------------------------------------------------------------------------------------------------------
-- What dissolves
------------------------------------------------------------------------------------------------------------------------
-- The page's own sample has two of what is under its lines, one over the other. As its look becomes another one, the other of the two is
-- drawn in that and comes over what there was, all of it together. pair.top is the one with the look in use; each has its `frames`, and
-- `solid`, how little shows through it. `what` says which it is of: Sample:New<what>(index) makes one, Sample:Draw<what>(one) draws one in the
-- look that is on, and Sample:Rest<what>(one) stops one that no longer shows.
local Pair = {}
Pair.__index = Pair
local function NewPair(sample, what, fades)
	return setmetatable({ sample = sample, what = what, fades = fades, at = 1 }, Pair)
end

function Pair:Show(one, alpha)
	one.alpha = alpha
	for _, frame in ipairs(one.frames) do
		frame:SetAlpha(alpha)
		frame:SetShown(alpha > 0)
	end
end

function Pair:Mix()
	-- How much of the second shows. The first, under it, goes as the second comes, but by less: what is under the second shows through it
	-- only as far as that isn't solid, and together they must never be fainter than either.
	local mix
	mix = M.Spring(function(share)
		if self.wanted and share ~= mix.to and math.abs(share - mix.to) < 0.08 then
			mix:Go(mix.to, true) -- as good as there, and another one waits
			return
		end
		self:Show(self[1], share < 1 and (1 - share) / (1 - self[2].solid * share) or 0)
		self:Show(self[2], share)
	end, 0.004, 0)
	function mix.done()
		self.sample["Rest" .. self.what](self.sample, self[3 - self.at])
		local wanted = self.wanted
		self.wanted = nil
		if wanted then
			self:Go(unpack(wanted))
		end
	end
	return mix
end

-- Draws `look`. `key` is what makes another of it: with the same key what is there is only drawn again. One asked for while two others
-- are at that waits its turn, a tenth of a second at most.
function Pair:Go(look, key)
	local now, other = self[self.at], self[3 - self.at]
	self.wanted = nil
	if not now then
		now = self.sample["New" .. self.what](self.sample, 1)
		self[1], self.top, now.alpha = now, now, 1
	elseif self.fades and now.key ~= key then
		if self.mix and self.mix:Moving() and other.key ~= key then
			self.wanted = { look, key }
			return
		end
		self.at = 3 - self.at
		now = other or self.sample["New" .. self.what](self.sample, self.at)
		self[self.at], self.top = now, now
		self.mix = self.mix or self:Mix()
		self:Show(now, now.alpha or 0)
	end
	now.key, now.look = key, look
	self:Again()
	if self.mix then
		self.mix:Go(self.at - 1)
	end
end

-- Draws the one in use again, as the lines are now.
function Pair:Again()
	if self.top then
		self.sample:In(self.top.look, self.sample["Draw" .. self.what], self.sample, self.top)
	end
end

-- Runs draw(...) in `look`, and as if the settings in sample.other were the saved ones.
function Sample:In(look, draw, ...)
	if self.other then
		Q.WithSettings(self.other, Q.WithLook, look, draw, ...)
	else
		Q.WithLook(look, draw, ...)
	end
end

function Sample:Words(size, x, y, stop, justify)
	local text = Text(self.list, "GameFontHighlight")
	text:SetWordWrap(false)
	text:SetJustifyH(justify or "LEFT")
	At(text, self.list, x, y):SetWidth(stop - x)
	text.size, text.x, text.stop = size, x, stop
	self.texts[#self.texts + 1] = text
	return text
end

local function Tint(text, color, edge)
	Q.Font(text, text.size, Q.TextEdge(edge))
	text:SetTextColor(color.r, color.g, color.b, 1)
end

-- The first few letters of a name in any language, and the rest of it.
local function Split(name, count)
	local stop = 0
	for letter in name:gmatch("[^\128-\191][\128-\191]*") do
		if count == 0 then
			break
		end
		stop, count = stop + #letter, count - 1
	end
	return name:sub(1, stop), name:sub(stop + 1)
end

D.Split = Split

local function Lighter(color)
	return { r = color.r + (1 - color.r) * LIGHTER, g = color.g + (1 - color.g) * LIGHTER, b = color.b + (1 - color.b) * LIGHTER }
end

-- Writes `before` and a name, only as wide as they are, so what can be clicked ends where they do. `text.strip` is a line
-- a search finds something in: its first letters are marked while the sample shows one, the way T.MarkSearch and its
-- strips do on the list.
function Sample:Write(text, color, before, name)
	Tint(text, color)
	local words, strip = before .. name, text.strip
	text:SetWidth(0) -- its own width, to measure it
	if strip then
		local letters = Q.db.searchStyle == "letters"
		strip:SetShown(self.searched and not letters)
		if self.searched then
			local first, rest = Split(name, MATCHED)
			local mark = Q.Color("colorSearch")
			text:SetText(before)
			local from = text:GetStringWidth()
			text:SetText(before .. first)
			strip:SetColorTexture(mark.r, mark.g, mark.b, T.MARK_ALPHA)
			strip:SetPoint("TOPLEFT", text, from - 1, 0)
			strip:SetSize(text:GetStringWidth() - from + 2, text:GetStringHeight())
			words = before .. (letters and T.Hex(mark) or "|cffffffff") .. first .. "|r" .. rest
		end
	end
	text:SetText(words)
	local width = math.min(text.stop - text.x, math.ceil(text:GetStringWidth()) + 1)
	text:SetWidth(width)
	return width
end

-- A button on the sample for the setting `key`; `also` is another one that colours the same thing. `level` puts it over the ones it lies
-- on.
function Sample:Spot(key, x, y, width, height, also, level)
	if not self.open then
		return
	end
	local spot = At(CreateFrame("Button", nil, self.over), self.over, x, y, width, height)
	spot:SetFrameLevel(self.over:GetFrameLevel() + (level or 4))
	spot.key, spot.also = key, also
	spot:SetScript("OnEnter", function()
		self.point(spot.key)
	end)
	spot:SetScript("OnLeave", function()
		self.point()
	end)
	M.Press(spot, function()
		self.open(spot.key)
	end)
	self.spots[#self.spots + 1] = spot
	return spot
end

-- Each kind of line: puts itself on the list and adds how it is painted to sample.paints. Its words start at the top of self.list, the
-- line's own frame, which goes where the tracker would have it (Sample:Rows). Returns the words, and what else makes the line taller.
local Make = {}

-- How many of those at the right are there without the mouse; the number of quests stands beside them.
local function ButtonsKept()
	return Q.db.alwaysShowIcons and (Q.db.superFocus and 3 or 2) or 0
end

-- The Quests bar's buttons, on both sides of its word: they show while the setting has them always there, or while the mouse is on a
-- setting for them.
local LEFT_BUTTONS, RIGHT_BUTTONS = { "pin", "expand", "search" }, { "lock", "cog", "focus" }
local BUTTON, BUTTON_GAP, MINUS = 18, 5, 18 -- the last: from the right to the first of them, past the minimise button
local function HeadButtons(self, list)
	local holder, buttons = CreateFrame("Frame", nil, list), {}
	holder:SetAllPoints()
	for side, names in ipairs({ LEFT_BUTTONS, RIGHT_BUTTONS }) do
		for index, name in ipairs(names) do
			local button = holder:CreateTexture(nil, "ARTWORK")
			button:SetSize(F.TITLE_ART_SIZE, F.TITLE_ART_SIZE)
			local far = (index - 1) * (BUTTON + BUTTON_GAP) + BUTTON / 2
			button:SetPoint("CENTER", list, "TOPLEFT", side == 1 and self.left + 6 + far or self.right - MINUS - BUTTON_GAP - far, 0)
			buttons[name] = button
		end
	end
	local shown = M.Spring(function(alpha)
		holder:SetAlpha(alpha)
		holder:SetShown(alpha > 0)
	end, 0.01)
	return function()
		for name, button in pairs(buttons) do
			F.DrawTitleIcon(button, name)
		end
		for index, name in ipairs(RIGHT_BUTTONS) do
			buttons[name]:SetPoint("CENTER", list, "TOPLEFT", self.right - MINUS - F.TitleInset() - index * (BUTTON_GAP + BUTTON) + BUTTON / 2, 0)
		end
		buttons.focus:SetShown(Q.db.superFocus)
		buttons.pin:SetShown(Q.db.grouping)
		buttons.expand:SetShown(Q.db.grouping)
		buttons.search:SetPoint("CENTER", list, "TOPLEFT", self.left + 6 + (Q.db.grouping and 2 or 0) * (BUTTON + BUTTON_GAP) + BUTTON / 2, 0)
		shown:Go((Q.db.alwaysShowIcons or self.buttons) and 1 or 0, not self.look)
	end
end

-- `folded`: that of a minimised tracker, with nothing under it and no buttons.
function Make.head(self, line)
	self.folded = line.folded
	local list, left, width = self.list, self.left, self.right - self.left
	local title = self:Words(14, left, 0, self.right, "CENTER") -- its line is as high as the letters, round the title's middle
	title:SetText(Q.Text("TRACKER_HEADER_QUESTS", Q.Text("QUESTS_LABEL", "Quests")))
	title:ClearAllPoints()
	title:SetPoint("CENTER", list, "TOPLEFT", (left + self.right) / 2, 0)
	local picture = self:Spot("titlePicture", left, -14, width, 26, nil, 3)
	local word = self:Spot("colorHead", 0, -9, 1, 18)
	local over = self.over
	local minimize = not line.folded and list:CreateTexture(nil, "ARTWORK") or nil
	if minimize then
		minimize:SetSize(F.TITLE_ART_SIZE, F.TITLE_ART_SIZE)
		minimize:SetPoint("CENTER", list, "TOPLEFT", self.right - 10, 0)
	end
	local bar = At(CreateFrame("Frame", nil, list), list, left, -HEAD[1], width, 26)
	local plate = F.NewTitlePlate(list, bar)
	-- How many quests are in the log, which gives way to the buttons as they come; a short line runs out with them.
	local count, counted, run
	if self.open then
		count = F.NewLogCount(list)
		counted = M.Spring(function(alpha)
			F.FadeLogCount(count, alpha)
		end, 0.01)
		run = M.Spring(function(share)
			plate:To("grown", share)
		end, 0.01)
	end
	local PaintButtons = self.open and HeadButtons(self, list) or nil
	table.insert(self.paints, function(look)
		Tint(title, Q.Color("colorHead"), "titleEdge")
		if word then
			local wide = math.ceil(title:GetStringWidth()) + 12
			At(word, over, (left + self.right - wide) / 2, -9, wide, 18)
			picture:SetShown(look.own ~= nil or look.theme == "original")
		end
		if PaintButtons then
			PaintButtons()
		end
		if minimize then
			F.DrawTitleIcon(minimize, "minus")
			minimize:SetPoint("CENTER", list, "TOPLEFT", self.right - 10 - F.TitleInset(), 0)
		end
		if count then
			local number, most = F.LogCount()
			F.PaintLogCount(count, number or 23, most or 40)
			count:SetPoint("RIGHT", list, "TOPLEFT", self.right - F.COUNT_RIGHT - F.TitleInset() - ButtonsKept() * F.BUTTON_STEP, 0)
			counted:Go(Q.db.questCount and (Q.db.alwaysShowIcons or not self.buttons) and 1 or 0)
			run:Go(self.buttons and 1 or 0)
		end
		local style = F.TitleStyle()
		plate:Paint(style, style and F.TitleColor(style)) -- a border and a background have their line drawn with the bands (Sample:Dress)
	end)
	return title
end

function Make.zone(self, line, part)
	local list, left, right = self.list, self.left, self.right
	local name, count = self:Words(15, left + 18, 0, right - 20), self:Words(10, right - 20, 0, right - 2, "RIGHT")
	count:ClearAllPoints()
	local arrow = list:CreateTexture(nil, "ARTWORK")
	arrow:SetSize(10, 10)
	if Q.HasAtlas("common-dropdown-icon-next") then
		arrow:SetAtlas("common-dropdown-icon-next")
	else
		arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	end
	arrow:SetRotation(part.open and -math.pi / 2 or 0)
	arrow:SetPoint("CENTER", name, "LEFT", -9, 0)
	local zone = { qcHere = line.here, HeaderText = name, qcChevron = arrow } -- as T.PaintZone knows a heading
	local rule = list:CreateTexture(nil, "ARTWORK")
	rule:SetHeight(1)
	part.rule = rule
	rule:SetPoint("TOPLEFT", name, "BOTTOMLEFT", -16, -4)
	-- Behind it its map, and behind its quests theirs (Sample:PlaceMaps): under the places of what stands on them.
	part.behind, part.under = self:Spot("headMap", 0, 0, 1, 1, nil, 3), self:Spot("questMap", 0, 0, 1, 1, nil, 3)
	local spot = self:Spot("colorZone", left, -2, 1, 23)
	if spot then
		spot.words = name
		part.behind.around, part.under.around = part.behind, part.under
	end
	self:Spot("colorCount", right - 16, -2, 18, 20)
	table.insert(self.paints, function(look)
		local color = T.ZoneColor(zone)
		name.size = self.sizes.zone
		Q.ZoneFont(name, name.size, Q.TextEdge("zoneEdge"), GameFontHighlight)
		name:SetText(Q.ZoneLabel("zone:" .. line[2]))
		T.PaintZone(zone, color)
		if spot then
			spot:SetWidth(18 + math.ceil(name:GetStringWidth()) + 8)
		end
		count:SetPoint("RIGHT", name, "LEFT", self.last - left - 20, 0)
		rule:SetWidth(self.last - left - 2)
		count:SetText(part.count)
		Tint(count, Q.Color("colorCount"), "zoneEdge")
		rule:SetShown(not (F.ThemeArt() or line.unseen)) -- in those a heading is a band (Sample:Dress)
		name:SetAlpha(line.unseen and 0 or 1) -- where a picture's edge would cut it
		rule:SetColorTexture(color.r, color.g, color.b, T.RULE_ALPHA)
	end)
	return name
end

function Make.also(self)
	local line = T.NewAlsoLine(self.list)
	line:SetPoint("LEFT", self.list, "TOPLEFT", self.left, 0)
	line:SetPoint("RIGHT", self.list, "TOPLEFT", self.right, 0)
	self.texts[#self.texts + 1] = line.words -- its colour goes over into another look's with the rest
	local spot, over = self:Spot("alsoHere", 0, 0, 1, 18), self.over
	table.insert(self.paints, function()
		line:Draw()
		if spot then
			local wide = math.ceil(line.words:GetStringWidth()) + 16
			At(spot, over, (self.left + self.right - wide) / 2, -9, wide, 18)
		end
	end)
	return line.words
end

function Make.quest(self, line, part)
	local list, left, right = self.list, self.left, self.right
	local title = self:Words(13, left + 28, 0, right)
	title.strip = line.searched and Solid(list, "BACKGROUND", C.white)
	local spot = self:Spot(line.complete and "colorDone" or line.untracked and "colorUntracked" or "colorTitle", left + 25, -2.5, 10, 17.5)
	local slot = CreateFrame("Frame", nil, list)
	slot:SetPoint("CENTER", title, "LEFT", -15, 0)
	local icon = T.NewPoiArt(slot)
	local iconSpot = self:Spot("poiStyle", left + 2, -3, 22, 19, line.untracked and "colorUntracked")
	local badge = line.party and Q.Party.CreatePreview(list)
	local badgeSpot = badge and self:Spot("colorBadge", right, -4, 10, 21)
	local over = self.over
	part.slot, part.id, part.badge = slot, line[2], badge or nil
	function part.DrawIcon(art, focused, size)
		art:Draw(T.PoiStyle(), { complete = line.complete, untracked = line.untracked, focused = focused }, size)
	end
	-- What stands in for the quest where its untracked marker is put.
	local quest = line.untracked and At(CreateFrame("Frame", nil, list), list, left + 28, 0, right - left - 29, 14)
	if quest then
		quest.qcName = title
	end
	local markerSpot = quest and self:Spot("colorUntracked", right, -2.5, 10, 17.5)
	table.insert(self.paints, function(look)
		local db, color, right = Q.db, nil, self.last
		title.size, title.x = self.sizes.quest, left + self.sizes.offset
		At(title, list, title.x, 0)
		if line.complete then
			color = Q.CompleteColor()
		else
			color = Q.Get("difficulty") and DifficultyColor(line.rate) or Q.Color("colorTitle")
		end
		title.stop = right
		if badge then
			badge:SetShown(db.party)
			badge:ShowStyle(Q.Get("badgeStyle") or Q.defaults.badgeStyle)
			local width = db.party and badge:GetWidth() + 5 or 0
			title.stop = right - width
		end
		if quest then
			local style = T.MarkerStyle()
			if style == "dim" then
				color = T.DimTitle(color)
			end
			quest:SetWidth(right - left - 29)
			T.PlaceMarker(quest, style and style ~= "dim" and 0 or nil, style)
			local marker = quest.qcMarker
			local width = marker and marker:GetWidth() or 0
			title.stop = marker and right - width - 5 or right
			if markerSpot then
				markerSpot:SetShown(marker ~= nil)
				At(markerSpot, over, right - width - 3, -2.5, width + 4, 17.5)
			end
		end
		local name = D.PreviewQuest(line[2])
		if line.complete then
			name = ("%s (%s)"):format(name, Q.ReadText(COMPLETE) or "Complete")
		end
		local level = db.levels and ("[%d%s] "):format(line[3], db.questType and line.letter or "") or ""
		local width = self:Write(title, line.pointed and self.hover and Lighter(color) or color, level, name)
		if quest and quest.qcMarker then -- the name has its size only now
			quest.qcMarker.qcRight = nil
			T.PlaceTag(quest.qcMarker, quest, 0)
		end
		if badge then -- level with the name, as on the tracker (P.Place)
			local middle, tall, room = Q.Party.Middle(title), badge:GetHeight(), right - title.stop
			badge:SetPoint("RIGHT", list, "TOPLEFT", right - 1, -middle)
			if badgeSpot then
				badgeSpot:SetShown(db.party)
				At(badgeSpot, over, right - room + 2, middle - tall / 2 - 2, math.max(1, room - 1), tall + 4)
			end
		end
		if spot then
			At(spot, over, title.x - 3, -2.5, width + 5, title.size + 4.5)
		end
		local size = T.PoiSize() * ICON
		local far = T.POI_GAP + size / 2 + 0.5 -- from the middle of the icon to the title
		slot:SetSize(size, size)
		slot:SetPoint("CENTER", title, "LEFT", -far, 0)
		slot:SetShown(T.PoiShown())
		icon:SetShown(T.PoiShown())
		if T.PoiShown() then
			part.DrawIcon(icon, self.quest == part, size)
		end
		if iconSpot then
			iconSpot:SetShown(T.PoiShown())
			At(iconSpot, over, title.x - far - size / 2 - 3.5, 6.5 - size / 2 - 2, size + 7, size + 4)
		end
	end)
	return title
end

function Make.goal(self, line, part)
	local list, left, right = self.list, self.left, self.right
	local have, need = line[3], line[4]
	local done = have == need
	local text = self:Words(13, left + 38, 0, right)
	text.strip = line.searched and Solid(list, "BACKGROUND", C.white)
	local dash, check, bar
	if done and not line.complete then -- a finished quest's are only words, in its colour
		check = list:CreateTexture(nil, "ARTWORK")
		check:SetSize(15, 15)
		check:SetAtlas("ui-questtracker-tracker-check")
	else
		dash = self:Words(13, left + 28, 0, left + 38)
		dash:SetText("-")
	end
	local spot = self:Spot(line.complete and "colorDone" or "colorObjective", left + 25, -2, 10, 17)
	local barSpot
	if have > 0 and not done then
		bar = Q.NewProgressBar(list)
		barSpot = self:Spot("colorBar", left + 35, 14, right - left - 40, 9)
	end
	local over = self.over
	table.insert(self.paints, function(look)
		local x = left + self.sizes.offset
		local right = self.last
		text.size, text.x, text.stop = self.sizes.goal, x + 10, right
		At(text, list, text.x, 0)
		if check then
			At(check, list, x - 7, -1)
		end
		if bar then
			local shown = Q.Get("bars") and true or false
			bar:SetShown(shown)
			bar:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -self.sizes.barGap)
			bar:SetSize(math.max(1, right - text.x - 8), self.sizes.bar)
			if barSpot then
				barSpot:SetShown(shown)
				At(barSpot, over, text.x - 3, text.size + self.sizes.barGap - 3, right - text.x + 1, self.sizes.bar + 6)
			end
		end
		local color = Q.Color("colorObjective")
		if done then -- a finished goal is in the Finished quests colour, but a theme shades it in a quest still under way
			color = look.own and not line.complete and Q.Color("goalDone") or Q.CompleteColor()
		end
		if line.pointed and self.hover then
			color = Lighter(color)
		end
		if dash then
			dash.size = text.size
			At(dash, list, x, 0)
			Tint(dash, color)
		end
		local count = ("%d/%d "):format(have, need)
		local name = type(line[2]) == "number" and D.PreviewItem(line[2]) or line[2]
		local width = self:Write(text, color, done and count or T.MarkGoal(count, true), name)
		if spot then
			At(spot, over, x - 3, -2, width + 18, text.size + 4)
			spot.key = done and not look.own and "colorDone" or line.complete and "colorDone" or "colorObjective"
		end
		if bar then
			bar.sample = look
			Q.SetBarProgress(bar, "sample", have, need, false)
		end
	end)
	return text, bar
end

-- Builds one on `stage`, `scale` times the tracker's size: `lines` on a panel at least `margin` in from the stage's edges. `point` and
-- `open` are for its buttons, each called with a setting; without them it is only to look at, on ground of its own; a title bar alone is on the page's.
function O.NewSample(stage, lines, scale, margin, point, open)
	if not open and not lines[1].folded then
		World(stage)
	end
	stage:SetClipsChildren(true)
	local self = setmetatable({ paints = {}, spots = {}, texts = {}, zones = {}, lines = {}, groups = {}, margin = margin,
		point = point, open = open, scale = scale, other = not open and USUAL or nil }, Sample)
	local frame = CreateFrame("Frame", nil, stage)
	frame:SetScale(scale)
	frame:SetPoint("TOPLEFT") -- where Sample:Lift moves it
	frame:SetPoint("BOTTOMRIGHT")
	self.width, self.room = stage:GetWidth() / scale, stage:GetHeight() / scale
	self.left, self.right = margin + PAD, self.width - margin - PAD -- `last`: where its lines end, which is sooner beside a scroll bar
	self.window, self.frame = stage, frame
	self.panel = NewPair(self, "Panel", open)
	self.dress = NewPair(self, "Dress", open)
	local list, over = CreateFrame("Frame", nil, frame), CreateFrame("Frame", nil, frame)
	list:SetAllPoints()
	list:SetFrameLevel(frame:GetFrameLevel() + LIST)
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + SPOTS)
	self.list, self.over = list, over
	-- Under every other button: the border just outside and inside the panel's edge, the background within, and on that what moves.
	self.borderSpot = self:Spot("borderFinish", 0, 0, 1, 1, nil, 1)
	self.panelSpot = self:Spot("background", 0, 0, 1, 1, nil, 2)
	self.effectSpot = self:Spot("effect", 0, 0, 1, 1, nil, 3)
	if open then
		self.borderSpot.around, self.panelSpot.around = self.borderSpot, self.borderSpot
		self.effectSpot:Hide()
	end
	local quest, group -- the one that the goals which follow are of, and the zone it is in
	for index, line in ipairs(lines) do
		local part = { kind = line[1], line = line, order = index, open = not line.closed, list = CreateFrame("Frame", nil, list),
			over = CreateFrame("Frame", nil, over) }
		if part.kind == "zone" then
			group = { zone = part, quests = {} }
			self.groups[#self.groups + 1] = group
		elseif part.kind == "quest" then
			quest = part
			quest.goals = {}
			if group and line.visitor then
				group.visitor = quest
			elseif group then
				group.quests[#group.quests + 1] = quest
			end
		elseif part.kind == "also" then
			quest = nil
			if group then
				group.also = part
			end
		elseif part.kind == "goal" then
			quest.goals[#quest.goals + 1] = part
		end
		part.quest = (part.kind == "quest" or part.kind == "goal") and quest or nil
		self.quest = line.focused and part or self.quest
		self.pointed = line.pointed and part.kind == "quest" and part or self.pointed
		At(part.list, list, 0, 0, self.width, 1) -- somewhere, for what is on it to have a size; Sample:Stand puts it in its place
		At(part.over, over, 0, 0, self.width, 1)
		self.list, self.over = part.list, part.over
		part.text, part.bar = Make[line[1]](self, line, part)
		if part.kind == "zone" then
			part.row = CreateFrame("Frame", nil, list)
		end
		self.lines[index] = part
	end
	self.list, self.over = list, over
	-- Its lines, and where the list ends, on their way (M.Rows). What is round them follows, but for while it is drawn anyway (Sample:Paint).
	self.foot = {}
	local all = { unpack(self.lines) }
	all[#all + 1] = self.foot
	self.places = M.Rows(all, function(part, y, alpha)
		self:Stand(part, y, alpha)
	end, function()
		self:In(self.look, self.Around, self)
	end)
	return self
end

-- Another size of all of it (Scale), in a stage that was given that size.
function O.ScaleSample(self, scale)
	self.scale = scale
	self.frame:SetScale(scale)
	self.room = self.window:GetHeight() / scale
	self.stale = true -- it is painted next
end

------------------------------------------------------------------------------------------------------------------------
-- Which lines there are, and where they go
------------------------------------------------------------------------------------------------------------------------
-- The quests of one zone as the tracker sorts them (Tracker.lua, SortFinished), without those it doesn't list.
local function Sorted(quests)
	local db, list = Q.db, {}
	for _, quest in ipairs(quests) do
		if db.showUntracked or not quest.line.untracked then
			list[#list + 1] = quest
		end
	end
	local moves, easy = db.completeOrder ~= "none", db.questSort == "easy"
	table.sort(list, function(one, other)
		local a, b = one.line, other.line
		if moves and not a.complete ~= not b.complete then
			return (a.complete == true) == (db.completeOrder == "top")
		elseif db.questSort ~= "none" and a.rate ~= b.rate then
			return (a.rate < b.rate) == easy
		elseif db.questSort ~= "none" and a[3] ~= b[3] then
			return (a[3] < b[3]) == easy
		end
		return one.order < other.order
	end)
	return list
end

-- Which lines show, one under the other, into sample.shown; the zones among them into sample.zones, for their bands.
function Sample:Arrange()
	local db, shown, groups = Q.db, {}, {}
	local function Add(part)
		shown[#shown + 1] = part
	end
	if self.lines[1].kind == "head" then
		Add(self.lines[1])
	end
	for index, group in ipairs(self.groups) do
		groups[index] = group
	end
	if db.grouping then
		table.sort(groups, function(a, b)
			local here, there = a.zone.line.here, b.zone.line.here
			if db.currentFirst and here ~= there then
				return here == true
			end
			return Q.ZoneLabel("zone:" .. a.zone.line[2]) < Q.ZoneLabel("zone:" .. b.zone.line[2])
		end)
	else
		local all = { quests = {} }
		for _, group in ipairs(groups) do
			for _, quest in ipairs(group.quests) do
				table.insert(all.quests, quest)
			end
		end
		groups = { all }
	end
	local visitor -- the quest from another zone, while the setting for those is on; a picture is only of what is in it
	for _, group in ipairs(groups) do
		visitor = visitor or (not self.open or db.alsoHere) and group.visitor
	end
	wipe(self.zones)
	for _, group in ipairs(groups) do
		local quests = Sorted(group.quests)
		if group.zone then
			local zone = group.zone
			if visitor and group.visitor == visitor then
				quests[#quests + 1] = visitor
			end
			zone.count = zone.line.count or #quests
			if visitor and visitor.line.visitor == zone.line[2] then
				zone.count = zone.count - 1
			end
			if zone.count > 0 then
				Add(zone)
				self.zones[#self.zones + 1] = { row = zone.row, rule = zone.rule, open = zone.open, name = "zone:" .. zone.line[2], here = zone.line.here }
			end
		end
		for _, quest in ipairs(quests) do
			if quest == visitor then
				Add(group.also)
			end
			Add(quest)
			for _, goal in ipairs(quest.goals) do
				if not (goal.line.complete and db.foldComplete) then
					Add(goal)
				end
			end
		end
	end
	self.shown = shown
end

-- How far down each line's words start, by its number, in the look in use, the way the tracker spaces its rows (Tracker.lua, LayoutContents;
-- TrackerZones.lua, StyleZone); last, how far down the list ends. Only those that show have one.
function Sample:Rows()
	local sizes, theme = self.sizes, F.ThemeArt() ~= nil
	local gaps = sizes.gaps
	local head = theme and THEME_HEAD or HEAD
	local ys, y = {}, head[2]
	local open, first = nil, true -- the zone above shows its quests; this quest is the first under it
	local zones = 0
	local start -- where the quest being laid out starts
	local function EndQuest()
		if start then
			y = math.max(y, start + sizes.least)
			start = nil
		end
	end
	self.shape = F.ReadShape(self.shape or {})
	for _, part in ipairs(self.shown) do
		local index, height = part.order, part.text:GetStringHeight()
		if part.kind == "head" then
			ys[index] = (self.folded and self.room / 2 - self:Start() or head[1]) + self.shape.drop / 2 -- alone, it is in the middle
		elseif part.kind == "zone" then
			EndQuest()
			zones = zones + 1
			if zones > 1 then
				y = y + (open and gaps.after or gaps.folded)
			end
			local tall = theme and math.max(height, gaps.band) or height + 7
			ys[index] = y + (theme and (tall - height) / 2 or 0)
			part.top, part.tall = y - ys[index], tall
			y, open, first = y + tall, part.open, true
		elseif part.kind == "also" then
			EndQuest()
			y = y + T.ALSO_ROOM
			ys[index] = y + gaps.quest - T.ALSO_MIDDLE
		elseif part.kind == "quest" then
			EndQuest()
			if not first then
				y = y + gaps.quest
			elseif theme or zones > 0 then
				y = y + gaps.zone
			end
			start, first = y, false
			ys[index] = y
			y = y + height
		else
			y = y + sizes.spacing
			ys[index] = y
			y = y + height + (part.bar and Q.Get("bars") and sizes.barGap + sizes.bar or 0)
		end
	end
	EndQuest()
	ys[#self.lines + 1] = y + F.ListFoot(self.shape, self.shown[#self.shown].kind == "zone")
	return ys
end

-- The sizes and gaps the lines have in the look in use: the tracker's own.
function Sample:Measure()
	local db = Q.db
	local gaps = F.Spacing()
	self.sizes = { gaps = gaps, zone = math.max(Q.Get("zoneSize"), Q.Get("fontSize") + 1), quest = Q.Get("fontSize"), goal = Q.Get("fontSize"),
		spacing = Q.Get("spacing"), barGap = Q.Get("barGap"), bar = Q.Get("barHeight"), least = T.PoiShown() and T.PoiMinRow() or 0,
		offset = T.QuestOffset(db.grouping), icon = T.PoiSize() }
end

-- Lays a frame round the quest `part`, `room` units clear of it above and below.
function Sample:Round(frame, parent, part, room)
	At(frame, parent, self.left, part.y - room, self.right - self.left, part.ends - part.y + 2 * room)
end

-- Where its list starts. The window's own always starts at the same place on the screen; a picture's starts at its top, and its panel fills it.
function Sample:Start()
	return self.open and TOP / self.scale or self.margin + PAD
end

-- Puts one of its lines at `y`, or its foot.
function Sample:Stand(part, y, alpha)
	if part == self.foot then
		self.start = self:Start()
		self.tall = self.open and y - self.start or self.room - 2 * self.start
		return
	end
	part.y = y
	At(part.list, self.list, 0, part.y)
	At(part.over, self.over, 0, part.y)
	part.list:SetAlpha(alpha)
	part.list:SetShown(alpha > 0 and not part.line.bare) -- of a bare heading there is only the band
	part.over:SetShown(alpha > 0.5)
	if part.row then
		At(part.row, self.list, self.left, part.y + (part.top or 0), self.right - self.left, part.tall or 1)
	end
end

-- Moves all of it up when its panel, `y` down and `height` tall, needs the room. self.Fits(fits) is told whether the foot of that is in view.
function Sample:Lift(y, height)
	local up = math.max(0, math.min(LIFT / self.scale, y - EDGE, y + (height - self.room) / 2))
	self.frame:SetPoint("TOPLEFT", 0, up)
	self.frame:SetPoint("BOTTOMRIGHT", 0, up)
	self.Fits(y + height - up <= self.room - EDGE)
end

-- What goes round several of them, and then the panel, the theme's art and the light of the mouse.
function Sample:Around()
	for _, part in ipairs(self.shown) do
		if part.quest then
			part.quest.ends = part.y + part.text:GetStringHeight() + (part.bar and Q.Get("bars") and self.sizes.barGap + self.sizes.bar or 0)
		end
	end
	if self.quest then
		self.focused = self.focused or CreateFrame("Frame", nil, self.list) -- round the quest your arrow points to
		self:Round(self.focused, self.list, self.quest, 0)
	end
	self.box = self.box or CreateFrame("Frame", nil, self.list) -- where the tracker's frame would be
	At(self.box, self.list, self.left, self.start, self.right - self.left, self.tall)
	if self.scroll then
		self:PlaceScroll()
	end
	if self.painting then
		return
	end
	self:PlaceMaps()
	for _, panel in ipairs(self.panel) do
		self:PlacePanel(panel)
	end
	self.dress:Again()
	self:PlaceHover()
end

-- The places to click for the zones' maps: all of a heading, and from there to the next one, or to the list's end. Original has nothing round
-- its list to click.
function Sample:PlaceMaps()
	if not self.open then
		return
	end
	local plain, wide = Q.ThemeKey() == "original", self.right - self.left
	local above, below = 0, 1
	if not F.ThemeArt() then -- headings are no bands, and their words start at their very top
		above, below = 5, 4
	end
	self.borderSpot:SetShown(not plain)
	self.panelSpot:SetShown(not plain)
	local open -- the zone whose quests these are
	local function End(foot)
		if open then
			local top = open.top + open.tall + 1
			At(open.under, open.over, self.left, top, wide, math.max(1, foot - open.y - top - below))
			open = nil
		end
	end
	for index, part in ipairs(self.shown) do
		if part.kind == "zone" then
			End(part.y + part.top)
			At(part.behind, part.over, self.left, part.top + 1 - above, wide, part.tall - 2 + above)
			local next = self.shown[index + 1]
			open = part.open and next and next.kind == "quest" and part or nil
			part.under:SetShown(open ~= nil)
		end
	end
	End(self.start + self.tall)
end

-- The light behind a quest under the mouse, as Quest you point at has it: on one of them, while the mouse is on that setting.
function Sample:PlaceHover()
	local part, style = self.pointed, self.hover
	if not (part and part.ends and (style or self.light)) then
		return
	end
	if not self.light then
		self.light, self.lightRow = T.NewHover(self.list), CreateFrame("Frame", nil, self.list)
		self.lit = M.Spring(function(alpha)
			self.light:SetAlpha(alpha)
			self.light:SetShown(alpha > 0)
		end, 0.01, 0)
		self.light:SetAlpha(0)
	end
	if style and self.look then
		self:In(self.look, function()
			local light, row, offset = self.light, self.lightRow, self.sizes.offset
			At(row, self.list, self.left + offset, part.y, self.right - self.left - offset, part.ends - part.y)
			light:SetFrameLevel(self.list:GetFrameLevel()) -- under the lines, over a theme's bands
			light:Cover(row, offset, F.LIST_GAP, style)
			light:Draw(style, not Q.Get("backdrop"))
		end)
	end
	self.lit:Go(style and style ~= "words" and 1 or 0)
end

-- What is drawn round the lines besides the panel: a theme's title picture, bands and light on a quest, or the plain tracker's bands in
-- its border or on its background (FrameTheme.lua), at this list's own spacing. And the effect on the list, which lies on them.
function Sample:NewDress()
	return { frames = {}, solid = 0.6 }
end

-- What makes another set of it, not only the same one drawn another way.
local function DressKey(look)
	return table.concat({ look.theme, tostring(look.titlePicture), tostring(look.framedTitle), tostring(look.framedFill), tostring(look.zoneStyle), tostring(look.effect), F.ThemeArt() and "art" or "none" }, " ")
end

function Sample:DrawDress(one)
	local art = F.ThemeArt()
	if art and not one.title then
		local level = self.frame:GetFrameLevel() + DRESS + (one == self.dress[2] and DRESSES or 0)
		local field, head = CreateFrame("Frame", nil, self.frame), CreateFrame("Frame", nil, self.frame)
		field:SetFrameLevel(level)
		field:SetClipsChildren(true)
		head:SetAllPoints(self.list)
		head:SetFrameLevel(level + TITLE)
		one.field, one.title, one.bands = field, F.NewThemeTitle(head), F.NewThemeList(field)
		one.frames[#one.frames + 1], one.frames[#one.frames + 2] = field, head
		self.dress:Show(one, one.alpha)
	end
	if art then
		local under = F.ThemeUnder(self.shape)
		local _, loose, bare, radius = F.ThemeStand(self.shape)
		if self.folded then
			one.title:Fold(art, self.shape, self.left, self.start, self.right - self.left, self.tall)
		else
			one.title:Place(art, self.shape, self.left, self.start, self.right - self.left, self.tall)
		end
		one.title:ShadeCount(self.open and F.CountShaded() and ButtonsKept() or nil)
		F.PlaceThemeField(one.field, self.box, self.shape)
		one.bands:Layout(art, self.zones, { self.box, "BOTTOM", under, flush = under > 0 }, loose, bare)
		one.bands:Follow(art, self.focused, loose)
		self.loose, self.radius = loose, radius
	else
		self.loose, self.radius = true, 0
		if one.title then
			one.title:Hide()
			one.bands:Hide()
		end
	end
	self:DrawLineMaps(one)
	self:DrawEffects(one)
	if self.open then
		self:PlaceEffectSpot()
	end
end

-- The zones' maps where the headings only have their line (FrameLineMap.lua), and what an effect on a quest wants of them.
function Sample:DrawLineMaps(one)
	local wanted = F.HasLineMaps() or (self.open or self.shows == "focusEffect") and F.HasPlainList()
	if not wanted or self.folded then
		if one.maps then
			one.maps:Hide()
		end
		return
	end
	if not one.maps then
		local field = CreateFrame("Frame", nil, self.frame)
		field:SetFrameLevel(self.frame:GetFrameLevel() + DRESS + (one == self.dress[2] and DRESSES or 0))
		field:SetClipsChildren(true)
		one.maps, one.mapped = F.NewLineMaps(field), field
		one.frames[#one.frames + 1] = field
		self.dress:Show(one, one.alpha)
	end
	F.PlaceLineField(one.mapped, self.frame, self.left + 2, self.start + 2 * HEAD[1], self.right, self.start + self.tall)
	one.maps:Layout(self.zones, self.box, 0)
end

function Sample:RestDress(one)
	if one.stage then
		one.stage:Set()
		one.clock:Hide()
	end
end

-- The place to click for what moves behind the list: where it shows (OptionsPictures.lua), and never past the list.
function Sample:PlaceEffectSpot()
	local effect = F.EffectOn()
	local x, y, width, height = 0, 0, 0, 0
	if effect then
		x, y, width, height = O.PlaceOf(effect.key, self.tall)
	end
	local right, foot = math.min(x + width, self.right - self.left), math.min(y + height, self.tall)
	x, y = math.max(0, x), math.max(0, y)
	self.effectSpot:SetShown(right > x and foot > y)
	if right > x and foot > y then
		At(self.effectSpot, self.over, self.left + x, self.start + y, right - x, foot - y)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The effects on it, drawn by the tracker's own code (FrameEffects.lua, FrameFocus.lua). On the page's own sample they move while
-- it shows. One in a picture is still, and the one on the list moves while the mouse is on it. sample.shows says what a picture is of:
-- "effect" or "focusEffect"; the pictures on the other tabs have neither.
------------------------------------------------------------------------------------------------------------------------
local COMES = 0.2 -- seconds an effect takes to come

-- Calls step(seconds) every frame while it and `on` are shown, in the look the sample is in.
function Sample:Clock(on, step)
	local clock = CreateFrame("Frame", nil, on)
	clock:Hide()
	clock:SetScript("OnUpdate", function(_, elapsed)
		Q.WithLook(self.look, step, math.min(elapsed, 0.1))
	end)
	return clock
end

function Sample:DrawEffects(one)
	if self.open or self.shows == "effect" then
		self:DrawEffect(one)
	end
	if self.play then
		F.PlaceThemeField(self.play, self.box, self.shape)
	end
	if self.shows == "focusEffect" then
		self:PlayNow()
	elseif self.focus and not Q.FocusEffect() then
		self.focus:Stop()
	end
end

-- The effect on the list. one.share is how much of it shows.
function Sample:DrawEffect(one)
	local effect, strength, front = F.EffectOn()
	local stage = one.stage
	if not stage then
		if not (effect and one.field) then
			return
		end
		stage = F.NewStage(one.field, self.frame, self.frame:GetFrameLevel() + OVER_WORDS)
		one.stage, one.share = stage, 0
		one.frames[#one.frames + 1] = stage.over
		self.dress:Show(one, one.alpha)
		function stage.Words(add)
			for _, part in ipairs(self.lines) do
				if part.text then
					add(part.text)
				end
			end
		end
		one.clock = self:Clock(one.field, function(elapsed)
			self:StepEffect(one, elapsed)
		end)
		one.field:HookScript("OnSizeChanged", function()
			if self.look and one == self.dress.top then
				Q.WithLook(self.look, self.HoldEffect, self, one)
			end
		end)
	end
	local other, moved = stage:Set(effect, strength, front, self.loose, self.radius)
	local before = other and self.dress[one == self.dress[1] and 2 or 1]
	if before and before.stage and before.stage.kind == stage.kind then -- it only got another ground: it goes on there
		one.share, stage.time = before.share, before.stage.time
	elseif other then
		one.share = 0
		if effect and not self.open then
			stage.time = stage.kind.still
		end
	elseif moved then
		stage:Step(0, one.share)
	end
	if stage:NeedsBed() then
		stage:TieTo((stage:Ground(one.bands)))
	else
		one.bands:HideMap()
	end
	self:HoldEffect(one)
end

-- Runs it, or draws the one moment of it that a picture shows.
function Sample:HoldEffect(one)
	local stage = one.stage
	local moves = stage.kind and (self.open or self.hot or self.back) or false
	one.clock:SetShown(moves)
	if stage.kind and not moves then
		one.share = 1
		stage:Show(stage.kind.still)
	end
end

function Sample:StepEffect(one, elapsed)
	local stage, step = one.stage, elapsed / COMES
	if self.back then -- the mouse left it: that picture goes, and the one it had comes
		if stage.time ~= stage.kind.still then
			one.share = one.share - step
			if one.share <= 0 then
				one.share, stage.time = 0, stage.kind.still
			end
		else
			one.share = math.min(1, one.share + step)
			if one.share == 1 then
				self.back = nil
				self:HoldEffect(one)
				return
			end
		end
		elapsed = 0
	else
		one.share = math.min(1, one.share + step)
	end
	stage:Step(elapsed, one.share)
end

-- The mouse is on the picture this is in, or left it.
function Sample:Hover(on)
	self.hot, self.back = on, not on and self.hot or nil
	local one = self.dress.top
	if one and one.stage and self.look then
		Q.WithLook(self.look, self.HoldEffect, self, one)
	end
end

-- The quest that is focused, as an effect on it wants to know it (F.NewFocus).
function Sample:Target()
	local quest = self.quest
	local target = { row = self.focused, seed = quest.id, title = quest.text, icon = quest.slot, DrawIcon = quest.DrawIcon }
	function target.Is()
		return self.quest == quest
	end
	function target.Words()
		local words = {}
		for _, part in ipairs(self.lines) do
			if part.quest == quest then
				words[#words + 1] = part.text
			end
		end
		return words
	end
	function target.HideIcon(hidden)
		quest.slot:SetAlpha(hidden and 0 or 1)
	end
	function target.Ground()
		local one = self.dress.top
		return F.GroundUnder(F.ThemeArt() and one.bands or one.maps, self.focused)
	end
	function target.Beside()
		if quest.badge then
			return quest.badge
		end
	end
	return target
end

-- Plays the effect on the quest that is focused. In a picture, only the one moment of it.
function Sample:Play()
	if self.look then
		Q.WithLook(self.look, self.PlayNow, self)
	end
end

function Sample:PlayNow()
	local effect, focus = Q.FocusEffect(), self.focus
	if not effect then
		if focus then
			focus:Stop()
		end
		return
	end
	if not focus then
		local play = CreateFrame("Frame", nil, self.frame) -- as large as what the bands are on
		play:SetFrameLevel(self.frame:GetFrameLevel() + FOCUS)
		play:SetClipsChildren(true)
		play.corners = {}
		F.PlaceThemeField(play, self.box, self.shape)
		focus = F.NewFocus(play, self.frame, self.frame:GetFrameLevel() + OVER_EFFECT)
		self.play, self.focus = play, focus
		if self.open then
			self.focusClock = self:Clock(play, function(elapsed)
				focus:Step(elapsed)
				self.focusClock:SetShown(focus:Playing())
			end)
			self.focusClock:SetScript("OnHide", function()
				focus:Stop()
			end)
		else -- where its quest is can't be read before it shows
			for _, script in ipairs({ "OnShow", "OnSizeChanged" }) do
				play:SetScript(script, function()
					self:Play()
				end)
			end
		end
	end
	focus:Play(effect, self:Target(), self.loose, self.radius)
	if self.open then
		self.focusClock:SetShown(focus:Playing())
	else
		focus:Show(F.FOCUS_EFFECTS[effect.key].still)
	end
end

-- The scroll bar, though all of the list is there: as if there were twice as much of it. `shown`: while the mouse is on its setting, and in a picture of it.
function Sample:PlaceScroll()
	At(self.bar.owner, self.box, self.right - self.left - 8, HEADER + 4, 8, math.max(1, self.tall - HEADER - 8))
end

function Sample:PaintScroll(shown)
	local bar, style = self.bar, Q.Get("scrollBar")
	if shown and not bar then
		local owner = CreateFrame("Frame", nil, self.box)
		owner:SetFrameLevel(self.frame:GetFrameLevel() + OVER_WORDS)
		bar = F.NewScrollbar(owner)
		self.bar = bar
	end
	local new = shown and self.open and (not self.scroll or bar.style ~= style)
	self.scroll = shown
	if bar then
		bar.owner:SetShown(shown or false)
	end
	if shown then
		self:PlaceScroll()
		bar:Set(self.tall * 0.3, self.tall)
		bar:Paint()
	end
	if new then
		bar:Play()
	end
end

-- What a background and its border are drawn on.
function Sample:NewPanel(index)
	local owner = CreateFrame("Frame", nil, self.frame)
	owner:SetAllPoints()
	owner:SetFrameLevel(self.frame:GetFrameLevel() + PANELS + index - 1)
	return { frames = { owner }, backdrop = F.NewBackdrop(owner), solid = 0 }
end

function Sample:DrawPanel(one)
	one.backdrop:Read(F.Darkness())
	one.solid = one.backdrop.look.darkness
	self:PlacePanel(one)
end

function Sample:RestPanel() -- nothing on it moves
end

-- The list stays where it is and the panel reaches out from it by the padding, as on the tracker.
function Sample:PlacePanel(one)
	local pad = one.backdrop.look.pad
	local x, y = math.max(2, self.left - pad), math.max(2, self.start - pad)
	local width, height = self.width - 2 * x, self.tall + 2 * (self.start - y)
	local drop = one.backdrop.look.drop
	one.backdrop:Layout(x, y + drop, width, height - drop)
	if self.open and one == self.panel.top then
		self:Lift(y, height)
		local reach = math.min(PAD, x - 1, y - 1)
		At(self.borderSpot, self.over, x - reach, y - reach, width + 2 * reach, height + 2 * reach)
		At(self.panelSpot, self.over, x + 4, y + 4, width - 8, height - 8)
	end
end

-- Stops what moves on it, while it is out of sight. The next Paint sets it going again.
function Sample:Rest()
	self.resting = true
	if self.focus then
		self.focus:Stop()
	end
end

-- The colours its words have, and how those go over into the ones they were just given.
function Sample:Colors()
	local colors = {}
	for index, text in ipairs(self.texts) do
		colors[index] = { text:GetTextColor() }
	end
	return colors
end

function Sample:Blend(from)
	local to = self:Colors()
	self.blend = self.blend or M.Spring(function(share)
		for index, text in ipairs(self.texts) do
			text:SetTextColor(D.Mix(self.from[index], self.to[index], share))
		end
	end, 0.004, 1)
	self.from, self.to = from, to
	self.blend:Start(0, 1)
end

function Sample:DrawLines(look)
	self:Measure()
	self:Arrange()
	for _, paint in ipairs(self.paints) do
		paint(look)
	end
	self.rows = self:Rows()
end

-- Draws it in `look`, as far as that and the settings differ from what it was last drawn with; when it is `stale`, all of it. `more` says
-- what the mouse is on: `searched`, whether letters are marked as a search marks them; `hover`, the style in which a quest is lit; whether
-- the Quests bar's `buttons` show; and `other`, settings to try, by their keys.
local NONE = {}
function Sample:Paint(look, more)
	more = more or NONE
	local last = not self.stale and self.look or nil
	local other = not last or last.theme ~= look.theme
	local panel = other
	local art, lines = self.resting or false, panel or self.searched ~= more.searched or self.hover ~= more.hover or self.buttons ~= more.buttons
	for key, value in pairs(look) do
		if last and last[key] ~= value and key ~= "colors" then -- the colours are made from the settings beside them
			panel, art, lines = panel or PANEL[key], art or ART[key], lines or SHAPE[key] or not PANEL[key] and not ART[key]
		end
	end
	-- A background of 0% is none to the plain tracker (F.ThemeArt).
	lines = lines or (last.opacity == 0) ~= (look.opacity == 0) or (last.pictureOpacity == 0) ~= (look.pictureOpacity == 0)
	if self.open then
		local drawn, tried = self.drawn or {}, more.other or NONE
		self.drawn, self.other = drawn, more.other
		for _, key in ipairs(LINE_KEYS) do
			local value = tried[key]
			if value == nil then
				value = Q.db[key]
			end
			lines = lines or drawn[key] ~= value
			drawn[key] = value
		end
	end
	lines = lines or self.scroll ~= more.scroll
	local from = lines and self.open and self.look and self:Colors()
	self.last = self.right - (more.scroll and 8 + F.LIST_GAP or 0)
	self.look, self.searched, self.hover, self.buttons, self.stale, self.resting = look, more.searched, more.hover, more.buttons, nil, nil
	-- A line that comes or goes, or takes another place among the others, is seen on its way. All else is there at once, as on the tracker.
	if lines then
		local before = self.shown
		self.painting = true
		self:In(look, self.DrawLines, self, look)
		local start = self:Start()
		local places, same = { [self.foot] = start + self.rows[#self.lines + 1] }, before and #before == #self.shown
		for index, part in ipairs(self.shown) do
			places[part] = start + self.rows[part.order]
			same = same and before[index] == part
		end
		self:In(look, self.places.Go, self.places, places, same or other or not self.open)
		self.painting = nil
	end
	if panel then
		self.panel:Go(look, look.backdrop and look.background or "none")
	end
	if lines then
		for _, one in ipairs(self.panel) do
			if not (panel and one == self.panel.top) then
				self:PlacePanel(one)
			end
		end
		self:In(look, self.PlaceMaps, self)
		self:PlaceHover()
	end
	if lines or panel or art then
		self:In(look, function()
			self.dress:Go(look, DressKey(look))
		end)
	end
	if self.bar or more.scroll then
		self:In(look, self.PaintScroll, self, more.scroll)
	end
	if from then
		self:Blend(from)
	end
end

-- A thin white line round the part the mouse is on, and every other place of that setting (`pointed`); nil: none. A moving scene has none: it
-- goes its own way. A heading's goes round its words only: behind them is the place of its map.
local ROUND = 4
local function NewRing(spot)
	local ring = CreateFrame("Frame", nil, spot.around or spot)
	local words = spot.words
	if words then
		ring:SetPoint("LEFT", words, "LEFT", -4, 0)
		ring:SetHeight(22)
	else
		ring:SetAllPoints()
	end
	D.Box(ring, ROUND, C.white, C.white, spot.around and 0 or 0.1, 1)
	local shade = CreateFrame("Frame", nil, ring)
	shade:SetPoint("TOPLEFT", -1, 1)
	shade:SetPoint("BOTTOMRIGHT", 1, -1)
	D.Ring(shade, ROUND + 1, 1, "BACKGROUND"):Color(C.black, 0.7)
	return ring
end

-- They come and go softly, as all that is lit does.
function Sample:Ring(pointed)
	for _, spot in ipairs(self.spots) do
		local on = pointed ~= nil and pointed ~= "effect" and (spot.key == pointed or spot.also == pointed)
		if on and not spot.ring then
			local ring = NewRing(spot)
			ring.seen = M.Spring(function(alpha)
				ring:SetAlpha(alpha)
				ring:SetShown(alpha > 0)
			end, 0.01)
			ring.seen:Go(0)
			spot.ring = ring
		end
		if spot.ring then
			spot.ring.seen:Go(on and 1 or 0)
			if on and spot.words then
				spot.ring:SetWidth(spot.words:GetStringWidth() + 8)
			end
		end
	end
end
