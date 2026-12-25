-- How much the add-on asks of the game for each thing it does, on the stand-in (session.lua). Counts are the same on any machine at any
-- load, so they compare two versions of the code; they don't say how long something takes (game.lua does).
local ZONES = { "Westfall", "Duskwood", "Elwynn Forest", "The Barrens", "Mulgore" }
local QUESTS = 35
local LOOKS = {
	{ "Nothing round it" },
	{ "Panel and border", nil, { backdrop = true, border = true, background = "plain" } },
	{ "Clouds", nil, { backdrop = true, border = true, background = "clouds" } },
	{ "Adventurer", "adventurer" },
	{ "Thunder Bluff", "thunder" },
	{ "Darnassus", "darnassus" },
}

local function Start(theme, settings)
	local colors = 0
	local Q, env = Live({}, QUESTS, function(env)
		local zone = 0
		for _, entry in ipairs(env.WOW.log) do
			if entry.isHeader then
				zone = zone + 1
				entry.title = ZONES[zone]
			end
		end
		env.C_Map.GetMapArtLayers = function() return { { tileWidth = 256, tileHeight = 256, layerWidth = 1002, layerHeight = 668 } } end
		env.C_Map.GetMapArtLayerTextures = function()
			local files = {}
			for index = 1, 12 do files[index] = 1000 + index end
			return files
		end
		local make = env.CreateColor
		env.CreateColor = function(...) colors = colors + 1 return make(...) end
	end)
	MakePool(Q, env)
	if theme then Q.SetTheme(theme) end
	for key, value in pairs(settings or {}) do Q.Set(key, value) end
	local function One(label, run, times)
		colors = 0
		ResetCounts()
		local garbage = Alloc(run)
		times = times or 1
		print(("  %-34s %6d facts read %6d frame calls %7.1f KB garbage %4d colours"):format(label, C.apiN / times, C.methodN / times, garbage / times, colors / times))
	end
	One("login", function() env.WOW.Fire("PLAYER_LOGIN") end)
	One("the first drawing", function()
		env.WOW.RunTimers()
		env.WOW.now = env.WOW.now + 5
		env.WOW.RunTimers()
	end)
	return Q, env, One
end

for _, look in ipairs(LOOKS) do
	print(("%s, %d quests in %d zones"):format(look[1], QUESTS, #ZONES))
	local Q, env, One = Start(look[2], look[3])
	local T = Q.Tracker
	local function Measure(folds)
		T.Update(3)
		One(folds .. "a look, nothing new", T.SignatureChanged)
		One(folds .. "laid out, nothing new", function() T.Update(2) end)
		local goal = env.WOW.objectives[1][1]
		goal[1] = goal[1] + 1
		One(folds .. "one goal moved on", function() T.Update(1) end)
		One(folds .. "everything drawn", function() T.Update(3) end)
	end
	Measure("all open: ")
	for index, name in ipairs(T.zoneNames) do Q.db.collapsed[name] = index > 1 or nil end
	Measure("one open: ")
	One("the frame, for a setting", Q.Frame.Apply)
	local host = Q.Frame.host
	local resized = host:GetScript("OnSizeChanged")
	resized(host, 280, 331)
	One("a frame of the height easing", function()
		for step = 1, 10 do
			host:SetHeight(331 + step * 3)
			resized(host, 280, 331 + step * 3)
		end
	end, 10)
end
