-- Quests from other zones (TrackerHere.lua): which quests come under the zone you're in, how long they stay there, where they stand and when the
-- game is asked. The quests and their places are those of a real log, read in the game on 26 Dec 2026.
local check, ids = TEST.check, TEST.ids

local Q, env = TEST.Client({}, function(api)
	api.ObjectiveTrackerModuleMixin = { AnchorBlock = function() end }
end)
local T, WOW, I = Q.Tracker, env.WOW, Q.Tracker._internal
local db = Q.db
local WPL, EPL, WINTER, TANARIS, STRAT, TIRISFAL = "Western Plaguelands", "Eastern Plaguelands", "Winterspring", "Tanaris", "Stratholme", "Tirisfal Glades"
WOW.maps = {
	[13] = { mapType = 2, name = "Eastern Kingdoms", parentMapID = 947 },
	[1412] = { mapType = 3, name = "Mulgore", parentMapID = 12 },
	[1420] = { mapType = 3, name = TIRISFAL, parentMapID = 13 },
	[1422] = { mapType = 3, name = WPL, parentMapID = 13 },
	[1423] = { mapType = 3, name = EPL, parentMapID = 13 },
	[1456] = { mapType = 3, name = "Thunder Bluff", parentMapID = 12 },
	[1452] = { mapType = 3, name = WINTER, parentMapID = 12 },
	[1500] = { mapType = 5, name = "A cellar in Andorhal", parentMapID = 1422 },
	[317] = { mapType = 4, name = STRAT, parentMapID = 1423 },
}
for id, info in pairs(WOW.maps) do
	info.mapID = id
end
local GAHRRON, LUCK, DARROWSHIRE, ASKING, FIRE, REPORT, DUKE, LUCKY, HOLY = 5225, 5050, 5168, 6026, 5801, 6028, 6030, 969, 5243
WOW.log = {
	{ title = WPL, isHeader = true }, { questID = GAHRRON }, { questID = LUCK },
	{ title = EPL, isHeader = true }, { questID = DARROWSHIRE }, { questID = ASKING },
	{ title = TANARIS, isHeader = true }, { questID = FIRE },
	{ title = WINTER, isHeader = true }, { questID = LUCKY }, { questID = REPORT }, { questID = DUKE },
	{ title = STRAT, isHeader = true }, { questID = HOLY },
}
WOW.watches = { GAHRRON, LUCK, DARROWSHIRE, ASKING, FIRE, LUCKY, REPORT, DUKE, HOLY }
WOW.complete = { [LUCK] = true, [FIRE] = true, [REPORT] = true, [DUKE] = true }
-- [map] = what the game says has a place on it: { quest, the map that place is in }.
local places, asked, spots = {}, 0, {}
places[1422] = { { GAHRRON, 1422 }, { LUCK, 1422 }, { DARROWSHIRE, 1500 }, { FIRE, 1422 }, { REPORT, 1422 }, { ASKING, 1420 } } -- the last one is over the border
places[1423] = { { DUKE, 1423 }, { HOLY, 1423 } } -- the second at Stratholme's door
env.C_QuestLog.GetQuestsOnMap = function(mapID)
	asked = asked + 1
	local list = {}
	for index, place in ipairs(places[mapID] or {}) do
		list[index] = { questID = place[1], x = index / 100, y = place[2] / 10000 }
		spots[index / 100 + place[2] / 10000] = place[2]
	end
	return list
end
env.C_Map.GetMapInfoAtPosition = function(_, x, y)
	return WOW.maps[spots[x + y]]
end
local instance = false
env.IsInInstance = function()
	return instance, instance and "party" or "none"
end
local function Go(name, map)
	WOW.zone = { real = name, text = name, map = map }
	T.ReadWhere()
end
-- The list as it is drawn: "Zone:own+from other zones | ...".
local function Drawn()
	T.HereVersion()
	local out = {}
	for _, group in ipairs((I.Group(I.Collect()))) do
		local own, others = {}, {}
		for _, quest in ipairs(group.quests) do
			table.insert(quest.visitor and others or own, quest)
		end
		out[#out + 1] = (group.label or "all") .. ":" .. ids(own) .. (#others > 0 and "+" .. ids(others) or "")
	end
	return table.concat(out, " | ")
end
local function Is(name, wanted)
	local drawn = Drawn()
	check(name, drawn == wanted, drawn)
end
db.completeOrder, db.questSort = "bottom", "none"

local TODAY = "Western Plaguelands:5225,5050 | Eastern Plaguelands:5168,6026 | Stratholme:5243 | Tanaris:5801 | Winterspring:969,6028,6030"
Go(WPL, 1422)
check("H1 it is on as it comes", db.alsoHere and Q.defaults.alsoHere)
db.alsoHere = false
asked = 0
Is("H1b off: every quest under its own zone", TODAY)
check("H1c and the game isn't asked", asked == 0, asked)
db.alsoHere = true
Is("H2 on: those with a place here come after the zone's own, finished ones last; one over the border doesn't",
	"Western Plaguelands:5225,5050+5168,5801,6028 | Eastern Plaguelands:6026 | Stratholme:5243 | Winterspring:969,6030")
check("H3 the heading they are under is known, and that of the others is their own", T.ShownUnder(FIRE) == Q.ZoneKey(WPL) and not T.ShownUnder(DUKE))
db.currentFirst = false
Is("H4 without Current zone first they go to your zone where that stands",
	"Eastern Plaguelands:6026 | Stratholme:5243 | Western Plaguelands:5225,5050+5168,5801,6028 | Winterspring:969,6030")
db.currentFirst, db.grouping = true, false
check("H5 without zones there is nothing to tell apart", not Drawn():find("+", 1, true) and not T.ShownUnder(FIRE), Drawn())
db.grouping = true

-- Asked only when there can be something new.
Drawn()
asked = 0
Drawn()
check("H6 nothing happened: the game isn't asked again", asked == 0, asked)
local before = T.HereVersion()
WOW.Fire("QUEST_LOG_UPDATE")
check("H6b after an event it is, and the same answer changes nothing", T.HereVersion() == before and asked == 1, asked)

-- While you're there nothing goes.
places[1422] = { { GAHRRON, 1422 } }
WOW.complete[DARROWSHIRE] = true
WOW.Fire("QUEST_POI_UPDATE")
Is("H7 a goal done here leaves its quest here", "Western Plaguelands:5225,5050+5168,5801,6028 | Eastern Plaguelands:6026 | Stratholme:5243 | Winterspring:969,6030")
places[1422] = { { ASKING, 1422 } }
WOW.Fire("QUEST_POI_UPDATE")
check("H8 one that gets a place here comes", T.HereVersion() == before + 1)
Is("H8b under the line", "Western Plaguelands:5225,5050+6026,5168,5801,6028 | Stratholme:5243 | Winterspring:969,6030")

-- The next zone.
Go(EPL, 1423)
Is("H9 across the border they are back in their own, and an unfinished dungeon quest stays in its dungeon",
	"Eastern Plaguelands:6026,5168+6030 | Stratholme:5243 | Tanaris:5801 | Western Plaguelands:5225,5050 | Winterspring:969,6028")
WOW.complete[HOLY] = true
Is("H10 finished, it comes to where it is handed in",
	"Eastern Plaguelands:6026,5168+6030,5243 | Tanaris:5801 | Western Plaguelands:5225,5050 | Winterspring:969,6028")
instance = true
Go(STRAT, 317)
Is("H11 in the dungeon the headings alone decide",
	"Stratholme:5243 | Eastern Plaguelands:6026,5168 | Tanaris:5801 | Western Plaguelands:5225,5050 | Winterspring:969,6028,6030")
instance = false

-- A zone none of your quests are listed under.
places[1420] = { { FIRE, 1420 } }
Go(TIRISFAL, 1420)
Is("H12 a zone with only quests from others gets a heading, first in the list",
	"Tirisfal Glades:+5801 | Eastern Plaguelands:6026,5168 | Stratholme:5243 | Western Plaguelands:5225,5050 | Winterspring:969,6028,6030")
T.zoneNames = { Q.ZoneKey(TIRISFAL), Q.ZoneKey(EPL) }
check("H12b which is the zone you're in, for the zone tools too", T.CurrentZone() == Q.ZoneKey(TIRISFAL))
places[1420] = {}
Go(WPL, 1422)
Go(TIRISFAL, 1420)
Is("H13 and none without any", "Eastern Plaguelands:6026,5168 | Stratholme:5243 | Tanaris:5801 | Western Plaguelands:5225,5050 | Winterspring:969,6028,6030")

-- A city, whose edge the game gives to the zone round it.
places[1456] = { { FIRE, 1412 }, { REPORT, 1456 } }
Go("Thunder Bluff", 1456)
Is("H13b all on a city's map is in the city, also what the game gives to the zone round it",
	"Thunder Bluff:+5801,6028 | Eastern Plaguelands:6026,5168 | Stratholme:5243 | Western Plaguelands:5225,5050 | Winterspring:969,6030")
Go(TIRISFAL, 1420)

-- The game's border is a little off: a quest stays under its own zone when that is within 200 yards of its place. Places and sizes as the game gave
-- them on 1 Jan 2027, its border here a straight line at 0.72 of Westfall's map (3,500 by 2,333 yards).
do
	local DUSKWOOD, WESTFALL, OTHERS = "Duskwood", "Westfall", WOW.log
	local SVEN, TOTEM, HERMIT, DEFIAS, MAIL, SNUCK, INNER = 164, 101, 165, 166, 6281, 9001, 9002
	WOW.maps[1431] = { mapID = 1431, mapType = 3, name = DUSKWOOD, parentMapID = 13 }
	WOW.maps[1436] = { mapID = 1436, mapType = 3, name = WESTFALL, parentMapID = 13 }
	WOW.log = {
		{ title = DUSKWOOD, isHeader = true }, { questID = SVEN }, { questID = TOTEM }, { questID = HERMIT }, { questID = SNUCK }, { questID = INNER },
		{ title = TANARIS, isHeader = true }, { questID = DEFIAS }, { questID = MAIL },
	}
	WOW.watches = { SVEN, TOTEM, HERMIT, SNUCK, INNER, DEFIAS, MAIL }
	local spot = { [SVEN] = { 0.684, 0.399 }, [TOTEM] = { 0.700, 0.664 }, [HERMIT] = { 0.841, 0.378 }, [DEFIAS] = { 0.563, 0.475 }, [MAIL] = { 0.69, 0.5 },
		[SNUCK] = { 0.42, 0.82 }, [INNER] = { 0.64, 0.5 } } -- the last one 280 yards inside
	local GetQuests, GetInfo = env.C_QuestLog.GetQuestsOnMap, env.C_Map.GetMapInfoAtPosition
	env.C_QuestLog.GetQuestsOnMap = function(map)
		local list = {}
		for _, id in ipairs(map == 1436 and WOW.watches or {}) do
			list[#list + 1] = { questID = id, x = spot[id][1], y = spot[id][2] }
		end
		return list
	end
	env.C_Map.GetMapInfoAtPosition = function(_, x)
		return WOW.maps[x < 0.72 and 1436 or 1431]
	end
	env.C_Map.GetMapWorldSize = function()
		return 3500, 2333
	end
	Go(WESTFALL, 1436)
	Is("H13c at the border a quest stays in the zone the log has it in; one well inside yours comes, and so does one filed under neither",
		"Westfall:+9001,9002,166,6281 | Duskwood:164,101,165")
	local was = T.HereVersion()
	spot[TOTEM] = { 0.5, 0.5 }
	WOW.Fire("QUEST_POI_UPDATE")
	check("H13d its next goal well inside: the list is drawn again", T.HereVersion() == was + 1)
	Is("H13d2 and it comes", "Westfall:+101,9001,9002,166,6281 | Duskwood:164,165")
	spot[TOTEM] = { 0.700, 0.664 }
	WOW.Fire("QUEST_POI_UPDATE")
	Is("H13e and stays until you leave", "Westfall:+101,9001,9002,166,6281 | Duskwood:164,165")
	env.C_Map.GetMapWorldSize = function()
		error("no answer")
	end
	Go(TIRISFAL, 1420)
	Go(WESTFALL, 1436)
	Is("H13f without the map's size the game's border alone decides", "Westfall:+164,101,9001,9002,166,6281 | Duskwood:165")
	env.C_Map.GetMapWorldSize = function()
		return 3500, 2333
	end
	env.C_Map.GetMapInfoAtPosition = function(_, _, y)
		return WOW.maps[y < 0.5 and 1436 or 1431]
	end
	WOW.watches, spot[SVEN], spot[INNER] = { SVEN, INNER }, { 0.3, 0.436 }, { 0.3, 0.38 } -- 150 and 280 yards north of it
	Go(TIRISFAL, 1420)
	Go(WESTFALL, 1436)
	Is("H13g a border that runs the other way is as far off in yards", "Westfall:+9002 | Duskwood:164")
	env.C_Map.GetMapWorldSize, env.C_QuestLog.GetQuestsOnMap, env.C_Map.GetMapInfoAtPosition = nil, GetQuests, GetInfo
	WOW.log = OTHERS
	WOW.watches = { GAHRRON, LUCK, DARROWSHIRE, ASKING, FIRE, LUCKY, REPORT, DUKE, HOLY }
	Go(TIRISFAL, 1420)
end

-- What the game won't say.
WOW.complete[DARROWSHIRE] = nil
places[1422] = { { DARROWSHIRE, 1422 } }
Go(WPL, 1422)
WOW.secret[DARROWSHIRE] = true
check("H14 a secret quest isn't read, and nothing breaks", pcall(T.HereVersion) and not Drawn():find("+", 1, true))
WOW.secret[DARROWSHIRE] = nil
env.C_QuestLog.GetQuestsOnMap = function()
	error("no answer")
end
WOW.Fire("QUEST_LOG_UPDATE")
check("H15 nor when the game fails", pcall(Drawn) and Drawn():find("Western Plaguelands:5225,5050 |", 1, true) == 1, Drawn())
env.C_QuestLog.GetQuestsOnMap = nil
WOW.Fire("QUEST_LOG_UPDATE")
check("H15b or hasn't got the call", pcall(Drawn))
WOW.maps[1422].mapType = 2
Go(WPL, 1422)
check("H16 a map that is no zone's: today's list", pcall(Drawn) and not Drawn():find("+", 1, true))
WOW.maps[1422].mapType = 3

------------------------------------------------------------------------------------------------------------------------
-- Where they stand: the line has room over the first of them, and there is one only where there is something to tell them from
------------------------------------------------------------------------------------------------------------------------
places[1422] = { { FIRE, 1422 }, { REPORT, 1422 } }
env.C_QuestLog.GetQuestsOnMap = function(mapID)
	local list = {}
	for index, place in ipairs(places[mapID] or {}) do
		list[index] = { questID = place[1], x = index / 100, y = place[2] / 10000 }
		spots[index / 100 + place[2] / 10000] = place[2]
	end
	return list
end
Go(EPL, 1423)
Go(WPL, 1422)
local gaps, line = {}, nil
T.StyleZone = function(block, group)
	block.qcZone = group.name
end
T.FocusModeOn = function() return false end
-- As Blizzard's module does it: a row still fading after its quest was handed in goes in before the next one is added (`held`: the id it goes before).
local held, heldRow
local module = { WatchMoney = function() end, AnchorBlock = I.AnchorBlock }
function module:GetNextBlockAnchoring()
	return self.lastBlock, self.lastBlock and self.fromBlockOffsetY or self.fromHeaderOffsetY
end
local function Add(self, block)
	local offset = self:AnchorBlock(block)
	gaps[block.id] = -offset
	if T.StartsVisitors(self.lastBlock, block) then
		line = block.id
	end
	self.lastBlock = block
end
function module:LayoutBlock(block)
	if held == block.id then
		Add(self, heldRow)
	end
	Add(self, block)
	return true
end
function module:GetBlock(id)
	return { id = id }
end
function module:QCQuest(quest)
	return self:LayoutBlock({ id = quest.id, qcVisitor = quest.visitor })
end
local function Lay()
	T.HereVersion()
	wipe(gaps)
	line, module.lastBlock = nil, nil
	I.LayoutContents(module)
end
Lay()
local usual = Q.Frame.Spacing().quest
check("H17 the first of them has the line and its room, the next stands as close as any", line == FIRE and gaps[FIRE] == usual + T.ALSO_ROOM
	and gaps[REPORT] == usual and gaps[LUCK] == usual, tostring(line) .. " " .. tostring(gaps[FIRE]) .. " " .. tostring(gaps[REPORT]))
held, heldRow = REPORT, { id = "gone", qcVisitor = true }
places[1422] = { { REPORT, 1422 } }
Go(EPL, 1423)
Go(WPL, 1422)
Lay()
check("H17b the first is handed in: while it fades the line stays over it, with its room once", line == "gone" and gaps.gone == usual + T.ALSO_ROOM and gaps[REPORT] == usual,
	tostring(line) .. " " .. tostring(gaps.gone) .. " " .. tostring(gaps[REPORT]))
heldRow = { id = "gone" }
Lay()
check("H17c the zone's last own one is: it keeps its place", line == REPORT and gaps.gone == usual and gaps[REPORT] == usual + T.ALSO_ROOM,
	tostring(line) .. " " .. tostring(gaps.gone) .. " " .. tostring(gaps[REPORT]))
held = nil
places[1422] = { { FIRE, 1422 }, { REPORT, 1422 } }
WOW.Fire("QUEST_POI_UPDATE")
db.collapsed[Q.ZoneKey(WPL)] = true
Lay()
check("H18 they fold with your zone, and the line with them", line == nil and gaps[FIRE] == nil and gaps[DUKE] ~= nil, tostring(line))
db.collapsed[Q.ZoneKey(WPL)] = nil

-- The zone's menu is about what is shown under its heading.
local function Tracked(name)
	return ids((function()
		local out = {}
		for _, id in ipairs((T.ZoneQuests(name))) do
			out[#out + 1] = { id = id }
		end
		return out
	end)())
end
check("H18b the menu of your zone takes them in, that of their own leaves them out", Tracked(WPL):find(tostring(REPORT)) and Tracked(WPL):find(tostring(LUCK))
	and not Tracked(WINTER):find(tostring(REPORT)) and Tracked(WINTER):find(tostring(DUKE)), Tracked(WPL) .. " / " .. Tracked(WINTER))

local searching, needle = true, "winterspring"
T.SearchActive = function() return searching end
T.Matches = function(text)
	return text:lower():find(needle, 1, true) ~= nil
end
T.QuestMatches = function() return false end
db.searchZones = true
Lay()
check("H19 a search for its own zone's name finds one, and alone it needs no line", gaps[REPORT] and not gaps[FIRE] and gaps[LUCKY] and line == nil, tostring(line))
needle = "western plague"
Lay()
check("H19b so does your zone's, which finds all under it", gaps[REPORT] and gaps[FIRE] and not gaps[LUCKY] and line == FIRE, tostring(line))
db.alsoHere, searching = false, false
Lay()
check("H20 off again: no line and no room", line == nil and gaps[FIRE] and gaps[FIRE] < usual + T.ALSO_ROOM and Tracked(WINTER):find(tostring(REPORT)), tostring(gaps[FIRE]))

-- In the game a snapped line of one screen pixel is missing at some places (docs/agents/quirks.md), so it isn't snapped, and whole pixels high.
local wrong, Create = {}, env.CreateFrame
env.CreateFrame = function(...)
	local frame = Create(...)
	local Texture = frame.CreateTexture
	frame.CreateTexture = function(...)
		local texture = Texture(...)
		texture.SetSnapToPixelGrid = function(_, on)
			texture.snapped = on
		end
		texture.SetHeight = function(_, height)
			texture.high = height
		end
		return texture
	end
	return frame
end
for _, screen in ipairs({ 768, 1080, 1440, 2160 }) do
	env.GetPhysicalScreenSize = function()
		return screen * 16 / 9, screen
	end
	local drawn = T.NewAlsoLine(env.UIParent)
	drawn.GetEffectiveScale = function()
		return 0.64
	end
	drawn:Draw()
	for _, texture in ipairs(drawn.sides) do
		local pixels = texture.high * T.PixelsPerUnit(drawn)
		if texture.snapped ~= false or pixels < 0.999 or math.abs(pixels - math.floor(pixels + 0.5)) > 0.001 then
			wrong[#wrong + 1] = screen .. ": " .. pixels
		end
	end
end
check("H21 its line is whole screen pixels high, and not snapped", #wrong == 0, table.concat(wrong, ", "))

-- The colours of its words and its line, by theme, and the pixel more beside the words.
local Grade, line = Q.Paint.Grade, T.NewAlsoLine(env.UIParent)
line.GetEffectiveScale = function()
	return 0.64
end
local function Hex(r, g, b)
	return ("%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
end
wrong = {}
for theme, wanted in pairs({ original = "ede6d6 d9b04a", framed = "ede6d6 d9b04a", adventurer = "ede6d6 d9b04a", thunder = "fffbe6 fffbe6", darnassus = "f6f0fe f6f0fe" }) do
	local words, near
	line.words.SetTextColor = function(_, ...)
		words = Hex(...)
	end
	near = {}
	Q.Paint.Grade = function(_, _, r, g, b, left, _, _, _, right)
		near[#near + 1] = Hex(r, g, b) .. left .. right
	end
	Q.WithLook(Q.Resolve(theme), line.Draw, line)
	local rule = wanted:sub(8)
	local drawn = words .. " " .. table.concat(near, " ")
	if drawn ~= wanted:sub(1, 7) .. ("%s01 %s10 %s01 %s10"):gsub("%%s", rule) then
		wrong[#wrong + 1] = theme .. ": " .. drawn
	end
end
Q.Paint.Grade = Grade
check("H22 words in the numbers' white and a line in the zones' colour, strongest beside them; two themes have both in their title's colour", #wrong == 0, table.concat(wrong, ", "))
line:Draw()
local sides = line.sides
check("H23 beside the words it is one screen pixel thicker", #sides == 4 and math.abs(sides[3].high * T.PixelsPerUnit(line) - 1) < 0.001 and sides[4].high == sides[3].high, tostring(sides[3] and sides[3].high))

-- Under the mouse the words say what they are, and that is all: they are nothing to click.
local scripts, hears, clicks, said = {}, nil, nil, {}
env.CreateFrame = function(kind, ...)
	local frame = Create(kind, ...)
	frame.SetScript = function(_, script, run)
		scripts[script] = run
	end
	frame.EnableMouse = function(_, on)
		hears, clicks = on, on
	end
	frame.SetMouseClickEnabled = function(_, on)
		clicks = on
	end
	return frame
end
local Tip = env.GameTooltip
env.GameTooltip = setmetatable({ AddLine = function(_, words) said[#said + 1] = words end, SetText = function(_, words) said[#said + 1] = words end },
	{ __index = function() return function() end end })
local above, first = env.CreateFrame("Frame"), env.CreateFrame("Frame")
above.nextBlock, first.qcVisitor = first, true
for _, block in ipairs({ above, first }) do
	block.GetFrameLevel = function() return 1 end
end
T.PixelsPerUnit = function() return 1 end -- the last test here
T.PlaceAlso(above)
scripts.OnEnter()
env.GameTooltip = Tip
check("H24 the mouse on it says what it is, and a click does nothing", #said == 2 and said[1] == "Also here" and not said[2]:lower():find("click") and hears and clicks == false
	and scripts.OnClick == nil and scripts.OnMouseUp == nil and scripts.OnMouseDown == nil, table.concat(said, " | "))
