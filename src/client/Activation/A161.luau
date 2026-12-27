-- Flip the direction of travel at the hinge, then return only the
-- credits the server actually granted. This never implies healing HP.
local enamel = Color3.fromHex("133D45")
local mint, pale = Color3.fromHex("64FBD9"), Color3.fromHex("E1FFEE")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local target = f.job.targets[1]
	local x, y = f.cx, f.cy
	local tx, ty = x, y
	if target then tx, ty = target.x, target.y end
	local opening = f.out(f.ramp(t, 0, 0.34))
	local reverse = f.smooth(f.ramp(t, 0.44, 0.7))
	local spin = 158 * (t - reverse * 1.18)
	local size = d * (0.59 + 0.28 * opening - 0.14 * reverse)
	f:light(x, y, size * 1.47, mint, a * 0.66)
	local frame = 32 + math.floor(13 * (t - reverse)) % 4
	p:sprite(frame, x, y, size, size, spin, nil, a, 6)
	p:sprite(3, x, y, size * 0.65, size * 0.65, -spin, pale, a * 0.89, 7)
	local flip = math.abs(math.cos(math.pi * f.ramp(t, 0.32, 0.62)))
	local w = size * 0.265 * math.max(0.04, flip)
	for side = -1, 1, 2 do
		local sx = x + size * (if f.job.flip then 0.154 else 0.075) * side
		p:rect(sx, y, w, size * 0.42, if side == -1 then mint else pale, a, 8, side * (8 + 8 * flip), true)
		if f.job.flip and flip > 0.63 then
			local n = if side == -1 then f.job.flip.before else f.job.flip.after
			p:text(tostring(n), sx, y, size * 0.27, size * 0.164, enamel, a * f.ramp(flip, 0.63, 0.98), 9)
		else
			p:sprite(4, sx, y, w * 0.57, size * 0.19, side * 9, enamel, a, 9)
		end
	end
	for i = 1, (if f.low then 5 else 11) do
		local u = (t * 1.8 + i * 0.29) % 1
		local r = i * 2.4 + u * 1.7
		local distance = (1 - u) * size * 0.65
		f:star(x + math.cos(r) * distance, y + math.sin(r) * distance, size * 0.16, pale, a * math.sin(u * math.pi))
	end
	if target then
		local q = f.smooth(f.ramp(t, 0.14, 0.54))
		local ux, uy = f.arc(x, y, tx, ty, q, d * 0.24)
		f:line(x, y, ux, uy, 19, mint, q * a, 8)
		f:star(ux, uy, d * 0.44, pale, a * q)
		f:tiles(target.tiles, mint, a * opening)
		if target.tiles then
			for _, id in ipairs(target.tiles) do
				local px, py, _, h = f:piece(id)
				if px then f:line(x, y, px, py - h * 0.5, 13, mint, f.pop * 0.8, 10) end
			end
		end
		if (f.job.credits or 0) > 0 then
			local back = f.out(f.ramp(t, 0.54, 0.88))
			local bx, by = f.arc(x, y, f.ax, f.ay, back, -d * 0.34)
			f:line(x, y, bx, by, 18, mint, a, 9)
			f:star(bx, by, d * 0.42, pale, back * a)
		end
	end
	f:burst(x, y, f.hit, d * 0.51, mint, 10, 2)
end
