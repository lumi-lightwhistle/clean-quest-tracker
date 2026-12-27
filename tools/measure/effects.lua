-- How long our own sums for a frame of each effect take, offline: the pictures here do nothing, so this is the Lua alone (in the game it was
-- about 70% of an effect's time, and a call to a picture about 0.0002 ms). run.py times versions in turns, and compares what they draw.
local Q, env = Live({}, 5)
local F, T = Q.Frame, Q.Tracker
local WIDE, TALL, LEFT, TOP = 313, 370, 100, 500

local methods = setmetatable({}, { __index = function(all, key)
	if type(key) == "string" and key:find("^%u") then
		all[key] = function() end
		return all[key]
	end
end })
local meta = { __index = methods }
local function Place(top, foot, more)
	local thing = setmetatable(more or {}, meta)
	function thing:GetSize() return WIDE, top - foot end
	function thing:GetWidth() return self.wide or WIDE end
	function thing:GetHeight() return top - foot end
	function thing:GetLeft() return self.left or LEFT end
	function thing:GetTop() return top end
	function thing:GetBottom() return foot end
	return thing
end
function methods:GetEffectiveScale() return 1 end
function methods:GetFrameLevel() return 1 end
function methods:GetAlpha() return 1 end
function methods:IsShown() return true end
function methods:IsVisible() return true end
function methods:GetStringWidth() return 120 end
function methods:GetNumLines() return 1 end
function methods:GetWidth() return 20 end
function methods:CreateTexture() return setmetatable({}, meta) end
methods.CreateMaskTexture = methods.CreateTexture
env.CreateFrame = function() return Place(TOP, TOP - TALL) end
env.C_Map.GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256 } } end
env.C_Map.GetMapArtLayerTextures = function() return { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 } end

local bed = Place(TOP - 30, TOP - 300, { zone = { name = "zone:139", here = true }, heading = 24, drew = "zone:139" })
local list = { beds = { bed }, HideMap = function() end }

-- Each effect: start() puts it at its beginning, step() draws the next frame, canvases() is what it draws on.
local order, runs = {}, {}
local function Add(name, frames, start, step, canvases)
	order[#order + 1] = name
	runs[name] = { frames = frames, start = start, step = step, canvases = canvases }
end

for _, effect in ipairs(Q.EFFECTS) do
	for _, front in ipairs(effect.front and { false, true } or { false }) do
		Q.SetTheme(effect.theme)
		local stage = F.NewStage(env.CreateFrame(), env.CreateFrame(), 12)
		stage.Words = function(add) -- a dozen lines, as on a full list
			for line = 1, 12 do
				add(Place(TOP - 24 * line - 20, TOP - 24 * line - 34, { left = LEFT + 28, wide = 120 + line * 37 % 130 }))
			end
		end
		stage:Set(effect, 0.6, front, false, 8)
		if stage:NeedsBed() then stage:TieTo((stage:Ground(list))) end
		Add(effect.key .. (front and " in front" or ""), 1500, function() stage.time = 0 end, function() stage:Step(1 / 60, 1) end,
			function() return { stage.low, stage.top } end)
	end
end

T.DrawPoi = function() end
local function Text(top, right)
	return Place(top, top - 14, { left = LEFT + 28, wide = right })
end
for _, effect in ipairs(Q.FOCUS_EFFECTS) do
	Q.SetTheme(effect.theme or "thunder")
	local focus = F.NewFocus(env.CreateFrame(), env.CreateFrame(), 12)
	local title = Text(TOP - 110, 140)
	local icon = Place(TOP - 110, TOP - 125, { wide = 15, GetCenter = function() return LEFT + 15, TOP - 117 end })
	local target = { row = Place(TOP - 110, TOP - 170), seed = 5537, title = title, icon = icon, Is = function() return true end,
		Words = function() return { title } end, DrawIcon = function() end, HideIcon = function() end, Ground = function() end,
		Beside = function() end, Past = function() end }
	local kind = F.FOCUS_EFFECTS[effect.key]
	Add(effect.key .. " (focus)", math.floor((type(kind.length) == "function" and 2 or kind.length) * 60) - 2, function() focus:Play(effect, target, false, 8) end, function() focus:Step(1 / 60) end,
		function() return { focus.row, focus.under, focus.over, focus.shine } end)
end

local Drawn = {}
function Drawn.Names() return table.concat(order, ",") end
-- Millionths of a second a frame, once through.
function Drawn.Time(name)
	local run = runs[name]
	run.start()
	local from = os.clock()
	for _ = 1, run.frames do run.step() end
	return (os.clock() - from) / run.frames * 1e6
end
-- Every picture that shows at each 7th frame: where its corners are, its colour, and what of it is cut out.
function Drawn.Pictures(name, tell)
	local run = runs[name]
	run.start()
	for frame = 1, run.frames do
		run.step()
		for number, canvas in ipairs(frame % 7 == 0 and run.canvases() or {}) do
			for index, pool in ipairs(canvas.pools) do
				for place = 1, pool.shown do
					local piece = pool[place]
					local at, color = piece.at, piece.color
					tell(("%s, frame %d, picture %d.%d.%d"):format(name, frame, number, index, place), at[1], at[2], at[3], at[4], at[5], at[6], at[7], at[8],
						piece.alpha, color[1], color[2], color[3], piece.light and 1 or 0, piece.u0 or 0, piece.u1 or 1, piece.v0 or 0, piece.v1 or 1)
				end
			end
		end
	end
end
return Drawn
