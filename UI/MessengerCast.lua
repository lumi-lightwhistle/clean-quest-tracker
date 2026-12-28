-- Clean Quest Tracker: the creatures that can bring news to the tracker (Messenger.lua), and the stage they move on: a scene of the game's own models,
-- see-through, over the tracker and the air round it. No pictures or films of ours.
--
-- V.CAST has a creature by its name; V.NEWS (Messenger.lua) says which one comes. Another one is an entry here. Which ones are
-- drawn already, with their words and numbers in the game, and what each needs of the stage: docs/decisions/messenger.md.
--
-- Places are the screen's units from where it stands, up and to the right, for a tracker at the right of the screen: at the left all of it is the other way
-- round. Turns are degrees: 0 looks to the right, 90 at the player, 180 to the left.

local _, Q = ...
local V = {}
Q.Messenger = V

local rad, sin, cos, sqrt, min, max = math.rad, math.sin, math.cos, math.sqrt, math.min, math.max

------------------------------------------------------------------------------------------------------------------------
-- How things move
------------------------------------------------------------------------------------------------------------------------
-- How far `now` is from one moment to another, 0 to 1; and that with a soft start and end.
local function Ramp(now, from, to)
	return max(0, min(1, (now - from) / (to - from)))
end
V.Ramp = Ramp

local function Soft(now, from, to)
	local x = Ramp(now, from, to)
	return x * x * x * (x * (6 * x - 15) + 10)
end

local function Mix(from, to, share)
	return from + (to - from) * share
end

-- A way through all of the points without a corner (a centripetal Catmull-Rom), as a function of how far along it is, 0 to 1. Even steps of that are
-- even steps on the way.
local STEPS = 40 -- straight pieces from one point to the next: too short to be seen
function V.Way(points)
	local list, count = {}, #points
	for index, point in ipairs(points) do
		list[index] = point
	end
	list[0] = { 2 * points[1][1] - points[2][1], 2 * points[1][2] - points[2][2] }
	list[count + 1] = { 2 * points[count][1] - points[count - 1][1], 2 * points[count][2] - points[count - 1][2] }
	local xs, ys, far = { points[1][1] }, { points[1][2] }, { 0 }
	for index = 1, count - 1 do
		local t = { [0] = 0 }
		for k = 1, 3 do
			local a, b = list[index + k - 2], list[index + k - 1]
			t[k] = t[k - 1] + sqrt(max(1e-3, sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)))
		end
		local function At(u, axis)
			local function Between(a, b, from, to)
				return ((to - u) * a + (u - from) * b) / (to - from)
			end
			local p0, p1, p2, p3 = list[index - 1][axis], list[index][axis], list[index + 1][axis], list[index + 2][axis]
			local a1, a2, a3 = Between(p0, p1, t[0], t[1]), Between(p1, p2, t[1], t[2]), Between(p2, p3, t[2], t[3])
			return Between(Between(a1, a2, t[0], t[2]), Between(a2, a3, t[1], t[3]), t[1], t[2])
		end
		for step = 1, STEPS do
			local u, n = Mix(t[1], t[2], step / STEPS), #xs + 1
			xs[n], ys[n] = At(u, 1), At(u, 2)
			far[n] = far[n - 1] + sqrt((xs[n] - xs[n - 1]) ^ 2 + (ys[n] - ys[n - 1]) ^ 2)
		end
	end
	return function(share)
		local want, low, high = max(0, min(1, share)) * far[#far], 1, #far
		while high - low > 1 do
			local middle = math.floor((low + high) / 2)
			if far[middle] <= want then
				low = middle
			else
				high = middle
			end
		end
		local part = (want - far[low]) / (far[high] - far[low])
		return Mix(xs[low], xs[high], part), Mix(ys[low], ys[high], part)
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The stage
------------------------------------------------------------------------------------------------------------------------
-- The camera stands far off and sees little, so nothing looks larger at one side of the stage than at the other.
local FOV = 0.2
local PITCH = rad(8) -- it looks down on them a little
local LEFT, RIGHT, UP, DOWN = 680, 120, 230, 60 -- how far the stage goes from where they stand

local scene, actor
local size, middle = 1, { x = 0, y = 0 } -- a model's unit in the screen's units; the stage's middle, from where they stand
local flipped, cue = false, nil

-- As far off as makes one of the model's units `wanted` of the screen's. How large it turns out is asked of the game too, where it answers: what the
-- camera's angle spans is written nowhere.
local function Aim(wanted)
	local height = UP + DOWN
	local distance = height / (2 * math.tan(FOV / 2) * wanted)
	local function Stand()
		scene:SetCameraPosition(-distance * cos(PITCH), 0, distance * sin(PITCH))
		scene:SetCameraNearClip(distance / 2)
		scene:SetCameraFarClip(distance * 2)
	end
	scene:SetCameraFieldOfView(FOV)
	scene:SetCameraOrientationByYawPitchRoll(0, PITCH, 0)
	Stand()
	local x0 = scene:Project3DPointTo2D(0, 0, 0)
	local x1 = scene:Project3DPointTo2D(0, -1, 0)
	local found = Q.Readable(x0) and Q.Readable(x1) and (x1 - x0) / scene:GetEffectiveScale() or 0
	if found > wanted / 4 and found < wanted * 4 then
		distance = distance * found / wanted
		Stand()
	end
	size = wanted
end

-- Sets it up for a creature. Returns whether its model is on its way: V.Ready says when it is there. The game loads a model only while its scene is on
-- screen, so until then the stage is there, but nothing of it can be seen (V.Pose shows it).
function V.SetStage(creature)
	if not scene then
		local ok, made = pcall(CreateFrame, "ModelScene", nil, UIParent)
		if not (ok and made and made.CreateActor and made.SetCameraOrientationByYawPitchRoll) then
			return false
		end
		scene = made
		scene:SetFrameStrata("HIGH")
		scene:SetSize(LEFT + RIGHT, UP + DOWN)
		scene:EnableMouse(false)
		scene:Hide()
	end
	cue = nil
	return pcall(function()
		actor = actor or scene:CreateActor()
		assert(actor:SetModelByFileID(creature.model) ~= false)
		actor:SetUseCenterForOrigin(false, false, false)
		actor:SetAnimationBlendOperation(Enum.ModelBlendOperation.Anim) -- from one movement into the next
		actor:SetDesaturation(creature.gray or 0)
		actor:SetAlpha(0)
		local light, shade = creature.light or { 1, 1, 1 }, creature.shade or 0.5
		scene:SetLightVisible(true)
		scene:SetLightType(0) -- from one side, as the sun
		scene:SetLightDirection(0.45, -0.4, -0.8) -- from the player's upper left
		scene:SetLightAmbientColor(light[1] * shade, light[2] * shade, light[3] * shade)
		scene:SetLightDiffuseColor(light[1] * (1 - shade), light[2] * (1 - shade), light[3] * (1 - shade))
		scene:SetAlpha(0)
		scene:Show()
		Aim(creature.size)
	end)
end

function V.Ready()
	if not actor:IsLoaded() then
		return false
	end
	Aim(size) -- once more: the game may not have known as the stage had only just come
	return true
end

-- Where they stand, in the screen's units from its lower left corner; `left`: the tracker is at that side.
function V.PlaceStage(x, y, left)
	flipped = left
	middle.x, middle.y = (left and -1 or 1) * (RIGHT - LEFT) / 2, (UP - DOWN) / 2
	scene:ClearAllPoints()
	scene:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + middle.x, y + middle.y)
end

-- Puts the creature there for this picture: its place, its turn, how large it is (1 is where it stands: smaller is further off) and how much there is of it.
function V.Pose(x, y, turn, large, alpha)
	x, turn = flipped and -x or x, flipped and 180 - turn or turn
	local right, up = (x - middle.x) / size, (y - middle.y) / size
	actor:SetScale(large)
	actor:SetPosition(up * sin(PITCH) / large, -right / large, up * cos(PITCH) / large) -- the game takes it times the scale
	actor:SetYaw(-rad(turn + 90))
	actor:SetAlpha(alpha)
	scene:SetAlpha(1)
end

-- What it does: the last of `cues` ({ from when, animation, which of them, how fast, from where in it }) that has begun. The game goes on with it by itself.
function V.Act(cues, now)
	local latest
	for _, one in ipairs(cues) do
		latest = now >= one[1] and one or latest
	end
	if latest and latest ~= cue then
		cue = latest
		actor:SetAnimation(latest[2], latest[3] or 0, latest[4] or 1, latest[5] or 0)
	end
end

-- Only how much there is of it: the rest stays as it was.
function V.Dim(alpha)
	actor:SetAlpha(alpha)
end

function V.ClearStage(forGood)
	if scene then
		scene:Hide()
	end
	cue = nil
	if forGood and actor then
		actor:ClearModel()
	end
end

------------------------------------------------------------------------------------------------------------------------
-- The owl: comes gliding, turns to its words, lands and folds its wings; and flies off to the same side.
--   hello      its own first words, the same every time; bye: its last ones, if it has any
--   speaks     when its words come, in seconds from when it does; gone: how long it takes to leave
--   beside, over   from where it stands to the corner of its words
--   Come, Go   where it is and what it does then
------------------------------------------------------------------------------------------------------------------------
local FLY, LAND, REST, RISE = 135, 99, 100, 101 -- the numbers of its model's own movements

local owl = {
	hello = "Hoo there! I bring news.",
	model = 4225490, size = 37,
	gray = 0.88, -- the game has it in emerald only, and no light changes that: with nearly all of its colour out it is a snowy owl with a hint of teal
	speaks = 3.7, gone = 2.3, beside = 43, over = 13,
}
local comes = V.Way({ { -573, 45 }, { -365, 5 }, { -184, 22 }, { -53, 42 }, { 11, 26 }, { 0, 0 } })
local goes = V.Way({ { 0, 0 }, { -19, 25 }, { -126, 19 }, { -285, 33 }, { -466, 67 }, { -619, 94 } })
local COMING = { { 0, FLY }, { 2.25, LAND }, { 3.75, REST, 1 } }
local STAYING = { { 0, REST, 1 } }
local GOING = { { 0, RISE }, { 0.95, FLY, 0, 1.1, 0.15 } }

function owl.Come(now)
	local x, y = comes(1 - (1 - Ramp(now, 0, 2.8)) ^ 1.7)
	V.Pose(x, y, Mix(18, 132, Soft(now, 1.2, 2.6)), Mix(0.6, 1, Soft(now, 0, 1.2)), Ramp(now, 0, 0.35))
	V.Act(COMING, now)
end

-- It is simply there, or gone: for who has animations off. `alpha`: how much of it.
function owl.Stay(alpha)
	V.Pose(0, 0, 132, 1, alpha)
	V.Act(STAYING, 0)
end

function owl.Go(now)
	local x, y = goes(Ramp(now, 0.45, 2.3) ^ 1.6)
	y = y + 34 * Soft(now, 0.95, 1.4) -- its model rises by itself as it takes off, and not while it flies
	V.Pose(x, y, Mix(132, 168, Soft(now, 0.3, 1.1)), Mix(1, 0.6, Soft(now, 1.2, 2.3)), 1 - Ramp(now, 1.9, 2.3))
	V.Act(GOING, now)
end

V.CAST = { owl = owl }
