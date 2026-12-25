-- Clean Quest Tracker's offline tests: the settings window on frames that are stand-ins, with a mouse. Not a suite itself: test_settings.lua
-- and test_every_setting.lua load it, and get a function that opens a window of its own on an add-on of its own.
--
-- The frames know their parent, size, place and script handlers, and what was last said to them; nothing is laid out. So the mouse is told
-- what it is on instead of where (W.Down(button)), and only along a slider's track does its place count (env.WOW.hand.x).
local TEST = TEST

local made -- every frame, texture and text of the window that was opened last, in the order they were made
local ticking -- those of them with something to do for each picture
local under -- what the mouse is on
local PER_LETTER = 7

local function Run(frame, name, ...)
	local handler = frame.scripts[name]
	if handler then
		handler(frame, ...)
	end
end

local function Visible(frame)
	local at = frame
	while at and rawget(at, "shown") ~= false do -- UIParent is one of wow.lua's: it answers to any name
		at = rawget(at, "parent")
	end
	return at == nil
end

local function Tell(frame, name)
	Run(frame, name)
	for _, child in ipairs(frame.children) do
		if child.shown and child.isFrame then
			Tell(child, name)
		end
	end
end

local FRAMES = { Frame = true, Button = true, EditBox = true, ScrollFrame = true, PlayerModel = true, Slider = true }

local Stub
local methods = {
	SetScript = function(self, name, handler)
		self.scripts[name] = handler
		if name == "OnUpdate" and handler and not self.ticks then
			self.ticks = true
			ticking[#ticking + 1] = self
		end
	end,
	GetScript = function(self, name) return self.scripts[name] end,
	HookScript = function(self, name, handler)
		local old = self.scripts[name]
		self.scripts[name] = function(...)
			if old then
				old(...)
			end
			handler(...)
		end
	end,
	GetObjectType = function(self) return self.kind end,
	-- Shown and hidden, with OnShow and OnHide for all on it, as in the game.
	Show = function(self)
		if not self.shown then
			self.shown = true
			if self.isFrame and Visible(self) then
				Tell(self, "OnShow")
			end
		end
	end,
	Hide = function(self)
		if self.shown then
			local was = self.isFrame and Visible(self)
			self.shown = false
			if was then
				Tell(self, "OnHide")
			end
		end
	end,
	SetShown = function(self, on) if on then self:Show() else self:Hide() end end,
	IsShown = function(self) return self.shown end,
	IsVisible = Visible,
	IsMouseOver = function(self) -- on something that is on it counts too
		local at = under
		while at and at ~= self do
			at = rawget(at, "parent")
		end
		return at ~= nil
	end,
	SetText = function(self, text)
		self.text = text == nil and "" or tostring(text)
		Run(self, "OnTextChanged")
	end,
	GetText = function(self) return self.text end,
	SetFormattedText = function(self, text, ...) self:SetText(text:format(...)) end,
	HasFocus = function(self) return self.focus or false end,
	SetFocus = function(self) if not self.focus then self.focus = true Run(self, "OnEditFocusGained") end end,
	ClearFocus = function(self) if self.focus then self.focus = false Run(self, "OnEditFocusLost") end end,
	CreateTexture = function(self) return Stub("Texture", self) end,
	CreateMaskTexture = function(self) return Stub("MaskTexture", self) end,
	CreateLine = function(self) return Stub("Line", self) end,
	CreateFontString = function(self) return Stub("FontString", self) end,
	CreateAnimationGroup = function(self) return Stub("AnimationGroup", self) end,
	CreateAnimation = function(self) return Stub("Animation", self) end,
	-- An animation runs until it is stopped.
	Play = function(self) self.state = "playing" end,
	Stop = function(self) self.state = nil end,
	Pause = function(self) self.state = self.state and "paused" end,
	IsPlaying = function(self) return self.state == "playing" end,
	IsPaused = function(self) return self.state == "paused" end,
	GetDuration = function() return 10 end,
	GetElapsed = function() return 0 end,
	GetProgress = function() return 0 end,
	SetFont = function(self, file, size, flags) self.font = { file, size, flags or "" } return true end,
	SetFontHeight = function(self, size) self.font = { self.font[1], size, self.font[3] } end,
	GetFont = function(self) return unpack(self.font) end,
	SetShadowColor = function(self, r, g, b, a) self.shadow = { r, g, b, a or 1 } end,
	SetShadowOffset = function(self, ...) self.shift = { ... } end,
	GetParent = function(self) return self.parent end,
	SetParent = function(self, to) self.parent = to end,
	SetFrameLevel = function(self, level) self.level = level end,
	GetFrameLevel = function(self)
		local parent = rawget(self, "parent")
		return rawget(self, "level") or type(parent) == "table" and rawget(parent, "kind") and parent:GetFrameLevel() + 1 or 100
	end,
	SetFrameStrata = function(self, strata) self.strata = strata end,
	GetFrameStrata = function(self) return self.strata or "DIALOG" end,
	SetTexture = function(self, file) self.file = file end,
	SetAtlas = function(self, file) self.file = file end,
	SetColorTexture = function(self, ...) self.solid = { ... } end,
	SetVertexColor = function(self, ...) self.tint, self.shades = { ... }, nil end,
	SetTextColor = function(self, r, g, b, a) self.color = { r, g, b, a or 1 } end,
	GetTextColor = function(self) return unpack(self.color) end,
	SetGradient = function(self, way, from, to) self.shades = { way, from.r, from.g, from.b, from.a, to.r, to.g, to.b, to.a } self.tint = nil end,
	SetPoint = function(self, point, ...)
		self.at = { point, ... }
		self.points[point] = self.at
	end,
	ClearAllPoints = function(self) self.points = {} end,
	SetWidth = function(self, width) self.wide = width end,
	SetHeight = function(self, height) self.tall = height end,
	SetSize = function(self, width, height) self.wide, self.tall = width, height end,
	GetWidth = function(self) return self.wide or 100 end,
	GetVerticalScroll = function(self) return self.rolled or 0 end,
	SetVerticalScroll = function(self, to) self.rolled = to end,
	GetHeight = function(self) return self.tall or 100 end,
	GetSize = function(self) return self:GetWidth(), self:GetHeight() end,
	GetStringWidth = function(self) return #(self.text or "") * PER_LETTER end,
	GetWrappedWidth = function(self) return #(self.text or "") * PER_LETTER end,
	GetStringHeight = function() return 14 end,
	GetNumLines = function() return 1 end,
	SetScale = function(self, scale) self.scaled = scale end,
	GetEffectiveScale = function() return 1 end,
	GetLeft = function() return 0 end,
	GetRight = function(self) return self:GetWidth() end,
	GetTop = function(self) return self:GetHeight() end,
	GetBottom = function() return 0 end,
	GetCenter = function() return 50, 50 end,
	SetAlpha = function(self, alpha)
		assert(alpha >= 0 and alpha <= 1.0001, "SetAlpha(" .. tostring(alpha) .. ")")
		self.alpha = alpha
	end,
	GetAlpha = function(self) return self.alpha or 1 end,
	SetEnabled = function(self, on) self.disabled = not on end,
	IsEnabled = function(self) return not self.disabled end,
	EnableKeyboard = function(self, on) self.keyboard = on end,
	SetPropagateKeyboardInput = function(self, on) self.passes = on end,
}
for _, name in ipairs({ "Thumb", "Highlight", "Normal", "Pushed" }) do -- the pictures of a button or a scroll bar
	methods["Get" .. name .. "Texture"] = function(self)
		local key = "own" .. name
		rawset(self, key, rawget(self, key) or Stub("Texture", self))
		return self[key]
	end
end
-- Any other method of the game's does nothing. HeaderText is a piece of the game's own quest rows, which these aren't.
local META = { __index = function(_, key)
	return methods[key] or (type(key) == "string" and key:find("^%u") and key ~= "HeaderText" and function() end) or nil
end }

function Stub(kind, parent)
	local frame = setmetatable({ kind = kind, parent = parent, scripts = {}, points = {}, children = {}, shown = true, text = "",
		isFrame = FRAMES[kind] }, META)
	if kind == "FontString" or kind == "EditBox" then -- as the game's own fonts have it
		frame.font, frame.color, frame.shadow, frame.shift = { "font", 12, "" }, { 1, 1, 1, 1 }, { 0, 0, 0, 1 }, { 1, -1 }
	end
	made[#made + 1] = frame
	local siblings = type(parent) == "table" and rawget(parent, "children")
	if siblings then
		siblings[#siblings + 1] = frame
	end
	return frame
end

-- An add-on of its own with `saved` settings, and its settings window open.
return function(saved)
	local client, env = TEST.Client(saved, function() end)
	local W = { client = client, env = env, O = client.Options, hand = env.WOW.hand }
	local O, hand = W.O, W.hand
	made, ticking, under, env.UISpecialFrames = {}, {}, nil, {}
	local mine, ticks = made, ticking
	W.made = mine
	env.GetPhysicalScreenSize = function() return 1920, 1080 end
	env.UIParent.GetEffectiveScale = function() return 1 end
	env.GameTooltip = rawget(env, "GameTooltip") or Stub("Frame")
	W.named = {} -- frames by the name they were given
	env.CreateFrame = function(kind, name, parent)
		local frame = Stub(kind, parent)
		W.named[name or frame] = frame
		return frame
	end

	-- Lets time go by, picture by picture: 60 of them a second, or W.rate.
	W.rate = 60
	function W.Settle(seconds)
		local step = 1 / W.rate
		local loaded = {} -- those made as the add-on loaded
		for _, frame in ipairs(env.WOW.frames) do
			loaded[#loaded + 1] = frame._scripts.OnUpdate and frame or nil
		end
		for _ = 1, math.floor((seconds or 0.5) * W.rate + 0.5) do
			env.WOW.Advance(step)
			env.WOW.RunTimers()
			for index = 1, #ticks do
				if ticks[index]:IsVisible() then
					Run(ticks[index], "OnUpdate", step)
				end
			end
			for _, frame in ipairs(loaded) do
				if frame._shown and frame._scripts.OnUpdate then
					frame._scripts.OnUpdate(frame, step)
				end
			end
		end
	end

	-- The mouse. Coming to something, it leaves what it was on; with nothing it is beside all of it. With its button down it can go anywhere:
	-- what was pressed is told of its release.
	function W.On(button)
		if under ~= button then
			local was = under
			under = button
			hand.y = hand.y + 40 -- further than M.Wait wants
			if was then
				Run(was, "OnLeave")
			end
			if button then
				Run(button, "OnEnter")
			end
		end
	end
	function W.Off()
		W.On(nil)
	end
	local pressed
	function W.Down(button)
		if button then
			W.On(button)
		end
		pressed, hand.down = under, true
		Run(pressed, "OnMouseDown", "LeftButton")
	end
	function W.Up() -- the click comes in the same moment, when it is still on it
		local button = pressed
		pressed, hand.down = nil, false
		Run(button, "OnMouseUp", "LeftButton")
		if button:IsMouseOver() and button:IsEnabled() then
			Run(button, "OnClick", "LeftButton")
		end
	end
	function W.Click(button)
		assert(button, "nothing to click")
		assert(button:IsVisible(), "what is clicked isn't there")
		W.Down(button)
		W.Settle(0.05)
		W.Up()
		W.Settle()
	end
	-- A controller's: no mouse button goes down.
	function W.Tap(button)
		assert(button and button:IsVisible(), "what is clicked isn't there")
		W.On(button)
		W.Settle(0.2)
		Run(button, "OnClick", "LeftButton")
		W.Settle()
	end

	-- What is in view.
	function W.Text(text)
		for _, frame in ipairs(mine) do
			if frame.kind == "FontString" and frame.text == text and frame:IsVisible() and frame:GetAlpha() > 0 then
				return frame
			end
		end
	end
	function W.Button(text) -- the one that says so
		local words = W.Text(text)
		return words and words.parent
	end
	function W.Hint()
		local lines = {}
		for _, line in ipairs(O.hint.lines) do
			lines[#lines + 1] = line.text ~= "" and line.text or nil
		end
		return table.concat(lines, " ")
	end
	local function UndoButton()
		return W.Button("Undo") or W.Button("Undo older")
	end
	function W.CanUndo()
		return UndoButton():IsEnabled()
	end
	function W.Undo()
		W.Click(UndoButton())
	end
	function W.Last() -- "Border style, Silver"
		for _, frame in ipairs(mine) do
			local words = frame.kind == "FontString" and frame:IsVisible() and frame.text:match("^Last change: (.*)$")
			if words then
				return words
			end
		end
	end

	-- Pages and lines.
	function W.Page(id)
		W.Click(O.items[id].button)
		return O.Showing()
	end
	function W.Row(id)
		return (O.Showing()).rows[id]
	end
	-- Opens the line of a setting whose choices are under it.
	function W.Open(id)
		if O.open ~= id then
			W.Click(W.Row(id).frame)
		end
		return W.Row(id).body
	end
	-- The square, picture or theme for a choice.
	function W.Choice(id, choice)
		local row = W.Row(id)
		local body = row.body
		for _ = 1, 2 do
			for _, one in ipairs(body.squares or body.tiles) do
				if one.choice == choice then
					return one
				end
			end
			if body.other then
				W.Click(body.other)
			end
		end
	end

	function W.Show()
		if not W.O.Showing() then
			O.Toggle()
			W.Settle()
		end
	end
	W.Run, W.Visible = Run, Visible
	return W
end
