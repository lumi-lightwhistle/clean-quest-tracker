-- The settings window: its list of pages and settings (OptionsPages.lua), search (OptionsSearch.lua), which page and line are open, the
-- tracker in the middle, Undo and Changed settings (Options.lua, OptionsChanges.lua, OptionsRows.lua), and what the hand does on it: a
-- press, a drag, the wheel and the arrow keys (OptionsDraw.lua, OptionsMotion.lua). That each setting does what it should is in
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
	return type(entry) == "table" and entry[1] or type(entry) == "string" and entry or nil
end
do
	local on, wrong, longs = {}, {}, {}
	for _, page in ipairs(O.PAGES) do
		for _, entry in ipairs(page.rows or {}) do
			local id = IdOf(entry)
			if id then
				on[id] = (on[id] or 0) + 1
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
		if not spec.line and id ~= "theme" then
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
		if type(spec.needs) == "string" and not O.SETTINGS[spec.needs] or spec.with and not O.SETTINGS[spec.with] then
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
			local line = O.Line(spec)
			if words > 4 or spec.name:find("[%.,:?]") or (" " .. spec.name:lower() .. " "):find(" you") then
				wrong[#wrong + 1] = spec.name
			end
			if id ~= "theme" and (#line < 12 or #line > 58 or line:find("%.$") or line:lower() == spec.name:lower()) then
				wrong[#wrong + 1] = id .. ": " .. line
			end
		end
	end
	Q.SetTheme("original")
	check("S1c a name is a term of a few words, and one short line under it explains it", #wrong == 0, table.concat(wrong, " / "))

	-- What is saved and has no setting: where the tracker is, what is folded, and what older versions had. Anything else would be one that
	-- the player can't change.
	local others = { point = true, x = true, y = true, locked = true, minimized = true, focusZone = true, focusQuest = true, preset = true,
		searchStyle = true }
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
		local found = false
		for _, entry in ipairs(O.PAGE[part.page].rows) do
			found = found or IdOf(entry) == key
		end
		wrong[#wrong + 1] = not found and key .. " isn't on " .. part.page or nil
	end
	check("S1c a part of the tracker leads to a page with its line on it", #wrong == 0, table.concat(wrong, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- What is found
------------------------------------------------------------------------------------------------------------------------
-- The settings found for a text, "page: name, name; page: name".
local function Find(text)
	local groups, count = {}, 0
	for _, group in ipairs(O.FindSettings(text)) do
		local names = {}
		for _, spec in ipairs(group) do
			names[#names + 1] = O.NameOn(spec.id, group.page)
			count = count + 1
		end
		groups[#groups + 1] = group.page.name .. ": " .. table.concat(names, ", ")
	end
	return table.concat(groups, "; "), count
end
local function First(text)
	local groups = O.FindSettings(text)
	return groups[1] and groups[1][1].id, groups[1] and groups[1].page.id
end
do
	Q.SetTheme("thunder")
	local lost = {}
	for id, spec in pairs(O.SETTINGS) do
		if not spec.shown or spec.shown() then
			lost[#lost + 1] = First(spec.long) ~= id and spec.long .. " gives " .. tostring(First(spec.long)) or nil
		end
	end
	check("S2 a setting is the first result for its own name", #lost == 0, table.concat(lost, ", "))
	Q.SetTheme("original")

	local bigger, three = Find("bigger letters")
	check("S2b what the player wants, in their words", bigger == "Zone headings: Heading size; Size & position: Scale, Text size" and three == 3, bigger)
	local wrong = {}
	for text, id in pairs({ opacity = "opacity", outline = "textEdge", dungeon = "levels", ["hide finished"] = "foldComplete", ["ZONE size"] = "zoneSize",
		["size zone"] = "zoneSize", silver = "borderFinish", ["quest icons"] = "showFocusIcons", lock = "place", glyph = "poiStyle",
		["layout preset"] = "preset", ["how dark"] = "opacity", ["fold the rest"] = "superFocus", roomy = "preset", reset = "reset", xyzzy = false, ["  "] = false, ["%(|"] = false }) do
		if (First(text) or false) ~= id then
			wrong[#wrong + 1] = text .. " gives " .. tostring(First(text))
		end
	end
	check("S2c by its other words, its choices and in any order and case; nonsense finds nothing", #wrong == 0, table.concat(wrong, ", "))
	wrong = {}
	for _, id in ipairs({ "bars", "party", "border", "zones" }) do
		local name = O.PAGE[id].name
		wrong[#wrong + 1] = select(2, First(name)) ~= id and name .. " gives " .. tostring(select(2, First(name))) or nil
	end
	check("S2i a page by its name", #wrong == 0, table.concat(wrong, ", "))
	wrong = {}
	for text, id in pairs({ opactiy = "opacity", boarder = "borderFinish", anmations = "animSpeed" }) do
		wrong[#wrong + 1] = First(text) ~= id and text .. " gives " .. tostring(First(text)) or nil
	end
	check("S2d with a slip or two in the typing", #wrong == 0, table.concat(wrong, ", "))
	local american, british = select(2, Find("color")), select(2, Find("colour"))
	check("S2e every colour by either spelling", american == 10 and british == 10, american .. " " .. british)
	local without = Find("background effect")
	Q.SetTheme("adventurer")
	local with = Find("background effect")
	Q.SetTheme("original")
	check("S2f what comes with a theme is found while one is on", not without:find("Background effect", 1, true) and with:find("Background effect", 1, true) ~= nil,
		without .. " / " .. with)
	local twice, seen = {}, {}
	for _, group in ipairs(O.FindSettings("colour")) do
		for _, spec in ipairs(group) do
			twice[#twice + 1] = seen[spec.id] and spec.id or nil
			seen[spec.id] = true
		end
	end
	check("S2g one that is on two pages is found once", #twice == 0, table.concat(twice, " "))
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
	check("S3 the window opens at Theme, and builds only that", Shown() == "theme" and table.concat(built, " ") == "theme", table.concat(built, " "))
	W.Page("border")
	check("S3b a page from the list opens its first line", Shown() == "border" and O.open == "borderFinish" and W.Button("Bronze") ~= nil)
	W.Page("general")
	W.Page("border")
	check("S3c each is built once, when it is first wanted", table.concat(built, " ") == "theme border general", table.concat(built, " "))
	W.Open("borderFinish") -- it is open
	W.Click(W.Row("borderFinish").frame)
	check("S3d a second click on a line closes it", O.open == nil and not W.Row("borderFinish").body.frame:IsVisible())
	W.Click(W.Row("borderFinish").frame)
	check("S3e and one more opens it", O.open == "borderFinish" and W.Row("borderFinish").body.frame:IsVisible())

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

	-- Colours is where a colour is, and the part of the tracker it is on too.
	W.Page("zones")
	check("S4 a colour is on the page of its part too, by its name there", W.Button("Heading colour") ~= nil)
	O.GoTo("zoneSize")
	W.Settle()
	check("S4b going to a setting opens its page and lights its line", Shown() == "zones" and W.Row("zoneSize").hot.x > 0.9)
	O.GoTo("colorZone")
	W.Settle()
	check("S4c or opens it", Shown() == "zones" and O.open == "colorZone", tostring(Shown()))

	-- All of the lines, on every page.
	local lost = {}
	for _, page in ipairs(O.PAGES) do
		for _, entry in ipairs(page.rows or {}) do
			local id = IdOf(entry)
			if id and id ~= "theme" and not O.SETTINGS[id].theme and not O.SETTINGS[id].shown then
				O.GoTo(id, page.id)
				W.Settle(0.3)
				lost[#lost + 1] = not (Shown() == page.id and W.Row(id).frame:IsVisible()) and page.id .. " " .. id or nil
			end
		end
	end
	check("S4d every line can be gone to, on each of its pages", #lost == 0, table.concat(lost, ", "))

	-- Rolling: more is found than fits.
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
	W.Click(W.Row("colorTitle").frame)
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
	check("S6 the cross closes the window, and then it draws nothing", not W.Button("Done") and times == 0, times)
	db.fontSize = 17
	O.Toggle()
	W.Settle()
	W.Page("quests")
	check("S6b opened again, it shows the settings as they are by then", W.Row("fontSize").value.text == "17", W.Row("fontSize").value.text)
	W.Page("theme")
	W.Settle(1)
	check("S6c nothing runs once all is still", not O.Motion.Busy())
	local names = {}
	for _, name in ipairs(W.env.UISpecialFrames) do
		names[#names + 1] = name
	end
	check("S6d Esc closes it", table.concat(names, " ") == "CleanQuestTrackerOptions")
	W.On(W.Button("Done"))
	W.Settle(0.3)
	local hint = W.Hint()
	W.Click(W.Button("Done"))
	check("S6e Done says that all is saved already, and closes it", hint == "Changes are saved as you make them" and not W.Button("Done"), hint)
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
	check("S7 typing shows what is found, under the names of the pages", Shown() == "found" and W.Text('"bigger letters"') and W.Text("3 settings")
		and W.Text("Size & position") and W.Text("Scale") and true or false)
	W.Click(W.Row("scale").more)
	check("S7b and it can be changed on the spot", db.scale == 1.01 and W.Last() == "Tracker scale, 101%", W.Last())
	Type("zzz")
	check("S7c nothing found says so", W.Text("No settings found") ~= nil)
	Type("silver")
	check("S7d one is one", W.Text("1 setting") ~= nil)
	W.Click(W.Row("borderFinish").frame)
	W.Click(W.Choice("borderFinish", "silver"))
	check("S7e pictures open there too", W.client.Get("borderFinish") == "silver" and W.client.Get("border") == true)
	W.Click(O.box.clear)
	check("S7f the cross in the box empties it, and what was open before is again", edit.text == "" and Shown() == "icons" and O.open == "poiStyle",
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
	W.Click(O.close)
	O.Toggle()
	W.Settle()
	check("S7i and so does closing the window", edit.text == "" and Shown() == "general", tostring(Shown()))
end

------------------------------------------------------------------------------------------------------------------------
-- The tracker in the middle, and the line under it
------------------------------------------------------------------------------------------------------------------------
local IDLE = "Click a part of the preview to open its settings"
do
	local W = Window({ schema = Q.SCHEMA, theme = "thunder", showUntracked = true })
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
			local line = spot.edges and spot.edges[1]
			local around = line and (line.tint or line.solid or line.color or {})[4] or 0
			if around > 0 == (spot.key == "effect") then -- what moves has no line round it: it goes its own way
				wrong[#wrong + 1] = spot.key .. " line " .. around
			end
			W.Click(spot)
			local _, page = O.Showing()
			if hint ~= part.name .. (part.colour and ": click to change the colour" or ": click to open settings") or page ~= part.page or O.open ~= spot.key then
				wrong[#wrong + 1] = ("%s: %q, %s %s"):format(spot.key, hint, page, tostring(O.open))
			end
		end
	end
	local missing = {}
	for key in pairs(O.PARTS) do
		missing[#missing + 1] = not seen[key] and key or nil
	end
	local leads = {}
	for key, page in pairs({ background = "background", effect = "background", borderFinish = "border", titlePicture = "top", colorHead = "top",
		colorZone = "zones", colorTitle = "quests", poiStyle = "icons", colorBar = "bars", colorBadge = "party" }) do
		leads[#leads + 1] = O.PARTS[key].page ~= page and key or nil
	end
	check("S8a a part with a page of its own leads there", #leads == 0, table.concat(leads, " "))
	check("S8 every part of the tracker says what a click is for, and opens it", #wrong == 0 and #missing == 0,
		table.concat(wrong, "; ") .. " / " .. table.concat(missing, " "))
	W.Off()
	W.Settle(0.5)
	check("S8b with the mouse on nothing it says that they can be clicked", W.Hint() == IDLE, W.Hint())

	-- What a line is for, and what its pieces say.
	W.Page("bars")
	local row = W.Row("barHeight")
	W.On(row.frame)
	W.Settle(0.3)
	local line = W.Hint()
	W.On(row.edit.parent)
	W.Settle(0.3)
	check("S8c a line says under its name what it does, not under the tracker again, and the number that it can be typed",
		row.under.text == "Height of each progress bar" and line == IDLE and W.Hint() == "Click to enter a value", line .. " / " .. W.Hint())
	W.On(W.Row("barStyle").frame)
	W.Settle(0.3)
	check("S8e the few that need more say it under the tracker", W.Hint() == O.SETTINGS.barStyle.more, W.Hint())
	W.Page("background")
	W.On(W.Choice("background", "none"))
	W.Settle(0.3)
	check("S8d a picture says its name", W.Hint() == "None", W.Hint())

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
	W.Page("theme")
	looks = {}
	W.On(W.Choice("theme", "adventurer"))
	W.Settle(0.3)
	check("S9c a theme is tried whole", looks[#looks].theme == "adventurer" and client.ThemeKey() == "thunder")
	W.On(W.Choice("theme", "darnassus"))
	W.Settle(0.2)
	W.O.close.scripts.OnMouseDown(W.O.close, "LeftButton")
	W.hand.down = false
	W.O.close.scripts.OnClick(W.O.close, "LeftButton")
	looks = {}
	W.Settle(0.5)
	check("S9d the mouse leaving a choice after the window closed draws nothing", #looks == 0, #looks)
	O.Toggle()
	W.Settle()

	-- The real tracker: unlocked, off, and in a fight.
	W.Page("place")
	W.Off()
	local place = W.Row("place")
	W.Click(place.buttons[1])
	W.Off()
	W.Settle(0.5)
	local free = db.locked == false and W.Text("Drag it on your screen, then lock it") and W.Hint()
	W.Click(place.buttons[2])
	W.Off()
	W.Settle(0.5)
	check("S10 Unlock lets go of the real tracker, and says how to move it", free == "This is a preview. Drag your tracker by its title bar, or "
		.. "resize it by a corner" and db.locked and W.Hint() == IDLE and place.buttons[1]:IsVisible(), tostring(free))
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
	W.Click(W.Row("scale").more)
	check("S10e Scale makes the one in the window larger too", O.sample.frame.scaled == 1.01, O.sample.frame.scaled)
	W.Undo()
	W.Page("general")
	W.Click(W.Row("enabled").pill)
	W.Off()
	W.Settle(0.5)
	local off = W.Hint()
	W.Undo()
	check("S10b with the tracker off it says where to turn it on", off == "The tracker is disabled. Enable it on the General page", off)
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
		and without == IDLE and W.Hint() == IDLE, fight .. " / " .. without)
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
	for name, words in pairs({ DrawLines = "lines ", DrawLayer = "panel " }) do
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
	W.Page("background")
	W.Off()
	W.Settle()
	parts = Drawn(W.On, W.Choice("background", "embers"))
	check("S9f a background without the lines on it", parts == "panel ", parts)
	W.Page("quests")
	W.Off()
	W.Settle()
	parts = Drawn(W.Click, W.Row("fontSize").more)
	check("S9g a size of the text without the background", parts == "lines ", parts)

	-- Its lines are spaced as the tracker spaces them: a theme's headings are bands, with more room round the quests.
	local wrong = {}
	for _, theme in ipairs(Q.THEMES) do
		client.SetTheme(theme.key)
		O.Refresh()
		W.Settle()
		local gaps, rows, lines = client.Frame.ThemeSpacing(), sample.rows, sample.lines
		local first, last, above = lines[2], lines[#lines], lines[#lines - 1]
		local height = first.text:GetStringHeight()
		local tall = theme.key == "original" and height + 7 or math.max(height, gaps.band)
		local quest = theme.key == "original" and tall + client.db.questGap or tall - (tall - height) / 2 + gaps.zone
		-- A closed zone under an open one's quests leaves the line there its room.
		local foot = rows[#lines - 1] + above.text:GetStringHeight() + (above.bar and sample.sizes.barGap + sample.sizes.bar or 0)
		wrong[#wrong + 1] = not (first.tall == tall and last.tall == tall and rows[3] - rows[2] == quest
			and (theme.key == "original" or rows[#lines] + last.top - foot >= gaps.after)) and theme.key or nil
	end
	check("S9h that tracker has the real one's heights, with a theme and without", #wrong == 0, table.concat(wrong, " "))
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
		for key, value in pairs(settings) do
			db[key] = value
		end
		client.SetAll(looks)
		O.Refresh()
		local out = {}
		for id, spec in pairs(O.SETTINGS) do
			if not (spec.theme and theme == "original") and not (spec.shown and not spec.shown()) then
				out[id] = O.Why(spec)
			end
		end
		for key in pairs(settings) do
			db[key] = client.defaults[key]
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
	local ICONS, BARS = "Requires Show quest icons (Quest icons page)", "Requires Show progress bars (Progress bars page)"
	local ZONES, MOVES = "Requires Group quests by zone (Zone headings page)", "Requires animations (General page)"
	local PARTY = "Requires Show party badge (Party badge page)"
	W.Page("theme")
	check("S11 with a picture and a border nothing waits but for the untracked ones", Is(Why("original", { }, { backdrop = true, background = "embers",
		border = true }), { colorUntracked = "Requires Show untracked quests (Quest list page)", untrackedMarker = "Requires Show untracked quests (Quest list page)" }))
	check("S11b no border and no picture", Is(Why("original", { showUntracked = true }, { backdrop = false, border = false }), {
		borderWeight = "Requires a border", cornerSize = "Requires a border or a background", padding = "Requires a border or a background" }))
	check("S11c a theme with all of it off", Is(Why("adventurer", { showUntracked = true, showFocusIcons = false, bars = false, grouping = false,
		party = false, animSpeed = "off" }, { textEdge = "outline" }), { poiStyle = ICONS, poiSize = ICONS, focusEffect = ICONS, colorBar = BARS,
		barHeight = BARS, barStyle = BARS, barGap = BARS, colorZone = ZONES, colorCount = ZONES, zoneSize = ZONES, zoneLanguage = ZONES, zoneGap = ZONES,
		searchZones = ZONES, currentFirst = ZONES, headMap = ZONES, questMap = ZONES, boldZones = ZONES, effect = MOVES, colorBadge = PARTY,
		partyShare = PARTY, partyStyle = PARTY, badgeStyle = PARTY }))
	check("S11d bold letters with an outline", Why("adventurer", {}, {}).boldZones
		== "Not available with the Outline text shadow (Quest text page)")

	-- One that waits can't be changed, says why, and can still be put back.
	client.SetTheme("original")
	W.Page("bars")
	W.Click(W.Row("barHeight").more)
	W.Click(W.Row("bars").pill)
	local row = W.Row("barHeight")
	local was = db.barHeight
	W.On(row.frame)
	W.Settle(0.3)
	local why, covers = row.under.text, 0
	for _, frame in ipairs(W.made) do
		covers = covers + (frame.kind == "Button" and frame.parent == row.frame and frame ~= row.back and frame:IsVisible()
			and frame:GetFrameLevel() > row.slider:GetFrameLevel() and 1 or 0)
	end
	check("S12 a line that waits is covered and dimmed, and says why", why == "Requires Show progress bars" and covers == 1
		and row.control:GetAlpha() < 0.5 and row.under:GetAlpha() == 1, why .. " " .. covers)
	W.Click(row.back)
	check("S12b what was changed there can still be reset", was == 4 and db.barHeight == 3 and row.back:GetFrameLevel() > row.slider:GetFrameLevel())

	-- A line that is open when its switch goes off stays open under the hand, dimmed and covered.
	W.Page("icons")
	W.Open("poiStyle")
	local body, height = W.Row("poiStyle").body, nil
	height = body.frame.tall
	W.Click(W.Row("showFocusIcons").pill)
	check("S12c an open line stays open when its switch goes off, dimmed and covered", db.showFocusIcons == false and O.open == "poiStyle"
		and body.frame:IsVisible() and body.frame.tall == height and body.frame:GetAlpha() < 0.5 and body.cover:IsVisible(), tostring(body.frame:GetAlpha()))
	W.Click(W.Row("showFocusIcons").pill)
	check("S12d and is as before when it is on again", body.frame:GetAlpha() == 1 and not body.cover:IsVisible())
	W.Click(W.Row("poiStyle").frame)
	W.Click(W.Row("showFocusIcons").pill)
	W.Click(W.Row("poiStyle").frame)
	check("S12e a closed one doesn't open while it waits", O.open == nil)
end

------------------------------------------------------------------------------------------------------------------------
-- Undo, and Changed settings
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	local O, client, db = W.O, W.client, W.client.db
	W.Show()
	local function Beside() -- what is said beside Undo
		return W.Last() or W.Text("Back to how it was when you opened this window") and "as it was" or "nothing"
	end
	local function All() -- what the button at the bottom says
		for _, frame in ipairs(W.made) do
			if frame.kind == "FontString" and frame.text:find("^Changed settings %(") and frame:IsVisible() then
				return frame
			end
		end
	end
	check("S13 at first there is nothing to undo, and no changes to show", not W.CanUndo() and Beside() == "nothing" and not All())
	W.Page("border")
	W.Click(W.Choice("borderFinish", "silver"))
	local silver = Beside()
	W.Page("bars")
	W.Click(W.Row("bars").pill)
	local bars = Beside()
	W.Undo()
	local back = Beside()
	W.Undo()
	check("S13b the last change is said in words, and all of them can be taken back one by one", silver == "Border style, Silver"
		and bars == "Show progress bars, off" and back == silver and Beside() == "as it was" and not W.CanUndo() and not All(),
		table.concat({ silver, bars, back, Beside() }, " / "))
	W.Click(W.Row("bars").pill)
	W.Click(O.close)
	O.Toggle()
	W.Settle()
	local older = W.Button("Undo older") ~= nil and Beside()
	W.Click(W.Row("barHeight").frame)
	W.Undo()
	check("S13c changes from before the window was opened can be taken back too, and are called older", older == "nothing" and db.bars == true
		and not W.CanUndo(), tostring(older))

	-- The list.
	client.SetTheme("darnassus")
	O.Refresh()
	W.Page("border")
	W.Click(W.Choice("borderFinish", "silver"))
	W.Click(W.Row("borderWeight").less)
	W.Page("place")
	W.Click(W.Row("scale").more)
	W.Page("which")
	W.Click(W.Row("questSort").signs[2])
	W.Page("top")
	W.Click(W.Choice("titlePicture", "none"))
	local all = All()
	local words = all and all.text
	W.Click(all and all.parent)
	local page, shown = O.Showing()
	local names = {}
	for _, item in ipairs(page.items) do
		names[#names + 1] = item.spec and item.frame:IsVisible() and item.spec.id or item.heading and "*" or nil
	end
	check("S14 what was changed is listed, this theme's before what is the same with all of them", words == "Changed settings (5)" and shown == "changes"
		and table.concat(names, " ") == "* borderFinish borderWeight titlePicture * scale questSort" and W.Text("Per-theme settings: Darnassus")
		and W.Text("Shared by all themes") and W.Text("The blue arrow resets a single setting") and true or false, tostring(words) .. ": "
		.. table.concat(names, " "))
	W.Click(page.changes[O.SETTINGS.borderWeight].back)
	check("S14b its arrow resets only that one", not O.IsChanged(O.SETTINGS.borderWeight) and O.IsChanged(O.SETTINGS.borderFinish)
		and W.Last() == "Border thickness, reset" and All().text == "Changed settings (4)" and page.mine.button.label.text == "Reset these 2 settings")
	W.Click(page.mine.button)
	check("S14c the button under a theme's resets those, and leaves the others", #(O.Changes()) == 0 and db.scale == 1.01 and db.questSort == "easy"
		and W.Last() == "Darnassus, reset" and W.Text("Per-theme settings: Darnassus") == nil)
	W.Undo()
	check("S14d in one change", client.Get("borderFinish") == "silver" and client.Get("titlePicture") == "none"
		and W.Text("Per-theme settings: Darnassus") ~= nil)
	W.Click(page.all.button)
	W.Click(page.mine.button)
	check("S14e with none left it says so", W.Text("Every setting is at its default") ~= nil and not All())
	W.Undo()
	W.Click(page.changes[O.SETTINGS.titlePicture].frame)
	check("S14f a click on one opens where it is changed", select(2, O.Showing()) == "top" and O.open == "titlePicture")
	-- Another theme has changes of its own.
	client.SetTheme("thunder")
	O.Refresh()
	check("S14g those of one theme aren't another's", #(O.Changes()) == 0, #(O.Changes()))
	client.SetTheme("original")
	client.db.themes = {}
	O.Refresh()

	-- What counts as changed: Comfortable and Compact are measured from the nearer of the two, and zone names from the text's size.
	local function Mine()
		local _, list = O.Changes()
		local ids = {}
		for index, spec in ipairs(list) do
			ids[index] = spec.id
		end
		return table.concat(ids, " ")
	end
	client.ResetSettings()
	O.Refresh()
	W.Page("place")
	W.Click(W.Row("preset").signs[2])
	local tight = Mine()
	for _ = 1, 3 do
		W.Click(W.Row("fontSize").more)
	end
	local larger = Mine()
	W.Page("which")
	W.Page("place")
	W.Click(W.Row("preset").back)
	check("S15 Compact is one change, and a larger text on it another; resetting Compact leaves that", tight == "preset" and larger == "preset fontSize"
		and Mine() == "fontSize", tight .. " / " .. larger .. " / " .. Mine())

	db.fontSize, db.zoneSize = 13, 17
	O.Refresh()
	W.Click(W.Row("fontSize").more)
	local both = db.fontSize .. " " .. db.zoneSize
	W.Undo()
	check("S15b Text size takes the zone headings along, by as much as they are larger", both == "14 18" and db.fontSize == 13 and db.zoneSize == 17, both)
	db.zoneSize = 15

	-- Everything.
	W.Page("general")
	client.SetTheme("thunder")
	client.Set("colorZone", "e88fa0")
	db.x, db.collapsed.Westfall = -77, true
	O.Refresh()
	W.Click(W.Row("reset").buttons[1])
	local asks = W.Text("Are you sure? You can undo this afterwards.") ~= nil and db.x == -77
	W.Click(W.Button("Cancel"))
	local kept = client.ThemeKey() == "thunder" and O.open == nil
	W.Click(W.Row("reset").buttons[1])
	W.Click(W.Row("reset").body.reset)
	client.ReadLook() -- Q.Apply does, once the player is in the world
	local gone = client.ThemeKey() == "original" and db.x ~= -77 and W.Last() == "All settings, reset"
	W.Undo()
	check("S16 Reset all settings asks first, and Undo brings all of it back", asks and kept and gone and client.ThemeKey() == "thunder"
		and client.Get("colorZone") == "e88fa0" and db.x == -77 and db.collapsed.Westfall == true)

	-- From the chat, and from a menu.
	client.ready = true
	client.SetTheme("original")
	client.ApplyPreset("comfortable")
	W.env.SlashCmdList.CLEANQUESTTRACKER("compact")
	W.Settle()
	local compact = db.fontSize
	check("S17 a command can be undone too", compact == client.PRESETS.compact.fontSize and W.Last() == "Layout preset, Compact", W.Last())
	W.Undo()
	W.Page("zones")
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
	check("S18c any colour can be mixed, and the real tracker follows a moment after", now == "ff8033 false 0" and applied == 1
		and W.Last() == "Quest title colour, custom colour", now .. " " .. applied .. " " .. tostring(W.Last()))
	wheel.info.cancelFunc()
	W.Settle()
	check("S18d Cancel puts back what was there, with nothing left to undo", client.Get("difficulty") == true
		and client.Get("colorTitle") == Q.defaults.colorTitle and not W.CanUndo())
	wheel:Hide()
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
	check("S18g the theme's own colour, and quest names by how hard they are", hint == "Theme default" and own
		and client.Get("difficulty") == true, hint)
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
	W.Page("which")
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
	W.Page("border")
	local silver, dark = W.Choice("borderFinish", "silver"), W.Choice("borderFinish", "dark")
	W.Down(silver)
	W.Settle(0.1)
	local on = O.Get(O.SETTINGS.borderFinish)
	W.On(dark)
	W.Settle(0.2)
	off = O.Get(O.SETTINGS.borderFinish)
	W.Up()
	W.Settle()
	check("H2 a picture is chosen as it is pressed, and not when the mouse slides off it to another", on == "silver" and off == "none"
		and not W.CanUndo(), on .. " " .. off)

	-- The buttons beside a slider go on while they are held.
	W.Page("bars")
	row = W.Row("barHeight")
	db.barHeight = 1
	O.Refresh()
	W.Down(row.more)
	W.Settle(0.2)
	local first = db.barHeight
	W.Settle(0.3)
	local held = db.barHeight
	W.Up()
	W.Settle()
	local after = db.barHeight
	W.Undo()
	check("H3 a button beside a slider goes on while it is held, and all of it is one change", first == 2 and held > 2 and after == held
		and db.barHeight == 1 and not W.CanUndo(), first .. " " .. held .. " " .. after)

	-- A slider: 1 to 6. `ring` tells where its knob is.
	local slider = row.slider
	local ring
	for _, piece in ipairs(W.made) do
		ring = ring or piece.parent == slider and piece.at and piece.at[1] == "CENTER" and piece.at[2] == slider and piece or nil
	end
	local function Place(value)
		db.barHeight = value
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
	check("H4 taking hold of the knob off its middle doesn't move it", db.barHeight == 4 and Near(start + 3 * each), ring.at[4])
	hand.x = hand.x + 0.6 * each
	W.Settle(0.1)
	check("H4b it goes with the hand, between the steps too", db.barHeight == 5 and Near(start + 3.6 * each), db.barHeight .. " " .. ring.at[4])
	W.On(nil)
	W.Settle(0.1)
	hand.x = hand.x - each
	W.Settle(0.1)
	local beside = db.barHeight
	hand.x = hand.x + each
	W.Settle(0.1)
	W.Up()
	W.Settle()
	check("H4c also when the mouse is off it, and settles on a step", beside == 4 and db.barHeight == 5 and Near(start + 4 * each), beside)
	W.Undo()
	check("H4d all of it one change", db.barHeight == 4 and not W.CanUndo(), db.barHeight)
	env.WOW.Advance(1)
	hand.x = 5000
	W.Click(slider)
	check("H4e never past its end", db.barHeight == 6 and Near(last), db.barHeight)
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
	local usually = db.barHeight == usual
	W.Undo()
	check("H4g a double click goes back to it, in one change", usually and db.barHeight == 5 and not W.CanUndo(), db.barHeight)
	do -- a click far along the track: the knob glides there, the setting is there at once
		Place(1)
		env.WOW.Advance(1)
		local seen, apply = {}, client.Apply
		client.Apply = function(...)
			seen[#seen + 1] = db.barHeight
			return apply(...)
		end
		hand.x = last
		W.Click(slider)
		client.Apply = apply
		check("H4h a click along the track sets the value there, and none on the way", seen[1] == 6 and seen[#seen] == 6 and #seen <= 2, table.concat(seen, " "))
		W.Undo()
	end
	do -- one with steps finer than the catch: 520 is the usual height, 521 a hair from it
		W.Page("place")
		local fine, out = W.Row("maxHeight").slider, {}
		for _, value in ipairs({ 519, 521 }) do
			db.maxHeight = value
			O.Refresh()
			W.Settle(1)
			for _, piece in ipairs(W.made) do
				hand.x = piece.parent == fine and piece.at and piece.at[1] == "CENTER" and piece.at[2] == fine and piece.at[4] or hand.x
			end
			W.Click(fine)
			out[#out + 1] = db.maxHeight
		end
		check("H4i a press on the knob alone changes nothing, however near the usual value", table.concat(out, " ") == "519 521", table.concat(out, " "))
		db.maxHeight = 520
	end
	do -- what a slider changes goes with the hand between two steps, and what is saved in the end is one
		client.SetTheme("adventurer")
		W.Page("background")
		W.Settle(1)
		local maps = W.Row("headMap")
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
		client.SetTheme("original")
		W.Page("bars")
	end
	Place(4)
	W.Down(slider)
	O.Toggle()
	W.Settle()
	check("H5 closing the window lets go of what is held", not O.Motion.Holding() and not O.Motion.Busy())
	hand.down = false
	O.Toggle()
	W.Settle()

	-- A number that is typed.
	local function Typed(text, script)
		W.Click(row.edit.parent)
		row.edit:SetText(text)
		row.edit.scripts[script](row.edit)
		row.edit:ClearFocus()
		W.Settle()
		return db.barHeight
	end
	local typed = { Typed("2", "OnEnterPressed"), Typed("99", "OnEnterPressed"), Typed("3,4", "OnEnterPressed"), Typed("5", "OnEscapePressed"),
		Typed("five", "OnEnterPressed") }
	check("H6 a typed number is taken as near as there is, Esc and nonsense change nothing", table.concat(typed, " ") == "2 6 3 3 3",
		table.concat(typed, " "))

	-- The wheel.
	local wheels, wheel = 0, O.Wheel
	O.Wheel = function(...)
		wheels = wheels + 1
		return wheel(...)
	end
	while W.CanUndo() do
		W.Undo()
	end
	Place(2)
	W.On(slider)
	W.Off()
	W.Run(slider, "OnMouseWheel", 1) -- on its place for the mouse, which is taller than it
	check("H7 the wheel beside a slider's track is the page's", wheels == 1 and db.barHeight == 2, wheels)
	W.On(slider)
	W.Run(slider, "OnMouseWheel", 1)
	W.Run(slider, "OnMouseWheel", 1)
	W.Settle()
	local turned = db.barHeight
	W.Undo()
	check("H7b right on it, it turns it, and all its notches are one change", wheels == 1 and turned == 4 and db.barHeight == 2, turned)
	W.On(row.less)
	W.On(slider)
	local page = O.Showing()
	page.range = 200 -- as if there were more on the page than fits
	O.Wheel(-1)
	W.Run(slider, "OnMouseWheel", 1)
	check("H7c but not as the page is rolled past under a mouse that lies still", wheels == 3 and db.barHeight == 2, wheels)
	W.Settle(1)
	do
		O.Wheel(1)
		O.Wheel(-1)
		local gliding = client.Motion.Target("qc-options-scroll") ~= nil
		W.Down(W.Row("bars").pill)
		check("H7d a press stops the page where it is", gliding and client.Motion.Target("qc-options-scroll") == nil, tostring(gliding))
		W.Up()
		W.Settle()
		W.Undo()
	end

	-- The arrow keys.
	local keys
	for _, frame in ipairs(W.made) do
		keys = frame.scripts.OnKeyDown and frame.kind == "Frame" and frame or keys
	end
	local function Key(key, seconds)
		W.Run(keys, "OnKeyDown", key)
		local passed = keys.passes
		hand.keys[key] = true
		W.Settle(seconds or 0.1)
		hand.keys[key] = nil
		W.Settle()
		return passed
	end
	O.Refresh()
	W.Off()
	W.Settle()
	check("H8 with the mouse on nothing the keyboard is the game's", not keys.keyboard)
	Place(2)
	W.On(row.frame)
	check("H8b on a setting it is listened to, and every key still goes on to the game", keys.keyboard and keys.passes == true and Key("W") == true)
	local kept = Key("RIGHT") == false
	check("H8c an arrow turns the setting instead", kept and db.barHeight == 3 and keys.passes == true, db.barHeight)
	Key("RIGHT", 0.6)
	local most = db.barHeight
	W.Undo()
	check("H8d held down it goes on, and all of that is one change", most == 6 and db.barHeight == 2, most .. " " .. db.barHeight)
	W.On(row.frame)
	Key("RIGHT") -- two steps with other things between them: Undo takes back the steps, and only those
	db.x, db.focusZone = -123, "Westfall"
	Key("RIGHT")
	local steps = db.barHeight
	W.Undo()
	check("H8e what happened between two steps stays", steps == 4 and db.barHeight == 2 and db.x == -123 and db.focusZone == "Westfall")
	db.focusZone = client.defaults.focusZone
	W.On(row.frame)
	Key("RIGHT")
	Key("LEFT")
	check("H8f back where it began there is nothing to undo", db.barHeight == 2 and not W.CanUndo())
	-- The mouse goes to another setting, or a fight starts, with the arrow still down.
	local other = W.Row("barStyle")
	hand.keys.RIGHT = true
	W.Run(keys, "OnKeyDown", "RIGHT")
	W.On(other.frame)
	W.Settle(0.8)
	check("H8g a held arrow is the one setting's it began on", db.barStyle == "smooth" and db.barHeight == 3, db.barHeight)
	hand.keys.RIGHT = nil
	W.On(row.frame)
	hand.keys.LEFT = true
	W.Run(keys, "OnKeyDown", "LEFT")
	W.Run(keys, "OnEvent", "PLAYER_REGEN_DISABLED")
	local fighting = keys.keyboard
	W.Settle(0.8)
	hand.keys.LEFT = nil
	W.Run(keys, "OnEvent", "PLAYER_REGEN_ENABLED")
	check("H8h it stops as a fight starts, and the keyboard is the game's until it ends", db.barHeight == 2 and fighting == false and keys.keyboard == true,
		db.barHeight)
	hand.keys.SHIFT = true
	check("H8i with Shift, Ctrl or Alt it is the game's", Key("RIGHT") == true and db.barHeight == 2)
	hand.keys.SHIFT = nil
	W.Off()
	check("H8j and once the mouse has left", keys.keyboard == false)
	W.On(other.frame)
	Key("RIGHT")
	local pieces = db.barStyle
	Key("RIGHT")
	check("H8k a switch goes on with the right one, and stays on", pieces == "segmented" and db.barStyle == "segmented")
	W.Page("border")
	W.On(W.Choice("borderFinish", "none"))
	Key("RIGHT")
	Key("DOWN")
	local index
	for at, option in ipairs(O.Options(O.SETTINGS.borderFinish)) do
		index = option[1] == O.Get(O.SETTINGS.borderFinish) and at or index
	end
	check("H8l among pictures the arrows go where they point", index == 5, index)
	W.Page("which")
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
	local others = New({ background = "wisps", opacity = 0.3 })
	local own = New({ borderFinish = "dark" }) and New({ borderWeight = 3 }) and New({ cornerSize = 0 }) and New({}, 220)
	check("H10 the metal line is drawn again when it changes, and only then", not others and own)
	check("H10b as with another metal, and after none", New({ borderFinish = "silver" }) and New({ border = false }) and backdrop.drawn == nil
		and New({ border = true }) and backdrop.drawn ~= nil)
end
