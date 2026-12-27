-- The quest items' buttons (Tracker/TrackerItems.lua): a quest keeps its own, in view or not, so scrolling has nothing to place; what is
-- asked of the game again only when it is new; and which of them a fight leaves, since they hold the list still in it.
local check = TEST.check

local Q, env = TEST.Client({}, function() end)
local T, WOW = Q.Tracker, env.WOW

------------------------------------------------------------------------------------------------------------------------
-- A list of six quests, 50 apart, seen through 100: quests 1 to 5 have an item, of 26 by 26
------------------------------------------------------------------------------------------------------------------------
local scrolled, calls, refused = 0, 0, ""
local TOP, VIEW = 700, 100
local newFrame = env.CreateFrame
env.CreateFrame = function(kind, name, parent, template)
	local frame = newFrame(kind, name)
	if template == "SecureActionButtonTemplate" then
		frame.parent = parent
		for _, method in ipairs({ "SetParent", "SetPoint", "ClearAllPoints", "SetAttribute", "Show", "Hide" }) do
			local own = frame[method]
			frame[method] = function(self, ...)
				calls = calls + 1
				if WOW.combat then
					refused = refused .. method .. " "
				end
				if method == "SetParent" then
					self.parent = ...
				elseif method == "SetAttribute" and ... == "item" then
					self.link = select(2, ...)
				end
				return own(self, ...)
			end
		end
		frame.GetParent = function(self) return self.parent end
	end
	return frame
end
local info = {}
env.GetQuestLogSpecialItemInfo = function(logIndex)
	return unpack(info[logIndex] or {})
end
env.GetQuestLogSpecialItemCooldown, env.SetItemButtonTexture, env.SetItemButtonCount = nil, nil, nil

local module, blocks = {}, {}
for id = 1, 6 do
	info[id] = { "link" .. id, 1000 + id, 0 }
	local block = { id = id, shown = true, qcItemIndex = id < 6 and id or nil }
	function block:IsVisible() return self.shown end
	function block:GetFrameLevel() return 1 end
	function block:GetTop() return TOP + scrolled - 50 * (id - 1) end
	blocks[id] = block
	if id > 1 then
		blocks[id - 1].nextBlock = block
	end
end
module.firstBlock = blocks[1]
T.module, T.SnapChips = module, function() end
Q.Active = function() return true end
Q.Frame.ViewBounds = function() return TOP, TOP - VIEW end
Q.Frame.GamepadRefresh = function() end
Q.db.minimized = false

local function With()
	local out = {}
	for id, block in ipairs(blocks) do
		local button = T.ItemButtonFor(block)
		out[id] = button and (button.link == "link" .. id and button:IsShown() and button:GetParent() == block and id or "?") or "-"
	end
	return table.concat(out)
end

------------------------------------------------------------------------------------------------------------------------
-- Out of a fight
------------------------------------------------------------------------------------------------------------------------
T.PlaceItems()
check("Q1 every quest with an item has its button, in view or not", With() == "12345-" and T.ItemCount() == 5, With())
calls = 0
scrolled = 120
T.PlaceItems()
check("Q2 scrolled, and asked again: the same buttons, told nothing but to show", With() == "12345-" and calls == 5, calls)
info[2][1] = "another"
T.PlaceItems()
check("Q3 a quest that gives another item: that one", blocks[2].qcItem.link == "another")
info[2][1] = "link2"
local mine = blocks[4].qcItem
blocks[3].shown = false
T.PlaceItems()
check("Q4 a quest folded away lets go of its own, the others keep theirs", With() == "12-45-" and blocks[4].qcItem == mine and T.ItemCount() == 4, With())
blocks[3].shown, blocks[6].qcItemIndex = true, 6
local made = #WOW.frames
T.PlaceItems()
check("Q5 the button let go is the next quest's", With() == "123456" and T.ItemCount() == 6, With())
T.PlaceItems()
local now = #WOW.frames
blocks[1].qcItemIndex = nil
T.PlaceItems()
blocks[1].qcItemIndex = 1
T.PlaceItems()
check("Q5b and none is made for it", With() == "123456" and #WOW.frames == now and now > made, #WOW.frames - now)
Q.db.minimized = true
T.PlaceItems()
check("Q6 a minimised list has none", With() == "------" and T.ItemCount() == 0, With())
Q.db.minimized = false

------------------------------------------------------------------------------------------------------------------------
-- A fight: a button holds the list still, so one that nobody sees may not stay
------------------------------------------------------------------------------------------------------------------------
scrolled = 0
T.PlaceItems()
T.KeepSeenItems()
check("Q7 as a fight starts, only quests in view keep theirs", With() == "12----" and T.ItemCount() == 2, With())
scrolled = 12
T.PlaceItems()
T.KeepSeenItems()
check("Q7b one cut off by less than half stays", With() == "123---", With())
scrolled = 14
T.PlaceItems()
T.KeepSeenItems()
check("Q7c the first goes once more than half of it is out", With() == "-23---", With())
WOW.combat, refused = true, ""
T.PlaceItems()
check("Q8 nothing is asked of them in the fight", refused == "", refused)
WOW.combat = nil
local places = 0
local place = T.PlaceItems
T.CheckQuests, T.ApplyNativeVisibility, T.WatchLateGoals = function() end, function() end, function() end
T.waitingForCombat = 1
T.PlaceItems = function()
	places = places + 1
	place()
end
T.OnCombatEnded()
check("Q9 after it all have theirs again, whatever else waited", With() == "123456" and places == 1, With())

-- A list with its quests' items all out of view is free in a fight.
scrolled = 1000
T.KeepSeenItems()
check("Q10 none in view: the list is not held", not T.ItemsInUse())
