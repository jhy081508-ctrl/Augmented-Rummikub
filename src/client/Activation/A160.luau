-- On recruitment, peel a single wisp off each hit seat and pull it
-- through a narrow well. Sorties reverse the flow without recruiting again.
local lilac, cold = Color3.fromHex("9E79FF"), Color3.fromHex("9BF0FF")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local x, y = f.cx, f.cy
	local collect = f.job.mode == "join"
	local size = d * 0.68
	local emerge = f.out(f.ramp(t, 0.14, 0.52))
	local cel = math.floor(t * 16) % 4
	if not collect and not f.job.acquire then f:connectOrigins(f.window(t, 0.01, 0.08, 0.27, 0.36)) end
	f:light(x, y, size * 1.43, lilac, a * 0.8)
	p:sprite(60, x, y + size * 0.4, size * 1.85 * emerge, size * 0.52, 0, nil, a, 5)
	for _, victim in ipairs(f.job.targets) do
		local sx, sy = victim.x, victim.y
		local ex, ey = f.ax, f.ay
		if not collect then sx, sy, ex, ey = f.ax, f.ay, sx, sy end
		local q = f.smooth(f.ramp(t, 0.04, 0.4))
		local send = f.smooth(f.ramp(t, 0.41, 0.66))
		local tx, ty
		if t < 0.41 then tx, ty = f.arc(sx, sy, x, y, q, -d * 0.26)
		else tx, ty = f.arc(x, y, ex, ey, send, d * 0.24) end
		local fade = f.window(t, 0, 0.06, 0.68, 0.86)
		p:sprite(12 + cel, sx, sy, size * 0.74, size * 0.69, 0, nil, a * (1 - send), 6)
		local dist = if t < 0.41 then q else send
		for i = 1, (if f.low then 2 else 4) do
			local s = math.max(0, dist - i * 0.073)
			local px, py
			if t < 0.41 then px, py = f.arc(sx, sy, x, y, s, -d * 0.26)
			else px, py = f.arc(x, y, ex, ey, s, d * 0.24) end
			local w = size * (0.41 - i * 0.056)
			p:sprite(12 + (cel + i) % 4, px, py, w, w, -25, nil, fade, 7)
		end
		f:star(tx, ty, size * 0.47, cold, fade)
		f:line(tx, ty, ex, ey, 18, lilac, fade * send, 7)
		if collect then
			f:tiles(victim.tiles, lilac, (1 - q) * a, 4)
			p:sprite(8 + cel, ex, ey, size * 0.47, size * 0.47, 0, nil, send * a, 12)
		else
			f:burst(ex, ey, f.hit, d * 0.35, lilac, 6, 55)
		end
	end
	p:sprite(8 + cel, x, y + (1 - emerge) * size * 0.25, size * 0.95, size * emerge, 0, nil, a * (1 - f.hit * 0.66), 9)
	p:sprite(12 + cel, x, y + size * 0.29, size * 1.38, size * 0.65, 0, nil, a, 10)
	f:star(x, y - size * 0.155, size * 0.34, cold, a * emerge)
	if collect then
		f:burst(f.ax, f.ay, f.hit, d * 0.32, lilac, 8)
	end
end
