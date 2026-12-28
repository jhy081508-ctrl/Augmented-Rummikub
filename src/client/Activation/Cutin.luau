-- One non-interactive, clipped composition per cast. Time is supplied by the
-- existing controller heartbeat, never by a timer that can outlive this view.
local Profiles = require(script.Parent:WaitForChild("Profiles"))
local Motifs = require(script.Parent:WaitForChild("Motifs"))
local Cutin = {}
Cutin.__index = Cutin
local white, black = Color3.fromHex("FFFCF5"), Color3.fromHex("050611")
local size, point = UDim2.fromOffset, Vector2.new
local center = point(0.5, 0.5)
local function ramp(t, a, b)
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function out(t, a, b)
	return 1 - (1 - ramp(t, a, b)) ^ 3
end
local function mask(obj, angle, ...)
	local grad = Instance.new("UIGradient")
	local stops = {}
	for _, pair in ipairs({ ... }) do
		table.insert(stops, NumberSequenceKeypoint.new(pair[1], pair[2]))
	end
	grad.Transparency = NumberSequence.new(stops)
	grad.Rotation, grad.Parent = angle, obj
end

local function layer(self, name, z, color)
	local v = self.kit.box(self.stage, 0, 0, 1, 1, color)
	v.Name, v.ZIndex, v.Active = name, z, false
	return v
end

local function frame(obj, x, y, w, h)
	obj.Position, obj.Size = size(x, y), size(math.max(0, w), math.max(0, h))
end

local function label(self, name, value, color, z)
	local obj = self.kit.text(self.stage, 0, 0, 1, 1, value, 40, color, "left", "display")
	obj.Name, obj.ZIndex, obj.Active = name, z, false
	self.kit.fit(obj, 7)
	return obj
end

-- The crop is set in source pixels, not window pixels. Eye lights then use
-- the exact same transform, even when a device rotates halfway through a shot.
local function portrait(self)
	if not self.missing then
		local image, w, h, slot, ox, oy = self.art.portrait(self.stage, self.profile.key)
		if image then
			self.slot, self.ox, self.oy = slot, ox, oy
			self.quality = self.art.portraitState(self.profile.key)
			self.sourceW, self.sourceH = w, h
			image.AnchorPoint, image.Active = center, false
			mask(image, 14, { 0, 1 }, { 0.09, 0.90 }, { 0.232, 0 }, { 0.88, 0 }, { 1, 0.19 })
			return image
		end
	end
	local shape = self.art.cutin(self.stage, 1)
	if shape then
		shape.AnchorPoint, shape.Active = center, false
		return shape
	end
	-- This fallback needs no asset ID, editable memory or network.
	local bust = layer(self, "Neutral", 4)
	bust.AnchorPoint = center
	local k = self.kit
	local skull = k.box(bust, 0, 0, 1, 1, self.ink, 1024)
	local cloak = k.box(bust, 0, 0, 1, 1, self.ink, 1024)
	skull.Size, skull.Position = UDim2.fromScale(0.37, 0.51), UDim2.fromScale(0.315, 0.11)
	cloak.Size, cloak.Position = UDim2.fromScale(0.97, 0.82), UDim2.fromScale(0.015, 0.53)
	k.stroke(skull, self.light, 1.4, 0.24)
	k.stroke(cloak, self.light, 1.4, 0.24)
	self.geometric = true
	return bust
end

local function refreshPortrait(self)
	if self.missing then return end
	local state = self.art.portraitState(self.profile.key)
	if state ~= "album" and state ~= "full" then return end
	if self.quality == "full" or self.quality == state then return end
	-- Replication can finish partway through a performance. Keep its clock,
	-- face layer and glints in sync without replaying the cue.
	self.photo:Destroy()
	for _, v in pairs(self.echoes) do v:Destroy() end
	table.clear(self.echoes)
	self.geometric = nil
	self.photo = portrait(self)
	self.photo.ZIndex = 4
end

function Cutin.new(parent, kit, art, profile, data, missing)
	local self = setmetatable({
		kit = kit,
		art = art,
		profile = profile,
		data = data,
		missing = missing,
		ink = Color3.fromHex(profile.ink),
		main = Color3.fromHex(profile.main),
		light = Color3.fromHex(profile.light),
		plates = {},
		echoes = {},
		count = 0,
	}, Cutin)
	local root = kit.box(parent, 0, 0, 1, 1, nil)
	root.Name, root.ZIndex, root.Active = "Cutin " .. profile.key, 17, false
	root.ClipsDescendants = true
	self.root = root
	local stage = kit.box(root, 0, 0, 1, 1, nil)
	stage.Name, stage.Active = "Panel", false
	self.stage = stage
	self.base = layer(self, "Ink", 1, black)
	self.dye = layer(self, "Pigment", 2, self.main)
	mask(self.dye, 10, { 0, 0.68 }, { 0.23, 0.91 }, { 0.60, 0.28 }, { 1, 0.05 })
	if not missing then art.preparePortrait(profile.key) end
	self.photo = portrait(self)
	self.photo.ZIndex = 4
	self.shade = layer(self, "Shade", 12, black)
	mask(self.shade, 14, { 0, 0.03 }, { 0.30, 0.035 }, { 0.445, 0.09 }, { 0.576, 1 }, { 1, 1 })
	self.top, self.bottom = layer(self, "CutTop", 16, self.light), layer(self, "CutBase", 16, self.main)
	self.stroke = layer(self, "Ruling", 15, self.main)
	mask(self.stroke, 0, { 0, 0 }, { 0.49, 0.1 }, { 1, 1 })
	self.diamond = layer(self, "Pip", 17, self.light)
	self.diamond.Rotation = 45
	self.title = label(self, "ActiveSkill", data.title, white, 16)
	self.shadow = label(self, "PrintOffset", data.title, self.main, 15)
	self.actor = label(self, "Source", data.byline or profile.name, self.light, 16)
	self.detail = label(self, "Outcome", data.detail or "", white, 16)
	return self
end

-- A fixed small set of sprite handles. No particle Instances, Tweens or
-- RunService connections are created on a frame boundary after each plate enters.
function Cutin:plate(key, slot, x, y, w, h, angle, z, alpha, tint)
	alpha *= 1 - 0.90 * (self.hush or 0)
	local v = self.plates[key]
	if v == false then
		return
	end
	if alpha <= 0.008 or w <= 0.001 or h <= 0.001 then
		if v then
			v.Visible = false
		end
		return
	end
	if not v then
		v = if slot < 0 then self.art.signature(self.stage, -slot, 0, 0, 1, 1, 0, z) else self.art.cutin(self.stage, slot)
		self.plates[key] = v or false
		if not v then
			return
		end
		v.ZIndex, v.Active, v.AnchorPoint = z, false, center
		self.count += 1
	end
	v.Visible = true
	v.Position, v.Size = size(x * self.w, y * self.h), size(w * self.h, h * self.h)
	v.Rotation, v.ImageTransparency = angle, 1 - self.alpha * math.clamp(alpha, 0, 1)
	v.ImageColor3 = tint or white
end

function Cutin:echo(key, offset, lift, alpha, tint)
	if self.geometric then
		return
	end
	alpha *= 1 - (self.hush or 0)
	local v = self.echoes[key]
	if not v then
		v = if self.slot then self.art.portrait(self.stage, self.profile.key) else self.art.cutin(self.stage, 1)
		if not v then
			return
		end
		v.AnchorPoint, v.ZIndex, v.Active = center, 5, false
		if self.slot then
			mask(v, 0, { 0, 1 }, { 0.40, 0 }, { 0.64, 0 }, { 1, 1 })
		end
		self.echoes[key] = v
	end
	local img = self.photo
	v.Visible = true
	v.Size = img.Size
	v.ImageRectSize, v.ImageRectOffset = img.ImageRectSize, img.ImageRectOffset
	v.Position = size(img.Position.X.Offset + offset * self.w, img.Position.Y.Offset + lift * self.h)
	v.ImageColor3, v.ImageTransparency = tint, 1 - self.alpha * math.clamp(alpha, 0, 1)
end

function Cutin:destroy()
	self.root:Destroy()
	table.clear(self.plates)
	table.clear(self.echoes)
end

-- Use the current public board rectangle when present. At results the board
-- has already gone away, so anchor to the safe area instead. Leave the rack,
-- turn controls and the Roblox corner outside the mask.
local function openStrip(felt, scene, h)
	if not scene or not felt then
		return nil
	end
	local bottom = felt.y
	for id in pairs(scene.view.pieces) do
		local _, y, _, height = scene:piece(id)
		if y and y >= felt.y and y < felt.y + felt.h then
			bottom = math.max(bottom, y + height * 0.5)
		end
	end
	local gap = felt.y + felt.h - bottom
	if gap >= h + 8 then
		return bottom + gap * 0.5
	end
end

local function layout(self, view, scene)
	local felt = view.felt
	local W, H = view.w, view.h
	local space = if felt then felt.h else H * 0.54
	local avail = if felt then felt.w else W
	local h = math.min(space * 0.69, H * 0.34, avail * 0.388, 268)
	local w = math.min(avail * 0.986, h * 5.45)
	if not felt then
		h = math.min(h, H * 0.26)
	end
	local cx = if felt then felt.x + felt.w * 0.5 else W * 0.5
	if self.board ~= felt or self.h ~= h or self.w ~= w then
		self.board = felt
		self.openY = openStrip(felt, scene, h)
	end
	local cy = self.openY or (if felt then felt.y + felt.h * 0.515 else H * 0.35)
	self.x, self.y = cx - w * 0.5, cy - h * 0.5
	if self.w == w and self.h == h then
		return
	end
	self.w, self.h = w, h
	self.relative = math.clamp(w / h / 4.05, 0.63, 1)
	for _, v in ipairs({ self.base, self.dye, self.shade }) do
		frame(v, 0, 0, w, h)
	end
	frame(self.top, 0, 0, w, math.max(h * 0.009, 1))
	frame(self.bottom, 0, h - math.max(h * 0.017, 1), w, math.max(h * 0.017, 1))
	self.margin = w * 0.037
	self.caption = w * (if w / h < 3.4 then 0.42 else 0.404)
	local function fit(obj, font)
		local cap = obj:FindFirstChildOfClass("UITextSizeConstraint")
		obj.TextSize = math.max(7, math.floor(font + 0.5))
		cap.MaxTextSize = obj.TextSize
	end
	fit(self.title, h * 0.243)
	fit(self.shadow, h * 0.243)
	fit(self.actor, h * 0.105)
	fit(self.detail, h * 0.103)
end

local function placePortrait(s, t)
	local w, h, v = s.w, s.h, s.photo
	local arrive = out(t, 0.12, 0.50)
	local blast = math.max(0, 1 - math.abs(t - Profiles.impact) / 0.125)
	local drift = if s.reduced then 0 else 0.106 * (1 - arrive) - 0.015 * ramp(t, 0.50, 1.24)
	local kx, ky, tint = Motifs.photo(s.profile.effect, t)
	local accent = if s.reduced then 0 else blast
	if not s.slot then
		local zoom = 1.23 + 0.15 * (1 - arrive) + 0.045 * accent
		frame(v, (0.695 + drift) * w, h * 0.565, h * zoom * kx, h * zoom * ky)
		if not s.geometric then
			v.ImageColor3, v.ImageTransparency = tint or s.light, 1 - arrive * s.alpha
		end
		s.cx, s.cy = 0.695 + drift, 0.42
		return
	end
	local sw, sh = s.sourceW, s.sourceH
	local aim = s.slot.aim or { 0.5, 0.39 }
	local pw, ph = w * 0.668 * kx, h * 1.11 * ky
	local zoom = (1.04 + 0.19 * (1 - arrive) + 0.038 * ramp(t, 0.49, 1.16) + 0.04 * accent)
	local k = math.max(pw / sw, ph / sh) * zoom
	local rw, rh = math.min(sw, math.ceil(pw / k)), math.min(sh, math.ceil(ph / k))
	local left = math.clamp(math.floor(sw * aim[1] - 0.53 * rw), 0, sw - rw)
	local top = math.clamp(math.floor(sh * aim[2] - 0.44 * rh), 0, sh - rh)
	local x, y = w * (0.704 + drift), h * 0.494
	frame(v, x, y, pw, ph)
	v.ImageRectOffset, v.ImageRectSize = point(s.ox + left, s.oy + top), point(rw, rh)
	v.ImageTransparency = 1 - arrive * s.alpha
	v.ImageColor3 = (tint or white):Lerp(black, 0.15 * s.hush)
	local function anchor(u, a)
		return (x + ((u * sw - left) / rw - 0.5) * pw) / w, (y + ((a * sh - top) / rh - 0.5) * ph) / h
	end
	s.cx, s.cy = anchor(aim[1], aim[2])
	local eyes = s.slot.glints
	if eyes then
		local shine = if s.reduced then 0.22 else ramp(t, 0.24, 0.4) * (1 - ramp(t, 0.45, 0.68)) + 0.32 * blast
		for i = 1, 3, 2 do
			local gx, gy = anchor(eyes[i], eyes[i + 1])
			s:plate("eye" .. i, 3, gx, gy, 0.79, 0.176, if i == 1 then 3 else -4, 11, shine, s.light)
		end
	end
end

local function caption(s, t)
	local w, h = s.w, s.h
	local fade = out(t, 0.31, 0.55) * s.alpha
	local show = out(t, 0.43, 0.62 - 0.07 * s.hush)
	local detail = ramp(t, 0.56, 0.76) * s.alpha * (1 - s.hush)
	local tx = s.margin - w * 0.029 * (1 - show)
	local width = s.caption
	local inv = s.invert
	local high, low = if inv then black else white, if inv then black else s.light
	local d = math.max(3, h * 0.043)
	frame(s.diamond, tx + h * 0.011, 0.215 * h, d, d)
	frame(s.actor, tx + h * 0.11, 0.147 * h, width - h * 0.11, h * 0.18)
	frame(s.title, tx, 0.316 * h, width, h * 0.329)
	frame(s.shadow, tx + h * 0.011, 0.326 * h, width, h * 0.329)
	frame(s.stroke, tx, 0.683 * h, width * show, math.max(1, h * 0.009))
	frame(s.detail, tx, 0.715 * h, width, h * 0.162)
	s.title.TextTransparency, s.shadow.TextTransparency = 1 - show * s.alpha, 1 - 0.54 * show * s.alpha
	s.detail.TextTransparency, s.actor.TextTransparency = 1 - detail, 1 - fade
	s.diamond.BackgroundTransparency, s.stroke.BackgroundTransparency = 1 - fade, 1 - 0.80 * fade
	s.shade.BackgroundColor3 = if inv then s.light else black
	s.diamond.BackgroundColor3, s.title.TextColor3 = low, high
	s.actor.TextColor3, s.detail.TextColor3 = low, high
end

function Cutin:draw(view, seconds, low, reduced, scene)
	if not self.root.Parent then
		return false
	end
	refreshPortrait(self)
	layout(self, view, scene)
	local w, h = self.w, self.h
	if self.low ~= (low or reduced) then
		for _, sprite in pairs(self.plates) do
			if sprite then
				sprite.Visible = false
			end
		end
		for _, sprite in pairs(self.echoes) do
			sprite.Visible = false
		end
	end
	self.reduced, self.low = reduced, low or reduced
	-- A reduced-motion cast is a single stable print. Changing this option
	-- mid-shot reuses the same clock and never starts a second recording.
	local t = if reduced then 0.98 else seconds
	local opened = if reduced then 1 else out(t, 0, 0.18) * (1 - ramp(t, 1.18, Profiles.duration) ^ 2)
	local aperture = math.max(1, h * opened)
	frame(self.root, self.x, self.y + (h - aperture) / 2, w, aperture)
	frame(self.stage, 0, (aperture - h) / 2, w, h)
	-- Fade the print into the felt as the two shutter edges meet. Keeping
	-- separate alpha values avoids allocating a full-size CanvasGroup on mobile.
	self.alpha = if reduced then 1 else 1 - ramp(t, 1.15, Profiles.duration) ^ 2
	self.base.BackgroundTransparency = 1 - self.alpha * (if reduced then 0.96 else 0.88 + 0.12 * opened)
	self.dye.BackgroundTransparency, self.shade.BackgroundTransparency = 1 - self.alpha, 1 - self.alpha
	self.top.BackgroundTransparency, self.bottom.BackgroundTransparency = 1 - self.alpha, 1 - self.alpha
	self.hush = if self.take and not reduced then self.take.hush else 0
	local invert = self.profile.effect == "Halt" and t > 0.59 and t < 1.09 and self.hush < 0.25
	self.invert = invert
	self.base.BackgroundColor3 = if invert then self.light else self.ink
	self.dye.BackgroundColor3 = if invert then black else self.main:Lerp(black, 0.58 * self.hush)
	placePortrait(self, t)
	-- The character carries the motion. Keep the eye line and the type clear.
	Motifs[self.profile.effect](self, t)
	if not reduced and self.hush < 0.5 then
		self:plate(
			"sweep",
			3,
			-0.12 + out(t, 0.14, 0.82) * 1.14,
			0.008,
			1.76,
			0.43,
			0,
			17,
			0.86 * (1 - ramp(t, 0.58, 0.93)),
			self.light
		)
	elseif self.plates.sweep then
		self.plates.sweep.Visible = false
	end
	if self.data.score and (seconds >= Profiles.impact or reduced) then
		self.detail.Name, self.detail.Text = "PrismVictory", self.data.score
	end
	caption(self, t)
	return true
end

return Cutin
