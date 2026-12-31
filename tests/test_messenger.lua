-- The messenger (UI/Messenger.lua, UI/MessengerCast.lua): when it comes and goes, that it is told once, where it and its words are, and that it moves
-- without a jump. The game's 3D scene is a stand-in here that knows only where things are: how the owl looks is for the eye, in the game.
local check, Window = TEST.check, assert(loadfile((rawget(_G, "CQT_ROOT") or ".") .. "/tests/window.lua"))()

local WIDE, TALL = 2000, 1100
local FAR = 60 -- seconds: longer than it waits before it comes

-- An add-on with the messenger in it, and a tracker at `x`. W.scene and W.actor are what it made of the game's; `lens`: how much larger the game's camera
-- shows things than thought. `bare`: a client without scenes.
local function Opened(saved, options)
	options = options or {}
	local W = Window(saved or { schema = TEST.Q.SCHEMA })
	local env, Q = W.env, W.real
	W.rate = 20 -- pictures a second: enough for all but how it moves
	W.at = { from = options.from or 1700, to = (options.from or 1700) + 240, y = options.y or 700, shown = true }
	Q.Frame.Outer = function()
		if W.at.shown then
			return W.at.from, W.at.to, W.at.y
		end
	end
	env.UIParent.GetWidth, env.UIParent.GetHeight = function() return WIDE end, function() return TALL end
	env.UIParent.GetEffectiveScale = function() return 1 end
	env.InCombatLockdown = function() return W.fighting or false end
	env.IsInInstance = function() return W.inside or false end
	env.UnitIsDeadOrGhost = function() return false end
	env.Enum = setmetatable({ ModelBlendOperation = { None = 0, Anim = 1 } }, { __index = env.Enum })
	Q.db.locked, Q.db.animSpeed = true, options.still and "off" or "snappy"
	local Make = env.CreateFrame
	env.CreateFrame = function(kind, ...)
		local frame = Make(kind, ...)
		if kind ~= "ModelScene" then
			return frame
		end
		assert(not options.bare, "no such frame")
		W.scene = frame
		frame.SetCameraFieldOfView = function(self, fov) self.fov = fov end
		frame.SetCameraPosition = function(self, x, y, z) self.eye = { x, y, z } end
		frame.SetCameraOrientationByYawPitchRoll = function(self, _, pitch) self.pitch = pitch end
		frame.GetEffectiveScale = function() return 1 end
		-- Where a point of the scene is on the screen, from the scene's lower left corner; and how large a unit is there.
		function frame:See(x, y, z)
			local dx, dz, sin, cos = x - self.eye[1], z - self.eye[3], math.sin(self.pitch), math.cos(self.pitch)
			local depth = dx * cos - dz * sin
			local unit = self:GetHeight() / (2 * math.tan(self.fov / 2) * depth) * (options.lens or 1)
			return self:GetWidth() / 2 - y * unit, self:GetHeight() / 2 + (dx * sin + dz * cos) * unit, unit
		end
		-- The game answers, and loads a model, only while the scene is on screen (28 Dec 2026: the owl never came).
		function frame:Project3DPointTo2D(...)
			if not options.blind and self:IsVisible() then
				return self:See(...)
			end
		end
		frame.CreateActor = function()
			local actor = { acts = {}, alpha = 1, scale = 1, yaw = 0, place = { 0, 0, 0 } }
			W.actor = actor
			setmetatable(actor, { __index = function(_, key)
				return key:find("^%u") and function() end or nil
			end })
			function actor:SetModelByFileID(file) self.model = file return true end
			function actor:IsLoaded()
				self.seen = (self.seen or 0) + (frame:IsVisible() and 1 or 0)
				return not options.stuck and self.seen > 5
			end
			function actor:ClearModel() self.model = nil end
			function actor:SetPosition(x, y, z) self.place = { x * self.scale, y * self.scale, z * self.scale } end
			function actor:SetScale(scale) self.scale = scale end
			function actor:SetYaw(yaw) self.yaw = yaw end
			function actor:SetAlpha(alpha) self.alpha = alpha end
			function actor:SetAnimation(...) self.acts[#self.acts + 1] = { ... } end
			return actor
		end
		return frame
	end
	W.V = Q.Messenger
	-- Where the creature is on the screen, from where it should stand, and how large one of its units is; nil while there is nothing of it.
	function W.Where()
		if not (W.scene and W.scene:IsVisible() and W.scene:GetAlpha() > 0 and W.actor.alpha > 0) then
			return nil
		end
		local left, bottom = W.Rect(W.scene)
		local x, y, unit = W.scene:See(unpack(W.actor.place))
		return left + x, bottom + y, unit * W.actor.scale
	end
	function W.Bubble()
		local text = W.Text(W.V.CAST[W.V.NEWS.who].hello)
		return text and text.parent
	end
	function W.Shown() -- the same before its first word can be seen
		for _, text in ipairs(W.made) do
			if text.text == W.V.CAST[W.V.NEWS.who].hello and text.parent:IsVisible() then
				return text.parent
			end
		end
	end
	function W.Until(done, most)
		for _ = 1, (most or FAR) * 10 do
			if done() then
				return true
			end
			W.Settle(0.1)
		end
		return false
	end
	-- That long with the player at the game: the mouse moves now and then. W.Settle alone is an empty chair.
	function W.Play(seconds)
		for _ = 1, seconds do
			W.hand.x = W.hand.x + 1
			W.Settle(1)
		end
	end
	W.V.Start(Q.isNew) -- as an older version was told (ME32)
	return W
end

-- It comes, says all of it, and is sent away.
do
	local W = Opened()
	W.Settle(6)
	check("ME1 it doesn't come as soon as you are in the world", not W.scene and not W.Bubble())
	check("ME2 it comes once it has been quiet for a while", W.Until(W.Where, 10))
	W.Settle(2)
	check("ME3 its words wait until it is nearly there", not W.Bubble())
	W.rate = 60
	for _ = 1, 240 do
		if not W.Bubble() then
			W.Settle(1 / 60)
		end
	end
	check("ME4 then it speaks", W.Bubble())
	local _, over = W.Where()
	check("ME78 and lands on that, there before its claws are", W.Bubble():GetAlpha() > 0.95 and over > 700.3 and W.scene:GetFrameLevel() > W.Bubble():GetFrameLevel(), over)
	W.rate = 20
	W.Settle(8)
	local all = true
	for _, one in ipairs(W.V.NEWS) do
		all = all and W.Text(one[1]) and W.Text(one[2])
	end
	check("ME5 each thing that is new is named, and explained", all and #W.V.NEWS == 3)
	local x, y, unit = W.Where()
	check("ME6 it stands on its words, at the end by the tracker", x and math.abs(x - 1642) < 0.5 and math.abs(y - 700) < 0.5, x and x .. ", " .. y)
	check("ME7 as large as it was drawn", unit and math.abs(unit - 37) < 0.4, unit)
	local left, bottom, wide, tall = W.Rect(W.Bubble())
	check("ME8 its words are beside the tracker, as high as that", left + wide == 1687 and bottom + tall == 702 and wide == 300, left + wide .. ", " .. bottom + tall)
	local one, _, across = W.Rect(W.Button("Show me"))
	local other, low, also, high = W.Rect(W.Button("Not now"))
	check("ME79 two buttons as wide as each other, as far from every side as the letters", math.abs(across - also) < 0.01 and math.abs(one - left - (left + wide - other - also)) < 0.01
		and math.abs(one + 2.2 - left - 18) < 0.01 and low - bottom == 17 and high == 24 and other > one + across, one .. " " .. other)
	check("ME83 it says whose news it is, beside our icon", W.Text("From Clean Quest Tracker") and W.Bubble().icon:IsVisible())
	check("ME9 nothing is told before it is answered", W.real.db.toldNews == nil)
	local bubble = W.Bubble()
	W.Down(W.Button("Not now"))
	W.Up()
	W.Settle(0.2)
	check("ME10 Not now ends the words at once", bubble:GetAlpha() < 0.7 and W.real.db.toldNews == W.V.NEWS.number and not W.O.IsOpen(), bubble:GetAlpha())
	x, y = W.Where()
	check("ME80 it stands on them until they are gone", math.abs(x - 1642) < 0.5 and math.abs(y - 700) < 0.5)
	W.Settle(0.3)
	check("ME81 which is when it lifts off", not bubble:IsVisible() and W.Where() ~= nil)
	W.Settle(3)
	check("ME11 and it flies off", not W.scene:IsVisible() and not W.actor.model)
	W.scene.shown = false
	W.Settle(FAR)
	check("ME12 for good", not W.scene:IsVisible() and not W.Bubble())
end

-- No jump: neither in where it is, how it turns, nor in how large or how much of it there is.
for _, side in ipairs({ { "right", 1700 }, { "left", 60 } }) do
	local W = Opened(nil, { from = side[2] })
	W.rate = 60
	local last, farthest, turn, grow, show, frames, lastStep, jerk = nil, 0, 0, 0, 0, 0, nil, 0
	local function Watch()
		local x, y = W.Where()
		if not x then
			last, lastStep = nil, nil
			return
		end
		frames = frames + 1
		local now = { x, y, W.actor.yaw, W.actor.scale, W.actor.alpha }
		if last then
			local step = { x - last[1], y - last[2] }
			farthest = math.max(farthest, math.sqrt(step[1] ^ 2 + step[2] ^ 2))
			turn, grow, show = math.max(turn, math.abs(math.deg(now[3] - last[3]))), math.max(grow, math.abs(now[4] - last[4])), math.max(show, math.abs(now[5] - last[5]))
			if lastStep then
				jerk = math.max(jerk, math.sqrt((step[1] - lastStep[1]) ^ 2 + (step[2] - lastStep[2]) ^ 2))
			end
			lastStep = step
		end
		last = now
	end
	W.Until(W.Where)
	for _ = 1, 60 * 12 do
		W.Settle(1 / 60)
		Watch()
	end
	local bubble = W.Rect(W.Bubble())
	check("ME13 its words are on the side of the screen's middle, tracker at the " .. side[1], (bubble < W.at.from) == (side[1] == "right"), bubble)
	W.Click(W.Button("Not now"))
	last, lastStep = nil, nil
	for _ = 1, 60 * 3 do
		W.Settle(1 / 60)
		Watch()
	end
	check("ME14 it moves without a jump, tracker at the " .. side[1], frames > 700 and farthest < 14 and jerk < 1.5 and turn < 4 and grow < 0.03 and show < 0.06,
		("%d frames, step %.1f, jerk %.2f, turn %.1f, size %.3f, alpha %.3f"):format(frames, farthest, jerk, turn, grow, show))
end

-- Show me.
do
	local W = Opened({ schema = TEST.Q.SCHEMA, toldAlso = true, toldMaps = true })
	W.Until(W.Bubble)
	W.Settle(6)
	W.Click(W.Button("Show me"))
	W.Settle(1)
	check("ME15 Show me opens the settings at all that is new, whatever was told before", W.O.IsOpen() and select(2, W.O.Showing()) == "general" and W.Text("New: zone maps")
		and W.Text("New: quests from other zones") and W.Text("New: scroll bar styles"))
	check("ME16 and that is told", W.real.db.toldNews == W.V.NEWS.number)
	local function Card(part)
		for _, item in ipairs(W.O.Showing().items) do
			if item.show and item.entry.part == part and item.frame and item.frame:IsVisible() then
				return item
			end
		end
	end
	W.Click(Card("scrollBar").show)
	check("ME17 a card leads to its setting", select(2, W.O.Showing()) == "bars" and W.Row("scrollBar") and W.real.db.toldBars)
	W.Tracker()
	W.Page("general")
	check("ME18 the other cards are still there after it", not Card("scrollBar") and Card("headMap") and Card("alsoHere"))
	W.Click(Card("headMap").close)
	check("ME19 one closed goes alone", not Card("headMap") and Card("alsoHere"))
	W.Close()
	W.O.Toggle()
	W.Settle()
	check("ME20 opened again, the window has what is still untold: nothing", not Card("alsoHere") and not Card("headMap") and not Card("scrollBar"))
end

-- Each piece of news leads to its own setting.
for index, goes in ipairs({ { "headMap" }, { "alsoHere" }, { "scrollBar", "bars" } }) do
	local W = Opened()
	W.Until(W.Bubble)
	W.Settle(0.3)
	local function Link(which)
		local name, found = W.Text(W.V.NEWS[which][1]), nil
		for _, one in ipairs(W.Bubble().children) do
			found = one.name == name and one or found
		end
		return found
	end
	if index == 3 then
		local bubble = W.Bubble()
		check("ME42 what can't be seen can't be clicked", not bubble.links[3]:IsVisible() and not bubble.show:IsVisible() and not bubble.no:IsVisible(),
			bubble.links[3].name:GetAlpha())
	end
	W.Settle(8)
	local link = Link(index)
	local left, bottom, wide, tall = W.Rect(link)
	local from, _, across = W.Rect(W.Bubble())
	check("ME43 all of the line is the link, " .. goes[1], left == from + 4 and wide == across - 8 and tall > 20)
	if index > 1 then
		local _, foot = W.Rect(Link(index - 1))
		check("ME44 with no gap to the one over it, " .. goes[1], math.abs(foot - bottom - tall) < 0.01)
	end
	local plain = link.name.color[3]
	W.On(link)
	local lit = link.name.color[3]
	W.Off()
	check("ME45 its name turns gold under the mouse, and back, " .. goes[1], plain == 1 and lit == 0 and link.name.color[3] == 1)
	W.On(link)
	W.Click(link)
	W.Settle(1)
	local page = select(2, W.O.Showing())
	local wants = goes[2] or W.O.PARTS[goes[1]].page
	check("ME46 a click opens the settings right there, " .. goes[1], W.O.IsOpen() and page == wants, tostring(page) .. " for " .. tostring(wants))
	check("ME47 and counts as told, " .. goes[1], W.real.db.toldNews == W.V.NEWS.number)
	check("ME49 the owl and its words stay, " .. goes[1], W.Bubble() and W.Where() and not W.Button("Not now"))
	local function Lit()
		local lit = {}
		for _, item in ipairs(W.O.Showing().items) do
			if item.card and item.glow and item.glow:IsVisible() and item.glow.left then
				lit[#lit + 1] = item
			end
		end
		return lit
	end
	local row, lit = W.O.Showing().rows[goes[1]], Lit()
	local on = false
	for _, item in ipairs(lit[1] and lit[1].items or {}) do
		on = on or item == row or item == row.pair
	end
	check("ME50 the card it is on is lit, and no other, " .. goes[1], #lit == 1 and on, #lit)
	W.Settle(12)
	check("ME51 for a while, " .. goes[1], #Lit() == 0 and W.O.IsOpen())
	W.Tracker()
	W.Page("general")
	local cards = {}
	for _, item in ipairs(W.O.Showing().items) do
		if item.show and item.frame and item.frame:IsVisible() then
			cards[item.entry.part] = true
		end
	end
	local others = 0
	for _, one in ipairs(W.V.NEWS) do
		others = others + (cards[one.part] and 1 or 0)
	end
	W.Close()
	W.Settle(40)
	check("ME52 the owl is still there with the settings closed, " .. goes[1], W.Bubble() and W.Where())
	W.Click(W.Button("Got it"))
	W.Settle(3)
	check("ME53 Got it sends it away, " .. goes[1], not W.Bubble() and not W.scene:IsVisible())
	check("ME48 the other two still have their cards, " .. goes[1], not cards[goes[1]] and others == 2, others)
end

-- Its words fade in one piece after the other, each from when the one before is halfway, and its buttons last.
do
	local W = Opened()
	W.rate = 100
	W.Until(W.Bubble)
	local words, bubble = W.Bubble().words, W.Bubble()
	local pieces, wrong, last, step = { words[1], words[3], words[5], words[7], bubble.show }, nil, {}, 0
	for _ = 1, 200 do
		W.Settle(0.01)
		for index, piece in ipairs(pieces) do
			local alpha, before = piece:GetAlpha(), index > 1 and pieces[index - 1]:GetAlpha() or 1
			step = math.max(step, alpha - (last[index] or 0))
			if alpha > 0 and before < 0.45 or before > 0.6 and alpha == 0 then
				wrong = wrong or index .. " at " .. alpha .. " with " .. before
			end
			last[index] = alpha
		end
		wrong = wrong or (words[3]:GetAlpha() ~= words[4]:GetAlpha() or bubble.links[1].arrow:GetAlpha() ~= words[3]:GetAlpha()
			or words[2]:GetAlpha() ~= words[1]:GetAlpha() or bubble.icon:GetAlpha() ~= words[1]:GetAlpha()) and "a name without what it means" or nil
	end
	check("ME60 each piece begins as the one before is halfway", not wrong, wrong)
	check("ME61 softly, and all of it is there in the end", step < 0.06 and last[1] == 1 and last[5] == 1, step)
end

-- All of them one after the other; then Show me, which has all three cards again.
do
	local W = Opened()
	W.Until(W.Bubble)
	W.Settle(8)
	local seen = {}
	for _, link in ipairs(W.Bubble().links) do
		W.Click(link)
		W.Settle(1)
		seen[#seen + 1] = select(2, W.O.Showing())
	end
	check("ME54 one link after another, the window open", table.concat(seen, " ") == W.O.PARTS.headMap.page .. " " .. W.O.PARTS.alsoHere.page .. " bars", table.concat(seen, " "))
	W.Tracker()
	W.Page("general")
	check("ME55 no card is left once all were followed", not W.Text("New: zone maps") and not W.Text("New: scroll bar styles"))
	W.Play(90)
	check("ME56 it doesn't tire of waiting while the settings are open", W.Bubble() ~= nil)
	W.Click(W.Button("Show me"))
	W.Settle(3)
	check("ME57 Show me shows all of it, and it leaves", W.Text("New: zone maps") and W.Text("New: scroll bar styles") and not W.Bubble() and not W.scene:IsVisible())
end

-- Show me while the window asks whether to save, and while something is searched for.
for _, case in ipairs({ "the save question", "a search" }) do
	local W = Opened()
	W.Until(W.Bubble)
	W.Settle(8)
	local O = W.O
	W.Click(W.Bubble().links[3])
	W.Settle(1)
	if case == "a search" then
		O.box.edit:SetText("map")
		W.Settle(1)
		check("ME62 (something is searched for)", O.Typed() == "map")
	else
		W.Click(W.Choice("scrollBar", "groove"))
		W.Click(O.close)
		check("ME62 (it asks whether to save)", O.card.on)
	end
	W.Click(W.Button("Show me"))
	W.Settle(3)
	check("ME63 Show me has its cards there too: " .. case, W.Text("New: zone maps") and W.Text("New: scroll bar styles") and select(2, O.Showing()) == "general")
	check("ME64 and that is over: " .. case, not O.card.on and O.Typed() == "" and (case == "a search" or W.client.Get("scrollBar") == "groove"), O.Typed())
end

-- Its place is kept free from the moment it sets out until it leaves.
do
	local W = Opened()
	W.Until(W.Where)
	check("ME65 the settings know where its words will be while it still flies", not W.Bubble() and W.V.Room() ~= nil)
	W.Until(W.Bubble)
	W.Settle(8)
	W.Click(W.Button("Not now"))
	check("ME66 and as it leaves that is free again", W.V.Room() == nil)
end

-- The settings open where they cover neither it nor its words, if the screen has room.
for _, one in ipairs({ { "at the right", 1600, true }, { "at the left", 60, true }, { "in the middle", 800, false } }) do
	local W = Opened(nil, { from = one[2] })
	local env = W.env
	env.UIParent.GetWidth, env.UIParent.GetHeight = function() return 1920 end, function() return 1080 end -- as Rect has it
	local tracker = env.CreateFrame("Frame", nil, env.UIParent)
	tracker:SetSize(240, 600)
	tracker:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", one[2], 700)
	env.CleanQuestTrackerFrame = tracker
	local function Real(frame) -- where it is on the screen, as the game would say
		function frame:GetLeft() return (W.Rect(self)) / self:GetScale() end
		function frame:GetBottom() return select(2, W.Rect(self)) / self:GetScale() end
		function frame:GetRight() local left, _, wide = W.Rect(self) return (left + wide) / self:GetScale() end
		function frame:GetTop() local _, bottom, _, tall = W.Rect(self) return (bottom + tall) / self:GetScale() end
		function frame:GetCenter() return (self:GetLeft() + self:GetRight()) / 2, (self:GetBottom() + self:GetTop()) / 2 end
	end
	Real(tracker)
	W.Until(W.Bubble)
	W.Settle(8)
	Real(W.Bubble())
	-- Opened once before, without the owl: it stands where it always does.
	local Room = W.V.Room
	W.V.Room = function() end
	W.O.Toggle()
	W.Settle(1)
	local panel = W.Text("Clean Quest Tracker").parent
	Real(panel)
	W.Close()
	W.V.Room = Room
	W.Click(W.Bubble().links[1])
	W.Settle(1)
	local left, right = panel:GetLeft() * panel:GetScale(), panel:GetRight() * panel:GetScale()
	local from, to = Room()
	check("ME58 the settings leave it in view, tracker " .. one[1], (right <= from or left >= to) == one[3], ("%d to %d, it %d to %d"):format(left, right, from, to))
	check("ME59 and stay on the screen, tracker " .. one[1], left >= 0 and right <= 1920)
end

-- What sends it away, and who isn't told.
do
	local W = Opened()
	W.Until(W.Where)
	W.Settle(1.5)
	W.fighting = true
	W.Settle(1)
	check("ME21 a fight sends it away before it has landed", not W.scene:IsVisible() and not W.Bubble() and W.real.db.toldNews == nil)
	W.Settle(FAR)
	check("ME22 it stays away in it", not W.scene:IsVisible())
	W.fighting = false
	check("ME23 and comes again after it", W.Until(W.Bubble))
	W.Settle(12)
	W.fighting = true
	W.Settle(4)
	check("ME24 one that was cut short wasn't seen, however much it had said", not W.scene:IsVisible() and W.real.db.toldNews == nil)
	W.fighting = false
	check("ME68 it comes again as soon as things are calm", W.Until(W.Bubble, 16))
	W.Play(70)
	check("ME69 until it was seen", not W.Bubble() and W.real.db.toldNews == W.V.NEWS.number)

	-- Whatever comes between, and however far it was.
	for what, Cut in pairs({
		fight = function(own, on) own.fighting = on end,
		dungeon = function(own, on) own.inside = on end,
		["hidden tracker"] = function(own, on) own.at.shown = not on end,
		["unlocked tracker"] = function(own, on) own.real.db.locked = not on end,
	}) do
		for _, after in ipairs({ 0.5, 3, 50 }) do
			W = Opened()
			W.Until(W.Bubble)
			W.Play(math.floor(after))
			W.Settle(after % 1)
			Cut(W, true)
			W.Settle(3)
			local gone = not W.Bubble() and W.real.db.toldNews == nil
			Cut(W, false)
			check(("ME70 a %s after %s seconds only puts it off"):format(what, after), gone and W.Until(W.Bubble, 16))
		end
	end

	W = Opened()
	W.Until(W.Bubble)
	W.Settle(8)
	W.Click(W.Bubble().links[1])
	W.Close()
	W.fighting = true
	W.Settle(3)
	W.fighting = false
	W.Settle(FAR)
	check("ME71 one that was clicked on has been seen, whatever comes between then", not W.Bubble() and W.real.db.toldNews == W.V.NEWS.number)

	-- Read with the mouse on it: it doesn't go from under that, but a minute of it is a minute.
	for seconds, seen in pairs({ [40] = false, [70] = true }) do
		W = Opened()
		W.Until(W.Bubble)
		W.Settle(3)
		W.On(W.Bubble())
		W.Play(seconds)
		local there = W.Bubble() ~= nil and W.real.db.toldNews == nil
		W.fighting = true
		W.Settle(3)
		check(("ME76 %d seconds with the mouse on it, then a fight"):format(seconds), there and (W.real.db.toldNews == W.V.NEWS.number) == seen)
	end

	-- Nobody at the game.
	W = Opened()
	W.Until(W.Bubble)
	W.Settle(600)
	check("ME72 it waits for a player who is away", W.Bubble() ~= nil and W.real.db.toldNews == nil)
	W.Play(50)
	check("ME73 and has its whole minute once they are back", W.Bubble() ~= nil and W.real.db.toldNews == nil)
	W.Play(20)
	check("ME74 then that was seen", not W.Bubble() and W.real.db.toldNews == W.V.NEWS.number)
	W = Opened()
	W.hand.walks, W.hand.flies = true, true
	W.Until(W.Bubble)
	W.Settle(200)
	check("ME77 a flight path flies by itself", W.Bubble() ~= nil and W.real.db.toldNews == nil)
	W = Opened()
	W.hand.walks = true
	W.Until(W.Bubble)
	W.Settle(70)
	check("ME75 who walks is at the game, the mouse still", not W.Bubble() and W.real.db.toldNews == W.V.NEWS.number)

	W = Opened()
	W.inside = true
	W.Settle(FAR)
	check("ME25 it doesn't come in a dungeon", not W.scene)
	W.inside = false
	W.at.shown = false
	W.Settle(FAR)
	check("ME26 nor while the tracker isn't on screen", not W.scene)
	W.at.shown = true
	W.Until(W.Bubble)
	W.Settle(7)
	W.On(W.Bubble())
	W.Settle(90)
	check("ME27 it waits while the mouse is on its words", W.Bubble() ~= nil)
	W.Off()
	W.Play(40)
	check("ME28 and a while after", W.Bubble() ~= nil)
	W.Play(30)
	check("ME29 who doesn't answer is left alone", not W.Bubble() and not W.scene:IsVisible() and W.real.db.toldNews == W.V.NEWS.number)

	W = Opened({ schema = TEST.Q.SCHEMA, toldNews = 2 })
	W.Settle(FAR)
	check("ME30 who was told isn't told again", W.V.NEWS.number == 2 and not W.scene)
	W.V.NEWS.number = 3
	W.V.Start()
	check("ME31 but of the next news", W.Until(W.Bubble))

	-- From 2.4.0 or 2.5.0, where a fight right after its first words was enough to count as told; also with the cards on General closed already.
	for before, saved in pairs({ told = {}, ["told, its cards closed"] = { toldAlso = true, toldMaps = true, toldBars = true } }) do
		saved.schema, saved.toldNews = TEST.Q.SCHEMA, 1
		W = Opened(saved)
		check("ME84 who has it from before sees it once: " .. before, W.Until(W.Bubble) and #W.V.NEWS == 3)
		W.Settle(7)
		W.Click(W.Button("Show me"))
		W.Settle(1)
		local cards = 0
		for _, row in ipairs(W.O.PAGE.general.rows) do
			cards = cards + (type(row) == "table" and row.news and W.O.IsNews(row) and 1 or 0)
		end
		check("ME85 with a card for each of it: " .. before, W.O.IsOpen() and cards == 3, cards)
		W = Opened({ schema = TEST.Q.SCHEMA, toldNews = W.real.db.toldNews })
		W.Settle(FAR)
		check("ME86 and never again: " .. before, not W.scene and not W.Bubble())
	end

	W = Opened({})
	check("ME32 a new player is told too", W.real.isNew and W.Until(W.Bubble))
end

-- Where there is no room, no model, no scene, no animation.
do
	-- The same on both sides of the screen, and on the screen however high or low the tracker is.
	local W, left, bottom, wide, tall, x, y
	for side, from in pairs({ right = 1700, left = 60 }) do
		for _, high in ipairs({ TALL, 700, 90 }) do
			W = Opened(nil, { from = from, y = high })
			W.Until(W.Bubble)
			W.Settle(6)
			left, bottom, wide, tall = W.Rect(W.Bubble())
			x, y = W.Where()
			local beside = side == "right" and left + wide == 1687 and math.abs(x - 1642) < 0.5 or side == "left" and left == 313 and math.abs(x - 358) < 0.5
			check(("ME33 its words are beside the tracker and it is on them: %s, %d"):format(side, high), beside and math.abs(y - (bottom + tall - 2)) < 0.5, left .. ", " .. x)
			check(("ME67 and the screen has all of both: %s, %d"):format(side, high), bottom >= 4 and y + 75 <= TALL and (high ~= 700 or bottom + tall == 702), bottom .. ", " .. y)
		end
	end
	-- Leaving before it has landed, its words there already: it isn't put on them first.
	W = Opened()
	W.Until(W.Bubble)
	local before = W.Where()
	W.fighting = true
	W.Settle(0.1)
	check("ME34 cut short as it lands, it fades where it is", W.Where() == before and before ~= 1642, before)
	W = Opened()
	W.rate = 60
	W.Until(W.Where)
	W.Settle(2.4)
	local words, shows, most = nil, 0, 0
	for _ = 1, 60 do
		words = words or W.Shown()
		if words and words:GetAlpha() > 0.3 and not W.fighting then
			W.fighting, shows = true, words:GetAlpha()
		end
		W.Settle(1 / 60)
		most = W.fighting and words:IsVisible() and math.max(most, words:GetAlpha()) or most
	end
	check("ME82 nor do its words flash up when that comes as they fade in", shows > 0.3 and shows < 0.9 and most <= shows, shows .. " to " .. most)

	W = Opened(nil, { lens = 1.6 })
	W.Until(W.Bubble)
	W.Settle(1)
	local y, unit
	x, y, unit = W.Where()
	check("ME35 it is the same where the game's camera shows more than thought", math.abs(unit - 37) < 0.4 and math.abs(x - 1642) < 0.5 and math.abs(y - 700) < 0.5, unit)
	W = Opened(nil, { blind = true })
	check("ME36 and comes where the game doesn't say what that shows", W.Until(W.Bubble) and W.Where() ~= nil)

	W = Opened(nil, { stuck = true })
	check("ME37 a model that doesn't load leaves the words alone", W.Until(W.Bubble) and not W.scene:IsVisible())
	W = Opened(nil, { bare = true })
	check("ME38 so does a client without scenes", W.Until(W.Bubble))
	W.Settle(2)
	W.Click(W.Button("Not now"))
	W.Settle(1)
	check("ME39 and they can be answered", not W.Bubble() and W.real.db.toldNews == W.V.NEWS.number)

	-- Its whole visit with Animation speed Off, against that with it on: where it is, what it does, and how much of its words shows.
	local function Visit(still)
		local own, seen, flown = Opened(nil, { still = still }), {}, 0
		own.Until(own.Where)
		local function Note()
			local at, high, size = own.Where()
			local words = own.Bubble() and own.Bubble().words
			seen[#seen + 1] = ("%.2f %.2f %.2f %d %.2f %.2f"):format(at or 0, high or 0, size or 0, #own.actor.acts, words and words[1]:GetAlpha() or 0, words and words[8]:GetAlpha() or 0)
			flown = math.max(flown, at and math.abs(at - 1642) or 0)
		end
		for _ = 1, 70 do
			Note()
			own.Settle(0.1)
		end
		own.Click(own.Button("Not now"))
		for _ = 1, 30 do
			Note()
			own.Settle(0.1)
		end
		return table.concat(seen, "\n"), flown, own.scene:IsVisible()
	end
	local with, _, there = Visit(false)
	local without, flown, still = Visit(true)
	check("ME40 with Animation speed Off it flies in and off all the same", flown > 300, flown)
	check("ME41 and every moment of its visit is as for everybody else", with == without and not there and not still)
end
