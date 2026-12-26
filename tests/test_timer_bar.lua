-- The bar beside the tracker for timed quests that can't be seen (UI/FrameTimer.lua): when it comes and goes, what is on it, its place, folding it,
-- and a click on it, whatever hides the quest.
local check = TEST.check

local Q, env = TEST.Client({}, function() end)
local T, F, WOW = Q.Tracker, Q.Frame, env.WOW

-- Frames that know what was last said to them, and answer to any other name.
local made = {}
local function Region(kind)
	local region = { kind = kind, shown = true, alpha = 1, scripts = {}, text = "" }
	made[#made + 1] = region
	local is = {
		SetScript = function(self, name, fn) self.scripts[name] = fn end,
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		SetShown = function(self, shown) self.shown = shown and true or false end,
		IsShown = function(self) return self.shown end,
		IsMouseOver = function() return false end,
		SetAlpha = function(self, alpha) self.alpha = alpha end,
		GetAlpha = function(self) return self.alpha end,
		SetSize = function(self, width, height) self.width, self.height = width, height end,
		SetWidth = function(self, width) self.width = width end,
		SetHeight = function(self, height) self.height = height end,
		SetPoint = function(self, point, ...) self.point = point self.at = { ... } end,
		SetText = function(self, text) self.text = text end,
		GetText = function(self) return self.text end,
		GetStringWidth = function(self) return #self.text * 8 end,
		SetTextColor = function(self, r, g, b) self.color = { r, g, b } end,
		SetVertexColor = function(self, r, g, b) self.color = { r, g, b } end,
		SetColorTexture = function(self, r, g, b) self.color = { r, g, b } end,
		GetFrameLevel = function() return 1 end,
		GetHeight = function(self) return self.height or 22 end,
		CreateTexture = function() return Region("Texture") end,
		CreateFontString = function() return Region("FontString") end,
	}
	return setmetatable(region, { __index = function(_, key)
		return is[key] or type(key) == "string" and key:find("^%u") and function() end or nil
	end })
end
env.CreateFrame = function(kind) return Region(kind) end
env.GameTooltip = Region("GameTooltip")
env.SecondsToClock = function(seconds)
	return ("%02d:%02d"):format(seconds / 60, seconds % 60)
end

local left = 900 -- the tracker's left edge
F.host = Region("Frame")
F.host.GetLeft = function() return left end
F.parts = { header = Region("Frame") }
local look = { shown = true, border = true, pad = 6, drop = 0, radius = 10, layers = { weight = 2 } }
F.BackdropLook = function() return look end
F.BarHeight = function() return 24 end
F.BorderMetal = function() return {} end
F.MetalAt = function() return 1, 1, 1 end
F.NewBackdrop = function()
	return { Box = function() end }
end
Q.Active = function() return true end
Q.db.animSpeed, Q.db.minimized, Q.db.grouping = "off", false, true

local timed, seen = {}, {}
T.TimedQuests = function()
	table.sort(timed, function(a, b) return a.ends < b.ends end)
	return { unpack(timed) }
end
T.TimerSeen = function(questID) return seen[questID] and not Q.db.minimized or false end
T.TimedName = function(questID) return "Quest " .. questID end
local function Timed(questID, seconds, total)
	timed[#timed + 1] = { id = questID, ends = WOW.now + seconds, total = total }
end

------------------------------------------------------------------------------------------------------------------------
-- When it comes and goes
------------------------------------------------------------------------------------------------------------------------
made = {}
F.CheckTimers()
check("J1 no timed quest: nothing is made", #made == 0, #made)
Timed(1, 600, 1000)
seen[1] = true
F.CheckTimers()
local driver = made[1]
check("J2 its timer in sight: no bar, only somebody looking out", #made == 1 and driver.shown)
local side
local function Wait(seconds)
	for _ = 1, math.floor(seconds / 0.1 + 0.5) do
		WOW.now = WOW.now + 0.1
		driver.scripts.OnUpdate(driver, 0.11)
	end
	for _, region in ipairs(made) do
		side = side or region.rows and region or nil
	end
end
local function Shown()
	local out = {}
	for _, row in ipairs(side and side.shown and side.rows or {}) do
		out[#out + 1] = row.shown and row.id or nil
	end
	return table.concat(out, " ")
end
Wait(1)
check("J2b nor later", side == nil)
seen[1] = nil
Wait(0.2)
check("J3 scrolled past for a moment: not yet", side == nil)
Wait(0.4)
check("J3b out of sight: there", Shown() == "1" and side.alpha == 1, Shown())
local row = side.rows[1]
check("J3c with its name and its time", row.name.text == "Quest 1" and row.time.text == "9:58", row.time.text)
seen[1] = true
Wait(0.2)
check("J4 back in sight: gone", Shown() == "")
Q.db.minimized = true
F.CheckTimers(true)
check("J5 the tracker closed: there at once", Shown() == "1")

Timed(2, 50, 600)
Timed(3, 200, 1000)
Wait(1.2)
check("J6 more of them, the soonest first", Shown() == "2 3 1", Shown())
check("J6b red in the last minute, orange in the last quarter, else white", side.rows[1].time.color[2] == 0.45 and side.rows[2].time.color[2] == 0.74
	and side.rows[3].time.color[2] == 1)
check("J6c a row each under the first, which is as tall as the title bar", side.height == 24 + 2 * 6 + 2 * 25, side.height)
Q.db.minimized, seen[1], seen[2] = false, nil, true
Wait(1.2)
check("J7 open again with one of them in sight: the others stay", Shown() == "3 1", Shown())
timed[1].ends = WOW.now + 0.3 -- quest 2 is up
seen[2] = nil
Wait(0.5)
check("J8 a time that is up isn't shown", Shown() == "3 1", Shown())
table.remove(timed, 1)

------------------------------------------------------------------------------------------------------------------------
-- Its place, and folding it
------------------------------------------------------------------------------------------------------------------------
check("J9 left of the tracker, from border to border 8 apart", side.point == "TOPRIGHT" and side.at[2] == "TOPLEFT" and side.at[3] == -14
	and side.at[4] == 6, side.at[3])
left = 200
F.CheckTimers(true)
check("J9b right of it with no room there", side.point == "TOPLEFT" and side.at[2] == "TOPRIGHT" and side.at[3] == 14)
left = 900
look = { shown = false, border = false, pad = 0, drop = 0, radius = 0 }
F.CheckTimers(true)
check("J9c with nothing round the tracker its middle is on the title's", side.at[3] == -10 and side.at[4] == 1 and side.height == 24 + 25, side.at[4])

local arrow = side.arrow
arrow.scripts.OnClick(arrow)
check("J10 the arrow folds it down to the soonest time", Q.db.timerFolded == true and Shown() == "3" and side.width == 21 + 4 * 8 + 18
	and side.height == 24 and side.rows[1].name.alpha == 0, side.width)
check("J10c with nothing of the others left under it", not side.rows[2].fill.shown and not side.rows[2].edge.shown and side.rows[1].fill.shown)
arrow.scripts.OnClick(arrow)
check("J10b and opens it", Q.db.timerFolded == false and Shown() == "3 1" and side.width == 250 and side.rows[1].name.alpha == 1
	and side.rows[2].fill.shown)

------------------------------------------------------------------------------------------------------------------------
-- A click
------------------------------------------------------------------------------------------------------------------------
local did, blocks, tracked = {}, {}, true
local function Did(name, fn)
	return function(...)
		did[#did + 1] = name
		if fn then
			fn(...)
		end
	end
end
T.module = { GetExistingBlock = function(_, questID) return blocks[questID] end }
T.IsDirty = function() return false end
T.SearchActive = function() return false end
F.SetMinimized = Did("open", function() Q.db.minimized = false end)
T.ToggleZone = Did("zone", function(zone) Q.db.collapsed[zone] = nil end)
F.GlideTo = Did("glide", function(_, done) done() end)
T.Glow = Did("light")
env.C_QuestLog.GetQuestWatchType = function() return tracked and 1 or nil end
env.C_QuestLog.AddQuestWatch = Did("track")
env.C_SuperTrack.SetSuperTrackedQuestID = Did("focus")
local function Click()
	did = {}
	side.rows[1].scripts.OnClick(side.rows[1])
end
local function Drawn() -- the list has been laid out
	F.ReachQuest()
	return table.concat(did, " ")
end
blocks[3] = {}
Click()
check("J11 on the list: it scrolls there and lights up", Drawn() == "glide light", Drawn())
check("J11b once", Drawn() == "glide light")

blocks[3], Q.db.minimized, Q.db.zoneOf[3], Q.db.collapsed.Z = nil, true, "Z", true
Click()
check("J12 the tracker closed: opens it", table.concat(did, " ") == "open")
check("J12b then the zone", Drawn() == "open zone", Drawn())
blocks[3] = {}
check("J12c then goes there", Drawn() == "open zone glide light", Drawn())

blocks[3] = { qcFolded = true }
Click()
blocks[3] = {}
check("J13 folded by focus mode: focuses it first", Drawn() == "focus glide light", Drawn())

blocks[3], tracked = nil, false
Click()
blocks[3] = {}
check("J14 not on the list: tracks it first", Drawn() == "track glide light", Drawn())

blocks[3], tracked = nil, true
Click()
WOW.now = WOW.now + 3
blocks[3] = {}
check("J15 what takes too long is dropped: the list doesn't jump much later", Drawn() == "", Drawn())

timed = {}
F.CheckTimers()
check("J16 no timed quest left: gone, and nobody looks out", Shown() == "" and driver.shown == false)

-- With nothing on the list the tracker is hidden, and this bar with it: the first timer brings it back, the last one lets it go.
local laid, layout = 0, F.Layout
F.Layout = function() laid = laid + 1 end
Timed(5, 100, 300)
F.CheckTimers()
check("J17 the first timer lays the tracker out", laid == 1)
F.CheckTimers()
F.CheckTimers(true)
check("J17b not each look", laid == 1)
timed = {}
F.CheckTimers()
check("J17c and the last one gone", laid == 2)
F.Layout = layout
