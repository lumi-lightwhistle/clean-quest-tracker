-- Clean Quest Tracker: how the settings window moves and answers the hand. Loaded before the window itself (Options.lua),
-- which says what moves; here is only how.
--
-- Everything goes by one kind of movement (M.Spring): there in about a tenth of a second without swinging past, and it can
-- be sent somewhere else on the way, from where it is and at the speed it has. One clock runs it all, and it runs only
-- while something moves, waits or is held down.
--
-- With Animations off and in combat nothing moves: a spring is at once where it is sent, like the rest of the
-- add-on's transitions (Q.Motion in Core.lua). So it is while the window is closed (M.Awake). Waits and the hand work all the same.

local _, Q = ...
local O = {}
Q.Options = O
local M = {}
O.Motion = M

------------------------------------------------------------------------------------------------------------------------
-- Everything the window runs is run in the draft, never in what is saved (Core/Draft.lua). So its files make their frames with this, and what
-- else the game calls by itself (a menu's lines, the colour wheel) goes through O.Own.
------------------------------------------------------------------------------------------------------------------------
function O.Own(act)
	return act and function(...)
		return Q.InDraft(act, ...)
	end
end

function O.CreateFrame(...)
	local frame = CreateFrame(...)
	for _, name in ipairs({ "SetScript", "HookScript" }) do
		local Set = frame[name]
		frame[name] = function(self, script, act)
			return Set(self, script, O.Own(act))
		end
	end
	return frame
end

local SPEED = 45 -- of a spring; higher is quicker
local KICK = 0.4 -- how fast something that takes another's place sets off, as a share of SPEED
local LONGEST = 0.05 -- seconds one frame can count for, so a hitch doesn't become a jump

local moving = {} -- the springs on their way
local waits = {} -- what happens in a moment, by key: { left, act }
local held -- what the mouse button is down on: { watch, up, seen }
local late = {} -- what the mouse came to or left meanwhile, in that order (M.Later): { key, act } each
local still = false -- M.Still: everything is at once where it is sent
local awake = true -- M.Awake: whether the window is open

local function Moves()
	return awake and not still and Q.Motion.On()
end

------------------------------------------------------------------------------------------------------------------------
-- The clock
------------------------------------------------------------------------------------------------------------------------
local clock = O.CreateFrame("Frame")
clock:Hide()
clock:SetScript("OnUpdate", function(self, elapsed)
	local step = math.min(elapsed, LONGEST)
	local due
	for key, wait in pairs(waits) do
		wait.left = wait.left - elapsed
		if wait.left <= 0 then
			waits[key] = nil
			due = due or {}
			due[#due + 1] = wait
		end
	end
	for _, wait in ipairs(due or {}) do
		wait.act()
	end
	if held then
		held.seen = held.seen or IsMouseButtonDown("LeftButton")
		if held.seen and not IsMouseButtonDown("LeftButton") then -- what it was on went away before it was let go
			M.LetGo()
		else
			held.watch(step)
		end
	end
	local now = {} -- a list of its own: a spring can send another on its way
	for spring in pairs(moving) do
		now[#now + 1] = spring
	end
	local on = Moves()
	for _, spring in ipairs(now) do
		if not moving[spring] then -- another one just stopped it
		elseif on then
			spring:Step(step)
		else -- combat started on the way
			spring:Go(spring.to, true)
		end
	end
	if not (next(moving) or next(waits) or held) then
		self:Hide()
	end
end)

-- Whether the clock is running (for the tests: nothing may keep it going by itself).
function M.Busy()
	return clock:IsShown()
end

------------------------------------------------------------------------------------------------------------------------
-- Springs
------------------------------------------------------------------------------------------------------------------------
-- Where something at `x`, moving at `v` a second towards `to`, is `seconds` later, how fast it still goes, and whether it
-- is there. Critically damped and worked out exactly, so it goes the same way at any frame rate.
local function Travel(x, v, to, seconds, near)
	local away = x - to
	local push, fade = v + SPEED * away, math.exp(-SPEED * seconds)
	x = to + (away + push * seconds) * fade
	v = (push - SPEED * (away + push * seconds)) * fade
	if math.abs(x - to) < near and math.abs(v) < near * SPEED * 1.5 then
		return to, 0, true
	end
	return x, v, false
end

local Spring = {}
Spring.__index = Spring

-- A number on its way somewhere: apply(x) is called with it each frame it moves, done() (spring.done) when it gets there.
-- `near` is how close counts as there: a pixel's share for places, less for shades. Without `x` it has no place yet, and
-- goes to its first at once.
function M.Spring(apply, near, x)
	return setmetatable({ apply = apply, near = near or 0.002, x = x, to = x, v = 0 }, Spring)
end

-- Sends it to `to`, or with `now` puts it there.
function Spring:Go(to, now)
	if now or not self.x or not Moves() then
		local arrives = self.x ~= to or moving[self]
		self.x, self.to, self.v, moving[self] = to, to, 0, nil
		if arrives then
			self.apply(to)
			if self.done then
				self.done()
			end
		end
		return
	end
	self.to = to
	if self.x ~= to or self.v ~= 0 then
		moving[self] = true
		clock:Show()
	end
end

-- Goes to `to` from `x` instead of from where it is, off with a push: what was there gives way at once.
function Spring:Start(x, to)
	self.x, self.v = x, SPEED * KICK * (to - x)
	self.apply(x)
	self:Go(to)
end

function Spring:Step(seconds)
	local there
	self.x, self.v, there = Travel(self.x, self.v, self.to, seconds, self.near)
	if there then
		moving[self] = nil
	end
	self.apply(self.x)
	if there and self.done and not moving[self] then
		self.done()
	end
end

-- Several numbers that travel together, such as a frame's place and size: apply(a, b, ...) once a frame with all of them.
-- set:Go({ a, b, ... }) sends them.
local Set = {}
Set.__index = Set
function M.Springs(apply, near)
	return setmetatable({ apply = apply, near = near or 0.002 }, Set)
end

function Set:Go(to, now)
	local instant = now or not self.x or not Moves()
	local same = self.x ~= nil and not moving[self]
	for index, value in ipairs(to) do
		same = same and self.x[index] == value
	end
	self.to = to
	if same then
		return
	elseif not instant then
		moving[self] = true
		clock:Show()
		return
	end
	self.x, self.v, moving[self] = {}, {}, nil
	for index, value in ipairs(to) do
		self.x[index], self.v[index] = value, 0
	end
	self.apply(unpack(self.x))
	if self.done then
		self.done()
	end
end

-- Puts one of the numbers somewhere, to go on from there.
function Set:Put(index, x)
	self.x[index], self.v[index] = x, 0
	self.apply(unpack(self.x))
end

function Set:Step(seconds)
	local there = true
	for index, to in ipairs(self.to) do
		local near
		self.x[index], self.v[index], near = Travel(self.x[index], self.v[index], to, seconds, self.near)
		there = there and near
	end
	if there then
		moving[self] = nil
	end
	self.apply(unpack(self.x))
	if there and self.done and not moving[self] then
		self.done()
	end
end

function Spring:Moving()
	return moving[self] or false
end
Set.Moving = Spring.Moving

-- Runs draw(...) with everything at once where it is sent: for what changed while nobody was looking.
function M.Still(draw, ...)
	local before = still
	still = true
	local ok, problem = pcall(draw, ...)
	still = before
	if not ok then
		error(problem, 0)
	end
end

-- Whether the window is open. As it closes, all that is on its way arrives, and until it is open again nothing sets off: so it opens as it
-- is, and never with the end of something that began before.
function M.Awake(on)
	awake = on
	while not on and next(moving) do
		local spring = next(moving)
		spring:Go(spring.to, true)
	end
end

-- How much shows of something at `x` of its way in (0 to 1): nothing for the first part, so that where two change places
-- the old one has gone before the new one comes, and their words are never read through each other.
local function Seen(x)
	return math.max(0, math.min(1, (x - 0.42) / 0.58))
end
M.Seen = Seen

-- Frames that take each other's place. show(frame, alpha, drop) draws one: how much of it is seen, and how many units
-- under its place it still is, for the one coming up into it (a whole number of screen pixels, so its thin lines stay
-- sharp on the way and what it puts on whole pixels meanwhile is on them at the end too). It is hidden after its last
-- show with an alpha of 0.
-- turn:To(frame) sends for one, at any moment.
local RISE = 8
function M.Turn(show)
	local turn, coming, going = {}, nil, nil
	local at = M.Spring(function(x)
		if going then
			show(going, Seen(1 - x), 0)
		end
		show(coming, Seen(x), Q.Tracker.SnapToPixels(coming, (1 - x) * RISE))
	end, 0.004, 1)
	local function Gone(frame)
		if frame then
			show(frame, 0, 0)
			frame:Hide()
		end
	end
	function at.done()
		local old = going
		going = nil
		Gone(old)
	end
	function turn:To(frame, now)
		if frame ~= coming then
			if not coming or now or not Moves() then
				Gone(coming)
				if going ~= frame then
					Gone(going)
				end
				coming, going, at.x = frame, nil, 0
				now = true
			elseif frame == going then -- back to the one that was leaving
				going, coming = coming, going
				at.x, at.v = 1 - at.x, -at.v
			else
				if going and at.x < 0.5 then -- the last one asked for hardly shows yet: this one comes instead
					Gone(coming)
				else
					Gone(going)
					going, at.x = coming, 1 - at.x
				end
				coming, at.v = frame, math.max(at.v, SPEED * KICK)
			end
			frame:Show()
			at.apply(at.x) -- both of them, before the next picture is drawn: the page may have been scrolled meanwhile
		end
		at:Go(1, now)
	end
	return turn
end

-- Lines one under the other that come, go and change places: `lines` is all there can be. rows:Go(places, now) sends them, with
-- places[line] = how far down each belongs; one without a place goes. One that comes does so where it belongs, not from where it last was.
-- One that would have to pass another goes, and comes at its new place, so no two are ever read through each other. (Those in another
-- line.column are no concern of it.) draw(line, y, alpha) puts one there, and after() comes when all of them are.
local WHOLE = 60 -- all of what comes, in units: so it can go by the same movement as places do
M.WHOLE = WHOLE

-- Those of `lines` that can't stay as the order changes from `from` to `to`: as few as there can be.
local function Crossing(lines, from, to)
	local crossing, columns = {}, {}
	for _, line in ipairs(lines) do
		if from[line] and to[line] then
			local column = line.column or 1
			columns[column] = columns[column] or {}
			table.insert(columns[column], line)
		end
	end
	for _, column in pairs(columns) do
		table.sort(column, function(a, b)
			return from[a] < from[b]
		end)
		local long, before, best = {}, {}, nil -- the longest run that goes down in both, ending at each
		for index, line in ipairs(column) do
			long[index] = 1
			for other = 1, index - 1 do
				if to[column[other]] < to[line] and long[other] >= long[index] then
					long[index], before[index] = long[other] + 1, other
				end
			end
			best = (not best or long[index] > long[best]) and index or best
			crossing[line] = true
		end
		while best do
			crossing[column[best]] = nil
			best = before[best]
		end
	end
	return crossing
end

function M.Rows(lines, draw, after)
	local rows, later, set = {}, {}, nil -- later: where one comes, once it has gone
	set = M.Springs(function(...)
		local comes = false
		for index, line in ipairs(lines) do
			local y, share = select(2 * index - 1, ...), Seen(select(2 * index, ...) / WHOLE)
			if share == 0 and later[line] then
				y, later[line], comes = later[line], nil, true
				set.x[2 * index - 1], set.v[2 * index - 1], set.to[2 * index - 1] = y, 0, y
				set.v[2 * index], set.to[2 * index] = 0, WHOLE
			end
			draw(line, y, share)
		end
		after()
		if comes then
			set:Go(set.to)
		end
	end, 0.05)
	function rows:Go(places, now)
		now = now or not set.x or not Moves()
		local from, to = {}, {}
		for index, line in ipairs(lines) do
			from[line] = not now and Seen(set.x[2 * index] / WHOLE) > 0 and set.x[2 * index - 1] or nil
		end
		local crossing = now and {} or Crossing(lines, from, places)
		for index, line in ipairs(lines) do
			local place = places[line]
			later[line] = crossing[line] and place or nil
			if place and not now and not from[line] then
				set.x[2 * index - 1], set.v[2 * index - 1] = place, 0
			end
			to[2 * index - 1] = later[line] and from[line] or place or set.x and set.x[2 * index - 1] or 0
			to[2 * index] = place and not later[line] and WHOLE or 0
		end
		set:Go(to, now)
	end
	rows.set = set
	return rows
end

------------------------------------------------------------------------------------------------------------------------
-- Waiting a moment
------------------------------------------------------------------------------------------------------------------------
-- Runs act() in `seconds`. One wait for each key: a new one takes the old one's place.
function M.After(key, seconds, act)
	waits[key] = { left = seconds, act = act }
	clock:Show()
end

function M.Drop(key)
	waits[key] = nil
end

-- What the mouse is on, taken up only once it has rested there a moment. So crossing things on the way to another shows
-- none of them, and the gap between two of them doesn't flash back to neither. take(what, more) shows it, take(nil) goes
-- back. `times` are the seconds before the first, before the next while one shows or just did, and before going back.
-- rest.Point(what, more) says what the mouse is on (nil: nothing), rest.Now(what, more) takes it up at once.
local JUST = 0.3 -- seconds
M.TRY = { 0.11, 0.06, 0.14 } -- looking at a choice
function M.Rest(take, times)
	local rest, on, last = {}, nil, -JUST
	function rest.Now(what, more)
		M.Drop(rest)
		if what ~= on or more then
			if on ~= nil then
				last = GetTime()
			end
			on = what
			take(what, more)
		end
	end
	function rest.Point(what, more)
		if what == on then
			M.Drop(rest)
			return
		end
		local wait = what == nil and times[3] or (on ~= nil or GetTime() - last < JUST) and times[2] or times[1]
		if wait <= 0 then
			rest.Now(what, more)
		else
			M.After(rest, wait, function()
				rest.Now(what, more)
			end)
		end
	end
	function rest.Forget() -- what it was on is dealt with elsewhere, so there is nothing to go back from
		M.Drop(rest)
		if on ~= nil then
			on, last = nil, GetTime()
		end
	end
	return rest
end

------------------------------------------------------------------------------------------------------------------------
-- The hand
------------------------------------------------------------------------------------------------------------------------
-- What stops as something is taken hold of: a page still gliding would take it from under the hand (Options.lua).
M.taken = function() end

-- While the mouse button is down: watch(seconds) each frame, then up() once when it is let go. `seen` is whether the game says that the
-- button is down: should it never do so for a controller's cursor, only OnMouseUp ends it.
function M.Hold(watch, up)
	M.LetGo()
	held = { watch = watch, up = up, seen = IsMouseButtonDown("LeftButton") }
	if not M.padded then
		M.taken()
	end
	clock:Show()
end

function M.LetGo()
	local hold = held
	held = nil
	if hold then
		hold.up()
		local acts = late
		late = {}
		for _, one in ipairs(acts) do
			one.act()
		end
	end
end

function M.Holding()
	return held ~= nil
end

-- What the mouse comes to and leaves while the button is down on something else counts only once it is let go: `act` runs
-- then, the last one for each `key`, in the order they came. With nothing held, at once.
function M.Later(key, act)
	if not held then
		act()
		return
	end
	for index, one in ipairs(late) do
		if one.key == key then
			table.remove(late, index)
			break
		end
	end
	late[#late + 1] = { key = key, act = act }
end

-- Makes a button's place for the mouse larger than it looks, by so much at each side.
function M.Reach(button, left, right, top, bottom)
	button:SetHitRectInsets(-left, -right, -top, -bottom)
	button.reach = { left, right, top, bottom }
end

local function Over(region)
	local reach = region.reach
	if reach then
		return region:IsMouseOver(reach[3], -reach[4], -reach[1], reach[2])
	end
	return region:IsMouseOver()
end
M.Over = Over

-- What a controller can stop at (OptionsGamepad.lua): all that takes a press (M.Watch), and what is given here. M.padded: what is held is held by
-- a controller, which has no hand to go astray.
M.stops, M.padded = {}, false
function M.Stop(frame)
	M.stops[#M.stops + 1] = frame
end

-- `cover` takes the mouse from what is on `frame` while it shows, and lies under some of it.
function M.Cover(frame, cover)
	frame.padCovers = frame.padCovers or {}
	table.insert(frame.padCovers, cover)
end

-- `frame` cuts off what is on it at its edges; `page`: it can be rolled.
function M.Area(frame, page)
	frame.padHolds = { frame = frame, page = page }
end

-- When a line opens or closes, other things come under a mouse that lies still. So no press counts until the mouse has moved a little, but
-- for one on `but`: a second click on the line that was opened closes it.
local MOVED = 6 -- units
local lay -- where the mouse was: { x, y, but }
function M.Wait(but)
	local x, y = GetCursorPosition()
	lay = { x = x, y = y, but = but }
end

local function Waiting(button)
	if M.padded then
		return false
	end
	if lay then
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		if math.max(math.abs(x - lay.x), math.abs(y - lay.y)) > MOVED * scale then
			lay = nil
		end
	end
	return lay ~= nil and lay.but ~= button
end

-- Whether the click that comes now is a press that didn't count.
function M.Dead(button)
	local dead = button.dead
	button.dead = nil
	return dead
end

-- What every press does before anything else: it finishes what is begun (OptionsDraw.lua, Settle).
M.pressed = function() end

-- Whether a press is the left mouse button's, on something that can be used.
function M.Counts(button, which)
	if (which or "LeftButton") ~= "LeftButton" or button.IsEnabled and button:IsEnabled() == false then
		return false
	end
	button.dead = Waiting(button) or nil
	if not button.dead then
		M.pressed()
	end
	return not button.dead
end

-- For something held down: down() as the mouse goes down on `button`, off() while it is off it (or `area`, a region round
-- it) with the mouse still down, down() again when it is back, and up() once it is let go. `among` is a list of buttons it
-- can go along: then down(one) is told which it is on.
function M.Watch(button, down, off, up, area, among)
	M.Stop(button)
	local function At()
		if M.padded then
			return button
		end
		for _, one in ipairs(among or {}) do
			if Over(one) then
				return one
			end
		end
		return not among and Over(area or button) and button or nil
	end
	button:SetScript("OnMouseDown", function(_, which)
		if not M.Counts(button, which) then
			return
		end
		local on = button
		button.pressed = true
		M.Hold(function()
			local now = At()
			if now ~= on then
				on = now
				if now then
					down(now)
				elseif off then
					off()
				end
			end
		end, function()
			if up then
				up()
			end
			-- The click that may follow is this same press.
			M.After(button, 0, function()
				button.pressed = nil
			end)
		end)
		down(button)
	end)
	button:SetScript("OnMouseUp", function(_, which)
		if (which or "LeftButton") == "LeftButton" then
			M.LetGo()
		end
	end)
end

-- The same for a button that acts as the mouse goes down on it, not when it is let go: down() does it and off() takes it
-- back. A click that comes without the mouse (the gamepad interface) is the whole of it at once.
function M.Press(button, down, off, up, area, among)
	M.Watch(button, down, off, up, area, among)
	button:SetScript("OnClick", function()
		if not M.Dead(button) and not button.pressed then
			M.pressed()
			down(button)
			if up then
				up()
			end
		end
	end)
end
