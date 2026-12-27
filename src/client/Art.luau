-- Runtime sprite bank. Set an approved image ID here to use a hosted Roblox
-- texture instead of the built-in Studio atlas. Dimensions must match the manifest.
local Art = {}
local hosted = { rooftop = 0, reactions = 0, relics = 0, arsenal = 0, arcana = 0, inlay = 0, gilding = 0 }
local bank = {}
local sheets = { "relics", "arsenal", "arcana" }
local function load(key)
	local atlas = assert(script:WaitForChild("Atlas", 5), "Missing texture atlas")
	local info = string.split(assert(atlas:WaitForChild(key, 5), "Missing atlas metadata").Value, " ")
	local w, h, n = tonumber(info[1]), tonumber(info[2]), tonumber(info[3])
	if hosted[key] > 0 then
		return { uri = "rbxassetid://" .. hosted[key], width = w, height = h }
	end
	local encode = game:GetService("EncodingService")
	local pieces = table.create(n)
	for i = 1, n do
		pieces[i] = assert(atlas:WaitForChild(key .. "_" .. i, 5), "Missing texture chunk").Value
	end
	local data = encode:Base64Decode(buffer.fromstring(table.concat(pieces)))
	local rgba = encode:DecompressBuffer(data, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(rgba) == w * h * 4, "Unexpected atlas size")
	local image = game:GetService("AssetService"):CreateEditableImage({ Size = Vector2.new(w, h) })
	assert(image, "Insufficient texture memory")
	image:WritePixelsBuffer(Vector2.zero, image.Size, rgba)
	return { image = image, content = Content.fromObject(image), width = w, height = h }
end

local function sprite(p, key, index, x, y, w, h)
	local item = bank[key]
	if item == nil then
		local ok, result = pcall(load, key)
		if not ok then
			warn("Texture fallback", key, result)
		end
		item = if ok then result else false
		bank[key] = item
	end
	if not item then
		return nil
	end
	local view = Instance.new("ImageLabel")
	view.Name = key .. "_" .. tostring(index or 0)
	view.BackgroundTransparency = 1
	view.Position = UDim2.fromOffset(x, y)
	view.Size = UDim2.fromOffset(w, h)
	if item.uri then
		view.Image = item.uri
	else
		view.ImageContent = item.content
	end
	if index then
		local columns = if key == "inlay" or key == "gilding" then 3 else 4
		local cell = item.width / columns
		view.ImageRectSize = Vector2.new(cell - 2, cell - 2)
		view.ImageRectOffset =
			Vector2.new((index - 1) % columns * cell + 1, math.floor((index - 1) / columns) * cell + 1)
	else
		view.ScaleType = Enum.ScaleType.Crop
	end
	view.Parent = p
	return view
end

function Art.inlay(p, style, x, y, w, h, fade)
	if not style.frame then
		return nil
	end
	local key = if style.frame <= 9 then "inlay" else "gilding"
	local view = sprite(p, key, (style.frame - 1) % 9 + 1, x, y, w, h)
	if view then
		view.ImageTransparency = fade or 0
	end
	return view
end

function Art.corners(p, style, w, h)
	if not style.frame then
		return
	end
	local d = math.min(184, math.floor(h * 0.58), math.floor(w * 0.32))
	for _, side in ipairs({ 0, 1 }) do
		local corner = Art.inlay(p, style, side * (w - d), h - d, d, d, 0.49)
		if corner then
			local half = corner.ImageRectSize.X * 0.5
			corner.ImageRectOffset += Vector2.new(side * half, half)
			corner.ImageRectSize = Vector2.new(half, half)
			corner.Name ..= if side == 0 then "_left" else "_right"
			local fade = Instance.new("UIGradient")
			fade.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(0.30, 0.25),
				NumberSequenceKeypoint.new(0.50, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			fade.Rotation = if side == 0 then -45 else -135
			fade.Parent = corner
		end
	end
end

function Art.rooftop(p, x, y, w, h)
	return sprite(p, "rooftop", nil, x, y, w, h)
end

function Art.sticker(p, index, x, y, d)
	return sprite(p, "reactions", index, x, y, d, d)
end

function Art.icon(p, index, x, y, d)
	return sprite(p, sheets[math.ceil(index / 16)], (index - 1) % 16 + 1, x, y, d, d)
end

-- Order mirrors the stable catalogue IDs. Shared motifs have different placement,
-- tier frames and card numbers, with distinct art for each kind of action.
local glyphs = {
	1,
	18,
	17,
	20,
	18,
	20,
	19,
	17,
	1,
	19,
	36,
	38,
	2,
	34,
	47,
	46,
	13,
	33,
	41,
	2,
	3,
	28,
	27,
	3,
	28,
	48,
	25,
	26,
	28,
	13,
	27,
	4,
	26,
	4,
	14,
	25,
	27,
	13,
	25,
	35,
	5,
	23,
	22,
	32,
	44,
	46,
	21,
	27,
	23,
	47,
	12,
	31,
	30,
	32,
	11,
	4,
	31,
	19,
	30,
	6,
	3,
	38,
	7,
	7,
	1,
	38,
	25,
	34,
	7,
	37,
	45,
	35,
	8,
	46,
	12,
	45,
	35,
	8,
	39,
	35,
	48,
	40,
	48,
	9,
	12,
	47,
	9,
	45,
	40,
	10,
	36,
	3,
	12,
	17,
	18,
	46,
	36,
	13,
	10,
	19,
	16,
	44,
	45,
	37,
	27,
	28,
	41,
	40,
	47,
	23,
	12,
	39,
	41,
	42,
	11,
	43,
	5,
	33,
	34,
	3,
	15,
	44,
	19,
	30,
	46,
	29,
	36,
	40,
	27,
	3,
	25,
	48,
	21,
	23,
	14,
	5,
	17,
	20,
	29,
	7,
	48,
	30,
	4,
	15,
	17, 32, 41, 33, 29, 20,
	7, 24, 14, 35, 42, 33, 19, 8,
	15, 11, 46, 21, 40, 37, 9, 39, 32, 30, 17, 10, 4, 33,
}
-- Each recipe gets its own central relic. Small ingredients orbit it in the finale.
local recipeGlyphs = {
	C001 = 17,
	C002 = 18,
	C004 = 2,
	C012 = 5,
	C013 = 22,
	C015 = 7,
	C041 = 16,
	C042 = 44,
	C021 = 20,
	C022 = 37,
	C025 = 47,
	C026 = 30,
	C027 = 38,
	C029 = 8,
	C034 = 23,
	C035 = 14,
	C030 = 9,
	C036 = 19,
	C037 = 34,
	C038 = 32,
	C039 = 25,
	C040 = 10,
	C044 = 39,
	C045 = 42,
	C046 = 29,
	C047 = 1,
	C048 = 42,
	C049 = 7,
	C050 = 24,
	C051 = 40,
	C052 = 15,
	C053 = 4,
}
function Art.card(p, card, x, y, d)
	local index = if not card
		then 13
		elseif card.requiredIds then recipeGlyphs[card.id] or 13
		else glyphs[card.priority] or 10
	return Art.icon(p, index, x, y, d)
end
return Art
