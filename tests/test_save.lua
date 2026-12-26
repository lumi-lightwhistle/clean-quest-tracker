-- What the settings window changes is a draft until it is saved (Core/Draft.lua, UI/OptionsSave.lua): only the tracker in the window shows
-- it. The bar at the window's foot saves it or drops it, another module is only shown until it is put on the tracker, and closing the window
-- asks. That each setting by itself does so is in test_every_setting.lua.
local check = TEST.check
local Window = dofile((rawget(_G, "CQT_ROOT") or ".") .. "/tests/window.lua")

local function Open(saved)
	saved = saved or {}
	saved.schema = TEST.Q.SCHEMA
	local W = Window(saved)
	W.Show()
	W.applied = 0
	local apply = W.real.Apply
	W.real.Apply = function(...)
		W.applied = W.applied + 1
		return apply(...)
	end
	function W.Bar() -- what it says, or "" while it isn't there
		return W.O.bar.seen.x > 0 and W.O.bar.title.text .. " / " .. W.O.bar.line.text or ""
	end
	function W.Panel()
		return W.named.CleanQuestTrackerOptions
	end
	function W.Offers() -- its buttons that can be clicked, from the left, and the gold one last
		local says = {}
		for _, name in ipairs({ "discard", "keep", "save" }) do
			local button = W.O.bar[name]
			if button:IsVisible() and button.offered then
				says[#says + 1] = button.label.text
			end
		end
		return table.concat(says, ", ")
	end
	function W.Tab(module)
		return W.O.shelf.tabs[module].status.text
	end
	return W
end

------------------------------------------------------------------------------------------------------------------------
-- The bar
------------------------------------------------------------------------------------------------------------------------
do
	local W = Open()
	local O, client, real = W.O, W.client, W.real
	local tall = W.Panel():GetHeight()
	check("D1 with nothing changed there is no bar", W.Bar() == "" and not O.bar.save:IsVisible())
	W.Page("text")
	W.Step("fontSize", 1)
	check("D1b the first change brings it, and the window is taller for it", W.Bar() == "1 change is not on your tracker yet / Text size"
		and math.abs(W.Panel():GetHeight() - tall - O.BAR) < 1 and O.bar.save:IsVisible() and O.bar.dot:IsVisible(), W.Bar() .. " " .. W.Panel():GetHeight())
	check("D1c the real tracker has none of it", real.Get("fontSize") == 13 and client.Get("fontSize") == 14 and W.applied == 0)
	local row = W.Row("fontSize")
	check("D1d blue marks: the tab, the page in the list, and the line with what is saved", W.Tab("original") == "1 not saved"
		and O.items.text.dot:IsVisible() and not O.items.bars.dot:IsVisible() and row.back:IsVisible() and row.was.text == "was 13",
		W.Tab("original") .. " " .. tostring(row.was.text))
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	W.Page("title")
	W.Click(W.Choice("titleStyle", "band"))
	W.Page("colours")
	W.Open("colorBadge")
	W.Click(W.Choice("colorBadge", "1f9eff"))
	W.Page("general")
	W.Click(W.Row("animSpeed").signs[1])
	check("D1e it names three and counts the rest, those of the tracker too", W.Bar():find("^5 changes are not on your tracker yet / .+, .+, .+ and 2 more$") ~= nil
		and O.tracker.dot:IsVisible(), W.Bar())

	W.Click(O.bar.save)
	check("D2 Save to tracker: all of it, drawn once", W.applied == 1 and real.Get("fontSize") == 14 and real.Get("bars") == false
		and real.Get("titleStyle") == "band" and real.Get("colorBadge") == "1f9eff" and real.db.animSpeed == "off", W.applied)
	check("D2b it says so for a moment, without a button", W.Bar() == "Saved. Original is on your tracker / Undo takes the save back too"
		and not O.bar.save:IsVisible() and not O.bar.discard:IsVisible() and not O.bar.dot:IsVisible(), W.Bar())
	check("D2c and nothing is marked any more", W.Tab("original") == "Your settings" and not O.items.text.dot:IsVisible() and not O.tracker.dot:IsVisible(), W.Tab("original"))
	W.Settle(6)
	check("D2d then it goes, and the window is as tall as it was", W.Bar() == "" and W.Panel():GetHeight() == tall and not O.Motion.Busy(), W.Panel():GetHeight())

	W.Undo()
	check("D3 Undo takes the save back: the real tracker is as before, and all of it is still there to save", real.Get("fontSize") == 13
		and real.Get("bars") == true and real.db.animSpeed ~= "off" and client.Get("fontSize") == 14 and W.Bar():find("^5 changes") ~= nil, W.Bar())
	check("D3b and says so", O.undo.what.text == "The save is taken back", O.undo.what.text)
	W.applied = 0
	W.Click(O.bar.discard)
	check("D4 Discard drops it, and the real tracker isn't drawn for it", client.Get("fontSize") == 13 and client.Get("titleStyle") == "line"
		and W.Bar() == "" and W.applied == 0 and W.Last() == "Changes discarded", W.Bar() .. " " .. W.applied)
	W.Undo()
	check("D4b which can be undone", client.Get("fontSize") == 14 and W.Bar():find("^5 changes") ~= nil, W.Bar())
	W.Page("text")
	W.Click(W.Row("fontSize").back)
	check("D4c the arrow on a line drops that one", client.Get("fontSize") == 13 and client.Get("zoneSize") == TEST.Q.defaults.zoneSize
		and W.Bar():find("^4 changes") ~= nil, W.Bar())
	W.Step("fontSize", 1)
	W.Step("fontSize", -1)
	check("D4d what is changed back by hand is no change", W.Bar():find("^4 changes") ~= nil and not W.Row("fontSize").back:IsVisible())
end

------------------------------------------------------------------------------------------------------------------------
-- Modules
------------------------------------------------------------------------------------------------------------------------
do
	local W = Open({ theme = "darnassus" })
	local O, client, real = W.O, W.client, W.real
	local function Uses()
		for _, tab in ipairs(O.shelf.tabs) do
			if tab.use:IsShown() then
				return tab.module
			end
		end
	end
	W.Module("thunder")
	check("D5 a click on another module only shows it", client.ThemeKey() == "thunder" and real.ThemeKey() == "darnassus" and Uses() == "darnassus" and W.applied == 0
		and W.Bar() == "This is a preview of Thunder Bluff / Your tracker still uses Darnassus" and O.bar.save.label.text == "Use Thunder Bluff"
		and not O.bar.discard:IsVisible(), W.Bar())
	W.Page("text")
	W.Step("fontSize", 1)
	check("D5b changed there it says both", W.Bar() == "This is a preview of Thunder Bluff, with 1 change / Your tracker still uses Darnassus. Saving won't change it"
		and O.bar.discard:IsVisible(), W.Bar())
	W.Module("darnassus")
	check("D5c back on the one in use the bar stays, for what is left there", W.Bar() == "1 change in Thunder Bluff is not saved yet / Your tracker still uses Darnassus. Saving won't change it"
		and W.Offers() == "Save Thunder Bluff" and W.Tab("thunder") == "1 not saved" and client.Get("fontSize") == 13, W.Bar())
	W.Step("fontSize", -1)
	W.Module("thunder")
	W.Click(O.bar.save)
	check("D6 Use puts it on the tracker with its changes, and the other keeps its own unsaved", real.ThemeKey() == "thunder" and real.Get("fontSize") == 14
		and Uses() == "thunder" and W.Tab("darnassus") == "1 not saved" and real.db.themes.darnassus == nil
		and W.Bar() == "Saved. Thunder Bluff is on your tracker / 1 change in Darnassus is still not saved", W.Bar() .. " " .. W.Tab("darnassus"))
	W.Undo()
	check("D6b and Undo takes that back", real.ThemeKey() == "darnassus" and client.ThemeKey() == "thunder" and Uses() == "darnassus" and W.Tab("thunder") == "1 not saved")
	-- What all of them share goes with whichever is saved.
	W.Click(O.bar.discard)
	W.Module("darnassus")
	W.Page("list")
	W.Click(W.Row("currentFirst").pill)
	W.Click(O.bar.save)
	check("D6c a shared one is saved with the open module", real.db.currentFirst == false and real.Get("fontSize") == 12)
	W.Click(O.tracker)
	W.Click(O.reset)
	check("D7 Reset to default is a change like any other", client.Get("fontSize") == 13 and real.Get("fontSize") == 12
		and W.Bar() == "1 change is not on your tracker yet / Text size", W.Bar())
	W.Click(O.bar.save)
	check("D7b saved, the module has nothing of its own", real.db.themes.darnassus == nil and real.Get("fontSize") == 13 and W.Tab("darnassus") == "Default settings", W.Tab("darnassus"))
end

------------------------------------------------------------------------------------------------------------------------
-- Saving without using: every state of the bar, and what each of its buttons does there
------------------------------------------------------------------------------------------------------------------------
do
	local W = Open({ theme = "darnassus" })
	local O, client, real = W.O, W.client, W.real
	local STAYS, UPDATES = ". Saving won't change it", ". Saving updates it too"
	local STILL = "Your tracker still uses Darnassus"
	local function Changed(module)
		return (real.db.themes[module] or { changes = {} }).changes.fontSize
	end
	local function Says(name, title, line, offers)
		check(name, W.Bar() == title .. " / " .. line and W.Offers() == offers, W.Bar() .. " / " .. W.Offers())
	end
	W.Page("text")
	W.Module("thunder")
	Says("D14 looked at", "This is a preview of Thunder Bluff", STILL, "Use Thunder Bluff")
	W.Step("fontSize", 1)
	Says("D14b changed", "This is a preview of Thunder Bluff, with 1 change", STILL .. STAYS, "Discard, Save Thunder Bluff, Use Thunder Bluff")
	W.Module("framed")
	Says("D14c another one, with nothing changed", "This is a preview of Framed. 1 change in Thunder Bluff is not saved yet", STILL .. STAYS, "Save Thunder Bluff, Use Framed")
	W.Module("adventurer")
	W.Step("fontSize", 1)
	Says("D14d two changed", "This is a preview of Adventurer, with 1 change", STILL .. STAYS, "Discard, Save all changes, Use Adventurer")
	W.Module("framed")
	Says("D14e a third one", "This is a preview of Framed. 2 changes in other modules are not saved yet", STILL .. STAYS, "Save all changes, Use Framed")
	W.Module("darnassus")
	Says("D14f the one in use, with nothing changed", "2 changes in other modules are not saved yet", STILL .. STAYS, "Save all changes")
	W.Step("fontSize", 1)
	Says("D14g and changed", "1 change is not on your tracker yet", "Text size", "Discard, Save all changes, Save to tracker")
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	W.Page("general")
	W.Click(W.Row("animSpeed").signs[1])
	check("D14i beside three buttons it names two at most", W.Bar():find("^3 changes are not on your tracker yet / [^,]+, [^,]+ and 1 more$") ~= nil, W.Bar())
	W.Undo()
	W.Undo()
	W.Page("text")
	W.Module("framed")
	Says("D14h with that, saving changes the tracker as well", "This is a preview of Framed. 3 changes in other modules are not saved yet", STILL .. UPDATES, "Save all changes, Use Framed")

	-- All of it, and the tracker keeps the module it uses.
	W.applied = 0
	W.Click(O.bar.keep)
	check("D15 Save all changes: each module has its own, drawn once, and the tracker uses what it did", real.ThemeKey() == "darnassus" and client.ThemeKey() == "framed"
		and Changed("thunder") == 14 and Changed("adventurer") == 14 and real.Get("fontSize") == 14 and W.applied == 1 and not O.AnyUnsaved(), W.applied)
	Says("D15b it says so, and Use stays", "Saved all changes", STILL .. " and is up to date", "Use Framed")
	check("D15c Undo has it in words", O.undo.what.text == "Saved all changes" and O.undo.under.text == "Your last change", O.undo.what.text .. " / " .. O.undo.under.text)
	W.Settle(6)
	Says("D15d then it is a preview again", "This is a preview of Framed", STILL, "Use Framed")
	W.Undo()
	check("D15e Undo takes all of that save back at once, and it can be saved again", Changed("thunder") == nil and Changed("adventurer") == nil and Changed("darnassus") == nil
		and real.Get("fontSize") == 13 and W.Tab("thunder") == "1 not saved" and W.Tab("adventurer") == "1 not saved" and W.Tab("darnassus") == "1 not saved"
		and O.undo.what.text == "The save is taken back" and W.Offers() == "Save all changes, Use Framed", W.Offers())

	-- The one in use alone.
	W.Module("darnassus")
	W.Down(O.bar.save)
	W.Up()
	local save = O.bar.save
	check("D16 Save to tracker: as it goes the button says what it did, and offers nothing", save.label.text == "Save to tracker" and not save.offered)
	W.Down(save)
	W.Up()
	check("D16b so the second of a double click saves nothing more", real.Get("fontSize") == 14 and Changed("thunder") == nil and Changed("adventurer") == nil
		and O.undo.what.text == "Saved Darnassus", O.undo.what.text)
	W.Settle(1)
	Says("D16c it says what is left", "Saved. Darnassus is on your tracker", "2 changes in other modules are still not saved", "")
	W.Settle(6)
	Says("D16d and then offers that", "2 changes in other modules are not saved yet", STILL .. STAYS, "Save all changes")
	W.Module("thunder")
	W.Click(O.bar.discard)
	Says("D17 Discard drops what is changed in the open module, and nothing else", "This is a preview of Thunder Bluff. 1 change in Adventurer is not saved yet", STILL .. STAYS,
		"Save Adventurer, Use Thunder Bluff")
	W.Module("adventurer")
	W.applied = 0
	W.Click(O.bar.keep)
	Says("D18 one module saved, and the tracker is as it was", "Saved Adventurer", STILL .. ", as it was", "Use Adventurer")
	check("D18b which it is", real.ThemeKey() == "darnassus" and real.Get("fontSize") == 14 and Changed("adventurer") == 14 and W.Tab("adventurer") == "Your settings")
	W.Step("fontSize", 1)
	Says("D18c a change ends that at once", "This is a preview of Adventurer, with 1 change", STILL .. STAYS, "Discard, Save Adventurer, Use Adventurer")
	W.Click(O.bar.keep)
	W.Module("thunder")
	Says("D18d and so does another module", "This is a preview of Thunder Bluff", STILL, "Use Thunder Bluff")

	-- From the one in use, what is in another.
	W.Step("fontSize", 1)
	W.Module("darnassus")
	W.Click(O.bar.save)
	check("D19 the only button saves the other module there", Changed("thunder") == 14 and real.ThemeKey() == "darnassus" and W.Offers() == ""
		and W.Bar() == "Saved Thunder Bluff / " .. STILL .. ", as it was", W.Bar())
	W.Settle(6)
	check("D19b and the bar goes", W.Bar() == "" and not O.Motion.Busy(), W.Bar())

	-- Tracker settings, which are the same in every module.
	W.Module("thunder")
	W.Page("list")
	W.Click(W.Row("currentFirst").pill)
	Says("D20 only a Tracker setting", "This is a preview of Thunder Bluff, with 1 change in Tracker settings", STILL .. UPDATES, "Discard, Save Tracker settings, Use Thunder Bluff")
	W.Click(O.bar.keep)
	check("D20b saved, the tracker has it with its own module", real.db.currentFirst == false and real.ThemeKey() == "darnassus"
		and W.Bar() == "Saved Tracker settings / " .. STILL .. " and is up to date", W.Bar())
	W.Page("place")
	W.Step("scale", 1)
	Says("D20c a size that is tried", "This is a preview of Thunder Bluff, with 1 change in Tracker settings", STILL .. UPDATES, "Discard, Save Tracker settings, Use Thunder Bluff")
	W.Page("text")
	W.Step("fontSize", 1)
	W.Module("darnassus")
	Says("D20d in the module in use, with another one changed", "1 change is not saved yet", "Tracker scale: your tracker shows it while you try", "Discard, Save all changes, Save to tracker")
	W.Click(O.bar.keep)
	W.Settle(6)
	check("D20e saved, the size stays", real.db.scale == 1.01 and Changed("thunder") == 15 and W.Bar() == "" and not O.AnyUnsaved(), real.db.scale)
	W.Undo()
	check("D20f and is tried again once that is taken back", real.db.scale == 1.01 and Changed("thunder") == 14 and W.Offers() == "Discard, Save all changes, Save to tracker", W.Offers())
	W.Click(O.bar.discard)
	check("D20g Discard puts it back, and the other module's stays", real.db.scale == 1 and W.Offers() == "Save Thunder Bluff", W.Offers())

	-- A click does what the button said when it was pressed, or nothing: the press also finishes what is typed, and closes the colour wheel.
	W.Page("text")
	local size = real.Get("fontSize")
	local function Type(text) -- a click on the number of Text size, and that typed
		local edit = W.Row("fontSize").edit
		W.Click(edit.parent)
		edit:SetText(text)
		W.Settle(0.05)
	end
	Type("16")
	check("D22 before the press", W.Offers() == "Save Thunder Bluff" and O.bar.save:IsVisible(), W.Offers())
	W.Click(O.bar.save)
	check("D22b a number that is typed is taken with the press, and what the button says now isn't done", client.Get("fontSize") == 16 and real.Get("fontSize") == size
		and Changed("thunder") == 14 and W.Offers() == "Discard, Save all changes, Save to tracker", W.Offers())
	W.Click(O.bar.discard)
	Type("16")
	W.On(O.bar.save)
	W.Settle(0.2)
	O.bar.save:GetScript("OnClick")(O.bar.save, "LeftButton")
	W.Settle()
	check("D22c nor with a controller, which presses no mouse button", client.Get("fontSize") == 16 and real.Get("fontSize") == size and Changed("thunder") == 14, W.Offers())
	W.Click(O.bar.discard)
	W.Undo()
	W.Click(O.bar.save)
	check("D22d the next click does what it says", real.Get("fontSize") == 16 and Changed("thunder") == 14, W.Bar())
	W.Undo()
	W.Click(O.bar.discard)

	-- With nothing left while the bar goes, its buttons do nothing.
	W.Module("thunder")
	W.Click(O.bar.discard)
	W.Module("darnassus")
	W.Step("fontSize", 1)
	W.Settle(1)
	W.Down(O.undo)
	W.Up()
	W.Settle(0.03)
	local going, before = O.bar.save:IsVisible(), O.Draw.LastChange()
	W.Down(O.bar.save)
	W.Up()
	check("D23 a click on the bar as it goes saves nothing and says nothing", going and O.Draw.LastChange() == before and W.Bar():find("^Saved") == nil, W.Bar())
	W.Settle()

	-- What was saved is no longer said once something else is the last thing that was done.
	W.Step("fontSize", 1)
	W.Click(O.bar.save)
	local said = W.Bar()
	real.ready = true
	W.env.SlashCmdList.CLEANQUESTTRACKER("compact")
	W.Settle(0.1)
	check("D24 a command ends it", said:find("^Saved") ~= nil and O.bar.seen.to == 0 and not O.bar.on, W.Bar())
	W.Settle()
	check("D24b and the bar goes", W.Bar() == "", W.Bar())

	-- An error on the way is the game's to show, and the bar goes on.
	W.Module("thunder")
	W.Step("fontSize", 1)
	local apply = real.Apply
	real.Apply = function() error("drawing", 0) end
	local fine = pcall(W.Click, O.bar.keep)
	real.Apply = apply
	W.Module("framed")
	check("D25 after an error in a save the bar still says what is so", not fine and W.Bar() == "This is a preview of Framed / " .. STILL, W.Bar())

	-- In a fight the tracker may have to wait, and it only says so when it has something to wait for.
	W.Module("thunder")
	W.Step("fontSize", 1)
	local count, fights = real.Tracker.ItemCount, rawget(W.env, "InCombatLockdown")
	real.Tracker.ItemCount = function() return 1 end
	W.env.InCombatLockdown = function() return true end
	W.Click(O.bar.keep)
	local other = W.Bar()
	W.Click(O.bar.save)
	local own = W.Bar()
	real.Tracker.ItemCount, W.env.InCombatLockdown = count, fights
	check("D21 in a fight", other == "Saved Thunder Bluff / " .. STILL .. ", as it was" and own == "Saved. Thunder Bluff is on your tracker / Your tracker updates once the fight ends",
		other .. " " .. own)
end

------------------------------------------------------------------------------------------------------------------------
-- What is tried on the real tracker, and what else saves meanwhile
------------------------------------------------------------------------------------------------------------------------
do
	local W = Open()
	local O, client, real = W.O, W.client, W.real
	W.Page("place")
	W.Step("scale", 1)
	check("D8 the size on the screen is shown on the real tracker while it is tried, and the bar says that", real.db.scale == 1.01 and W.applied >= 1
		and W.Bar() == "1 change is not saved yet / Tracker scale: your tracker shows it while you try", W.Bar() .. W.applied)
	W.applied = 0
	W.Click(O.bar.discard)
	check("D8b Discard puts it back there", real.db.scale == 1 and W.applied == 1 and W.Bar() == "", real.db.scale .. " " .. W.applied)
	W.Step("width", 1)
	W.applied = 0
	W.Close("discard")
	check("D8c closing the window without saving too", real.db.width == 320 and W.applied == 1 and not real.HasDraft(), real.db.width .. " " .. W.applied)
	W.Show()
	W.Step("width", 1)
	W.env.WOW.Fire("PLAYER_LOGOUT")
	check("D8d and leaving the game", real.db.width == 320 and not real.HasDraft(), real.db.width)
	W.Close()
	real.db.autoHeight = false
	W.Show()
	W.Page("place")
	W.Click(W.Row("autoHeight").pill)
	W.Click(O.bar.save)
	local on = real.db.autoHeight
	W.Undo()
	check("D8e a save of a switch that was off is taken back too: it is tried again, and off once it is dropped", on == true and real.db.autoHeight == true
		and W.Bar():find("^1 change is") ~= nil, W.Bar())
	W.Click(O.bar.discard)
	check("D8f", real.db.autoHeight == false and W.Bar() == "")
	real.db.autoHeight = true
	W.Close()
	W.Show()

	-- A command, the tracker's own menu, a corner that is dragged: saved at once, and so in the window.
	W.Page("text")
	W.Step("fontSize", 1)
	real.db.collapsed.Westfall, real.db.x = true, -77
	real.SetAll({ maxHeight = 600, bars = false })
	O.Refresh()
	W.Settle()
	check("D9 what is saved elsewhere meanwhile is so in the window, and is no change of its", client.Get("bars") == false and client.db.maxHeight == 600
		and client.db.x == -77 and W.Bar() == "1 change is not on your tracker yet / Text size", W.Bar())
	W.Click(O.bar.discard)
	check("D9b and stays as the rest is dropped", real.Get("bars") == false and client.Get("bars") == false and real.db.maxHeight == 600 and real.db.x == -77
		and real.db.collapsed.Westfall)
	real.ready = true
	W.Page("list")
	W.Click(W.Row("currentFirst").pill)
	W.env.SlashCmdList.CLEANQUESTTRACKER("compact")
	W.Settle()
	local both = client.db.currentFirst == false and real.Get("fontSize") == 12 and W.Bar():find("^1 change is") ~= nil
	W.Undo()
	local first = client.db.currentFirst == false and real.Get("fontSize") == 13
	W.Undo()
	check("D9d what isn't saved stays with a command, and both are taken back one by one", both and first and client.db.currentFirst == true and W.Bar() == "")
	W.env.SlashCmdList.CLEANQUESTTRACKER("compact")
	W.Settle()
	check("D9c a command is saved at once", real.Get("fontSize") == real.PRESETS.compact.fontSize and client.Get("fontSize") == real.Get("fontSize") and W.Bar() == "", W.Bar())
	-- What the tracker saves after a command isn't the command's: Undo leaves it, at once and with the next save.
	W.Page("text")
	W.Step("fontSize", 1)
	real.db.collapsed.Westfall, real.db.locked = nil, true
	W.env.SlashCmdList.CLEANQUESTTRACKER("comfortable")
	W.Settle()
	real.db.collapsed.Westfall, real.db.x, real.db.locked = true, -300, false
	O.Refresh()
	W.Undo()
	check("D9e Undo of a command leaves where the tracker is and which zones are folded", real.db.collapsed.Westfall == true and real.db.x == -300
		and client.db.x == -300 and client.db.locked == false and W.Bar() == "1 change is not on your tracker yet / Text size", W.Bar())
	W.Click(O.bar.save)
	check("D9f and so does the next save", real.db.x == -300 and real.db.locked == false and not O.AnyUnsaved())
	real.db.locked = true
	W.Page("general")
end

------------------------------------------------------------------------------------------------------------------------
-- Closing the window
------------------------------------------------------------------------------------------------------------------------
do
	local W = Open()
	local O, client, real = W.O, W.client, W.real
	local panel = W.Panel()
	W.Click(O.close)
	check("D10 with nothing changed the window closes at once", not panel:IsShown() and not real.HasDraft())
	W.Show()
	W.Module("thunder")
	W.Click(O.close)
	check("D10b a module that was only looked at isn't asked about either", not panel:IsShown() and real.ThemeKey() == "original")
	W.Show()
	check("D10c and the window opens at the one in use", client.ThemeKey() == "original" and W.Bar() == "", W.Bar())
	W.Page("text")
	W.Step("fontSize", 1)

	W.Click(O.close)
	local card = O.card
	check("D11 with something unsaved it asks", panel:IsShown() and card.on and card.over:IsVisible() and card.title.text == "Save your changes to Original?"
		and card.line.text == "1 change is not on your tracker yet.", card.title.text .. " / " .. card.line.text)
	W.Click(card.keep)
	check("D11b Keep editing: all is as it was", panel:IsShown() and not card.over:IsVisible() and client.Get("fontSize") == 14 and real.Get("fontSize") == 13)
	-- Esc: the game hides the window itself.
	local function Esc()
		panel:Hide()
		W.Settle()
	end
	Esc()
	local asked = panel:IsShown() and card.on
	Esc()
	check("D11c Esc asks too, and a second one goes back to the window", asked and panel:IsShown() and not card.on and client.Get("fontSize") == 14)
	O.Toggle()
	W.Settle()
	check("D11d the command that opens it too", panel:IsShown() and card.on)
	W.applied = 0
	W.Click(card.discard)
	check("D11e Discard closes it, and nothing was changed", not panel:IsShown() and real.Get("fontSize") == 13 and not real.HasDraft() and W.applied == 0)
	W.Show()
	check("D11f nor is it there the next time, and Undo has nothing of it", client.Get("fontSize") == 13 and not W.CanUndo() and W.Bar() == "" and not card.on)

	W.Step("fontSize", 1)
	W.Module("adventurer")
	W.Step("fontSize", -1)
	W.Module("framed")
	W.Click(O.close)
	check("D12 with more than one module it names them", card.title.text == "Save your changes?"
		and card.line.text == "2 changes in Original and Adventurer are not saved yet.", card.title.text .. " / " .. card.line.text)
	W.applied = 0
	W.Click(card.save)
	check("D12b saved, each has its own, and the tracker keeps the module it uses", not panel:IsShown() and real.ThemeKey() == "original" and real.Get("fontSize") == 14
		and real.db.themes.adventurer.changes.fontSize == 12 and W.applied == 1 and not real.HasDraft(), real.ThemeKey() .. W.applied)
	W.Show()
	W.Module("adventurer")
	W.Step("fontSize", -1)
	W.Click(O.close)
	check("D12c a module that isn't in use is saved and not put on the tracker, and it says so", card.title.text == "Save your changes to Adventurer?"
		and card.line.text == "Your tracker still uses Original. Saving won't change it." and card.save.label.text == "Save Adventurer", card.title.text .. " / " .. card.line.text)
	W.Click(card.save)
	check("D12d which it isn't", not panel:IsShown() and real.ThemeKey() == "original" and real.Get("fontSize") == 14 and real.db.themes.adventurer.changes.fontSize == 11)
	W.Show()
	W.Module("adventurer")
	W.Page("list")
	W.Click(W.Row("currentFirst").pill)
	W.Click(O.close)
	check("D12f with a Tracker setting it is what the tracker gets", card.title.text == "Save your changes?" and card.line.text == "1 change is not on your tracker yet."
		and card.save.label.text == "Save to tracker", card.title.text .. " / " .. card.line.text .. " / " .. card.save.label.text)
	W.Click(card.save)
	check("D12g and the module it uses stays", real.ThemeKey() == "original" and real.db.currentFirst == false)
	W.Show()
	W.Module("adventurer")
	W.Click(O.bar.save)
	W.Page("text")
	W.Close()

	-- A command while it asks.
	W.Show()
	W.Step("fontSize", 1)
	W.Click(O.close)
	local first = card.on
	real.ready = true
	W.env.SlashCmdList.CLEANQUESTTRACKER("reset")
	W.Settle()
	check("D12e with nothing left to save it no longer asks", first and not card.on and not card.over:IsVisible() and panel:IsShown() and not O.AnyUnsaved())
	W.Module("adventurer")
	W.Step("fontSize", -1)
	W.Step("fontSize", -1)
	W.Click(O.bar.save)
	W.Close()

	-- All of the game's interface is hidden (Alt Z, a film) and comes back: the window with its draft too.
	W.Show()
	W.Step("fontSize", 1)
	W.env.UIParent.shown = false
	W.Run(panel, "OnHide")
	W.env.UIParent.shown = nil
	W.Run(panel, "OnShow")
	W.Settle()
	check("D13 hidden with all of the interface, it keeps what isn't saved", real.HasDraft() and client.Get("fontSize") == 12 and not card.on and W.Bar() ~= "", W.Bar())
end

------------------------------------------------------------------------------------------------------------------------
-- A default that isn't what the player has: a quest's hover style, which was brighter text until every module came with a card
------------------------------------------------------------------------------------------------------------------------
do
	local function Pick(W, style) -- with the arrow, as a player does
		for _ = 1, 4 do
			if W.client.Get("questHover") ~= style then
				W.Click(W.Row("questHover").signs[W.client.Get("questHover") == "words" and 2 or style == "card" and 2 or 1])
			end
		end
		assert(W.client.Get("questHover") == style, style)
	end
	local W = Window({ schema = 8, questHover = "words" }) -- from 1.1.1
	W.Show()
	local O, client, real = W.O, W.client, W.real
	local spec = O.SETTINGS.questHover
	W.Page("text")
	local own = real.Get("questHover") .. " " .. tostring(W.In(function() return O.IsChanged(spec) end))
	Pick(W, "card")
	local tried = real.Get("questHover") .. " " .. client.Get("questHover") .. " " .. W.O.bar.title.text
	Pick(W, "words")
	check("D14 who has brighter text still can try the card, and going back leaves nothing to save", own == "words true"
		and tried == "words card 1 change is not on your tracker yet" and not O.AnyUnsaved() and real.Get("questHover") == "words", own .. " / " .. tried)
	W.Click(O.reset)
	W.Click(O.bar.save)
	local reset = real.Get("questHover") .. " " .. tostring(W.In(function() return O.IsChanged(spec) end))
	W.Undo()
	check("D14b resetting the module gives them the card, and Undo their brighter text back", reset == "card false" and real.Get("questHover") == "words",
		reset .. " / " .. real.Get("questHover"))

	W = Window({ schema = 18, questHover = "words", theme = "darnassus", themes = { darnassus = { changes = { questHover = "card" } } } })
	W.Show()
	O, client, real = W.O, W.client, W.real
	W.Page("text")
	Pick(W, "edge")
	local unsaved = O.AnyUnsaved()
	Pick(W, "card")
	check("D14c a card from before it was the default: another and back is no change to save", unsaved and not O.AnyUnsaved())
	Pick(W, "words")
	W.Click(O.bar.save)
	check("D14d brighter text that is picked is saved as picked", real.db.themes.darnassus.changes.questHover == "words" and real.Get("questHover") == "words")
	W.Close()

	-- The room round a zone's quests goes along with the zone style.
	W = Window({ schema = 19, theme = "framed" })
	W.Show()
	W.Page("zones")
	W.In(function() W.client.Set("zoneStyle", "sunken") W.O.ReadUnsaved() end)
	local count, padding = #W.O.Unsaved("framed"), W.In(function() return W.client.Get("zonePad") end)
	W.In(function() W.client.Set("zonePad", 12) W.O.ReadUnsaved() end)
	check("D15 choosing Sunken is one change, its padding with it, and moving that too is another", count == 1 and padding == 10 and #W.O.Unsaved("framed") == 2,
		count .. " " .. padding .. " " .. #W.O.Unsaved("framed"))
	W.Close()
	W = Window({ schema = 19, theme = "framed", themes = { framed = { changes = { zoneStyle = "sunken", zonePad = 10 } } } }) -- set while it was Flat
	W.Show()
	W.In(function() W.client.Set("zonePad", 12) end)
	local moved = W.In(function() return W.client.IsDrafted("framed") end)
	W.In(function() W.client.Set("zonePad", 10) end)
	check("D15b moved and put back it is no change to save", moved and not W.In(function() return W.client.IsDrafted("framed") end))
	W.Close()

	local shows = {}
	W = Window({}) -- a new player
	W.Show()
	for _, theme in ipairs(W.client.THEMES) do
		W.Module(theme.key)
		W.Page("text")
		shows[#shows + 1] = W.Row("questHover").word.text .. (W.In(function() return W.O.IsChanged(W.O.SETTINGS.questHover) end) and " changed" or "")
	end
	check("D14e the page says Card for a new player in every module, and that nothing was changed", table.concat(shows, ", ") == "Card, Card, Card, Card, Card",
		table.concat(shows, ", "))
	W.Close("discard")
end
