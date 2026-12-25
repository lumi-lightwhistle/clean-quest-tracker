-- Clean Quest Tracker: the Look page of the settings window. At the top is a picture of the game world, and on it stands a
-- tracker at its real size, drawn by the tracker's own code. Under it are tabs for what a look is made of, and under the one that is
-- open, pictures or colours to choose from on one line and the fine tuning on another. The first turns themes on and off and picks one;
-- the second, Title & maps, is about what only a theme has, so it is there while one is on. Clicking a part of the tracker opens what
-- it is about. The backgrounds are in sets, by the theme they were made for, with their names down the side; in Colours the parts
-- stand by name beside the tracker.
--
-- Resting on a choice shows it on this tracker only. A click saves it, with the theme that is on (Q.Set in
-- Core/Themes.lua), and the real tracker follows. Here the words' colours blend from one look to the next, and
-- one background dissolves into another.
--
-- What is on the page, and what each thing is called, is in OptionsPages.lua like every other page's settings. The page is
-- made when it is first opened, a tab's pictures when that tab is, and a set's when that set is. Nothing here runs by itself:
-- a background on the tracker moves by the client's own animations (FrameSky.lua), and only while the page shows.

local _, Q = ...
local O, F, T = Q.Options, Q.Frame, Q.Tracker
local D, M = O.Draw, O.Motion
local C, TEXT = D.C, D.TEXT
local Solid, Outline, Recolor, Round, Text = D.Solid, D.Outline, D.Recolor, D.Round, D.Text

local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\"

local W, H, STAGE = D.ROOM_WIDTH, D.ROOM_HEIGHT, 416 -- the page, and how much of it the picture of the world takes
local IN = 28 -- from the page's sides to what is under the picture
local MARGIN = 14 -- clear round the tracker
local TRACKER = 318 + 2 * MARGIN -- its width with that
local INK, SOFT, FAINTER = 0.92, 0.62, 0.42 -- white alphas: names, what is under them, the rest
local ICON = 24 -- how wide the tracker on the page has its quest icons, as the setting counts it (15 units of ring)

local page -- the page's frame; nothing below is there before it
local specs = {} -- the page's settings, by key: their rows in OptionsPages.lua
local sample -- the tracker on the page
local trial -- what the mouse rests on: { theme = its key } or { values = the settings it would change }

------------------------------------------------------------------------------------------------------------------------
-- Drawing helpers
------------------------------------------------------------------------------------------------------------------------
-- Places a region `x` right of and `y` below its parent's top-left corner.
local function At(region, parent, x, y, width, height)
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then
		region:SetSize(width, height)
	end
	return region
end

local function Words(parent, size, x, y, alpha)
	return At(Text(parent, "GameFontHighlight", size, alpha or TEXT), parent, x, y)
end

-- Whether a theme is on.
local function Themed()
	return Q.ThemeKey() ~= "original"
end

local function ThemeName()
	for _, info in ipairs(Q.THEMES) do
		if info.key == Q.ThemeKey() then
			return info.name
		end
	end
end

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

------------------------------------------------------------------------------------------------------------------------
-- The tracker on the page, and the small ones in the themes' pictures: one line under the other (LINES), and the background
-- and border round them. sample:Paint(look) draws it in a look (Q.Resolve). On the page's own, every part is a button (`open`
-- is called with the setting it is for) and there is nothing behind it; the small ones are only to look at.
------------------------------------------------------------------------------------------------------------------------
-- Every part there is something to choose for shows at least once. Zones are area ids, quests and items by the names
-- D.PreviewQuest and D.PreviewItem have for them. `rate` is a quest's difficulty. `names` says which parts have their name
-- beside this line in Colours, 1 for right of the tracker and -1 for left.
local LINES = {
	{ "head", names = { colorHead = -1 } },
	{ "zone", 28, 4, here = true, names = { colorZone = -1, colorCount = 1 } },
	{ "quest", 5537, 57, rate = 2, focused = true, searched = true, names = { colorSearch = 1 } },
	{ "goal", 14619, 9, 15, searched = true },
	{ "quest", 211, 60, rate = 3, party = true, names = { colorTitle = -1, colorBadge = 1 } },
	{ "goal", 17114, 0, 1 },
	{ "quest", 97986, 57, complete = true, names = { colorDone = -1 } },
	{ "zone", 139, 2 },
	{ "quest", 6026, 57, rate = 2 },
	{ "goal", 8170, 8, 8 },
	{ "goal", 14047, 14, 20, names = { colorObjective = -1, colorBar = 1 } },
	{ "quest", 5846, 58, rate = 2, untracked = true, names = { colorUntracked = -1 } },
	{ "goal", "Artist Renfray", 0, 1 },
	{ "zone", 618, 1 }, -- closed: nothing under it
}
local SHORT = { { "head" }, { "zone", 618, 1, here = true }, { "quest", 969, 57, rate = 2, focused = true } } -- in the pictures
local PAD = 6 -- between the list and the edge of the panel, at the usual padding
local CLEAR = 9 -- the least there is above and below the panel
-- The Quests title, from the top of the list: its middle, and where the first line starts; without a theme and with one.
local HEAD = { 13, 32 }
local THEME_HEAD = { 10.2, 26 }
local HEADER_ART = "UI-QuestTracker-Secondary-Objective-Header"
local GOLD = { r = 1, g = 0.82, b = 0 } -- the minimise button without a theme
local MATCHED = 4 -- the letters marked while Search highlight is open, as if they were being searched for
local FAINT = 0.45 -- the line round a part under the mouse

-- What the background and the border are drawn from, and what else is only a theme's art (Sample:Dress). Everything else in a look is for
-- the lines on them.
local PANEL, ART = {}, { titlePicture = true, headMap = true, questMap = true, effect = true, effectStrength = true, effectPlace = true,
	focusEffect = true }
for _, key in ipairs({ "backdrop", "background", "opacity", "pictureOpacity", "backgroundStrength", "backgroundSpeed", "border",
	"borderFinish", "borderWeight", "cornerSize", "padding" }) do
	PANEL[key] = true
end

local Sample = {}
Sample.__index = Sample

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

-- A button on the sample for the setting `key`; `also` is another one that colours the same thing. `level` puts it over
-- the ones it lies on.
function Sample:Spot(key, x, y, width, height, also, level)
	if not self.open then
		return
	end
	local spot = At(CreateFrame("Button", nil, self.over), self.over, x, y, width, height)
	spot:SetFrameLevel(self.over:GetFrameLevel() + (level or 3))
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
	local name = key == "colorTitle" and self.names.colorSearch and "colorSearch" or key -- the letters a search marks are in a title
	if self.names[name] and not self.places[name] then
		self.places[name] = { self.names[name], self.line, y + height / 2 }
	end
	return spot
end

-- Each kind of line: puts itself on the list and adds how it is painted to sample.paints. Its words start at the top of
-- self.list, the line's own frame, which goes where the tracker would have it (Sample:Rows). Returns the words, and what
-- else makes the line taller.
local Make = {}

function Make.head(self)
	local list, left, width = self.list, self.left, self.right - self.left
	local title = self:Words(14, left, 0, self.right, "CENTER") -- its line is as high as the letters, round the title's middle
	title:SetText(Q.Text("TRACKER_HEADER_QUESTS", Q.Text("QUESTS_LABEL", "Quests")))
	title:ClearAllPoints()
	title:SetPoint("CENTER", list, "TOPLEFT", (left + self.right) / 2, 0)
	local picture = self:Spot("titlePicture", left, -14, width, 26, nil, 2)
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
	table.insert(self.paints, function(look)
		Tint(title, Q.Color("colorHead"))
		if word then
			local wide = math.ceil(title:GetStringWidth()) + 12
			At(word, over, (left + self.right - wide) / 2, -9, wide, 18)
			picture:SetShown(look.own ~= nil)
		end
		local fold = look.own and Q.Color("fold") or GOLD
		minus:SetColorTexture(fold.r, fold.g, fold.b, 1)
		art:SetShown(look.own == nil) -- a theme has its picture there (Sample:Dress)
	end)
	return title
end

function Make.zone(self, line, open)
	local list, left, right = self.list, self.left, self.right
	local name, count = self:Words(15, left + 18, 0, right - 20), self:Words(10, right - 20, 0, right - 2, "RIGHT")
	count:SetText(line[3])
	count:ClearAllPoints()
	count:SetPoint("RIGHT", name, "LEFT", right - left - 20, 0)
	local arrow = D.Arrow(list, 10)
	arrow:SetRotation(open and -math.pi / 2 or 0)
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
		Tint(count, Q.Color("colorCount"))
		rule:SetShown(look.own == nil) -- a theme's heading is a band (Sample:Dress)
		rule:SetColorTexture(color.r, color.g, color.b, T.RULE_ALPHA)
	end)
	return name
end

function Make.quest(self, line)
	local list, left, right = self.list, self.left, self.right
	local title = self:Words(13, left + 28, 0, right)
	title.strip = line.searched and Solid(list, "BACKGROUND", C.white)
	local spot = self:Spot(line.complete and "colorDone" or line.untracked and "colorUntracked" or "colorTitle", left + 25,
		-2.5, 10, 17.5)
	local slot = CreateFrame("Frame", nil, list)
	slot:SetSize(15, 15)
	slot:SetPoint("CENTER", title, "LEFT", -15, 0)
	local icon = T.NewPoiArt(slot)
	icon:Show()
	self:Spot("poiStyle", left + 2, -3, 22, 19, line.untracked and "colorUntracked")
	local badge = line.party and Q.Party.CreatePreview(list)
	local badgeSpot = badge and self:Spot("colorBadge", right, -4, 10, 21)
	local over, part = self.over, self.line
	part.slot, part.id, part.badge = slot, line[2], badge or nil
	function part.DrawIcon(art, focused, size)
		art:Draw(T.PoiStyle(), { complete = line.complete, untracked = line.untracked, focused = focused }, size)
	end
	function part.PaintIcon()
		part.DrawIcon(icon, self.quest == part, 15)
	end
	if badge then
		badge:SetPoint("RIGHT", list, "TOPLEFT", right - 1, -7)
	end
	-- What stands in for the quest where its untracked marker is put.
	local quest = line.untracked and At(CreateFrame("Frame", nil, list), list, left + 28, 0, right - left - 28, 14)
	local markerSpot = quest and self:Spot("colorUntracked", right, -2.5, 10, 17.5)
	table.insert(self.paints, function(look)
		local color
		title.size = self.sizes.quest
		if line.complete then
			color = Q.CompleteColor()
		else
			color = Q.Get("difficulty") and DifficultyColor(line.rate) or Q.Color("colorTitle")
		end
		title.stop = right
		if badge then
			badge:ShowStyle(Q.db.badgeStyle or Q.defaults.badgeStyle)
			local width = badge:GetWidth()
			title.stop = right - width - 5
			if badgeSpot then
				At(badgeSpot, over, right - width - 3, -4, width + 4, 21)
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
		local width = self:Write(title, color, Q.db.levels and ("[%d] "):format(line[3]) or "", name)
		if spot then
			spot:SetWidth(width + 5)
		end
		part.PaintIcon()
	end)
	return title
end

function Make.goal(self, line)
	local list, left, right = self.list, self.left, self.right
	local have, need = line[3], line[4]
	local done = have == need
	local text = self:Words(13, left + 38, 0, right)
	text.strip = line.searched and Solid(list, "BACKGROUND", C.white)
	local dash, bar
	if done then
		At(list:CreateTexture(nil, "ARTWORK"), list, left + 21, -1, 15, 15):SetAtlas("ui-questtracker-tracker-check")
	else
		dash = self:Words(13, left + 28, 0, left + 38)
		dash:SetText("-")
	end
	local spot = self:Spot("colorObjective", left + 25, -2, 10, 17)
	if have > 0 and not done then
		bar = Q.NewProgressBar(list)
		self:Spot("colorBar", left + 35, 14, right - left - 40, 9)
	end
	table.insert(self.paints, function(look)
		text.size = self.sizes.goal
		if bar then
			bar:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -self.sizes.barGap)
			bar:SetSize(right - left - 46, self.sizes.bar)
		end
		local color = Q.Color("colorObjective")
		if dash then
			dash.size = text.size
			Tint(dash, color)
		else -- a finished goal is in the Finished quests colour, but a theme shades it
			color = look.own and Q.Color("goalDone") or Q.CompleteColor()
		end
		local count = ("%d/%d "):format(have, need)
		local name = type(line[2]) == "number" and D.PreviewItem(line[2]) or line[2]
		local width = self:Write(text, color, done and count or T.MarkGoal(count, true), name)
		if spot then
			spot:SetWidth(width + 18)
			spot.key = done and not look.own and "colorDone" or "colorObjective"
		end
		if bar then
			bar.sample = look
			Q.SetBarProgress(bar, "sample", have, need, false)
		end
	end)
	return text, bar
end

-- Builds one on `stage`, `scale` times the tracker's size: `lines` on a panel at least `margin` in from the stage's edges.
-- `point` and `open` are for its buttons; without them it is only to look at, and starts at the top. In sample.places is
-- where each part has its name beside it (LINES): the side, the line, and how far down that.
local function NewSample(stage, lines, scale, margin, point, open)
	if not open then
		World(stage)
	end
	stage:SetClipsChildren(true)
	local self = setmetatable({ paints = {}, spots = {}, texts = {}, layers = {}, places = {}, names = {}, zones = {}, lines = {},
		margin = margin, point = point, open = open }, Sample)
	local frame = CreateFrame("Frame", nil, stage)
	frame:SetScale(scale)
	frame:SetAllPoints()
	self.width, self.room = stage:GetWidth() / scale, stage:GetHeight() / scale
	self.left, self.right = margin + PAD, self.width - margin - PAD
	self.frame = frame
	self:Layer(1)
	local list, over = CreateFrame("Frame", nil, frame), CreateFrame("Frame", nil, frame)
	list:SetAllPoints()
	list:SetFrameLevel(frame:GetFrameLevel() + 4) -- over the panel's two layers, and a theme's bands
	over:SetAllPoints()
	over:SetFrameLevel(frame:GetFrameLevel() + 20)
	self.list, self.over = list, over
	-- Under every other button: the border just outside and inside the panel's edge, and the background within.
	self.borderSpot = self:Spot("borderFinish", 0, 0, 1, 1, nil, 1)
	self.panelSpot = self:Spot("background", 0, 0, 1, 1, nil, 2)
	if open then
		self.borderSpot.around, self.panelSpot.around = self.borderSpot, self.borderSpot
	end
	local quest -- the one that the goals which follow are of
	for index, line in ipairs(lines) do
		local after = lines[index + 1] and lines[index + 1][1]
		local part = { kind = line[1], open = line.open or after ~= nil and after ~= "zone", list = CreateFrame("Frame", nil, list),
			over = CreateFrame("Frame", nil, over) }
		quest = part.kind == "quest" and part or part.kind == "goal" and quest or nil
		part.quest = quest
		self.quest = line.focused and part or self.quest
		At(part.list, list, 0, 0, self.width, 1) -- somewhere, for what is on it to have a size; Sample:Stand puts it in its place
		At(part.over, over, 0, 0, self.width, 1)
		self.list, self.over, self.line, self.names = part.list, part.over, part, line.names or {}
		part.text, part.bar = Make[line[1]](self, line, part.open)
		if part.kind == "zone" then
			part.row = CreateFrame("Frame", nil, list)
			self.zones[#self.zones + 1] = { row = part.row, open = part.open, name = "zone:" .. line[2], here = line.here }
		end
		self.lines[index] = part
	end
	self.list, self.over, self.line = list, over, nil
	self.settle = M.Springs(function(...)
		self:Stand(...)
	end, 0.05)
	return self
end

-- How far down each line's words start, in the look in use, the way the tracker spaces its rows (Tracker.lua, LayoutContents;
-- TrackerZones.lua, StyleZone); then how far down the list ends. Sizes come out of the settings (`sizes`), and with `drawn`
-- the words are as high as they came out.
function Sample:Rows(drawn)
	local sizes, theme = self.sizes, Q.Look() ~= nil
	local gaps = sizes.gaps
	local head = theme and THEME_HEAD or HEAD
	local ys, y = {}, head[2]
	local open, first -- the zone above shows its quests; this quest is the first under it
	local zones = 0
	local start, before -- where the quest being laid out starts, and the one before it
	local function EndQuest()
		if start then
			y = math.max(y, start + sizes.least)
			start, before = nil, start
		end
	end
	for index, part in ipairs(self.lines) do
		local height = drawn and part.text:GetStringHeight() or part.text.size or sizes.goal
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
			y = y + (theme and first and gaps.zone or gaps.quest)
			if theme and before and not first then
				y = math.max(y, before + gaps.apart)
			end
			start, first = y, false
			ys[index] = y
			y = y + height
		else
			y = y + sizes.spacing
			ys[index] = y
			y = y + height + (part.bar and sizes.barGap + sizes.bar or 0)
		end
	end
	EndQuest()
	local last = self.lines[#self.lines]
	self.shape = F.ReadShape(self.shape or {})
	ys[#ys + 1] = y + F.ListFoot(self.shape, last.kind == "zone")
	return ys
end

-- The sizes and gaps the lines have in the look in use: the tracker's own, or all a little smaller if they don't fit.
function Sample:Measure()
	local db, theme = Q.db, Q.Look() ~= nil
	local gaps = theme and F.ThemeSpacing(ICON) or { zone = db.zoneGap, quest = db.questGap }
	local sizes = { gaps = gaps, zone = math.max(db.zoneSize, db.fontSize + 1), quest = db.fontSize + (theme and 1 or 0), goal = db.fontSize,
		spacing = db.spacing, barGap = db.barGap, bar = db.barHeight, least = T.PoiShown() and T.PoiMinRow() or 0 }
	self.sizes = sizes
	for _, part in ipairs(self.lines) do
		part.text.size = sizes[part.kind] or part.text.size
	end
	local ys = self:Rows()
	local fits = self.open and (self.room - 2 * (CLEAR + PAD)) / ys[#ys] or 1
	if fits < 1 then
		sizes.gaps = {}
		for key, gap in pairs(gaps) do
			sizes.gaps[key] = gap * fits
		end
		for key, size in pairs(sizes) do
			sizes[key] = key == "gaps" and size or size * fits
		end
	end
end

-- Lays a frame round the quest `part`, `room` units clear of it above and below.
function Sample:Round(frame, parent, part, room)
	At(frame, parent, self.left, part.y - room, self.right - self.left, part.ends - part.y + 2 * room)
end

-- Puts every line `...` down the list, which ends at the last of them: in the middle of the stage, or from its top.
function Sample:Stand(...)
	local count = #self.lines
	local tall = select(count + 1, ...)
	local top = self.open and math.max(CLEAR + PAD, (self.room - tall) / 2) or self.margin + PAD
	self.start, self.tall = top, self.open and tall or self.room - 2 * top
	for index, part in ipairs(self.lines) do
		local y = top + select(index, ...)
		part.y = y
		At(part.list, self.list, 0, y)
		At(part.over, self.over, 0, y)
		if part.row then
			At(part.row, self.list, self.left, y + part.top, self.right - self.left, part.tall)
		end
		if part.quest then
			part.quest.ends = y + part.text:GetStringHeight() + (part.bar and self.sizes.barGap + self.sizes.bar or 0)
		end
	end
	if self.quest then
		self.focused = self.focused or CreateFrame("Frame", nil, self.list) -- round the quest your arrow points to
		self:Round(self.focused, self.list, self.quest, 0)
	end
	for _, pick in ipairs(self.picks or {}) do
		self:Round(pick, self.over, pick.part, 3)
	end
	for _, layer in ipairs(self.layers) do
		if layer.look then
			self:PlaceLayer(layer)
		end
	end
	if self.look then
		Q.WithLook(self.look, self.Dress, self)
	end
	if self.moved then
		self.moved()
	end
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
	if stage:Set(effect, strength, front, self.loose, self.radius) then
		self.share = 0
		if effect and not self.open then
			stage.time = stage.kind.still
		end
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
		return T.PoiPast(self.sizes.quest / 2, self.focused:GetHeight(), ICON)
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

-- Focuses the quest `part`, as a click on it does on the tracker.
function Sample:Focus(part)
	if self.focus then
		self.focus:Stop()
	end
	self.quest = part
	Q.WithLook(self.look, function()
		for _, one in ipairs(self.lines) do
			if one.PaintIcon then
				one.PaintIcon()
			end
		end
		self:Round(self.focused, self.list, part, 0)
		self:Dress()
	end)
	self:Play()
end

-- With `on`, each quest is a button that focuses it, over those for its parts.
function Sample:PickQuests(on)
	if on and not self.picks then
		self.picks = {}
		for _, part in ipairs(self.lines) do
			if part.kind == "quest" then
				local pick = CreateFrame("Button", nil, self.over)
				pick:SetFrameLevel(self.over:GetFrameLevel() + 8)
				pick.part = part
				local light = Solid(pick, "BACKGROUND", C.white, 0.07)
				light:SetAllPoints()
				local hot = M.Spring(function(alpha)
					light:SetAlpha(alpha)
				end, 0.01, 0)
				light:SetAlpha(0)
				pick:SetScript("OnEnter", function()
					hot:Go(1)
				end)
				for _, script in ipairs({ "OnLeave", "OnHide" }) do
					pick:SetScript(script, function()
						hot:Go(0)
					end)
				end
				M.Press(pick, function()
					self:Focus(part)
				end)
				self:Round(pick, self.over, part, 3)
				self.picks[#self.picks + 1] = pick
			end
		end
	end
	for _, pick in ipairs(self.picks or {}) do
		pick:SetShown(on)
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

-- Stops what moves on it, while it is out of sight.
function Sample:Rest()
	self.wanted = nil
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
	for _, paint in ipairs(self.paints) do
		paint(look)
	end
	self.rows = self:Rows(true)
end

-- Draws it in `look`, as far as that differs from the look it was last drawn in (sample.look; when it is `stale`, all of it).
-- `searched` is whether letters are marked as a search marks them.
function Sample:Paint(look, searched)
	local last = not self.stale and self.look or nil
	local panel = not last or last.theme ~= look.theme
	local art, lines = false, panel or self.searched ~= searched
	for key, value in pairs(look) do
		if last and last[key] ~= value and key ~= "colors" then -- the colours are made from the settings beside them
			panel, art, lines = panel or PANEL[key], art or ART[key], lines or not PANEL[key] and not ART[key]
		end
	end
	local from = lines and self.open and self.look and self:Colors()
	self.look, self.searched, self.stale = look, searched, nil
	if lines then
		Q.WithLook(look, self.DrawLines, self, look)
		self.settle:Go(self.rows, not last or not self.open)
	end
	if panel then
		self:Panel(look)
	end
	if lines or panel or art then
		Q.WithLook(look, self.Dress, self)
	end
	if from then
		self:Blend(from)
	end
end

-- A thin line round every place the setting `pointed` shows: what the mouse is on, or nil.
function Sample:Ring(pointed)
	for _, spot in ipairs(self.spots) do
		local on = pointed ~= nil and (spot.key == pointed or spot.also == pointed)
		if on or spot.edges then
			spot.edges = spot.edges or Outline(spot.around or spot, C.accent, FAINT, "OVERLAY")
			Recolor(spot.edges, C.accent, on and FAINT or 0)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Trying and choosing
------------------------------------------------------------------------------------------------------------------------
local TABS = { "theme", "maps", "background", "effects", "border", "colours", "icons", "text" } -- the page's groups of settings, in order
local BACK = { maps = "title and maps" } -- what "Put the ... back" calls one that isn't its own word
local THEME_ONLY = { maps = true, effects = true } -- what only a theme has
local tab = "theme" -- the one that is open
local picked = "colorZone" -- the part whose colour the Colours tab is about
local EFFECT_LISTS = { effect = 1, effectStrength = 1, effectPlace = 1, focusEffect = 2 } -- which of the Effects tab's two lists a setting is on
local effectList = 1 -- the one that is open
local where = {} -- the tab a setting is on, by key
local things = {} -- the settings that make up a theme, tab by tab: their rows in OptionsPages.lua
local ours = false -- a change made on this page is being applied: the trackers draw only what it changes

-- The settings a choice changes. A few are two settings that are one choice to the player: a colour for quest titles or
-- one by difficulty, a background or none, a border or none.
local function Values(key, choice)
	if key == "colorTitle" then
		return choice == "difficulty" and { difficulty = true } or { difficulty = false, colorTitle = choice }
	elseif key == "borderFinish" then
		return choice == "none" and { border = false } or { border = true, borderFinish = choice }
	elseif key ~= "background" then
		return { [key] = choice }
	elseif choice == "none" then
		return { backdrop = false }
	end
	local values = { backdrop = true, background = choice }
	if not Q.Get("backdrop") then -- as dark as the theme has it, so it shows however faint the last one was made
		local darkness = Q.OpacityKey(Q.FindBackground(choice))
		values[darkness] = Q.Own(darkness)
	end
	return values
end

-- What is chosen now.
local CHOSEN = {
	theme = Q.ThemeKey,
	poiStyle = T.PoiStyle,
	colorTitle = function()
		return Q.Get("difficulty") and "difficulty" or Q.Get("colorTitle")
	end,
	background = function()
		return Q.Get("backdrop") and Q.Background().key or "none"
	end,
	borderFinish = function()
		return Q.Get("border") and F.BorderFinish() or "none"
	end,
}
local function Chosen(key)
	if CHOSEN[key] then
		return CHOSEN[key]()
	end
	return Q.Get(key)
end

local function PaintSample()
	if not page:IsVisible() then -- the mouse can leave a choice after the window closed under it
		return
	end
	sample:Paint(Q.Resolve(trial and trial.theme or Q.ThemeKey(), trial and trial.values), tab == "colours" and picked == "colorSearch")
	sample:PickQuests(tab == "effects" and effectList == 2)
end

-- Shows a choice on the tracker, once the mouse has rested on it a moment: what() returns what to try (see `trial`), and `id`
-- tells it from the others.
local looking = M.Rest(function(_, what)
	trial = what and what() or nil
	PaintSample()
	if trial and trial.values and trial.values.focusEffect then
		sample:Play()
	end
end, M.TRY)
local function TryThis(id, what)
	M.Later("try", function()
		looking.Point(id, what)
	end)
end

local function Try(key, choice)
	TryThis(key .. ":" .. tostring(choice), function()
		return key == "theme" and { theme = choice } or { values = Values(key, choice) }
	end)
end

local function Untry()
	M.Later("try", looking.Point)
end

local function Changed(key, rebuild)
	ours = true
	D.Changed(key, rebuild)
	ours = false
end

local function Choose(key, choice)
	trial = nil
	looking.Forget()
	if key == "theme" then
		Q.SetTheme(choice)
	else
		Q.SetAll(Values(key, choice))
	end
	Changed(key, specs[key].rebuild)
	if key == "focusEffect" then
		sample:Play()
	end
end

-- What the player changed in the theme that is on: all of it, or on one tab.
local function ChangedThings(from)
	local list = {}
	for _, spec in ipairs(things) do
		if (not from or where[spec.k] == from) and Q.IsChanged(spec.k) then
			list[#list + 1] = spec
		end
	end
	return list
end

-- Makes `button` put things back to how the theme has them, one change for Undo; pointing at it tries that. which() lists them.
local function PutsBack(button, which)
	local function Own()
		local keys, rebuild = {}, false
		for index, spec in ipairs(which()) do
			keys[index], rebuild = spec.k, rebuild or spec.rebuild
		end
		return Q.OwnValues(keys), rebuild
	end
	button:HookScript("OnEnter", function()
		TryThis(button, function()
			return { values = (Own()) }
		end)
	end)
	button:HookScript("OnLeave", Untry)
	button:SetScript("OnClick", function()
		D.Change(function()
			local values, rebuild = Own()
			trial = nil
			looking.Forget()
			Q.SetAll(values)
			Changed("theme", rebuild)
		end)
	end)
end

-- Opens the tab a setting is on: in Colours, with that part's; in Effects, with its list.
local function Open(key)
	tab = where[key] or "theme"
	if tab == "colours" then
		picked = key
	end
	effectList = EFFECT_LISTS[key] or effectList
	page:Refresh()
end

------------------------------------------------------------------------------------------------------------------------
-- Pieces the page is made of
------------------------------------------------------------------------------------------------------------------------
local function Fill(parent, x, y, width, height, color, alpha)
	return At(Solid(parent, "ARTWORK", color, alpha), parent, x, y, width, height)
end

-- What is under a tab: a frame below the tabs, shown and hidden by `turn`.
local BODY = STAGE + 47
local function NewBody()
	local body = At(CreateFrame("Frame", nil, page), page, 0, BODY, W, H - BODY)
	body:Hide()
	return body
end

-- A square of colour. square:Paint(color) fills it, or with no colour shows the ones quests have by difficulty.
local function Square(parent, x, y, size, kind)
	local square = At(CreateFrame(kind or "Frame", nil, parent), parent, x, y, size, size)
	square.x, square.y, square.size = x, y, size
	local fill, stripes = Solid(square, "ARTWORK", C.black), nil
	fill:SetAllPoints()
	Outline(square, C.black, 0.6, "OVERLAY")
	function square:Paint(color)
		if color then
			fill:SetColorTexture(color.r, color.g, color.b, 1)
		elseif not stripes then
			stripes = {}
			for index = 1, 3 do
				stripes[index] = At(Solid(square, "ARTWORK", C.white, 1, 1), square, (index - 1) * size / 3, 0, size / 3, size)
			end
		end
		for index, stripe in ipairs(stripes or {}) do
			stripe:SetShown(not color)
			local shade = DifficultyColor(index)
			stripe:SetColorTexture(shade.r, shade.g, shade.b, 1)
		end
	end
	return square
end

-- The mark round what is in use: a bronze line two units thick. RING is how far out it reaches, two clear of what it is round.
local RING = 4
local function Ring(mark)
	Outline(mark, C.accent, 1, "OVERLAY")
	local inner = CreateFrame("Frame", nil, mark)
	inner:SetPoint("TOPLEFT", 1, -1)
	inner:SetPoint("BOTTOMRIGHT", -1, 1)
	Outline(inner, C.accent, 1, "OVERLAY")
end

-- Pictures to choose from for the setting `key`, on `parent`: `columns` to a line. Tile makes them; tiles.marker is the mark
-- round the one in use, and tiles.control what the arrow keys turn while the mouse is on one.
local function Tiles(parent, key, columns)
	local tiles = { parent = parent, key = key, marker = D.Marker(parent, Ring), control = {} }
	tiles.control.Nudge = D.Steps(tiles, columns, function()
		for index, tile in ipairs(tiles) do
			if tile.choice == Chosen(key) then
				return index
			end
		end
	end, function(index)
		Choose(key, tiles[index].choice)
	end, tiles)
	function tiles:Refresh()
		local chosen
		for _, tile in ipairs(tiles) do
			local on = Chosen(key) == tile.choice
			tile.lit:Go(on and 1 or 0)
			chosen = on and tile or chosen
			if tile.paint then
				tile.paint()
			end
		end
		if chosen then
			tiles.marker:To(chosen.x - RING, chosen.y - RING, chosen.width + 2 * RING, chosen.height + 2 * RING)
		else
			tiles.marker:To()
		end
	end
	return tiles
end

-- One of them, with its name `under` it. picture(tile, choice, width, height) draws on tile.face; it can leave a tile.art with
-- a Hover(on), for the picture under the mouse, and a tile.paint() that draws again what follows the settings.
local function Tile(tiles, option, x, y, width, height, size, under, picture)
	local tile = At(CreateFrame("Button", nil, tiles.parent), tiles.parent, x, y, width, height)
	tile.choice, tile.x, tile.y, tile.width, tile.height = option[1], x, y, width, height
	M.Reach(tile, 0, 0, 0, under + size) -- its name counts as on it
	tile.face = CreateFrame("Frame", nil, tile)
	At(tile.face, tile, 0, 0, width, height)
	tile.face:SetClipsChildren(true)
	local rim = CreateFrame("Frame", nil, tile)
	rim:SetAllPoints()
	rim:SetFrameLevel(tile:GetFrameLevel() + 30) -- over a small tracker's words
	local edges = Outline(rim, C.white, 0.1, "OVERLAY")
	local name = Text(tile, "GameFontHighlight", size)
	name:SetPoint("TOP", tile, "BOTTOM", 0, -under)
	name:SetJustifyH("CENTER")
	name:SetWordWrap(false)
	name:SetText(option[2])
	-- Bronze when it is the one in use, brighter under the mouse.
	local function Shade()
		local lit, hot = tile.lit.x or 0, tile.hot.x
		local r, g, b = D.Mix(C.white, C.accent, lit)
		name:SetTextColor(r, g, b, SOFT + (1 - SOFT) * math.max(lit, hot))
		Recolor(edges, C.white, (1 - lit) * (0.1 + 0.45 * hot))
	end
	tile.hot = M.Spring(Shade, 0.01, 0)
	tile.lit = M.Spring(Shade, 0.01)
	local function Hot(on, now)
		tile.hot:Go(on and 1 or 0, now)
		if tile.art then
			tile.art:Hover(on)
		end
	end
	tile:SetScript("OnEnter", function()
		Hot(true)
		D.Point(tiles.control)
		Try(tiles.key, option[1])
	end)
	tile:SetScript("OnLeave", function()
		Hot(false)
		D.Unpoint(tiles.control)
		Untry()
	end)
	tile:SetScript("OnHide", function() -- nothing says that the mouse left something that went from under it
		Hot(false, true)
	end)
	D.Pick(tile, function()
		if Chosen(tiles.key) ~= option[1] then
			Choose(tiles.key, option[1])
		end
	end, D.Sinking(tile, tiles.marker))
	picture(tile, option[1], width, height)
	tiles[#tiles + 1] = tile
	return tile
end

-- A tab's pictures, all on one line: `width` each and `gap` between them, or sharing the room out. What comes with a theme is only
-- there while that is on, so each theme that has something of its own has a line of its own: body:Pictures() shows the right one.
local PICTURES, HEIGHT, GAP = 25, 90, 14 -- how far down a tab they are, how tall, and between two of them
local function PictureLine(body, spec, picture, width, gap)
	local lines, themed = {}, {}
	for _, option in ipairs(spec.options) do
		themed[option.theme or ""] = true
	end
	gap = gap or GAP
	function body:Pictures()
		local theme = Q.ThemeKey()
		local key = themed[theme] and theme or ""
		local tiles = lines[key]
		if not tiles then
			local options = {}
			for _, option in ipairs(spec.options) do
				if not option.theme or option.theme == key then
					options[#options + 1] = option
				end
			end
			local count = #options
			local wide = width or (W - 2 * IN - gap * (count - 1)) / count
			local line = CreateFrame("Frame", nil, body)
			line:SetAllPoints()
			tiles = Tiles(line, spec.k, count)
			for index, option in ipairs(options) do
				Tile(tiles, option, IN + (index - 1) * (wide + gap), PICTURES, wide, HEIGHT, 13, 9, picture)
			end
			lines[key] = tiles
		end
		if body.tiles and body.tiles ~= tiles then
			body.tiles.parent:Hide()
		end
		tiles.parent:Show()
		body.tiles = tiles
		tiles:Refresh()
	end
end

-- A tab's fine tuning is all on one line, FINE down it. Each setting there is a name, and `room` further on a slider or a few words to
-- choose from, `width` in all. line:Place(x) shows it there, and with nothing hides it. While it waits for another
-- setting (`enabledBy` and `needs` in OptionsPages.lua) it is dimmed and says so under the mouse; waiting for one on another page, it
-- has the link there instead. The slider of a setting that is kept in two places has a `kFn` that says which.
local FINE, FINE_HEIGHT, VALUE = 168, 25, 46
-- Sliders whose setting goes with the hand between two steps, and what draws that on the real tracker: only the panel, or a theme's art.
local FOLLOWS = { backgroundStrength = F.ApplyPanel, opacity = F.ApplyPanel, pictureOpacity = F.ApplyPanel, cornerSize = F.ApplyPanel,
	padding = F.ApplyPanel, effectStrength = F.ApplyPanel, headMap = T.LayoutTheme, questMap = T.LayoutTheme }
local function FineNote(body, x, size, alpha)
	local note = Words(body, size, x, FINE + 12.5 - size / 2, alpha)
	note:SetWordWrap(false)
	return note
end

local function Line(body, spec, room, width)
	local line = At(CreateFrame("Frame", nil, body), body, 0, FINE, width, FINE_HEIGHT)
	line.key = spec.k
	Words(line, 13, 0, 6, INK):SetText(spec.label)
	local control = At(CreateFrame("Frame", nil, line), line, room, 0, width - room, FINE_HEIGHT)
	local function Key()
		return spec.kFn and spec.kFn() or spec.k
	end
	local function Get()
		return Q.Get(Key())
	end
	local function Set(value)
		Q.Set(Key(), value)
		Changed(Key())
	end
	local function Enter()
		D.Point(line)
	end
	local function Leave()
		D.Unpoint(line)
	end
	local refresh
	if spec.options then
		local gap = 15
		local how = { height = FINE_HEIGHT, line = { gap = gap, alpha = SOFT, y = FINE_HEIGHT, thick = 2, over = 0 }, enter = function(value)
			Enter()
			Try(spec.k, value)
		end, leave = function()
			Leave()
			Untry()
		end }
		local holder
		holder, refresh = D.Segments(control, spec.options, how, Get, function(value)
			Choose(spec.k, value)
		end)
		holder:SetPoint("TOPLEFT", -gap / 2, 0)
		line.Nudge = holder.Nudge
	else
		local slider, box = D.SliderBar(control, spec, width - room - VALUE, FINE_HEIGHT, { bare = true, get = Get, set = Set, usual = function()
			return Q.Own(Key())
		end, follow = FOLLOWS[spec.k] and function(value)
			Q.Set(Key(), value)
			FOLLOWS[spec.k]()
			PaintSample()
		end })
		slider:SetPoint("LEFT", 0, 0.5) -- level with the middle of the letters
		M.Reach(slider, 4, 6, 4.5, 4.5) -- as tall as the line
		box:SetPoint("RIGHT")
		refresh = slider.Refresh
		function line.Nudge(across)
			if across ~= 0 then
				slider:Nudge(across)
			end
			return across ~= 0
		end
		line:EnableMouse(true)
		for _, part in ipairs({ line, slider }) do
			part:HookScript("OnEnter", Enter)
			part:HookScript("OnLeave", Leave)
		end
	end
	local cover = CreateFrame("Frame", nil, line)
	cover:SetAllPoints()
	cover:SetFrameLevel(control:GetFrameLevel() + 20)
	cover:EnableMouse(true)
	cover:EnableMouseWheel(true) -- else the slider under it would take it
	cover:SetScript("OnEnter", function(self)
		D.tip.Point(D.WaitsFor(spec), { self })
	end)
	cover:SetScript("OnLeave", function()
		D.tip.Point()
	end)
	local dim = M.Spring(function(alpha)
		line:SetAlpha(alpha)
	end, 0.01)
	local link
	function line:Place(x)
		line:SetShown(x ~= nil)
		if not x then
			return
		end
		At(line, body, x, FINE)
		refresh()
		local words, key = D.WaitsFor(spec)
		local away = words and where[key] == nil and key ~= "theme"
		cover:SetShown(words and not away)
		control:SetShown(not away)
		dim:Go(words and not away and 0.4 or 1)
		if away and not link then
			link = D.Link(line)
			link:SetPoint("LEFT", room, 0)
		end
		if link then
			link:SetShown(away)
		end
		if away then
			link:Set(words, key, W - IN - x - room)
		end
	end
	return line
end

local function Lines(body, group, sizes)
	body.lines = {}
	for index, size in ipairs(sizes) do
		body.lines[index] = Line(body, group[3][index + 1], size[1], size[2])
	end
end

-- What a setting waits for on another page, as a link in the place of `note`.
local function Waiting(body, note)
	local link = D.Link(body)
	return function(spec, x)
		local words, key = D.WaitsFor(spec)
		note:SetShown(not words)
		link:SetShown(words ~= nil)
		if words then
			link:SetPoint("LEFT", body, "TOPLEFT", x, -FINE - 12.5)
			link:Set(words, key, 300)
		end
	end
end

-- Makes `row` and the `pill` on it one switch: get() says whether it is on, flip() turns it over, and try() shows that on the tracker while
-- the mouse is there. The arrow keys turn it too: right is on.
local function Switch(row, pill, get, flip, try)
	for _, part in ipairs({ row, pill }) do
		part:SetScript("OnEnter", function()
			D.Point(row)
			try()
		end)
		part:SetScript("OnLeave", function()
			D.Unpoint(row)
			Untry()
		end)
		D.Pick(part, flip, pill.press, row)
	end
	function row.Nudge(across)
		if across ~= 0 and get() ~= (across > 0) then
			D.Change(flip, row)
		end
		return across ~= 0
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Themes: on or off, each one as the player has made it, and what they changed in the look that is on
------------------------------------------------------------------------------------------------------------------------
local THEME_WIDTH, THEME_GAP = 148, 14
local CHIP, CHIP_STEP, CHIP_LINES = 26, 29, 2 -- a chip's height, from one line of them to the next, and how many lines there is room for
local CHANGED = 146 -- how far down the tab the first line is, under the themes' names

local cards = {} -- the small trackers in the pictures

-- look(choice) is what the one of that choice is drawn in.
local function SmallTrackers(look)
	return function(tile, choice)
		local small = NewSample(tile.face, SHORT, 0.62, 13)
		small.stale = true
		cards[#cards + 1] = small
		function tile.paint()
			small:Paint(look(choice))
		end
	end
end

-- A thing the player changed, with a cross that puts it back; the rest of it opens its tab.
local function Chip(parent)
	local chip = CreateFrame("Button", nil, parent)
	local fill = Solid(chip, "BACKGROUND", C.white, 0.07)
	fill:SetAllPoints()
	local text = Text(chip, "GameFontHighlight", 13, INK)
	local square = Square(chip, 9, 7, 12)
	local cross = CreateFrame("Button", nil, chip)
	cross:SetSize(16, 16)
	cross:SetPoint("RIGHT", -6, 0)
	M.Reach(cross, 6, 6, 5, 5) -- as tall as the chip
	local strokes = D.Cross(cross, 8, 0.6)
	local hot = M.Spring(function(x)
		fill:SetColorTexture(1, 1, 1, 0.07 + 0.05 * x)
	end, 0.01, 0)
	local lit = M.Spring(function(x)
		Recolor(strokes, C.white, 0.6 + 0.4 * x)
	end, 0.01, 0)
	for _, part in ipairs({ { chip, hot }, { cross, lit } }) do
		part[1]:SetScript("OnEnter", function()
			part[2]:Go(1)
		end)
		for _, script in ipairs({ "OnLeave", "OnHide" }) do
			part[1]:SetScript(script, function()
				part[2]:Go(0)
			end)
		end
	end
	M.Press(chip, function()
		Open(chip.things[1].k)
	end)
	PutsBack(cross, function()
		return chip.things
	end)
	chip.name = text
	-- `list` is what it stands for: one setting, or all that was changed on a tab, by the tab's `name`.
	function chip:Set(list, name)
		local color = not name and list[1].colour
		chip.things = list
		-- "On headings" says little away from its tab.
		text:SetText(name or THEME_ONLY[where[list[1].k]] and O.NameOf(list[1]) or list[1].label)
		text:SetPoint("LEFT", color and 28 or 12, 0)
		square:SetShown(color or false)
		if color then
			square:Paint(Chosen(list[1].k) ~= "difficulty" and Q.Color(list[1].k) or nil)
		end
		local width = (color and 28 or 12) + math.ceil(text:GetStringWidth()) + 26
		chip:SetSize(width, CHIP)
		return width
	end
	return chip
end

-- Themes on, with the one that was on last, or off.
local function MakeSwitch(body)
	local row = At(CreateFrame("Button", nil, body), body, IN, PICTURES - 4, 146, 26)
	local name = Text(row, "GameFontHighlight", 18, INK)
	name:SetPoint("LEFT")
	name:SetText("Themes")
	local pill = D.Pill(row, 42, 22, 3)
	pill:SetPoint("RIGHT")
	local note = Words(body, 13, IN, PICTURES + 32, SOFT)
	note:SetWidth(150)
	note:SetSpacing(3)
	local function Other()
		return Themed() and "original" or Q.db.lastTheme
	end
	Switch(row, pill, Themed, function()
		Choose("theme", Other())
	end, function()
		Try("theme", Other())
	end)
	function row:Refresh()
		pill:SetOn(Themed())
		note:SetText(Themed() and "Your plain tracker is kept just as you left it. Turn this off to go back to it."
			or "Off. This is your plain tracker, with the border and background you gave it.")
	end
	row.key = "theme"
	return row
end

local function MakeTheme(group, names)
	local body = NewBody()
	local spec = group[3][1]
	body.switch = MakeSwitch(body)
	Fill(body, IN + 168, PICTURES, 1, HEIGHT + GAP, C.white, 0.09)
	local themes, picture = Tiles(body, spec.k, #spec.options - 1), SmallTrackers(Q.Resolve)
	local left, at = IN + 188, 0
	for _, option in ipairs(spec.options) do
		if option[1] ~= "original" then -- that one is the switch turned off
			Tile(themes, option, left + at * (THEME_WIDTH + THEME_GAP), PICTURES, THEME_WIDTH, HEIGHT, 13, 9, picture)
			at = at + 1
		end
	end
	body.tiles = themes
	local title, note = Words(body, 14, IN, CHANGED + 6, INK), Words(body, 13, left, CHANGED + 7, SOFT)
	local chips = {}

	-- Puts the chips in lines and returns how many lines it took. Each entry is what chip:Set takes.
	local function Lay(entries)
		local x, line = left, 1
		for index, entry in ipairs(entries) do
			local chip = chips[index] or Chip(body)
			chips[index] = chip
			local width = chip:Set(entry[1], entry[2])
			if x > left and x + width > W - IN then
				x, line = left, line + 1
			end
			At(chip, body, x, CHANGED + (line - 1) * CHIP_STEP)
			chip:Show()
			x = x + width + 8
		end
		for index = #entries + 1, #chips do
			chips[index]:Hide()
		end
		return line
	end

	function body:Refresh()
		body.switch:Refresh()
		themes:Refresh()
		local list = ChangedThings()
		title:SetText(#list > 0 and "You changed" or Themed() and ThemeName() .. ", as it comes" or "Themes are off")
		note:SetText(Themed() and "Change anything you like in the tabs above. Each theme keeps its own changes."
			or "Click one to turn themes on with it.")
		note:SetShown(#list == 0)
		-- A chip each; where they don't fit, those of a tab become one: the colours first, then tab by tab.
		local joined = {}
		for _, join in ipairs({ false, "colours", "background", "effects", "border", "maps", "text" }) do
			joined[join] = true
			local entries, seen = {}, {}
			for _, thing in ipairs(list) do
				local from = where[thing.k]
				if not joined[from] then
					entries[#entries + 1] = { { thing } }
				elseif not seen[from] then
					seen[from] = true
					entries[#entries + 1] = { ChangedThings(from), names[from] }
				end
			end
			if Lay(entries) <= CHIP_LINES then
				break
			end
		end
	end
	return body
end

------------------------------------------------------------------------------------------------------------------------
-- Title & maps: the picture behind the title, and how strongly the zone's map shows on its heading and behind its quests
------------------------------------------------------------------------------------------------------------------------
local function MakeMaps(group)
	local body, spec = NewBody(), group[3][1]
	PictureLine(body, spec, SmallTrackers(function(choice)
		return Q.Resolve(Q.ThemeKey(), { titlePicture = choice })
	end), THEME_WIDTH, THEME_GAP)
	local left, step = IN + 130, 316
	FineNote(body, IN, 14, INK):SetText("The zone's map")
	Lines(body, group, { { 90, 286 }, { 104, 296 } })
	local link = D.Link(body)
	link:SetPoint("LEFT", body, "TOPLEFT", left, -FINE - 12.5)
	body.instead = link
	function body:Refresh()
		body:Pictures()
		local words, key = D.WaitsFor(group[3][2]) -- both sliders wait for the same: without headings there are no maps
		link:SetShown(words ~= nil)
		if words then
			link:Set(words, key, W - IN - left)
		end
		for index, line in ipairs(body.lines) do
			line:Place(not words and left + (index - 1) * step or nil)
		end
	end
	return body
end

------------------------------------------------------------------------------------------------------------------------
-- Background: the sets down the side, and all of one beside them
------------------------------------------------------------------------------------------------------------------------
local SETS_WIDTH, SET_ROW, SET_ROWS = 142, 24, 6 -- the list of sets: its width, a line of it, and how many show at once
local PICTURES_LEFT, PICTURE_STEP = IN + 164, 76
local GRID = 12 -- how far down the tab they start

-- The sets that aren't a theme's own; those are offered in their theme, without this list. `first`: the number of the first.
local function OpenSets()
	local sets, first = {}, nil
	for index, set in ipairs(Q.BACKGROUND_SETS) do
		if not set.theme then
			sets[#sets + 1], first = set, first or index
		end
	end
	return sets, first
end

-- look(index) shows one of `sets`, whose first has the number `first`. list:Mark(index, home) marks the one on show, and with a dot
-- the one that what is in use is in.
local function SetList(body, look, sets, first)
	local rows = {}
	local list = At(CreateFrame("Frame", nil, body), body, IN - 14, GRID, SETS_WIDTH, SET_ROWS * SET_ROW)
	list:SetClipsChildren(true)
	local inside = At(CreateFrame("Frame", nil, list), list, 0, 0, SETS_WIDTH, #sets * SET_ROW)
	local band, edge = inside:CreateTexture(nil, "BACKGROUND"), Solid(inside, "ARTWORK", C.accent)
	band:SetSize(SETS_WIDTH, SET_ROW)
	Q.Fade(band, "HORIZONTAL", C.accent, 0.2, 0)
	edge:SetSize(2, SET_ROW)
	local mark = M.Spring(function(y)
		band:SetPoint("TOPLEFT", 0, -y)
		edge:SetPoint("TOPLEFT", 0, -y)
		for index, row in ipairs(rows) do
			row.near = math.max(0, 1 - math.abs(y / SET_ROW - index + 1))
			row.Shade()
		end
	end, 0.15)
	for index, set in ipairs(sets) do
		local row = At(CreateFrame("Button", nil, inside), inside, 0, (index - 1) * SET_ROW, SETS_WIDTH, SET_ROW)
		row.set = first + index - 1
		local name = Text(row, "GameFontHighlight", 14, SOFT)
		name:SetPoint("LEFT", 14, 0)
		name:SetWordWrap(false)
		name:SetText(set.name)
		row.dot = Solid(row, "ARTWORK", C.accent)
		row.dot:SetSize(6, 6)
		row.dot:SetPoint("LEFT", name, "RIGHT", 9, 0)
		Round(row.dot, row)
		function row.Shade()
			local near = row.near or 0
			local r, g, b = D.Mix(C.white, C.accent, near)
			name:SetTextColor(r, g, b, SOFT + (1 - SOFT) * math.max(near, row.hot.x))
		end
		row.hot = M.Spring(row.Shade, 0.01, 0)
		row:SetScript("OnEnter", function()
			row.hot:Go(1)
		end)
		for _, script in ipairs({ "OnLeave", "OnHide" }) do
			row:SetScript(script, function()
				row.hot:Go(0)
			end)
		end
		rows[index] = row
	end
	for _, row in ipairs(rows) do
		M.Press(row, function(one)
			look(one.set)
		end, nil, nil, nil, rows)
	end

	-- With more sets than show at once, the wheel goes through them. The names fade out where the list goes on.
	local most = math.max(0, #rows - SET_ROWS) * SET_ROW
	local ends, scroll = {}, nil
	if most > 0 then
		for index, turn in ipairs({ 1, -1 }) do -- up and down
			local over = At(CreateFrame("Frame", nil, body), body, IN - 14, GRID + (index - 1) * (SET_ROWS - 1) * SET_ROW, SETS_WIDTH, SET_ROW)
			over:SetFrameLevel(list:GetFrameLevel() + 10)
			local shade, arrow = over:CreateTexture(nil, "ARTWORK"), D.Arrow(over, 12)
			shade:SetAllPoints()
			Q.Fade(shade, "VERTICAL", C.window, index == 1 and 0 or 0.85, index == 1 and 0.85 or 0)
			arrow:SetPoint("CENTER", over, "RIGHT", -10, 0)
			arrow:SetRotation(turn * math.pi / 2)
			ends[index] = over
		end
		scroll = M.Spring(function(y)
			At(inside, list, 0, -y)
			ends[1]:SetAlpha(math.min(1, y / SET_ROW))
			ends[2]:SetAlpha(math.min(1, (most - y) / SET_ROW))
		end, 0.15)
		scroll:Go(0)
		list:EnableMouseWheel(true)
		list:SetScript("OnMouseWheel", function(_, delta)
			scroll:Go(math.max(0, math.min(most, scroll.to - delta * SET_ROW)))
		end)
	end

	function list:Mark(index, home)
		local y = (index - first) * SET_ROW
		mark:Go(y)
		for _, row in ipairs(rows) do
			row.dot:SetShown(row.set == home and row.set ~= index)
		end
		if scroll then -- into view, clear of the end where the list goes on
			local from, to = math.min(most, y - SET_ROW), math.max(0, y - (SET_ROWS - 2) * SET_ROW)
			scroll:Go(math.max(math.min(scroll.to, math.max(0, from)), math.min(most, to)))
		end
	end
	return list
end

local function BackgroundPicture(tile, choice, width, height)
	if choice == "none" then
		Scene(tile.face, 0.33, 0.59, 0.6, 0.835) -- ferns beside the path
		return
	end
	tile.art = At(F.BackgroundSample(tile.face, width, height), tile.face, 0, 0)
	tile.art:ShowStyle(choice)
end

local function MakeBackground(group)
	local body = NewBody()
	local grids = {} -- the pictures of each set, made when it is first shown
	local shown, last -- the set on show, and the background that was in use when that was last looked at
	local list, between
	local turn = M.Turn(function(grid, alpha, drop)
		At(grid, body, grid.left, GRID + drop)
		grid:SetAlpha(alpha)
	end)
	local function Grid(index)
		local grid = grids[index]
		if not grid then
			grid = CreateFrame("Frame", nil, body)
			grid:SetSize(W - IN - PICTURES_LEFT, 2 * PICTURE_STEP)
			grid:Hide()
			grids[index] = grid
			local options, gap = { group[3][1].options[1] }, 12 -- None first
			for _, background in ipairs(Q.BACKGROUND_SETS[index]) do
				options[#options + 1] = { background.key, background.name }
			end
			grid.left = PICTURES_LEFT
			if Q.BACKGROUND_SETS[index].theme then -- a theme's own and Plain dark: a line of larger ones, as on the other tabs
				grid.left = IN
				grid.tiles = Tiles(grid, "background", 3)
				options[3] = { "plain", Q.FindBackground("plain").name }
				for at, option in ipairs(options) do
					Tile(grid.tiles, option, (at - 1) * (THEME_WIDTH + THEME_GAP), PICTURES - GRID, THEME_WIDTH, HEIGHT, 13, 9, BackgroundPicture)
				end
				return grid
			end
			grid.tiles = Tiles(grid, "background", 5)
			local width = (grid:GetWidth() - 4 * gap) / 5
			for at, option in ipairs(options) do
				Tile(grid.tiles, option, (at - 1) % 5 * (width + gap), math.floor((at - 1) / 5) * PICTURE_STEP, width, 50, 12, 6, BackgroundPicture)
			end
		end
		return grid
	end
	local function Home()
		local chosen = Chosen("background")
		return Q.ThemeSet() or chosen ~= "none" and Q.FindBackground(chosen).set or nil
	end
	local function Look(index)
		index = Q.ThemeSet() or not Q.BACKGROUND_SETS[index].theme and index or Q.FindBackground("plain").set
		shown = index
		local grid = Grid(index)
		if grid:IsShown() then
			grid.tiles:Refresh()
		else -- it isn't kept up to date while it is hidden
			M.Still(grid.tiles.Refresh, grid.tiles)
		end
		body.tiles, body.pictures = grid.tiles, grid
		turn:To(grid)
		local all = Q.ThemeSet() == nil
		list:SetShown(all)
		between:SetShown(all)
		if all then
			list:Mark(index, Home())
		end
	end
	body.Look = Look
	list = SetList(body, Look, OpenSets())
	between = Fill(body, IN + 142, GRID, 1, 144, C.white, 0.09)
	Lines(body, group, { { 70, 204 }, { 72, 204 }, { 88, 276 } })
	local none = FineNote(body, IN, 13, SOFT)
	none:SetText("Nothing behind your quests: the game shows through")
	-- `opened`: it opens at the set of the background in use, or with none at the theme's own. After that it stays where the
	-- player went, until another background is in use.
	function body:Refresh(opened)
		local chosen = Chosen("background")
		if opened or not shown then
			shown = Home() or Q.FindBackground(Q.Own("background")).set
		elseif chosen ~= last then
			shown = Home() or shown
		end
		last = chosen
		Look(shown)
		local on, own = Q.Get("backdrop"), Q.ThemeSet() ~= nil
		for index, line in ipairs(body.lines) do
			local x = ({ 0, 234, 466 })[index]
			if own then -- a theme's ground is a still light, so only how dark it is can be chosen
				x = index == 2 and 0 or nil
			end
			line:Place(on and x and IN + x or nil)
		end
		none:SetShown(not on)
	end
	return body
end

------------------------------------------------------------------------------------------------------------------------
-- Effects: what moves behind the quests, and what happens on a quest as you focus it; both only in a theme
------------------------------------------------------------------------------------------------------------------------
-- A picture of one is a piece of a whole tracker with it on: { x, y, width } of its list, in the tracker's own units.
local PIECES = {
	coast = { 95, 70, 215 }, compass = { 140, 205, 173 }, gryphon = { 110, 50, 203 }, spyglass = { 113, 28, 200 },
	undiscovered = { 110, 30, 200 }, windmill = { 113, 160, 200 }, kite = { 165, 60, 148 }, kodo = { 130, 290, 183 },
	grass = { 140, 294, 172 }, pipe = { 120, 105, 190 }, thunder = { 10, 30, 180 },
	coin = { 0, 24, 92 }, ink = { 0, 26, 184 }, written = { 0, 26, 184 }, pin = { 180, 26, 120 }, wolf = { 180, 26, 112 },
	lightning = { 0, 10, 110 }, feather = { 115, 14, 125 }, sun = { 0, 28, 80 }, ping = { 0, 26, 92 },
	level = { 0, 26, 184 }, seal = { 100, 22, 130 },
	wisp = { 126, 166, 144 }, pond = { 61, 257, 252 }, butterflies = { 185, 15, 110 }, boughs = { 120, 6, 190 }, nightsaber = { 128, 284, 182 },
	wispfall = { 0, 26, 110 }, star = { 0, 4, 150 }, lily = { 0, 26, 92 }, stag = { 56, 0, 172 }, portal = { 0, 26, 110 },
}
local NO_PIECE = { effect = { 151, 26, 161 }, focusEffect = { 0, 26, 184 } }
local LIST_X, LIST_Y = 5, 32 -- where the list of that tracker starts, from its own top left
local BARE = { { "zone", 28, 4, here = true, open = true } } -- no quests over an effect on the list, so it can be seen
local FOCUSED = { BARE[1], { "quest", 969, 57, rate = 2, focused = true }, { "goal", 12334, 1, 4 } }

local function EffectPicture(key)
	return function(tile, choice, width)
		local piece = PIECES[choice] or NO_PIECE[key]
		local scale = width / piece[3]
		local view = At(CreateFrame("Frame", nil, tile.face), tile.face, -(piece[1] + LIST_X) * scale, -(piece[2] + LIST_Y) * scale,
			326 * scale, 416 * scale)
		local small = NewSample(view, key == "effect" and BARE or FOCUSED, scale, 4)
		small.stale, small.shows = true, key
		small.lines[1].list:SetAlpha(0) -- only the heading's band
		cards[#cards + 1] = small
		if key == "effect" then
			tile.art = small
		end
		function tile.paint()
			small:Paint(Q.Resolve(Q.ThemeKey(), { effect = key == "effect" and choice or "none", effectStrength = 1, effectPlace = "behind",
				focusEffect = key == "focusEffect" and choice or "none" }))
		end
	end
end

local function MakeEffects(group)
	local body = NewBody()
	local kinds = { group[3][1], group[3][4] }
	local grids = {} -- the pictures of each theme's two lists, made when each is first shown
	local turn = M.Turn(function(grid, alpha, drop)
		At(grid, body, PICTURES_LEFT, GRID + drop)
		grid:SetAlpha(alpha)
	end)
	local function Grid(spec)
		local theme = Q.ThemeKey()
		local name = theme .. spec.k
		local grid = grids[name]
		if not grid then
			grid = At(CreateFrame("Frame", nil, body), body, PICTURES_LEFT, GRID, W - IN - PICTURES_LEFT, 2 * PICTURE_STEP) -- else what is on it has no size
			grid:Hide()
			grids[name] = grid
			grid.tiles = Tiles(grid, spec.k, 5)
			local gap, at, picture = 12, 0, EffectPicture(spec.k)
			local width = (grid:GetWidth() - 4 * gap) / 5
			for _, option in ipairs(spec.options) do
				if not option.theme or option.theme == theme then
					Tile(grid.tiles, option, at % 5 * (width + gap), math.floor(at / 5) * PICTURE_STEP, width, 50, 12, 6, picture)
					at = at + 1
				end
			end
		end
		return grid
	end
	local list = SetList(body, function(index)
		effectList = index
		page:Refresh()
	end, { { name = "Background" }, { name = "Quest focus" } }, 1)
	Fill(body, IN + 142, GRID, 1, 144, C.white, 0.09)
	Lines(body, group, { { 70, 204 }, { 56, 330 } })
	local note = FineNote(body, IN, 13, SOFT)
	local wait = Waiting(body, note)
	function body:Refresh()
		local spec = kinds[effectList]
		local grid = Grid(spec)
		if grid:IsShown() then
			grid.tiles:Refresh()
		else -- it isn't kept up to date while it is hidden
			M.Still(grid.tiles.Refresh, grid.tiles)
		end
		body.tiles, body.pictures = grid.tiles, grid
		turn:To(grid)
		list:Mark(effectList, effectList)
		local effect = effectList == 1 and Q.Effect() or nil
		body.lines[1]:Place(effect and IN or nil)
		body.lines[2]:Place(effect and effect.front and IN + 244 or nil)
		note:SetText(effectList == 2 and "Click a quest on the tracker above to see it" or "Nothing moves behind your quests")
		wait(spec, effect and IN + 612 or IN)
		if effect then
			note:Hide()
		end
	end
	return body
end

------------------------------------------------------------------------------------------------------------------------
-- Border, Icons and Text: a line of pictures each
------------------------------------------------------------------------------------------------------------------------
-- A small panel with that border, on the background in use.
local function BorderPicture(tile, choice, width, height)
	World(tile.face)
	local owner = CreateFrame("Frame", nil, tile.face) -- over the world
	owner:SetAllPoints()
	local backdrop, drawn = F.NewBackdrop(owner), nil
	function tile.paint()
		local background = Q.Get("backdrop") and Q.Background().key or "plain"
		local now = Q.ThemeKey() .. background
		if now == drawn then
			return
		end
		drawn = now
		local trying = Values("borderFinish", choice)
		for key, value in pairs({ backdrop = true, background = background, backgroundStrength = 1, pictureOpacity = 1, opacity = 1,
			borderWeight = "standard", cornerSize = 10 }) do
			trying[key] = value
		end
		Q.WithLook(Q.Resolve(Q.ThemeKey(), trying), function()
			backdrop:Read(1)
			backdrop:Layout(14, 14, width - 28, height - 28)
		end)
	end
end

local function MakeBorder(group)
	local body = NewBody()
	PictureLine(body, group[3][1], BorderPicture)
	Lines(body, group, { { 84, 276 }, { 70, 210 }, { 74, 210 } })
	local bare = FineNote(body, IN, 13, SOFT)
	bare:SetText("No background and no border: only your quests show")
	function body:Refresh()
		body:Pictures()
		local border, framed = Chosen("borderFinish"), F.Framed()
		local thickness, corners, padding
		if border ~= "none" then
			thickness, corners, padding = IN, IN + 292, W - IN - 210
		elseif framed then -- a background by itself has corners too
			corners, padding = IN, IN + 240
		end
		body.lines[1]:Place(thickness)
		body.lines[2]:Place(corners)
		body.lines[3]:Place(padding)
		bare:SetShown(not framed)
	end
	return body
end

-- The kinds of quest icon: each in progress, ready to hand in, and focused.
local ICON_STATES = { {}, { complete = true }, { focused = true } }
local function IconPicture(tile, choice, width)
	local step = math.min(46, width * 0.31) -- closer where there are more kinds, so that a focused one keeps clear of the edge
	Solid(tile.face, "BACKGROUND", { 0.03, 0.045, 0.085 }):SetAllPoints()
	for spot, state in ipairs(ICON_STATES) do
		local slot = CreateFrame("Frame", nil, tile.face)
		slot:SetSize(26, 26)
		slot:SetPoint("CENTER", (spot - 2) * step, 0)
		local icon = T.NewPoiArt(slot)
		icon:Draw(choice, state, 26)
		icon:Show()
	end
end

local function MakeIcons(group)
	local body, spec = NewBody(), group[3][1]
	PictureLine(body, spec, IconPicture)
	local note = FineNote(body, IN, 13, SOFT)
	note:SetText("In progress, ready to hand in, and the quest you focus")
	local wait = Waiting(body, note)
	function body:Refresh()
		body:Pictures()
		wait(spec, IN)
	end
	return body
end

-- A quest and its goal over the open world, in the colours they have.
local function EdgePicture(tile, choice, width, height)
	World(tile.face)
	local x = width / 2 - 62
	local title, goal = Words(tile.face, 14, x, height / 2 - 17), Words(tile.face, 13, x + 8, height / 2 + 3)
	title.size, goal.size = 14, 13
	for _, text in ipairs({ title, goal }) do
		text:SetWordWrap(false)
		text:SetWidth(width - x - 14)
	end
	local function Paint()
		Tint(title, Q.Get("difficulty") and DifficultyColor(2) or Q.Color("colorTitle"))
		Tint(goal, Q.Color("colorObjective"))
		title:SetText(D.PreviewQuest(969))
		goal:SetText("- " .. T.MarkGoal("1/4 ", true) .. D.PreviewItem(12334))
	end
	function tile.paint()
		Q.WithLook(Q.Resolve(Q.ThemeKey(), { textEdge = choice }), Paint)
	end
end

-- Under the text edges is a switch for bold zone headings. While it can't be used, it says why instead.
local function Bold(body, spec)
	local bold = At(CreateFrame("Button", nil, body), body, IN, FINE, 190, FINE_HEIGHT)
	Words(bold, 13, 0, 6, INK):SetText(spec.label)
	local why = Words(bold, 12, 150, 6.5, FAINTER)
	why:SetText("Not with Outline")
	local switch = D.Pill(bold, 34, 18, 3)
	switch:SetPoint("LEFT", 150, 0)
	Switch(bold, switch, function()
		return Q.Get(spec.k) and true or false
	end, function()
		Choose(spec.k, not Q.Get(spec.k))
	end, function()
		Try(spec.k, not Q.Get(spec.k))
	end)
	function bold:Refresh()
		local waits = D.WaitsFor(spec) ~= nil
		switch:SetOn(Q.Get(spec.k))
		switch:SetShown(not waits)
		why:SetShown(waits)
		bold:EnableMouse(not waits)
	end
	bold.key = spec.k
	return bold
end

local function MakeText(group)
	local body = NewBody()
	PictureLine(body, group[3][1], EdgePicture)
	local bold = Bold(body, group[3][2])
	body.lines = { bold }
	function body:Refresh()
		body:Pictures()
		bold:Refresh()
	end
	return body
end

------------------------------------------------------------------------------------------------------------------------
-- Colours: the parts by name beside the tracker, and under it the colours for the one that is picked
------------------------------------------------------------------------------------------------------------------------
local SWATCH, SQUARE = 36, 43 -- the colours to pick from: how large, and how far down the tab
local PALETTE = {
	{ "d9b04a", "Classic gold" }, { "ffd100", "Bright gold" }, { "f2dfa0", "Pale gold" }, { "dca77f", "Bronze" },
	{ "c27a4a", "Copper" }, { "e89b2e", "Amber" }, { "ede6d6", "Ivory" }, { "cccccc", "Silver grey" },
	{ "8ec9f0", "Ice blue" }, { "1f9eff", "Blue" }, { "4fd1b5", "Teal" }, { "1aff1a", "Bright green" },
	{ "e88fa0", "Rose" }, { "b79cf0", "Violet" },
}
local HUES = { { 1, 0.2, 0.2 }, { 1, 0.85, 0.2 }, { 0.3, 0.95, 0.35 }, { 0.2, 0.85, 0.95 }, { 0.35, 0.45, 1 },
	{ 0.95, 0.35, 0.9 }, { 1, 0.2, 0.2 } } -- across the Any colour square

local function PaletteName(hex)
	for _, entry in ipairs(PALETTE) do
		if entry[1] == hex then
			return entry[2]
		end
	end
end

-- What a colour is called on the page. A theme's own has the first square, but for quest titles: that is By difficulty's, and
-- the theme's own colour is one of the palette or has a square after it.
local OTHER = "Your own"
local function NameOf(key, hex)
	if hex == "difficulty" then
		return "By difficulty"
	end
	local own = hex == Q.Own(key) and (Q.Look() and ThemeName() .. "'s own" or "The usual one")
	if key == "colorTitle" then
		return PaletteName(hex) or own or OTHER
	end
	return own or PaletteName(hex) or OTHER
end

-- The names beside the tracker, each level with a place its part shows (LINES), in a frame over the picture of the world.
local parts = {} -- by key
local names
local SMALL = 16 -- the square beside a name

-- The mouse is on a part, by its name or on the tracker; nil when it leaves. The real tracker is shaded there too.
local function Point(key)
	M.Later("part", function()
		for name, part in pairs(parts) do
			part.hot:Go(name == key and 1 or 0)
		end
		sample:Ring(key)
		D.Point(key and specs[key], key and specs[key].hl)
	end)
end

local function MakeNames(group)
	names = At(CreateFrame("Frame", nil, page), page, 0, 0, W, STAGE)
	names:SetFrameLevel(page:GetFrameLevel() + 10) -- over the shade at the picture's sides
	names:Hide()
	-- From the middle of the page to the end of the short line that leads from a name to the tracker.
	local reach = TRACKER / 2 - 8 + 4
	local markers = {}
	for _, spec in ipairs(group[3]) do
		local place = sample.places[spec.k]
		local side = place[1] -- 1 on the right, -1 on the left
		local part = CreateFrame("Button", nil, names)
		local text = Text(part, "GameFontHighlight", 14, INK)
		text:SetWordWrap(false)
		text:SetText(spec.label)
		local wide = 20 + 2 + SMALL + 12 + math.ceil(text:GetStringWidth()) + 6
		part:SetSize(wide, 22)
		local function X(from, width) -- `from` the tracker outwards
			return side > 0 and from or wide - from - width
		end
		local line = Fill(part, X(0, 20), 10.5, 20, 1, C.white, 0.35)
		local square = Square(part, X(22, SMALL), 3, SMALL)
		text:SetPoint(side > 0 and "LEFT" or "RIGHT", side * (22 + SMALL + 12), 0)
		text:SetJustifyH(side > 0 and "LEFT" or "RIGHT")
		local function Shade()
			local lit, hot = part.lit.x or 0, part.hot.x
			local r, g, b = D.Mix(C.white, C.accent, lit)
			text:SetTextColor(r, g, b, INK + (1 - INK) * math.max(lit, hot))
			line:SetColorTexture(r, g, b, math.max(0.35 + 0.35 * hot, lit))
		end
		part.hot = M.Spring(Shade, 0.01, 0)
		part.lit = M.Spring(Shade, 0.01)
		part.name, part.key = text, spec.k
		part:SetScript("OnEnter", function()
			Point(spec.k)
		end)
		part:SetScript("OnLeave", function()
			Point(nil)
		end)
		M.Press(part, function()
			Open(spec.k)
		end)
		markers[side] = markers[side] or D.Marker(names, Ring)
		local around = RING - 1 -- the square is small: the mark is closer to it
		local x = W / 2 + (side > 0 and reach or -reach - wide) + X(22, SMALL)
		function part:Refresh()
			local y = (place[2].y or 0) + place[3]
			At(part, names, W / 2 + (side > 0 and reach or -reach - wide), y - 11)
			square:Paint(Chosen(spec.k) ~= "difficulty" and Q.Color(spec.k) or nil)
			part.lit:Go(picked == spec.k and 1 or 0)
			if picked == spec.k then
				markers[side]:To(x - around, y - 8 - around, SMALL + 2 * around, SMALL + 2 * around)
				markers[-side]:To()
			end
		end
		parts[spec.k] = part
	end
end

-- The game's own colour wheel, for any colour there is. The tracker on the page follows it as it moves, the real one a moment
-- later. Its Cancel, Esc and a click beside it put back what was there.
local function OpenWheel(key)
	local wheel, start, moved = ColorPickerFrame, Q.Color(key), false
	local before, run = {}, {} -- all it changes, until it closes, is one change for Undo
	for setting in pairs(Values(key, "")) do
		before[setting] = Q.Get(setting)
	end
	local function Byte(value)
		return math.floor(math.max(0, math.min(1, value)) * 255 + 0.5)
	end
	wheel:SetupColorPickerAndShow({
		r = start.r, g = start.g, b = start.b,
		swatchFunc = function()
			local r, g, b = wheel:GetColorRGB()
			-- It also tells of the colour it starts with, a hair off for its rounding: nothing was picked yet.
			moved = moved or math.max(math.abs(r - start.r), math.abs(g - start.g), math.abs(b - start.b)) > 0.006
			if moved then
				D.Change(function()
					Q.SetAll(Values(key, ("%02x%02x%02x"):format(Byte(r), Byte(g), Byte(b))))
				end, run)
				page:Refresh()
				Q.Debounce("colour wheel", 0.1, function()
					Q.Apply(true)
				end)
			end
		end,
		cancelFunc = function()
			if moved then
				D.Change(function()
					Q.SetAll(before)
					Changed(key)
				end, run)
			end
		end,
	})
	-- Under the tracker, so that stays in view, and over all of the window. It goes back to its own place when it closes.
	page.wheel = page.wheel or wheel:GetFrameStrata()
	wheel:ClearAllPoints()
	wheel:SetPoint("TOPRIGHT", page, "TOPRIGHT", -IN, -BODY)
	wheel:SetFrameStrata("FULLSCREEN_DIALOG")
	wheel:Raise()
	if not page.watching then
		page.watching = true
		wheel:HookScript("OnHide", function()
			if page.wheel then
				wheel:SetFrameStrata(page.wheel)
				page.wheel = nil
				wheel:ClearAllPoints()
				wheel:SetPoint("CENTER", UIParent, "CENTER")
			end
		end)
	end
end

-- With the gamepad interface on, the game's own dialogs can't be opened from here (docs/agents/quirks.md).
local function HasWheel()
	return ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow and not Q.GamepadUI()
end

-- What a colour can be, on one line: the theme's own (for quest titles: by difficulty, and the theme's own where the palette
-- hasn't got it), the palette, and any at all. Under it is what the colour is for, and the name of the one in use or under the mouse.
local function MakeColours()
	local body = NewBody()
	local squares = {} -- in the order they stand
	local tick
	local marker = D.Marker(body, function(mark)
		Ring(mark)
		tick = mark:CreateTexture(nil, "OVERLAY", nil, 2)
		tick:SetTexture(MEDIA .. "Tick")
		tick:SetSize(SWATCH * 0.62, SWATCH * 0.62)
		tick:SetPoint("CENTER")
	end)
	local name, note = Text(body, "GameFontHighlight", 15, 1, C.accent), FineNote(body, IN, 13, SOFT)
	At(name, body, IN, FINE + 4.4)
	local current = Text(body, "GameFontHighlight", 13, 1, C.accent)
	current:SetPoint("TOPRIGHT", body, "TOPLEFT", W - IN, -FINE - 6)
	local function Say(pointed)
		local color = pointed and C.white or C.accent
		current:SetText(NameOf(picked, pointed or Chosen(picked)))
		current:SetTextColor(color[1], color[2], color[3], 1)
	end
	local control = {}
	local function NewSquare(caption)
		local square = Square(body, 0, SQUARE, SWATCH, "Button")
		local rim = CreateFrame("Frame", nil, square)
		rim:SetPoint("TOPLEFT", -3, 3)
		rim:SetPoint("BOTTOMRIGHT", 3, -3)
		square.hot = D.Glow(Outline(rim, C.white, 0.7, "OVERLAY"))
		square.text = caption and Text(body, "GameFontHighlight", 12, SOFT)
		if caption then
			M.Reach(square, 0, 0, 0, 24) -- what is under it too
		end
		squares[#squares + 1] = square
		return square
	end
	local function Choice(square, choice)
		square.choice = choice
		square:SetScript("OnEnter", function()
			square.hot:Go(square.choice ~= Chosen(picked) and 1 or 0)
			Say(square.choice)
			D.Point(control)
			Try(picked, square.choice)
		end)
		square:SetScript("OnLeave", function()
			square.hot:Go(0)
			Say()
			D.Unpoint(control)
			Untry()
		end)
		square:SetScript("OnHide", function()
			square.hot:Go(0, true)
		end)
		D.Pick(square, function()
			square.hot:Go(0)
			Choose(picked, square.choice)
		end, D.Sinking(square, marker))
	end
	local own, plain = NewSquare(true), NewSquare() -- the second is the theme's own colour for quest titles
	Choice(own)
	Choice(plain)
	for _, entry in ipairs(PALETTE) do
		local square = NewSquare()
		Choice(square, entry[1])
		square:Paint(Q.HexColor(entry[1]))
	end
	local any = NewSquare(true)
	any.text:SetText("Any colour")
	for index = 1, 6 do
		local from, to, piece = HUES[index], HUES[index + 1], Solid(any, "ARTWORK", HUES[index], 1, 1)
		At(piece, any, (index - 1) * SWATCH / 6, 0, SWATCH / 6, SWATCH)
		piece:SetColorTexture(1, 1, 1, 1)
		Q.Paint.Gradient(piece, "HORIZONTAL", from[1], from[2], from[3], 1, to[1], to[2], to[3], 1)
	end
	any:SetScript("OnEnter", function()
		any.hot:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		any:SetScript(script, function()
			any.hot:Go(0)
		end)
	end
	D.Pressable(any, D.Sinking(any, marker))
	any:SetScript("OnClick", function()
		OpenWheel(picked)
	end)
	local wait = Waiting(body, note)

	-- The first and the last stand a little apart from the rest.
	local APART = 22
	local function Lay()
		local row = {}
		for _, square in ipairs(squares) do
			if square ~= plain or plain.choice then
				row[#row + 1] = square
			end
		end
		local step = (W - 2 * IN - 2 * APART - SWATCH) / (#row - 1)
		for index, square in ipairs(row) do
			square.x = IN + (index - 1) * step + (index > 1 and APART or 0) + (index == #row and APART or 0)
			At(square, body, square.x, SQUARE)
		end
		At(own.text, body, IN, SQUARE + SWATCH + 10)
		any.text:SetPoint("TOPRIGHT", body, "TOPLEFT", W - IN, -(SQUARE + SWATCH + 10))
	end

	function body:Refresh()
		local spec = specs[picked]
		for _, part in pairs(parts) do
			part:Refresh()
		end
		local titles, now = picked == "colorTitle", Chosen(picked)
		own.choice = titles and "difficulty" or Q.Own(picked)
		own:Paint(not titles and Q.HexColor(own.choice) or nil)
		own.text:SetText(NameOf(picked, own.choice))
		plain.choice = titles and not PaletteName(Q.Own(picked)) and Q.Own(picked) or nil
		plain:SetShown(plain.choice ~= nil)
		if plain.choice then
			plain:Paint(Q.HexColor(plain.choice))
		end
		Lay()
		local wheel = HasWheel() and true or false
		any:SetShown(wheel)
		any.text:SetShown(wheel)
		local chosen
		for _, square in ipairs(squares) do
			chosen = chosen or square.choice == now and square or nil
		end
		local color = chosen and now ~= "difficulty" and Q.HexColor(now)
		chosen = chosen or NameOf(picked, now) == OTHER and wheel and any or nil
		if body.part ~= picked then -- another part's colours: its mark comes with them
			body.part = picked
			marker:To()
		end
		if chosen then
			marker:To(chosen.x - RING, SQUARE - RING, SWATCH + 2 * RING, SWATCH + 2 * RING)
		else
			marker:To()
		end
		for _, square in ipairs({ own, any }) do
			local on = square == chosen
			local shade = on and C.accent or C.white
			square.text:SetTextColor(shade[1], shade[2], shade[3], on and 1 or SOFT)
		end
		tick:SetShown(color and true or false)
		if color then -- dark on a pale one
			local pale = 0.299 * color.r + 0.587 * color.g + 0.114 * color.b > 0.6
			local shade = pale and C.window or C.white
			tick:SetVertexColor(shade[1], shade[2], shade[3])
		end
		name:SetText(spec.label)
		note:SetText(spec.note)
		local beside = IN + math.ceil(name:GetStringWidth()) + 14
		At(note, body, beside, FINE + 6)
		wait(spec, beside) -- what has to be on for this part to show on the tracker: its colour can be chosen all the same
		Say()
	end
	-- The arrow keys go along the colours.
	function control.Nudge(across)
		local row, at = {}, nil
		for _, square in ipairs(squares) do
			if square.choice then
				row[#row + 1] = square.choice
				at = at or square.choice == Chosen(picked) and #row or nil
			end
		end
		local choice = row[(at or 0) + across]
		if across ~= 0 and choice then
			D.Change(function()
				Choose(picked, choice)
			end, control)
		end
		return across ~= 0
	end
	body.squares = squares
	return body
end

------------------------------------------------------------------------------------------------------------------------
-- The page
------------------------------------------------------------------------------------------------------------------------
local MAKE = { theme = MakeTheme, maps = MakeMaps, background = MakeBackground, effects = MakeEffects, border = MakeBorder, colours = MakeColours, icons = MakeIcons,
	text = MakeText }
local bodies = {} -- what is under each tab, once it was opened
local turn = M.Turn(function(body, alpha, drop)
	At(body, page, 0, BODY + drop)
	body:SetAlpha(alpha)
end)

-- What the tracker stands on: the picture of the world, a little darker, and darker still under the page's name and, in
-- Colours, behind the names at its sides (ground.sides). Dragging it moves the window.
local function Ground()
	local ground = At(CreateFrame("Frame", nil, page), page, 0, 0, W, STAGE)
	Scene(ground)
	Solid(ground, "BACKGROUND", C.black, 0.16):SetAllPoints()
	Q.Fade(At(ground:CreateTexture(nil, "BACKGROUND", nil, 2), ground, 0, 0, W, 64), "VERTICAL", C.side, 0, 0.92)
	local sides = CreateFrame("Frame", nil, ground)
	sides:SetAllPoints()
	Q.Fade(At(sides:CreateTexture(nil, "BACKGROUND"), sides, 0, 0, 270, STAGE), "HORIZONTAL", C.side, 0.86, 0)
	Q.Fade(At(sides:CreateTexture(nil, "BACKGROUND"), sides, W - 270, 0, 270, STAGE), "HORIZONTAL", C.side, 0, 0.86)
	ground.sides = sides
	O.Drags(ground)
	return ground
end

-- Builds the page (Options.lua, the first time it is opened). Returns what keeps it up to date with the settings.
function O.DrawTheme(frame, info)
	page = frame
	page:EnableMouse(true) -- so nothing under it answers
	local tabs, plain, groups = {}, {}, {} -- the tabs with a theme, and without one
	for index, group in ipairs(info.groups) do
		local key = TABS[index]
		groups[key], tabs[index], tabs[key] = group, { key, group[1] }, group[1]
		if not THEME_ONLY[key] then
			plain[#plain + 1] = tabs[index]
		end
		for _, spec in ipairs(group[3]) do
			specs[spec.k] = spec
			if spec.k ~= "theme" then
				where[spec.k], things[#things + 1] = key, spec
			end
		end
	end
	local ground = Ground()
	local stage = At(CreateFrame("Frame", nil, page), page, (W - TRACKER) / 2, 0, TRACKER, STAGE)
	stage:SetFrameLevel(page:GetFrameLevel() + 5) -- it clips the tracker, so all of that is drawn at this level: over the ground
	sample = NewSample(stage, LINES, 1, MARGIN, Point, Open)
	local above = CreateFrame("Frame", nil, page)
	above:SetAllPoints()
	above:SetFrameLevel(page:GetFrameLevel() + 12) -- over the shades at the sides
	local which = Words(above, 14, IN - 7, 46, SOFT) -- under the page's name: the look that is on
	MakeNames(groups.colours)
	function sample.moved() -- the names go with the lines they are for
		for _, part in pairs(parts) do
			part:Refresh()
		end
	end
	local besides = M.Spring(function(alpha)
		for _, part in ipairs({ names, ground.sides }) do
			part:SetAlpha(alpha)
			part:SetShown(alpha > 0)
		end
	end, 0.01)

	Fill(page, 0, STAGE, W, 1, C.accent, 0.3)
	Fill(page, 0, STAGE + 46, W, 1, C.white, 0.07)
	-- The tabs, which are fewer without a theme: a line of them each, made when it is first wanted.
	local bars, bar = {}, nil
	local function Bar()
		local wanted = Themed() and tabs or plain
		if not bars[wanted] then
			local gap = 28
			local holder, refresh = D.Segments(page, wanted, { height = 46, size = 16, view = true,
				line = { gap = gap, alpha = SOFT, y = 43, thick = 3, over = 2 } }, function()
				return tab
			end, function(value)
				tab = value
				page:Refresh()
			end)
			bars[wanted] = { holder = At(holder, page, IN - gap / 2, STAGE + 1), Refresh = refresh }
		end
		if bar == bars[wanted] then
			bar.Refresh()
			return
		end
		if bar then
			bar.holder:Hide()
		end
		bar = bars[wanted]
		bar.holder:Show()
		M.Still(bar.Refresh)
	end

	-- Puts back what was changed on the tab that is open, or on Themes all of it. In the picture's corner, the one place that is
	-- free on every tab, with a theme and without.
	local back = CreateFrame("Button", nil, above)
	back:SetPoint("BOTTOMRIGHT", page, "TOPLEFT", W - IN, 12 - STAGE)
	back.label = Text(back, "GameFontHighlight", 13, 1, C.teal)
	back.label:SetPoint("RIGHT")
	local backOn = M.Spring(function(alpha)
		back:SetAlpha(alpha)
		back:SetShown(alpha > 0)
	end, 0.01)
	local backLit = M.Spring(function(lit)
		local r, g, b = D.Mix(C.teal, C.tealLit, lit)
		back.label:SetTextColor(r, g, b, 1)
	end, 0.01, 0)
	back:SetScript("OnEnter", function()
		backLit:Go(1)
	end)
	for _, script in ipairs({ "OnLeave", "OnHide" }) do
		back:SetScript(script, function()
			backLit:Go(0)
		end)
	end
	PutsBack(back, function()
		return ChangedThings(tab ~= "theme" and tab or nil)
	end)

	-- Everything again from the settings; nothing while it is out of sight, since it is done again as it is shown.
	function page:Refresh()
		if not page:IsVisible() then
			return
		end
		if THEME_ONLY[tab] and not Themed() then
			tab = "theme"
		end
		which:SetText(ThemeName())
		Bar()
		local some = #ChangedThings(tab ~= "theme" and tab or nil) > 0
		if some then
			back.label:SetText(tab == "theme" and "Put it all back" or ("Put the %s back"):format(BACK[tab] or tab))
			back:SetSize(math.ceil(back.label:GetStringWidth()) + 2, 26)
		end
		backOn:Go(some and 1 or 0)
		besides:Go(tab == "colours" and 1 or 0)
		if not bodies[tab] then
			bodies[tab] = MAKE[tab](groups[tab], tabs)
		end
		local body = bodies[tab]
		if body:IsShown() then
			body:Refresh()
		else -- it isn't kept up to date while it is hidden
			M.Still(body.Refresh, body, true)
		end
		turn:To(body)
		PaintSample()
	end

	-- Where a setting is, or one of its choices, for a light round it (O.GoTo).
	function page.Find(key, choice)
		Open(key)
		local body = bodies[tab]
		if tab == "theme" and (key ~= "theme" or choice == "original") then
			return body.switch -- no theme, or for what only a theme has: turn them on
		end
		if key == "background" and choice and choice ~= "none" then
			body.Look(Q.FindBackground(choice).set)
		end
		for _, one in ipairs(choice and (body.squares or key == body.tiles.key and body.tiles) or {}) do
			if one.choice == choice then
				return one
			end
		end
		for _, line in ipairs(body.lines or {}) do
			if line.key == key and line:IsShown() then
				return line
			end
		end
		if tab == "colours" then
			return parts[key]
		elseif body.instead and body.instead:IsShown() and key ~= body.tiles.key then
			return body.instead -- the link to what its sliders wait for
		end
		-- All of its pictures, or for what hangs on another choice, those.
		body.area = body.area or At(CreateFrame("Frame", nil, body), body, IN - 10, PICTURES - 10, W - 2 * IN + 20, HEIGHT + 42)
		return body.pictures or body.area
	end

	-- Settings of other pages show in the trackers too, so after a change made elsewhere they are drawn again in full.
	local function Forget()
		sample.stale = true
		for _, small in ipairs(cards) do
			small.stale = true
		end
	end
	page:SetScript("OnHide", function()
		trial = nil
		looking.Forget()
		sample:Rest()
		Forget()
		if page.wheel then
			ColorPickerFrame:Hide()
		end
	end)
	local control = {}
	function control.Refresh()
		if not ours then
			Forget()
		end
		page:Refresh()
	end
	function control.Unlight()
		Point(nil)
	end
	return control
end
