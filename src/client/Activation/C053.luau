-- A three-step ignition. Once charged, the persistent seat marker is
-- drawn by the controller from server notes, not by this animation clock.
local solar, blue, hot = Color3.fromHex("FFB53C"), Color3.fromHex("98F8FF"), Color3.fromHex("FFF9C7")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local x, y = f.cx, f.cy
	local u = f.ramp(t, 0.1, 0.64)
	local fly = f.job.mode == "attack"
	local release = f.out(f.hit)
	local lift = f.out(f.ramp(t, 0, 0.23)) * 0.44 + f.out(f.ramp(t, 0.27, 0.41)) * 0.26
		+ f.out(f.ramp(t, 0.47, 0.59)) * 0.3
	local cel = math.floor(t * 31)
	local base = y + d * 0.36
	f:light(x, y, d * 1.6, solar, lift * a * 0.77, 3, 0.83)
	if fly then f:connectOrigins(f.window(t, 0, 0.07, 0.34, 0.48)) end
	for i = -2, 2 do
		local outer = math.abs(i) * 0.5
		local h = d * (1.22 - 0.48 * outer) * lift
		local tx = x + i * d * (0.195 + release * 0.064)
		local w = d * (0.75 - 0.26 * outer)
		local z = 5 - math.abs(i)
		p:sprite(24 + (cel + i) % 6, tx, base - h * 0.45, w, h, i * 8, nil, a, z)
		if outer == 0.5 and cel % 4 ~= 0 then
			p:sprite(30 + cel % 2, x + i * d * 0.38, y - h * 0.04, d * 0.46, h * 0.94,
				i * 13, nil, a * lift, 10)
		end
	end
	for i = 1, (if f.low then 6 else 15) do
		local v = (t * (1.6 + i % 4 * 0.48) + i * 0.55) % 1
		local tx, ty = x + math.sin(i * 13.17) * d * 0.62, base - v * d * 1.03
		p:sprite(4, tx, ty, d * 0.031, d * (0.07 + 0.09 * v), -7, hot, a * math.sin(v * math.pi), 9)
	end
	for i = -1, 1 do
		local q = f.out(f.ramp(t, 0.095 + 0.14 * (i+1), 0.25 + 0.14 * (i+1)))
		local tx = x + i * d * 0.17 * (1 - u ^ 5)
		local ty = y + d * (0.22 - 0.31 * q + 0.1 * math.abs(i))
		f:star(tx, ty, d * 0.46, hot, a * q, 14, 11)
	end
	local ripple = d * (0.42 + release * 1.76)
	p:sprite(3, x, base, ripple, ripple * 0.19, 0, solar, f.pop, 9)
	f:burst(x, y, f.hit, d * 0.74, solar, 14, 4, 0.73)
	for _, tgt in ipairs(f.job.targets) do
		local q = f.ramp(t, 0.52, 0.64) ^ 2
		local tx, ty = x + (tgt.x - x) * q, y + (tgt.y - y) * q
		f:line(x, y, tx, ty, if fly then 46 else 23, solar, a * (1 - f.hit), 10, if fly then 46 else 1)
		f:star(tx, ty, d * 0.51, if fly then hot else blue, q * a)
		p:sprite(30 + cel % 2, tgt.x, tgt.y, d * 0.52, d * 0.6, 0, nil, f.pop, 14)
	end
end
