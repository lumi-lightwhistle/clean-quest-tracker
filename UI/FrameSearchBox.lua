-- Clean Quest Tracker: what the search box looks like where the title stands on its own (Original, and Framed with nothing round it).
--
-- It takes the whole bar, whatever the title's style: the game's own search box, a bronze rim with cut corners, whose foot is lit: blue
-- while you type, and the title's gold once the search is kept. UI/FrameSearch.lua opens, places and fills it; with a
-- border, a background or a theme the search box there stays the one that is part of that. What was picked and why: docs/decisions/title.md.

local _, Q = ...
local F, T = Q.Frame, Q.Tracker

-- By their plain names: the game picks Forever's own version itself, and knows no "-c60" ones of these (docs/agents/quirks.md).
local RIM = { left = "common-search-border-left", middle = "common-search-border-middle", right = "common-search-border-right", cap = 10 }
-- The rim's picture is a grey brown. In BRONZE it is redder and yellower, and as much darker, which its own light laid over it (SHEEN) gives back.
local BRONZE, SHEEN = { 1, 0.87, 0.65 }, { 1, 0.8, 0.52, 0.28 }
-- The middle of that picture is half see-through black that ends where the rim does, cut corners too. So the dark ground behind it is the same
-- picture in black, as often as it takes: nothing of it can come short of the rim, or over it. How strong each is.
local GROUND = { 1, 0.5 }
-- The foot of the rim, as a share of the box's height, half of it a lit edge and half its darker side. The light there is on all of it, with the
-- same two halves, so it is the rim that is lit: whole in the middle (`MIDDLE`, a share of its length), and gone before the corners (`EDGE`). No
-- glow round it: "it should just be normal".
local FOOT, MIDDLE, EDGE = 0.1, 0.3, 8
local LIT = { top = { 0.31, 0.75, 0.9 }, low = { 0.13, 0.42, 0.53 }, alpha = 1 }
local KEPT = { top = { 0.98, 0.82, 0.45 }, low = { 0.56, 0.41, 0.17 }, alpha = 0.9 }
local GOLD = { 0.851, 0.702, 0.373 }
local DIVIDER = { right = 22, y = 5, height = 8, alpha = 0.4 } -- before the button that folds the list

local Box = {}
Box.__index = Box

-- Whole screen pixels, at least one.
local function Pixels(frame, value)
	return T.SnapToPixels(frame, value, true)
end

local function Layer(box, level)
	local layer = CreateFrame("Frame", nil, box)
	layer:SetAllPoints(box)
	layer:SetFrameLevel(box:GetFrameLevel() + level)
	return layer
end

-- The lit foot: its two rows, each in three pieces: one that comes up, one as strong all along, one that fades out.
function Box:Line(layer, look)
	local line = { layer = layer }
	for row, color in ipairs({ look.low, look.top }) do
		line[row] = {}
		for part = 1, 3 do
			local piece = layer:CreateTexture(nil, "ARTWORK")
			Q.Fade(piece, "HORIZONTAL", color, part == 1 and 0 or look.alpha, part == 3 and 0 or look.alpha)
			line[row][part] = piece
		end
	end
	self.lines[#self.lines + 1] = line
end

-- The rim's picture over all of `art`: on which of its levels, in which colour.
local function Rim(art, level, color, blend)
	local pieces = {}
	for index, name in ipairs({ RIM.left, RIM.middle, RIM.right }) do
		local piece = art:CreateTexture(nil, "BACKGROUND", nil, level)
		piece:SetAtlas(name)
		piece:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
		if blend then
			piece:SetBlendMode(blend)
		end
		pieces[index] = piece
	end
	local left, middle, right = pieces[1], pieces[2], pieces[3]
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetWidth(RIM.cap)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	right:SetWidth(RIM.cap)
	middle:SetPoint("TOPLEFT", left, "TOPRIGHT")
	middle:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
end

-- Drawn on `box`, as large as it is at every moment. It takes the two levels over it: what is to be seen on it goes higher.
function F.NewSearchBox(box)
	local self = setmetatable({ lines = {}, share = 1 }, Box)
	local art, lit, kept = Layer(box, 1), Layer(box, 2), Layer(box, 2)
	self.art, self.lit, self.kept = art, lit, kept

	if Q.HasAtlas(RIM.left) and Q.HasAtlas(RIM.middle) and Q.HasAtlas(RIM.right) then
		for index, strength in ipairs(GROUND) do
			Rim(art, index - 1 - #GROUND, { 0, 0, 0, strength })
		end
		Rim(art, 0, BRONZE)
		Rim(art, 1, SHEEN, "ADD")
	else -- a client without that picture
		local ground = art:CreateTexture(nil, "BACKGROUND")
		ground:SetColorTexture(0, 0, 0, 0.8)
		ground:SetAllPoints()
	end
	self.divider = {}
	for half = 1, 2 do
		local piece = art:CreateTexture(nil, "ARTWORK")
		Q.Fade(piece, "VERTICAL", GOLD, half == 1 and 0 or DIVIDER.alpha, half == 1 and DIVIDER.alpha or 0)
		piece:SetPoint("TOPRIGHT", -DIVIDER.right, -DIVIDER.y - (half - 1) * DIVIDER.height)
		self.divider[half] = piece
	end

	self:Line(lit, LIT)
	self:Line(kept, KEPT)
	kept:SetAlpha(0)
	return self
end

function Box:SetShown(shown)
	for _, layer in ipairs({ self.art, self.lit, self.kept }) do
		layer:SetShown(shown)
	end
end

-- Fits it to a box `width` wide; `seen`: how far it has come up, from 0 to 1.
function Box:Fit(width, seen)
	local length = math.max(3, width - 2 * EDGE)
	local middle = length * MIDDLE
	for _, line in ipairs(self.lines) do
		local layer = line.layer
		local foot = FOOT * layer:GetHeight()
		local low = Pixels(layer, foot / 2)
		for row, pieces in ipairs(line) do
			local up = row == 1 and 0 or low
			local high = row == 1 and low or math.max(Pixels(layer, foot) - low, Pixels(layer, 0.5))
			for part, piece in ipairs(pieces) do
				piece:SetPoint("BOTTOM", layer, "BOTTOM", (part - 2) * (length + middle) / 4, up)
				piece:SetSize(part == 2 and middle or (length - middle) / 2, high)
			end
		end
	end
	for _, piece in ipairs(self.divider) do
		piece:SetSize(Pixels(self.art, 0.5), DIVIDER.height)
	end
	self.seen = seen
	self:Shine(self.share)
end

-- `share`: 1 the blue of typing, 0 the gold of a search that is kept.
function Box:Shine(share)
	self.share = share
	self.art:SetAlpha(self.seen or 1)
	self.lit:SetAlpha(share * (self.seen or 1))
	self.kept:SetAlpha((1 - share) * (self.seen or 1))
end

function Box:SetTyping(typing)
	local share = typing and 1 or 0
	if (Q.Motion.Target(self) or self.share) ~= share then
		Q.Motion.Tween(self, self.share, share, Q.Motion.Duration() * 0.8, function(value)
			self:Shine(value)
		end)
	end
end
