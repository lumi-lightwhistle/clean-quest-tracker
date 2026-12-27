-- Where a new player's tracker starts and how large: where Blizzard's own is, as wide and 0.7 as tall (UI/FramePlace.lua). Whoever has the add-on already keeps theirs.
local check = TEST.check

-- A client on a screen of 2000 by 1200 with Blizzard's tracker where the game has it: in the stack at the right, 260 wide, beside 95 of action bars.
local function Client(saved, moved)
	local stack = { GetPoint = function() return "TOPRIGHT", nil, "TOPRIGHT", -95, -260 end, GetHeight = function() return 900 end }
	local tracker = {
		topPadding = 15, layoutParent = stack, systemInfo = {}, moved = moved,
		IsInDefaultPosition = function(self) return not self.moved end,
		GetWidth = function() return 260 end,
		GetEffectiveScale = function() return 0.5 end,
		GetRight = function(self) return self.moved.right end,
		GetTop = function(self) return self.moved.top end,
	}
	local Q, env = TEST.Client(saved, function(api)
		api.UIParent.GetWidth = function() return 2000 end
		api.UIParent.GetHeight = function() return 1200 end
		api.UIParent.GetEffectiveScale = function() return 0.5 end
		api.ObjectiveTrackerFrame = tracker
	end)
	tracker.editModeHeight = moved and moved.height
	local applied = 0
	Q.Apply = function() applied = applied + 1 end
	return Q, tracker, env, function() return applied end
end
local function Place(from)
	return ("%s %s %s, %s x %s"):format(tostring(from.point), tostring(from.x), tostring(from.y), tostring(from.width), tostring(from.maxHeight))
end
local USUAL, BLIZZARD = "TOPRIGHT -70 -220, 320 x 520", "TOPRIGHT -95 -275, 290 x 620"

local Q, tracker, _, applied = Client()
check("P1 a new player is one with nothing saved", Q.isNew == true and Place(Q.db) == USUAL, Place(Q.db))
local info = tracker.systemInfo
tracker.systemInfo = nil
Q.Frame.ReadStart(true)
check("P2 until the player's layout has come, it starts where it always did", Place(Q.db) == USUAL and applied() == 0, Place(Q.db))
tracker.systemInfo = info
Q.Frame.ReadStart(true)
check("P3 then it goes where Blizzard's is, as wide and 0.7 as tall", Place(Q.db) == BLIZZARD and applied() == 1, Place(Q.db))
Q.Frame.ReadStart(true)
check("P4 asked again with nothing new, nothing is drawn again", applied() == 1)
tracker.layoutParent.GetPoint = function() return "TOPRIGHT", nil, "TOPRIGHT", -50, -260 end
Q.Frame.ReadStart(true)
check("P5 the action bars beside it came later: it follows", Q.db.x == -50 and applied() == 2, Place(Q.db))
Q.db.y = -400
tracker.layoutParent.GetPoint = function() return "TOPRIGHT", nil, "TOPRIGHT", -5, -260 end
Q.Frame.ReadStart(true)
check("P6 but not once the player has moved it", Q.db.x == -50 and Q.db.y == -400 and applied() == 2, Place(Q.db))
Q.ResetSettings()
check("P7 Reset all settings puts it where Blizzard's is now", Place(Q.db) == "TOPRIGHT -5 -275, 290 x 620", Place(Q.db))

local old, _, _, drawn = Client({ schema = 8, point = "TOPLEFT", x = 12, y = -34, width = 410, maxHeight = 600 })
old.Frame.ReadStart(old.isNew)
check("P8 whoever has the add-on already keeps their place and size", old.isNew == false and Place(old.db) == "TOPLEFT 12 -34, 410 x 600" and drawn() == 0, Place(old.db))
check("P9 and what they'd go back to is Blizzard's", Place(old.defaults) == BLIZZARD, Place(old.defaults))

local moved = Client(nil, { right = 400, top = 1000, height = 640 })
moved.Frame.ReadStart(true)
check("P10 moved to the left in Edit Mode, with a height of its own", Place(moved.db) == "TOPLEFT 110 -200, 290 x 448", Place(moved.db))
local edge = Client(nil, { right = 260, top = 1200, height = 9999 })
edge.Frame.ReadStart(true)
check("P11 at the screen's edge it stays on the screen, and no taller than it can be set", Place(edge.db) == "TOPLEFT 0 0, 290 x 1200", Place(edge.db))

local none, _, env = Client()
env.ObjectiveTrackerFrame = nil
none.Frame.ReadStart(true)
env.ObjectiveTrackerFrame = { systemInfo = {} } -- a game update that changed it
none.Frame.ReadStart(true)
check("P12 with nothing there to read it starts where it always did, and nothing fails", Place(none.db) == USUAL, Place(none.db))
