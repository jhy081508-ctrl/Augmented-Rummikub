-- Cast-only stage. All dimensions are based on the space above the existing
-- result band. A late or missing atlas leaves the standard finale in charge.
local Art = require(script.Parent:WaitForChild("Art"))
local K = require(script.Parent:WaitForChild("Kit"))
local hex, size = Color3.fromHex, UDim2.fromOffset
local E, inward = Enum.EasingStyle, Enum.EasingDirection.In
local ice, snow, scarlet = hex("85EDFF"), hex("FCFDFF"), hex("FF334E")
local Signature = {}

-- Center-anchored sheets, with timing owned by Vfx so a preview can be sped up.
local function paint(s, slot, x, y, w, h, z, rotation, fade, color)
	local v = Art.signature(s.p, slot, x, y, w, h, fade, z, rotation)
	if color then
		v.ImageColor3 = color
	end
	s.fade(v, math.max(0, s.length - s.now - 0.54), 0.31)
	return v
end

local function at(s, t, draw)
	s.delay(s.p, t, function()
		local frame = table.clone(s)
		frame.now = t
		draw(frame)
	end)
end

local function breakGlass(s, color, scale)
	local x, y, d = s.x, s.y, s.d * scale
	local glass = paint(s, 2, x, y, d * 0.53, d * 0.53, 15, 8, 0.04, color)
	s.move(glass, { Size = size(d * 1.65, d * 1.65) }, 0.29, E.Quart)
	s.fade(glass, 0.42, 0.5)
	for i = 1, 14 do
		local a = i * 2.4
		local dx, dy = math.cos(a), math.sin(a)
		local edge = (0.64 + i % 4 * 0.25) * d
		local h = d * (0.13 + 0.04 * (i % 3))
		local v = paint(s, 15, x + dx * d * 0.16, y + dy * d * 0.14, h, h, 16, i * 93, 0.04, color)
		s.move(
			v,
			{ Position = size(x + dx * edge, y + dy * edge * 0.61), Rotation = i * 93 + 142 },
			0.57 + i % 3 * 0.11,
			E.Quart
		)
		s.fade(v, 0.15, 0.48)
	end
end

-- The minute hand runs back through the hour hand. Freeze on the pause
-- between the warning and the laugh, then fracture the face on the laugh.
function Signature.C038(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local face = paint(s, 13, x, y, d * 0.35, d * 0.35, 3, 46)
	s.move(face, { Size = size(d, d), Rotation = 0 }, 0.52, E.Quart)
	local hands = {}
	for i, angle in ipairs({ 180, -60 }) do
		local k = if i == 1 then 1 else 0.71
		local v = paint(s, 14, x, y, d * k, d * k, 4 + i, angle)
		s.move(v, { Rotation = if i == 1 then -720 else -120 }, hit - 0.32, E.Quad)
		table.insert(hands, v)
	end
	for i = 1, 12 do
		local a = math.rad(i * 30)
		at(s, 0.15 + (12 - i) * (hit - 0.6) / 12, function(f)
			f.light(f.p, x + math.sin(a) * d * 0.39, y - math.cos(a) * d * 0.39, 3, d * 0.25, ice, 0.34, 8)
		end)
	end
	at(s, hit, function(f)
		breakGlass(f, ice, 1)
		f.move(face, { Size = size(d * 1.26, d * 1.26), Rotation = -22, ImageTransparency = 0.46 }, 0.38)
		for i, hand in ipairs(hands) do
			f.move(hand, { Rotation = 150 * i, ImageTransparency = 1 }, 0.4)
		end
		local w = d * 0.77
		local mark = K.text(
			f.p,
			x - w / 2,
			y - d * 0.18,
			w,
			d * 0.36,
			"0.2",
			math.floor(d * 0.25),
			snow,
			"center",
			"display"
		)
		mark.ZIndex, mark.Name = 18, "FrozenTime"
		K.outline(K.fit(mark, 12), hex("003A49"), 3)
		at(s, s.length - 0.55, function(g)
			g.move(mark, { TextTransparency = 1 }, 0.24)
		end)
	end)
end

-- One recipe, two distinct gestures. Only the inward collapse speaks.
function Signature.C051(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	if s.ev.mode == "reverse" then
		local eye = paint(s, 1, x, y, d * 0.11, d * 0.11, 11, -22)
		s.move(eye, { Size = size(d, d), Rotation = 24 }, hit - 0.42, E.Quart)
		for i = 1, 9 do
			at(s, 0.15 + (hit - 0.93) * i / 10, function(f)
				local a = i * 2.4
				local chip = paint(
					f,
					15,
					x + math.cos(a) * d * 0.84,
					y + math.sin(a) * d * 0.43,
					d * 0.09,
					d * 0.17,
					12,
					i * 50
				)
				f.move(
					chip,
					{ Position = size(x, y), Size = size(1, 1), Rotation = i * 50 + 150 },
					0.61,
					E.Quad,
					inward
				)
			end)
		end
		at(s, hit - 0.3, function(f)
			f.move(eye, { Size = size(d * 1.18, 8) }, 0.26, E.Quart, inward)
		end)
		at(s, hit, function(f)
			f.move(eye, { Size = size(d * 1.28, d * 1.28), Rotation = 0 }, 0.21, E.Quart)
			breakGlass(f, snow, 1.2)
		end)
	else
		for side = -1, 1, 2 do
			local v = paint(
				s,
				16,
				x + side * d * 0.65,
				y - side * d * 0.12,
				d * 0.57,
				d * 0.57,
				12,
				0,
				0,
				if side < 0 then hex("FF2C68") else hex("349CFF")
			)
			s.move(v, { Position = size(x, y), Rotation = side * 365 }, hit, E.Quad, inward)
			s.fade(v, hit, 0.13)
		end
		at(s, hit, function(f)
			local v = paint(f, 16, x, y, 4, 4, 13, 0, 0, hex("C864FF"))
			f.move(v, { Size = size(d * 1.27, d * 1.27), Rotation = 238 }, 0.79, E.Quart)
			f.ring(f.p, x, y, 4, d * 2.05, hex("D083FF"), 0.58, 14)
		end)
	end
end

-- Shadow troops are rendered by the live seat scene. The crown and the
-- strike count use that same army, with an upper bound on mobile draw calls.
function Signature.C052(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local crown = paint(s, 3, x, y + d * 0.27, d * 0.36, d * 0.12, 13, 0, 0.62)
	s.move(
		crown,
		{ Size = size(d * 0.7, d * 0.68), Position = size(x, y - d * 0.14), ImageTransparency = 0 },
		hit - 0.28,
		E.Quad
	)
	at(s, hit, function(f)
		f.move(crown, { Size = size(d * 0.88, d * 0.83), Position = size(x, y - d * 0.09) }, 0.35, E.Back)
		local n = math.clamp(s.ev.soldiers or s.ev.power or 6, 1, 12)
		for i = 1, n do
			local k = (i - (n + 1) / 2) / n
			local u = x + k * math.min(s.w * 0.89, d * 2.24)
			local h = d * (0.35 + 0.08 * (i % 3))
			local spear = paint(f, 15, u, y + d * 0.42, h * 0.32, h, 5, k * 38, 0.15, hex("C085FF"))
			f.move(spear, { Position = size(u + k * d * 0.22, y - d * 0.19) }, 0.32 + i % 3 * 0.04, E.Quart)
			f.fade(spear, 0.12, 0.36)
		end
	end)
end

function Signature.C053(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local ember = paint(s, 4, x, y + d * 0.16, d * 0.32, d * 0.36, 10)
	s.move(ember, { Position = size(x, y), Size = size(d * 0.83, d * 0.99) }, hit - 0.25, E.Sine)
	for i = 1, 4 do
		local side = if i % 2 == 0 then 1 else -1
		at(s, (hit - 0.52) * i / 4, function(f)
			local echo = paint(f, 4, x + side * d * 0.3, y, d * 0.6, d * 0.82, 7, side * 17, 0.48)
			f.move(echo, { Position = size(x - side * d * 0.54, y - d * 0.08), ImageTransparency = 1 }, 0.46)
		end)
	end
	at(s, hit, function(f)
		f.move(ember, { Size = size(d * 1.12, d * 1.16), Position = size(x, y - d * 0.02) }, 0.24, E.Quart)
		f.light(f.p, x, y, d * 0.1, d * 1.44, ice, 0.54, 9)
		for i = -2, 2 do
			local blade = paint(f, 5, x, y + i * d * 0.1, d * 0.4, d * 0.29, 13, -12, 0.2, ice)
			f.fade(blade, 0.04, 0.25)
			f.move(
				blade,
				{ Size = size(d * 2, d * 0.15), Position = size(x + d * 0.47, y + i * d * 0.1 - d * 0.14) },
				0.23
			)
		end
	end)
end

-- A successful cut leaves locks. A shielded hand never displays a phantom lock.
function Signature.C055(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local span = math.min(s.w * 0.92, d * 2.13)
	for i, angle in ipairs({ 31, -26, 17, -48, 63, -11 }) do
		at(s, hit * (0.08 + (i - 1) * 0.174), function(f)
			local offset = (i % 3 - 1) * d * 0.17
			local slash = paint(f, 5, x, y + offset, 7, d * 0.36, 3 + i, angle, 0, scarlet)
			f.move(slash, { Size = size(span, d * 0.65) }, 0.13, E.Quart)
			f.fade(slash, 0.13, 0.57)
		end)
	end
	at(s, hit, function(f)
		local count = math.min(s.ev.locked or 0, 3)
		for i = 1, count do
			local k = i - (count + 1) / 2
			local lock = paint(f, 6, x, y, d * 0.8, d * 0.83, 13 - math.abs(k), k * 42)
			f.move(
				lock,
				{ Position = size(x + k * d * 0.36, y + math.abs(k) * d * 0.08), Rotation = k * 16, Size = size(
					d * 0.65,
					d * 0.69
				) },
				0.33,
				E.Back
			)
		end
		for side = -1, 1, 2 do
			local line = paint(f, 5, x, y, d * 0.12, d * 0.37, 16, side * 29, 0, scarlet)
			f.move(line, { Size = size(span, d * 0.84) }, 0.14, E.Quart)
			f.fade(line, 0.07, 0.43)
		end
	end)
end

-- A number is only ever rendered from the authoritative, public win event.
function Signature.C056(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local book = paint(s, 7, x, y, d * 0.08, d, 4, -16)
	s.move(book, { Size = size(d * 1.21, d * 1.16), Rotation = -6 }, 0.8, E.Quart)
	for i = 1, 5 do
		at(s, 0.65 + i * 0.32, function(f)
			local mark =
				paint(f, 5, x - d * 0.28, y + d * (i * 0.067 - 0.19), 1, d * 0.09, 5, -6, 0.1, hex("251729"))
			f.move(mark, { Size = size(d * (0.33 - i % 2 * 0.09), d * 0.09) }, 0.23)
		end)
	end
	at(s, hit, function(f)
		local stamp = paint(f, 8, x + d * 0.245, y - 0.023 * d, d * 1.4, d * 1.4, 7, 21)
		f.move(stamp, { Size = size(d * 0.61, d * 0.61), Rotation = -13 }, 0.14, E.Quart)
		if s.ev.verdict then
			local tag = K.text(
				f.p,
				x + d * 0.067,
				y - d * 0.175,
				d * 0.35,
				d * 0.29,
				tostring(s.ev.verdict),
				math.floor(d * 0.17),
				hex("9B0E25"),
				"center",
				"display"
			)
			tag.Rotation, tag.ZIndex, tag.Name = -8, 8, "VerdictNumber"
			K.fit(tag, 10)
			at(s, s.length - 0.5, function(g)
				g.move(tag, { TextTransparency = 1 }, 0.25)
			end)
		end
	end)
end

function Signature.C057(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local count = math.clamp(s.ev.heat or 1, 1, 3)
	for i = 1, count do
		local start = (i - 1) * 0.39
		at(s, start, function(f)
			local k = i - (count + 1) / 2
			local radius = d * (1 - 0.17 * math.abs(k))
			local fire =
				paint(f, 9, x + k * d * 0.43, y, radius * 0.25, radius * 0.25, 6 - math.abs(k), -100 + i * 35)
			f.move(fire, { Size = size(radius, radius), Rotation = 325 + k * 90 }, hit - start, E.Quad)
			at(s, hit, function(g)
				g.move(
					fire,
					{ Rotation = 705 + k * 90, Position = size(x, y), Size = size(d * 1.13, d * 1.13) },
					0.66,
					E.Quart
				)
			end)
		end)
	end
	at(s, hit, function(f)
		local blade = paint(f, 5, x, y, 10, d * 0.48, 12, -25, 0, hex("FFE063"))
		f.move(blade, { Size = size(d * 2.4, d * 0.94) }, 0.19, E.Quart)
		f.fade(blade, 0.16, 0.3)
		f.spray(f.p, "shard", x, y, 9, d * 0.94, hex("FF610E"), d * 0.108, 0.61, 9)
	end)
end

-- These are illustrative faces, never live tiles, and cannot take input.
local function tile(s, x, y, d, n, c, z)
	local v = K.tile(s.p, x, y, d, d * 1.29, { n = n, c = c, skin = "ivory" })
	v.AnchorPoint, v.ZIndex = Vector2.new(0.5, 0.5), z
	s.passive(v)
	at(s, s.length - 0.53, function(f)
		f.dissolve(v, 0.24)
	end)
	return v
end

function Signature.C058(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local reach = math.min(s.w * 0.34, d * 0.81)
	local spring = paint(s, 10, x, y, d * 0.22, d * 0.76, 5)
	local a = tile(s, x - d * 0.1, y, d * 0.27, 3, 1, 6)
	local b = tile(s, x + d * 0.1, y, d * 0.27, 5, 1, 6)
	local function stretch(span, height, tilt, time, style)
		s.move(spring, { Size = size(2 * span, height) }, time, style)
		s.move(a, { Position = size(x - span, y), Rotation = -tilt }, time, style)
		s.move(b, { Position = size(x + span, y), Rotation = tilt }, time, style)
	end
	stretch(reach * 0.66, d * 0.53, 9, 1.05, E.Back)
	at(s, 1.12, function()
		stretch(d * 0.15, d * 0.86, -9, 0.5, E.Quad)
	end)
	at(s, 1.7, function()
		stretch(reach, d * 0.41, 17, hit - 1.78, E.Sine)
	end)
	at(s, hit - 0.08, function()
		stretch(d * 0.21, d * 0.65, 0, 0.12, E.Quad)
	end)
	at(s, hit, function(f)
		local burst = paint(f, 11, x, y, d * 0.25, d * 0.25, 4)
		f.move(burst, { Size = size(d * 1.19, d * 1.16) }, 0.19, E.Quart)
		f.fade(spring, 0, 0.16)
		local mid = tile(f, x, y, d * 0.32, 4, 1, 9)
		mid.Rotation = -42
		f.move(mid, { Rotation = 0 }, 0.32, E.Back)
		at(s, hit + 0.06, function()
			stretch(d * 0.37, d * 0.52, 0, 0.25, E.Back)
		end)
	end)
end

function Signature.C059(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local tension = paint(s, 11, x, y, d * 1.66, d * 1.66, 3, -9, 0.88)
	local one = tile(s, x, y, d * 0.31, 1, 1, 7)
	s.move(
		tension,
		{ Size = size(d * 0.43, d * 0.45), Rotation = 6, ImageTransparency = 0.27 },
		hit - 0.32,
		E.Quad,
		inward
	)
	s.move(one, { Rotation = -11, Position = size(x - d * 0.14, y + d * 0.045) }, hit - 0.37, E.Quad)
	at(s, hit - 0.14, function(f)
		f.move(one, { Position = size(x, y), Rotation = 0 }, 0.14, E.Quad, inward)
		f.fade(tension, 0.04, 0.08)
	end)
	at(s, hit, function(f)
		local shock = paint(f, 11, x, y, d * 0.21, d * 0.21, 4, 13)
		f.move(shock, { Size = size(d * 1.53, d * 1.42), Rotation = -3 }, 0.34, E.Quart)
		f.ring(f.p, x, y, d * 0.25, d * 2.95, snow, 0.44, 9)
		f.move(one, { Size = size(d * 0.48, d * 0.62) }, 0.18, E.Back)
		for i = 1, 15 do
			local a = i * 2.4
			local dx, dy = math.cos(a), math.sin(a)
			local line = paint(
				f,
				5,
				x + d * 0.27 * dx,
				y + d * 0.27 * dy,
				d * 0.24,
				d * 0.16,
				6,
				math.deg(a),
				0.1,
				if i % 3 == 0 then snow else hex("FFCA38")
			)
			f.move(
				line,
				{ Position = size(x + d * dx * 1.1, y + d * dy * 0.91), Size = size(d * 1.17, d * 0.28) },
				0.32 + i % 3 * 0.05,
				E.Quart
			)
			f.fade(line, 0.18, 0.45)
		end
	end)
end

function Signature.C060(s)
	local x, y, d, hit = s.x, s.y, s.d, s.hit
	local original = tile(s, x, y, d * 0.31, 7, 1, 8)
	original.Rotation = -18
	s.move(original, { Rotation = 0 }, hit, E.Quad)
	for i = 1, 5 do
		at(s, hit + (i - 1) * 0.055, function(f)
			local side = if i % 2 == 0 then 1 else -1
			local k = if i == 1 then 0 else (math.floor(i / 2) * side)
			local tx = x + k * math.min(d * 0.32, s.w * 0.182)
			local ty = y + math.abs(k) * d * 0.062
			if i > 1 then
				local copy = tile(f, x, y, d * 0.27, 7, (i - 1) % 4 + 1, 8 - math.abs(k))
				f.move(copy, { Position = size(tx, ty), Rotation = k * 13 }, 0.33, E.Back)
			end
			local smoke = paint(f, 12, tx, ty, d * 0.13, d * 0.13, 12, 17 * i)
			f.move(smoke, { Size = size(d * 0.69, d * 0.68), Rotation = 17 * i + 64 }, 0.48, E.Quart)
			f.fade(smoke, 0.08, 0.47)
		end)
	end
end

return Signature
