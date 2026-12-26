-- Clean Quest Tracker: controller players reach the tracker the way they reach Blizzard's, with the gamepad interface
-- on. Holding the Shortcuts modifier and pressing D-pad Up hands the tracker to the gamepad UI; the D-pad moves between
-- quests, A uses what the cursor is on, Y opens the quest menu, X shows the quest on the map, B leaves (follow-up to
-- GitHub #57).
--
-- Modelled on Blizzard's own tracker (Blizzard_ObjectiveTracker.lua, branch forever): the Shortcuts bar's D-pad Up
-- runs FrameControlsManager:FrameShown(ObjectiveTrackerFrame), but only while Blizzard's tracker is shown, and this
-- add-on hides it. So a PostClick hook on that button hands this tracker over instead, when Blizzard's isn't shown. The
-- frame then answers the gamepad UI's calls the way Blizzard's frame does: OnSmartNavFocus places the cursor (the first
-- quest in view on the way in, the quest it was on when coming back), SmartNavigationCloseHandler (B) gives the frame
-- back, FocusGamepad and UnfocusGamepad show and hide the button prompts. The gamepad UI calls those through
-- securecallfunction, so this add-on's taint stays inside them.
--
-- Taint rules (docs/agents/quirks.md, Gamepad UI): every call that changes the gamepad UI's state goes through the
-- functions Blizzard wraps for add-ons (FrameShown, FrameHidden, SetTargetButtonForFrame, RefreshButtonGroups and the
-- SmartNavigation_* setters), and none while the game's combat restriction is on (Restricted). Combat starting gives
-- the tracker back. Everything here is off unless Q.GamepadUI().

local _, Q = ...
local F = Q.Frame
local T = Q.Tracker

local set = false -- set up for the gamepad UI (once per UI load: changing the interface style reloads the UI)
local focused = false -- the gamepad UI says the tracker has the cursor (FocusGamepad until UnfocusGamepad)
local entering = false -- handed over by the way in: OnSmartNavFocus starts at the first quest in view
local onBar = false -- the Quests bar's icons are showing for the cursor
local rows = {} -- the list's navigable rows, top to bottom: { block, kind = "poi"|"quest"|"zone", anchor, item }
local rowOf = {} -- [button] = its row, for anchors and item buttons
-- Where the cursor was last: the row's place, its quest or zone, whether it was on the row's item, or on the bar.
local lastIndex, lastKey, lastOnItem, lastOnBar = 1, nil, false, false
local footer
local combat -- gives the tracker back as combat starts
local HeaderClick -- A on a title or a zone heading (below)
local UpdateFooter -- the button prompts under the tracker (below)
local Remember -- notes where the cursor is (below)

local function Manager()
	return GamepadMode and GamepadMode.FrameControlsManager
end

local function Nav()
	return SmartNavigation
end

local function Parts()
	return F.parts or {}
end

-- Whether the gamepad UI's frame manager holds `frame`, the tracker without one (handed over and not given back yet).
-- Read only: reading Blizzard's tables from here taints nothing of theirs.
local function Holds(frame)
	frame = frame or F.host
	local manager = Manager()
	local frames = manager and rawget(manager, "shownFrames")
	if not frame or type(frames) ~= "table" then
		return false
	end
	for _, one in ipairs(frames) do
		if one == frame then
			return true
		end
	end
	return false
end

-- The button is the tracker's own (the frame, or anything inside it).
local function Owns(button)
	local host = F.host
	while button do
		if button == host then
			return true
		end
		button = button.GetParent and button:GetParent() or nil
	end
	return false
end

local function Usable(button)
	return button and button:IsVisible() and Owns(button)
end

-- The gamepad UI refuses add-on calls while the game's combat restriction is on: Blizzard's SecureHelper checks
-- C_RestrictedActions, which starts close to, not exactly with, the combat lockdown.
local function Restricted()
	if InCombatLockdown() then
		return true
	end
	local api, kinds = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
	return api and api.IsAddOnRestrictionActive and kinds and kinds.Combat
		and api.IsAddOnRestrictionActive(kinds.Combat) or false
end

------------------------------------------------------------------------------------------------------------------------
-- What the cursor can land on
------------------------------------------------------------------------------------------------------------------------
-- The Quests bar controls a controller can use: the bar itself (A folds the list, as A folds Blizzard's module header),
-- the zone tools, focus mode and the settings cog. The rest needs a mouse or a keyboard (the lock and the unlock
-- grips move and size the frame, the search box needs typing) or repeats the bar (the minimise arrow).
local function BarControls()
	local header = Parts().header
	local controls = {}
	if header then
		for _, control in ipairs({ "focus", "expand", "target", "cog" }) do
			controls[#controls + 1] = header[control]
		end
		controls[#controls + 1] = header
	end
	return controls
end

local function MouseOnly()
	local parts = Parts()
	local header = parts.header or {}
	local frames = {}
	for _, key in ipairs({ "minimize", "lock", "find", "box", "guardLeft", "guardRight" }) do
		frames[#frames + 1] = header[key]
	end
	frames[#frames + 1] = parts.strip
	frames[#frames + 1] = parts.grip
	return frames
end

local function IsBarControl(button)
	for _, control in ipairs(BarControls()) do
		if control == button then
			return true
		end
	end
	return false
end

-- The last state set on a frame, so a refresh only calls the gamepad UI for what changed. Frames come from pools and
-- keep what was set on them, so keying by frame stays right when a frame changes quests. Nothing is recorded while the
-- call would be refused, so it is made again later.
local ignored = setmetatable({}, { __mode = "k" })
local jumps = setmetatable({}, { __mode = "k" })
local clickSet = setmetatable({}, { __mode = "k" })

-- Ignoring a frame ignores everything inside it too (SmartNavigation_MarkFrameIgnored), unless `alone`.
local function SetIgnored(frame, on, alone)
	if type(frame) ~= "table" or ignored[frame] == on or Restricted() then
		return
	end
	ignored[frame] = on
	if on then
		SmartNavigation_MarkFrameIgnored(frame, alone)
	else
		SmartNavigation_ClearIgnoreStatus(frame)
	end
end

local DIRECTIONS = { "up", "down", "left", "right" }

-- Where each D-pad direction goes from a button: another button, true (nowhere), or nil (Blizzard's own search).
local function SetJumps(button, up, down, left, right)
	if type(button) ~= "table" or Restricted() then
		return
	end
	local want = { up = up, down = down, left = left, right = right }
	local had = jumps[button] or {}
	for _, dir in ipairs(DIRECTIONS) do
		local target = want[dir]
		if had[dir] ~= target then
			local direction = SMART_NAV_INPUT_DIRECTION[dir:upper()]
			if target == nil then
				SmartNavigation_ClearJumpNavigationOverridesInDirection(button, direction)
			else
				SmartNavigation_AddJumpNavigationOverride(button, direction, target)
			end
		end
	end
	jumps[button] = want
end

-- The rows in list order. A quest's anchor is its map icon, or its title when it shows no map icon (icons off, or none
-- for that quest; Blizzard's GetQuestBlockNavAnchor); a zone heading's anchor is the heading, so folded zones can be
-- opened from the controller.
local function BuildRows()
	wipe(rows)
	wipe(rowOf)
	local module = T.module
	if not module or Q.db.minimized or not module:IsVisible() then
		return rows
	end
	local block = module.firstBlock
	while block do
		local title = block.HeaderButton
		if block:IsVisible() and title then
			local row = { block = block }
			if block.qcZone then
				row.kind, row.anchor = "zone", title
			elseif block.poiButton and block.poiButton:IsShown() then
				row.kind, row.anchor = "poi", block.poiButton
			else
				row.kind, row.anchor = "quest", title
			end
			row.item = T.ItemButtonFor(block)
			rows[#rows + 1] = row
			rowOf[row.anchor] = row
			if row.item then
				rowOf[row.item] = row
			end
			-- Titles and headings take A themselves (HeaderClick); set once per frame, which the pools keep.
			if not clickSet[title] then
				clickSet[title] = true
				title.OnSmartNavClick = HeaderClick
			end
		end
		block = block.nextBlock
	end
	return rows
end

local function RowIndex(row)
	for index, other in ipairs(rows) do
		if other == row then
			return index
		end
	end
end

-- A row's quest, or its zone: what the cursor follows when the list is redrawn (blocks come from pools).
local function RowKey(row)
	return row.block.qcZone or row.block.id
end

-- Nothing to move between (a folded list still has the Quests bar).
local function Empty()
	return #rows == 0 and not Q.db.minimized
end

-- Where the cursor starts: the first quest in view (Blizzard's SelectFirstButton takes the first quest, in view or
-- not), the bar when the list is folded.
local function FirstTarget()
	if Q.db.minimized then
		return Parts().header
	end
	local fallback
	for _, row in ipairs(rows) do
		if F.InView(row.anchor) then
			if row.kind ~= "zone" then
				return row.anchor
			end
			fallback = fallback or row.anchor
		end
	end
	return fallback or (rows[1] and rows[1].anchor)
end

local function Target(button)
	if button and F.host and not Restricted() then
		Nav():SetTargetButtonForFrame(F.host, button)
	end
end

-- Where the cursor was, in the rows as they are now: the same quest or zone (its item, if it was on the item), else
-- the row that took its place; the Quests bar if it was there, or the list is folded.
local function Resume()
	local header = Parts().header
	if (lastOnBar or Q.db.minimized) and Usable(header) then
		return header
	end
	for index, row in ipairs(rows) do
		if lastKey ~= nil and RowKey(row) == lastKey then
			lastIndex = index
			return lastOnItem and row.item or row.anchor
		end
	end
	local nearest = rows[math.min(lastIndex, #rows)]
	return nearest and nearest.anchor
end

------------------------------------------------------------------------------------------------------------------------
-- Handing the tracker over and back
------------------------------------------------------------------------------------------------------------------------
-- Gives the tracker back to the gamepad UI's frame manager (B, X, A on a title, an empty list, combat, the frame
-- hiding). Release does nothing while the combat restriction is on (the game refuses the call then); GiveBack is for
-- the moment just before it starts (Fights). The settings window gives itself back with it too (`frame`).
-- The gamepad UI's cursor must forget the frame as well: it looks over every frame it remembers each time one is made in
-- it, and in combat that is refused, with "Interface action failed because of an AddOn" in chat.
local function GiveBack(frame)
	frame = frame or F.host
	if Holds(frame) then
		Manager():FrameHidden(frame)
		local nav = Nav()
		if nav and nav.RemovePanelInfo then
			nav:RemovePanelInfo(frame)
		end
	end
end

local function Release()
	if not Restricted() then
		GiveBack()
	end
end

-- What the cursor skips (the parts that need a mouse or a keyboard; in each row the title when the quest has a map
-- icon, the party badge and the Spoken button) and the D-pad jumps, as Blizzard's UpdateSmartNavigationOverrides sets
-- them for its tracker: the icon's Right goes to the quest's item and the item's Left back; Up and Down go row to row
-- (an item to the next row's item, or its anchor); the first row's Up goes to the Quests bar and the bar's Down to the
-- first row. Blizzard leaves a quest icon's Up and Down to its own search; here they are set too, since zone headings
-- and a scrolled list would otherwise trip it. Out of combat only, as its callers are.
local function SetUpRows()
	local header = Parts().header
	for _, frame in ipairs(MouseOnly()) do
		SetIgnored(frame, true)
	end
	for index, row in ipairs(rows) do
		local block = row.block
		if block.qcWatched then
			SetIgnored(block, true, true) -- it takes the mouse's clicks (T.WatchGoals); the cursor visits its parts
		end
		-- The title stands in for the quest only without an icon (Blizzard's GetQuestBlockNavAnchor).
		SetIgnored(block.HeaderButton, row.kind == "poi")
		SetIgnored(block.qcBadge, true)
		SetIgnored(block.qcSpoken, true)
		local prev, next = rows[index - 1], rows[index + 1]
		SetJumps(row.anchor, prev and prev.anchor or header, next and next.anchor or true, true, row.item or true)
		if row.item then
			SetJumps(row.item, prev and (prev.item or prev.anchor) or header, next and (next.item or next.anchor) or true,
				row.anchor, true)
		end
	end
	-- The bar's controls in a line, left to right by their middles (the bar itself, wider than its icons, sorts by its
	-- centred title). Down from any of them goes to the first row; Up goes nowhere.
	local first = rows[1] and rows[1].anchor or nil
	local bar = {}
	for _, control in ipairs(BarControls()) do
		if Usable(control) and control:GetCenter() then
			bar[#bar + 1] = control
		end
	end
	table.sort(bar, function(a, b)
		return a:GetCenter() < b:GetCenter()
	end)
	for index, control in ipairs(bar) do
		SetJumps(control, true, first, bar[index - 1] or true, bar[index + 1] or true)
	end
end

-- After the list changed while the tracker is handed over: the gamepad UI's button list, and the cursor if what it
-- was on went away, stopped being a stop (a title whose quest gained a map icon), or now belongs to another quest
-- (item buttons and map icons are handed out again on every layout): it follows the quest, as Blizzard's tracker does.
local function Retarget()
	local nav = Nav()
	nav:RefreshButtonGroups(F.host)
	if Empty() then
		-- Nothing left to move between: give the tracker back, as Blizzard's does with an empty list.
		Release()
		return
	end
	local current = nav:GetCurrentButton()
	local row = current and rowOf[current]
	local same
	if row then
		same = RowKey(row) == lastKey
	else
		same = IsBarControl(current)
	end
	if not (same and Usable(current)) then
		Target(Resume())
	end
end

-- T.PlaceItems, which ends every layout, asks for this through F.GamepadRefresh.
local function Refresh()
	if not set or Restricted() or not Holds() then
		return
	end
	BuildRows()
	SetUpRows()
	if not focused then
		-- A popup on top (the quest menu): the cursor is placed when the tracker gets it back (OnSmartNavFocus).
		return
	end
	Retarget()
	if focused then
		-- What A does may have changed with the list (a zone folded or opened under the cursor).
		UpdateFooter(Nav():GetCurrentButton())
	end
end

function F.GamepadRefresh()
	if set and Holds() then
		Q.Debounce("gamepad-rows", 0, Refresh)
	end
end

-- The way in (the Shortcuts bar's D-pad Up). Refused in combat, while Blizzard's own tracker is shown (that button
-- already hands Blizzard's over), while the tracker isn't shown, and with nothing to move between.
function F.FocusTracker()
	local host = F.host
	if not (set and Q.GamepadUI() and Q.Active() and host and host:IsVisible()) then
		return
	end
	if ObjectiveTrackerFrame and ObjectiveTrackerFrame:IsShown() then
		return
	end
	if Restricted() then
		UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT or "You can't do that while in combat", 1, 0.1, 0.1)
		return
	end
	BuildRows()
	if Empty() then
		return
	end
	local manager = Manager()
	-- FrameShown does nothing for a frame the manager still holds (the player moved on with the shoulder buttons
	-- instead of B): take it back first, so it gets the cursor again.
	if Holds() then
		manager:FrameHidden(host)
	end
	SetUpRows()
	entering = true
	manager:FrameShown(host)
	if entering then
		-- The gamepad UI didn't ask OnSmartNavFocus (it always should; in case it refused): place the cursor here.
		entering = false
		local target = FirstTarget()
		Target(target)
		Remember(target)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Button prompts (Blizzard's tracker footer: A, Y, X and B for the button the cursor is on)
------------------------------------------------------------------------------------------------------------------------
local PROMPT_ICON = 20
local PROMPT_GAP = 4 -- icon to label
local PROMPT_SPACE = 12 -- one prompt to the next
local FOOTER_PAD = 8
local FOOTER_HEIGHT = 30
local KEYS = { "PAD1", "PAD4", "PAD3", "PAD2" } -- A, Y, X, B in Blizzard's footer order
local FALLBACK_ATLAS = {
	PAD1 = "gamepad-xbox1-buttona-normal",
	PAD2 = "gamepad-xbox1-buttonb-normal",
	PAD3 = "gamepad-xbox1-buttonx-normal",
	PAD4 = "gamepad-xbox1-buttony-normal",
}

-- The art of the player's own controller (Xbox, PlayStation, ...), as Blizzard's prompts pick it.
local function PadAtlas(key)
	local utility = InputIconTextureSetUtility
	if utility and utility.GetNormalActiveInputIconButtonTexture then
		local ok, atlas = pcall(utility.GetNormalActiveInputIconButtonTexture, key)
		if ok and Q.HasAtlas(atlas) then
			return atlas
		end
	end
	return FALLBACK_ATLAS[key]
end

local function Footer()
	if footer then
		return footer
	end
	footer = CreateFrame("Frame", nil, F.host, "TooltipBackdropTemplate")
	footer:SetHeight(FOOTER_HEIGHT)
	footer:SetFrameLevel(F.host:GetFrameLevel() + 30)
	footer:Hide()
	footer.prompts = {}
	for index, key in ipairs(KEYS) do
		local icon = footer:CreateTexture(nil, "ARTWORK")
		icon:SetSize(PROMPT_ICON, PROMPT_ICON)
		local label = footer:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		label:SetWordWrap(false)
		footer.prompts[index] = { key = key, icon = icon, label = label }
	end
	return footer
end

-- Whether X may stop tracking a quest: the quest menu's own test (QuestUtil.CanRemoveQuestWatch).
local function CanUntrack(block)
	if block.qcUntracked then
		return false
	end
	return not (QuestUtil and QuestUtil.CanRemoveQuestWatch) or QuestUtil.CanRemoveQuestWatch()
end

local function FoldLabel(folded)
	return folded and Q.Text("CONTEXT_ACTION_LABEL_EXPAND", "Expand")
		or Q.Text("CONTEXT_ACTION_LABEL_COLLAPSE", "Collapse")
end

-- What A, Y, X and B do on the button the cursor is on: a label for the prompts each, and for Y and X (which the
-- frame catches itself, OnPadButton) what to run. A is the gamepad UI's own click; B always leaves.
local function Actions(button)
	local row = button and rowOf[button]
	local actions = { PAD2 = { label = BACK or "Back" } }
	if row and button == row.item then
		actions.PAD1 = { label = USE or "Use" }
	elseif row and row.kind == "zone" then
		-- Not while searching: every zone is open then, and a click on a heading does nothing.
		if not T.SearchActive() then
			actions.PAD1 = { label = FoldLabel(Q.db.collapsed[row.block.qcZone]) }
		end
	elseif row then
		local block, questID = row.block, row.block.id
		-- Y: the quest menu, as a right-click on the quest opens it.
		actions.PAD4 = {
			label = CONTEXT_ACTION_LABEL_OPTIONS or "Options",
			run = function()
				T.OpenQuestMenu(block)
			end,
		}
		if row.kind == "poi" then
			actions.PAD1 = { label = CONTEXT_ACTION_LABEL_FOCUS or "Focus" }
			-- X: show on map (Blizzard's tracker lets go first, so closing the map returns to the game).
			actions.PAD3 = {
				label = OBJECTIVES_SHOW_QUEST_MAP or "Show on map",
				run = function()
					Release()
					T.ShowOnMap(questID)
				end,
			}
		else
			actions.PAD1 = { label = OBJECTIVES_SHOW_QUEST_MAP or "Show on map" }
			-- X on a title: stop tracking it, as on Blizzard's.
			if CanUntrack(block) then
				actions.PAD3 = {
					label = OBJECTIVES_STOP_TRACKING or "Stop tracking",
					run = function()
						Release()
						C_QuestLog.RemoveQuestWatch(questID)
					end,
				}
			end
		end
	elseif button and button == Parts().header then
		actions.PAD1 = { label = FoldLabel(Q.db.minimized) }
	else
		actions.PAD1 = { label = ACTION_LABEL_SELECT or "Select" }
	end
	return actions
end

local function Labels(button)
	local labels = {}
	for key, action in pairs(Actions(button)) do
		labels[key] = action.label
	end
	return labels
end

-- Under the tracker, or over it when there's no room below.
local function PlaceFooter()
	local host = F.host
	footer:ClearAllPoints()
	local bottom = host:GetBottom()
	if bottom and bottom * host:GetEffectiveScale() < (FOOTER_HEIGHT + 8) * footer:GetEffectiveScale() then
		footer:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", 0, 2)
	else
		footer:SetPoint("TOPRIGHT", host, "BOTTOMRIGHT", 0, -2)
	end
end

function UpdateFooter(button)
	if not (focused and F.host) then
		return
	end
	Footer()
	local labels = Labels(button)
	footer.labels = labels
	local x = FOOTER_PAD
	for _, prompt in ipairs(footer.prompts) do
		local text = labels[prompt.key]
		prompt.icon:SetShown(text ~= nil)
		prompt.label:SetShown(text ~= nil)
		if text then
			prompt.icon:SetAtlas(PadAtlas(prompt.key))
			prompt.icon:ClearAllPoints()
			prompt.icon:SetPoint("LEFT", x, 0)
			prompt.label:SetText(text)
			prompt.label:ClearAllPoints()
			prompt.label:SetPoint("LEFT", prompt.icon, "RIGHT", PROMPT_GAP, 0)
			x = x + PROMPT_ICON + PROMPT_GAP + math.ceil(prompt.label:GetUnboundedStringWidth() or 0) + PROMPT_SPACE
		end
	end
	footer:SetWidth(x - PROMPT_SPACE + FOOTER_PAD)
	PlaceFooter()
	footer:Show()
end

-- The bar's icons show while the mouse is over the bar; the cursor on the bar shows them the same way (each time it
-- moves there: the mouse leaving the bar hides them).
local function ShowBar(on)
	if not on and not onBar then
		return
	end
	onBar = on
	local header = Parts().header
	F.ShowControls(on or (header and header:IsMouseOver()) or false)
end

------------------------------------------------------------------------------------------------------------------------
-- The frame's answers to the gamepad UI (the same callbacks Blizzard's tracker frame has)
------------------------------------------------------------------------------------------------------------------------
-- Notes where the cursor is (for Resume), and keeps that quest wholly in view (the gamepad UI only scrolls while
-- searching for a neighbour).
function Remember(button)
	local row = button and rowOf[button]
	if row then
		lastIndex = RowIndex(row) or lastIndex
		lastKey, lastOnItem = RowKey(row), button == row.item
		F.ScrollIntoView(row.block)
	end
	lastOnBar = IsBarControl(button)
end

-- Where the cursor goes as the tracker gets it: on the way in, the first quest in view; coming back (from the quest
-- menu, or with the shoulder buttons), where it was. Before asking here the gamepad UI has already selected the
-- panel's last button (or its target) by itself, which may now belong to another quest: that selection isn't noted
-- (OnSelect), this one is.
local function OnSmartNavFocus()
	local first = entering
	entering = false
	BuildRows()
	if Empty() then
		-- After the frame manager has finished focusing the tracker (it would focus it again after a nested release).
		Q.Debounce("gamepad-empty", 0, Release)
		return
	end
	local target = first and FirstTarget() or Resume()
	Target(target)
	Remember(target)
end

-- The cursor moved. Noted only while the tracker has it (FocusGamepad comes after the gamepad UI's own first pick).
local function OnSelect(_, button)
	if not focused then
		return
	end
	Remember(button)
	ShowBar(lastOnBar)
	UpdateFooter(button)
end

-- The frame takes pad presses only while it has the cursor, and passes every press on (the D-pad, A and B belong to
-- the gamepad UI's cursor) unless OnPadButton keeps it: a frame that takes presses without passing them on swallows
-- them all.
local function EnablePad(on)
	local host = F.host
	if host.EnableGamePadButton and not Restricted() then
		if on then
			-- Not when turning off: Y and X may give the frame back while their press is being kept.
			host:SetPropagateKeyboardInput(true)
		end
		host:EnableGamePadButton(on)
	end
end

local function FocusGamepad()
	focused = true
	EnablePad(true)
	local current = Nav():GetCurrentButton()
	ShowBar(IsBarControl(current))
	UpdateFooter(current)
end

local function UnfocusGamepad()
	focused = false
	EnablePad(false)
	ShowBar(false)
	if footer then
		footer:Hide()
	end
end

-- B, as Blizzard's tracker: give the frame back. Answered as handled, so the gamepad UI doesn't go on to look for a
-- close button to click.
local function CloseHandler()
	Release()
	return true
end

-- A on a quest title (quests without a map icon): gives the tracker back, then shows the quest on the map, as the
-- prompt says. Not through the title's click, whose other paths (linking, completing an auto-complete quest) open
-- Blizzard's chat or quest frame. A on a zone heading folds or opens it, as a click does.
function HeaderClick(button)
	local block = button:GetParent()
	if not (block and T.module) then
		return
	end
	if block.qcZone then
		T.module:OnBlockHeaderClick(block, "LeftButton")
	elseif block.id then
		Release()
		T.ShowOnMap(block.id)
	end
end

local function PassPressesOn()
	if not Restricted() then
		F.host:SetPropagateKeyboardInput(true)
	end
end

-- Y and X, caught on the frame while it has the cursor. The press is kept (not passed on) only when it does something
-- here; the choice has to be made before the action, which may give the frame back. Later presses pass on again.
local function OnPadButton(self, key)
	if Restricted() then
		return
	end
	local action = focused and Actions(Nav():GetCurrentButton())[key]
	local run = action and action.run
	self:SetPropagateKeyboardInput(not run)
	if run then
		run()
		Q.Debounce("gamepad-pass-on", 0, PassPressesOn)
	end
end

-- The frame hid while handed over (the list emptied, or the gamepad UI put its panels away): give it back, and show
-- the tracker again at the next layout if it should be up (it is part of the screen, not a panel).
local function OnHide()
	if not Holds() then
		return
	end
	Release()
	Q.Debounce("gamepad-reshow", 0, F.Layout)
end

------------------------------------------------------------------------------------------------------------------------
-- Set up (once, with the gamepad UI on)
------------------------------------------------------------------------------------------------------------------------
-- The Shortcuts bar: its D-pad Up action can sit on either side's second button (the face and D-pad sides can be
-- swapped in the game's settings, which re-sets the buttons' OnClick: PostClick is left alone, so the hook stays).
local hookedButtons = {}
local function HookShortcuts()
	local frame = GamepadMainActionBarFrame
	local bar = frame and frame.PageUnit and frame.PageUnit.ShortcutsActionBar
	if not bar then
		return
	end
	for _, side in ipairs({ bar.Left, bar.Right }) do
		local button = side and side.ActionButton2
		if button and button.HookScript and not hookedButtons[button] then
			hookedButtons[button] = true
			button:HookScript("PostClick", function(self, _, down)
				-- Blizzard's handler acts on the down half; so does this one, after it.
				if down and self == bar.dpadTopButton then
					F.FocusTracker()
				end
			end)
		end
	end
end

-- Calls start() while the gamepad UI still takes calls, just before a fight: as the game announces its combat restriction
-- (it isn't enforced until that event is done, so GiveBack goes through), and on PLAYER_REGEN_DISABLED (before the
-- lockdown) should that event not come. And over() once it ends: the lockdown and the restriction end in either order, so
-- on both, and it looks whether it is `Restricted` still.
local function Fights(start, over)
	local frame = CreateFrame("Frame")
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	pcall(frame.RegisterEvent, frame, "ADDON_RESTRICTION_STATE_CHANGED")
	frame:SetScript("OnEvent", function(_, event, kind, state)
		if event == "ADDON_RESTRICTION_STATE_CHANGED" then
			local kinds, states = Enum and Enum.AddOnRestrictionType, Enum and Enum.AddOnRestrictionState
			if not (kinds and states and kind == kinds.Combat) then
				return
			end
			if state == states.Activating then
				start()
			elseif state == states.Inactive then
				over()
			end
		elseif event == "PLAYER_REGEN_ENABLED" then
			over()
		elseif not Restricted() then
			start()
		end
	end)
	return frame
end

-- What a fight put off: the pad left on for a frame given back meanwhile, or a kept press's pass-on.
local function CatchUp()
	if not focused then
		EnablePad(false)
	end
	PassPressesOn()
end

-- At login and after each loading screen: the gamepad action bars may load after this add-on, so the hook is tried
-- again at each loading screen until it takes. Nothing here calls the gamepad UI, so it may run in combat.
function F.SetUpGamepad()
	local host = F.host
	if not host or not Q.GamepadUI() then
		return
	end
	HookShortcuts()
	if set then
		return
	end
	set = true
	host.OnSmartNavFocus = OnSmartNavFocus
	host.SmartNavigationCloseHandler = CloseHandler
	host.SmartNavigationOnSelect = OnSelect
	host.FocusGamepad = FocusGamepad
	host.UnfocusGamepad = UnfocusGamepad
	host:SetScript("OnGamePadButtonDown", OnPadButton)
	host:HookScript("OnHide", OnHide)
	combat = Fights(GiveBack, CatchUp)
end

-- What the settings window needs to be handed over the same way (UI/OptionsGamepad.lua).
F.Pad = { Restricted = Restricted, Holds = Holds, GiveBack = GiveBack, Fights = Fights }

-- For the offline tests (tests/test_controller.lua).
F._gamepad = {
	Refresh = Refresh,
	Labels = Labels,
	State = function()
		return { set = set, focused = focused, holds = Holds(),
			footer = footer and footer:IsShown() and footer.labels or nil }
	end,
	Reset = function()
		set, focused, entering, onBar = false, false, false, false
		lastIndex, lastKey, lastOnItem, lastOnBar = 1, nil, false, false
		wipe(rows)
		wipe(rowOf)
		wipe(ignored)
		wipe(jumps)
		wipe(clickSet)
		wipe(hookedButtons)
		footer = nil
		if combat then
			combat:UnregisterAllEvents()
			combat = nil
		end
	end,
}
