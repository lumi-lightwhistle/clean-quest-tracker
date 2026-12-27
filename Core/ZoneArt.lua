-- Clean Quest Tracker: what of each zone's map a theme shows on its heading and behind its quests (UI/FrameMap.lua draws it). The
-- maps are the client's own, by map ID, and a dungeon's or raid's painting is the one from the game's Adventure Guide. A battleground, and a
-- new place with no painting there, has a picture (PICTURES in UI/FrameMap.lua). A zone that isn't here has a plain band.

local _, Q = ...

------------------------------------------------------------------------------------------------------------------------
-- By area ID (Core/ZoneNames.lua). A well-known place of each, named after it here, stands about 72% across its heading, so between
-- the zone's name and its count. x: the pixel of the map that the heading starts at; one below 0 starts left of the map's edge.
-- y: the pixel down it, or down the painting, that is at the heading's middle; behind the quests it goes on from the heading's foot.
-- from: how far across the heading the map starts, where a neighbour's name would show first. turned: the painting mirrored, so what
-- there is to see is at the right.
--
-- head, quests: how light the map is there, 0 to 1: every zone is drawn as light as the next (FrameTheme.lua). For a new zone, or
-- another place on one, take the mean brightness of the explored map: of 54 rows round y, from 250 pixels past x to its right end; and of
-- the 230 rows under those, all across.
------------------------------------------------------------------------------------------------------------------------
local ART = {
	-- Eastern Kingdoms
	[36] = { map = 1416, x = -72, y = 337, head = 0.53, quests = 0.44 }, -- Alterac Mountains: Ruins of Alterac
	[45] = { map = 1417, x = 318, y = 272, head = 0.46, quests = 0.46 }, -- Arathi Highlands: Hammerfall
	[3] = { map = 1418, x = -333, y = 302, head = 0.45, quests = 0.42 }, -- Badlands: Kargath
	[4] = { map = 1419, x = 156, y = 368, head = 0.42, quests = 0.44 }, -- Blasted Lands: The Dark Portal
	[46] = { map = 1428, x = 230, y = 255, head = 0.33, quests = 0.33 }, -- Burning Steppes: Ruins of Thaurissan
	[41] = { map = 1430, x = 175, y = 442, head = 0.42, quests = 0.39, from = 0.56 }, -- Deadwind Pass: The Vice
	[1] = { map = 1426, x = 27, y = 333, head = 0.64, quests = 0.47 }, -- Dun Morogh: Kharanos
	[10] = { map = 1431, x = 324, y = 288, head = 0.52, quests = 0.50, from = 0.34 }, -- Duskwood: Darkshire
	[139] = { map = 1423, x = 91, y = 355, head = 0.40, quests = 0.37 }, -- Eastern Plaguelands: Corin's Crossing
	[12] = { map = 1429, x = -3, y = 453, head = 0.50, quests = 0.45 }, -- Elwynn Forest: Goldshire
	[267] = { map = 1424, x = 65, y = 381, head = 0.48, quests = 0.47 }, -- Hillsbrad Foothills: Southshore
	[47] = { map = 1425, x = -269, y = 342, head = 0.44, quests = 0.40 }, -- The Hinterlands: Aerie Peak
	[1537] = { map = 1455, x = 60, y = 296, head = 0.49, quests = 0.47 }, -- Ironforge: The Great Forge
	[38] = { map = 1432, x = -76, y = 341, head = 0.51, quests = 0.45 }, -- Loch Modan: Thelsamar
	[44] = { map = 1433, x = -200, y = 309, head = 0.49, quests = 0.46 }, -- Redridge Mountains: Lakeshire
	[51] = { map = 1427, x = 123, y = 301, head = 0.38, quests = 0.40 }, -- Searing Gorge: The Cauldron
	[130] = { map = 1421, x = -3, y = 258, head = 0.50, quests = 0.48 }, -- Silverpine Forest: The Sepulcher
	[1519] = { map = 1453, x = 95, y = 347, head = 0.48, quests = 0.46 }, -- Stormwind City: Cathedral Square
	[33] = { map = 1434, x = -158, y = 512, head = 0.43, quests = 0.39 }, -- Stranglethorn Vale: Booty Bay
	[8] = { map = 1435, x = 27, y = 354, head = 0.41, quests = 0.42 }, -- Swamp of Sorrows: Stonard
	[85] = { map = 1420, x = 173, y = 361, head = 0.54, quests = 0.49 }, -- Tirisfal Glades: Brill
	[1497] = { map = 1458, x = 230, y = 292, head = 0.50, quests = 0.48 }, -- Undercity: its heart
	[28] = { map = 1422, x = 12, y = 464, head = 0.47, quests = 0.40 }, -- Western Plaguelands: Ruins of Andorhal
	[40] = { map = 1436, x = 113, y = 337, head = 0.57, quests = 0.53, from = 0.42 }, -- Westfall: Sentinel Hill
	[11] = { map = 1437, x = -347, y = 396, head = 0.43, quests = 0.39 }, -- Wetlands: Menethil Harbor
	-- Kalimdor
	[331] = { map = 1440, x = -64, y = 346, head = 0.47, quests = 0.43 }, -- Ashenvale: Astranaar
	[16] = { map = 1447, x = 158, y = 391, head = 0.48, quests = 0.40 }, -- Azshara: Bay of Storms
	[17] = { map = 1413, x = 79, y = 176, head = 0.52, quests = 0.47 }, -- The Barrens: Crossroads
	[148] = { map = 1439, x = -45, y = 313, head = 0.49, quests = 0.47 }, -- Darkshore: Auberdine
	[1657] = { map = 1457, x = -38, y = 521, head = 0.51, quests = 0.46 }, -- Darnassus: Temple of the Moon
	[405] = { map = 1443, x = 82, y = 394, head = 0.49, quests = 0.45 }, -- Desolace: Kodo Graveyard
	[14] = { map = 1411, x = 119, y = 304, head = 0.45, quests = 0.42 }, -- Durotar: Razor Hill
	[15] = { map = 1445, x = 242, y = 322, head = 0.45, quests = 0.43 }, -- Dustwallow Marsh: Theramore Isle
	[361] = { map = 1448, x = 3, y = 317, head = 0.47, quests = 0.43 }, -- Felwood: Bloodvenom Falls
	[357] = { map = 1444, x = -114, y = 323, head = 0.46, quests = 0.41 }, -- Feralas: Feathermoon Stronghold
	[493] = { map = 1450, x = 48, y = 276, head = 0.46, quests = 0.43 }, -- Moonglade: Nighthaven
	[215] = { map = 1412, x = 80, y = 435, head = 0.50, quests = 0.49 }, -- Mulgore: Bloodhoof Village
	[1637] = { map = 1454, x = 45, y = 333, head = 0.51, quests = 0.50 }, -- Orgrimmar: The Cleft of Shadow
	[1377] = { map = 1451, x = 79, y = 245, head = 0.63, quests = 0.55 }, -- Silithus: Cenarion Hold
	[406] = { map = 1442, x = 26, y = 365, head = 0.43, quests = 0.41 }, -- Stonetalon Mountains: Sun Rock Retreat
	[440] = { map = 1446, x = 77, y = 200, head = 0.63, quests = 0.55, from = 0.31 }, -- Tanaris: Gadgetzan
	[141] = { map = 1438, x = 95, y = 409, head = 0.49, quests = 0.42 }, -- Teldrassil: Dolanaar
	[400] = { map = 1441, x = 24, y = 359, head = 0.45, quests = 0.46 }, -- Thousand Needles: Freewind Post
	[1638] = { map = 1456, x = 339, y = 194, head = 0.48, quests = 0.43 }, -- Thunder Bluff: The Elder Rise
	[490] = { map = 1449, x = 91, y = 101, head = 0.44, quests = 0.41 }, -- Un'Goro Crater: Marshal's Refuge
	[618] = { map = 1452, x = 183, y = 239, head = 0.57, quests = 0.44 }, -- Winterspring: Everlook
	-- WoW Forever's own
	[616] = { map = 2482, x = 95, y = 390, head = 0.47, quests = 0.43 }, -- Mount Hyjal: Shrine of Aviana
	[16591] = { map = 2548, x = 37, y = 388, head = 0.45, quests = 0.42 }, -- Riverglades: Sunnyglade
	[16651] = { map = 2652, x = 63, y = 554, head = 0.45, quests = 0.39 }, -- Shen'dralas: Shen'dralas
	[16593] = { map = 2521, x = 212, y = 547, head = 0.42, quests = 0.47 }, -- Zephras Isle: Valanaar
	-- Dungeons and raids
	[2437] = { painting = "RagefireChasm", y = 174, head = 0.25, quests = 0.21 }, -- Ragefire Chasm: fire under the rocks
	[718] = { painting = "WailingCaverns", y = 102, head = 0.26, quests = 0.26 }, -- Wailing Caverns: the waterfall
	[1581] = { painting = "Deadmines", y = 86, head = 0.40, quests = 0.48, turned = true }, -- The Deadmines: the ship's mast
	[209] = { painting = "ShadowfangKeep", y = 92, head = 0.20, quests = 0.24 }, -- Shadowfang Keep: its lit windows
	[719] = { painting = "BlackfathomDeeps", y = 59, head = 0.33, quests = 0.32 }, -- Blackfathom Deeps: blue light in the deep
	[717] = { painting = "TheStockade", y = 106, head = 0.17, quests = 0.14 }, -- The Stockade: light through the bars
	[721] = { painting = "Gnomeregan", y = 119, head = 0.36, quests = 0.33 }, -- Gnomeregan: its great boiler
	[491] = { painting = "RazorfenKraul", y = 72, head = 0.32, quests = 0.30 }, -- Razorfen Kraul: a watchtower in the thorns
	[796] = { painting = "ScarletMonastery", y = 112, head = 0.34, quests = 0.25 }, -- Scarlet Monastery: the cathedral
	[722] = { painting = "RazorfenDowns", y = 86, head = 0.26, quests = 0.22 }, -- Razorfen Downs: light through the thorns
	[1337] = { painting = "Uldaman", y = 86, head = 0.29, quests = 0.23 }, -- Uldaman: a carved queen
	[1176] = { painting = "ZulFarrak", y = 132, head = 0.25, quests = 0.28 }, -- Zul'Farrak: a torch on the gate
	[2100] = { painting = "Maraudon", y = 16, head = 0.47, quests = 0.44, turned = true }, -- Maraudon: glowing pods
	[1477] = { painting = "SunkenTemple", y = 114, head = 0.36, quests = 0.30 }, -- The Temple of Atal'Hakkar: a candle by the door
	[1584] = { painting = "BlackrockDepths", y = 70, head = 0.30, quests = 0.33, turned = true }, -- Blackrock Depths: the stone face
	[1583] = { painting = "BlackrockSpire", y = 64, head = 0.21, quests = 0.20, turned = true }, -- Blackrock Spire: an orc's eyes
	[2017] = { painting = "Stratholme", y = 72, head = 0.22, quests = 0.19, turned = true }, -- Stratholme: a burning window
	[2057] = { painting = "Scholomance", y = 76, head = 0.19, quests = 0.16, turned = true }, -- Scholomance: the chandelier
	[2557] = { painting = "DireMaul", y = 119, head = 0.48, quests = 0.34, turned = true }, -- Dire Maul: the white hall
	[16074] = { painting = "Karazhan", y = 154, head = 0.26, quests = 0.21 }, -- Karazhan Crypts: a tower with its lamps lit
	[2717] = { painting = "MoltenCore", y = 96, head = 0.24, quests = 0.38, turned = true }, -- Molten Core: a plume of fire
	[2677] = { painting = "BlackwingLair", y = 139, head = 0.32, quests = 0.19, turned = true }, -- Blackwing Lair: the barred forge
	[1977] = { painting = "ZulGurub", y = 86, head = 0.31, quests = 0.33 }, -- Zul'Gurub: the rope bridge
	[3429] = { painting = "RuinsofAhnQiraj", y = 114, head = 0.21, quests = 0.24, turned = true }, -- Ruins of Ahn'Qiraj: a qiraji
	[3428] = { painting = "TempleofAhnQiraj", y = 74, head = 0.28, quests = 0.31, turned = true }, -- Ahn'Qiraj: the prophet
	[3456] = { painting = "Naxxramas", y = 122, head = 0.22, quests = 0.29, turned = true }, -- Naxxramas: a spider
	[2159] = { button = "Onyxia", y = 26, head = 0.32, quests = 0.30 }, -- Onyxia's Lair: herself
	-- Battlegrounds
	[2597] = { banner = "AlteracValley", y = 28, head = 0.22, quests = 0.17 }, -- Alterac Valley: the orc
	[3277] = { cut = 1, y = 95, head = 0.43, quests = 0.50 }, -- Warsong Gulch: an orc makes off with the flag
	[3358] = { cut = 2, y = 49, head = 0.30, quests = 0.25 }, -- Arathi Basin: the farm on its hill
	[16606] = { cut = 3, y = 51, head = 0.39, quests = 0.49 }, -- Darkspear Islands: a zeppelin over the gate
	[16653] = { banner = "Gilneas", y = 28, head = 0.35, quests = 0.18 }, -- Battle for Gilneas: the lighthouse
	-- WoW Forever's own dungeons, from their loading screens
	[16544] = { cut = 4, y = 36, head = 0.54, quests = 0.55 }, -- City of Dalaran: the Violet Citadel
	[16611] = { cut = 5, y = 94, head = 0.27, quests = 0.38 }, -- Ruins of Lordaeron: the gate
	[16919] = { cut = 6, y = 77, head = 0.41, quests = 0.38 }, -- The Hall of Thanes: a lantern
	[16732] = { cut = 7, y = 99, head = 0.34, quests = 0.25 }, -- Excavation Site: Wetlands: a barrel on its cart
	-- Not open yet, and their loading screens still locked (26 Dec 2026): the Adventure Guide's picture for a dungeon with none
	[16550] = { button = "Default", y = 32, head = 0.17, quests = 0.17 }, -- The Drowned City
	[16667] = { button = "Default", y = 32, head = 0.17, quests = 0.17 }, -- The Shaper's Terrace
	[16842] = { button = "Default", y = 32, head = 0.17, quests = 0.17 }, -- Krol'dok Stronghold
	[16870] = { button = "Default", y = 32, head = 0.17, quests = 0.17 }, -- Archimonde's Fall
	[16871] = { button = "Default", y = 32, head = 0.17, quests = 0.17 }, -- The Barrow Deeps
}

-- Smaller places that the quest log has a heading for: the zone they are in. The game's own parent areas, for two names of one place
-- the other, and at the end places that stand in a zone without being part of it.
local INSIDE = {
	[9] = 12, [24] = 12, [25] = 46, [77] = 1, [131] = 1, [132] = 1, [146] = 38, [154] = 85, [188] = 141, [220] = 215,
	[221] = 215, [279] = 36, [348] = 47, [363] = 14, [702] = 141, [976] = 440, [987] = 440, [1116] = 357, [1216] = 16, [1417] = 1477,
	[1857] = 45, [2079] = 15, [2317] = 440, [2361] = 493, [3217] = 357, [16076] = 3428, [16848] = 616,
	[35] = 33, [15475] = 331, [15531] = 4, [15828] = 28, [15938] = 618, [16295] = 1377, [16362] = 361, [16554] = 16,
	[16597] = 616, [16620] = 15, [153] = 16611,
	[42] = 10, [69] = 44, [87] = 12, [108] = 40, [117] = 33, [144] = 38, [150] = 11, [159] = 85, [186] = 141, [222] = 215,
	[228] = 130, [271] = 267, [272] = 267, [340] = 3, [362] = 14, [380] = 17, [392] = 17, [415] = 331, [442] = 148, [513] = 15,
	[541] = 490, [1438] = 4, [1769] = 361, [2255] = 618, [2268] = 139, [2408] = 405, [3197] = 28, [3425] = 1377,
}

-- The entry above for a zone's key (Q.ZoneKey), or nil. A name that several places share has one if it is the same for all.
function Q.ZoneArt(key)
	local area = Q.ZoneArea(key)
	if area then
		return ART[INSIDE[area] or area]
	end
	local found
	for id in pairs(Q.SharedAreas(key) or {}) do
		local art = ART[INSIDE[id] or id]
		if not art or found and found ~= art then
			return nil
		end
		found = art
	end
	return found
end
