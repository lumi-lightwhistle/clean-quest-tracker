-- The tracker's timing kit, for the running game (docs/rework.md, Measuring again): it reads the client's own profiler, tries themes and
-- settings on, and puts them back. Not part of the add-on; it is gone with the next /reload.
local M, Q, P, NAME = CQM, CleanQuestTracker, C_AddOnProfiler, "CleanQuestTracker"
local T, F, O = Q.Tracker, Q.Frame, Q.Options
local function m(i) return P.GetAddOnMetric(NAME, i) end
local L = {}
local box = CreateFrame("ScrollFrame", "CQMOut", UIParent, "UIPanelScrollFrameTemplate")
box:SetFrameStrata("TOOLTIP") box:SetPoint("BOTTOMLEFT", 40, 120) box:SetSize(620, 260)
local back = box:CreateTexture(nil, "BACKGROUND") back:SetAllPoints() back:SetColorTexture(0, 0, 0, .9)
local e = CreateFrame("EditBox", "CQMText", box) e:SetMultiLine(true) e:SetAutoFocus(false) e:SetMaxLetters(0) e:SetFont("Fonts\\ARIALN.TTF", 11, "") e:SetWidth(600) box:SetScrollChild(e)
e:SetScript("OnEscapePressed", e.ClearFocus)
local function out(...) L[#L + 1] = select("#", ...) > 1 and string.format(...) or (...) e:SetText(table.concat(L, "\n")) end
M.out = out
function M.clear() wipe(L) e:SetText("") end
function M.copy() e:SetFocus() e:HighlightText() end
local function mid(r) table.sort(r) return r[math.ceil(#r / 2)] or 0, r[1] or 0, r[#r] or 0 end
-- one job after another, a coroutine: W(s) waits s seconds; frames are watched all the while
local co
local function W(s) C_Timer.After(s, function() local ok, x = coroutine.resume(co) if not ok then out("ERROR " .. tostring(x)) M.back() end end) coroutine.yield() end
local function go(f) co = coroutine.create(function() f() out("-- done") end) local ok, x = coroutine.resume(co) if not ok then out("ERROR " .. tostring(x)) end end
local watch, sum, worst, n, real, t = CreateFrame("Frame"), 0, 0, 0, 0, 0
watch:SetScript("OnUpdate", function(_, el) local a = m(3) t, sum, worst = t + el, sum + a, max(worst, a) if a > .05 then n = n + 1 end real = max(real, el * 1000) end)
local function zero() t, sum, worst, n, real = 0, 0, 0, 0, 0 end
-- what a call costs itself, and with all that follows it for s seconds (less what rest costs in that time)
M.rest = 0
local function act(name, f, s, times)
	local own, all, big, frame, kb = {}, {}, {}, {}, {}
	for i = 1, times or 5 do
		W(.3) zero()
		local r = P.MeasureCall(function() f(i) end)
		W(s or 1)
		own[i], all[i], big[i], frame[i], kb[i] = r.elapsedMilliseconds, r.elapsedMilliseconds + sum - M.rest * t, worst, real, (r.allocatedBytes or 0) / 1024
	end
	local a, _, b = mid(own) local c, _, d = mid(all) local g = mid(big) local h, _, k = mid(frame)
	out("%s: call %.2f (%.2f) all %.2f (%.2f) worst frame of ours after %.2f; game frame %.0f (%.0f); %.0f KB", name, a, b, c, d, g, h, k, (mid(kb)))
end
M.act = act
local function rest(name, s, times)
	local r, w = {}, 0
	W(.6)
	for i = 1, times or 3 do zero() W(s or 2) r[i] = sum / t w = max(w, worst) end
	local a, b, c = mid(r)
	out("rest %s: %.2f ms a second (%.2f to %.2f), worst frame %.2f", name, a, b, c, w)
	return a
end
local function mem(k) UpdateAddOnMemoryUsage() local a = GetAddOnMemoryUsage(NAME) collectgarbage() UpdateAddOnMemoryUsage() out("mem %s: %.0f KB, %.0f clean", k, a, GetAddOnMemoryUsage(NAME)) end
M.mem = mem
-- what is built: frames, textures and texts under a frame, and which of our pictures are in use
local function count(k)
	local c, files = { Frame = 0, Texture = 0, FontString = 0, Other = 0, shown = 0, anim = 0 }, {}
	local seen = {}
	local function look(f)
		if seen[f] then return end seen[f] = true
		c.Frame = c.Frame + 1
		for _, r in ipairs({ f:GetRegions() }) do
			local kind = r:GetObjectType() c[c[kind] and kind or "Other"] = (c[kind] or c.Other) + 1
			if r:IsVisible() then c.shown = c.shown + 1 end
			if kind == "Texture" or kind == "MaskTexture" then
				local ok, p = pcall(r.GetTextureFilePath, r) p = ok and type(p) == "string" and p:match("[Mm]edia[\\/](%w+)")
				if p then local x = files[p] or { 0, 0 } files[p] = x x[1] = x[1] + 1 if r:IsVisible() then x[2] = x[2] + 1 end end
			end
		end
		for _, h in ipairs({ f:GetChildren() }) do look(h) end
	end
	for _, f in ipairs({ CleanQuestTrackerFrame, CleanQuestTrackerOptions }) do look(f) end
	local a = {} for p, x in pairs(files) do a[#a + 1] = p .. " " .. x[1] .. "/" .. x[2] end table.sort(a)
	out("built %s: frames %d, textures %d, texts %d, others %d, regions seen %d; ours: %s", k, c.Frame, c.Texture, c.FontString, c.Other, c.shown, table.concat(a, ", "))
end
M.count = count
local saved, focus
function M.keep() if not saved then saved, focus = CopyTable(CleanQuestTrackerDB), C_SuperTrack.GetSuperTrackedQuestID() end end
function M.back()
	if not saved then return end
	local db = CleanQuestTrackerDB
	for k in pairs(db) do if saved[k] == nil then db[k] = nil end end
	for k, v in pairs(saved) do db[k] = type(v) == "table" and CopyTable(v) or v end
	C_SuperTrack.SetSuperTrackedQuestID(focus or 0)
	Q.SetTheme(db.theme) Q.Apply()
	out("put back: theme %s", tostring(db.theme))
end
function M.same()
	local function eq(a, b) if type(a) ~= "table" or type(b) ~= "table" then return a == b end for k, v in pairs(a) do if not eq(v, b[k]) then return false, k end end for k in pairs(b) do if a[k] == nil then return false, k end end return true end
	for k, v in pairs(saved) do if not eq(v, CleanQuestTrackerDB[k]) then out("differs: %s", k) end end
	for k in pairs(CleanQuestTrackerDB) do if saved[k] == nil then out("new: %s", k) end end
	out("checked the settings against what they were")
end
local function theme(k, bg, eff, foc) Q.SetTheme(k) if bg then Q.Set("background", bg) end if k ~= "original" then Q.Set("effect", eff or "none") Q.Set("focusEffect", foc or "none") end Q.Apply() end
M.theme = theme
local function quests() local r = {} T.module:EnumerateActiveBlocks(function(b) if type(b.id) == "number" then r[#r + 1] = b.id end end) table.sort(r) return r end
-- The same start for everybody, whatever the player has folded: the third zone open, the others folded.
local function fold() for i, z in ipairs(T.zoneNames) do Q.db.collapsed[z] = i ~= 3 or nil end T.Update(3) W(.6) end
local function list(k)
	fold() M.rest = rest(k .. " at rest")
	local z = T.zoneNames[3]
	act(k .. " look for news, none", function() T.SignatureChanged() end, .1, 15)
	act(k .. " lay out again, nothing changed", function() T.Update(2) end, .3, 9)
	act(k .. " draw it all", function() T.Update(3) end, .3, 9)
	act(k .. " fold or open a zone", function() T.ToggleZone(z) end, 1, 6)
	local q = quests()
	act(k .. " focus a quest", function(i) C_SuperTrack.SetSuperTrackedQuestID(q[(i - 1) % #q + 1]) end, 1.5, 6)
end
M.list = list
local function run1()
	M.keep()
	out("%d quests drawn, %d zones, %.0f fps, theme %s", #quests(), #T.zoneNames, GetFramerate(), Q.ThemeKey())
	mem("now") count("now")
	list("as it is")
	theme("original", "plain") W(1) list("plain tracker, no background") count("plain") mem("plain")
	theme("adventurer") W(1) list("Adventurer, no effects") count("Adventurer")
	theme("thunder") W(1) list("Thunder Bluff, no effects") count("Thunder")
	theme("darnassus") W(1) list("Darnassus, no effects") count("Darnassus")
	mem("after the themes")
	M.back()
end
function M.run1() go(run1) end
function M.run2()
	go(function()
		M.keep()
		theme("original", "plain") W(1) rest("plain")
		for _, b in ipairs(Q.BACKGROUNDS) do theme("original", b.key) W(.8) rest("background " .. b.key, 2, 2) end
		for _, b in ipairs(Q.EFFECTS) do theme(b.theme, nil, b.key) W(1.2) rest("effect " .. b.key, 3, 3) end
		mem("after every background and effect")
		for _, b in ipairs(Q.FOCUS_EFFECTS) do theme(b.theme or "adventurer", nil, nil, b.key) fold() local q = quests() act("focus with " .. b.key, function(i) C_SuperTrack.SetSuperTrackedQuestID(q[(i - 1) % #q + 1]) end, 4, 2) end
		count("after all") M.back()
	end)
end
-- The settings window: each page and some lines that open, the first time and again.
local function run3()
	M.keep() M.rest = 0 mem("before the settings")
	act("open the settings, first", function() O.Toggle() end, 1, 1)
	act("close", function() O.Toggle() end, .6, 1)
	act("open the settings, again", function() O.Toggle() end, .8, 1)
	for round = 1, 2 do
		for _, p in ipairs(O.PAGES) do if p.id then act(("page %s, time %d"):format(p.name, round), function() O.Open(p.id) end, 1, 1) end end
	end
	mem("every page")
	for _, k in ipairs({ "background", "borderFinish", "colorTitle", "poiStyle", "textEdge" }) do
		for round = 1, 2 do act(("line %s, time %d"):format(k, round), function() O.GoTo(k) end, 1.2, 1) end
	end
	theme("adventurer", nil, "compass", "coin") W(1)
	for _, k in ipairs({ "titlePicture", "effect", "focusEffect", "background" }) do
		for round = 1, 2 do act(("Adventurer, line %s, time %d"):format(k, round), function() O.GoTo(k) end, 1.5, 1) end
	end
	rest("the settings open") mem("every line") act("close", function() O.Toggle() end, .6, 1) mem("settings shut") M.back()
end
function M.run3() go(run3) end
-- Every zone open, back to back.
local function run4()
	M.keep()
	for _, k in ipairs({ "original", "adventurer", "thunder", "darnassus" }) do
		theme(k) wipe(Q.db.collapsed) Q.db.collapsedBeforeFocus = nil T.Update(3) W(1.5)
		act(k .. ", all open: look for news, none", T.SignatureChanged, .1, 11)
		act(k .. ", all open: lay out again, nothing changed", function() T.Update(2) end, .1, 11)
		act(k .. ", all open: draw it all", function() T.Update(3) end, .1, 11)
	end
	M.back() W(.5) M.same()
end
function M.run4() go(run4) end
-- Why it looks at the quests as often as it does: how often that was, and every event of the game, in 20 seconds of standing still.
function M.why()
	go(function()
		local looks, seen, f, names = 0, {}, CreateFrame("Frame"), {}
		hooksecurefunc(T, "SignatureChanged", function() looks = looks + 1 end)
		f:SetScript("OnEvent", function(_, event) seen[event] = (seen[event] or 0) + 1 end) f:RegisterAllEvents()
		W(20) f:UnregisterAllEvents()
		for event, times in pairs(seen) do names[#names + 1] = event .. " " .. times end table.sort(names)
		out("%d looks in 20 seconds; %s", looks, table.concat(names, ", "))
	end)
end
-- Only what moves, about 6 minutes: each effect at rest and a frame of it by itself, the effects on a focused quest, the backgrounds.
function M.effects()
	go(function()
		M.keep() out("%.0f frames a second, theme %s, effect %s", GetFramerate(), Q.ThemeKey(), tostring(Q.db.effect)) rest("as it is")
		for _, b in ipairs(Q.EFFECTS) do
			theme(b.theme, nil, b.key) W(1.2) rest("effect " .. b.key, 2, 3)
			local s, r = F.EffectStage(), {}
			if s and s.kind then for i = 1, 7 do r[i] = P.MeasureCall(function() for _ = 1, 40 do s:Step(.009, 1) end end).elapsedMilliseconds / 40 end out("a frame of %s: %.4f (%.4f to %.4f)", b.key, mid(r)) end
		end
		for _, b in ipairs(Q.FOCUS_EFFECTS) do
			theme(b.theme or "adventurer", nil, nil, b.key) fold() M.rest = rest("before " .. b.key, 1, 2)
			local q = quests() act("focus with " .. b.key, function(i) C_SuperTrack.SetSuperTrackedQuestID(q[(i - 1) % #q + 1]) end, 3, 3)
		end
		theme("original", "plain") W(1) rest("plain")
		for _, b in ipairs(Q.BACKGROUNDS) do if not b.theme then theme("original", b.key) W(.8) rest("background " .. b.key, 2, 2) end end
		M.back() W(1) rest("as it is, again") M.same() out("%.0f frames a second at the end", GetFramerate())
	end)
end
-- For a before and an after: the same readings of both, about 7 minutes. Reload first, so that the settings are opened for the first time.
function M.all()
	go(function()
		run4() run1() run3()
		for k, of in pairs({ windmill = "thunder", kite = "thunder", kodo = "thunder", thunder = "thunder", wisp = "darnassus", pond = "darnassus" }) do theme(of, nil, k) W(1.2) rest("effect " .. k, 3, 3) end
		for _, b in ipairs(Q.FOCUS_EFFECTS) do
			theme(b.theme or "adventurer", nil, nil, b.key) fold() M.rest = rest("before " .. b.key, 1, 2)
			local q = quests() act("focus with " .. b.key, function(i) C_SuperTrack.SetSuperTrackedQuestID(q[(i - 1) % #q + 1]) end, 3, 3)
		end
		M.back() W(.5) M.same() out("%.0f frames a second at the end", GetFramerate())
	end)
end
out("%.0f frames a second", GetFramerate()) out("kit ready; peak %.2f, frames over 1/5/10/50 ms: %d %d %d %d", m(4), m(5), m(6), m(7), m(8))
CQMBox:SetScript("OnEnterPressed", function(b) local s = b:GetText() b:SetText("") b:ClearFocus() local g, x = loadstring(s) if g then local ok, y = pcall(g) if not ok then out("ERROR " .. tostring(y)) end else out("SYNTAX " .. tostring(x)) end end)
