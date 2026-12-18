-- Right-click a zone heading (TrackerZones.lua, T.OpenZoneMenu): track or untrack every quest in the zone. Covers which
-- quests belong to the zone (Tracker.lua, T.ZoneQuests), the game's limit and the menu's entries.

local check = TEST.check
local Q, T, I = TEST.Q, TEST.T, TEST.I
local db = Q.db
local saved = {
	max = T.MAX_WATCHES, openMenu = Q.Frame.OpenMenu, toggleZone = T.ToggleZone, showUntracked = db.showUntracked,
	util = QuestUtil, add = C_QuestLog.AddQuestWatch, remove = C_QuestLog.RemoveQuestWatch,
}

local function Setup(...)
	WOW.log = {
		{ title = "Westfall", isHeader = true },
		{ questID = 1 },
		{ questID = 2 },
		{ questID = 3 },
		{ questID = 4, isHidden = true },
		{ questID = 5, isTask = true },
		{ title = "Duskwood", isHeader = true },
		{ questID = 6 },
	}
	WOW.watches = { ... }
end
local function Watches()
	return table.concat(WOW.watches, ",")
end

-- Opens the zone's menu and returns its entries: "Track zone | Untrack zone", "(off)" after a greyed-out one.
local title, entries, run
local function Menu(zone)
	title, entries, run = nil, {}, {}
	I.ClickHeader({ qcZone = zone }, "RightButton")
	return table.concat(entries, " | ")
end

local function Run()
	Q.Frame.OpenMenu = function(owner, generator)
		generator(owner, {
			CreateTitle = function(_, text)
				title = text
			end,
			CreateButton = function(_, text, onClick)
				local index = #entries + 1
				entries[index], run[text] = text, onClick
				return {
					SetEnabled = function(_, on)
						entries[index] = text .. (on and "" or " (off)")
					end,
				}
			end,
		})
	end
	local folded
	T.ToggleZone = function(name)
		folded = name
	end
	db.showUntracked = false

	Setup(2, 6)
	local tracked, untracked = T.ZoneQuests("Westfall")
	check("M1 the zone's quests, hidden quests and tasks left out", table.concat(tracked, ",") == "2"
		and table.concat(untracked, ",") == "1,3", table.concat(tracked, ",") .. " / " .. table.concat(untracked, ","))

	local menu = Menu("Westfall")
	check("M2 some tracked: both entries, under the zone's name", menu == "Track zone | Untrack zone" and title == "Westfall", menu)
	check("M3 a right-click doesn't fold the zone", folded == nil, folded)
	run["Track zone"]()
	check("M4 Track zone: the rest join in quest log order, others untouched", Watches() == "1,3,2,6", Watches())
	menu = Menu("Westfall")
	check("M5 all tracked: only Untrack zone", menu == "Untrack zone", menu)
	run["Untrack zone"]()
	check("M6 Untrack zone: only this zone's quests leave", Watches() == "6", Watches())
	menu = Menu("Westfall")
	check("M7 none tracked: only Track zone", menu == "Track zone", menu)

	T.MAX_WATCHES = 3
	WOW.printed = {}
	run["Track zone"]()
	check("M8 near the game's limit: as many as fit", Watches() == "1,2,6", Watches())
	check("M9 and chat says how many", #WOW.printed == 1 and WOW.printed[1]:find("2 of 3", 1, true) ~= nil, WOW.printed[1])
	menu = Menu("Westfall")
	check("M10 at the limit: Track zone is greyed out and says why", menu == "Track zone (3 already tracked) (off) | Untrack zone", menu)

	I.ClickHeader({ qcZone = "Westfall" }, "LeftButton")
	check("M11 a left-click still folds the zone", folded == "Westfall", folded)

	T.MAX_WATCHES = saved.max
	Setup(2, 4, 6)
	T.UntrackZone("Westfall")
	check("M12 bulk untracking leaves a hidden watch alone", Watches() == "4,6", Watches())
	T.TrackZone("Westfall")
	check("M13 bulk tracking also leaves it alone", Watches() == "1,2,3,4,6", Watches())
	Menu("Westfall")
	local untrack = run["Untrack zone"]
	QuestUtil = { CanRemoveQuestWatch = function() return false end }
	untrack()
	check("M14 permission lost after opening the menu", Watches() == "1,2,3,4,6", Watches())
	check("M15 nothing allowed: no empty popup", Menu("Westfall") == "" and title == nil, title)
	Setup(2, 6)
	check("M16 can still track if removal is blocked", Menu("Westfall") == "Track zone")
	QuestUtil = saved.util
	check("M17 a stale zone heading has no menu", Menu("Missing") == "" and title == nil, title)

	Setup(6)
	C_QuestLog.AddQuestWatch = function(id)
		if id == 2 then
			return false
		end
		return saved.add(id)
	end
	WOW.printed = {}
	T.TrackZone("Westfall")
	local msg = WOW.printed[1] or ""
	check("M18 silent rejection: actual count, no limit warning", Watches() == "1,3,6" and #WOW.printed == 1
		and msg:find("2 of 3", 1, true) and not msg:find("at most", 1, true), msg)
	Setup(1, 2, 6)
	C_QuestLog.RemoveQuestWatch = function(id)
		if id == 1 then return false end
		return saved.remove(id)
	end
	WOW.printed = {}
	T.UntrackZone("Westfall")
	check("M19 a refused removal doesn't stop the rest", Watches() == "1,6" and (WOW.printed[1] or ""):find("1 of 2", 1, true))
end

local ok, err = pcall(Run)
QuestUtil, C_QuestLog.AddQuestWatch, C_QuestLog.RemoveQuestWatch = saved.util, saved.add, saved.remove
T.MAX_WATCHES, Q.Frame.OpenMenu, T.ToggleZone = saved.max, saved.openMenu, saved.toggleZone
db.showUntracked = saved.showUntracked
if not ok then
	error(err, 0)
end
