-- Retained visual objects. Each frame owns the first n of each kind. No
-- Debris timers, per-particle connections, input capture or game UI tweens.
local Pool = {}
Pool.__index = Pool

local white, dark = Color3.fromHex("FFFFFF"), Color3.fromHex("06121D")
local cuts = {}
for id = 0, 63 do
	cuts[id] = {
		Vector2.new((id % 8) * 128 + 2, (id // 8) * 128 + 2),
		Vector2.new((if id == 56 then 512 elseif id == 60 then 256 else 128) - 4, 124),
	}
end

function Pool.new(layer, kit, art)
	return setmetatable({ layer = layer, kit = kit, art = art, live = 0, peak = 0, created = 0 }, Pool)
end

function Pool:begin()
	if not self.root or not self.root.Parent then
		self.root = self.kit.box(self.layer, 0, 0, 1, 1, nil)
		self.root.Name = "ActivationFX"
		self.root.Active = false
		self.root.ClipsDescendants = true
		self.root.ZIndex = 61
		self.root.Size = UDim2.fromScale(1, 1)
		self.bins = {}
	end
	self.root.Visible = true
	self.live = 0
	self.ready = self.art.activationReady()
	for _, bin in pairs(self.bins) do bin.count = 0 end
end

local function take(self, kind, card)
	local bin = self.bins[kind]
	if not bin then
		bin = { count = 0, previous = 0 }
		self.bins[kind] = bin
	end
	local i = bin.count + 1
	local v = bin[i]
	if not v then
		if card then
			v = self.art.card(self.root, card, 0, 0, 1)
			if not v then return nil end
		elseif kind == "image" then
			v = self.art.activation(self.root)
		elseif kind == "label" then
			v = self.kit.text(self.root, 0, 0, 1, 1, "", 14, white, "center", "display")
			v.TextScaled = true
			v.TextTruncate = Enum.TextTruncate.AtEnd
			local cap = Instance.new("UITextSizeConstraint")
			cap.MinTextSize = 9
			cap.Parent = v
			bin.caps = bin.caps or {}
			bin.caps[i] = cap
		else
			v = self.kit.box(self.root, 0, 0, 1, 1, dark, if kind == "pill" then 8 else nil)
		end
		v.Active, v.Selectable = false, false
		bin[i] = v
		self.created += 1
	end
	bin.count = i
	self.live += 1
	v.Visible = true
	return v
end

local function position(v, x, y, w, h, rot, z)
	v.Size = UDim2.fromOffset(w, h)
	v.Position = UDim2.fromOffset(x - w * 0.5, y - h * 0.5)
	v.Rotation, v.ZIndex = rot or 0, z or 5
end

function Pool:rect(x, y, w, h, color, alpha, z, rot, round)
	if alpha <= 0.005 or w < 0.3 or h < 0.3 then return end
	local v = take(self, if round then "pill" else "bar")
	position(v, x, y, w, h, rot, z)
	v.BackgroundColor3, v.BackgroundTransparency = color, 1 - math.min(alpha, 1)
end

-- Very low texture-memory mode. Retain each scene's timing, source and
-- silhouette even when Roblox refuses the additional EditableImage.
local hex = Color3.fromHex
local ice, purple, sun, paper, ink = hex("93DBFF"), hex("856AC6"), hex("FFC74D"), hex("FFE8C3"), hex("1C1229")
local function primitive(self, id, x, y, w, h, rot, tint, a, z)
	local col = tint or white
	if id == 1 or id == 46 then
		self:rect(x, y, w, math.min(5, h / 4), col, a, z, rot)
	elseif id == 56 or id == 62 then
		self:rect(x, y, w * 0.93, h * 0.87, dark, a, z, 0, true)
		self:rect(x, y + h * 0.39, w * 0.87, 2, sun, a * 0.82, z + 1)
	elseif id == 2 or id == 4 or id == 6 or id == 55 then
		self:rect(x, y, math.min(8, w), math.min(17, h), col, a, z, rot + 45)
	elseif id >= 8 and id <= 11 then
		self:rect(x, y + h * 0.14, w * 0.51, h * 0.47, ink, a, z, rot, true)
		self:rect(x, y - h * 0.12, w * 0.37, h * 0.35, purple, a, z + 1, 45 + rot)
		self:rect(x, y - h * 0.13, w * 0.32, 3, ice, a, z + 2, rot)
		self:rect(x - w * 0.32, y, 3, h * 0.9, ice, a, z, -6 + id % 4 * 2)
	elseif id == 17 or (id >= 40 and id < 46) then
		local outer = if id == 17 then ice else col
		self:rect(x, y, w * 0.6, h * 0.6, outer, a, z, rot, true)
		self:rect(x, y, w * 0.48, h * 0.48, if id == 17 then dark else white, a, z + 1, -rot, true)
	elseif id >= 24 and id < 30 then
		self:rect(x, y, w * 0.3, h * 0.63, sun, a * 0.84, z, rot + (id % 6 - 3) * 3, true)
		self:rect(x, y + h * 0.13, w * 0.12, h * 0.45, white, a, z + 1, rot)
	elseif id == 30 or id == 31 then
		self:rect(x, y, 3, h * 0.89, ice, a, z, rot + (if id == 30 then 7 else -7))
	elseif id == 36 or id == 37 then
		self:rect(x, y, w * 0.58, h * 0.64, ice, 0.57 * a, z, if id == 36 then 45 else 0, true)
	elseif id == 48 or id == 49 then
		self:rect(x, y, w * 0.95, h * 0.84, paper, a, z, 0, true)
		for j = -1, 1 do self:rect(x, y + j * h * 0.21, w * 0.68, 2, ink, a * 0.32, z + 1) end
	elseif id == 50 or id == 51 then
		self:rect(x, y, if id == 50 then 5 else w, if id == 50 then h * 1.3 else h * 0.28, ink, a, z, if id == 50 then 45 else rot)
	elseif id == 52 then
		self:rect(x, y, w * 0.57, h * 0.57, hex("CD3F3F"), a, z, rot + 45, true)
	end
end

function Pool:sprite(id, x, y, w, h, rot, color, alpha, z)
	if alpha <= 0.005 or w < 0.4 or h < 0.4 then return end
	if not self.ready then
		primitive(self, id, x, y, w, h, rot or 0, color, alpha, z or 5)
		return
	end
	local v = take(self, "image")
	position(v, x, y, w, h, rot, z)
	v.ImageRectOffset, v.ImageRectSize = cuts[id][1], cuts[id][2]
	v.ImageColor3, v.ImageTransparency = color or white, 1 - math.min(alpha, 1)
end

function Pool:icon(card, x, y, d, alpha, z)
	if alpha < 0.01 then return end
	if not self.ready then
		self:text(card.id, x, y, d, d * 0.28, sun, alpha, z)
		return
	end
	local v = take(self, card.id, card)
	if v then
		position(v, x, y, d, d, 0, z)
		v.ImageTransparency = 1 - math.min(alpha, 1)
	end
end

function Pool:text(caption, x, y, w, size, color, alpha, z, align)
	if alpha < 0.01 or w <= 0 then return end
	local v = take(self, "label")
	position(v, x, y, w, size * 1.45, 0, z)
	v.Text = caption
	v.TextSize = math.floor(size + 0.5)
	local bin = self.bins.label
	bin.caps[bin.count].MaxTextSize = math.max(9, v.TextSize)
	v.TextXAlignment = if align then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	v.TextColor3, v.TextTransparency = color, 1 - math.min(alpha, 1)
end

function Pool:finish()
	for _, bin in pairs(self.bins) do
		for i = bin.count + 1, bin.previous do bin[i].Visible = false end
		bin.previous = bin.count
	end
	self.peak = math.max(self.peak, self.live)
end

function Pool:hide()
	if self.root and self.root.Parent then
		self.root.Visible = false
		for _, bin in pairs(self.bins) do
			for i = 1, bin.previous do bin[i].Visible = false end
			bin.previous, bin.count = 0, 0
		end
	end
	self.live = 0
end

function Pool:destroy()
	if self.root then self.root:Destroy() end
	self.root, self.bins, self.live = nil, nil, 0
	self.created, self.peak = 0, 0
end

return Pool
