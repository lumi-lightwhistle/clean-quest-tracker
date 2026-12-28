-- The tracker frame: header, scrolling quest area, auto height, unlocked move/resize, and the right-click menus (the
-- add-on's own popup with the gamepad UI on).
--
-- Position is stored in UIParent units from the nearest top corner, so it survives UI scale and resolution changes.
-- With auto height the frame grows to fit the quests up to the maximum height, and never past the bottom of the
-- screen. While unlocked it shows its full maximum-height box so the limit can be dragged clear of the action bars.

local _, Q = ...
local F = {}
Q.Frame = F

local HEADER_HEIGHT = 26
local SCROLLBAR_WIDTH = 8
F.LIST_GAP = 4 -- room between the quest list and the scrollbar; the light behind a hovered quest reaches into it
F.LIST_END = F.LIST_GAP + SCROLLBAR_WIDTH -- from there to the tracker's right side
local MIN_WIDTH, MAX_WIDTH = 220, 700
local MIN_HEIGHT, MAX_HEIGHT = 120, 1200
-- The frame's own colours: the Quests title, and the unlock controls. A theme has its own (Core/Themes.lua, by the name in brackets).
local GOLD = { r = 1, g = 0.82, b = 0 } -- (title)
local TITLE_FONT = "ObjectiveTrackerHeaderFont"
local EDGE = { r = 0.85, g = 0.69, b = 0.29 } -- (icon)
local MEDIA = Q.MEDIA
local ICON_SIZE = 18 -- header buttons share one size and centre line
local ART_SIZE = 22.5 -- how wide the picture on one is drawn, its shadow included
local ICON_GAP = 5 -- space between neighbouring header icons
F.BUTTON_STEP = ICON_SIZE + ICON_GAP -- from one to the next
local GUARD_MARGIN = 6 -- how far the click guards reach past the outer icons

local host, header, view, wheel, scroll, sheet, content, slider, scrollbar, strip, grip -- view: where the list shows, wheel: where the mouse wheel turns it; scroll goes further out at times (PlaceView)
local unlockEdges = {} -- the outline shown while unlocked
local controls = {}
local contentHeight, questCount = 0, 0
local reach, beside = 0, 0 -- how far the list is seen past its left side, and how much of that isn't the list's for the mouse (F.PlaceList)
local above = 0 -- how far it is seen over its first row (PlaceView)
local sizing, moving, syncing = false, false, false
local rolling = false -- minimising with motion: the list stays drawn while the frame rolls up

local HasAtlas = Q.HasAtlas

local function Tone(key, usual)
	return Q.HasThemeColor(key) and Q.Color(key) or usual
end

local function Clamp(x, low, high) -- from 0 to 1 without those
	low, high = low or 0, high or 1
	if x < low then
		x = low
	end
	return x > high and high or x
end
F.Clamp = Clamp

-- Layout calls that move or size the frame are refused in combat once a secure item button sits inside it.
local function Locked()
	return InCombatLockdown() and Q.Tracker.ItemsInUse()
end

-- Room for one more header icon (and its gap) on the right while Super focus mode shows the target button. The title
-- and the search box stop that much sooner, and the frame can't be narrower than that room needs.
function F.ExtraRight()
	return (Q.db and Q.db.superFocus) and ICON_SIZE + ICON_GAP or 0
end

local function MinWidth()
	return MIN_WIDTH + F.ExtraRight()
end

-- How wide it is, and how tall at most: as set, within what fits. What is saved stays as the player set it.
local function Width()
	return Clamp(Q.db.width, MinWidth(), MAX_WIDTH)
end

local function MaxHeight()
	return Clamp(Q.db.maxHeight, MIN_HEIGHT, MAX_HEIGHT)
end

function F.TooltipAnchor()
	local point = Q.db and Q.db.point or "TOPRIGHT"
	return point:find("RIGHT") and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
end

function F.IsExpanded()
	return not Q.db.minimized
end

function F.ViewBounds()
	if not view then
		return nil, nil
	end
	return view:GetTop(), view:GetBottom()
end

------------------------------------------------------------------------------------------------------------------------
-- Position
------------------------------------------------------------------------------------------------------------------------

-- Saved offsets are UIParent units; SetPoint offsets are in the frame's own scale.
local function ApplyPosition()
	local db = Q.db
	local scale = db.scale > 0 and db.scale or 1
	host:ClearAllPoints()
	host:SetPoint(db.point, UIParent, db.point, db.x / scale, db.y / scale)
end

-- Saves where it is, in the screen's units: from the nearer of its top corners.
local function KeepCorner(left, right, top)
	local db, width = Q.db, UIParent:GetWidth()
	if (left + right) / 2 > width / 2 then
		db.point, db.x = "TOPRIGHT", right - width
	else
		db.point, db.x = "TOPLEFT", left
	end
	db.y = top - UIParent:GetHeight()
end

-- Version 0.5 saved TOPLEFT offsets from the screen's bottom-left. Converted once to the nearest top corner.
local function ConvertLegacyPosition()
	local db = Q.db
	local old = db.legacyPosition
	db.legacyPosition = nil
	local scale = old.scale or 1
	local left = old.x * scale
	KeepCorner(left, left + (old.width or db.width) * scale, old.y * scale)
end

function F.SavePosition()
	local left, right, top = host:GetLeft(), host:GetRight(), host:GetTop()
	if not (left and right and top) then
		return
	end
	local ratio = host:GetEffectiveScale() / UIParent:GetEffectiveScale()
	KeepCorner(left * ratio, right * ratio, top * ratio)
	ApplyPosition()
	F.PlaceGrip()
end

------------------------------------------------------------------------------------------------------------------------
-- Scrolling
------------------------------------------------------------------------------------------------------------------------
local HEIGHT_TWEEN = "qc-host-height"
local endsFolded = false -- the last row is a zone's heading
local under = 0 -- how far the list goes on below the frame's foot, to the border

-- How far the frame goes past the last row.
local function Foot()
	return F.ListFoot(F.BackdropLook(), endsFolded)
end

-- How far the list can scroll. While the frame eases to a new height it counts as there already: measured on the way, a
-- list that is going to fit would flash its scrollbar, and one that isn't would jump.
local function ScrollRange()
	local height = Q.Motion.Target(HEIGHT_TWEEN)
	local tall = height and height - HEADER_HEIGHT or (view:GetHeight() or under) - under
	return math.max(0, contentHeight + Foot() - tall)
end

-- The room under the list when it doesn't fill the frame.
function F.SpareRoom()
	local height = Q.Motion.Target(HEIGHT_TWEEN) or host:GetHeight()
	return math.max(0, height - HEADER_HEIGHT - contentHeight - Foot())
end

-- How far it is scrolled.
function F.ScrollOffset()
	return scroll and scroll:GetVerticalScroll() or 0
end

-- The light round a focused icon goes further than the list, and would end in a straight line there. So the list is seen `reach` past its left
-- side and, with nothing round the tracker, up to LIGHT over its first row and under its last: less as a row comes near that end of the
-- view, scrolled or on a frame that is still growing, and nothing once it is there. The mouse wheel has a frame of its own: a scroll frame with
-- SetHitRectInsets is cut off at those as well.
local LIGHT = 26 -- the largest icon's light
local OVER = 6 -- the room over the first row
local placed = {}

local function PlaceView()
	local down = 0
	above = 0
	if F.ListLoose() then
		local value, foot = scroll:GetVerticalScroll() or 0, Foot()
		local room = host:GetHeight() - HEADER_HEIGHT - contentHeight + value -- under the last row
		above = LIGHT * Clamp(1 - value / OVER, 0, 1)
		down = LIGHT * Clamp(room / math.max(1, foot), 0, 1)
	end
	if not Q.Paint.Changed(placed, reach, beside, above, down) then
		return
	end
	scroll:SetPoint("TOPLEFT", view, -reach, above)
	scroll:SetPoint("BOTTOMRIGHT", view, 0, -down)
	wheel:SetPoint("TOPLEFT", view, beside - reach, 0)
	content:SetPoint("TOPLEFT", reach, -above)
	sheet:SetSize(content:GetWidth() + reach, content:GetHeight() + above)
end

-- `gliding`: a step of a wheel glide, which puts the badges on whole pixels once at its end instead.
local function ScrollTo(value, gliding)
	if Locked() then
		return
	end
	value = Clamp(value, 0, ScrollRange())
	scroll:SetVerticalScroll(value)
	PlaceView()
	F.TitleScrolled(value)
	F.LineMapsScrolled(ScrollRange() - value)
	scrollbar:Set(value, ScrollRange())
	if math.abs((slider:GetValue() or 0) - value) > 0.5 then
		syncing = true
		slider:SetValue(value)
		syncing = false
	end
	if not gliding then
		Q.Debounce("snapChips", 0.05, Q.Tracker.SnapChips)
	end
end

-- Each wheel notch glides 40px; notches that come quickly add up, so the glide heads for their combined target. While
-- the list can't move (combat with an item button showing) the wheel does nothing, as before.
local SCROLL_TWEEN = "qc-list-scroll"

-- The wheel's glide is on its way.
function F.Scrolling()
	return Q.Motion.Target(SCROLL_TWEEN) ~= nil
end

local function GlideStep(value)
	ScrollTo(value, true)
end

function F.Scroll(delta)
	if not scroll or Locked() then
		return
	end
	local range = ScrollRange()
	local from = scroll:GetVerticalScroll()
	-- A glide's target can lie past the end if the list got shorter meanwhile; start from inside the range.
	local base = Clamp(Q.Motion.Target(SCROLL_TWEEN) or from, 0, range)
	local target = Clamp(base - delta * 40, 0, range)
	Q.Motion.Tween(SCROLL_TWEEN, from, target, Q.Motion.SCROLL, GlideStep, Q.Tracker.SnapChips)
end

-- A region inside the list, top and bottom in the list's own units.
local function Span(region)
	local top, bottom = region:GetTop(), region:GetBottom()
	if not (top and bottom) then
		return nil, nil
	end
	local ratio = region:GetEffectiveScale() / scroll:GetEffectiveScale()
	return top * ratio, bottom * ratio
end

-- True when a region inside the list is wholly inside the visible area.
function F.InView(region)
	if not (scroll and region) then
		return false
	end
	local top, bottom = Span(region)
	local viewTop, viewBottom = F.ViewBounds()
	return top ~= nil and viewTop ~= nil and top <= viewTop + 0.5 and bottom >= viewBottom - 0.5
end

-- Scrolls the least that brings a region inside the list wholly into view (its top, when it is taller than the view),
-- leaving a little room. The controller's cursor moves row to row and the list follows it (FrameGamepad.lua).
local VIEW_MARGIN = 4

function F.ScrollIntoView(region)
	if not (scroll and region) or Locked() or not scroll:IsVisible() then
		return
	end
	Q.Tracker.FinishGlide() -- go by where the region is going, not where it has got to
	local top, bottom = Span(region)
	local viewTop, viewBottom = F.ViewBounds()
	if not (top and viewTop) then
		return
	end
	local current = scroll:GetVerticalScroll()
	local target
	if top > viewTop + 0.5 or top - bottom > viewTop - viewBottom then
		target = current - (top - viewTop) - VIEW_MARGIN
	elseif bottom < viewBottom - 0.5 then
		target = current + (viewBottom - bottom) + VIEW_MARGIN
	end
	-- Clamped first: a region that can't come further into view (the first or last) asks for nothing.
	target = target and Clamp(target, 0, ScrollRange())
	if target and math.abs(target - current) >= 1 then
		Q.Motion.Stop(SCROLL_TWEEN)
		ScrollTo(target)
	end
end

-- Glides a row of the list to near the top of the view, if it isn't all in sight, and calls `done` there. By its place in the layout: before the
-- rows start gliding, and as tall as the view is going to be.
local HEADROOM = 34 -- over it: its zone's name

function F.GlideTo(row, done)
	local top, bottom = Span(row)
	local viewTop = F.ViewBounds()
	if not (top and viewTop) or Locked() then
		return
	end
	local range, current = ScrollRange(), scroll:GetVerticalScroll()
	local from, to = viewTop - top, viewTop - bottom
	local tall = contentHeight + Foot() - range
	local target = (from < 0 or to > tall) and Clamp(current + from - HEADROOM, 0, range) or current
	Q.Motion.Tween(SCROLL_TWEEN, current, target, Q.Motion.On() and Q.Motion.SCROLL * 1.75 or 0, GlideStep, function()
		Q.Tracker.SnapChips()
		done()
	end)
end

local function UpdateScroll()
	content:SetHeight(math.max(contentHeight, 1))
	sheet:SetSize(content:GetWidth() + reach, content:GetHeight() + above)
	local range = ScrollRange()
	scrollbar:Set(math.min(scroll:GetVerticalScroll(), range), range) -- first: the slider places its thumb by how long it is
	slider:SetMinMaxValues(0, range)
	slider:SetShown(range > 1 and not Q.db.minimized)
	wheel:EnableMouseWheel(range > 1)
	ScrollTo(scroll:GetVerticalScroll())
	scrollbar:Fit()
end

------------------------------------------------------------------------------------------------------------------------
-- Height
------------------------------------------------------------------------------------------------------------------------
-- How much of the list shows; a theme's art behind it follows.
local function FadeList(alpha)
	scroll:SetAlpha(alpha)
	F.FollowList()
end

local function ShowList(shown)
	scroll:SetShown(shown)
	wheel:SetShown(shown)
	F.FollowList()
end

-- Ends a minimise roll: the list is hidden for real and the tracker catches up.
local function FinishRoll()
	if not rolling then
		return
	end
	rolling = false
	FadeList(1)
	ShowList(not Q.db.minimized)
	Q.Tracker.MarkChanged()
end

-- The list's view ends at the frame's foot, or `under` below it. A minimised frame is less tall than its bar (F.BarHeight), and a view
-- can't be less than nothing.
local function PlaceFoot(height)
	view:SetPoint("BOTTOMRIGHT", -SCROLLBAR_WIDTH, -math.max(under, HEADER_HEIGHT + 1 - height))
	PlaceView()
end

-- Brings the frame to its new height: at once, or on its way there over a moment (`animate`).
local function SetHostHeight(height, animate)
	if Q.Motion.Target(HEIGHT_TWEEN) == height then
		return
	end
	local duration = animate and Q.Motion.Duration() or 0
	Q.Motion.Tween(HEIGHT_TWEEN, host:GetHeight(), height, duration, function(value)
		-- Combat can start mid-ease; with an item button inside, the frame can't be resized until it ends.
		if Locked() then
			F.pending = true
			return
		end
		host:SetHeight(value)
		PlaceFoot(value)
	end, function()
		-- A fight that began meanwhile keeps the frame, and the list in it, as it is: all of this waits for its end.
		if Locked() then
			F.pending = true
			return
		end
		UpdateScroll()
		Q.Tracker.PlaceItems() -- a minimised list has none
		FinishRoll()
	end)
end

-- `instant`: its rows are at once in their new places (Tracker.lua, T.Update), so its height is too.
function F.Layout(instant)
	if not host or sizing then
		return
	end
	if Locked() then
		F.pending = true
		return
	end
	local db = Q.db
	-- An open search keeps the frame up even when nothing matches, so the box stays reachable; so does a timed quest that isn't on the list,
	-- whose bar stands beside it.
	local empty = not Q.Active() or (questCount == 0 and not F.SearchOpen() and #Q.Tracker.TimedQuests() == 0)
	if empty and db.locked then
		Q.Motion.Finish(HEIGHT_TWEEN)
		Q.Motion.Stop(SCROLL_TWEEN)
		host:Hide()
		return
	end
	local wasShown = host:IsShown()
	host:Show()
	local height
	if not db.locked then
		height = MaxHeight()
	elseif db.minimized then
		height = F.BarHeight(F.BackdropLook())
	elseif db.autoHeight then
		height = math.min(HEADER_HEIGHT + contentHeight + Foot(), MaxHeight())
	else
		height = MaxHeight()
	end
	local top = host:GetTop()
	if top and top - 4 > HEADER_HEIGHT then
		height = math.min(height, top - 4)
	end
	SetHostHeight(db.minimized and db.locked and height or math.max(HEADER_HEIGHT, height), wasShown and db.locked and not instant)
	ShowList(not db.minimized or rolling)
	UpdateScroll()
	F.UpdateReadout()
	F.PaintTitle()
	F.CheckTimers(true)
end

-- folded: the list ends with a zone's heading. instant: as for F.Layout.
function F.SetContent(height, count, folded, instant)
	contentHeight, questCount, endsFolded = height or 0, count or 0, folded or false
	F.Layout(instant)
end

-- With motion, minimising fades the list while the frame rolls up under the header, and the tracker is told only
-- once the roll ends; restoring rolls the frame back down while the list fades in.
function F.SetMinimized(minimized)
	Q.Motion.Stop(SCROLL_TWEEN)
	Q.db.minimized = minimized and true or false
	F.UpdateHeader()
	local duration = Q.Motion.Duration()
	if minimized and duration > 0 and host:IsShown() and Q.db.locked then
		rolling = true
		Q.Motion.Tween(scroll, scroll:GetAlpha(), 0, duration, function(alpha)
			-- A fight that begins meanwhile keeps the list there (SetHostHeight), item buttons and all, so it must be seen.
			FadeList(Locked() and 1 or alpha)
		end)
		F.Layout()
		return
	end
	-- Restored before a roll finished: fade back from wherever the list had got to.
	local fromAlpha = rolling and scroll:GetAlpha() or 0
	rolling = false
	Q.Tracker.MarkChanged()
	F.Layout()
	if not minimized then
		Q.Motion.Tween(scroll, fromAlpha, 1, duration, FadeList)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Menus: Blizzard's own with the gamepad UI off, the add-on's popup with it on (GitHub #57)
------------------------------------------------------------------------------------------------------------------------
-- With the gamepad UI on, Blizzard's menu code run from here leaves the gamepad UI's shared focus and button bindings
-- tainted, so the same entries are drawn in the add-on's own popup. The popup reaches the gamepad UI only through
-- FrameControlsManager:HandlePopupShown and HandlePopupHide, which leave that state clean: the D-pad moves between rows,
-- A chooses one, and B presses the popup's close button. Not shown in combat (the game refuses those calls then);
-- combat closes it.
local POPUP_PAD = 10 -- inside the border
local POPUP_ROW = 20
local ROW_INSET = 6 -- text from the row's edges
local POPUP_MIN, POPUP_MAX = 150, 280 -- width
local POPUP_GAP = 4 -- between the popup and what it opened from
local POPUP_CLOSE = 22 -- the close button, and the room the title leaves for it
local CHECK_SIZE = 16

local popup, popupOwner, popupTold

local function FrameControls()
	return GamepadMode and GamepadMode.FrameControlsManager
end

function F.ClosePopup()
	if popup and popup:IsShown() then
		popup:Hide()
	end
end

-- The calls the menu generators make (OpenHeaderMenu, Tracker.lua's quest menu), recorded as rows: CreateTitle,
-- CreateButton, CreateCheckbox (each element takes SetEnabled) and CreateDivider (ignored). Nothing else: a generator
-- calling more (submenus, radio buttons, SetTooltip) errors with the gamepad UI on.
local function Recorder()
	local rows, titles, root = {}, {}, {}
	local function Element(row)
		return {
			SetEnabled = function(_, enabled)
				row.enabled = enabled and true or false
			end,
		}
	end
	function root:CreateTitle(text)
		titles[#titles + 1] = text
	end
	function root:CreateButton(text, onClick)
		local row = { text = text, onClick = onClick, enabled = true }
		rows[#rows + 1] = row
		return Element(row)
	end
	function root:CreateCheckbox(text, isSelected, setSelected)
		local row = { text = text, isSelected = isSelected, onClick = setSelected, enabled = true }
		rows[#rows + 1] = row
		return Element(row)
	end
	function root:CreateDivider() end
	return root, rows, titles
end

-- Check boxes use the classic drop-down menu's own art: a tick, or an empty box.
local function PaintRow(button)
	local row = button.row
	button:SetEnabled(row.enabled)
	button.text:SetFontObject(row.enabled and GameFontHighlightSmall or GameFontDisableSmall)
	if row.isSelected then
		local checked = row.isSelected() and true or false
		button.check:SetTexCoord(checked and 0 or 0.5, checked and 0.5 or 1, 0, 0.5)
		button.check:Show()
	else
		button.check:Hide()
	end
end

-- A check box row keeps the popup open and repaints, as in Blizzard's menus; any other row closes the popup first, then
-- runs.
local function RowClick(button)
	local row = button.row
	if not (row and row.enabled) then
		return
	end
	if row.isSelected then
		if row.onClick then
			row.onClick()
		end
		-- Unless the click opened something else in the popup.
		if button.row == row then
			PaintRow(button)
		end
		return
	end
	F.ClosePopup()
	if row.onClick then
		row.onClick()
	end
end

local function Row(index)
	local button = popup.rows[index]
	if button then
		return button
	end
	button = CreateFrame("Button", nil, popup)
	button:SetHeight(POPUP_ROW)
	button:RegisterForClicks("LeftButtonUp")
	button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	button.check = button:CreateTexture(nil, "ARTWORK")
	button.check:SetTexture("Interface\\Common\\UI-DropDownRadioChecks")
	button.check:SetSize(CHECK_SIZE, CHECK_SIZE)
	button.check:SetPoint("LEFT", 2, 0)
	button.text = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	button.text:SetJustifyH("LEFT")
	button.text:SetWordWrap(false)
	button:SetScript("OnClick", RowClick)
	popup.rows[index] = button
	return button
end

local function BuildPopup()
	popup = CreateFrame("Frame", "CleanQuestTrackerPopup", UIParent, "TooltipBackdropTemplate")
	-- Above the settings window and the bar preview (DIALOG), as Blizzard's drop-down lists are.
	popup:SetFrameStrata("FULLSCREEN_DIALOG")
	popup:SetClampedToScreen(true)
	popup:EnableMouse(true)
	popup:Hide()
	popup.rows = {}
	popup.title = popup:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	popup.title:SetJustifyH("LEFT")
	popup.title:SetPoint("TOPLEFT", POPUP_PAD, -POPUP_PAD)
	-- The gamepad cursor starts on the popup's first child: made before the close button, the first row is that child
	-- (from the close button, down skips to the third row).
	Row(1)
	-- The gamepad UI's B presses a popup's CloseButton.
	local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
	close:SetSize(POPUP_CLOSE, POPUP_CLOSE)
	close:SetPoint("TOPRIGHT", 1, 1)
	close:SetScript("OnClick", F.ClosePopup)
	popup.CloseButton = close
	popup:SetScript("OnHide", function(self)
		-- Hidden with UIParent (Alt+Z, a cinematic): close it for good, so it doesn't come back unknown to the gamepad UI.
		if self:IsShown() then
			self:Hide()
		end
		self:UnregisterAllEvents()
		self:EnableKeyboard(false)
		popupOwner = nil
		if popupTold then
			popupTold = false
			local manager = FrameControls()
			if manager and manager.HandlePopupHide then
				manager:HandlePopupHide(self)
			end
		end
	end)
	-- A click anywhere else closes it, as Blizzard's menus do; so does combat.
	popup:SetScript("OnEvent", function(self, event)
		if event ~= "GLOBAL_MOUSE_DOWN" or not self:IsMouseOver() then
			F.ClosePopup()
		end
	end)
	-- Esc closes it; every other key goes on to the game (ShowPopup turns that on).
	popup:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			if not InCombatLockdown() then
				self:SetPropagateKeyboardInput(false)
			end
			F.ClosePopup()
		end
	end)
	-- The quest it was opened on can leave the list (turned in, untracked, its zone folded).
	popup:SetScript("OnUpdate", function()
		if popupOwner and not popupOwner:IsVisible() then
			F.ClosePopup()
		end
	end)
end

-- Beside what it was opened from, on the side with more room.
local function AnchorPopup(owner)
	popup:ClearAllPoints()
	local x, mid = owner:GetCenter(), UIParent:GetCenter()
	if x and mid and x * owner:GetEffectiveScale() < mid * UIParent:GetEffectiveScale() then
		popup:SetPoint("TOPLEFT", owner, "TOPRIGHT", POPUP_GAP, 0)
	else
		popup:SetPoint("TOPRIGHT", owner, "TOPLEFT", -POPUP_GAP, 0)
	end
end

local function ShowPopup(owner, titles, rows)
	if InCombatLockdown() then
		return false
	end
	if not popup then
		BuildPopup()
	end
	-- One already open (another quest's) is handed back to the gamepad UI first.
	F.ClosePopup()
	local width = POPUP_MIN
	for index, row in ipairs(rows) do
		local button = Row(index)
		button.row = row
		local room = row.isSelected and (CHECK_SIZE + ROW_INSET) or ROW_INSET
		button.text:ClearAllPoints()
		button.text:SetPoint("LEFT", room, 0)
		button.text:SetPoint("RIGHT", -ROW_INSET, 0)
		button.text:SetText(row.text or "")
		width = math.max(width, (button.text:GetUnboundedStringWidth() or 0) + room + ROW_INSET + POPUP_PAD)
		PaintRow(button)
	end
	local title = table.concat(titles, "\n")
	popup.title:SetText(title)
	local titleWidth = (popup.title:GetUnboundedStringWidth() or 0) + POPUP_PAD * 2 + POPUP_CLOSE
	width = math.min(math.ceil(math.max(width, titleWidth)), POPUP_MAX)
	-- A long title (a quest name, a confirmation) wraps inside the popup.
	popup.title:SetWidth(width - POPUP_PAD * 2 - POPUP_CLOSE)
	local y = POPUP_PAD
	if title ~= "" then
		y = y + (popup.title:GetStringHeight() or 0) + 6
	end
	-- With no title (a quest name not loaded yet), the first row still clears the close button.
	y = math.max(y, POPUP_CLOSE)
	for index, button in ipairs(popup.rows) do
		if index <= #rows then
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", POPUP_PAD / 2, -y)
			button:SetPoint("TOPRIGHT", -POPUP_PAD / 2, -y)
			button:Show()
			y = y + POPUP_ROW
		else
			button.row = nil
			button:Hide()
		end
	end
	popup:SetSize(width, y + POPUP_PAD)
	AnchorPopup(owner)
	popupOwner = owner
	popup.current = rows
	popup:Show()
	pcall(popup.RegisterEvent, popup, "GLOBAL_MOUSE_DOWN")
	popup:RegisterEvent("PLAYER_REGEN_DISABLED")
	popup:EnableKeyboard(true)
	popup:SetPropagateKeyboardInput(true)
	local manager = FrameControls()
	if manager and manager.HandlePopupShown then
		manager:HandlePopupShown(popup)
		popupTold = true
	end
	return true
end

-- Opens a right-click menu that generator(owner, root) fills with MenuUtil's calls (the ones Recorder lists). Drawn as
-- the add-on's popup, it returns the rows and titles it recorded (the offline tests read them), else the game's menu.
function F.OpenMenu(owner, generator)
	if Q.GamepadUI() then
		local root, rows, titles = Recorder()
		generator(owner, root)
		ShowPopup(owner, titles, rows)
		return rows, titles
	end
	if MenuUtil and MenuUtil.CreateContextMenu then
		return MenuUtil.CreateContextMenu(owner, generator)
	end
end

-- A question in the same popup, for the gamepad UI only (Blizzard's dialogs taint it the same way as its menus). Cancel
-- comes first, so the gamepad cursor starts on it and a stray A press changes nothing. Returns a handle for
-- F.PopupShowing, or nil when it couldn't open (combat).
function F.Confirm(owner, text, acceptLabel, onAccept)
	local rows = {
		{ text = Q.Text("CANCEL", "Cancel"), enabled = true },
		{ text = acceptLabel, onClick = onAccept, enabled = true },
	}
	return ShowPopup(owner, { text }, rows) and rows or nil
end

-- Whether the popup still shows what F.Confirm returned the handle for.
function F.PopupShowing(handle)
	return handle ~= nil and popup ~= nil and popup:IsShown() and popup.current == handle
end

------------------------------------------------------------------------------------------------------------------------
-- Header
------------------------------------------------------------------------------------------------------------------------
-- Click guards: a click-eating band under each group of header icons that takes a near miss and does nothing, so a
-- click a pixel off an icon can't fold the tracker. The left one runs from the bar's edge to just past the last left
-- icon (zone tools or search); the right one from just before the first right icon to the minimise button, which still
-- folds the tracker as before.
local function PlaceGuards()
	local left, right = header.guardLeft, header.guardRight
	if not left then
		return
	end
	local last
	for _, button in ipairs({ header.focus, header.expand, header.find }) do
		if button and button:IsShown() then
			last = button
		end
	end
	left:ClearAllPoints()
	left:SetShown(last ~= nil)
	if last then
		left:SetPoint("LEFT")
		left:SetPoint("RIGHT", last, "RIGHT", GUARD_MARGIN, 0)
	end
	local first = header.target:IsShown() and header.target or header.cog
	right:ClearAllPoints()
	right:SetPoint("LEFT", first, "LEFT", -GUARD_MARGIN, 0)
	right:SetPoint("RIGHT", header.minimize, "LEFT")
end

-- The icons on them: a set of the player's choice (titleIcons), which every module has in its own colours. Each is a picture made by
-- tools/title_icons.py, with the signs of SIGNS side by side, at rest and under them lit: under the mouse, or on. As both are in one
-- file, the mouse never waits for a picture.
F.TITLE_ICONS = {
	{ key = "polished", name = "Polished", file = "TitlePolished" },
	{ key = "soft", name = "Soft", file = "TitleSoft" },
	{ key = "run", name = "Running colours", file = "TitleRun" },
}
F.TITLE_ART_SIZE = ART_SIZE
local TITLE_COLORS = { adventurer = "Adventurer", thunder = "Thunder", darnassus = "Darnassus" } -- the plain tracker's, framed or not: Original
local SIGNS = { pin = 0, expand = 1, collapse = 2, search = 3, focus = 4, cog = 5, lock = 6, unlock = 7, minus = 8, plus = 9 }
local SHEET = { width = 1024, height = 256, cell = 80, left = 12, top = 12, across = 100, down = 128 }

-- The set in use. One this version doesn't know gives way to the first.
function F.TitleIcons()
	local key = Q.Get("titleIcons")
	for _, set in ipairs(F.TITLE_ICONS) do
		if set.key == key then
			return set
		end
	end
	return F.TITLE_ICONS[1]
end

-- Puts `sign` on `texture`, in the look in use. Also for the tracker in the settings window.
function F.DrawTitleIcon(texture, sign, lit)
	local left, top = SHEET.left + SIGNS[sign] * SHEET.across, SHEET.top + (lit and SHEET.down or 0)
	texture:SetTexture(MEDIA .. F.TitleIcons().file .. (TITLE_COLORS[Q.ThemeKey()] or "Original"))
	texture:SetTexCoord(left / SHEET.width, (left + SHEET.cell) / SHEET.width, top / SHEET.height, (top + SHEET.cell) / SHEET.height)
end

-- A button's `sign`, lit while the mouse is on it or what it turns on is `on`.
local DrawSign = Q.InDrawnLook(function(button)
	F.DrawTitleIcon(button.icon, button.sign, button.over or button.on)
end)

local function SetSign(button, sign, on)
	button.sign, button.on = sign, on or false
	DrawSign(button)
end

-- Gives a button its picture, which answers the mouse: lit under it, and a little lower while it is pressed.
local function DressButton(button, sign)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(ART_SIZE, ART_SIZE)
	icon:SetPoint("CENTER")
	button.icon = icon
	SetSign(button, sign)
	local function Answer(over)
		return function()
			if button.over ~= over then
				button.over = over
				DrawSign(button)
			end
			icon:SetPoint("CENTER", 0, 0)
		end
	end
	button:HookScript("OnEnter", Answer(true))
	button:HookScript("OnLeave", Answer(false))
	button:HookScript("OnHide", Answer(false))
	button:HookScript("OnMouseDown", function(_, which)
		icon:SetPoint("CENTER", 0, which == "LeftButton" and -1 or 0) -- the others do nothing
	end)
	button:HookScript("OnMouseUp", function()
		icon:SetPoint("CENTER", 0, 0)
	end)
end
F._internal = { DressButton = DressButton, SetSign = SetSign } -- for the offline tests

-- Header icons appear on hover. One that shows an active state (unlocked, zone focus, focus mode) stays visible while active. They all make
-- way for a search box that takes the whole bar (FrameSearch.lua), and are gone once they have faded: a controller goes by what is shown.
local onBar -- runs while they are up for the mouse
local function ShowControls(show)
	local covered = F.SearchCovers()
	for _, button in ipairs(controls) do
		local available = not button.available or button.available()
		local visible = available and not covered and (show or Q.db.alwaysShowIcons or (button.keepVisible and button.keepVisible()))
		button:SetShown(available and not (covered and button:GetAlpha() <= 0))
		local alpha = visible and 1 or 0
		if Q.Motion.Target(button) ~= alpha then
			Q.Motion.Tween(button, button:GetAlpha(), alpha, available and Q.Motion.Duration() * 0.8 or 0, function(value)
				button:SetAlpha(value)
			end, function()
				if F.SearchCovers() then
					button:Hide()
				end
			end)
		end
		button:EnableMouse(visible and true or false)
	end
	PlaceGuards()
	F.TitleHover(show)
	onBar:SetShown(show and header:IsMouseOver() and true or false)
end

local function HeaderLeave()
	if not header:IsMouseOver() then
		ShowControls(false)
	end
end

local function HeaderButton(sign, tooltip, onClick)
	local button = CreateFrame("Button", nil, header)
	button:SetSize(ICON_SIZE, ICON_SIZE)
	-- Clickable across the bar's full height and halfway into the gap on each side, so neighbouring icons meet and a
	-- click just off one still uses it. Above the click guards, which catch what's left.
	button:SetHitRectInsets(-ICON_GAP / 2, -ICON_GAP / 2, -(HEADER_HEIGHT - ICON_SIZE) / 2, -(HEADER_HEIGHT - ICON_SIZE) / 2)
	button:SetFrameLevel(header:GetFrameLevel() + 2)
	button:SetScript("OnEnter", function(self)
		ShowControls(true)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(tooltip())
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function()
		GameTooltip:Hide()
		HeaderLeave()
	end)
	button:SetScript("OnClick", onClick)
	DressButton(button, sign)
	controls[#controls + 1] = button
	return button
end

-- Also for the search (FrameSearch.lua).
F.HeaderButton = HeaderButton

function F.ShowControls(show)
	ShowControls(show)
end

-- Right-click the Quests bar: Show untracked quests (also in the settings), the lock, and the settings window.
local function OpenHeaderMenu(owner)
	F.OpenMenu(owner, function(_, root)
		root:CreateTitle("Clean Quest Tracker")
		root:CreateCheckbox("Show untracked quests", function()
			return Q.db.showUntracked
		end, function()
			Q.Tracker.SetShowUntracked(not Q.db.showUntracked)
		end)
		root:CreateCheckbox(Q.Text("LOCK_FRAME", "Lock position and size"), function()
			return Q.db.locked
		end, function()
			Q.SetLocked(not Q.db.locked)
		end)
		root:CreateButton(Q.Text("SETTINGS", "Settings"), function()
			Q.Options.Toggle()
		end)
	end)
end

F.OpenHeaderMenu = OpenHeaderMenu

local function CreateHeader()
	header = CreateFrame("Button", nil, host)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER_HEIGHT)
	header:SetFrameLevel(host:GetFrameLevel() + 3) -- over a theme's bands (FrameTheme.lua) and the list
	header:RegisterForClicks("LeftButtonUp", "RightButtonUp")

	local title = header:CreateFontString(nil, "ARTWORK", TITLE_FONT)
	title:SetText(Q.Text("TRACKER_HEADER_QUESTS", Q.Text("QUESTS_LABEL", "Quests")))
	title:SetTextColor(GOLD.r, GOLD.g, GOLD.b)
	title:SetWordWrap(false)
	header.title = title

	local minimize = CreateFrame("Button", nil, header)
	minimize:SetSize(16, 16)
	minimize:SetPoint("RIGHT", -2, 0)
	DressButton(minimize, "minus")
	minimize:SetScript("OnClick", function()
		F.SetMinimized(not Q.db.minimized)
	end)
	header.minimize = minimize

	local function LockTip()
		return Q.db.locked and Q.Text("UNLOCK_FRAME", "Unlock to move and resize")
			or Q.Text("LOCK_FRAME", "Lock position and size")
	end
	local lock = HeaderButton("lock", LockTip, function()
		Q.SetLocked(not Q.db.locked)
		GameTooltip:SetText(LockTip())
	end)
	lock:SetPoint("RIGHT", minimize, "LEFT", -ICON_GAP, 0)
	lock.keepVisible = function()
		return Q.db and not Q.db.locked
	end
	header.lock = lock

	-- Left side: zone tools, only when quests are grouped by zone.
	local function Grouped()
		return Q.db and Q.db.grouping
	end
	local focus = HeaderButton("pin", function()
		if Q.db.focusZone then
			return "Show all zones again"
		end
		return "Collapse every zone except the one you're in"
	end, function(self)
		local on = Q.Tracker.ToggleFocus()
		F.UpdateHeader()
		GameTooltip:SetText(on and "Show all zones again" or "Collapse every zone except the one you're in")
		if on and not Q.Tracker.CurrentZone() then
			GameTooltip:AddLine("None of your tracked quests are in this zone yet.", 1, 1, 1, true)
			GameTooltip:Show()
		end
	end)
	focus:SetPoint("LEFT", 6, 0)
	focus.available = Grouped
	focus.keepVisible = function()
		return Q.db and Q.db.focusZone
	end
	header.focus = focus

	local function ExpandTip()
		return Q.Tracker.AllExpanded() and "Collapse all zones" or "Expand all zones"
	end
	local expand = HeaderButton("expand", ExpandTip, function()
		Q.Tracker.ToggleAll()
		F.UpdateHeader()
	end)
	header.expand = expand
	expand:SetPoint("LEFT", focus, "RIGHT", ICON_GAP, 0)
	expand.available = Grouped

	-- The magnifying glass and its box, right of the arrows (FrameSearch.lua).
	F.CreateSearch(header)

	local cog = HeaderButton("cog", function()
		local settings = Q.Text("SETTINGS")
		return settings and ("Clean Quest Tracker · " .. settings) or "Clean Quest Tracker settings"
	end, function()
		Q.Options.Toggle()
	end)
	cog:SetPoint("RIGHT", lock, "LEFT", -ICON_GAP, 0)
	header.cog = cog

	-- Focus mode button: shown only while the Focus mode button is on in the settings; stays visible and bright while focus
	-- mode is lit.
	local function FocusTip()
		if Q.Tracker.FocusModeOn() then
			return "Focus mode on: click to show every quest's objectives"
		end
		return "Focus mode: fold every quest but the one you focus"
	end
	local target = HeaderButton("focus", FocusTip, function()
		Q.Tracker.ToggleFocusMode()
		F.UpdateHeader()
		GameTooltip:SetText(FocusTip())
	end)
	target:SetPoint("RIGHT", cog, "LEFT", -ICON_GAP, 0)
	target.available = function()
		return Q.db and Q.db.superFocus
	end
	target.keepVisible = function()
		return Q.Tracker.FocusModeOn()
	end
	header.target = target

	-- What lies over the bar (the minimize button, a menu) has the mouse, and leaving from there the bar isn't told: while its icons are up
	-- it looks for itself, or they would stay, and the number of quests that makes way for them would be gone.
	onBar = CreateFrame("Frame", nil, header)
	onBar:Hide()
	onBar:SetScript("OnUpdate", HeaderLeave)
	header:SetScript("OnEnter", function()
		ShowControls(true)
	end)
	header:SetScript("OnLeave", HeaderLeave)
	-- Left-click folds the list; right-click opens a small menu with the quick switches.
	header:SetScript("OnClick", function(self, mouseButton)
		if mouseButton == "RightButton" then
			OpenHeaderMenu(self)
			return
		end
		F.SetMinimized(not Q.db.minimized)
	end)
	for _, side in ipairs({ "guardLeft", "guardRight" }) do
		local guard = CreateFrame("Frame", nil, header)
		guard:SetHeight(HEADER_HEIGHT)
		guard:SetFrameLevel(header:GetFrameLevel() + 1)
		guard:EnableMouse(true)
		guard:SetScript("OnEnter", function()
			ShowControls(true)
		end)
		guard:SetScript("OnLeave", HeaderLeave)
		header[side] = guard
	end
	F.CreateTitlePlate(header)
	ShowControls(false)
end

-- Settings highlight for the parts of the frame itself: the focus mode button, the title or the search box. Other keys clear
-- it. (The settings for the whole frame, its size, theme, background and border, shade nothing: they change the whole frame, which is plain
-- to see.)
local highlight
local highlightAlpha = 1
function F.SetHighlight(key)
	if not host then
		return
	end
	if not highlight then
		highlight = CreateFrame("Frame", nil, host)
		highlight:SetAlpha(highlightAlpha)
		highlight:SetAllPoints()
		highlight:SetFrameLevel(host:GetFrameLevel() + 60)
		highlight.fill = highlight:CreateTexture(nil, "OVERLAY")
		highlight.fill:SetColorTexture(1, 0.82, 0, 0.3)
	end
	highlight.fill:ClearAllPoints()
	if key == "target" then
		if header.target:IsShown() then
			highlight.fill:SetPoint("TOPLEFT", header.target, "TOPLEFT", -3, 3)
			highlight.fill:SetPoint("BOTTOMRIGHT", header.target, "BOTTOMRIGHT", 3, -3)
			highlight.fill:Show()
		else
			highlight.fill:Hide()
		end
	elseif key == "search" or key == "title" then
		local region = key == "title" and header.title or F.SearchRegion()
		highlight.fill:SetPoint("TOPLEFT", region, "TOPLEFT", -3, 3)
		highlight.fill:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 3, -3)
		highlight.fill:Show()
	else
		highlight.fill:Hide()
	end
end

function F.FadeHighlight(alpha)
	highlightAlpha = alpha
	if highlight then
		highlight:SetAlpha(alpha)
	end
end

-- The expand button shows arrows pointing out (expand all) or, when every zone is open, in (collapse all). Called after
-- each layout, since folding a single zone can change which one applies.
function F.UpdateZoneTools()
	if not header then
		return
	end
	local expand = header.expand
	SetSign(expand, Q.Tracker.AllExpanded() and "collapse" or "expand")
	if GameTooltip:IsOwned(expand) then
		GameTooltip:SetText(Q.Tracker.AllExpanded() and "Collapse all zones" or "Expand all zones")
	end
end

-- The Quests title in its colour and text edge. Also after each layout: on the plain tracker the title follows the text size Edit Mode
-- gives the game's tracker by itself, but another text edge cuts that link, so there it catches up here.
function F.PaintTitle()
	local title, color = header.title, Q.Color("colorHead")
	local alpha = title:GetAlpha() -- 0 while the search box is open
	Q.PaintEdge(title, TITLE_FONT, "titleEdge")
	title:SetJustifyH("CENTER")
	title:SetTextColor(color.r, color.g, color.b)
	title:SetAlpha(alpha)
end

-- Paints the frame's own pieces for the theme that is on, or back as they were made: the Quests bar, the scrollbar and
-- the unlock controls. The buttons get their icons from F.UpdateHeader after this.
local function PaintLook()
	local edge = Tone("icon", EDGE)
	F.PaintTitle()
	F.PaintTitlePlate()
	scrollbar:Paint()
	strip.line:SetColorTexture(edge.r, edge.g, edge.b, 0.8)
	local label = Tone("fold", strip.labelColor)
	strip.label:SetTextColor(label.r, label.g, label.b)
	for _, texture in ipairs(unlockEdges) do
		texture:SetColorTexture(edge.r, edge.g, edge.b, 0.7)
	end
	F.PaintSearch()
end

F.UpdateHeader = Q.InDrawnLook(function()
	local db = Q.db
	local title = header.title
	-- Always centred, clear of the icons on both sides.
	local style = F.TitleStyle()
	title:ClearAllPoints()
	title:SetPoint("LEFT", 50 + (style and F.ExtraRight() or 0), 0)
	title:SetPoint("RIGHT", -50 - F.ExtraRight(), 0)
	SetSign(header.focus, "pin", db.focusZone)
	SetSign(header.target, "focus", Q.Tracker.FocusModeOn())
	SetSign(header.lock, db.locked and "lock" or "unlock", not db.locked) -- unlocked it is lit, and kept on screen
	SetSign(header.minimize, db.minimized and "plus" or "minus")
	SetSign(header.cog, "cog")
	SetSign(header.find, "search")
	F.UpdateZoneTools()
	F.PlaceSearch()
	ShowControls(header:IsMouseOver())
	F.TitleScrolled(scroll and scroll:GetVerticalScroll() or 0)
end)

------------------------------------------------------------------------------------------------------------------------
-- Unlocked mode: move strip, resize grip, outline. With Background or Border on, the strip floats just above the panel,
-- as wide as it with the border's line, its corners rounded like the panel's (up to STRIP_RADIUS; square for a square
-- panel), and the grip is bronze ridges following the panel's corner arc, inside it; the outline is left out (the panel
-- already shows the frame's size). Without either, the strip sits
-- just above the frame, square, with the outline round the frame and the chat window's grip.
------------------------------------------------------------------------------------------------------------------------
local STRIP_HEIGHT = 24
local STRIP_FLOAT = 4 -- the gap between the floating strip and the panel's (or border's) outer edge
local STRIP_RADIUS = 6 -- the floating strip's corners, at most
local STRIP_FILL = { 0.11, 0.08, 0.035, 0.92 } -- a theme: its strip colour, as opaque
local STRIP_EDGE_ALPHA = 0.55
local RIDGES = { 0.65, 0.45 } -- each ridge's radius, as a share of the panel's corner radius
local RIDGE_MIN = 4 -- a ridge smaller than this (in units) is left out: too small to draw cleanly
local GRIP_HIT = 16 -- the grip's click area, at least, either way
local RIDGE_ALPHA, RIDGE_HOVER = 0.85, 1
local function StopGestures()
	if moving or sizing then
		host:StopMovingOrSizing()
		local wasSizing = sizing
		moving, sizing = false, false
		Q.Options.Dragging(false)
		if wasSizing then
			Q.db.width = math.floor(host:GetWidth() + 0.5)
			Q.db.maxHeight = math.floor(host:GetHeight() + 0.5)
			Q.Options.Refresh() -- the sliders for them
		end
		if host.SetUserPlaced then
			host:SetUserPlaced(false)
		end
		F.SavePosition()
		F.Layout()
		Q.Tracker.MarkDirty(true)
	end
end

function F.UpdateReadout()
	if strip and strip:IsShown() then
		strip.size:SetFormattedText("%d x %d", math.floor(host:GetWidth() + 0.5), math.floor(host:GetHeight() + 0.5))
	end
end

local function CreateUnlockControls()
	strip = CreateFrame("Button", nil, host)
	strip:SetHeight(STRIP_HEIGHT)
	strip:SetFrameLevel(host:GetFrameLevel() + 20)
	-- Square, for an unframed tracker: a fill with a line along its bottom.
	local fill = strip:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints()
	local line = strip:CreateTexture(nil, "BORDER")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetHeight(1)
	strip.flat, strip.line = fill, line
	-- Rounded, floating above a framed tracker (FrameBorder.lua).
	strip.box = F.RoundedBox(strip)
	local label = strip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("LEFT", 8, 0)
	label:SetText("Clean Quest Tracker: drag to move")
	local r, g, b = label:GetTextColor()
	strip.label, strip.labelColor = label, { r = r, g = g, b = b }
	local size = strip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	size:SetPoint("RIGHT", -8, 0)
	strip.size = size
	strip:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	strip.highlight = strip:GetHighlightTexture()
	strip:SetScript("OnMouseDown", function(_, mouseButton)
		if mouseButton == "LeftButton" and not InCombatLockdown() then
			moving = true
			host:StartMoving()
			Q.Options.Dragging(true)
		end
	end)
	strip:SetScript("OnMouseUp", StopGestures)
	strip:SetScript("OnHide", StopGestures)

	grip = CreateFrame("Button", nil, host)
	grip:SetSize(16, 16)
	grip:SetFrameLevel(host:GetFrameLevel() + 20)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	-- The ridges for a framed tracker: quarter rings round the panel's corner (placed by F.PlaceGrip).
	grip.ridges = {}
	for index = 1, #RIDGES do
		grip.ridges[index] = grip:CreateTexture(nil, "ARTWORK")
	end
	grip:SetScript("OnEnter", function(self)
		for _, ridge in ipairs(self.ridges) do
			ridge:SetAlpha(RIDGE_HOVER)
		end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Drag to set the width and maximum height")
		GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", function(self)
		for _, ridge in ipairs(self.ridges) do
			ridge:SetAlpha(RIDGE_ALPHA)
		end
		GameTooltip:Hide()
	end)
	grip:SetScript("OnMouseDown", function(self, mouseButton)
		if mouseButton == "LeftButton" and not InCombatLockdown() then
			GameTooltip:Hide()
			sizing = true
			host:SetHeight(MaxHeight())
			host:StartSizing(self.corner)
			Q.Options.Dragging(true)
		end
	end)
	grip:SetScript("OnMouseUp", StopGestures)

	for index = 1, 4 do
		unlockEdges[index] = host:CreateTexture(nil, "OVERLAY")
	end
	unlockEdges[1]:SetPoint("TOPLEFT", -2, 2)
	unlockEdges[1]:SetPoint("TOPRIGHT", 2, 2)
	unlockEdges[1]:SetHeight(1)
	unlockEdges[2]:SetPoint("BOTTOMLEFT", -2, -2)
	unlockEdges[2]:SetPoint("BOTTOMRIGHT", 2, -2)
	unlockEdges[2]:SetHeight(1)
	unlockEdges[3]:SetPoint("TOPLEFT", -2, 2)
	unlockEdges[3]:SetPoint("BOTTOMLEFT", -2, -2)
	unlockEdges[3]:SetWidth(1)
	unlockEdges[4]:SetPoint("TOPRIGHT", 2, 2)
	unlockEdges[4]:SetPoint("BOTTOMRIGHT", 2, -2)
	unlockEdges[4]:SetWidth(1)
end

-- The grip sits on the corner away from the anchored side, so resizing grows the frame away from the screen edge.
function F.PlaceGrip()
	if not grip then
		return
	end
	local right = (Q.db.point or ""):find("RIGHT") ~= nil
	grip.corner = right and "BOTTOMLEFT" or "BOTTOMRIGHT"
	grip:ClearAllPoints()
	local framed = F.Framed()
	if framed then
		-- Ridges: quarter rings round the centre of the panel's corner arc, inside it (square corners: round the point
		-- 10 units in, as for the default corners). The button covers them, in the panel's corner.
		local _, radius, pad = F.BackdropReach()
		local arc = radius > 0 and radius or 10
		local centre = arc - pad -- the arc's centre, in from the frame's corner each way (negative: outside it)
		local side = right and -1 or 1 -- outward, across: the grip is on the left when the frame is anchored right
		grip:SetSize(math.max(arc, GRIP_HIT), math.max(arc, GRIP_HIT))
		grip:SetPoint(grip.corner, host, grip.corner, side * (pad - 1), -(pad - 1))
		for index, ridge in ipairs(grip.ridges) do
			local size = arc * RIDGES[index]
			F.SetRingTexture(ridge, right and 3 or 4, (size - 1) / size)
			local edge = Tone("icon", EDGE)
			ridge:SetVertexColor(edge.r, edge.g, edge.b)
			-- Placed again after a resize, with the mouse still on the grip.
			ridge:SetAlpha(grip:IsMouseOver() and RIDGE_HOVER or RIDGE_ALPHA)
			ridge:SetSize(size, size)
			ridge:ClearAllPoints()
			-- A ring's centre is its texture's inner corner: top-right for the bottom-left ring.
			ridge:SetPoint(right and "TOPRIGHT" or "TOPLEFT", host, grip.corner, -side * centre, centre)
			ridge:SetShown(size >= RIDGE_MIN)
		end
	else
		grip:SetSize(16, 16)
		grip:SetPoint(grip.corner, host, grip.corner, right and -2 or 2, -2)
		for _, ridge in ipairs(grip.ridges) do
			ridge:Hide()
		end
	end
	-- The chat window's grip, mirrored for the left corner; see-through while the ridges show.
	local coords = right and { 1, 0, 0, 1 } or { 0, 1, 0, 1 }
	for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }) do
		local tex = grip[getter](grip)
		if tex then
			tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
			tex:SetAlpha(framed and 0 or 1)
		end
	end
end

-- Places the strip and shows the outline for the frame as it is now (framed or not); F.Apply calls it.
local function PlaceUnlocked(unlocked)
	local framed = F.Framed()
	local reach, radius = F.BackdropReach()
	local edge, fill = Tone("icon", EDGE), STRIP_FILL
	if Q.HasThemeColor("strip") then
		local color = Q.Color("strip")
		fill = { color.r, color.g, color.b, STRIP_FILL[4] }
	end
	strip.flat:SetColorTexture(fill[1], fill[2], fill[3], fill[4])
	strip:ClearAllPoints()
	strip.box:SetShown(framed) -- before Paint, which hides the corners of a square box
	if framed then
		local lift = reach - F.BackdropLook().drop + STRIP_FLOAT
		strip:SetPoint("BOTTOMLEFT", host, "TOPLEFT", -reach, lift)
		strip:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", reach, lift)
		strip.box:Paint(math.min(STRIP_RADIUS, radius), fill, { edge.r, edge.g, edge.b, STRIP_EDGE_ALPHA })
		strip.highlight:ClearAllPoints()
		strip.highlight:SetPoint("TOPLEFT", 2, -2)
		strip.highlight:SetPoint("BOTTOMRIGHT", -2, 2)
	else
		strip:SetPoint("BOTTOMLEFT", host, "TOPLEFT", -4, 6)
		strip:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", 4, 6)
		strip.highlight:SetAllPoints()
	end
	strip.flat:SetShown(not framed)
	strip.line:SetShown(not framed)
	strip:SetShown(unlocked)
	grip:SetShown(unlocked)
	for _, edge in ipairs(unlockEdges) do
		edge:SetShown(unlocked and not framed)
	end
	F.PlaceGrip()
end

-- Lets the list be seen `past` units further to the left, where its view would cut off the light round a focused icon. The list itself stays
-- where it is. `apart`: how much of that the mouse isn't on the list in.
function F.PlaceList(past, apart)
	apart = apart or 0
	if not scroll or math.abs(past - reach) < 0.01 and apart == beside then
		return
	end
	if Locked() then
		F.pending = true
		return
	end
	reach, beside = past, apart
	PlaceView()
end

------------------------------------------------------------------------------------------------------------------------
-- Build and apply
------------------------------------------------------------------------------------------------------------------------
function F.Create()
	host = CreateFrame("Frame", "CleanQuestTrackerFrame", UIParent)
	host:SetFrameStrata("LOW")
	host:SetClampedToScreen(true)
	host:SetMovable(true)
	host:SetResizable(true)
	host:SetResizeBounds(MinWidth(), MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
	if host.SetDontSavePosition then
		host:SetDontSavePosition(true)
	end
	host:SetSize(Width(), HEADER_HEIGHT)
	F.host = host

	-- The dark panel, its corners and padding, and the border (FrameBorder.lua).
	F.CreateBackdrop(host)

	CreateHeader()

	view = CreateFrame("Frame", nil, host)
	view:SetPoint("TOPLEFT", 0, -HEADER_HEIGHT)
	view:SetPoint("BOTTOMRIGHT", -SCROLLBAR_WIDTH, 0) -- it ends at the scrollbar; the list itself stops the gap before it
	scroll = CreateFrame("ScrollFrame", nil, host)
	scroll:SetAllPoints(view)
	scroll:SetClipsChildren(true)
	scroll:SetFrameLevel(host:GetFrameLevel() + 2) -- over a theme's bands
	wheel = CreateFrame("Frame", nil, host)
	wheel:SetAllPoints(view)
	wheel:SetScript("OnMouseWheel", function(_, delta)
		F.Scroll(delta)
	end)
	sheet = CreateFrame("Frame", nil, scroll)
	content = CreateFrame("Frame", nil, sheet)
	content:SetPoint("TOPLEFT")
	content:SetSize(Width() - SCROLLBAR_WIDTH - F.LIST_GAP, 1)
	sheet:SetSize(content:GetSize())
	scroll:SetScrollChild(sheet)
	-- Quests only flow again at a new width. The height changes on every frame while the list grows or shrinks, and then
	-- only the scroll bar has to follow.
	local listWidth
	scroll:SetScript("OnSizeChanged", function(_, width)
		if sizing then
			PlaceView() -- no row under the list as the grip makes it shorter
		end
		width = width and width - reach
		if width and width > F.LIST_GAP and (not listWidth or math.abs(width - listWidth) > 0.01) then
			listWidth = width
			content:SetWidth(width - F.LIST_GAP)
			Q.Tracker.MarkDirty(true)
		elseif sizing then
			Q.Debounce("snapChips", 0.05, Q.Tracker.SnapChips) -- the rest follows once the grip is let go
		elseif slider and not Locked() then
			UpdateScroll()
		end
	end)
	F.content = content

	slider = CreateFrame("Slider", nil, host)
	slider:SetFrameLevel(host:GetFrameLevel() + 3)
	slider:SetOrientation("VERTICAL")
	slider:SetWidth(SCROLLBAR_WIDTH)
	slider:SetPoint("TOPRIGHT", 0, -HEADER_HEIGHT - 4)
	slider:SetPoint("BOTTOMRIGHT", 0, 4)
	slider:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
	scrollbar = F.NewScrollbar(slider)
	scrollbar.thumb = slider:GetThumbTexture() -- only to take hold of: what is seen is drawn over it
	scrollbar.thumb:SetVertexColor(1, 1, 1, 0)
	for script, hot in pairs({ OnEnter = 1, OnLeave = 0, OnMouseDown = 2 }) do
		slider:SetScript(script, function()
			scrollbar:Heat(hot)
		end)
	end
	slider:SetScript("OnMouseUp", function()
		scrollbar:Heat(slider:IsMouseOver() and 1 or 0, true)
	end)
	slider:SetMinMaxValues(0, 0)
	slider:SetValue(0)
	slider:SetScript("OnValueChanged", function(_, value)
		if not syncing then
			-- Dragging the bar wins over a glide; so does a shorter list clamping the bar.
			Q.Motion.Stop(SCROLL_TWEEN)
			ScrollTo(value)
		end
	end)
	slider:EnableMouseWheel(true)
	slider:SetScript("OnMouseWheel", function(_, delta)
		F.Scroll(delta)
	end)
	slider:Hide()

	CreateUnlockControls()
	F.CreateTheme(host, header, scroll, HEADER_HEIGHT)
	F.CreateLineMaps(host, scroll, view)
	-- For the controller set-up (FrameGamepad.lua), which says which of these the gamepad cursor can reach.
	F.parts = { header = header, strip = strip, grip = grip }
	host:SetScript("OnSizeChanged", function()
		F.UpdateReadout()
		F.LayoutBackdrop()
	end)

	local combat = CreateFrame("Frame")
	combat:RegisterEvent("PLAYER_REGEN_DISABLED")
	combat:SetScript("OnEvent", function()
		StopGestures()
		Q.Tracker.OnCombatStarting()
		-- The frame can't be resized in the fight either: half way it would cut the list short, or leave it half minimised.
		Q.Motion.Finish(scroll)
		Q.Motion.Finish(HEIGHT_TWEEN)
		Q.Motion.Finish(SCROLL_TWEEN) -- nor can the list be scrolled on
		Q.Tracker.KeepSeenItems() -- by what is in view now that all of it stands still
	end)

	if Q.db.legacyPosition then
		ConvertLegacyPosition()
	end
	host:Hide()
end

-- Where a visitor can stand on the tracker (Messenger.lua), in the screen's units: near the end of its top edge, at the left one with `left`. Where there is
-- no edge, at the same end of the list's first row, or else on the word Quests. Then the tracker's own left and right side, and whether it has an edge.
-- nil while it isn't on screen.
local PERCH_IN = 53 -- from the end of the edge
local LAST = 12 -- from the end of a name to the middle of its last letters
local CAPITAL = 0.35 -- from the middle of a word to the top of its letters, for a size of 1

-- On the first row, as it is with the list not scrolled and none of it on its way to a new place (TrackerMotion.lua): the visitor stays where it is while the
-- list goes by. On the letters of its name at the left; at the right on the line under a zone's, or on the end of the name where there is none.
local function RowPerch(left, from, to)
	local module = Q.Tracker.module
	local row = module and not Q.db.minimized and module:IsVisible() and module.firstBlock
	local name = row and row:IsVisible() and row.HeaderText
	local start, high, begin = view:GetTop(), content:GetTop(), name and name:GetLeft()
	local first, at = module and module.ContentsFrame and module.ContentsFrame:GetTop(), row and row:GetTop()
	if not (start and high and begin and first and at and name:GetTop()) then
		return nil
	end
	local scale = row:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local gone = (high - start) * host:GetEffectiveScale() / UIParent:GetEffectiveScale() + (at - first - (row.qcAnchorY or 0)) * scale
	local line = not left and row.qcZone and row.qcRule
	if line and line:IsShown() and line:GetTop() then
		return to - PERCH_IN, line:GetTop() * scale - gone
	end
	local _, size = name:GetFont()
	local y = (name:GetTop() - Q.Tracker.FirstLineHeight(name) / 2 + CAPITAL * size) * scale - gone - 1.5
	if left then
		return math.min(from + PERCH_IN, (begin + name:GetStringWidth() / 2) * scale), y -- a short name: on its middle
	end
	return math.min(to - PERCH_IN, (begin + name:GetStringWidth()) * scale - LAST), y
end

function F.Perch(left)
	local from, to, top = host and host:GetLeft(), host and host:GetRight(), host and host:GetTop()
	if not (from and to and top) or not host:IsVisible() then
		return nil
	end
	local scale = host:GetEffectiveScale() / UIParent:GetEffectiveScale()
	from, to, top = from * scale, to * scale, top * scale
	local edge = F.TopEdge()
	if edge then
		return left and from + PERCH_IN or to - PERCH_IN, top + edge * scale - 2, from, to, true
	end
	local x, y = RowPerch(left, from, to)
	if x then
		return x, y, from, to, false
	end
	x, y = header.title:GetCenter()
	local _, size = header.title:GetFont()
	return x * scale, (y + CAPITAL * size) * scale - 1.5, from, to, false
end

-- The background's panel, as dark as it is set; while unlocked one always shows, so the frame's full size is visible while
-- moving and resizing.
local function PaintPanel(unlocked)
	local darkness = F.Darkness()
	F.PaintBackdrop(unlocked and math.max(darkness, 0.35) or darkness)
	-- With a border or a background the list is cut off at that, as the bands behind it are.
	local reach = F.ThemeUnder(F.BackdropLook())
	if reach ~= under then
		under = reach
		PlaceFoot(host:GetHeight())
	end
end

function F.Apply()
	if not host then
		return
	end
	if Locked() then
		F.pending = true
		return
	end
	local before = Q.TakeLook()
	if before and before.theme ~= Q.ThemeKey() then
		F.ForgetFocus() -- what is still playing on a quest is the last module's
	end
	local db = Q.db
	host:SetResizeBounds(MinWidth(), MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
	host:SetScale(db.scale)
	host:SetWidth(Width())
	ApplyPosition()
	local unlocked = not db.locked
	PaintPanel(unlocked)
	PaintLook()
	PlaceUnlocked(unlocked)
	F.UpdateHeader()
	F.Layout(true)
end

function F.OnCombatEnded()
	if F.pending then
		F.pending = false
		F.Apply()
	end
end
