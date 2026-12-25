-- A session of the add-on on the stand-in game (tests/wow.lua) with a log of quests, and Blizzard's tracker as tests/test_rows.lua has it,
-- that counts what is asked of the game. calls.lua uses it; run.py runs that.
local function Files()
	local files = {}
	for line in io.lines(CQT_ROOT .. "/CleanQuestTracker.toc") do
		line = line:gsub("%s+$", "")
		if line:match("%.lua$") then files[#files+1] = (line:gsub("\\","/")) end
	end
	return files
end
local function Session(saved, configure)
	local env = setmetatable({ CleanQuestTrackerDB = saved or {} }, { __index = _G })
	env._G = env
	setfenv(assert(loadfile(CQT_ROOT .. "/tests/wow.lua")), env)()
	if configure then configure(env) end
	local Q = {}
	for _, file in ipairs(Files()) do
		setfenv(assert(loadfile(CQT_ROOT .. "/" .. file)), env)("CleanQuestTracker", Q)
	end
	env.WOW.Fire("ADDON_LOADED", "CleanQuestTracker")
	return Q, env
end

C = { api = {}, method = {}, made = {}, apiN = 0, methodN = 0, madeN = 0 }
function ResetCounts() C.api, C.method, C.made, C.apiN, C.methodN, C.madeN = {}, {}, {}, 0, 0, 0 end
local function Bump(t, k, n) C[t][k] = (C[t][k] or 0) + 1; C[n] = C[n] + 1 end
function Top(t, n)
	local list = {}
	for k, v in pairs(C[t]) do list[#list+1] = { k, v } end
	table.sort(list, function(a, b) return a[2] > b[2] end)
	local out = {}
	for i = 1, math.min(n or 12, #list) do out[#out+1] = list[i][1] .. "=" .. list[i][2] end
	return table.concat(out, " ")
end
local function Caller()
	for level = 3, 12 do
		local info = debug.getinfo(level, "S")
		if not info then return "?" end
		local file = info.source:match("([%w]+%.lua)$")
		if file and file ~= "wow.lua" and info.what ~= "C" and not info.source:find("session") then return file end
	end
	return "?"
end
function Live(saved, quests, tweak)
	return Session(saved, function(env)
		-- frames
		local meta = getmetatable(env.UIParent)
		local old = meta.__index
		local cache = {}
		meta.__index = function(self, key)
			if type(key) == "string" and key:find("^%u") then
				Bump("method", key, "methodN")
				local fn = cache[key]
				if not fn then fn = old(self, key) cache[key] = fn end
				return fn
			end
			return old(self, key)
		end
		env.WOW.frames = setmetatable({}, { __newindex = function(t, k, v) Bump("made", Caller() .. ":" .. tostring(v._kind), "madeN"); rawset(t, k, v) end })
		env.issecretvalue = nil
		-- Blizzard's side
		local chunk = assert(loadstring(BLIZZ)); setfenv(chunk, env); chunk()
		local Thing = env.Thing
		local sample = getmetatable(Thing())
		env.Thing = function(fields)
			return setmetatable(fields or {}, { __index = function(_, key)
				if type(key) == "string" and key:find("^%u") then Bump("method", key, "methodN"); return function() end end
			end })
		end
		setfenv(chunk, env)
		env.QuestObjectiveTrackerMixin, env.ObjectiveTrackerModuleMixin = env.Module, env.Module
		env.ObjectiveTrackerFrame = env.Thing({HookScript=function() end})
		env.ObjectiveTrackerManager = {}; env.GameTooltip = env.CreateFrame("Tooltip"); env.OBJECTIVE_DASH_STYLE_HIDE = 2; env.C_PlayerInfo = { GetContentDifficultyQuestForPlayer = function() Bump("api","GetContentDifficultyQuestForPlayer","apiN") return 2 end }; env.GameFontNormal = env.CreateFrame("Font"); env.C_Texture = { GetAtlasInfo = function() Bump("api","GetAtlasInfo","apiN") return {} end }; env.C_Texture.x=1; for _, n in ipairs({"QuestFont_Large","GameFontNormalSmall","GameFontHighlightSmall","GameFontNormalMed2","GameFontNormalMed3","ObjectiveTrackerHeaderFont","ObjectiveFont","GameFontDisableSmall","GameFontHighlight","GameFontNormalLarge"}) do env[n] = { GetFont = function() return "F", 12, "" end } end env.GetDifficultyColor = function() return {r=1,g=1,b=0}, {r=1,g=1,b=1} end
		env.ObjectiveTrackerAnimLineState = { Present = 1, Adding = 2, Completing = 3, Completed = 4, Fading = 5, Faded = 6 }
		env.SecondsToClock = tostring
		env.GetPhysicalScreenSize = function() return 2560, 1440 end
		env.UIParent.GetEffectiveScale = function() return 1 end
		local m = env.CreateFrame
		env.CreateFrame = function(kind, name, parent, template)
			if template == "ObjectiveTrackerModuleTemplate" then return env.Thing({ Header = env.Thing(), ContentsFrame = env.Thing(), _events={}, }) end
			local frame = m(kind, name); rawset(frame, "_parent", parent)
			return frame
		end
		-- sizes that make sense
		local function M(name, fn) rawset(env.UIParent, "_x", 1); local mt = meta; local o = mt.__index; mt.__index = function(s, k) if k == name then Bump("method", k, "methodN"); return fn end return o(s, k) end end
		M("GetEffectiveScale", function() return 1 end) M("GetDuration", function() return 1 end)
		M("GetFrameLevel", function() return 5 end)
		M("GetStringWidth", function() return 60 end)
		M("GetAlpha", function() return 1 end)
		for _, n in ipairs({ "GetUnboundedStringWidth", "GetStringHeight", "GetWrappedWidth", "GetVerticalScrollRange" }) do M(n, function() return 14 end) end
		M("GetTextColor", function() return 1, 1, 1, 1 end)
		M("GetShadowOffset", function() return 1, -1 end)
		M("GetShadowColor", function() return 0, 0, 0, 1 end)
		M("GetWidth", function(s) return rawget(s, "_w") or 280 end)
		M("GetHeight", function(s) return rawget(s, "_h") or 400 end)
		M("GetSize", function(s) return rawget(s, "_w") or 280, rawget(s, "_h") or 400 end)
		M("GetParent", function(s) return rawget(s, "_parent") or env.UIParent end)
		M("IsVisible", function(s) return true end)
		M("GetVerticalScroll", function() return 0 end)
		M("IsMouseOver", function() return false end)
		M("GetLeft", function() return 1000 end)
		M("GetRight", function() return 1280 end)
		M("GetTop", function() return 900 end)
		M("GetBottom", function() return 300 end)
		M("GetCenter", function() return 1100, 600 end)
		M("SetHeight", function(s, h) rawset(s, "_h", h) end)
		M("SetWidth", function(s, w) rawset(s, "_w", w) end)
		M("SetSize", function(s, w, h) rawset(s, "_w", w) rawset(s, "_h", h) end)
		M("GetNormalTexture", function(s) return s:CreateTexture() end)
		for _, n in ipairs({ "GetPushedTexture", "GetHighlightTexture", "GetThumbTexture", "GetCheckedTexture", "GetFontString" }) do
			M(n, function(s) local t = rawget(s, "_" .. n) if not t then t = s:CreateTexture() rawset(s, "_" .. n, t) end return t end)
		end
		-- log
		local WOW = env.WOW
		local zones = 5
		local id = 0
		for z = 1, zones do
			WOW.log[#WOW.log + 1] = { title = "Zone " .. z, isHeader = true }
			for q = 1, quests / zones do
				id = id + 1
				WOW.log[#WOW.log + 1] = { questID = id, level = 10, difficultyLevel = 10 }
				WOW.watches[#WOW.watches + 1] = id
				WOW.objectives[id] = { { 2, 9, false }, { 1, 4, false }, { 0, 1, false } }
			end
		end
		if tweak then tweak(env) end
		-- count the game's functions
		for _, name in ipairs({ "C_QuestLog", "C_SuperTrack", "C_Map", "C_Timer" }) do
			for k, fn in pairs(env[name]) do
				env[name][k] = function(...) Bump("api", k, "apiN") return fn(...) end
			end
		end
		for _, k in ipairs({ "GetNumQuestLeaderBoards", "GetQuestLogLeaderBoard", "GetQuestObjectiveInfo", "GetQuestLogSpecialItemInfo", "GetMoney", "GetTime", "UnitName", "InCombatLockdown", "IsInGroup", "UnitExists", "GetRealZoneText", "GetPhysicalScreenSize" }) do
			local fn = env[k]
			if fn then env[k] = function(...) Bump("api", k, "apiN") return fn(...) end end
		end
	end)
end
function MakePool(Q, env)
	local T = Q.Tracker
	local pool = {}
	T.Pools.Acquire = function(_, template)
		local block = table.remove(pool)
		if not block then
			block = env.CreateFrame("Block"); block.HeaderButton = env.CreateFrame("Button"); block.ItemButton = false; block.usedLines = {}; block.height = 0; block.HeaderText = env.CreateFrame("Font"); block.template = template
			block.GetFrameLevel = function() return 1 end
			block.GetRight = function() return 1500 end
			block.GetTop = function() return 700 end
			block.GetWidth = function() return 250 end
			block.GetHeight = function() return 40 end
			for n, m in pairs(env.Block) do block[n] = m end
			block.GetLine = function(self, key)
				local line = self.usedLines[key]
				if not line then
					line = env.CreateFrame("Line"); line.Text = env.CreateFrame("Font"); line.Dash = env.CreateFrame("Font"); line.objectiveKey = key
					line.SetState = function(s, state) s.state = state end
					self.usedLines[key] = line
				end
				line.used = true
				line.Text.colorStyle = Q.Color("colorObjective")
				return line
			end
		end
		return block, true
	end
	T.Pools.Release = function(b) pool[#pool+1] = b end
	T.PatchBlock = function() end
end
function Alloc(fn)
	collectgarbage() collectgarbage() collectgarbage("stop")
	local before = collectgarbage("count")
	fn()
	local after = collectgarbage("count")
	collectgarbage("restart")
	return after - before
end
