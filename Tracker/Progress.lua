-- Thin rounded progress bars under counted objectives, with an eased fill animation when progress changes. In the
-- Segmented style (Quest style page) a bar is cut into one segment per item the objective needs. A theme draws the same bar in
-- its own light (Themes, below).

local _, Q = ...
local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\Bar"
local DURATION = 0.32
local TRACK = { r = 0.08, g = 0.12, b = 0.17, a = 0.8 }
local SEGMENTS_MAX = 30 -- objectives needing more items than this keep a smooth bar
local SEGMENT_MIN = 4 -- nor is a bar cut so fine that a segment and its gap are under this many pixels wide
local GAP_MAX = 3 -- the gap between segments: 3 pixels, or a fifth of each item's share of the bar if less (at least 1)

-- Finished quests and full bars: the Finished quests colour from the Theme page (the game's green by default).
function Q.CompleteColor()
	return Q.Color("colorDone")
end

local function Pieces(parent, layer, sublevel)
	local pieces = {}
	for index, name in ipairs({ "Left", "Middle", "Right" }) do
		pieces[index] = parent:CreateTexture(nil, layer, nil, sublevel)
		pieces[index]:SetTexture(MEDIA .. name)
	end
	return pieces
end

-- Paints a three-piece rounded bar `width` wide. Caps shrink for very short fills so the ends stay round. `out` (a
-- theme's rim) starts it that far outside the bar's top-left corner.
local function Paint(pieces, width, height, r, g, b, a, out)
	if width < 0.05 or height <= 0 then
		for _, texture in ipairs(pieces) do
			texture:Hide()
		end
		return
	end
	local cap = math.min(height / 2, width / 2)
	for _, texture in ipairs(pieces) do
		texture:ClearAllPoints()
		texture:SetVertexColor(r, g, b, a or 1)
		texture:Show()
	end
	pieces[1]:SetPoint("TOPLEFT", -(out or 0), out or 0)
	pieces[1]:SetSize(cap, height)
	pieces[2]:SetPoint("TOPLEFT", pieces[1], "TOPRIGHT")
	pieces[2]:SetSize(math.max(0.01, width - 2 * cap), height)
	pieces[3]:SetPoint("TOPLEFT", pieces[2], "TOPRIGHT")
	pieces[3]:SetSize(cap, height)
	if width <= 2 * cap then
		pieces[2]:Hide()
		pieces[3]:ClearAllPoints()
		pieces[3]:SetPoint("TOPLEFT", pieces[1], "TOPRIGHT")
	end
end

-- How many segments the bar is cut into, or nil to draw it smooth.
local function SegmentCount(bar, width)
	local total = bar.total
	if Q.db.barStyle ~= "segmented" or not total or total < 2 or total > SEGMENTS_MAX then
		return nil
	end
	if width / total < SEGMENT_MIN then -- leaves each segment at least 3 pixels after its gap
		return nil
	end
	return total
end

-- Paints `count` segments across `width`, `filled` (0 to 1) of the way; the one the fill ends in is drawn part way.
-- Segments are made as needed and kept with the bar. `shade(texture, from, to)` colours each one instead when given: the
-- shares of the fill it runs between.
local function PaintSegments(bar, list, layer, count, width, height, filled, r, g, b, a, shade)
	for index = #list + 1, count do
		list[index] = bar.inner:CreateTexture(nil, layer)
		list[index]:SetTexture(MEDIA .. "Middle")
	end
	-- Whole-unit gaps and edges, so every gap comes out the same width.
	local gap = count > 0 and math.max(1, math.floor(math.min(GAP_MAX, width / count * 0.2))) or 0
	local step = count > 0 and (width + gap) / count or 0
	for index, texture in ipairs(list) do
		local left = math.floor((index - 1) * step + 0.5)
		local right = math.min(math.floor(index * step - gap + 0.5), width)
		local part = math.max(0, math.min(1, filled * count - (index - 1)))
		local shown = index <= count and (right - left) * part or 0
		if shown > 0.05 then
			texture:ClearAllPoints()
			texture:SetPoint("TOPLEFT", left, 0)
			texture:SetSize(shown, height)
			if shade then
				local lit = math.max(1, math.ceil(filled * count - 0.001))
				shade(texture, (index - 1) / lit, index / lit)
			else
				texture:SetVertexColor(r, g, b, a or 1)
			end
			texture:Show()
		else
			texture:Hide()
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Themes: the fill brightens along its length, like moonrise, to a white tip with a soft light round it, on a darker
-- track with a hairline rim. The extra pieces are made the first time a bar needs them.
------------------------------------------------------------------------------------------------------------------------
local RISE = 0.72 -- how far along the fill the middle colour is reached
local THEME_TRACK_ALPHA = 0.74
local TIP_GLOW = { width = 26, height = 13, back = 6, alpha = 0.26 } -- `back`: its centre, from the tip

-- The fill's colour a share of the way along it.
local function RiseColor(share)
	local from, to = Q.Color("barStart"), Q.Color("colorBar")
	local k = share / RISE
	if k > 1 then
		from, to = to, Q.Color("barTip")
		k = (share - RISE) / (1 - RISE)
	end
	k = math.max(0, math.min(1, k))
	return CreateColor(from.r + (to.r - from.r) * k, from.g + (to.g - from.g) * k, from.b + (to.b - from.b) * k, 1)
end

local function Rise(texture, from, to)
	local low, high = RiseColor(from), RiseColor(to)
	if not pcall(texture.SetGradient, texture, "HORIZONTAL", low, high) then
		texture:SetVertexColor(high.r, high.g, high.b, 1)
	end
end

local function ThemeParts(bar)
	if bar.theme then
		return bar.theme
	end
	local inner = bar.inner
	local parts = { rim = Pieces(inner, "BACKGROUND", -1) }
	parts.upper = inner:CreateTexture(nil, "ARTWORK") -- the fill past RISE: a texture blends only two colours
	parts.upper:SetTexture(MEDIA .. "Middle")
	parts.glow = inner:CreateTexture(nil, "BACKGROUND", nil, 1)
	parts.glow:SetTexture("Interface\\AddOns\\CleanQuestTracker\\Media\\BackdropGlow")
	-- A sheen across the fill: light on its upper half, shade on its lower.
	parts.light = inner:CreateTexture(nil, "ARTWORK", nil, 2)
	parts.dark = inner:CreateTexture(nil, "ARTWORK", nil, 2)
	Q.Fade(parts.light, "VERTICAL", { 1, 1, 1 }, 0, 0.26)
	Q.Fade(parts.dark, "VERTICAL", { 0.012, 0.024, 0.059 }, 0.28, 0)
	bar.theme = parts
	return parts
end

local function HideTheme(bar)
	local parts = bar.theme
	if parts then
		Paint(parts.rim, 0, 0)
		for _, key in ipairs({ "upper", "glow", "light", "dark" }) do
			parts[key]:Hide()
		end
	end
end

-- The parts beyond the plain bar's own, for a fill `filled` units long (`smooth`: one piece, not segments).
local function PaintTheme(bar, width, height, filled, smooth)
	local parts = ThemeParts(bar)
	local rule = Q.Color("rule")
	local rim = 1 / Q.Tracker.PixelsPerUnit(bar) -- one screen pixel, so no side of it falls between two
	Paint(parts.rim, smooth and width + 2 * rim or 0, height + 2 * rim, rule.r, rule.g, rule.b, 0.2, rim)
	local glow, middle = parts.glow, Q.Color("colorBar")
	glow:SetShown(filled > 0)
	glow:SetSize(TIP_GLOW.width, TIP_GLOW.height)
	glow:SetPoint("CENTER", bar.inner, "LEFT", math.max(filled - TIP_GLOW.back, filled / 2), 0) -- on a fill of any length
	glow:SetVertexColor(middle.r, middle.g, middle.b, TIP_GLOW.alpha)
	-- Too short to show the colours change: the plain fill keeps one colour.
	local cap = height / 2
	local whole = smooth and filled > 4 * cap
	for _, key in ipairs({ "upper", "light", "dark" }) do
		parts[key]:SetShown(whole)
	end
	if not whole then
		return
	end
	local low, high = RiseColor(0), RiseColor(1)
	local turn = math.max(cap, filled * RISE)
	bar.fill[1]:SetVertexColor(low.r, low.g, low.b, 1)
	bar.fill[2]:SetWidth(math.max(0.01, turn - cap))
	Rise(bar.fill[2], 0, RISE)
	bar.fill[3]:SetVertexColor(high.r, high.g, high.b, 1)
	bar.fill[3]:ClearAllPoints()
	bar.fill[3]:SetPoint("TOPLEFT", filled - cap, 0)
	parts.upper:SetPoint("TOPLEFT", turn, 0)
	parts.upper:SetSize(math.max(0.01, filled - cap - turn), height)
	Rise(parts.upper, RISE, 1)
	parts.light:SetPoint("TOPLEFT", cap / 2, 0)
	parts.light:SetSize(filled - cap, height * 0.45)
	parts.dark:SetPoint("TOPLEFT", cap / 2, -height * 0.45)
	parts.dark:SetSize(filled - cap, height * 0.55)
end

local function DrawNow(bar)
	local inner = bar.inner
	local width, height = inner:GetWidth(), inner:GetHeight()
	if not width or width <= 0 then
		return
	end
	local themed = Q.HasThemeColor("barTip") and not bar.complete
	local track = TRACK
	if themed then
		track = Q.Color("barTrack")
	else
		HideTheme(bar)
	end
	local trackAlpha = track.a or THEME_TRACK_ALPHA
	local color = bar.complete and Q.CompleteColor() or Q.Color("colorBar")
	local display = bar.display or 0
	local count = SegmentCount(bar, width) or 0
	PaintSegments(bar, bar.trackSegments, "BACKGROUND", count, width, height, 1, track.r, track.g, track.b, trackAlpha)
	PaintSegments(bar, bar.fillSegments, "ARTWORK", count, width, height, display, color.r, color.g, color.b, 1, themed and Rise)
	if count > 0 then
		Paint(bar.track, 0, height)
		Paint(bar.fill, 0, height)
	else
		Paint(bar.track, width, height, track.r, track.g, track.b, trackAlpha)
		Paint(bar.fill, width * display, height, color.r, color.g, color.b)
	end
	if themed then
		PaintTheme(bar, width, height, width * display, count == 0)
	end
end

-- `bar.sample` holds a bar in the settings window to the look it shows (Q.Resolve), whenever it is drawn again.
local function Draw(bar)
	if bar.sample then
		Q.WithLook(bar.sample, DrawNow, bar)
	else
		DrawNow(bar)
	end
end

local function Animate(bar, elapsed)
	bar.elapsed = math.min(DURATION, (bar.elapsed or 0) + elapsed)
	local t = bar.elapsed / DURATION
	local ease = 1 - (1 - t) ^ 3
	bar.display = bar.start + (bar.target - bar.start) * ease
	Draw(bar)
	if t >= 1 then
		bar.display = bar.target
		bar:SetScript("OnUpdate", nil)
	end
end

-- A bar frame spans its objective line; the visible track sits inside it, inset to line up with the text.
function Q.NewProgressBar(parent)
	local bar = CreateFrame("Frame", nil, parent)
	bar.inner = CreateFrame("Frame", nil, bar)
	bar.inner:SetAllPoints()
	bar.track = Pieces(bar.inner, "BACKGROUND")
	bar.fill = Pieces(bar.inner, "ARTWORK")
	bar.trackSegments, bar.fillSegments = {}, {}
	bar.inner:SetScript("OnSizeChanged", function()
		Draw(bar)
	end)
	bar:SetScript("OnHide", function(self)
		self:SetScript("OnUpdate", nil)
		if self.target then
			self.display = self.target
		end
	end)
	return bar
end

function Q.SetBarInset(bar, left, right)
	bar.inner:ClearAllPoints()
	bar.inner:SetPoint("TOPLEFT", left or 0, 0)
	bar.inner:SetPoint("BOTTOMRIGHT", -(right or 0), 0)
end

-- `key` identifies what the bar shows. A new key snaps to the value; the same key animates from where it was.
function Q.SetBarProgress(bar, key, count, total, complete)
	local target = math.max(0, math.min(1, (count or 0) / math.max(total or 1, 1)))
	if bar.key ~= key or bar.display == nil then
		bar.display, bar.target, bar.key, bar.elapsed = target, target, key, DURATION
	elseif target ~= bar.target then
		bar.start, bar.target, bar.elapsed = bar.display, target, 0
	end
	bar.complete = complete
	bar.total = total
	Draw(bar)
	if bar.display ~= bar.target then
		bar:SetScript("OnUpdate", Animate)
	else
		bar:SetScript("OnUpdate", nil)
	end
end

-- /cqt preview: a test bar to check the animation without doing a quest.
function Q.PreviewProgress()
	if Q.preview then
		Q.preview:Show()
		return
	end
	local frame = CreateFrame("Frame", "CleanQuestTrackerBarPreview", UIParent, "BasicFrameTemplateWithInset")
	Q.preview = frame
	frame:SetSize(360, 140)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	frame.TitleText:SetText("Progress bar preview")
	local bar = Q.NewProgressBar(frame)
	bar:SetPoint("TOPLEFT", 20, -50)
	bar:SetSize(320, 6)
	Q.SetBarProgress(bar, "preview", 2, 10, false)
	local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	button:SetPoint("BOTTOM", 0, 18)
	button:SetSize(150, 25)
	button:SetText("Add progress")
	local count = 2
	button:SetScript("OnClick", function()
		count = count >= 10 and 0 or count + 2
		Q.SetBarProgress(bar, "preview", count, 10, count == 10)
	end)
	tinsert(UISpecialFrames, "CleanQuestTrackerBarPreview")
end
