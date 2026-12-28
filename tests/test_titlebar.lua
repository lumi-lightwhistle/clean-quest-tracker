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
	-- The game knows the parts of its search box by these names, and not by the ones its files list, with "-c60" (asked in game, 28 Dec 2026).
	local known = { ["common-search-border-left"] = true, ["common-search-border-middle"] = true, ["common-search-border-right"] = true }
	W.env.C_Texture = { GetAtlasInfo = function(name)
		return known[name] and { file = 8086476 } or nil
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
-- The search box over the whole bar
------------------------------------------------------------------------------------------------------------------------
do
	local W, client, header = Tracker({ alwaysShowIcons = true, superFocus = true })
	local F, box = client.Frame, header.box
	local edit
	for _, made in ipairs(W.made) do
		edit = made.kind == "EditBox" and made.parent and made.parent.parent == box and made or edit
	end
	F.host:Show()
	local rim, others = 0, 0
	for _, made in ipairs(W.made) do
		if made.parent == box.bar.art then
			local own = tostring(made.file):find("^common%-search%-border%-%a+$")
			rim, others = rim + (own and 1 or 0), others + (own and 0 or 1)
		end
	end
	check("TB48 its rim and the dark ground behind it are the game's one picture, by names the game knows, so that the ground ends where the rim does",
		rim == 12 and others == #box.bar.divider, rim .. " " .. others)
	local buttons = { header.focus, header.expand, header.find, header.target, header.cog, header.lock }
	local function Up()
		local up = 0
		for _, button in ipairs(buttons) do
			up = up + (button:IsShown() and button:GetAlpha() == 1 and 1 or 0)
		end
		return up
	end
	local function Place()
		return ("%g %g"):format(box.points.TOPLEFT[4], box.wide)
	end
	local function Lights()
		return ("%g %g"):format(box.bar.lit:GetAlpha(), box.bar.kept:GetAlpha())
	end
	local wrong = {}
	for _, style in ipairs(F.TITLE_STYLES) do
		client.Set("titleStyle", style.key)
		W.Draw()
		local before, usual = Up(), header.minimize.at[2]
		F.OpenSearch()
		W.Settle(1)
		local there = F.SearchCovers() and Place() == "-1 322" and Up() == 0 and not header.cog:IsShown() and header.plate.dim == 1 and header.title:GetAlpha() == 0
			and header.minimize.at[2] == -2 and box.bar.art:IsShown() and not box.fill:IsShown()
		F.CloseSearch()
		W.Settle(1)
		local gone = not F.SearchCovers() and not box:IsShown() and Up() == before and before == 6 and header.plate.dim == 0 and header.title:GetAlpha() == 1
			and header.minimize.at[2] == usual and usual == -2 - (style.inset or 0)
		if not (there and gone) then
			wrong[#wrong + 1] = style.key .. (there and "" or " open") .. (gone and "" or " closed")
		end
	end
	check("TB40 it takes the whole bar in every style, title and buttons too, and gives it all back", #wrong == 0, table.concat(wrong, ", "))

	F.OpenSearch()
	W.Settle(1)
	-- The light is on the rim's foot: as thick, its two halves on each other, its three pieces side by side, and short of the corners.
	local off = {}
	for index, line in ipairs(box.bar.lines) do
		local size, at = {}, {}
		line.layer.GetHeight = function() return 26 end
		for row = 1, 2 do
			size[row], at[row] = {}, {}
			for part = 1, 3 do
				local piece = line[row][part]
				piece.SetSize = function(_, wide, high) size[row][part] = { wide, high } end
				piece.SetPoint = function(_, _, _, _, across, up) at[row][part] = { across, up } end
			end
		end
		box.bar:Fit(322, 1)
		local low, top = size[1][2][2], size[2][2][2]
		if at[1][2][2] ~= 0 or at[2][2][2] ~= low or math.abs(low + top - 2.6) > 0.51 then
			off[#off + 1] = index .. " high " .. low .. " " .. top
		end
		for row = 1, 2 do
			local ends = -161 + 8
			for part = 1, 3 do
				if math.abs(at[row][part][1] - size[row][part][1] / 2 - ends) > 0.001 then
					off[#off + 1] = index .. " " .. row .. " " .. part
				end
				ends = ends + size[row][part][1]
			end
			if math.abs(ends - 153) > 0.001 then
				off[#off + 1] = index .. " ends " .. ends
			end
			for part = 1, 3 do
				line[row][part].SetSize, line[row][part].SetPoint = nil, nil
			end
		end
		line.layer.GetHeight = nil
	end
	check("TB49 the light is on the whole foot of the rim, in one piece, and stops short of its corners", #off == 0 and #box.bar.lines == 2, table.concat(off, ", "))
	local typing = Lights()
	edit:SetText("wolf")
	W.Settle(1)
	edit:ClearFocus()
	W.Settle(1)
	local kept, gold, head = Lights(), edit.color, client.Color("colorHead")
	check("TB41 blue while you type, the title's gold once it is kept", typing == "1 0" and kept == "0 1" and F.SearchOpen() and gold[1] == head.r and gold[2] == head.g,
		typing .. ", " .. kept)
	F.OpenSearch()
	W.Settle(1)
	check("TB42 and blue again when you type on", Lights() == "1 0" and edit.text == "wolf")
	check("TB43 the button that folds the list is over it", header.minimize:GetFrameLevel() > edit:GetFrameLevel())

	local menus, Menu = 0, F.OpenMenu
	F.OpenMenu = function() menus = menus + 1 end
	edit:ClearFocus()
	for _, part in ipairs({ box, edit }) do
		for _, name in ipairs({ "OnMouseDown", "OnMouseUp" }) do
			local Run = part:GetScript(name)
			if Run then
				Run(part, "RightButton")
			end
		end
	end
	F.OpenMenu = Menu
	check("TB44 a right-click on it opens the bar's menu, and doesn't start typing", menus == 2 and not edit:HasFocus(), menus)

	-- A controller goes by the buttons that are shown, so it is told once the wide box has given them back.
	local Refresh, shown = F.GamepadRefresh, nil
	F.GamepadRefresh = function()
		shown = 0
		for _, button in ipairs(buttons) do
			shown = shown + (button:IsShown() and 1 or 0)
		end
	end
	F.CloseSearch()
	shown = nil -- what the list asked for as it was drawn again
	W.Settle(1)
	F.GamepadRefresh = Refresh
	check("TB50 a controller can go to the buttons again after a search", shown == 6, shown)
	F.OpenSearch()
	W.Settle(1)
	edit:SetText("wolf")
	W.Settle(1)
	edit:ClearFocus()

	-- Another module while it is open.
	client.SetTheme("framed")
	W.Draw()
	local framed = not F.SearchCovers() and box.fill:IsShown() and not box.bar.art:IsShown() and Up() == 5 and Place() ~= "-1 322" and box:IsShown()
	client.SetAll({ border = false, backdrop = false })
	W.Draw()
	check("TB45 with something round the tracker it is the well in the bar; without, it takes the bar", framed and F.SearchCovers() and Place() == "-1 322" and Up() == 0,
		tostring(framed) .. " " .. Place() .. " " .. Up())
	header.wide = 400
	F.PlaceSearch()
	check("TB46 it follows the tracker's width", Place() == "-1 402", Place())
	client.db.animSpeed = "off"
	F.CloseSearch()
	check("TB47 with animations off it is gone at once", not box:IsShown() and header.plate.dim == 0)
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
	client = Loaded({ backdrop = true, border = false, background = "charcoal", opacity = 0.6 })
	local bare = client.Get("border") == false and client.Get("backdrop") == true and client.Get("background") == "charcoal" and client.Get("opacity") == 0.6
	client.Set("border", true)
	check("TB21b a background without a border is just that in Framed, and a border can still be put on it", client.ThemeKey() == "framed" and bare
		and client.Get("border") == true and client.Get("background") == "charcoal")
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
	for _, id in ipairs({ "background", "opacity", "borderFinish", "borderWeight", "cornerSize", "padding" }) do
		wrong[#wrong + 1] = O.Applies(O.SETTINGS[id]) and id or nil
	end
	check("TB36 and Original no border and no background, only the zone maps", #wrong == 0 and O.items.background.button:IsVisible() and not O.items.border.button:IsVisible(),
		table.concat(wrong, " "))
end

------------------------------------------------------------------------------------------------------------------------
-- Where the messenger stands with no frame round the tracker (F.Perch): on the list's first row
------------------------------------------------------------------------------------------------------------------------
do
	local W, client = Tracker({})
	local F, T = client.Frame, client.Tracker
	local function Up(of, name) -- a local of the frame's file, by a function that uses it
		for index = 1, 60 do
			local key, value = debug.getupvalue(of, index)
			if key == name then
				return value
			end
		end
	end
	local function At(frame, left, top, right)
		frame.GetLeft, frame.GetTop, frame.GetRight = function() return left end, function() return top end, function() return right end
	end
	local view, rolled = Up(Up(F.Perch, "RowPerch"), "view"), 0
	At(F.host, 1700, 700, 1940)
	At(view, 1700, 674, 1928)
	F.host.IsVisible = function() return true end
	F.content.GetTop = function() return 674 + rolled end
	local glides = 0 -- how far the first row still is over its place
	local function Piece(left, below, words)
		return { GetLeft = function() return left end, GetTop = function() return 674 + rolled + glides - below end, GetStringWidth = function() return words end,
			GetStringHeight = function() return 16 end, GetFont = function() return "", 16, "" end, IsShown = function() return true end }
	end
	local row = { qcZone = "Blackmaw Hold", HeaderText = Piece(1715, 10, 110), qcRule = Piece(1705, 30, 0), IsVisible = function() return true end,
		GetEffectiveScale = function() return 1 end, qcAnchorY = -10, GetTop = function() return 664 + rolled + glides end }
	T.module = { IsVisible = function() return true end, firstBlock = row, ContentsFrame = F.content }
	local function Where(left)
		local x, y, from, to, edge = F.Perch(left)
		return ("%.1f %.1f %d %d %s"):format(x, y, from, to, tostring(edge))
	end
	local rest = Where(true)
	check("TB37 at the left it stands on the first zone's name", rest == "1753.0 660.1 1700 1940 false", rest)
	check("TB38 at the right on the line under that", Where(false) == "1887.0 644.0 1700 1940 false", Where(false))
	rolled = 180
	check("TB39 and stays there while the list is scrolled", Where(true) == rest and Where(false) == "1887.0 644.0 1700 1940 false", Where(true))
	rolled, glides = 0, -300
	check("TB44 nor does it go along with a zone that glides to the top", Where(true) == rest and Where(false) == "1887.0 644.0 1700 1940 false", Where(true))
	glides = 0
	row.HeaderText = Piece(1715, 10, 32)
	check("TB40 a short name has it on its middle", Where(true) == "1731.0 660.1 1700 1940 false", Where(true))
	local word = "50.0" -- the stand-in's middle of the word Quests
	row.HeaderText = Piece(1715, 10, 110)
	row.qcRule.IsShown = function() return false end
	check("TB41 without a line under it, at the right it stands on the end of the name", Where(false) == "1813.0 660.1 1700 1940 false", Where(false))
	T.module.firstBlock = nil
	check("TB42 without a list it is on the word Quests", Where(true):sub(1, 4) == word and Where(true):sub(-5) == "false", Where(true))
	T.module.firstBlock, client.db.minimized = row, true
	check("TB43 and with the list folded away", Where(true):sub(1, 4) == word, Where(true))
end
