-- The same client and heartbeat as live. Real rack and table fixture, no
-- network, no sound output. Never import an illustration into a public build.
local preload = coroutine.create(Art.preload)
repeat
	assert(coroutine.resume(preload))
until coroutine.status(preload) == "dead"
local profiles, cutin = modules.Profiles, modules.Cutin
local cases = requireFile("./tests/activation")(if unlocks or movie then "unlock" else "routing")
update(cases.plain.after[1], 141)
advance(5)
local view = activation.view()
local board = assert(view.felt)
local calls, saved = #requests, s
local count, peak = 0, 0
for index, p in ipairs(profiles.order) do
	local id = p.ids[1]
	local label = if id then profiles.title(C, id) else p.name
	local shot = cutin.new(vfxLayer, K, Art, p, {
		title = label,
		byline = if id then "루나   /   " .. (profiles.title(C, p.ids[2]) or p.name) else "연습실",
		detail = if id then "콜라보 발동" else "미연결 프리셋",
	})
	if p.key == "sukuna" or p.key == "light" or p.key == "luffy" then
		local copies = 0
		for _, node in ipairs(shot.root:GetDescendants()) do
			if node.ClassName == "TextLabel" and node.Text == label then copies += 1 end
		end
		assert(copies == 1 and not shot.shadow, p.key .. " fallback must use one title")
	end
	local known = bundledPortraits["portrait" .. p.key:gsub("_", "")]
	assert((shot.slot ~= nil) == (known ~= nil and not texturesDisabled), p.key)
	local steps = if movie then 38 else 31
	for f = 0, steps - 1 do
		local t = if movie then f / 24 else f / 20
		assert(shot:draw(view, t, touch, false))
		local root = shot.root
		assert(root.Position.X.Offset >= board.x - 1 and root.Position.Y.Offset >= board.y - 1)
		assert(root.Position.Y.Offset + root.Size.Y.Offset <= board.y + board.h + 1)
		assert(root.Position.X.Offset + root.Size.X.Offset <= board.x + board.w + 1)
		assert(shot.title.Text == label and shot.title.TextScaled)
		if p.key == "sukuna" or p.key == "light" or p.key == "luffy" then
			assert(shot.title.TextStrokeTransparency >= shot.title.TextTransparency)
		end
		if t>=0.2 and t<=1.15 then
			assert(root.ClipsDescendants and math.abs(root.Size.X.Offset-board.w)<=1 and math.abs(root.Size.Y.Offset-board.h)<=1)
			assert(math.abs(root.Position.X.Offset-board.x)<=1 and math.abs(root.Position.Y.Offset-board.y)<=1)
			for _,field in ipairs({shot.actor,shot.title,shot.detail}) do
				assert(field.Position.X.Offset>=0 and field.Position.X.Offset+field.Size.X.Offset<=board.w+1)
				assert(field.Position.Y.Offset>=0 and field.Position.Y.Offset+field.Size.Y.Offset<=board.h+1)
			end
		end
		if audit and f==18 then measureCard("cast-"..p.key.."-"..device[1], root) end
		if movie then
			capture(string.format("clipcut-%02d-%03d", index, f), "cast")
		elseif f == 18 then
			capture("cutin-" .. p.key)
		end
		count += 1
	end
	for _, n in ipairs(shot.root:GetDescendants()) do
		assert(not n.Active and n.ClassName ~= "TextButton" and n.ClassName ~= "ImageButton")
	end
	peak = math.max(peak, #shot.root:GetDescendants())
	shot:destroy()
	assert(not shot.root.Parent and #vfxLayer:GetChildren() == 0, p.key)
end
assert(#profiles.order == 10 and #requests == calls and s == saved)
print("PASS", "cutins", device[1], count, peak)

if movie then
	return
end

-- Feed the real server result for each ID through the production router, once
-- per seat and spectator. Receiving the same packet twice cannot start it twice.
local presentations = 0
for _, p in ipairs(profiles.order) do
	for _, id in ipairs(if unlocks then { p.recipe } else p.ids) do
		local example = assert(cases[id], id)
		for viewer, after in pairs(example.after) do
			local tiles, finish = {}, nil
			for _, tile in ipairs(after.visible or {}) do
				tiles[tile.id] = tile
			end
			for _, ev in ipairs(after.events) do
				if ev.kind == "prism_win" then
					finish = ev
				end
			end
			local runner = modules.Controller.new(vfxLayer, K, Art, nil, C, function()
				return { w = W, h = H, felt = board, seats = {}, players = after.players, tiles = tiles, me = viewer }
			end)
			runner.low = touch
			local function deliver()
				runner:consume(after.events, example.before[viewer], after, tiles, {}, finish)
			end
			deliver()
			local pending = #runner.queue.pending
			deliver()
			assert(#runner.queue.pending == pending, id .. " duplicated")
			local received = false
			while runner:busy() do
				runner:step(0.89)
				local shot = runner.current and runner.current.cutin
				if shot and runner.current.job.id == id then
					assert(not received and shot.profile == p and shot.title.Text == profiles.title(C, id), id)
					assert(shot.detail.Text ~= "" and shot.root.Parent)
					if dump and viewer == 0 then
						capture("cast-" .. id)
					end
					received = true
					presentations += 1
				end
				-- A personal build can have a real recording slot. Advancing the
				-- scene clock alone never fires the mock Sound's Loaded/Ended.
				local line = runner.voice.current
				if line then
					advance(modules.Voice.lead + 0.01)
					assert(line.IsLoaded and line.Ended.fn, id)
					line.Ended.fn()
				end
				runner:step(6)
			end
			assert(received, id .. " missing for viewer " .. viewer)
			runner:reset()
			assert(#vfxLayer:GetChildren() == 0)
		end
	end
end
print("PASS", "live cast routing", device[1], presentations, "views including spectators")
-- Exercise real Studio controls and the production teardown hooks. The
-- mock channel never references a network resource or spends match plays.
local preview = activation.preview
local studio = services.RunService.IsStudio
services.RunService.IsStudio = function()
	return false
end
assert(not modules.Preview.new(root, K, Art, Audio, C, Vfx))
preview:toggle(W, H)
assert(not preview.open)
services.RunService.IsStudio = studio
local function key(code)
	Input.InputBegan.fn({ KeyCode = code }, false)
end
local function press(name)
	click(assert(preview.panel), name)
end
local savedClip = activation.voice.clips.C051
activation.voice.clips.C051 = "fixture:voice"
key(Enum.KeyCode.F8)
assert(preview.open and preview.shot and preview.gallery and preview.runner ~= activation)
if dump then
	preview:step(0.93)
	capture("gallery-45")
end
for index, p in ipairs(profiles.order) do
	press(p.name)
	assert(preview.index == index and preview.shot.profile == p)
	if not p.recipe then
		assert(preview.shot.title.Text == "미연결 프리셋")
	else
		for _, id in ipairs(p.ids) do
			local name = profiles.title(C, id)
			assert(preview.shot.title.Text == name and preview.shot.profile == p)
			if #p.ids == 1 then break end
			local old = preview.shot.root
			press("기술 변경  ·  " .. name)
			assert(not old.Parent)
		end
		assert(preview.move == 1 and preview.shot.title.Text == profiles.title(C, p.recipe))
	end
end
press(profiles.groups.gojo.name)
press("대사 듣기")
assert(activation.voice.current and not next(activation.voice.uses))
do
	local line = activation.voice.current
	advance(0.28)
	line.TimeLength, line.TimePosition = 5.17, 2
	preview:step(modules.Reveal.duration + .03)
	assert(not preview.held and preview.take and preview.take.hush == 1, "speech should hold the portrait")
	assert(preview.elapsed < modules.Reveal.impact and activation.voice.current == line)
	line.TimePosition = 4.04
	preview:step(0.04)
	assert(preview.elapsed == modules.Reveal.impact and preview.take.hush == 0, "lost the spoken hit")
	line.Ended.fn()
	preview:step(0.46)
	assert(preview.held and preview.shot and not activation.voice.current)
end
press("다시 재생")
assert(not activation.voice.current)
press("누락 테스트")
assert(preview.shot.missing and not preview.shot.slot)
press("원화 복귀")
assert(not preview.shot.missing)
press("모션 감소")
preview:step(0.17)
local photo = preview.shot.photo or preview.shot.seal.obj
local x, y = photo.Position.X.Offset, photo.Position.Y.Offset
preview:step(0.63)
assert(preview.shot.reduced and photo.Position.X.Offset == x and photo.Position.Y.Offset == y)
press("모션 감소")
press("저사양")
press("폰 세로")
assert(preview.view.w < preview.view.h and preview.shot.low)
press("폰 가로")
assert(preview.view.w > preview.view.h and preview.shot.low)
press("1×")
preview:step(0.48)
assert(preview.rate == 0.5 and math.abs(preview.elapsed - 0.24) < 0.001)
press("효과음 끔")
press("반복 끔")
local before = preview.shot.root
preview:step((preview.shot.duration or profiles.duration) / preview.rate + .1)
assert(preview.shot and not before.Parent)
press(#profiles.order .. "종 연속")
local groups = {}
for i = 1, #profiles.order do
	local p = preview.shot.profile
	assert(not groups[p.key] and not preview.loop)
	groups[p.key] = true
	assert(preview.shot.title.Text == (if p.recipe then profiles.title(C, p.recipe) else "미연결 프리셋"))
	preview:step((preview.shot.duration or profiles.duration) / preview.rate + .1)
end
assert(preview.held and preview.shot and not preview.tourIndex and not preview.series)
press("정지")
assert(not preview.shot and preview.status.Text == "정지")
press("다시 재생")
local oldPanel = preview.panel
preview:resize(H, W, 0, 0)
assert(preview.shot and not oldPanel.Parent)
key(Enum.KeyCode.Escape)
assert(not preview.open and not preview.shot and not preview.panel)
assert(#requests == calls and s == saved)

local function liveShot(n)
	local job = { id = "A164", actor = 1, mode = "action", targets = {}, origins = {}, profile = profiles.groups.gojo, seq = n }
	assert(activation:push(job, 9))
	activation:step(0.3)
	local shot = assert(activation.current and activation.current.cutin)
	assert(shot.profile == profiles.groups.gojo and shot.title.Text == C.byId.A164.name)
	activation:setReduced(true)
	activation:step(0.21)
	assert(shot.reduced)
	activation:setReduced(false)
	activation:step(0.18)
	assert(not shot.reduced and shot.root.Parent)
	return shot.root
end
local live = liveShot(901)
assert(activation.voice.uses["fixture:voice"] == 1)
key(Enum.KeyCode.F8)
press(#profiles.order .. "종 연속")
local showing = preview.shot.root
services.Players.LocalPlayer.CharacterAdded.fn()
assert(not live.Parent and not showing.Parent and not activation:busy() and not preview.open)
assert(not activation.voice.current and activation.voice.uses["fixture:voice"] == 1)
key(Enum.KeyCode.F8)
assert(preview.shot and not preview.loop and not preview.series and not preview.tourIndex)
press("정지")
key(Enum.KeyCode.Escape)
live = liveShot(902)
assert(activation.voice.uses["fixture:voice"] == 2)
gui.Destroying.fn()
assert(not live.Parent and not activation:busy() and not activation.voice.current)
assert(not services.RunService.Heartbeat.fn and not services.Players.LocalPlayer.CharacterAdded.fn)
activation.voice.clips.C051 = savedClip
assert(s == saved and #requests == calls)
print("PASS", "gallery", device[1], "voice, all titles, series, access gate, rotation, motion, hide, respawn, destroy")

-- In-memory ContentProvider only, with one delivered and two rejected images.
-- Run last because the real bank caches successfully delivered content.
if device[1] == "tablet-landscape" and not dump then
	local slots = modules.Portraits
	local a, b, c = slots.hostedReady, slots.hostedMissing, slots.hostedBlocked
	slots.hostedReady = { id = 101, width = 827, height = 513 }
	slots.hostedMissing = { id = "rbxassetid://102" }
	slots.hostedBlocked = { id = "103" }
	local delivered = 0
	services.ContentProvider = {
		PreloadAsync = function(_, objects)
			local img = objects[1]
			delivered += 1
			if img.Image == "rbxassetid://103" then
				error("simulated unavailable asset")
			end
			img.IsLoaded = img.Image == "rbxassetid://101"
		end,
	}
	local loading = coroutine.create(Art.preload)
	repeat
		assert(coroutine.resume(loading))
	until coroutine.status(loading) == "dead"
	assert(not Art.portrait(root, "hostedReady"), "unexpected wait for download")
	advance(2)
	local image, width, height = Art.portrait(root, "hostedReady")
	assert(delivered == 3 and image and image.Image == "rbxassetid://101" and width == 827 and height == 513)
	image:Destroy()
	assert(not Art.portrait(root, "hostedMissing") and not Art.portrait(root, "hostedBlocked"))
	slots.hostedReady, slots.hostedMissing, slots.hostedBlocked = a, b, c
	print("PASS", "in-memory portrait replacement, pending load, rejection, preload exception")
end
