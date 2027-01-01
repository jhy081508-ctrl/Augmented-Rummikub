-- Native Roblox widgets & high-craft procedural graphics (zero external texture dependencies).
local Tween = game:GetService("TweenService")
local Art=require(script.Parent:WaitForChild("Art"))
local Profiles = require(script.Parent:WaitForChild("Activation"):WaitForChild("Profiles"))
local Wardrobe=require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Wardrobe"))
local Arena = require(script.Parent:WaitForChild("Arena"))
local K = {wear={},players={}}
local hex = Color3.fromHex
local Style = require(script.Parent:WaitForChild("TableStyle"))
local c = Style.colors
K.c, K.grades, K.seats, K.inks = c, Style.grades, Style.seats, Style.inks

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
	if K.reduced then return end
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

local styles = Style.buttons
K.styles = styles

-- Gilded key cap: painted bezel and enamel face that sinks when pressed.
function K.cap(p, x, y, w, h, style, fn, name, focus)
	local key = if fn then (if styles[style] then style else "secondary") else "off"
	local palette = styles[key]
	local r = math.min(5, math.floor(h * 0.12))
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
		local function sink(d, shade, fade)
			if not K.reduced then K.tween(face, { Position = UDim2.fromOffset(origin.X.Offset, origin.Y.Offset + d) }, 0.07) end
			if skin then K.tween(skin, { ImageColor3 = shade }, 0.09) end
			if focus then
				if K.reduced then focus.ImageTransparency = fade
				else K.tween(focus, { ImageTransparency = fade }, 0.09) end
			end
		end
		local lit, rest, down = Color3.new(1, 1, 1), hex("F2F1EC"), hex("B2ABA2")
		if skin then skin.ImageColor3 = rest end
		-- Reflect light across the plate, never scale or move the hit rectangle.
		if skin and key == "play" and not K.reduced then
			local sheen = K.gradSeq(skin, ColorSequence.new({
				ColorSequenceKeypoint.new(0, hex("EDDABE")),
				ColorSequenceKeypoint.new(0.5, lit),
				ColorSequenceKeypoint.new(1, hex("EDDABE")),
			}), 20)
			sheen.Offset = Vector2.new(-0.42, 0)
			Tween:Create(sheen, TweenInfo.new(3.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Offset = Vector2.new(0.42, 0) }):Play()
		end
		v.MouseEnter:Connect(function() sink(-1, lit, 0.54) end)
		v.MouseLeave:Connect(function() sink(0, rest, 1) end)
		v.MouseButton1Down:Connect(function() sink(2, down, 0.02) end)
		v.MouseButton1Up:Connect(function() sink(0, rest, 1) end)
	end
	return v, face, palette, h - depth
end

local function ink(label, palette, size)
	if palette[5] and size >= 13 then
		K.outline(label, palette[5], if size >= 22 then 2 else 1.4)
	end
	return K.fit(label, 9)
end

function K.button(p, x, y, w, h, caption, style, fn, size, focus, cap)
	local v, face, palette, fh = (cap or K.cap)(p, x, y, w, h, style, fn, "Action · " .. caption, focus)
	size = size or 18
	ink(text(face, 6, 0, w - 12, fh, caption, size, palette[4], "center", if size >= 20 then "display" else "bold"), palette, size)
	return v
end

local nav = {
	["표현"] = "talk", ["꾸미기"] = "tiles", ["설정"] = "settings", ["도감"] = "book",
	["관리자"] = "admin", ["규칙"] = "help", ["메뉴"] = "menu",
}

-- Picture first, caption second. `art` is an icon index or a function(parent, x, y, d).
function K.iconButton(p, x, y, w, h, art, caption, style, fn, size, row, cap)
	local v, face, palette, fh = (cap or K.cap)(p, x, y, w, h, style, fn, "Action · " .. caption)
	size = size or 14
	local d = if row then math.min(fh - 8, 52) else math.min(fh - size - 9, w - 8)
	if style == "nav" then d = math.floor(d * 0.82) end
	local px = if row then math.max(8, math.min(18, w * 0.07)) else (w - d) / 2
	local py = if row then (fh - d) / 2 elseif style == "nav" then (fh - size - d) * 0.5 else 3
	local pic
	if style == "nav" and nav[caption] then pic = Art.part(face, "nav_" .. nav[caption], px, py, d, d) end
	if not pic then pic = if type(art) == "function" then art(face, px, py, d) else Art.icon(face, art, px, py, d) end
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

function K.arena(p, style, w, h, mode)
	return Arena.paint(K, p, style, w, h, mode)
end

-- A milled edge, dark inset and a four-point star keep the wardrobe currency
-- distinct from the numeric gold readout at the table.
function K.coin(p, x, y, d)
	local base = box(p, x, y + d * 0.055, d, d, hex("79411C"), d)
	base.Name = "Mint"
	local gold = box(base, 0, -d * 0.07, d, d, c.gold, d)
	K.grad(gold, hex("FFF6BD"), hex("E88928"), 62)
	K.stroke(gold, hex("F9DA89"), math.max(0.7, d * 0.033), 0.1)
	local die = box(gold, d * 0.13, d * 0.13, d * 0.74, d * 0.74, c.bronze, d)
	K.grad(die, hex("8C4219"), hex("ECAB47"), 44)
	local seal = K.diamond(die, d * 0.37, d * 0.37, d * 0.32, c.gold)
	K.grad(seal, hex("FFFBE3"), hex("FFDC6A"), 90)
	box(seal, d * 0.10, d * 0.10, d * 0.12, d * 0.12, hex("AC6028"), 1)
	box(gold, d * 0.13, d * 0.2, d * 0.19, d * 0.062, hex("FFF8D6"), 3).Rotation = -43
	return base
end

function K.money(n)
	local word = tostring(n or 0)
	local chunks = {}
	while #word > 3 do
		table.insert(chunks, 1, word:sub(-3))
		word = word:sub(1, -4)
	end
	table.insert(chunks, 1, word)
	return table.concat(chunks, ",")
end

function K.wallet(p, x, y, w, h, profile, callback)
	local chip = K.hit(p, x, y, w, h, callback, h / 2)
	chip.Name = "Wallet"
	chip.BackgroundTransparency = 0
	K.grad(chip, hex("352D20"), hex("151B20"), 75)
	local ready = profile.season and profile.season.ready > 0
	K.stroke(chip, if ready then c.accent else c.bronze, 1.4, 0.12)
	local d = math.min(30, h * 0.69)
	K.coin(chip, 7, (h-d)/2 - 1, d)
	local caption = if profile.coins then K.money(profile.coins) .. " 코인" elseif profile.busy then "···" else "확인"
	local charge = callback and profile.coinOffers and w >= 120
	if charge and profile.coins then caption = K.money(profile.coins) end
	local arrow = if charge then 51 elseif callback then 22 else 8
	K.fit(text(chip, d+11, -1, w-d-arrow-11, h, caption, 18, hex("FFE8AF"), "center", "display"), 10)
	if callback then
		if charge then
			local action = box(chip, w-48, 5, 43, h-10, hex("F4C880"), (h-10)/2)
			K.grad(action, hex("FFF3CE"), hex("E4A958"), 90)
			K.fit(text(action, 2, -1, 39, h-10, "충전", 14, hex("312111"), "center", "bold"), 10)
		else
			text(chip, w-24, -2, 19, h, if profile.coinOffers then "+" else "›", 22, c.gold, "center")
		end
		if ready then K.diamond(chip, w-9, 4, 9, c.emerald) end
	end
	return chip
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
	{"253C49","152631","0C141C","EEF2F6","AAB8CA"},
	{"403720","26261D","121718","FAECC6","DCB468"},
	{"393057","24223D","111825","EFE4F6","B49CCE"},
	{"502830","2D1D28","15151E","F8DCC4","D98A66"},
}
local function spectrum(colors)
	local stops = {}
	for i, tint in ipairs(colors) do
		table.insert(stops, ColorSequenceKeypoint.new((i - 1) / (#colors - 1), tint))
	end
	return ColorSequence.new(stops)
end

-- Screen-space metallisation. Only the narrow outer rail takes the travelling
-- highlight. The middle of edge_light is fully transparent, including the CTA.
function K.cardFrame(v, w, h, tier, animated, entering)
	local i = math.clamp(tier or 1, 1, 4)
	local accent = K.grades[i]
	local skin = K.dress(v, "card_" .. i, w, h, 4)
	if skin then
		if animated and entering then
			skin.ImageTransparency = 0.55
			K.tween(skin, { ImageTransparency = 0 }, 0.18)
		end
		local shine = animated and i >= 3 and Art.part(v, "edge_light", -4, -4, w+8, h+8, accent, 0.11)
		if shine then
			shine.ZIndex = 1
			local film = Instance.new("UIGradient")
			film.Rotation = 24
			film.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 1),
				NumberSequenceKeypoint.new(0.5, 0.07),
				NumberSequenceKeypoint.new(0.6, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			film.Offset = Vector2.new(-1.1, 0)
			film.Parent = shine
			local info = TweenInfo.new(2.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 1.6 + i * 0.28)
			Tween:Create(film, info, { Offset = Vector2.new(1.1, 0) }):Play()
		end
		local crest = Art.part(v, "crest_" .. i, w / 2 - 40, -19, 80, 34)
		if crest then crest.ZIndex = 6 end
	else
		local swatch = surfaces[i]
		local bright, low = hex(swatch[4]), hex(swatch[5])
		local edge = K.stroke(v, Color3.new(1, 1, 1), if i > 2 then 3 else 2)
		local rim = Instance.new("UIGradient")
		rim.Color = spectrum({ low, bright, c.white, low, bright, low })
		rim.Rotation = 34
		rim.Parent = edge
		K.gradSeq(v, spectrum({ hex(swatch[1]), hex(swatch[2]), hex(swatch[3]) }), 76)
		local inset = box(v, 5, 5, w - 10, h - 10, nil, 5)
		K.stroke(inset, bright, 1, 0.68)
		for j = 1, i do
			K.diamond(v, w / 2 + (j - (i + 1) / 2) * 12, 5, if i == 4 then 9 else 7, bright, 0.07)
		end
	end
	return accent
end

-- Look up the exact same group and eye line as a cut-in, without playing it.
-- Use ImageRect so the inventory reuses the loaded texture at every size.
local function setPortrait(p, x, y, d, group, accent)
	local portrait, w, h, slot, ox, oy = Art.portrait(p, group, true)
	if not portrait then return nil end
	local aim = slot.aim or { 0.5, 0.43 }
	local side = math.max(1, math.floor(math.min(w, h) * (if d < 50 then 0.76 else 0.91)))
	local sx = math.clamp(math.round(w * aim[1] - side * 0.5), 0, w-side)
	local sy = math.clamp(math.round(h * aim[2] - side * 0.43), 0, h-side)
	portrait.Active = false
	portrait.Position = UDim2.fromOffset(x, y)
	portrait.Size = UDim2.fromOffset(d, d)
	portrait.ImageRectOffset = Vector2.new(ox + sx, oy + sy)
	portrait.ImageRectSize = Vector2.new(side, side)
	if not Art.part(portrait, "cameo", 0, 0, d, d, accent) then
		K.stroke(portrait, accent, 1.5)
	end
	return portrait
end

function K.cardIcon(p, x, y, d, card, accent)
	-- Each ingredient has its own mark. Only the finished recipe uses the portrait.
	local group = card and card.requiredIds and Profiles.byId[card.id]
	if not group then return K.emblem(p, x, y, d, card, accent) end
	local image = setPortrait(p, x, y, d, group.key, accent)
	if image then return image end
	local symbol = K.emblem(p, x, y, d, card, accent)
	Art.onPortrait(group.key, symbol, function(old)
		if setPortrait(old.Parent, x, y, d, group.key, accent) then old:Destroy() end
	end)
	return symbol
end

-- The dial is stationary so the icon and the copy retain a sharp edge.
function K.relic(parent, rect, card, accent, span)
	local d = rect.w
	local cx, cy = rect.x + d / 2, rect.y + d / 2
	if d >= 64 then
		local r = d * (if span then 0.63 else 0.57)
		Art.part(parent, "dial", cx - r, cy - r, 2*r, 2*r, accent, 0.24)
		if span then
			local gap = r + 4
			local len = span * 0.5 - gap - 24
			if len >= 13 then
				for _, sign in ipairs({-1, 1}) do
					local x = cx + sign * gap
					local line = box(parent, if sign == 1 then x else x - len, cy, len, 1, accent)
					line.BackgroundTransparency = 0.6
					K.diamond(parent, x + sign * len, cy, 4, accent, 0.42)
					K.diamond(parent, x, cy, 6, accent, 0.14)
				end
			end
		end
	end
	K.cardIcon(parent, rect.x, rect.y, d, card, accent)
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
	if style.profileArt then
		local gap = math.clamp(d * 0.048, 1, 4)
		local frame = box(p, x, y, d, d, hex(style.shadow), d * 0.24)
		local print = Art.print(frame, style.profileArt, gap, gap, d - gap * 2, d - gap * 2)
		if print then
			K.grad(frame, tint, hex(style.rim), 60)
			K.stroke(frame, hex(style.shadow), math.clamp(d * 0.025, 0.5, 1.5), 0.08)
			return frame
		end
		frame:Destroy()
		style = Wardrobe.style("ivory")
		tint = hex(style.foil)
	end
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

function K.sticker(p, index, x, y, d, maxHeight)
	local item = Wardrobe.emotes[index]
	if item and item.art then
		local rect = item.art
		local height = maxHeight or d
		local scale = math.min(d / rect.w, height / rect.h)
		local w, h = rect.w * scale, rect.h * scale
		local poster = Art.print(p, rect, x + (d - w) / 2, y + (height - h) / 2, w, h)
		if poster then return poster end
		-- The character IDs are outside the original four-by-four sheet.
		local fallback = box(p, x, y, d, height, c.deep, 6)
		K.fit(text(fallback, 2, 0, d - 4, height, item.name, 14, c.white, "center"), 8)
		return fallback
	end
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

local function portraitPrint(face, style, w, h, joker)
	local rect = if joker then style.jokerArt or style.portrait else style.portrait
	if not rect or w < 26 or h < 32 then return nil end
	if style.finish == "portrait" then
		return Art.print(face, rect, w * 0.034, h * 0.026, w * 0.932, h * 0.548)
	end
	local scale = math.min(w * 0.84 / rect.w, h * 0.439 / rect.h)
	local pw, ph = rect.w * scale, rect.h * scale
	local view = Art.print(face, rect, (w - pw) / 2, h * 0.27 - ph / 2, pw, ph)
	if view and style.finish == "window" then
		local mask = Instance.new("UICorner")
		mask.CornerRadius = UDim.new(0, w * 0.095)
		mask.Parent = view
	end
	return view
end

-- Tactile glossy Rummikub tile with specular top sheen, joker holo tint, and converted star badge.
function K.tile(p, x, y, w, h, t, fn, chosen, fresh, blocked, subLabel)
	if t.special then
		local btn=K.hit(p,x,y,w,h,fn,8)
		btn.Name="SpecialTile"..t.special
		local art=Art.special(btn,t.special,0,chosen and -5 or 0,w,h)
		if art and t.locked then art.ImageTransparency=0.42 end
		if chosen then K.rackMark(btn) end
		return btn,false
	end
	local player=t.placedBy and K.players[t.placedBy]
	local placedSkin=if t.placedBy then (player and player.wear and player.wear.tile) or "ivory" else K.wear.tile
	local style=Wardrobe.style(t.skin or placedSkin)
	local isJ = t.joker == true or t.n == 0
	local faceColor = if t.sealed then hex("D9C7C2") elseif blocked
		then hex("D9C7C2")
		elseif isJ then hex("EDE4F1")
		elseif chosen then hex("FFE7A6")
		elseif style.id == "ivory" then c.ivory:Lerp(c.white, 0.48)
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

	local portrait = (not isJ or style.finish == "portrait") and not blocked and not t.sealed
		and (not subLabel or subLabel == "") and portraitPrint(face, style, w, h, isJ)
	local decorated = w>=31 and Art.inlay(face,style,0,0,w,h-depth,if blocked then 0.72 elseif w>=48 then 0.03 else 0.17)
	if not decorated and not style.portrait and w>=39 then
		K.motif(face,style,w*0.82,h*0.77,w*0.21,hex(style.rim),0.2)
		local border=box(face,3,3,w-6,h-depth-6,nil,math.max(1,r-2))
		K.stroke(border,hex(style.rim),if w>70 then 1.75 else 0.9,0.49)
	end
	local font = math.floor(math.min(w * (if decorated and t.n>=10 then 0.52 else 0.62), h * 0.50))
	local value = if isJ then "J" else t.n
	local cx, mid, tall, wide = w / 2, h * 0.33, h * 0.385, w * (if decorated and t.n >= 10 then 0.64 else 0.78)
	if portrait then
		-- Keep the live glyph and the suit together on a clean ivory band.
		cx, mid, tall, wide = w * 0.571, h * 0.689, h * 0.342, w * 0.64
		if style.finish == "portrait" then
			cx, mid, tall, wide = w * 0.558, h * 0.716, h * 0.305, w * 0.625
		end
	end
	-- A light lower lip makes the numeral look engraved.
	if w >= 34 then Art.numeral(face, value, cx, mid + 1.2, tall, wide, Color3.new(1, 1, 1), 0.25) end
	if not Art.numeral(face, value, cx, mid, tall, wide, tint) then
		if portrait then
			K.fit(text(face, cx - wide / 2, mid - tall / 2, wide, tall, value, font, tint, "center", "display"), 7)
		else
			text(face, 0, h * 0.06, w, h * 0.56, value, font, tint, "center", "display")
		end
	end
	if subLabel and subLabel ~= "" then
		text(face, 1, h * 0.65, w - 2, h * 0.25, subLabel, math.max(9, math.floor(w * 0.21)), tint, "center", "display")
	elseif portrait then
		K.pip(face, w * 0.155, mid, math.max(3.5, w * 0.126), suit, tint)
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
	return v, portrait ~= nil and portrait ~= false
end

-- A hand selection never needs a second copy of the face. Keep this inside
-- the cell so even a very narrow second row cannot cover the row above.
function K.rackMark(button)
	local w, h = button.Size.X.Offset, button.Size.Y.Offset
	local size = math.clamp(math.round(w * 0.34), 13, 19)
	local mark = box(button, 1.5, 1.5, w - 3, h - 3, nil, math.round(w * 0.15))
	mark.Name = "RackCheck"
	mark.ZIndex = 10
	mark.Active = false
	K.stroke(mark, hex("FFCE61"), math.min(3, w * 0.07))
	local badge = box(mark, w - size - 3, 0, size, size, hex("FFDA7C"), size / 2)
	K.stroke(badge, c.night, 1.35)
	local u = size / 16
	box(badge, 3*u, 8*u, 5*u, 2.2*u, c.night, 1).Rotation = 43
	box(badge, 6*u, 7*u, 8*u, 2.2*u, c.night, 1).Rotation = -48
	return mark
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

-- A restrained, numbered seal is legible even if the device denies textures.
function K.emblem(p, x, y, d, card, accent)
	local v = box(p, x, y, d, d, nil)
	if Art.card(v, card, 0, 0, d) then return v end
	local tint = accent or c.gold
	local seal = box(v, d*.18, d*.18, d*.64, d*.64, tint:Lerp(c.bg, .86), d*.07)
	seal.Rotation = 45
	K.stroke(seal, tint, math.max(1, d*.025), .18)
	local label = card and string.match(card.id or "", "%d+") or "◆"
	text(v, 0, 0, d, d, label, math.max(8, math.floor(d*.25)), tint, "center")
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
