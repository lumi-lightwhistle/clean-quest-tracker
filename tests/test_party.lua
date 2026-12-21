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
