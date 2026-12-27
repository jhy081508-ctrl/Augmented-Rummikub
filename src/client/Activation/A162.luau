-- A fast shard loses velocity in four refracting planes. Only the
-- remaining portion crosses the last plane. No artificial full block.
local frost, warm = Color3.fromHex("B8F7FF"), Color3.fromHex("FFCA87")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local x, y = f.cx, f.cy
	local ox, oy = x - d, y
	if f.job.incoming then
		ox, oy = f:seat(f.job.incoming)
		x = math.clamp(f.ax * 0.72 + ox * 0.28, d * 0.42, f.view.w - d * 0.42)
		y = f.top + f.span * 0.61
	end
	local aim = if x > ox then 1 else -1
	local size = d * 0.73 * (0.55 + 0.45 * f.out(f.ramp(t, 0.02, 0.32)))
	local impact = 1 - f.out(f.hit)
	local dx = aim * size * 0.26
	f:light(x, y, size * 1.67, frost, a * (0.41 + f.pop * 0.44), 4)
	p:sprite(37, x, y, size * 1.34, size * 1.26, 0, nil, a * 0.54, 5)
	p:sprite(36, x, y, size * (0.82 - 0.14 * f.pop), size, 0, nil, a, 7)
	p:sprite(39, x - dx * (1.3 + 0.31 * impact), y, size * 0.73, size, if aim == 1 then 180 else 0,
		nil, a, 8)
	local slow = 1 - (1 - f.ramp(t, 0, 0.48)) ^ 3
	local ix, iy = f.arc(ox, oy, x - dx, y, slow, aim * d * 0.23)
	local shrink = 0.24 + 0.76 * (1 - slow)
	f:line(ox, oy, ix, iy, size * 0.24 * shrink, warm, a * impact, 8, 46)
	p:sprite(4, ix, iy, size * 0.21, size * 0.38 * (0.56 + 0.44 * shrink), aim * 83, warm, a * impact, 9)
	p:sprite(38, x - dx, y, size * 0.87, size * 0.88, t * 80, frost, f.pop, 10)
	f:burst(x - dx, y, f.hit, d * 0.37, frost, 9)
	if f.job.incoming then
		local u = f.ramp(t, 0.48, 0.81)
		local tx, ty = f.arc(x, y, f.ax, f.ay, f.smooth(u), aim * 32)
		f:line(x, y, f.ax, f.ay, 16, frost, a * 0.64, 5)
		if (f.job.after or 0) > 0 then
			p:sprite(4, tx, ty, size * 0.13, size * 0.21, -aim * 15, warm, a * u ^ 0.3, 11)
		end
		f:star(f.ax, f.ay, size * 0.53, frost, a * u)
	end
end
