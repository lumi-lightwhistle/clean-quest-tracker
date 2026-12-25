-- The drawing that costs nothing when nothing is new (Core/Paint.lua), and what is painted with it: the panel, its border, the search
-- strip and the progress bars. All of them are gone over many times a second while the list's height eases or a setting is dragged.
local check = TEST.check
local Q, env = TEST.Client({}, function() end)
local Paint, F = Q.Paint, Q.Frame
Q.Tracker.PixelsPerUnit = function()
	return 1.875 -- 1440 pixels high at scale 1
end

-- Every call to a texture that changes something, from now on.
local calls, log = 0, {}
local WATCHED = { "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "Show", "Hide", "SetVertexColor", "SetColorTexture",
	"SetTexCoord", "SetGradient", "SetTexture", "SetAlpha" }
local function Listen(texture)
	for _, name in ipairs(WATCHED) do
		local own = texture[name]
		texture[name] = function(self, ...)
			calls = calls + 1
			log[#log + 1] = name
			return own and own(self, ...)
		end
	end
	return texture
end
local function Calls(run)
	calls, log = 0, {}
	run()
	return calls, table.concat(log, " ")
end

------------------------------------------------------------------------------------------------------------------------
-- The helpers
------------------------------------------------------------------------------------------------------------------------
local owner, other = env.CreateFrame("Frame"), env.CreateFrame("Frame")
local texture = Listen(owner:CreateTexture())
local function Draw(x, height, r, anchor)
	Paint.Place(texture, x, 0, 10, height, anchor or owner)
	Paint.Tint(texture, r, 0, 0, 1)
	Paint.Crop(texture, 0, 1, 0, 1)
end
local first = Calls(function() Draw(0, 20, 1) end)
local again = Calls(function() Draw(0, 20, 1) end)
check("PA1 drawn the same again, nothing is said to the game", first > 0 and again == 0, first .. " " .. again)
local _, taller = Calls(function() Draw(0, 21, 1) end)
local _, moved = Calls(function() Draw(3, 21, 1) end)
local _, red = Calls(function() Draw(3, 21, 0.5) end)
local _, elsewhere = Calls(function() Draw(3, 21, 0.5, other) end)
check("PA2 only what is new is", taller == "SetHeight" and moved == "SetPoint" and red == "SetVertexColor" and elsewhere == "SetPoint",
	table.concat({ taller, moved, red, elsewhere }, ", "))
Draw(3, 21, 0.5)
local _, gone = Calls(function() Draw(3, 0, 0.5) end)
local still = Calls(function() Draw(3, 0, 0.5) Paint.Hide(texture) end)
local _, back = Calls(function() Draw(3, 21, 0.5) end)
check("PA3 with no size it is hidden, once, and comes back as it was", gone == "Hide" and still == 0 and back == "Show", gone .. ", " .. back)

-- Between a picture's colour, a flat colour and a gradient the last one said counts, whatever it was before.
local function Ink(way, ...)
	local values = { ... }
	return (select(2, Calls(function() Paint[way](texture, unpack(values)) end)))
end
local flat = Ink("Flat", 1, 1, 1, 1) .. "/" .. Ink("Flat", 1, 1, 1, 1)
local shade = Ink("Shade", "VERTICAL", 1, 1, 1, 1, 0, 0, 0, 1) .. "/" .. Ink("Shade", "VERTICAL", 1, 1, 1, 1, 0, 0, 0, 1) .. "/"
	.. Ink("Shade", "VERTICAL", 1, 1, 1, 1, 0, 0, 0, 0.5)
local flatAgain = Ink("Flat", 1, 1, 1, 1)
check("PA4 a gradient and a flat colour take each other's place", flat == "SetVertexColor SetColorTexture/"
	and shade == "SetColorTexture SetGradient//SetGradient" and flatAgain == "SetVertexColor SetColorTexture", flat .. " " .. shade .. " " .. flatAgain)

------------------------------------------------------------------------------------------------------------------------
-- The panel, its border and its background
------------------------------------------------------------------------------------------------------------------------
local frame = env.CreateFrame("Frame")
local create = frame.CreateTexture
function frame:CreateTexture(...)
	return Listen(create(self, ...))
end
local panel = F.NewBackdrop(frame)
Q.SetAll({ backdrop = true, border = true, opacity = 0.8, cornerSize = 10 })
local function Panel(height)
	return (Calls(function()
		panel:Read(1)
		panel:Layout(0, 0, 280, height)
	end))
end
local made, same, eased = Panel(300), Panel(300), Panel(301)
check("PA5 the panel and its border are drawn once", made > 60 and same == 0, made .. " " .. same)
check("PA6 and as the height eases, only what the height moves", eased > 0 and eased < made / 2, eased .. " of " .. made)

------------------------------------------------------------------------------------------------------------------------
-- A progress bar
------------------------------------------------------------------------------------------------------------------------
for _, look in ipairs({ { "original", 0 }, { "original", 1 }, { "thunder", 0 } }) do
	Q.SetTheme(look[1])
	Q.SetAll({ bars = true, barStyle = look[2] == 1 and "segmented" or "smooth" })
	local block = env.CreateFrame("Frame")
	local createFrame = env.CreateFrame
	env.CreateFrame = function(...)
		local made = createFrame(...)
		made.CreateTexture = function(self, ...)
			return Listen(getmetatable(self).__index(self, "CreateTexture")(self, ...))
		end
		return made
	end
	local bar = Q.NewProgressBar(block)
	env.CreateFrame = createFrame
	bar.inner.GetWidth = function() return 120 end
	bar.inner.GetHeight = function() return 5 end
	bar.GetWidth, bar.GetHeight = bar.inner.GetWidth, bar.inner.GetHeight
	local function Bar(done)
		return (Calls(function()
			Q.SetBarInset(bar, 9, 8)
			Q.SetBarProgress(bar, "one", done, 10, false)
		end))
	end
	Bar(3)
	local again = Bar(3)
	check("PA7 a bar that shows what it did isn't drawn again: " .. look[1] .. " " .. look[2], again == 0, again .. " " .. table.concat(log, " "))
end
