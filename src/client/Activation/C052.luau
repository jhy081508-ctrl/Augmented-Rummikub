-- A gate cuts open along the cloth. The vanguard surfaces last; the front
-- rank drives forward on a different exposure from the drifting back rank.
local ink, lilac = Color3.fromHex("170C38"), Color3.fromHex("B7A8FF")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local x, y = f.cx, f.cy + d * 0.035
	local rise = f.out(f.ramp(t, 0.04, 0.36))
	local front = f.ramp(t, 0.55, 0.69)
	local attack = f.out(f.hit)
	local sway = math.sin(f.hit * 21) * (1 - f.hit) ^ 2 * d * 0.019
	y += sway
	local width = math.min(f.view.w * 0.86, d * 2.63)
	local ground = y + d * 0.28
	local cel = math.floor(t * 23) % 4
	f:connectOrigins(f.window(t, 0, 0.09, 0.24, 0.4))
	f:light(x, y, width, ink, a, 2, 0.58)
	p:sprite(60, x, ground, width * rise, d * (0.19 + 0.31 * rise), 0, nil, a, 4)
	p:sprite(18, x, y, width, d * 0.92, 0, lilac, 0.34 * rise * a, 3)
	local n = math.clamp(f.job.power or 6, 1, 6)
	for i = 1, n do
		local dist = (i - (n + 1) / 2) / math.max(n, 3)
		local delay = 0.12 + (1 - math.abs(dist) * 2) * 0.2 + (i % 2) * 0.065
		local u = f.out(f.ramp(t, delay, delay + 0.23))
		if u <= 0 then continue end
		local near = 1 - math.abs(dist) * 1.1
		local tall = d * (0.27 + near * 0.37) * (0.85 + 0.15 * u + 0.2 * front ^ 3)
		local sx = x + dist * width * (0.9 + 0.25 * attack)
		local sy = ground - (u * 0.55 + 0.16 * front) * tall - math.abs(dist) * d * 0.16
		local shade = if math.abs(dist) < 0.21 then nil else lilac
		local z = if math.abs(dist) < 0.21 then 8 else 5
		f:light(sx, sy, tall * 1.43, f.color, 0.57 * u * a, z)
		p:sprite(8 + (cel + i) % 4, sx, sy, tall * 0.9, tall * u, dist * 14,
			shade, u * a * (1 - attack * 0.38), z + 1)
		p:sprite(12 + (i + cel) % 4, sx, ground - tall * 0.12, tall * 1.28, tall * 0.64, 0, nil, a * u, z + 2)
		if not f.low then f:star(sx, sy - tall * 0.16, tall * 0.38, lilac, u * a, 0, z + 3) end
	end
	if not f.low then
		p:sprite(7, x, y + d * (0.17 - 0.42 * t), width * 0.88, d * 0.87, 0, lilac, rise * a, 11)
	end
	for _, tgt in ipairs(f.job.targets) do
		local sx = x + (tgt.x - x) * 0.31
		local q = f.smooth(front)
		local tx, ty = sx + (tgt.x - sx) * q, y + (tgt.y - y) * q
		f:line(sx, y, tx, ty, d * 0.38, lilac, a * (1 - attack), 11, 46)
		p:sprite(19, tgt.x, tgt.y, d * 0.66, d * 0.62, 16, lilac, f.pop, 12)
		f:burst(tgt.x, tgt.y, f.hit, d * 0.49, lilac, 7, 55, 0.78)
	end
	p:sprite(3, x, ground, width * attack, d * 0.46 * attack, 0, lilac, f.pop, 13)
end
