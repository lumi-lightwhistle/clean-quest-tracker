-- The title bar of the plain tracker (UI/FrameTitle.lua): its styles, their colours, the number of quests in your log, the shade over a
-- list that is scrolled, and what became of a border and background from before they were Framed's.
local check = TEST.check
local ROOT = rawget(_G, "CQT_ROOT") or "."
local Window = dofile(ROOT .. "/tests/window.lua")

-- A tracker with its real frame, in an add-on of its own, with that many quests in the log.
local function Tracker(saved, quests, most)
	saved.schema = saved.schema or TEST.Q.SCHEMA
	local W = Window(saved)
	W.log = { quests or 23, most or 40 }
	W.env.C_QuestLog.GetNumQuestLogEntries = function()
		return W.log[1] + 5, W.log[1] -- the first counts the headings too
	end
	W.env.C_QuestLog.GetMaxNumQuestsCanAccept = function()
		return W.log[2]
	end
	W.env.ObjectiveTrackerHeaderFont = { GetFont = function()
		return "Fonts\\FRIZQT__.TTF", 14, ""
	end }
	local client = W.real
	client.Frame.Create()
	client.ready = true
	W.header = client.Frame.parts.header
	W.header.wide = 320
	function W.Draw()
		client.Apply(true)
		W.Settle(1)
	end
	W.Draw()
	return W, client, W.header
end

local function Pieces(plate)
	local count = 0
	for _, piece in pairs(plate.pieces) do
		count = count + (piece.used and piece:IsShown() and 1 or 0)
	end
	return count
end

------------------------------------------------------------------------------------------------------------------------
-- Styles and colours
------------------------------------------------------------------------------------------------------------------------
do
	local W, client, header = Tracker({})
	local F, plate = client.Frame, header.plate
	check("TB1 a new player has the line, with nothing over the list", client.Get("titleStyle") == "line" and plate.style.key == "line" and Pieces(plate) == 5
		and F.TitleInset() == 0)
	local wrong = {}
	for _, style in ipairs(F.TITLE_STYLES) do
		client.Set("titleStyle", style.key)
		for _, color in ipairs(style.color and F.TITLE_COLORS or { {} }) do
			if style.color then
				client.Set(style.color, color.key)
			end
			local fine = pcall(W.Draw)
			if not fine or plate.style ~= style or Pieces(plate) == 0 or style.color and F.TitleColor(style).key ~= color.key then
				wrong[#wrong + 1] = style.key .. " " .. tostring(color.key)
			end
		end
	end
	check("TB2 each style is drawn, in every colour", #wrong == 0, table.concat(wrong, ", "))

	client.SetAll({ titleStyle = "band", bandColor = "wine", scrollColor = "teal", pressedColor = client.defaults.pressedColor })
	local band = F.TitleColor(F.TitleStyle()).key
	client.Set("titleStyle", "scroll")
	local scroll = F.TitleColor(F.TitleStyle()).key
	client.Set("titleStyle", "pressed")
	check("TB3 each style keeps its own colour, and starts on Dark", band == "wine" and scroll == "teal" and F.TitleColor(F.TitleStyle()).key == "dark",
		band .. " " .. scroll .. " " .. F.TitleColor(F.TitleStyle()).key)
	client.SetAll({ titleStyle = "of another version", bandColor = "of another version" })
	W.Draw()
	check("TB4 one that isn't there is the line, and such a colour is Dark", plate.style.key == "line"
		and F.TitleColor({ color = "bandColor" }).key == "dark")

	client.SetAll({ titleStyle = "band", bandColor = "faction" })
	W.Draw()
	local shown = false
	client.SetTheme("framed")
	W.Draw()
	shown = Pieces(plate) > 0
	client.SetAll({ border = false, backdrop = false })
	W.Draw()
	local bare = plate.style and plate.style.key
	client.SetTheme("darnassus")
	W.Draw()
	check("TB5 only Original has them; Framed with nothing round it has the line", not shown and bare == "line" and Pieces(plate) == 0 and F.TitleStyle() == nil
		and F.TitleInset() == 0, tostring(bare))

	client.SetTheme("original")
	client.SetAll({ titleStyle = "short" })
	W.Draw()
	local at, rest = header.plate, header.plate.grown
	F.TitleHover(true)
	W.Settle(1)
	local over = at.grown
	F.TitleHover(false)
	W.Settle(1)
	check("TB6 the short line runs out under the mouse, and back", rest == 0 and over == 1 and at.grown == 0, rest .. " " .. over .. " " .. at.grown)
	F.TitleScrolled(40)
	W.Settle(1)
	local down = at.scrolled
	client.db.minimized = true
	F.TitleScrolled(40)
	W.Settle(1)
	local folded = at.scrolled
	client.db.minimized = false
	F.TitleScrolled(0)
	W.Settle(1)
	check("TB7 a list that is scrolled gets a shade from the title, a folded one none", down == 1 and folded == 0 and at.scrolled == 0,
		down .. " " .. folded .. " " .. at.scrolled)
end

------------------------------------------------------------------------------------------------------------------------
-- The number of quests in your log
------------------------------------------------------------------------------------------------------------------------
do
	local W, client, header = Tracker({})
	local F, count = client.Frame, header.logCount
	local function Seen()
		W.Settle(1)
		return count:GetAlpha() == 1
	end
	local function Color(number)
		W.log[1] = number
		F.CountQuests()
		return ("%s %.2f %.2f %.2f"):format(count.text, count.color[1], count.color[2], count.color[3])
	end
	check("TB10 it is there from the start, and counts quests, not headings", Seen() and count.text == "23/40", tostring(count.text))
	local said = { Color(37), Color(38), Color(39), Color(40), Color(41) }
	local own = client.Color("colorCount")
	check("TB11 amber with two places left, red when full", said[1] == ("37/40 %.2f %.2f %.2f"):format(own.r, own.g, own.b) and said[2] == "38/40 1.00 0.59 0.20"
		and said[3] == "39/40 1.00 0.59 0.20" and said[4] == "40/40 1.00 0.42 0.30" and said[5] == "41/40 1.00 0.42 0.30", table.concat(said, ", "))
	F.TitleHover(true)
	local over = Seen()
	F.TitleHover(false)
	local after = Seen()
	F.DimTitlePlate(0.5)
	local search = Seen()
	F.DimTitlePlate(0)
	check("TB12 it makes way for the buttons and the search box", not over and after and not search and Seen())
	-- The mouse goes from the bar to `button`, or what lies over the bar, and off from there: the bar itself hears nothing of that.
	local on
	F.host:Show()
	function header:IsMouseOver() return on end
	local function LeaveBy(button)
		on = true
		header:GetScript("OnEnter")(header)
		header:GetScript("OnLeave")(header)
		if button and button:GetScript("OnEnter") then
			button:GetScript("OnEnter")(button)
		end
		local up = Seen()
		on = false
		if button and button:GetScript("OnLeave") then
			button:GetScript("OnLeave")(button)
		end
		return not up and Seen() and header.lock:GetAlpha() == 0
	end
	local ways = { cog = LeaveBy(header.cog), minimize = LeaveBy(header.minimize), menu = LeaveBy(nil) }
	check("TB12b it is back however the mouse leaves the bar", ways.cog and ways.minimize and ways.menu,
		tostring(ways.cog) .. " " .. tostring(ways.minimize) .. " " .. tostring(ways.menu))
	client.db.alwaysShowIcons = true
	W.Draw()
	F.TitleHover(true)
	local beside = Seen()
	check("TB13 with buttons that stay it stands beside them, also under the mouse", beside and -count.at[2] > F.COUNT_RIGHT + F.BUTTON_STEP, tostring(count.at[2]))
	F.TitleHover(false)
	client.db.alwaysShowIcons = false
	header.wide = 130
	W.Draw()
	local narrow = Seen()
	header.wide = 320
	W.Draw()
	check("TB14 nor does it ever touch the title: with no room it isn't there", not narrow and Seen())
	client.db.questCount = false
	W.Draw()
	local off = Seen()
	client.db.questCount = true
	W.Draw()
	local on = Seen()
	W.env.C_QuestLog.GetMaxNumQuestsCanAccept = nil
	W.Draw()
	check("TB15 it can be switched off, and isn't there while the game can't say", not off and on and not Seen())
	client.SetTheme("thunder")
	W.env.C_QuestLog.GetMaxNumQuestsCanAccept = function() return 40 end
	W.Draw()
	check("TB16 every module has it", Seen())
end

-- The gentle shadow it has on a theme's picture: a shade behind it, and a soft edge round the figures.
do
	local W, client, header = Tracker({})
	local F, db, count = client.Frame, client.db, header.logCount
	local asked
	local Shade = F.ShadeCount
	function F.ShadeCount(buttons)
		asked = buttons
		Shade(buttons)
	end
	-- "2 edge": beside so many buttons, and whether the figures have their edge.
	local function Now()
		W.Draw()
		W.Settle(1)
		local seen = 0
		for _, copy in ipairs(count.halo) do
			seen = seen + (copy:GetAlpha() > 0 and copy.text == count.text and 1 or 0)
		end
		return tostring(asked) .. (seen == 0 and "" or seen == #count.halo and " edge" or " some")
	end
	local plain = Now()
	client.SetTheme("framed")
	local framed = Now()
	check("TB17 Original and Framed have no shadow behind the number, nor anything made for it", plain == "nil" and framed == "nil" and #count.halo == 0,
		plain .. ", " .. framed)
	local wrong = {}
	for _, theme in ipairs({ "adventurer", "thunder", "darnassus" }) do
		client.SetTheme(theme)
		local now, own = Now(), client.Color("colorHead")
		if now ~= "0 edge" or count.color[1] ~= own.r or count.color[2] ~= own.g or count.color[3] ~= own.b then
			wrong[#wrong + 1] = theme .. " " .. now
		end
	end
	check("TB18 the themes have it, and the number in the colour of the title", #wrong == 0, table.concat(wrong, ", "))
	db.alwaysShowIcons = true
	local beside = Now()
	db.alwaysShowIcons = false
	F.TitleHover(true)
	W.Settle(1)
	local under = tostring(asked) .. " " .. count.halo[1]:GetAlpha()
	F.TitleHover(false)
	check("TB19 it goes along beside buttons that stay; under the mouse the shade stays and the edge goes with the number", beside == "2 edge" and under == "0 0",
		beside .. ", " .. under)
	db.countShade = false
	local off = Now()
	db.countShade, db.questCount = true, false
	local without = Now()
	db.questCount = true
	client.Set("titlePicture", "none")
	local bare = Now()
	client.Set("titlePicture", "glass")
	check("TB19b not with its switch off, no number or no background, and on every other background", off == "nil" and without == "nil" and bare == "nil"
		and Now() == "0 edge", table.concat({ off, without, bare, Now() }, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- A border and a background from before they were Framed's (schema 15)
------------------------------------------------------------------------------------------------------------------------
do
	local function Loaded(saved)
		saved.schema = saved.schema or 14
		return (TEST.Client(saved, function() end))
	end
	local client = Loaded({ border = true, borderFinish = "silver", backdrop = true, fontSize = 15 })
	check("TB20 a tracker with a border goes on as Framed, as it was", client.ThemeKey() == "framed" and client.Get("border") == true
		and client.Get("borderFinish") == "silver" and client.Get("backdrop") == true and client.Get("fontSize") == 15)
	client.SetTheme("original")
	check("TB21 and Original has neither", client.Get("border") == false and client.Get("backdrop") == false)
	client = Loaded({ backdrop = true, border = false, background = "embers", opacity = 0.6 })
	local bare = client.Get("border") == false and client.Get("backdrop") == true and client.Get("background") == "embers" and client.Get("opacity") == 0.6
	client.Set("border", true)
	check("TB21b a background without a border is just that in Framed, and a border can still be put on it", client.ThemeKey() == "framed" and bare
		and client.Get("border") == true and client.Get("background") == "embers")
	client = Loaded({ backdrop = true, border = false, schema = 7 })
	check("TB21c from the first versions too", client.ThemeKey() == "framed" and client.Get("border") == false and client.Get("backdrop") == true)
	client = Loaded({ border = true, backdrop = true, fontSize = 15, themes = { framed = { changes = { fontSize = 11 } } } })
	check("TB22 a Framed of the player's own is left as it is", client.ThemeKey() == "original" and client.Get("border") == false
		and client.Get("backdrop") == false and client.Get("fontSize") == 15 and client.db.themes.framed.changes.fontSize == 11)
	client = Loaded({ fontSize = 15 })
	check("TB23 one without them stays Original, with its line", client.ThemeKey() == "original" and client.Get("fontSize") == 15
		and client.Get("titleStyle") == "line" and client.db.schema == client.SCHEMA)
	client = Loaded({ theme = "thunder", border = true, backdrop = true })
	check("TB24 with a theme on, that stays on", client.ThemeKey() == "thunder")
	client.SetTheme("original")
	check("TB24b and Original has neither there too", client.Get("border") == false and client.Get("backdrop") == false)
end

------------------------------------------------------------------------------------------------------------------------
-- In the settings window
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = TEST.Q.SCHEMA })
	local O, client = W.O, W.client
	W.Show()
	W.Page("title")
	local row = W.Row("titleColor")
	check("TB30 with the line the colours wait, and say for what", row.under.text == "Only for Band, Scroll and Pressed" and not (row.body.tiles and row.body.frame:IsVisible()),
		tostring(row.under.text))
	W.Click(W.Choice("titleStyle", "scroll"))
	W.Settle(1)
	check("TB31 a style that has a colour brings them up by itself", row.body.frame:IsVisible() and #row.body.tiles == 13 and O.open == nil)
	W.Click(W.Choice("titleColor", "slate"))
	check("TB32 a click picks one, for that style only", client.Get("scrollColor") == "slate" and client.Get("bandColor") == "dark"
		and W.Last() == "Title bar background colour, Slate", W.Last())
	W.Click(W.Choice("titleStyle", "pressed"))
	check("TB33 the next style shows its own", O.Get(O.SETTINGS.titleColor) == "dark" and row.word.text == "Dark", tostring(row.word.text))
	W.Click(W.Choice("titleStyle", "short"))
	W.Settle(1)
	check("TB34 and with a line they are gone again", not row.body.frame:IsVisible())
	W.Module("framed")
	check("TB35 Framed has neither", not O.Applies(O.SETTINGS.titleStyle) and not O.Applies(O.SETTINGS.titleColor) and O.Applies(O.SETTINGS.questCount)
		and O.Applies(O.SETTINGS.background))
	W.Module("original")
	local wrong = {}
	for _, id in ipairs({ "background", "opacity", "backgroundStrength", "borderFinish", "borderWeight", "cornerSize", "padding" }) do
		wrong[#wrong + 1] = O.Applies(O.SETTINGS[id]) and id or nil
	end
	check("TB36 and Original no border and no background, only the zone maps", #wrong == 0 and O.items.background.button:IsVisible() and not O.items.border.button:IsVisible(),
		table.concat(wrong, " "))
end
