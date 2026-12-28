-- Runtime sprite bank. Set an approved image ID here to use a hosted Roblox
-- texture instead of the built-in Studio atlas. Dimensions must match the manifest.
local Art = {}
local hosted = {
	rooftop = 0, reactions = 0, relics = 0, arsenal = 0, arcana = 0, inlay = 0, gilding = 0,
	chrome = 0, salon = 0, wordmark = 0, legends = 0, lounge = 0, stage = 0, letters = 0, activation = 0, signatures = 0, cutins = 0, finale = 0,
}
local sprites = require(script.Parent:WaitForChild("Sprites"))
local bank = {}
local sheets = { "relics", "arsenal", "arcana", "legends" }
-- Part name to its sheet and cut-out.
local parts = {}
for _, sheet in ipairs({ "chrome", "stage", "salon" }) do
	for name, cut in pairs(sprites[sheet]) do
		parts[name] = { sheet = sheet, cut = cut }
	end
end

-- Editable images share a tight client budget. When it runs out, turn the
-- finished sheets into static content, which returns their share, and go on.
local function release()
	local service = game:GetService("AssetService")
	local loaded = {}
	for _, item in pairs(bank) do
		if item and item.image then table.insert(loaded, item) end
	end
	for _, item in ipairs(loaded) do
		local ok, result, content = pcall(function()
			return service:CreateDataModelContentAsync(item.content)
		end)
		if ok and result == Enum.CreateContentResult.Success and content then
			item.content = content
			for view in pairs(item.views) do view.ImageContent = content end
			item.image:Destroy()
			item.image = nil
		end
	end
end

local function load(key, patient)
	local atlas = assert(script:WaitForChild("Atlas", 5), "Missing texture atlas")
	local info = string.split(assert(atlas:WaitForChild(key, 5), "Missing atlas metadata").Value, " ")
	local w, h, n = tonumber(info[1]), tonumber(info[2]), tonumber(info[3])
	if (hosted[key] or 0) > 0 then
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
	local service = game:GetService("AssetService")
	local image = service:CreateEditableImage({ Size = Vector2.new(w, h) })
	if not image and patient then
		release()
		image = service:CreateEditableImage({ Size = Vector2.new(w, h) })
	end
	assert(image, "Insufficient texture memory")
	if bank[key] then
		-- The screen asked for this sheet while we were waiting.
		image:Destroy()
		return bank[key]
	end
	image:WritePixelsBuffer(Vector2.zero, image.Size, rgba)
	return { image = image, content = Content.fromObject(image), width = w, height = h, views = setmetatable({}, { __mode = "k" }) }
end

local portraits = require(script.Parent:WaitForChild("Activation"):WaitForChild("Portraits"))
local function portraitKey(key)
	return "portrait" .. string.gsub(key, "_", "")
end

-- Never wait for an asset during an event. Hosted images must have loaded
-- successfully. The optional local bank exists only in personal Studio builds.
local function imageId(id)
	if type(id) == "number" then
		if id > 0 and id <= 9007199254740991 and id % 1 == 0 then return string.format("%.0f", id) end
	elseif type(id) == "string" then
		return id:match("^([1-9]%d*)$") or id:match("^rbxassetid://([1-9]%d*)$")
	end
	return nil
end

-- Cards share a small contact sheet. A presentation also asks for the
-- large source without ever waiting inside a frame or an input handler.
local folio = "portraitfolio"
local waiting, loading, failed, full = {}, {}, {}, {}
local function thumbRect(slot)
	if slot.thumb and bank[folio] then return slot.thumb end
	return nil
end

local function notify(group)
	local views = waiting[group]
	waiting[group] = nil
	if views then
		for symbol, show in pairs(views) do
			if symbol.Parent then
				local ok, err = pcall(show, symbol)
				if not ok then warn("Card portrait", group, err) end
			end
		end
	end
end

-- The earlier personal place has one texture per group and no thumbnail
-- metadata. Recognise it as soon as its old atlas replicates as well.
local portraitAtlas
local function bundled(group, slot)
	if slot.thumb then return true end
	return portraitAtlas ~= nil and portraitAtlas:FindFirstChild(portraitKey(group)) ~= nil
end

function Art.portraitState(group)
	local slot = portraits[group]
	if not slot then return "none" end
	if bank[portraitKey(group)] then return "full" end
	if thumbRect(slot) then return "album" end
	if loading[group] then return "loading" end
	if failed[group] then return "failed" end
	return if bundled(group,slot) or imageId(slot.id) then "loading" else "none"
end

local function loadHosted(digits, slot)
	local uri = "rbxassetid://" .. digits
	local image = Instance.new("ImageLabel")
	image.Image = uri
	local ok = pcall(function()
		game:GetService("ContentProvider"):PreloadAsync({image})
	end)
	local ready = ok and image.IsLoaded
	image:Destroy()
	local width, height = tonumber(slot.width) or 1024, tonumber(slot.height) or 1024
	if ready and width >= 1 and width <= 4096 and height >= 1 and height <= 4096 then
		return {uri = uri, width = width, height = height}
	end
end

local function fetch(group, slot, embedded)
	local key = portraitKey(group)
	if bank[key] or loading[group] then return end
	loading[group] = true
	local digits = imageId(slot.id)
	local texture, why
	if digits and #digits <= 20 then
		local ok,result = pcall(loadHosted,digits,slot)
		if ok then texture = result else why = result end
	end
	if not texture and embedded then
		local ok, result = pcall(load, key, not thumbRect(slot))
		if ok then texture = result else why = result end
	end
	loading[group] = nil
	if texture then
		bank[key], failed[group] = texture, nil
		-- Retain only two larger embedded images on memory-limited clients.
		-- Existing labels keep their own Content until the shot is destroyed.
		if not texture.uri and thumbRect(slot) and not game:GetService("RunService"):IsStudio() then
			table.insert(full, key)
			if #full > 2 then bank[table.remove(full, 1)] = nil end
		end
		notify(group)
	else
		if not failed[group] then warn("Portrait unavailable", group, why or "asset not loaded") end
		failed[group] = os.clock()
	end
end

function Art.preparePortrait(group, retry)
	local slot = portraits[group]
	if not slot or bank[portraitKey(group)] or loading[group] then return end
	if failed[group] and not retry and os.clock() - failed[group] < 12 then return end
	local embedded = bundled(group,slot)
	if not embedded and not imageId(slot.id) then return end
	task.spawn(fetch, group, slot, embedded)
end

function Art.onPortrait(group, symbol, show)
	local state = Art.portraitState(group)
	if state == "full" or state == "album" then
		if symbol.Parent then show(symbol) end
	elseif state ~= "none" then
		if not waiting[group] then waiting[group] = setmetatable({}, { __mode = "k" }) end
		waiting[group][symbol] = show
		if state == "failed" then Art.preparePortrait(group) end
	end
end

local function preloadPortraits()
	portraitAtlas = script:WaitForChild("Atlas", 5)
	local hasSheet = false
	for _, slot in pairs(portraits) do
		if slot.thumb then hasSheet = true break end
	end
	if hasSheet and not bank[folio] then
		-- Metadata is compiled into the personal copy. A not-yet-replicated
		-- StringValue is awaited by load() instead of counted as a missing file.
		local ok, result = pcall(load, folio, true)
		if ok then
			bank[folio] = result
			for group, slot in pairs(portraits) do
				if slot.thumb then notify(group) end
			end
		else
			warn("Portrait preview sheet", result)
		end
	end
	for group, slot in pairs(portraits) do
		local key = portraitKey(group)
		if not bank[key] then
			local embedded = bundled(group,slot)
			if imageId(slot.id) then
				task.spawn(fetch, group, slot, embedded)
			elseif embedded and not thumbRect(slot) then
				fetch(group, slot, true)
				task.wait()
			end
		end
	end
end

-- Everything on the first screen loads at once, the rest a frame at a time.
-- A sheet that a screen could not get earlier is tried again with more patience.
function Art.preload()
	for i, key in ipairs({ "salon", "chrome", "lounge", "rooftop", "wordmark", "relics", "legends", "arsenal", "arcana", "stage", "reactions", "inlay", "gilding", "letters", "activation", "signatures", "cutins", "finale" }) do
		if not bank[key] then
			local ok, result = pcall(load, key, true)
			if ok then bank[key] = result end
		end
		if i == 5 then preloadPortraits() end
		if i >= 5 then task.wait() end
	end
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
		item.views[view] = true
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

-- Rendering must never wait for network replication or image allocation.
-- The preload pass supplies the shared sheet. Compact geometry works without it.
function Art.activation(p)
	if not bank.activation then return nil end
	local view = sprite(p, "activation", nil, 0, 0, 1, 1)
	view.ScaleType = Enum.ScaleType.Stretch
	return view
end

function Art.cutin(p, index)
	if not bank.cutins then return nil end
	return sprite(p, "cutins", index, 0, 0, 1, 1)
end

function Art.finale(p, index)
	if not bank.finale then return nil end
	return sprite(p, "finale", index, 0, 0, 1, 1)
end

function Art.portrait(p, group, small)
	local slot, key = portraits[group], portraitKey(group)
	if not slot then return nil end
	-- Cards must not hold references to the full scene textures.
	local item = bank[key]
	local rect = (small or not item) and thumbRect(slot)
	if not item and not rect then return nil end
	local view = sprite(p, if rect then folio else key, nil, 0, 0, 1, 1)
	view.Active = false
	view.ScaleType = Enum.ScaleType.Stretch
	if rect then
		view.ImageRectOffset = Vector2.new(rect[1], rect[2])
		view.ImageRectSize = Vector2.new(rect[3], rect[4])
		return view, rect[3], rect[4], slot, rect[1], rect[2]
	end
	return view, item.width, item.height, slot, 0, 0
end

function Art.signature(p, index, x, y, w, h, fade, z, angle)
	if not bank.signatures then return nil end
	local v = sprite(p, "signatures", index, x, y, w, h)
	v.AnchorPoint = Vector2.new(.5, .5)
	v.Active, v.ImageTransparency = false, fade or 0
	v.ZIndex, v.Rotation = z or 2, angle or 0
	return v
end

function Art.signatureReady()
	return bank.signatures ~= nil and bank.signatures ~= false
end

function Art.activationReady()
	return bank.activation ~= nil and bank.activation ~= false
end

-- A piece of the interface or effect sheet. Two texture pixels per layout unit;
-- sliced pieces shrink their ornaments only on very small boxes.
function Art.part(p, name, x, y, w, h, tint, fade)
	local found = parts[name]
	local cut = found.cut
	local view = sprite(p, found.sheet, nil, x, y, w, h)
	if not view then return nil end
	view.Name = found.sheet .. "_" .. name
	view.Active = false
	view.ImageRectOffset = Vector2.new(cut[1], cut[2])
	view.ImageRectSize = Vector2.new(cut[3], cut[4])
	view.ImageTransparency = fade or 0
	if tint then view.ImageColor3 = tint end
	if cut[5] then
		view.ScaleType = Enum.ScaleType.Slice
		view.SliceCenter = Rect.new(cut[5], cut[6], cut[3] - cut[7], cut[4] - cut[8])
		-- Phones scale the layout by about 0.7. Corners must fit even if they ignore that.
		view.SliceScale = math.min(0.5, w * 0.7 / (cut[5] + cut[7]), h * 0.7 / (cut[6] + cut[8]))
	else
		view.ScaleType = Enum.ScaleType.Stretch
	end
	return view
end

-- Engraved numeral of a piece, centred on a point. The caller sets the height of the digits
-- and the widest space they may take.
function Art.numeral(p, mark, cx, cy, tall, wide, tint, fade)
	local key, size = "n", 56
	if tall < 17 then key, size = "s", 29 end
	local cut = sprites.chrome[key .. mark]
	if not cut then return nil end
	local unit = math.min(tall / size, wide / cut[3])
	local w, h = cut[3] * unit, cut[4] * unit
	return Art.part(p, key .. mark, cx - w / 2, cy - h / 2, w, h, tint, fade)
end

-- Embossed lettering, centred in its box. Returns the frame and one entry per letter,
-- or nil when the word needs a letter that is not on the sheet.
function Art.words(p, word, x, y, w, h, tint)
	local run, total = {}, 0
	for _, code in utf8.codes(word) do
		local mark = utf8.char(code)
		if mark == " " then
			total += 30
		else
			local cut = sprites.letters[mark]
			if not cut then return nil end
			table.insert(run, { cut = cut, pen = total })
			total += cut[5]
		end
	end
	local unit = math.min(h / 116, w / (total + 16))
	local host = Instance.new("Frame")
	host.Name = "Words " .. word
	host.BackgroundTransparency = 1
	host.Position = UDim2.fromOffset(x, y)
	host.Size = UDim2.fromOffset(w, h)
	host.Parent = p
	local left, letters = (w - total * unit) / 2, {}
	local shine = ColorSequence.new({
		ColorSequenceKeypoint.new(0, tint:Lerp(Color3.new(1, 0.98, 0.93), 0.8)),
		ColorSequenceKeypoint.new(0.36, tint:Lerp(Color3.new(1, 0.98, 0.93), 0.4)),
		ColorSequenceKeypoint.new(0.62, tint),
		ColorSequenceKeypoint.new(1, tint:Lerp(Color3.new(0.14, 0.1, 0.07), 0.34)),
	})
	for i, item in ipairs(run) do
		local cut = item.cut
		local gw, gh = cut[3] * unit, cut[4] * unit
		local gx, gy = left + (item.pen + cut[5] / 2) * unit, h / 2
		local view = sprite(host, "letters", nil, gx, gy, gw, gh)
		if not view then
			host:Destroy()
			return nil
		end
		view.Name = "letters_part"
		view.Active = false
		view.AnchorPoint = Vector2.new(0.5, 0.5)
		view.ScaleType = Enum.ScaleType.Stretch
		view.ImageRectOffset = Vector2.new(cut[1], cut[2])
		view.ImageRectSize = Vector2.new(cut[3], cut[4])
		view.ZIndex = #run - i + 1
		local fill = Instance.new("UIGradient")
		fill.Color = shine
		fill.Rotation = 90
		fill.Parent = view
		table.insert(letters, { view = view, x = gx, y = gy, w = gw, h = gh })
	end
	return host, letters
end

function Art.wordmark(p, x, y, w)
	local view = sprite(p, "wordmark", nil, x, y, w, w * 252 / 512)
	if view then view.ScaleType = Enum.ScaleType.Stretch end
	return view
end

function Art.lounge(p)
	local view = sprite(p, "lounge", nil, 0, 0, 1, 1)
	if view then view.Size = UDim2.fromScale(1, 1) end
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
	-- 49 and up live on the taller awakened sheet: four columns, five rows.
	local sheet = math.min(4, math.ceil(index / 16))
	return sprite(p, sheets[sheet], index - (sheet - 1) * 16, x, y, d, d)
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
	-- A159-A172, painted for the awakened collection
	49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62,
	-- A173-A179 • lens, twin blades, bookmark, breath, spring, opening, seal
	39, 41, 35, 14, 24, 18, 8,
}
-- Each recipe gets its own central relic. Small ingredients orbit it in the finale.
local recipeGlyphs = {
	C025 = 47,
	C027 = 38,
	C029 = 8,
	C034 = 23,
	C035 = 14,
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
	C051 = 63,
	C052 = 64,
	C053 = 65,
	C055 = 55,
	C056 = 56,
	C057 = 58,
	C058 = 59,
	C059 = 60,
	C060 = 62,
}
function Art.card(p, card, x, y, d)
	local index = if not card
		then 13
		elseif card.requiredIds then recipeGlyphs[card.id] or 13
		else glyphs[card.priority] or 10
	return Art.icon(p, index, x, y, d)
end
return Art
