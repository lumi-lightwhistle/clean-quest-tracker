-- How the settings window moves and answers the hand (UI/OptionsMotion.lua): a movement gets there quickly, never past its
-- end, can be sent elsewhere on the way, and nothing keeps running once all is still.
local check = TEST.check
local client, env = TEST.Client({}, function() end)
local M, hand = client.Options.Motion, env.WOW.hand

-- Lets time go by, `step` seconds a frame (a sixtieth).
local function Wait(seconds, step)
	step = step or 1 / 60
	for _ = 1, math.floor(seconds / step + 0.5) do
		env.WOW.Advance(step)
		for _, frame in ipairs(env.WOW.frames) do
			if frame._shown and frame._scripts.OnUpdate then
				frame._scripts.OnUpdate(frame, step)
			end
		end
	end
end

------------------------------------------------------------------------------------------------------------------------
-- Springs
------------------------------------------------------------------------------------------------------------------------
check("V1 nothing runs at first", not M.Busy())
local seen, ends = {}, 0
local spring = M.Spring(function(x) seen[#seen + 1] = x end)
function spring.done() ends = ends + 1 end
spring:Go(0)
check("V2 its first place is there at once", spring.x == 0 and #seen == 1 and ends == 1 and not M.Busy())
seen = {}
spring:Go(1)
check("V3 the next one is on its way", spring.x == 0 and M.Busy() and spring:Moving())
Wait(0.25)
local back, past = 0, 0
for index, x in ipairs(seen) do
	back = back + (index > 1 and x < seen[index - 1] and 1 or 0)
	past = past + (x > 1 and 1 or 0)
end
check("V3b there in under a quarter of a second, never back or past it", spring.x == 1 and back == 0 and past == 0, spring.x)
check("V3c most of the way in a tenth of one", seen[6] > 0.9, seen[6])
check("V3d and then nothing runs", ends == 2 and not M.Busy() and not spring:Moving(), ends)

local places = {}
for index, step in ipairs({ 1 / 30, 1 / 60, 1 / 240 }) do
	local one = M.Spring(function() end, 0.0001, 0)
	one:Go(1)
	Wait(0.1, step)
	places[index] = one.x
	Wait(0.5)
end
check("V4 the same way at any frame rate", math.abs(places[1] - places[2]) < 1e-6 and math.abs(places[2] - places[3]) < 1e-6,
	table.concat(places, " "))

spring:Go(0)
Wait(0.05)
local x, v = spring.x, spring.v
spring:Go(1)
check("V5 sent back on the way, from where it is and as fast as it goes", spring.x == x and spring.v == v and x > 0 and x < 1 and v < 0)
Wait(0.4)
check("V5b it gets there", spring.x == 1 and not M.Busy())
spring:Go(0)
Wait(3, 3)
check("V6 after a hitch it is no further than one slow frame", spring.x > 0 and spring.x < 1, spring.x)
Wait(0.4)

local speed = client.db.animSpeed
client.db.animSpeed = "off"
spring:Go(1)
check("V7 with animations on None it is there at once", spring.x == 1 and not M.Busy())
client.db.animSpeed = speed
spring:Go(0)
Wait(1 / 60)
env.WOW.combat = true
Wait(1 / 60)
check("V7b and when combat starts on the way", spring.x == 0 and not M.Busy(), spring.x)
env.WOW.combat = false
M.Still(function() spring:Go(1) end)
check("V7c and when nobody is looking", spring.x == 1 and not M.Busy())
local ok = pcall(M.Still, function() error("no") end)
spring:Go(0)
check("V7d which ends even when something goes wrong", not ok and spring.x == 1 and M.Busy())
Wait(0.4)

local drawn
local set = M.Springs(function(...) drawn = { ... } end)
set:Go({ 1, 10 })
set:Go({ 2, 20 })
Wait(0.05)
check("V8 numbers that go together", drawn[1] > 1 and drawn[1] < 2 and math.abs(drawn[2] - drawn[1] * 10) < 1e-6)
set:Put(1, 0)
Wait(0.4)
check("V8b one of them set off from elsewhere", drawn[1] == 2 and drawn[2] == 20 and not M.Busy())

------------------------------------------------------------------------------------------------------------------------
-- One frame in another's place
------------------------------------------------------------------------------------------------------------------------
env.GetPhysicalScreenSize = function() return 1920, 1080 end
local worst, between = 0, 0
local function Page()
	local page = { shown = false, alpha = 0 }
	function page:Show() self.shown = true end
	function page:Hide() self.shown = false end
	function page:GetEffectiveScale() return 0.64 end
	return page
end
local A, B, C = Page(), Page(), Page()
local pages = { A, B, C }
local turn = M.Turn(function(page, alpha, drop)
	page.alpha, page.drop = alpha, drop
	local pixels = drop * 1080 / 768 * 0.64
	between = math.max(between, math.abs(pixels - math.floor(pixels + 0.5)))
	local sum, most = 0, 0
	for _, one in ipairs(pages) do
		sum, most = sum + (one.shown and one.alpha or 0), math.max(most, one.shown and one.alpha or 0)
	end
	worst = math.max(worst, sum - most)
end)
local function Showing()
	local out = ""
	for index, page in ipairs(pages) do
		out = out .. (page.shown and page.alpha == 1 and page.drop == 0 and index or page.shown and "?" or "")
	end
	return out
end
turn:To(A)
check("V9 the first is there at once", Showing() == "1" and not M.Busy(), Showing())
turn:To(B)
Wait(0.4)
check("V9b the next takes its place", Showing() == "2" and not M.Busy(), Showing())
turn:To(C)
Wait(0.05)
turn:To(B)
Wait(0.4)
check("V10 back again on the way", Showing() == "2" and not M.Busy(), Showing())
for index = 1, 12 do -- one after the other, faster than they can come
	turn:To(pages[index % 3 + 1])
	Wait(index % 4 / 60)
end
Wait(0.4)
check("V10b many of them in a row: the last one shows, alone", Showing() == "1" and not M.Busy(), Showing())
check("V10c two are never read through each other", worst < 0.3, worst)
check("V10d one comes up in whole screen pixels", between < 1e-6, between)

------------------------------------------------------------------------------------------------------------------------
-- Lines that come, go and change places
------------------------------------------------------------------------------------------------------------------------
do
	local a, b, c = { name = "a" }, { name = "b" }, { name = "c" }
	local lines, at, blink = { a, b, c }, {}, {}
	local rows = M.Rows(lines, function(line, y, share)
		local last = at[line]
		if last and last.share > 0 and share > 0 and math.abs(y - last.y) > 20 then
			blink[#blink + 1] = line.name .. " jumped"
		end
		at[line] = { y = y, share = share }
	end, function()
		for _, one in ipairs(lines) do
			for _, other in ipairs(lines) do
				if one ~= other and at[one].share > 0 and at[other].share > 0 and math.abs(at[one].y - at[other].y) < 9.9 then
					blink[#blink + 1] = one.name .. " over " .. other.name
				end
			end
		end
	end)
	local function Told()
		local out = {}
		for index, line in ipairs(lines) do
			out[index] = at[line].share == 0 and "-" or at[line].share == 1 and tostring(at[line].y) or "?"
		end
		return table.concat(out, " ")
	end
	rows:Go({ [a] = 0, [b] = 40, [c] = 80 })
	check("V18 the first lines are there at once", Told() == "0 40 80" and not M.Busy(), Told())
	rows:Go({ [a] = 0, [c] = 40 })
	Wait(0.05)
	local on_its_way = M.Busy()
	Wait(0.6)
	check("V18b one that leaves goes, and those under it come up", on_its_way and Told() == "0 - 40" and not M.Busy(), Told())
	rows:Go({ [a] = 0, [b] = 40, [c] = 80 })
	Wait(0.6)
	check("V18c back again, in its place", Told() == "0 40 80" and not M.Busy(), Told())
	rows:Go({ [c] = 0, [a] = 40, [b] = 80 })
	Wait(0.8)
	check("V19 one that passes others goes and comes, and is never read through them", Told() == "40 80 0" and #blink == 0 and not M.Busy(),
		Told() .. "; " .. table.concat(blink, ", "))
	rows:Go({ [a] = 0, [b] = 40, [c] = 80 })
	Wait(0.05)
	rows:Go({ [c] = 0, [a] = 40, [b] = 80 })
	Wait(0.03)
	rows:Go({ [b] = 0, [c] = 40 })
	Wait(0.8)
	check("V19b also when it changes again on the way", Told() == "- 0 40" and not M.Busy(), Told())
	rows:Go({ [a] = 0 }, true)
	check("V19c or at once, when asked", Told() == "0 - -" and not M.Busy(), Told())

	local x
	local spring = M.Spring(function(value) x = value end)
	spring:Go(0, true)
	spring:Go(10)
	Wait(0.03)
	M.Awake(false)
	Wait(0.02)
	check("V20 as the window closes all that moves arrives", x == 10 and not M.Busy(), x)
	spring:Go(20)
	Wait(0.02)
	check("V20b and while it is closed nothing sets off", x == 20 and not M.Busy(), x)
	M.Awake(true)
	spring:Go(30)
	check("V20c until it is open again", x == 20 and M.Busy(), x)
	spring:Go(30, true)
end

------------------------------------------------------------------------------------------------------------------------
-- Resting on something
------------------------------------------------------------------------------------------------------------------------
local taken = ""
local rest = M.Rest(function(what) taken = taken .. (what or "-") end, M.TRY)
for _, what in ipairs({ "a", "b", "c" }) do
	rest.Point(what)
	Wait(0.05)
	rest.Point(nil)
	Wait(1 / 60)
end
Wait(0.5)
check("V11 crossing things takes up none of them", taken == "" and not M.Busy(), taken)
rest.Point("a")
Wait(0.15)
check("V11b resting on one does", taken == "a", taken)
rest.Point(nil)
Wait(0.05)
rest.Point("b")
Wait(0.1)
check("V11c the next one is quicker, with nothing in between", taken == "ab", taken)
rest.Point(nil)
Wait(0.3)
check("V11d and leaving goes back", taken == "ab-" and not M.Busy(), taken)
rest.Now("c")
rest.Forget()
rest.Point(nil)
Wait(0.3)
check("V11e except when it was dealt with", taken == "ab-c" and not M.Busy(), taken)

------------------------------------------------------------------------------------------------------------------------
-- The hand
------------------------------------------------------------------------------------------------------------------------
local function Button()
	local button = { scripts = {}, over = true }
	function button:SetScript(name, handler) self.scripts[name] = handler end
	function button:SetHitRectInsets() end
	function button:IsMouseOver(top) self.asked = top return self.over end
	return button
end
local said = ""
local function Say(word)
	return function() said = said .. word end
end
local button = Button()
M.Press(button, Say("down "), Say("off "), Say("up "))
local function Down() hand.down = true button.scripts.OnMouseDown(button, "LeftButton") end
local function Up(clicked)
	hand.down = false
	button.scripts.OnMouseUp(button, "LeftButton")
	if clicked then
		button.scripts.OnClick(button, "LeftButton")
	end
	Wait(1 / 30)
end
Down()
check("V12 a press acts as the mouse goes down", said == "down " and M.Holding(), said)
Up(true)
check("V12b and its click doesn't act again", said == "down up " and not M.Holding() and not M.Busy(), said)
said = ""
button.scripts.OnClick(button, "LeftButton")
check("V12c a click without the mouse is all of it", said == "down up ", said)
said = ""
Down()
button.over = false
Wait(0.05)
button.over = true
Wait(0.05)
button.over = false
Wait(0.05)
Up(false)
check("V13 sliding off takes it back, and on again does it", said == "down off down off up ", said)
said, button.over = "", true
button.scripts.OnMouseDown(button, "RightButton")
check("V13b the other mouse button is nothing to it", said == "" and not M.Holding())
Down()
hand.down = false
Wait(1 / 30)
check("V14 let go where nothing could tell of it", said == "down up " and not M.Holding() and not M.Busy(), said)
said = ""
M.Later("a", Say("now "))
Down()
M.Later("a", Say("one "))
M.Later("a", Say("two "))
check("V15 what the mouse comes to waits until it is let go", said == "now down ", said)
Up(true)
check("V15b and only the last of it counts", said == "now down up two ", said)
said = ""
Down()
M.Later("a", Say("leaves-a "))
M.Later("b", Say("comes-b "))
M.Later("b", Say("leaves-b "))
M.Later("a", Say("comes-a "))
Up(true)
check("V15c and in the order the mouse went", said == "down up leaves-b comes-a ", said)
said = ""
button.scripts.OnMouseDown(button, "LeftButton") -- a controller's cursor: the game says of no button that it is down
Wait(0.2)
local still = M.Holding()
Up(true)
check("V17 a press the game doesn't tell of lasts until it is let go, and is one", still and said == "down up "
	and not M.Holding() and not M.Busy(), said)
M.Reach(button, 1, 2, 3, 4)
M.Over(button)
check("V16 a button's place can be larger than it looks", button.asked == 3)
