-- Framed's own title styles (UI/FramedTitle.lua): each fills its place once with no gap, at any size and border; the point is there
-- when it should be; and no other module has any of it.
local Q, F, T, check = TEST.Q, TEST.Q.Frame, TEST.T, TEST.check
local theme, themes, pixels = Q.db.theme, Q.db.themes, T.PixelsPerUnit
Q.db.themes = {}
T.PixelsPerUnit = function() return 1.783 end

-- A frame that keeps what is drawn on it.
local function Canvas()
	local canvas = CreateFrame("Frame")
	canvas.pictures, canvas.masks = {}, {}
	function canvas:GetFrameLevel() return 1 end
	function canvas:CreateTexture()
		local picture = CreateFrame("Texture")
		function picture:SetTexture(file) self.file = file end
		function picture:SetColorTexture() self.file = "colour" end
		function picture:SetDrawLayer(layer, sublevel) self.layer, self.sublevel = layer, sublevel end
		function picture:SetPoint(_, _, _, x, y) self.x, self.y = x, -y end
		function picture:SetSize(width, height) self.width, self.height = width, height end
		self.pictures[#self.pictures + 1] = picture
		return picture
	end
	function canvas:CreateMaskTexture()
		self.masks[#self.masks + 1] = CreateFrame("MaskTexture")
		return self.masks[#self.masks]
	end
	return canvas
end

-- What of a canvas shows as a fill (its ground, with the pass that makes the stone lighter left out), and whether two of them lie over each other.
local function Ground(canvas)
	local area, twice, left, right, top, foot = 0, 0, 1e9, -1e9, 1e9, -1e9
	local fills = {}
	for _, one in ipairs(canvas.pictures) do
		if one:IsShown() and one.layer == "BACKGROUND" and one.sublevel == -5 then
			for _, other in ipairs(fills) do
				local wide = math.min(one.x + one.width, other.x + other.width) - math.max(one.x, other.x)
				local tall = math.min(one.y + one.height, other.y + other.height) - math.max(one.y, other.y)
				twice = twice + math.max(0, wide) * math.max(0, tall)
			end
			fills[#fills + 1] = one
			area = area + one.width * one.height
			left, right = math.min(left, one.x), math.max(right, one.x + one.width)
			top, foot = math.min(top, one.y), math.max(foot, one.y + one.height)
		end
	end
	return area, twice, left, right, top, foot
end
local function Shown(canvas)
	local count = 0
	for _, one in ipairs(canvas.pictures) do
		count = count + (one:IsShown() and 1 or 0)
	end
	return count
end

local wrong, count = {}, 0
for _, style in ipairs(F.FRAMED_TITLES) do
	for _, fill in ipairs({ "stone", "slate", "faction" }) do
		for _, shape in ipairs({ { 6, 3, 10 }, { 0, 4, 0 }, { 16, 1, 14 }, { 3, 1.5, 3 }, { 6, 0, 14 } }) do -- padding, border (0: none), corners
			Q.WithLook(Q.Resolve("framed", { framedTitle = style.key, framedFill = fill, backdrop = true, padding = shape[1], border = shape[2] > 0,
				borderWeight = math.max(1, shape[2]), cornerSize = shape[3] }), function()
				local look = F.ReadShape({})
				for _, width in ipairs({ 200, 600 }) do
					for _, way in ipairs({ { 300, 0 }, { 60, 0.5 }, { 24, 1 } }) do
						count = count + 1
						local canvas, tall, folding = Canvas(), way[1], way[2]
						local title = F.NewFramedTitle(canvas)
						title:Layout(style, look, 0, 0, width, tall, folding)
						local inside = look.inside
						if not look.border then
							inside = 0
						end
						local x0, y0, x1, y1 = -look.pad + inside, look.drop - look.pad + inside, width + look.pad - inside, tall + look.pad - inside
						local wanted = (x1 - x0) * (math.min(folding == 1 and y1 or 25.52, y1) - y0)
						local area, twice, left, right, top = Ground(canvas)
						if math.abs(area - wanted) > 0.5 or twice > 0.01 or math.abs(left - x0) > 0.01 or math.abs(right - x1) > 0.01 or math.abs(top - y0) > 0.01 then
							wrong[#wrong + 1] = ("%s %s %s %d %d: %.1f for %.1f, %.1f twice"):format(style.key, fill, table.concat(shape, "/"), width, tall, area, wanted, twice)
						end
						-- Drawn again as it was it takes no more pieces, and hidden nothing is left.
						local pieces, shows = #canvas.pictures, Shown(canvas)
						title:Layout(style, look, 0, 0, width, tall + 1, folding)
						title:Layout(style, look, 0, 0, width, tall, folding)
						if #canvas.pictures ~= pieces or Shown(canvas) ~= shows then
							wrong[#wrong + 1] = style.key .. ": " .. pieces .. " pieces, then " .. #canvas.pictures
						end
						title:Hide()
						if Shown(canvas) > 0 then
							wrong[#wrong + 1] = style.key .. ": not all of it hides"
						end
					end
				end
			end)
		end
	end
end
check("FT1 each fills its place once, with no gap, at any width, border and corner", #wrong == 0 and count == 180, count .. " " .. table.concat(wrong, "; ", 1, math.min(#wrong, 6)))

-- The bar of Slim is as high at any padding; the others start where the panel does.
do
	local heights = {}
	for _, style in ipairs(F.FRAMED_TITLES) do
		for _, padding in ipairs({ 0, 6, 16 }) do
			Q.WithLook(Q.Resolve("framed", { framedTitle = style.key, backdrop = true, border = true, borderWeight = 3, padding = padding }), function()
				local look = F.ReadShape({})
				heights[#heights + 1] = ("%.1f"):format(F.TITLE_TOP - look.drop + look.pad - look.inside)
			end)
		end
	end
	check("FT2 Slim is as high at any padding", table.concat(heights, " ") == "22.4 28.4 38.4 21.6 21.6 21.6", table.concat(heights, " "))
end

-- Only in Framed, and there only round something.
do
	local says = {}
	for _, module in ipairs({ "original", "framed", "adventurer" }) do
		for _, border in ipairs({ true, false }) do
			Q.WithLook(Q.Resolve(module, { framedTitle = "slim", border = border, backdrop = false }), function()
				says[#says + 1] = F.FramedTitle() and "slim" or "usual"
			end)
		end
	end
	Q.WithLook(Q.Resolve("framed", { framedTitle = "of a later version" }), function()
		says[#says + 1] = F.FramedTitle() and "slim" or "usual"
	end)
	check("FT3 only Framed has them, with a border or a background, and one that isn't known is the usual one",
		table.concat(says, " ") == "usual usual slim usual usual usual usual", table.concat(says, " "))
	check("FT4 a new player and one from before has the usual title", Q.defaults.framedTitle == "usual" and Q.defaults.framedFill == "stone")
end

-- On the theme's title: one takes the other's place, whichever way it goes.
do
	local canvas = Canvas()
	local title, says = F.NewThemeTitle(canvas), {}
	for _, key in ipairs({ "usual", "point", "usual", "slim" }) do
		Q.WithLook(Q.Resolve("framed", { framedTitle = key, backdrop = true, border = true }), function()
			title:Place(F.ThemeArt(), F.ReadShape({}), 0, 0, 300, 200, 0, false, 1)
		end)
		local framed = 0
		for _, one in ipairs(title.framed and title.framed.pieces or {}) do
			framed = framed + (one:IsShown() and 1 or 0)
		end
		local usual = Shown(canvas) - framed
		says[#says + 1] = (usual > 0 and "usual" or "") .. (framed > 0 and "framed" or "")
	end
	check("FT5 the usual title and Framed's own are never there together", table.concat(says, " ") == "usual framed usual framed", table.concat(says, " "))
end

T.PixelsPerUnit = pixels
Q.db.themes = themes
Q.SetTheme(theme)
