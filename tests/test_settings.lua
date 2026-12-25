-- The settings window's pages (OptionsPages.lua) and its search (OptionsSearch.lua): every setting is there once, links
-- and "Needs" lead to settings that exist, and typing finds what it should. The window (Options.lua), and trying, choosing
-- and undoing on its Look page (OptionsTheme.lua).
local check = TEST.check
local Q = TEST.Q
local O = Q.Options

------------------------------------------------------------------------------------------------------------------------
-- The pages
------------------------------------------------------------------------------------------------------------------------
local specs, twice, order = {}, {}, {}
for _, page in ipairs(O.PAGES) do
	for _, group in ipairs(page.groups) do
		for _, spec in ipairs(group[3]) do
			if spec.k then -- the others are only words
				if specs[spec.k] then
					twice[#twice + 1] = tostring(spec.k)
				end
				specs[spec.k] = spec
				order[#order + 1] = spec
			end
		end
	end
end
check("O1 every setting is listed once", #twice == 0 and #order > 60, table.concat(twice, " "))

local function Keys(need, into)
	for _, key in ipairs(type(need) == "table" and need or { need }) do
		if type(key) == "table" then
			Keys(key, into)
		else
			into[#into + 1] = key
		end
	end
	return into
end
local wrong = {}
for _, spec in ipairs(order) do
	if not O.NameOf(spec) then
		wrong[#wrong + 1] = spec.k .. " has no name"
	end
	if spec.k ~= "preset" and Q.defaults[spec.k] == nil then
		wrong[#wrong + 1] = spec.k .. " has no default"
	end
	for _, key in ipairs(Keys(spec.enabledBy, {})) do
		if not specs[key] then
			wrong[#wrong + 1] = spec.k .. " needs " .. key
		end
	end
	for _, need in ipairs(spec.needs or {}) do
		if type(need[1]) ~= "string" or not specs[need[2]] or type(need[3]) ~= "function" then
			wrong[#wrong + 1] = spec.k .. " needs " .. tostring(need[1])
		end
	end
	for _, choice in ipairs(O.Choices(spec)) do
		if choice.key == nil or not choice.name then
			wrong[#wrong + 1] = spec.k .. " has a choice without a name"
		end
	end
end
check("O2 names, defaults and what each setting waits for", #wrong == 0, table.concat(wrong, ", "))

wrong = {}
local pageOf = {}
for index, page in ipairs(O.PAGES) do
	for _, group in ipairs(page.groups) do
		for _, spec in ipairs(group[3]) do
			pageOf[spec.k or spec] = index
		end
	end
end
local links = 0
for index, page in ipairs(O.PAGES) do
	for _, group in ipairs(page.groups) do
		for _, link in ipairs(group.also or {}) do
			links = links + 1
			if not specs[link[2]] or pageOf[link[2]] == index then
				wrong[#wrong + 1] = group[1] .. " > " .. link[2]
			end
		end
		if group.also and group[2] then
			wrong[#wrong + 1] = group[1] .. " has links and something else beside its label"
		end
	end
end
check("O3 the links beside a section lead to other pages", #wrong == 0 and links > 10, table.concat(wrong, ", "))

------------------------------------------------------------------------------------------------------------------------
-- The search
------------------------------------------------------------------------------------------------------------------------
local function Find(text, most)
	local out = {}
	for index, entry in ipairs((O.FindSettings(text))) do
		if index <= (most or 1) then
			out[index] = entry.label
		end
	end
	return table.concat(out, ", ")
end

local lost = {}
for _, spec in ipairs(order) do
	local name = O.NameOf(spec)
	if Find(name) ~= name then
		lost[#lost + 1] = name .. " gives " .. Find(name)
	end
end
check("O5 every setting is the first result for its own name", #lost == 0, table.concat(lost, "; "))

check("O5b a thing's plain name finds the thing, not its colour", Find("progress bars") == "Show progress bars"
	and Find("party badge") ~= "Party badge colour" and Find("zone headings") ~= "Zone heading colour"
	and Find("progress bar colour") == "Progress bar colour",
	table.concat({ Find("progress bars"), Find("party badge"), Find("zone headings") }, ", "))
check("O5c Colours by its other spelling, and by its button", O.FindSettings("color")[1].kind == "page"
	and O.FindSettings("colors")[1].kind == "page" and O.FindSettings("reset colours")[1].kind == "page",
	table.concat({ Find("color"), Find("colors"), Find("reset colours") }, ", "))
check("O6 single cards and buttons are found", Find("milky") == "Milky Way" and Find("soft band") == "Soft band"
	and Find("segmented") == "Segmented", Find("milky") .. ", " .. Find("soft band"))
check("O6c a card called just what was typed comes after the settings", O.FindSettings("icon")[1].kind == "setting"
	and O.FindSettings("dark")[1].kind == "setting", Find("icon") .. ", " .. Find("dark"))
local card = O.FindSettings("milky")[1]
check("O6b with where they are", card.spec.k == "background" and card.choice == "milkyway"
	and table.concat(card.path, " > ") == "Look > Background", table.concat(card.path, " > "))
do
	local found = Find("blue-green") .. ", " .. Find("floating")
	Q.SetTheme("thunder")
	found = found .. "; " .. Find("blue-green") .. ", " .. Find("floating")
	Q.SetTheme("original")
	check("O6b what comes with a theme, or without one, is found while it is there", found == ", ; Blue-green, Floating stones", found)
end
check("O7 other words for a setting", Find("opacity") == "Background darkness" and Find("dungeon") == "Show quest type"
	and Find("outline", 3) == "Outline, Border, Text edge" and Find("shadow", 3) == "Deep shadow, Text edge",
	table.concat({ Find("opacity"), Find("dungeon"), Find("outline", 3), Find("shadow", 3) }, "; "))
check("O8 several words, in any order and case", Find("ZONE size") == "Zone heading size"
	and Find("size zone") == "Zone heading size", Find("ZONE size") .. ", " .. Find("size zone"))
check("O8b words in the order of a name come first", Find("quest icons") == "Show quest icons", Find("quest icons"))
check("O9 a slip or two in the typing", Find("opactiy") == "Background darkness" and Find("boarder") == "Border"
	and Find("brder") == "Border", Find("opactiy") .. ", " .. Find("boarder") .. ", " .. Find("brder"))
check("O10 nonsense, spaces and punctuation find nothing", Find("xyzzy") == "" and Find("  ") == "" and Find("%(|") == "")
local page = O.FindSettings("quest list")[1]
local inside = Find("spacing", 20)
check("O11 pages are found, and what is in a section by its name", page.kind == "page" and page.page == 3
	and inside:find("Quest indent", 1, true), page.kind .. ": " .. inside)
local cards = 0
for _, entry in ipairs((O.FindSettings("badge style"))) do
	cards = cards + (entry.kind == "choice" and 1 or 0)
end
check("O11b a setting's name doesn't bring all its cards along, a card's own does", cards == 0
	and Find("badge pill") == "Pill", cards .. " cards, " .. Find("badge pill"))
local plain = {}
for _, entry in ipairs((O.FindSettings("quest style"))) do
	plain[entry.label] = true
end
check("O12 a page's name doesn't pull in everything on it", plain["Quest style"] and plain["Quest icon style"]
	and not plain["Show quest level"] and not plain["Super focus mode"])
-- The list: each page once over what was found on it, the best result picked.
local lines, best, height = O.ArrangeFound((O.FindSettings("size")))
local seen, strays, y, results = {}, {}, 0, 0
for index, line in ipairs(lines) do
	results = results + (line.entry and 1 or 0)
	if line.head then
		seen[line.page] = (seen[line.page] or 0) + 1
	elseif lines[index - 1].page ~= line.page or line.entry.page ~= line.page then
		strays[#strays + 1] = line.entry.label
	end
	if line.y < y then
		strays[#strays + 1] = "line " .. index .. " overlaps"
	end
	y = line.y + line.height
end
for page, times in pairs(seen) do
	strays[#strays + 1] = times > 1 and "page " .. page .. " twice" or nil
end
check("O15 found settings stand under their page, each page once", #strays == 0 and height > y
	and results == #O.FindSettings("size"), results .. " " .. table.concat(strays, ", "))
check("O15b the best result is the one Enter opens", lines[best].entry == O.FindSettings("size")[1])
lines, best = O.ArrangeFound((O.FindSettings("quest list")))
check("O15c a page found by its name is picked on its own line", lines[best].head and lines[best].page == 3)
lines, best, height = O.ArrangeFound({})
check("O15d nothing found: no lines", #lines == 0 and best == 1)

-- The game takes the keyboard from the box as the mouse button goes down on a result, before the result's own click.
local made, savedCreate, savedGoTo, savedCursor = {}, CreateFrame, O.GoTo, GetCursorPosition
local function Stub(kind, parent)
	local frame = { kind = kind, parent = parent, scripts = {}, shown = true, text = "" }
	made[#made + 1] = frame
	local own = {
		SetScript = function(self, name, handler) self.scripts[name] = handler end,
		HookScript = function() end,
		Run = function(self, name, ...) if self.scripts[name] then self.scripts[name](self, ...) end end,
		Show = function(self) self.shown = true end,
		Hide = function(self) self.shown = false end,
		SetShown = function(self, on) self.shown = on and true or false end,
		IsShown = function(self) return self.shown end,
		IsMouseOver = function(self) return self.over or false end,
		SetText = function(self, text) self.text = text self:Run("OnTextChanged") end,
		GetText = function(self) return self.text end,
		HasFocus = function(self) return self.focus or false end,
		SetFocus = function(self) if not self.focus then self.focus = true self:Run("OnEditFocusGained") end end,
		ClearFocus = function(self) if self.focus then self.focus = false self:Run("OnEditFocusLost") end end,
		CreateTexture = function(self) return Stub("Texture", self) end,
		CreateMaskTexture = function(self) return Stub("MaskTexture", self) end,
		CreateFontString = function(self) return Stub("FontString", self) end,
		CreateAnimationGroup = function(self)
			local group = Stub("AnimationGroup", self)
			group.slide = Stub("Animation", group)
			return group
		end,
		CreateAnimation = function(self) return Stub("Animation", self) end,
		GetFont = function() return "font", 12, "" end,
		GetParent = function(self) return self.parent end,
		SetParent = function(self, to) self.parent = to end,
		SetFrameLevel = function(self, level) self.level = level end,
		GetFrameLevel = function(self)
			local parent = rawget(self, "parent")
			return rawget(self, "level") or type(parent) == "table" and rawget(parent, "kind") and parent:GetFrameLevel() + 1 or 100
		end,
		SetClipsChildren = function(self, on) self.clips = on end,
		SetTexture = function(self, file) self.file = file end,
		GetEffectiveScale = function() return 1 end,
		GetSize = function() return 100, 100 end,
		GetLeft = function() return 0 end,
		GetTop = function() return 100 end,
		GetBottom = function() return 0 end,
		GetCenter = function() return 50, 50 end,
		SetPoint = function(self, ...) self.at = { ... } end,
		SetTextColor = function(self, ...) self.color = { ... } end,
		GetTextColor = function(self) return unpack(self.color or { 1, 1, 1, 1 }) end,
		SetAlpha = function(self, alpha) self.alpha = alpha end,
		SetEnabled = function(self, on) self.disabled = not on end,
		IsEnabled = function(self) return not self.disabled end,
		GetAlpha = function(self) return self.alpha or 1 end,
		IsVisible = function(self)
			local at = self
			while at and rawget(at, "shown") ~= false do -- UIParent is one of wow.lua's: it answers to any name
				at = rawget(at, "parent")
			end
			return at == nil
		end,
	}
	for _, name in ipairs({ "GetWidth", "GetHeight", "GetStringWidth", "GetStringHeight", "GetWrappedWidth",
		"GetVerticalScroll" }) do
		own[name] = function() return 100 end
	end
	return setmetatable(frame, { __index = function(_, key)
		return own[key] or (type(key) == "string" and key:find("^%u") and function() end) or nil
	end })
end
local went = {}
CreateFrame = function(kind, _, parent) return Stub(kind, parent) end
GetCursorPosition = function() return 0, 0 end
O.GoTo = function(key, choice) went[#went + 1] = key .. " " .. tostring(choice) end
O.CreateSearch(Stub("Frame"), Stub("Frame"))
local field, list
for _, frame in ipairs(made) do
	field = frame.kind == "EditBox" and frame or field
	list = frame.scripts.OnEvent and frame.scripts.OnHide and frame or list
end
local function Result()
	for index = #made, 1, -1 do
		if made[index].kind == "Button" and made[index].section and made[index].shown then
			return made[index]
		end
	end
end
field:SetFocus()
field:SetText("milky")
local row = Result()
list.over = true
field:ClearFocus()
local waits = list.shown
row:Run("OnMouseUp")
local typing = field.focus
field:ClearFocus()
row:Run("OnClick")
local wanted = O.FindSettings("milky")[1]
check("O16 the list waits for the click that chooses a result", waits
	and went[1] == wanted.spec.k .. " " .. wanted.choice, tostring(waits) .. " " .. tostring(went[1]))
check("O16b then it goes, and the box is empty", not list.shown and field.text == "" and not field.focus)
check("O16c a press that chose nothing goes back to typing", typing)
list.over = false
field:SetFocus()
field:SetText("milky")
field:ClearFocus()
check("O16d leaving the box with the mouse elsewhere closes the list", not list.shown)
CreateFrame, O.GoTo, GetCursorPosition = savedCreate, savedGoTo, savedCursor

local marked = O.MarkTyped("Zone spacing", { "spac", "zone" })
check("O13 the letters typed are marked, whatever their case", marked == "|cffdca77fZone|r |cffdca77fspac|ring"
	and O.MarkTyped("Border", { "x" }) == "Border", marked)
check("O14 a typed | is shown, never a colour code", Q.Frame.TypedText({ GetText = function() return " |cffff0000red " end })
	== "||cffff0000red" and Q.Frame.TypedText({ GetText = function() return "a||b" end }) == "a||b")

------------------------------------------------------------------------------------------------------------------------
-- The window itself: a page is built when it is first opened (Options.lua)
------------------------------------------------------------------------------------------------------------------------
-- An add-on of its own with `saved` settings, whose frames are stand-ins, all listed in `made`. Settle(seconds) lets time go
-- by, frame by frame; it does so by itself after each event a test sends a frame (Run) and each trip to a page.
local Settle
local function Session(saved)
	local client, env = TEST.Client(saved, function() end)
	made, env.UISpecialFrames = {}, {}
	env.GetPhysicalScreenSize = function() return 1920, 1080 end
	env.CreateFrame = function(kind, _, parent)
		local frame = Stub(kind, parent)
		frame.SetHeight = function(self, height) self.height = height end
		frame.SetSize = function(self, _, height) self.height = height end
		frame.GetHeight = function(self) return self.height or 100 end
		frame.SetVerticalScroll = function(self, down) self.scrolled = down end
		frame.GetVerticalScroll = function(self) return self.scrolled or 0 end
		frame.EnableKeyboard = function(self, on) self.keyboard = on end
		frame.SetPropagateKeyboardInput = function(self, on) self.passes = on end
		frame.Run = function(self, name, ...)
			if self.scripts[name] then
				self.scripts[name](self, ...)
				Settle()
			end
		end
		return frame
	end
	function Settle(seconds)
		for _ = 1, math.floor((seconds or 0.5) * 60 + 0.5) do
			env.WOW.Advance(1 / 60)
			env.WOW.RunTimers()
			for index = 1, #made do
				local tick = made[index].shown and made[index].scripts.OnUpdate
				if tick then
					tick(made[index], 1 / 60)
				end
			end
			for _, frame in ipairs(env.WOW.frames) do -- those made as the add-on loaded
				if frame._shown and frame._scripts.OnUpdate then
					frame._scripts.OnUpdate(frame, 1 / 60)
				end
			end
		end
	end
	local window = client.Options
	for _, name in ipairs({ "GoTo", "GoToPage" }) do
		local go = window[name]
		window[name] = function(...)
			go(...)
			Settle()
		end
	end
	return client, window, env
end

do
	local client, window = Session({ bars = true })
	local function Jump() -- how far down the page the view is
		for _, frame in ipairs(made) do
			if frame.kind == "ScrollFrame" and frame.scrolled then
				return frame.scrolled
			end
		end
	end
	-- The pages built so far, and which of them show: "1 3|3".
	local function IsPage(frame)
		return frame.index ~= nil and type(frame.section) == "number"
	end
	local function Pages()
		local built, shown = {}, {}
		for _, frame in ipairs(made) do
			if IsPage(frame) then
				built[#built + 1] = frame.index
				shown[#shown + 1] = frame.shown and frame.index or nil
			end
		end
		table.sort(built)
		return table.concat(built, " ") .. "|" .. table.concat(shown, " ")
	end
	window.Toggle()
	check("O17 opening the window builds its first page only", Pages() == "1|1", Pages())
	local links = 0
	for _, frame in ipairs(made) do
		links = links + #(frame.links or {})
	end
	local sections = 0
	for _, page in ipairs(window.PAGES) do
		local titled = 0
		for _, group in ipairs(page.groups) do
			titled = titled + (group[1] and group[1] ~= "" and 1 or 0)
		end
		sections = sections + (titled > 1 and not page.draw and titled or 0) -- a page with tabs has no links to them
	end
	check("O17b but the side column knows every page's sections", links == sections and links > 10,
		links .. " of " .. sections)
	window.GoToPage(#window.PAGES)
	check("O18 a page past ones not built yet: it alone shows", Pages() == "1 6|6", Pages())
	window.GoToPage(1)
	window.GoToPage(6)
	check("O18b and is built once", Pages() == "1 6|6", Pages())
	window.GoTo("barStyle")
	check("O19 going to a setting builds its page", Pages() == "1 4 6|4", Pages())
	-- The page whose setting is lit, and what is lit there.
	local function Lit()
		for _, frame in ipairs(made) do
			if frame.turn and frame.shown then
				local at = frame.parent
				while at and not IsPage(at) do
					at = at.parent
				end
				return at and at.index, frame.parent
			end
		end
	end
	check("O19b and lights it there", Lit() == 4, tostring(Lit()))
	client.db.bars = false
	window.GoTo("barGap")
	local needs
	for _, frame in ipairs(made) do
		if frame.key == "bars" and frame.parent.shown and not IsPage(frame.parent) then -- not a section's own link
			needs = frame
		end
	end
	check("O20 a page built later shows the settings as they are by then", Pages() == "1 4 5 6|5" and needs ~= nil, Pages())
	needs:Run("OnClick")
	check("O20b and what it needs leads to another page", Lit() == 4, tostring(Lit()))
	-- The section lit in the side column.
	local function Section()
		for _, frame in ipairs(made) do
			if frame.lit and frame.tick and frame.shown then
				return frame[frame.lit.x / 20 + 1].section.title
			end
		end
	end
	client.SetAll({ backdrop = true, background = "embers", border = true, borderFinish = "aged" }) -- so all of the look's settings show
	client.SetTheme("thunder")
	client.Set("effect", "grass")
	local lost, wrong, up, seen = {}, {}, {}, {}
	for index, page in ipairs(window.PAGES) do
		local last = 0
		for _, group in ipairs(page.groups) do
			for _, spec in ipairs(group[3]) do
				if spec.k then
					client.SetTheme((group[1] == "Title & maps" or group[1] == "Effects") and "thunder" or "original") -- no such tabs without a theme
					window.GoTo(spec.k)
					local at, row = Lit()
					lost[#lost + 1] = (at ~= index or seen[row]) and spec.k or nil
					seen[row or 0] = true
					if not page.draw then
						wrong[#wrong + 1] = Section() and Section() ~= group[1] and spec.k or nil
						up[#up + 1] = Jump() < last and spec.k or nil
						last = Jump()
					end
				end
			end
		end
		up[#up + 1] = last == 0 and #page.groups > 1 and not page.draw and page.name or nil
	end
	check("O21 every setting can be gone to, each its own row", #lost == 0 and Pages() == "1 2 3 4 5 6|6",
		table.concat(lost, " "))
	check("O21b with its section lit in the side column", #wrong == 0 and Section() ~= nil, table.concat(wrong, " "))
	check("O21c and further down the page than the one before", #up == 0, table.concat(up, " "))
	local short = {}
	for _, frame in ipairs(made) do
		local last = -1
		if frame.links then
			frame:Run("OnClick") -- its page
		end
		for _, link in ipairs(frame.links or {}) do
			link:Run("OnClick")
			short[#short + 1] = Jump() <= last and link.section.title or nil
			last = Jump()
		end
	end
	check("O22 a section's link goes to where it starts", #short == 0, table.concat(short, " "))
end

------------------------------------------------------------------------------------------------------------------------
-- The Look page: a choice is tried on the small tracker, a click saves it with the theme that is on
------------------------------------------------------------------------------------------------------------------------
do
	local client, window, env = Session({ theme = "thunder", schema = Q.SCHEMA })
	-- What the page's tracker was last drawn with, and how often a look was worked out.
	local resolve, tried, times = client.Resolve, nil, 0
	client.Resolve = function(theme, trial)
		times = times + 1
		tried = trial
		return resolve(theme, trial)
	end
	-- The button in view for a choice (a colour, a picture, a theme), the page, and the words in view.
	local function Button(choice)
		for _, frame in ipairs(made) do
			if frame.kind == "Button" and frame.choice == choice and frame:IsVisible() then
				return frame
			end
		end
	end
	local function Page()
		for _, frame in ipairs(made) do
			if frame.index == 2 and type(frame.section) == "number" then
				return frame
			end
		end
	end
	local function Words(text)
		for _, frame in ipairs(made) do
			if frame.kind == "FontString" and frame.text == text and frame:IsVisible() then
				return frame
			end
		end
	end
	local function Click(text)
		local words = Words(text)
		if words then
			words.parent:Run("OnClick")
		end
		return words ~= nil
	end
	local function CanUndo()
		return Words("Undo").parent:IsEnabled()
	end
	-- What is said to be changed, on the Theme tab: the chips' names.
	local function Chips()
		local names = {}
		for _, frame in ipairs(made) do
			names[#names + 1] = rawget(frame, "things") and frame:IsVisible() and frame.name.text or nil
		end
		return table.concat(names, ", ")
	end
	local function Tab(name) -- the word under the opening, not the page's button at the side
		local tab
		for _, frame in ipairs(made) do
			tab = frame.kind == "FontString" and frame.text == name and frame:IsVisible() and rawget(frame.parent, "value") and frame.parent or tab
		end
		tab:Run("OnMouseDown", "LeftButton")
		tab:Run("OnMouseUp", "LeftButton")
	end
	window.Toggle()
	window.GoTo("colorBar")
	Button("e88fa0"):Run("OnEnter")
	check("W1 pointing at a colour tries it, and saves nothing", tried and tried.colorBar == "e88fa0" and client.Get("colorBar") == "45c6b4"
		and Words("Rose") ~= nil)
	Button("e88fa0"):Run("OnLeave")
	check("W1b and leaving it goes back", tried == nil and Words("Rose") == nil and Words("Thunder Bluff's own") ~= nil)
	Button("e88fa0"):Run("OnClick")
	check("W2 a click saves it with the theme that is on", client.Get("colorBar") == "e88fa0" and client.db.colorBar == Q.defaults.colorBar
		and client.db.themes.thunder.changes.colorBar == "e88fa0")
	check("W3 Put the colours back does, and Undo takes that back", Click("Put the colours back") and client.Get("colorBar") == "45c6b4"
		and Words("Put the colours back") == nil and Click("Undo") and client.Get("colorBar") == "e88fa0" and not CanUndo())
	Click("Put the colours back")
	Button("8ec9f0"):Run("OnClick")
	check("W3b after that and a change, Undo takes back the change only", client.Get("colorBar") == "8ec9f0" and Click("Undo")
		and client.Get("colorBar") == "45c6b4" and not CanUndo() and Words("Put the colours back") == nil)
	Button("8ec9f0"):Run("OnClick")
	Tab("Themes")
	local chips = Chips()
	local function Switch() -- themes on or off
		for _, frame in ipairs(made) do
			if rawget(frame, "key") == "theme" and rawget(frame, "Nudge") and frame:IsVisible() then
				return frame
			end
		end
	end
	Switch():Run("OnEnter")
	local pointed = tried == nil and client.ThemeKey() == "thunder"
	Switch():Run("OnClick")
	check("W4 the switch turns themes off, for the plain tracker with its own colours", pointed and client.ThemeKey() == "original" and client.Get("colorBar") == Q.defaults.colorBar
		and chips == "Progress bars" and Chips() == "" and Words("Themes are off") ~= nil, chips)
	Switch():Run("OnClick")
	check("W4b and on again with the one that was on last, and what was changed in it", client.ThemeKey() == "thunder"
		and client.Get("colorBar") == "8ec9f0" and Chips() == "Progress bars")
	Button("adventurer"):Run("OnClick")
	local other = client.ThemeKey()
	Switch():Run("OnClick")
	Button("thunder"):Run("OnClick")
	check("W4c a click on a theme puts it on, themes on or off", other == "adventurer" and client.ThemeKey() == "thunder"
		and Button("original") == nil and Words("Thunder Bluff") ~= nil)

	-- What only a theme has is on a tab of its own, there while one is on.
	Tab("Title & maps")
	check("W4d a theme has a tab for its title and maps", Button("none") ~= nil and Words("On headings") ~= nil and Words("Behind quests") ~= nil
		and Words("The zone's map") ~= nil)
	Button("none"):Run("OnEnter")
	local none = tried and tried.titlePicture
	Button("none"):Run("OnClick")
	Button("none"):Run("OnLeave")
	client.Set("headMap", 1)
	window.Refresh()
	check("W4e the picture is tried and chosen there, and the tab puts back what is on it", none == "none"
		and client.Get("titlePicture") == "none" and Click("Put the title and maps back") and client.Get("titlePicture") == "thunder"
		and client.Get("headMap") == 0.6 and client.Get("colorBar") == "8ec9f0")
	client.Set("questMap", 1)
	Tab("Themes")
	check("W4f a change there says what it is by itself", Chips() == "Map behind quests, Progress bars", Chips())
	Tab("Title & maps")
	client.SetTheme("original")
	window.Refresh()
	check("W4g without a theme that tab is gone, and the first is open", Words("Title & maps") == nil and Words("Colours") ~= nil
		and Button("adventurer") ~= nil and Words("Your plain tracker") ~= nil)
	window.GoTo("headMap")
	local lit
	for _, frame in ipairs(made) do
		lit = frame.turn and frame.shown and frame.parent or lit
	end
	check("W4h and search for what is on it leads to the switch", lit == Switch() and Switch() ~= nil)
	client.SetTheme("thunder")
	window.GoTo("headMap")
	for _, frame in ipairs(made) do
		lit = frame.turn and frame.shown and frame.parent or lit
	end
	check("W4i or with one on, to the setting itself", rawget(lit, "key") == "headMap" and Words("Title & maps") ~= nil)
	client.db.grouping = false
	window.GoTo("headMap")
	check("W4j with quests not grouped by zone there are no maps, and a link says so once", Words("On headings") == nil
		and Words("Behind quests") == nil and Words('Needs "Group quests by zone"') ~= nil and Words("The zone's map") ~= nil)
	client.db.grouping = true
	window.Refresh()
	check("W4k and the sliders are back when they are", Words("On headings") ~= nil and Words('Needs "Group quests by zone"') == nil)

	-- The effects a theme can have: what moves behind the quests, and what plays on a quest you focus.
	local function Choices(key)
		local names = {}
		for _, frame in ipairs(made) do
			local tiles = frame.kind == "Button" and rawget(frame, "face") and frame:IsVisible()
			names[#names + 1] = tiles and frame.choice or nil
		end
		return table.concat(names, " ")
	end
	Tab("Effects")
	local start = Choices() .. " " .. tostring(Words("Strength") ~= nil) .. " " .. tostring(Words("Place") ~= nil)
	check("W20 a theme's own effects are on a tab, with the strength of the one that is on", start == "none windmill kite kodo grass pipe thunder true false",
		start)
	Button("grass"):Run("OnEnter")
	local trying = tried and tried.effect
	Button("grass"):Run("OnLeave")
	local after = tried
	Button("grass"):Run("OnClick")
	check("W20b one is tried and chosen there, and one that can go in front of the words says so", trying == "grass" and after == nil
		and client.db.themes.thunder.changes.effect == "grass" and client.defaults.effect == "none" and Words("Place") ~= nil and Words("In front") ~= nil)
	Button("none"):Run("OnClick")
	check("W20c with None there is nothing to tune", client.Effect() == nil and Words("Strength") == nil and Words("Place") == nil
		and Words("Nothing moves behind your quests") ~= nil)
	-- The quests on the page's tracker, as buttons that focus them; and whether the first one's icon is lent to an effect.
	local function Quests()
		local picks = {}
		for _, frame in ipairs(made) do
			picks[#picks + 1] = frame.kind == "Button" and rawget(frame, "part") and frame:IsVisible() and frame or nil
		end
		return picks
	end
	local before = #Quests()
	Click("Quest focus")
	check("W21 the other list is for a quest you focus, and there the tracker's quests can be clicked", before == 0 and #Quests() == 5
		and Choices() == "none wolf lightning feather sun ping level" and Words("Click a quest on the tracker above to see it") ~= nil, Choices())
	client.SetTheme("adventurer")
	window.Refresh()
	Settle()
	local coin = Choices()
	local quest = Quests()[2]
	quest.scripts.OnClick(quest)
	local lent = quest.part.slot:GetAlpha()
	Settle(1.5)
	check("W21b each theme has its own, and one plays on the quest that is clicked", coin == "none coin ink written pin ping level seal" and lent == 0
		and quest.part.slot:GetAlpha() == 1, coin .. " " .. lent)
	Button("ink"):Run("OnClick")
	check("W21c choosing one saves it, and Put the effects back undoes that", client.Get("focusEffect") == "ink" and Click("Put the effects back")
		and client.Get("focusEffect") == "coin")
	client.db.animSpeed = "off"
	window.Refresh()
	Settle()
	quest.scripts.OnClick(quest)
	check("W21d with animations off it says what it waits for, and nothing plays", Words('Needs "Animation speed"') ~= nil
		and Words("Click a quest on the tracker above to see it") == nil and quest.part.slot:GetAlpha() == 1)
	client.db.animSpeed = "smooth"
	client.SetTheme("thunder")
	client.Set("focusEffect", "wolf")
	Tab("Themes")
	check("W22 a change there says what it is by itself", Chips() == "Map behind quests, Background effect, Quest focus effect, Progress bars", Chips())
	client.SetTheme("original")
	window.Refresh()
	Settle()
	check("W22b without a theme there is no such tab", Words("Effects") == nil and Words("Colours") ~= nil)
	client.SetTheme("thunder")
	client.SetAll(client.OwnValues({ "effect", "focusEffect" }))
	client.SetTheme("original")
	window.Refresh()

	-- One choice that is two settings.
	window.GoTo("colorTitle")
	Button("4fd1b5"):Run("OnClick")
	local title = client.Get("colorTitle") .. " " .. tostring(client.Get("difficulty"))
	Button("difficulty"):Run("OnClick")
	check("W5 quest titles have a colour or go by difficulty", title == "4fd1b5 false" and client.Get("difficulty") == true
		and client.Get("colorTitle") == "4fd1b5", title)
	local function Squares(choice)
		local count = 0
		for _, frame in ipairs(made) do
			count = count + (frame.kind == "Button" and frame.choice == choice and frame:IsVisible() and 1 or 0)
		end
		return count
	end
	local squares = Squares(client.Own("colorTitle"))
	client.SetTheme("thunder")
	window.Refresh()
	local yellow = client.Own("colorTitle")
	Button(yellow):Run("OnClick")
	-- Whether the ring that marks a colour as the one in use is round that one's square.
	local function Ringed(square)
		for _, frame in ipairs(made) do
			if frame.parent == square.parent and frame:IsVisible() and frame.at and frame.at[4] == square.x - 4 and frame.at[5] == 4 - square.y then
				return true
			end
		end
	end
	title = client.Get("colorTitle") .. " " .. tostring(client.Get("difficulty"))
	check("W5b or the theme's own colour, which has a square of its own where the palette hasn't got it", squares == 1
		and title == yellow .. " false" and Ringed(Button(yellow)) and Words("Thunder Bluff's own") ~= nil, title .. " " .. squares)
	client.SetAll({ difficulty = true })
	window.GoTo("colorBar")
	check("W5c but only for quest titles", Squares(yellow) == 0 and Squares(client.Own("colorBar")) == 1 and Words("Thunder Bluff's own") ~= nil)
	client.SetTheme("original")
	window.GoTo("background")
	client.Set("pictureOpacity", 0.1)
	Button("embers"):Run("OnClick")
	local panel = client.Get("background") .. " " .. tostring(client.Get("backdrop")) .. " " .. client.Get("pictureOpacity")
	client.Set("pictureOpacity", 0.3)
	window.GoTo("background", "wisps") -- it is in the other set
	Button("wisps"):Run("OnClick")
	panel = panel .. ", " .. client.Get("background") .. " " .. client.Get("pictureOpacity")
	Button("none"):Run("OnClick")
	panel = panel .. ", " .. client.Get("background") .. " " .. tostring(client.Get("backdrop"))
	check("W6 a background shows as dark as the theme has it, one after it as dark as it was, and None is none",
		panel == "embers true 0.84, wisps 0.3, wisps false", panel)
	window.GoTo("borderFinish")
	Button("silver"):Run("OnClick")
	local border = client.Get("borderFinish") .. " " .. tostring(client.Get("border"))
	Button("none"):Run("OnClick")
	check("W7 any look can have a metal border, or none", border == "silver true" and client.Get("border") == false and Button("bluff") == nil, border)
	client.SetTheme("thunder")
	window.Refresh()
	check("W7b the blue-green one is there with Thunder Bluff only", Button("bluff") ~= nil and Button("none") ~= nil and Button("silver") ~= nil)
	client.SetTheme("original")
	window.Refresh()
	check("W7c and gone after it", Button("bluff") == nil and Button("silver") ~= nil)
	window.GoTo("poiStyle")
	local others = tostring(Button("stones") == nil and Button("compass") == nil and Button("button") ~= nil)
	client.SetTheme("thunder")
	window.Refresh()
	check("W7d so are its stones among the icons", others == "true" and Button("stones") ~= nil and Button("compass") == nil and Button("glyph") ~= nil and client.Tracker.PoiStyle() == "stones")
	client.SetTheme("original")
	window.Refresh()
	check("W7e and gone after it", Button("stones") == nil and Button("game") ~= nil)
	window.GoTo("boldZones")
	local free = Words("Not with Outline")
	client.Set("textEdge", "outline")
	window.Refresh()
	check("W8 bold headings say why they can't be with an outline", not free and Words("Not with Outline") ~= nil)

	-- What a change isn't about stays as it is drawn: the background and border of the tracker or its lines, and the theme's
	-- picture on the tab that isn't open.
	local drawn, draw = "", client.WithLook
	client.WithLook = function(look, part, self, ...)
		drawn = drawn .. (type(self) == "table" and (part == self.DrawLayer and "panel " or part == self.DrawLines and "lines ") or "")
		return draw(look, part, self, ...)
	end
	local function Drawn(button, script)
		drawn = ""
		button:Run(script)
		return drawn
	end
	window.GoTo("colorBar")
	local parts = Drawn(Button("e88fa0"), "OnEnter") .. "/ " .. Drawn(Button("e88fa0"), "OnClick") .. "/ " .. Drawn(Button("e88fa0"), "OnLeave")
	check("W13 a colour is drawn as it is pointed at, and then it is there already", parts == "lines / / ", parts)
	window.GoTo("background", "wisps")
	parts = Drawn(Button("wisps"), "OnEnter") .. "/ " .. Drawn(Button("wisps"), "OnLeave") .. "/ "
	window.GoTo("background", "embers")
	parts = parts .. Drawn(Button("embers"), "OnClick")
	check("W13b a background without the lines on it", parts == "panel / panel / panel ", parts)
	Tab("Themes")
	parts = Drawn(Button("thunder"), "OnClick")
	check("W13c another theme on the large tracker only: its picture is there already", parts == "lines panel ", parts)
	local same = { backdrop = true, background = "wisps", opacity = 0.5, pictureOpacity = 0.5, backgroundStrength = 1,
		backgroundSpeed = "slow", border = false, borderFinish = "dark", borderWeight = "fine", cornerSize = 3, padding = 4 }
	client.SetAll(same)
	client.SetTheme("original")
	client.SetAll(same)
	window.Refresh()
	parts = Drawn(Button("thunder"), "OnEnter")
	check("W13f its background and border too where they are the same settings: a theme has a light of its own", parts == "lines panel ", parts)
	Button("thunder"):Run("OnLeave")
	-- Its lines are spaced as the tracker spaces them: a theme's headings are bands, with more room round the quests.
	local page
	client.WithLook = function(look, part, self, ...)
		page = self and self.open and self.rows and self or page
		return draw(look, part, self, ...)
	end
	-- A closed zone under an open one's quests leaves the line there its room.
	local function Under(lines, rows, spacing)
		local last = lines[#lines]
		local above = lines[#lines - 1]
		local foot = rows[#lines - 1] + above.text:GetStringHeight() + (above.bar and page.sizes.barGap + page.sizes.bar or 0)
		return last.kind == "zone" and rows[#lines] + last.top - foot >= spacing.after and spacing.after == spacing.zone + 2
	end
	local function Spaced(theme)
		client.SetTheme(theme)
		window.Refresh()
		local spacing, rows, lines = client.Frame.ThemeSpacing(), page.rows, page.lines
		local height = lines[2].text:GetStringHeight()
		local first, last = lines[2], lines[#lines]
		if theme == "original" then
			return first.tall == height + 7 and last.tall == height + 7 and rows[3] - rows[2] == height + 7 + client.db.questGap
		end
		return first.tall == math.max(height, spacing.band) and last.tall == math.max(height, spacing.band)
			and rows[3] - rows[2] == first.tall - (first.tall - height) / 2 + spacing.zone and Under(lines, rows, spacing)
	end
	check("W13g the settings' tracker has the tracker's own heights, with a theme and without", Spaced("adventurer") and Spaced("thunder") and Spaced("darnassus")
		and Spaced("original"))
	client.WithLook = function(look, part, self, ...)
		drawn = drawn .. (type(self) == "table" and (part == self.DrawLayer and "panel " or part == self.DrawLines and "lines ") or "")
		return draw(look, part, self, ...)
	end
	local before = Words("[57] Quest 5537") ~= nil
	client.db.levels = not client.db.levels
	window.Refresh()
	check("W13d a setting of another page shows at once", (Words("[57] Quest 5537") ~= nil) ~= before
		and (Words("Quest 5537") ~= nil) == before)
	Page():Run("OnHide")
	drawn = ""
	window.Refresh()
	check("W13e opened again, everything is drawn, and its background moves again", drawn == "lines panel lines panel lines panel lines panel ", drawn)
	window.GoTo("background", "embers")
	local embers = Button("embers")
	embers:Run("OnEnter")
	window.Toggle()
	parts = Drawn(embers, "OnLeave")
	check("W13g the mouse leaving a choice after the window closed draws nothing", parts == "", parts)
	window.Toggle()
	client.WithLook = draw

	-- The game's colour wheel.
	local wheel = Stub("Frame")
	wheel.shown = false
	function wheel:SetupColorPickerAndShow(info)
		self.info, self.rgb, self.shown = info, { info.r, info.g * 0.997, info.b }, true
		info.swatchFunc() -- the game tells of the colour it starts with too, a hair off
	end
	wheel.strata = "DIALOG"
	function wheel:SetFrameStrata(strata) self.strata = strata end
	function wheel:GetFrameStrata() return self.strata end
	function wheel:HookScript(name, handler) self.scripts[name] = handler end
	function wheel:GetColorRGB() return self.rgb[1], self.rgb[2], self.rgb[3] end
	local function Pick(...)
		wheel.rgb = { ... }
		wheel.info.swatchFunc()
	end
	local function Any()
		for _, frame in ipairs(made) do
			if frame.kind == "Button" and type(frame.text) == "table" and frame.text.text == "Any colour" then
				return frame
			end
		end
	end
	window.GoTo("colorDone")
	check("W9 no wheel on a client without one", Any() and not Any().shown and Words("Any colour") == nil)
	env.ColorPickerFrame = wheel
	window.Refresh()
	Any():Run("OnClick")
	check("W9b opening the wheel changes nothing", wheel.shown and client.Get("colorDone") == Q.defaults.colorDone)
	local over = wheel.strata
	wheel:Run("OnHide")
	check("W9c it is over the window while it is open, and as it was after", over == "FULLSCREEN_DIALOG" and wheel.strata == "DIALOG", over)
	Any():Run("OnClick")
	Pick(1, 0.5, 0)
	local applied, apply = 0, client.Apply
	client.Apply = function(...)
		applied = applied + 1
		return apply(...)
	end
	Pick(1, 0.5, 0.2)
	local own = client.Get("colorDone") .. " " .. applied
	env.WOW.Advance(0.5)
	env.WOW.RunTimers()
	check("W10 any colour can be picked, and the tracker follows a moment after", own == "ff8033 0" and applied == 1 and Words("Your own") ~= nil,
		own .. " " .. applied)
	wheel.info.cancelFunc()
	check("W10b Cancel puts back what was there", client.Get("colorDone") == Q.defaults.colorDone)
	window.GoTo("colorTitle")
	client.SetAll({ difficulty = true })
	Any():Run("OnClick")
	title = tostring(client.Get("difficulty"))
	Pick(0, 1, 0)
	title = title .. ", " .. client.Get("colorTitle") .. " " .. tostring(client.Get("difficulty"))
	wheel.info.cancelFunc()
	check("W10c by difficulty too", title == "true, 00ff00 false" and client.Get("difficulty") == true
		and client.Get("colorTitle") == "4fd1b5", title)
	Any():Run("OnClick")
	Page():Run("OnHide")
	check("W10d the wheel goes with the page", not wheel.shown)
	env.InputUtil, env.GamepadMode = { IsGamepadUIEnabled = function() return true end }, { FrameControlsManager = {} }
	window.Refresh()
	check("W11 the gamepad interface can't have the wheel, but every other colour", not Any().shown and Button("1f9eff") ~= nil)

	-- Nothing here is worked out while it can't be seen.
	window.GoToPage(1)
	times = 0
	window.Refresh()
	check("W12 the page does nothing while another is open", times == 0, times)
	window.GoTo("colorCount")
	window.GoToPage(1)
	client.Set("colorCount", "e88fa0")
	window.GoToPage(2)
	check("W12c but is up to date as it opens", Words("Rose") ~= nil)
	window.Toggle()
	times = 0
	window.Refresh()
	check("W12b nor while the window is closed", times == 0, times)

	-- A border (FrameBorder.lua): `backdrop.drawn` is written anew each time its line is drawn, which takes the mark off.
	local backdrop = client.Frame.NewBackdrop(Stub("Frame"))
	local function New(values, size)
		client.SetAll(values)
		backdrop:Read(1)
		backdrop:Layout(0, 0, size or 200, 300)
		local new = not (backdrop.drawn and backdrop.drawn.mark)
		if backdrop.drawn then
			backdrop.drawn.mark = true
		end
		return new
	end
	New({ border = true, borderFinish = "polished", borderWeight = "standard", cornerSize = 6 })
	local others = New({ background = "wisps", opacity = 0.3 })
	local own = New({ borderFinish = "dark" }) and New({ borderWeight = "heavy" }) and New({ cornerSize = 0 }) and New({}, 220)
	check("W14 the metal line is drawn again when it changes, and only then", not others and own)
	check("W14b as with another metal, and after none", New({ borderFinish = "silver" }) and New({ border = false }) and backdrop.drawn == nil
		and New({ border = true }) and backdrop.drawn ~= nil)

	-- What the lines under the pictures wait for, and where their link goes: Strength, Darkness, Movement, then Thickness,
	-- Corners, Padding.
	local rows = {}
	for _, page in ipairs(window.PAGES) do
		for _, group in ipairs(page.groups) do
			for _, spec in ipairs(group[3]) do
				rows[spec.k or spec] = spec
			end
		end
	end
	local function Waits(values)
		client.SetAll(values)
		local out = {}
		for index, key in ipairs({ "backgroundStrength", "opacity", "backgroundSpeed", "borderWeight", "cornerSize", "padding" }) do
			local words, to = window.Draw.WaitsFor(rows[key])
			out[index] = words and words:gsub("^Needs ", "") .. " (" .. to .. ")" or "-"
		end
		return table.concat(out, ", ")
	end
	local bronze = Waits({ backdrop = true, background = "embers", border = true, borderFinish = "aged" })
	check("O4 with a picture and a border nothing waits", bronze == "-, -, -, -, -, -", bronze)
	local plain = Waits({ background = "plain", borderFinish = "silver" })
	check("O4b plain dark has no picture, and every border a thickness and corners", plain == "a background picture (background), -, "
		.. "a background picture (background), -, -, -", plain)
	local bare = Waits({ backdrop = false, border = false })
	check("O4c with neither, all of it waits", bare == "a background picture (background), a background (background), a background picture (background), "
		.. "a border (borderFinish), a background or a border (background), a background or a border (background)", bare)
	client.db.animSpeed = "off"
	check("O4d a page's setting on another: nothing moves without animations", Waits({ backdrop = true, background = "embers" })
		:find('"Animation speed" (animSpeed)', 1, true) ~= nil)

	window.Toggle()
	window.GoTo("colorZone")
	client.Set("colorZone", "e88fa0")
	window.Refresh()
	client.SetTheme("thunder")
	client.Set("colorZone", "e88fa0")
	client.db.collapsed.Westfall = true
	window.Refresh()
	Click("Put the colours back")
	window.Refresh() -- as when the tracker is unlocked meanwhile
	local could = CanUndo()
	Click("Reset to defaults")
	client.ReadLook() -- Q.Apply does, once the player is in the world
	local reset = client.ThemeKey() .. " " .. tostring(client.db.collapsed.Westfall)
	check("W3c Undo stays while other things change, and can take back Reset to defaults", could and reset == "original nil"
		and Click("Undo") and client.ThemeKey() == "thunder" and client.db.collapsed.Westfall and not CanUndo(), reset)
	window.GoTo("colorZone")
	Button("8ec9f0"):Run("OnClick")
	could = CanUndo()
	window.Toggle()
	window.Toggle()
	for _, frame in ipairs(made) do
		if rawget(frame, "sections") then -- the window
			frame:Run("OnShow")
		end
	end
	check("W3d and closing the window lets it go", could and not CanUndo())
end

------------------------------------------------------------------------------------------------------------------------
-- The Look page's tabs: the sets backgrounds are in, what the player changed and putting it back, and the way from a part of
-- the tracker to its colour
------------------------------------------------------------------------------------------------------------------------
do
	local full, first, lost = {}, {}, {}
	for index, set in ipairs(Q.BACKGROUND_SETS) do
		full[#full + 1] = (#set == 0 or #set > 9) and set.name or nil
		first[#first + 1] = (set[1] or {}).key ~= set.first and set.name or nil
		for _, background in ipairs(set) do
			lost[background.key] = background.set == index
		end
	end
	for _, background in ipairs(Q.BACKGROUNDS) do
		full[#full + 1] = not lost[background.key] and background.key or nil
	end
	check("X1 every background is in a set, nine at most in each", #full == 0 and #first == 0, table.concat(full, " ") .. table.concat(first, " "))
end

do
	local client, window = Session({ schema = Q.SCHEMA })
	local function All(test)
		local found = {}
		for _, frame in ipairs(made) do
			if test(frame) and frame:IsVisible() then
				found[#found + 1] = frame
			end
		end
		return found
	end
	local function Button(choice)
		return All(function(frame) return frame.kind == "Button" and frame.choice == choice end)[1]
	end
	local function Words(text)
		return All(function(frame) return frame.kind == "FontString" and frame.text == text end)[1]
	end
	local function Click(text)
		local words = Words(text)
		words.parent:Run("OnClick")
	end
	local function Tab(name)
		All(function(frame) return rawget(frame, "value") == name end)[1]:Run("OnClick")
	end
	local function CanUndo()
		return Words("Undo").parent:IsEnabled()
	end
	local function Chips()
		local names = {}
		for _, chip in ipairs(All(function(frame) return rawget(frame, "things") end)) do
			names[#names + 1] = chip.name.text
		end
		return table.concat(names, ", ")
	end
	local function Cross(name)
		local chip = All(function(frame) return rawget(frame, "things") and frame.name.text == name end)[1]
		return All(function(frame) return frame.kind == "Button" and frame.parent == chip end)[1]
	end
	-- The set on show, with a star when it isn't the one the background in use is in.
	local function Set()
		for _, row in ipairs(All(function(frame) return rawget(frame, "set") and rawget(frame, "dot") end)) do
			if row.near == 1 then
				return row.set
			end
		end
	end
	local function Dots()
		local dots = {}
		for _, row in ipairs(All(function(frame) return rawget(frame, "set") and rawget(frame, "dot") end)) do
			dots[#dots + 1] = row.dot.shown and row.set or nil
		end
		return table.concat(dots, " ")
	end

	local function PutBack()
		local keys = {}
		for _, group in ipairs(window.PAGES[2].groups) do
			for _, spec in ipairs(group[3]) do
				keys[#keys + 1] = spec.k ~= "theme" and spec.k or nil
			end
		end
		client.SetAll(client.OwnValues(keys))
	end

	-- The sets.
	client.SetAll({ background = "northern", backdrop = true })
	window.Toggle()
	window.GoToPage(2)
	check("X2 the page opens at the themes", Button("adventurer") ~= nil and Button("thunder") ~= nil and Button("northern") == nil)
	Tab("background")
	check("X3 Background opens at the set of the one in use", Set() == 5 and Button("northern") ~= nil and Button("embers") == nil
		and Button("none") ~= nil and Dots() == "")
	Click("Warm")
	check("X3b the other set is a click away, and a dot says where the one in use is", Set() == 4 and Button("embers") ~= nil
		and Button("northern") == nil and Dots() == "5" and client.Get("background") == "northern" and not CanUndo())
	Button("embers"):Run("OnClick")
	local set = Set()
	Click("Undo")
	check("X3c Undo goes back to the set of the one it brings back", set == 4 and Set() == 5 and Dots() == "")
	Click("Warm")
	client.db.levels = not client.db.levels
	window.Refresh()
	check("X3d a change of something else leaves the player where they are", Set() == 4)
	Button("none"):Run("OnClick")
	check("X3e None is in every set", client.Get("backdrop") == false and Set() == 4 and Words("Strength") == nil)
	Tab("theme")
	Tab("background")
	check("X3f and with none in use it opens at the usual one's", Set() == 4 and Dots() == "")
	window.GoTo("background", "embers")
	check("X3g search goes to a background in any set", Set() == 4 and Button("embers") ~= nil)
	window.GoTo("background", "lamplight")
	check("X3i one that comes with a theme isn't offered without it, nor a list of the themes", Button("lamplight") == nil and Button("plain") ~= nil
		and Words("Adventurer") == nil and Words("Night sky") ~= nil)
	client.SetTheme("adventurer")
	window.Refresh()
	Settle()
	check("X3j with it on there are its own, Plain dark and None, and only how dark", Button("lamplight") ~= nil and Button("plain") ~= nil
		and Button("none") ~= nil and Button("embers") == nil and Words("Night sky") == nil and Words("Darkness") ~= nil
		and Words("Strength") == nil and Words("Movement") == nil)
	window.GoTo("background", "embers")
	check("X3k search for one that isn't offered goes to those that are", Button("lamplight") ~= nil and Button("embers") == nil)
	Button("plain"):Run("OnClick")
	check("X3l Plain dark is one of them", client.Get("background") == "plain" and client.Get("backdrop") == true and Words("Darkness") ~= nil)
	Button("lamplight"):Run("OnClick")
	window.GoTo("backgroundStrength")
	local light
	for _, frame in ipairs(made) do
		light = frame.turn and frame.shown and frame.parent or light
	end
	check("X3h and to the pictures for a setting that has to wait for one", light and light.tiles and light.tiles.key == "background")

	-- What was changed, and putting it back.
	PutBack()
	window.GoToPage(1)
	window.GoTo("theme")
	check("X4 a theme as it comes says so", Chips() == "" and Words("Adventurer, as it comes") ~= nil and Words("Put it all back") == nil)
	client.SetAll({ background = "plain", difficulty = false, colorDone = "e88fa0", padding = 10 })
	window.Refresh()
	Settle()
	check("X4b what was changed is listed, two settings that are one choice as one", Chips() == "Background, Padding, Quest titles, Finished quests"
		and Words("You changed") ~= nil and Words("Put it all back") ~= nil, Chips())
	Cross("Quest titles"):Run("OnClick")
	check("X4c the cross on one puts that back alone", client.Get("difficulty") == client.Own("difficulty")
		and Chips() == "Background, Padding, Finished quests" and client.Get("colorDone") == "e88fa0", Chips())
	Click("Undo")
	check("X4d one change for Undo", client.Get("difficulty") == false and Chips() == "Background, Padding, Quest titles, Finished quests", Chips())
	Cross("Background"):Run("OnEnter")
	Cross("Background"):Run("OnLeave")
	check("X4e pointing at it changes nothing", client.Get("background") == "plain" and not CanUndo())
	Click("Finished quests")
	check("X4f the rest of it opens its tab", Button("1f9eff") ~= nil and Words("Title, (Complete) and full bars") ~= nil)
	Click("Put the colours back")
	Tab("border")
	local border = Words("Put the border back")
	Tab("text")
	check("X4g a tab puts back what is on it, and offers only that", client.Get("colorDone") == client.Own("colorDone")
		and client.Get("difficulty") == client.Own("difficulty") and client.Get("background") == "plain" and client.Get("padding") == 10
		and border ~= nil and Words("Put the text back") == nil)
	local bar = All(function(frame) return rawget(frame, "value") == "text" end)[1].parent
	check("X4m the link stands in the picture, over the tabs and not among them", border.parent.at[1] == "BOTTOMRIGHT"
		and border.parent.at[5] > bar.at[5], border.parent.at[5] .. " " .. bar.at[5])
	Tab("theme")
	Click("Put it all back")
	check("X4h and Theme all of it", Chips() == "" and client.Get("background") == client.Own("background")
		and next(client.db.themes.adventurer.changes) == nil)
	Click("Undo")
	check("X4i in one change too", client.Get("background") == "plain" and client.Get("padding") == 10 and not CanUndo())
	-- One that ends where it began is no change, whatever was looked at on the way.
	PutBack()
	client.SetAll({ colorTitle = "e88fa0", difficulty = false })
	client.SetAll({ difficulty = true })
	window.Refresh()
	check("X4l titles by difficulty again are as they came", Chips() == "" and client.Get("colorTitle") == "e88fa0", Chips())
	-- More than there is room for: those of a tab become one.
	local many = { padding = 10, background = "plain", textEdge = "outline", difficulty = false }
	for key in pairs(client.defaults) do
		if key:find("^color") and client.Own(key) then
			many[key] = "123456"
		end
	end
	client.SetAll(many)
	window.Refresh()
	check("X4j too many to list are listed by their tab, the colours first", Chips():find("Colours", 1, true) and not Chips():find("Party badge", 1, true)
		and Chips():find("Padding", 1, true), Chips())
	Cross("Colours"):Run("OnClick")
	check("X4k and go back together", client.Get("colorBadge") == client.Own("colorBadge") and client.Get("colorZone") == client.Own("colorZone")
		and client.Get("padding") == 10 and not Chips():find("Colours", 1, true), Chips())

	-- The tracker on the page: a part of it opens its colour.
	PutBack()
	window.Refresh()
	local function Part(key)
		return All(function(frame) return frame.kind == "Button" and rawget(frame, "key") == key and frame.scripts.OnClick
			and rawget(frame, "name") == nil end)[1]
	end
	Part("colorDone"):Run("OnClick")
	check("X5 a click on a part of the tracker opens its colour", Button("1f9eff") ~= nil and Words("Title, (Complete) and full bars") ~= nil)
	local named = {}
	for _, part in ipairs(All(function(frame) return rawget(frame, "lit") and rawget(frame, "key") and rawget(frame, "name") end)) do
		named[#named + 1] = part.key
	end
	table.sort(named)
	check("X5b every part has its name beside it", table.concat(named, " ") == "colorBadge colorBar colorCount colorDone colorHead "
		.. "colorObjective colorSearch colorTitle colorUntracked colorZone", table.concat(named, " "))
	-- The game draws a frame that clips its children as one, at its own level, whatever theirs are.
	local world = All(function(frame) return tostring(rawget(frame, "file")):find("Scene", 1, true) and frame.parent.scripts.OnDragStart end)[1].parent
	local shade = All(function(frame) return frame.kind == "Frame" and frame.parent == world end)[1]
	local stage = Part("colorDone")
	while not rawget(stage, "clips") do
		stage = stage.parent
	end
	check("X7 the tracker stands over the picture of the world and its shade, and under the names", stage.parent == world.parent
		and stage:GetFrameLevel() > world:GetFrameLevel() and stage:GetFrameLevel() > shade:GetFrameLevel()
		and stage:GetFrameLevel() < Words("Party badge").parent:GetFrameLevel(),
		("%s, %s, %s"):format(stage:GetFrameLevel(), world:GetFrameLevel(), shade:GetFrameLevel()))
	Tab("icons")
	check("X5c in Colours only", Words("Party badge") == nil and Button("button") ~= nil)

	-- The fine tuning is what the choice above it has.
	Tab("border")
	Button("polished"):Run("OnClick")
	local bronze = tostring(Words("Thickness") ~= nil) .. " " .. tostring(Words("Corners") ~= nil) .. " " .. tostring(Words("Padding") ~= nil)
	Button("silver"):Run("OnClick")
	local silver = tostring(Words("Thickness") ~= nil) .. " " .. tostring(Words("Corners") ~= nil) .. " " .. tostring(Words("Padding") ~= nil)
	client.SetAll({ backdrop = false })
	Button("none"):Run("OnClick")
	check("X6 a border's fine tuning is what it has", bronze == "true true true" and silver == "true true true" and Words("Padding") == nil
		and Words("No background and no border: only your quests show") ~= nil, bronze .. ", " .. silver)
end

------------------------------------------------------------------------------------------------------------------------
-- The hand on the window: what a press, a drag, the wheel and the arrow keys do, and what Undo takes back
------------------------------------------------------------------------------------------------------------------------
do
	local client, window, env = Session({ bars = true })
	local hand, db = env.WOW.hand, client.db
	window.Toggle()
	window.GoToPage(4)
	local function Words(text)
		for _, frame in ipairs(made) do
			if frame.kind == "FontString" and frame.text == text and frame:IsVisible() then
				return frame
			end
		end
	end
	local function CanUndo()
		return Words("Undo").parent:IsEnabled()
	end
	local function Undo()
		local could = CanUndo()
		Words("Undo").parent:Run("OnClick")
		return could
	end
	local function Row(name)
		local at = Words(name)
		while at and not rawget(at, "Nudge") do
			at = at.parent
		end
		return at
	end
	local function Inside(row, test)
		for _, frame in ipairs(made) do
			local at = test(frame) and frame.parent
			while at and at ~= row do
				at = rawget(at, "parent") -- UIParent answers to any name
			end
			if at then
				return frame
			end
		end
	end
	local function Down(frame)
		hand.down = true
		frame:Run("OnMouseDown", "LeftButton")
	end
	local function Up(frame)
		hand.down = false
		frame:Run("OnMouseUp", "LeftButton")
	end

	-- A switch.
	local row = Row("Show quest level")
	row.over = true
	Down(row)
	local pressed = db.levels
	row.over = false
	Settle(0.1)
	local off = db.levels
	Up(row)
	check("W15 a switch turns as the mouse goes down, and back when it slides off", pressed == false and off == true
		and not CanUndo(), tostring(pressed) .. " " .. tostring(off))
	row.over = true
	Down(row)
	hand.down = false
	row.scripts.OnMouseUp(row, "LeftButton") -- the click comes in the same moment
	row:Run("OnClick")
	check("W15b let go on it, it stays turned", db.levels == false and Undo() and db.levels == true and not CanUndo())

	-- Buttons side by side: the mouse can go along them.
	local segments = {}
	for _, frame in ipairs(made) do
		if frame.value == "smooth" or frame.value == "segmented" then
			segments[frame.value] = frame
		end
	end
	segments.smooth.over = true
	Down(segments.smooth)
	segments.smooth.over, segments.segmented.over = false, true
	Settle(0.1)
	local along = db.barStyle
	segments.segmented.over = false
	Settle(0.1)
	off = db.barStyle
	segments.segmented.over = true
	Settle(0.1)
	Up(segments.smooth)
	check("W16 a choice goes with the mouse along its buttons", along == "segmented" and off == "smooth" and db.barStyle == "segmented"
		and Undo() and db.barStyle == "smooth", along .. " " .. off .. " " .. db.barStyle)

	-- A slider: 1 to 6. `ring` tells where its knob is.
	row = Row("Progress bar thickness")
	local slider = Inside(row, function(frame) return rawget(frame, "Step") end)
	local ring = Inside(slider, function(frame) return frame.at and frame.at[1] == "CENTER" and frame.at[2] == slider end)
	local function Place(value)
		db.barHeight = value
		window.Refresh()
		Settle()
		return ring.at[4]
	end
	local first, last, usual = Place(1), Place(6), client.defaults.barHeight
	local each = (last - first) / 5
	Place(4)
	hand.x = first + 3 * each + 4
	Down(slider)
	check("W17 taking hold of the knob off its middle doesn't move it", db.barHeight == 4 and math.abs(ring.at[4] - first - 3 * each) < 0.01,
		ring.at[4])
	hand.x = hand.x + 1.4 * each
	Settle(0.1)
	check("W17b it goes with the hand, between the steps too", db.barHeight == 5 and math.abs(ring.at[4] - first - 4.4 * each) < 0.01,
		db.barHeight .. " " .. ring.at[4])
	Up(slider)
	check("W17c and settles on a step", db.barHeight == 5 and math.abs(ring.at[4] - first - 4 * each) < 0.01)
	check("W17d all of it one change for Undo", Undo() and db.barHeight == 4 and not CanUndo(), db.barHeight)
	env.WOW.Advance(1)
	hand.x = 5000
	Down(slider)
	Up(slider)
	check("W17e never past its end", db.barHeight == 6 and math.abs(ring.at[4] - last) < 0.01)
	Undo()
	env.WOW.Advance(1)
	hand.x = first + (usual - 1) * each + 2
	Down(slider)
	local caught = ring.at[4] - first - (usual - 1) * each
	Up(slider)
	check("W17f by its usual value it catches", caught > 0 and caught < 1.5, caught)
	env.WOW.Advance(1)
	hand.x = last - 4
	for _ = 1, 2 do
		slider.scripts.OnMouseDown(slider, "LeftButton")
		hand.down = false
		slider.scripts.OnMouseUp(slider, "LeftButton")
		env.WOW.Advance(0.1)
	end
	Settle()
	check("W17g a double click goes back to it", db.barHeight == usual, db.barHeight)
	-- One with steps finer than the usual value's catch: 520 is the usual height, 530 a pixel from it.
	do
		Undo()
		window.GoToPage(5)
		local fine = Row("Maximum height")
		local track = Inside(fine, function(frame) return rawget(frame, "Step") end)
		local knob = Inside(track, function(frame) return frame.at and frame.at[1] == "CENTER" and frame.at[2] == track end)
		local out = {}
		for _, value in ipairs({ 510, 530 }) do
			db.maxHeight = value
			window.Refresh()
			Settle()
			env.WOW.Advance(1)
			hand.x = knob.at[4]
			Down(track)
			Settle(0.1)
			Up(track)
			out[#out + 1] = db.maxHeight
		end
		check("W17i a press on the knob alone changes nothing, however near the usual value", table.concat(out, " ") == "510 530"
			and client.defaults.maxHeight == 520 and not CanUndo(), table.concat(out, " "))
		db.maxHeight = 520
		window.GoToPage(4)
	end
	do -- a click far along the track: the knob glides there, the setting is there at once
		Place(1)
		env.WOW.Advance(1)
		local seen, apply = {}, client.Apply
		client.Apply = function(...)
			seen[#seen + 1] = db.barHeight
			return apply(...)
		end
		hand.x = last
		Down(slider)
		Settle(0.3)
		Up(slider)
		client.Apply = apply
		check("W17j a click along the track sets the value there, and none on the way", seen[1] == 6 and seen[#seen] == 6 and #seen <= 2
			and Undo() and db.barHeight == 1, table.concat(seen, " "))
		env.WOW.Advance(1)
	end
	do -- the zone's map goes with the hand between two steps, and what is saved in the end is a step
		client.SetTheme("adventurer")
		window.GoTo("headMap")
		local track = Inside(Row("On headings"), function(frame) return rawget(frame, "Step") end)
		local knob = Inside(track, function(frame) return frame.at and frame.at[1] == "CENTER" and frame.at[2] == track end)
		hand.x = knob.at[4]
		Down(track)
		hand.x = hand.x + 12
		Settle(0.1)
		local on = client.Get("headMap")
		Up(track)
		local to = client.Get("headMap")
		check("W17k the maps follow the slider as it moves", on > 0.6 and on * 20 % 1 > 0.001 and to > 0.6 and math.abs(to * 20 - math.floor(to * 20 + 0.5)) < 0.001
			and client.db.themes.adventurer.changes.headMap == to and Undo() and client.Get("headMap") == 0.6, on .. " " .. to)
		client.SetTheme("original")
		window.GoToPage(4)
		env.WOW.Advance(1)
	end
	Down(slider)
	for _, frame in ipairs(made) do
		if rawget(frame, "sections") then -- the window
			frame:Run("OnHide")
			check("W17h closing the window lets go of it", not window.Motion.Holding() and not window.Motion.Busy())
			frame:Run("OnShow")
		end
	end
	hand.down = false

	-- The wheel.
	local wheels, wheel = 0, window.Wheel
	window.Wheel = function(...)
		wheels = wheels + 1
		return wheel(...)
	end
	Place(2)
	slider:Run("OnMouseWheel", 1)
	check("W18 the wheel beside a slider's track is the page's", wheels == 1 and db.barHeight == 2, wheels)
	slider.over, hand.x = true, 10
	slider:Run("OnMouseWheel", 1)
	slider:Run("OnMouseWheel", 1)
	check("W18b right on it, it turns it, and Undo takes all its notches back", wheels == 1 and db.barHeight == 4 and Undo()
		and db.barHeight == 2, db.barHeight)
	hand.x = 20
	window.Wheel(-1)
	slider:Run("OnMouseWheel", 1)
	check("W18c but not as the page is rolled past under a mouse that lies still", wheels == 3 and db.barHeight == 2, wheels)

	do -- while the slider waits for another setting, what covers it hands the wheel to the page
		local function Wheeled()
			local frames = {}
			for _, frame in ipairs(made) do
				frames[frame] = frame.scripts.OnMouseWheel and frame:IsVisible() or nil
			end
			return frames
		end
		local open, cover = Wheeled(), nil
		db.bars = false
		window.Refresh()
		for frame in pairs(Wheeled()) do
			cover = not open[frame] and frame or cover
		end
		local before = wheels
		if cover then
			cover:Run("OnMouseWheel", 1)
		end
		check("W18d nor when it is dimmed: what covers it has the wheel", cover ~= nil and wheels == before + 1 and db.barHeight == 2, wheels)
		db.bars = true
		window.Refresh()
		Settle()
	end
	do -- the page still gliding as something is pressed
		window.Wheel(1)
		window.Wheel(-1)
		local gliding = client.Motion.Target("qc-options-scroll")
		local switch = Row("Show quest level")
		switch.over = true
		hand.down = true
		switch.scripts.OnMouseDown(switch, "LeftButton")
		local stopped = client.Motion.Target("qc-options-scroll") == nil
		Up(switch)
		switch.over = false
		check("W18e a press stops the page where it is", gliding and stopped and Undo(), tostring(gliding))
	end

	-- The arrow keys.
	local keys
	for _, frame in ipairs(made) do
		keys = frame.scripts.OnKeyDown and frame.kind == "Frame" and frame or keys
	end
	local function Key(key, seconds)
		keys.scripts.OnKeyDown(keys, key)
		local passed = keys.passes
		hand.keys[key] = true
		Settle(seconds or 0.1)
		hand.keys[key] = nil
		Settle()
		return passed
	end
	check("W19 with the mouse on nothing the keyboard is the game's", not keys.keyboard)
	row = Row("Progress bar thickness")
	row.over = true
	row:Run("OnEnter")
	check("W19b on a setting it is listened to, and every key still goes on to the game", keys.keyboard and keys.passes == true
		and Key("W") == true)
	local kept = Key("RIGHT") == false
	check("W19c an arrow turns the setting instead", kept and db.barHeight == 3 and keys.passes == true, db.barHeight)
	Key("RIGHT", 0.6)
	check("W19d held down it goes on", db.barHeight == 6, db.barHeight)
	check("W19e all of that is one change", Undo() and db.barHeight == 2, db.barHeight)
	-- Two steps with other things between them: Undo takes back the steps, and only those.
	Key("RIGHT")
	db.x, db.focusZone = -123, "Westfall"
	Key("RIGHT")
	check("W19j what happened between two steps stays", db.barHeight == 4 and Undo() and db.barHeight == 2 and db.x == -123
		and db.focusZone == "Westfall", db.barHeight .. " " .. tostring(db.x))
	db.focusZone = client.defaults.focusZone
	Key("RIGHT")
	Key("LEFT")
	check("W19k and back where it began there is nothing to undo", db.barHeight == 2 and not CanUndo())
	do -- the mouse goes to another setting, or combat starts, with the arrow still down
		local other, levels = Row("Show quest level"), db.levels
		db.levels = false
		window.Refresh()
		hand.keys.RIGHT = true
		keys.scripts.OnKeyDown(keys, "RIGHT")
		row.over, other.over = false, true
		row.scripts.OnLeave(row)
		other.scripts.OnEnter(other)
		Settle(0.8)
		check("W19l a held arrow is the one setting's it began on", db.levels == false and db.barHeight == 3, db.barHeight)
		other.over, row.over = false, true
		other:Run("OnLeave")
		row:Run("OnEnter")
		hand.keys.LEFT = true
		keys.scripts.OnKeyDown(keys, "LEFT")
		keys.scripts.OnEvent(keys, "PLAYER_REGEN_DISABLED")
		Settle(0.8)
		check("W19m and stops as combat starts", db.barHeight == 2, db.barHeight)
		keys:Run("OnEvent", "PLAYER_REGEN_ENABLED")
		hand.keys.RIGHT, hand.keys.LEFT, db.levels = nil, nil, levels
		window.Refresh()
	end
	Undo()
	Place(2)
	hand.keys.SHIFT = true
	check("W19f with Shift, Ctrl or Alt it is the game's", Key("RIGHT") == true and db.barHeight == 2)
	hand.keys.SHIFT = nil
	keys:Run("OnEvent", "PLAYER_REGEN_DISABLED")
	local fighting = keys.keyboard
	keys:Run("OnEvent", "PLAYER_REGEN_ENABLED")
	check("W19g in combat all of the keyboard is", fighting == false and keys.keyboard == true)
	row.over = false
	row:Run("OnLeave")
	check("W19h and once the mouse has left", keys.keyboard == false)
	env.InputUtil, env.GamepadMode = { IsGamepadUIEnabled = function() return true end }, { FrameControlsManager = {} }
	row.over = true
	row:Run("OnEnter")
	check("W19i and with the gamepad interface", keys.keyboard == false)

	-- What is changed from outside the window while it is open is one for Undo too.
	client.ready = true
	db.poiSize = db.poiSize + 1
	client.UpdatePresetName()
	local size, mix = db.poiSize, db.preset
	env.SlashCmdList.CLEANQUESTTRACKER("compact")
	Settle()
	local compact = db.preset
	check("W21 a layout set by a command can be undone, its name with it", mix == "custom" and compact == "compact" and Undo()
		and db.poiSize == size and db.preset == "custom", compact .. " " .. db.preset)
	do
		local pick
		local root = { CreateTitle = function() end, CreateButton = function(_, label, act)
			pick = label == client.LocaleName("deDE") and act or pick
		end }
		window.ZoneLanguageMenu(root, { k = "zoneLanguage", label = "Language" })
		local had = db.zoneLanguage
		pick()
		Settle()
		check("W21b and so can a language picked from its menu", db.zoneLanguage == "deDE" and Undo() and db.zoneLanguage == had, tostring(had))
	end

	-- Still.
	window.GoToPage(3)
	window.GoToPage(4)
	Settle()
	check("W20 nothing runs once all is still", not window.Motion.Busy())
end
