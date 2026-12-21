-- Searching the client's words and colouring the same bytes in the original title, objective or zone heading.
local Q, T, check = TEST.Q, TEST.T, TEST.check
local savedIntl, savedTitle, savedComplete = C_Intl, C_QuestLog.GetTitleForQuestID, COMPLETE
local savedCount, savedLine = GetNumQuestLeaderBoards, GetQuestLogLeaderBoard
local savedStyle, savedDirty = Q.db.searchStyle, T.MarkDirty
T.MarkDirty = function() end
Q.db.searchStyle = "letters"
local color = T.Hex(Q.Color("colorSearch"))

local function Run()
	C_Intl = nil
	T.SetSearch("  [A.]  ")
	check("S1 plain search keeps brackets and dots literal", T.Matches("[a.]") and not T.Matches("a"))
	T.SetSearch("谷")
	check("S2 an exact match needs no language API", T.MarkSearch("山谷") == "山" .. color .. "谷|r")
	T.SetSearch(" 你 ")
	check("S2a trimming spaces keeps the whole last letter", T.MarkSearch("你") == color .. "你|r")
	-- On Windows a byte-wise lower can turn É into the first two bytes of ㉉.
	T.SetSearch("É")
	check("S2b fallback never matches part of a character", not T.Matches("㉉") and T.MarkSearch("㉉") == "㉉")

	C_Intl = { ToLower = function(text)
		return (text:gsub("[A-Z]", string.lower):gsub("É", "é"):gsub("Л", "л"):gsub("ẞ", "ß"):gsub("İ", "i̇"))
	end }
	T.SetSearch("é")
	local marked = T.MarkSearch("山É é", "|cffabcdef")
	check("S3 both accents keep their case and restore the title colour", T.Matches("É")
		and marked == "山" .. color .. "É|cffabcdef " .. color .. "é|cffabcdef", marked)
	T.SetSearch("Лес")
	check("S4 Cyrillic text in the search box is lowercased", T.Matches("лес"))
	local quest = { id = 42, logIndex = 1, info = { title = "Лес" } }
	GetNumQuestLeaderBoards = function() return 1 end
	GetQuestLogLeaderBoard = function() return "0/1 лес" end
	check("S5 search includes the localized objective", T.QuestMatches(quest))
	GetQuestLogLeaderBoard = function() return "restricted" end
	WOW.secret.restricted = true
	T.SetSearch("restricted")
	check("S6 secret objectives cannot match", not T.QuestMatches(quest))

	T.SetSearch("b")
	check("S7 a shorter lowercase form cannot move the highlight", T.MarkSearch("ẞB") == "ẞ" .. color .. "B|r")
	check("S7b shifts that cancel cannot split a letter", T.MarkSearch("İBẞ") == "İ" .. color .. "B|rẞ")
	C_Intl.ToLower = function() error("unavailable") end
	check("S8 an API error keeps plain search", T.Matches("ÉB"))
	C_Intl.ToLower = function() return nil end
	check("S9 a missing result keeps plain search", T.Matches("ÉB"))
	WOW.secret.xxx = true
	C_Intl.ToLower = function() return "xxx" end
	check("S10 a secret result keeps plain search", T.Matches("ÉB"))
	T.SetSearch("restricted")
	check("S11 a secret search clears the filter", not T.SearchActive())

	C_QuestLog.GetTitleForQuestID = function() return "山谷" end
	COMPLETE = "完成"
	check("S12 the game supplies the title and completion text", T.QuestName(42, quest.info, true) == "山谷 (完成)")
	C_QuestLog.GetTitleForQuestID = function() return "" end
	check("S13 an empty title uses the log text", T.QuestName(42, quest.info) == "Лес")
	C_QuestLog.GetTitleForQuestID = function() return "restricted" end
	check("S13b a secret title uses the log text", T.QuestName(42, quest.info) == "Лес")
	C_QuestLog.GetTitleForQuestID = function() return nil end
	T.SetSearch("Лес")
	check("S13c search also uses the log title while data loads", T.QuestMatches(quest))
	C_QuestLog.GetTitleForQuestID = function() error("unavailable") end
	check("S14 a query error uses the log text", T.QuestName(42, quest.info) == "Лес")
	C_QuestLog.GetTitleForQuestID = nil
	check("S15 a missing API uses the log text", T.QuestName(42, quest.info) == "Лес")
	check("S16 no readable name gives empty text", T.QuestName(42) == "" and T.QuestName(42, { title = "restricted" }) == "")
	WOW.log = { { questID = 42, title = "Лес" } }
	check("S17 the menu can use a localized title already in the log", T.QuestName(42) == "Лес")
	WOW.secret[1] = true
	check("S18 a secret log index is ignored", T.QuestName(42) == "")
	WOW.secret[1] = nil
end

local ok, err = pcall(Run)
T.SetSearch("")
Q.db.searchStyle, T.MarkDirty = savedStyle, savedDirty
C_Intl, C_QuestLog.GetTitleForQuestID, COMPLETE = savedIntl, savedTitle, savedComplete
GetNumQuestLeaderBoards, GetQuestLogLeaderBoard = savedCount, savedLine
WOW.secret.restricted, WOW.secret.xxx = nil, nil
if not ok then
	error(err)
end
