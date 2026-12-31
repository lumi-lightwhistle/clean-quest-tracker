-- Questie supplies a member's numbers. The game supplies the wording and position of the count.
local Q, check = TEST.Q, TEST.check
local progress = Q.Party.ProgressText
local member = { fulfilled = 3, required = 5 }

check("B1 count before the label", progress(1, { text = "0/5 Smotts' Chest" }, member) == "3/5 Smotts' Chest")
check("B2 count after the label", progress(1, { text = "ABC: 1 / 5" }, member) == "ABC: 3 / 5")
check("B3 text on both sides of the count", progress(1, { text = "ABC : 2/5 personnages tués" }, member)
	== "ABC : 3/5 personnages tués")
check("B4 text without a count", progress(1, { text = "山谷" }, member) == "3/5 山谷")
check("B5 a missing member count doesn't show your count instead", progress(1, { text = "山谷: 1/5" }, { finished = true })
	== "山谷")
WOW.secret.restricted = true
check("B6 an unreadable objective falls back to its number", progress(2, { text = "restricted" }, member)
	== "3/5 Objective 2")
local locale, incomplete = Q.locale, INCOMPLETE
Q.locale, INCOMPLETE = "deDE", "Unvollständig"
local text = progress(1, { text = "ABC: 0/5" }, {})
Q.locale, INCOMPLETE = locale, incomplete
check("B7 the game supplies the incomplete label", text == "ABC (Unvollständig)")
check("B8 a count alone still has a label when a member's count isn't known", progress(2, { text = "0/5" }, {})
	== "Objective 2 (not done)")
check("B9 removing a count after a non-breaking space preserves UTF-8",
	progress(1, { text = "ABC : 2/5 personnages tués" }, { finished = true }) == "ABC personnages tués")
check("B10 a character ending in byte A0 stays intact", progress(1, { text = "你: 1/5" }, { finished = true }) == "你")
check("B11 preserve both kinds of non-breaking space around the slash",
	progress(1, { text = "0\194\160/\226\128\1755 Smotts" }, member) == "3\194\160/\226\128\1755 Smotts")

------------------------------------------------------------------------------------------------------------------------
-- Who is counted, when the number follows, and what the tooltip says: a party of four, as this client names them (UnitName gives the
-- first name and the surname apart; Questie files its data under "First Last")
------------------------------------------------------------------------------------------------------------------------
do
	local Window = dofile((rawget(_G, "CQT_ROOT") or ".") .. "/tests/window.lua")
	local W = Window({ schema = Q.SCHEMA })
	local Q, env = W.client, W.env
	local P, T, log = Q.Party, Q.Tracker, env.C_QuestLog
	local PEOPLE = {
		player = { "Lumi", "Lightwhistle", "PALADIN" },
		party1 = { "Anna", "Oak", "MAGE" },
		party2 = { "Bram", "Stone", "WARRIOR" },
		party3 = { "Anna", "Reed", "ROGUE" },
	}
	local on, near = {}, {} -- whom the game says has quest 1, and the lines of its party-progress data
	env.IsInGroup = function() return true end
	env.GetNumSubgroupMembers = function() return 3 end
	env.UnitExists = function(unit) return PEOPLE[unit] ~= nil end
	env.UnitName = function(unit) return PEOPLE[unit][1], PEOPLE[unit][2] end
	env.GetUnitName = function(unit) return PEOPLE[unit][1] .. " " .. PEOPLE[unit][2] end
	env.UnitClass = function(unit) return PEOPLE[unit][3], PEOPLE[unit][3] end
	env.UnitGUID = function(unit) return "guid-" .. unit end
	local away = {} -- whom the game can't see; of them it says no whatever they have
	env.UnitIsVisible = function(unit) return not away[unit] end
	local function Stay(seconds) -- close by for a while, looked at once a second
		for _ = 1, seconds or 4 do
			P.Watch()
			env.WOW.Advance(1)
		end
	end
	log.IsUnitOnQuest = function(unit, questID) return questID == 1 and on[unit] and not away[unit] or false end
	log.GetLogIndexForQuestID = function() return 1 end
	log.GetNumQuestLogEntries = function() return 1 end
	log.GetQuestIDForLogIndex = function() return 1 end
	local own = { { text = "0/8 Boars slain", finished = false }, { text = "1/1 Tusk", finished = true } }
	log.GetQuestObjectives = function() return own end
	env.Enum.TooltipDataLineType = { QuestObjective = 8, QuestTitle = 17, QuestPlayer = 18 }
	env.C_TooltipInfo = { GetQuestPartyProgress = function(_, _, withoutMe)
		assert(withoutMe, "you are in the list")
		return { lines = near }
	end }

	-- Questie: a quest is let go of first, then its `data` is told (QuestieComms.lua, _RemoveRemoteGroupQuest).
	local sent = {}
	local comms = { data = { RemoveQuestFromPlayer = function() end }, InsertQuestDataPacket = function() end }
	function comms:GetQuest(questID) return sent[questID] end
	env.QuestieLoader = { ImportModule = function() return comms end }
	env.C_AddOns = { IsAddOnLoaded = function() return true end }
	env.HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }

	local function Count()
		return #(P.Members(1) or {})
	end
	local function Said(mine) -- of the others, or of you
		local text, people = {}, P.People(1, P.Members(1) or {})
		for place = mine and 1 or 2, mine and 1 or #people do
			local person = people[place]
			text[#text + 1] = person.name
			for _, line in ipairs(person.lines) do
				text[#text + 1] = line[1]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			end
		end
		return table.concat(text, "|")
	end
	Stay()
	check("C1 nobody", Count() == 0)
	on.party1 = true
	check("C2 one the game sees", Count() == 1)
	away.party2 = true
	sent[1] = { ["Anna Oak"] = {}, ["Bram Stone"] = { { fulfilled = 3, required = 8, finished = false }, { fulfilled = 1, required = 1, finished = true } } }
	check("C3 one more that only Questie knows of, and nobody twice", Count() == 2)
	check("C4 another member with the same first name isn't taken for them", P.Members(1)[2].name == "Bram" and Count() == 2)
	sent[1]["Lumi Lightwhistle"] = { { fulfilled = 1, required = 8 } }
	check("C5 you are never counted", Count() == 2 and not Said():find("Lumi"), Said())
	check("C5b but stand first, by your name, with your own goals and not Questie's", Said(true) == "Lumi Lightwhistle|Boars slain 0/8|Tusk 1/1", Said(true))
	check("C5c with nobody else there is nothing", #P.People(1, {}) == 0)
	do
		local before = own
		own = { { text = "8/8 Boars slain", finished = true } }
		check("C5d all of yours done", Said(true) == "Lumi Lightwhistle|Ready for turn-in", Said(true))
		own = { { text = "restricted", finished = false } }
		env.WOW.secret.restricted = true
		check("C5e a goal of yours that can't be read", Said(true) == "Lumi Lightwhistle|Objective 1 (not done)", Said(true))
		env.WOW.secret.restricted, own = nil, before
	end

	near = { { type = 18, guid = "guid-party1" }, { type = 8, leftText = "- 5/8 Boars slain", completed = false }, { type = 8, leftText = "- 1/1 Tusk", completed = true } }
	check("C6 each with their goals: the game's for one close by, Questie's for one far away",
		Said() == "Anna Oak|Boars slain 5/8|Tusk 1/1|Bram Stone|Boars slain 3/8|Tusk 1/1", Said())
	do
		local lines, done = P.People(1, P.Members(1))[2].lines, Q.CompleteColor()
		check("C6b what is done is one quieter green, with no colour of its own for the count", lines[2][1] == "Tusk 1/1" and lines[1][2].r > lines[2][2].r
			and lines[2][2].g < done.g, lines[2][1])
		local function Count(text)
			near[2].leftText = "- " .. text
			return P.People(1, P.Members(1))[2].lines[1][1]
		end
		check("C6c a count is red with none", Count("0/8 Boars slain") == "Boars slain |cffff785a0/8|r", Count("0/8 Boars slain"))
		check("C6d yellow at half", Count("4/8 Boars slain") == "Boars slain |cffffd6504/8|r", Count("4/8 Boars slain"))
		local r, g, b = Count("4,999/5,000 Honor"):match("^Honor |cff(%x%x)(%x%x)(%x%x)4,999/5,000|r$")
		check("C6e and green just before the end", r and tonumber(r, 16) < 155 and tonumber(g, 16) > 225 and tonumber(b, 16) < 95, Count("4,999/5,000 Honor"))
		check("C6f wherever the game has it", Count("ABC : 2/4 tués") == "ABC : |cffffd6502/4|r tués", Count("ABC : 2/4 tués"))
	end
	near[2].leftText, near[2].completed = "- 8/8 Boars slain", true
	check("C7 all done", Said():find("^Anna Oak|Ready for turn%-in|Bram Stone|Boars slain 3/8") ~= nil, Said())
	near[2].leftText, near[2].completed = "- 1,200/5,000 Honor", false
	check("C7b a large number is read whole", Said():find("^Anna Oak|Honor 1,200/5,000|Tusk 1/1") ~= nil, Said())
	near[2].leftText = "- 15/1,000 Honor"
	check("C7c on both sides", Said():find("^Anna Oak|Honor 15/1,000|") ~= nil, Said())
	near[2].leftText = "- Eber getötet: 5/8"
	check("C7d a count that is at the end already stays there", Said():find("^Anna Oak|Eber getötet: 5/8|") ~= nil, Said())
	near, on.party3 = {}, true
	check("C8 nothing known of two of them",
		Said():find("^Anna Oak|Progress shows when they're nearby|Bram Stone|.*|Anna Reed|Progress shows") ~= nil, Said())
	own = {}
	sent[1]["Bram Stone"] = {}
	check("C9 a quest with nothing to do but hand it in: the names alone", Said() == "Anna Oak|Bram Stone|Anna Reed", Said())
	own = { { text = "0/8 Boars slain", finished = false } }
	Q.db.party = false
	check("C10 with the badges off a quest's own tooltip still lists them", Count() == 0 and #P.Members(1, true) == 3)
	Q.db.party = true
	near = { { type = 18, guid = "guid-party1" }, { type = 8, leftText = "restricted" }, { type = 18 }, { type = 8, leftText = "- 7/8 Boars slain" } }
	env.WOW.secret.restricted = true
	check("C11 what can't be read is nobody else's", not Said():find("7/8") and Said():find("^Anna Oak|Progress shows") ~= nil, Said())

	-- Drawn: each under the last, with a line between.
	do
		near = { { type = 18, guid = "guid-party1" }, { type = 8, leftText = "- 5/8 Boars slain" }, { type = 8, leftText = "- 0/1 Tusk" } }
		local owner, tip = env.CreateFrame("Frame", nil, env.UIParent), nil
		P.ShowTooltip(owner, 1, P.Members(1))
		tip = W.named.CleanQuestTrackerPartyTip
		local tall, wide = tip:GetHeight(), tip:GetWidth()
		check("C11b one part each, you first, a line between each two", #tip.parts == 4 and not tip.parts[1].rule:IsShown() and tip.parts[2].rule:IsShown()
			and tip.parts[4].rule:IsShown()
			and tip.parts[1].name.text == "Lumi Lightwhistle" and tip.parts[3].name.text == "Bram Stone" and tip:IsShown())
		P.ShowTooltip(owner, 1, { P.Members(1)[1] })
		check("C11c with fewer it is less tall, and the rest is out of sight", tip:GetHeight() < tall and not tip.parts[3].name:IsShown()
			and not tip.parts[3].rule:IsShown()
			and not tip.parts[4].lines[1]:IsShown() and tip.parts[2].lines[2]:IsShown())
		local bare = tip:GetHeight()
		P.ShowTooltip(owner, 1, { P.Members(1)[1] }, { { "Untracked", { r = 1, g = 1, b = 1 } }, { "Why", { r = 1, g = 1, b = 1 } } })
		check("C11d a note stands under them", tip:GetHeight() > bare and tip:GetWidth() >= 240 and tip.note.lines[2]:IsShown() and tip.note.rule:IsShown(), wide)
		P.ShowTooltip(owner, 1, { P.Members(1)[1] })
		check("C11e and goes with them", tip:GetHeight() == bare and not tip.note.lines[1]:IsShown() and not tip.note.rule:IsShown())
		P.HideTooltip()
		check("C11f hidden", not tip:IsShown())
	end

	-- The number, while a fight keeps the list from being drawn.
	local block = env.CreateFrame("Frame", nil, env.UIParent)
	block.id, block.HeaderText = 1, { GetStringHeight = function() return 13 end, GetNumLines = function() return 1 end }
	function block:GetRight() return 300 end
	function block:GetTop() return 500 end
	P.Attach(block, P.Members(1), -4)
	local badge = block.qcBadge
	check("C12 the number", badge.label.text == "3" or badge.label.text == 3, badge.label.text)
	on.party3 = nil
	Stay()
	P.Recount()
	check("C13 one hands it in", tonumber(badge.label.text) == 2 and badge:IsShown(), badge.label.text)
	on.party1, sent[1] = nil, nil
	Stay()
	P.Recount()
	check("C14 and the others: it goes", not badge:IsShown())
	on.party2, away.party2 = true, nil
	Stay()
	P.Recount()
	check("C15 one takes it again", badge:IsShown() and tonumber(badge.label.text) == 1, badge.label.text)
	P.Detach(block)
	P.Recount()
	check("C16 a row that is out of use keeps none", not badge:IsShown())

	-- Large counts from Questie, in the words of your own goal.
	check("C16b with thousands apart, before the words", P.ProgressText(1, { text = "1,200/5,000 Honor" }, { fulfilled = 15, required = 5000 }) == "15/5000 Honor")
	check("C16c and after them", P.ProgressText(1, { text = "Honor: 0/5.000" }, { fulfilled = 15, required = 5000 }) == "Honor: 15/5000")

	-- A hover that finds another number than the list was drawn with has that quest drawn again, once.
	do
		local rows, checks, start, look = {}, 0, T.RowsStart, T.CheckQuests
		T.RowsStart = function(questID) rows[#rows + 1] = questID end
		T.CheckQuests = function() checks = checks + 1 end
		on.party2 = true
		P.Attach(block, P.Members(1), 0)
		on.party2 = nil
		Stay()
		block.qcBadge:GetScript("OnEnter")(block.qcBadge)
		check("C16d a hover that finds fewer has the quest drawn again", #rows == 1 and rows[1] == 1 and checks == 1, #rows .. " " .. checks)
		P.RefreshTooltip()
		check("C16e and only once", #rows == 1 and checks == 1, #rows .. " " .. checks)
		block.qcBadge:GetScript("OnLeave")(block.qcBadge)
		T.RowsStart, T.CheckQuests = start, look

		-- Beside a quest's title it follows too.
		local title, asked = T.TitleTooltip, nil
		T.TitleTooltip = function(owner) asked = owner end
		P.ShowTooltip(block, 1, P.Members(1, true) or {})
		P.RefreshTooltip()
		check("C16f the one beside a title is written again", asked == block, tostring(asked))
		asked = nil
		P.HideTooltip()
		P.RefreshTooltip()
		check("C16g and not once it is hidden", asked == nil)
		T.TitleTooltip = title
		P.Detach(block)
	end

	-- Questie's news.
	local looks = 0
	env.hooksecurefunc = function(object, name, after)
		local before = object[name]
		object[name] = function(...)
			before(...)
			after(...)
		end
	end
	T.CheckQuests = function() looks = looks + 1 end
	P.HookQuestie()
	comms.data:RemoveQuestFromPlayer(1, "Bram Stone")
	env.WOW.Advance(0.5)
	env.WOW.RunTimers()
	check("C17 a far-away member's quest that goes is looked at at once", looks == 1, looks)
	comms:InsertQuestDataPacket()
	env.WOW.Advance(0.5)
	env.WOW.RunTimers()
	check("C18 and one that comes", looks == 2, looks)

	-- The number holds still: being out of sight isn't news (docs/decisions/party-badge.md). Everybody anew, by a party left and joined.
	local function Anew()
		on, sent, away = {}, {}, {}
		env.IsInGroup = function() return false end
		P.Watch()
		env.IsInGroup = function() return true end
	end
	local function Key()
		return P.MemberKey(1)
	end
	Anew()
	on = { party1 = true, party2 = true }
	Stay()
	check("D1 two close by", Count() == 2 and Key() == 6, Key())
	away = { party1 = true, party2 = true, party3 = true }
	check("D2 they go to another zone: nothing changed", Count() == 2 and Key() == 6, Key())
	Stay(60)
	check("D3 nor a minute later", Count() == 2 and Key() == 6, Key())
	away = {}
	local quests = log.IsUnitOnQuest
	log.IsUnitOnQuest = function() return false end -- in sight again, their quests still to come
	check("D4 just come back, before the game has their quests", Count() == 2)
	Stay(2)
	check("D5 nor a moment later", Count() == 2)
	log.IsUnitOnQuest = quests
	Stay()
	on.party2 = nil
	check("D6 one close by hands it in: a no has to hold", Count() == 2)
	Stay(1)
	away.party2 = true
	Stay()
	check("D6b so one that came as they went out of sight is nothing", Count() == 2)
	away.party2 = nil
	check("D6b2 nor is it once they are back", Count() == 2)
	Stay()
	check("D6c but it does while they stay", Count() == 1 and Key() == 2, Key())
	away.party1, on.party1 = true, nil
	Stay()
	check("D7 one far away does, and nobody can know", Count() == 1)
	away.party1 = nil
	check("D8 known a moment after you meet", Count() == 1)
	Stay()
	check("D9 so then they go", Count() == 0)

	Anew()
	away.party1, on.party1 = true, true
	Stay()
	check("D10 far away from the start, without Questie: not known", Count() == 0)
	sent[1] = { ["Anna Oak"] = {} }
	check("D11 their Questie says so", Count() == 1)
	sent[1] = nil
	check("D12 and that they handed it in", Count() == 0)
	sent[1] = { ["Anna Oak"] = {} }
	check("D13 and took it again", Count() == 1)
	away.party1, on.party1 = nil, nil
	Stay()
	check("D14 Questie missed that it went: the game knows better once they are close by", Count() == 0)
	away.party1 = nil
	Stay()
	sent[1] = nil
	Count()
	sent[1] = { ["Anna Oak"] = {} }
	check("D14b taken close by, and Questie tells of it before the game does", Count() == 1)
	Stay()
	away.party1 = true
	Stay()
	check("D15 and that holds when they go", Count() == 0)

	Anew()
	on.party1 = true
	Stay()
	log.IsUnitOnQuest = function() return false end
	Stay(1)
	env.WOW.Fire("PLAYER_LEAVING_WORLD")
	env.WOW.Advance(5)
	env.WOW.Fire("PLAYER_ENTERING_WORLD")
	check("D15b a no from just before a loading screen has to hold anew", Count() == 1)
	env.WOW.Fire("PLAYER_LEAVING_WORLD")
	Stay()
	check("D16 your own loading screen", Count() == 1)
	Stay()
	check("D16b however long", Count() == 1)
	env.WOW.Fire("PLAYER_ENTERING_WORLD")
	check("D17 and just out of it", Count() == 1)
	P.Watch()
	env.WOW.Advance(1)
	check("D18 before the game has caught up", Count() == 1)
	log.IsUnitOnQuest = quests

	Anew()
	on.party1 = true
	Stay()
	local anna = PEOPLE.party1
	PEOPLE.party1, on.party1 = PEOPLE.party3, nil
	local guid = env.UnitGUID
	env.UnitGUID = function(unit) return "guid-" .. PEOPLE[unit][2] end
	P.Watch()
	check("D19 another in their place in the party starts from nothing", Count() == 0)
	PEOPLE.party1 = anna
	on.party1 = true
	Stay()
	PEOPLE.party1, on.party1 = PEOPLE.party3, nil
	P.Watch()
	PEOPLE.party1, away.party1 = anna, true
	P.Watch()
	check("D19b and so does one who left the party and came back", Count() == 0)
	env.UnitGUID = function() return "restricted" end
	env.WOW.secret.restricted, on.party2 = true, true
	check("D20 one the game won't name still counts while it says yes", Count() == 1)
	env.WOW.secret.restricted, env.UnitGUID, PEOPLE.party1 = nil, guid, anna

	Anew()
	on.party2, away.party2 = true, nil
	Stay()
	away.party2 = true
	log.GetQuestIDForLogIndex = function() return 2 end
	log.IsOnQuest = function() return true end
	P.Watch()
	log.GetQuestIDForLogIndex = function() return 1 end
	check("D20b a quest the log leaves out once is kept", Count() == 1)
	log.GetQuestIDForLogIndex = function() return 2 end
	log.IsOnQuest = function() return false end
	P.Watch()
	log.GetQuestIDForLogIndex = function() return 1 end
	check("D21 a quest you dropped is forgotten with it", Count() == 0)

	-- Questie's public way to ask, once it has one: that, and not its insides.
	Anew()
	away = { party1 = true, party2 = true }
	sent[1] = { ["Bram Stone"] = {} }
	local progress
	env.Questie = { API = { GetPartyQuestProgress = function() return progress end } }
	check("D22 not ready yet", Count() == 0)
	progress = { ["Anna Oak"] = { { fulfilled = 1, required = 8 } } }
	check("D23 its answer", Count() == 1 and P.Members(1)[1].name == "Anna")
	progress = nil
	check("D24 no answer isn't a no", Count() == 1)
	progress = {}
	check("D25 nobody is", Count() == 0)
	env.Questie = nil
end
