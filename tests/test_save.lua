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
	W.Page("border")
	W.Click(W.Choice("borderFinish", "silver"))
	W.Page("colours")
	W.Open("colorBadge")
	W.Click(W.Choice("colorBadge", "1f9eff"))
	W.Page("general")
	W.Click(W.Row("animSpeed").signs[1])
	check("D1e it names three and counts the rest, those of the tracker too", W.Bar():find("^5 changes are not on your tracker yet / .+, .+, .+ and 2 more$") ~= nil
		and O.tracker.dot:IsVisible(), W.Bar())

	W.Click(O.bar.save)
	check("D2 Save to tracker: all of it, drawn once", W.applied == 1 and real.Get("fontSize") == 14 and real.Get("bars") == false
		and real.Get("borderFinish") == "silver" and real.Get("colorBadge") == "1f9eff" and real.db.animSpeed == "off", W.applied)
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
	check("D4 Discard drops it, and the real tracker isn't drawn for it", client.Get("fontSize") == 13 and client.Get("borderFinish") ~= "silver"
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
	check("D5b changed there it says both", W.Bar() == "This is a preview of Thunder Bluff, with 1 change / Your tracker still uses Darnassus"
		and O.bar.discard:IsVisible(), W.Bar())
	W.Module("darnassus")
	check("D5c back on the one in use there is nothing to save of it", W.Bar() == "" and W.Tab("thunder") == "1 not saved" and client.Get("fontSize") == 13, W.Bar())
	W.Step("fontSize", -1)
	W.Module("thunder")
	W.Click(O.bar.save)
	check("D6 Use puts it on the tracker with its changes, and the other keeps its own unsaved", real.ThemeKey() == "thunder" and real.Get("fontSize") == 14
		and Uses() == "thunder" and W.Tab("darnassus") == "1 not saved" and real.db.themes.darnassus == nil
		and W.Bar() == "Saved. Thunder Bluff is on your tracker / Undo takes the save back too", W.Bar() .. " " .. W.Tab("darnassus"))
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
	check("D12c the module that is open and was changed goes on the tracker, and it says so", card.title.text == "Save your changes to Adventurer?"
		and card.line.text == "Saving also puts Adventurer on your tracker.", card.title.text .. " / " .. card.line.text)
	W.Click(card.save)
	check("D12d which it does", real.ThemeKey() == "adventurer" and real.Get("fontSize") == 11)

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
