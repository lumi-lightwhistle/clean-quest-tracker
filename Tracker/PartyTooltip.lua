-- The party tooltip: who is on a quest, you first: names in their class's colour, goals under them, a thin line
-- between (docs/decisions/party-badge.md). Party.lua says who and how far (P.People); this draws it. The game's own tooltip only takes
-- lines of text.

local _, Q = ...
local P = Q.Party

-- In the tooltip's own units, from the outer edge of its frame. It looks even: letters leave some of their line clear.
local LOOK = {
	top = 12.7, foot = 9.6, between = 12.65, -- over the first name, under the last goal, and from one member to the next
	side = 12.2, -- the words' clear space at the sides
	name = 13, -- the names' text size; goals are as large as any tooltip's words, 12
	under = 3.08, line = 2.34, -- between a name and the first goal, and between goals
	rule = 3.09, -- the line between two members, this far under the last goal's space
	noteWidth = 230, -- at least, to wrap a note's words in
}
local RULE = { 150 / 255, 142 / 255, 128 / 255, 0.36 }

local tip
local function Tip()
	if not tip then
		tip = CreateFrame("Frame", "CleanQuestTrackerPartyTip", UIParent, "TooltipBackdropTemplate")
		tip:SetFrameStrata("TOOLTIP")
		tip:SetClampedToScreen(true)
		tip:Hide()
		tip.parts, tip.note = {}, { lines = {}, rule = tip:CreateTexture(nil, "ARTWORK") }
		tip.note.rule:SetColorTexture(unpack(RULE))
		tip.note.rule:SetHeight(1)
	end
	return tip
end

-- The pieces of the member in place `index`, made the first time that many are on a quest.
local function Part(own, index)
	local part = own.parts[index]
	if not part then
		part = { lines = {} }
		part.rule = own:CreateTexture(nil, "ARTWORK")
		part.rule:SetColorTexture(unpack(RULE))
		part.rule:SetHeight(1)
		part.name = own:CreateFontString(nil, "ARTWORK", "GameTooltipText")
		-- Not SetFont: that leaves a single font file, and a name in another alphabet would show as boxes.
		if part.name.SetFontHeight then
			pcall(part.name.SetFontHeight, part.name, LOOK.name)
		end
		own.parts[index] = part
	end
	return part
end

local function HideLines(part, from)
	for index = from, #part.lines do
		part.lines[index]:Hide()
	end
end

local function HidePart(part)
	part.rule:Hide()
	part.name:Hide()
	HideLines(part, 1)
end

-- The line over a part that begins at `y`, unless it is the first of all.
local function Rule(own, part, y)
	part.rule:ClearAllPoints()
	part.rule:SetPoint("TOPLEFT", LOOK.side, LOOK.between - LOOK.rule - y)
	part.rule:SetPoint("TOPRIGHT", -LOOK.side, LOOK.between - LOOK.rule - y)
	part.rule:SetShown(y > LOOK.top)
end

-- Writes lines ({ text, colour }) from `y` down; returns where they end and how wide the longest is. `wrap`: as wide as this.
local function Write(own, part, lines, x, y, wrap)
	local widest = 0
	for index, line in ipairs(lines) do
		local text = part.lines[index]
		if not text then
			text = own:CreateFontString(nil, "ARTWORK", "GameTooltipText")
			text:SetJustifyH("LEFT")
			part.lines[index] = text
		end
		text:SetWidth(wrap or 0) -- 0: as wide as its words
		text:SetText(line[1])
		text:SetTextColor(line[2].r, line[2].g, line[2].b)
		text:ClearAllPoints()
		text:SetPoint("TOPLEFT", x, -y)
		text:Show()
		widest = math.max(widest, wrap or text:GetStringWidth())
		y = y + text:GetStringHeight() + LOOK.line
	end
	HideLines(part, #lines + 1)
	return y, widest
end

-- Shows it beside `owner` (a badge or a quest). `note`: lines of its own under the members.
function P.ShowTooltip(owner, questID, members, note)
	local own = Tip()
	own.owner = owner
	local people = P.People(questID, members)
	local y, width = LOOK.top, 0
	for index, person in ipairs(people) do
		local part, color = Part(own, index), person.color
		Rule(own, part, y)
		part.name:SetText(person.name)
		part.name:SetTextColor(color.r, color.g, color.b)
		part.name:ClearAllPoints()
		part.name:SetPoint("TOPLEFT", LOOK.side, -y)
		part.name:Show()
		local foot, widest = Write(own, part, person.lines, LOOK.side, y + part.name:GetStringHeight() + LOOK.under)
		width = math.max(width, LOOK.side + part.name:GetStringWidth(), LOOK.side + widest)
		y = foot + LOOK.between
	end
	for index = #people + 1, #own.parts do
		HidePart(own.parts[index])
	end
	if note then
		width = math.max(width, LOOK.side + LOOK.noteWidth)
		Rule(own, own.note, y)
		y = Write(own, own.note, note, LOOK.side, y, width - LOOK.side) + LOOK.between
	else
		own.note.rule:Hide()
		HideLines(own.note, 1)
	end
	own:SetSize(math.ceil(width + LOOK.side), math.ceil(y - LOOK.between - LOOK.line + LOOK.foot))
	own:ClearAllPoints()
	if Q.Frame.TooltipAnchor() == "ANCHOR_LEFT" then -- as the game's tooltips stand
		own:SetPoint("BOTTOMRIGHT", owner, "TOPLEFT")
	else
		own:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT")
	end
	own:Show()
end

-- What it stands beside while it shows: a badge, or a quest whose title is hovered.
function P.TooltipOwner()
	return tip and tip:IsShown() and tip.owner or nil
end

function P.HideTooltip()
	if tip then
		tip:Hide()
	end
end
