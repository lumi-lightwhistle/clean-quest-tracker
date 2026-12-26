-- What makes the list draw again, and how much of it (T.Update, TrackerWatch.lua, F.Create's list). A quest event with
-- nothing new in it draws nothing, and a change draws only the quests it touches; drawing everything on every event is
-- what made the game stutter. The other half matters as much: whatever a quest's row shows must draw it again.
local check = TEST.check

------------------------------------------------------------------------------------------------------------------------
-- A session of its own, whose Blizzard module only counts what it is asked to draw
------------------------------------------------------------------------------------------------------------------------
local Q, env = TEST.Client({}, function(api)
	api.QuestObjectiveTrackerMixin = {}
	api.ObjectiveTrackerModuleMixin = {}
	api.Mixin = function(object, ...)
		for _, mixin in ipairs({ ... }) do
			for key, value in pairs(mixin) do
				object[key] = value
			end
		end
		return object
	end
end)
local T, WOW = Q.Tracker, env.WOW
WOW.watches = { 1, 2 }
WOW.log = { { title = "Westfall", isHeader = true }, { questID = 1 }, { questID = 2 }, { questID = 3 } }
WOW.objectives = { [1] = { { 0, 10, false } }, [2] = { { 0, 1, false } }, [3] = { { 0, 3, false } } }
Q.Active = function()
	return true
end
local setContent = Q.Frame.SetContent
for _, name in ipairs({ "SetContent", "SetSearchCount", "UpdateZoneTools", "UpdateHeader" }) do
	Q.Frame[name] = function() end
end
Q.Frame.ShowNoMatch = function(_, height)
	return height
end
for _, name in ipairs({ "ApplySearchMarks", "RestoreFaded", "Glide", "PlaceItems", "ApplyHighlight", "Snapshot" }) do
	T[name] = function() end
end

local newFrame = env.CreateFrame
env.CreateFrame = function(...)
	local frame = newFrame(...)
	frame.Header, frame.ContentsFrame = newFrame("Frame"), newFrame("Frame")
	return frame
end
Q.db.showUntracked = true -- quest 3
T.Create(env.CreateFrame("Frame"))
env.CreateFrame = newFrame
local module, canDraw = T.module, true
local layouts, rows = 0, ""
module.qcCount, module.qcTotal = 2, 2
module.CanUpdate = function()
	return canDraw
end
module.GetContentsHeight = function()
	return 100
end
module.MarkDirty = function() -- as Blizzard's does
	T.container:MarkDirty()
end
module.Update = function()
	layouts, rows = layouts + 1, ""
	for _, questID in ipairs({ 1, 2, 3 }) do
		if T.RowStale(questID) then
			rows = rows .. questID
			T.RowDrawn(questID, true)
		end
	end
end
-- What one call (or event) draws: how many layouts, and the quests drawn again in the last one.
local function Draws(action, ...)
	layouts, rows = 0, "-"
	action(...)
	WOW.Advance(0.01)
	WOW.RunTimers()
	return layouts .. ":" .. rows
end
local function Expect(name, want, action, ...)
	local got = Draws(action, ...)
	check(name, got == want, got .. " instead of " .. want)
end

------------------------------------------------------------------------------------------------------------------------
-- The three sizes of redraw
------------------------------------------------------------------------------------------------------------------------
T.Update()
Expect("R1 nothing changed: a look draws nothing", "0:-", T.CheckQuests)
WOW.objectives[2][1][1] = 1
Expect("R2 a goal moved: only its quest is drawn", "1:2", T.CheckQuests)
Expect("R3 and only once", "0:-", T.CheckQuests)
Expect("R4 a change to the list itself lays it out, drawing no quest", "1:", T.MarkChanged)
Expect("R5 many requests in a frame: one layout, of the largest size asked for", "1:123", function()
	T.CheckQuests()
	T.MarkDirty()
	T.MarkChanged()
	T.CheckQuests()
end)
local size
local update = T.Update
T.Update = function(asked)
	size = asked
	update(asked)
end
Draws(function()
	T.CheckQuests()
	T.MarkDirty()
	T.CheckQuests()
end)
check("R5b and it is the largest asked for", size == 3, size)
Draws(T.CheckQuests)
check("R5c which the next request starts over", size == 1, size)
T.Update = update

------------------------------------------------------------------------------------------------------------------------
-- The game's events
------------------------------------------------------------------------------------------------------------------------
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "SUPER_TRACKING_CHANGED", "PLAYER_MONEY",
	"UNIT_QUEST_LOG_CHANGED", "QUEST_LOG_CRITERIA_UPDATE", "SUPER_TRACKING_PATH_UPDATED" }) do
	Expect("R6 " .. event .. " with nothing new", "0:-", module.OnEvent, module, event)
end
Expect("R6b a quest accepted lays the list out", "1:", module.OnEvent, module, "QUEST_ACCEPTED", 3)
Expect("R6c and once more when the server has settled", "1:", WOW.Advance, 1)
WOW.objectives[1][1][1] = 3
Expect("R7 QUEST_LOG_UPDATE with a goal's count", "1:1", module.OnEvent, module, "QUEST_LOG_UPDATE")
Expect("R8 loot that belongs to no quest", "0:-", WOW.Fire, "BAG_UPDATE_DELAYED")
WOW.Fire("QUEST_WATCH_UPDATE", 1)
WOW.Advance(0.01)
WOW.RunTimers()
WOW.objectives[1][1][1] = 4 -- the count comes after its event
layouts = 0
WOW.Advance(0.5)
WOW.RunTimers()
WOW.Advance(0.01)
WOW.RunTimers()
check("R9 a count that comes after its event is still drawn", layouts == 1, layouts)

-- Spoken looks through all its voice packs for each quest it is asked about, so it is asked about one quest a look.
local voiced, asked = {}, 0
env.Spoken = { DressBoxButton = function() end }
env.VoiceOver = { QuestOverlayUI = { BindPlayButton = function() end, SetPlayButtonState = function() end,
	ShowsTrackerButton = function(_, questID)
		asked = asked + 1
		return voiced[questID]
	end } }
Draws(T.CheckQuests)
asked = 0
Expect("R9b Spoken has nothing new", "0:-", T.CheckQuests)
check("R9c and is asked about one quest", asked == 1, asked)
voiced[3] = true
local looks, result = 0, nil
repeat
	looks, result = looks + 1, Draws(T.CheckQuests)
until result ~= "0:-" or looks == 9
check("R9d a voice pack that comes later is found, one look for each quest at most", result == "1:3" and looks <= 3,
	result .. " after " .. looks)
env.Spoken, env.VoiceOver = nil, nil
Draws(T.CheckQuests)

------------------------------------------------------------------------------------------------------------------------
-- Everything a quest's row shows draws that row again
------------------------------------------------------------------------------------------------------------------------
local function Answer(object, name, value) -- for quest 1
	local real = object[name]
	object[name] = function(questID, ...)
		if questID == 1 then
			return value
		end
		return real and real(questID, ...)
	end
end
local log = env.C_QuestLog
env.C_QuestInfoSystem = { GetQuestClassification = function() end }
env.C_PlayerInfo = env.C_PlayerInfo or {}
env.C_PlayerInfo.GetContentDifficultyQuestForPlayer = function() end
T.Update()
for _, case in ipairs({
	{ "the title", function() Answer(log, "GetTitleForQuestID", "Late title") end },
	{ "the level", function() Answer(log, "GetQuestDifficultyLevel", 30) end },
	{ "the type letter", function() Answer(T, "TypeLetter", "d") end },
	{ "the title's colour", function() Answer(env.C_PlayerInfo, "GetContentDifficultyQuestForPlayer", 4) end },
	{ "the kind of quest", function() Answer(env.C_QuestInfoSystem, "GetQuestClassification", 2) end },
	{ "focused", function() WOW.superTracked = 1 end },
	{ "how to get there", function() Answer(log, "GetNextWaypointText", "Take the boat") end },
	{ "a goal more", function() WOW.objectives[1][2] = { 0, 1, false } end },
	{ "a goal finished", function() WOW.objectives[1][1][3] = true end },
	{ "money", function() T.RequiredMoney = function(questID) return questID == 1 and 500 or 0 end end },
	{ "another sum asked for", function() T.RequiredMoney = function(questID) return questID == 1 and 300 or 0 end end },
	{ "a timer", function() log.GetTimeAllowed = function(questID) if questID == 1 then return 300, 0 end end end },
	{ "its item", function() env.GetQuestLogSpecialItemInfo = function(index) return index == 2 and "item:1" or nil end end },
	{ "its item's picture, loaded late", function()
		env.GetQuestLogSpecialItemInfo = function(index) return index == 2 and "item:1" or nil, index == 2 and 134400 or nil end
	end },
	{ "a party member", function() Answer(Q.Party, "MemberKey", 2) end },
	{ "Spoken's button", function() Answer(T, "SpokenShows", true) end },
	{ "failed", function() Answer(log, "IsFailed", true) end },
}) do
	case[2]()
	Expect("R10 " .. case[1], "1:1", T.CheckQuests)
end
WOW.now = WOW.now + 40
log.GetTimeAllowed = function(questID)
	if questID == 1 then
		return 300, 40
	end
end
Expect("R11 a timer counting down", "0:-", T.CheckQuests)
local font = env.ObjectiveTrackerLineFont
font.GetFont = function() return "Fonts\\FRIZQT__.TTF", 14, "" end
Expect("R12 the game's text size: every row", "1:123", T.CheckQuests)
WOW.complete[1] = true
Expect("R12b the quest done", "1:1", T.CheckQuests)

------------------------------------------------------------------------------------------------------------------------
-- When a row can't be left as it is
------------------------------------------------------------------------------------------------------------------------
local drawn = module.Update
local heightless = true
module.Update = function()
	drawn()
	T.RowDrawn(2, not heightless)
end
Draws(T.MarkChanged)
heightless = false
Expect("R13 a title without a height yet (its font is loading) is drawn again", "1:2", T.CheckQuests)
module.Update = drawn
T.Update()
Expect("R13b but not once it has one", "0:-", T.CheckQuests)
T.RowDrawn("qczone:Westfall", false)
T.Update()
T.RowDrawn("qczone:Westfall", false)
T.TakeSignature()
Expect("R13c so is a zone heading, whose list is laid out again", "1:", T.CheckQuests)
Expect("R13d once", "0:-", T.CheckQuests)

-- A row whose place in the log can't be read isn't on the list either; the others are still followed.
local place = log.GetLogIndexForQuestID
local goals = env.GetNumQuestLeaderBoards
env.GetNumQuestLeaderBoards = function(logIndex)
	assert(logIndex ~= 777, "a secret value was used")
	return goals(logIndex)
end
Answer(log, "GetLogIndexForQuestID", 777)
WOW.secret[777] = true
Expect("R13e a quest's place in the log can't be read: laid out without it", "1:1", T.CheckQuests)
check("R13e2 which doesn't spoil the look", select(2, T.SignatureChanged()) == true)
WOW.objectives[2][1][1] = 0
Expect("R13f the others are still followed", "1:2", T.CheckQuests)
log.GetLogIndexForQuestID = place
Expect("R13g and back once it can be", "1:1", T.CheckQuests)

local entries = log.GetNumQuestLogEntries
log.GetNumQuestLogEntries = function()
	error("not ready")
end
Expect("R14 a log that can't be read: every row is drawn", "1:123", T.CheckQuests)
log.GetNumQuestLogEntries = entries
Expect("R14b and again once it can be", "1:", T.CheckQuests)

canDraw = false -- a quest item button is on screen in a fight
Expect("R15 in a fight, nothing new: nothing waits", "0:-", T.CheckQuests)
check("R15b", not T.waitingForCombat)
WOW.objectives[2][1][3] = true
Expect("R16 in a fight, a goal done: not drawn yet", "0:-", T.CheckQuests)
check("R16b it waits", T.waitingForCombat ~= nil)
canDraw = true
Expect("R17 and is drawn when the fight ends", "1:2", T.OnCombatEnded)
check("R17b nothing is waiting any more", not T.waitingForCombat)

-- The look once a second, for progress that came without an event.
do
	local tick, looks, look, newTicker = nil, 0, T.SignatureChanged, env.C_Timer.NewTicker
	env.C_Timer.NewTicker = function(_, run) tick = run end
	T.StartWatching()
	env.C_Timer.NewTicker = newTicker
	WOW.frames[#WOW.frames]:SetScript("OnEvent", nil)
	T.SignatureChanged = function()
		looks = looks + 1
		return look()
	end
	WOW.objectives[2][1][1] = 5
	Q.db.minimized = true
	tick()
	check("R17c it rests while the list is rolled up", looks == 0 and not T.IsDirty())
	Q.db.minimized = false
	tick()
	check("R17d and sees what is new once it is open", looks == 1 and T.IsDirty())
	T.SignatureChanged = look
	Expect("R17e which is drawn", "1:2", T.CheckQuests)
end

------------------------------------------------------------------------------------------------------------------------
-- The list's own frame: its height eases to a new size, frame by frame, and only a new width lays the quests out again
------------------------------------------------------------------------------------------------------------------------
local frames = getmetatable(env.UIParent)
local index = frames.__index
frames.__index = function(frame, key)
	if ("GetFrameLevel GetEffectiveScale GetScale GetVerticalScrollRange GetVerticalScroll GetValue GetAlpha"):find(key, 1,
		true) then
		return function() return 1 end
	elseif key == "GetThumbTexture" then
		return function() return env.UIParent end
	end
	return index(frame, key)
end
local made = #WOW.frames
Q.Frame.Create()
local scroll
for number = made + 1, #WOW.frames do
	if WOW.frames[number]._kind == "ScrollFrame" then
		scroll = WOW.frames[number]
	end
end
local resized = scroll:GetScript("OnSizeChanged")
Expect("R18 the list gets its width: every row", "1:123", resized, scroll, 260, 100)
Expect("R19 it grows taller: not drawn", "0:-", function()
	for height = 101, 130 do
		resized(scroll, 260, height)
	end
end)
Expect("R20 a new width: every row", "1:123", resized, scroll, 300, 130)

-- With a theme on the list is seen further to the left, as far as the bands go: its view would cut off the light round a focused icon.
do
	local F, at, wide = Q.Frame, {}, nil
	function scroll:SetPoint(point, x) at.view = point == "TOPLEFT" and x or at.view end
	function F.content:SetPoint(_, x) at.list = x end
	function F.content:SetWidth(width) wide = width end
	F.PlaceList(6)
	check("R20b the view goes further to the left, and the list stays where it is", at.view == -6 and at.list == 6 and F.ListReach() == 6)
	Expect("R20c and as wide as it was: nothing to draw", "0:-", resized, scroll, 306, 130)
	Expect("R20d a new width counts without what it goes further", "1:123", resized, scroll, 296, 130)
	check("R20e", wide == 290 - F.LIST_GAP, wide)
	local inUse, pending = T.ItemsInUse, F.pending
	T.ItemsInUse = function() return true end
	WOW.combat, F.pending = true, false
	F.PlaceList(9)
	check("R20f in a fight with a quest item on the list, not until it is over", F.ListReach() == 6 and at.list == 6 and F.pending)
	WOW.combat, T.ItemsInUse, F.pending = nil, inUse, pending
	F.PlaceList(0)
	check("R20g the plain tracker's view ends where the list does", at.view == 0 and at.list == 0 and F.ListReach() == 0)
	scroll.SetPoint, F.content.SetPoint, F.content.SetWidth = nil, nil, nil
	resized(scroll, 300, 130)
end

-- A width that has no room for its buttons is widened, and stays saved as it was set.
do
	local db, wide = Q.db, nil
	local width, focus = db.width, db.superFocus
	db.width, db.superFocus = 220, true
	function Q.Frame.host:SetWidth(value) wide = value end
	for number = made + 1, #WOW.frames do
		local frame = WOW.frames[number]
		if rawget(frame, "flat") and rawget(frame, "box") then -- the strip it is moved by, which has its highlight from the game
			frame.highlight = CreateFrame("Frame")
		end
	end
	local screen = GetPhysicalScreenSize
	GetPhysicalScreenSize = function() return 1920, 1080 end
	Q.Frame.Apply()
	check("R20h narrower than its buttons need", wide == 220 + Q.Frame.ExtraRight() and db.width == 220 and Q.Frame.ExtraRight() > 0, tostring(wide) .. " " .. db.width)
	db.width, db.superFocus, Q.Frame.host.SetWidth = width, focus, nil
	Q.Frame.Apply()
	GetPhysicalScreenSize = screen
end

-- A fight that begins while the list rolls up under its header. With an item button on the list the game refuses to hide
-- or resize it then, so it stays, no longer faded, and is hidden when the fight is over.
local driver -- eases everything (Q.Motion)
for _, frame in ipairs(WOW.frames) do
	driver = driver or frame:GetScript("OnUpdate") and frame
end
local function Ease(seconds)
	driver:GetScript("OnUpdate")(driver, seconds)
end
local refused, alpha = 0, 1
scroll.SetAlpha = function(_, value) alpha = value end
local set = scroll.SetShown
scroll.SetShown = function(self, shown)
	refused = refused + (WOW.combat and 1 or 0)
	set(self, shown)
end
T.ItemsInUse = function() return true end
Q.Frame.Apply = Q.Frame.Layout -- what it ends with
setContent(200, 3)
Ease(1)
Q.Frame.SetMinimized(true)
Ease(0.1)
local faded = alpha
WOW.combat = true
Ease(1)
check("R21 a fight begins while it rolls up: nothing the game refuses", refused == 0 and scroll:IsShown(), refused)
check("R21b and what can still be clicked can be seen", faded < 1 and alpha == 1, faded .. " then " .. alpha)
WOW.combat = nil
Q.Frame.OnCombatEnded()
Ease(1)
check("R22 the list is hidden when the fight is over", not scroll:IsShown())
