-- Clean Quest Tracker's offline tests: the settings window on frames that are stand-ins, with a mouse. Not a suite itself: test_settings.lua
-- and test_every_setting.lua load it, and get a function that opens a window of its own on an add-on of its own.
--
-- The frames know their parent, size, place and script handlers, and what was last said to them; nothing is laid out. So the mouse is told
-- what it is on instead of where (W.Down(button)), and only along a slider's track does its place count (env.WOW.hand.x).
local TEST = TEST

local made -- every frame, texture and text of the window that was opened last, in the order they were made
local ticking -- those of them with something to do for each picture
local told -- the boxes there is another text in since the last picture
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

-- Where a frame is on the screen: left, bottom, width, height, up from its lower left corner, as its points and those of what it hangs on have it.
-- All else in here takes everything to be in one place; this is for what goes by where things are (a controller's cursor).
local SCREEN = { 0, 0, 1920, 1080 }
local ACROSS, DOWN = { LEFT = 0, RIGHT = 1 }, { TOP = 1, BOTTOM = 0 }
local function Along(point) -- how far along it that point is, across and up
	return ACROSS[point:match("LEFT") or point:match("RIGHT")] or 0.5, DOWN[point:match("TOP") or point:match("BOTTOM")] or 0.5
end
local function Scale(frame)
	local scale = 1
	while type(frame) == "table" and rawget(frame, "points") do
		scale, frame = scale * (rawget(frame, "scaled") or 1), rawget(frame, "parent")
	end
	return scale
end
local function Rect(frame)
	if type(frame) ~= "table" or not rawget(frame, "points") then
		return unpack(SCREEN)
	end
	if rawget(frame, "all") then
		return Rect(frame.all)
	end
	local scale, xs, ys = Scale(frame), {}, {}
	for point, at in pairs(frame.points) do
		local other, to, x, y = at[2], at[3], at[4], at[5]
		if type(other) ~= "table" then -- the two that say only how far
			other, to, x, y = frame.parent, point, other, to
		elseif type(to) ~= "string" then
			to, x, y = point, to, x
		end
		local left, bottom, wide, tall = Rect(other)
		local across, up = Along(to)
		local own, high = Along(point)
		xs[own], ys[high] = left + across * wide + (x or 0) * scale, bottom + up * tall + (y or 0) * scale
	end
	local function Stretch(places, long)
		if places[0] and places[1] then
			return places[0], places[1] - places[0]
		end
		local share, at = next(places)
		return (at or 0) - (share or 0) * long, long
	end
	local left, wide = Stretch(xs, frame:GetWidth() * scale)
	local bottom, tall = Stretch(ys, frame:GetHeight() * scale)
	return left, bottom, wide, tall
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
		if self.kind == "EditBox" then -- the game tells of it with the next picture
			told[#told + 1] = self
		end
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
	SetVertexColor = function(self, ...) self.tinted, self.shades = { ... }, nil end,
	SetTextColor = function(self, r, g, b, a) self.color = { r, g, b, a or 1 } end,
	GetTextColor = function(self) return unpack(self.color) end,
	SetGradient = function(self, way, from, to) self.shades = { way, from.r, from.g, from.b, from.a, to.r, to.g, to.b, to.a } self.tinted = nil end,
	SetAllPoints = function(self, other) self.all = type(other) == "table" and other or self.parent end,
	GetScaledRect = Rect,
	-- A controller's cursor: it comes and goes as the mouse does, without being where that is, and presses with no button down.
	FocusEnter = function(self) Run(self, "OnEnter") end,
	FocusExit = function(self) Run(self, "OnLeave") end,
	MouseDown = function(self) Run(self, "OnMouseDown", "LeftButton") end,
	Click = function(self)
		if self:IsEnabled() then
			Run(self, "OnClick", "LeftButton")
		end
	end,
	EnableGamePadButton = function(self, on) self.padOn = on end,
	RegisterEvent = function(self, event)
		self.events = self.events or {}
		self.events[event] = true
	end,
	SetPoint = function(self, point, ...)
		self.at, self.all = { point, ... }, nil
		self.points[point] = self.at
	end,
	ClearAllPoints = function(self) self.points, self.all = {}, nil end,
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
	GetScale = function(self) return self.scaled or 1 end,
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

-- A function that is run in the draft (Core/Draft.lua), while there is one, as all that the window calls is.
local looking = false -- it looks at what is saved (Q.WithSaved), and what it calls does too
local function Within(client, act)
	return function(...)
		if looking then
			return act(...)
		end
		local given, results = { n = select("#", ...), ... }, nil
		client.InDraft(function()
			results = { n = 0 }
			local function Take(...)
				results = { n = select("#", ...), ... }
			end
			Take(act(unpack(given, 1, given.n)))
		end)
		return unpack(results, 1, results.n)
	end
end

-- The add-on as the window has it.
local function InDraft(client)
	local settings = setmetatable({}, { __index = function(_, key)
		return client.InDraft(function() return client.db[key] end)
	end, __newindex = function(_, key, value)
		client.InDraft(function() client.db[key] = value end)
	end })
	return setmetatable({}, { __index = function(_, name)
		local value = client[name]
		if name == "db" then
			return settings
		elseif type(value) ~= "function" then
			return value
		end
		return Within(client, value)
	end, __newindex = function(_, name, value)
		client[name] = value
	end })
end

-- An add-on of its own with `saved` settings, and its settings window open. W.client is that as the window has it, W.real as its tracker does.
return function(saved)
	local client, env = TEST.Client(saved, function() end)
	local W = { client = InDraft(client), real = client, env = env, O = client.Options, hand = env.WOW.hand }
	local O, hand = W.O, W.hand
	local WithSaved = client.WithSaved
	client.WithSaved = function(...)
		looking = true
		WithSaved(...)
		looking = false
	end
	for _, list in ipairs({ { O }, O.SETTINGS }) do -- the tests ask for things by themselves too
		for _, one in pairs(list) do
			for name, value in pairs(one) do
				if type(value) == "function" then
					one[name] = Within(client, value)
				end
			end
		end
	end
	W.In = function(act) return Within(client, act)() end
	made, ticking, told, under, env.UISpecialFrames = {}, {}, {}, nil, {}
	local mine, ticks, texts = made, ticking, told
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
			for index = #texts, 1, -1 do
				local box = texts[index]
				if box:IsVisible() then
					table.remove(texts, index)
					Run(box, "OnTextChanged")
				end
			end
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
	-- The wheel over something on the page: the game gives it to what is nearest there that takes it.
	function W.Wheel(button, delta)
		W.On(button)
		local at, x = button, hand.x
		while at and not (rawget(at, "scripts") and at.scripts.OnMouseWheel) do
			at = rawget(at, "parent")
		end
		hand.x = 5000 -- not over the tracker at the window's left
		if at then
			Run(at, "OnMouseWheel", delta)
		end
		hand.x = x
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
	function W.Hint() -- the line under the module's name
		return O.hint.text
	end
	function W.CanUndo()
		return O.bar.undo:IsVisible() and O.bar.undo.offered
	end
	function W.Undo()
		W.Click(O.bar.undo)
	end
	function W.CanRedo()
		return O.bar.redo:IsVisible() and O.bar.redo.offered
	end
	function W.Redo()
		W.Click(O.bar.redo)
	end
	function W.Last() -- "Border style, Silver"
		local last = W.In(O.Draw.LastChange)
		return last and last.words
	end

	-- Closes the window with its cross; asked about what isn't saved, it is "save"d or "discard"ed.
	function W.Close(how)
		W.Click(O.close)
		if O.card.on then
			W.Click(O.card[how or "discard"])
		end
	end

	-- A key, held for so long. Returns whether the game gets it too.
	function W.Key(key, seconds)
		local keys = W.keys
		Run(keys, "OnKeyDown", key)
		local passed = keys.passes
		hand.keys[key] = true
		W.Settle(seconds or 0.1)
		hand.keys[key] = nil
		W.Settle()
		return passed
	end

	-- Pages and lines.
	function W.Page(id)
		if not O.items[id].button:IsVisible() then -- one of the module's while those of the tracker are listed, or the other way round
			if O.PAGE[id].group == "tracker" then
				W.Tracker()
			else
				W.Module(W.client.ThemeKey())
			end
		end
		W.Click(O.items[id].button)
		return O.Showing()
	end
	function W.Row(id) -- the line of a setting; the page is rolled to where it is in view, since until then it isn't made
		local page = O.Showing()
		local row = page.foot and page.foot.rows[id] or page.rows[id]
		local line = row and row.pair or row -- two can share one
		if line and not line.there and line.on then
			Within(client, O.Motion.Still)(page.Bring, page, id)
		end
		return row
	end
	-- A tab: a module's, or that of Tracker settings.
	function W.Tracker()
		W.Click(O.shelf.tracker)
	end
	function W.Module(key)
		W.Click(O.shelf.tabs[key])
	end
	-- A slider one step on or back, with the arrow keys.
	function W.Step(id, by)
		W.On(W.Row(id).frame)
		W.Settle(0.1)
		W.Key(by > 0 and "RIGHT" or "LEFT")
	end
	-- Opens the line of a colour.
	function W.Open(id)
		if O.open ~= id then
			W.Click(W.Row(id).frame)
		end
		return W.Row(id).body
	end
	-- The square or picture for a choice.
	function W.Choice(id, choice)
		local row = W.Row(id)
		for _, one in ipairs(row.tiles or row.body.squares or row.body.tiles) do
			if one.choice == choice then
				return one
			end
		end
	end

	function W.Show()
		if not (O.close and O.close:IsVisible()) then
			O.Toggle()
			W.Settle()
			W.first = select(2, O.Showing()) -- the page it opened on: of Tracker settings, and most suites are about a module's
			W.Module(W.client.ThemeKey())
		end
		for _, frame in ipairs(mine) do
			W.keys = frame.scripts.OnKeyDown and frame.kind == "Frame" and frame or W.keys
		end
	end
	function W.Gamepad() -- the game's own interface for a controller, from now on
		env.InputUtil, env.GamepadMode = { IsGamepadUIEnabled = function() return true end }, { FrameControlsManager = {} }
		O.Refresh()
	end
	-- The same with the game's frame manager and its cursor, as far as the window needs them, before the window is opened. W.held: what the
	-- manager has, the last one with the D-pad; W.refused: what was asked of it in a fight, which the game refuses.
	function W.Manager()
		W.held, W.refused, W.known = {}, {}, {}
		local manager = { shownFrames = W.held }
		local function Refuse(what)
			if W.fighting then
				W.refused[#W.refused + 1] = what
			end
			return W.fighting
		end
		local function Focus(on)
			local frame = W.held[#W.held]
			if frame then
				frame[on and "FocusGamepad" or "UnfocusGamepad"](frame)
			end
		end
		function manager:HandlePopupShown(frame)
			if not Refuse("shown") then
				Focus(false)
				W.held[#W.held + 1], W.known[frame] = frame, true
				Focus(true)
			end
		end
		function manager:FrameHidden(frame)
			if not Refuse("hidden") then
				local last = W.held[#W.held] == frame
				for index = #W.held, 1, -1 do
					if W.held[index] == frame then
						table.remove(W.held, index)
						frame:UnfocusGamepad()
					end
				end
				if last then
					Focus(true)
				end
			end
		end
		manager.HandlePopupHide = manager.FrameHidden
		env.InputUtil, env.GamepadMode = { IsGamepadUIEnabled = function() return true end }, { FrameControlsManager = manager }
		env.SmartNavigation = { SetTargetButtonForFrame = function(_, _, button)
			if not Refuse("target") then
				W.target = button
			end
		end, RemovePanelInfo = function(_, frame)
			if not Refuse("forgotten") then
				W.known[frame] = nil
			end
		end }
		env.InCombatLockdown = function() return W.fighting or false end
		env.UIParent.GetWidth, env.UIParent.GetHeight = function() return SCREEN[3] end, function() return SCREEN[4] end
		-- As the game does: a frame made in one that it knows has it look all of that over again.
		W.looked = 0
		local Make = env.CreateFrame
		env.CreateFrame = function(kind, name, parent)
			local at = parent
			while type(at) == "table" and rawget(at, "points") do
				if W.known[at] then
					W.looked = W.looked + 1
					Refuse("looked over")
				end
				at = rawget(at, "parent")
			end
			return Make(kind, name, parent)
		end
	end
	function W.Fight(on)
		local event = on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED"
		W.fighting = false
		env.WOW.Fire(event)
		for index = 1, #mine do
			local events = rawget(mine[index], "events")
			if events and events[event] then
				Run(mine[index], "OnEvent", event)
			end
		end
		W.fighting = on
		W.Settle()
	end
	-- A button of the controller, held for so long. Returns whether the game gets it too.
	function W.Pad(key, seconds)
		local frame = O.pad
		local passed = true
		if frame.padOn then
			Run(frame, "OnGamePadButtonDown", key)
			passed = frame.passes
		end
		W.Settle(seconds or 0.1)
		if frame.padOn then
			Run(frame, "OnGamePadButtonUp", key)
		end
		return passed
	end
	W.Run, W.Visible, W.Rect = Run, Visible, Rect
	return W
end
