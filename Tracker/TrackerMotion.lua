-- Clean Quest Tracker: the quest list's animations (glide, fade, fold, completion glow).

local _, Q = ...
local T = Q.Tracker

------------------------------------------------------------------------------------------------------------------------
-- Motion. The layout is always applied at once; these only change how rows look on the way there. Rows glide from where
-- they were to where they now are, new rows fade in, and rows in a zone being folded fade out first.
--
-- A glide moves the rows themselves. Each row hangs from the one above it, so a row's gap is widened or narrowed by what
-- it has to move more than that one, and eased back: folding a zone changes a single gap and everything below follows.
-- Never a Translation animation: while the frame's height changes too, the game draws some of a row's texts away from the
-- row, and moves the scaled quest icon less than its row (docs/agents/quirks.md).
------------------------------------------------------------------------------------------------------------------------
local Motion = Q.Motion
local GLIDE = "qc-list-glide" -- eased from 1 (where the rows were) to 0 (their places)
local FOLD = "qc-fold"
local FADE = 0.6 -- a fade's share of a glide's time
local COVERED = 2 -- a new row counts as clear of the row sliding off it when this little of it is left covered
local folding -- the rows of the zones being folded, while they fade out: [block] = the alpha it began at
local glide -- the running glide: `left`, 1 to 0, and `rows`, each with its place (top), how far above it the row was
-- (shift), how much of that isn't the row above's doing (gap) and the goals it has gained (parts)
local GLOW_COLOR = { r = 0.35, g = 1, b = 0.35 }

-- A row's top edge as it is on screen, counted from the top of the visible list, so scrolling is part of it. `list`: ListTop(), once for all rows.
local function ListTop()
	local top = T.module:GetTop()
	return top and top - Q.Frame.ScrollOffset() or nil
end

local function TopOf(block, list)
	local top = list and block:GetTop()
	return top and top - list or nil
end

-- Where each visible row is and how tall, before a layout. In the middle of a glide that is where the glide has got to.
function T.Snapshot()
	local rows, list = {}, ListTop()
	T.module:EnumerateActiveBlocks(function(block)
		local top = block:IsVisible() and TopOf(block, list)
		if top then
			rows[block.id] = { top = top, height = block.height or 0 }
		end
	end)
	return rows
end

-- Calls callback(part) for each goal line and progress bar of a row.
local function EachPart(block, callback)
	for _, line in pairs(block.usedLines or {}) do
		callback(line)
	end
	for _, bar in pairs(block.qcBars or {}) do
		callback(bar)
	end
end

-- Rows hold secure item buttons, so they stay where they are in combat while one is on screen.
local function Held()
	return InCombatLockdown() and T.ItemCount() > 0
end

-- Puts a row `extra` higher than its own gap says. A row let go meanwhile has no anchor any more (M:OnFreeBlock).
local function SetGap(row, extra)
	local block = row.block
	if block.qcAnchor and block.qcAnchor == row.anchor and block.qcAnchorY == row.y then
		block:SetPoint("TOP", row.anchor, row.anchor == T.module.ContentsFrame and "TOP" or "BOTTOM", 0, row.y + extra)
	end
end

-- How much of a row, or a part of one, shows; a theme's art behind the row (UI/FrameTheme.lua) goes with it.
local function SetAlpha(region, alpha)
	region:SetAlpha(alpha)
	if region.qcBand then
		region.qcBand:SetAlpha(alpha)
	end
end

-- A row, or a part of one, waits unseen until the row below has slid off it, then fades in.
local function Conceal(region)
	region.qcHidden = true
	Motion.Stop(region)
	SetAlpha(region, 0)
end

local function Reveal(region, duration)
	region.qcHidden = nil
	Motion.Tween(region, 0, 1, duration, function(alpha)
		SetAlpha(region, alpha)
	end)
end

-- A row or line that is let go: the next quest it draws starts afresh.
function T.StopFade(region)
	Motion.Stop(region)
	region.qcHidden = nil
	SetAlpha(region, 1)
end

-- One step of the glide, with `left` of the way to go.
local function Place(left)
	if not glide or Held() then
		return
	end
	glide.left = left
	local below -- the nearest row further down that is on screen
	for index = #glide.rows, 1, -1 do
		local row = glide.rows[index]
		if row.gap ~= 0 then
			SetGap(row, row.gap * left)
		end
		-- How much of it the row below leaves uncovered.
		local clear = below and row.top - below.top - (below.shift - row.shift) * left + COVERED or math.huge
		for part, depth in pairs(row.parts) do
			if part.qcHidden and clear >= depth then
				Reveal(part, Motion.Duration() * FADE)
			end
		end
		if not row.block.qcHidden then
			below = row
		elseif clear >= row.block.height then
			Reveal(row.block, Motion.Duration() * FADE)
		end
	end
end

-- Before a layout, which goes by the rows' own gaps: takes the glide's part out of them.
function T.HoldGlide()
	if glide and not Held() then
		for _, row in ipairs(glide.rows) do
			if row.gap ~= 0 then
				SetGap(row, 0)
			end
		end
	end
end

local function EndGlide()
	local ended = glide
	glide = nil
	for _, row in ipairs(ended and ended.rows or {}) do
		if row.block.qcHidden then
			Reveal(row.block, Motion.Duration() * FADE)
		end
		for part in pairs(row.parts) do
			if part.qcHidden then
				Reveal(part, Motion.Duration() * FADE)
			end
		end
	end
	T.SnapChips() -- they were put on whole pixels for where the rows were going
end

-- True while the list moves by itself, under a mouse that may be still.
function T.ListMoving()
	return Motion.Target(GLIDE) ~= nil or Q.Frame.Scrolling()
end

-- Ends a glide at once: a fight is starting, or something needs the rows in their places.
function T.FinishGlide()
	Motion.Finish(GLIDE)
end

-- True when the rows are to go on exactly as they already do, so a redraw that moved nothing doesn't slow the glide.
local function SameCourse(rows)
	if not glide or not Motion.Target(GLIDE) or #rows ~= #glide.rows then
		return false
	end
	for index, row in ipairs(rows) do
		local old = glide.rows[index]
		if row.block ~= old.block or math.abs(row.top - old.top) > 0.5 or math.abs(row.gap - old.gap * glide.left) > 0.5 then
			return false
		end
	end
	return true
end

-- The goals a row has gained at its end, each with how far down the row it reaches. The row below still covers them.
local function NewParts(block, oldHeight)
	local parts, blockTop = {}, block:GetTop()
	local grown = (block.height or 0) > oldHeight + 0.5
	EachPart(block, function(part)
		local bottom = (grown or part.qcHidden) and part:IsShown() and part:GetBottom()
		local depth = bottom and blockTop - bottom
		if depth and (part.qcHidden or depth > oldHeight + 0.5) then
			parts[part] = depth
			Conceal(part)
		end
	end)
	return parts
end

-- After a layout: rows that moved glide from their old place, rows that are new fade in. A row playing one of Blizzard's
-- own animations (new quest, turn-in) moves with the others, but its fading is left to that animation.
function T.Glide(before)
	local duration = Motion.Duration()
	if not before or duration <= 0 then
		Motion.Stop(GLIDE)
		glide = nil
		T.module:EnumerateActiveBlocks(function(block)
			if block.qcHidden then
				Reveal(block, 0)
			end
			EachPart(block, function(part)
				if part.qcHidden then
					Reveal(part, 0)
				end
			end)
		end)
		return
	end
	local rows, moved, list = {}, false, ListTop()
	local above = 0 -- how far the row above is from its place
	local block = T.module.firstBlock
	while block do
		local top = block:IsVisible() and TopOf(block, list)
		if top then
			local old = before[block.id]
			local shift = old and old.top - top or above
			if math.abs(shift) <= 0.5 then
				shift = 0
			end
			if not old and not block.activeAnim then
				Conceal(block)
			end
			rows[#rows + 1] = { block = block, anchor = block.qcAnchor, y = block.qcAnchorY, top = top, shift = shift,
				gap = shift - above, parts = old and NewParts(block, old.height) or {} }
			-- A new goal on the last row moves nothing, but it is waiting to be shown all the same.
			moved = moved or shift ~= above or block.qcHidden or next(rows[#rows].parts) ~= nil
			above = shift
		end
		block = block.nextBlock
	end
	if SameCourse(rows) then
		for index, row in ipairs(rows) do
			for part, depth in pairs(row.parts) do -- goals gained since the glide began
				glide.rows[index].parts[part] = depth
			end
		end
		Place(glide.left)
		return
	end
	Motion.Stop(GLIDE)
	glide = nil
	if moved then
		glide = { rows = rows, left = 1 }
		Motion.Tween(GLIDE, 1, 0, duration, Place, EndGlide)
	end
end

-- Rows faded out for a fold that are still on screen after the layout (the fold was undone) come back. Those still
-- fading are left to it.
function T.RestoreFaded()
	T.module:EnumerateActiveBlocks(function(block)
		if block.qcFaded and not (folding and folding[block]) then
			block.qcFaded = nil
			SetAlpha(block, 1)
		end
	end)
end

-- Fades out the quests under the given zones, then runs `apply` (which folds them). Without motion, applies at once.
function T.FadeOutThen(zones, apply)
	-- While searching, zones with matches stay open, so their quests would only fade and come straight back.
	if T.SearchActive() then
		apply()
		return
	end
	local duration = Motion.Duration() * FADE
	local fading = {}
	if duration > 0 then
		T.module:EnumerateActiveBlocks(function(block)
			if block.qcGroup and zones[block.qcGroup] and block:IsVisible() and not block.activeAnim then
				fading[block] = block:GetAlpha() -- less than 1 when the zone was only just opened
			end
		end)
	end
	if not next(fading) then
		apply()
		return
	end
	folding = fading
	for block in pairs(fading) do
		block.qcFaded, block.qcHidden = true, nil
		Motion.Stop(block)
	end
	Motion.Tween(FOLD, 1, 0, duration, function(alpha)
		for block, from in pairs(fading) do
			if block.qcFaded then -- not let go meanwhile, and drawing another quest by now
				SetAlpha(block, from * alpha)
			end
		end
		Q.Frame.FoldThemeZones(zones, alpha)
	end, function()
		folding = nil
		Q.Frame.FoldThemeZones()
		apply()
	end)
end

-- Folds at once what is still fading out, and lays the list out, so a click that comes meanwhile counts too and goes by
-- which zones are folded now.
function T.FinishFold()
	if folding then
		Motion.Finish(FOLD)
		T.RunQueued()
	end
end

-- A short green flare behind the title when a quest becomes complete, using the block's own header glow texture.
function T.Glow(block, color)
	local duration = Motion.Duration()
	local glow = block.HeaderGlow
	if duration <= 0 or not glow then
		return
	end
	local group = block.qcGlow
	if not group then
		group = block:CreateAnimationGroup()
		group.rise = group:CreateAnimation("Alpha")
		group.rise:SetTarget(glow)
		group.rise:SetFromAlpha(0)
		group.rise:SetToAlpha(0.85)
		group.rise:SetOrder(1)
		group.fall = group:CreateAnimation("Alpha")
		group.fall:SetTarget(glow)
		group.fall:SetFromAlpha(0.85)
		group.fall:SetToAlpha(0)
		group.fall:SetSmoothing("OUT")
		group.fall:SetOrder(2)
		group.text = group:CreateAnimation("Alpha")
		group.text:SetTarget(block.HeaderText)
		group.text:SetFromAlpha(0.35)
		group.text:SetToAlpha(1)
		group.text:SetOrder(1)
		local function Reset()
			glow:SetVertexColor(1, 1, 1)
		end
		group:SetScript("OnFinished", Reset)
		group:SetScript("OnStop", Reset)
		block.qcGlow = group
	end
	group:Stop()
	color = color or GLOW_COLOR
	glow:SetVertexColor(color.r, color.g, color.b)
	group.rise:SetDuration(duration * 0.8)
	group.fall:SetDuration(duration * 2.4)
	group.text:SetDuration(duration * 1.6)
	group:Play()
end

function T.IsFolding()
	return folding ~= nil
end

-- A row that is let go.
function T.StopMotion(block)
	if block.qcGlow then
		block.qcGlow:Stop()
	end
	block.qcFaded = nil
	T.StopFade(block)
	EachPart(block, T.StopFade) -- its progress bars stay with it
end
