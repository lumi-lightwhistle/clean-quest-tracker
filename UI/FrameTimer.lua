-- Clean Quest Tracker: how a timed quest's time looks. A bar in the tracker's own metal that empties as the time goes, with the time on it: under the
-- quest (Tracker/TrackerTimers.lua), and beside the tracker for as long as that one can't be seen: the tracker or the quest's zone is closed, the quest
-- is scrolled away, folded by focus mode, or not on the list at all. A click there opens the list at the quest, and the arrow folds the bar down to its time.
--
-- What is beside the tracker holds no secure button and nothing secure hangs from it, so it comes, goes and moves in a fight too.

local _, Q = ...
local T = Q.Tracker
local F = Q.Frame
local Paint, Motion = Q.Paint, Q.Motion
local max, min = math.max, math.min

------------------------------------------------------------------------------------------------------------------------
-- The bar: its colours, and one with the time in its middle
------------------------------------------------------------------------------------------------------------------------
-- None of them is a progress bar's. A theme can have its own first one (`timer`, Core/Themes.lua).
local CALM, SHORT, LAST = { r = 0.79, g = 0.59, b = 0.18 }, { r = 0.75, g = 0.37, b = 0.11 }, { r = 0.71, g = 0.16, b = 0.12 }
local MINUTE = 60 -- the last one is red
local QUARTER = 0.25 -- of the time there was: from here on it is short
local WEIGHT = 1.5 -- the metal's

local function Stage(left, total)
	if left < MINUTE then
		return LAST
	elseif total and left < total * QUARTER then
		return SHORT
	end
	return Q.HasThemeColor("timer") and Q.Color("timer") or CALM
end

-- What is left of a bar `width` long, from x on, with a light line where it ends. How much of it shows (`alpha`) goes with its colours: the game
-- forgets a texture's own SetAlpha when it is coloured.
local function PaintFill(owner, fill, edge, left, total, x, y, width, height, alpha)
	local share = total and total > 0 and max(0, min(1, left / total)) or 0
	local color, long = Stage(left, total), alpha > 0 and width * share or 0
	local r, g, b = color.r, color.g, color.b
	Paint.Shade(fill, "VERTICAL", r * 0.6, g * 0.56, b * 0.56, alpha, r, g, b, alpha)
	Paint.Place(fill, x, y, long, height, owner)
	Paint.Flat(edge, min(1, r * 1.3 + 0.3), min(1, g * 1.3 + 0.3), min(1, b * 1.3 + 0.3), 0.9 * alpha)
	Paint.Place(edge, x + long - 1, y, long > 1 and share < 1 and 1 or 0, height, owner)
end

local Gauge = {}
Gauge.__index = Gauge

function F.NewGauge(owner)
	return setmetatable({ owner = owner, back = F.NewBackdrop(owner), fill = owner:CreateTexture(nil, "BACKGROUND", nil, 1),
		edge = owner:CreateTexture(nil, "BACKGROUND", nil, 2), text = owner:CreateFontString(nil, "ARTWORK", "GameFontHighlight") }, Gauge)
end

local function TextSize()
	return Q.Get("fontSize") + 1
end

-- How tall it is, by the tracker's text size.
function F.GaugeHeight()
	return TextSize() + 4
end

function Gauge:Layout(width)
	local height = F.GaugeHeight()
	self.width, self.height = width, height
	Q.Font(self.text, TextSize(), "SHADOW")
	self.text:SetPoint("CENTER", self.owner, "TOPLEFT", width / 2, -height / 2)
	self.text:SetTextColor(1, 1, 1)
	self.back:Box(width, height, 4, WEIGHT)
end

function Gauge:Set(left, total)
	PaintFill(self.owner, self.fill, self.edge, left, total, 0.5, 0.5, self.width - 1, self.height - 1, 1)
	local text = T.Clock(left)
	if text ~= self.said then
		self.said = text
		self.text:SetText(text)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Beside the tracker: a bar for each timed quest that can't be seen, the soonest first, with its name on it
------------------------------------------------------------------------------------------------------------------------
local FULL = 250 -- how wide it is
local ARROW = 21 -- the arrow's part of that
local ROW = 25 -- each row after the first, which is as tall as the title bar beside it
local LOOSE = { height = 24, radius = 5, apart = 10 } -- with nothing round the tracker
local APART = 8 -- else: from border to border
local LATE = 0.3 -- a quest is out of sight for this long first, so that scrolling past it brings nothing up
local TICK, LOOK = 0.1, 1 -- seconds between two looks at the list, and at the game's timers
local WARM, RED, WHITE = { 1, 0.74, 0.5 }, { 1, 0.45, 0.38 }, { 1, 1, 1 } -- the time's words
local FADE, FOLD, SLIDE = "qc-timer-fade", "qc-timer-fold", "qc-timer-slide"

local side -- the frame, once there has been something to show
local timed = {} -- every quest with a timer, the soonest first: { id, ends, total }
local since = {} -- since when each can't be seen
local shown = {} -- the ones beside the tracker
local driver

-- Its first row's height, its corners, how far it starts above the tracker's top, and how far from its side.
local function Shape()
	local look = F.BackdropLook()
	if not (look.shown or look.border) then
		return LOOSE.height, LOOSE.radius, (LOOSE.height - F.parts.header:GetHeight()) / 2, LOOSE.apart, WEIGHT
	end
	local height = F.BarHeight(look) + 2 * look.pad - look.drop
	return height, min(look.radius, height / 2), look.pad - look.drop, look.pad + APART, look.border and look.layers.weight or WEIGHT
end

local function RowOver(row, over)
	Paint.Shown(row.light, over)
	if over then
		GameTooltip:SetOwner(side, side.mirrored and "ANCHOR_TOPRIGHT" or "ANCHOR_TOPLEFT")
		GameTooltip:SetText(row.name:GetText() or "", 1, 1, 1)
		GameTooltip:AddLine("Click to go to it in the list")
		GameTooltip:Show()
	else
		GameTooltip:Hide()
	end
end

local function NewRow(index)
	local row = CreateFrame("Button", nil, side)
	row.fill = side:CreateTexture(nil, "BACKGROUND", nil, 1)
	row.edge = side:CreateTexture(nil, "BACKGROUND", nil, 2)
	row.light = side:CreateTexture(nil, "BACKGROUND", nil, 3)
	Paint.Flat(row.light, 1, 1, 1, 0.12)
	Paint.Hide(row.light)
	if index > 1 then
		row.line = side:CreateTexture(nil, "BACKGROUND", nil, 4)
		Paint.Flat(row.line, 0, 0, 0, 0.85)
	end
	row.name = side:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.time = side:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row:SetScript("OnEnter", function()
		RowOver(row, true)
	end)
	row:SetScript("OnLeave", function()
		RowOver(row, false)
	end)
	row:SetScript("OnClick", function()
		F.GoToQuest(row.id)
	end)
	side.rows[index] = row
	return row
end

local function PaintTime(row, left, total)
	local text = T.Clock(left)
	if text ~= row.said then
		row.said = text
		row.time:SetText(text)
	end
	local color = side.folded < 0.5 and (left < MINUTE and RED or total and left < total * QUARTER and WARM) or WHITE
	if color ~= row.ink then
		row.ink = color
		row.time:SetTextColor(color[1], color[2], color[3])
	end
	PaintFill(side, row.fill, row.edge, left, total, row.x, row.y, row.long, row.tall, row.shows)
end

-- Lays it out for the quests in `shown`, folded as far as side.folded says (0 to 1). While quests come and go beside others (side.slide, 1 to 0)
-- the rows slide from where they were (side.was, by quest) and new ones fade in.
local function Layout()
	local folded = side.folded
	local first, radius, over, apart, weight = Shape()
	local count, still = #shown, 1 - min(1, folded * 2) -- the names and the later rows are gone half way
	local cell = 0 -- the time's part, as wide as the longest of them in noughts
	for index, quest in ipairs(shown) do
		local row = side.rows[index] or NewRow(index)
		Q.Font(row.time, TextSize(), "SHADOW")
		row.time:SetText((T.Clock(quest.ends - GetTime()):gsub("%d", "0")))
		cell, row.said = max(cell, math.ceil(row.time:GetStringWidth()) + 18), nil
	end
	local width = FULL + (cell + ARROW - FULL) * folded
	local slide, was = side.slide, side.was
	local height = first + ROW * (count - 1) * (1 - folded)
	height = height + ((was.height or height) - height) * slide
	side.height = height
	side:SetSize(width, height)

	-- On the tracker's left, or on its right with no room there.
	local host = F.host
	local mirrored = (host:GetLeft() or FULL * 2) < FULL + 2 * apart
	if Paint.Changed(side.at, mirrored, apart, over) then
		side:ClearAllPoints()
		side:SetPoint(mirrored and "TOPLEFT" or "TOPRIGHT", host, mirrored and "TOPRIGHT" or "TOPLEFT", mirrored and apart or -apart, over)
	end
	side.mirrored = mirrored
	side.back:Box(width, height, radius, weight)

	local arrow = side.arrow
	arrow:SetSize(ARROW, first)
	arrow:ClearAllPoints()
	arrow:SetPoint(mirrored and "TOPRIGHT" or "TOPLEFT")
	arrow.art:SetRotation(math.pi * (mirrored and 1 - folded or folded))

	local bar = width - ARROW - cell * (1 - folded) -- folded, it goes on behind the time
	local x = mirrored and cell * (1 - folded) or ARROW
	local inset = radius * 0.37 * folded -- clear of the round corners
	for index, quest in ipairs(shown) do
		local row = side.rows[index]
		local y, tall = index == 1 and 0 or first + ROW * (index - 2), index == 1 and first or ROW
		local alpha = index == 1 and 1 or still
		local from = was[quest.id]
		if from then
			y, tall = y + (from[1] - y) * slide, tall + (from[2] - tall) * slide
		else
			alpha = alpha * (1 - slide)
		end
		row.id, row.top, row.high, row.shows = quest.id, y, tall, alpha
		row.x, row.y, row.long, row.tall = x + (mirrored and inset or 0), y + 0.5, bar - inset, tall - 1
		row:SetPoint("TOPLEFT", mirrored and 0 or ARROW, -y)
		row:SetSize(width - ARROW, tall)
		Paint.Place(row.light, row.x, row.y, row.long, row.tall, side)
		Paint.Shown(row.light, row:IsMouseOver())
		row.time:SetPoint("CENTER", side, mirrored and "TOPLEFT" or "TOPRIGHT", mirrored and cell / 2 or -cell / 2, -y - tall / 2)
		Q.Font(row.name, Q.Get("fontSize"), "SHADOW")
		row.name:SetText(T.TimedName(quest.id))
		row.name:SetPoint("LEFT", side, "TOPLEFT", x + (mirrored and 9 or 7), -y - tall / 2)
		row.name:SetWidth(max(1, width - cell - ARROW - 13))
		row.name:SetAlpha(min(still, alpha))
		row.time:SetAlpha(alpha)
		if row.line then
			Paint.Place(row.line, 1, y - 1, width - 2, y > 1 and 1.5 or 0, side)
			row.line:SetAlpha(alpha)
		end
		row:SetShown(alpha > 0)
		PaintTime(row, max(0, quest.ends - GetTime()), quest.total)
	end
	for index = count + 1, #side.rows do
		local row = side.rows[index]
		row:Hide()
		row.name:SetText("")
		row.time:SetText("")
		Paint.HideAll({ row.fill, row.edge, row.light, row.line })
	end

	-- The line between the names and the times, in the border's metal, on a dark seat.
	local at = mirrored and cell or width - cell
	local r, g, b = F.MetalAt(F.BorderMetal(), at, height / 2, width, height)
	Paint.Flat(side.seat, 0, 0, 0, 0.8)
	Paint.Place(side.seat, at - 2, 0.5, 4, height - 1, side)
	Paint.Flat(side.metal, r, g, b, 1)
	Paint.Place(side.metal, at - 0.75, 0.5, 1.5, height - 1, side)
	side.seat:SetAlpha(still)
	side.metal:SetAlpha(still)
end

local function Fold()
	local fold = not Q.db.timerFolded
	Q.db.timerFolded = fold
	Motion.Tween(FOLD, side.folded, fold and 1 or 0, Motion.Duration(), function(folded)
		side.folded = folded
		Layout()
	end)
end

local function Create()
	side = CreateFrame("Frame", nil, F.host)
	side:SetFrameLevel(F.host:GetFrameLevel() + 4)
	side:EnableMouse(true)
	side.rows, side.at, side.folded, side.slide, side.was = {}, {}, Q.db.timerFolded and 1 or 0, 0, {}
	side.back = F.NewBackdrop(side)
	side.seat = side:CreateTexture(nil, "BACKGROUND", nil, 5)
	side.metal = side:CreateTexture(nil, "BACKGROUND", nil, 6)
	local arrow = CreateFrame("Button", nil, side)
	arrow.art = arrow:CreateTexture(nil, "ARTWORK")
	arrow.art:SetAtlas("common-dropdown-icon-next")
	arrow.art:SetSize(12, 12)
	arrow.art:SetPoint("CENTER")
	arrow.art:SetDesaturated(true)
	arrow.art:SetAlpha(0.8)
	arrow:SetScript("OnEnter", function()
		arrow.art:SetAlpha(1)
	end)
	arrow:SetScript("OnLeave", function()
		arrow.art:SetAlpha(0.8)
	end)
	arrow:SetScript("OnClick", Fold)
	side.arrow = arrow
	side:SetAlpha(0)
	side:Hide()
end

-- Fades it in or out. It goes with what it showed, and is empty once it is gone.
local function Fade(on)
	if on then
		side:Show()
	end
	side.on = on
	Motion.Tween(FADE, side:GetAlpha(), on and 1 or 0, Motion.Duration() * 1.6, function(alpha)
		side:SetAlpha(alpha)
	end, function()
		if not side.on then
			side:Hide()
			wipe(shown)
		end
	end)
end

-- Other quests beside it than there were, while it shows.
local function Slide(want)
	local was = { height = side.height }
	for index, quest in ipairs(shown) do
		was[quest.id] = { side.rows[index].top, side.rows[index].high }
	end
	shown, side.was = want, was
	Motion.Tween(SLIDE, 1, 0, Motion.Duration(), function(slide)
		side.slide = slide
		Layout()
	end)
end

-- Which quests belong beside the tracker now; `layout` lays it out again though they are the same.
local function Look(layout)
	local now, want = GetTime(), {}
	local on = side and side.on
	for _, quest in ipairs(timed) do
		if T.TimerSeen(quest.id) or quest.ends <= now then
			since[quest.id] = nil
		else
			since[quest.id] = since[quest.id] or now
			if Q.db.minimized or now - since[quest.id] >= LATE then
				want[#want + 1] = quest
			end
		end
	end
	if #want == 0 then
		if on then
			Fade(false)
		end
		return
	end
	local same = on and #want == #shown
	for index = 1, same and #want or 0 do
		same = same and want[index].id == shown[index].id
	end
	if not side then
		Create()
	end
	if on and not same then
		Slide(want)
		return
	end
	shown = want
	if layout or not on then
		Motion.Finish(SLIDE)
		Layout()
	else
		for index, quest in ipairs(shown) do
			PaintTime(side.rows[index], max(0, quest.ends - now), quest.total)
		end
	end
	if not on then
		Fade(true)
	end
end

-- Reads the game's timers again, and looks at the list for as long as there are any.
function F.CheckTimers(layout)
	if not (F.host and F.parts) then
		return
	end
	local had = #timed > 0
	timed = Q.Active() and T.TimedQuests() or {}
	if not layout and had ~= (#timed > 0) then
		F.Layout() -- with nothing on the list the tracker shows only for as long as there are timers
	end
	if #timed == 0 and not driver then
		return -- most of the time: nothing is made
	end
	if not driver then
		local wait, look = 0, 0
		driver = CreateFrame("Frame")
		driver:SetScript("OnUpdate", function(_, elapsed)
			wait, look = wait - elapsed, look - elapsed
			if wait <= 0 then
				wait = TICK
				if look <= 0 then
					look = LOOK
					F.CheckTimers()
				else
					Look()
				end
			end
		end)
	end
	driver:SetShown(#timed > 0)
	Look(layout)
end

------------------------------------------------------------------------------------------------------------------------
-- To the quest: opens what hides it, scrolls there and lights it up
------------------------------------------------------------------------------------------------------------------------
local GOLD = { r = 1, g = 0.82, b = 0.3 }
local PATIENCE = 2 -- seconds the list has to get there: it can't in a fight with a quest item on it
local goal, goalUntil

-- The next thing in the way of the quest: true once there is none, so it is where it will be. After each layout (Tracker.lua, T.Update) until then.
function F.ReachQuest()
	if not goal then
		return
	end
	if GetTime() > goalUntil then
		goal = nil
		return
	end
	if Q.db.minimized then
		F.SetMinimized(false)
		return
	end
	local block = T.module:GetExistingBlock(goal)
	if not block then
		local zone = T.ShownUnder(goal) or Q.db.zoneOf[goal]
		if T.SearchActive() then
			F.CloseSearch()
		elseif zone and Q.db.grouping and Q.db.collapsed[zone] then
			T.ToggleZone(zone)
		elseif not Q.db.showUntracked and C_QuestLog.GetQuestWatchType(goal) == nil then
			C_QuestLog.AddQuestWatch(goal) -- its event draws the list
		end
	elseif block.qcFolded then
		C_SuperTrack.SetSuperTrackedQuestID(goal) -- focus mode opens the focused quest only
	else
		goal = nil
		F.GlideTo(block, function()
			T.Glow(block, GOLD)
		end)
		return true
	end
end

function F.GoToQuest(questID)
	goal, goalUntil = questID, GetTime() + PATIENCE
	if not T.IsDirty() then
		F.ReachQuest()
	end
end
