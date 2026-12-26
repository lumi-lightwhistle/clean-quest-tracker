-- Quest title colours come from the difficulty of the individual quest, even without a displayed quest level; the
-- level prefix can carry the quest's type letter.
local Q, T, db, check = TEST.Q, TEST.T, TEST.Q.db, TEST.check
local savedPlayerInfo, savedPalette, savedGeneric = C_PlayerInfo, GetDifficultyColor, GetQuestDifficultyColor
local savedLevels, savedThemes = Q.Get("levels"), db.themes
db.themes = {}
local saved = { difficulty = db.difficulty, colorTitle = db.colorTitle, colorDone = db.colorDone }
Q.Set("levels", false)
Q.SetAll({ difficulty = true, colorTitle = "123456", colorDone = "abcdef" })

local rating = 0
C_PlayerInfo = {}
function C_PlayerInfo.GetContentDifficultyQuestForPlayer(id)
	if id == 42 then return rating end
end
local function Palette(value)
	if value == 0 then return { r = 1, g = 0, b = 0 }, { r = 1, g = 0.5, b = 0.5 } end
end
GetDifficultyColor = Palette
-- The generic level-based helper deliberately disagrees with the quest-ID result.
GetQuestDifficultyColor = function() return { r = 1, g = 1, b = 0 } end

local normal, hover = T.Title(42, {}, false)
check("T1 quest ID determines the colour when the level is missing", normal == "|cffff0000Quest 42|r", normal)
check("T2 hovering uses the client's highlight for the same rating", hover == "|cffff8080Quest 42|r", hover)

local info = { level = 30, difficultyLevel = 26 }
Q.Set("levels", true)
normal = T.Title(42, info, false)
check("T3 prefix uses the quest's difficulty level", normal == "|cffff0000[26] Quest 42|r", normal)
Q.Set("levels", false)
normal = T.Title(42, info, true)
check("T4 completed quests keep the chosen finished colour", normal == "|cffabcdefQuest 42 (Complete)|r", normal)
Q.SetTheme("adventurer")
Q.SetAll({ levels = false, colorDone = "abcdef" })
normal, hover = T.Title(42, info, false)
check("T4b a theme softens the difficulty colours", normal == T.Hex(Q.Color("difficulty0")) .. "Quest 42|r"
	and normal ~= "|cffff0000Quest 42|r" and hover ~= normal, normal)
check("T4c and has its own colour of finished quests", T.Title(42, info, true) == "|cffabcdefQuest 42 (Complete)|r")
Q.SetAll({ difficulty = false, colorTitle = "654321" })
normal = T.Title(42, info, false)
Q.SetTheme("original")
check("T4d each theme colours titles its own way", normal == "|cff654321Quest 42|r"
	and T.Title(42, info, false) == "|cffff0000Quest 42|r", normal)
Q.Set("difficulty", false)
normal = T.Title(42, info, false)
check("T5 turning difficulty off uses the chosen title colour", normal == "|cff123456Quest 42|r", normal)

Q.Set("difficulty", true)
local titleText = "Quest 42|r"
local fallback = "|cff123456" .. titleText
local fallbackHover = T.Hex(Q.Color("colorTitle").reverse) .. titleText
local function CheckFallback(label)
	local title, highlight = T.Title(42, info, false)
	check(label, title == fallback and highlight == fallbackHover, title .. " / " .. highlight)
end
WOW.secret[0] = true
CheckFallback("T6 restricted rating uses the title colour")
WOW.secret[0] = nil
rating = nil
CheckFallback("T7 missing rating uses the title colour")
C_PlayerInfo.GetContentDifficultyQuestForPlayer = function() error("quest difficulty unavailable") end
CheckFallback("T8 failed query uses the title colour")
GetDifficultyColor = nil
C_PlayerInfo.GetContentDifficultyQuestForPlayer = function() return 0 end
CheckFallback("T9 missing difficulty palette uses the title colour")
GetDifficultyColor = Palette
C_PlayerInfo = nil
CheckFallback("T10 missing quest difficulty API uses the title colour")

C_PlayerInfo, GetDifficultyColor, GetQuestDifficultyColor = savedPlayerInfo, savedPalette, savedGeneric

-- Show quest type: the letter Questie puts after the level, read from the game's quest tag.
local savedTagInfo, savedQuestType = C_QuestLog.GetQuestTagInfo, Q.Get("questType")
local tags = {
	[1] = { tagID = 81, tagName = "Dungeon", isElite = true },
	[2] = { tagID = 62, tagName = "Raid" },
	[3] = { tagID = 89, tagName = "Raid (25)" },
	[4] = { tagID = 1, tagName = "Elite", isElite = true },
	[5] = { tagID = 41, tagName = "PvP", isElite = true },
	[6] = { isElite = true },
	[8] = { tagID = 88, tagName = "Raid (10)" },
	[9] = { tagID = 0, isElite = true },
	[10] = { isElite = "secret elite" },
}
local letters = TEST.I.typeLetters
local function Fresh() for id in pairs(letters) do letters[id] = nil end end
C_QuestLog.GetQuestTagInfo = function(id) return tags[id] end
Q.Set("levels", true)
Q.Set("questType", true)
Q.Set("difficulty", false)
local function Prefix(id)
	Fresh()
	return (T.Title(id, { level = 60 }, false):match("^|c%x%x%x%x%x%x%x%x(%[[^%]]*%])"))
end
check("T11 dungeon quests show D", Prefix(1) == "[60D]", Prefix(1))
check("T12 raid quests show R", Prefix(2) == "[60R]" and Prefix(3) == "[60R]" and Prefix(8) == "[60R]", tostring(Prefix(2)) .. " " .. tostring(Prefix(3)) .. " " .. tostring(Prefix(8)))
check("T13 group (Elite) quests show +", Prefix(4) == "[60+]" and Prefix(6) == "[60+]" and Prefix(9) == "[60+]", tostring(Prefix(4)) .. " " .. tostring(Prefix(6)) .. " " .. tostring(Prefix(9)))
check("T14 other tags and untagged quests show no letter", Prefix(5) == "[60]" and Prefix(7) == "[60]", tostring(Prefix(5)) .. " " .. tostring(Prefix(7)))
local unloaded = Prefix(7) == "[60]" and letters[7] == nil
tags[7] = { tagID = 81, tagName = "Dungeon" }
check("T14b a quest whose tag hasn't loaded yet gets its letter later", unloaded and T.TypeLetter(7) == "D", T.TypeLetter(7))
tags[7] = nil
WOW.secret[81] = true
check("T15 a restricted tag shows no letter and is asked again", Prefix(1) == "[60]" and letters[1] == nil, Prefix(1))
WOW.secret[81] = nil
C_QuestLog.GetQuestTagInfo = function() error("tag unavailable") end
check("T16 a failed tag query shows no letter and is asked again", Prefix(1) == "[60]" and letters[1] == nil, Prefix(1))
C_QuestLog.GetQuestTagInfo = function(id) return tags[id] end
WOW.secret["secret elite"] = true
check("T17 a restricted Elite flag shows no letter and is asked again", Prefix(10) == "[60]" and letters[10] == nil, Prefix(10))
WOW.secret["secret elite"] = nil
Fresh()
T.Title(1, { level = 60 }, false)
tags[1] = nil
check("T18 a quest's letter is read once and kept", T.TypeLetter(1) == "D", T.TypeLetter(1))
tags[1] = { tagID = 81, tagName = "Dungeon", isElite = true }
Q.Set("questType", false)
check("T19 Show quest type off keeps the plain level", Prefix(1) == "[60]", Prefix(1))
Q.Set("questType", true)
Q.Set("levels", false)
check("T20 no type letter without the level", T.Title(1, { level = 60 }, false) == "|cff123456Quest 1|r", T.Title(1, { level = 60 }, false))
Fresh()
C_QuestLog.GetQuestTagInfo = savedTagInfo
Q.Set("questType", savedQuestType)

Q.Set("levels", savedLevels)
db.themes = savedThemes
Q.SetAll(saved)
