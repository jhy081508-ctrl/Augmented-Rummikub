-- Concatenated inside the same LocalScript fixture as Scenes.luau.
local preload = coroutine.create(Art.preload)
repeat assert(coroutine.resume(preload)) until coroutine.status(preload) == "dead"
assert(Art.activationReady() ~= texturesDisabled)
-- This suite measures the short *unvoiced* shutter at Profiles.impact.
-- Motion and Voice fixtures drive playback with their own recording clocks.
activation.voice:setEnabled(false)
local cases = requireFile("./tests/activation")()
local viewportName = device[1]
local timings, peaks, samples = {}, {}, {}
local seq, frame = 20, 0
local replay = {
	{ "C052", 1, "C052", "attack", 0.54 },
	{ "C051", 0, "C051", "attack", 0.46 },
	{ "C053", 1, "C053", "unlock", 0.70 },
	{ "release", 2, "C053", "silent", 0 },
	{ "A161", 2, "A161", "reverse", 0.61 },
	{ "A162", 2, "A162", "ward", 0.51 },
	{ "A163", 1, "A163", "attack", 0.24 },
	{ "A160", 2, "A160", "join", 0.47 },
	{ "A166", 1, "A166", "write", 0.37 },
	{ "verdict", 0, "A166", "verdict", 0.74 },
	{ "reverseAll", 3, "C051", "reverse", 0.70 },
	{ "sortie", 1, "A160", "attack", 0.52 },
	{ "unlock", 1, "C052", "unlock", 0.70 },
	{ "cap", 1, "A163", "attack", 0.75 },
	{ "blocked", 2, "A161", "reverse", 0.68 },
	{ "zero", 2, "A162", "ward", 0.69 },
}

-- Roblox would populate these properties during layout. Include nested
-- UIScale on the packed board as well as the safe area's scale and origin.
local function layoutTree(n, x, y, w, h, scaleFactor)
	n.AbsolutePosition = Vector2.new(x, y)
	n.AbsoluteSize = Vector2.new(w * scaleFactor, h * scaleFactor)
	for _, child in ipairs(n:GetChildren()) do
		if not child:IsA("GuiObject") or not child.Visible then continue end
		local pos, size = child.Position, child.Size
		local cw = w * size.X.Scale + size.X.Offset
		local ch = h * size.Y.Scale + size.Y.Offset
		local zoom = child:FindFirstChildOfClass("UIScale")
		local nextScale = if zoom then zoom.Scale * scaleFactor else scaleFactor
		local anchor = child.AnchorPoint or Vector2.zero
		layoutTree(child, x + scaleFactor * (pos.X.Offset + w * pos.X.Scale) - anchor.X * cw * nextScale,
			y + scaleFactor * (pos.Y.Offset + h * pos.Y.Scale) - anchor.Y * ch * nextScale, cw, ch, nextScale)
	end
end

local function apply(case, viewer)
	seq += 1
	events, tracks, motionTime, recording = {}, {}, 0, false
	update(case.before[viewer], seq)
	advance(4)
	events = {}
	update(case.after[viewer], seq)
	advance(4)
	layoutTree(root, safe.l, safe.t, W, H, scale.Scale)
end

local function checkScene(scene)
	local job = scene.job
	local pool = scene.p
	local root = if scene.cutin then scene.cutin.root else pool.root
	assert(root.Parent and root.Visible and not root.Active)
	local objects = if scene.cutin then (scene.cutin.stage or scene.cutin.page):GetChildren() else root:GetChildren()
	for _, obj in ipairs(objects) do
		assert(not obj.Active and obj.ClassName ~= "TextButton" and obj.ClassName ~= "ImageButton")
		if not obj.Visible then continue end
		assert(obj.Size.X.Offset >= 0 and obj.Size.Y.Offset >= 0)
		assert(obj.Position.X.Offset == obj.Position.X.Offset and obj.Position.Y.Offset == obj.Position.Y.Offset)
		if obj.ClassName == "TextLabel" then
			assert(obj.Position.X.Offset >= -1 and obj.Position.X.Offset + obj.Size.X.Offset <= W + 1)
			assert(obj.Position.Y.Offset >= -1 and obj.Position.Y.Offset + obj.Size.Y.Offset <= H + 1)
		elseif obj.Name == "activation_0" then
			local o, size = obj.ImageRectOffset, obj.ImageRectSize
			assert(o.X >= 0 and o.Y >= 0 and o.X + size.X <= 1024 and o.Y + size.Y <= 1024)
		end
	end
	for _, target in ipairs(job.targets) do
		local r = scoreRects[target.seat]
		assert(r and target.x >= r.x and target.x <= r.x + r.w)
		assert(target.y >= r.y and target.y <= r.y + r.h)
	end
end

local function reelFrame(key, id)
	if prismReel then
		capture(string.format("clipvoice-%s-%04d", if key == "C051" then "fusion" else id, frame), key)
	else
		capture(string.format("clipfx%04d", frame), key)
	end
	frame += 1
end

local function checkCase(spec, index)
	local key, viewer, id, mode, still = table.unpack(spec)
	local case = cases[key]
	apply(case, viewer)
	if mode == "silent" then
		assert(not activation:busy(), "later actions must not replay the eighth gate")
		apply(cases.gateBlock, viewer)
		assert(not activation:busy(), "blocking must not replay the eighth gate")
		return
	end
	assert(activation:busy(), key)
	local calls = #requests
	local last = activation.queue.serial
	local current = activation.queue.pending[1]
	assert(current, key)
	if current.id ~= id or current.mode ~= mode then
		error(key .. " got " .. current.id .. "/" .. current.mode)
	end
	local skills = { C051="A163", reverseAll="A161", C052="A160" }
	if skills[key] then assert(current.skill == skills[key], "wrong technique for " .. key) end
	-- An idempotent snapshot should not queue more work.
	update(case.after[viewer], seq)
	assert(activation.queue.serial == last)
	layoutTree(root, safe.l, safe.t, W, H, scale.Scale)
	if key == "verdict" then assert(last == 1 and current.number == 5 and current.targets[1].amount == 4) end
	if key == "C051" or key == "C052" or key == "reverseAll" then assert(#current.targets == 3 and last == 1) end
	if key == "C053" then assert(current.reveal and current.mode == "unlock") end
	if key == "A163" or key == "C051" then assert(#current.origins == 4) end
	if key == "A161" then assert(last == 1 and #current.targets[1].tiles == 4) end
	if key == "cap" then assert(current.targets[1].amount == 0) end
	if key == "blocked" then assert(current.credits == 1 and current.targets[1].count == 0) end
	if key == "unlock" then assert(last == 1, "ingredient replayed after unlock") end
	local first, captured, count = true, false, 0
	local remaining = 500
	local fps = if reel then 20 else 60
	local clock, framed = 0, false
	events, tracks, motionTime, recording = {}, {}, 0, true
	while activation:busy() do
		remaining -= 1
		assert(remaining >= 0, "stuck queue")
		local t0 = os.clock()
		RunService.Heartbeat.fn(1/fps)
		local delta = (os.clock() - t0) * 1000
		clock += 1/fps
		sample(clock)
		local scene = activation.current
		if scene and scene.job.framed and not scene.t then
			-- The shared opening of a collab, before its own scene joins in.
			assert(activation.show.Parent == vfxLayer)
			if reel and scene.job == current then
				reelFrame(key, id)
			end
		elseif scene then
			local job = scene.job
			if scene.cutin then
				local shot = scene.cutin
				assert(shot.root == activation.show and shot.root.Parent == vfxLayer)
				if job.reveal then
					assert(job.mode == "unlock" and job.duration == modules.Reveal.duration)
					assert(#shot.parts == #C.comboById[job.id].requiredIds and shot.def == C.comboById[job.id])
				else
					assert(job.duration == modules.Profiles.duration and job.profile == modules.Profiles.byId[job.id])
				end
				assert(shot.title.TextScaled and shot.title.Text == modules.Profiles.title(C,job.id))
				if skills[key] and job == current then
					assert(shot.actor.Text:find(C.byId[skills[key]].name,1,true),key .. " actual technique")
				end
				framed = C.comboById[job.id] ~= nil
			elseif job.framed then
				framed = true
				assert(activation.show.Name == "Collab " .. id and job.duration == Vfx.timing(id, job.acquire, job.mode))
				assert(scene.p.root.Parent.Name == "Stage")
				local x,y,w,h=modules.BoardFrame.bounds(activation.view())
				local mask=activation.show
				assert(mask.ClipsDescendants and not mask.Active)
				assert(math.abs(mask.Position.X.Offset-x)<1 and math.abs(mask.Position.Y.Offset-y)<1)
				assert(math.abs(mask.Size.X.Offset-w)<1 and math.abs(mask.Size.Y.Offset-h)<1)
			end
			table.insert(samples, delta)
			timings[id] = (timings[id] or 0) + delta
			peaks[id] = math.max(peaks[id] or 0, if scene.cutin then scene.cutin.countPlates or scene.cutin.count else scene.p.live)
			local isFirst = job == current
			if isFirst and not captured and scene.t >= still then
				captured = true
				checkScene(scene)
				if audit and activation.show then measureCard(key.."-"..viewportName,activation.show) end
				if skills[key] and current.framed then
					local shown = false
					for _, item in ipairs(activation.show:GetDescendants()) do
						if item.Name == "ActiveSkill" then
							local label = ({ reverseAll="영역 전개 · 무량공처", release="무의식의 극의 · 일격",
								C053="무의식의 극의 · 회피" })[key] or C.byId[skills[key]].name
							assert(item.Text == label and item.TextScaled, key .. "/" .. item.Text)
							shown = true
						end
					end
					assert(shown, "no visible skill in " .. key)
				end
				if key == "A163" then
					for _, tid in ipairs(job.origins) do
						local x, y = scene:piece(tid)
						assert(x and x >= tableRect.x and y >= tableRect.y and y < tableRect.y + tableRect.h, "missing played tile")
					end
				end
				if not reel then capture("act-" .. key) end
			end
			if reel and isFirst then
				reelFrame(key, id)
			elseif not reel and dump and isFirst and first and scene.t >= 0.709 then
				first = false
				capture("hit-" .. key)
			end
			count += 1
		end
	end
	assert(captured and count > 12 and #requests == calls)
	assert(framed == (string.sub(id, 1, 1) == "C"), "collabs share one finale " .. key)
	assert(activation.pool.live == 0 and not activation.show)
	sample(clock + 4)
	recording = false
	for _, obj in ipairs(vfxLayer:GetChildren()) do assert(obj == activation.pool.root and not obj.Visible, "stale " .. key .. " " .. obj.Name) end
	if reel and not prismReel then
		for _ = 1, 3 do capture(string.format("clipfx%04d", frame), key) frame += 1 end
	end
end

for i, spec in ipairs(replay) do
	if prismReel then
		if i == 1 or i == 2 or i == 4 or i == 11 then checkCase(spec, i) end
	elseif not reel or i <= 13 then checkCase(spec, i) end
end
-- Capture the full take, even when the round has already scored.
if not reel then
	-- Watch a real hit as its recipient. Unavailable tiles must never
	-- register a selection gesture, even while the player can plan.
	apply(cases.C055,2)
	advance(6)
	local shown = 0
	for _, node in ipairs(page:GetDescendants()) do
		if node.Name == "SealClock" then shown += 1 end
	end
	assert(shown > 0 and string.find(handNotes(),"봉인",1,true))
	assert(positions.hand==1, "automatic paging hid every playable tile")
	for _,id in ipairs(s.hand) do
		if tiles[id].sealed then
			mark(id)
			assert(not selected[id] and tiles[id].sealed == 2)
		end
	end
	capture("act-seals")
	-- The actual 0.2s round can end before the clock shatters. Never
	-- restart the scene or show the win before the authoritative result.
	seq += 1
	events, tracks, motionTime, recording = {}, {}, 0, false
	update(cases.C038.before[1], seq)
	advance(5)
	events, tracks, motionTime, recording = {}, {}, 0, true
	update(cases.C038.after[1], seq)
	RunService.Heartbeat.fn(.39)
	local clock = assert(activation.show)
	assert(clock.Name == "Cutin zilean" and clock.Parent)
	local played = activation.played
	update(cases.timeWin.after[1],seq)
	assert(clock.Parent and activation.show == clock and activation.current.job.finish)
	RunService.Heartbeat.fn(.43)
	assert(activation.current.cutin.detail.Name ~= "PrismVictory", "result ahead of the dial")
	RunService.Heartbeat.fn(.08)
	assert(activation.current.cutin.detail.Name == "PrismVictory")
	RunService.Heartbeat.fn(.7)
	assert(not clock.Parent and activation.played == played and not activation:busy())
	recording = false
end
do
	for _, id in ipairs({"C038","C055","C056","C057","C058","C059","C060"}) do
		local case = cases[id]
		seq += 1
		events, tracks, motionTime, recording = {}, {}, 0, false
		update(case.before[1], seq)
		advance(5)
		events, tracks, motionTime, recording = {}, {}, 0, true
		update(case.after[1], seq)
		local duration, strike = modules.Profiles.duration, modules.Profiles.impact
		local count = math.ceil(duration * 20)
		for i=0,count-1 do
			RunService.Heartbeat.fn(if i == 0 then 0 else .05)
			sample(i / 20)
			if reel then reelFrame(id, id) end
			if i == math.ceil((strike+0.12)*20) then
				local shot = assert(activation.current and activation.current.cutin,id)
				assert(shot.profile.recipe == id and shot.title.Text == C.comboById[id].name)
				if not reel then capture("hit-"..id) end
				local winner = shot.detail.Name == "PrismVictory"
				assert(winner == (id == "C056" or id == "C059"),"wrong result " .. id)
			end
		end
		RunService.Heartbeat.fn(.06)
		sample(duration+1)
		assert(not activation:busy() and not activation.show, "stale "..id)
		recording = false
	end
end
if reel then print("PASS", "reel", frame) return end
-- Two incoming hits in the same command must retain both ward results.
do
	local prev, now = cases.wards.before[2], cases.wards.after[2]
	local jobs = modules.Events.collect(now.events, prev, now, {}, modules.Registry)
	local q = modules.Queue.new()
	local n = 0
	for _, j in ipairs(jobs) do
		if j.mode == "ward" then
			n += 1
			assert(q:push(j, modules.Registry.A162, now.round))
		end
	end
	local one, two = q:pop(), q:pop()
	assert(n == 2 and one.incoming == 1 and one.before == 4 and one.after == 2 and not one.short)
	assert(two.incoming == 3 and two.before == 1 and two.after == 0 and two.short)
end
apply(cases.plain, 1)
assert(not activation:busy() and not activation.pool.root, "ordinary play produced a cut-in")
assert(#vfxLayer:GetChildren() == 0, "ordinary play produced a celebratory effect")
capture("act-quiet")
dispatchEvent({ kind = "round_win", seat = 1, text = "판 1 승리! +1승점" })
local result = vfxLayer:GetChildren()
assert(#result == 1 and result[1].Name == "RoundResult" and not result[1].Active)
advance(3)
dispatchEvent({ kind = "match_win", seat = 1 })
assert(#vfxLayer:GetChildren() == 0)
update(cases.C051.after[0], seq + 2)
assert(not activation:busy(), "late spectator replayed history")
update(cases.plain.after[1], seq + 3)
table.sort(samples)
local summary = {}
for id, peak in pairs(peaks) do table.insert(summary, id .. "=" .. peak) end
table.sort(summary)
print("PASS", "activation", viewportName, #samples, "frames", "p50/p95/max ms", string.format("%.3f/%.3f/%.3f",
	samples[math.ceil(#samples/2)], samples[math.ceil(#samples*0.95)], samples[#samples]), table.concat(summary, " "))

-- QA controls are reachable only in a simulated Studio, and all of their
-- work remains in the local sandbox even with a running match underneath.
local studio = services.RunService.IsStudio
services.RunService.IsStudio = function() return false end
assert(not modules.Preview.new(root, K, Art, Audio, C))
local preview = activation.preview
preview:toggle(W, H)
assert(not preview.open)
services.RunService.IsStudio = studio
local calls, liveState, count = #requests, s, #s.hand
local function key(code) Input.InputBegan.fn({ KeyCode = code }, false) end
events, tracks, motionTime, recording = {}, {}, 0, true
key(Enum.KeyCode.F8)
assert(preview.open and preview.runner and preview.runner ~= activation)
assert(preview.gallery and preview.shot)
click(preview.panel, "연출실")
for i = 1, 26 do
	preview:step(0.05)
	sample(i * 0.05)
end
capture("act-sandbox")
sample(6)
recording = false
click(preview.panel, "폰 가로")
click(preview.panel, "저사양 끔")
click(preview.panel, "속도  ·  1×")
click(preview.panel, "표적  ·  별")
assert(preview.victim == 3 and preview.screen == 2 and preview.low and preview.runner.speed == 0.5)
for _, obj in ipairs(preview.panel:GetDescendants()) do
	if obj.Name == "Tile 5" then obj.Activated.fn() break end
end
assert(preview.selected == 5)
click(preview.panel, "데스노트")
click(preview.panel, "단계  ·  기록")
assert(preview.runner.current.job.mode == "verdict" and preview.runner.current.job.number == 10)
click(preview.panel, "반복 끔")
for _ = 1, 100 do preview:step(0.05) end
assert(preview.runner.played >= 2)
click(preview.panel, "반복 켬")
click(preview.panel, "공격 → 방어")
assert(preview.runner.current.job.id == "A160" and #preview.list == 1)
for _ = 1, 47 do preview:step(0.05) end
assert(preview.runner.current and preview.runner.current.job.id == "A162")
click(preview.panel, "동시 발동")
assert(preview.runner.current.job.id == "C052" and #preview.runner.queue.pending == 4)
local compressed = false
for _ = 1, 280 do
	preview:step(0.05)
	if preview.runner.current and preview.runner.current.job.duration == 0.32 then compressed = true end
end
assert(compressed and not preview.runner:busy())
click(preview.panel, "폰 세로")
click(preview.panel, "연출 1 / 2")
assert(preview.demo.id == "C038" and preview.runner.show.Name == "Collab C038")
click(preview.panel, "단계  ·  기술 발동")
assert(not preview.demo and preview.runner.current.job.reveal and preview.runner.current.job.duration == modules.Reveal.duration)
click(preview.panel, "최후의 한 줄")
assert(preview.demo.id == "C056" and preview.variant == 1)
click(preview.panel, "7종 연속 재생")
local fullScreen = {}
for i = 1, 1400 do
	preview:step(.05)
	if preview.demo then fullScreen[preview.demo.id] = true
	elseif preview.runner.current and preview.runner.current.job.reveal then fullScreen[preview.runner.current.job.id] = true end
end
for _, id in ipairs({"C038", "C055", "C056", "C057", "C058", "C059", "C060"}) do
	assert(fullScreen[id],id)
end
assert(not preview.demo and not preview.runner.show)
click(preview.panel, "연출 2 / 2")
click(preview.panel, "8종 연속 재생")
local seen = {}
for _ = 1, 1000 do
	preview:step(0.05)
	local scene = preview.runner.current
	if scene then seen[scene.job.id] = true end
end
for id in pairs(modules.Registry) do assert(seen[id], id) end
assert(not preview.runner:busy())
click(preview.panel, "정지")
assert(not preview.loop and not preview.runner:busy())
-- Check all acquisition and action variants, independent of audio hardware.
-- The first beat and impact should each fire once, even across an uneven frame.
do
	local runner, cues = preview.runner, {}
	local oldAudio = runner.audio
	runner.speed = 1
	runner.audio = { play = function(name)
		table.insert(cues, { sound = name, time = runner.elapsed })
	end, cutin = function(name, gain, rate, hit)
		table.insert(cues, { sound = name, time = runner.elapsed, gain = gain, rate = rate, hit = hit })
		return function() end
	end }
	local variants = {
		A160 = { "join", "attack", "acquire" }, A161 = { "reverse", "acquire" },
		A162 = { "ward", "acquire" }, A163 = { "attack", "acquire" },
		A166 = { "write", "verdict", "acquire" }, C051 = { "attack", "reverse", "unlock" },
		C052 = { "attack", "unlock" }, C053 = { "unlock" },
	}
	local checked = 0
	for id, modes in pairs(variants) do
		for _, mode in ipairs(modes) do
			table.clear(cues)
			local job = preview:cue(id, mode)
			assert(runner:push(job, 1, true))
			for step = 1, 190 do
				runner:step(if step % 4 == 0 then 1/20 else 1/33)
				if not runner:busy() then break end
			end
			assert(not runner:busy() and runner.pool.live == 0, id)
			if job.acquire then assert(job.duration >= 1.5 and #job.targets == 0) end
			local intro = job.spec.intro
			local collab = string.sub(id, 1, 1) == "C"
			if collab and mode == "unlock" then
				-- A recipe completion plays the illustrated card, with one
				-- scheduled cue. Its later attacks retain the framed VFX path.
				assert(job.reveal and job.duration == modules.Reveal.duration and #job.targets == 0, id)
				assert(#cues == 1 and cues[1].sound == modules.Voice.effect(id, C.comboById[id].tier), id)
				assert(cues[1].hit == modules.Reveal.impact and cues[1].rate == 1 and cues[1].gain > 0, id)
				checked += 1
				continue
			end
			if collab then assert(job.framed and intro == "combo", id .. "/" .. mode) end
			if collab or job.acquire then
				if collab then
					assert(#cues == 1 and cues[1].sound == modules.Voice.effect(id, C.comboById[id].tier), id)
				else
					assert(#cues == 0, "single card acquisition should be quiet")
				end
				checked += 1
				continue
			end
			assert(#cues == (if intro then 2 else 1), id .. "/" .. mode)
			if intro then assert(cues[1].sound == intro and cues[1].time == 0) end
			local impact, beat = cues[#cues], job.duration * job.spec.hit
			if collab then beat = Vfx.finaleBurst + (job.duration - Vfx.finaleBurst) * job.spec.hit end
			local sound = if job.acquire then "combo" elseif id == "A160" and mode == "attack" then "attack" else job.spec.impact
			assert(impact.sound == sound and impact.time >= beat - 1e-6 and impact.time <= beat + 0.050001)
			checked += 1
		end
	end
	runner.audio = oldAudio
	assert(checked == 18)
	print("PASS", "stage and sound cues", viewportName, checked)
end
key(Enum.KeyCode.F8)
assert(not preview.open and not preview.panel and not preview.runner)
assert(#requests == calls and s == liveState and #s.hand == count)
print("PASS", "preview", viewportName, "sandbox control, serial/burst, no requests")

-- Repeat the same passive without rebuilding the live layer. Pool growth
-- should stop after warmup. Every cue must return every borrowed object.
local a = activation
local function ward()
	return { id = "A162", mode = "ward", actor = 2, incoming = 1, before = 3, after = 1,
		targets = { { seat = 2 } }, origins = {} }
end
local one = ward()
one.seq = 44
assert(a:push(one, 1) and not a:push(one, 1))
local function finish()
	for _ = 1, 360 do
		if not a:busy() then return end
		a:step(1/60)
	end
	error("stuck")
end
finish()
local heard, audio = {}, a.audio
a.audio = { play = function(name) table.insert(heard, name) end }
a:push(ward(), 1)
a:step(0.04)
assert(a.current.simple and a.current.job.duration == modules.Registry.A162.duration)
finish()
assert(#heard == 1 and heard[1] == "block", "a repeated ward must still be heard")
table.clear(heard)
for _ = 1, 2 do
	a:push({ id = "C052", mode = "attack", actor = 1, targets = { { seat = 2, amount = 6 } }, origins = {} }, 1)
	finish()
end
assert(#heard == 2 and heard[1] == "arise" and heard[2] == "arise")
a:push({ id = "C052", mode = "attack", actor = 1, targets = { { seat = 2, amount = 6 } }, origins = {} }, 1)
a:step(0.04)
assert(not a.current.simple and a.current.job.duration == Vfx.timing("C052", false))
finish()
a.audio = audio
local baseline = a.pool.created
for _ = 1, 64 do
	a:push(ward(), 1)
	finish()
	assert(a.pool.created == baseline and a.pool.live == 0)
end
-- Exercise the real settings callback, not just a test-only flag.
a:push(ward(), 2)
a:step(0.1)
assert(not a.current.simple)
local elapsed = a.elapsed / a.current.job.duration
show("settings")
local function toggleMotion(expected)
	for _,button in ipairs(popup:GetDescendants()) do
		if button.Name == "Action · "..expected then
			for _,caption in ipairs(button:GetDescendants()) do
				if caption.Text=="모션 줄이기" then
					button.Activated.fn()
					return
				end
			end
		end
	end
	error("motion setting missing")
end
toggleMotion("꺼짐")
assert(reduceMotion and a.reduced and a.current.simple and a.current.job.duration == 0.72)
assert(math.abs(a.elapsed / a.current.job.duration - elapsed) < 0.0001)
finish()
a:push(ward(), 3)
a:step(0.1)
assert(a.current.simple and a.current.job.duration == 0.72)
finish()
toggleMotion("켜짐")
show(nil)
assert(not reduceMotion and not a.reduced)
-- A collab keeps the common title band with reduced motion, and a toggle in
-- the middle of its finale clears the band and leaves the short result.
local function army()
	return { id = "C052", mode = "attack", actor = 1, power = 6, origins = {}, targets = { { seat = 2, amount = 6 } } }
end
a:setReduced(true)
a:push(army(), 9)
a:step(0.1)
assert(a.current.simple and a.current.job.framed and a.current.job.duration == Vfx.finaleStill and a.show.Parent)
capture("act-reduced")
finish()
assert(not a.show)
a:setReduced(false)
a:push(army(), 10)
a:step(0.1)
a:step(0.8)
assert(not a.current.simple and a.current.p ~= a.pool and a.current.p.live > 0)
a:setReduced(true)
assert(a.current.simple and not a.show and a.current.p == a.pool and a.current.job.duration == 0.72)
finish()
a:push(army(), 10)
a:setReduced(false)
a:step(0.05)
assert(not a.current.simple and a.current.job.framed and a.show, "a real combo reprise keeps its full impact")
finish()
-- The last shopper may finish a trio and start a round in successive
-- packets. Preserve a queued unlock or scored finish, but discard old hits.
a:push(ward(), 11)
a:step(0.1)
local unlock = army()
unlock.mode = "unlock"
unlock.targets = {}
assert(a:push(unlock, 11))
a:after(function() error("old-round hit played") end)
a:nextRound()
assert(not a.current and #a.queue.pending == 1 and a.queue.pending[1] == unlock and #a.deferred == 0)
a:step(0.1)
local band = a.show
assert(band and band.Parent and a.current.job == unlock)
a:push(ward(), 12)
a:nextRound()
assert(a.show == band and #a.queue.pending == 0)
finish()
local won = army()
won.finish = {seat = 1, source = "C052", text = "군단 재출격", match = false, points = 1}
a:push(won, 13)
a:step(0.3)
a:nextRound()
assert(a.current.job == won and a.show and a.show.Parent and a.elapsed == 0.3)
finish()
assert(not a.show and not a:busy() and #a.deferred == 0)
print("PASS", "prism handoff", viewportName, "queued unlock, visible unlock, scoring hit")
local ran = false
a:push(ward(), 3)
a:after(function() ran = true end)
a:step(0.12)
assert(not ran)
finish()
assert(ran)
a:push(ward(), 4)
a:step(0.12)
local stale = a.pool.root
update(cases.plain.before[1], seq + 1)
assert(not stale.Parent and not a.pool.root and not a:busy() and #a.deferred == 0)
print("PASS", "recycling", viewportName, baseline, "objects after 64 repeats, session reset")
