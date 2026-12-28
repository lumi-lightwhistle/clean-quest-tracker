-- Clean Quest Tracker: the messenger. After an update with something new a creature comes to the tracker, once, and says what it is. Its words have two
-- buttons: Show me opens the settings with a card for each of it (O.ShowNews), Not now sends it away. And each piece of news is a link to its own setting: the creature
-- stays then, so that the others can be followed too, until it is sent away.
-- The creatures and how they move: MessengerCast.lua.
--
-- It comes when nothing else is going on: a while after you are in the world, out of a fight, not in a dungeon, the tracker on screen. A fight sends it
-- away: it comes again after it, unless it had said it all by then. Whoever doesn't answer is left alone after a minute. A new player isn't told: to them
-- all of it is new. That it was told (`toldNews`, the number of the news) is no setting: Reset all settings leaves it.

local _, Q = ...
local V, F, O = Q.Messenger, Q.Frame, Q.Options

------------------------------------------------------------------------------------------------------------------------
-- The news. For an update with something worth it: the next number, who brings it, and what it is, by the names it has in the settings and what
-- each means for the player, in everyday words. Its cards are in O.PAGES (General) and O.IsNews (OptionsChanges.lua); `part` is that card's.
------------------------------------------------------------------------------------------------------------------------
V.NEWS = {
	number = 1,
	who = "owl", -- of V.CAST
	{ "Zone maps", "A faint picture of each zone's map, behind its quests in your tracker. Off until you turn it on.", part = "headMap" },
	{ "Quests from other zones", "Any you can do or hand in where you are join that zone's list, under \"Also here\".", part = "alsoHere" },
	{ "Scroll bar styles", "Four looks for the bar beside a long quest list.", part = "scrollBar" },
}

local CALM = 8 -- seconds without anything else before it comes
local AGAIN = 30 -- the same, once a fight has sent it away
local PATIENCE = 60 -- how long it waits for an answer, once all is said
local LOAD = 10 -- how long its model may take: without it the words come alone
local FADE = 0.3 -- how it comes and goes for who has animations off

local Ramp = V.Ramp

------------------------------------------------------------------------------------------------------------------------
-- Its words, in the game's own speech bubble
------------------------------------------------------------------------------------------------------------------------
local PAD, WIDTH = 16, 264 -- round the words, and how wide they are at most
local APPEARS = 0.4 -- seconds a piece of it takes to fade in: the next one begins halfway through
local GAP = 13 -- from the bubble to the tracker's side, where it is beside it
local ABOVE, UNDER = 7, 2 -- over a piece of news, and between its name and what it means
local GOLD, WHITE, GRAY = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.77, 0.74, 0.68 }

local bubble
local Leave, Follow -- below: it goes, for one of the reasons there; a piece of news was clicked

local function BubbleButton(words, x, answer)
	local button = CreateFrame("Button", nil, bubble)
	button:SetSize(72, 20)
	button:SetPoint("BOTTOMLEFT", x, 18)
	button:SetNormalTexture("Interface\\Buttons\\UI-DialogBox-Button-Up")
	button:SetPushedTexture("Interface\\Buttons\\UI-DialogBox-Button-Down")
	button:SetHighlightTexture("Interface\\Buttons\\UI-DialogBox-Button-Highlight", "ADD")
	for _, texture in ipairs({ button:GetNormalTexture(), button:GetPushedTexture(), button:GetHighlightTexture() }) do
		texture:SetTexCoord(0, 1, 0, 0.71875) -- the rest of the picture is empty
	end
	local text = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	Q.Font(text, 10)
	text:SetPoint("CENTER")
	text:SetText(words)
	button:SetFontString(text)
	button.words = text
	button:SetPushedTextOffset(0.5, -0.5)
	button:SetScript("OnEnter", function()
		text:SetTextColor(1, 1, 1)
	end)
	button:SetScript("OnLeave", function()
		text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	end)
	button:SetScript("OnClick", function()
		Leave(answer)
	end)
	return button
end

local function CreateBubble()
	bubble = CreateFrame("Frame", nil, UIParent)
	bubble:SetFrameStrata("HIGH")
	bubble:SetFrameLevel(20) -- over the stage
	bubble:EnableMouse(true) -- a click beside a button isn't one on the world
	bubble:Hide()
	local C = 17.5
	local dark = bubble:CreateTexture(nil, "BACKGROUND", nil, -1) -- the game's own bubble lets the names of who stands behind it through
	dark:SetColorTexture(0.03, 0.03, 0.03, 0.6)
	dark:SetPoint("TOPLEFT", 4, -4)
	dark:SetPoint("BOTTOMRIGHT", -4, 4)
	for _, piece in ipairs({
		{ "ChatBubble-NineSlice-CornerTopLeft", "TOPLEFT", 0, 0, C, C }, { "ChatBubble-NineSlice-CornerTopRight", "TOPRIGHT", 0, 0, C, C },
		{ "ChatBubble-NineSlice-CornerBottomLeft", "BOTTOMLEFT", 0, 0, C, C }, { "ChatBubble-NineSlice-CornerBottomRight", "BOTTOMRIGHT", 0, 0, C, C },
		{ "_ChatBubble-NineSlice-EdgeTop", "TOPLEFT", C, 0, nil, C, "TOPRIGHT", -C, 0 }, { "_ChatBubble-NineSlice-EdgeBottom", "BOTTOMLEFT", C, 0, nil, C, "BOTTOMRIGHT", -C, 0 },
		{ "!ChatBubble-NineSlice-EdgeLeft", "TOPLEFT", 0, -C, C, nil, "BOTTOMLEFT", 0, C }, { "!ChatBubble-NineSlice-EdgeRight", "TOPRIGHT", 0, -C, C, nil, "BOTTOMRIGHT", 0, C },
		{ "ChatBubble-NineSlice-Center", "TOPLEFT", C, -C, nil, nil, "BOTTOMRIGHT", -C, C },
	}) do
		local texture = bubble:CreateTexture(nil, "BACKGROUND")
		if Q.HasAtlas(piece[1]) then
			texture:SetAtlas(piece[1])
		else
			texture:SetColorTexture(0.03, 0.03, 0.03, 0.9)
		end
		texture:SetPoint(piece[2], piece[3], piece[4])
		if piece[5] then
			texture:SetWidth(piece[5])
		end
		if piece[6] then
			texture:SetHeight(piece[6])
		end
		if piece[7] then
			texture:SetPoint(piece[7], piece[8], piece[9])
		end
	end
	bubble.words, bubble.links = {}, {}
	bubble.show = BubbleButton("Show me", PAD + 1, "show")
	bubble.no = BubbleButton("Not now", PAD + 79, "no")
end

-- A piece of news as a link: the arrow after its name says so, and under the mouse all of it lights up, from one side of the bubble to the other.
local function NewLink()
	local link = CreateFrame("Button", nil, bubble)
	local band = bubble:CreateTexture(nil, "BORDER") -- under the words
	band:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.13)
	band:SetAllPoints(link)
	band:Hide()
	link.arrow = bubble:CreateTexture(nil, "ARTWORK")
	link.arrow:SetTexture(Q.MEDIA .. "Chevron")
	link.arrow:SetSize(11, 11)
	function link:Light(on)
		band:SetShown(on)
		local name, means, rest = on and GOLD or WHITE, on and WHITE or GRAY, on and 1 or 0.75
		self.name:SetTextColor(name[1], name[2], name[3])
		self.means:SetTextColor(means[1], means[2], means[3])
		self.arrow:SetVertexColor(GOLD[1] * rest, GOLD[2] * rest, GOLD[3] * rest)
	end
	link:SetScript("OnEnter", function(self)
		self:Light(true)
	end)
	link:SetScript("OnLeave", function(self)
		self:Light(false)
	end)
	link:SetScript("OnClick", function(self)
		Follow(self.part)
	end)
	return link
end

-- Writes all of it, a piece under the other, and makes the bubble fit. They come in turn: the hello, each piece of news with what it means, the goodbye,
-- and then the buttons. Returns how long that takes.
local function Write(creature)
	local pieces, turns = { { creature.hello, GOLD, 12.5, 0, 0 } }, #V.NEWS + 1
	for turn, one in ipairs(V.NEWS) do
		pieces[#pieces + 1] = { one[1], WHITE, 11, ABOVE, turn }
		pieces[#pieces + 1] = { one[2], GRAY, 11, UNDER, turn }
	end
	if creature.bye then
		pieces[#pieces + 1], turns = { creature.bye, WHITE, 11, ABOVE, turns }, turns + 1
	end
	bubble.turns = turns
	local y, widest = PAD - 3, 0
	for index, piece in ipairs(pieces) do
		local text = bubble.words[index]
		if not text then
			text = bubble:CreateFontString(nil, "ARTWORK", "GameFontNormal")
			text:SetJustifyH("LEFT")
			text:SetWidth(WIDTH)
			bubble.words[index] = text
		end
		Q.Font(text, piece[3])
		text:SetTextColor(piece[2][1], piece[2][2], piece[2][3])
		text:SetText(piece[1])
		y = y + piece[4]
		text:ClearAllPoints()
		text:SetPoint("TOPLEFT", PAD, -y)
		y = y + text:GetStringHeight()
		widest = math.max(widest, text:GetWrappedWidth())
		text.turn, text.top, text.foot = piece[5], y - text:GetStringHeight(), y
	end
	for index = #pieces + 1, #bubble.words do
		bubble.words[index]:SetText("")
	end
	for index, one in ipairs(V.NEWS) do
		local link = bubble.links[index] or NewLink()
		bubble.links[index] = link
		link.part, link.name, link.means = one.part, bubble.words[2 * index], bubble.words[2 * index + 1]
		link:ClearAllPoints()
		link:SetPoint("TOPLEFT", 4, -(link.name.top - ABOVE / 2)) -- one begins where the other ends
		link:SetPoint("BOTTOMRIGHT", bubble, "TOPRIGHT", -4, -(link.means.foot + ABOVE / 2))
		link.arrow:ClearAllPoints()
		link.arrow:SetPoint("LEFT", link.name, "LEFT", link.name:GetStringWidth() + 2, 0)
		link:Light(false)
	end
	bubble:SetSize((widest > 0 and math.min(widest, WIDTH) or WIDTH) + 2 * PAD, y + 12 + 20 + 18)
	return (turns / 2 + 1) * APPEARS
end

-- How far it is with saying it, `now` seconds after it begins.
local function Say(now)
	local function Share(turn)
		local x = Ramp(now, turn * APPEARS / 2, (turn / 2 + 1) * APPEARS)
		return x * x * (3 - 2 * x)
	end
	for _, text in ipairs(bubble.words) do
		text:SetAlpha(Share(text.turn))
	end
	for _, link in ipairs(bubble.links) do
		local share = Share(link.name.turn)
		link:SetShown(share > 0) -- nothing to click on that can't be seen, nor the buttons
		link.arrow:SetAlpha(share)
	end
	local share = Share(bubble.turns)
	for _, button in ipairs({ bubble.show, bubble.no }) do
		button:SetShown(share > 0)
		button:SetAlpha(share)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Where all of it goes
------------------------------------------------------------------------------------------------------------------------
-- Where it stands (x, y), whether that is at the left of the screen, whether its words are beside the tracker, whether there is a model of it, and how much
-- of that shows.
local here = { alpha = 0 }

-- The minimap is in the way of words over the tracker, where it is.
local function OnMinimap(left, bottom, right, top)
	local map = Minimap
	if not (map and map:IsVisible() and map:GetLeft()) then
		return false
	end
	local scale = map:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return left < map:GetRight() * scale and right > map:GetLeft() * scale and bottom < map:GetTop() * scale and top > map:GetBottom() * scale
end

-- Finds the place. Over the tracker, beside the creature, is where its words belong; where there is no room, or the minimap, they go beside the tracker, on
-- the side that has the screen's middle, and the creature to that end of it. Returns false while the tracker isn't on screen.
local function Place(creature)
	local x, y, from, to = F.Perch(false)
	if not x then
		return false
	end
	local wide, tall = UIParent:GetWidth(), UIParent:GetHeight()
	local left = (from + to) / 2 < wide / 2
	local side = left and -1 or 1
	if left then
		x, y = F.Perch(true)
	end
	local w, h = bubble:GetSize()
	local corner, foot = x - side * creature.beside, y + creature.over
	local beside = foot + h > tall - 4 or OnMinimap(left and corner or corner - w, foot, left and corner + w or corner, foot + h)
	if beside then
		x, y = F.Perch(not left)
	end
	if here.x == x and here.y == y and here.beside == beside and here.w == w and here.h == h then
		return true
	end
	here.x, here.y, here.left, here.beside, here.w, here.h = x, y, left, beside, w, h
	bubble:ClearAllPoints()
	if beside then
		local top = math.max(h + 4, math.min(tall - 4, y))
		bubble:SetPoint(left and "TOPLEFT" or "TOPRIGHT", UIParent, "BOTTOMLEFT", left and to + GAP or from - GAP, top)
	else
		bubble:SetPoint(left and "BOTTOMLEFT" or "BOTTOMRIGHT", UIParent, "BOTTOMLEFT", corner, foot)
	end
	if here.staged then
		V.PlaceStage(x, y, left)
	end
	return true
end

------------------------------------------------------------------------------------------------------------------------
-- A visit
------------------------------------------------------------------------------------------------------------------------
local driver = CreateFrame("Frame")
driver:Hide()
local step -- what it is at: "loads", "comes" (and then stands there) or "goes"
local clock = 0 -- seconds of that
local spoken, saying = 0, 0 -- when its first word comes, and how long all of them take
local idle = 0 -- seconds since the last word that nobody was at the bubble
local still = false -- without animations
local fades = false -- it goes by fading where it is: without animations, or as it hadn't landed yet
local Wait -- below

local function Creature()
	return V.CAST[V.NEWS.who]
end

local function Told()
	return Q.db.toldNews == V.NEWS.number
end

-- Whether it can stay; and whether it would be welcome now.
local function Free()
	if InCombatLockdown() or not Q.db.locked or not F.Perch(false) then
		return false
	end
	local ok, inside = pcall(IsInInstance)
	return not (ok and Q.Readable(inside) and inside) and not UnitIsDeadOrGhost("player")
end

local function Quiet()
	return not O.IsOpen() and Free()
end

local function End()
	step = nil
	driver:Hide()
	bubble:Hide()
	V.ClearStage(Told())
	if not Told() then
		Wait(AGAIN)
	end
end

-- "show" and "no": the two buttons. "late": nobody answered. Or nil: something came between.
function Leave(why)
	if step == "goes" or not step then
		return
	end
	if why or step == "comes" and clock > spoken + saying then
		Q.db.toldNews = V.NEWS.number
	end
	fades = still or not here.staged or step ~= "comes" or clock < spoken - 0.5
	step, clock = "goes", 0
	bubble:EnableMouse(false)
	if why == "show" then
		O.ShowNews()
	end
end

-- The settings open at that one, beside the creature and its words: there is more to click on. It has been told by now.
function Follow(part)
	if step ~= "comes" then
		return
	end
	Q.db.toldNews = V.NEWS.number
	bubble.no.words:SetText("Got it")
	O.ShowNews(part)
end

-- What of the screen it and its words take, or will once it is there: left, right, bottom, top, in the screen's units; or nil. The settings don't open over that (Options.lua).
local HALF = 40 -- how far a creature goes to each side of where it stands
function V.Room()
	if not step or step == "goes" then
		return nil
	end
	local left, right, bottom, top = bubble:GetLeft(), bubble:GetRight(), bubble:GetBottom(), bubble:GetTop()
	if here.staged then
		left, right, bottom = math.min(left, here.x - HALF), math.max(right, here.x + HALF), math.min(bottom, here.y)
	end
	return left, right, bottom, top
end

local function Step(elapsed)
	local creature = Creature()
	clock = clock + elapsed
	if step == "loads" then
		if here.staged and not V.Ready() then
			if clock < LOAD then
				return
			end
			here.staged = false
			V.ClearStage(true)
		end
		step, clock = "comes", 0
		spoken = here.staged and not still and creature.speaks or 0
	end
	if step == "goes" then
		local over = fades and FADE or creature.gone
		if clock >= over then
			End()
			return
		elseif not fades then
			creature.Go(clock)
		elseif here.staged then
			V.Dim(math.min(here.alpha, 1 - clock / over))
		end
		bubble:SetAlpha(1 - Ramp(clock, 0, 0.18))
		if clock >= 0.18 then
			bubble:Hide()
		end
		return
	end
	if not Free() or not Place(creature) then
		Leave()
		return
	end
	if here.staged then
		here.alpha = Ramp(clock, 0, FADE)
		if still then
			creature.Stay(here.alpha)
		else
			creature.Come(clock)
		end
	end
	local now = clock - spoken
	if now < 0 then
		return
	end
	bubble:Show()
	bubble:SetAlpha(1 - (1 - Ramp(now, 0, 0.22)) ^ 3)
	Say(still and 1000 or now - 0.2)
	idle = (now < saying or bubble:IsMouseOver() or O.IsOpen()) and 0 or idle + elapsed
	if idle > PATIENCE then
		Leave("late")
	end
end
driver:SetScript("OnUpdate", function(_, elapsed)
	Step(math.min(elapsed, 0.1)) -- after a hitch it goes on where it was
end)

local function Come()
	if step then
		return
	end
	if not bubble then
		CreateBubble()
	end
	still = not Q.Motion.On()
	saying = Write(Creature()) + 0.2
	saying = still and 0 or saying
	bubble:EnableMouse(true)
	bubble.no.words:SetText("Not now")
	bubble:Hide()
	here.x, here.alpha, here.staged = nil, 0, V.SetStage(Creature())
	idle, clock, step = 0, 0, "loads"
	if not Place(Creature()) then
		here.staged = false
		End()
		return
	end
	driver:Show()
end

------------------------------------------------------------------------------------------------------------------------
-- When it comes
------------------------------------------------------------------------------------------------------------------------
local LOOK = 2 -- seconds from one look at how things are to the next
local waiting = false

-- Comes once it has been quiet for that long. Nothing runs once it was told.
function Wait(quiet)
	if waiting then
		return
	end
	waiting = true
	local calm = 0
	local function Look()
		if Told() then
			waiting = false
			return
		end
		calm = Quiet() and calm + LOOK or 0
		if calm >= quiet then
			waiting = false
			Come()
			return
		end
		C_Timer.After(LOOK, Look)
	end
	C_Timer.After(LOOK, Look)
end

-- As the tracker has started (Core.lua).
function V.Start(isNew)
	if isNew then
		Q.db.toldNews = V.NEWS.number
	elseif not Told() then
		Wait(CALM)
	end
end

-- /cqt messenger: it comes again, now.
function V.Again()
	if step then
		return
	end
	Q.db.toldNews = nil
	if Quiet() then
		Come()
	else
		Q.Print("The messenger comes once the settings are closed and the tracker is locked and on screen, out of a fight and outside dungeons.")
		Wait(LOOK)
	end
end
