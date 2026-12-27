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
		and O.shelf.tracker.dot:IsVisible(), W.Bar())

	W.Click(O.bar.save)
	check("D2 Save to tracker: all of it, drawn once", W.applied == 1 and real.Get("fontSize") == 14 and real.Get("bars") == false
		and real.Get("titleStyle") == "band" and real.Get("colorBadge") == "1f9eff" and real.db.animSpeed == "off", W.applied)
	check("D2b it says so for a moment, without a button", W.Bar() == "Saved. Original is on your tracker / Your tracker is up to date"
		and not O.bar.save:IsVisible() and not O.bar.discard:IsVisible() and not O.bar.dot:IsVisible(), W.Bar())
	check("D2c and nothing is marked any more", W.Tab("original") == "Your settings" and not O.items.text.dot:IsVisible() and not O.shelf.tracker.dot:IsVisible(), W.Tab("original"))
	W.Settle(6)
	check("D2d then it goes, and the window is as tall as it was", W.Bar() == "" and W.Panel():GetHeight() == tall and not O.Motion.Busy(), W.Panel():GetHeight())

	check("D3 what is saved can't be taken back: neither arrow has anything", not W.CanUndo() and not W.CanRedo() and W.Last() == nil and W.In(O.Draw.LastUndone) == nil)
	W.Page("text")
	W.Step("fontSize", 1)
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	W.applied = 0
	W.Click(O.bar.discard)
	W.Off()
	check("D4 Discard drops it, and the real tracker isn't drawn for it", client.Get("fontSize") == 14 and client.Get("bars") == false
		and W.applied == 0 and not O.AnyUnsaved(), W.applied)
	check("D4a the bar stays for a moment, with the way back", W.Bar() == "Changes discarded / Undo brings them back" and W.CanUndo() and not W.CanRedo() and W.Offers() == "", W.Bar() .. W.Offers())
	W.Undo()
	check("D4b which can be undone, and each of them after it", client.Get("fontSize") == 15 and client.Get("bars") == true and W.Bar():find("^2 changes") ~= nil
		and W.Last() == "Show progress bars, on" and W.Offers() == "Discard, Save to tracker", W.Bar())
	W.Page("text")
	W.Click(W.Row("fontSize").back)
	check("D4c the arrow on a line drops that one", client.Get("fontSize") == 14 and client.Get("zoneSize") == TEST.Q.defaults.zoneSize + 1
		and W.Bar():find("^1 change is") ~= nil, W.Bar())
	W.Step("fontSize", 1)
	W.Step("fontSize", -1)
	check("D4d what is changed back by hand is no change", W.Bar():find("^1 change is") ~= nil and not W.Row("fontSize").back:IsVisible())
	W.Click(O.bar.discard)
	W.Off()
	W.Settle(8)
	check("D4e after a while the bar goes, and what was dropped is gone", W.Bar() == "" and W.Last() == nil and not W.CanUndo(), W.Bar())
end

------------------------------------------------------------------------------------------------------------------------
-- Undo and Redo: the two arrows in the bar
------------------------------------------------------------------------------------------------------------------------
do
	local W = Open()
	local O, client, real = W.O, W.client, W.real
	local undo, redo = O.bar.undo, O.bar.redo
	check("D30 with nothing changed there are no arrows", not undo:IsVisible() and not redo:IsVisible())
	W.Page("title")
	W.Click(W.Choice("titleStyle", "band"))
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	W.Off()
	W.Settle()
	local names = W.Bar()
	check("D30b a change brings them, Redo dimmed with nothing to do", W.CanUndo() and redo:IsVisible() and not redo:IsEnabled()
		and math.abs(redo:GetAlpha() - O.Draw.DIM) < 0.01 and undo:GetAlpha() == 1, redo:GetAlpha())
	W.On(undo)
	local says = O.bar.line.text
	W.Off()
	check("D30c with the mouse on Undo the bar says what it does, and then again what isn't saved", says == "Undo puts Show progress bars back to on"
		and W.Bar() == names, says .. " / " .. W.Bar())
	W.Undo()
	check("D31 Undo takes the last one back, and says the next", client.Get("bars") == true and client.Get("titleStyle") == "band"
		and O.bar.line.text == "Undo puts Title style back to Line" and W.Bar():find("^1 change is not on your tracker yet") ~= nil, W.Bar())
	W.On(redo)
	says = O.bar.line.text
	check("D31b Redo too", W.CanRedo() and redo:GetAlpha() == 1 and says == "Redo sets Show progress bars to off", says)
	W.Page("text")
	W.Undo()
	check("D32 the last one: it goes to its page, and the bar stays with Redo", client.Get("titleStyle") == "line" and select(2, O.Showing()) == "title"
		and W.Bar() == "Title style is Line again / Nothing left to save" and not undo:IsEnabled() and W.CanRedo() and not O.AnyUnsaved(), W.Bar())
	check("D32b the other buttons keep their places, dimmed", O.bar.discard:IsVisible() and not O.bar.discard:IsEnabled() and O.bar.save:IsVisible()
		and not O.bar.save:IsEnabled() and W.Offers() == "", W.Offers())
	W.Settle(20)
	check("D32c as long as the mouse is on an arrow", W.Bar() == "Title style is Line again / Nothing left to save" and W.CanRedo(), W.Bar())
	W.Redo()
	check("D33 Redo makes them again, one by one", client.Get("titleStyle") == "band" and client.Get("bars") == true and W.Offers() == "Discard, Save to tracker"
		and O.bar.line.text == "Redo sets Show progress bars to off", W.Bar())
	W.Redo()
	W.Off()
	check("D33b to the last", client.Get("bars") == false and not W.CanRedo() and W.CanUndo() and W.Bar() == names and select(2, O.Showing()) == "bars", W.Bar())
	W.Undo()
	W.Page("text")
	W.Step("fontSize", 1)
	check("D34 a new change ends Redo", not W.CanRedo() and client.Get("bars") == true and W.Last() == "Text size, 14", W.Last())
	W.Undo()
	W.Undo()
	W.Off()
	W.Settle(8)
	check("D35 with the mouse away the bar goes after a while, and what Redo had with it", W.Bar() == "" and not redo:IsVisible() and W.In(O.Draw.LastUndone) == nil and not O.Motion.Busy(), W.Bar())
	W.Page("text")
	W.Step("fontSize", 1)
	check("D35b so the next change has nothing to redo", not W.CanRedo() and W.CanUndo())
	W.Click(O.bar.save)
	check("D36 Save ends both", not undo:IsVisible() and not redo:IsVisible() and W.Last() == nil and real.Get("fontSize") == 14)

	-- As with Discard: the open module, and Tracker settings.
	W.Step("fontSize", 1)
	W.Module("thunder")
	local other = undo:IsVisible() and W.CanUndo()
	W.Page("text")
	W.Step("fontSize", -1)
	W.Page("sorting")
	W.Click(W.Row("currentFirst").pill)
	W.Module("original")
	check("D37 another module's changes aren't undone from this one, those of Tracker settings are", not other and W.Last() == "Current zone first, off", W.Last())
	W.Undo()
	check("D37b and then its own", client.db.currentFirst == true and client.ThemeKey() == "original" and W.Last() == "Text size, 15", W.Last())
	W.Undo()
	check("D37c and no further", not W.CanUndo() and client.Get("fontSize") == 14 and W.Tab("thunder") == "1 not saved" and O.bar.line.text == "1 change in Thunder Bluff is still not saved",
		O.bar.line.text)
	W.Off()
	W.Settle(8)
	check("D37d what is left in another module is what the bar goes on with", W.Bar():find("^1 change in Thunder Bluff is not saved yet") ~= nil and not undo:IsVisible()
		and W.Offers() == "Save Thunder Bluff", W.Bar())
	W.Module("thunder")
	check("D37e where its own is still to undo", W.Last() == "Text size, 12" and W.CanUndo() and not W.CanRedo(), W.Last())
	W.Undo()
	W.Off()
	check("D37f there Use stays as it is", W.Offers() == "Use Thunder Bluff" and W.Bar() == "Text size is 13 again / Nothing left to save", W.Bar() .. W.Offers())
	W.Click(O.bar.save)
	check("D37g and is the last word", real.ThemeKey() == "thunder" and not W.CanRedo() and W.Bar():find("^Saved") ~= nil, W.Bar())

	-- Colours have no words of their own.
	W.Module("original")
	W.Page("colours")
	W.Open("colorBadge")
	W.Click(W.Choice("colorBadge", "1f9eff"))
	W.Click(O.reset)
	W.On(undo)
	says = O.bar.line.text
	W.Undo()
	says = says .. ", " .. O.bar.line.text
	W.On(redo)
	says = says .. ", " .. O.bar.line.text
	check("D38 Reset to default is one step", says == "Undo brings your Original settings back, Undo puts Party badge colour back to module default, Redo resets Original to default", says)
	W.Close()
	W.Show()
	check("D39 closing the window ends it all", W.Bar() == "" and W.Last() == nil and W.In(O.Draw.LastUndone) == nil, W.Bar())

	-- A controller presses no mouse button, and two quick clicks are two steps.
	W.Page("text")
	W.Step("fontSize", 1)
	W.Tap(undo)
	local back = client.Get("fontSize")
	W.Tap(redo)
	check("D40 with a controller", back == 13 and client.Get("fontSize") == 14, back .. " " .. client.Get("fontSize"))
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	for _ = 1, 2 do
		W.Down(undo)
		W.Settle(0.03)
		W.Up()
		W.Settle(0.03)
	end
	check("D41 two quick clicks are two steps", client.Get("fontSize") == 13 and not O.AnyUnsaved(), client.Get("fontSize"))

	-- What is saved from outside the window, as a corner of the tracker that is dragged, is no step's any more.
	W.Page("size")
	W.Step("width", 1)
	W.Page("text")
	W.Step("fontSize", 1)
	real.db.width = 400
	O.Refresh()
	W.Undo()
	check("D43 Undo leaves what was saved elsewhere meanwhile", not W.CanUndo() and real.db.width == 400 and not O.AnyUnsaved(), real.db.width)
	W.Page("size")
	W.Step("width", 1)
	W.Undo()
	real.db.width = 380
	O.Refresh()
	W.Settle()
	check("D43b and Redo", not W.CanRedo() and real.db.width == 380, real.db.width)
	real.db.width = 320
	O.Refresh()
	W.Off()
	W.Settle(8)

	-- A press that is slid off changes nothing: what was dropped can still be brought back. Another module ends that.
	W.Page("text")
	W.Step("fontSize", 1)
	W.Click(O.bar.discard)
	W.Page("bars")
	W.Down(W.Row("bars").pill)
	W.Settle(0.1)
	W.Off()
	W.Settle(0.1)
	W.Up()
	W.Settle()
	local bar = W.Bar()
	W.Undo()
	check("D44 a press that is slid off leaves the way back", bar == "Changes discarded / Undo brings them back" and client.Get("fontSize") == 14, bar)
	W.Undo()
	local module = client.ThemeKey()
	W.Module(module == "original" and "framed" or "original")
	W.Page("sorting")
	W.Click(W.Row("currentFirst").pill)
	W.Module(module)
	check("D45 a module that is clicked ends Redo in the one before", not W.CanRedo() and W.CanUndo() and W.Last() == "Current zone first, off", W.Last())
	W.Undo()

	-- What is put back by hand is no change any more, and the next one has only itself to undo.
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	W.Click(W.Row("bars").pill)
	local none = W.Last() == nil and not undo:IsVisible()
	W.Page("text")
	W.Step("fontSize", 1)
	W.Undo()
	check("D42 a change that is put back by hand is nothing to undo, then or later", none and not W.CanUndo() and client.Get("fontSize") == 13 and client.Get("bars") == true)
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
		and W.Bar() == "Preview of Thunder Bluff / Your tracker still uses Darnassus" and O.bar.save.label.text == "Use Thunder Bluff"
		and not O.bar.discard:IsVisible(), W.Bar())
	W.Page("text")
	W.Step("fontSize", 1)
	check("D5b changed there it says both", W.Bar() == "Preview of Thunder Bluff, with 1 change / Your tracker still uses Darnassus. Saving won't change it"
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
	check("D6b what was saved is not to be undone, and the other module's still is", not W.CanUndo() and W.In(function()
		client.SetTheme("darnassus")
		return W.Last()
	end) == "Text size, 12", W.Last())
	-- What all of them share goes with whichever is saved.
	W.Module("darnassus")
	W.Page("sorting")
	W.Click(W.Row("currentFirst").pill)
	W.Click(O.bar.save)
	check("D6c a shared one is saved with the open module", real.db.currentFirst == false and real.Get("fontSize") == 12)
	W.Module("darnassus")
	W.Click(O.reset)
	check("D7 Reset to default is a change like any other", client.Get("fontSize") == 13 and real.Get("fontSize") == 12
		and W.Bar() == "1 change is not on your tracker yet / Text size", W.Bar())
	W.Click(O.bar.save)
	check("D7b saved, the module has nothing of its own", real.db.themes.darnassus == nil and real.Get("fontSize") == 13 and W.Tab("darnassus") == "Default", W.Tab("darnassus"))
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
	Says("D14 looked at", "Preview of Thunder Bluff", STILL, "Use Thunder Bluff")
	W.Step("fontSize", 1)
	Says("D14b changed", "Preview of Thunder Bluff, with 1 change", STILL .. STAYS, "Discard, Save Thunder Bluff, Use Thunder Bluff")
	W.Module("framed")
	Says("D14c another one, with nothing changed", "Preview of Framed. 1 change in Thunder Bluff is not saved yet", STILL .. STAYS, "Save Thunder Bluff, Use Framed")
	W.Module("adventurer")
	W.Step("fontSize", 1)
	Says("D14d two changed", "Preview of Adventurer, with 1 change", STILL .. STAYS, "Discard, Save all changes, Use Adventurer")
	W.Module("framed")
	Says("D14e a third one", "Preview of Framed. 2 changes in other modules are not saved yet", STILL .. STAYS, "Save all changes, Use Framed")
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
	Says("D14h with that, saving changes the tracker as well", "Preview of Framed. 3 changes in other modules are not saved yet", STILL .. UPDATES, "Save all changes, Use Framed")

	-- All of it, and the tracker keeps the module it uses.
	W.applied = 0
	W.Click(O.bar.keep)
	check("D15 Save all changes: each module has its own, drawn once, and the tracker uses what it did", real.ThemeKey() == "darnassus" and client.ThemeKey() == "framed"
		and Changed("thunder") == 14 and Changed("adventurer") == 14 and real.Get("fontSize") == 14 and W.applied == 1 and not O.AnyUnsaved(), W.applied)
	Says("D15b it says so, and Use stays", "Saved all changes", STILL .. " and is up to date", "Use Framed")
	W.Settle(6)
	Says("D15d then it is a preview again", "Preview of Framed", STILL, "Use Framed")
	check("D15e and none of it is to be undone", not W.CanUndo() and W.In(O.Draw.LastChange) == nil)
	for _, key in ipairs({ "thunder", "adventurer", "darnassus" }) do
		W.Module(key)
		W.Step("fontSize", 1)
	end

	-- The one in use alone.
	W.Module("darnassus")
	W.Down(O.bar.save)
	W.Up()
	local save = O.bar.save
	check("D16 Save to tracker: as it goes the button says what it did, and offers nothing", save.label.text == "Save to tracker" and not save.offered)
	W.Down(save)
	W.Up()
	check("D16b so the second of a double click saves nothing more", real.Get("fontSize") == 15 and Changed("thunder") == 14 and Changed("adventurer") == 14, real.Get("fontSize"))
	W.Settle(1)
	Says("D16c it says what is left", "Saved. Darnassus is on your tracker", "2 changes in other modules are still not saved", "")
	W.Settle(6)
	Says("D16d and then offers that", "2 changes in other modules are not saved yet", STILL .. STAYS, "Save all changes")
	W.Module("thunder")
	W.Click(O.bar.discard)
	W.Off()
	W.Settle(8)
	Says("D17 Discard drops what is changed in the open module, and nothing else", "Preview of Thunder Bluff. 1 change in Adventurer is not saved yet", STILL .. STAYS,
		"Save Adventurer, Use Thunder Bluff")
	W.Module("adventurer")
	W.applied = 0
	W.Click(O.bar.keep)
	Says("D18 one module saved, and the tracker is as it was", "Saved Adventurer", STILL .. ", as it was", "Use Adventurer")
	check("D18b which it is", real.ThemeKey() == "darnassus" and real.Get("fontSize") == 15 and Changed("adventurer") == 15 and W.Tab("adventurer") == "Your settings")
	W.Step("fontSize", 1)
	Says("D18c a change ends that at once", "Preview of Adventurer, with 1 change", STILL .. STAYS, "Discard, Save Adventurer, Use Adventurer")
	W.Click(O.bar.keep)
	W.Module("thunder")
	Says("D18d and so does another module", "Preview of Thunder Bluff", STILL, "Use Thunder Bluff")

	-- From the one in use, what is in another.
	W.Step("fontSize", 1)
	W.Module("darnassus")
	W.Click(O.bar.save)
	check("D19 the only button saves the other module there", Changed("thunder") == 15 and real.ThemeKey() == "darnassus" and W.Offers() == ""
		and W.Bar() == "Saved Thunder Bluff / " .. STILL .. ", as it was", W.Bar())
	W.Settle(6)
	check("D19b and the bar goes", W.Bar() == "" and not O.Motion.Busy(), W.Bar())

	-- Tracker settings, which are the same in every module.
	W.Module("thunder")
	W.Page("sorting")
	W.Click(W.Row("currentFirst").pill)
	Says("D20 only a Tracker setting", "Preview of Thunder Bluff, with 1 change in Tracker settings", STILL .. UPDATES, "Discard, Save Tracker settings, Use Thunder Bluff")
	W.Click(O.bar.keep)
	check("D20b saved, the tracker has it with its own module", real.db.currentFirst == false and real.ThemeKey() == "darnassus"
		and W.Bar() == "Saved Tracker settings / " .. STILL .. " and is up to date", W.Bar())
	W.Page("size")
	W.Step("scale", 1)
	Says("D20c a size that is tried", "Preview of Thunder Bluff, with 1 change in Tracker settings", STILL .. UPDATES, "Discard, Save Tracker settings, Use Thunder Bluff")
	W.Page("text")
	W.Step("fontSize", 1)
	W.Module("darnassus")
	Says("D20d in the module in use, with another one changed", "1 change is not saved yet", "Tracker scale: your tracker shows it while you try", "Discard, Save all changes, Save to tracker")
	W.Click(O.bar.keep)
	W.Settle(6)
	check("D20e saved, the size stays", real.db.scale == 1.01 and Changed("thunder") == 16 and W.Bar() == "" and not O.AnyUnsaved(), real.db.scale)
	W.Module("thunder")
	W.Step("fontSize", 1)
	W.Module("darnassus")
	W.Page("size")
	W.Step("scale", 1)
	W.Click(O.bar.discard)
	W.Off()
	W.Settle(8)
	check("D20g Discard puts it back, and the other module's stays", real.db.scale == 1.01 and W.Offers() == "Save Thunder Bluff", W.Offers())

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
		and Changed("thunder") == 16 and W.Offers() == "Discard, Save all changes, Save to tracker", W.Offers())
	W.Click(O.bar.discard)
	Type("16")
	W.On(O.bar.save)
	W.Settle(0.2)
	O.bar.save:GetScript("OnClick")(O.bar.save, "LeftButton")
	W.Settle()
	check("D22c nor with a controller, which presses no mouse button", client.Get("fontSize") == 16 and real.Get("fontSize") == size and Changed("thunder") == 16, W.Offers())
	W.Click(O.bar.discard)
	W.Undo()
	W.Click(O.bar.save)
	check("D22d the next click does what it says", real.Get("fontSize") == 16 and Changed("thunder") == 16, W.Bar())

	-- With nothing left while the bar goes, its buttons do nothing.
	W.Module("thunder")
	W.Click(O.bar.discard)
	W.Module("darnassus")
	W.Step("fontSize", 1)
	W.Settle(1)
	W.Down(W.Row("fontSize").back)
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
	check("D25 after an error in a save the bar still says what is so", not fine and W.Bar() == "Preview of Framed / " .. STILL, W.Bar())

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
	W.Page("size")
	W.Step("scale", 1)
	check("D8 the size on the screen is shown on the real tracker while it is tried, and the bar says that", real.db.scale == 1.01 and W.applied >= 1
		and W.Bar() == "1 change is not saved yet / Tracker scale: your tracker shows it while you try", W.Bar() .. W.applied)
	W.applied = 0
	W.Click(O.bar.discard)
	check("D8b Discard puts it back there", real.db.scale == 1 and W.applied == 1 and W.Bar():find("^Changes discarded") ~= nil, real.db.scale .. " " .. W.applied)
	W.Step("width", 1)
	W.applied = 0
	W.Close("discard")
	check("D8c closing the window without saving too", real.db.width == 320 and W.applied == 1 and not real.HasDraft(), real.db.width .. " " .. W.applied)
	W.Show()
	W.Page("size")
	W.Step("width", 1)
	W.env.WOW.Fire("PLAYER_LOGOUT")
	check("D8d and leaving the game", real.db.width == 320 and not real.HasDraft(), real.db.width)
	W.Close()
	real.db.autoHeight = false
	W.Show()
	W.Page("size")
	W.Click(W.Row("autoHeight").pill)
	W.Click(O.bar.save)
	local on = real.db.autoHeight
	check("D8e a switch that was off is on once it is saved", on == true and W.Bar():find("^Saved") ~= nil and not W.CanUndo(), W.Bar())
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
	W.Page("sorting")
	W.Click(W.Row("currentFirst").pill)
	W.env.SlashCmdList.CLEANQUESTTRACKER("compact")
	W.Settle()
	local both = client.db.currentFirst == false and real.Get("fontSize") == 12 and W.Bar():find("^1 change is") ~= nil
	check("D9d what isn't saved stays with a command, which ends what there was to undo", both and not W.CanUndo() and not W.CanRedo(), W.Bar())
	W.Click(O.bar.discard)
	W.env.SlashCmdList.CLEANQUESTTRACKER("compact")
	W.Settle()
	check("D9c a command is saved at once", real.Get("fontSize") == real.PRESETS.compact.fontSize and client.Get("fontSize") == real.Get("fontSize") and W.Bar() == "", W.Bar())
	-- What the tracker saves after a command stays, also with the next save.
	W.Page("text")
	W.Step("fontSize", 1)
	real.db.collapsed.Westfall, real.db.locked = nil, true
	W.env.SlashCmdList.CLEANQUESTTRACKER("comfortable")
	W.Settle()
	real.db.collapsed.Westfall, real.db.x, real.db.locked = true, -300, false
	O.Refresh()
	check("D9e where the tracker is and which zones are folded is so in the window", real.db.collapsed.Westfall == true and client.db.x == -300
		and client.db.locked == false and W.Bar() == "", W.Bar())
	W.Step("fontSize", 1)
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
	W.Page("sorting")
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
	local row = W.Row("reset")
	check("D12e /cqt reset asks first, where Reset all settings is", first and not card.on and panel:IsShown() and O.open == "reset" and select(2, O.Showing()) == "general"
		and row.body.reset:IsVisible() and O.AnyUnsaved() and W.Text("Resets your tracker now. You can't undo it.") ~= nil, tostring(O.open))
	W.Click(row.body.reset)
	check("D12h which it does for good, with what wasn't saved", not O.AnyUnsaved() and W.Bar() == "" and not W.CanUndo() and real.Get("fontSize") == 13, W.Bar())
	W.Close()
	W.env.SlashCmdList.CLEANQUESTTRACKER("reset")
	W.Settle()
	check("D12i and opens the window for it", panel:IsShown() and O.open == "reset" and W.Row("reset").body.reset:IsVisible())
	W.Page("text")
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
	local function Pick(W, style) -- its picture, as a player does
		W.Click(W.Choice("questHover", style))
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
	check("D14b resetting the module gives them the card", reset == "card false", reset)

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

	-- Quest area padding is one of a layout preset's sizes.
	W = Window({ schema = 19, theme = "framed" })
	W.Show()
	W.Page("spacing")
	W.In(function() W.client.Set("zoneStyle", "sunken") W.O.ReadUnsaved() end)
	local count, padding = #W.O.Unsaved("framed"), W.In(function() return W.client.Get("zonePad") end)
	W.In(function() W.client.ApplyPreset("compact") W.O.ReadUnsaved() end)
	local compact = #W.O.Unsaved("framed")
	W.In(function() W.client.Set("zonePad", 12) W.O.ReadUnsaved() end)
	check("D15 choosing Sunken is one change and leaves the padding, Compact is another, and moving the padding too a third", count == 1 and padding == 8
		and compact == 2 and #W.O.Unsaved("framed") == 3, count .. " " .. padding .. " " .. compact .. " " .. #W.O.Unsaved("framed"))
	W.Close()
	W = Window({ schema = 21, theme = "framed", themes = { framed = { changes = { zoneStyle = "sunken", zonePad = 10 } } } })
	W.Show()
	W.In(function() W.client.Set("zonePad", 12) end)
	local moved = W.In(function() return W.client.IsDrafted("framed") end)
	W.In(function() W.client.Set("zonePad", 10) end)
	check("D15b moved and put back it is no change to save", moved and not W.In(function() return W.client.IsDrafted("framed") end))
	W.Close()
	-- Until schema 21 the padding counted the 3 for the shadow of sunken quests, and Compact had Comfortable's.
	local function Pads(themes, more)
		local saved = { schema = 20, modulesSchema = 20, themes = themes }
		for key, value in pairs(more or {}) do
			saved[key] = value
		end
		local opened = Window(saved)
		local says = {}
		for _, theme in ipairs(opened.client.THEMES) do
			local entry = opened.real.db.themes[theme.key]
			opened.client.SetTheme(theme.key)
			says[#says + 1] = opened.client.Get("zonePad") .. (entry and entry.changes.zonePad and "!" or "") .. " " .. opened.client.PresetName()
		end
		return table.concat(says, ", ")
	end
	local pads = Pads({ adventurer = { changes = { zoneStyle = "flat", zonePad = 10, questGap = 3 } }, thunder = { changes = { zonePad = 10 } },
		darnassus = { changes = { questGap = 3 } }, framed = { changes = { zonePad = 10, questGap = 3 } } }, { zonePad = 7 })
	check("D15c padding from before is as much as it was", pads == "8 comfortable, 10! custom, 10! custom, 7! custom, 8 custom", pads)
	local function Tight(more)
		local values = { fontSize = 12, zoneSize = 14, spacing = 1, questGap = 2, zoneGap = 6, indent = 2, barGap = 2, poiSize = 20 }
		for key, value in pairs(more or {}) do
			values[key] = value
		end
		return values
	end
	pads = Pads({ framed = { changes = Tight() }, adventurer = { changes = Tight({ zonePad = 13 }) }, thunder = { changes = Tight({ zonePad = 1 }) },
		darnassus = { changes = Tight({ backdrop = false, zonePad = 8 }) } }, Tight())
	check("D15d who was on Compact still is, but where the padding was moved", pads == "5 compact, 5! compact, 10! custom, 0! custom, 8 custom", pads)

	-- Until schema 27 one text shadow was for quests, zone names and the title. The two others start with a deep one now, but for who chose.
	local function Edges(plain, title)
		local split = Window({ schema = 25, modulesSchema = 25, textEdge = plain, titleEdge = title,
			themes = { thunder = { changes = { textEdge = "game" } }, framed = { changes = {} } } })
		local edges = {}
		for _, theme in ipairs(split.client.THEMES) do
			split.client.SetTheme(theme.key)
			edges[#edges + 1] = split.client.Get("textEdge") .. " " .. split.client.Get("titleEdge") .. " " .. split.client.Get("zoneEdge")
		end
		return table.concat(edges, ", ")
	end
	local REST = ", game shadow shadow, shadow shadow shadow, game game game, shadow shadow shadow"
	local chose, never, before = Edges("outline"), Edges("game"), Edges("game", "game")
	check("D15h the title and the zone names have a deep shadow, or the edge the player chose for all of it", chose == "outline outline outline" .. REST
		and never == "game shadow shadow" .. REST and before == never, chose .. " / " .. never .. " / " .. before)

	-- Until schema 21 each module had a colour for what the search finds: the one there is now is that of the module in use.
	local function Found(theme, themes, plain)
		local opened = Window({ schema = 20, modulesSchema = 20, theme = theme, colorSearch = plain, themes = themes })
		local color, left = opened.client.HexColor(opened.real.db.colorSearch), ""
		for name, entry in pairs(opened.real.db.themes) do
			left = left .. (entry.changes and entry.changes.colorSearch and name or "")
		end
		for _, one in ipairs(opened.client.THEMES) do -- and the same in all of them
			opened.client.SetTheme(one.key)
			left = left .. (opened.client.Color("colorSearch") ~= color and one.key or "")
		end
		return opened.real.db.colorSearch .. left
	end
	local kept = { Found("darnassus"), Found("thunder", { thunder = { changes = { colorSearch = "aa0000" } }, framed = { changes = { colorSearch = "00aa00" } } }),
		Found("framed", { framed = { changes = {} } }, "bb0000"), Found("original", { thunder = { changes = { colorSearch = "aa0000" } } }, "bb0000"),
		Found("adventurer"), Found() }
	-- From the released version, where a border or a background makes it Framed on the way.
	for _, more in ipairs({ {}, { border = true }, { backdrop = true }, { schema = 14, border = true }, { theme = "darnassus" } }) do
		local saved = { schema = 8, colorSearch = "cc0000" }
		for key, value in pairs(more) do
			saved[key] = value
		end
		local opened = Window(saved)
		kept[#kept + 1] = opened.real.db.theme .. " " .. opened.real.db.colorSearch
	end
	check("D15f and from 1.1.1 it is still the player's own, with a border or a background too", table.concat(kept, ", ", 7)
		== "original cc0000, framed cc0000, framed cc0000, framed cc0000, darnassus 8fdcff", table.concat(kept, ", ", 7))
	-- Until schema 22 Quest level was each module's, and the untracked marker the same in all of them.
	local function Swapped(saved)
		local opened = Window(saved)
		local db, says = opened.real.db, {}
		for _, one in ipairs(opened.client.THEMES) do
			opened.client.SetTheme(one.key)
			local marker = opened.In(opened.client.Tracker.MarkerStyle)
			says[#says + 1] = marker or "none"
			local entry = db.themes[one.key]
			says[#says + 1] = entry and (entry.changes.levels ~= nil or entry.changes.questType ~= nil) and "left behind" or nil
		end
		return tostring(db.levels) .. " " .. tostring(db.questType) .. " " .. table.concat(says, " ")
	end
	local themed = { thunder = { changes = { levels = false } }, darnassus = { changes = { questType = false } } }
	local swapped = { Swapped({ schema = 21, modulesSchema = 21, theme = "thunder", themes = themed, markerStyle = "eye" }),
		Swapped({ schema = 21, modulesSchema = 21, theme = "original", levels = true, questType = false, themes = {}, untrackedMarker = false }),
		Swapped({ schema = 21, modulesSchema = 21, theme = "adventurer", levels = false, themes = {} }),
		Swapped({ schema = 8, levels = false, border = true, markerStyle = "dot" }), Swapped({ schema = 8 }),
		Swapped({ schema = 8, modulesSchema = 21, theme = "thunder", levels = true, themes = { thunder = { changes = { levels = false } } } }) }
	check("D16 there is one Quest level now, that of the module in use, and each module has the marker there was", table.concat(swapped, ", ")
		== "false true eye eye eye eye eye, true false none none none none none, true true outline outline outline outline outline, "
		.. "false true dot dot dot dot dot, true true outline outline outline outline outline, false true outline outline outline outline outline",
		table.concat(swapped, ", "))
	-- Until schema 23 Original's maps started at 80% and 65%.
	local moved = Window({ schema = 22, modulesSchema = 22, theme = "original", showHeadMap = true, headMap = 0.8, questMap = 0.65 })
	local chosen = Window({ schema = 22, modulesSchema = 22, theme = "original", headMap = 0.7, questMap = 0.5 })
	check("D17 Original's maps start at 60% and 25% now, and what a player had set stays", moved.client.MapStrength("headMap") == 0.6 and moved.client.Get("questMap") == 0.25
		and chosen.client.Get("headMap") == 0.7 and chosen.client.Get("questMap") == 0.5)
	-- Until schema 24 Original had no padding: a zone's first quest was as far under the heading as the quests are apart, and it stays there, but
	-- for who had the 7 it started with until schema 25: that is 8 now.
	local stays = {}
	for _, case in ipairs({ { 8 }, { 23 }, { 23, 4, 12 }, { 8, 2 }, { 23, 0 }, { 8, 12 }, { 23, 17, 3 }, { 23, 20 }, { 8, 2, nil, Tight() } }) do
		local saved = { schema = case[1], modulesSchema = case[1] > 8 and case[1] or nil, zonePad = case[3] }
		for key, value in pairs(case[4] or {}) do
			saved[key] = value
		end
		saved.questGap = case[2]
		local opened = Window(saved)
		local own = opened.client.Frame.Spacing()
		stays[#stays + 1] = own.zone - own.quest .. (own.after ~= own.folded and " more under" or "") .. " " .. opened.client.Get("zonePad") .. " " .. opened.client.PresetName()
	end
	check("D15g from before Original had padding, all of it stays where it was, or gets the 1 more it starts with now", table.concat(stays, ", ") == "1 more under 8 comfortable, 1 more under 8 comfortable, 1 more under 8 comfortable, "
		.. "0 5 custom, 0 3 custom, 0 15 custom, 0 20 custom, -3 20 custom, 0 5 compact", table.concat(stays, ", "))
	-- The same for who had a border or a background, and is on Framed now: over a zone's first quest and under its last. Not with a preset's Quest
	-- spacing, which has the preset's padding.
	local framed = {}
	for _, case in ipairs({ { 4, "custom" }, { 12, "custom" }, { 20, "custom" }, { 26, "custom" }, { 0, "custom" }, { 2, "compact", Tight() } }) do
		local saved = { schema = 8, border = true, questGap = case[1], preset = case[2] }
		for key, value in pairs(case[3] or {}) do
			saved[key] = value
		end
		local opened = Window(saved)
		local own = opened.client.Frame.Spacing()
		framed[#framed + 1] = opened.client.ThemeKey() .. " " .. own.zone .. " " .. own.after .. " " .. opened.client.Get("zonePad")
	end
	check("D15k from before Framed, Quest spacing set by hand leaves the room round a zone's quests as it was", table.concat(framed, ", ")
		== "framed 8 4 8, framed 12 4 12, framed 20 4 20, framed 20 4 20, framed 0 0 0, framed 5 1 5", table.concat(framed, ", "))
	local seven = {}
	for _, case in ipairs({ { 24, 7 }, { 24, 6 }, { 25, 7 } }) do
		seven[#seven + 1] = Window({ schema = case[1], modulesSchema = case[1], zonePad = case[2] }).client.Get("zonePad")
	end
	for _, theme in ipairs({ "framed", "adventurer", "thunder", "darnassus" }) do
		local set = Window({ schema = 25, modulesSchema = 25, theme = theme, themes = { [theme] = { changes = { zonePad = 7 } } } })
		local new = Window({ schema = 25, modulesSchema = 25, theme = theme })
		seven[#seven + 1] = set.client.Get("zonePad") .. new.client.Get("zonePad")
	end
	check("D15j the 7 it started with is 8 now, once: what a player sets it to stays, in every module", table.concat(seven, " ") == "8 6 7 78 78 78 78",
		table.concat(seven, " "))
	local plain = Window({ theme = "original" })
	plain.Show()
	local own = plain.In(function()
		plain.client.Set("zonePad", 9)
		plain.O.ReadUnsaved()
		return plain.O.IsModuleChanged("original") and #plain.O.Unsaved("original") > 0
	end)
	check("D15h and it is a change of Original's like any other", own)
	-- One of the versions in between, with a theme's entry for Framed that says nothing: its border still makes it Framed.
	local between = Window({ schema = 12, modulesSchema = 12, border = true, themes = { framed = { base = { colorSearch = "4fd1b5" } } } })
	check("D15i a border from before Original was without one isn't lost", between.real.db.theme == "framed" and between.client.Get("border") == true,
		between.real.db.theme)
	check("D15e the colour of what the search finds stays that of the module in use, and is the same in every module",
		table.concat(kept, " ", 1, 6) == "8fdcff aa0000 4fd1b5 bb0000 4fd1b5 4fd1b5", table.concat(kept, " "))

	local shows = {}
	W = Window({}) -- a new player
	W.Show()
	local function Picked(id)
		for _, tile in ipairs(W.Row(id).tiles) do
			if tile.lit.x == 1 then
				return tile.name.text
			end
		end
	end
	for _, theme in ipairs(W.client.THEMES) do
		W.Module(theme.key)
		W.Page("text")
		shows[#shows + 1] = Picked("questHover") .. (W.In(function() return W.O.IsChanged(W.O.SETTINGS.questHover) end) and " changed" or "")
	end
	check("D14e the page says Card for a new player in every module, and that nothing was changed", table.concat(shows, ", ") == "Card, Card, Card, Card, Card",
		table.concat(shows, ", "))
	W.Close("discard")
end
