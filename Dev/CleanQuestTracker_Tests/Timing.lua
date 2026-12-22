-- How long a click on a quest keeps the game busy, and whose time it is. For developers; never packaged.
--
--   /cqttest click       then click a quest in the tracker: the two seconds after it, as the add-on is now
--   /cqttest click old   the same click done the old way, to compare: every quest event redraws the whole list, and
--                        the game builds its own quest log before Clean Quest Log opens (the redraw for every frame of
--                        a change in height is not brought back, so it was a little worse still)
--   /cqttest play        the next ten seconds, whatever you do (loot, fight, fold a zone); also with "old"
--
-- Close the quest log between two clicks, and take the second or third of each: the first one after a login loads
-- pictures. The times are the client's own (debugprofilestop, C_AddOnProfiler). While it measures it replaces functions
-- on Clean Quest Tracker's own table, and with "old" takes OpenQuest off Clean Quest Log's; never a game global, so it
-- can't taint Blizzard's code.

local Q = CleanQuestTracker
local T = Q and Q.Tracker

local CLICK, PLAY = 2, 10 -- seconds watched
local SLOW = 25 -- a frame this long (milliseconds) shows as a stutter
local TOP = 6 -- add-ons named

local function Say(message)
	print("|cff80c0ffCQT timing:|r " .. message)
end

------------------------------------------------------------------------------------------------------------------------
-- What each add-on used in the last frame, from the client's own profiler
------------------------------------------------------------------------------------------------------------------------
local profiler = C_AddOnProfiler
local LAST = Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.LastTime
local names = {}

local function CanProfile()
	return profiler and LAST and profiler.IsEnabled and profiler.IsEnabled()
end

local function ListAddOns()
	wipe(names)
	for index = 1, C_AddOns.GetNumAddOns() do
		if C_AddOns.IsAddOnLoaded(index) then
			names[#names + 1] = (C_AddOns.GetAddOnInfo(index))
		end
	end
end

-- "Questie 12.3, CleanQuestLog 9.1": the most first.
local function Most(spent)
	local list = {}
	for name, ms in pairs(spent) do
		if ms >= 0.05 then
			list[#list + 1] = { name = name, ms = ms }
		end
	end
	table.sort(list, function(a, b)
		return a.ms > b.ms
	end)
	local out = {}
	for index = 1, math.min(TOP, #list) do
		out[index] = ("%s %.1f"):format(list[index].name, list[index].ms)
	end
	return #out > 0 and table.concat(out, ", ") or "none"
end

------------------------------------------------------------------------------------------------------------------------
-- One measurement
------------------------------------------------------------------------------------------------------------------------
local watch = CreateFrame("Frame")
local undo = {} -- puts back what was replaced, last first
local run -- the measurement under way

local function Replace(name, make, owner)
	owner = owner or T
	local real = owner[name]
	owner[name] = make(real)
	undo[#undo + 1] = function()
		owner[name] = real
	end
end

-- Has a function count the time it takes; one inside another counts once.
local inside = false
local function Timed(real)
	return function(...)
		if inside then
			return real(...)
		end
		inside = true
		local from = debugprofilestop()
		local ok, first, second, third = pcall(real, ...)
		local took = debugprofilestop() - from
		inside = false
		run.listTime, run.listWorst = run.listTime + took, math.max(run.listWorst, took)
		if not ok then
			error(first, 0)
		end
		return first, second, third
	end
end

local function PutBack()
	for index = #undo, 1, -1 do
		undo[index]()
	end
	wipe(undo)
	watch:SetScript("OnUpdate", nil)
end

local function Report()
	local usual = run.before > 0 and (" (usually %.0f)"):format(run.beforeTime / run.before * 1000) or ""
	Say(("%s, %s: longest frame |cffffffff%.0f ms|r%s, %d of %d frames over %d ms."):format(run.what,
		run.old and "the old way" or "as it is now", run.worst, usual, run.slow, run.frames, SLOW))
	if run.click then
		Say(("The click itself, until the quest log was up: |cffffffff%.1f ms|r."):format(run.click))
	end
	Say(("The tracker's list: %d redraws and %d looks besides, |cffffffff%.1f ms|r in all, %.1f ms at most in one go."):format(
		run.redraws, run.looks - run.redraws, run.listTime, run.listWorst))
	local _, readable, problem = T.SignatureChanged()
	if not readable then
		Say("|cffff4040A look can't read the quest log, so everything is drawn each time:|r " .. tostring(problem))
	end
	if run.spent then
		Say(("Milliseconds by add-on, the whole time: %s."):format(Most(run.spent)))
		Say(("In the longest frame, %.1f ms of add-ons: %s. The rest of it is the game's own."):format(run.worstAddOns,
			Most(run.worstSpent)))
	else
		Say("This client's add-on profiler is off, so other add-ons can't be told apart.")
	end
end

local function EachFrame(elapsed)
	if not run.started then -- waiting for the click: what a frame usually takes
		run.before, run.beforeTime = run.before + 1, run.beforeTime + elapsed
		return
	elseif run.fresh then -- a frame's length is told in the next one, so this is still the one before
		run.fresh = false
		return
	end
	run.left = run.left - elapsed
	run.frames = run.frames + 1
	local ms = elapsed * 1000
	local longest = ms > run.worst
	if longest then
		run.worst = ms
	end
	if ms > SLOW then
		run.slow = run.slow + 1
	end
	if run.spent then
		local total = 0
		for _, name in ipairs(names) do
			local used = profiler.GetAddOnMetric(name, LAST) or 0
			total = total + used
			run.spent[name] = (run.spent[name] or 0) + used
			if longest then
				run.worstSpent[name] = used
			end
		end
		if longest then
			run.worstAddOns = total
		end
	end
	if run.left <= 0 then
		PutBack()
		Report()
		run = nil
	end
end

local function Begin(seconds)
	run.started, run.fresh, run.left = true, true, seconds
	if CanProfile() then
		ListAddOns()
		run.spent, run.worstSpent, run.worstAddOns = {}, {}, 0
	end
	Replace("SignatureChanged", function(real) -- a look, by an event or the once-a-second check
		return Timed(function()
			run.looks = run.looks + 1
			return real()
		end)
	end)
	Replace("Update", Timed)
	Replace("TakeSignature", function(real) -- the end of a redraw
		return function(read)
			run.redraws = run.redraws + 1
			return real(read)
		end
	end)
	if run.old then
		local function All()
			return function()
				T.MarkDirty()
			end
		end
		Replace("CheckQuests", All)
		Replace("MarkChanged", All)
		if type(CleanQuestLog) == "table" then
			Replace("OpenQuest", function() end, CleanQuestLog)
		end
	end
end

local function Click(open, questID)
	local from = debugprofilestop()
	local ok, err = pcall(open, questID)
	run.click = debugprofilestop() - from
	if not ok then
		Say("|cffff4040the click ran into an error:|r " .. tostring(err))
	end
end

local function Measure(what, old)
	if run then
		PutBack()
		run = nil
		Say("stopped.")
		return
	end
	if not (T and T.module and T.CheckQuests and Q.ready and Q.Active()) then
		Say("Clean Quest Tracker isn't running on this character (paused, or an older version).")
		return
	end
	if what == "click" and old and InCombatLockdown() then
		Say("leave combat first: the old way opens the game's map, which it blocks in a fight.")
		return
	end
	run = { what = what == "click" and "A click on a quest" or "Playing", old = old, before = 0, beforeTime = 0, frames = 0,
		worst = 0, slow = 0, looks = 0, redraws = 0, listTime = 0, listWorst = 0 }
	watch:SetScript("OnUpdate", function(_, elapsed)
		local ok, err = pcall(EachFrame, elapsed)
		if not ok then
			PutBack()
			run = nil
			Say("|cffff4040stopped by an error:|r " .. tostring(err))
		end
	end)
	if what == "click" then
		Replace("ShowOnMap", function(real)
			return function(questID)
				if not run.started then
					Begin(CLICK)
					Click(real, questID)
				else
					real(questID)
				end
			end
		end)
		Say("now click a quest in the tracker. (The same command again stops it.)")
	else
		Begin(PLAY)
		Say(("watching the next %d seconds: play on."):format(PLAY))
	end
end

local selfTest = SlashCmdList.CQTTEST
SlashCmdList.CQTTEST = function(message, ...)
	local what, how = (message or ""):lower():match("^%s*(%a*)%s*(%a*)")
	if what == "click" or what == "play" then
		Measure(what, how == "old")
	else
		selfTest(message, ...)
	end
end
