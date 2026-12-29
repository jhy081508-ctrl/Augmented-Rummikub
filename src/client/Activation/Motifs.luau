-- All motifs animate in the local band. X/Y are fractions of its width/height,
-- lengths are measured in band heights so circles stay round after a rotation.
-- Negative indices reuse the game's existing Signature plates.
local Motifs = {}
local hex = Color3.fromHex
local ice, sun, ash, red = hex("84EDFF"), hex("FFE276"), hex("101323"), hex("FF3142")
local function ramp(t, a, b)
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function ease(t, a, b)
	local u = ramp(t, a, b)
	return 1 - (1 - u) ^ 3
end
local function pulse(t, center, radius)
	return math.max(0, 1 - math.abs(t - center) / radius) ^ 2
end

function Motifs.ShadowRise(s, t)
	local spread, rise = ease(t, 0.38, 0.98), ease(t, 0.76, 1.29)
	s:plate("umbra", 14, 0.66, 0.97 - 0.45 * spread, 3.7, 2.3, 0, 5, 0.68 * spread, s.ink)
	s:plate("standard", -3, 0.937, 0.79 - 0.34 * spread, 0.86 * s.relative, 1.05 * s.relative, -7, 7, 0.85 * spread)
	s:plate("phalanx", 6, 0.536, 1.44 - 0.60 * rise, 1.38, 0.82, 0, 9, rise, s.main)
	s:plate("army", 6, 0.887, 1.52 - 0.75 * rise, 1.49, 1.05, 0, 10, rise, s.light)
	if not s.low then
		s:plate("shadow", 6, 0.75, 1.57 - 0.43 * rise, 1.8, 0.81, 0, 11, rise * 0.94, s.main)
	end
end

function Motifs.SpaceDistortion(s, t)
	local pull = ease(t, 0.32, 0.86)
	local snap = ease(t, 0.84, 1.29)
	local d = (0.27 + pull * 0.66 + snap * 0.46) * s.relative
	-- Counterrotating space around the eye line, never a filter on the board.
	s:plate("horizon", -1, 0.995 - 0.04 * pull, 0.50, d, d, -94 * t, 6, pull)
	s:plate("orbit", -16, 0.523, 0.76, 0.90 * s.relative, 0.63 * s.relative, 147 * t, 8, pull * 0.84, s.main)
	s:plate("orbit2", -16, 0.503, 0.76, 0.81 * s.relative, 0.59 * s.relative, -183 * t, 9, pull * 0.94, s.light)
	s:plate("glass", -2, 0.79, 0.43, 1 + 3.1 * snap, 0.71 + 1.16 * snap, -6, 10, 0.75 * snap)
	if not s.low then
		s:echo("refraction", -0.022 * snap, 0, 0.19 * pulse(t, 0.9, 0.24), s.light)
	end
end

function Motifs.SolarSurge(s, t)
	local burn = ease(t, 0.19, 0.72)
	local wave = ease(t, 0.82, 1.32)
	s:plate("halo", -4, 0.907, 0.87 - 0.46 * burn, 0.99, 1.61, 13, 6, burn, sun)
	s:plate("heat", 14, 0.66, 0.90 - 0.34 * burn, 3.94, 1.26 + 0.18 * math.sin(15 * t), 0, 8, burn, s.main)
	s:plate("solar", 14, 0.77, 0.90 - 0.29 * burn, 2.16, 1.04, 0, 9, 0.8 * burn, s.light)
	s:plate("blast", 13, 0.70, 0.58, 1 + 3.7 * wave, 0.84 + 1.16 * wave, -15 * t, 10, wave, s.light)
end

function Motifs.LastStroke(s, t)
	local open, stroke = ease(t, 0.27, 0.56), ramp(t, 0.56, 0.97)
	local x, y = 0.89 + stroke * 0.078, 0.57 + 0.035 * math.sin(stroke * 18) - 0.018 * stroke
	s:plate("ledger", -7, 0.931, 0.94 - 0.31 * open, 0.79 * s.relative, 0.95 * s.relative, -9, 6, open)
	for i = 1, 3 do
		local k = ramp(stroke, (i - 1) / 3, i / 3)
		s:plate("script" .. i, 10, 0.918, 0.485 + 0.063 * i, 0.34 * k * s.relative, 0.033, -11 + i * 2, 8, k, ash)
	end
	s:plate("nib", 11, x + 0.022, y - 0.17, 0.29, 0.55, 34, 9, open * (1 - ease(t, 1, 1.19)), red)
	s:plate("stamp", -8, 0.93, 0.69, 0.78 - 0.43 * ease(t, 0.91, 1.09), 0.56, -12, 10, ramp(t, 0.91, 1))
	s:plate("ink", 10, 0.67, 0.51, 5.5, 3.8, -9, 11, 0.96 * ease(t, 1.05, 1.32), hex("090108"))
end

function Motifs.Pressure(s, t)
	local wind, hit = ease(t, 0.16, 0.79), ease(t, 0.81, 1.12)
	s:plate("negative", -11, 0.706, 0.49, 2.45, 1.73, -14, 8, 1 - ramp(t, 0.22, 0.5))
	s:plate("rush", 2, 0.71, 0.56, 2.31 - 0.62 * wind, 1.74, -6, 5, 0.97 * wind)
	s:plate("fist", -11, 0.498 + hit * 0.07, 0.60, 0.37 + hit * 1.12, 0.37 + hit * 1.12, -26, 8, hit)
	s:plate("knuckle", 13, 0.518, 0.61, 0.08 + hit * 2.63, 0.10 + hit * 1.67, 28, 9, hit, red)
	s:plate("air", 13, 0.52, 0.60, 0.78 + hit * 3.6, 0.41 + hit * 0.83, -14, 10, hit, s.light)
end

function Motifs.Spiral(s, t)
	local aura, push = ease(t, 0.06, 0.49), ease(t, 0.73, 1.19)
	local d = 0.22 + 0.44 * aura + 0.39 * push
	s:plate("chakra", 14, 0.717, 0.54, 3.4, 1.45, 0, 5, aura * 0.82, s.main)
	s:plate("chakra2", -4, 0.874, 0.56, 1.02, 1.37, 18, 6, aura * 0.92, sun)
	s:plate("sphere", 4, 0.575 - push * 0.022, 0.66, d, d, -365 * t, 9, ramp(t, 0.39, 0.61), ice)
	s:plate("eddy", -16, 0.554, 0.66, d * 1.24, d, 305 * t, 10, ramp(t, 0.47, 0.8))
	s:plate("crosswind", 13, 0.535, 0.66, 2.45 * push, 1.33 * push, 70 * t, 11, push, ice)
end

function Motifs.FireCircle(s, t)
	local cut, burn = ease(t, 0.43, 0.79), ease(t, 0.61, 0.98)
	s:plate("blade", -5, 0.50 + 0.40 * cut, 0.97 - 0.36 * cut, 2.2 * cut, 0.86, -13, 7, cut * (1 - ramp(t, 0.72, 0.93)), s.light)
	s:plate("rim", -9, 0.65, 0.615, 1.67, 1.63, 90 + 252 * burn + 43 * t, 8, burn)
	s:plate("edge", -9, 0.65, 0.615, 1.46, 1.49, -108 + 248 * burn + 43 * t, 9, burn, s.light)
	s:plate("embers", 14, 0.72, 0.94, 3.2, 1.05, -7, 10, burn, s.main)
end

local function dial(s, phase, strength)
	local x, y = 0.931, 0.49
	local d = (0.52 + 0.46 * strength) * s.relative
	s:plate("clock", -13, x, y, d, d, phase * 0.08, 6, strength)
	s:plate("marks", 12, x, y, d * 1.19, d * 1.19, -phase * 0.26, 7, strength, s.main)
	s:plate("hand", -14, x, y, d, d, phase, 8, strength)
end

function Motifs.Rewind(s, t)
	-- At .49 the hand freezes for a quarter-second before winding backwards.
	local turn = 122 * ramp(t, 0.14, 0.49) - 460 * ease(t, 0.75, 1.17) + 62 * ramp(t, 1.17, 1.42)
	local pulseOut = ease(t, 0.82, 1.27)
	dial(s, turn, ease(t, 0.04, 0.43))
	s:plate("wake", 13, 0.89, 0.49, 2.56 * pulseOut, 1.84 * pulseOut, -turn * 0.19, 9, 1 - pulseOut * 0.5, s.light)
	s:plate("ticks", 12, 0.52, 0.05, 1.46, 1.46, -turn * 0.63, 7, 0.67, s.main)
end

function Motifs.Rubber(s, t)
	local hit, spring = pulse(t, 0.58, 0.22), pulse(t, 0.92, 0.22)
	local fog = ease(t, 0.31, 0.74)
	s:plate("drum", 13, 0.68, 0.54, 1.85 + hit + spring, 1.12 + 0.63 * (hit + spring), 0, 6, 0.55 * (hit + spring), s.light)
	s:plate("cloud", 7, 0.89 - 0.10 * fog, 0.89, 1.92 + 0.31 * spring, 0.96, -5, 10, fog)
	s:plate("vapor", 7, 0.41 + 0.087 * fog, 0.76, 1.17 + 0.57 * hit, 1.25, 18, 9, fog)
	s:plate("crown", 7, 0.92, 0.04, 1.5, 0.8, -23, 8, fog * 0.91)
end

function Motifs.Carve(s, t)
	local rise = ease(t, 0.26, 0.73)
	s:plate("gate", -3, 0.885, 0.90 - 0.39 * rise, 1.36, 1.06, 0, 6, 0.82 * rise, s.main)
	s:plate("seal", -8, 0.68, 0.47, 1.62, 1.56, 37 * rise, 5, 0.68 * rise, s.main)
	for i = 1, if s.low then 3 else 5 do
		local score = ease(t, 0.53 + i * 0.078, 0.71 + i * 0.078)
		local dir = if i % 2 == 0 then 1 else -1
		s:plate(
			"cleave" .. i,
			-5,
			0.72 + dir * (0.17 - 0.25 * score),
			0.13 * i + 0.14,
			2.5 * score,
			0.47,
			dir * (22 + i * 4),
			8,
			0.89 * score,
			if i % 2 == 0 then s.light else s.main
		)
	end
end

-- Only the plate moves. The game camera, turn clock and rack never do.
function Motifs.photo(effect, t)
	if effect == "Rubber" then
		local squash = pulse(t, 0.56, 0.21) - 0.72 * pulse(t, 0.91, 0.21)
		return 1 + 0.088 * squash, 1 - 0.077 * squash
	elseif effect == "Pressure" then
		return 1, 1, if t < 0.31 or (t > 0.82 and t < 0.90) then ash else nil
	end
	return 1, 1
end

return Motifs
