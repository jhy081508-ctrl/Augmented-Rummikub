-- Native Roblox widgets & high-craft procedural graphics (zero external texture dependencies).
local Tween = game:GetService("TweenService")
local K = {}
local hex = Color3.fromHex
local c = {
	bg = hex("150A29"),
	deep = hex("0B0416"),
	base = hex("27163F"),
	tile = hex("362154"),
	raised = hex("583688"),
	edge = hex("725594"),
	dim = hex("BDAAD7"),
	sub = hex("E1D4F4"),
	white = hex("FFF7E6"),
	accent = hex("FFDC88"),
	bronze = hex("AE681B"),
	active = hex("4E2873"),
	night = hex("331742"),
	gold = hex("FFBE50"),
	purple = hex("C997FF"),
	blue = hex("76E4FF"),
	danger = hex("FF6B8A"),
	felt = hex("3C1D56"),
	feltDark = hex("200F36"),
	red = hex("5E213C"),
	emerald = hex("4DE8A8"),
}
K.c = c
K.grades = { hex("D5E2F5"), hex("FFC857"), hex("C684FF"), hex("FF7474") }
K.seats = { c.accent, hex("FF8B9D"), hex("BC99FF"), hex("8AE0FF") }
K.inks = { hex("DA3154"), hex("2461CE"), hex("232030"), hex("D66E0A"), hex("8733C8") }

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

local styles = {
	primary = { c.accent, hex("F5AD37"), hex("9C4B10"), c.night },
	rune = { hex("A075F3"), hex("713CD2"), hex("40207C"), hex("FFF6E0") },
	ability = { hex("D3ADFF"), hex("AC76FC"), hex("6936B6"), hex("2B104C") },
	quiet = { c.tile, c.tile, c.deep, c.sub },
	secondary = { hex("583779"), hex("432564"), c.deep, c.white },
	off = { hex("2D1C49"), hex("2D1C49"), hex("170D2E"), hex("A591BE") },
	red = { hex("FF92A5"), hex("FF6B84"), hex("A13A60"), hex("401932") },
	split = { hex("7BE3FF"), hex("38A7DC"), hex("184F78"), hex("082237") },
}
function K.button(p, x, y, w, h, caption, style, fn, size)
	local palette = styles[if fn then style else "off"] or styles.secondary
	local v = K.hit(p, x, y, w, h, fn, 11)
	v.Name = "Action · " .. caption
	local depth = if h >= 50 then 4 else 2
	box(v, 0, depth, w, h - depth, palette[3], 11)
	local face = box(v, 0, 0, w, h - depth, palette[1], 11)
	if palette[1] ~= palette[2] then
		K.grad(face, palette[1], palette[2])
	end
	if fn then
		K.stroke(face, if style == "quiet" or style == "secondary" then c.edge else c.white, 1, 0.56)
		K.hover(v, face)
		if style == "primary" and h >= 50 and w >= 185 then
			local inset = box(face, 4, 4, w - 8, h - depth - 8, nil, 8)
			K.stroke(inset, hex("FFF0B1"), 1.3, 0.18)
			for _, a in ipairs({ 17, w - 17 }) do
				K.diamond(face, a, (h - depth) / 2, 6, c.bronze, 0.15)
			end
		end
	end
	text(face, 3, 0, w - 6, h - depth, caption, size or 18, palette[4], "center")
	return v
end

function K.pill(p, x, y, w, h, caption, tint, size)
	local v = box(p, x, y, w, h, tint:Lerp(c.bg, 0.80), h / 2)
	K.stroke(v, tint, 1.1, 0.45)
	text(v, 2, 0, w - 4, h, caption, size or 13, tint, "center")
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
function K.cardFrame(v, w, h, tier, animateFX)
	local accent = K.grades[math.clamp(tier or 1, 1, 4)]
	if tier == 1 then
		K.gradSeq(v, ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("485675")),
			ColorSequenceKeypoint.new(0.45, hex("242840")),
			ColorSequenceKeypoint.new(1, hex("151526")),
		}), 78)
		K.stroke(v, accent, 1.8, 0.08)
		local inset = box(v, 5, 5, w - 10, h - 10, nil, 16)
		K.stroke(inset, hex("FFFFFF"), 1, 0.72)
	elseif tier == 2 then
		K.gradSeq(v, ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("755122")),
			ColorSequenceKeypoint.new(0.4, hex("3B2518")),
			ColorSequenceKeypoint.new(1, hex("1C0F29")),
		}), 75)
		K.stroke(v, accent, 2.2, 0.04)
		K.trim(v, w, h, accent)
		K.jewel(v, w * 0.5, 0, 14, hex("FF9444")).ZIndex = 2
	elseif tier == 3 then
		K.gradSeq(v, ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("6A34A8")),
			ColorSequenceKeypoint.new(0.5, hex("2D1B5E")),
			ColorSequenceKeypoint.new(1, hex("16264B")),
		}), 65)
		local border = K.stroke(v, c.white, 2.6, 0.02)
		local bg = Instance.new("UIGradient")
		bg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("FF8AF0")),
			ColorSequenceKeypoint.new(0.5, hex("9D6CFF")),
			ColorSequenceKeypoint.new(1, hex("5FEAFF")),
		})
		bg.Rotation = 35
		bg.Parent = border
		K.trim(v, w, h, hex("B4F0FF"))
		K.jewel(v, w * 0.5, 0, 16, hex("80ECFF")).ZIndex = 2
		if animateFX then
			K.twinkle(v, 22, 22, 12, hex("80ECFF"))
			K.twinkle(v, w - 22, 22, 12, hex("FF9FF3"))
		end
	else
		K.gradSeq(v, ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("8F2442")),
			ColorSequenceKeypoint.new(0.42, hex("3D1330")),
			ColorSequenceKeypoint.new(1, hex("14081F")),
		}), 70)
		local border = K.stroke(v, c.white, 3.0, 0.0)
		local bg = Instance.new("UIGradient")
		bg.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("FFE680")),
			ColorSequenceKeypoint.new(0.5, hex("FF4E70")),
			ColorSequenceKeypoint.new(1, hex("FFD36E")),
		})
		bg.Rotation = 25
		bg.Parent = border
		local inset = box(v, 6, 6, w - 12, h - 12, nil, 15)
		K.stroke(inset, hex("FFE184"), 1.5, 0.25)
		K.jewel(v, w * 0.5, 0, 19, hex("FF4F6F")).ZIndex = 2
		for _, dx in ipairs({ 14, w - 14 }) do
			K.diamond(v, dx, 14, 8, hex("FFE184"))
			K.diamond(v, dx, h - 14, 8, hex("FFE184"))
		end
		if animateFX then
			K.twinkle(v, 24, 34, 15, hex("FFE680"))
			K.twinkle(v, w - 24, 34, 15, hex("FF748C"))
		end
	end

	-- Diagonal specular light sheen sweep on P/X cards (kept at ZIndex 1 behind foreground content)
	if animateFX and tier and tier >= 3 then
		local sheen = box(v, 0, 0, w, h, c.white, 19)
		sheen.Active = false
		sheen.ZIndex = 1
		sheen.ClipsDescendants = true
		sheen.BackgroundTransparency = 0.88
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.45, 1),
			NumberSequenceKeypoint.new(0.50, 0.35),
			NumberSequenceKeypoint.new(0.55, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Rotation = 28
		g.Offset = Vector2.new(-1.1, 0)
		g.Parent = sheen
		task.spawn(function()
			while sheen.Parent do
				g.Offset = Vector2.new(-1.1, 0)
				local ok, tw = pcall(function()
					return Tween:Create(g, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Offset = Vector2.new(1.1, 0) })
				end)
				if ok and tw then
					tw:Play()
					tw.Completed:Wait()
				end
				task.wait(1.6)
			end
		end)
	end
	return accent
end

function K.logo(p, x, y)
	local v = box(p, x, y, 258, 46, nil)
	local back = box(v, 3, 7, 24, 32, c.purple, 6)
	back.Rotation = -17
	local front = box(v, 16, 6, 24, 33, c.accent, 6)
	front.Rotation = 11
	K.jewel(front, 12, 16, 15, hex("8742E2"))
	text(v, 54, 0, 105, 46, "RUMMY", 24, c.white, nil, "display")
	text(v, 152, 0, 103, 46, "CHAOS", 24, c.accent, nil, "display")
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
	local isJ = t.joker == true or t.n == 0
	local faceColor = if blocked
		then hex("E2C6CC")
		elseif isJ then hex("F4E8FF")
		elseif chosen then hex("FFF1BD")
		else hex("FFFCF2")
	local suit = if isJ then 5 else t.c
	local tint = K.inks[suit]
	local depth = math.max(3, math.floor(w / 12))
	local v = K.hit(p, x, y, w, h, fn, 8)
	v.Name = "Tile " .. tostring(t.id or t.n)
	local r = math.round(w * 0.16)
	local movable = box(v, 0, if chosen then -5 else 0, w, h, nil)
	box(movable, 0, depth + 1, w, h - depth, c.deep, r).BackgroundTransparency = 0.42
	box(
		movable, 0, depth - 1, w, h - depth,
		if chosen then c.gold elseif fresh then c.bronze elseif isJ then hex("9E77D9") else hex("C2A88D"),
		r
	)
	local face = box(movable, 0, 0, w, h - depth, faceColor, r)
	if isJ then
		K.gradSeq(face, ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("FFF4FF")),
			ColorSequenceKeypoint.new(0.5, hex("E8D5FF")),
			ColorSequenceKeypoint.new(1, hex("D5ECFF")),
		}), 55)
	else
		K.grad(face, faceColor, faceColor:Lerp(hex("D7BCA4"), 0.17))
	end
	-- Top ivory specular sheen
	local gloss = box(face, 3, 2, w - 6, math.max(4, math.floor(h * 0.13)), c.white, math.max(2, r - 2))
	gloss.BackgroundTransparency = 0.62

	if chosen then
		K.stroke(face, c.accent, 2.8)
	elseif fresh then
		K.stroke(face, hex("FFD770"), 1.8)
	elseif isJ then
		K.stroke(face, hex("9D5AFF"), 1.6, 0.25)
	elseif w > 100 then
		K.stroke(face, c.deep, 1.7, 0.63)
		local inset = box(face, 8, 8, w - 16, h - depth - 16, nil, r - 4)
		K.stroke(inset, tint, 2, 0.66)
		K.pip(face, 23, 23, 11, suit, tint)
		K.pip(face, w - 23, h - depth - 23, 11, suit, tint)
	else
		K.stroke(face, hex("8A7059"), 1, 0.68)
	end

	local font = math.floor(math.min(w * 0.62, h * 0.50))
	text(face, 0, h * 0.08, w, h * 0.56, if isJ then "J" else t.n, font, tint, "center", "display")
	if subLabel and subLabel ~= "" then
		text(face, 1, h * 0.65, w - 2, h * 0.25, subLabel, math.max(9, math.floor(w * 0.21)), tint, "center", "display")
	else
		K.pip(face, w * 0.5, h * 0.74, math.max(6, w * 0.16), suit, tint)
	end

	-- Alchemy-converted tile indicator badge
	if t.converted then
		local dot = box(face, 2, 2, math.max(9, w * 0.21), math.max(9, w * 0.21), c.emerald, 9)
		K.stroke(dot, c.deep, 1, 0.2)
		K.spark(dot, dot.Size.X.Offset / 2, dot.Size.Y.Offset / 2, dot.Size.X.Offset * 0.75, c.white)
	end

	if blocked then
		local slash = box(face, w * 0.1, h * 0.44, w * 0.8, 3, hex("A31433"), 2)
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
	local a = box(p, x, y, w, h, tint:Lerp(c.deep, 0.72), 10)
	a.Active = false
	a.BackgroundTransparency = 0.08
	K.stroke(a, tint, 1.5, 0.15)
	local lbl = text(a, 10, 0, w - 20, h, caption, 15, c.white, "center", "bold")
	lbl.Active = false
	return a
end

-- 10 distinct high-craft layered category emblems!
function K.emblem(p, x, y, d, card, accent)
	local cat = if card then (card.category or "combo") else "crown"
	local v = box(p, x, y, d, d, nil)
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
		part(29, 50, 42, 28, 14, hex("4DE8A8"))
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
