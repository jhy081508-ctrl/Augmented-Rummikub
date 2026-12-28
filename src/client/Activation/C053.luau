-- A silver sidestep passes through three silhouettes and reappears at
-- each seat actually targeted. Charge keeps the trail near the caster.
local silver, blue, hot = Color3.fromHex("BDE9FF"), Color3.fromHex("669AFF"), Color3.fromHex("FAFFFF")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local x, y = f.cx, f.cy
	local fly = f.job.mode == "attack"
	local release = f.out(f.hit)
	if fly then
		f:connectOrigins(f.window(t, 0, 0.07, 0.34, 0.48))
	end
	local drift = math.sin(t * 13.5) * (1 - f.ramp(t, 0.41, 0.62))
	local base = y + d * 0.26
	local cx = x + drift * d * 0.44
	f:light(cx, y, d * 1.62, blue, 0.6 * a, 3, 0.71)
	for i = 1, (if f.low then 5 else 9) do
		local v = (t * (1.2 + i % 4 * 0.36) + i * 0.41) % 1
		local tx = cx + math.sin(i * 12.21 + v * 1.4) * d * 0.57
		local ty = base - v * d * 0.92
		p:sprite(4, tx, ty, d * 0.025, d * (0.075 + 0.12 * v), drift * 9, hot, a * math.sin(v * math.pi), 9)
	end
	for i = 3, 0, -1 do
		local q = t - 0.036 * i
		local tx = x + math.sin(q * 13.5) * (1 - f.ramp(q, 0.41, 0.62)) * d * 0.44
		local ty = y + math.cos(q * 25) * d * 0.054
		local width = d * (0.31 + 0.11 * math.abs(drift) + release * 0.25)
		p:sprite(
			3,
			tx,
			ty,
			width,
			d * 0.69,
			drift * 17,
			if i == 0 then hot else blue,
			a * (0.78 - i * 0.17),
			7 - i
		)
		f:star(tx, ty, d * (0.42 - i * 0.07), silver, a * (0.72 - i * 0.16), q * 40, 8)
	end
	p:sprite(3, x, base, d * (0.36 + release * 2.35), d * 0.37, 0, hot, f.pop, 9)
	f:burst(x, y, f.hit, d * 0.74, silver, 10, 4, 0.73)
	for _, tgt in ipairs(f.job.targets) do
		local q = f.ramp(t, 0.48, 0.64) ^ 3
		local tx, ty = cx + (tgt.x - cx) * q, y + (tgt.y - y) * q
		f:line(cx, y, tx, ty, if fly then 34 else 18, silver, a * q * (1 - f.hit), 11, 1)
		f:star(tx, ty, d * 0.53, hot, q * a)
		p:sprite(19, tgt.x, tgt.y, d * 0.81, d * 0.57, -16, blue, f.pop, 14)
	end
end
