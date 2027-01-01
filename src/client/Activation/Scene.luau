-- Logical coordinates are relative to the existing UI overlay, not the camera
-- viewport. Only this drawing layer moves. Never tween a real button or tile.
local Scene = {}
Scene.__index = Scene
local hex = Color3.fromHex
local white, dark, gold = hex("FFF9ED"), hex("061520"), hex("FFE4A1")
local pi, sin, cos = math.pi, math.sin, math.cos

function Scene.ramp(t, a, b)
	return math.clamp((t - a) / (b - a), 0, 1)
end

function Scene.out(t)
	return 1 - (1 - t) ^ 3
end

function Scene.smooth(t)
	return t * t * (3 - 2 * t)
end

function Scene.window(t, a, b, c, d)
	return Scene.ramp(t, a, b) * (1 - Scene.ramp(t, c, d))
end

function Scene.arc(x, y, tx, ty, u, bend)
	local dx, dy = tx - x, ty - y
	local l = math.max(1, math.sqrt(dx * dx + dy * dy))
	local offset = 4 * u * (1 - u) * bend / l
	return x + dx * u - dy * offset, y + dy * u + dx * offset
end

-- Only actual on-screen frames are eligible. The lookup is refreshed after
-- every redraw. A private, paged-out piece never becomes a fake target.
local function bounds(v, node)
	if not node or not node.Parent or not node.Visible then return end
	local size = v.layer.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then return end
	local kx, ky = v.w / size.X, v.h / size.Y
	local w, h = node.AbsoluteSize.X * kx, node.AbsoluteSize.Y * ky
	local p, base = node.AbsolutePosition, v.layer.AbsolutePosition
	local x, y = (p.X - base.X) * kx + w * 0.5, (p.Y - base.Y) * ky + h * 0.5
	if x < 0 or x > v.w or y < 0 or y > v.h or w < 2 or w > v.w * 0.55 then return end
	return x, y, w, h
end

function Scene:piece(id)
	local ref = self.view.pieces[id]
	if not ref then return end
	if type(ref) == "table" and ref.x then return ref.x, ref.y, ref.w, ref.h end
	return bounds(self.view, ref)
end

function Scene:seat(index)
	local v = self.view
	local box = v.seats[index]
	if box then
		return box.x + box.w * 0.5, box.y + box.h * 0.75, box.w, box.h
	end
	-- Only used in drafts, board focus or after the last turn, when there
	-- is no visible seat. The caption identifies the recipient by name.
	local n = math.max(1, #v.players)
	return v.w * ((index or 1) - 0.5) / n, math.max(32, self.top - 20), v.w / n, 40
end

function Scene:name(seat)
	local p = self.view.players[seat]
	return if p then p.name else "연습실"
end

function Scene:track(view, t, low)
	self.view, self.t, self.low = view, t, low
	local b = view.felt
	self.narrow = view.w < 800
	self.top = if b then b.y else view.h * 0.24
	self.span = if b then b.h else view.h * 0.52
	self.cx = if b then b.x + b.w * 0.5 else view.w * 0.5
	self.cy = self.top + self.span * 0.59
	self.d = math.clamp(math.min(self.span * 0.8, view.w * 0.43), 95, 272)
	self.headerX = self.cx
	-- Prefer unused felt below, then beside the played tiles. Never move a
	-- physical group to make room. Crowded boards fall back to a smaller lens.
	if b and not self.job.framed and not self.job.acquire and (self.job.mode == "attack" or self.job.mode == "verdict") then
		local right, bottom = 0, 0
		for _, id in ipairs(self.job.origins) do
			local x, y, w, h = self:piece(id)
			if x and y >= b.y and y <= b.y + b.h then
				right, bottom = math.max(right, x + w * 0.5), math.max(bottom, y + h * 0.5)
			end
		end
		if bottom > 0 then
			local freeWidth, freeHeight = b.x + b.w - right, b.y + b.h - bottom
			if freeWidth > self.d * 1.52 and not self.narrow then
				self.cx = right + freeWidth * 0.51
				self.d = math.min(self.d, freeWidth * 0.52)
			elseif freeHeight > self.d * 0.55 then
				self.cy = bottom + freeHeight * 0.49
				self.d = math.min(self.d, freeHeight * 0.94)
			else
				self.d *= 0.8
			end
		end
	end
	-- On the finale stage, stand on the title band or open up behind it.
	local framed = self.job.framed
	if framed then
		local place = self.job.spec.frame
		local width, height = framed.w or view.w, framed.h or view.h
		self.cx, self.headerX, self.narrow = width * 0.5, width * 0.5, width < 800
		if place.foot then
			self.d = math.min((framed.top - 8) / place.tall, width * 0.55, 270)
			self.cy = framed.top + 6 - place.foot * self.d
		else
			self.d = math.min(height * 0.5, width * 0.5)
			self.cy = framed.middle
		end
	end
	self.ax, self.ay = self:seat(self.job.actor)
	for _, tgt in ipairs(self.job.targets) do
		tgt.x, tgt.y, tgt.w, tgt.h = self:seat(tgt.seat)
	end
	self.a = self.window(t, 0, 0.085, 0.81, 1)
	self.beat = t - self.job.spec.hit
	self.hit = self.ramp(self.beat, 0, 0.26)
	self.pop = self.window(self.beat, -0.026, 0.006, 0.026, 0.17)
end

function Scene:light(x, y, d, color, alpha, z, aspect)
	self.p:sprite(0, x, y, d, d * (aspect or 1), 0, color, alpha, z or 3)
end

function Scene:star(x, y, d, color, alpha, rot, z)
	self.p:sprite(2, x, y, d, d, rot or 0, color, alpha, z or 13)
end

function Scene:line(x, y, u, v, width, color, alpha, z, cell)
	if alpha < 0.01 then return end
	local dx, dy = u - x, v - y
	local d = math.sqrt(dx * dx + dy * dy)
	if d < 1 then return end
	local r = math.deg(math.atan2(dy, dx))
	self.p:sprite(cell or 1, x + dx * 0.5, y + dy * 0.5, d * 1.04, width, r, color, alpha, z or 7)
end

function Scene:burst(x, y, phase, d, color, n, cell, aspect, z)
	if phase <= 0 or phase >= 1 then return end
	local limit = if self.low then math.ceil(n * 0.42) else n
	for i = 1, limit do
		local r = i * 2.4 + 0.6
		local k = ((i * 23) % 13) / 13
		local dist = d * (0.38 + 0.62 * k) * self.out(phase)
		local s = d * (0.04 + 0.085 * k) * (1 - phase * 0.7)
		self.p:sprite(cell or 4, x + cos(r) * dist, y + sin(r) * dist * (aspect or 1),
			s, s * 2, math.deg(r) + 90, if i % 4 == 0 then white else color, (1 - phase ^ 2) * 0.98, z or 12)
	end
end

function Scene:mark(x, y, w, h, color, alpha)
	if alpha <= 0.01 then return end
	local d = math.clamp(math.min(w, h) * 0.52, 12, 28)
	local dx, dy = w * 0.5 + 4 - d / 2, h * 0.5 + 4 - d / 2
	for i = 0, 3 do
		local sx = if i == 1 or i == 2 then 1 else -1
		local sy = if i > 1 then 1 else -1
		self.p:sprite(6, x + dx * sx, y + dy * sy, d, d, 90 * i, color, alpha, 16)
	end
end

function Scene:tiles(ids, color, a, cap)
	if not ids or a <= 0 then return end
	for i, id in ipairs(ids) do
		if i > (cap or 8) then break end
		local x, y, w, h = self:piece(id)
		if x then
			if self.low then
				self.p:rect(x, y + h * 0.5, w, 3, color, a, 16)
			else
				self:mark(x, y, w, h, color, a)
			end
		end
	end
end

function Scene:cast(alpha)
	local job = self.job
	local v = self.view
	if not v.seats[job.actor] or alpha <= 0.01 then return end
	local r = v.seats[job.actor]
	self.p:rect(self.ax, r.y + r.h - 2, math.max(1, r.w - 12), 3, self.color, alpha, 14)
	if job.actor == v.me then
		local x, y, w, h = bounds(v, v.chips[job.id])
		if x and x > 75 + w / 2 and x + w / 2 < v.w - 12 then self:mark(x, y, w, h, self.color, alpha) end
	end
end

function Scene:connectOrigins(a)
	if a < 0.01 then return end
	local any = false
	local job = self.job
	for i, id in ipairs(job.origins) do
		if i > 4 then break end
		local x, y, w, h = self:piece(id)
		if x then
			any = true
			self:mark(x, y, w, h, self.color, a)
			self:line(x, y, self.cx, self.cy, 16, self.color, a * 0.62, 5)
		end
	end
	if not any and self.view.seats[job.actor] then
		self:line(self.ax, self.ay, self.cx, self.cy, 17, self.color, a * 0.8, 5)
	end
end

function Scene:tag(x, y, caption, w, color, a, size)
	if a < 0.01 then return end
	w = math.min(w, self.view.w - 8)
	local sx = math.clamp(x, w * 0.5 + 3, self.view.w - w * 0.5 - 3)
	local h = (size or 17) + 14
	local sy = math.clamp(y, h / 2 + 3, self.view.h - h / 2 - 3)
	self.p:rect(sx, sy, w, h, dark, a * 0.97, 21, 0, true)
	self.p:rect(sx, sy + (h - 2) / 2, w - 12, 2, color, a, 22)
	self.p:text(caption, sx, sy, w - 5, size or 17, color, a, 23)
end

local captions = {
	acquire = "증강 획득", unlock = "콜라보 완성", write = "비밀 기록", verdict = "기록 적중",
	ward = "공격 감속", charge = "기 완전 충전", reverse = "손패 반전", join = "그림자 합류",
	A160 = "병사 출격", A163 = "적청 융합", C051 = "공간 전개", C052 = "군단 출격", C053 = "제8문 개방",
}

function Scene:caption()
	local j = self.job
	if j.mode == "join" then return "병사 +" .. j.joined .. "  ·  총 " .. j.soldiers .. "명" end
	if j.mode == "verdict" and j.number then return j.number .. "번 적중" end
	if j.mode == "reverse" and (j.credits or 0) > 0 then return "반전  ·  반납권 +" .. j.credits end
	if j.mode == "ward" and j.source then
		local c = self.view.catalog
		local item = c.byId[j.source] or c.comboById[j.source]
		if item then return item.name .. " 방어" end
	end
	return captions[j.mode] or captions[j.id] or "발동"
end

-- Short enough for four seats side by side on a phone.
function Scene:label(target)
	local mode = self.job.mode
	if mode == "charge" then return "기 3 / 3" end
	if mode == "reverse" then
		return if (target.count or 0) > 0 then target.count .. "장" else "무효"
	end
	return if target.amount ~= nil then "+" .. target.amount .. "장" else nil
end

function Scene:results(a)
	if a < 0.01 then return end
	local j = self.job
	for _, target in ipairs(j.targets) do
		local str
		if j.mode == "reverse" then
			str = if (target.count or 0) > 0 then target.count .. "장 반전" else "반전 무효"
		elseif j.mode == "charge" then str = "기 3 / 3"
		elseif j.mode == "write" then str = "기록 완료"
		elseif j.mode == "ward" then
			str = if j.before then j.before .. " → " .. j.after .. "장" else "방어"
		elseif j.mode ~= "join" and target.amount ~= nil then
			str = if target.amount == 0 then "추가 0장" else "+" .. target.amount .. "장"
		end
		if str then
			local hasSeat = self.view.seats[target.seat] ~= nil
			local w = math.clamp(target.w - 5, 76, if hasSeat then 106 else 202)
			local size = if w < 94 then 14 else 17
			if not hasSeat then str = str .. " · " .. self:name(target.seat) end
			self:tag(target.x, target.y + target.h * 0.22, str, w, self.color, a, size)
		end
		if target.tiles and (j.id ~= "A161" or self.simple) then self:tiles(target.tiles, self.color, a) end
	end
end

function Scene:banner(a, small)
	if a < 0.01 then return end
	local job, p = self.job, self.p
	local card = self.view.catalog.byId[job.id] or self.view.catalog.comboById[job.id]
	local by = self:name(job.actor)
	local w = math.min(self.view.w - 14, if self.narrow then 376 else 390)
	local h = if small then 61 else 80
	local entry = if small then 0 else (1 - self.out(self.ramp(self.t, 0, 0.19)))
	local x, y = self.headerX - entry * 29, self.top + (if small then 33 else 38)
	if self.span < 180 then y -= 3 end
	local xIcon, d = x - w * 0.39, h * (0.86 + entry * 0.21)
	p:sprite(56, x, y, w, h, 0, nil, a, 25)
	p:sprite(62, xIcon, y, d, d, -22 * entry, nil, a, 26)
	local skill = job.skill and self.view.catalog.byId[job.skill]
	p:icon(skill or card, xIcon, y, d * 0.76, a, 27)
	if not small then
		local pulse = self.window(self.t, 0.04, 0.14, 0.19, 0.37)
		self:star(xIcon + d * 0.19, y - d * 0.23, 48, gold, pulse, 65 * self.t, 28)
	end
	local left = w * 0.14
	local caption = self:caption()
	if not small and self.t < job.spec.hit and not job.acquire then
		caption = captions[job.mode] or captions[job.id] or "발동"
	end
	local title = if job.spec.frame and skill then skill.name else card.name
	if job.spec.frame and skill then caption = card.name end
	p:text(title, x + left * 0.32, y - h * 0.125, w * 0.65, if small then 17 else 21, white, a, 27)
	p:text(caption .. "   ·   " .. by, x + left * 0.32, y + h * 0.16, w * 0.65, if small then 14 else 16, self.color, a, 27)
end

function Scene:draw()
	local j, t, spec = self.job, self.t, self.job.spec
	local a = self.a
	if j.framed then
		-- Shade, medals, burst, title band and result words belong to the finale.
		self:cast(a)
		if not self.simple then spec.draw(self) end
		for _, target in ipairs(j.targets) do self:tiles(target.tiles, self.color, a * self.ramp(self.beat, -0.01, 0.04)) end
		return
	end
	if self.simple then
		self:cast(a)
		self:results(a)
		self:banner(a, true)
		return
	end
	local darken = if spec.grade == 3 then 0.57 elseif spec.grade == 2 then 0.39 else 0.24
	if self.view.empty then darken = 0.79 end
	self:cast(a)
	-- Board-only shading, leaving the rack, clock and controls untouched.
	if self.view.felt then
		local b = self.view.felt
		self.p:rect(self.headerX, b.y + b.h / 2, b.w - 10, b.h - 10, dark, a * darken, 1, 0, true)
	else
		self:light(self.cx, self.cy, self.d * 2.6, dark, a, 1, 0.78)
	end
	self.p:sprite(54, self.cx, self.cy, self.d * 2.35, self.d * 1.42, 0, dark, 0.8 * a, 2)
	if j.acquire then
		local card = self.view.catalog.byId[j.id] or self.view.catalog.comboById[j.id]
		local d = self.d * 0.47 * (0.65 + self.out(self.ramp(t, 0, 0.2)) * 0.35)
		-- The outer scene is unique even on acquisition. It never simulates
		-- damage to someone who wasn't targeted.
		spec.draw(self)
		if card.requiredIds then
			local n = #card.requiredIds
			local u = self.smooth(self.ramp(t, 0.08, spec.hit))
			for k, id in ipairs(card.requiredIds) do
				local r = (k - 1) * pi * 2 / n + 1.6 * u
				local dist = d * (1.5 - u * 1.5)
				self.p:icon(self.view.catalog.byId[id], self.cx + cos(r) * dist, self.cy + sin(r) * dist * 0.54,
					d * 0.58, a * (1 - u), 18)
			end
		end
		local open = self.out(self.ramp(self.beat, -0.12, 0.035))
		d *= open
		if d > 2 then
			self.p:sprite(62, self.cx, self.cy, d, d, -40 * (1 - open), nil, a, 17)
			self.p:icon(card, self.cx, self.cy, d * 0.78, a, 18)
			self:star(self.cx + d * 0.27, self.cy - d * 0.28, d * 0.8, gold, a, t * 90, 19)
		end
	else
		spec.draw(self)
		self:results(self.ramp(self.beat, -0.01, 0.04) * a)
	end
	self:banner(self.window(t, 0, 0.072, 0.86, 1), false)
end

function Scene.new(pool, job, simple)
	return setmetatable({ p = pool, job = job, simple = simple, color = job.spec.color }, Scene)
end

return Scene
