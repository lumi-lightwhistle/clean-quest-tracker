-- Clean Quest Tracker: the settings window with a controller, in the game's gamepad interface. The D-pad goes from one thing to the next,
-- A presses it, B closes the window.
--
-- What it can stop at is whatever takes a press (M.Watch in OptionsMotion.lua lists each as it is made), so a new setting needs nothing
-- here. Where the D-pad goes from there is worked out from where things are at that moment. On a button, `padSkip` leaves it out, `padWary`
-- keeps the cursor from coming to it by itself, `padRepeats` has it go on while A is held, and `padTypes` is something to type in.
--
-- The game's frame manager gets a frame of its own (`pad`) with a single button, which lies on whatever the cursor is on. So the game draws its
-- cursor there and sees to A and B's place among other windows, but never looks over the window's own frames: it would do so again for each
-- one that is made, which held the game up as a page was opened, and in a fight it is refused (docs/agents/quirks.md, Gamepad UI).
-- `pad` belongs to nothing and is never hidden, so the game has nothing to clean up in a fight either.

local _, Q = ...
local O, F = Q.Options, Q.Frame
local M = O.Motion

local WAYS = { PADDUP = { 0, -1 }, PADDDOWN = { 0, 1 }, PADDLEFT = { -1, 0 }, PADDRIGHT = { 1, 0 } }
local FIRST, NEXT = 0.4, 0.11 -- seconds: held down the D-pad goes on
local NEAR = 24 -- where the cursor is on something wide: at its left

-- `window`, and what is asked of it: how.page() is the open page, how.card the question over all of it, how.start() where the cursor starts,
-- how.line(id) the line of a setting, how.close() closes it.
function O.NewPad(window, how)
	-- Not O.CreateFrame: the game's own code hooks these two, and must find its own functions on them.
	local pad = CreateFrame("Frame")
	pad:SetAllPoints(window)
	pad:SetFrameStrata("DIALOG")
	local spot = CreateFrame("Button", nil, pad)
	spot:EnableMouse(false)
	local current -- what the cursor is on
	local at = {} -- where that was last: left, right, top, bottom, x, y
	local before -- what it was on as the question came
	local wanted -- the setting it goes to as soon as its line is there
	local focused = false

	--------------------------------------------------------------------------------------------------------------------
	-- What it can stop at
	--------------------------------------------------------------------------------------------------------------------
	local function Inside(frame, holder)
		while frame and frame ~= holder do
			frame = frame:GetParent()
		end
		return frame ~= nil
	end

	-- The part of the window it is on that is cut off at its edges (M.Area), if any.
	local function Area(stop)
		if stop.padArea == nil then
			local frame = stop
			while frame and not frame.padHolds do
				frame = frame:GetParent()
			end
			stop.padArea = frame and frame.padHolds or false
		end
		return stop.padArea
	end

	-- Whether something that takes the mouse away from it lies over it (M.Cover).
	local function Covered(stop)
		local frame = stop
		while frame and frame ~= window do
			for _, cover in ipairs(frame.padCovers or {}) do
				if cover ~= stop and cover:IsShown() and stop:GetFrameLevel() < cover:GetFrameLevel() then
					return true
				end
			end
			frame = frame:GetParent()
		end
		return false
	end

	local function Usable(stop)
		if not stop:IsVisible() or stop.padSkip or Inside(stop, how.card.over) ~= (how.card.on or false) then
			return false
		end
		local area = Area(stop)
		return not (area and area.page and area.page ~= how.page()) and not Covered(stop)
	end

	local function Enabled(stop)
		return not stop.IsEnabled or stop:IsEnabled() ~= false
	end

	-- Where it is, in the window's units, down from the top of the screen.
	local function Measure(stop, into)
		local left, bottom, wide, tall = stop:GetScaledRect()
		if not left then
			return nil
		end
		local scale = window:GetEffectiveScale()
		into.left, into.right, into.top, into.bottom = left / scale, (left + wide) / scale, -(bottom + tall) / scale, -bottom / scale
		into.x, into.y = into.left + math.min(NEAR, into.right - into.left) / 2, (into.top + into.bottom) / 2
		return into
	end

	-- All there is to go to: { stop, area, left, ... } each. What is rolled out of view counts only from the same page.
	local function Places(here)
		local places, edges = {}, {}
		for _, stop in ipairs(M.stops) do
			if stop ~= current and Usable(stop) and Enabled(stop) then
				local area, place = Area(stop), Measure(stop, {})
				if place then
					local seen = true
					if area and area ~= here then
						edges[area] = edges[area] or Measure(area.frame, {}) or place
						local edge = edges[area]
						seen = place.x >= edge.left and place.x <= edge.right and place.y >= edge.top and place.y <= edge.bottom
					end
					if seen then
						place.stop, place.area = stop, area
						places[#places + 1] = place
					end
				end
			end
		end
		return places
	end

	------------------------------------------------------------------------------------------------------------------------
	-- Where the D-pad goes from here
	------------------------------------------------------------------------------------------------------------------------
	local function Gap(from, to, low, high) -- between two stretches: 0 where they overlap
		return math.max(0, low - to, from - high)
	end

	local LOOSE = 4 -- a little may stick out
	local function Holds(one, other)
		return one.left <= other.left + LOOSE and one.right >= other.right - LOOSE and one.top <= other.top + LOOSE
			and one.bottom >= other.bottom - LOOSE and one.right - one.left > other.right - other.left
	end

	-- Up and down: the nearest line of things that way, and in it what is nearest across.
	local function Vertical(places, down)
		local best, least
		local edge = down > 0 and at.bottom or at.top
		for _, place in ipairs(places) do
			if (place.y - edge) * down > 0 and not Holds(place, at) and not Holds(at, place) then
				local away = math.max(0, down > 0 and place.top - at.bottom or at.top - place.bottom)
				local score = away + 0.5 * Gap(place.left, place.right, at.left, at.right) + 0.01 * math.abs(place.x - at.x)
				if not best or score < least then
					best, least = place, score
				end
			end
		end
		return best
	end

	-- Left and right: what is beside it, or for the right also on it, and for the left what it is on. With nothing there, the nearest of
	-- another part of the window.
	local function Across(places, right, area)
		local best, least
		for _, place in ipairs(places) do
			local away = (place.x - at.x) * right
			local clear = right > 0 and place.left > at.right - LOOSE or right < 0 and place.right < at.left + LOOSE
			local gap = Gap(place.top, place.bottom, at.top, at.bottom)
			local beside = math.min(place.bottom, at.bottom) - math.max(place.top, at.top) > 0.3 * math.min(place.bottom - place.top, at.bottom - at.top)
			local on = right > 0 and Holds(at, place) or right < 0 and Holds(place, at)
			if (clear or on) and (beside or place.area ~= area) then
				local score = math.max(0, away) + 4 * math.abs(place.y - at.y) + (beside and 0 or 2000 + 2 * gap)
				if not best or score < least then
					best, least = place, score
				end
			end
		end
		return best
	end

	-- Coming to a page from beside it, it starts at the first thing in view there.
	local function First(places, area)
		local best
		for _, place in ipairs(places) do
			if place.area == area and (not best or place.top < best.top - LOOSE or place.top < best.top + LOOSE and place.left < best.left) then
				best = place
			end
		end
		return best
	end

	local function Find(way)
		local area = Area(current) or nil
		local places = Places(area)
		if way[1] ~= 0 then
			local found = Across(places, way[1], area)
			local into = found and found.area
			return into and into.page and into ~= area and First(places, into) or found
		end
		local page = area and area.page
		if page then -- all of a page comes before what is over or under it
			local own = {}
			for _, place in ipairs(places) do
				own[#own + 1] = place.area == area and place or nil
			end
			local found = Vertical(own, way[2])
			if found or page:More(way[2]) then
				return found, page
			end
			local edge, straight = Measure(area.frame, {}), {} -- over or under it, never back beside it to the names of the pages
			for _, place in ipairs(places) do
				straight[#straight + 1] = edge and place.right > edge.left and place or nil
			end
			places = straight
		end
		return Vertical(places, way[2])
	end

	------------------------------------------------------------------------------------------------------------------------
	-- The cursor
	------------------------------------------------------------------------------------------------------------------------
	-- Things answer it as they do the mouse: they are told that it came, and that it left.
	local function Leave()
		local was = current
		current = nil
		if was then
			if was.padTypes then
				was:ClearFocus()
			end
			was:FocusExit()
		end
	end

	local function Take(stop)
		if stop == current then
			return
		end
		Leave()
		current = stop
		spot:ClearAllPoints()
		spot:SetPoint("TOPLEFT", stop)
		spot:SetPoint("BOTTOMRIGHT", stop)
		Measure(stop, at)
		local area = Area(stop)
		if area and area.page then
			area.page:Reveal(at.top, at.bottom + (stop.reach and stop.reach[4] or 0), window:GetEffectiveScale())
		end
		if focused then
			stop:FocusEnter()
		end
	end

	-- What it was on is gone, or out of reach: it goes to the nearest there is, of the same part of the window if that has any.
	local function Land(area)
		local best, least
		if not how.card.on and before and Usable(before) then
			best = before
		else
			for _, place in ipairs(Places()) do
				local score = math.abs(place.x - (at.x or 0)) + 2 * math.abs(place.y - (at.y or 0))
				score = score + (area and place.area ~= area and 5000 or 0) + (place.stop.padWary and 10000 or 0)
				if not best or score < least then
					best, least = place.stop, score
				end
			end
		end
		if how.card.on then
			before = current or before
			best = how.card.keep
		else
			before = nil
		end
		if best then
			Take(best)
		end
	end

	-- On the line of a setting: the choice in use, else the line itself, or the first thing there is on it. The page goes there first.
	local function Within(id)
		local row = how.line(id)
		if not row then
			return nil
		elseif not (row.frame and row.frame:IsVisible()) then
			how.page():Bring(id)
			return nil
		end
		local under = row.body and row.body.frame
		local chosen, best = O.Get(row.spec), nil
		for _, stop in ipairs(M.stops) do
			if (Inside(stop, row.frame) or under and Inside(stop, under)) and stop ~= row.back and Usable(stop) and Enabled(stop) then
				if stop.choice ~= nil and stop.choice == chosen then
					return stop
				end
				best = stop == row.frame and stop or best or stop
			end
		end
		return best
	end

	-- To the line of a setting, once it is there: a part of the tracker was picked, and that opened its page.
	function pad:To(id)
		wanted = focused and id or nil
	end

	local function Follow()
		local stop = wanted and Within(wanted)
		if stop then
			wanted = nil
			Take(stop)
		elseif not (current and Usable(current)) then
			Land(current and Area(current) or nil)
		else
			Measure(current, at)
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- The buttons
	------------------------------------------------------------------------------------------------------------------------
	local function Move(way)
		if not current then
			return
		end
		wanted = nil
		Measure(current, at)
		local place, page = Find(way)
		while not place and page do -- what comes next isn't made yet: the page goes there at once
			page:Further(way[2])
			Measure(current, at)
			place, page = Find(way)
		end
		if place then
			Take(place.stop)
		end
	end

	local held, holding -- the button of the controller that is down, and what is held with it

	-- A click is all of a press at once (M.Press). A slider's sign is held down instead, and goes on by itself; one Undo takes all of that back.
	local function Press()
		if not (current and Usable(current) and Enabled(current)) then
			return
		elseif current.padTypes then
			current:SetFocus()
		elseif current.padRepeats then
			M.padded, holding = true, current
			current:MouseDown()
		elseif current.Click then -- what only says why it can't be used has none
			current:Click()
		end
	end

	local function LetGo()
		held = nil
		M.Drop(pad)
		if holding then
			holding, M.padded = nil, false
			M.LetGo()
		end
	end

	-- Goes that way now, and on while it is held.
	local function Go(key, way)
		Move(way)
		local function Again()
			if held == key and focused then
				Move(way)
				M.After(pad, NEXT, Again)
			end
		end
		M.After(pad, FIRST, Again)
	end

	local function PassOn()
		if not F.Pad.Restricted() then
			pad:SetPropagateKeyboardInput(true)
		end
	end

	-- The D-pad and A are kept, and all else goes on to the game (docs/agents/quirks.md: a frame that takes presses gets all of them). B comes
	-- back as SmartNavigationCloseHandler.
	pad:SetScript("OnGamePadButtonDown", O.Own(function(_, key)
		if F.Pad.Restricted() then
			return
		end
		local way = WAYS[key]
		local ours = focused and (way ~= nil or key == "PAD1")
		pad:SetPropagateKeyboardInput(not ours)
		if ours then
			Q.Debounce("settings-pass-on", 0, PassOn)
			LetGo()
			held = key
			if way then
				Go(key, way)
			else
				Press()
			end
		end
	end))
	pad:SetScript("OnGamePadButtonUp", O.Own(function(_, key)
		if key == held then
			LetGo()
		end
	end))

	local function Listen(on)
		if pad.EnableGamePadButton and not F.Pad.Restricted() then
			if on then
				pad:SetPropagateKeyboardInput(true)
			end
			pad:EnableGamePadButton(on)
		end
	end

	------------------------------------------------------------------------------------------------------------------------
	-- Handing the window over and back
	------------------------------------------------------------------------------------------------------------------------
	pad.FocusGamepad = O.Own(function()
		focused = true
		Listen(true)
		if SmartNavigation then -- it takes the button by itself, unless it found no place for it yet
			SmartNavigation:SetTargetButtonForFrame(pad, spot)
		end
		if current then
			current:FocusEnter()
		end
		pad:SetScript("OnUpdate", O.Own(Follow))
	end)

	pad.UnfocusGamepad = O.Own(function()
		focused, wanted = false, nil
		LetGo()
		pad:SetScript("OnUpdate", nil)
		Listen(false)
		if current then
			current:FocusExit()
		end
	end)

	local Back = O.Own(function()
		if current and current.padTypes and current:HasFocus() then
			current:ClearFocus()
		else
			how.close()
		end
	end)
	pad.SmartNavigationCloseHandler = function() -- answered, or the game looks for a close button to press
		Back()
		return true
	end

	-- As a popup: once it is closed the game goes back to the window it came from, or to the tracker.
	function pad:Open()
		local manager = Q.GamepadUI() and GamepadMode and GamepadMode.FrameControlsManager
		if not (manager and manager.HandlePopupShown) or not window:IsVisible() or F.Pad.Restricted() or F.Pad.Holds(pad) then
			return
		end
		if not (current and Usable(current)) then
			Take(how.start())
		end
		manager:HandlePopupShown(pad)
	end

	function pad:Close()
		if not F.Pad.Restricted() then
			F.Pad.GiveBack(pad)
		end
		current, before = nil, nil
	end

	-- In a fight the D-pad is the game's again; the window can stay open, and has it back after.
	F.Pad.Fights(function()
		F.Pad.GiveBack(pad)
	end, O.Own(function()
		if not focused then
			Listen(false)
		end
		pad:Open()
	end))

	-- For the offline tests: what the cursor is on, whether the window has it, and the button that lies there; what it could stop at now.
	function pad:State()
		return current, focused, spot
	end
	function pad:Stops()
		local stops = {}
		for _, stop in ipairs(M.stops) do
			stops[#stops + 1] = Usable(stop) and Enabled(stop) and stop or nil
		end
		return stops
	end
	pad.Take = Take
	O.pad = pad
	return pad
end
