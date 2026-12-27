-- Separate red and blue streams start on the pieces just submitted.
-- A short recoil carries the fused core into one target only.
local red, blue = Color3.fromHex("FF435D"), Color3.fromHex("4799FF")
local violet, light = Color3.fromHex("BF6AFF"), Color3.fromHex("FAD8FF")
return function(f)
	local p, d, t, a = f.p, f.d, f.t, f.a
	local target = f.job.targets[1]
	local x, y = f.cx, f.cy
	local tx, ty = x, y
	if target then tx, ty = target.x, target.y end
	local gather = f.smooth(f.ramp(t, 0.13, 0.45))
	local fly = f.ramp(t, 0.49, 0.68) ^ 2
	local cel = 40 + (math.floor(t * 24) % 6)
	local absorb = f.window(t, 0, 0.09, 0.39, 0.47)
	local redCount, blueCount = 0, 0
	for side = -1, 1, 2 do
		local color = if side == -1 then red else blue
		local sx = x + side * (1 - gather) * d * 0.65
		local sy = y + side * math.sin(gather * math.pi) * d * 0.19
		local r = (0.43 + 0.27 * gather) * d
		if absorb > 0 then
			for _, id in ipairs(f.job.origins) do
				local tile = f.view.tiles[id]
				if tile and tile.c == (if side == -1 then 1 else 2) then
					local px, py, w, h = f:piece(id)
					if px and (if side == -1 then redCount else blueCount) < 3 then
						if side == -1 then redCount += 1 else blueCount += 1 end
						f:mark(px, py, w, h, color, absorb)
						f:line(px, py, sx, sy, 19, color, absorb, 4)
					end
				end
			end
			if (if side == -1 then redCount else blueCount) == 0 and not f.job.acquire then
				f:line(f.ax, f.ay, sx, sy, 20, color, absorb * 0.78, 4)
			end
			f:light(sx, sy, r * 1.76, color, absorb * 0.98, 5)
			p:sprite(cel, sx, sy, r, r, side * t * 420, color, absorb, 7)
			p:sprite(3, sx, sy, r * 1.22, r * 0.57, side * (58 - 124 * t), color, absorb, 8)
			f:star(sx, sy, r * 0.49, light, absorb)
		end
	end
	local blast = f.window(t, 0.32, 0.445, 0.64, 0.72)
	if blast > 0 then
		local px, py = f.arc(x, y, tx, ty, fly, -d * 0.22)
		local r = d * (0.6 + 0.27 * math.sin((t - 0.38) * 16))
		if not f.low and fly > 0 then
			for j = 1, 3 do
				local v = fly * (1 - 0.19 * j)
				local ux, uy = f.arc(x, y, tx, ty, v, -d * 0.22)
				p:sprite(cel, ux, uy, r * 0.61, r * 0.61, j * 60, violet, (4 - j) * 0.16 * blast, 5)
			end
		end
		f:line(x, y, px, py, r * 0.71, violet, blast, 6, 46)
		f:light(px, py, r * 1.94, violet, blast, 7)
		p:sprite(cel, px, py, r, r, -t * 340, violet, blast, 8)
		f:star(px, py, r * 0.78, light, blast, t * 98)
	end
	local shock = f.out(f.hit)
	p:sprite(47, tx, ty, d * (0.36 + shock * 0.75), d * (0.36 + shock * 0.75), 15, violet, f.pop, 12)
	p:sprite(3, tx, ty, d * 1.26 * shock, d * 0.61 * shock, -15, light, (1 - f.hit) * a, 13)
	f:line(x, y, tx, ty, d * 0.26, violet, f.pop, 11)
	f:burst(tx, ty, f.hit, d * 0.64, light, 13)
end
