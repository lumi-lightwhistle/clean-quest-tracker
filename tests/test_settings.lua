-- The settings window: its pages and settings (OptionsPages.lua), search (OptionsSearch.lua), the modules along the top
-- (OptionsShelf.lua), which page and line are open, the tracker at the left, Undo and Reset (Options.lua, OptionsChanges.lua,
-- OptionsRows.lua), and what the hand does on it: a press, a drag, the wheel and the arrow keys (OptionsDraw.lua, OptionsMotion.lua). That each setting does what it should is in
-- test_every_setting.lua.
local check = TEST.check
local ROOT = rawget(_G, "CQT_ROOT") or "."
local Window = dofile(ROOT .. "/tests/window.lua")
local Q = TEST.Q
local O = Q.Options

------------------------------------------------------------------------------------------------------------------------
-- The pages
------------------------------------------------------------------------------------------------------------------------
local function IdOf(entry)
	return type(entry) == "string" and entry or nil
end
do
	local on, wrong, longs = {}, {}, {}
	for _, page in ipairs(O.PAGES) do
		local here = {}
		for _, entry in ipairs(page.ids) do
			local id = IdOf(entry)
			if id then
				on[id] = true
				wrong[#wrong + 1] = here[id] and id .. " is twice on " .. page.id or nil
				here[id] = true
				wrong[#wrong + 1] = not O.SETTINGS[id] and id .. " isn't a setting" or nil
			elseif not entry.block then
				wrong[#wrong + 1] = "nameless line on " .. page.id
			end
		end
	end
	for id, spec in pairs(O.SETTINGS) do
		local function Wrong(what)
			wrong[#wrong + 1] = id .. what
		end
		if not on[id] or not O.HOME[id] then
			Wrong(" is on no page")
		end
		if O.HOME[id].group ~= (Q.IsLook(spec.keys[1]) and "module" or "tracker") then
			Wrong(" belongs to the wrong side")
		end
		if O.HOME[id].overview and id ~= "preset" then
			Wrong(" isn't on the page of its part")
		end
		if not spec.line then
			Wrong(" doesn't say what it does")
		end
		if longs[spec.long] then
			Wrong(" goes by the name of " .. longs[spec.long] .. " in Undo")
		end
		longs[spec.long] = id
		for _, key in ipairs(spec.keys) do
			if Q.defaults[key] == nil then
				Wrong(": no default for " .. key)
			end
		end
		if type(spec.needs) == "string" and not O.SETTINGS[spec.needs] then
			Wrong(" waits for something that isn't there")
		end
		if spec.kind == "pictures" and not O.PICTURES[spec.picture] then
			Wrong(" has nothing to draw its choices")
		end
		local names = {}
		for _, option in ipairs(spec.options and O.Options(spec) or {}) do
			if option[1] == nil or not option[2] or names[option[2]] then
				Wrong(" has a choice without a name of its own")
			end
			names[option[2] or ""] = true
		end
	end
	check("S1 every setting is on a page, with a name, a line that says what it does, a default and choices", #wrong == 0, table.concat(wrong, ", "))

	-- A name is the usual term for the thing and never a sentence; what it does stands under it, in one line that fits.
	wrong = {}
	for _, theme in ipairs({ "original", "thunder" }) do
		Q.SetTheme(theme)
		for id, spec in pairs(O.SETTINGS) do
			local words = select(2, spec.name:gsub("%S+", ""))
			local line = O.Line(spec):gsub("%. Dimmed ones need .+$", "") -- what is after it is only there while some of them are
			if words > 4 or spec.name:find("[%.,:?]") or (" " .. spec.name:lower() .. " "):find(" you") then
				wrong[#wrong + 1] = spec.name
			end
			if #line < 12 or #line > 58 or line:find("%.$") or line:lower() == spec.name:lower() then
				wrong[#wrong + 1] = id .. ": " .. line
			end
		end
	end
	Q.SetTheme("original")
	check("S1c a name is a term of a few words, and one short line under it explains it", #wrong == 0, table.concat(wrong, " / "))

	-- What is saved and has no setting: where the tracker is, what is folded, and what older versions had. Anything else would be one that
	-- the player can't change.
	local others = { point = true, x = true, y = true, locked = true, minimized = true, timerFolded = true, focusZone = true, focusQuest = true, preset = true,
		searchStyle = true, theme = true }
	for _, spec in pairs(O.SETTINGS) do
		for _, key in ipairs(spec.keys) do
			others[key] = true
		end
	end
	local out = {}
	for key in pairs(Q.defaults) do
		out[#out + 1] = not others[key] and key or nil
	end
	check("S1b everything saved can be changed there", #out == 0, table.concat(out, " "))

	wrong = {}
	for key, part in pairs(O.PARTS) do
		-- "Also here" is no part of a look: only that one is the same in every module, and leads to Tracker settings.
		wrong[#wrong + 1] = (O.PAGE[part.page].group ~= (key == "alsoHere" and "tracker" or "module") or part.bring == true and O.HOME[key].id ~= part.page) and key .. " isn't on " .. part.page or nil
	end
	check("S1d a part of the tracker leads to a page of the module, one of a colour to that", #wrong == 0, table.concat(wrong, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- What is found
------------------------------------------------------------------------------------------------------------------------
-- The settings found for a text, "page: name, name; page: name": the module's, then those of Tracker settings.
local function Find(text)
	local groups, count = {}, 0
	for _, side in ipairs({ "module", "tracker" }) do
		local found = O.FindSettings(text)[side]
		for _, group in ipairs(found) do
			local names = {}
			for _, spec in ipairs(group) do
				names[#names + 1] = spec.name
			end
			groups[#groups + 1] = group.page.name .. ": " .. table.concat(names, ", ")
		end
		count = count + found.count
	end
	return table.concat(groups, "; "), count
end
local function First(text, side)
	local sides = O.FindSettings(text)
	local groups = sides[side or sides.module[1] and "module" or "tracker"]
	return groups[1] and groups[1][1].id, groups[1] and groups[1].page.id
end
local SIDE = {} -- of each setting
for id, page in pairs(O.HOME) do
	SIDE[id] = page.group
end
do
	Q.SetTheme("thunder")
	local lost = {}
	for id, spec in pairs(O.SETTINGS) do
		if not spec.shown or spec.shown() then
			local first = First(spec.long, SIDE[id])
			lost[#lost + 1] = first ~= id and spec.long .. " gives " .. tostring(first) or nil
		end
	end
	check("S2 a setting is the first result for its own name, of the module or of Tracker settings", #lost == 0, table.concat(lost, ", "))
	Q.SetTheme("framed")

	local bigger, three = Find("bigger letters")
	check("S2b what the player wants, in their words", bigger == "Quest text: Text size; Zone headings: Heading size; Size & position: Scale" and three == 3, bigger)
	local wrong = {}
	for text, id in pairs({ opacity = "opacity", outline = "titleEdge", ["quest text shadow"] = "textEdge", ["zone heading shadow"] = "zoneEdge", dungeon = "levels", ["hide finished"] = "foldComplete", ["ZONE size"] = "zoneSize",
		["size zone"] = "zoneSize", silver = "borderFinish", ["quest icons"] = "showFocusIcons", lock = "place", glyph = "poiStyle",
		["layout preset"] = "preset", ["how dark"] = "opacity", ["fold the rest"] = "superFocus", roomy = "preset", reset = "reset", ground = "background", xyzzy = false, ["  "] = false, ["%(|"] = false }) do
		if (First(text) or false) ~= id then
			wrong[#wrong + 1] = text .. " gives " .. tostring(First(text))
		end
	end
	check("S2c by its other words, its choices and in any order and case; nonsense finds nothing", #wrong == 0, table.concat(wrong, ", "))
	wrong = {}
	for _, id in ipairs({ "bars", "badge", "border", "title", "zones", "colours", "spacing" }) do
		local name = O.PAGE[id].name
		wrong[#wrong + 1] = select(2, First(name)) ~= id and name .. " gives " .. tostring(select(2, First(name))) or nil
	end
	check("S2i a page by its name", #wrong == 0, table.concat(wrong, ", "))
	wrong = {}
	for text, id in pairs({ opactiy = "opacity", boarder = "borderFinish", anmations = "animSpeed" }) do
		wrong[#wrong + 1] = First(text, SIDE[id]) ~= id and text .. " gives " .. tostring(First(text)) or nil
	end
	check("S2d with a slip or two in the typing", #wrong == 0, table.concat(wrong, ", "))
	local american, british = select(2, Find("color")), select(2, Find("colour"))
	check("S2e every colour by either spelling, and the icons in Running colours", american == 10 and british == 11, american .. " " .. british)
	Q.SetTheme("original")
	local without = Find("background effect")
	Q.SetTheme("adventurer")
	local with = Find("background effect")
	Q.SetTheme("original")
	check("S2f what a module hasn't got isn't found in it", not without:find("Background effect", 1, true) and with:find("Background effect", 1, true) ~= nil,
		without .. " / " .. with)
	check("S2h a typed | is shown, never a colour code", Q.Frame.TypedText({ GetText = function() return " |cffff0000red " end }) == "||cffff0000red"
		and Q.Frame.TypedText({ GetText = function() return "a||b" end }) == "a||b")
end

------------------------------------------------------------------------------------------------------------------------
-- Pages and lines
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA, bars = true })
	local O, client, db = W.O, W.client, W.client.db
	local built, new = {}, O.NewSettingsPage
	O.NewSettingsPage = function(parent, info, ...)
		built[#built + 1] = info.id
		return new(parent, info, ...)
	end
	W.Show()
	local function Shown()
		return select(2, O.Showing())
	end
	check("S3 the window opens on Tracker settings, and builds only what is opened; from there it is the first page of the module in use", W.first == "general"
		and Shown() == "title" and table.concat(built, " ") == "general title" and O.name.text == "Original" and W.Text("Only for Original") ~= nil,
		table.concat(built, " "))
	W.Page("title")
	W.Page("general")
	W.Page("title")
	check("S3b each is built once, when it is first wanted", Shown() == "title" and table.concat(built, " ") == "general title",
		table.concat(built, " "))
	W.Page("colours")
	W.Click(W.Row("colorDone").frame)
	check("S3c a click on the line of a colour opens the colours under it", O.open == "colorDone" and W.Row("colorDone").body.frame:IsVisible())
	W.Click(W.Row("colorDone").frame)
	check("S3d and a second one closes them", O.open == nil and not W.Row("colorDone").body.frame:IsVisible())

	-- After a line opened, what came under a mouse that lies still can't be clicked by a hand that wasn't meant for it.
	W.Page("colours")
	local head, zone = W.Row("colorHead"), W.Row("colorZone")
	W.Click(head.frame)
	W.On(zone.frame)
	W.hand.y = W.hand.y - 40 -- it lies where it was
	W.Down()
	W.Up()
	W.Settle()
	check("S3f with the mouse still, only a click on the same line counts", O.open == "colorHead", tostring(O.open))
	W.Off()
	W.Click(zone.frame)
	check("S3g once it moved, any does, and one line at a time is open", O.open == "colorZone" and not head.body.frame:IsVisible())

	-- All of the lines, on every page.
	local lost = {}
	for _, page in ipairs(O.PAGES) do
		for _, entry in ipairs(page.ids) do
			local id = IdOf(entry)
			if id and O.Applies(O.SETTINGS[id], page) then
				if Shown() ~= page.id then
					W.Page(page.id)
				end
				lost[#lost + 1] = not (Shown() == page.id and W.Row(id).frame:IsVisible()) and page.id .. " " .. id or nil
			end
		end
	end
	check("S4 every line is there on its page", #lost == 0, table.concat(lost, ", "))

	-- Rolling: more is found than fits.
	W.Module("original")
	O.box.edit:SetText("c")
	W.Settle()
	local page = O.Showing()
	O.Wheel(-1)
	W.Settle(1)
	local rolled = page.offset
	for _ = 1, 100 do
		O.Wheel(-1)
	end
	W.Settle(1)
	check("S5 the wheel rolls a page that is longer than the window, no further than its end", rolled > 0 and rolled < page.range
		and page.offset == page.range, rolled .. " " .. page.offset .. " of " .. tostring(page.range))
	W.Open("colorTitle")
	local open = page.range
	for _ = 1, 100 do
		O.Wheel(-1)
	end
	W.Settle(1)
	O.OpenLine(nil)
	W.Settle(1)
	check("S5b and when a line closes nothing is left past the end", page.range < open and page.offset == page.range, page.offset .. " of " .. page.range)
	O.box.edit:SetText("the")
	W.Settle(1)
	check("S5c other words start at the top", page.offset == 0, page.offset)

	-- Nothing is worked out while it can't be seen.
	local times, resolve = 0, client.Resolve
	client.Resolve = function(...)
		times = times + 1
		return resolve(...)
	end
	W.Click(O.close)
	times = 0
	O.Refresh()
	check("S6 the cross closes the window, and then it draws nothing", not O.close:IsVisible() and times == 0, times)
	client.Set("fontSize", 17)
	O.Toggle()
	W.Settle()
	W.Page("text")
	check("S6b opened again, it shows the settings as they are by then", W.Row("fontSize").value.text == "17", W.Row("fontSize").value.text)
	W.Page("title")
	W.Settle(1)
	check("S6c nothing runs once all is still", not O.Motion.Busy())
	local names = {}
	for _, name in ipairs(W.env.UISpecialFrames) do
		names[#names + 1] = name
	end
	check("S6d Esc closes it", table.concat(names, " ") == "CleanQuestTrackerOptions")
end

------------------------------------------------------------------------------------------------------------------------
-- Searching in the window
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, db = W.O, W.client.db
	W.Show()
	W.Page("icons")
	local edit = O.box.edit
	local function Type(text)
		edit:SetFocus()
		edit:SetText(text)
		W.Settle()
	end
	local function Shown()
		return select(2, O.Showing())
	end
	Type("bigger letters")
	check("S7 typing shows what is found, the module's first, under the names of the pages", Shown() == "found" and W.Text('"bigger letters"')
		and W.Text("2 in Original, 1 in Tracker settings") and W.Text("The same in every module")
		and W.Text("Size & position") and W.Text("Zone headings") and W.Text("Scale") and true or false)
	W.Step("scale", 1)
	check("S7b and it can be changed on the spot", db.scale == 1.01 and W.Last() == "Tracker scale, 101%", W.Last())
	Type("zzz")
	check("S7c nothing found says so, and where", W.Text("No settings found in Original or Tracker settings") ~= nil)
	Type("rods")
	check("S7d what every module shares isn't named when it has nothing", W.Text("1 in Original") ~= nil and not W.Text("The same in every module"))
	W.Click(W.Choice("titleStyle", "scroll"))
	check("S7e pictures are there too", W.client.Get("titleStyle") == "scroll")
	Type("title colour")
	W.Open("colorHead")
	check("S7j and the colours of one open under it", W.Choice("colorHead", "own"):IsVisible())
	W.Click(O.box.clear)
	check("S7f the cross in the box empties it, and what was open before is again", edit.text == "" and Shown() == "icons" and O.open == nil,
		tostring(Shown()) .. " " .. tostring(O.open))
	Type("size")
	edit.scripts.OnEscapePressed(edit)
	W.Settle()
	local first = edit.text == "" and edit.focus and Shown()
	edit.scripts.OnEscapePressed(edit)
	check("S7g Esc empties it, then leaves it", first == "icons" and not edit.focus)
	Type("size")
	W.Page("general")
	check("S7h a page from the list ends it", edit.text == "" and Shown() == "general")
	Type("size")
	W.Close()
	O.Toggle()
	W.Settle()
	check("S7i and so does closing the window", edit.text == "" and Shown() == "general", tostring(Shown()))
end

------------------------------------------------------------------------------------------------------------------------
-- Whose settings are searched
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client = W.O, W.client
	W.Show()
	W.Page("icons")
	local function Type(text)
		O.box.edit:SetText(text)
		W.Settle()
	end
	local function Now() -- what is on show, what is typed, whose name is over the tracker, and what is said of what was found
		return ("%s, %s, %s, %s"):format(select(2, O.Showing()), O.Typed(), O.name:GetText(), O.head.sub:GetText())
	end
	local function Tabs()
		local words = {}
		for index, tab in ipairs(O.shelf.tabs) do
			words[index] = tab.status:GetText()
		end
		return table.concat(words, ", ")
	end
	local says = { O.box.empty:GetText() }
	W.Module("darnassus")
	says[2] = O.box.empty:GetText()
	W.Tracker()
	says[3] = O.box.empty:GetText()
	check("S24 the box says what it searches", table.concat(says, ", ") == "Search Original, Search Darnassus, Search Tracker settings", table.concat(says, ", "))
	W.Module("original")

	-- What the module hasn't got, others can have.
	Type("background effect")
	local none = ", 1 found, 2 found, 2 found, 2 found"
	check("S24b a module without it: the others say how many they have", Now() == "found, background effect, Original, No settings found in Original or Tracker settings" and Tabs() == none,
		Now() .. " / " .. Tabs())
	W.Module("thunder")
	check("S24c a click there searches for the same in it", Now() == "found, background effect, Thunder Bluff, 2 in Thunder Bluff" and client.ThemeKey() == "thunder"
		and O.Showing().rows.effect.frame:IsVisible() and not Tabs():find("found"), Now() .. " / " .. Tabs())
	W.Module("original")
	check("S24d and back, still searching", client.ThemeKey() == "original" and Now() == "found, background effect, Original, No settings found in Original or Tracker settings"
		and Tabs() == none, Now() .. " / " .. Tabs())

	-- Tracker settings, and back.
	Type("size")
	W.Tracker()
	local there = Now()
	check("S24e in Tracker settings only those are found", there == "found, size, Tracker settings, 5 in Tracker settings" and not W.Text("Heading size")
		and W.Text("Scale") ~= nil, there)
	Type("rods")
	check("S24f and what only modules have, the modules say, also the one in use", Now() == "found, rods, Tracker settings, No settings found in Tracker settings"
		and O.shelf.tabs.original.status:GetText():find("found") ~= nil, Now() .. " / " .. Tabs())
	W.Module("original")
	check("S24g a click on a module searches in that", Now():find("^found, rods, Original, %d+ in Original") ~= nil, Now())

	-- The module that is open, a second time: the search ends. Slid off, nothing happened.
	local before = Now()
	W.Down(O.shelf.tabs.original)
	local ended = Now()
	W.Off()
	W.Settle(0.1)
	local back = Now()
	W.Up()
	W.Settle()
	check("S24h slid off the open module: still searching", ended:find("^icons, , Original") ~= nil and back == before and Now() == before, ended .. " / " .. back)
	Type("c")
	W.Open("colorBadge")
	local page, at, there = O.Showing(), nil, nil
	at = page.to
	local kept = {}
	for _, key in ipairs({ "original", "framed" }) do
		W.Down(O.shelf.tabs[key])
		W.Off()
		W.Settle(0.1)
		W.Up()
		W.Settle()
		there = O.Showing()
		kept[#kept + 1] = (there == page and page.to == at and page.offset == at and O.open or "lost") .. " " .. client.ThemeKey()
	end
	check("S24l slid off any tab, the line that was open still is, and the page as far rolled", at > 0
		and table.concat(kept, ", ") == "colorBadge original, colorBadge original", at .. " " .. page.to .. " " .. table.concat(kept, ", "))
	O.OpenLine(nil)
	W.Settle()
	O.Wheel(1)
	W.Settle(1)
	at = page.to
	W.Down(O.shelf.tabs.original)
	W.Off()
	W.Settle(0.1)
	W.Up()
	W.Settle(1)
	check("S24n the same with no line open", at > 0 and at < page.range and page.to == at and page.offset == at, at .. " " .. page.to .. " of " .. page.range)
	W.Open("colorBadge")
	W.Tracker()
	local shut = O.open
	W.Module("original")
	W.Open("colorBadge")
	at = page.to
	W.Module("framed")
	check("S24m no line stays open where the search goes, and in another module the page stays as far rolled", shut == nil and O.open == nil
		and page.to > 0 and page.to <= at, tostring(shut) .. " " .. tostring(O.open) .. " " .. page.to .. " of " .. at)
	W.Module("original")
	W.Module("original")
	check("S24i a click on it ends the search, on the page of before", Now():find("^icons, , Original") ~= nil, Now())
	Type("size")
	W.Tracker()
	Type("")
	check("S24j emptied in Tracker settings, a page of those shows", select(2, O.Showing()) == "general" and O.name:GetText() == "Tracker settings", Now())
	W.Module("original")

	Type("size")
	local seen = O.reset:IsVisible()
	W.Tracker()
	check("S24k Reset this module stays while its settings are searched, and isn't there in Tracker settings", seen and not O.reset:IsVisible())
end

------------------------------------------------------------------------------------------------------------------------
-- A page about one part, with all there is to change on it
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA, theme = "thunder", party = true, animSpeed = "snappy" })
	local O, client, db = W.O, W.client, W.client.db
	W.Show()
	W.Page("share")
	check("S25 a page of Tracker settings says that it is for every module", W.Text("The same in every module") ~= nil)
	W.Click(W.Row("party").pill)
	W.Page("badge")
	local off
	for _, frame in ipairs(W.made) do
		off = off or frame.kind == "Button" and frame:IsVisible() and frame.label and type(frame.label) == "table" and frame.label.text == "Open" and frame or nil
	end
	check("S25b the module's page is only its own, and says once at its top what all of it waits for", db.party == false and off and W.Text("The party badge is off")
		and W.Text("Only for Thunder Bluff") ~= nil and not O.Showing().rows.party
		and W.Row("colorBadge").under.text == O.SETTINGS.colorBadge.line and W.Row("colorBadge").control:GetAlpha() <= 0.5, W.Row("colorBadge").under.text)
	W.Page("colours")
	check("S25b2 on a page that doesn't say it, the line does", W.Row("colorBadge").control:GetAlpha() <= 0.5 and O.Why(O.SETTINGS.colorBadge) == "Requires Show party badge (Tracker settings)")
	W.Page("badge")
	W.Click(off)
	check("S25b3 the button there goes to the switch, and with that on the page has nothing to say", select(2, O.Showing()) == "share")
	W.Click(W.Row("party").pill)
	W.Page("badge")
	check("S25b4 and all of it can be used", not W.Text("The party badge is off") and W.Row("colorBadge").control:GetAlpha() == 1)
	W.Page("share")
	W.Click(W.Row("party").pill)
	W.Page("badge")
	local page

	-- A setting on two pages is one setting.
	W.Undo()
	W.Page("badge")
	local before = #O.Unsaved("thunder")
	W.Open("colorBadge")
	W.Click(W.Choice("colorBadge", "1f9eff"))
	local on = W.Row("colorBadge").label.text
	W.Page("colours")
	check("S25d changed on the page of its part, it is on the overview, and counts once", client.Get("colorBadge") == "1f9eff"
		and W.Row("colorBadge").changed and #O.Unsaved("thunder") == before + 1, #O.Unsaved("thunder") .. " " .. before)
	check("S25e by its whole name on the page of its part", on == "Party badge colour" and W.Row("colorBadge").label.text == "Party badge",
		on .. " / " .. W.Row("colorBadge").label.text)
	local twice = {}
	for _, text in ipairs({ "colour", "size", "map", "spacing", "zone", "badge", "o" }) do
		local seen = {}
		for _, side in pairs(O.FindSettings(text)) do
			for _, group in ipairs(side) do
				for _, spec in ipairs(group) do
					twice[#twice + 1] = seen[spec.id] and text .. ": " .. spec.id or nil
					seen[spec.id] = true
				end
			end
		end
	end
	check("S25f and it is found once", #twice == 0, table.concat(twice, ", "))
	check("S25g under its part, or under the overview that was asked for", select(2, First("badge colour")) == "badge" and select(2, First("colours")) == "colours")

	-- A slider with a switch.
	W.Page("zones")
	local row = W.Row("headMap")
	local off = client.MapStrength("headMap")
	W.Click(row.pill)
	local strength = client.MapStrength("headMap")
	check("S26h a theme's map is off until it is switched on, and 60% then", off == 0 and strength == 0.6 and W.Last() == "Zone heading map, 60%", W.Last())
	W.Click(row.pill)
	check("S26 a map has a switch, which keeps how strong it was", strength > 0 and client.MapStrength("headMap") == 0 and client.Get("headMap") == strength
		and W.Last() == "Zone heading map, off", W.Last())
	check("S26b and while it is off its slider is dimmed and out of reach", row.off:IsVisible() and row.slider:GetAlpha() < 1 and row.pill:IsVisible())
	W.On(row.off)
	W.In(function() row.Nudge(1) end)
	check("S26c the arrow keys leave it too", client.Get("headMap") == strength, client.Get("headMap"))
	W.Off()
	W.Click(row.pill)
	check("S26d a click turns it on again", client.MapStrength("headMap") == strength and not row.off:IsVisible() and row.slider:GetAlpha() == 1)
	W.Step("headMap", 1)
	W.Click(row.back)
	check("S26i the arrow puts it back as the theme has it: off, and 60%", client.MapStrength("headMap") == 0 and client.Get("headMap") == strength)
	W.Click(W.Row("questMap").pill)
	check("S26e the one behind the quests has its own", client.MapStrength("questMap") == 0.25 and client.MapStrength("headMap") == 0)

	for _, module in ipairs({ { "original", 0.6, 0.25 }, { "framed", 0.6, 0.25 } }) do
		W.Module(module[1])
		W.Page("zones")
		local before = client.MapStrength("headMap") + client.MapStrength("questMap")
		W.Click(W.Row("headMap").pill)
		W.Click(W.Row("questMap").pill)
		check("S26j both are side by side in " .. module[1] .. ", off, and as strong as asked for once switched on", before == 0
			and client.MapStrength("headMap") == module[2] and client.MapStrength("questMap") == module[3]
			and W.Row("headMap").pair == W.Row("questMap").pair, client.MapStrength("headMap") .. " " .. client.MapStrength("questMap"))
	end
	W.Page("background")
	-- What stands on a card, and what is side by side, is right for every module.
	local wrong = {}
	for _, module in ipairs({ "original", "framed", "adventurer", "thunder", "darnassus" }) do
		W.Module(module)
		for _, info in ipairs(O.PAGES) do
			local shared = info.group == "tracker"
			for _, entry in ipairs(info.rows) do
				local pair = type(entry) == "table" and entry[1] and entry or { type(entry) == "string" and entry or nil }
				for _, id in ipairs(pair) do
					wrong[#wrong + 1] = (O.HOME[id].group == "tracker") ~= shared and id .. " is on the wrong side, on " .. info.id or nil
				end
				wrong[#wrong + 1] = pair[2] and O.Applies(O.SETTINGS[pair[2]]) and not O.Applies(O.SETTINGS[pair[1]])
					and pair[2] .. " would be left out with " .. pair[1] .. " in " .. module or nil
			end
		end
	end
	check("S26k what every module shares is only in Tracker settings, and of two side by side the first is there whenever the second is", #wrong == 0,
		table.concat(wrong, ", "))
	W.Module("framed")
	W.Page("background")

	-- The colour of what the search finds is Tracker settings': a draft like all else, and the same whichever module is open.
	W.Page("top")
	W.Open("colorSearch")
	W.Click(W.Choice("colorSearch", "1f9eff"))
	local drafted = W.real.Get("colorSearch") .. " " .. client.Get("colorSearch")
	W.Module("darnassus")
	check("S25h the search highlight is one colour for every module, tried in the window first", drafted == "4fd1b5 1f9eff"
		and client.Get("colorSearch") == "1f9eff" and W.In(function() return client.Color("colorSearch") == client.HexColor("1f9eff") end)
		and #O.Unsaved("darnassus") == 0 and O.Unsaved("tracker").colorSearch, drafted)
	W.Module("framed")
	W.Page("background")

	-- What stays in view under a page.
	W.Module("framed")
	page = O.Showing()
	local foot = page.foot
	check("S27 Opacity is under the pictures, in view however far down they go", foot.rows.opacity.frame:IsVisible() and not foot.rows.backgroundSpeed
		and page.range > 0 and page.rows.effect and not page.rows.opacity)
	W.Step("opacity", -1)
	check("S27b and is changed there", client.Get("opacity") == 0.92, client.Get("opacity"))
	-- With an effect its strength is beside it, and the page ends above them.
	W.Settle(1)
	local alone = page.room
	W.Click(W.Choice("effect", "compass"))
	W.Settle(1)
	local clash = {}
	for _, id in ipairs({ "opacity", "effectStrength" }) do
		local row = foot.rows[id]
		clash[#clash + 1] = row.label:GetStringWidth() + row.value:GetStringWidth() + 10 > row.right - row.left and id or nil
	end
	check("S27c an effect has its intensity beside it, on the same line, clear of its number", foot.rows.opacity.cell and foot.rows.effectStrength.frame:IsVisible()
		and #clash == 0 and page.room == alone and math.abs(foot.frame:GetHeight() - 60) < 0.5, table.concat(clash, " ") .. " " .. foot.frame:GetHeight())
	W.On(foot.rows.effectStrength.frame)
	W.Settle(0.3)
	check("S27d what each does is said over the tracker", W.Hint() == "How strongly the effect shows", W.Hint())
	W.Off()
	W.Click(W.Choice("effect", "none"))
	W.Settle(1)
	check("S27e and without one it is alone again", not foot.rows.effectStrength and not foot.rows.opacity.cell and foot.rows.opacity.frame:IsVisible())

	-- Nothing among the backgrounds moves: Framed has the plain ones, a theme its own too.
	do
		local function Offered()
			local keys = {}
			for _, tile in ipairs(W.Row("background").tiles) do
				keys[#keys + 1] = tile.choice
			end
			return table.concat(keys, " ")
		end
		local offered = Offered()
		local function Panel()
			return W.In(function()
				local backdrop = client.Frame.NewBackdrop(W.O.CreateFrame("Frame"))
				backdrop:Read(client.Frame.Darkness())
				backdrop:Layout(0, 0, 200, 200)
				local solid = backdrop.panel.middle.solid
				return ("%d %d %d %.2f"):format(solid[1] * 255 + 0.5, solid[2] * 255 + 0.5, solid[3] * 255 + 0.5, solid[4])
			end)
		end
		local dark = Panel()
		W.Click(W.Choice("background", "charcoal"))
		W.Settle(0.5)
		check("S27j Charcoal is a flat colour at the same Opacity", dark == "8 10 15 0.92" and Panel() == "24 24 26 0.92", dark .. ", " .. Panel())
		W.Click(W.Choice("background", "plain"))
		W.Module("darnassus")
		W.Page("background")
		check("S27k Framed offers the plain backgrounds, and a theme its own as well", offered == "none plain charcoal" and Offered() == "none grove plain charcoal",
			offered .. ", " .. Offered())
		W.Module("framed")
	end

	-- The ends of a page fade where there is more.
	page = W.Page("text")
	local top, below = page.fades[1].texture, page.fades[2].texture
	page.to = 0
	O.Refresh()
	W.Settle(0.5)
	local first = not top:IsShown() and below:IsShown()
	page.to = page.range / 2
	O.Refresh()
	W.Settle(0.5)
	local middle = top:IsShown() and below:IsShown()
	for _ = 1, 20 do
		O.Wheel(-1)
	end
	W.Settle(0.5)
	check("S28 a page fades at the end that has more past it", first and middle and top:IsShown() and not below:IsShown(),
		tostring(first) .. " " .. tostring(middle) .. " " .. page.offset .. " of " .. page.range)
	W.Page("background")
	local style, maps = W.Row("zoneStyle"), W.Row("headMap")
	check("S28e Background has a zone's style and its maps on one card, by short names there and by their own elsewhere", style.label.text == "Style"
		and O.SETTINGS.zoneStyle.name == "Zone style" and O.HOME.zoneStyle.id == "background" and O.HOME.headMap.id == "background" and maps.frame ~= nil)
	W.Page("border")
	page = O.Showing()
	check("S28b one that fits doesn't", not page.fades[1].texture:IsShown() and not page.fades[2].texture:IsShown())

	-- The pinned line lies over what is rolled past it: hidden there, it could still take a click.
	W.Module("framed")
	W.Page("background")
	page = O.Showing()
	local highest = 0
	for _, item in pairs(page.rows) do
		for _, part in pairs({ item.frame, item.back, item.cover, unpack(item.tiles or {}) }) do
			highest = math.max(highest, part:GetFrameLevel())
		end
	end
	check("S27f what is rolled under Opacity can't take its clicks", page.foot.frame:GetFrameLevel() > highest and highest > 0,
		page.foot.frame:GetFrameLevel() .. " " .. highest)

	-- What a line opens stands clear of the fade.
	W.Page("text")
	W.Open("colorTitle")
	W.Settle(1)
	page = O.Showing()
	row = W.Row("colorTitle")
	local foot = -page.rows.colorDone.pair.frame.at[5] - page.offset -- where the next line starts, in what is in view
	check("S28c the colours of a line that opened aren't under the fade", row.body.frame:IsVisible() and foot <= page.room - 40 + 1 -- to a whole pixel
		and page.fades[2].texture:IsShown(), foot .. " of " .. page.room)

	-- What was found in Tracker settings stands on the ground of those, and fades into it.
	local function Fades(side)
		O.box.edit:SetText("")
		W.Settle()
		if (O.PAGE[select(2, O.Showing())].group == "tracker") ~= (side == "tracker") then
			if side == "tracker" then
				W.Tracker()
			else
				W.Module(client.ThemeKey())
			end
		end
		O.box.edit:SetText("quest")
		W.Settle(0.5)
		local fade = O.Showing().fades[2].texture
		return fade:IsShown() and fade.shades[4]
	end
	local module, tracker = Fades("module"), Fades("tracker")
	check("S28d what was found fades into the ground of its side", module and tracker and tracker > module, tostring(module) .. " " .. tostring(tracker))
	O.box.edit:SetText("")
	W.Settle()

	-- With a controller there are two signs beside the slider, which are out of reach with it.
	W.Module("thunder")
	W.Page("zones")
	W.Gamepad()
	O.Refresh()
	W.Settle()
	row = W.Row("headMap")
	strength = client.Get("headMap")
	W.Click(row.less)
	check("S26f nor do a controller's", not client.Get("showHeadMap") and client.Get("headMap") == strength, client.Get("headMap"))
	W.Click(row.pill)
	W.Click(row.less)
	check("S26g which go again once it is on", client.Get("showHeadMap") and client.Get("headMap") < strength, client.Get("headMap"))
	W.env.InputUtil, W.env.GamepadMode = nil, nil
end

------------------------------------------------------------------------------------------------------------------------
-- Cards, and two settings side by side
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA, theme = "framed", party = true })
	local O, client = W.O, W.client
	W.Show()
	-- What stands on a card ends with it, at every moment: also what comes or goes last on it, which is cut to the room there is.
	local out, frames, cut = {}, 0, false
	local function Follow(what)
		for _ = 1, 45 do
			W.Settle(1 / 60)
			frames = frames + 1
			local page, card = O.Showing(), nil
			for _, item in ipairs(page.items) do
				if item.card then
					card = item.frame and item.frame:IsShown() and item or nil
				elseif card and item.there and not item.apart then
					local foot = -item.frame.at[5] + item.frame:GetHeight()
					local ends = -card.frame.at[5] + card.frame:GetHeight()
					cut = cut or item.clipping and not item.clips
					if foot > ends + 0.01 or item.frame:GetHeight() < item.full - 1 and not item.clipping then
						out[what] = (out[what] or 0) + 1
						out[#out + 1] = what .. " " .. foot .. " past " .. ends
					end
				end
			end
		end
	end
	W.Page("spacing")
	for _, module in ipairs({ "original", "framed", "darnassus", "original" }) do
		W.Down(O.shelf.tabs[module])
		W.Up()
		Follow(module)
	end
	W.Module("framed")
	W.Page("colours")
	for _, id in ipairs({ "colorBadge", "colorBar", "colorHead" }) do
		W.Down(W.Row(id).frame)
		W.Up()
		Follow(id)
	end
	check("S29 nothing ever stands past the end of its card", #out == 0 and frames == 315 and cut, (out[1] or "") .. " " .. #out .. " " .. tostring(cut))

	-- Of two side by side, the one whose colours are open stays lit, wherever the mouse is.
	W.Page("colours")
	W.Open("colorBadge")
	W.Off()
	W.Settle(1)
	local lit = W.Row("colorBadge").hot.x == 1 and W.Row("colorBar").hot.x == 0
	W.Click(W.Row("colorBadge").frame)
	W.Off()
	W.Settle(1)
	check("S29b the one whose colours are open is lit until they close", lit and W.Row("colorBadge").hot.x == 0)

	-- Also after Undo, which lights a line for a moment; two in a row leave none lit. And Reset all settings goes dark when its question closes.
	W.Open("colorBar")
	W.Click(W.Choice("colorBar", "8ec9f0"))
	W.Undo()
	W.Off()
	W.Settle(3)
	lit = O.open == "colorBar" and W.Row("colorBar").hot.x == 1
	W.Click(W.Row("colorBar").frame)
	W.Click(W.Row("colorBadge").frame)
	W.Click(W.Choice("colorBadge", "8ec9f0"))
	W.Click(W.Row("colorHead").frame)
	W.Click(W.Choice("colorHead", "8ec9f0"))
	W.Click(W.Row("colorHead").frame)
	W.Down(O.bar.undo)
	W.Up()
	W.Settle(0.5)
	W.Down(O.bar.undo)
	W.Up()
	W.Off()
	W.Settle(3)
	check("S29f Undo leaves lit what is open, and nothing else", lit and W.Row("colorHead").hot.x == 0
		and W.Row("colorBadge").hot.x == (O.open == "colorBadge" and 1 or 0), tostring(lit) .. " " .. W.Row("colorHead").hot.x)
	W.Page("general")
	W.Click(W.Row("reset").buttons[1])
	W.Settle(0.5)
	W.Click(W.Row("reset").body.keep)
	W.Off()
	W.Settle(1)
	check("S29g the line of Reset all settings goes dark with its question", O.open == nil and W.Row("reset").hot.x == 0, W.Row("reset").hot.x)

	-- The mark of what isn't saved ends before the control, with what it was in it, and with a controller's signs too.
	local wrong = {}
	local function Marks(what)
		for _, id in ipairs({ "headMap", "questMap", "boldZones", "zoneSize", "zoneGap", "zonePad" }) do
			local row = W.Row(id)
			local ends = row.back.at[4] + 25 + row.was:GetWidth()
			local saved = O.SavedInWords(O.SETTINGS[id]) -- all of it is said, with "was" where there is room, or by the arrow
			wrong[#wrong + 1] = (not row.changed or not (row.silent and row.cell and row.was.text == "" or not row.silent and row.was.text:find(saved, 1, true)) or row.was:GetWidth() < row.was:GetStringWidth() or ends > row.Free()) and what .. " " .. id .. " " .. tostring(ends) or nil
		end
	end
	W.Page("zones")
	W.Row("headMap").value.GetStringWidth = function(self) return #(self.text or "") * 10 end -- as wide as they are in the game: 100% leaves no room for "was"
	W.In(function()
		client.SetAll({ showHeadMap = true, headMap = 0.8, showQuestMap = true, questMap = 1, boldZones = true, zoneSize = 19, zoneGap = 14, zonePad = 12 })
		O.ReadUnsaved()
		O.Refresh()
	end)
	W.Settle()
	Marks("mouse")
	-- And in the same moment as the number gets longer.
	W.In(function()
		client.Set("headMap", 1)
		O.ReadUnsaved()
		O.Refresh()
	end)
	Marks("longer")
	W.On(W.Row("headMap").back)
	W.Settle(0.3)
	check("S29c1 where there is only room for its arrow, that says how it is saved", W.Row("headMap").silent and not W.Row("zoneGap").silent
		and W.Hint() == "Back to how it is saved: off", W.Hint())
	W.Off()
	local wide = W.Row("headMap").slider:GetWidth()
	W.Gamepad()
	O.Refresh()
	W.Settle()
	Marks("controller")
	local row = W.Row("headMap")
	for _, at in ipairs({ { "zones", "colorZone", "colorCount" }, { "text", "colorTitle", "colorObjective", "colorDone" } }) do
		W.Page(at[1])
		for index = 2, #at do
			W.In(function()
				O.Set(O.SETTINGS[at[index]], "8ec9f0")
				O.ReadUnsaved()
				O.Refresh()
			end)
			local row = W.Row(at[index])
			local ends = row.square and row.square:IsShown() and row.square.at[4] + row.square:GetWidth()
			wrong[#wrong + 1] = (not ends or ends > row.Free()) and at[index] .. " " .. tostring(ends) .. " of " .. row.Free() or nil
		end
	end
	W.Page("zones")
	row = W.Row("headMap")
	check("S29c the mark of what isn't saved stands clear of the control", #wrong == 0, table.concat(wrong, ", "))
	check("S29d a controller's signs are at the ends of the slider, clear of its number", row.slider:GetWidth() < wide and row.less:IsVisible()
		and row.less.at[5] == row.more.at[5] and -row.less.at[5] > row.valueY - 1, row.slider:GetWidth() .. " " .. wide)
	W.env.InputUtil, W.env.GamepadMode = nil, nil

	-- A slider beside others says what it waits for in its own place.
	W.Click(O.bar.discard or O.bar.drop)
	W.Page("spacing")
	W.In(function()
		client.Set("showFocusIcons", false)
		O.Refresh()
	end)
	W.Settle(1)
	row = W.Row("poiSize")
	local waits = row.under.text == "Requires Show quest icons" and row.under:GetAlpha() == 1 and row.bed:GetAlpha() == 0
	W.In(function()
		client.Set("showFocusIcons", true)
		O.Refresh()
	end)
	W.Settle(1)
	check("S29e a slider that waits says for what in the place of its bar", waits and row.under:GetAlpha() == 0 and row.bed:GetAlpha() == 1, row.under.text)
	W.Close("discard")
end

------------------------------------------------------------------------------------------------------------------------
-- Pictures of a choice
------------------------------------------------------------------------------------------------------------------------
do
	-- What a choice looks like, whatever the tracker itself has: a marker with no untracked quests listed, a hover with none under the mouse.
	local W = Window({ schema = Q.SCHEMA, theme = "framed", showUntracked = false })
	local drawn, make = {}, W.O.NewSample
	W.O.NewSample = function(...)
		drawn[#drawn + 1] = make(...)
		return drawn[#drawn]
	end
	W.Show()
	drawn = {}
	W.Page("text")
	W.Row("questHover")
	W.Settle(1)
	local lit = {}
	for _, small in ipairs(drawn) do
		lit[#lit + 1] = small.hover
	end
	check("S25i each hover style is a picture of a quest lit that way", table.concat(lit, " ") == "words edge band card", table.concat(lit, " "))
	local pointed = {}
	for _, style in ipairs({ "words", "edge", "band" }) do
		W.On(W.Choice("questHover", style))
		W.Settle(0.5)
		pointed[#pointed + 1] = W.O.sample.hover
	end
	W.Off()
	W.Settle(0.5)
	check("S25k pointing at one shows it on the window's tracker too", table.concat(pointed, " ") == "words edge band", table.concat(pointed, " "))
	drawn = {}
	W.Page("icons")
	W.Row("untrackedMarker")
	W.Settle(1)
	local marks = {}
	for _, small in ipairs(drawn) do
		if small.other.showUntracked then
			marks[#marks + 1] = tostring(small.other.untrackedMarker) .. "/" .. tostring(small.other.markerStyle) .. (#small.shown == 2 and "" or "!")
		end
	end
	check("S25j each marker is a picture of an untracked quest with it, also while none are listed", #marks == 5 and not table.concat(marks):find("!"),
		table.concat(marks, " "))
end

------------------------------------------------------------------------------------------------------------------------
-- The zone maps: a card with a picture of each, the places on the tracker that lead there, and the one time they are told of
------------------------------------------------------------------------------------------------------------------------
for _, theme in ipairs({ "original", "framed", "thunder" }) do
	local W = Window({ schema = Q.SCHEMA, theme = theme })
	local O, client = W.O, W.client
	W.Show()
	local page = W.Page("background")
	local head, quest = W.Row("headMap"), W.Row("questMap")
	local both = head.pair == quest.pair and head.picture:IsVisible() and quest.picture:IsVisible()
	W.On(head.picture)
	W.Settle(0.5)
	local tried = O.sample.look.showHeadMap
	W.Off()
	W.Settle(0.5)
	check("S29 pointing at a map's picture tries it, and leaves it as it was: " .. theme, both and tried == true and not O.sample.look.showHeadMap
		and not client.Get("showHeadMap") and #O.Unsaved(theme) == 0, tostring(both) .. " " .. tostring(tried))
	W.Click(head.picture)
	check("S29b a click switches it on, and its switch with it", client.MapStrength("headMap") == client.Get("headMap") and client.MapStrength("questMap") == 0
		and head.off:IsVisible() == false and W.Last():find("^Zone heading map, %d+%%$") and O.items.background.dot:IsShown(), W.Last())
	W.Click(head.picture)
	check("S29c another switches it off", client.MapStrength("headMap") == 0 and #O.Unsaved(theme) == 0)
	check("S29d with nothing left to save there is nothing to undo either", W.Last() == nil and not W.CanUndo(), W.Last())
	W.Tap(quest.picture)
	check("S29e a controller's click does the same", client.MapStrength("questMap") > 0)
	client.db.grouping = false
	O.Refresh()
	W.Click(quest.picture)
	W.On(head.picture)
	W.Settle(0.3)
	check("S29f without zones neither can be clicked, and it says why", client.Get("showQuestMap") and head.waits == quest.waits and W.Hint() == head.waits
		and not O.sample.look.showHeadMap, W.Hint())
	client.db.grouping = true
	O.Refresh()
	W.Undo()

	-- Behind a name, and behind an open zone's quests.
	local function Spots(key)
		local there = {}
		for _, spot in ipairs(O.sample.spots) do
			there[#there + 1] = spot.key == key and spot:IsVisible() and spot or nil
		end
		return there
	end
	local behind, under = Spots("headMap"), Spots("questMap")
	check("S29g every heading has a place, and only the open zone's quests", #behind == 3 and #under == 1, #behind .. " " .. #under)
	local above = Spots("effect")[1] or Spots("background")[1]
	check("S29h over what moves and the background, under the words", (not above or under[1]:GetFrameLevel() > above:GetFrameLevel()
		and behind[1]:GetFrameLevel() > above:GetFrameLevel()) and behind[1]:GetFrameLevel() < Spots("colorZone")[1]:GetFrameLevel()
		and under[1]:GetFrameLevel() < Spots("colorTitle")[1]:GetFrameLevel())
	check("S29i Original has no border or panel to click", (#Spots("borderFinish") == 0 and #Spots("background") == 0) == (theme == "original"))
	local first, foot = O.sample.shown[2], nil
	for _, part in ipairs(O.sample.shown) do
		foot = foot or part.kind == "zone" and part ~= first and part or nil
	end
	local top = first.y - under[1].at[#under[1].at]
	check("S29j the quests' place goes from their heading to the next", top >= first.y + first.top + first.tall and top + under[1]:GetHeight() <= foot.y + foot.top + 1
		and under[1]:GetHeight() > 60, top .. " " .. under[1]:GetHeight() .. " " .. foot.y)
	for index, spot in ipairs({ behind[1], under[1] }) do
		W.Page("title")
		W.Click(spot)
		page = O.Showing()
		check("S29k each leads to that card: " .. index, select(2, O.Showing()) == "background" and page.rows.headMap.pair.there and page.rows.questMap.picture:IsVisible())
	end
	local maps = page.rows.headMap.pair
	local at = maps.frame.at[#maps.frame.at]
	check("S29l behind the quests it is at the top, with the effects under it", theme == "original" and page.range == 0 or page.offset > 0 and math.abs(page.offset + at + 40) < 1, page.offset .. " " .. at)
	client.db.grouping = false
	O.Refresh()
	W.Settle()
	check("S29m without zones there is neither", #Spots("headMap") == 0 and #Spots("questMap") == 0)
	client.db.grouping = true
	-- What stays in view at the foot, where there is any.
	check("S29n Original's page has only the maps", page.foot.frame:IsVisible() == (theme ~= "original"))
end
do
	-- From Original to a Framed with nothing round it no line moves, and the places are the other module's all the same.
	local W = Window({ schema = Q.SCHEMA, theme = "original", themes = { framed = { changes = { backdrop = false, border = false } } } })
	W.Show()
	local function Places()
		local O, found = W.O, {}
		for _, spot in ipairs(O.sample.spots) do
			if spot.key == "borderFinish" or spot.key == "background" then
				found[spot.key] = spot:IsVisible()
			elseif spot.key == "headMap" and not found.top then
				found.top = -spot.at[#spot.at]
			end
		end
		return tostring(found.borderFinish) .. " " .. tostring(found.background) .. " " .. found.top
	end
	local before = Places()
	W.Module("framed")
	local framed = Places()
	W.Module("original")
	check("S29o the places are those of the module, also where no line moves", before == "false false -4" and framed == "true true -4" and Places() == before,
		before .. ", " .. framed .. ", " .. Places())
	W.Page("background")
	local picture = W.Row("questMap").picture
	check("S29p a picture has its edge before the mouse was on it", picture.edge[1].tinted ~= nil)
end
do
	local function News(W)
		for _, item in ipairs(W.O.Showing().items) do
			if item.show and item.frame and item.frame:IsVisible() then
				return item
			end
		end
	end
	local function Opened(saved)
		local W = Window(saved)
		W.O.Toggle()
		W.Settle()
		return W, News(W)
	end
	local W, news = Opened({ schema = Q.SCHEMA, theme = "thunder", toldAlso = true })
	check("S30 the zone maps are told of on the page the window opens on", select(2, W.O.Showing()) == "general" and news and W.Text("New: zone maps"))
	W.Click(news.close)
	local row = W.Row("hideBlizzard")
	W.hand.y = W.hand.y - 40 -- the mouse hasn't moved: the line came to it
	W.Click(row.frame)
	check("S30h a second click there doesn't count for what came under it", not W.client.db.hideBlizzard == not Q.defaults.hideBlizzard)
	check("S30b its cross ends that for good, with nothing to save and nothing to undo", not News(W) and W.real.db.toldMaps and not W.O.AnyUnsaved() and not W.CanUndo())
	W.real.ResetSettings()
	W.O.Refresh()
	W.Settle()
	check("S30c also once all settings were reset", not News(W) and W.real.db.toldMaps)
	W, news = Opened({ schema = Q.SCHEMA, theme = "framed", toldAlso = true })
	W.Click(news.show)
	check("S30d Show me opens them in the module in use", select(2, W.O.Showing()) == "background" and W.client.ThemeKey() == "framed" and W.O.Showing().rows.headMap.picture:IsVisible()
		and W.real.db.toldMaps)
	W.Tracker()
	W.Page("general")
	check("S30e and is gone after it", not News(W) and W.Text("Enable the tracker"))
	check("S30f who has one on isn't told", select(2, Opened({ schema = Q.SCHEMA, showQuestMap = true, toldAlso = true, toldBars = true })) == nil)
	check("S30g a new player is", select(2, Opened({ toldAlso = true })) ~= nil)
	-- What is newer comes first, and never two at a time.
	W, news = Opened({ schema = Q.SCHEMA })
	check("S30i quests from other zones are told of first, and alone", news and W.Text("New: quests from other zones") and not W.Text("New: zone maps"))
	-- Its card stands out, and breathes slowly; without animations it is lit and still.
	local card = W.O.Showing().items[1]
	local least, most, least2, most2 = 1, 0, 1, 0
	for _ = 1, 33 do
		W.Settle(0.1)
		local line, glow = card.line:GetAlpha(), card.glow:GetAlpha()
		least, most, least2, most2 = math.min(least, line), math.max(most, line), math.min(least2, glow), math.max(most2, glow)
	end
	check("S30n the card of what is new breathes between half and all of its light", card.glow:IsVisible() and least < 0.55 and least >= 0.49 and most > 0.95 and least2 < 0.4 and most2 > 0.95,
		("%.2f to %.2f, %.2f to %.2f"):format(least, most, least2, most2))
	W.client.Set("animSpeed", "off")
	W.Settle(1.3)
	check("S30o without animations it is lit and stays so", card.line:GetAlpha() == 1 and card.glow:GetAlpha() == 1, card.line:GetAlpha())
	W.client.Set("animSpeed", Q.defaults.animSpeed)
	local others = 0
	for _, item in ipairs(W.O.Showing().items) do
		others = others + (item.card and item ~= card and item.glow and 1 or 0)
	end
	check("S30p no other card does", others == 0)
	W.Click(news.show)
	check("S30j Show me opens the page it is on, with nothing changed yet", select(2, W.O.Showing()) == "sorting" and W.Row("alsoHere").frame:IsVisible()
		and W.real.db.toldAlso and W.client.db.alsoHere and not W.O.AnyUnsaved())
	W.Page("general")
	check("S30q once told of, nothing of it is left to see or to move", not card.glow:IsVisible())
	check("S30k the maps wait until the window is opened again", not News(W) and not W.Text("New: zone maps"))
	W.O.Toggle()
	W.Settle()
	W.O.Toggle()
	W.Settle()
	check("S30l and are told of then", W.Text("New: zone maps"))
	check("S30m who switched it off has found it already", not select(1, Opened({ schema = Q.SCHEMA, alsoHere = false })).Text("New: quests from other zones"))
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker at the left, and the line over it
------------------------------------------------------------------------------------------------------------------------
local IDLE = "Click a part to change it"
do
	local W = Window({ schema = Q.SCHEMA, theme = "thunder", showUntracked = true, alsoHere = true })
	local O, client, db = W.O, W.client, W.client.db
	client.SetAll({ effect = "grass" })
	W.Show()
	-- Every part: what it says, and where it leads.
	local wrong, seen = {}, {}
	for _, spot in ipairs(O.sample.spots) do
		local part = O.PARTS[spot.key]
		if spot:IsVisible() and not seen[spot.key] then
			seen[spot.key] = true
			seen[#seen + 1] = spot.key
			W.On(spot)
			W.Settle(0.3)
			local hint = W.Hint()
			local around = spot.ring ~= nil and spot.ring:IsVisible()
			if around == (spot.key == "effect") then -- what moves has no line round it: it goes its own way
				wrong[#wrong + 1] = spot.key .. " line " .. tostring(around)
			end
			if O.items[part.page].lit.x < 0.9 then
				wrong[#wrong + 1] = spot.key .. " isn't lit in the list"
			end
			W.Click(spot)
			local _, page = O.Showing()
			if hint ~= part.name .. ": click to change" or page ~= part.page or O.open then
				wrong[#wrong + 1] = ("%s: %q, %s %s"):format(spot.key, hint, page, tostring(O.open))
			end
		end
	end
	local missing = {}
	for key in pairs(O.PARTS) do
		missing[#missing + 1] = not seen[key] and key or nil
	end
	local leads = {}
	for key, page in pairs({ background = "background", headMap = "background", questMap = "background", effect = "background", borderFinish = "border", titlePicture = "title", colorHead = "title",
		colorZone = "zones", colorCount = "zones", colorObjective = "text", colorDone = "text", colorUntracked = "icons", colorTitle = "text", poiStyle = "icons", colorBar = "bars", colorBadge = "badge" }) do
		leads[#leads + 1] = O.PARTS[key].page ~= page and key or nil
	end
	check("S8a a part with a page of its own leads there", #leads == 0, table.concat(leads, " "))
	check("S8 every part of the tracker says what a click is for, and goes to its page, where nothing opens by itself", #wrong == 0 and #missing == 0,
		table.concat(wrong, "; ") .. " / " .. table.concat(missing, " "))
	W.Page("title") -- "Also here" can be the last of them, which leads to Tracker settings
	W.Off()
	W.Settle(0.5)
	check("S8b with the mouse on nothing it says that they can be clicked", W.Hint() == IDLE, W.Hint())
	-- The line round a part is for picking it. Once it is clicked the preview is just as the tracker will be, whatever the mouse is on.
	local function Lined()
		for _, spot in ipairs(O.sample.spots) do
			if spot.ring and spot.ring:IsVisible() then
				return spot.key
			end
		end
	end
	local left = {}
	for _, spot in ipairs(O.sample.spots) do
		if spot:IsVisible() and spot.key ~= "effect" and not left[spot.key] then
			left[spot.key] = true
			W.On(spot)
			W.Settle(0.5)
			local picking = Lined()
			W.Click(spot)
			W.Settle(0.5)
			local after = Lined()
			for id, row in pairs((O.Showing()).rows) do
				if row.frame and row.frame:IsVisible() then
					W.On(row.frame)
					W.Settle(0.5)
					after = after or Lined() and id .. " " .. Lined()
				end
			end
			W.Off()
			W.Settle(0.5)
			after = after or Lined()
			if not picking or after then
				left[#left + 1] = spot.key .. ": " .. tostring(picking) .. " / " .. tostring(after)
			end
		end
	end
	check("S8d a part's line shows until it is clicked, and no setting puts one there", #left == 0, table.concat(left, "; "))

	-- What a line is for, and what its pieces say.
	W.Page("bars")
	local row = W.Row("colorBar")
	W.On(row.frame)
	W.Settle(0.3)
	local line = W.Hint()
	W.On(W.Row("barHeight").edit.parent)
	W.Settle(0.3)
	check("S8c a line says under its name what it does, not over the tracker again, and the number that it can be typed",
		row.under.text == "The filled part of each bar" and line == IDLE and W.Hint() == "Click to enter a value", line .. " / " .. W.Hint())
	W.On(W.Row("barStyle").frame)
	W.Settle(0.3)
	check("S8e the few that need more say it over the tracker", W.Hint() == O.SETTINGS.barStyle.more, W.Hint())
	-- What Custom is, only while the sizes are, also when they change under the mouse.
	W.Page("spacing")
	W.On(W.Row("preset").frame)
	W.Settle(0.3)
	local said = { W.Hint() }
	for _, size in ipairs({ client.Get("fontSize") + 1, client.Get("fontSize") }) do
		W.In(function()
			client.Set("fontSize", size)
			O.Refresh()
		end)
		said[#said + 1] = W.Hint()
	end
	check("S8f the preset says what Custom is only while it is that", said[1] == IDLE and said[2]:find("^Custom: ") and said[3] == IDLE,
		table.concat(said, " / "))
	W.Page("background")
	check("S8d a picture has its name under it", W.Choice("background", "none").name.text == "None")

	-- A choice under the mouse is tried on that tracker, and only there.
	local looks, resolve = {}, client.Resolve
	client.Resolve = function(theme, trial)
		looks[#looks + 1] = { theme = theme, trial = trial }
		return resolve(theme, trial)
	end
	W.Page("border")
	local silver = W.Choice("borderFinish", "silver")
	local before = client.Snapshot()
	W.On(silver)
	W.Settle(0.3)
	local last = looks[#looks]
	W.Off()
	W.Settle(0.5)
	check("S9 a choice under the mouse is tried on the tracker in the window, and nothing is saved", last.trial.borderFinish == "silver"
		and next(looks[#looks].trial) == nil and client.ChangedSince(before) == nil)
	looks = {}
	W.On(silver)
	W.Settle(0.05)
	W.On(W.Choice("borderFinish", "dark"))
	W.Settle(0.05)
	W.Off()
	W.Settle(0.5)
	check("S9b crossing choices on the way to another tries none of them", #looks == 0, #looks)
	W.On(silver)
	W.Settle(0.2)
	W.O.close.scripts.OnMouseDown(W.O.close, "LeftButton")
	W.hand.down = false
	W.O.close.scripts.OnClick(W.O.close, "LeftButton")
	looks = {}
	W.Settle(0.5)
	check("S9d the mouse leaving a choice after the window closed draws nothing", #looks == 0, #looks)
	W.Show()

	-- The real tracker: unlocked, off, and in a fight.
	local SHARED = "Shown with Thunder Bluff"
	W.Page("size")
	W.Off()
	local place = W.Row("place")
	W.Click(place.buttons[1])
	W.Off()
	W.Settle(0.5)
	local free = db.locked == false and W.Hint()
	W.Click(place.buttons[2])
	W.Off()
	W.Settle(0.5)
	check("S10 Unlock lets go of the real tracker, and says how to move it", free == "Drag your tracker by its title bar or a corner"
		and db.locked and W.Hint() == SHARED and place.buttons[1]:IsVisible(), tostring(free))
	local panel = O.sample.window:GetParent()
	while panel.parent ~= W.env.UIParent do
		panel = panel.parent
	end
	O.Dragging(true)
	W.Settle(0.6)
	local faint = panel:GetAlpha()
	O.Dragging(false)
	W.Settle(0.6)
	check("S10d the window makes way while the real one is dragged, and comes back", faint < 0.2 and panel:GetAlpha() == 1, faint)
	W.Step("scale", 1)
	check("S10e Scale makes the one in the window larger too", O.sample.frame.scaled == 1.01, O.sample.frame.scaled)
	W.Undo()
	W.Page("general")
	W.Click(W.Row("enabled").pill)
	W.Off()
	W.Settle(0.5)
	local off = W.Hint()
	W.Undo()
	check("S10b with the tracker off it says where to turn it on", off == "The tracker is disabled: enable it in Tracker settings", off)
	local items = client.Tracker.ItemCount
	client.Tracker.ItemCount = function() return 1 end
	W.env.InCombatLockdown = function() return true end
	W.env.WOW.Fire("PLAYER_REGEN_DISABLED")
	O.Refresh()
	W.Off()
	W.Settle(0.5)
	local fight = W.Hint()
	client.Tracker.ItemCount = function() return 0 end
	O.Refresh()
	local without = W.Hint()
	client.Tracker.ItemCount, W.env.InCombatLockdown = items, function() return false end
	O.Refresh()
	check("S10c in a fight it says when the tracker follows, if something holds it back", fight == "In combat: your tracker updates once it ends"
		and without == SHARED and W.Hint() == SHARED, fight .. " / " .. without)
end

------------------------------------------------------------------------------------------------------------------------
-- How much of that tracker is drawn anew
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA, bars = true })
	local O, client, sample = W.O, W.client, nil
	W.Show()
	sample = O.sample
	local drawn = ""
	for name, words in pairs({ DrawLines = "lines ", DrawPanel = "panel " }) do
		local draw = sample[name]
		sample[name] = function(...)
			drawn = drawn .. words
			return draw(...)
		end
	end
	local function Drawn(act, ...)
		drawn = ""
		act(...)
		W.Settle(0.4)
		return drawn
	end
	W.Page("colours")
	W.Open("colorBar")
	W.Off()
	W.Settle()
	local rose = W.Choice("colorBar", "e88fa0")
	local parts = Drawn(W.On, rose) .. "/ " .. Drawn(W.Click, rose) .. "/ " .. Drawn(W.Off)
	check("S9e a colour is drawn as it is pointed at, and then it is there already", parts == "lines / / ", parts)
	W.Module("framed")
	client.SetAll({ border = false, backdrop = false })
	O.Refresh()
	W.Page("background")
	W.Off()
	W.Settle()
	local charcoal = W.Choice("background", "charcoal")
	parts = Drawn(W.On, charcoal)
	W.Click(charcoal)
	W.Settle()
	parts = parts .. "/ " .. Drawn(W.On, W.Choice("background", "plain"))
	check("S9f the first background moves the lines as well, and another is drawn without them", parts == "lines panel / panel ", parts)
	W.Module("original")
	W.Page("text")
	W.Off()
	W.Settle()
	parts = Drawn(W.Step, "fontSize", 1)
	check("S9g a size of the text without the background", parts == "lines ", parts)

	-- Its lines are spaced as the tracker spaces them: the headings of a theme, and of a tracker with a border or a background, are bands, with
	-- more room round the quests.
	local wrong = {}
	for _, theme in ipairs({ { key = "original", plain = true }, { key = "original", border = true }, unpack(Q.THEMES, 2) }) do
		client.SetTheme(theme.key)
		if theme.key == "original" then
			client.SetAll({ backdrop = false, border = theme.border or false })
		end
		O.Refresh()
		W.Settle()
		local gaps, rows, lines = W.In(client.Frame.ThemeSpacing), sample.rows, sample.lines
		local at = 3 -- the first closed zone
		while lines[at].kind ~= "zone" do
			at = at + 1
		end
		local over = at - 1 -- the line above it
		while not rows[over] do
			over = over - 1
		end
		local first, last, above = lines[2], lines[at], lines[over]
		local height = first.text:GetStringHeight()
		local tall = theme.plain and height + 7 or math.max(height, gaps.band)
		local quest = theme.plain and tall + W.In(client.Frame.PlainSpacing).zone or tall - (tall - height) / 2 + gaps.zone
		-- A closed zone under an open one's quests leaves the line there its room.
		local foot = rows[over] + above.text:GetStringHeight() + (above.bar and sample.sizes.barGap + sample.sizes.bar or 0)
		wrong[#wrong + 1] = not (first.tall == tall and last.tall == tall and rows[3] - rows[2] == quest
			and (theme.plain or rows[at] + last.top - foot >= gaps.after)) and theme.key .. (theme.border and " framed" or "") or nil
	end
	check("S9h that tracker has the real one's heights, with a theme and without", #wrong == 0, table.concat(wrong, " "))
	client.SetTheme("original")

	-- The panel's own settings move the lines too, where they reach the border: drawn all anew, nothing is different.
	local stale = {}
	client.SetAll({ backdrop = true, border = false, padding = 6, background = "plain", opacity = 0.6 })
	O.Refresh()
	W.Settle()
	for _, change in ipairs({ { border = true }, { padding = 16 }, { borderWeight = 4 }, { cornerSize = 0 }, { border = false }, { opacity = 0 } }) do
		client.SetAll(change)
		O.Refresh()
		W.Settle()
		local tall, pad, inside = sample.tall, sample.shape.pad, sample.shape.inside
		sample.stale = true
		O.PaintSample()
		W.Settle()
		stale[#stale + 1] = (tall ~= sample.tall or pad ~= sample.shape.pad or inside ~= sample.shape.inside) and next(change) or nil
	end
	check("S9j that tracker follows its border and background as they change", #stale == 0, table.concat(stale, " "))
	-- A closed zone at its end has no line only where it ends at the border: with hardly any padding there is room under it.
	local shut = {}
	for _, padding in ipairs({ 6, 0 }) do
		client.SetAll({ border = true, backdrop = true, opacity = 0.6, padding = padding })
		O.Refresh()
		W.Settle()
		local count = 0
		for _, band in ipairs(sample.dress.top.bands.bands) do
			count = count + (band:IsShown() and not band.rule:IsShown() and 1 or 0)
		end
		shut[#shut + 1] = count .. (W.In(function() return client.Frame.ListFoot(sample.shape, true) end) < 0 and " flush" or " short")
	end
	check("S9m a closed zone at the end loses its line only at the border", table.concat(shut, ", ") == "1 flush, 0 short", table.concat(shut, ", "))
	client.SetAll({ padding = 6, border = false, opacity = 0 })
	local zones = O.SETTINGS.zoneGap
	local bare, least = W.In(client.Frame.ThemeArt), zones.min()
	client.SetAll({ border = true })
	check("S9k zone spacing starts where it does something", bare == nil and least == 0 and zones.min() == 4, tostring(least))
	client.SetAll({ border = false, backdrop = false })

	-- Dragged up from no background: nothing of it reaches the real tracker.
	W.Module("framed")
	W.Page("background")
	W.Off()
	W.Settle()
	local slider, applied, apply = W.Row("opacity").slider, 0, client.Apply
	client.Apply = function(...)
		applied = applied + 1
		return apply(...)
	end
	W.hand.x = slider:GetLeft() + 20
	W.Down(slider)
	local held = {}
	for step = 1, 3 do
		W.hand.x = W.hand.x + 6
		W.Settle(0.5)
		held[step] = applied
	end
	W.Up()
	W.Settle()
	client.Apply = apply
	check("S9l the real tracker isn't drawn for what is only tried", client.Get("backdrop") and not W.real.Get("backdrop") and applied == 0,
		table.concat(held, " ") .. " " .. applied)
end

------------------------------------------------------------------------------------------------------------------------
-- Lines that wait for another setting
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client, db = W.O, W.client, W.client.db
	W.Show()
	local function Why(theme, settings, looks)
		client.SetTheme(theme)
		client.SetAll(settings)
		client.SetAll(looks)
		O.Refresh()
		local out = {}
		for id, spec in pairs(O.SETTINGS) do
			if O.Applies(spec) then
				out[id] = O.Why(spec)
			end
		end
		for key in pairs(settings) do
			client.Set(key, client.defaults[key])
		end
		return out
	end
	local function Is(list, wanted)
		local wrong = {}
		for id, words in pairs(wanted) do
			wrong[#wrong + 1] = list[id] ~= words and id .. " says " .. tostring(list[id]) or nil
		end
		for id, words in pairs(list) do
			wrong[#wrong + 1] = not wanted[id] and id .. " says " .. words or nil
		end
		return #wrong == 0, table.concat(wrong, ", ")
	end
	local ICONS, BARS = "Requires Show quest icons (Quest icons page)", "Requires Show progress bars (Bars page)"
	local ZONES = "Requires Group quests by zone (Tracker settings)"
	local PARTY = "Requires Show party badge (Tracker settings)"
	W.Page("title")
	check("S11 with a picture and a border nothing waits but for the untracked ones", Is(Why("framed", { }, { backdrop = true, background = "charcoal",
		border = true }), { colorUntracked = "Requires Show untracked quests (Tracker settings)", untrackedMarker = "Requires Show untracked quests (Tracker settings)" }))
	check("S11b no border and no picture", Is(Why("framed", { showUntracked = true }, { backdrop = false, border = false }), {
		framedTitle = "Requires a border or a background", effect = "Requires a border or a background", zoneStyle = "Requires a background", zonePad = "Requires a border or a background", borderWeight = "Requires a border", cornerSize = "Requires a border or a background", padding = "Requires a border or a background" }))
	do
		local clear = Why("framed", { showUntracked = true }, { backdrop = true, background = "plain", opacity = 0, border = false, effect = "kite" })
		check("S11d a background of 0% is none for an effect either, and it has no line but its own then", clear.effect == "Requires a border or a background"
			and not O.Applies(O.SETTINGS.effectStrength), tostring(clear.effect))
		client.SetAll({ effect = "none", opacity = 0.93 })
	end
	check("S11c a theme with all of it off; no effect waits for Animation speed", Is(Why("adventurer", { showUntracked = true, showFocusIcons = false, bars = false, grouping = false, questCount = false,
		party = false, animSpeed = "off" }, { zoneEdge = "outline" }), { poiStyle = ICONS, poiSize = ICONS, focusEffect = ICONS, colorBar = BARS,
		barHeight = BARS, barStyle = BARS, barGap = BARS, colorZone = ZONES, colorCount = ZONES, zoneStyle = ZONES, zonePad = ZONES, zoneSize = ZONES, zoneLanguage = ZONES, zoneGap = ZONES,
		searchZones = ZONES, currentFirst = ZONES, alsoHere = ZONES, headMap = ZONES, questMap = ZONES, boldZones = ZONES, zoneEdge = ZONES, colorBadge = PARTY,
		partyShare = PARTY, partyStyle = PARTY, badgeStyle = PARTY, countShade = "Requires Quest count (Tracker settings)" }))
	check("S11d bold letters with an outline", Why("adventurer", {}, {}).boldZones
		== "Not available with outlined text (Text shadow)", tostring(Why("adventurer", {}, {}).boldZones))

	-- One that waits can't be changed, says why, and can still be put back.
	client.SetTheme("original")
	W.Page("bars")
	W.Step("barHeight", 1)
	W.Click(W.Row("bars").pill)
	local row = W.Row("barHeight")
	local was = client.Get("barHeight")
	W.On(row.frame)
	W.Settle(0.3)
	local why, covers, cover = row.under.text, 0, nil
	for _, frame in ipairs(W.made) do
		covers = covers + (frame.kind == "Button" and frame.parent == row.frame and frame ~= row.back and frame:IsVisible()
			and frame:GetFrameLevel() > row.slider:GetFrameLevel() and 1 or 0)
		cover = cover or covers == 1 and frame or nil
	end
	check("S12 a line that waits is covered and dimmed, and says why", why == "Requires Show progress bars" and covers == 1
		and row.control:GetAlpha() <= 0.5 and row.under:GetAlpha() == 1, why .. " " .. covers)
	W.Wheel(cover, 1)
	check("S12g the wheel turns nothing that waits", client.Get("barHeight") == was)
	W.Click(row.back)
	check("S12b what was changed there can still be reset", was == 4 and client.Get("barHeight") == 3 and row.back:GetFrameLevel() > row.slider:GetFrameLevel())

	-- The colours that are open when their switch goes off stay under the hand, dimmed and covered; pictures too.
	client.SetAll({ showUntracked = true })
	O.Refresh()
	W.Page("colours")
	W.Open("colorUntracked")
	local body = W.Row("colorUntracked").body
	local height = body.frame.tall
	client.Set("showUntracked", false)
	O.Refresh()
	W.Settle()
	check("S12c open colours stay open when what they wait for goes off, dimmed and covered", O.open == "colorUntracked" and body.frame:IsVisible()
		and body.frame.tall == height and body.frame:GetAlpha() <= 0.5 and body.cover:IsVisible(), tostring(body.frame:GetAlpha()))
	W.Click(W.Row("colorDone").frame)
	O.OpenLine(nil)
	W.Settle()
	W.On(W.Row("colorUntracked").frame)
	W.Down()
	W.Up()
	W.Settle()
	check("S12e closed ones don't open while they wait", O.open == nil)
	W.Page("icons")
	W.Click(W.Row("showFocusIcons").pill)
	local pictures, over = W.Row("poiStyle"), 0
	for _, frame in ipairs(W.made) do
		over = over + (frame.kind == "Button" and frame.parent == pictures.frame and frame ~= pictures.back and frame:IsVisible()
			and frame:GetFrameLevel() > pictures.tiles[1]:GetFrameLevel() and 1 or 0)
	end
	check("S12f pictures wait in the same way", over == 1 and pictures.control:GetAlpha() <= 0.5 and pictures.under.text == "Requires Show quest icons", over)
	W.Click(W.Row("showFocusIcons").pill)
	check("S12d and are as before when it is on again", pictures.control:GetAlpha() == 1 and pictures.under.text == O.Line(O.SETTINGS.poiStyle))
end

------------------------------------------------------------------------------------------------------------------------
-- The modules: each with settings of its own
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client = W.O, W.client
	W.Show()
	local function Says(module)
		return O.shelf.tabs[module].status.text
	end
	local function InUse()
		local out = {}
		for _, tab in ipairs(O.shelf.tabs) do
			out[#out + 1] = tab.use:IsShown() and tab.module or nil
		end
		return table.concat(out, " ")
	end
	local all = {}
	for index, theme in ipairs(Q.THEMES) do
		local tab = O.shelf.tabs[index]
		all[#all + 1] = not (tab and tab.module == theme.key and tab.label.text == theme.name and Says(theme.key) == "") and theme.key or nil
	end
	check("S20 every module has its tab, and nothing is changed in it at first", #all == 0 and InUse() == "original", table.concat(all, " "))
	W.Page("text")
	W.Module("darnassus")
	check("S20b a click on one shows it on the page that was open, and the tracker keeps its own", client.ThemeKey() == "darnassus"
		and InUse() == "original" and W.real.ThemeKey() == "original"
		and O.name.text == "Darnassus" and select(2, O.Showing()) == "text" and W.Text("Only for Darnassus") ~= nil
		and W.Last() == nil and not O.bar.undo:IsVisible(), W.Last())
	W.Page("border")
	W.Click(W.Choice("borderFinish", "silver"))
	W.Step("borderWeight", -1)
	W.Page("text")
	W.Step("fontSize", 1)
	check("S20c what is changed there is counted on its tab, and on no other", Says("darnassus") == "3 not saved"
		and Says("original") == "" and Says("thunder") == "", Says("darnassus") .. " / " .. Says("original"))
	local size = client.Get("fontSize")
	W.Module("thunder")
	check("S20d another module has its own text, border and the rest", client.Get("fontSize") == client.defaults.fontSize and size == client.defaults.fontSize + 1
		and client.Get("borderFinish") ~= "silver" and W.Row("fontSize").value.text == tostring(client.defaults.fontSize))
	W.Step("fontSize", 1)
	check("S20e one change is one", Says("thunder") == "1 not saved" and Says("darnassus") == "3 not saved")
	W.Page("sorting")
	check("S20f what is the same in every module is behind Tracker settings", O.name.text == "Tracker settings" and W.Hint() == "Shown with Thunder Bluff"
		and W.Text("The same in every module") ~= nil and not O.reset:IsVisible() and not O.items.border.button:IsVisible()
		and O.items.general.button:IsVisible() and InUse() == "original")
	W.Click(W.Row("questSort").signs[2])
	check("S20g and counts for none of them", Says("thunder") == "1 not saved" and Says("original") == "")
	W.Module("darnassus")
	check("S20h and stays as it is with another module, which opens on the page that was open", client.db.questSort == "easy" and size == client.Get("fontSize")
		and select(2, O.Showing()) == "text")
	W.Tracker()
	local there = select(2, O.Showing())
	W.Tracker()
	check("S20i a second click on Tracker settings stays there", there == "sorting" and select(2, O.Showing()) == "sorting" and O.name.text == "Tracker settings")
	W.Module("darnassus")
	check("S20i2 and a click on the module goes back to its page", select(2, O.Showing()) == "text" and O.name.text == "Darnassus")
	W.Down(O.shelf.tracker)
	W.Settle(0.1)
	local pressed = select(2, O.Showing())
	W.Off()
	W.Settle(0.1)
	W.Up()
	W.Settle()
	check("S20i3 a press on Tracker settings that is slid off changes nothing", pressed == "sorting" and select(2, O.Showing()) == "text" and O.name.text == "Darnassus",
		tostring(pressed))
	W.Click(O.reset)
	check("S20j Reset this module resets only that one", Says("darnassus") == "" and Says("thunder") == "1 not saved"
		and client.db.questSort == "easy" and client.ThemeKey() == "darnassus" and client.Get("borderFinish") ~= "silver" and not O.reset:IsEnabled()
		and W.Last() == "Darnassus, reset to default", W.Last())
	W.Undo()
	check("S20k and Undo brings all of it back at once", Says("darnassus") == "3 not saved" and client.Get("borderFinish") == "silver"
		and client.Get("fontSize") == size and O.reset:IsEnabled(), Says("darnassus") .. client.Get("borderFinish") .. client.Get("fontSize") .. tostring(O.reset:IsEnabled()))
	-- The plain tracker has no border.
	W.Page("border")
	W.Module("original")
	check("S20l a module without the page that was open opens on its first", select(2, O.Showing()) == "title" and not O.items.border.button:IsVisible())
	W.Module("darnassus")
	check("S20m and the one before on its own page again", client.ThemeKey() == "darnassus" and O.items.border.button:IsVisible())
	W.Page("border")
	W.Module("original")
	W.Module("darnassus")
	W.Page("border")
	client.SetTheme("original")
	O.Refresh()
	W.Settle()
	check("S20n nor is that page left open when a command takes the theme off", select(2, O.Showing()) == "title")
	-- A number that is being typed as another module is clicked belongs to the one before. (Whether the game takes the keyboard from it before
	-- or after the press isn't known: here it doesn't at all.)
	W.Page("text")
	W.Click(W.Row("fontSize").edit.parent)
	local edit = W.Row("fontSize").edit
	edit:SetText("18")
	W.env.GetCurrentKeyBoardFocus = function() return edit:HasFocus() and edit or nil end
	W.Module("framed")
	W.env.GetCurrentKeyBoardFocus = nil
	local framed = client.Get("fontSize")
	client.SetTheme("original")
	check("S20p a number typed in one module isn't saved in the next", framed == client.defaults.fontSize and client.Get("fontSize") == 18,
		framed .. " " .. client.Get("fontSize"))
	client.Set("fontSize", client.defaults.fontSize)
	client.Set("zoneSize", client.defaults.zoneSize)
	O.Refresh()
	-- The module goes back while something is searched for.
	W.Module("thunder")
	W.Page("border")
	O.box.edit:SetText("effect")
	W.Settle()
	local with = O.Showing().rows.effect.frame:IsVisible()
	client.SetTheme("original")
	O.Refresh()
	W.Settle()
	local found = O.Showing().rows.effect.frame:IsVisible() or W.Text("Effects") ~= nil
	O.box.edit:SetText("")
	W.Settle()
	check("S20q what is found follows the module, and what was open before is only opened if it has that", with and not found
		and select(2, O.Showing()) == "title", tostring(found) .. " " .. tostring(select(2, O.Showing())))
	-- What has no line just now is reset too.
	client.SetTheme("framed")
	client.Set("effectStrength", 0.5)
	O.Refresh()
	W.Click(O.reset)
	check("S20r Reset this module can be clicked for what has no line now", client.Get("effectStrength") == client.defaults.effectStrength
		and not O.reset:IsEnabled())
	W.Module("original")
	W.Page("text")
	W.On(W.Row("questHover").frame)
	W.Settle(0.3)
	local page = O.Showing()
	local lit = page.looked ~= nil
	W.Page("bars")
	check("S20s a page that is left forgets what the mouse was on", lit and page.looked == nil)
	W.Page("title")
	-- Pressed and let go beside it, nothing is changed.
	W.Down(O.shelf.tabs.thunder)
	W.Settle(0.1)
	local pressed = client.ThemeKey()
	W.On(nil)
	W.Settle(0.1)
	W.Up()
	W.Settle()
	check("S20o a tab that is slid off changes nothing", pressed == "thunder" and client.ThemeKey() == "original", pressed)
end

------------------------------------------------------------------------------------------------------------------------
-- Undo, and Reset
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client, db = W.O, W.client, W.client.db
	W.Show()
	check("S13 at first there is nothing to undo", not W.CanUndo() and W.Last() == nil)
	W.Page("title")
	W.Click(W.Choice("titleStyle", "band"))
	local silver = W.Last()
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	local bars = W.Last()
	W.Undo()
	local back = W.Last()
	local page = select(2, O.Showing())
	W.Page("text")
	W.Undo()
	check("S13b the last change is said in words, and all of them can be taken back one by one", silver == "Title style, Band"
		and bars == "Show progress bars, off" and back == silver and not W.CanUndo(), table.concat({ silver, bars, back }, " / "))
	check("S13e and it goes to the page of what it took back", page == "bars" and select(2, O.Showing()) == "title", page)
	local up = 0 -- the only button at the top is the cross
	for _, frame in ipairs(W.made) do
		up = up + (frame.kind == "Button" and frame.at and frame.at[1] == "TOPLEFT" and frame.parent == O.close.parent and frame:IsVisible() and -(frame.at[5] or 0) < 50 and 1 or 0)
	end
	check("S13d at the top of the window there is only the cross", up == 1 and W.Text("Undo") == nil, up)
	W.Close()
	W.Show()

	-- What counts as changed: Comfortable and Compact are measured from the nearer of the two, and zone names from the text's size.
	local function Mine()
		local ids = {}
		for id, spec in pairs(O.SETTINGS) do
			ids[#ids + 1] = O.Applies(spec) and O.IsChanged(spec) and id or nil
		end
		table.sort(ids)
		return table.concat(ids, " ")
	end
	client.ResetSettings()
	O.Refresh()
	W.Page("spacing")
	W.Click(W.Row("preset").signs[2])
	local tight = Mine()
	W.Page("text")
	for _ = 1, 3 do
		W.Step("fontSize", 1)
	end
	local larger = Mine()
	W.Page("spacing")
	W.Click(W.Row("preset").back)
	check("S15 Compact is one change, and a larger text on it another; resetting Compact leaves that", tight == "preset" and larger == "fontSize preset"
		and Mine() == "fontSize", tight .. " / " .. larger .. " / " .. Mine())

	client.SetAll({ fontSize = 13, zoneSize = 17 })
	O.Refresh()
	W.Page("text")
	W.Step("fontSize", 1)
	local both = client.Get("fontSize") .. " " .. client.Get("zoneSize")
	W.Undo()
	check("S15b Text size takes the zone headings along, by as much as they are larger", both == "14 18" and client.Get("fontSize") == 13 and client.Get("zoneSize") == 17, both)
	client.Set("zoneSize", 15)

	-- Everything.
	W.Page("general")
	client.SetTheme("thunder")
	client.Set("colorZone", "e88fa0")
	db.x, db.collapsed.Westfall = -77, true
	O.Refresh()
	W.Click(W.Row("reset").buttons[1])
	local asks = W.Text("Resets your tracker now. You can't undo it.") ~= nil and db.x == -77
	W.Click(W.Button("Cancel"))
	local kept = client.ThemeKey() == "thunder" and O.open == nil
	W.Click(W.Row("reset").buttons[1])
	W.Click(W.Row("reset").body.reset)
	client.ReadLook() -- Q.Apply does, once the player is in the world
	local gone = client.ThemeKey() == "original" and db.x ~= -77 and not db.collapsed.Westfall
	check("S16 Reset all settings asks first, and then does it for good", asks and kept and gone and not W.CanUndo() and not W.CanRedo() and W.Last() == nil)

	-- From the chat, and from a menu.
	client.ready = true
	client.SetTheme("original")
	client.ApplyPreset("comfortable")
	W.env.SlashCmdList.CLEANQUESTTRACKER("compact")
	W.Settle()
	local compact = client.Get("fontSize")
	check("S17 a command is done at once, with nothing to undo", compact == client.PRESETS.compact.fontSize and W.Last() == nil and not W.CanUndo(), W.Last())
	W.Page("general")
	local picked
	client.Frame.OpenMenu = function(_, build)
		build(nil, { CreateTitle = function() end, CreateButton = function(_, label, act)
			picked = label == client.LocaleName("deDE") and act or picked
		end })
	end
	W.Click(W.Row("zoneLanguage").list)
	picked()
	W.Settle()
	local german = db.zoneLanguage .. " " .. tostring(W.Last())
	W.Undo()
	check("S17b a click on a word lists them all, and one from the list can be undone", german == "deDE Zone heading language, " .. client.LocaleName("deDE")
		and db.zoneLanguage == "auto", german)
end

------------------------------------------------------------------------------------------------------------------------
-- Colours: the squares, and the game's own wheel for any other
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client, env = W.O, W.client, W.env
	W.Show()
	W.Page("colours")
	W.Open("colorDone")
	check("S18 no square for any colour on a client without the wheel", W.Choice("colorDone", "any") == nil)
	local wheel = env.CreateFrame("Frame")
	wheel.shown = false
	function wheel:SetupColorPickerAndShow(info)
		self.info, self.rgb = info, { info.r, info.g * 0.997, info.b }
		self:Show()
		info.swatchFunc() -- the game tells of the colour it starts with too, a hair off
	end
	function wheel:GetColorRGB() return unpack(self.rgb) end
	local function Pick(...)
		wheel.rgb = { ... }
		wheel.info.swatchFunc()
	end
	env.ColorPickerFrame = wheel
	W.Open("colorTitle")
	local any = W.Choice("colorTitle", "any")
	W.On(any)
	W.Settle(0.3)
	local hint = W.Hint()
	W.Click(any)
	check("S18b opening it changes nothing", hint == "Custom colour" and wheel.shown and not W.CanUndo() and wheel:GetFrameStrata() == "FULLSCREEN_DIALOG",
		hint)
	local applied, apply = 0, client.Apply
	client.Apply = function(...)
		applied = applied + 1
		return apply(...)
	end
	Pick(1, 0.5, 0)
	Pick(1, 0.5, 0.2)
	local now = client.Get("colorTitle") .. " " .. tostring(client.Get("difficulty")) .. " " .. applied
	W.Settle(0.5)
	check("S18c any colour can be mixed, and none of it reaches the real tracker", now == "ff8033 false 0" and applied == 0
		and W.Last() == "Quest title colour, custom colour", now .. " " .. applied .. " " .. tostring(W.Last()))
	wheel.info.cancelFunc()
	W.Settle()
	check("S18d Cancel puts back what was there, with nothing left to undo", client.Get("difficulty") == true
		and client.Get("colorTitle") == Q.defaults.colorTitle and not W.CanUndo())
	wheel:Hide()
	W.Click(any)
	Pick(0, 0, 1)
	W.Module("framed")
	local after = client.IsChanged("colorTitle") or client.IsChanged("difficulty")
	W.Module("original")
	check("S18i a module that is clicked closes the wheel, and none of it is saved in either", not wheel.shown and not after
		and not client.IsChanged("colorTitle") and not client.IsChanged("difficulty"))
	while W.CanUndo() do
		W.Undo()
	end
	W.Page("colours")
	W.Open("colorTitle")
	any = W.Choice("colorTitle", "any")
	do
		Pick(1, 0, 0) -- the wheel is shut by now
		W.Settle()
		check("S18j what it still tells after it was closed changes nothing", not client.IsChanged("colorTitle") and not W.CanUndo())
	end
	check("S18e it is where it was once it is closed", wheel:GetFrameStrata() == "DIALOG")
	W.Click(any)
	Pick(0, 1, 0)
	Pick(0, 0.5, 0)
	W.Settle()
	W.Undo()
	check("S18f all that was tried on it is one change", client.Get("difficulty") == true and not W.CanUndo())
	-- The first squares: by how hard the quests are, and the colour it came with.
	client.SetTheme("thunder")
	O.Refresh()
	W.Click(W.Choice("colorTitle", "e88fa0"))
	W.On(W.Choice("colorTitle", "own"))
	W.Settle(0.3)
	hint = W.Hint()
	W.Click(W.Choice("colorTitle", "own"))
	local own = client.Get("colorTitle") == client.Own("colorTitle") and not client.Get("difficulty")
	W.Click(W.Choice("colorTitle", "difficulty"))
	check("S18g the theme's own colour, and quest names by how hard they are", hint == "Module default" and own
		and client.Get("difficulty") == true, hint)
	W.Click(W.Choice("colorTitle", "any"))
	Pick(0, 0, 1)
	W.Settle()
	local mixed = client.Get("colorTitle")
	W.On(W.Choice("colorTitle", "any"))
	W.Settle(0.1)
	W.Key("LEFT")
	check("S18k the arrow keys go on from a colour that was mixed: to the last that has room beside it", mixed == "0000ff" and client.Get("colorTitle") == "2f7fe0", client.Get("colorTitle"))
	env.InputUtil, env.GamepadMode = { IsGamepadUIEnabled = function() return true end }, { FrameControlsManager = {} }
	check("S18h the gamepad interface can't have the wheel", not O.HasWheel())
end

------------------------------------------------------------------------------------------------------------------------
-- The hand on the window: what a press, a drag, the wheel and the arrow keys do, and what Undo takes back
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client, env = W.O, W.client, W.env
	local hand, db = W.hand, client.db
	W.Show()

	-- A switch.
	W.Page("sorting")
	local row = W.Row("currentFirst")
	W.Down(row.frame)
	local pressed = db.currentFirst
	W.On(nil)
	W.Settle(0.1)
	local off = db.currentFirst
	W.Up()
	W.Settle()
	check("H1 a switch turns as the mouse goes down on its line, and back when it slides off", pressed == false and off == true and not W.CanUndo(),
		tostring(pressed) .. " " .. tostring(off))
	W.Down(row.frame)
	W.Up()
	W.Settle()
	check("H1b let go on it, it stays turned", db.currentFirst == false and W.Last() == "Current zone first, off")
	W.Undo()
	hand.down = true
	W.On(row.pill)
	W.Run(row.pill, "OnMouseDown", "RightButton")
	W.Run(row.pill, "OnMouseUp", "RightButton")
	hand.down = false
	check("H1c the right mouse button does nothing", db.currentFirst == true)

	-- A picture: the same.
	W.Page("title")
	local silver, dark = W.Choice("titleStyle", "band"), W.Choice("titleStyle", "scroll")
	W.Down(silver)
	W.Settle(0.1)
	local on = O.Get(O.SETTINGS.titleStyle)
	W.On(dark)
	W.Settle(0.2)
	off = O.Get(O.SETTINGS.titleStyle)
	W.Up()
	W.Settle()
	check("H2 a picture is chosen as it is pressed, and not when the mouse slides off it to another", on == "band" and off == "line"
		and not W.CanUndo(), on .. " " .. off)

	-- A controller has two buttons beside a slider, which go on while they are held.
	W.Page("bars")
	row = W.Row("barHeight")
	client.Set("barHeight", 1)
	O.Refresh()
	W.Settle()
	W.Click(O.bar.save)
	W.Off()
	local without = not row.more:IsVisible() and not row.less:IsVisible()
	W.Gamepad()
	W.Down(row.more)
	W.Settle(0.2)
	local first = client.Get("barHeight")
	W.Settle(0.3)
	local held = client.Get("barHeight")
	W.Up()
	W.Settle()
	local after = client.Get("barHeight")
	W.Undo()
	check("H3 a controller's button beside a slider goes on while it is held, and all of it is one change", without and first == 2 and held > 2
		and after == held and client.Get("barHeight") == 1 and not W.CanUndo(), first .. " " .. held .. " " .. after)
	env.InputUtil, env.GamepadMode = nil, nil
	client.Set("barHeight", 2) -- saved, for what comes back to it is nothing to undo
	O.Refresh()
	W.Settle()
	W.Click(O.bar.save)

	-- A slider: 1 to 6. `ring` tells where its knob is.
	local slider = row.slider
	local ring
	for _, piece in ipairs(W.made) do
		ring = ring or (piece.parent == slider or rawget(piece.parent or {}, "parent") == slider) and piece.kind == "Texture" and piece.at and piece.at[1] == "CENTER" and piece.at[2] == slider and piece or nil
	end
	local function Place(value)
		client.Set("barHeight", value)
		O.Refresh()
		W.Settle(1)
		return ring.at[4]
	end
	local start, last, usual = Place(1), Place(6), client.defaults.barHeight
	local each = (last - start) / 5
	local function Near(x)
		return math.abs(ring.at[4] - x) < 0.01
	end
	Place(4)
	hand.x = start + 3 * each + 4
	W.Down(slider)
	W.Settle(0.1)
	check("H4 taking hold of the knob off its middle doesn't move it", client.Get("barHeight") == 4 and Near(start + 3 * each), ring.at[4])
	hand.x = hand.x + 0.6 * each
	W.Settle(0.1)
	check("H4b it goes with the hand, between the steps too", client.Get("barHeight") == 5 and Near(start + 3.6 * each), client.Get("barHeight") .. " " .. ring.at[4])
	W.On(nil)
	W.Settle(0.1)
	hand.x = hand.x - each
	W.Settle(0.1)
	local beside = client.Get("barHeight")
	hand.x = hand.x + each
	W.Settle(0.1)
	W.Up()
	W.Settle()
	check("H4c also when the mouse is off it, and settles on a step", beside == 4 and client.Get("barHeight") == 5 and Near(start + 4 * each), beside)
	W.Undo()
	check("H4d all of it one change", client.Get("barHeight") == 4 and not W.CanUndo(), client.Get("barHeight"))
	env.WOW.Advance(1)
	hand.x = 5000
	W.Click(slider)
	check("H4e never past its end", client.Get("barHeight") == 6 and Near(last), client.Get("barHeight"))
	W.Undo()
	Place(6)
	hand.x = start + (usual - 1) * each + 2
	W.Down(slider)
	W.Settle(0.4)
	local caught = ring.at[4] - start - (usual - 1) * each
	W.Up()
	check("H4f by its usual value it catches", caught > 0 and caught < 1.5, caught)
	W.Settle()
	W.Undo()
	Place(5)
	hand.x = last - 4
	for _ = 1, 2 do
		W.Down(slider)
		W.Up()
		W.Settle(0.1)
	end
	W.Settle()
	local usually = client.Get("barHeight") == usual
	W.Undo()
	check("H4g a double click goes back to it, in one change", usually and client.Get("barHeight") == 5 and not W.CanUndo(), client.Get("barHeight"))
	do -- a click far along the track: the knob glides there, the setting is there at once
		Place(1)
		env.WOW.Advance(1)
		local seen, set = {}, W.real.SetAll
		W.real.SetAll = function(values)
			seen[#seen + 1] = values.barHeight
			return set(values)
		end
		hand.x = last
		W.Click(slider)
		W.real.SetAll = set
		check("H4h a click along the track sets the value there, and none on the way", seen[1] == 6 and seen[#seen] == 6 and #seen <= 2, table.concat(seen, " "))
		W.Undo()
	end
	do -- one with steps finer than the catch: 520 is the usual height, 521 a hair from it
		W.Page("size")
		local fine, out = W.Row("maxHeight").slider, {}
		for _, value in ipairs({ 519, 521 }) do
			db.maxHeight = value
			O.Refresh()
			W.Settle(1)
			for _, piece in ipairs(W.made) do
				hand.x = (piece.parent == fine or type(piece.parent) == "table" and rawget(piece.parent, "parent") == fine) and piece.kind == "Texture" and piece.at and piece.at[1] == "CENTER" and piece.at[2] == fine and piece.at[4] or hand.x
			end
			W.Click(fine)
			out[#out + 1] = db.maxHeight
		end
		check("H4i a press on the knob alone changes nothing, however near the usual value", table.concat(out, " ") == "519 521", table.concat(out, " "))
		db.maxHeight = 520
	end
	do -- what a slider changes goes with the hand between two steps, and what is saved in the end is one
		client.SetTheme("adventurer")
		W.Page("zones")
		W.Settle(1)
		local maps = W.Row("headMap")
		W.Click(maps.pill)
		hand.x = 60.3
		W.Down(maps.slider)
		W.Settle(0.5)
		hand.x = 71.7
		W.Settle(0.2)
		local value = client.Get("headMap")
		W.Up()
		W.Settle()
		local to = client.Get("headMap")
		check("H4j the maps follow the slider as it moves", math.abs(value * 100 - math.floor(value * 100 + 0.5)) > 0.001
			and math.abs(to * 100 - math.floor(to * 100 + 0.5)) < 0.001 and math.abs(value - to) < 0.01, value .. " " .. to)
		W.Undo()
		W.Undo()
		client.SetTheme("original")
		W.Page("bars")
	end
	Place(client.defaults.barHeight)
	W.Click(O.bar.save)
	Place(4)
	hand.x = start + (usual - 1) * each -- on what is saved, or closing asks first
	W.Down(slider)
	O.Toggle()
	W.Settle()
	check("H5 closing the window lets go of what is held", not O.Motion.Holding() and not O.Motion.Busy())
	hand.down = false
	W.Show()

	-- A number that is typed.
	local function Typed(text, script)
		W.Click(row.edit.parent)
		row.edit:SetText(text)
		row.edit.scripts[script](row.edit)
		row.edit:ClearFocus()
		W.Settle()
		return client.Get("barHeight")
	end
	local typed = { Typed("2", "OnEnterPressed"), Typed("99", "OnEnterPressed"), Typed("3,4", "OnEnterPressed"), Typed("5", "OnEscapePressed"),
		Typed("five", "OnEnterPressed") }
	check("H6 a typed number is taken as near as there is, Esc and nonsense change nothing", table.concat(typed, " ") == "2 6 3 3 3",
		table.concat(typed, " "))

	-- The wheel: over any part of any slider it rolls the page as it does over the line's name, and turns nothing. Every slider of every page.
	while W.CanUndo() do
		W.Undo()
	end
	Place(2)
	do
		local wrong, sliders, rolled, short = {}, 0, 0, 0
		local function Over(id, row)
			local page = O.Showing()
			local before, at, way = client.Snapshot(), page.to, page.to < page.range and -1 or 1
			local function Goes(part)
				W.Wheel(part, way)
				local to, changed = page.to, client.ChangedSince(before)
				W.Wheel(part, -way)
				changed = changed or client.ChangedSince(before)
				page.to = at
				return to, changed
			end
			local to = Goes(row.frame)
			for name, part in pairs({ track = row.slider, less = row.less, more = row.more, number = row.edit.parent, typed = row.edit, switch = row.pill,
				off = row.off }) do
				local goes, changed = Goes(part)
				wrong[#wrong + 1] = (goes ~= to or changed) and id .. " " .. name or nil
			end
			wrong[#wrong + 1] = (to ~= at) ~= (page.range > 0) and id .. " rolls" or nil
			sliders, rolled, short = sliders + 1, rolled + (to ~= at and 1 or 0), short + (to == at and 1 or 0)
		end
		local function Pages(tracker)
			for id, item in pairs(O.items) do
				if item.button:IsVisible() and (O.PAGE[id].group == "tracker") == tracker then
					W.Click(item.button)
					local page = O.Showing()
					for _, rows in ipairs({ page.rows, page.foot and page.foot.rows or {} }) do
						for setting in pairs(rows) do
							local row = W.Row(setting)
							if row.slider and row.frame:IsVisible() then
								Over(id .. " " .. setting, row)
							end
						end
					end
				end
			end
		end
		for _, tab in ipairs(O.shelf.tabs) do
			W.Click(tab)
			Pages(false)
		end
		W.Tracker()
		Pages(true)
		check("H7 the wheel over a slider rolls the page and changes nothing", #wrong == 0 and sliders > 0, #wrong .. " of " .. sliders .. ": " .. table.concat(wrong, ", "))
		check("H7b a page that is all in view stays where it is", rolled > 0 and short > 0, rolled .. " " .. short)
		check("H7c and nothing is there to undo", not W.CanUndo())
		W.Module("original")
		W.Page("bars")
		row = W.Row("barHeight")
	end
	do
		local page = O.Showing()
		page.range = 200 -- as if there were more on the page than fits
		O.Wheel(1)
		O.Wheel(-1)
		local gliding = page.to ~= page.offset
		W.Down(W.Row("bars").pill)
		check("H7d a press stops the page where it is", gliding and page.to == page.offset, tostring(gliding))
		W.Up()
		W.Settle()
		W.Undo()
	end

	-- The arrow keys.
	local keys, Key = W.keys, W.Key
	O.Refresh()
	W.Off()
	W.Settle()
	check("H8 with the mouse on nothing the keyboard is the game's", not keys.keyboard)
	Place(2)
	W.On(row.frame)
	check("H8b on a setting it is listened to, and every key still goes on to the game", keys.keyboard and keys.passes == true and Key("W") == true)
	local kept = Key("RIGHT") == false
	check("H8c an arrow turns the setting instead", kept and client.Get("barHeight") == 3 and keys.passes == true, client.Get("barHeight"))
	Key("RIGHT", 0.6)
	local most = client.Get("barHeight")
	W.Undo()
	check("H8d held down it goes on, and all of that is one change", most == 6 and client.Get("barHeight") == 2, most .. " " .. client.Get("barHeight"))
	W.On(row.frame)
	Key("RIGHT") -- two steps with other things between them: Undo takes back the steps, and only those
	db.x, db.focusZone = -123, "Westfall"
	Key("RIGHT")
	local steps = client.Get("barHeight")
	W.Undo()
	check("H8e what happened between two steps stays", steps == 4 and client.Get("barHeight") == 2 and db.x == -123 and db.focusZone == "Westfall")
	db.focusZone = client.defaults.focusZone
	W.On(row.frame)
	Key("RIGHT")
	Key("LEFT")
	check("H8f back where it began there is nothing to undo", client.Get("barHeight") == 2 and not W.CanUndo())
	-- The mouse goes to another setting, or a fight starts, with the arrow still down.
	local other = W.Row("barStyle")
	hand.keys.RIGHT = true
	W.Run(keys, "OnKeyDown", "RIGHT")
	W.On(other.frame)
	W.Settle(0.8)
	check("H8g a held arrow is the one setting's it began on", client.Get("barStyle") == "smooth" and client.Get("barHeight") == 3, client.Get("barHeight"))
	hand.keys.RIGHT = nil
	W.On(row.frame)
	hand.keys.LEFT = true
	W.Run(keys, "OnKeyDown", "LEFT")
	W.Run(keys, "OnEvent", "PLAYER_REGEN_DISABLED")
	local fighting = keys.keyboard
	W.Settle(0.8)
	hand.keys.LEFT = nil
	W.Run(keys, "OnEvent", "PLAYER_REGEN_ENABLED")
	check("H8h it stops as a fight starts, and the keyboard is the game's until it ends", client.Get("barHeight") == 2 and fighting == false and keys.keyboard == true,
		client.Get("barHeight"))
	hand.keys.SHIFT = true
	check("H8i with Shift, Ctrl or Alt it is the game's", Key("RIGHT") == true and client.Get("barHeight") == 2)
	hand.keys.SHIFT = nil
	W.Off()
	check("H8j and once the mouse has left", keys.keyboard == false)
	W.On(other.frame)
	Key("RIGHT")
	local pieces = client.Get("barStyle")
	Key("RIGHT")
	check("H8k a switch goes on with the right one, and stays on", pieces == "segmented" and client.Get("barStyle") == "segmented")
	W.Page("title")
	W.On(W.Choice("titleStyle", "line"))
	Key("RIGHT")
	Key("LEFT")
	Key("DOWN")
	local index
	for at, option in ipairs(O.Options(O.SETTINGS.titleStyle)) do
		index = option[1] == O.Get(O.SETTINGS.titleStyle) and at or index
	end
	check("H8l among pictures the arrows go where they point", index == 4, index)
	W.Page("sorting")
	W.On(W.Row("questSort").frame)
	Key("RIGHT")
	Key("RIGHT")
	Key("RIGHT")
	check("H8m and through the words of a line, to the last one", db.questSort == "hard", db.questSort)
	W.Off()
	env.InputUtil, env.GamepadMode = { IsGamepadUIEnabled = function() return true end }, { FrameControlsManager = {} }
	W.On(W.Row("questSort").frame)
	check("H8n with the gamepad interface the keyboard isn't listened to", keys.keyboard == false)
	W.Off()
	W.Settle(1)
	check("H9 nothing runs once all is still", not O.Motion.Busy())
end

------------------------------------------------------------------------------------------------------------------------
-- A border (FrameBorder.lua): `backdrop.drawn` is written anew each time its line is drawn, which takes the mark off
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local client = W.client
	local backdrop = client.Frame.NewBackdrop(W.env.CreateFrame("Frame"))
	local function New(values, size)
		client.SetAll(values)
		backdrop:Read(1)
		backdrop:Layout(0, 0, size or 200, 300)
		local new = not (backdrop.drawn and backdrop.drawn.mark)
		if backdrop.drawn then
			backdrop.drawn.mark = true
		end
		return new
	end
	New({ border = true, borderFinish = "polished", borderWeight = 1.5, cornerSize = 6 })
	local others = New({ background = "charcoal", opacity = 0.3 })
	local own = New({ borderFinish = "dark" }) and New({ borderWeight = 3 }) and New({ cornerSize = 0 }) and New({}, 220)
	check("H10 the metal line is drawn again when it changes, and only then", not others and own)
	check("H10b as with another metal, and after none", New({ borderFinish = "silver" }) and New({ border = false }) and backdrop.drawn == nil
		and New({ border = true }) and backdrop.drawn ~= nil)
end

------------------------------------------------------------------------------------------------------------------------
-- What the review of 25 Dec 2026 found
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client, env = W.O, W.client, W.env
	W.Show()
	local MODULES = { "original", "framed", "adventurer", "thunder", "darnassus" }

	-- Only what is in view is made.
	W.Click(O.items.title.button)
	W.Module("darnassus")
	local page = W.Page("icons")
	local hidden, waits = 0, 0
	for _, item in ipairs(page.items) do
		hidden, waits = hidden + ((item.there and not item.frame) and 1 or 0), waits + (item.there and 0 or 1)
	end
	check("Z1 a page never counts a line as made that isn't", hidden == 0, hidden)

	-- Reset with nothing to reset.
	W.Module("framed")
	while W.CanUndo() do
		W.Undo()
	end
	check("Z2 with nothing changed in the module there is nothing to reset", not O.reset:IsEnabled() and not W.CanUndo())

	-- A module's sizes are its own.
	W.Module("framed")
	W.Page("text")
	W.Step("fontSize", 1)
	local size = client.Get("fontSize")
	W.Module("thunder")
	local other = client.Get("fontSize")
	W.Module("framed")
	check("Z3 each module remembers its text size", size ~= other and client.Get("fontSize") == size and O.reset:IsEnabled(), size .. " " .. other .. " " .. client.Get("fontSize") .. tostring(O.reset:IsEnabled()))

	-- Another module is no step of Undo's: that takes back what was changed.
	W.Module("adventurer")
	local none = not W.CanUndo()
	W.Module("framed")
	W.Undo()
	check("Z4 a module that is clicked isn't a change to undo", none and client.ThemeKey() == "framed" and client.Get("fontSize") ~= size, client.ThemeKey())

	-- From the tracker's own settings, pressing the module in use goes back to it; sliding off it stays.
	W.Tracker()
	local before = O.page
	W.Down(O.shelf.tabs.framed)
	W.Settle(0.1)
	W.Off()
	W.Settle(0.1)
	W.Up()
	W.Settle()
	check("Z5 a press on a tab that is slid off changes nothing", O.page == before and client.ThemeKey() == "framed", tostring(O.page))

	-- Colours to pick from: they fill the line, and the module's own is there once, whatever that is.
	W.Module("adventurer")
	W.Page("bars")
	W.Open("colorBar")
	local bad, owns = {}, {}
	local all = #W.Row("colorBar").body.squares
	for _, own in ipairs({ "1f9eff", "ffd100", "123456", "1f9eff" }) do
		local real = client.Own
		client.Own = function(key)
			return key == "colorBar" and own or real(key)
		end
		O.Refresh()
		W.Settle()
		local squares, seen = W.Row("colorBar").body.squares, {}
		owns[#owns + 1] = #squares
		for index, square in ipairs(squares) do
			local hex = square.choice == "own" and own or square.choice
			bad[#bad + 1] = (seen[hex] or not square:IsShown() or index > 1 and square.x <= squares[index - 1].x + squares[index - 1].width) and own .. " " .. hex or nil
			seen[hex] = true
		end
		bad[#bad + 1] = math.abs(squares[#squares].x + squares[#squares].width - 656) > 0.01 and own .. " doesn't fill the line" or nil
		client.Own = real
	end
	O.Refresh()
	W.Settle()
	check("S30 the module's own colour is there once, and they fill the line", #bad == 0 and owns[1] == owns[4] and owns[3] == owns[1] + 1 and all == #W.Row("colorBar").body.squares,
		table.concat(bad, ", ") .. " / " .. table.concat(owns, " "))

	-- The preview: taller than usual it goes up a little, and where it still has no room its foot fades.
	local function Stands()
		local sample = O.sample
		local up = sample.frame.points.TOPLEFT[3] or 0
		return up, sample.start + sample.tall + 6 - up <= sample.room - 3 -- 6 is the usual Border padding
	end
	local up, fits = Stands()
	local usual = up == 0 and fits
	local rises, last = true, 0
	for gap = 4, 14 do
		client.SetAll({ zoneGap = 20, questGap = gap })
		O.Refresh()
		W.Settle()
		local now, whole = Stands()
		rises = rises and now >= last and (now == 8 or whole)
		last = now
	end
	local _, whole = Stands()
	check("S31 a taller tracker stands in the middle, as far as there is room", usual and rises and last == 8 and not whole, last .. " " .. tostring(rises) .. " " .. tostring(whole) .. " " .. tostring(usual))

	-- What isn't saved is marked on every page that has it.
	check("S32 the blue dot is on each page that has the setting", O.items.zones.dot:IsShown() and O.items.spacing.dot:IsShown() and O.items.text.dot:IsShown()
		and not O.items.title.dot:IsShown() and not O.items.border.dot:IsShown())
	W.Click(O.bar.discard)

	-- The window's own words come in four sizes (those of the tracker, in its pictures, have a shadow, but for some numbers), and the
	-- name of every setting is as far down its line as any other's, so all cards begin the same.
	local sizes, starts = {}, {}
	local function Look()
		for _, info in ipairs(O.PAGES) do
			W.Page(info.id)
			W.Settle()
			for id, row in pairs(O.Showing().rows) do
				local at = row.label and not row.stacked and row.label.points.TOPLEFT
				starts[at and math.floor(at[#at] * 10 + 0.5) or false] = id
			end
			for _, text in ipairs(W.made) do
				if text.kind == "FontString" and (text.text or ""):find("%a") and text.shadow and text.shadow[4] == 0 and text:IsVisible() then
					sizes[text.font[2]] = text.text
				end
			end
		end
	end
	Look()
	W.Module("adventurer")
	Look()
	starts[false] = nil
	local odd = {}
	for size, words in pairs(sizes) do
		odd[#odd + 1] = size ~= 20 and size ~= 16.5 and size ~= 14.5 and size ~= 13 and size .. " " .. words or nil
	end
	check("S33 the window's own words have four sizes", #odd == 0 and sizes[20] and sizes[16.5] and sizes[14.5] and sizes[13], table.concat(odd, ", "))
	check("S33b every setting's name is as far down its line", next(starts) and next(starts, (next(starts))) == nil,
		tostring((next(starts))) .. " " .. tostring((next(starts, (next(starts))))))

	-- The line round the panel goes round the open tab, and is closed under all the others.
	local wrong = {}
	local function Opens(key)
		W.Settle()
		local rim, open = O.shelf.rim, (O.shelf.tabs[key] or O.shelf.tracker).index
		for index, closed in ipairs(rim.closed) do
			local neck = rim.necks[index] and rim.necks[index].x or 0
			if neck ~= (index == open and 1 or 0) or closed.x ~= 1 - neck then
				wrong[#wrong + 1] = key .. " at " .. index
			end
		end
	end
	for _, key in ipairs(MODULES) do
		W.Module(key)
		Opens(key)
	end
	W.Tracker()
	Opens("tracker")
	check("Z6 the line round the panel opens under the open tab, and nowhere else", #wrong == 0, table.concat(wrong, ", "))

	-- Quickly one after the other: the last one counts, and it comes to rest.
	for _, key in ipairs({ "original", "darnassus", "framed", "adventurer", "thunder" }) do
		W.Down(O.shelf.tabs[key])
		W.Settle(0.03)
		W.Up()
		W.Settle(0.03)
	end
	W.Settle(1.5)
	check("Z7 modules clicked quickly: the last one stands, and all is still", client.ThemeKey() == "thunder" and not O.Motion.Busy(), client.ThemeKey())

	-- Closed in the middle of a change it opens as it is, with nothing left to move.
	W.Down(O.shelf.tabs.original)
	W.Up()
	W.Settle(0.03)
	O.Toggle()
	W.Settle(0.3) -- a wait or two still runs out
	local still = not O.Motion.Busy()
	O.Toggle()
	W.Settle(0.5)
	still = still and O.close:IsVisible()
	check("Z8 closed on the way, everything has arrived", still and client.ThemeKey() == "original" and O.name:GetText() == "Tracker settings", tostring(still) .. client.ThemeKey() .. O.name:GetText())

	-- A press on a module's tab while something is searched for, slid off: as if nothing had happened.
	W.Page("colours")
	O.box.edit:SetText("colour")
	W.Settle(0.3)
	W.Down(O.shelf.tabs.framed)
	W.Off()
	W.Settle(0.1)
	W.Up()
	W.Settle()
	local _, shows = O.Showing()
	check("Z9 slid off a tab while searching: what was found is there again", shows == "found" and O.Typed() == "colour" and client.ThemeKey() == "original", shows)
	O.box.edit:SetText("")
	W.Settle()

	-- Another scale: the window's tracker starts at the same place on the screen, at once.
	local sample, before_scale = O.sample, O.sample.start * O.sample.scale
	local down = sample.lines[1].y - sample.start
	client.db.scale = 1.3
	client.Apply(true)
	O.Refresh()
	check("Z10 the window's tracker keeps its place at another scale", sample.scale == 1.3 and math.abs(sample.start * 1.3 - before_scale) < 1e-6
		and math.abs(sample.lines[1].y - sample.start - down) < 0.01, sample.start * 1.3 .. " " .. before_scale .. " " .. tostring(sample.lines[1].y))
	client.db.scale = 1
	client.Apply(true)
	O.Refresh()

	-- The game uses its menus again: the one a line opened can be another line's by now.
	local pool, opened = { shown = false, IsShown = function(self) return self.shown end, GetOwnerRegion = function(self) return self.owner end }, nil
	function pool:Close() self.shown = false end
	client.Frame.OpenMenu = function(owner)
		pool.owner, pool.shown, opened = owner, true, (opened or 0) + 1
		return pool
	end
	W.Page("sorting")
	local one, other = W.Row("questSort").list, W.Row("completeOrder").list
	W.Click(one)
	W.Click(one)
	check("Z11 a second click closes a list", not pool.shown and opened == 1)
	W.Click(other)
	check("Z11b with another's open, a click opens its own", pool.shown and not one:HandlesGlobalMouseEvent("LeftButton", "GLOBAL_MOUSE_DOWN")
		and other:HandlesGlobalMouseEvent("LeftButton", "GLOBAL_MOUSE_DOWN"))
	W.Click(one)
	check("Z11c which it does", opened == 3 and pool.owner == one and pool.shown, opened)
	W.Close("discard")
	check("Z11d and it goes with the window", not pool.shown)
end
