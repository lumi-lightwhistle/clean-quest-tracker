-- The settings window with a controller (UI/OptionsGamepad.lua): with the D-pad and A alone, all there is on every page can be come to and
-- used, a new setting as well without anything to do here; the game's frame manager has it back when it closes and before a fight, and nothing is asked
-- of the game in one. Where things are comes from their points (tests/window.lua, W.Rect).
local check, Q = TEST.check, TEST.Q
local ROOT = rawget(_G, "CQT_ROOT") or "."
local Window = dofile(ROOT .. "/tests/window.lua")
local KEYS = { "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT" }

local function Ready(theme)
	local W = Window({ schema = Q.SCHEMA, theme = theme, bars = true, party = true, showUntracked = true, animSpeed = "snappy" })
	W.Manager()
	W.rate = 15
	W.O.Toggle()
	W.Settle()
	return W, W.O, W.O.pad
end

------------------------------------------------------------------------------------------------------------------------
-- Every page: from its name in the list, everywhere the D-pad goes
------------------------------------------------------------------------------------------------------------------------
do
	local W, O, pad = Ready("thunder")
	local total, lost, stuck = 0, {}, {}
	local function To(stop, page, offset)
		W.In(function()
			O.Motion.Still(page.Roll, page, page.to - offset, 1)
		end)
		W.Settle(0.2)
		W.In(function()
			pad.Take(stop)
		end)
		W.Settle(0.1)
		return pad:State() == stop
	end
	for _, info in ipairs(O.PAGES) do
		local used = false
		for _, id in ipairs(info.ids) do
			used = used or O.Applies(O.SETTINGS[id])
		end
		if used then
			W.Module("thunder")
			W.Page(info.id)
			W.Settle(0.5)
			local page, start = O.Showing(), O.items[info.id].button
			local all = {}
			repeat -- all there is on it, from its top to its foot
				local foot = page.to >= page.range
				for _, stop in ipairs(pad:Stops()) do
					all[stop] = true
				end
				W.In(function()
					page:Roll(-1)
				end)
				W.Settle(0.2)
			until foot
			local offsets, queue = { [start] = 0 }, { start }
			local at = 1
			while queue[at] do
				for _, key in ipairs(KEYS) do
					if To(queue[at], page, offsets[queue[at]]) then
						W.Pad(key, 0.05)
						local stop = pad:State()
						if stop and not offsets[stop] then
							offsets[stop], queue[#queue + 1] = page.to, stop
						end
					else
						stuck[#stuck + 1] = info.id
					end
				end
				at = at + 1
			end
			for stop in pairs(all) do
				total = total + 1
				if not offsets[stop] then
					local left, bottom = W.Rect(stop)
					lost[#lost + 1] = ("%s %d, %d"):format(info.id, left, bottom)
				end
			end
		end
	end
	check("PAD1 the D-pad comes to all there is on every page", #lost == 0 and #stuck == 0 and total > 800,
		total .. ": " .. table.concat(lost, "; ") .. " " .. table.concat(stuck, " "))
end

------------------------------------------------------------------------------------------------------------------------
-- What the buttons do
------------------------------------------------------------------------------------------------------------------------
do
	local W, O, pad = Ready("thunder")
	local client = W.client
	local current, focused, spot = pad:State()
	check("PAD2 the window has the D-pad as it opens, on the name of the page it is on", W.held[1] == pad and focused
		and current == O.items.general.button and W.target == spot)
	local left, bottom, wide, tall = W.Rect(current)
	local a, b, c, d = W.Rect(spot)
	check("PAD3 the game's cursor lies there", a == left and b == bottom and c == wide and d == tall)
	W.Page("background")
	W.Page("spacing")
	check("PAD4 the game never looks the window over, however much is made in it", W.looked == 0, W.looked)

	local function Take(stop)
		W.In(function()
			pad.Take(stop)
		end)
		W.Settle(0.3)
	end
	-- A switch, twice at once: there is no mouse to wait for.
	W.Page("sorting")
	local row = W.Row("currentFirst")
	Take(row.frame)
	local before = client.Get("currentFirst")
	local passed = W.Pad("PAD1")
	local once = client.Get("currentFirst")
	W.Pad("PAD1")
	check("PAD5 A turns a switch, and again at once, and the game doesn't get it too", not passed and once ~= before
		and client.Get("currentFirst") == before)
	check("PAD6 what the window has no use for goes on to the game", W.Pad("PADLSHOULDER") and W.Pad("PAD2"))
	W.Settle(0.1)
	check("PAD7 and the frame lets presses go on again after", pad.passes == true)

	-- A slider's sign, held.
	W.Page("size")
	row = W.Row("scale")
	Take(row.more)
	before = client.Get("scale")
	W.Pad("PAD1", 0.1)
	once = client.Get("scale")
	W.Pad("PAD1", 1)
	local held = client.Get("scale")
	W.Settle(0.5)
	check("PAD8 a slider goes on while A is held on its sign, and stops as it is let go", once > before and held > once + 2 * (once - before)
		and client.Get("scale") == held, before .. " " .. once .. " " .. held)
	W.Undo()
	check("PAD22 one Undo takes back all that one hold did", client.Get("scale") <= once, client.Get("scale"))

	-- Held, the D-pad goes on, and the page with it.
	W.Page("icons")
	local page = O.Showing()
	Take(O.items.spacing.button) -- of the column beside it
	W.Pad("PADDRIGHT")
	W.Pad("PADDDOWN", 3)
	check("PAD9 the D-pad goes on while it is held, and the page follows", page.to > 0 and page.offset == page.to, page.to)

	-- A part of the tracker in the window: its page opens and the cursor is on what was asked for.
	W.Page("general")
	local part
	for _, stop in ipairs(pad:Stops()) do
		part = stop.key == "colorTitle" and stop or part
	end
	Take(part)
	W.Pad("PAD1")
	W.Settle(1)
	local on = pad:State()
	while on and on ~= W.Row("colorTitle").frame and on ~= (W.Row("colorTitle").body or {}).frame do
		on = on:GetParent()
	end
	check("PAD20 A on a part of the tracker goes to its setting", select(2, O.Showing()) == O.PARTS.colorTitle.page and on ~= nil,
		select(2, O.Showing()))

	-- A list of choices has the D-pad while it is open.
	W.Page("sorting")
	row = W.Row("questSort")
	local list = row.list
	Take(list)
	W.Pad("PAD1")
	local popup = W.held[2]
	local away = not select(2, pad:State())
	W.In(function()
		popup:Hide()
		if W.held[2] then -- the game does this as a popup goes
			W.env.GamepadMode.FrameControlsManager:HandlePopupHide(popup)
		end
	end)
	W.Settle()
	check("PAD21 a list of choices takes the D-pad, and it comes back to where it was", popup ~= nil and popup ~= pad and away
		and select(2, pad:State()) and pad:State() == list)

	if O.bar.discard:IsVisible() then
		W.Click(O.bar.discard)
	end
	W.Settle(8) -- the bar stays a little, for its Redo
	-- From the names of the pages to the top of the page, and from its last line to the bar, never back to the names.
	W.Page("sorting")
	W.In(function()
		O.Showing():Roll(20)
	end)
	Take(O.items.sorting.button)
	W.Pad("PADDRIGHT")
	local first = pad:State()
	local inside = first
	while inside and inside ~= W.Row("questSort").frame do
		inside = inside:GetParent()
	end
	local last = W.Row("alsoHere").frame
	Take(last)
	W.Pad("PADDDOWN")
	local stays = pad:State() == last
	W.Pad("PAD1")
	W.Settle(0.5)
	W.Pad("PADDDOWN")
	local foot = pad:State()
	check("PAD23 a page is come to at its top, and left at its foot only for the bar", inside ~= nil and stays
		and (foot == O.bar.undo or foot == O.bar.discard or foot == O.bar.save),
		tostring(inside ~= nil) .. " " .. tostring(stays) .. " " .. tostring(first and first.kind) .. " " .. tostring(foot and foot.kind))
	W.Undo()

	-- Something to type in.
	Take(O.box.edit)
	W.Pad("PAD1")
	local typing = O.box.edit:HasFocus()
	pad.SmartNavigationCloseHandler(pad)
	local out, open = not O.box.edit:HasFocus(), O.box.edit:IsVisible()
	W.Pad("PAD1")
	W.Pad("PADDDOWN")
	check("PAD10 A types in the search box; B and the D-pad leave it", typing and out and open and not O.box.edit:HasFocus() and pad:State() ~= O.box.edit)

	-- What it is on goes: it lands on something else.
	W.Page("general")
	W.Page("sorting")
	W.Settle()
	local stops = {}
	for _, stop in ipairs(pad:Stops()) do
		stops[stop] = true
	end
	check("PAD11 on a page that went it isn't left behind", stops[pad:State()] == true)
end

------------------------------------------------------------------------------------------------------------------------
-- The question about what isn't saved, a fight, and closing
------------------------------------------------------------------------------------------------------------------------
do
	local W, O, pad = Ready("framed")
	W.Page("sorting")
	W.In(function()
		pad.Take(W.Row("currentFirst").frame)
	end)
	W.Settle(0.3)
	W.Pad("PAD1")
	pad.SmartNavigationCloseHandler(pad)
	W.Settle()
	local card = O.card
	local stops = pad:Stops()
	check("PAD12 B with something not saved asks, and the cursor is on what keeps it", card.on and pad:State() == card.keep and #stops == 3, #stops)
	W.Pad("PAD1")
	W.Settle()
	check("PAD13 answered, it is back where it was", not card.on and pad:State() == W.Row("currentFirst").frame)

	W.Fight(true)
	check("PAD14 a fight gives the D-pad back and has the game forget the frame", #W.held == 0 and W.known[pad] == nil and pad.padOn == false)
	W.Page("bars")
	W.Page("text")
	check("PAD15 the window goes on in a fight with nothing asked of the game", #W.refused == 0, table.concat(W.refused, ", "))
	W.Fight(false)
	check("PAD16 and has the D-pad again after", W.held[1] == pad and select(2, pad:State()) == true)

	W.Click(O.bar.discard)
	W.Settle()
	pad.SmartNavigationCloseHandler(pad)
	W.Settle()
	check("PAD17 B closes it, and the game has all of it back", #W.held == 0 and W.known[pad] == nil and pad.padOn == false and not select(2, pad:State()))
	O.Toggle()
	W.Settle()
	W.Fight(true)
	O.Toggle()
	W.Settle()
	W.Fight(false)
	check("PAD18 closed in a fight, nothing is asked then nor after", #W.refused == 0 and #W.held == 0, table.concat(W.refused, ", "))
end

------------------------------------------------------------------------------------------------------------------------
-- With a mouse
------------------------------------------------------------------------------------------------------------------------
do
	local W = Window({ schema = Q.SCHEMA })
	W.Show()
	local current, focused = W.O.pad:State()
	check("PAD19 without the gamepad interface none of it happens", not current and not focused and not W.O.pad.padOn)
end
