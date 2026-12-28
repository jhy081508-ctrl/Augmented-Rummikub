-- Native Roblox widgets & high-craft procedural graphics (zero external texture dependencies).
local Tween = game:GetService("TweenService")
local Art=require(script.Parent:WaitForChild("Art"))
local Wardrobe=require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Wardrobe"))
local K = {wear={},players={}}
local hex = Color3.fromHex
-- Card club after dark: ink lacquer, aged brass, ivory, felt and oxblood.
local c = {
	bg = hex("0D1118"),
	deep = hex("07090E"),
	base = hex("191F2B"),
	tile = hex("242C3B"),
	raised = hex("3A465C"),
	edge = hex("7F899B"),
	dim = hex("ABAFB8"),
	sub = hex("DFD8C8"),
	white = hex("FBF5E7"),
	accent = hex("E8C67E"),
	bronze = hex("8A622A"),
	active = hex("34506C"),
	night = hex("2A1A09"),
	gold = hex("D9AC55"),
	purple = hex("C3A9D6"),
	blue = hex("A3C1D8"),
	danger = hex("E08478"),
	felt = hex("1D4B3B"),
	feltDark = hex("0E2C23"),
	red = hex("5C1D25"),
	emerald = hex("9ACDB0"),
	-- Enamels of tags and markers.
	leaf = hex("3F7F5D"),
	flag = hex("A83F3E"),
	mark = hex("CF5C54"),
	amber = hex("B27A30"),
	ink = hex("41628A"),
	plum = hex("70518A"),
}
K.c = c
K.grades = { hex("CFD7DF"), hex("E6BF6F"), hex("CBB0DF"), hex("E5A184") }
K.seats = { c.accent, hex("DB9189"), hex("B6A2D2"), hex("9DC0CE") }
K.inks = { hex("B22B32"), hex("21508F"), hex("26231F"), hex("B86F17"), hex("774A92") }

local function make(class, p, x, y, w, h, color, r)
	local v = Instance.new(class)
	v.BorderSizePixel = 0
	v.Position = UDim2.fromOffset(x, y)
	v.Size = UDim2.fromOffset(w, h)
	v.BackgroundTransparency = if color then 0 else 1
	v.BackgroundColor3 = color or c.white
	if r and r > 0 then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, r)
		corner.Parent = v
	end
	v.Parent = p
	return v
end
K.make = make

local function box(p, x, y, w, h, color, r)
	return make("Frame", p, x, y, w, h, color, r)
end
K.box = box

function K.stroke(v, color, weight, fade)
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	line.Color = color
	line.Thickness = weight or 1
	line.Transparency = fade or 0
	line.Parent = v
	return line
end

function K.grad(v, a, b, angle)
	v.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = angle or 90
	g.Parent = v
	return g
end

function K.gradSeq(v, seq, angle)
	v.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Color = seq
	g.Rotation = angle or 90
	g.Parent = v
	return g
end

local function text(p, x, y, w, h, caption, size, color, align, weight, wrap)
	local v = make("TextLabel", p, x, y, w, h)
	v.Text = tostring(caption)
	v.Font = if weight == "royal"
		then Enum.Font.Fantasy
		elseif weight == "display" then Enum.Font.GothamBlack
		elseif weight == "regular" then Enum.Font.GothamMedium
		else Enum.Font.GothamBold
	v.TextColor3 = color or c.white
	v.TextSize = size
	v.TextXAlignment = if align == "center"
		then Enum.TextXAlignment.Center
		elseif align == "right" then Enum.TextXAlignment.Right
		else Enum.TextXAlignment.Left
	v.TextWrapped = wrap == true
	if not wrap then
		v.TextTruncate = Enum.TextTruncate.AtEnd
	end
	return v
end
K.text = text

function K.tween(v, props, duration)
	local t = Tween:Create(v, TweenInfo.new(duration or 0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

function K.arrive(v, distance, delay)
	local to = v.Position
	v.Position = UDim2.fromOffset(to.X.Offset, to.Y.Offset + (distance or 9))
	local info = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0, false, delay or 0)
	Tween:Create(v, info, { Position = to }):Play()
end

function K.hit(p, x, y, w, h, callback, r)
	local v = make("TextButton", p, x, y, w, h, nil, r)
	v.Text = ""
	v.AutoButtonColor = false
	v.Selectable = callback ~= nil
	v.Active = callback ~= nil
	if callback then
		v.Activated:Connect(callback)
	end
	return v
end

function K.hover(v, face, offset)
	local origin = face.Position
	local function lift(y)
		K.tween(face, { Position = UDim2.fromOffset(origin.X.Offset, origin.Y.Offset + y) }, 0.11)
	end
	v.MouseEnter:Connect(function() lift(-(offset or 2)) end)
	v.MouseLeave:Connect(function() lift(0) end)
	v.MouseButton1Down:Connect(function() lift(2) end)
	v.MouseButton1Up:Connect(function() lift(0) end)
end

-- Hairline of shade around the glyphs: enough to lift them off a painting, never a cartoon rim.
function K.outline(label, color, weight)
	local line = Instance.new("UIStroke")
	line.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	line.Color = color or c.deep
	line.Thickness = math.clamp((weight or 2) * 0.45, 0.6, 1.4)
	line.Transparency = 0.3
	line.LineJoinMode = Enum.LineJoinMode.Round
	line.Parent = label
	return label
end

-- One piece of the painted interface sheet, or nil when textures are unavailable.
K.part = Art.part

-- Painted plate stretched over a box. The caller keeps a flat fallback behind it.
function K.dress(v, name, w, h, bleed, tint, fade)
	bleed = bleed or 2
	local skin = Art.part(v, name, -bleed, -bleed, w + bleed * 2, h + bleed * 2, tint, fade)
	if skin then
		skin.ZIndex = 0
		-- UICorner would clip nothing here, and a flat fill would show at the frame's steps.
		v.BackgroundTransparency = 1
	end
	return skin
end

-- Shrink a single line to its box instead of cutting the caption off.
function K.fit(label, smallest)
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = label.TextSize
	cap.MinTextSize = math.min(smallest or 10, label.TextSize)
	cap.Parent = label
	label.TextScaled = true
	return label
end

-- top, bottom, side, ink, optional glyph outline
local styles = {
	primary = { hex("E0BC76"), hex("A67B37"), hex("35230C"), hex("2B1B08") },
	go = { hex("3B7657"), hex("16432E"), hex("0A1F15"), c.white, hex("0A2217") },
	rune = { hex("3A6E76"), hex("15383F"), hex("091B20"), c.white, hex("0A2025") },
	ability = { hex("456589"), hex("1A2F4B"), hex("0A1626"), c.white, hex("0D1A2B") },
	secondary = { hex("454F61"), hex("1F2634"), hex("0B0E15"), c.white, hex("0D1119") },
	quiet = { hex("343C4B"), hex("181D27"), hex("090B11"), c.sub, hex("0B0E14") },
	off = { hex("2B303C"), hex("1B1F28"), hex("0A0C12"), hex("878C97") },
	red = { hex("93383A"), hex("4B151A"), hex("210709"), c.white, hex("2A090C") },
	split = { hex("694A78"), hex("321F3D"), hex("170C1E"), c.white, hex("1D1026") },
}
K.styles = styles

-- Gilded key cap: painted bezel and enamel face that sinks when pressed.
function K.cap(p, x, y, w, h, style, fn, name)
	local key = if fn then (if styles[style] then style else "secondary") else "off"
	local palette = styles[key]
	local r = math.min(8, math.floor(h * 0.18))
	local v = K.hit(p, x, y, w, h, fn, r)
	v.Name = name or "Action"
	local depth = if h >= 60 then 6 elseif h >= 40 then 4 else 3
	local face = box(v, 0, 0, w, h - depth, nil)
	local skin = Art.part(face, "btn_" .. key, -2, -2, w + 4, h + 4)
	if not skin then
		local wall = box(v, 0, depth, w, h - depth, palette[3], r)
		wall.ZIndex = 0
		face:Destroy()
		face = box(v, 0, 0, w, h - depth, palette[1], r)
		K.grad(face, palette[1], palette[2])
		K.stroke(face, if fn then c.gold else c.edge, 1.5, if fn then 0.25 else 0.7)
	end
	if fn then
		local origin = face.Position
		local function sink(d, shade)
			K.tween(face, { Position = UDim2.fromOffset(origin.X.Offset, origin.Y.Offset + d) }, 0.07)
			if skin then K.tween(skin, { ImageColor3 = shade }, 0.09) end
		end
		local lit, rest, down = Color3.new(1, 1, 1), hex("EDECEA"), hex("B2AEAA")
		if skin then skin.ImageColor3 = rest end
		v.MouseEnter:Connect(function() sink(-1, lit) end)
		v.MouseLeave:Connect(function() sink(0, rest) end)
		v.MouseButton1Down:Connect(function() sink(3, down) end)
		v.MouseButton1Up:Connect(function() sink(0, rest) end)
	end
	return v, face, palette, h - depth
end

local function ink(label, palette, size)
	if palette[5] and size >= 13 then
		K.outline(label, palette[5], if size >= 22 then 2 else 1.4)
	end
	return K.fit(label, 9)
end

function K.button(p, x, y, w, h, caption, style, fn, size)
	local v, face, palette, fh = K.cap(p, x, y, w, h, style, fn, "Action · " .. caption)
	size = size or 18
	ink(text(face, 6, 0, w - 12, fh, caption, size, palette[4], "center", if size >= 20 then "display" else "bold"), palette, size)
	return v
end

-- Picture first, caption second. `art` is an icon index or a function(parent, x, y, d).
function K.iconButton(p, x, y, w, h, art, caption, style, fn, size, row)
	local v, face, palette, fh = K.cap(p, x, y, w, h, style, fn, "Action · " .. caption)
	size = size or 14
	local d = if row then math.min(fh - 8, 52) else math.min(fh - size - 9, w - 8)
	local px = if row then math.max(8, math.min(18, w * 0.07)) else (w - d) / 2
	local py = if row then (fh - d) / 2 else 3
	local pic = if type(art) == "function" then art(face, px, py, d) else Art.icon(face, art, px, py, d)
	if pic and not fn and pic:IsA("ImageLabel") then
		pic.ImageTransparency = 0.45
	end
	local label
	if not pic then
		label = text(face, 5, 0, w - 10, fh, caption, size, palette[4], "center")
	elseif row then
		label = text(face, px + d + 5, 0, w - px - d - 13, fh, caption, size, palette[4], "center", if size >= 20 then "display" else "bold")
	else
		label = text(face, 2, fh - size - 6, w - 4, size + 4, caption, size, palette[4], "center")
	end
	ink(label, palette, size)
	return v
end

function K.glyph(mark)
	return function(p, x, y, d)
		return text(p, x, y, d, d, mark, math.floor(d * 0.78), c.white, "center", "bold")
	end
end

function K.bars(p, x, y, d)
	local v = box(p, x, y, d, d, nil)
	for i = 0, 2 do
		box(v, d * 0.14, d * (0.2 + i * 0.24), d * 0.72, d * 0.13, c.white, d * 0.07)
	end
	return v
end

-- Lacquered sheet with a gilded deco frame. Small boxes get the plain metal plate.
function K.panel(p, x, y, w, h, top, bottom, r, plate)
	r = r or 16
	local v = box(p, x, y, w, h, top or c.base, r)
	if K.dress(v, plate or (if math.min(w, h) >= 110 then "panel" else "seat"), w, h) then return v end
	K.grad(v, top or c.base, bottom or c.bg)
	K.stroke(v, c.gold, 1.8, 0.2)
	return v
end

-- Recessed glass for rows and lists.
function K.well(p, x, y, w, h, tint, r)
	local v = box(p, x, y, w, h, c.deep, r or 10)
	if not K.dress(v, "well", w, h, 1) then v.BackgroundTransparency = 0.45 end
	if tint then K.stroke(v, tint, 1.4, 0.35) end
	return v
end

-- List row in glass that takes the colour of its grade.
function K.row(p, x, y, w, h, tint)
	local v = box(p, x, y, w, h, c.deep, 10)
	if not K.dress(v, "chip", w, h, 1, K.rich(tint)) then
		v.BackgroundTransparency = 0.4
		K.stroke(v, tint, 1.5, 0.4)
	end
	return v
end

-- Slim metal border laid over a coloured card.
function K.rim(v, w, h, tint, fade)
	local edge = Art.part(v, "frame", -2, -2, w + 4, h + 4, tint, fade)
	if edge then edge.ZIndex = 3 else K.stroke(v, tint, 1.6, fade) end
	return edge
end

-- Glass rail filled with glowing liquid. Set the returned frame's width and tint it with K.pour.
function K.gauge(p, x, y, w, h, tint)
	local rail = box(p, x, y, w, h, c.deep, h / 2)
	if not K.dress(rail, "rail", w, h, 2) then rail.BackgroundTransparency = 0.35 end
	local bar = box(p, x, y, w, h, tint, h / 2)
	local fill = Art.part(bar, "liquid", 0, 0, w, h, tint)
	if fill then
		fill.Size = UDim2.fromScale(1, 1)
		bar.BackgroundTransparency = 1
	end
	return bar
end

function K.pour(bar, tint)
	local fill = bar:FindFirstChildOfClass("ImageLabel")
	if fill then fill.ImageColor3 = tint else bar.BackgroundColor3 = tint end
end

-- Light bloom that hugs a box: grades, targets, the next thing to press.
function K.halo(v, w, h, tint, fade)
	local rim = Art.part(v, "rim", -7, -7, w + 14, h + 14, tint, fade)
	if rim then
		rim.ZIndex = 2
	else
		K.stroke(v, tint, 3, fade)
	end
	return rim
end

-- Enamel counter on the corner of a button. `orb` is red, blue or gold.
function K.dot(p, x, y, caption, orb)
	local d = 30
	local v = box(p, x - d / 2, y - d / 2, d, d, nil, d / 2)
	v.ZIndex = 9
	if not Art.part(v, "orb_" .. (orb or "red"), 0, 0, d, d) then
		v.BackgroundColor3 = if orb == "blue" then hex("34557D") elseif orb == "gold" then c.bronze else hex("8C2C31")
		v.BackgroundTransparency = 0
		K.stroke(v, c.accent, 2)
	end
	local size = if #caption > 2 then 11 elseif #caption == 2 then 14 else 17
	local label = text(v, 0, -1, d, d, caption, size, c.white, "center", "display")
	label.ZIndex = 10
	K.outline(label, c.deep, 1.4)
	return v
end

-- Shaded yellow turns olive. Lean it towards amber before it fills a dark plate.
function K.rich(tint)
	local yellow = tint.R >= tint.G and tint.G > tint.R * 0.68 and tint.B < tint.R * 0.7
	return if yellow then Color3.new(tint.R, tint.G * 0.78, tint.B * 0.5) else tint
end

-- Metal name plate with cut ends, enamelled in any colour.
function K.tag(p, x, y, w, h, caption, tint, size)
	tint = K.rich(tint)
	local v = box(p, x, y, w, h, tint, 5)
	if not K.dress(v, "tag", w, h, 2, tint) then
		K.grad(v, tint:Lerp(c.white, 0.25), tint:Lerp(c.deep, 0.25))
		K.stroke(v, c.deep, 1.2, 0.2)
	end
	local label = K.fit(text(v, 5, -1, w - 10, h, caption, size or 13, c.white, "center", "bold"), 9)
	label.ZIndex = 5
	K.outline(label, tint:Lerp(c.deep, 0.82), 1.4)
	return v
end

-- Embossed word from the lettering sheet, or outlined type when it is missing there.
-- Returns the frame and its letters so that effects can throw them in one by one.
function K.words(p, word, x, y, w, h, tint)
	local host, letters = Art.words(p, word, x, y, w, h, tint)
	if host then return host, letters end
	local label = text(p, x, y, w, h, word, math.floor(h * 0.66), tint, "center", "display")
	K.outline(K.fit(label, 14), c.deep, if h >= 60 then 5 else 3)
	return label, {}
end

-- Endless soft breathing for the one thing the player should press next.
function K.pulse(v, amount, duration)
	if K.reduced then return end
	local fit = Instance.new("UIScale")
	fit.Parent = v
	local size, at = v.Size, v.Position
	v.AnchorPoint = Vector2.new(0.5, 0.5)
	v.Position = UDim2.fromOffset(at.X.Offset + size.X.Offset / 2, at.Y.Offset + size.Y.Offset / 2)
	Tween:Create(fit, TweenInfo.new(duration or 0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = amount or 1.04 }):Play()
end

-- Endless slow turn, one lap in the given seconds. Negative runs backwards.
function K.spin(v, seconds)
	if K.reduced or not v then return end
	local info = TweenInfo.new(math.abs(seconds), Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1)
	Tween:Create(v, info, { Rotation = if seconds < 0 then -360 else 360 }):Play()
end

-- Edge-to-edge playfield behind the safe area: the lounge out of focus,
-- slow light shafts and drifting gold dust.
function K.sky(p, still)
	local v = box(p, 0, 0, 1, 1, c.bg)
	v.Size = UDim2.fromScale(1, 1)
	v.ClipsDescendants = true
	K.gradSeq(v, ColorSequence.new({
		ColorSequenceKeypoint.new(0, hex("232C3D")),
		ColorSequenceKeypoint.new(0.55, hex("161C28")),
		ColorSequenceKeypoint.new(1, hex("080A10")),
	}), 90)
	if not Art.lounge(v) then return v end
	local function put(name, sx, sy, d, tint, fade)
		local f = Art.part(v, name, 0, 0, d, d, tint, fade)
		if f then
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(sx, sy)
		end
		return f
	end
	local shafts = put("rays", 0.5, 0.02, 1500, hex("D8C7A2"), 0.94)
	if not still then K.spin(shafts, 220) end
	for i = 1, 10 do
		local sx, sy = (i * 0.381 + 0.07) % 1, (i * 0.618 + 0.11) % 1
		local mote = put("glow", sx, sy, 8 + i % 4 * 5, hex("EBCF97"), 0.55)
		if mote and not still then
			local info = TweenInfo.new(5 + i % 5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
			Tween:Create(mote, info, { Position = UDim2.new(sx, i % 2 * 40 - 20, sy, -70), ImageTransparency = 0.85 }):Play()
		end
	end
	return v
end

function K.pill(p, x, y, w, h, caption, tint, size)
	local v = box(p, x, y, w, h, tint:Lerp(c.deep, 0.84), 5)
	if not K.dress(v, "chip", w, h, 1, K.rich(tint)) then K.stroke(v, tint, 1.3, 0.3) end
	K.fit(text(v, 6, 0, w - 12, h, caption, size or 13, tint, "center"), 8)
	return v
end

function K.diamond(p, x, y, d, color, fade)
	local a = box(p, x - d / 2, y - d / 2, d, d, color, math.max(1, d * 0.15))
	a.Rotation = 45
	a.BackgroundTransparency = fade or 0
	return a
end

function K.spark(p, x, y, d, color)
	local a = box(p, x - d / 2, y - d / 2, d, d, nil)
	if Art.part(a, "flare", -d * 0.45, -d * 0.45, d * 1.9, d * 1.9, color) then return a end
	box(a, d * 0.44, 0, d * 0.12, d, color, 4)
	box(a, 0, d * 0.44, d, d * 0.12, color, 4)
	K.diamond(a, d / 2, d / 2, d * 0.34, color)
	return a
end

function K.jewel(p, x, y, d, tint)
	local mount = K.diamond(p, x, y, d, c.accent)
	K.grad(mount, hex("FFF2BD"), hex("AD591F"), 61)
	local well = box(mount, d * 0.10, d * 0.10, d * 0.80, d * 0.80, c.night, d * 0.05)
	local stone = box(well, d * 0.06, d * 0.06, d * 0.68, d * 0.68, tint, d * 0.05)
	K.grad(stone, tint:Lerp(c.white, 0.40), tint:Lerp(c.deep, 0.48), 32)
	local cut = box(stone, d * 0.13, d * 0.13, d * 0.42, d * 0.42, tint, d * 0.06)
	K.grad(cut, tint:Lerp(c.white, 0.68), tint, 92)
	box(stone, d * 0.08, d * 0.08, d * 0.17, d * 0.06, c.white, d * 0.025)
	return mount
end

function K.filigree(p, x, y, w, shade)
	local v = box(p, x, y, w, 1, nil)
	for _, side in ipairs({ -1, 1 }) do
		local length = w / 2 - 24
		box(v, if side == 1 then w / 2 + 22 else 2, 0, length, 1, shade).BackgroundTransparency = 0.25
		K.diamond(v, w / 2 + side * 17, 0, 4, shade)
		K.diamond(v, w / 2 + side * (w / 2 - 2), 0, 4, shade, 0.28)
	end
	K.jewel(v, w / 2, 0, 13, c.purple)
end

function K.trim(p, w, h, tint)
	local inner = box(p, 7, 7, w - 14, h - 14, nil, 14)
	K.stroke(inner, tint, 1, 0.60)
	for _, x in ipairs({ 12, w - 12 }) do
		K.diamond(p, x, 12, 6, tint)
		K.diamond(p, x, h - 12, 6, tint)
	end
end

function K.sigil(p, x, y, d, tint, fade, rich)
	local seal = box(p, x - d / 2, y - d / 2, d, d, nil)
	if Art.part(seal, "sigil", 0, 0, d, d, tint, fade) then return seal end
	for i, frac in ipairs({ 0.99, 0.91, 0.72 }) do
		local m = d * (1 - frac) / 2
		local border = box(seal, m, m, d * frac, d * frac, nil, d)
		K.stroke(border, tint, if i == 1 then 1.5 else 1, fade)
	end
	for _, rotation in ipairs({ 0, 45 }) do
		local rect = box(seal, d * 0.18, d * 0.18, d * 0.64, d * 0.64, nil, 2)
		rect.Rotation = rotation
		K.stroke(rect, tint, 1, math.min(1, fade + 0.08))
	end
	local steps = if rich then 48 else 8
	for i = 1, steps do
		local r = i * 2 * math.pi / steps
		local dx, dy = d * 0.475 * math.cos(r), d * 0.475 * math.sin(r)
		if rich and i % 6 ~= 0 then
			local a = box(seal, d * 0.5 + dx - 1, d * 0.5 + dy - d * 0.009, 2, d * 0.018, tint)
			a.Rotation = math.deg(r) + 90
			a.BackgroundTransparency = fade
		else
			K.diamond(seal, d / 2 + dx, d / 2 + dy, d * 0.033, tint, math.max(0, fade - 0.09))
		end
	end
	return seal
end

function K.glow(p, x, y, d, tint)
	local light = Art.part(p, "glow", x - d / 2, y - d / 2, d, d, tint, 0.35)
	if light then return light end
	for i = 0, 5 do
		local r = d * (1 - i * 0.11)
		box(p, x - r / 2, y - r / 2, r, r, tint, d).BackgroundTransparency = 0.94
	end
end

function K.twinkle(p, x, y, d, tint)
	local jewel = K.spark(p, x, y, d, tint)
	local info = TweenInfo.new(1.6 + (x % 13) * 0.07, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	Tween:Create(jewel, info, { Rotation = 32 }):Play()
	return jewel
end

function K.pip(p, x, y, d, n, tint)
	if n == 1 then
		box(p, x - d * 0.5, y - d * 0.5, d, d, tint, d)
	elseif n == 2 then
		K.diamond(p, x, y, d * 0.83, tint)
	elseif n == 3 then
		box(p, x - d * 0.45, y - d * 0.45, d * 0.9, d * 0.9, tint, 1)
	elseif n == 4 then
		box(p, x - d * 0.57, y - d * 0.16, d * 1.14, d * 0.32, tint, 2)
		box(p, x - d * 0.16, y - d * 0.57, d * 0.32, d * 1.14, tint, 2)
	else
		K.spark(p, x, y, d * 1.45, tint)
	end
end

-- High-craft rarity card frame for S/G/P/X augment cards (metallic bevel + holographic sheen on P/X).
local surfaces={
	{"465162","2B3340","161B24","EEF2F6","AAB8CA"},
	{"6B4A25","45301A","1F1309","FAECC6","DCB468"},
	{"5A4574","3A2B4E","1A1126","EFE4F6","B49CCE"},
	{"7A2B2C","4F1A1D","220A0B","F8DCC4","D98A66"},
}
local function spectrum(colors)
	local stops = {}
	for i, tint in ipairs(colors) do
		table.insert(stops, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), tint))
	end
	return ColorSequence.new(stops)
end

-- Separate edge, interference film and light band. Motion affects the film only.
function K.cardFrame(v, w, h, tier, animated)
	local i = math.clamp(tier or 1, 1, 4)
	local swatch = surfaces[i]
	local bright, low = hex(swatch[4]), hex(swatch[5])
	if K.dress(v, "card_" .. i, w, h, 4) then
		if animated and i >= 2 then
			-- One soft band of light crosses the lacquer now and then.
			local band = box(v, 8, 8, w - 16, h - 16, bright, 8)
			band.ZIndex = 1
			band.BackgroundTransparency = 0.55
			local film = Instance.new("UIGradient")
			film.Rotation = 24
			film.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.42, 1),
				NumberSequenceKeypoint.new(0.5, 0.45),
				NumberSequenceKeypoint.new(0.58, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			film.Offset = Vector2.new(-1.1, 0)
			film.Parent = band
			local info = TweenInfo.new(2.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 1.2 + i * 0.3)
			Tween:Create(film, info, { Offset = Vector2.new(1.1, 0) }):Play()
		end
		local crest = Art.part(v, "crest_" .. i, w / 2 - 40, -19, 80, 34)
		if crest then crest.ZIndex = 6 end
		return K.grades[i]
	end
	local edge = K.stroke(v, Color3.new(1, 1, 1), if i > 2 then 5 else 4)
	local rim = Instance.new("UIGradient")
	rim.Color = spectrum({ low, bright, c.white, low, bright, low })
	rim.Rotation = 34
	rim.Parent = edge
	K.gradSeq(v, spectrum({ hex(swatch[1]), hex(swatch[2]), hex(swatch[3]) }), 76)
	local inset = box(v, 5, 5, w - 10, h - 10, nil, 15)
	K.stroke(inset, bright, 1, 0.68)
	local foil = box(v, 2, 2, w - 4, h - 4, c.white, 18)
	foil.BackgroundTransparency = if i >= 3 then 0.6 else 0.76
	local film = K.gradSeq(foil, spectrum({ low, bright, c.white, if i == 3 then c.blue else low, bright }), 30)
	film.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 1),
		NumberSequenceKeypoint.new(0.38, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.06),
		NumberSequenceKeypoint.new(0.55, 0.85),
		NumberSequenceKeypoint.new(0.63, 0.55),
		NumberSequenceKeypoint.new(0.78, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	if animated then
		local ts = TweenInfo.new(3.1 + i * 0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		film.Offset = Vector2.new(-0.87, 0)
		Tween:Create(film, ts, { Offset = Vector2.new(0.87, 0) }):Play()
		Tween:Create(rim, ts, { Rotation = 150 }):Play()
		v.MouseMoved:Connect(function(px, py)
			local pos, size = v.AbsolutePosition, v.AbsoluteSize
			film.Rotation = 26 + math.clamp((px - pos.X) / math.max(1, size.X), 0, 1) * 42
			rim.Offset = Vector2.new(0, math.clamp((py - pos.Y) / math.max(1, size.Y) - 0.5, -0.5, 0.5) * 0.3)
		end)
		v.MouseEnter:Connect(function()
			K.tween(foil, { BackgroundTransparency = 0.58 }, 0.2)
		end)
		v.MouseLeave:Connect(function()
			K.tween(foil, { BackgroundTransparency = if i >= 3 then 0.69 else 0.81 }, 0.24)
			K.tween(film, { Rotation = 30 }, 0.32)
		end)
	end
	for j = 1, i do
		K.diamond(v, w / 2 + (j - (i + 1) / 2) * 12, 5, if i == 4 then 9 else 7, bright, 0.07)
	end
	return K.grades[i]
end

-- A rotating dial behind the art leaves the type and touch targets stationary.
function K.relic(parent, rect, card, accent, animated, span)
	local d = rect.w
	local cx, cy = rect.x + d / 2, rect.y + d / 2
	if d >= 64 then
		local warm = K.rich(accent)
		local shafts = Art.part(parent, "rays", cx - d * 0.86, cy - d * 0.86, d * 1.72, d * 1.72, warm, 0.4)
		if animated then K.spin(shafts, -46) end
		K.glow(parent, cx, cy, d * 1.6, warm)
		local seal = K.sigil(parent, cx, cy, d * 1.26, accent, 0.55, false)
		if animated and card.tier >= 2 then K.spin(seal, 38 - card.tier * 4) end
		if span then
			for _, side in ipairs({ -1, 1 }) do
				local gap = d * 0.69
				local len = span * 0.5 - gap - 31
				local x = cx + side * gap
				if len >= 13 then
					local beam = box(parent, if side == 1 then x else x - len, cy, len, 1, accent)
					beam.BackgroundTransparency = 0.45
					K.diamond(parent, x + side * len, cy, 5, accent, 0.3)
					K.diamond(parent, x, cy, 6, accent, 0.1)
					K.twinkle(parent, x + side * len * 0.45, cy - side * d * 0.29, 10, accent)
				end
			end
		end
	end
	K.emblem(parent, rect.x, rect.y, d, card, accent)
end

function K.motif(parent, style, x, y, d, tint, fade)
	local key = style.motif
	local function line(cx, cy, w, h, rot)
		local f = box(parent, cx - w / 2, cy - h / 2, w, h, tint, h / 2)
		f.Rotation = rot
		f.BackgroundTransparency = fade
	end
	if key == "diamond" or key == "seal" then
		local frame = box(parent, x - d / 3, y - d / 3, d * 2 / 3, d * 2 / 3, nil, d / 10)
		frame.Rotation = if key == "seal" then 0 else 45
		K.stroke(frame, tint, math.max(1, d * 0.1), fade)
		K.diamond(parent, x, y, d / 4, tint, fade)
	elseif key == "leaf" or key == "wave" or key == "bolt" then
		for i = -1, 1 do
			local a = if key == "leaf" then i * 36 - 90 elseif key == "wave" then -22 else -55
			line(x + i * d * 0.27, y + math.abs(i) * d * 0.09, d * (if i == 0 then 0.7 else 0.5), d * 0.14, a)
		end
	else
		for i = 0, (if key == "sun" then 3 else 1) do
			line(x, y, d, d * 0.14, i * (if key == "sun" then 45 else 90))
		end
	end
end

function K.badge(p, x, y, d, style)
	local tint = hex(style.foil)
	local medallion = box(p, x, y, d, d, hex(style.shadow), d / 2)
	if K.dress(medallion, "medal", d, d, d * 0.05) then
		K.glow(medallion, d / 2, d / 2, d * 0.95, hex(style.rim))
		if Art.icon(medallion, style.icon, d * 0.13, d * 0.13, d * 0.74) then return medallion end
	end
	K.grad(medallion, hex(style.felt), hex(style.shadow), 54)
	local edge = K.stroke(medallion, tint, 1.6, 0.13)
	if style.frame then
		local foil = Instance.new("UIGradient")
		foil.Color = spectrum({ tint, c.white, hex(style.rim), c.white, tint })
		foil.Rotation = 45
		edge.Color = Color3.new(1, 1, 1)
		foil.Parent = edge
		if d >= 40 and not K.reduced then
			Tween
				:Create(
					foil,
					TweenInfo.new(5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
					{ Rotation = 405 }
				)
				:Play()
		end
	end
	if not Art.icon(medallion, style.icon, d * 0.09, d * 0.09, d * 0.82) then
		K.motif(medallion, style, d / 2, d / 2, d * 0.6, tint, 0)
	end
	return medallion
end

function K.sticker(p, index, x, y, d)
	local pic = Art.sticker(p, index, x, y, d)
	if pic then
		return pic
	end
	local f = box(p, x, y, d, d, c.deep, d / 2)
	K.stroke(f, c.gold, 1.8)
	text(
		f,
		2,
		0,
		d - 4,
		d,
		(
			{ "^o^", "XD", "O_O", "(_ _)", "; )", "T_T", ">_<", "B )", "♥", "Zzz", "O.O", "-_-", "WIN", "7", "WOW", "GG" }
		)[index],
		math.floor(d * 0.3),
		c.white,
		"center",
		"display"
	)
	return f
end

function K.avatar(p, x, y, size, seat, empty)
	local accent = if empty then c.edge else K.seats[seat]
	local v = box(p, x, y, size, size, accent, math.floor(size * 0.35))
	K.grad(v, accent, accent:Lerp(c.bg, 0.2), 62)
	local m = size / 48
	local function dot(a, b, w, h, r, tint)
		return box(v, m * a, m * b, m * w, m * h, tint or c.bg, m * r)
	end
	if empty then
		dot(14, 22, 20, 4, 2, c.dim)
		dot(22, 14, 4, 20, 2, c.dim)
	else
		if seat == 2 then
			dot(9, 8, 10, 10, 3).Rotation = 26
			dot(29, 8, 10, 10, 3).Rotation = -26
		elseif seat == 3 then
			dot(22, 5, 4, 10, 2)
			dot(19, 4, 10, 6, 3)
		elseif seat == 4 then
			dot(8, 6, 9, 16, 5).Rotation = -22
			dot(31, 6, 9, 16, 5).Rotation = 22
		else
			dot(15, 8, 18, 5, 3)
			for i = 1, 3 do
				dot(7 + 7 * i, if i == 2 then 2 else 4, 5, 9, 2, c.night).Rotation = 20 * (i - 2)
			end
		end
		dot(7, 12, 34, 25, 9)
		dot(14, 19, 5, if seat == 2 then 4 else 9, 3, accent)
		dot(29, 19, 5, 9, 3, accent)
		if seat == 4 or seat == 1 then
			dot(21, 29, 6, 3, 2, accent)
		end
	end
	return v
end

-- Tactile glossy Rummikub tile with specular top sheen, joker holo tint, and converted star badge.
function K.tile(p, x, y, w, h, t, fn, chosen, fresh, blocked, subLabel)
	local player=t.placedBy and K.players[t.placedBy]
	local placedSkin=if t.placedBy then (player and player.wear and player.wear.tile) or "ivory" else K.wear.tile
	local style=Wardrobe.style(t.skin or placedSkin)
	local isJ = t.joker == true or t.n == 0
	local faceColor = if t.sealed then hex("D9C7C2") elseif blocked
		then hex("D9C7C2")
		elseif isJ then hex("EDE4F1")
		elseif chosen then hex("FBEBC0")
		else hex(style.face)
	local suit = if isJ then 5 else t.c
	local tint = K.inks[suit]
	local depth = math.max(3, math.floor(w / 12))
	local v = K.hit(p, x, y, w, h, fn, 8)
	v.Name = "Tile " .. tostring(t.id or t.n)
	local r = math.round(w * 0.16)
	local movable = box(v, 0, if chosen then -5 else 0, w, h, nil)
	local wall = if chosen then c.gold elseif fresh then hex("B98838") elseif isJ then hex("8A6FA8") else hex(style.rim)
	local kx, ky = w / 102, h / 133
	local face
	if Art.part(movable, "tile_side", -5 * kx, -4 * ky, 112 * kx, 144 * ky, wall:Lerp(c.white, 0.12)) then
		-- Molded piece: tinted side wall below, polished face with a thumb rest above.
		depth = h - 124 * ky
		face = box(movable, 0, 0, w, h - depth, nil, r)
		Art.part(face, "tile_face", -5 * kx, -4 * ky, 112 * kx, 144 * ky, faceColor)
		if chosen then
			K.halo(face, w, h - depth, c.accent)
		elseif fresh then
			K.stroke(face, c.gold, 1.8)
		elseif isJ then
			K.stroke(face, hex("8E6BB0"), 1.4, 0.2)
		end
	else
		box(movable, 0, depth + 1, w, h - depth, c.deep, r).BackgroundTransparency = 0.42
		box(movable, 0, depth - 1, w, h - depth, wall, r)
		face = box(movable, 0, 0, w, h - depth, faceColor, r)
		K.grad(face, faceColor, faceColor:Lerp(hex(style.rim), 0.14))
		K.stroke(face, if chosen then c.accent elseif fresh then c.gold elseif isJ then hex("8E6BB0") else hex("8A7059"), if chosen then 2.8 elseif fresh or isJ then 1.7 else 1, if chosen or fresh then 0 else 0.5)
	end

	local decorated = w>=31 and Art.inlay(face,style,0,0,w,h-depth,if blocked then 0.72 elseif w>=48 then 0.03 else 0.17)
	if not decorated and w>=39 then
		K.motif(face,style,w*0.82,h*0.77,w*0.21,hex(style.rim),0.2)
		local border=box(face,3,3,w-6,h-depth-6,nil,math.max(1,r-2))
		K.stroke(border,hex(style.rim),if w>70 then 1.75 else 0.9,0.49)
	end
	local font = math.floor(math.min(w * (if decorated and t.n>=10 then 0.52 else 0.62), h * 0.50))
	local value = if isJ then "J" else t.n
	local mid, tall, wide = h * 0.33, h * 0.385, w * (if decorated and t.n >= 10 then 0.64 else 0.78)
	-- A light lower lip makes the numeral look engraved.
	if w >= 34 then Art.numeral(face, value, w / 2, mid + 1.2, tall, wide, Color3.new(1, 1, 1), 0.25) end
	if not Art.numeral(face, value, w / 2, mid, tall, wide, tint) then
		text(face, 0, h * 0.06, w, h * 0.56, value, font, tint, "center", "display")
	end
	if subLabel and subLabel ~= "" then
		text(face, 1, h * 0.65, w - 2, h * 0.25, subLabel, math.max(9, math.floor(w * 0.21)), tint, "center", "display")
	else
		K.pip(face, w * 0.5, h * 0.70, math.max(6, w * 0.17), suit, tint)
	end

	-- Alchemy-converted tile indicator badge
	if t.converted then
		local dot = box(face, 2, 2, math.max(9, w * 0.21), math.max(9, w * 0.21), c.emerald, 9)
		K.stroke(dot, c.deep, 1, 0.2)
		K.spark(dot, dot.Size.X.Offset / 2, dot.Size.Y.Offset / 2, dot.Size.X.Offset * 0.75, c.white)
	end

	if t.sealed then
		v.Name = "SealedTile " .. tostring(t.id)
		-- Keep the colour and numeral readable. A brass padlock replaces the pip.
		local ink, gold = hex("301726"), hex("FFD7A1")
		local bh = math.clamp(h * 0.29, 12, 25)
		local lock = box(face, 1, h * 0.56, w-2, bh, ink, 3)
		lock.Name = "SealClock"
		K.stroke(lock, hex("C06059"), 1.1)
		local cx = w * 0.24
		local shackle = box(lock, cx-bh*0.15, bh*0.16, bh*0.30, bh*0.4, nil, 8)
		K.stroke(shackle, gold, 1.5)
		box(lock, cx-bh*0.24, bh*0.4, bh*0.48, bh*0.42, gold, 2)
		K.fit(text(lock, w*0.43, 0, w*0.5, bh, tostring(t.sealed) .. (if w >= 41 then "턴" else ""), math.floor(bh*0.75), gold, "center", "bold"), 8)
	elseif blocked then
		local slash = box(face, w * 0.1, h * 0.44, w * 0.8, 3, hex("8C2C31"), 2)
		slash.Rotation = -36
	elseif chosen then
		local badge = box(face, w - 15, -3, 16, 16, c.accent, 8)
		K.stroke(badge, c.night, 1.2, 0.2)
		box(badge, 3, 8, 5, 2, c.night, 1).Rotation = 43
		box(badge, 6, 7, 8, 2, c.night, 1).Rotation = -48
	end
	if fn then
		K.hover(v, movable, 3)
	end
	return v
end

function K.toast(p, x, y, w, h, caption, tint)
	local a = box(p, x, y, w, h, tint:Lerp(c.deep, 0.8), 8)
	a.Active = false
	if not K.dress(a, "chip", w, h, 2, K.rich(tint)) then
		a.BackgroundTransparency = 0.08
		K.stroke(a, tint, 1.5, 0.15)
	end
	local lbl = text(a, 10, 0, w - 20, h, caption, 15, c.white, "center", "bold")
	lbl.Active = false
	return a
end

-- 10 distinct high-craft layered category emblems!
function K.emblem(p, x, y, d, card, accent)
	local cat = if card then (card.category or "combo") else "crown"
	local v = box(p, x, y, d, d, nil)
	if Art.card(v,card,0,0,d) then return v end
	local dark = accent:Lerp(c.bg, 0.80)
	local function part(a, b, w, h, r, color, rot)
		local t = box(v, d * a / 100, d * b / 100, d * w / 100, d * h / 100, color or accent, d * r / 100)
		if rot then t.Rotation = rot end
		return t
	end
	if d >= 72 then
		K.glow(v, d * 0.5, d * 0.5, d * 1.38, accent)
		K.sigil(v, d * 0.5, d * 0.5, d * 1.06, accent, 0.52, false)
	end
	local rim = part(7, 7, 86, 86, 43, dark)
	K.grad(rim, accent:Lerp(dark, 0.68), c.deep, 68)
	K.stroke(rim, accent, math.max(1.5, d * 0.025), 0.12)
	local innerRing = part(14, 14, 72, 72, 36, nil)
	K.stroke(innerRing, c.white, 1, 0.68)

	if cat == "attack" then
		-- Glossy bomb orb + golden fuse + fiery spark burst
		local orb = part(25, 34, 48, 48, 24, hex("1A1026"))
		K.grad(orb, hex("4A2540"), hex("12091E"), 55)
		K.stroke(orb, accent, 1.5, 0.25)
		part(34, 42, 14, 7, 4, c.white, -32).BackgroundTransparency = 0.35
		part(50, 23, 18, 7, 3, c.gold, -28)
		part(46, 28, 12, 10, 2, c.gold, 28)
		K.spark(v, d * 0.72, d * 0.22, d * 0.26, hex("FFCE44"))
		K.spark(v, d * 0.72, d * 0.22, d * 0.15, hex("FF5050"))
	elseif cat == "joker" then
		-- Fanned twin gilded jester cards + royal diamond crest
		local back = part(21, 27, 36, 50, 6, accent:Lerp(c.bg, 0.35), -18)
		K.stroke(back, c.white, 1, 0.5)
		local front = part(38, 23, 38, 52, 6, hex("F5EAFF"), 12)
		K.stroke(front, accent, 1.6, 0.1)
		K.diamond(front, d * 0.19, d * 0.26, d * 0.20, hex("8E3BFF"))
		K.spark(v, d * 0.25, d * 0.24, d * 0.15, c.white)
		K.spark(v, d * 0.82, d * 0.72, d * 0.14, c.gold)
	elseif cat == "economy" then
		-- Stacked 3D beveled gold coins with diamond embossing
		part(23, 47, 48, 28, 14, hex("9C6214"))
		part(23, 41, 48, 28, 14, hex("FFBC42"))
		local topCoin = part(26, 24, 48, 30, 15, hex("FFE388"))
		K.grad(topCoin, hex("FFF2B0"), hex("E89A20"), 75)
		K.stroke(topCoin, hex("FFFDF2"), 1.2, 0.35)
		K.diamond(topCoin, d * 0.24, d * 0.15, d * 0.16, hex("B3630F"))
		K.spark(v, d * 0.76, d * 0.24, d * 0.16, c.white)
	elseif cat == "comeback" then
		-- Ornate safe vault door with spokes & glowing gem handle
		local door = part(22, 22, 56, 56, 12, hex("2B1E42"))
		K.stroke(door, accent, 2, 0.15)
		local wheel = part(33, 33, 34, 34, 17, nil)
		K.stroke(wheel, c.gold, 2.5, 0.05)
		part(48, 30, 4, 40, 2, c.gold)
		part(30, 48, 40, 4, 2, c.gold)
		K.diamond(v, d * 0.50, d * 0.50, d * 0.15, c.emerald)
	elseif cat == "defense" then
		-- Layered heraldic heater shield with sapphire core
		part(24, 22, 52, 38, 8, accent:Lerp(c.deep, 0.2))
		K.diamond(v, d * 0.50, d * 0.56, d * 0.38, accent)
		local face = part(29, 27, 42, 32, 6, hex("1F2F56"))
		K.stroke(face, hex("9CF0FF"), 1.4, 0.15)
		part(47, 29, 6, 40, 2, hex("9CF0FF"))
		part(31, 41, 38, 6, 2, hex("9CF0FF"))
		K.diamond(v, d * 0.50, d * 0.44, d * 0.16, c.white)
	elseif cat == "time" then
		-- Ornate golden hourglass with falling sand beam
		part(27, 20, 46, 7, 3, c.gold)
		part(27, 73, 46, 7, 3, c.gold)
		K.diamond(v, d * 0.50, d * 0.35, d * 0.26, hex("485C99"))
		K.diamond(v, d * 0.50, d * 0.65, d * 0.26, hex("485C99"))
		part(40, 35, 20, 8, 2, hex("FFE082"))
		part(48, 43, 4, 18, 2, hex("FFE082"))
		part(36, 65, 28, 7, 3, hex("FFBC42"))
	elseif cat == "luck" then
		-- Tilted 3D ivory-gold die with crisp recessed pips
		local die = part(25, 25, 50, 50, 11, hex("FFF8E7"), -15)
		K.grad(die, hex("FFFFFF"), hex("DFC6B2"), 75)
		K.stroke(die, accent, 1.8, 0.1)
		for _, pt in ipairs({ { 12, 12 }, { 38, 12 }, { 25, 25 }, { 12, 38 }, { 38, 38 } }) do
			box(die, (pt[1] - 4.5) * d / 100, (pt[2] - 4.5) * d / 100, d * 0.09, d * 0.09, hex("D13054"), d * 0.05)
		end
		K.spark(v, d * 0.80, d * 0.22, d * 0.16, c.gold)
	elseif cat == "alchemy" then
		-- Glowing round-bottom potion flask + rising bubbles
		part(41, 18, 18, 18, 3, hex("D6ECFF"))
		part(38, 15, 24, 6, 3, c.bronze)
		local bulb = part(25, 34, 50, 48, 24, hex("1C2F4C"))
		K.stroke(bulb, hex("AEEFFF"), 1.6, 0.2)
		part(29, 50, 42, 28, 14, hex("6DE6BB"))
		part(33, 48, 12, 5, 3, c.white, -24).BackgroundTransparency = 0.4
		box(v, d * 0.44, d * 0.24, d * 0.07, d * 0.07, hex("9CF7D0"), 6)
		box(v, d * 0.56, d * 0.16, d * 0.05, d * 0.05, c.white, 6)
	elseif cat == "rulebreak" then
		-- Shattered neon-violet prism crystal + fracture shards
		K.diamond(v, d * 0.46, d * 0.50, d * 0.40, hex("D36BFF"))
		local rift = part(45, 20, 6, 62, 2, c.white, 24)
		K.stroke(rift, hex("7BF4FF"), 1, 0.2)
		K.diamond(v, d * 0.72, d * 0.30, d * 0.16, hex("7BF4FF"))
		K.diamond(v, d * 0.28, d * 0.70, d * 0.14, hex("FF8AF0"))
		K.spark(v, d * 0.50, d * 0.50, d * 0.22, c.white)
	else
		-- Royal triple-spired jeweled crown (combo & victory)
		for i = 0, 2 do
			local dx = i * 21
			part(24 + dx, if i == 1 then 26 else 38, 10, 25, 3, c.gold, (i - 1) * 20)
			local tip = part(19 + i * 26, if i == 1 then 18 else 29, 10, 10, 5, if i == 1 then hex("FF5C7C") else hex("88EEFF"))
			K.stroke(tip, c.white, 1, 0.35)
		end
		local band = part(25, 48, 50, 15, 4, c.gold)
		K.grad(band, hex("FFF1A8"), hex("D6841A"), 90)
		part(27, 65, 46, 7, 3, hex("A96012"))
		K.diamond(v, d * 0.50, d * 0.55, d * 0.11, c.white)
	end
	return v
end

function K.scroll(p, x, y, w, h, canvasHeight, positions, key)
	local view = make("ScrollingFrame", p, x, y, w, h)
	view.ScrollBarThickness = 5
	view.ScrollBarImageColor3 = c.edge
	view.CanvasSize = UDim2.fromOffset(0, canvasHeight)
	view.ScrollingDirection = Enum.ScrollingDirection.Y
	view.CanvasPosition = Vector2.new(0, math.clamp(positions[key] or 0, 0, math.max(0, canvasHeight - h)))
	view:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		positions[key] = view.CanvasPosition.Y
	end)
	return view
end

return K
