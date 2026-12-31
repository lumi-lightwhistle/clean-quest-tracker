-- The effects: which is on (Core/Effects.lua), what draws them (UI/FrameEffects.lua) and what plays on a quest you focus
-- (UI/FrameFocus.lua). How they look is for the eye; here: they run at any moment, use their pictures again, and leave nothing behind.
local check = TEST.check
local Q, T = TEST.Q, TEST.T
local F, db = Q.Frame, Q.db
local savedThemes, savedTheme, savedSpeed = db.themes, Q.ThemeKey(), db.animSpeed
db.themes = {}

------------------------------------------------------------------------------------------------------------------------
-- Which one is on
------------------------------------------------------------------------------------------------------------------------
local function Own(list, theme) -- those a theme can choose from
	local own = {}
	for _, effect in ipairs(list) do
		own[#own + 1] = (not effect.theme or effect.theme == theme) and effect or nil
	end
	return own
end
local function Names(list, theme)
	local names = {}
	for _, effect in ipairs(Own(list, theme)) do
		names[#names + 1] = effect.key
	end
	return table.concat(names, " ")
end
local has = {} -- how many of each list a module has: those that can be chosen, and those that are on once they are saved
for index, theme in ipairs({ "original", "framed", "adventurer" }) do
	Q.SetTheme(theme)
	Q.Set("showQuestMap", true) -- some need that
	local counts, start = { 0, 0, 0, 0 }, Q.Effect() == nil and Q.FocusEffect() == nil and "none " or "some "
	for side, list in ipairs({ Q.EFFECTS, Q.FOCUS_EFFECTS }) do
		for _, effect in ipairs(list) do
			Q.Set(side == 1 and "effect" or "focusEffect", effect.key)
			local on = side == 2 and Q.FocusEffect() or side == 1 and Q.Effect()
			counts[side] = counts[side] + (Q.HasEffect(list, effect) and 1 or 0)
			counts[side + 2] = counts[side + 2] + (on == effect and 1 or 0)
		end
		Q.Set(side == 1 and "effect" or "focusEffect", nil)
	end
	has[index] = start .. table.concat(counts, " ")
end
has = table.concat(has, ", ")
db.showQuestMap = nil
check("E1 Original has every effect on a quest and none behind the list, Framed has them all, a theme only its own; the first two start with none",
	has == "none 0 16 0 16, none 15 16 15 16, some 4 7 4 7", has)
db.themes = {}
do
	Q.SetTheme("framed")
	Q.Set("effect", "kite")
	local on = F.EffectOn()
	Q.SetAll({ backdrop = false })
	local bordered = F.EffectOn()
	Q.SetAll({ border = false })
	check("E1d Framed has it on its background or in its border, and not on a bare list", on == bordered and on.key == "kite" and F.EffectOn() == nil
		and Q.Effect() == on)
	db.themes = {}
end
do
	Q.SetTheme("adventurer")
	local said = {}
	for _, key in ipairs({ "spyglass", "undiscovered", "compass", "gryphon" }) do
		Q.Set("effect", key)
		for _, shown in ipairs({ false, true }) do
			Q.Set("showQuestMap", shown)
			said[#said + 1] = F.EffectOn() and "on" or "waits"
		end
	end
	Q.SetTheme("framed")
	Q.SetAll({ effect = "spyglass", showQuestMap = true, backdrop = true, background = "charcoal" })
	check("E1f Spyglass and Undiscovered wait while the zone's map behind the quests is off", table.concat(said, " ")
		== "waits on waits on on on on on" and F.EffectOn().key == "spyglass" and Q.Get("effect") == "spyglass", table.concat(said, " "))
	db.themes = {}
end
check("E1b each theme has its own, and two on a focused quest are for all",
	Names(Q.EFFECTS, "adventurer") == "compass gryphon spyglass undiscovered"
	and Names(Q.EFFECTS, "thunder") == "windmill kite kodo grass pipe thunder"
	and Names(Q.FOCUS_EFFECTS, "adventurer") == "coin ink written pin ping level seal"
	and Names(Q.EFFECTS, "darnassus") == "wisp pond butterflies boughs nightsaber"
	and Names(Q.FOCUS_EFFECTS, "thunder") == "wolf lightning feather sun ping level"
	and Names(Q.FOCUS_EFFECTS, "darnassus") == "wispfall star lily stag portal ping level",
	table.concat({ Names(Q.EFFECTS, "adventurer"), Names(Q.EFFECTS, "thunder"), Names(Q.FOCUS_EFFECTS, "adventurer"), Names(Q.FOCUS_EFFECTS, "thunder") }, "; "))
local starts = {}
for index, on in ipairs({ "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(on)
	starts[index] = Q.Effect().key .. " " .. Q.FocusEffect().key
end
starts = table.concat(starts, ", ")
check("E1c what a theme starts with", starts == "compass coin, thunder lightning, pond wispfall", starts)
Q.SetTheme("thunder")
Q.Set("effect", "grass")
local _, behind = Q.Effect()
Q.Set("effectPlace", "front")
local _, front, over = Q.Effect()
Q.Set("effect", "windmill")
local _, _, under = Q.Effect()
Q.SetTheme("adventurer")
check("E2 in front of the words it is as strong as behind them, and only those made for it go there", behind == 1 and front == 1 and over == true
	and under == false, behind .. " " .. front)
Q.Set("effect", "windmill")
Q.Set("focusEffect", "wolf")
check("E2b another theme's effect is none", Q.Effect() == nil and Q.FocusEffect() == nil)
db.themes = {}

------------------------------------------------------------------------------------------------------------------------
-- The drawing: a list of 313 by 370 units, on frames that know where they are and pictures that remember what they were told
------------------------------------------------------------------------------------------------------------------------
local WIDE, TALL, LEFT, TOP = 313, 370, 100, 500
local savedCreate = CreateFrame
local pictures, odd = {}, {}
local function Number(x)
	return type(x) == "number" and x == x and math.abs(x) < 1e5
end
local function Picture(frame)
	local picture = savedCreate("Texture")
	picture._shown = true
	function picture:SetVertexOffset(corner, x, y)
		odd[#odd + 1] = not (corner >= 1 and corner <= 4 and Number(x) and Number(y)) and tostring(x) .. " " .. tostring(y) or nil
	end
	function picture:SetAlpha(alpha)
		self.alpha = alpha
		odd[#odd + 1] = not (Number(alpha) and alpha >= 0 and alpha <= 1) and "alpha " .. tostring(alpha) or nil
	end
	function picture:SetVertexColor(_, _, _, alpha) self.paint = alpha end
	picture.frame = frame
	pictures[#pictures + 1] = picture
	return picture
end
local function Place(frame, top, foot)
	function frame:GetSize() return WIDE, top - foot end
	function frame:GetWidth() return WIDE end
	function frame:GetHeight() return top - foot end
	function frame:GetLeft() return LEFT end
	function frame:GetTop() return top end
	function frame:GetBottom() return foot end
	function frame:GetEffectiveScale() return 1 end
	function frame:GetFrameLevel() return 1 end
	function frame:GetAlpha() return 1 end
	function frame:CreateTexture() return Picture(self) end
	return frame
end
function CreateFrame(kind, _, parent)
	local frame = Place(savedCreate(kind), TOP, TOP - TALL)
	frame.on = parent
	return frame
end
-- How many pictures show, on frames that do.
local function Seen()
	local count = 0
	for _, picture in ipairs(pictures) do
		local frame = picture._shown and picture.frame
		while frame and frame._shown do
			frame = rawget(frame, "on")
			count = count + (frame and 0 or 1)
		end
	end
	return count
end

local art
local wanting, extra = {}, {}
for _, effect in ipairs(Q.EFFECTS) do
	wanting[#wanting + 1] = not F.EFFECTS[effect.key] and effect.key or nil
	art = effect
end
for _, effect in ipairs(Q.FOCUS_EFFECTS) do
	wanting[#wanting + 1] = not F.FOCUS_EFFECTS[effect.key] and effect.key or nil
end
for list, drawn in pairs({ [Q.EFFECTS] = F.EFFECTS, [Q.FOCUS_EFFECTS] = F.FOCUS_EFFECTS }) do
	local listed = {}
	for _, effect in ipairs(list) do
		listed[effect.key] = true
	end
	for key in pairs(drawn) do
		extra[#extra + 1] = not listed[key] and key or nil
	end
end
check("E3 every effect on the lists can be drawn, and no other", art and #wanting == 0 and #extra == 0, table.concat(wanting, " ") .. "; " .. table.concat(extra, " "))

-- Eastern Plaguelands, whose map is all one picture here.
local savedMap = C_Map
C_Map = setmetatable({
	GetMapArtLayers = function()
		return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } }
	end,
	GetMapArtLayerTextures = function()
		return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }
	end,
}, { __index = savedMap })
local HERE = "zone:139"
local bed = CreateFrame("Frame")
bed.zone, bed.heading, bed.drew = { name = HERE, here = true }, 24, HERE
local mapless
local list = { beds = { bed }, HideMap = function(_, hidden) mapless = hidden end }
local report = {}
for _, effect in ipairs(Q.EFFECTS) do
	pictures = {}
	Q.SetTheme(effect.theme)
	local stage = F.NewStage(CreateFrame("Frame"), CreateFrame("Frame"), 12)
	stage:Set(effect, 1, false, false, 8)
	if stage:NeedsBed() then
		stage:TieTo((stage:Ground(list)))
		if (mapless == bed) ~= (effect.key == "undiscovered") then
			report[#report + 1] = effect.key .. " has the zone's map wrong"
		end
	end
	stage:Show(stage.kind.still)
	if Seen() == 0 then
		report[#report + 1] = effect.key .. " shows nothing"
	end
	-- Two minutes of it, twice: the second time it needs no picture that it hasn't got.
	local made
	for _ = 1, 2 do
		made = #pictures
		stage.time = 0
		for _ = 1, 600 do
			stage:Step(0.2, 1)
		end
	end
	if #pictures ~= made or made > 150 then
		report[#report + 1] = ("%s: %d pictures, then %d"):format(effect.key, made, #pictures)
	end
	for _, picture in ipairs(pictures) do
		if #(rawget(picture, "_masks") or {}) > 3 then
			report[#report + 1] = effect.key .. " has more masks on a picture than the game takes"
			break
		end
	end
	stage:Set(nil)
	if Seen() > 0 then
		report[#report + 1] = effect.key .. " leaves " .. Seen() .. " behind"
	end
end
check("E4 every effect on the list draws at any moment, uses its pictures again, and is gone when it is turned off", #report == 0 and #odd == 0,
	table.concat(report, "; ") .. " " .. table.concat(odd, " ", 1, math.min(#odd, 5)))

-- From one frame of a film to the next it stays as solid as in either: it flickers when what is behind it comes through halfway.
local film = { file = "FxKodo", across = 7, count = 30, w = 0.14, h = 0.09, top = 0 }
local least, most = 1, 0
for _, light in ipairs({ false, true }) do
	for step = 0, 20 do
		pictures = {}
		local canvas = F.NewCanvas(CreateFrame("Frame"))
		canvas:Begin(0.9)
		canvas:Film(1, film, 3 + step / 20, 50, 50, 100, 80, nil, { 1, 1, 1 }, 0.8, light)
		canvas:End()
		local all = 0
		for _, picture in ipairs(pictures) do
			all = light and all + picture.paint or all + picture.paint * (1 - all)
		end
		least, most = math.min(least, all), math.max(most, all)
	end
end
check("E4b a film is as solid between two of its frames as in one", least > 0.71 and most < 0.73, least .. " " .. most)

-- One effect after the other on the same list, as in the settings: nothing of the last one shows with the next.
Q.SetTheme("adventurer")
pictures, report = {}, {}
local shared, alone = F.NewStage(CreateFrame("Frame"), CreateFrame("Frame"), 12), {}
local function Shown(stage, effect)
	stage:Set(effect, 1, false, false, 8)
	if stage:NeedsBed() then
		stage:TieTo((stage:Ground(list)))
	end
	stage:Show(stage.kind.still)
	return Seen()
end
for _, effect in ipairs(Own(Q.EFFECTS, "adventurer")) do
	pictures = {}
	alone[effect.key] = Shown(F.NewStage(CreateFrame("Frame"), CreateFrame("Frame"), 12), effect)
end
pictures = {}
for _ = 1, 2 do
	for _, effect in ipairs(Own(Q.EFFECTS, "adventurer")) do
		local seen = Shown(shared, effect)
		if seen ~= alone[effect.key] then
			report[#report + 1] = ("%s: %d, alone %d"):format(effect.key, seen, alone[effect.key])
		end
	end
end
check("E4c an effect that follows another shows only its own", #report == 0, table.concat(report, "; "))

-- Any one after any other, inside a border, with nothing round the list and with square corners. A texture that is used again keeps the
-- masks it has, and takes three (tests/wow.lua): too many stop what was being drawn, and the settings page with it.
pictures, report = {}, {}
local looks = { { false, 8 }, { true, 0 }, { false, 0 } }
for _, look in ipairs(looks) do
	for _, before in ipairs(Q.EFFECTS) do
		for _, effect in ipairs(Q.EFFECTS) do
			for _, one in ipairs({ before, effect }) do
				local fine, why = pcall(function()
					shared:Set(one, 1, one.front, look[1], look[2])
					if shared:NeedsBed() then
						shared:TieTo((shared:Ground(list)))
					end
					shared:Show(F.EFFECTS[one.key].still)
				end)
				if not fine then
					report[#report + 1] = ("%s after %s: %s"):format(one.key, before.key, why)
				end
			end
		end
	end
end
check("E4d any effect can follow any other", #report == 0, #report .. " " .. (report[1] or ""))

-- The tracker's own runs whatever Animation speed is. Only a fight stops it.
do
	local host, field = CreateFrame("Frame"), CreateFrame("Frame")
	db.animSpeed = "off"
	Q.SetTheme("thunder")
	Q.Set("effect", "kite")
	F.SetEffect(host, field, false, 8)
	local stage, clock = F.EffectStage()
	local function Run(count)
		local from = stage.time
		for _ = 1, count do
			if clock:IsShown() then
				clock:GetScript("OnUpdate")(clock, 0.1)
			end
		end
		return stage.time > from
	end
	local runs = clock:IsShown() and Run(10)
	WOW.Fire("PLAYER_REGEN_DISABLED")
	Run(10)
	local rests = not clock:IsShown() and not Run(10)
	WOW.Fire("PLAYER_REGEN_ENABLED")
	check("E4e the tracker's own plays with animations off too, rests in a fight and comes back after it", runs and rests and clock:IsShown() and Run(10),
		tostring(runs) .. " " .. tostring(rests))
	Q.Set("effect", "none")
	F.SetEffect(host, field, false, 8)
	check("E4f and with None nothing runs", not clock:IsShown())
	db.animSpeed = savedSpeed
end

------------------------------------------------------------------------------------------------------------------------
-- On a quest you focus, on the tracker itself: rows with a title, a goal and an icon
------------------------------------------------------------------------------------------------------------------------
local savedPoi, savedBorrow, savedCombat = T.DrawPoi, T.BorrowPoi, InCombatLockdown
local fighting = false
T.DrawPoi = function() end
T.BorrowPoi = function(button, borrowed) button.borrowed = borrowed end
function InCombatLockdown() return fighting end
local function Row(id, top)
	local block = Place(savedCreate("Frame"), top, top - 60)
	local function Text(words, y)
		local text = Place(savedCreate("FontString"), y, y - 14)
		text.points = { "TOPLEFT", block, "TOPLEFT", 28, 0 }
		function text:GetText() return words end
		function text:GetStringWidth() return 120 end
		function text:GetNumPoints() return 1 end
		function text:GetNumLines() return 1 end
		function text:GetPoint() return unpack(self.points) end
		function text:SetPoint(...) self.points, self.moved = { ... }, true end
		function text:SetAlphaGradient(from, length) self.gradient = from .. " " .. length end
		return text
	end
	block.id, block.HeaderText = id, Text("[57] Skeletal Fragments", top)
	local goal = savedCreate("Frame")
	goal.Text = Text("9/15 Skeletal Fragments", top - 18)
	block.usedLines = { [1] = goal }
	block.poiButton = Place(savedCreate("Button"), top, top - 15)
	function block.poiButton:GetCenter() return LEFT + 15, top - 7 end
	function block.poiButton:GetWidth() return 15 end
	return block
end
local host, field = CreateFrame("Frame"), CreateFrame("Frame")
local rows = { [1] = Row(1, TOP - 40), [2] = Row(2, TOP - 110) }
local function Focus(id)
	F.NoteFocus(host, field, list, id, rows[id], false, 8)
	local focus = F.FocusPlayer()
	return focus ~= nil and focus:Playing()
end
db.animSpeed = "smooth"
Q.SetTheme("adventurer")
F.ForgetFocus()
WOW.now = WOW.now + 100
local first = Focus(1)
local soon = Focus(2) -- a module was just put on: the first click counts already
WOW.Fire("PLAYER_ENTERING_WORLD")
WOW.now = WOW.now + 1
local early = Focus(1) -- the game gives back what was focused before the loading screen
Focus(2)
WOW.now = WOW.now + 10
local same, plays = Focus(2), Focus(1)
local focus, clock = F.FocusPlayer()
check("E5 it plays on a quest that has just been focused, not on the one that was as you came or that comes back after a loading screen", not first and soon and not early and not same and plays
	and focus.target.row == rows[1])
fighting = true
local combat = Focus(2)
fighting = false
db.animSpeed = "off"
local off = Focus(1)
local from = focus.time
clock:GetScript("OnUpdate")(clock, 0.1)
check("E5b not in combat, but with animations off as ever", not combat and off and clock:IsShown() and focus.time > from, tostring(focus.time))
db.animSpeed = "smooth"
Focus(2)
WOW.Fire("PLAYER_REGEN_DISABLED")
check("E5c and combat ends it", not focus:Playing() and not clock:IsShown())

report, pictures = {}, {}
for _, effect in ipairs(Q.FOCUS_EFFECTS) do
	Q.SetTheme(effect.theme or "thunder")
	Q.Set("showQuestMap", true)
	Q.Set("focusEffect", effect.key)
	F.ForgetFocus()
	Focus(1)
	WOW.now = WOW.now + 10
	if not Focus(2) then
		report[#report + 1] = effect.key .. " doesn't play"
	end
	local row, steps, most = rows[2], 0, 0
	local kind = F.FOCUS_EFFECTS[effect.key]
	local borrowed = row.poiButton.borrowed
	while focus:Playing() and steps < 1000 do
		clock:GetScript("OnUpdate")(clock, 1 / 60)
		steps, most = steps + 1, math.max(most, Seen())
	end
	local title = row.HeaderText
	if title.moved then
		report[#report + 1] = effect.key .. " moves the words"
	end
	local length = type(kind.length) == "function" and kind.length(focus.at) or kind.length
	if most == 0 or math.abs(steps / 60 - length) > 0.05 then
		report[#report + 1] = ("%s: %d pictures, %.2f seconds"):format(effect.key, most, steps / 60)
	end
	if (borrowed or false) ~= (kind.icon or false) or row.poiButton.borrowed or title.points[5] ~= 0 or (title.gradient or "1024 30") ~= "1024 30"
		or (row.usedLines[1].Text.gradient or "1024 30") ~= "1024 30" or Seen() > 0 or clock:IsShown() then
		report[#report + 1] = effect.key .. " leaves something behind"
	end
end
check("E6 each plays to its end without moving the words, and then the icon and the words are as they were", #report == 0 and #odd == 0,
	table.concat(report, "; ") .. " " .. table.concat(odd, " ", 1, math.min(#odd, 5)))

-- The buttons at the right of a row (its item, or another add-on's) keep their place: what lands by the words lands before them.
local button, hidden = Place(savedCreate("Button"), TOP - 110, TOP - 130), Place(savedCreate("Button"), TOP - 110, TOP - 130)
function button:GetLeft() return LEFT + 230 end
function hidden:GetLeft() return LEFT + 170 end
hidden:Hide()
local function Reach(key, file)
	Q.Set("focusEffect", key)
	F.ForgetFocus()
	Focus(1)
	WOW.now = WOW.now + 10
	Focus(2)
	focus:Show(1.5)
	local reach = 0
	for _, canvas in ipairs({ focus.under, focus.over }) do
		for _, pool in pairs(canvas.files[file] or {}) do
			for index = 1, pool.shown do
				reach = math.max(reach, pool[index].at[3])
			end
		end
	end
	return reach
end
Q.SetTheme("adventurer")
Q.Set("showQuestMap", true)
local pinBefore = Reach("pin", "FxPin")
rows[2].GetChildren = function() return rows[2].poiButton, hidden, button end
local pin, seal = Reach("pin", "FxPin"), Reach("seal", "Quest-Alliance-WaxSeal")
rows[2].GetChildren = nil
check("E6c what lands by the words lands before the buttons on the row", pinBefore > 230 and pin > 120 and pin <= 230 and seal > 120 and seal <= 230,
	("%.0f %.0f %.0f"):format(pinBefore, pin, seal))
-- The animals: how tall the largest piece of one is through all of its run, on a quest so tall, and how long it runs.
do
	local before = rows[2]
	local function Run(key, file, tall)
		rows[2] = Place(before, TOP - 110, TOP - 110 - tall)
		Reach(key, file) -- starts it
		local kind, most = F.FOCUS_EFFECTS[key], 0
		local length = kind.length(focus.at)
		for step = 0, 40 do
			focus:Show(length * step / 40)
			for _, pool in pairs(focus.under.files[file] or {}) do
				for index = 1, pool.shown do
					most = math.max(most, pool[index].at[6] - pool[index].at[2])
				end
			end
		end
		return most, length
	end
	Q.SetTheme("original") -- it has both
	local wrong = {}
	for key, one in pairs({ wolf = { "FxWolf", 46, 40 }, stag = { "FxStag", 106 * 142 / 170, 77 } }) do -- its picture, how tall that is, and the animal in it
		local last, slower
		for _, tall in ipairs({ 14, 31, 47, 120 }) do
			local drawn, length = Run(key, one[1], tall)
			local animal = drawn * one[3] / one[2]
			if math.abs(animal - math.min(one[3], math.max(26, tall))) > 0.6 then
				wrong[#wrong + 1] = ("%s on %d: %.1f"):format(key, tall, animal)
			end
			slower = last and length > last + 0.001 or slower
			last = length
		end
		wrong[#wrong + 1] = slower and key .. " takes longer when it is larger" or nil
	end
	rows[2] = Place(before, TOP - 110, TOP - 170)
	Q.SetTheme("adventurer")
	Q.Set("focusEffect", "seal")
	check("E6d the wolf and the stag are as tall as their quest, never larger than drawn and never too small to see", #wrong == 0, table.concat(wrong, ", "))
end
-- Each list has a player of its own: Original's hangs on another frame (UI/FrameLineMap.lua).
do
	local mine, other = focus, CreateFrame("Frame")
	other.GetLeft, other.GetTop, other.GetSize = field.GetLeft, field.GetTop, field.GetSize
	local function On(where, id)
		F.NoteFocus(host, where, nil, id, rows[id], true, 0)
		return F.FocusPlayer()
	end
	F.ForgetFocus()
	Focus(1)
	WOW.now = WOW.now + 10
	Focus(2)
	local before = mine:Playing()
	local second = On(other, 1)
	local gone, plays = not mine:Playing(), second:Playing()
	local again = On(field, 2)
	check("E7 a list has a player of its own, and only the last one plays", before and second ~= mine and gone and plays and again == mine
		and not second:Playing() and mine:Playing())
	F.ForgetFocus()
end
Q.Set("focusEffect", "none")
check("E6b with None nothing plays", not Focus(1))

F.ForgetFocus()
CreateFrame, C_Map, T.DrawPoi, T.BorrowPoi, InCombatLockdown = savedCreate, savedMap, savedPoi, savedBorrow, savedCombat
db.themes, db.animSpeed = savedThemes, savedSpeed
Q.SetTheme(savedTheme)
