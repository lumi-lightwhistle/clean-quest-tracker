-- The settings window's pages (OptionsPages.lua) and its search (OptionsSearch.lua): every setting is there once, links
-- and "Needs" lead to settings that exist, and typing finds what it should.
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
			if spec[1] ~= "inset" and spec[1] ~= "notice" then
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
		if group.also and (group[2] or group.button) then
			wrong[#wrong + 1] = group[1] .. " has links and something else beside its label"
		end
	end
end
check("O3 the links beside a section lead to other pages", #wrong == 0 and links > 10, table.concat(wrong, ", "))

local movement = specs.backgroundSpeed
local savedTheme, savedThemed, led = Q.db.theme, Q.db.themeBackground, {}
Q.db.themeBackground = "still"
for _, theme in ipairs({ "original", "moonglow" }) do
	Q.db.theme = theme
	led[#led + 1] = movement.needs[2]()
end
Q.db.theme, Q.db.themeBackground = savedTheme, savedThemed
check("O4 Background movement leads to the pictures of the look in use", specs[led[1]] and specs[led[2]]
	and led[1] ~= led[2] and led[2] == "themeBackground", table.concat(led, ", "))

------------------------------------------------------------------------------------------------------------------------
-- The search
------------------------------------------------------------------------------------------------------------------------
local function Found(spec)
	return spec.find or O.NameOf(spec)
end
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
	local name = Found(spec)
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
check("O6b with where they are", card.spec.k == "themeBackground" and card.choice ~= nil
	and table.concat(card.path, " > ") == "Theme & background > Night backgrounds", table.concat(card.path, " > "))
check("O7 other words for a setting", Find("opacity") == "Background darkness" and Find("dungeon") == "Show quest type"
	and Find("outline", 3) == "Outline, Text edge, Border" and Find("shadow", 3) == "Deep shadow, Text edge",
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
		GetFont = function() return "font", 12, "" end,
		GetParent = function(self) return self.parent end,
		SetParent = function(self, to) self.parent = to end,
		GetEffectiveScale = function() return 1 end,
	}
	for _, name in ipairs({ "GetWidth", "GetHeight", "GetStringWidth", "GetStringHeight", "GetWrappedWidth",
		"GetVerticalScroll", "GetFrameLevel" }) do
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
do
	local client, env = TEST.Client({ bars = true }, function() end)
	local window = client.Options
	made, env.UISpecialFrames = {}, {}
	env.GetPhysicalScreenSize = function() return 1920, 1080 end
	env.CreateFrame = function(kind, _, parent)
		local frame = Stub(kind, parent)
		frame.SetHeight = function(self, height) self.height = height end
		frame.SetSize = function(self, _, height) self.height = height end
		frame.GetHeight = function(self) return self.height or 100 end
		return frame
	end
	local jump -- how far down the page it was last scrolled to
	local tween = client.Motion.Tween
	client.Motion.Tween = function(key, from, to, ...)
		jump = key:find("[Ss]croll") and to or jump
		return tween(key, from, to, ...)
	end
	-- The pages built so far, and which of them show: "1 3|3".
	local function Pages()
		local built, shown = {}, {}
		for _, frame in ipairs(made) do
			if frame.rowIndex then -- only pages have it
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
		sections = sections + (titled > 1 and titled or 0)
	end
	check("O17b but the side column knows every page's sections", links == sections and links > 10,
		links .. " of " .. sections)
	window.GoToPage(#window.PAGES)
	check("O18 a page past ones not built yet: it alone shows", Pages() == "1 7|7", Pages())
	window.GoToPage(1)
	window.GoToPage(7)
	check("O18b and is built once", Pages() == "1 7|7", Pages())
	window.GoTo("barStyle")
	check("O19 going to a setting builds its page", Pages() == "1 4 7|4", Pages())
	-- The page whose setting is lit, and what is lit there.
	local function Lit()
		for _, frame in ipairs(made) do
			if frame.turn and frame.shown then
				local at = frame.parent
				while at and not at.rowIndex do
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
		if frame.key == "bars" and frame.parent.shown and not frame.parent.rowIndex then -- not a section's own link
			needs = frame
		end
	end
	check("O20 a page built later shows the settings as they are by then", Pages() == "1 4 5 7|5" and needs ~= nil, Pages())
	needs:Run("OnClick")
	check("O20b and what it needs leads to another page", Lit() == 4, tostring(Lit()))
	-- The section lit in the side column.
	local function Section()
		for _, frame in ipairs(made) do
			for _, link in ipairs(frame.accent and frame.accent.shown and frame.links or {}) do
				if link.tick.shown then
					return link.section.title
				end
			end
		end
	end
	local lost, wrong, up, seen = {}, {}, {}, {}
	for index, page in ipairs(window.PAGES) do
		local last = 0
		for _, group in ipairs(page.groups) do
			for _, spec in ipairs(group[3]) do
				if spec.k then
					window.GoTo(spec.k)
					local at, row = Lit()
					lost[#lost + 1] = (at ~= index or seen[row]) and spec.k or nil
					seen[row or 0] = true
					wrong[#wrong + 1] = Section() and Section() ~= group[1] and spec.k or nil
					up[#up + 1] = jump < last and spec.k or nil
					last = jump
				end
			end
		end
		up[#up + 1] = last == 0 and #page.groups > 1 and page.name or nil
	end
	check("O21 every setting can be gone to, each its own row", #lost == 0 and Pages() == "1 2 3 4 5 6 7|7",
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
			short[#short + 1] = jump <= last and link.section.title or nil
			last = jump
		end
	end
	check("O22 a section's link goes to where it starts", #short == 0, table.concat(short, " "))
end
