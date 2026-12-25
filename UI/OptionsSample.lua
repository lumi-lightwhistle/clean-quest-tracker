-- Clean Quest Tracker: the tracker in the settings window. It stands in the middle at its real size, drawn by the tracker's own code, and
-- shows what every setting does: which lines there are and in what order, how large they are, what they look like, and what moves behind
-- them. What can't show on a picture (where the real one stands, how wide and how tall it is) only shows there.
--
-- Pointing at a choice shows it on this tracker only; the real one follows when it is clicked. The words' colours blend from one look to the
-- next, the lines glide to where they go, and one background dissolves into another. Clicking a part of it opens its settings.
--
-- The small pictures to choose from are drawn by the same code, on fewer lines (O.NewSample without `open`).

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local D, M = O.Draw, O.Motion
local C, At = D.C, D.At
local Solid, Outline, Recolor, Text = D.Solid, D.Outline, D.Recolor, D.Text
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
O.Scene, O.World, D.DifficultyColor = Scene, World, DifficultyColor

------------------------------------------------------------------------------------------------------------------------
-- The lines
------------------------------------------------------------------------------------------------------------------------
-- The tracker in the window. Every part there is a setting for shows at least once. Zones are area ids, quests and items go by the names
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
	{ "zone", 139 },
	{ "quest", 6026, 57, rate = 2 },
	{ "goal", 8170, 8, 8 },
	{ "goal", 14047, 14, 20 },
	{ "quest", 5846, 58, rate = 2, untracked = true, letter = "D" },
	{ "goal", "Artist Renfray", 0, 1 },
	{ "zone", 618, closed = true, count = 1 },
}
O.SHORT = { { "head" }, { "zone", 618, here = true }, { "quest", 969, 57, rate = 2, focused = true } } -- in the pictures
local PAD = 6 -- between the list and the edge of the panel, at the usual padding
local TOP = 100 -- how far down the window its own list starts: always there, whatever is changed
-- The Quests title, from the top of the list: its middle, and where the first line starts; without a theme and with one.
local HEAD = { 13, 32 }
local THEME_HEAD = { 10.2, 26 }
local HEADER_ART = "UI-QuestTracker-Secondary-Objective-Header"
local GOLD = { r = 1, g = 0.82, b = 0 } -- the minimise button without a theme
local EDGE = { r = 0.85, g = 0.69, b = 0.29 } -- the other buttons, as on the Quests bar (Frame.lua)
local MATCHED = 4 -- the letters marked while the colour for them is open, as if they were being searched for
local FAINT = 0.45 -- the line round a part under the mouse
local ICON = 0.625 -- how wide the ring of a quest icon is, for the setting's number
local LIGHTER = 0.35 -- how much whiter the words of a quest under the mouse are

-- What the background and the border are drawn from, and what else is only a theme's art (Sample:Dress). Everything else in a look is for
-- the lines on them.
local PANEL, ART = {}, { titlePicture = true, headMap = true, questMap = true, effect = true, effectStrength = true, effectPlace = true,
	focusEffect = true }
for _, key in ipairs({ "backdrop", "background", "opacity", "pictureOpacity", "backgroundStrength", "backgroundSpeed", "border",
	"borderFinish", "borderWeight", "cornerSize", "padding" }) do
	PANEL[key] = true
end
-- The other settings that the lines are drawn from. (Whole tracker is how large all of it is, and Animations is for what moves.)
local LINE_KEYS = { "fontSize", "zoneSize", "spacing", "questGap", "zoneGap", "indent", "poiIndent", "poiSize", "barGap", "barHeight", "bars",
	"barStyle", "grouping", "currentFirst", "questSort", "completeOrder", "foldComplete", "showUntracked", "untrackedMarker", "markerStyle",
	"showFocusIcons", "party", "partyStyle", "badgeStyle", "levels", "questType", "zoneLanguage", "searchStyle", "alwaysShowIcons",
	"superFocus" }
-- The small pictures are of the usual tracker: they show a look, and not the sizes and gaps the player gave theirs.
local USUAL = {}
for _, key in ipairs(LINE_KEYS) do
	USUAL[key] = Q.defaults[key]
end

local Sample = {}
Sample.__index = Sample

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

local function Tint(text, color)
	Q.Font(text, text.size, Q.TextEdge())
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

-- The Quests bar's buttons, on both sides of its word: they show while the setting has them always there, or while the mouse is on a
-- setting for them.
local LEFT_BUTTONS, RIGHT_BUTTONS = { "FocusZone", "ExpandAll", "Search" }, { "Locked", "Settings", "FocusTarget" }
local BUTTON, BUTTON_GAP, MINUS = 18, 5, 18 -- the last: from the right to the first of them, past the minimise button
local function HeadButtons(self, list)
	local holder, buttons = CreateFrame("Frame", nil, list), {}
	holder:SetAllPoints()
	for side, names in ipairs({ LEFT_BUTTONS, RIGHT_BUTTONS }) do
		for index, name in ipairs(names) do
			local button = holder:CreateTexture(nil, "ARTWORK")
			button:SetTexture(MEDIA .. name)
			button:SetSize(BUTTON, BUTTON)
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
		local tint = Q.HasThemeColor("icon") and Q.Color("icon") or EDGE
		for _, button in pairs(buttons) do
			button:SetVertexColor(tint.r, tint.g, tint.b)
		end
		buttons.FocusTarget:SetShown(Q.db.superFocus)
		buttons.FocusZone:SetShown(Q.db.grouping)
		buttons.ExpandAll:SetShown(Q.db.grouping)
		buttons.Search:SetPoint("CENTER", list, "TOPLEFT", self.left + 6 + (Q.db.grouping and 2 or 0) * (BUTTON + BUTTON_GAP) + BUTTON / 2, 0)
		shown:Go((Q.db.alwaysShowIcons or self.buttons) and 1 or 0, not self.look)
	end
end

function Make.head(self)
	local list, left, width = self.list, self.left, self.right - self.left
	local title = self:Words(14, left, 0, self.right, "CENTER") -- its line is as high as the letters, round the title's middle
	title:SetText(Q.Text("TRACKER_HEADER_QUESTS", Q.Text("QUESTS_LABEL", "Quests")))
	title:ClearAllPoints()
	title:SetPoint("CENTER", list, "TOPLEFT", (left + self.right) / 2, 0)
	local picture = self:Spot("titlePicture", left, -14, width, 26, nil, 3)
	local word = self:Spot("colorHead", 0, -9, 1, 18)
	local over = self.over
	local minus = Solid(list, "ARTWORK", C.white)
	minus:SetSize(8, 1.6)
	minus:SetPoint("CENTER", list, "TOPLEFT", self.right - 9, 0)
	local art = list:CreateTexture(nil, "BACKGROUND")
	if Q.HasAtlas(HEADER_ART) then
		At(art, list, left - 4, -HEAD[1], width + 8, 26):SetAtlas(HEADER_ART)
	else
		At(art, list, left, 21 - HEAD[1], width, 1.2):SetColorTexture(0.75, 0.6, 0.25, 0.8)
	end
	local PaintButtons = self.open and HeadButtons(self, list)
	table.insert(self.paints, function(look)
		Tint(title, Q.Color("colorHead"))
		if word then
			local wide = math.ceil(title:GetStringWidth()) + 12
			At(word, over, (left + self.right - wide) / 2, -9, wide, 18)
			picture:SetShown(look.own ~= nil)
			PaintButtons()
		end
		local fold = look.own and Q.Color("fold") or GOLD
		minus:SetColorTexture(fold.r, fold.g, fold.b, 1)
		art:SetShown(look.own == nil) -- a theme has its picture there (Sample:Dress)
	end)
	return title
end

function Make.zone(self, line, part)
	local list, left, right = self.list, self.left, self.right
	local name, count = self:Words(15, left + 18, 0, right - 20), self:Words(10, right - 20, 0, right - 2, "RIGHT")
	count:ClearAllPoints()
	count:SetPoint("RIGHT", name, "LEFT", right - left - 20, 0)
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
	rule:SetSize(right - left - 2, 1)
	rule:SetPoint("TOPLEFT", name, "BOTTOMLEFT", -16, -4)
	self:Spot("colorZone", left, -2, right - left - 18, 23)
	self:Spot("colorCount", right - 16, -2, 18, 20)
	table.insert(self.paints, function(look)
		local color = T.ZoneColor(zone)
		name.size = self.sizes.zone
		Q.ZoneFont(name, name.size, Q.TextEdge(), GameFontHighlight)
		name:SetText(Q.ZoneLabel("zone:" .. line[2]))
		T.PaintZone(zone, color)
		count:SetText(part.count)
		Tint(count, Q.Color("colorCount"))
		rule:SetShown(look.own == nil) -- a theme's heading is a band (Sample:Dress)
		rule:SetColorTexture(color.r, color.g, color.b, T.RULE_ALPHA)
	end)
	return name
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
	if badge then
		badge:SetPoint("RIGHT", list, "TOPLEFT", right - 1, -7)
	end
	-- What stands in for the quest where its untracked marker is put.
	local quest = line.untracked and At(CreateFrame("Frame", nil, list), list, left + 28, 0, right - left - 28, 14)
	local markerSpot = quest and self:Spot("colorUntracked", right, -2.5, 10, 17.5)
	table.insert(self.paints, function(look)
		local db, color = Q.db, nil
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
			badge:ShowStyle(db.badgeStyle or Q.defaults.badgeStyle)
			local width = db.party and badge:GetWidth() + 5 or 0
			title.stop = right - width
			if badgeSpot then
				badgeSpot:SetShown(db.party)
				At(badgeSpot, over, right - width + 2, -4, math.max(1, width - 1), 21)
			end
		end
		if quest then
			local style = T.MarkerStyle()
			if style == "dim" then
				color = T.DimTitle(color)
			end
			T.PlaceMarker(quest, style and style ~= "dim" and 0 or nil, style)
			local marker = quest.qcMarker
			local width = marker and marker:GetWidth() or 0
			title.stop = marker and right - width - 8 or right
			if markerSpot then
				markerSpot:SetShown(marker ~= nil)
				At(markerSpot, over, right - width - 6, -2.5, width + 4, 17.5)
			end
		end
		local name = D.PreviewQuest(line[2])
		if line.complete then
			name = ("%s (%s)"):format(name, Q.ReadText(COMPLETE) or "Complete")
		end
		local level = db.levels and ("[%d%s] "):format(line[3], db.questType and line.letter or "") or ""
		local width = self:Write(title, line.pointed and self.hover and Lighter(color) or color, level, name)
		if spot then
			At(spot, over, title.x - 3, -2.5, width + 5, title.size + 4.5)
		end
		local size = T.PoiSize() * ICON
		local far = T.PoiGap() + size / 2 + 0.5 -- from the middle of the icon to the title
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
		text.size, text.x = self.sizes.goal, x + 10
		At(text, list, text.x, 0)
		if check then
			At(check, list, x - 7, -1)
		end
		if bar then
			local shown = Q.db.bars and true or false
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
-- `open` are for its buttons, each called with a setting; without them it is only to look at, on ground of its own.
function O.NewSample(stage, lines, scale, margin, point, open)
	if not open then
		World(stage)
	end
	stage:SetClipsChildren(true)
	local self = setmetatable({ paints = {}, spots = {}, texts = {}, layers = {}, zones = {}, lines = {}, groups = {}, margin = margin,
		point = point, open = open, scale = scale, other = not open and USUAL or nil }, Sample)
	local frame = CreateFrame("Frame", nil, stage)
	frame:SetScale(scale)
	frame:SetAllPoints()
	self.width, self.room = stage:GetWidth() / scale, stage:GetHeight() / scale
	self.left, self.right = margin + PAD, self.width - margin - PAD
	self.window, self.frame = stage, frame
	self:Layer(1)
	local list, over = CreateFrame("Frame", nil, frame), CreateFrame("Frame", nil, frame)
	list:SetAllPoints()
	list:SetFrameLevel(frame:GetFrameLevel() + 4) -- over the panel's two layers, and a theme's bands
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 20)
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
			if group then
				group.quests[#group.quests + 1] = quest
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
		part.seen = M.Spring(function(alpha)
			part.list:SetAlpha(alpha)
			part.list:SetShown(alpha > 0)
			part.over:SetShown(alpha > 0.5)
		end, 0.01, 1)
		self.lines[index] = part
	end
	self.list, self.over = list, over
	self.settle = M.Springs(function(...)
		self:Stand(...)
	end, 0.05)
	return self
end

-- Another size of all of it (Whole tracker), in a stage that was given that size.
function O.ScaleSample(self, scale)
	self.scale = scale
	self.frame:SetScale(scale)
	self.room = self.window:GetHeight() / scale
	self.stale = true
	if self.settle.x then -- its top stays where it is on the window
		self:Stand(unpack(self.settle.x))
	end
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

-- Which lines show, one under the other, into sample.shown; the zones among them into sample.zones, for a theme's bands.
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
	wipe(self.zones)
	for _, group in ipairs(groups) do
		local quests = Sorted(group.quests)
		if group.zone then
			local zone = group.zone
			zone.count = zone.line.count or #quests
			Add(zone)
			self.zones[#self.zones + 1] = { row = zone.row, open = zone.open, name = "zone:" .. zone.line[2], here = zone.line.here }
		end
		for _, quest in ipairs(quests) do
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
-- TrackerZones.lua, StyleZone); last, how far down the list ends. Lines that don't show stay where they were.
function Sample:Rows()
	local sizes, theme = self.sizes, Q.Look() ~= nil
	local gaps = sizes.gaps
	local head = theme and THEME_HEAD or HEAD
	local ys, y = {}, head[2]
	for index in ipairs(self.lines) do
		ys[index] = self.settle.to and self.settle.to[index] or 0
	end
	local open, first = nil, true -- the zone above shows its quests; this quest is the first under it
	local zones = 0
	local start, before -- where the quest being laid out starts, and the one before it
	local function EndQuest()
		if start then
			y = math.max(y, start + sizes.least)
			start, before = nil, start
		end
	end
	for _, part in ipairs(self.shown) do
		local index, height = part.order, part.text:GetStringHeight()
		if part.kind == "head" then
			ys[index] = head[1]
		elseif part.kind == "zone" then
			EndQuest()
			zones = zones + 1
			if zones > 1 then
				y = y + (not theme and gaps.zone or open and gaps.after or 0)
			end
			local tall = theme and math.max(height, gaps.band) or height + 7
			ys[index] = y + (theme and (tall - height) / 2 or 0)
			part.top, part.tall = y - ys[index], tall
			y, open, first = y + tall, part.open, true
		elseif part.kind == "quest" then
			EndQuest()
			if theme and first then
				y = y + gaps.zone
			elseif not first or zones > 0 then
				y = y + gaps.quest
			end
			if theme and before and not first then
				y = math.max(y, before + gaps.apart)
			end
			start, first = y, false
			ys[index] = y
			y = y + height
		else
			y = y + sizes.spacing
			ys[index] = y
			y = y + height + (part.bar and Q.db.bars and sizes.barGap + sizes.bar or 0)
		end
	end
	EndQuest()
	self.shape = F.ReadShape(self.shape or {})
	ys[#ys + 1] = y + F.ListFoot(self.shape, self.shown[#self.shown].kind == "zone")
	return ys
end

-- The sizes and gaps the lines have in the look in use: the tracker's own.
function Sample:Measure()
	local db, theme = Q.db, Q.Look() ~= nil
	local gaps = theme and F.ThemeSpacing() or { zone = db.zoneGap, quest = db.questGap }
	self.sizes = { gaps = gaps, zone = math.max(db.zoneSize, db.fontSize + 1), quest = db.fontSize + (theme and 1 or 0), goal = db.fontSize,
		spacing = db.spacing, barGap = db.barGap, bar = db.barHeight, least = T.PoiShown() and T.PoiMinRow() or 0,
		offset = T.QuestOffset(db.grouping), icon = T.PoiSize() }
end

-- Lays a frame round the quest `part`, `room` units clear of it above and below.
function Sample:Round(frame, parent, part, room)
	At(frame, parent, self.left, part.y - room, self.right - self.left, part.ends - part.y + 2 * room)
end

-- Puts every line `...` down the list, which ends at the last of them. The window's own always starts at the same place; a picture's starts
-- at its top, and its panel fills it.
function Sample:Stand(...)
	local tall = select(#self.lines + 1, ...)
	local top = self.open and TOP / self.scale or self.margin + PAD
	self.start, self.tall = top, self.open and tall or self.room - 2 * top
	for index, part in ipairs(self.lines) do
		local y = top + select(index, ...)
		part.y = y
		At(part.list, self.list, 0, y)
		At(part.over, self.over, 0, y)
		if part.row then
			At(part.row, self.list, self.left, y + (part.top or 0), self.right - self.left, part.tall or 1)
		end
	end
	for _, part in ipairs(self.shown) do
		if part.quest then
			part.quest.ends = part.y + part.text:GetStringHeight() + (part.bar and Q.db.bars and self.sizes.barGap + self.sizes.bar or 0)
		end
	end
	if self.quest then
		self.focused = self.focused or CreateFrame("Frame", nil, self.list) -- round the quest your arrow points to
		self:Round(self.focused, self.list, self.quest, 0)
	end
	for _, layer in ipairs(self.layers) do
		if layer.look then
			self:PlaceLayer(layer)
		end
	end
	if self.look then
		self:In(self.look, self.Dress, self)
	end
	self:PlaceHover()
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
			local left, above, below = offset, nil, nil
			At(row, self.list, self.left + offset, part.y, self.right - self.left - offset, part.ends - part.y)
			if T.PoiReach() then
				left = left + math.max(0, F.ListReach() - 1)
				above, below = T.PoiOutline({ HeaderText = part.text, GetHeight = function()
					return part.ends - part.y
				end })
			end
			light:SetFrameLevel(self.list:GetFrameLevel()) -- under the lines, over a theme's bands
			light:Cover(row, left, F.LIST_GAP, style, above, below)
			light:Draw(style, not Q.Get("backdrop"))
		end)
	end
	self.lit:Go(style and style ~= "words" and 1 or 0)
end

-- What a theme draws on the tracker besides its colours: title picture, bands and the light on a quest (FrameTheme.lua), at this
-- list's own spacing.
function Sample:Dress()
	local art = F.ThemeArt()
	if not art then
		if self.title then
			self.title:Hide()
			self.bands:Hide()
			self:DrawEffects()
		end
		return
	end
	if not self.title then
		self.box = CreateFrame("Frame", nil, self.list) -- where the tracker's frame would be
		self.field = CreateFrame("Frame", nil, self.frame)
		self.field:SetFrameLevel(self.frame:GetFrameLevel() + 3)
		self.field:SetClipsChildren(true)
		self.title, self.bands = F.NewThemeTitle(self.list), F.NewThemeList(self.field)
	end
	At(self.box, self.list, self.left, self.start, self.right - self.left, self.tall)
	local _, loose, bare, radius = F.ThemeStand(self.shape)
	self.title:Place(art, self.shape, self.left, self.start, self.right - self.left)
	F.PlaceThemeField(self.field, self.box, self.shape)
	self.bands:Layout(art, self.zones, { self.box, "BOTTOM", F.ThemeUnder(self.shape) }, loose, bare)
	self.bands:Follow(art, self.focused, loose, self:Past())
	self.loose, self.radius = loose, radius
	self:DrawEffects()
	if self.open then
		self:PlaceEffectSpot()
	end
end

-- The place to click for what moves behind the list: where it shows (OptionsPictures.lua), and never past the list.
function Sample:PlaceEffectSpot()
	local effect = Q.Effect()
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
-- A theme's effects on it, drawn by the tracker's own code (FrameEffects.lua, FrameFocus.lua). On the page's own sample they move while
-- it shows. One in a picture is still, and the one on the list moves while the mouse is on it. sample.shows says what a picture is of:
-- "effect" or "focusEffect"; the pictures on the other tabs have neither.
------------------------------------------------------------------------------------------------------------------------
local OVER_WORDS, OVER_EFFECT = 12, 15 -- levels over the sample's frame, as on the tracker
local COMES = 0.2 -- seconds an effect takes to come

-- Calls step(seconds) every frame while it is shown, in the look the sample is in.
function Sample:Clock(step)
	local clock = CreateFrame("Frame", nil, self.field)
	clock:Hide()
	clock:SetScript("OnUpdate", function(_, elapsed)
		Q.WithLook(self.look, step, math.min(elapsed, 0.1))
	end)
	return clock
end

function Sample:DrawEffects()
	if self.open or self.shows == "effect" then
		self:DrawEffect()
	end
	if self.shows == "focusEffect" then
		self:PlayNow()
	elseif self.focus and not Q.FocusEffect() then
		self.focus:Stop()
	end
end

-- The effect on the list.
function Sample:DrawEffect()
	local effect, strength, front = Q.Effect()
	local stage = self.stage
	if not stage then
		if not effect then
			return
		end
		stage = F.NewStage(self.field, self.frame, self.frame:GetFrameLevel() + OVER_WORDS)
		self.stage, self.share = stage, 0
		function stage.Words(add)
			for _, part in ipairs(self.lines) do
				if part.text then
					add(part.text)
				end
			end
		end
		self.effectClock = self:Clock(function(elapsed)
			self:StepEffect(elapsed)
		end)
		self.field:HookScript("OnSizeChanged", function()
			if self.look then
				Q.WithLook(self.look, self.HoldEffect, self)
			end
		end)
	end
	local other, moved = stage:Set(effect, strength, front, self.loose, self.radius)
	if other then
		self.share = 0
		if effect and not self.open then
			stage.time = stage.kind.still
		end
	elseif moved then
		stage:Step(0, self.share)
	end
	if stage:NeedsBed() then
		stage:TieTo((stage:Ground(self.bands)))
	else
		self.bands:HideMap()
	end
	self:HoldEffect()
end

-- Runs it, or draws its one picture.
function Sample:HoldEffect()
	local stage = self.stage
	local moves = stage.kind and Q.db.animSpeed ~= "off" and (self.open or self.hot or self.back) or false
	self.effectClock:SetShown(moves)
	if stage.kind and not moves then
		self.share = 1
		if self.open then
			stage:Rest()
		else
			stage:Show(stage.kind.still)
		end
	end
end

function Sample:StepEffect(elapsed)
	local stage, step = self.stage, elapsed / COMES
	if self.back then -- the mouse left it: that picture goes, and the one it had comes
		if stage.time ~= stage.kind.still then
			self.share = self.share - step
			if self.share <= 0 then
				self.share, stage.time = 0, stage.kind.still
			end
		else
			self.share = math.min(1, self.share + step)
			if self.share == 1 then
				self.back = nil
				self:HoldEffect()
				return
			end
		end
		elapsed = 0
	else
		self.share = math.min(1, self.share + step)
	end
	stage:Step(elapsed, self.share)
end

-- The mouse is on the picture this is in, or left it.
function Sample:Hover(on)
	self.hot, self.back = on, not on and self.hot or nil
	if self.stage and self.look then
		Q.WithLook(self.look, self.HoldEffect, self)
	end
end

-- How far the light on the quest that is focused goes past it, where its icon needs more than usual.
function Sample:Past()
	if self.focused then
		return T.PoiPast(self.sizes.quest / 2, self.focused:GetHeight(), self.sizes.icon)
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
		return F.GroundUnder(self.bands, self.focused)
	end
	function target.Beside()
		if quest.badge then
			return quest.badge
		end
	end
	function target.Past()
		return self:Past()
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
	if not effect or self.open and Q.db.animSpeed == "off" then
		if focus then
			focus:Stop()
		end
		return
	end
	if not focus then
		focus = F.NewFocus(self.field, self.frame, self.frame:GetFrameLevel() + OVER_EFFECT)
		self.focus = focus
		if self.open then
			self.focusClock = self:Clock(function(elapsed)
				focus:Step(elapsed)
				self.focusClock:SetShown(focus:Playing())
			end)
			self.focusClock:SetScript("OnHide", function()
				focus:Stop()
			end)
		else -- where its quest is can't be read before it shows
			self.field:SetScript("OnShow", function()
				self:Play()
			end)
			self.field:HookScript("OnSizeChanged", function()
				self:Play()
			end)
		end
	end
	focus:Play(effect, self:Target(), self.loose, self.radius)
	if self.open then
		self.focusClock:SetShown(focus:Playing())
	else
		focus:Show(F.FOCUS_EFFECTS[effect.key].still)
	end
end

-- What a background and its border are drawn on. The page's own sample has two, one over the other, once a background has
-- been changed: `top` is the one with the look it is in.
function Sample:Layer(index)
	local owner = CreateFrame("Frame", nil, self.frame)
	owner:SetAllPoints()
	owner:SetFrameLevel(self.frame:GetFrameLevel() + index)
	self.layers[index] = { owner = owner, backdrop = F.NewBackdrop(owner) }
	self.top = self.top or index
	return self.layers[index]
end

function Sample:DrawLayer(layer)
	layer.backdrop:Read(F.Darkness())
	layer.look = true
	self:PlaceLayer(layer)
	if self.open then
		layer.backdrop:Move()
	end
end

-- The list stays where it is and the panel reaches out from it by the padding, as on the tracker.
function Sample:PlaceLayer(layer)
	local pad = layer.backdrop.look.pad
	local x, y = math.max(2, self.left - pad), math.max(2, self.start - pad)
	local width, height = self.width - 2 * x, self.tall + 2 * (self.start - y)
	layer.backdrop:Layout(x, y, width, height)
	if self.open and layer == self.layers[self.top] then
		local reach = math.min(PAD, x - 1, y - 1)
		At(self.borderSpot, self.over, x - reach, y - reach, width + 2 * reach, height + 2 * reach)
		At(self.panelSpot, self.over, x + 4, y + 4, width - 8, height - 8)
	end
end

-- How much of the second layer shows. The first, under it, goes as the second comes, but by less: what is under the second
-- shows through it only as far as that isn't solid, and together they must never be fainter than either.
local function Dissolve(self)
	local under, over = self.layers[1], self.layers[2]
	local mix
	mix = M.Spring(function(share)
		if self.wanted and share ~= mix.to and math.abs(share - mix.to) < 0.08 then
			mix:Go(mix.to, true) -- as good as there, and another one waits
			return
		end
		local rest = share < 1 and (1 - share) / (1 - over.backdrop.look.darkness * share) or 0
		under.owner:SetAlpha(rest)
		under.owner:SetShown(rest > 0)
		over.owner:SetAlpha(share)
		over.owner:SetShown(share > 0)
	end, 0.004, 0)
	function mix.done()
		self.layers[3 - self.top].backdrop:Rest()
		local wanted = self.wanted
		self.wanted = nil
		if wanted then
			self:Panel(wanted)
		end
	end
	return mix
end

-- Draws the background and the border of `look`: over what is there, or when it is another background, dissolving into it.
-- One asked for while two others are at that waits its turn, a tenth of a second at most.
function Sample:Panel(look)
	local background = look.backdrop and look.background or "none"
	local now, other = self.layers[self.top], self.layers[3 - self.top]
	self.wanted = nil
	if self.open and now.background and now.background ~= background then
		local busy = self.mix and self.mix:Moving()
		if busy and other.background ~= background then
			self.wanted = look
			return
		end
		now = other or self:Layer(3 - self.top)
		self.mix = self.mix or Dissolve(self)
		self.top = 3 - self.top
	end
	now.background = background
	Q.WithLook(look, self.DrawLayer, self, now)
	if self.mix then
		self.mix:Go(self.top - 1)
	end
end

-- Moves its background as fast as the settings have it, or holds it still. The other layer only dissolves, and rests once it has.
function Sample:MoveBackground()
	for _, layer in ipairs(self.layers) do
		if layer == self.layers[self.top] then
			layer.backdrop:Move()
		elseif Q.BackgroundSpeed() <= 0 then
			layer.backdrop:Rest()
		end
	end
end

-- Stops what moves on it, while it is out of sight. The next Paint sets it going again.
function Sample:Rest()
	self.wanted, self.resting = nil, true
	for _, layer in ipairs(self.layers) do
		layer.backdrop:Rest()
	end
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
	local panel, moves = not last or last.theme ~= look.theme, self.resting
	local art, lines = false, panel or self.searched ~= more.searched or self.hover ~= more.hover or self.buttons ~= more.buttons
	for key, value in pairs(look) do
		if last and last[key] ~= value and key ~= "colors" then -- the colours are made from the settings beside them
			panel, art, lines = panel or PANEL[key], art or ART[key], lines or not PANEL[key] and not ART[key]
		end
	end
	if self.open then
		local drawn, other = self.drawn or {}, more.other or NONE
		self.drawn, self.other = drawn, more.other
		for _, key in ipairs(LINE_KEYS) do
			local value = other[key]
			if value == nil then
				value = Q.db[key]
			end
			lines = lines or drawn[key] ~= value
			drawn[key] = value
		end
		moves = moves or drawn.animSpeed ~= Q.db.animSpeed
		art, drawn.animSpeed = art or moves, Q.db.animSpeed
	end
	local from = lines and self.open and self.look and self:Colors()
	self.look, self.searched, self.hover, self.buttons, self.stale, self.resting = look, more.searched, more.hover, more.buttons, nil, nil
	if lines then
		self:In(look, self.DrawLines, self, look)
		local shows = {}
		for _, part in ipairs(self.shown) do
			shows[part] = true
		end
		for index, part in ipairs(self.lines) do
			if shows[part] and part.seen.to == 0 and self.settle.x then
				self.settle:Put(index, self.rows[index]) -- it comes where it belongs, not from where it last was
			end
			part.seen:Go(shows[part] and 1 or 0, not last or not self.open)
		end
		self.settle:Go(self.rows, not last or not self.open)
		self:PlaceHover()
	end
	if panel then
		self:Panel(look)
	end
	if lines or panel or art then
		self:In(look, self.Dress, self)
	end
	if self.open and moves then
		Q.WithLook(look, self.MoveBackground, self)
	end
	if from then
		self:Blend(from)
	end
end

-- A thin line round every place the setting `pointed` shows: what the mouse is on, or nil. A moving scene has none: it goes its own way.
function Sample:Ring(pointed)
	for _, spot in ipairs(self.spots) do
		local on = pointed ~= nil and pointed ~= "effect" and (spot.key == pointed or spot.also == pointed)
		if on or spot.edges then
			spot.edges = spot.edges or Outline(spot.around or spot, C.accent, FAINT, "OVERLAY")
			Recolor(spot.edges, C.accent, on and FAINT or 0)
		end
	end
end
