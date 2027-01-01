-- Runtime sprite bank. Set an approved image ID here to use a hosted Roblox
-- texture instead of the built-in Studio atlas. Dimensions must match the manifest.
local Art = {}
-- Optional packed lobby print. Set to its width/height ratio in the personal copy.
Art.inkTable = nil
local hosted = {
	rooftop = 0, reactions = 0, relics = 0, arsenal = 0, arcana = 0, inlay = 0, gilding = 0,
	medals = 0, tokens = 0, crests = 0,
	chrome = 0, salon = 0, wordmark = 0, legends = 0, lounge = 0, stage = 0, letters = 0, activation = 0, signatures = 0, cutins = 0, finale = 0,
}
local sprites = require(script.Parent:WaitForChild("Sprites"))
local PixelCodec = require(script.Parent:WaitForChild("Activation"):WaitForChild("PixelCodec"))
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

-- Release the joined Base64 and compressed buffer before yielding on a large print.
local function unpackSheet(atlas, key, n)
	local encode = game:GetService("EncodingService")
	local pieces = table.create(n)
	for i = 1, n do
		pieces[i] = assert(atlas:WaitForChild(key .. "_" .. i, 5), "Missing texture chunk").Value
	end
	local data = encode:Base64Decode(buffer.fromstring(table.concat(pieces)))
	return encode:DecompressBuffer(data, Enum.CompressionAlgorithm.Zstd)
end

local function load(key, patient, background)
	local atlas = assert(script:WaitForChild("Atlas", 5), "Missing texture atlas")
	local info = string.split(assert(atlas:WaitForChild(key, 5), "Missing atlas metadata").Value, " ")
	local w, h, n = tonumber(info[1]), tonumber(info[2]), tonumber(info[3])
	if (hosted[key] or 0) > 0 then
		return { uri = "rbxassetid://" .. hosted[key], width = w, height = h }
	end
	local rgba = unpackSheet(atlas, key, n)
	assert(buffer.len(rgba) == w * h * 4, "Unexpected atlas size")
	if info[4] then
		assert(info[4] == "D1" or info[4] == "D2", "Unknown atlas encoding")
		PixelCodec.restore(rgba, if info[4] == "D2" then w * 4 else 0, if background then task.wait else nil)
	end
	if bank[key] then return bank[key] end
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
		local hasPreview = thumbRect(slot) ~= nil
		local ok, result = pcall(load, key, not hasPreview, true)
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
		local ok, result = pcall(load, folio, true, true)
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
	for i, key in ipairs({ "salon", "chrome", "lounge", "rooftop", "wordmark", "medals", "tokens", "crests", "relics", "legends", "arsenal", "arcana", "stage", "reactions", "inlay", "gilding", "letters", "activation", "signatures", "cutins", "finale" }) do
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

-- Character prints use tightly packed, unequal rectangles. A partially
-- replicated bank must never stall a touch handler or cover the number.
local retryPrint = {}
function Art.print(p, rect, x, y, w, h)
	if not rect or w <= 0 or h <= 0 then return nil end
	local key = rect.sheet
	if not bank[key] then
		if retryPrint[key] then return nil end
		local atlas = script:FindFirstChild("Atlas")
		local meta = atlas and atlas:FindFirstChild(key)
		if not meta then return nil end
		local n = tonumber(string.split(meta.Value, " ")[3])
		if not n then return nil end
		for i = 1, n do
			if not atlas:FindFirstChild(key .. "_" .. i) then return nil end
		end
	end
	local view = sprite(p, key, nil, x, y, w, h)
	if not view then
		-- A low-memory phone can release completed editable sheets off the
		-- input path. This render keeps the regular, playable tile instead.
		retryPrint[key] = true
		task.defer(function()
			local ok, result = pcall(load, key, true, true)
			if ok then bank[key] = result else task.wait(10) end
			retryPrint[key] = nil
		end)
		return nil
	end
	view.Name = key .. "_" .. rect.x .. "_" .. rect.y
	view.Active = false
	view.ImageRectOffset = Vector2.new(rect.x, rect.y)
	view.ImageRectSize = Vector2.new(rect.w, rect.h)
	view.ScaleType = Enum.ScaleType.Stretch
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
	-- Korean glyph sprites bypass the GUI translator. Use the caller's text fallback.
	if Art.useLocalizedText and word:find("[\234-\237]") then return nil end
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

-- A001–A090 and A091–A179 occupy the two ten-column plates. Recipe
-- numbers have gaps, so the six-column crest plate uses explicit indices.
local crests = {
	C025 = 1,
	C027 = 2,
	C029 = 3,
	C034 = 4,
	C035 = 5,
	C036 = 6,
	C037 = 7,
	C038 = 8,
	C039 = 9,
	C040 = 10,
	C044 = 11,
	C045 = 12,
	C046 = 13,
	C047 = 14,
	C048 = 15,
	C049 = 16,
	C050 = 17,
	C051 = 18,
	C052 = 19,
	C053 = 20,
	C055 = 21,
	C056 = 22,
	C057 = 23,
	C058 = 24,
	C059 = 25,
	C060 = 26,
}
function Art.card(p, card, x, y, d)
	local id = card and card.id or ""
	local index = crests[id]
	local key, columns, cell = "crests", 6, 168
	if not index then
		index = tonumber(string.match(id, "^A(%d+)$") or "")
		local emblem=({A180=9,A181=27,A182=17,A183=38,A184=45})[id]
		if emblem then return Art.icon(p,emblem,x,y,d) end
		if not index or index < 1 or index > 179 then return Art.icon(p, 13, x, y, d) end
		key, columns, cell = if index > 90 then "tokens" else "medals", 10, 100
		if index > 90 then index -= 90 end
	end
	local view = sprite(p, key, nil, x, y, d, d)
	if not view then return nil end
	view.Name = key .. "_" .. id
	view.ScaleType = Enum.ScaleType.Stretch
	view.ImageRectSize = Vector2.new(cell - 2, cell - 2)
	view.ImageRectOffset = Vector2.new((index-1) % columns * cell + 1, math.floor((index-1)/columns) * cell + 1)
	return view
end
function Art.special(parent,index,x,y,w,h)
	local view=sprite(parent,"special60",nil,x,y,w,h)
	if view then
		local col,row=(index-1)%5,math.floor((index-1)/5)
		local revised=index>=11 and index<=14
		local sw=(if revised then {525,528,528,529} else {293,278,277,281,288})[col+1]
		local sh=if revised then 688 else ({318,277,295})[row+1]
		local scale=math.min(158/sw,198/sh)
		local a,b=math.round(sw*scale),math.round(sh*scale)
		view.ImageRectOffset=Vector2.new(col*160+math.floor((160-a)/2),row*200+math.floor((200-b)/2))
		view.ImageRectSize=Vector2.new(a,b)
		view.ScaleType=Enum.ScaleType.Stretch
	end
	return view
end
return Art
