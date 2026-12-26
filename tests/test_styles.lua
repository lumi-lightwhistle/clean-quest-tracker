-- Quest icon styles and untracked marker styles (TrackerIcons.lua, Tracker.lua): saved values are checked against the
-- lists, every icon style has its art in Media, Clean's focused icon has its own colours, and a fainter name is darker
-- than a normal one.
local T, Q, F, check = TEST.T, TEST.Q, TEST.Q.Frame, TEST.check
local db = Q.db
local ROOT = rawget(_G, "CQT_ROOT") or "."
local saved = { poiStyle = db.poiStyle, markerStyle = db.markerStyle, untrackedMarker = db.untrackedMarker,
	colorUntracked = db.colorUntracked }

check("S1 a new player's icons and markers", Q.defaults.poiStyle == "game" and Q.defaults.markerStyle == "outline"
	and Q.defaults.untrackedMarker == true and Q.defaults.colorUntracked == "74c4ff")

local function Exists(name)
	local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
	if file then
		file:close()
		return true
	end
	return false
end
local missing = {}
for _, name in ipairs({ "PoiIcons", "PoiMarks", "PoiDiscFill", "PoiCompass", "PoiStones", "PoiWispMoon", "PoiLights", "PoiDot", "PoiEye", "PoiPill", "PoiPillHole" }) do
	if not Exists(name) then
		missing[#missing + 1] = name
	end
end
check("S2 every texture the styles and markers draw is in Media", #missing == 0, table.concat(missing, ", "))

local keys = {}
local theme = Q.ThemeKey()
for _, on in ipairs({ theme, "adventurer", "thunder", "darnassus" }) do
	Q.SetTheme(on)
	local before = Q.Get("poiStyle")
	keys[#keys + 1] = on .. ":"
	for _, style in ipairs(T.POI_STYLES) do
		Q.Set("poiStyle", style.key)
		keys[#keys + 1] = T.PoiStyle() == style.key and style.key or ("!" .. style.key)
	end
	Q.Set("poiStyle", before)
end
check("S3 every listed icon style is accepted, a theme's own in that theme only", table.concat(keys, " ") == theme
	.. ": game button glyph !compass !stones !wispmoon adventurer: game button glyph compass !stones !wispmoon"
	.. " thunder: game button glyph !compass stones !wispmoon darnassus: game button glyph !compass !stones wispmoon", table.concat(keys, " "))
for on, style in pairs({ adventurer = "compass", thunder = "stones", darnassus = "wispmoon" }) do
	Q.SetTheme(on)
	check("S3b which it starts with: " .. on, T.PoiStyle() == style and Q.Own("poiStyle") == style, T.PoiStyle())
	Q.Set("poiStyle", on == "thunder" and "horns" or "fullmoon")
	check("S3c and has again when the saved one isn't there any more: " .. on, T.PoiStyle() == style, T.PoiStyle())
	Q.Set("poiStyle", style)
end
Q.SetTheme(theme)
Q.Set("poiStyle", "sparkly")
check("S4 an unknown icon style falls back to Blizzard's", T.PoiStyle() == "game", T.PoiStyle())

-- Clean's focused icon: near-black dots on soft gold. The pool draws the same textures again for other quests and
-- styles, so each case is drawn right after Clean's and has to put the dots' colour back.
local snap = T.SnapToPixels
T.SnapToPixels = function(_, size) return size end -- there is no screen here
local art = T.NewPoiArt(CreateFrame("Frame"))
local ink, fill, glow, ring, disc
local grey = {} -- [texture] = whether its own colours are taken out, so that the blue shows
local function Hex(r, g, b)
	return ("%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
end
function art.glyph:SetVertexColor(r, g, b)
	ink = Hex(r, g, b)
end
function art.glow:SetVertexColor(r, g, b)
	glow = Hex(r, g, b)
end
function art.ring:SetVertexColor(r, g, b)
	ring = Hex(r, g, b)
end
function art.base:SetVertexColor(r, g, b)
	disc = Hex(r, g, b)
end
for _, texture in ipairs({ art.glyph, art.glow, art.ring, art.base }) do
	function texture:SetDesaturated(on)
		grey[self] = on
	end
end
function art.base:SetGradient(_, bottom, top)
	fill = Hex(top.r, top.g, top.b) .. " " .. Hex(bottom.r, bottom.g, bottom.b)
end
local WHITE, CLEAN, BROWN = "ffffff", "1a1005", "4a2a22"
local focused = { focused = true }
art:Draw("button", focused, 20)
check("S4b Clean's focused dots are near-black", ink == CLEAN, ink)
check("S4c on soft gold, in the game's glow", fill == "f2d67c d0a038" and glow == WHITE, fill .. " " .. glow)
local both, blue = { focused = true, untracked = true }, Q.defaults.colorUntracked
art:Draw("button", both, 20)
check("S4d a focused untracked quest's are dark blue, on blue, in a blue glow", ink == "101b42" and fill == "b1deff 5189b3" and glow == blue,
	ink .. " " .. fill .. " " .. glow)
check("S4d2 with a blue ring", ring == blue and grey[art.ring] and grey[art.glow], ring)
Q.Set("colorUntracked", "ff8000")
art:Draw("button", both, 20)
check("S4d4 all of it follows the Untracked quests colour", ink == "241200" and fill == "ffb870 b35a00" and glow == "ff8000" and ring == "ff8000",
	ink .. " " .. fill .. " " .. glow .. " " .. ring)
Q.Set("colorUntracked", saved.colorUntracked)
art:Draw("button", { focused = true, untracked = true, complete = true }, 20)
check("S4d3 and its ? is blue when finished", ink == blue, ink)
-- The game's own and Glyph only are all blue the same way: the game's own focused art greyed and tinted, and Glyph
-- only's dots the dark blue of Clean's.
for name, case in pairs({ ["Blizzard's"] = { "game", blue }, ["Glyph only"] = { "glyph", "101b42" } }) do
	for _, complete in ipairs({ false, true }) do
		art:Draw(case[1], focused, 20)
		art:Draw(case[1], { focused = true, untracked = true, complete = complete }, 20)
		local wanted = complete and blue or case[2]
		check(("S4i %s: a focused untracked quest is blue, glow too (finished: %s)"):format(name, tostring(complete)),
			ink == wanted and glow == blue and grey[art.glow] and grey[art.glyph], ink .. " " .. glow)
		check("S4i2 and so is Blizzard's disc: " .. name, case[1] ~= "game" or (disc == blue and grey[art.base]), disc)
		check("S4j and both are there: " .. name, art.glow:IsShown() and art.glyph:IsShown())
	end
end
for name, case in pairs({
	["Blizzard's"] = { "game", focused, WHITE },
	["Glyph only"] = { "glyph", focused, BROWN },
	["Clean, in progress"] = { "button", {}, WHITE },
	["Clean, finished and focused"] = { "button", { focused = true, complete = true }, WHITE },
	["Clean, untracked"] = { "button", { untracked = true }, blue },
}) do
	for _, before in ipairs({ focused, both }) do
		art:Draw("button", before, 20)
		art:Draw(case[1], case[2], 20)
		check("S4e Clean's colours stay in Clean: " .. name, ink == case[3], ink)
		check("S4g and their glow isn't blue: " .. name, not case[2].focused or glow == WHITE, glow)
		check("S4h nor left without its colours: " .. name, not case[2].focused or not (grey[art.glow] or grey[art.glyph]))
	end
end

-- A theme's own icon: gold dots and a "?", the same in every state, in something of the theme's. What each drawing shows, in the order of the
-- layers.
do
	local seen, light, layer, wide = {}, nil, nil, {}
	function art.hover:SetVertexColor(r, g, b, a)
		light = Hex(r, g, b) .. " " .. a
	end
	function art.hover:SetDrawLayer(name)
		layer = name
	end
	local shine -- the colour and strength of what lights up in it
	function art.shine:SetVertexColor(r, g, b, a)
		shine = Hex(r, g, b) .. " " .. a
	end
	for _, name in ipairs({ "glow", "base", "shine", "ring", "glyph", "hover" }) do
		local texture = art[name]
		function texture:SetTexture(file)
			seen[name] = file:match("(%a+)$")
		end
		function texture:SetAtlas()
			seen[name] = "game"
		end
		function texture:SetTexCoord(left, _, top)
			seen[name .. "Cell"] = left * 4 .. (name == "shine" and " " .. top * 2 or ({ "", "low", "mouse", "lowmouse" })[top * 4 + 1] or "?")
		end
		function texture:SetSize(width)
			wide[name] = width
		end
	end
	local function Seen(style, state)
		ink, fill, glow, ring, disc = nil, nil, nil, nil, nil
		art:Draw(style, state, 20)
		local parts = {}
		for _, name in ipairs({ "glow", "base", "ring", "glyph" }) do
			parts[#parts + 1] = art[name]:IsShown() and seen[name] .. (seen[name] ~= "game" and seen[name .. "Cell"] or "") or "-"
		end
		return table.concat(parts, " ")
	end
	local done, doneFocused = { complete = true }, { focused = true, complete = true }
	for style, own in pairs({ compass = { "PoiCompass", "ffd18f 0.42" }, stones = { "PoiStones", "ccedde 0.42" },
		wispmoon = { "PoiWispMoon", "a3fff2 0.42" } }) do
		local cells = { Seen(style, {}), Seen(style, focused), Seen(style, done), Seen(style, doneFocused) }
		local wanted = ("- %s0 - PoiMarks1; - %s1 - PoiMarks1; - %s2 - PoiMarks3; - %s3 - PoiMarks3"):gsub("%%s", own[1])
		check("S12 a picture for each of its four states, with no light of the game's: " .. style, table.concat(cells, "; ") == wanted, table.concat(cells, "; "))
		local marks = {}
		for _, state in ipairs({ {}, focused, done, doneFocused }) do
			Seen(style, state)
			marks[#marks + 1] = ink .. " " .. wide.glyph .. " " .. disc .. " " .. tostring(grey[art.glyph] or grey[art.base])
		end
		local dots, turnIn = "ffffff " .. wide.base .. " ffffff false", "ffffff " .. wide.base + 2 * T.SnapToPixels(art, wide.base * 0.06) .. " ffffff false"
		check("S12b its dots and ? are as big and as bright, focused or not, on the middle of what is round them, the ? a little larger: " .. style,
			marks[1] == dots and marks[2] == dots and marks[3] == turnIn and marks[4] == turnIn, table.concat(marks, ", ") .. " / " .. dots .. ", " .. turnIn)
		check("S12c untracked, the same in blue: " .. style, Seen(style, { untracked = true }) == ("- %s0low - PoiMarks1"):format(own[1]) and ink == blue
			and disc == blue and grey[art.glyph] and Seen(style, both) == ("- %s1low - PoiMarks1"):format(own[1]) and ink == blue and disc == blue)

		-- An untracked one you focus, or point at: all blue but for what lights up, which has its own colours, in full.
		local lights = {}
		for i = 0, 3 do
			shine = nil
			Seen(style, { focused = i % 2 == 1, untracked = true, complete = i > 1 })
			art:SetHover(i % 2 == 0)
			lights[#lights + 1] = art.shine:IsShown() and seen.shine .. seen.shineCell .. " " .. shine .. " " .. tostring(wide.shine == wide.base)
				.. " " .. tostring(grey[art.shine]) or "-"
		end
		art:SetHover(false)
		Seen(style, { untracked = true })
		art:SetHover(true)
		art:SetHover(false)
		lights[#lights + 1] = tostring(art.shine:IsShown())
		local lit = ("PoiLights" .. ({ compass = 0, stones = 1, wispmoon = 2 })[style] .. " %d ffffff 1 true nil, "):rep(4):format(1, 0, 1, 0)
		check("S12d its light keeps its own colours there, and goes with the mouse: " .. style, table.concat(lights, ", ") == lit .. "false", table.concat(lights, ", "))
		local others = {}
		for _, case in ipairs({ { style, {} }, { style, focused }, { style, doneFocused }, { style, { untracked = true } }, { "button", both }, { "game", both } }) do
			Seen(style, both)
			Seen(case[1], case[2])
			local plain = art.shine:IsShown()
			art:SetHover(true)
			others[#others + 1] = (plain or art.shine:IsShown() and (case[1] ~= style or not case[2].untracked)) and case[1] or nil
			art:SetHover(false)
		end
		check("S12e and is only laid over that one: " .. style, #others == 0, table.concat(others, ", "))

		-- Under the mouse: a soft light behind it, and the game's own highlight over every other icon, whatever was drawn before it.
		Seen(style, focused)
		local plain = light .. " " .. layer .. " " .. seen.hover
		Seen(style, { untracked = true })
		check("S13 a soft light behind the icon under the mouse: " .. style, plain == own[2] .. " BACKGROUND BackdropGlow"
			and light .. " " .. layer == own[2] .. " BACKGROUND", plain .. ", untracked " .. light)
		for _, other in ipairs({ "game", "button", "glyph" }) do
			Seen(style, both)
			Seen(other, both)
			check("S13b and the game's highlight as it was on " .. other .. " after " .. style, light .. " " .. layer .. " " .. seen.hover == "ffffff 1 OVERLAY game"
				and not grey[art.hover], light .. " " .. layer)
		end

		-- Pressed: what is round the marks sinks, and they stay.
		Seen(style, {})
		local round, marksWide = wide.base, wide.glyph
		art:SetPressed(true)
		local pressed = wide.base < round and disc == "cccccc" and wide.glyph == marksWide and ink == WHITE
		art:SetPressed(false)
		check("S13d it sinks under the pressed mouse, and comes up again: " .. style, pressed and wide.base == round and disc == WHITE)
	end
	-- A theme's own has a look for under the mouse, tracked or not; the others' pictures stay. Each is drawn again only when that changes.
	for style, own in pairs({ compass = true, stones = true, wispmoon = true, button = false }) do
		local looks, times = {}, 0
		for _, state in ipairs({ {}, done, { untracked = true } }) do
			Seen(style, state)
			local rest, plain = seen.baseCell, art.base.SetTexture
			function art.base.SetTexture(...)
				times = times + 1
				return plain(...)
			end
			art:SetHover(true)
			art:SetHover(true)
			local over = seen.baseCell
			art:Draw(style, state, 20) -- the list is drawn again with the mouse still there
			art:SetHover(true)
			local still = seen.baseCell
			art:SetHover(false)
			art:SetHover(false)
			art.base.SetTexture = plain
			looks[#looks + 1] = rest .. ">" .. over .. ">" .. still .. ">" .. seen.baseCell
		end
		local wanted = own and "0>0mouse>0mouse>0; 2>2mouse>2mouse>2; 0low>0lowmouse>0lowmouse>0low" or nil
		looks = table.concat(looks, "; ")
		check("S13g what is round the marks under the mouse: " .. style, times == (own and 9 or 3) and (not own and not looks:find("mouse") or looks == wanted), looks .. " " .. times)
	end
	-- Clean's are wider than its ring by as many pixels on one side as on the other, so they are on its middle at every size and scale.
	local unsnapped, uneven = T.SnapToPixels, {}
	for _, perUnit in ipairs({ 0.71, 1, 1.42, 1.8, 2.3 }) do
		T.SnapToPixels = function(_, size)
			return math.floor(size * perUnit + 0.5) / perUnit
		end
		for size = 10, 25 do
			art:Draw("button", {}, size)
			local more = (wide.glyph - wide.ring) * perUnit
			if more < 0 or math.abs(more / 2 - math.floor(more / 2 + 0.5)) > 0.001 then
				uneven[#uneven + 1] = size .. " at " .. perUnit
			end
		end
	end
	T.SnapToPixels = unsnapped
	check("S13f Clean's marks are on the middle of its ring", #uneven == 0, table.concat(uneven, ", "))
	Seen("button", {})
	art:SetPressed(true)
	check("S13e the others stay as they are", seen.base == "PoiDiscFill")
	art:SetPressed(false)
	local hidden = art.hover:IsShown()
	art:SetHover(true)
	check("S13c which is there only under the mouse", not hidden and art.hover:IsShown())
	art:SetHover(false)

	local SAGE, TEAL = "bccb9c 86a67e", "0a3a3c"
	Q.SetTheme("thunder")
	check("S12g Clean is sage in Thunder Bluff, with the game's own light", Seen("button", focused) == "game PoiDiscFill0 PoiIcons0 PoiMarks2" and fill == SAGE
		and ink == TEAL and glow == WHITE, fill)
	check("S12h and Glyph only as everywhere", Seen("glyph", focused) == "game - - PoiIcons2" and ink == BROWN and glow == WHITE)
	check("S12i Blizzard's too", Seen("game", focused) == "game game - game" and ink == WHITE and not grey[art.base])
	for _, on in ipairs({ "adventurer", "darnassus" }) do
		Q.SetTheme(on)
		check("S12j Clean is the soft gold in " .. on, Seen("button", focused) == "game PoiDiscFill0 PoiIcons0 PoiMarks2" and fill == "f2d67c d0a038" and ink == CLEAN)
	end
	Q.SetTheme(theme)
end

-- An icon that goes further than the game's own, as the themes' own do: the light on the quest you focus, the outline under the mouse and
-- the gaps between quests make room for it, and no row moves for it at either preset's size.
do
	local usual = { hover = Q.Get("questHover") }
	local KEYS = { "fontSize", "zoneSize", "questGap", "zoneGap", "poiSize" }
	for _, key in ipairs(KEYS) do
		usual[key] = db[key]
	end
	local OWN = { compass = "adventurer", stones = "thunder", wispmoon = "darnassus" }
	local PICTURES = { compass = "PoiCompass", stones = "PoiStones", wispmoon = "PoiWispMoon" }

	local scale -- how wide their pictures are drawn beside the game's, which is 32 in a button of 20
	function art.base:SetSize(width)
		scale = width / 32
	end
	art:Draw("compass", {}, 20)
	art.base.SetSize = nil
	local function Tall(bytes) -- how many rows of texels a picture has
		return bytes:byte(15) + bytes:byte(16) * 256
	end
	-- How far one's picture goes from its centre, up or down (or its solid part to its right), in 64ths of the icon's width: a focused one's, or one
	-- that isn't. `mouse`: the one it has under the mouse, in the third of four rows.
	local function Reach(name, cell, right, mouse)
		local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
		local bytes = file:read("*a")
		file:close()
		local most, bottom = 0, Tall(bytes) - 1 - (mouse and 128 or 0)
		for y = 0, 63 do
			for x = 0, 63 do
				if bytes:byte(18 + ((bottom - y) * 256 + cell * 64 + x) * 4 + 4) > (right and 160 or 59) then
					most = math.max(most, right and x + 1 - 32 or math.abs(y + 0.5 - 32) + 0.5)
				end
			end
		end
		return most * scale
	end
	-- How far across what is round the marks is, in the units of the game's button: as far as it is solid on its way out from the middle, by the
	-- half of all directions where that is least, so that points don't count.
	local function Across(name)
		local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
		local bytes = file:read("*a")
		file:close()
		local bottom, far = Tall(bytes) - 1, {}
		for turn = 0, 71 do
			local x, y, out = math.cos(math.rad(turn * 5)), math.sin(math.rad(turn * 5)), 31
			while bytes:byte(18 + ((bottom - math.floor(32 + y * out)) * 256 + math.floor(32 + x * out)) * 4 + 4) < 128 do
				out = out - 0.25
			end
			far[#far + 1] = out
		end
		table.sort(far)
		return 2 * far[#far / 2] / 64 * 32 * scale
	end
	-- What lights up, laid over an untracked quest's blue, is as bright and of the same colour as on any other quest.
	for style, cell in pairs({ compass = 0, stones = 1, wispmoon = 2 }) do
		local files = {}
		for _, name in ipairs({ PICTURES[style], "PoiLights" }) do
			local file = io.open(ROOT .. "/Media/" .. name .. ".tga", "rb")
			files[#files + 1] = file:read("*a")
			file:close()
		end
		-- How many of its texels show, and how far off the whole icon's are, of 255: that has to be this light over something, as far as it lets that through.
		for _, mouse in ipairs({ false, true }) do
			local shown, off = 0, 0
			for y = 0, 63 do
				for x = 0, 63 do
					local light = 18 + ((127 - (mouse and 64 or 0) - y) * 256 + cell * 64 + x) * 4
					local whole = 18 + ((255 - (mouse and 128 or 0) - y) * 256 + (mouse and 0 or 64) + x) * 4
					local lit, all = files[2]:byte(light + 4), files[1]:byte(whole + 4)
					if lit > 59 then
						shown = shown + 1
						for i = 1, 3 do
							local least, is = files[2]:byte(light + i) * lit / 255, files[1]:byte(whole + i) * all / 255
							off = off + math.max(0, least - is, is - least - (255 - lit)) / 3
						end
					end
				end
			end
			check("S14q it is the light a tracked quest has: " .. style .. (mouse and ", under the mouse" or ""), shown > (mouse and 50 or 150) and off / shown < 2,
				shown .. " " .. off / shown)
		end
	end
	local drawn = {} -- the furthest of the two that are focused, and of the two that aren't
	for style, on in pairs(OWN) do
		Q.SetTheme(on)
		Q.Set("poiStyle", style)
		local name = PICTURES[style]
		drawn[style] = { reach = math.max(Reach(name, 1), Reach(name, 3)),
			rest = math.max(Reach(name, 0), Reach(name, 2), Reach(name, 0, false, true), Reach(name, 2, false, true)) }
		local reach, says = drawn[style].reach, T.PoiReach(64)
		local across = Across(name)
		check("S14r what is round its marks is as big as the game's own ring: " .. style, math.abs(across - 19.4) < 2, across .. " of 19.4")
		check("S14 it goes as far as it says, but for its soft edge: " .. style, reach <= says + 1 and reach > says - 1, reach .. " of " .. says)
	end
	for _, style in ipairs({ "game", "button", "glyph" }) do
		Q.Set("poiStyle", style)
		local above, below = T.PoiPast(7, 14)
		check("S14b the others need no room: " .. style, T.PoiReach() == nil and above == 0 and below == 0)
	end

	local moved, touching, tight, close = {}, {}, {}, {}
	for style, on in pairs(OWN) do
		Q.SetTheme(on)
		for name, preset in pairs(Q.PRESETS) do
			for _, key in ipairs(KEYS) do
				Q.Set(key, preset[key])
			end
			Q.Set("poiStyle", "button")
			local plain = F.ThemeSpacing()
			Q.Set("poiStyle", style)
			local spaced = F.ThemeSpacing()
			if spaced.quest ~= plain.quest or spaced.zone ~= plain.zone or spaced.band ~= plain.band then
				moved[#moved + 1] = name .. " " .. style
			end
			for size = 16, 40 do
				Q.Set("poiSize", size)
				local line = Q.Get("fontSize")
				local gap, above, below = F.ThemeSpacing(), T.PoiPast(line / 2, line)
				if above + 2 > gap.quest or above > gap.zone or below > gap.quest then -- 2: the outline of the mouse, under the quest above
					touching[#touching + 1] = name .. " " .. style .. " " .. size
				end
				local room = math.max(line + gap.quest, gap.apart)
				if (drawn[style].reach + drawn[style].rest) / 64 * size + 1 > room then
					close[#close + 1] = name .. " " .. style .. " " .. size
				end
				if math.max(3, above) + line / 2 < T.PoiReach() + 0.5 or math.max(3, below) + line / 2 < T.PoiReach() + 0.5 then
					tight[#tight + 1] = name .. " " .. style .. " " .. size
				end
			end
		end
	end
	check("S14c a theme's gaps are the same whatever the icons are, at either preset", #moved == 0, table.concat(moved, ", "))
	check("S14d at any size the light stays off the quests beside it, and off the outline of the mouse", #touching == 0, table.concat(touching, ", "))
	check("S14j two quests of one line have room for both icons, one focused and one with the outline round it", #close == 0, table.concat(close, ", "))
	check("S14e and has all of it inside, with some to spare", #tight == 0, table.concat(tight, ", "))
	-- A title starts T.POI_GAP past the button, which is 20 of the 32 units its size is for: clear of a focused icon at any size.
	local over, before_ = {}, { Q.ThemeKey(), Q.Get("poiStyle"), Q.Get("poiSize") }
	for style, on in pairs(OWN) do
		Q.SetTheme(on)
		Q.Set("poiStyle", style)
		local wide = math.max(Reach(PICTURES[style], 1, true), Reach(PICTURES[style], 3, true))
		for size = 16, 40 do
			Q.Set("poiSize", size)
			if wide / 64 * size + 1 > size * 20 / 32 / 2 + T.POI_GAP then
				over[#over + 1] = style .. " " .. size
			end
		end
	end
	check("S14n a focused icon stops short of its title at any size", #over == 0, table.concat(over, ", "))
	Q.SetTheme(before_[1])
	Q.Set("poiStyle", before_[2])
	Q.Set("poiSize", before_[3])
	local tall, below = T.PoiPast(7, 60)
	check("S14f a quest with goals needs more only over its title", tall > 0 and below == 0, tall .. " " .. below)

	-- Where the light and the outline end, over and under the quest.
	local function Ends(frame)
		local ends = {}
		function frame:SetPoint(point, _, _, x, y)
			ends[point] = { x, y }
		end
		return ends
	end
	local quest = CreateFrame("Frame")
	quest.HeaderText = CreateFrame("FontString")
	quest.offsetX = 0
	function quest:GetFrameLevel() return 5 end
	function quest:GetHeight() return 14 end
	function quest.HeaderText:GetStringHeight() return 14 end
	function quest.HeaderText:GetNumLines() return 1 end
	Q.SetTheme("thunder")
	Q.Set("questHover", "card")
	Q.Set("poiSize", 24)
	T.ShowHover(quest)
	local outline = Ends(quest.qcHover)
	T.FitHover(quest)
	local usually = outline.TOPLEFT[2]
	quest.poiIsSuperTracked = true
	T.FitHover(quest) -- focused with the mouse on it
	local above = T.PoiPastBlock(quest)
	check("S14g the outline under the mouse has the stones in it, just inside the light", outline.TOPLEFT[2] < above
		and outline.TOPLEFT[2] + 7 > T.PoiReach() and outline.BOTTOMRIGHT[2] == -outline.TOPLEFT[2], usually .. " " .. outline.TOPLEFT[2])
	check("S14k and as they are at rest, with the title in its middle", usually + 7 > drawn.stones.rest / 64 * 24 + 0.5 and usually < outline.TOPLEFT[2]
		and T.PoiOutline(quest) == select(2, T.PoiOutline(quest)), usually)
	Q.Set("poiStyle", "button")
	T.FitHover(quest)
	check("S14h and round the others goes as far as there is room", outline.TOPLEFT[1] == 1 and outline.TOPLEFT[2] == T.HoverReach()
		and outline.BOTTOMRIGHT[2] == -T.HoverReach(), outline.TOPLEFT[2])
	T.DropHover(quest)
	outline.TOPLEFT = nil
	T.FitHover(quest)
	check("S14i nothing is laid out for a quest the mouse isn't on", outline.TOPLEFT == nil)

	for on, style in pairs({ adventurer = "compass", thunder = "stones", darnassus = "wispmoon" }) do
		Q.SetTheme(on)
		Q.Set("poiStyle", style)
	end
	Q.SetTheme(theme)
	Q.Set("questHover", usual.hover)
	for _, key in ipairs(KEYS) do
		db[key] = usual[key]
	end
end

-- Blizzard's own icon is never touched on a tracked quest, and it comes back as it was once a quest is tracked again.
local function Part(alpha)
	return { alpha = alpha, GetAlpha = function(self) return self.alpha end, SetAlpha = function(self, to) self.alpha = to end }
end
local button, ringPart, dotsPart = CreateFrame("Button"), Part(1), Part(0.8)
button.UpdateButtonStyle, button.AddAnim = function() end, false
function button:GetRegions() return ringPart end
function button:GetChildren() return dotsPart end
function button:IsMouseOver() return false end
function button:GetFrameLevel() return 1 end
function button:GetWidth() return 20 end
local block = { poiIsSuperTracked = true }
db.poiStyle = "game"
T.DressPoi(block, button)
check("S4k a focused tracked quest keeps Blizzard's own icon", button.qcArt == nil and ringPart.alpha == 1 and dotsPart.alpha == 0.8)
local plainHook = hooksecurefunc
hooksecurefunc = function(on, name, after) -- the stub's does nothing; the restyle below needs the real thing
	local original = on[name]
	on[name] = function(...)
		original(...)
		after(...)
	end
end
block.qcUntracked = true
T.DressPoi(block, button)
hooksecurefunc = plainHook
check("S4l a focused untracked one has the blue in its place", button.qcArt and button.qcArt:IsShown() and ringPart.alpha == 0 and dotsPart.alpha == 0)
ringPart.alpha = 1 -- the game restyles the button and shows its art again
button:UpdateButtonStyle()
check("S4l2 and still has after the game restyles the button", ringPart.alpha == 0, ringPart.alpha)
block.qcUntracked = nil
T.DressPoi(block, button)
check("S4m and Blizzard's own is back once it is tracked", not button.qcArt:IsShown() and ringPart.alpha == 1 and dotsPart.alpha == 0.8)
T.SnapToPixels = snap

db.untrackedMarker = true
keys = {}
for _, style in ipairs(T.MARKER_STYLES) do
	db.markerStyle = style.key
	keys[#keys + 1] = T.MarkerStyle() == style.key and style.key or ("!" .. style.key)
end
check("S5 every listed marker style is accepted", table.concat(keys, " ") == "outline dot eye dim", table.concat(keys, " "))
db.markerStyle = "edgebar"
check("S6 an unknown marker style falls back to the word", T.MarkerStyle() == "outline", T.MarkerStyle())
db.untrackedMarker = false
check("S7 no marker while the marker is off", T.MarkerStyle() == nil, T.MarkerStyle())
check("S7b the style still reads back while it is off", T.MarkerStyle(true) == "outline", T.MarkerStyle(true))

local dim = T.DimTitle({ r = 1, g = 0.5, b = 0 })
check("S8 a fainter name is darker in every channel", dim.r < 1 and dim.g < 0.5 and dim.b == 0)

-- A player can hide objectives on the world map and still click the tracker's icons, or do the reverse.
local getCVarBool, showFocusIcons = GetCVarBool, Q.Get("showFocusIcons")
check("S9 tracker icons default to on even with map objectives hidden", showFocusIcons == true)
for _, mapOn in ipairs({ false, true }) do
	GetCVarBool = function(key)
		if key == "questPOI" then
			return mapOn
		end
		return getCVarBool(key)
	end
	Q.Set("showFocusIcons", true)
	check("S10 tracker reserves room for icons", T.PoiShown() and T.QuestOffset(true) == T.PoiRoom() + Q.Get("poiIndent"), mapOn)
	Q.Set("showFocusIcons", false)
	check("S11 tracker uses the plain indent", not T.PoiShown() and T.QuestOffset(true) == T.ZONE_OFFSET_X + Q.Get("indent"), mapOn)
end
GetCVarBool = getCVarBool
Q.Set("showFocusIcons", showFocusIcons)

for key, value in pairs(saved) do
	Q.Set(key, value)
end

------------------------------------------------------------------------------------------------------------------------
-- The party badge: every style with the little person, and with the word Party in its place
------------------------------------------------------------------------------------------------------------------------
do
	local Window = dofile((rawget(_G, "CQT_ROOT") or ".") .. "/tests/window.lua")
	local W = Window({ schema = TEST.Q.SCHEMA, partyStyle = "icon" })
	local P, db = W.client.Party, W.client.db
	local badge, wrong, widths = P.CreatePreview(W.env.UIParent), {}, {}
	for _, kind in ipairs({ "icon", "text" }) do
		W.client.Set("partyStyle", kind)
		for _, style in ipairs(P.STYLES) do
			badge:ShowStyle(style.key)
			local lead, other = kind == "text" and badge.word or badge.icon, kind == "text" and badge.icon or badge.word
			local dark = style.key == "solid"
			widths[kind .. badge:GetWidth()] = true
			widths[kind] = badge:GetWidth()
			if not lead:IsShown() or other:IsShown() or badge.label.text ~= "1" or badge.block:IsShown() ~= (style.key == "split")
				or badge.label.shadow[4] ~= (dark and 0 or 1)
				or kind == "text" and (lead.text ~= "Party" or lead.shadow[4] ~= ((dark or style.key == "split") and 0 or 1)) then
				wrong[#wrong + 1] = kind .. " " .. style.key
			end
		end
	end
	local kinds = 0
	for _ in pairs(widths) do
		kinds = kinds + 1
	end
	check("P1 each style has the person or the word, the number, and no shadow under dark letters", #wrong == 0, table.concat(wrong, ", "))
	check("P2 going from one style to another never moves a quest's name", kinds == 4 and widths.text > widths.icon, kinds)

	-- Its size is a share of the quest's name.
	local text, off, last = db.fontSize, {}, 0
	for _, kind in ipairs({ "icon", "text" }) do
		W.client.Set("partyStyle", kind)
		last = 0
		for size = 10, 20 do
			W.client.Set("fontSize", size)
			badge:ShowStyle("pill")
			local tall = P.BadgeHeight()
			if tall <= last or tall < badge.label.font[2] + (kind == "text" and 2.5 or 1) or tall > 1.3 * size or badge.label.font[2] < 9
				or math.abs(badge:GetHeight() - tall) > 0.51 or badge:GetWidth() < tall then
				off[#off + 1] = kind .. size
			end
			last = tall
		end
	end
	check("P3 the badge grows with the quest's name, holds its number and stays about as tall as the name", #off == 0, table.concat(off, ", "))
	W.client.Set("fontSize", 13)
	W.client.Set("questGap", 6)
	check("P4 and makes no row of one line much taller", P.MinRow() < 13 and P.MinRow() + 6 >= P.BadgeHeight() + 3, P.MinRow())

	-- On the middle of the name, on whole pixels, also after its quest has moved.
	local top, places = 500.3, 0
	local block = W.env.CreateFrame("Frame", nil, W.env.UIParent)
	block.id, block.HeaderText = 7, { GetStringHeight = function() return 26 end, GetNumLines = function() return 2 end }
	function block:GetRight() return 300.2 end
	function block:GetTop() return top end
	P.Attach(block, { {} }, 2, -4)
	local x, y
	function block.qcBadge:SetPoint(_, _, _, across, up)
		x, y, places = across, up, places + 1
	end
	P.Place(block)
	local still = places
	top = 480.8
	P.Place(block)
	local pixel = W.client.Tracker.PixelsPerUnit(block.qcBadge)
	local function Whole(value)
		return math.abs(value * pixel - math.floor(value * pixel + 0.5)) < 0.001
	end
	local middle = block.qcBadge:GetHeight() / 2 - y -- under the top of the quest
	check("P5 a badge is level with the first line of the name, on whole pixels, and placed again only once its quest has moved",
		still == 0 and places == 1 and Whole(300.2 + x) and Whole(top + y) and math.abs(middle - P.Middle(block.HeaderText)) <= 0.51 / pixel and middle < 6.5,
		still .. " " .. places .. " " .. middle)
	-- Another scale moves no quest and draws none again.
	local scale = 0.7
	block.qcBadge.GetEffectiveScale = function() return scale end
	P.Place(block)
	pixel = W.client.Tracker.PixelsPerUnit(block.qcBadge)
	check("P6 and after another scale its size is whole pixels again too", places == 2 and Whole(block.qcBadge:GetHeight()) and Whole(block.qcBadge:GetWidth())
		and Whole(top + y), places .. " " .. block.qcBadge:GetHeight() * pixel)
	P.Detach(block)
	W.client.Set("fontSize", text)
end

------------------------------------------------------------------------------------------------------------------------
-- How far the light under the mouse goes past a quest
------------------------------------------------------------------------------------------------------------------------
do
	local on, usual, wrong = Q.ThemeKey(), {}, {}
	local KEYS = { "questGap", "zoneGap", "fontSize", "poiSize", "poiStyle" }
	local function Reach(look, quests, zones, size)
		Q.SetTheme(look)
		usual[look or "none"] = usual[look or "none"] or { Q.Get(KEYS[1]), Q.Get(KEYS[2]), Q.Get(KEYS[3]), Q.Get(KEYS[4]), Q.Get(KEYS[5]) }
		Q.Set("questGap", quests)
		Q.Set("zoneGap", zones)
		Q.Set("fontSize", 13)
		Q.Set("poiSize", size or 24)
		return T.HoverReach()
	end
	local function Expect(name, reach, wanted)
		if math.abs(reach - wanted) > 0.01 then
			wrong[#wrong + 1] = name .. " " .. reach
		end
	end
	for _, case in ipairs({ { 0, 10, 2 }, { 2, 6, 2 }, { 4, 10, 2 }, { 6, 10, 3 }, { 20, 10, 6 }, { 20, 4, 2 }, { 20, 0, 2 } }) do
		Expect("Original " .. case[1] .. "/" .. case[2], Reach("original", case[1], case[2]), case[3])
	end
	local grouping = Q.db.grouping
	Q.db.grouping = false
	Expect("Original, not by zone", Reach("original", 20, 4), 6)
	Q.db.grouping = grouping
	for _, case in ipairs({ { 0, 10, 3 }, { 2, 6, 4 }, { 4, 10, 5 }, { 6, 10, 6 }, { 20, 10, 6 }, { 20, 0, 2 } }) do
		Expect("Framed " .. case[1] .. "/" .. case[2], Reach("framed", case[1], case[2]), case[3])
	end
	check("H1 the light goes halfway to the next quest, 2 to 6 units, and stays off the zones' names", #wrong == 0, table.concat(wrong, ", "))
	wrong = {}
	for look, style in pairs({ adventurer = "compass", thunder = "stones", darnassus = "wispmoon" }) do
		for _, quests in ipairs({ 0, 2, 4, 6, 12, 20 }) do
			for _, size in ipairs({ 16, 20, 24, 32 }) do
				Reach(look, quests, 10, size)
				Q.Set("poiStyle", style)
				local reach = T.HoverReach()
				if reach < 2 or reach > 6 or reach + T.PoiPast(7, 14) > Q.Frame.ThemeSpacing().quest + 0.01 then
					wrong[#wrong + 1] = look .. " " .. quests .. " " .. size .. ": " .. reach
				end
			end
		end
	end
	check("H2 and off a theme's own icon beside the next quest while that is focused", #wrong == 0, table.concat(wrong, ", "))
	for look, values in pairs(usual) do
		Q.SetTheme(look ~= "none" and look or nil)
		for index, key in ipairs(KEYS) do
			Q.Set(key, values[index])
		end
	end
	Q.SetTheme(on)
end
