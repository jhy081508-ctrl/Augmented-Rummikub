-- Closed information stays closed. Write two abstract strokes, pause,
-- then stamp the page. The number exists only on the public verdict cue.
local ink, cinnabar, gold = Color3.fromHex("21111C"), Color3.fromHex("C62C39"), Color3.fromHex("FFD897")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local x, y = f.cx, f.cy + d * 0.028
	local target = f.job.targets[1]
	local verdict = f.job.mode == "verdict"
	local size = d * 0.74
	local open = f.out(f.ramp(t, 0.02, 0.23))
	local writing = f.ramp(t, 0.21, 0.54)
	local stamp = f.ramp(t, 0.61, 0.71) ^ 3
	local exit = f.smooth(f.ramp(t, 0.815, 1))
	local hinge = open * (1 - exit * 0.56)
	local w = size * 0.86
	f:connectOrigins(f.window(t, 0.01, 0.1, 0.32, 0.56))
	p:sprite(54, x, y, w * 3.45, size * 1.82, 0, ink, a, 4)
	p:sprite(48, x - 0.478 * w * hinge, y, w * hinge, size, 0, nil, a, 6)
	p:sprite(49, x + 0.478 * w, y, w, size, 0, nil, a, 6)
	local leaf = x + w * 0.455
	if verdict and f.job.number then
		p:text(tostring(f.job.number), leaf, y - size * 0.04, w * 0.66, size * 0.36, ink, a * open, 7)
		p:sprite(51, leaf, y + size * 0.045, w * 0.58 * writing, size * 0.13, -18, cinnabar, a, 8)
	else
		-- The tip follows the ends of the strokes. Neither stroke encodes rank.
		for j = 0, 1 do
			local u = math.clamp(writing * 2 - j, 0, 1)
			local length = w * (0.54 - j * 0.11) * u
			local sx, sy = leaf - 0.28 * w, y + size * (-0.13 + j * 0.16)
			p:sprite(51, sx + length * 0.5, sy, length, size * 0.15, 0, ink, a, 8)
			if u > 0 and u < 1 then
				p:sprite(53, sx + length, sy, size * 0.06, size * 0.07, 0, ink, a, 9)
			end
		end
	end
	local q = f.window(t, 0.11, 0.215, 0.5, 0.59)
	if q > 0 then
		local j = if writing >= 0.5 then 1 else 0
		local dx = (writing * 2 - j) * (0.54 - 0.11 * j)
		local tx = leaf + (dx - 0.28) * w
		local ty = y + size * (-0.13 + j * 0.16 + 0.015 * math.sin(58 * t))
		local len = size * 0.77
		p:sprite(50, tx + len * 0.44, ty - len * 0.44, len, len, 0, nil, q, 10)
		f:star(tx, ty, size * 0.13, gold, q)
	end
	local seal = size * (1.14 - stamp * 0.61)
	local sealX = if verdict then x - 0.42 * w else leaf
	p:sprite(53, sealX, y, size * 0.8, size * 0.66, -16, cinnabar, stamp * a * 0.75, 10)
	p:sprite(52, sealX, y, seal, seal, -12, nil, f.ramp(t, 0.6, 0.67) * a, 11)
	if target then
		local tx, ty = target.x, target.y
		local u = f.ramp(t, 0.54, 0.71)
		p:sprite(63, tx, ty, size * 0.72, size * 0.72, 90 * u, f.color, a * u, 12)
		f:line(sealX, y, tx, ty, 9, f.color, f.pop * 0.76, 8)
		if verdict then
			p:sprite(53, tx, ty, size * 0.88, size * 0.72, 0, ink, a * stamp, 13)
			p:sprite(51, tx, ty, size * 0.77, size * 0.31, -22, cinnabar, a * stamp, 14)
		end
	end
end
