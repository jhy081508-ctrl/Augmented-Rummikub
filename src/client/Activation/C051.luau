-- Parallax collapses to a razor-thin horizon. There is a held exposure
-- before the lens breaks. No time scale or camera outside this drawing changes.
local red, blue, purple = Color3.fromHex("FF2753"), Color3.fromHex("3B9BFF"), Color3.fromHex("DA89FF")
local sky, violet, white = Color3.fromHex("6CCCFF"), Color3.fromHex("A894FF"), Color3.fromHex("F2FEFF")
-- A pair of orbiting streams merge into a violet shock wave. Keep the
-- fractured aperture exclusive to the reversing technique.
local function fusion(f)
	local x, y, p, t, d, a = f.cx, f.cy, f.p, f.t, f.d, f.a
	f:connectOrigins(f.window(t, 0, 0.08, 0.27, 0.48))
	local release = f.out(f.hit)
	for side = -1, 1, 2 do
		local color = if side == 1 then blue else red
		for i = 0, (if f.low then 3 else 6) do
			local q = math.max(0, t - i * 0.023)
			local radius = d * 0.54 * (1 - f.ramp(q, 0.19, 0.63) ^ 2)
			local phase = 6.9 * q - 1.19
			local u = x + side * math.cos(phase) * radius
			local v = y + side * math.sin(phase) * radius * 0.52
			local k = (1 - i * 0.115)
			f:light(u, v, d * 0.67 * k, color, a * k * (1 - release) * 0.85, 3)
			p:sprite(3, u, v, d * 0.38 * k, d * 0.38 * k, side * q * 317, color, a * k * (1 - release), 6)
			if i == 0 then
				f:star(u, v, d * 0.54, white, a * (1 - release), q * 161, 7)
			end
		end
	end
	f:light(x, y, d * 1.64, purple, f.pop, 8)
	f:star(x, y, d * 1.18, white, f.pop, 12)
	for i = 1, 3 do
		local q = f.out(f.ramp(t, 0.60 + i * 0.018, 0.91 + i * 0.018))
		p:sprite(3, x, y, d * 2 * q, d * 1.07 * q, i * 60, if i == 1 then white else purple, a * (1 - q), 10)
	end
	for _, target in ipairs(f.job.targets) do
		local q = f.out(f.ramp(t, 0.59, 0.63))
		f:line(x, y, x + (target.x - x) * q, y + (target.y - y) * q, d * 0.15, purple, a * (1 - f.hit) * q, 11)
		f:burst(target.x, target.y, f.hit, d * 0.42, purple, 7)
	end
end

return function(f)
	if f.job.mode == "attack" then
		return fusion(f)
	end
	local p, d, t, a = f.p, f.d, f.t, f.a
	local x, y = f.cx, f.cy + d * 0.012
	local backwards = f.job.mode == "reverse"
	local turn = if backwards then -1 else 1
	local velocity = math.min(0.48, t) + math.max(0, t - 0.59)
	local u = f.smooth(f.ramp(t, 0.085, 0.44))
	local squeeze = f.ramp(t, 0.52, 0.613) ^ 3
	local wake = f.out(f.hit)
	local radius = d * (0.38 + 0.55 * u + wake * 0.34)
	local b = f.view.felt
	local width = math.min(d * 3.6, f.view.w * 0.93)
	if b then
		width = math.min(width, 2 * math.min(x - b.x, b.x + b.w - x))
	end
	local h = d * (0.22 + 0.97 * u) * (1 - squeeze * 0.93 + 0.82 * wake)
	f:connectOrigins(f.window(t, 0, 0.1, 0.3, 0.46))
	p:sprite(16, x, y, width, h, 0, nil, a, 3)
	p:sprite(18, x, y, radius * 1.64, h, turn * velocity * 16, nil, a * u * 0.73, 4)
	if not f.low then
		p:sprite(7, x, y, radius * 1.75, h * 0.82, -24 * velocity, white, a, 6)
	end
	for side = -1, 1, 2 do
		local tx = x + side * width * (0.46 - u * 0.28 + wake * 0.22)
		p:sprite(
			39,
			tx,
			y,
			d * 0.46,
			h * 0.8,
			if side == 1 then 0 else 180,
			if side == -1 then violet else sky,
			a * 0.73,
			6
		)
		f:line(x + side * width / 2, y, x, y, 10 + f.pop * 62, if side == -1 then violet else sky, a, 9)
	end
	local lens = radius * (1 - 0.91 * squeeze + 0.72 * wake)
	f:light(x, y, lens * 1.38, sky, 0.51 * a, 7)
	p:sprite(17, x, y, lens, lens, turn * (velocity * 95 - 30), nil, a * (1 - wake * 0.7), 8)
	p:sprite(
		20 + math.floor(velocity * 18) % 4,
		x,
		y,
		radius * 1.4,
		radius * 0.99,
		turn * velocity * 110,
		nil,
		a * u * (1 - squeeze + 0.6 * wake),
		9
	)
	p:sprite(19, x, y, width * 0.92, d * 1.25, 0, white, f.pop, 10)
	f:star(x, y, d * 1.12, white, f.pop)
	for _, target in ipairs(f.job.targets) do
		local q = f.out(f.ramp(t, 0.584, 0.63))
		local tx = x + (target.x - x) * q
		local ty = y + (target.y - y) * q
		f:line(x, y, tx, ty, d * 0.12, sky, a * (1 - f.hit), 11)
		if backwards then
			p:sprite(32 + math.floor(t * 19) % 4, tx, ty, d * 0.45, d * 0.45, -t * 220, nil, a * q, 13)
		else
			p:sprite(38, tx, ty, d * 0.69, d * 0.69, -t * 90, white, f.pop, 13)
		end
		f:burst(target.x, target.y, f.hit, d * 0.43, sky, 7)
	end
end
