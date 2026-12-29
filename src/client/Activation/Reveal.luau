-- A recipe has three acts: the ingredients converge, the camera finds the
-- illustration, then a single hit resolves into a legible print. The clock,
-- recipe and actor belong to the caller. No remotes or private rack data.
local Profiles = require(script.Parent:WaitForChild("Profiles"))
local Voice = require(script.Parent:WaitForChild("Voice"))
local Reveal = { duration = 3.52, impact = 1.54, hold = 2.64 }
Reveal.__index = Reveal

local white, night = Color3.fromHex("FFF9ED"), Color3.fromHex("050713")
local pos, vec = UDim2.fromOffset, Vector2.new
local middle = vec(0.5, 0.5)
local pi, sin = math.pi, math.sin
local function ramp(t, a, b)
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function ease(t, a, b)
	local u = ramp(t, a, b)
	return u * u * (3 - 2 * u)
end
local function out(t, a, b)
	return 1 - (1 - ramp(t, a, b)) ^ 3
end
local function pulse(t, a, b, c)
	return ease(t, a, b) * (1 - ease(t, b, c))
end

-- A family without a portrait gets its actual recipe seal in the same frame.
-- The visual also works with an empty client texture bank.
local metals = {
	{ "241007", "F78A26", "FFE7A6" },
	{ "130B2D", "A679FF", "B5F7FF" },
	{ "041923", "0FB5AD", "FFE4A4" },
}
local families = {
	C025 = "SpaceDistortion",
	C027 = "Fortune",
	C029 = "Spiral",
	C034 = "Halo",
	C035 = "ShadowRise",
	C036 = "Pressure",
	C037 = "Fortune",
	C039 = "Fortune",
	C040 = "SolarSurge",
	C044 = "SpaceDistortion",
	C045 = "Carve",
	C046 = "Rewind",
	C047 = "Pressure",
	C048 = "Halo",
	C049 = "FireCircle",
	C050 = "SolarSurge",
}

local function element(s, name, z, color)
	local v = s.kit.box(s.page, 0, 0, 1, 1, color)
	v.Active, v.ZIndex, v.Name = false, z, name
	return v
end

local function mask(v, rotation, ...)
	local keys = {}
	for _, k in ipairs({ ... }) do
		table.insert(keys, NumberSequenceKeypoint.new(k[1], k[2]))
	end
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new(keys)
	g.Rotation, g.Parent = rotation, v
	return g
end

local function text(s, name, body, color, font, multi)
	local v = s.kit.text(s.page, 0, 0, 1, 1, body, 72, color, "left", font, multi)
	v.Name, v.ZIndex, v.Active = name, 15, false
	return s.kit.fit(v, 7)
end

local function place(v, x, y, w, h)
	v.Position, v.Size = pos(x, y), pos(math.max(1, w), math.max(1, h))
end

local function printSize(v, n)
	local font = math.max(8, math.round(n))
	v.TextSize = font
	v:FindFirstChildOfClass("UITextSizeConstraint").MaxTextSize = font
end

local function icon(s, card, z)
	local obj = element(s, card.id, z)
	obj.AnchorPoint = middle
	local scale = Instance.new("UIScale")
	scale.Parent = obj
	-- Use the ingredient crests, so a recipe with
	-- three cards for the same performer never shows three identical faces.
	s.kit.emblem(obj, 0, 0, 128, card, s.light)
	obj.Size = pos(128, 128)
	return { obj = obj, scale = scale }
end

local function stamp(pair, x, y, diameter)
	local v = pair.obj
	v.Visible = diameter >= 1
	if v.Visible then
		pair.scale.Scale = diameter / 128
		v.Position = pos(x, y)
	end
end

local function bind(s)
	if not s.profile or s.missing or s.quality == "full" then
		return
	end
	local group = s.profile.key
	local quality = s.art.portraitState(group)
	if quality == s.quality or (quality ~= "album" and quality ~= "full") then
		return
	end
	local v, w, h, slot, ox, oy = s.art.portrait(s.page, group)
	if not v then
		return
	end
	if s.photo then
		s.photo:Destroy()
	end
	s.seal.obj.Visible = false
	for _, key in ipairs({ "ghost1", "ghost-1" }) do
		if s.plates[key] then
			s.plates[key]:Destroy()
			s.plates[key] = nil
			s.countPlates -= 1
		end
	end
	v.ZIndex, v.Active = 4, false
	s.photo, s.srcW, s.srcH = v, w, h
	s.feather = mask(v, 0, { 0, 1 }, { 0.116, 0 }, { 1, 0 })
	s.slot, s.ox, s.oy, s.quality = slot, ox, oy, quality
end

function Reveal.new(parent, kit, art, catalog, def, actor, missing)
	local profile, colors = Profiles.byId[def.id], metals[def.tier]
	local s = setmetatable({
		profile = profile,
		kit = kit,
		art = art,
		def = def,
		missing = missing,
		ink = Color3.fromHex(if profile then profile.ink else colors[1]),
		main = Color3.fromHex(if profile then profile.main else colors[2]),
		light = Color3.fromHex(if profile then profile.light else colors[3]),
		motif = if profile then profile.effect else families[def.id] or "Halo",
		parts = {},
		plates = {},
		used = {},
		countPlates = 0,
	}, Reveal)
	if profile and not missing then
		art.preparePortrait(profile.key)
	end
	s.surround = kit.box(parent, 0, 0, 1, 1, night)
	s.surround.Name, s.surround.Active, s.surround.ZIndex = "Curtain", false, 16
	s.surround.BackgroundTransparency = 1
	s.root = kit.box(parent, 0, 0, 1, 1, nil)
	s.root.Name, s.root.ZIndex, s.root.Active = "Reveal " .. def.id, 17, false
	s.root.ClipsDescendants = true
	s.page = kit.box(s.root, 0, 0, 1, 1, s.ink)
	s.page.Active = false
	s.haze = element(s, "Backlight", 1, s.main)
	mask(s.haze, -18, { 0, 1 }, { 0.45, 0.92 }, { 0.82, 0.5 }, { 1, 0.73 })
	for i, id in ipairs(def.requiredIds) do
		s.parts[i] = icon(s, catalog.byId[id], 13)
	end
	s.seal = icon(s, def, 5)
	bind(s)
	s.print = element(s, "Ink", 10, night)
	mask(s.print, 0, { 0, 0 }, { 0.352, 0 }, { 0.416, 0.087 }, { 0.54, 0.78 }, { 0.674, 1 }, { 1, 1 })
	s.portraitPrint = element(s, "InkFoot", 10, night)
	mask(s.portraitPrint, 90, { 0, 1 }, { 0.4, 1 }, { 0.51, 0.75 }, { 0.64, 0.04 }, { 0.78, 0 }, { 1, 0 })
	s.dusk = element(s, "LowerShade", 8, night)
	mask(s.dusk, 90, { 0, 0.73 }, { 0.11, 1 }, { 0.66, 1 }, { 1, 0.47 })
	s.flick = element(s, "Iris", 9, s.light)
	s.border = element(s, "Leaf", 14, s.light)
	mask(s.border, 0, { 0, 1 }, { 0.16, 0 }, { 0.5, 0.12 }, { 1, 1 })
	s.hairline = element(s, "Ruling", 15, s.light)
	mask(s.hairline, 0, { 0, 0.13 }, { 0.77, 0.52 }, { 1, 1 })
	local tag = catalog.comboTierNames[def.tier] .. (if #s.parts == 1 then " 각성" else " 완성")
	local who = actor and actor ~= "" and ("    /    " .. actor) or ""
	if profile and actor ~= profile.name and not def.name:find(profile.name, 1, true) then
		tag ..= "  ·  " .. profile.name
	end
	s.kicker = text(s, "Tier", tag .. who, s.light, "bold")
	s.title = text(s, "Recipe", def.name, white, "display")
	s.detail = text(s, "Power", if def.warning then "판승 조건 · " .. def.warning else def.summary or def.desc, white, "bold", true)
	local total = #s.parts
	s.count = text(s, "Assembly", if total == 1 then "각성" else total .. "   /   " .. total, white, "display")
	s.count.TextXAlignment = Enum.TextXAlignment.Center
	return s
end

function Reveal:shorten(still)
	self.compact = true
	self.duration = if still then 1.88 else 2.04
end

function Reveal:sound(audio, rate, quiet)
	if not audio or not audio.cutin then
		return nil
	end
	local cue = Voice.effect(self.def.id, self.def.tier)
	local hit = if not (quiet or self.compact) then Reveal.impact else nil
	return audio.cutin(cue, if quiet or self.compact then 0.4 else 0.66, rate or 1, hit)
end

function Reveal:destroy()
	if self.root then
		self.root:Destroy()
		self.surround:Destroy()
	end
	self.root, self.photo = nil, nil
	table.clear(self.plates)
end

-- Size from the visible table when one exists. The new strip can grow to
-- the edges of the felt without covering a hand, timer or action bar.
-- Korean syllables occupy close to an em. Fitting whole phrases avoids a
-- final two-letter word stranded below an otherwise full line on phones.
local function ems(label)
	local n = 0
	for _, code in utf8.codes(label) do
		n += if code == 32 then 0.32 elseif code < 128 then 0.65 elseif code == 183 then 0.37 else 1.01
	end
	return math.max(n, 1)
end
local function balance(s, u)
	local width = s.textW
	local sentence = if s.def.warning then "판승 조건 · " .. s.def.warning else s.def.summary or s.def.desc
	local best = math.min(u * 0.076, width * 0.971 / ems(sentence))
	local first, second = sentence:match("^(.+) · (.+)$")
	if first and second and best < math.max(16, u * 0.053) then
		s.detail.Text = first .. "\n" .. second
		best = math.min(u * 0.077, width * 0.96 / math.max(ems(first), ems(second)))
	else
		s.detail.Text = sentence
	end
	printSize(s.detail, best)
	printSize(s.title, math.min(u * 0.188, width * 0.139, width * 0.96 / ems(s.def.name)))
	printSize(s.kicker, math.min(u * 0.067, width * 0.068, width * 0.97 / ems(s.kicker.Text)))
end

-- Shop/draft snapshots have no board. Reserve a floating stage between
-- the public seats and the action bar instead of using the entire viewport.
function Reveal.bounds(view)
	if view.framed then return 0, 0, view.w, view.h end
	local b = view.felt
	if b then return b.x, b.y, b.w, b.h end
	local w, h = view.w, view.h
	local top = math.clamp(view.hudBottom or 0, 0, h * 0.24)
	local bottom = math.min(h * 0.12, 78)
	local aw = math.min(w * 0.89, 936)
	local ah = math.min(h - top - bottom, h * 0.66, if w < h then 548 else 406)
	return (w - aw) * 0.5, top + (h - top - bottom - ah) * 0.5, aw, ah
end

local function layout(s, view)
	local x, y, aw, ah = Reveal.bounds(view)
	local cx, cy = x + aw * 0.5, y + ah * 0.5
	local tall = aw < ah * 1.3
	local w = if view.framed then aw else math.min(aw * 0.96, 884)
	local h = math.min(
		if view.framed then ah else math.min(ah * 0.94, if tall then 532 else 366),
		w * (if tall then 1.27 else 0.55)
	)
	if not tall then
		w = math.min(w, h * 4.6)
	end
	w, h = math.max(1, math.floor(w)), math.max(1, math.floor(h))
	s.x, s.y = math.round(cx - w / 2), math.round(cy - h / 2)
	if w == s.w and h == s.h and s.tall == tall then
		return
	end
	s.w, s.h, s.tall = w, h, tall
	s.unit = if tall then math.min(h * 0.64, w * 0.9) else h
	s.tx = w * 0.058
	s.textW = w * (if tall then 0.884 else 0.411)
	s.ax, s.ay = w * (if tall then 0.50 else 0.723), h * (if tall then 0.269 else 0.428)
	s.print.Visible, s.portraitPrint.Visible = not tall, tall
	for _, v in ipairs({ s.haze, s.print, s.portraitPrint, s.dusk, s.flick }) do
		place(v, 0, 0, w, h)
	end
	place(s.border, 0, h - math.max(1, h * 0.005), w, math.max(1, h * 0.005))
	local u = if tall then h * 0.45 else h
	s.lineHeight = u
	balance(s, u)
	printSize(s.count, s.unit * 0.076)
	place(s.count, 0.32 * w, 0.71 * h, 0.36 * w, 0.1 * h)
end

-- Start with a full-width close-up, then uncover space for the type.
-- Only the optical centre moves. Cards, lettering and HUD stay fixed.
local function camera(s, t, still)
	if still then
		return 1, s.ax, s.ay, 1
	end
	local settle = ease(t, 0.695, 1.34)
	local pressure = pulse(t, 1.398, 1.54, 1.85)
	local kick = pulse(t, 1.54, 1.62, 1.92)
	local pull = out(t, 0.58, 1.49)
	local ax = s.w * 0.5 + (s.ax - s.w * 0.5) * settle
	local ay = s.h * 0.5 + (s.ay - s.h * 0.5) * settle
	local z = 1 + 0.62 * (1 - pull) + 0.025 * ease(t, 1.82, 3.36)
	local d, fx = s.unit, s.motif
	if fx == "Rubber" then
		local u = ramp(t, 1.41, 2.16)
		local bounce = sin(3 * pi * u) * (1 - u)
		z += 0.109 * bounce
		ay -= 0.069 * d * bounce
	elseif fx == "Rewind" then
		z += 0.13 * pulse(t, 0.95, 1.48, 1.76)
		ax += 0.061 * d * pulse(t, 0.84, 1.38, 1.75)
	elseif fx == "ShadowRise" or fx == "SolarSurge" then
		ay += d * (0.087 * sin(pi * settle) - 0.055 * pressure)
		z += 0.074 * pressure
	elseif fx == "Pressure" then
		z += 0.25 * pressure
		ax += d * 0.105 * (pressure - kick)
	elseif fx == "FireCircle" or fx == "Carve" then
		ax -= d * 0.109 * pressure
		ay += d * 0.047 * pressure
		z += 0.128 * pressure
	elseif fx == "LastStroke" then
		z += 0.132 * ease(t, 0.64, 1.45) * (1 - ease(t, 1.54, 1.66))
	else
		z += 0.057 * pressure
	end
	return math.max(1, z), ax, ay, settle
end

-- Sample the same source rectangle in both resolutions. No stretching and
-- no drifting eye glints when the album upgrades to a full portrait.
local function compose(s, t, steady)
	local w, h, d = s.w, s.h, s.unit
	local zoom, ax, ay, settle = camera(s, t, steady)
	local reveal = if steady then 1 else ease(t, 0.425, 0.596)
	local photo = s.photo
	if not photo then
		stamp(s.seal, ax, ay + d * 0.053, d * 0.56 * reveal * (1 + (zoom - 1) * 0.43))
		s.cx, s.cy = ax, ay + d * 0.053
		return
	end
	local sw, sh = s.srcW, s.srcH
	local aim = s.slot.aim or { 0.5, 0.43 }
	local pw = if s.tall then w else w * (1 - 0.348 * settle)
	local ph = if s.tall then h * (0.84 - 0.14 * settle) else h
	local x = w - pw
	local scale = math.max(pw / sw, ph / sh) * zoom
	local rw = math.max(1, math.min(sw, math.round(pw / scale)))
	local rh = math.max(1, math.min(sh, math.round(ph / scale)))
	local u, v = aim[1] or 0.5, aim[2] or 0.43
	local left = math.clamp(math.round(sw * u - rw * (ax - x) / pw), 0, sw - rw)
	local top = math.clamp(math.round(sh * v - rh * ay / ph), 0, sh - rh)
	place(photo, x, 0, pw, ph)
	s.feather.Offset = vec(if s.tall then -0.13 else -(1 - ease(t, 0.62, 0.82)) * 0.129, 0)
	photo.ImageRectOffset, photo.ImageRectSize = vec(s.ox + left, s.oy + top), vec(rw, rh)
	photo.ImageTransparency = 1 - reveal
	photo.ImageColor3 = s.light:Lerp(white, if steady then 1 else 0.74 + 0.26 * settle):Lerp(night, 0.15 * s.hush)
	s.cx, s.cy = x + (u * sw - left) * pw / rw, (v * sh - top) * ph / rh
	s.eyeX, s.eyeY, s.eyeW, s.eyeH = x - left * pw / rw, -top * ph / rh, sw * pw / rw, sh * ph / rh
end

-- Lazy, bounded sprite set, tinted and repositioned with absolute time.
-- Late sheet delivery can join an already playing scene on its next frame.
local function plate(s, name, cell, z, x, y, w, h, angle, alpha, color)
	alpha *= 1 - 0.86 * s.hush
	if alpha < 0.007 or w < 1 or h < 1 then
		return
	end
	local v = s.plates[name]
	if not v then
		v = if cell < 0 then s.art.cutin(s.page, -cell) else s.art.finale(s.page, cell)
		if not v then
			return
		end
		v.AnchorPoint, v.Active, v.ZIndex = middle, false, z
		s.plates[name] = v
		s.countPlates += 1
	end
	s.used[name] = true
	v.Visible = true
	place(v, x, y, w, h)
	v.Rotation, v.ImageTransparency, v.ImageColor3 = angle, 1 - math.min(1, alpha), color
end

local function assembly(s, t, still)
	local w, h, d = s.w, s.h, s.unit
	local merge = ease(t, 0.24, 0.57)
	local x = w * 0.5
	local y = h * (0.47 + 0.03 * merge)
	local intro = if still then 0 else 1 - ease(t, 0.396, 0.522)
	local endMark = if still then 1 else out(t, 1.72, 2.04) * (1 - ease(t, 3.12, 3.41))
	local mark = math.min(s.lineHeight * 0.119, s.textW * 0.17)
	local ring = d * (1.18 - 0.56 * merge)
	local ready = out(t, 0, 0.25) * intro
	plate(s, "gather", 1, 2, x, y, ring, ring, -17 + 46 * merge, 0.21 * ready, s.light)
	plate(s, "rail", 3, 3, x, y, w * (0.84 - 0.4 * merge), d * 0.21, 0, 0.49 * ready, s.light)
	for i, pair in ipairs(s.parts) do
		local appear = out(t, 0.035 * (i - 1), 0.18 + 0.035 * (i - 1))
		if intro > 0 then
			local offset = i - (#s.parts + 1) * 0.5
			local sx = x + offset * math.min(w * 0.227, d * 0.46) * (1 - merge)
			local sy = y + d * (0.15 * (1 - appear) + math.abs(offset) * (0.057 - 0.14 * sin(pi * merge))) * (1 - merge)
			local side = d * (if s.tall then 0.279 else 0.299) * appear * intro
			stamp(pair, sx, sy, side)
			plate(s, "flame" .. i, 4, 11, sx, sy, side * 2, side * 2, 0, 0.51 * intro, s.main)
		else
			local sx = s.tx + mark * (0.56 + (i - 1) * 1.23)
			local sy = (if s.tall then 0.908 else 0.819) * h
			stamp(pair, sx, sy, mark * endMark)
		end
	end
	s.count.Visible = intro > 0
	s.count.TextTransparency = 1 - intro * out(t, 0, 0.14)
	plate(s, "converge", 3, 16, x, y, w * 1.3, d * 0.72, 0, pulse(t, 0.36, 0.497, 0.631), s.light)
end

-- Compositing extra samples of a single texture does not allocate another
-- EditableImage. Keep these transient layers off the menu and the end pose.
local function echo(s, key, angle, a, b, dx, dy, alpha, tint)
	local src = s.photo
	if not src or alpha <= 0.01 then
		return
	end
	local v = s.plates[key]
	if not v then
		if s.quality ~= s.art.portraitState(s.profile.key) then
			return
		end
		v = s.art.portrait(s.page, s.profile.key)
		if not v then
			return
		end
		mask(v, angle, { 0, 1 }, { a - 0.028, 1 }, { a, 0 }, { b, 0 }, { b + 0.028, 1 }, { 1, 1 })
		v.ZIndex = 5
		s.plates[key] = v
		s.countPlates += 1
	end
	s.used[key] = true
	v.Visible = true
	v.ImageRectOffset, v.ImageRectSize = src.ImageRectOffset, src.ImageRectSize
	v.Size = src.Size
	v.Position = pos(src.Position.X.Offset + dx, src.Position.Y.Offset + dy)
	v.ImageTransparency, v.ImageColor3 = 1 - alpha, tint
end

-- Keep each technique directional. The long hold has one faint motif at
-- most, with the leading movement over before the copy comes into focus.
local function signature(s, t, still, low)
	local x, y, d = s.cx, s.cy, s.unit
	local fx, m, l = s.motif, s.main, s.light
	local buildup = ease(t, 0.58, 1.38)
	local hit = pulse(t, 1.39, 1.54, 1.89)
	local release = out(t, 1.54, 2.27)
	local alive = ease(t, 0.6, 1.21) * (1 - ease(t, 1.65, 2.24))
	local arc = if still then 1 else ease(t, 0.68, 1.71)
	local spark = if still or low then 0 else alive
	if not s.photo then
		local r = d * (0.875 + 0.18 * (1 - buildup))
		plate(s, "crest", 1, 3, x, y, r, r, -63 + 63 * arc, 0.56 * (buildup + 0.24 * hit), l)
		plate(s, "aura", 4, 2, x, y, d * 1.64, d * 1.64, 0, 0.63 * buildup, m)
	end
	if s.slot and s.slot.glints and not still then
		local e = s.slot.glints
		local shine = 0.49 * pulse(t, 0.53, 0.735, 1.15) + 0.56 * hit
		for i = 1, 3, 2 do
			plate(
				s,
				"eye" .. i,
				3,
				6,
				s.eyeX + s.eyeW * e[i],
				s.eyeY + s.eyeH * e[i + 1],
				d * 0.57,
				d * 0.21,
				-4,
				shine,
				l
			)
		end
	end
	if fx == "SpaceDistortion" then
		-- An aperture contracts onto the gaze. Only the secondary cracks
		-- travel outwards, leaving the centre clear as it fractures.
		local r = d * (1.58 - 1.31 * buildup + 2.05 * release)
		plate(s, "space", 7, 6, x, y, r, r, 162 * buildup, 0.84 * alive, l)
		local v = d * (0.36 + 1.85 * out(t, 1.5, 1.86))
		plate(s, "glass", 2, 7, x, y, v, v, 5 * release, 0.93 * pulse(t, 1.49, 1.565, 2.1), white)
		if not low then
			echo(s, "ghost1", 56, 0.298, 0.387, -d * 0.055 * release, -d * 0.043 * release, hit * 0.92, white)
			echo(s, "ghost-1", 56, 0.58, 0.657, d * 0.086 * release, d * 0.029 * release, hit * 0.89, l)
		end
		plate(s, "light", 3, 6, x, y, d * 1.76, d * 0.61, 0, 0.62 * hit, l)
	elseif fx == "ShadowRise" then
		local rise = d * (1.22 - 0.94 * out(t, 0.83, 1.75))
		for i = -1, 1, 2 do
			plate(s, "shadows" .. i, 6, 6, x + i * d * 0.445, y + rise, d * 0.68, d * 1.27, i * 9, 0.73 * alive, m)
		end
		plate(s, "mist", 14, 7, x, y + d * (0.71 - 0.9 * arc), d * 1.39, d * 1.04, 6, 0.88 * spark, l)
		plate(s, "gaze", 3, 6, x, y, d * 1.44, d * 0.31, -2, 0.61 * hit, l)
		local ranks = pulse(t, 1.25, 1.71, 2.32)
		plate(s, "legion", -6, 7, x, y + d * (0.92 - 0.46 * ranks), d * 1.35, d * 0.52, 0, 0.89 * ranks, l)
	elseif fx == "Rewind" then
		local dialX, dialY = x + d * 0.32, y + d * 0.09
		local turn = -ease(t, 0.49, 1.45) * 288 + 39 * release
		plate(s, "dial", 1, 6, dialX, dialY, d * 1.18, d * 1.18, turn * 0.35, 0.16 * buildup + 0.58 * alive, l)
		plate(s, "pointer", 15, 7, dialX, dialY, d * 1.18, d * 1.18, turn - 21, 0.9 * alive, l)
		plate(s, "tick", 3, 7, dialX, dialY, d * 0.92, d * 0.64, 0, 0.94 * hit, white)
	elseif fx == "FireCircle" then
		local turn = out(t, 1.09, 1.84)
		local r = d * (0.24 + turn * 1.44)
		plate(s, "edge", 5, 6, x, y - d * 0.045, r, r, 255 * turn - 215, 0.97 * alive, m)
		plate(s, "cut", 5, 7, x, y - d * 0.045, r * 0.94, r * 0.94, 268 * turn - 218, 0.69 * alive, l)
		plate(s, "embers", 14, 6, x, y + (0.4 - 0.6 * turn) * d, 1.7 * d, d, 36 * turn, 0.8 * spark, l)
	elseif fx == "SolarSurge" then
		local r = d * (1.6 - 0.8 * buildup + 1.2 * release)
		plate(s, "charge", 12, 6, x, y, r, r, 0, 0.65 * alive, l)
		for side = -1, 1, 2 do
			plate(
				s,
				"arc" .. side,
				9,
				7,
				x + d * 0.43 * side,
				y + d * (0.17 - 0.17 * release),
				d * 0.56,
				d * 1.5,
				21 * side,
				0.87 * hit,
				white
			)
		end
		plate(s, "rise", 4, 6, x, y + d * (0.99 - 0.62 * arc), d * 1.66, d * 0.85, 0, 0.73 * alive, l)
	elseif fx == "Spiral" then
		local turn = 325 * ease(t, 0.67, 1.92)
		for i = -1, 1, 2 do
			local diameter = d * (0.38 + 0.42 * release)
			local spread = out(t, 0.85, 1.32) * (1 - ease(t, 1.51, 1.75))
			echo(s, "ghost" .. i, 0, 0.447, 0.688, i * d * 0.343 * spread, d * 0.049 * spread, 0.97 * spread, l)
			plate(
				s,
				"eddy" .. i,
				11,
				6,
				x + d * i * (0.37 + 0.36 * release),
				y + d * 0.17,
				diameter,
				diameter,
				i * turn,
				0.65 * pulse(t, 1.38, 1.68, 2.13),
				l
			)
		end
		plate(s, "rush", 12, 7, x, y, d * 1.9, d * 1.9, 0, 0.76 * hit, white)
	elseif fx == "Rubber" then
		local u = ramp(t, 1.31, 2.16)
		local rebound = sin(3 * pi * u) * (1 - u)
		for i = -1, 1, 2 do
			plate(
				s,
				"cloud" .. i,
				10,
				7,
				x + i * d * (0.72 - 0.44 * arc + 0.26 * release),
				y + d * (0.34 - 0.12 * rebound),
				d * (0.74 + 0.23 * rebound),
				d * (0.69 - 0.09 * rebound),
				-i * 16,
				0.83 * alive,
				l
			)
		end
		plate(s, "bounce", 7, 6, x, y, d * (1 + rebound), d * (1 + rebound), 60 * arc, 0.68 * hit, white)
	elseif fx == "LastStroke" then
		local pen = ease(t, 0.89, 1.58)
		local px = x + d * (0.8 * pen - 0.36)
		y += d * 0.087
		plate(s, "nib", 13, 7, px, y + d * (0.1 - 0.18 * release), d * 0.5, d * 0.5, 8 - 32 * pen, 0.84 * alive, l)
		plate(s, "redline", 8, 6, x + d * (0.4 * pen - 0.45), y + d * 0.31, d * pen, d * 0.18, -3, 0.96 * alive, m)
		plate(s, "end", 3, 7, x + d * 0.24, y + d * 0.29, d * 0.68, d * 0.4, 0, hit, white)
	elseif fx == "Carve" then
		local cut = out(t, 1.12, 1.63)
		plate(s, "moon", 8, 6, x + d * (1 - cut), y - d * 0.19, d * 1.92 * cut, d * 0.39, -19, alive, m)
		plate(s, "edge", 8, 7, x - d * (1 - release), y + d * 0.19, d * 1.69, d * 0.21, 25, hit, l)
	elseif fx == "Pressure" then
		local u = out(t, 1.51, 1.98)
		local r = d * (0.41 + 2.06 * u)
		plate(s, "vacuum", 12, 6, x, y, d * 1.96, d * 1.96, 0, 0.7 * alive, l)
		plate(s, "blast", 7, 7, x - d * 0.19, y + d * 0.09, r, r, 24 * u, hit, white)
		plate(s, "force", 3, 7, x - d * (0.58 - 0.89 * u), y + d * 0.26, d * 2.68, d * 0.49, -9, 0.81 * hit, white)
	else
		local radius = d * (1.04 + 0.5 * release)
		plate(s, "halo", 7, 6, x, y, radius, radius, 109 * arc, 0.68 * alive, l)
		plate(s, "spark", 14, 7, x, y + d * (0.3 - 0.45 * arc), d * 1.73, d, 0, 0.81 * spark, white)
	end
end

local function lettering(s, t)
	local w, h, tx, tw = s.w, s.h, s.tx, s.textW
	local u = s.lineHeight
	local top = if s.tall then 0.541 * h else 0.072 * h
	local k = out(t, 1.066, 1.441)
	local a = out(t, 1.49, 1.923)
	local b = out(t, 1.68, 2.08)
	local leave = 1 - ease(t, 3.15, 3.43)
	local shift = (1 - a) * math.min(56, w * 0.055)
	place(s.kicker, tx - (1 - k) * s.tx * 0.52, top + 0.076 * u, tw, 0.106 * u)
	place(s.title, tx - shift, top + 0.184 * u, tw, 0.247 * u)
	place(s.hairline, tx, top + 0.462 * u, tw * a, math.max(1, u * 0.005))
	place(s.detail, tx, top + (0.475 + 0.05 * (1 - b)) * u, tw, 0.19 * u)
	s.kicker.TextTransparency = 1 - k * leave
	s.title.TextTransparency = 1 - a * leave
	s.detail.TextTransparency = 1 - 0.92 * b * leave
	s.hairline.BackgroundTransparency = 1 - 0.75 * a * leave
	s.border.BackgroundTransparency = 1 - 0.72 * a * leave
	plate(s, "edgeFlash", 3, 16, tx + tw * a, top + 0.462 * u, u * 0.89, u * 0.18, 0, pulse(t, 1.5, 1.68, 2), s.light)
end

function Reveal:draw(view, seconds, low, reduced)
	if not self.root or not self.root.Parent or seconds >= self.duration then
		return false
	end
	bind(self)
	layout(self, view)
	local w, h = self.w, self.h
	self.low, self.reduced = low or reduced, reduced
	self.hush = if self.take and not reduced then self.take.hush else 0
	local t = if reduced then Reveal.hold elseif self.compact then seconds + Reveal.duration - self.duration else seconds
	-- A short pause on the strike rather than a camera shake or white-out.
	local beat = if t < 1.54 then t elseif t < 1.605 then 1.54 else t - 0.065 * (1 - ramp(t, 1.605, 1.92))
	local iris = pulse(t, 0.34, 0.545, 0.991)
	local depth = if view.framed then 0 else 0.32
	place(self.surround, self.x - 6, self.y - 6, w + 12, h + 12)
	self.surround.BackgroundTransparency = 1 - depth * out(t, 0, 0.27) * (1 - ease(t, 3.14, Reveal.duration))
	local opening = math.clamp(0.34 + 0.105 * (w / h - 2), 0.34, 0.62)
	local aperture = (1 - (1 - opening) * iris) * out(t, 0, 0.213) * (1 - ease(t, 3.18, Reveal.duration))
	local slit = math.max(1, h * aperture)
	local top = (h - slit) * 0.5
	place(self.root, self.x, self.y + top, w, slit)
	place(self.page, 0, -top, w, h)
	self.flick.BackgroundTransparency = 1 - 0.29 * pulse(beat, 1.488, 1.54, 1.73)
	local shade = if self.photo then ease(t, 0.7, 1.18) else ease(t, 0.36, 0.9)
	self.print.BackgroundTransparency = 1 - shade
	self.portraitPrint.BackgroundTransparency = 1 - shade
	table.clear(self.used)
	compose(self, beat, reduced)
	assembly(self, t, reduced)
	if beat >= 0.49 then
		signature(self, beat, reduced, low)
	end
	lettering(self, beat)
	for key, v in pairs(self.plates) do
		if not self.used[key] then
			v.Visible = false
		end
	end
	return true
end

return Reveal
