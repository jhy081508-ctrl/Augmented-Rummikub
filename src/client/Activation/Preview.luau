-- Studio play-mode only. A second controller, six synthetic tiles and
-- three seats. No Match remote, live player views, Engine or shop calls.
local Controller = require(script.Parent:WaitForChild("Controller"))
local Cues = require(script.Parent:WaitForChild("Cues"))
local Gallery = require(script.Parent:WaitForChild("Gallery"))
local Preview = {}
Preview.__index = Preview

local ids = { "C052", "C051", "C053", "A161", "A162", "A163", "A160", "A166" }
-- The second page uses the same full-screen finale path as live public
-- events. Its example numbers are synthetic, never taken from a player's rack.
local finales = { "C038", "C055", "C056", "C057", "C058", "C059", "C060" }
local examples = {
	C038 = { text = "상대 전원 · 제한 시간 0.2초" },
	C055 = { text = "2명 적중 · 총 16장 봉인", locked = 16, cuts = 2 },
	C056 = { kind = "prism_win", text = "기록한 숫자 적중" },
	C057 = { text = "전원 12장 공격 · 변환 +2 · 반납 +3", heat = 3 },
	C058 = { text = "4연속 · 2명 적중 · 총 +16장 · 변환 +2" },
	C059 = { kind = "prism_win", text = "단 한 장으로 마무리" },
	C060 = { text = "분신 성공 · 변환 +3 · 반납 +2" },
}
local modes = {
	C052 = { "attack", "unlock" }, C051 = { "attack", "reverse", "unlock" },
	C053 = { "charge", "attack", "unlock" }, A161 = { "reverse", "acquire" },
	A162 = { "ward", "acquire" }, A163 = { "attack", "acquire" },
	A160 = { "join", "attack", "acquire" }, A166 = { "write", "verdict", "acquire" },
}
for _, id in ipairs(finales) do modes[id] = { "action", "unlock" } end
local labels = {
	action = "기술 발동",
	unlock = "콜라보 완성", attack = "공격", reverse = "반전", charge = "충전", acquire = "획득",
	join = "병사 합류", ward = "방어", write = "기록", verdict = "판결",
}
local targets = { "달", "별", "해" }
local speeds = { 1, 0.5, 0.25, 1.5, 2 }
local screens = { { "PC", 1280, 720 }, { "폰 가로", 1060, 520 }, { "폰 세로", 560, 1080 } }

function Preview.new(root, kit, art, audio, catalog, vfx, voice)
	if not game:GetService("RunService"):IsStudio() then return nil end
	return setmetatable({
		root = root, kit = kit, art = art, audio = audio, catalog = catalog, vfx = vfx,
		voice = voice, gallery = true, index = 1, move = 1, sound = false, hideArt = false, still = false,
		id = ids[1], page = ids, variant = 1, speed = 1, screen = 1, selected = 2, victim = 2, low = false,
		loop = false, open = false, kind = "one",
	}, Preview)
end

function Preview:cue(id, mode)
	local victim = self.victim
	local target = { seat = victim, tiles = { self.selected } }
	local j = { actor = 1, mode = mode, id = id, targets = { target }, origins = { self.selected } }
	if mode == "acquire" or mode == "unlock" then
		j.targets, j.origins = {}, {}
	elseif mode == "ward" then
		j.incoming, j.actor, j.source, j.before, j.after = 1, victim, "A160", 3, 1
	elseif mode == "write" or mode == "verdict" then
		if mode == "verdict" then
			j.number, target.amount = self.view.tiles[self.selected].n, 4
		end
		target.tiles = nil
	elseif mode == "reverse" then
		target.count, j.credits = 3, 2
		if id == "C051" then
			target.count, j.domain, j.credits = 6, true, 3
			table.insert(j.targets, { seat = 5 - victim, count = 6 })
		end
	elseif mode == "charge" then
		j.targets = { { seat = 1 } }
		j.dodge, j.jokers = 5, 2
	elseif mode == "join" then
		j.soldiers, j.joined = 2, 1
	elseif mode == "attack" then
		j.power = ({ A160 = 3, C052 = 12, C053 = 12, C051 = 8, A163 = 6 })[id]
		if id == "C052" then j.soldiers, j.credits, j.free = 12, 4, 2 end
		if id == "C053" then j.credits, j.free = 4, 3 end
		target.amount = if id == "A160" then 1 else j.power
		if id == "A163" or id == "C051" then j.origins = { 1, 2, 3, 4 } end
		if id ~= "A163" then table.insert(j.targets, { seat = 5 - victim, amount = if id == "A160" then 2 else j.power }) end
	end
	return j
end

function Preview:finale(job)
	local runner, v, id = self.runner, self.view, job.id
	local unlock = job.mode == "unlock"
	local sample = if unlock then { kind = "collab_unlock" } else table.clone(examples[id])
	sample.kind = sample.kind or "combo"
	sample.source, sample.seat = id, 1
	if id == "C056" and not unlock then sample.verdict = v.tiles[self.selected].n end
	sample.skill, sample.technique = Cues.legacy(sample, self.catalog)
	local duration = self.vfx.timing(id, unlock)
	runner.show = self.vfx.finale(runner.pool.layer, v.w, v.h, sample,
		self.catalog.comboById[id], targets[1], false, self.catalog, true)
	runner:collab(id, job.mode, false)
	self.demo = { id = id, elapsed = 0, duration = duration }
end

function Preview:cycleSpeed()
	self.speed = self.speed % #speeds + 1
end

function Preview:play(kind)
	if self.gallery then
		self.rate = speeds[self.speed]
		if kind ~= "stop" then Gallery.play(self) self:step(0) else self.status.Text = "정지" end
		return
	end
	self.demo = nil
	self.kind = kind
	local runner = self.runner
	runner.queue:clear()
	runner:stop()
	runner.clock = 0
	runner.serial = kind ~= "burst"
	self.list, self.wait = {}, 0
	if kind == "one" then
		table.insert(self.list, self:cue(self.id, modes[self.id][self.variant]))
	elseif kind == "compare" then
		table.insert(self.list, self:cue("A160", "attack"))
		table.insert(self.list, self:cue("A162", "ward"))
	elseif kind == "series" then
		for _, id in ipairs(self.page) do table.insert(self.list, self:cue(id, modes[id][1])) end
	elseif kind == "burst" then
		for _, id in ipairs({ "A162", "A160", "C052", "A166", "A163" }) do
			runner:push(self:cue(id, modes[id][1]), 1, true)
		end
	end
	self:step(0)
end

function Preview:step(dt)
	if self.gallery then Gallery.step(self,dt,speeds[self.speed]) return end
	local runner = self.runner
	runner.speed, runner.low = speeds[self.speed], self.low
	self.vfx.pace = runner.speed
	if self.demo then
		local d = self.demo
		d.elapsed += dt * runner.speed
		self.status.Text = string.format("%s   %.2f / %.2f s", d.id, d.elapsed, d.duration)
		if d.elapsed < d.duration then return end
		self.demo = nil
		runner:stop()
	end
	if not runner:busy() then
		if #self.list > 0 then
			local job = table.remove(self.list, 1)
			if examples[job.id] and job.mode ~= "unlock" then self:finale(job) return end
			runner:push(job, 1, true)
		elseif self.loop then
			self.wait += dt
			if self.wait >= 0.27 then self:play(self.kind) end
			return
		else
			self.status.Text = "재생 완료"
			return
		end
	end
	runner:step(dt)
	local now = runner.current
	if now then
		self.status.Text = string.format("%s   %.2f / %.2f s   ·   %d개", now.job.id, runner.elapsed, now.job.duration, now.p.live)
	end
end

function Preview:board(x, y, w, h)
	local k, spec = self.kit, screens[self.screen]
	local W, H = spec[2], spec[3]
	local scale = math.min(w / W, h / H)
	local stage = k.box(self.panel, x + (w - W * scale) / 2, y + (h - H * scale) / 2, W, H, k.c.bg, 14)
	stage.Name = "VFXPreviewBoard"
	stage.ClipsDescendants = true
	local fit = Instance.new("UIScale")
	fit.Scale, fit.Parent = scale, stage
	local board = { x = 12, y = 89, w = W - 24, h = H - 246 }
	local view = { w = W, h = H, pieces = {}, seats = {}, players = {}, tiles = {}, me = 1, felt = board }
	self.view = view
	local felt = k.box(stage, board.x, board.y, board.w, board.h, k.c.felt, 16)
	k.grad(felt, k.c.felt, k.c.feltDark)
	k.stroke(felt, k.c.bronze, 1.5)
	local sw = (W - 40) / 3
	for i = 1, 3 do
		local sx = 12 + (i - 1) * (sw + 8)
		local seat = k.box(stage, sx, 10, sw, 66, k.c.tile, 11)
		local tint = if i == 1 then k.c.accent elseif i == self.victim then k.c.danger else k.c.white
		k.stroke(seat, tint, 1.5)
		view.seats[i] = { x = sx, y = 10, w = sw, h = 66 }
		view.players[i] = { name = targets[i] }
		k.text(seat, 5, 4, sw - 10, 34, targets[i] .. (if i == self.victim then "  ·  표적" else ""), 20, tint, "center", "display")
	end
	local tw = math.min(72, (W - 110) / 6)
	for i = 1, 6 do
		local sx = W / 2 + (i - 3.5) * (tw + 9)
		local tile = { n = 5 + i, c = math.ceil(i / 2), id = i, skin = "ivory" }
		view.tiles[i] = tile
		local y0 = H - 140
		view.pieces[i] = { x = sx, y = y0 + tw * 0.64, w = tw, h = tw * 1.28 }
		k.tile(stage, sx - tw / 2, y0, tw, tw * 1.28, tile, function()
			if self.gallery then
				self.loop, self.series, self.tourIndex = false, nil, nil
				self:play("one")
			else
				self.selected = i
				self:draw()
			end
		end, not self.gallery and self.selected == i)
	end
	local hint = if self.gallery then "타일을 눌러 다시 재생" else "타일을 눌러 대상 선택    ·    " .. view.tiles[self.selected].n .. "번"
	k.text(stage, 0, H - 37, W, 27, hint, 17, k.c.sub, "center")
	local layer = k.box(stage, 0, 0, W, H, nil)
	layer.ZIndex = 12
	self.runner = Controller.new(layer, k, self.art, self.audio, self.catalog, function() return view end)
	self.runner.vfx, self.runner.sandbox = self.vfx, true
end

function Preview:controls(w, h, port)
	local k, c = self.kit, self.kit.c
	local columns = if port then 4 else 2
	local panel = k.box(self.panel, self.left + 10, self.h - h - 10, w, h, c.base, 14)
	local x, y = 10, 9
	local stride = (h - 93) / (if self.gallery then 10 else 8 / columns + 6)
	k.button(panel, x, y, w - 238, 34, if self.gallery then "연출실" else "컷인 15", "primary", function()
		self.gallery = not self.gallery
		self.loop, self.series, self.kind, self.tourIndex = false, nil, "one", nil
		self:draw()
	end, 14)
	k.button(panel, w - 222, y, 100, 34, if self.page == ids then "연출 1 / 2" else "연출 2 / 2", "secondary", function()
		self.gallery, self.series, self.tourIndex = false, nil, nil
		self.page = if self.page == ids then finales else ids
		self.id, self.variant, self.kind = self.page[1], 1, "one"
		self:draw()
	end, 14)
	k.button(panel, w - 116, y, 104, 34, "닫기  F8", "red", function() self:toggle(self.w, self.h) end, 14)
	y += 44
	local function key(label, col, cols, active, fn, span, avatar)
		local step = (w - 16) / cols
		local left, wide = x + step*col, step*(span or 1) - 5
		local style = if active then "primary" else "secondary"
		if avatar and avatar.recipe and not self.hideArt then
			local def = self.catalog.comboById[avatar.recipe]
			local _, face, palette, fh = k.cap(panel,left,y,wide,stride-6,style,fn,"Action · " .. avatar.name)
			local d = math.clamp(fh-5,9,math.min(34,wide*.32))
			k.cardIcon(face,4,(fh-d)/2,d,def,Color3.fromHex(avatar.light))
			local name = if wide < 121 then label:match("[^ ]+$") else label
			k.fit(k.text(face,d+7,fh*.5-9,wide-d-10,18,name,14,palette[4],"center"),8)
			return
		end
		return k.button(panel,left,y,wide,stride-6,label,style,fn,14)
	end
	if self.gallery then
		self.speedLabel = speeds[self.speed] .. "×"
		Gallery.controls(self, key, function() y += stride end)
	else
		for i, id in ipairs(self.page) do
			local card = self.catalog.byId[id] or self.catalog.comboById[id]
			key(card.name, (i - 1) % columns, columns, self.id == id, function()
				self.id, self.variant, self.kind = id, 1, "one"
				self:draw()
			end)
			if i % columns == 0 then y += stride end
		end
		if #self.page % columns ~= 0 then y += stride end
		key("단계  ·  " .. labels[modes[self.id][self.variant]], 0, 2, false, function()
			self.variant = self.variant % #modes[self.id] + 1
			self.kind = "one"
			self:draw()
		end)
		key("표적  ·  " .. targets[self.victim], 1, 2, false, function()
			self.victim = 5 - self.victim
			self:draw()
		end)
		y += stride
		key("한 번 재생", 0, 2, true, function() self:play("one") end)
		key(if self.loop then "반복 켬" else "반복 끔", 1, 2, self.loop, function()
			self.loop = not self.loop
			self:draw()
		end)
		y += stride
		key("속도  ·  " .. speeds[self.speed] .. "×", 0, 2, false, function()
			self.speed = self.speed % #speeds + 1
			self:draw()
		end)
		key(if self.low then "저사양 켬" else "저사양 끔", 1, 2, self.low, function()
			self.low = not self.low
			self:draw()
		end)
		y += stride
		key("공격 → 방어", 0, 2, false, function() self:play("compare") end)
		key("동시 발동", 1, 2, false, function() self:play("burst") end)
		y += stride
		key(#self.page .. "종 연속 재생", 0, 2, false, function() self:play("series") end)
		key("정지", 1, 2, false, function()
			self.kind, self.loop = "stop", false
			self:draw()
		end)
		y += stride
	end
	for i, spec in ipairs(screens) do
		key(spec[1], i - 1, #screens, self.screen == i, function()
			self.screen = i
			self:draw()
		end)
	end
	y += stride
	self.status = k.text(panel, 5, y, w - 10, 30, "", 14, c.sub, "center")
end

function Preview:clear()
	Gallery.clear(self)
	self.demo = nil
	if self.runner then self.runner:reset() end
	self.vfx.pace = 1
	if self.panel then self.panel:Destroy() end
	self.runner, self.panel, self.status, self.view, self.list = nil, nil, nil, nil, nil
end

function Preview:draw()
	self:clear()
	local w, h = self.w, self.h
	local port = w < h
	local panel = self.kit.box(self.root, 0, 0, w, h, self.kit.c.deep)
	panel.Name, panel.ZIndex, panel.Active = "StudioVFX", 101, true
	self.panel = panel
	self.left = if port then 0 else self.corner or 0
	local cw = if port then w - 20 else math.clamp((w - self.left) * 0.31, 310, 368)
	local ch = if port then 425 else math.min(h - 20, 638)
	local top = if port then self.row or 0 else 0
	self:board(if port then 10 else self.left + cw + 24, top + 10, if port then w - 20 else w - self.left - cw - 34,
		if port then h - ch - 36 - top else h - 20)
	self:controls(cw, ch, port)
	self:play(self.kind)
end

function Preview:resize(w, h, corner, row)
	self.w, self.h = w, h
	self.corner, self.row = corner or self.corner, row or self.row
	if self.open then self:draw() end
end

function Preview:close()
	self.open, self.loop, self.series, self.tourIndex = false, false, nil, nil
	self.kind = "one"
	self:clear()
end

function Preview:toggle(w, h)
	if not game:GetService("RunService"):IsStudio() then return end
	if self.open then
		self:close()
	else
		self.open = true
		if self.gallery and not self.initialScreen then
			self.initialScreen = true
			self.screen = if w < h then 3 elseif h <= 540 then 2 else 1
		end
		self:resize(w, h)
	end
end

return Preview
