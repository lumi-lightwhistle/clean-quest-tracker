-- Where the tracker starts, and how large: where Blizzard's own tracker is, as wide, and 0.7 of its height. A new player gets it, and Reset all settings goes
-- back to it. Whoever has the add-on already keeps what is saved. Blizzard's tracker is only read, never written to.
local _, Q = ...
local F = Q.Frame

local KEYS = { "point", "x", "y", "width", "maxHeight" }
local ICONS = 30 -- its quest icons hang this far out of its left side; the box round it in Edit Mode has them in it too
local HEIGHT = 800 -- how tall it is once moved, unless Edit Mode says otherwise
local SHARE = 0.7 -- how much of that the list takes at most: the game's is the room set aside for it, seldom filled, and all of it looks too tall
local LEAST, MOST = 120, 1200 -- what Maximum height goes to

local function Round(number)
	return math.floor(number + 0.5)
end

-- Its place in the player's Edit Mode layout, in UIParent's units: nil until that layout has come from the server. It is hidden by then, and
-- the game places only what is shown, so where it was never moved its place is read from what it hangs in: the stack down the right
-- side, below the minimap and beside the action bars there. What comes and goes over it in the stack (the durability figure) isn't counted.
local function Read()
	local frame = ObjectiveTrackerFrame
	if not (frame and frame.systemInfo) then
		return nil
	end
	local across, up = UIParent:GetWidth(), UIParent:GetHeight()
	local right, top, height
	local ratio = 1
	if frame:IsInDefaultPosition() then
		local stack, gap = frame.layoutParent, frame.topPadding or 0
		local point, _, corner, x, y = stack:GetPoint(1)
		if point ~= "TOPRIGHT" or corner ~= "TOPRIGHT" then
			return nil
		end
		right, top, height = across + x, up + y - gap, stack:GetHeight() - gap
	else
		ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
		right, top, height = frame:GetRight() * ratio, frame:GetTop() * ratio, (frame.editModeHeight or HEIGHT) * ratio
	end
	local width = (frame:GetWidth() + ICONS) * ratio
	local onRight = right - width / 2 > across / 2
	return {
		point = onRight and "TOPRIGHT" or "TOPLEFT",
		x = Round(onRight and right - across or math.max(0, right - width)),
		y = Round(top - up),
		width = Round(width),
		maxHeight = Round(math.max(LEAST, math.min(MOST, height * SHARE))),
	}
end

-- Makes that what the settings start from. `new` moves the tracker there too, unless the player has already moved or resized it.
local function Use(new)
	local ok, place = pcall(Read)
	if not ok or not place then
		return
	end
	local db, same = Q.db, true
	for _, key in ipairs(KEYS) do
		new = new and db[key] == Q.defaults[key]
		same = same and place[key] == Q.defaults[key]
	end
	if same then
		return
	end
	for _, key in ipairs(KEYS) do
		Q.defaults[key] = place[key]
		if new then
			db[key] = place[key]
		end
	end
	if new then
		Q.Apply()
	end
end

function F.ReadStart(new)
	Q.InSaved(Use, new)
end
