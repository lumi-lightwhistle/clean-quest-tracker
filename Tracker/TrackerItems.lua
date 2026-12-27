-- Clean Quest Tracker: secure quest item buttons beside quests that have a usable item.

local _, Q = ...
local T = Q.Tracker

-- The client refuses UseQuestLogSpecialItem from add-on code, so item buttons are secure buttons.
-- Their attributes can only change out of combat, which is why the list holds its layout in combat while one is shown.
--
-- A quest on the list keeps its button (block.qcItem), in view or not: the view cuts it off at its edges like the words beside it, clicks
-- too, so scrolling has nothing to place. Only as a fight starts do those out of view go (T.KeepSeenItems).
local HasAtlas = Q.HasAtlas
local items, itemsInUse = {}, 0
local free = {} -- those no quest has
local holder -- parks them off screen

local function Holder()
	if not holder then
		holder = CreateFrame("Frame", nil, UIParent)
		holder:SetSize(1, 1)
		holder:SetPoint("TOPLEFT")
		holder:Hide()
	end
	return holder
end

function T.QuestShowsItem(logIndex, isComplete)
	if not logIndex then
		return false
	end
	if QuestUtil and QuestUtil.QuestShowsItemByIndex then
		return QuestUtil.QuestShowsItemByIndex(logIndex, isComplete) and true or false
	end
	local link, _, _, showWhenComplete = GetQuestLogSpecialItemInfo(logIndex)
	return link ~= nil and (not isComplete or showWhenComplete == true)
end

------------------------------------------------------------------------------------------------------------------------
-- Secure quest item buttons
------------------------------------------------------------------------------------------------------------------------
local Item = {}

function Item:UpdateCooldown()
	if not self.questLogIndex or not GetQuestLogSpecialItemCooldown then
		return
	end
	local start, duration, enable = GetQuestLogSpecialItemCooldown(self.questLogIndex)
	if start and CooldownFrame_Set then
		CooldownFrame_Set(self.Cooldown, start, duration, enable)
	end
	if SetItemButtonTextureVertexColor then
		local cooling = duration and duration > 0 and enable == 0
		SetItemButtonTextureVertexColor(self, cooling and 0.4 or 1, cooling and 0.4 or 1, cooling and 0.4 or 1)
	end
end

-- Attribute writes are protected on a secure button, so this only runs out of combat. Every layout asks for it, seldom with anything new.
function Item:SetUp(questLogIndex)
	local link, texture, charges = GetQuestLogSpecialItemInfo(questLogIndex)
	local readable = Q.Readable(link) and Q.Readable(texture)
	if readable and questLogIndex == self.questLogIndex and link == self.qcLink and texture == self.qcPicture and charges == self.charges then
		return
	end
	self.qcLink, self.qcPicture = readable and link or nil, readable and texture or nil
	self.questLogIndex = questLogIndex
	self.charges = charges
	self.rangeTimer = -1
	self:SetAttribute("item", link)
	if SetItemButtonTexture then
		SetItemButtonTexture(self, texture)
	end
	if SetItemButtonCount then
		SetItemButtonCount(self, charges)
	end
	self:UpdateCooldown()
end

function Item:OnUpdate(elapsed)
	if not self.rangeTimer or not self.questLogIndex then
		return
	end
	self.rangeTimer = self.rangeTimer - elapsed
	if self.rangeTimer > 0 then
		return
	end
	self.rangeTimer = TOOLTIP_UPDATE_TIME or 0.2
	local link, _, charges = GetQuestLogSpecialItemInfo(self.questLogIndex)
	if not link then
		self.HotKey:Hide()
		return
	end
	if charges ~= self.charges and SetItemButtonCount then
		self.charges = charges
		SetItemButtonCount(self, charges)
	end
	local inRange = IsQuestLogSpecialItemInRange and IsQuestLogSpecialItemInRange(self.questLogIndex)
	if inRange == 0 then
		self.HotKey:SetVertexColor(1, 0.1, 0.1)
		self.HotKey:Show()
	elseif inRange == 1 then
		self.HotKey:SetVertexColor(0.6, 0.6, 0.6)
		self.HotKey:Show()
	else
		self.HotKey:Hide()
	end
end

function Item:OnEvent(event)
	if event == "PLAYER_TARGET_CHANGED" then
		self.rangeTimer = -1
	else
		self:UpdateCooldown()
	end
end

function Item:OnShow()
	self:RegisterEvent("PLAYER_TARGET_CHANGED")
	self:RegisterEvent("BAG_UPDATE_COOLDOWN")
	self:UpdateCooldown()
end

function Item:OnHide()
	self:UnregisterEvent("PLAYER_TARGET_CHANGED")
	self:UnregisterEvent("BAG_UPDATE_COOLDOWN")
end

function Item:OnEnter()
	if self.questLogIndex then
		GameTooltip:SetOwner(self, Q.Frame.TooltipAnchor())
		GameTooltip:SetQuestLogSpecialItem(self.questLogIndex)
	end
end

function Item.OnLeave()
	GameTooltip:Hide()
end

local function CreateItem()
	local button = CreateFrame("Button", nil, Holder(), "SecureActionButtonTemplate")
	button:SetSize(T.ITEM_SIZE, T.ITEM_SIZE)
	-- A secure button acts on the down or the up half of a click, whichever the ActionButtonUseKeyDown CVar picks
	-- (down by default). Registering only one half makes clicks do nothing for most players, so take both.
	button:RegisterForClicks("AnyUp", "AnyDown")
	button:SetAttribute("type", "item")

	local icon = button:CreateTexture(nil, "BORDER")
	icon:SetAllPoints()
	button.icon = icon
	local count = button:CreateFontString(nil, "BORDER", "NumberFontNormal")
	count:SetJustifyH("RIGHT")
	count:SetPoint("BOTTOMRIGHT", -3, 2)
	count:Hide()
	button.Count = count
	local hotKey = button:CreateFontString(nil, "ARTWORK", "NumberFontNormalSmallGray")
	hotKey:SetJustifyH("LEFT")
	hotKey:SetSize(29, 10)
	hotKey:SetPoint("TOPRIGHT", 16, -2)
	hotKey:SetText(RANGE_INDICATOR or "")
	hotKey:Hide()
	button.HotKey = hotKey
	button.Cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	button.Cooldown:SetAllPoints()

	local art = HasAtlas("UI-QuestTrackerButton-QuestItem-Frame") and "UI-QuestTrackerButton-QuestItem-Frame"
	for _, setter in ipairs({ "SetNormalTexture", "SetPushedTexture" }) do
		local texture = button:CreateTexture(nil, "ARTWORK")
		if art then
			texture:SetAtlas(art, true)
			texture:SetPoint("CENTER")
		else
			texture:SetTexture("Interface\\Buttons\\UI-Quickslot2")
			texture:SetPoint("TOPLEFT", -12, 12)
			texture:SetPoint("BOTTOMRIGHT", 12, -12)
		end
		button[setter](button, texture)
	end
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

	Mixin(button, Item)
	button:SetScript("OnUpdate", Item.OnUpdate)
	button:SetScript("OnEvent", Item.OnEvent)
	button:SetScript("OnShow", Item.OnShow)
	button:SetScript("OnHide", Item.OnHide)
	button:SetScript("OnEnter", Item.OnEnter)
	button:SetScript("OnLeave", Item.OnLeave)
	T.WatchPart(button)
	button:Hide()
	items[#items + 1] = button
	return button
end

function T.ItemsInUse()
	return itemsInUse > 0
end

function T.ItemCount()
	return itemsInUse
end

-- In combat the buttons can't move, so a layout that would move them waits; they dim to show they're out of date.
function T.DimItems(dim)
	for _, button in ipairs(items) do
		button:SetAlpha(dim and 0.5 or 1)
	end
end

local function Release(button)
	button.qcBlock.qcItem = nil
	button:Hide()
	button:SetAttribute("item", nil)
	button.questLogIndex, button.qcLink, button.qcPicture, button.qcBlock = nil, nil, nil, nil
	-- Its anchor goes too: a row that a secure button is anchored to can't be moved in combat, nor can the list
	-- it is in, even while the button is hidden.
	button:ClearAllPoints()
	button:SetParent(Holder())
	free[#free + 1] = button
	itemsInUse = itemsInUse - 1
end

-- All, or those `keep` says no to.
function T.ReleaseItems(keep)
	for _, button in ipairs(items) do
		if button.qcBlock and not (keep and keep(button.qcBlock)) then
			Release(button)
		end
	end
end

local function Attach(block)
	local button = table.remove(free) or CreateItem()
	button:SetParent(block)
	button:SetFrameLevel(block:GetFrameLevel() + 4)
	button:SetPoint("TOPRIGHT", block, "TOPRIGHT", -T.ITEM_INSET, 1)
	button:SetAlpha(1)
	button.qcBlock, block.qcItem = block, button
	itemsInUse = itemsInUse + 1
	return button
end

local function HasItem(block)
	return block.qcItemIndex and block:IsVisible()
end

-- After each layout: each quest that has an item gets its button, out of combat only.
function T.PlaceItems()
	local module = T.module
	T.SnapChips()
	if InCombatLockdown() or not module then
		return
	end
	local shown = Q.Active() and Q.Frame.IsExpanded()
	T.ReleaseItems(shown and HasItem)
	local block = shown and module.firstBlock
	while block do
		if HasItem(block) then
			local button = block.qcItem or Attach(block)
			button:SetUp(block.qcItemIndex)
			button:Show()
		end
		block = block.nextBlock
	end
	-- The buttons may now belong to other quests: the controller's cursor and D-pad jumps follow (FrameGamepad.lua).
	Q.Frame.GamepadRefresh()
end

local function Seen(block)
	local viewTop, viewBottom = Q.Frame.ViewBounds()
	local top = block:GetTop()
	return top and (not viewTop or math.min(viewTop, top + 1) - math.max(viewBottom, top + 1 - T.ITEM_SIZE) >= T.ITEM_SIZE / 2)
end

-- A fight is starting, nothing is locked yet: a button holds the list still until it is over, so only quests whose item is at least half in
-- view keep theirs. The others get theirs back afterwards (T.OnCombatEnded).
function T.KeepSeenItems()
	T.ReleaseItems(Seen)
end

-- The item button a quest has, if any (for the controller's D-pad jumps).
function T.ItemButtonFor(block)
	return block.qcItem
end
