-- Clean Quest Tracker: Spoken's play button on each quest, when the Spoken add-on is installed.

local _, Q = ...
local T = Q.Tracker

------------------------------------------------------------------------------------------------------------------------
-- Spoken's play button (optional). Spoken attaches it to Blizzard's tracker only, so the same button is drawn here.
------------------------------------------------------------------------------------------------------------------------
local function SpokenUI()
	local env = rawget(_G, "VoiceOver")
	local ui = type(env) == "table" and rawget(env, "QuestOverlayUI")
	local spoken = rawget(_G, "Spoken")
	if
		type(ui) == "table"
		and type(spoken) == "table"
		and type(spoken.DressBoxButton) == "function"
		and type(ui.ShowsTrackerButton) == "function"
		and type(ui.BindPlayButton) == "function"
		and type(ui.SetPlayButtonState) == "function"
	then
		return ui, spoken
	end
end

-- Spoken looks through its voice packs each time it is asked, and the list asks about every quest on every quest event.
-- So its answers are kept, and one of them, a different one each time, is asked for again whenever the list is read
-- (TrackerWatch.lua). A new answer (a pack loaded later, or its setting changed) has them all asked for again.
local answers, last = {}, nil

local function Ask(ui, questID)
	local ok, shows = pcall(ui.ShowsTrackerButton, ui, questID)
	return ok and shows and true or false
end

function T.SpokenShows(questID)
	local ui = SpokenUI()
	if not ui then
		return false
	end
	if answers[questID] == nil then
		answers[questID] = Ask(ui, questID)
	end
	return answers[questID]
end

-- A quest that has left the list.
function T.ForgetSpoken(questID)
	answers[questID] = nil
	if last == questID then
		last = nil
	end
end

function T.RecheckSpoken()
	local ui = SpokenUI()
	last = ui and next(answers, last)
	if last and Ask(ui, last) ~= answers[last] then
		wipe(answers)
		last = nil
	end
end

function T.DressSpoken(block, offsetX)
	local ui, spoken = SpokenUI()
	if not ui or block.qcSpoken == false then
		return
	end
	local button = block.qcSpoken
	if not button then
		button = CreateFrame("Button", nil, block)
		button:SetSize(T.SPOKEN_SIZE, T.SPOKEN_SIZE)
		button:SetHitRectInsets(1, 1, 1, 1)
		local ok = pcall(spoken.DressBoxButton, spoken, button)
		if ok and button.SetBox then
			ok = pcall(button.SetBox, button, "QuestLog-icon-ticksquare", T.SPOKEN_SIZE, T.SPOKEN_SIZE)
		end
		if not ok then
			button:Hide()
			block.qcSpoken = false
			return
		end
		button.setPlayState = ui.FollowQueue
		local back = button:CreateTexture(nil, "BACKGROUND", nil, -1)
		back:SetPoint("TOPLEFT", 1, -1)
		back:SetPoint("BOTTOMRIGHT", -1, 1)
		back:SetColorTexture(0, 0, 0, 0.6)
		block.qcSpoken = button
		T.WatchPart(button)
	end
	button:SetFrameLevel(block:GetFrameLevel() + 3)
	button.qcRight = nil
	T.PlaceTag(button, block, offsetX) -- its look is Spoken's own: only its place is ours
	if button.qcQuestID ~= block.id then
		button.soundData = nil
		button.qcQuestID = block.id
	end
	local title = C_QuestLog.GetTitleForQuestID(block.id) or ""
	if pcall(ui.BindPlayButton, ui, button, block.id, title, "Clean Quest Tracker's tracker") then
		button:Show()
		pcall(ui.SetPlayButtonState, ui, button)
	else
		button:Hide()
	end
end
