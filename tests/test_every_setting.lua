-- Every setting in the settings window (UI/OptionsPages.lua), changed by hand there, without a theme and with each of them: what is saved
-- is what was chosen and nothing else, only the tracker in the window shows it until it is saved, and then the real one has it; Undo says what
-- it was and takes all of it back, the save too, and the arrow after its name goes back to what is saved. Then every choice there is, both
-- ends of every slider, and the same without a mouse, the way a controller does it.
--
-- A new setting is tried here without anything to do. One that can't be seen on the window's own tracker is named in ELSEWHERE, with what
-- it changes instead.
local check = TEST.check
local ROOT = rawget(_G, "CQT_ROOT") or "."
local Window = dofile(ROOT .. "/tests/window.lua")

local ELSEWHERE = {
	width = "the real tracker", maxHeight = "the real tracker", autoHeight = "the real tracker", enabled = "the real tracker",
	hideBlizzard = "the game's own tracker", partyShare = "a click on a badge", searchZones = "the tracker's own search",
	questHover = "a quest under the mouse", alwaysShowIcons = "the title bar under the mouse", superFocus = "the title bar under the mouse",
	animSpeed = "how it all moves", effect = "a moving scene", effectPlace = "a moving scene", effectStrength = "a moving scene",
	backgroundSpeed = "a moving picture", focusEffect = "it plays once", zoneLanguage = "the game's names, which are made up here",
	headMap = "the game's maps, of which there are none here", questMap = "the game's maps, of which there are none here",
}
-- What is tried on the real tracker, since the one in the window can't show it.
local LIVE = { scale = true, width = true, maxHeight = true, autoHeight = true }
-- What a setting changes with it, on purpose.
local ALONG = { fontSize = { zoneSize = true }, superFocus = { focusQuest = true } }

------------------------------------------------------------------------------------------------------------------------
-- The window's own tracker, as something to compare
------------------------------------------------------------------------------------------------------------------------
local LISTS = { "color", "solid", "tinted", "shades", "font", "shadow", "shift" }
local function Places(piece)
	local words = {}
	for point, at in pairs(piece.points) do
		words[#words + 1] = point .. tostring(at[3]) .. " " .. tostring(at[4]) .. " " .. tostring(at[5])
	end
	return table.concat(words, " ")
end

-- Every picture and text on it that shows, with where it is and its colours; but for what moves by itself (Media\Fx...).
local function Picture(W)
	local stage = W.O.sample.window
	local on = W.on or { is = { [stage] = true }, upTo = 0 } -- what is on it, as far as looked
	W.on = on
	for index = on.upTo + 1, #W.made do
		local piece = W.made[index]
		if on.is[rawget(piece, "parent") or 0] and (piece.isFrame or piece.kind == "Texture" or piece.kind == "FontString") then
			on.is[piece] = true
			on[#on + 1] = piece
		end
	end
	on.upTo = #W.made
	local seen, places, out = { [stage] = 1 }, { [stage] = "" }, {}
	for index, piece in ipairs(on) do
		local under = rawget(piece, "parent")
		local alpha = piece.shown and seen[under] and seen[under] * piece:GetAlpha() or 0
		if piece.isFrame then
			seen[piece], places[piece] = alpha > 0.004 and alpha or nil, alpha > 0.004 and places[under] .. Places(piece) or nil
		elseif alpha > 0.004 and (piece.solid or piece.tinted or {})[4] ~= 0 and not (piece.file and tostring(piece.file):find("\\Fx")) then
			local words = { piece.text, tostring(piece.file), piece.wide or 0, piece.tall or 0, ("%.2f"):format(alpha), places[under], Places(piece) }
			for _, list in ipairs(LISTS) do
				for _, value in ipairs(rawget(piece, list) or {}) do
					words[#words + 1] = type(value) == "number" and ("%.3f"):format(value) or tostring(value)
				end
			end
			out[index] = table.concat(words, " ")
		end
	end
	out.scale = tostring(W.O.sample.scale)
	return out
end

-- What differs between two of them; `moving` is what does so by itself.
local function Differs(one, other, moving)
	for _, pair in ipairs({ { one, other }, { other, one } }) do
		for index, words in pairs(pair[1]) do
			if pair[2][index] ~= words and not (moving and moving[index]) then
				return true
			end
		end
	end
	return false
end

------------------------------------------------------------------------------------------------------------------------
-- A window where no line waits for another, and going through its lines
------------------------------------------------------------------------------------------------------------------------
local NOTHING = { settings = {}, themes = {} } -- as Q.ChangedSince has it

local function Ready(theme)
	local W = Window({ schema = TEST.Q.SCHEMA, theme = theme, bars = true, showUntracked = true, party = true, animSpeed = "snappy" })
	if theme == "original" then
		W.client.SetAll({ titleStyle = "band", effect = "none", showHeadMap = true, showQuestMap = true }) -- a style that has a colour
	else
		W.client.SetAll({ backdrop = true, background = theme == "framed" and "embers" or theme, border = true, effect = "none",
			framedTitle = "point", showHeadMap = true, showQuestMap = true }) -- with one on, what it is made of has a line too
	end
	W.Show()
	W.rate = 15 -- pictures a second: enough for all of it to settle, and there is much of it
	return W
end

-- Does visit(spec, row) for each line there is with this module, with its colours open. All that was changed there is
-- taken back after it.
local function EachLine(W, visit)
	local O, client, seen = W.O, W.client, {}
	for _, page in ipairs(O.PAGES) do
		local on = false
		for _, entry in ipairs(page.ids) do
			on = on or type(entry) == "string" and O.Applies(O.SETTINGS[entry], page)
		end
		if on then
			W.Page(page.id)
		end
		for _, entry in ipairs(on and page.ids or {}) do
			local spec, saved = O.SETTINGS[entry], W.real.Snapshot()
			if spec and spec.id:find("^effect.") then
				for _, one in ipairs(client.EFFECTS) do -- one that has it
					if not O.Applies(spec) and client.HasEffect(client.EFFECTS, one) and not W.Choice("effect", one.key).why then
						W.Click(W.Choice("effect", one.key))
						W.Click(O.bar.save) -- the line itself is the only change then
					end
				end
			end
			local row = spec and spec.kind ~= "button" and W.Row(spec.id)
			if spec and spec.id == "questMap" and client.PictureBehind() then -- waits for a background without a picture
				W.Page("background")
				if O.Applies(O.SETTINGS.background) then
					W.Click(W.Choice("background", "plain"))
					W.Click(O.bar.save)
				else
					client.Set("backdrop", false)
				end
				W.Page(page.id)
				row = W.Row(spec.id)
			end
			if row and O.Applies(spec) then
				if row.body and not row.body.always then
					W.Open(spec.id)
				end
				seen[spec.id] = true
				seen[#seen + 1] = spec.id
				visit(spec, row)
			end
			while W.CanUndo() do
				W.Undo()
			end
			saved = W.real.ChangedSince(saved)
			if saved then
				W.real.PutBack(saved)
				O.Refresh()
			end
		end
	end
	return seen
end

local function Choices(W, spec)
	local choices = {}
	for _, option in ipairs(W.O.Options(spec)) do
		choices[#choices + 1] = not option.alone and option[1] or nil
	end
	return choices
end

-- The least a slider goes to; a module can need more than what is saved, and it stands there then.
local function Least(W, spec)
	return type(spec.min) == "function" and W.In(spec.min) or spec.min
end

-- Changes a line to the next thing there is to choose; `press` is W.Click, or W.Tap for a controller. Returns what that is.
local function Next(W, spec, row, press)
	local now = W.O.Get(spec)
	if spec.kind == "switch" then
		press(row.pill)
		return not now
	elseif spec.kind == "slider" then
		now = math.max(now, Least(W, spec))
		local up = now < spec.max
		if press == W.Tap then
			press(up and row.more or row.less)
		else
			W.Step(spec.id, up and 1 or -1)
		end
		return tonumber(("%.2f"):format(now + (up and 1 or -1) * (spec.step or 1)))
	elseif spec.kind == "steps" then
		local choices, at = Choices(W, spec), nil
		for index, choice in ipairs(choices) do
			at = choice == now and index or at
		end
		local up = choices[at + 1] ~= nil
		press(row.signs[up and 2 or 1])
		return choices[at + (up and 1 or -1)]
	end
	for _, one in ipairs(row.tiles or row.body.squares or row.body.tiles) do
		local choice = one.choice == "own" and W.client.Own(spec.id) or one.choice
		if one.choice ~= "any" and choice ~= now then
			press(one)
			return choice
		end
	end
end

-- The saved settings that differ from what they were, by their keys; those of a theme that isn't on as "theme key".
local function Changed(W, before)
	local client, keys = W.client, {}
	local was = client.ChangedSince(before) or NOTHING
	for key in pairs(was.settings) do
		keys[key] = true
	end
	for theme, entry in pairs(was.themes) do
		local old, new = entry and entry.changes or {}, client.db.themes[theme] and client.db.themes[theme].changes or {}
		for _, pair in ipairs({ { old, new }, { new, old } }) do
			for key, value in pairs(pair[1]) do
				if pair[2][key] ~= value then
					keys[theme == client.ThemeKey() and key or theme .. " " .. key] = true
				end
			end
		end
	end
	return keys
end

------------------------------------------------------------------------------------------------------------------------
-- By hand
------------------------------------------------------------------------------------------------------------------------
local tried = {}
for _, info in ipairs(TEST.Q.THEMES) do
	local theme = info.key
	local W = Ready(theme)
	local O, client = W.O, W.client
	local wrong = {}
	local function Wrong(kind, spec, what)
		wrong[kind] = wrong[kind] or {}
		table.insert(wrong[kind], spec.id .. (what ~= nil and " (" .. tostring(what) .. ")" or ""))
	end
	local applied, late, apply = 0, 0, client.Apply
	client.ready = true
	client.Apply = function(...)
		applied = applied + 1
		apply(...)
		if client.Tracker.IsDirty() then
			late = late + 1
		end
	end
	local lines = EachLine(W, function(spec, row)
		tried[spec.id] = true
		local before, was, real = client.Snapshot(), O.Get(spec), W.real.Snapshot()
		local function Saved() -- how the real tracker has it
			local value
			client.WithSaved(client.ThemeKey(), function()
				value = O.Get(spec)
			end)
			return value
		end
		W.Off()
		W.Settle()
		local still = Picture(W)
		W.Settle(0.3)
		local picture, moving = Picture(W), {}
		for index, words in pairs(picture) do
			moving[index] = still[index] ~= words or nil
		end

		applied = 0
		local chosen = Next(W, spec, row, W.Click)
		W.Off()
		W.Settle()
		if O.Get(spec) ~= chosen then
			Wrong("saved", spec, tostring(O.Get(spec)) .. " for " .. tostring(chosen))
		end
		local keys = { preset = true } -- the name of the sizes and gaps goes by what they are
		for _, key in ipairs(spec.keys) do
			keys[key] = true
		end
		for key in pairs(Changed(W, before)) do
			if not keys[key] and not (ALONG[spec.id] or {})[key] then
				Wrong("more", spec, key)
			end
		end
		if W.Last() ~= O.ChangeInWords(spec) or not W.Last():find(spec.long .. ", ", 1, true) then
			Wrong("words", spec, W.Last())
		end
		local seen = Differs(picture, Picture(W), moving)
		local changed = client.Snapshot()
		if spec.id == "completeOrder" and not seen then -- the finished one is the last already: on to the top (for Undo all of it is one change)
			W.Click(row.signs[1])
			W.Click(row.signs[1])
			seen = Differs(picture, Picture(W), moving)
		end
		if not seen and not ELSEWHERE[spec.id] then
			Wrong("seen", spec)
		end
		if LIVE[spec.id] then
			if applied == 0 or W.real.db[spec.id] ~= chosen or Saved() ~= was then
				Wrong("real", spec)
			end
		elseif applied > 0 or W.real.ChangedSince(real) or Saved() ~= was then
			Wrong("real", spec, applied)
		end

		chosen = O.Get(spec)
		if O.bar.title.text ~= "1 change is not on your tracker yet" and O.bar.title.text ~= "1 change is not saved yet"
			or not O.bar.line.text:find(spec.long, 1, true) then
			Wrong("bar", spec, O.bar.title.text .. " / " .. O.bar.line.text)
		end

		-- Undo takes it back, and Redo makes it again.
		local made = client.Snapshot()
		applied = 0
		W.Undo()
		W.Off()
		W.Settle()
		if client.ChangedSince(before) or W.real.ChangedSince(real) or O.Get(spec) ~= was or (applied > 0) ~= (LIVE[spec.id] or false) or O.AnyUnsaved() then
			Wrong("undo", spec, O.Get(spec))
		end
		if Differs(picture, Picture(W), moving) then
			Wrong("back", spec)
		end
		if not W.CanRedo() then
			Wrong("redo", spec, "can't")
		end
		W.Redo()
		if client.ChangedSince(made) or O.Get(spec) ~= chosen or W.CanRedo() or not W.CanUndo() then
			Wrong("redo", spec, O.Get(spec))
		end

		-- Saved, the real tracker has just that, and it can't be taken back.
		applied = 0
		W.Click(O.bar.save)
		if Saved() ~= chosen or applied ~= 1 or O.AnyUnsaved() or client.ChangedSince(made) or row.back:IsVisible() or W.CanUndo() or W.CanRedo() then
			Wrong("save", spec, tostring(Saved()) .. " for " .. tostring(chosen) .. ", drawn " .. applied)
		end
		W.real.PutBack(W.real.ChangedSince(real) or NOTHING)
		O.Refresh()
		W.Settle()

		-- The arrow after its name: there while the setting isn't saved, with what is.
		do
			client.PutBack(client.ChangedSince(changed) or NOTHING)
			O.Refresh()
			W.Settle()
			local shows = row.back:IsVisible()
			if not shows or not O.IsUnsaved(spec) then
				Wrong("arrow", spec, "not there")
			else
				W.Click(row.back)
				if row.back:IsVisible() or O.Get(spec) ~= was or O.AnyUnsaved() then
					Wrong("arrow", spec, "goes back to " .. tostring(O.Get(spec)))
				end
				if W.Last() then
					Wrong("arrow", spec, W.Last())
				end
			end
			client.PutBack(client.ChangedSince(before) or NOTHING)
			W.In(O.Draw.Changed)
			W.Settle()
		end
	end)
	for _, kind in ipairs({ { "saved", "what is chosen is what is saved" }, { "more", "and nothing else is" }, { "words", "Undo says what it was" },
		{ "seen", "the tracker in the window shows it" }, { "real", "and the real one doesn't, but for its size" },
		{ "bar", "the bar names it" }, { "save", "saved, the real one has it, for good" }, { "undo", "Undo puts all of it back" },
		{ "back", "and that one is as it was" }, { "redo", "Redo makes it again" }, { "arrow", "the arrow after its name goes back to what is saved" } }) do
		check(("E1 %s: %s"):format(info.name, kind[2]), wrong[kind[1]] == nil, table.concat(wrong[kind[1]] or {}, ", "))
	end
	check("E1 " .. info.name .. ": nothing was left out", #lines >= 55, #lines)
	check("E1 " .. info.name .. ": the real tracker is drawn in the same moment, frame and list together", late == 0, late)
end
local left = {}
for id, spec in pairs(TEST.Q.Options.SETTINGS) do
	left[#left + 1] = not tried[id] and spec.kind ~= "button" and id or nil
end
check("E2 every setting was tried", #left == 0, table.concat(left, " "))

------------------------------------------------------------------------------------------------------------------------
-- Every choice, and both ends of every slider
------------------------------------------------------------------------------------------------------------------------
-- What there is to choose from: a choice that goes missing takes the tracker of whoever has it to another. Those of a theme are for that
-- theme only (test_theme.lua, test_effects.lua, test_styles.lua).
do
	local CHOICES = {
		borderFinish = "none polished silver aged dark", titleIcons = "polished soft run", framedFill = "stone slate faction", zoneStyle = "sunken flat", textEdge = "game shadow outline", titleEdge = "game shadow outline", zoneEdge = "game shadow outline",
		levels = "none level type", questHover = "words edge band card", poiStyle = "game button glyph",
		titleStyle = "line short band scroll pressed",
		titleColor = "natural dark light brown bronze charcoal slate night teal moss wine plum faction",
		badgeStyle = "pill chip solid rim split plain", partyStyle = "icon text", preset = "comfortable compact custom", questSort = "none easy hard",
		completeOrder = "top none bottom", untrackedMarker = "outline dot eye dim none", animSpeed = "off snappy smooth",
	}
	local wrong = {}
	for id, wanted in pairs(CHOICES) do
		local choices = {}
		for index, option in ipairs(TEST.Q.Options.Options(TEST.Q.Options.SETTINGS[id])) do
			choices[index] = option[1]
		end
		wrong[#wrong + 1] = table.concat(choices, " ") ~= wanted and id .. ": " .. table.concat(choices, " ") or nil
	end
	check("E3 all of the choices are there", #wrong == 0, table.concat(wrong, ", "))
end

for _, info in ipairs(TEST.Q.THEMES) do
	local W = Ready(info.key)
	local O, client, wrong, count = W.O, W.client, {}, 0
	EachLine(W, function(spec, row)
		local before, was = client.Snapshot(), O.Get(spec)
		local function Took(choice)
			count = count + 1
			if O.Get(spec) ~= choice then
				wrong[#wrong + 1] = spec.id .. ": " .. tostring(O.Get(spec)) .. " for " .. tostring(choice)
			end
		end
		if spec.kind == "slider" then
			for _, x in ipairs({ -500, 5000 }) do -- as far as the hand goes
				W.hand.x = x
				W.Click(row.slider)
				local least = Least(W, spec)
				Took(x > 0 and spec.max or was < least and was or least) -- it stands there already
			end
			W.Click(row.edit.parent)
			row.edit:SetText(spec.format and "77 %" or tostring(spec.max - 1))
			row.edit.keep = true
			row.edit:ClearFocus()
			W.Settle()
			Took(spec.format and 0.77 or spec.max - 1)
		elseif spec.kind == "steps" then
			local choices = Choices(W, spec)
			for _ = 1, #choices do
				W.Click(row.signs[1])
			end
			for index, choice in ipairs(choices) do
				Took(choice)
				W.Click(row.signs[index < #choices and 2 or 1])
			end
		elseif spec.kind == "pictures" then
			local choices = Choices(W, spec)
			for index = #choices - 1, 1, -1 do -- and back again: from each to the one on its other side
				choices[#choices + 1] = choices[index]
			end
			for _, choice in ipairs(choices) do
				local tile = W.Choice(spec.id, choice)
				if not tile.why then
					W.Click(tile)
					Took(choice)
				end
			end
		end
		while client.ChangedSince(before) and W.CanUndo() do
			W.Undo()
		end
		if client.ChangedSince(before) then
			wrong[#wrong + 1] = spec.id .. " isn't back"
		end
	end)
	check("E3 " .. info.name .. ": every choice can be taken, sliders go to both ends and take a number", #wrong == 0 and count > 100,
		count .. ": " .. table.concat(wrong, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- Without a mouse: a controller's cursor comes to things and clicks them, and no button goes down
------------------------------------------------------------------------------------------------------------------------
do
	local W = Ready("thunder")
	local O, wrong = W.O, {}
	W.Gamepad()
	EachLine(W, function(spec, row)
		local before = W.client.Snapshot()
		if row.frame then
			W.On(row.frame)
			W.Settle(0.3)
			local more = type(spec.more) == "function" and spec.more() or type(spec.more) == "string" and spec.more or nil
			more = more and (row.cell and O.Line(spec) .. ". " or "") .. more
			more = more or row.brief and O.Line(spec) or O.PAGE[select(2, O.Showing())].group == "tracker" and "A preview, shown with Thunder Bluff" or "A preview. Click a part to change it"
			if row.under and not row.cell and row.under.text ~= (row.half and spec.short or O.Line(spec)) or W.Hint() ~= more or #more > 60 then -- longer ones run into the page's own line
				wrong[#wrong + 1] = spec.id .. " says " .. (row.under and row.under.text or "nothing") .. " and " .. W.Hint()
			end
		end
		local chosen = Next(W, spec, row, W.Tap)
		if O.Get(spec) ~= chosen then
			wrong[#wrong + 1] = spec.id .. " is " .. tostring(O.Get(spec)) .. " for " .. tostring(chosen)
		end
		W.Tap(O.bar.undo)
		if W.client.ChangedSince(before) then
			wrong[#wrong + 1] = spec.id .. " isn't back"
		end
	end)
	check("E4 a controller can do all of it, and is told what each is for", #wrong == 0, table.concat(wrong, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- What the window's own tracker doesn't show
------------------------------------------------------------------------------------------------------------------------
do -- the real one's size
	local W = Ready("original")
	local client, O = W.client, W.O
	client.Frame.Create()
	local host = W.named.CleanQuestTrackerFrame
	host.GetTop = function() return 1000 end
	client.ready = true
	local function Is()
		client.Apply(true)
		client.Frame.SetContent(200, 3)
		W.Settle(1)
		return ("%d %d %g"):format(host.wide, math.floor(host.tall + 0.5), host.scaled)
	end
	W.Page("size")
	W.Click(W.Row("autoHeight").pill)
	local seen = { Is() }
	for index, id in ipairs({ "width", "maxHeight", "scale" }) do
		W.Step(id, 1)
		seen[index + 1] = Is()
	end
	W.Click(W.Row("autoHeight").pill)
	seen[5] = Is()
	for _ = 1, 4 do
		W.Undo()
	end
	seen[6] = Is()
	check("E5 the real tracker is as wide, as tall and as large as it says, and back with Undo", table.concat(seen, ", ")
		== "320 520 1, 321 520 1, 321 521 1, 321 521 1.01, 321 235 1.01, 320 520 1", table.concat(seen, ", "))

	-- The background in the window goes with the hand while a slider is held, between the steps too.
	W.Module("framed")
	client.SetAll({ backdrop = true, background = "plain", border = true })
	O.Refresh()
	W.Page("background")
	local slider, drawn, between, painted = W.Row("opacity").slider, {}, 0, 0
	local panel = O.sample.DrawPanel
	O.sample.DrawPanel = function(...)
		painted = painted + 1
		return panel(...)
	end
	W.hand.x = slider:GetLeft() + 20
	W.Down(slider)
	for step = 1, 4 do
		W.hand.x = W.hand.x + 5.3
		W.Settle(0.1)
		drawn[step] = client.Get("opacity") * 100
		between = between + (drawn[step] > (drawn[step - 1] or 0) and drawn[step] % 1 > 0.001 and 1 or 0)
	end
	W.Up()
	check("E5b the background follows a slider that is held, also between two steps, and settles on one", between >= 3 and painted >= 4
		and math.abs(client.Get("opacity") * 100 % 1) < 0.001, painted .. ": " .. table.concat(drawn, " "))
end

do -- while a slider is dragged: at once in the window; and the real one, for its size, as often as it can be without the hand waiting for it
	local W = Ready("thunder")
	local client, O = W.client, W.O
	client.ready = true
	W.rate = 60
	local slider, key, applied, apply = nil, nil, 0, client.Apply
	local function Of(page, id)
		W.Page(page)
		slider, key = W.Row(id).slider, id
	end
	Of("size", "width")
	client.Apply = function(...)
		applied = applied + 1
		return apply(...)
	end
	local function Drag(work)
		W.env.WOW.work = work
		W.hand.x = slider:GetLeft() + 10
		W.Down(slider)
		W.Settle(0.2)
		applied = 0
		local steps, last = 0, nil
		for _ = 1, 60 do
			W.hand.x = W.hand.x + (slider:GetWidth() - 20) / 60
			W.Settle(1 / 60)
			steps = steps + (client.Get(key) ~= last and 1 or 0)
			last = client.Get(key)
		end
		local during = applied
		W.Up()
		W.Settle(0.3)
		return steps, during
	end
	local steps, quick = Drag(0)
	local _, slow = Drag(100) -- ms, far more than any list takes, for these steps to come sooner
	W.env.WOW.work = 0
	check("E5d a slider that is dragged draws the real tracker at each step when that is quick, and seldom when it is slow", steps >= 14
		and quick >= steps - 1 and slow >= 3 and slow <= steps / 2, steps .. " " .. quick .. " " .. slow)
	Of("spacing", "questGap")
	local moved, never = Drag(0)
	check("E5f and never for what is only in the window", moved >= 14 and never == 0 and applied == 0, moved .. " " .. never)
	W.Step("questGap", -1)
	applied = 0
	W.Settle(0.5)
	check("E5e and nothing is left to draw after a click", applied == 0 and not client.Tracker.IsDirty(), applied)
end

-- How many animations run on the window's own tracker.
local function Running(W)
	local count = 0
	for _, piece in ipairs(W.made) do
		local under = rawget(piece, "state") == "playing" and piece
		while under and under ~= W.O.sample.window do
			under = rawget(under, "parent")
		end
		count = count + (under and 1 or 0)
	end
	return count
end
do -- what is only there under the mouse
	local W = Ready("thunder")
	local O, wrong = W.O, {}
	W.client.Set("questHover", "card")
	O.Refresh()
	for id, page in pairs({ questHover = "text", alwaysShowIcons = "top" }) do
		W.Page(page)
		W.Off()
		W.Settle()
		local picture = Picture(W)
		W.On(W.Row(id).frame)
		W.Settle()
		local lit = Differs(picture, Picture(W)) and (id ~= "questHover" or O.sample.light and O.sample.light:GetAlpha() == 1)
		W.Off()
		W.Settle()
		wrong[#wrong + 1] = (not lit or Differs(picture, Picture(W))) and id or nil
	end
	check("E5c pointing at a line shows what is only there under the mouse, and it goes again", #wrong == 0, table.concat(wrong, " "))
end
do -- a moving picture
	local wrong = {}
	for _, background in ipairs({ "embers", "stardust" }) do
		local W = Ready("framed")
		W.real.Set("background", background)
		W.O.Refresh()
		W.Settle(1)
		local moving, seen = Running(W), {}
		W.O.Toggle()
		W.Settle()
		seen[1] = Running(W) == 0
		W.O.Toggle()
		W.Settle()
		seen[2] = Running(W) == moving
		W.Page("general")
		W.Click(W.Row("animSpeed").signs[1])
		seen[3] = W.client.db.animSpeed == "off" and Running(W) == 0
		W.Click(W.O.bar.save)
		W.O.Toggle()
		W.Settle()
		W.O.Toggle()
		W.Settle()
		seen[4] = Running(W) == 0
		W.Click(W.Row("animSpeed").signs[2])
		seen[5] = Running(W) == moving
		W.Page("background")
		W.client.Set("backgroundSpeed", 0)
		W.O.Refresh()
		W.Settle()
		seen[6] = Running(W) == 0
		for index = 1, 6 do
			wrong[#wrong + 1] = (moving == 0 or not seen[index]) and background .. " " .. index or nil
		end
	end
	check("E6 a moving picture moves there while the window is open, also the second time, and stands still with Animations Off", #wrong == 0,
		table.concat(wrong, ", "))
end
do -- a moving scene, and what plays on a quest
	local W = Ready("darnassus")
	local O, client = W.O, W.client
	W.Page("background")
	W.Click(W.Choice("effect", "wisp"))
	W.Click(O.bar.save)
	W.Off()
	W.Settle()
	local stage, seen = O.sample.dress.top.stage, {}
	local function Moves()
		local from = stage.time
		W.Settle(0.5)
		return stage.time ~= from
	end
	seen[1] = Moves()
	O.Toggle()
	W.Settle()
	seen[2] = not Moves()
	O.Toggle()
	W.Settle()
	seen[3] = Moves()
	W.Page("general")
	W.Click(W.Row("animSpeed").signs[1])
	seen[4] = not Moves()
	W.Undo()
	seen[5] = Moves()
	W.Page("icons")
	local star = W.Choice("focusEffect", "star")
	W.Off()
	W.Settle(3)
	W.Click(star)
	W.Settle(0.1)
	seen[6] = O.sample.focus and O.sample.focus:Playing() and true or false
	W.Off()
	W.Settle(4)
	seen[7] = not O.sample.focus:Playing()
	local wrong = {}
	for index = 1, 7 do
		wrong[#wrong + 1] = not seen[index] and index or nil
	end
	check("E6b so does a moving scene, and an effect on a quest plays once as it is chosen", #wrong == 0 and client.Get("focusEffect") == star.choice,
		table.concat(wrong, " "))
end

do -- a scene goes on where it was as it is put in front of the words
	local W = Ready("thunder")
	W.client.Set("effect", "grass")
	W.O.Refresh()
	W.Page("background")
	W.Off()
	W.Settle(2)
	local sample = W.O.sample.dress.top
	local time = sample.stage.time
	W.Click(W.Row("effectPlace").pill)
	check("E6c a scene goes on where it was as it is put in front of the words", sample.stage.front and sample.share == 1 and time > 1
		and sample.stage.time >= time, ("%s %.2f %.2f %.2f"):format(tostring(sample.stage.front), sample.share, time, sample.stage.time))
end

------------------------------------------------------------------------------------------------------------------------
-- Numbers at their ends, and settings that two saved ones stand behind
------------------------------------------------------------------------------------------------------------------------
do
	local W = Ready("thunder")
	local O, client, db = W.O, W.client, W.client.db
	client.ApplyPreset("compact")
	O.Refresh()
	W.Page("spacing")
	local row, before = W.Row("questGap"), client.Snapshot()
	local shown = row.value.text
	check("E7 a theme shows Compact's own number, and nothing holds it higher", shown == "2", shown)
	local slider = row.slider
	W.hand.x = 5000
	W.Click(slider)
	local most = client.Get("questGap")
	W.hand.x = -5000
	W.Click(slider)
	check("E7a and it goes from 0 to 20", most == 20 and client.Get("questGap") == 0, most .. " " .. client.Get("questGap"))
	before = client.Snapshot()
	W.Step("questGap", -1)
	check("E7d at its end - does nothing", client.Get("questGap") == 0 and not client.ChangedSince(before), client.Get("questGap"))
	client.Set("zoneGap", 0)
	check("E7b and Undo says what the slider does", O.InWords(O.SETTINGS.zoneGap) == "4", O.InWords(O.SETTINGS.zoneGap))
	client.Set("poiSize", 40)
	O.Refresh()
	W.Page("spacing")
	W.Step("questGap", 1)
	check("E7c with big icons its first step already does something", client.Get("questGap") == 1 and W.In(client.Frame.ThemeSpacing).quest == 1, client.Get("questGap"))
end
do
	local W = Ready("original")
	local O, client, db = W.O, W.client, W.client.db
	local dark = O.SETTINGS.opacity
	client.SetAll({ background = "plain", opacity = 0.2 })
	O.Refresh()
	local plain = O.IsUnsaved(dark)
	O.PutBackSaved(dark)
	check("E8 Opacity is one setting for Plain dark and one for pictures: both go back", plain and not O.IsUnsaved(dark) and db.background == "plain"
		and db.opacity == client.defaults.opacity and db.pictureOpacity == client.defaults.pictureOpacity, tostring(plain) .. " " .. db.opacity)

	client.SetTheme("thunder")
	client.SetAll({ effect = "grass", effectPlace = "front" })
	client.Set("effect", client.Own("effect"))
	O.Refresh()
	local changed, one = O.IsModuleChanged("thunder"), #O.Unsaved("thunder")
	O.ResetModule()
	client.Set("effect", "grass")
	check("E8b a change without a line now is counted too, and doesn't come up again after the module was reset", changed and one == 1
		and client.Get("effectPlace") == "behind" and #O.Unsaved("thunder") == 0, tostring(changed) .. " " .. one .. " " .. #O.Unsaved("thunder"))
end

-- A choice that waits for something else (`blocks`): Spyglass and Undiscovered need the zone's map.
do
	local W = Ready("adventurer")
	local O, client = W.O, W.client
	client.SetAll({ effect = "gryphon", showQuestMap = false })
	W.Page("background")
	O.Refresh()
	W.Settle()
	local spyglass, line = W.Choice("effect", "spyglass"), W.Row("effect").under
	W.On(spyglass.lock)
	W.Settle(0.5)
	local says, tried = W.Hint(), W.In(client.Frame.EffectOn)
	local dim, words, link = spyglass.face:GetAlpha() < 0.5, W.Text("Requires zone maps turned on"), W.Text("Turn them on")
	check("E9 it is dimmed and says why under the mouse, and isn't tried", dim and words and link and says == "Requires zone maps turned on"
		and tried.key == "gryphon", says)
	W.Click(spyglass.lock)
	W.Settle(1)
	local on, took = client.Get("showQuestMap"), client.Get("effect")
	O.Undo()
	W.Settle(2)
	check("E9a a click switches the maps on and takes it, and one Undo puts both back", on and took == "spyglass" and not client.Get("showQuestMap")
		and client.Get("effect") == "gryphon" and spyglass.lock:IsShown(), tostring(on) .. " " .. took)
	W.On(W.Choice("effect", "gryphon"))
	W.Key("RIGHT")
	check("E9b the arrow keys stop at none of them", client.Get("effect") == "gryphon", client.Get("effect"))
	W.Key("LEFT")
	local before = client.Get("effect")
	W.Off()
	client.SetAll({ showQuestMap = true })
	O.Refresh()
	W.Settle()
	local clear = spyglass.face:GetAlpha() == 1 and not spyglass.lock:IsShown()
	W.Click(spyglass)
	check("E9c with zone maps on it can be taken", before == "compass" and clear and client.Get("effect") == "spyglass" and W.In(client.Frame.EffectOn) ~= nil, before)
	client.SetAll({ showQuestMap = false })
	O.Refresh()
	W.Settle()
	check("E9d with them off again it stays chosen, waits and says so under the name; its own settings go", client.Get("effect") == "spyglass"
		and W.In(client.Frame.EffectOn) == nil and line.text == "Requires zone maps turned on" and not O.Applies(O.SETTINGS.effectStrength), line.text)
	client.Set("grouping", false)
	O.Refresh()
	check("E9e without zones it says that", line.text == "Requires quests grouped by zone", line.text)
	W.Click(spyglass.lock)
	W.Settle(1)
	check("E9f and leads there, to another page", O.PAGE[O.page].has.grouping and W.Row("grouping").frame:IsVisible(), tostring(O.page))
	client.SetAll({ grouping = true, focusEffect = "none" })
	W.Page("icons")
	W.Click(W.Choice("focusEffect", "pin").lock)
	W.Settle(1)
	check("E9g Pin drop needs them too, and its click does the same from Quest icons", O.page == "icons" and client.Get("showQuestMap")
		and W.In(client.FocusEffect).key == "pin", O.page)
end
