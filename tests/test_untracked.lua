-- Show untracked quests (Tracker.lua, Collect and Rank): off, only the watch list is drawn; on, every other quest in
-- the log follows, marked untracked, under its own zone and below the tracked quests there.

local check, ids = TEST.check, TEST.ids
local Q, T, I = TEST.Q, TEST.T, TEST.I
local Collect, Group = I.Collect, I.Group
local db = Q.db

local saved = {
	grouping = db.grouping, currentFirst = db.currentFirst, completeOrder = db.completeOrder,
	showUntracked = db.showUntracked,
}
wipe(I.Ranks())
wipe(I.goneAt)
wipe(db.zoneOf)
db.grouping, db.currentFirst, db.completeOrder = true, false, "none"
WOW.log = {
	{ title = "Westfall", isHeader = true },
	{ questID = 1 },
	{ questID = 2 },
	{ questID = 3, isHidden = true },
	{ title = "Duskwood", isHeader = true },
	{ questID = 4 },
	{ questID = 5, isTask = true },
}
WOW.watches = { 1 }
WOW.complete = {}
WOW.zone = { real = "Westfall", text = "Westfall" }
T.ReadWhere()

local function Drawn()
	local out = {}
	for _, group in ipairs(Group(Collect())) do
		out[#out + 1] = group.label .. ":" .. ids(group.quests)
	end
	return table.concat(out, " | ")
end

db.showUntracked = false
local drawn = Drawn()
check("U1 switch off: only tracked quests", drawn == "Westfall:1", drawn)

db.showUntracked = true
drawn = Drawn()
check("U2 switch on: the rest of the log joins, each in its zone", drawn == "Duskwood:4 | Westfall:1,2", drawn)

local marks = {}
for _, quest in ipairs(Collect()) do
	marks[quest.id] = quest.untracked
end
check("U3 only quests the game isn't tracking are marked", marks[1] == false and marks[2] == true and marks[4] == true)
check("U4 hidden quests and tasks stay out", marks[3] == nil and marks[5] == nil)

-- U5 an untracked quest starts below the tracked ones, so turning the switch on never shuffles them
wipe(I.Ranks())
wipe(I.goneAt)
WOW.log = {
	{ title = "Westfall", isHeader = true },
	{ questID = 1 },
	{ questID = 2 },
	{ questID = 3 },
}
WOW.watches = { 3, 1 }
db.showUntracked = false
drawn = Drawn()
check("U5a tracked order before the switch", drawn == "Westfall:3,1", drawn)
db.showUntracked = true
drawn = Drawn()
check("U5b untracked quest goes below the tracked ones", drawn == "Westfall:3,1,2", drawn)

-- U6 tracking it clears the mark and keeps its place
C_QuestLog.AddQuestWatch(2)
marks = {}
for _, quest in ipairs(Collect()) do
	marks[quest.id] = quest.untracked
end
drawn = Drawn()
check("U6 tracking it clears the mark and keeps its place", marks[2] == false and drawn == "Westfall:3,1,2", drawn)


wipe(I.Ranks())
wipe(I.goneAt)
wipe(db.zoneOf)
WOW.watches, WOW.log, WOW.complete, WOW.zone = {}, {}, {}, {}
for key, value in pairs(saved) do
	db[key] = value
end
