-- Thin rounded progress bars under counted objectives, with an eased fill animation when progress changes. In the
-- Segmented style (Quest style page) a bar is cut into one segment per item the objective needs. A theme draws the same bar in
-- its own light (Themes, below).

local _, Q = ...
local Paint = Q.Paint
local MEDIA = "Interface\\AddOns\\CleanQuestTracker\\Media\\Bar"
local DURATION = 0.32
local TRACK = { r = 0.08, g = 0.12, b = 0.17, a = 0.8 }
local SEGMENTS_MAX = 30 -- objectives needing more items than this keep a smooth bar
local SEGMENT_MIN = 4 -- nor is a bar cut so fine that a segment and its gap are under this many pixels wide
local GAP_MAX = 3 -- the gap between segments: 3 pixels, or a fifth of each item's share of the bar if less (at least 1)

-- Finished quests and full bars: the Finished quests colour from the Look page (the game's green by default).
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

-- Lays a three-piece rounded bar over `inner`, `width` wide from `out` outside its top-left corner (a theme's rim). Caps shrink for very
-- short fills so the ends stay round. to: where the middle piece ends, if short of the right cap (a theme's fill).
local function Lay(pieces, inner, width, height, out, to)
	if width < 0.05 or height <= 0 then
		Paint.HideAll(pieces)
		return
	end
	local cap, left = math.min(height / 2, width / 2), -(out or 0)
	Paint.Place(pieces[1], left, left, cap, height, inner)
	Paint.Place(pieces[2], left + cap, left, (to or width - cap) - cap, height, inner)
	Paint.Place(pieces[3], left + width - cap, left, cap, height, inner)
end

local function Color(pieces, r, g, b, a)
	for _, texture in ipairs(pieces) do
		Paint.Tint(texture, r, g, b, a)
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
			Paint.Place(texture, left, 0, shown, height, bar.inner)
			if shade then
				local lit = math.max(1, math.ceil(filled * count - 0.001))
				shade(texture, (index - 1) / lit, index / lit)
			else
				Paint.Tint(texture, r, g, b, a)
			end
		else
			Paint.Hide(texture)
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Themes: the fill brightens along its length to a light tip with a soft light round it, on a darker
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
	return from.r + (to.r - from.r) * k, from.g + (to.g - from.g) * k, from.b + (to.b - from.b) * k
end

local function Rise(texture, from, to)
	local r, g, b = RiseColor(from)
	local r2, g2, b2 = RiseColor(to)
	Paint.Grade(texture, "HORIZONTAL", r, g, b, 1, r2, g2, b2, 1)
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

local PARTS = { "upper", "light", "dark", "glow" }
local function HideTheme(bar)
	local parts = bar.theme
	if parts then
		Paint.HideAll(parts.rim)
		for _, key in ipairs(PARTS) do
			Paint.Hide(parts[key])
		end
	end
end

-- The parts beyond the plain bar's own, for a fill `filled` units long (`smooth`: one piece, not segments). Returns whether it drew the
-- fill too.
local function PaintTheme(bar, width, height, filled, smooth)
	local parts = ThemeParts(bar)
	local rule = Q.Color("rule")
	local rim = 1 / Q.Tracker.PixelsPerUnit(bar) -- one screen pixel, so no side of it falls between two
	local inner = bar.inner
	Lay(parts.rim, inner, smooth and width + 2 * rim or 0, height + 2 * rim, rim)
	Color(parts.rim, rule.r, rule.g, rule.b, 0.2)
	local glow, middle = parts.glow, Q.Color("colorBar")
	if filled > 0 then
		Paint.Size(glow, TIP_GLOW.width, TIP_GLOW.height)
		Paint.Center(glow, math.max(filled - TIP_GLOW.back, filled / 2), height / 2, inner) -- on a fill of any length
		Paint.Tint(glow, middle.r, middle.g, middle.b, TIP_GLOW.alpha)
		Paint.Show(glow)
	else
		Paint.Hide(glow)
	end
	-- Too short to show the colours change: the plain fill keeps one colour.
	local cap = height / 2
	if not (smooth and filled > 4 * cap) then
		for index = 1, 3 do
			Paint.Hide(parts[PARTS[index]])
		end
		return false
	end
	local turn = math.max(cap, filled * RISE)
	Lay(bar.fill, inner, filled, height, 0, turn)
	local r, g, b = RiseColor(0)
	Paint.Tint(bar.fill[1], r, g, b, 1)
	Rise(bar.fill[2], 0, RISE)
	r, g, b = RiseColor(1)
	Paint.Tint(bar.fill[3], r, g, b, 1)
	Paint.Place(parts.upper, turn, 0, filled - cap - turn, height, inner)
	Rise(parts.upper, RISE, 1)
	Paint.Place(parts.light, cap / 2, 0, filled - cap, height * 0.45, inner)
	Paint.Place(parts.dark, cap / 2, height * 0.45, filled - cap, height * 0.55, inner)
	return true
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
	Lay(bar.track, inner, count > 0 and 0 or width, height)
	Color(bar.track, track.r, track.g, track.b, trackAlpha)
	if not (themed and PaintTheme(bar, width, height, width * display, count == 0)) then
		Lay(bar.fill, inner, count > 0 and 0 or width * display, height)
		Color(bar.fill, color.r, color.g, color.b)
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
	left, right = left or 0, right or 0
	if bar.left ~= left or bar.right ~= right then
		bar.left, bar.right = left, right
		bar.inner:SetPoint("TOPLEFT", left, 0)
		bar.inner:SetPoint("BOTTOMRIGHT", -right, 0)
	end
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
