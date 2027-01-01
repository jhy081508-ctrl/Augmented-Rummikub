-- Static, unclickable board prints. Gameplay and every preview share the same
-- crop, so the moon/wave stays on the left and the portrait stays on the right.
local Art = require(script.Parent:WaitForChild("Art"))
local Arena = {}
local hex = Color3.fromHex

local function tint(image, angle, sequence)
	local g = Instance.new("UIGradient")
	g.Rotation = angle
	local points = {}
	for _, stop in ipairs(sequence) do
		table.insert(points, NumberSequenceKeypoint.new(stop[1], stop[2]))
	end
	g.Transparency = NumberSequence.new(points)
	g.Parent = image
end

local function crop(rect, ratio, anchorX, anchorY)
	local width = math.min(rect.w, math.max(1, math.round(rect.h * ratio)))
	local height = math.min(rect.h, math.max(1, math.round(rect.w / ratio)))
	return {
		sheet = rect.sheet, x = rect.x + math.floor((rect.w - width) * anchorX),
		y = rect.y + math.floor((rect.h - height) * anchorY), w = width, h = height,
	}
end

function Arena.paint(K, parent, style, w, h, mode)
	local i = style.stage - 1
	local tile = { sheet = "charboards", x = 2 + i % 3 * 340, y = 2 + math.floor(i / 3) * 196, w = 336, h = 192 }
	local live = mode == "play" or mode == "review"
	local inset = if live then 5 else 0
	local radius = if live then 15 else 7
	local width, height = math.max(1, w - inset * 2), math.max(1, h - inset * 2)
	local panel = K.box(parent, inset, inset, width, height, hex(style.shadow), radius)
	panel.Name = "Scenery " .. style.id
	panel.ClipsDescendants, panel.Active = true, false
	K.grad(panel, hex(style.felt), hex(style.shadow), 50)
	local foil = hex(style.foil)
	local paneWidth = math.min(width, height * 2.45, width * 0.93)
	local scenic = Art.print(panel, crop(tile, paneWidth / height, 0.22, 0.47), 0, 0, paneWidth, height)
	if scenic then
		tint(scenic, 0, { { 0, 0 }, { 0.4, 0.03 }, { 0.76, 0.48 }, { 1, 1 } })
		scenic.ImageTransparency = if live then 0.38 else 0.04
	else
		K.sigil(panel, width * 0.27, height * 0.52, math.min(height * 0.87, width * 0.46), foil, 0.58, true)
	end
	-- Keep separate layers instead of baking 9 portraits into another atlas.
	local pw = math.min(width * (if mode == "cover" then 0.47 else 0.59), height * 1.48)
	local rect = if width < height * 1.28 and style.hero then style.hero else style.art
	if rect then
		local face = Art.print(panel, crop(rect, pw / height, 0.52, 0.26), width - pw, 0, pw, height)
		if face then
			tint(face, 12, { { 0, 1 }, { 0.18, 1 }, { 0.42, 0.08 }, { 0.71, 0 }, { 1, 0.06 } })
			face.ImageTransparency = if live then 0.46 else 0.02
		end
	end
	if width > height * 2.7 then
		K.part(panel, "sigil", (width - height * 0.72) / 2, height * 0.14, height * 0.72, height * 0.72, foil, 0.86)
	end
	local glass = K.box(panel, 0, 0, width, height, hex(style.shadow), radius)
	tint(glass, 90, if live then { {0,0.26},{0.22,0.83},{0.78,0.84},{1,0.46} }
		else { {0,0.86},{0.58,1},{1,0.45} })
	if live then
		local shade = K.box(panel, 0, 0, width, height, hex("050917"), radius)
		tint(shade, 0, { {0,0.95},{0.27,0.62},{0.5,0.47},{0.72,0.60},{1,0.92} })
		K.part(panel, "cloth", 0, 0, width, height, foil, 0.93)
		K.stroke(panel, foil, 1.6, 0.26)
	else
		K.stroke(panel, foil, 1.1, 0.4)
	end
	return panel
end
return Arena
