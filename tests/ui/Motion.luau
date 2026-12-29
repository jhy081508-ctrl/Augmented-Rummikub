-- Test the real draw/voice/teardown paths with a generated span packet.
-- No private art, recording ID, or external service is required.
local preload = coroutine.create(Art.preload)
repeat
	assert(coroutine.resume(preload))
until coroutine.status(preload) == "dead"
local cases = requireFile("./tests/activation")(false)
update(cases.plain.after[1], 141)
advance(5)
local view = activation.view()
local board = assert(view.felt)
local voice, recipe = activation.voice, C.comboById.C051
local line = "fixture:domain"
voice.clips.C051 = line
local riseLine = "fixture:arise"
voice.clips.C052 = riseLine
local created, freed, uploads, hits = 0, 0, 0, 0
local fail, missing = false, false
local noArmy = false
local fake = {}
function fake:FindFirstChild(name)
	if name == "motionjinwoo" then
		return if noArmy then nil else { Value = "M1" .. string.rep(" 1", 325) }
	end
	if name == "motiongojo" then
		return { Value = "M1" .. string.rep(" 1", 433) }
	end
	if missing then
		return nil
	end
	local index = tonumber(name:match("^motionjinwoo_(%d+)_1$"))
	if index then
		return { Value = if index == 0 then "book" elseif index > 216 then "soldierSmall" else "soldier" }
	end
	return {
		Value = if name == "motiongojo_0_1"
			then "book"
			elseif tonumber(name:match("_(%d+)_")) > 288 then "small"
			else "frame",
	}
end
services.ReplicatedStorage.FindFirstChild = function(_, name)
	assert(name == "ChaosMotion")
	return fake
end
local palette = buffer.create(8192 * 128 + 24576 * 32 + 32767 * 16)
local spans = buffer.create(18431 * 2 + 2 * 2 + 3 * 2 + 18)
buffer.writeu16(spans, 0, 8192)
buffer.writeu16(spans, 2, 32767)
buffer.writeu16(spans, 4, 32768)
buffer.writeu16(spans, 6, 65534)
buffer.writeu16(spans, 8, 32769)
buffer.writeu16(spans, 10, 65535)
buffer.writeu8(spans, 12, 91)
for n, offset in ipairs({ 1048576, 1834976, 1835008, 2359264, 1835024, 0 }) do
	buffer.writeu8(palette, offset, n)
end
local function sourceFor(width)
	local pixels = width * width * 9 / 16
	local b = buffer.create(buffer.len(spans) - (1024 * 576 - pixels) / 16)
	buffer.copy(b, 0, spans, 0, buffer.len(b))
	return b
end
local phone, soldier, soldierSmall = sourceFor(512), sourceFor(896), sourceFor(448)
local old = services.EncodingService.DecompressBuffer
services.EncodingService.DecompressBuffer = function(o, data)
	local key = buffer.tostring(data)
	if key == "book" then
		return palette
	elseif key == "frame" then
		return spans
	elseif key == "soldier" then
		return soldier
	elseif key == "soldierSmall" then
		return soldierSmall
	elseif key == "small" then
		return phone
	end
	return old(o, data)
end
local create = services.AssetService.CreateEditableImage
services.AssetService.CreateEditableImage = function(o, opts)
	if not (table.find({ 1024, 512, 896, 448 }, opts.Size.X) and opts.Size.Y == opts.Size.X * 9 / 16) then
		return create(o, opts)
	end
	if fail == "large" and opts.Size.X > 512 then
		error("Texture budget")
	end
	if fail == true then
		return nil
	end
	created += 1
	local released = false
	return {
		Size = opts.Size,
		WritePixelsBuffer = function(_, _, _, rgba)
			assert(not released and buffer.len(rgba) == opts.Size.X * opts.Size.Y * 4)
			for i, pos in ipairs({ 0, 32, 64, 80, 96, 128 }) do
				assert(buffer.readu8(rgba, pos) == i, i)
			end
			assert(buffer.readu8(rgba, 112) == 91)
			uploads += 1
		end,
		Destroy = function()
			assert(not released)
			released = true
			freed += 1
		end,
	}
end
local lastCue
activation.audio.cutin = function(name)
	lastCue = name
	hits += 1
	return function() end
end
local function bounds(shot)
	local r = shot.root
	local w, h = r.Size.X.Offset, r.Size.Y.Offset
	assert(r.Visible and w <= board.w + 1 and h <= board.h + 1)
	assert(r.Position.Y.Offset >= board.y - 1 and r.Position.Y.Offset + h <= board.y + board.h + 1)
	local pic = shot.picture
	assert(math.abs(pic.Size.X.Offset * 9 / 16 - pic.Size.Y.Offset) < 1.1 and not r.Active)
	for _, label in ipairs({ shot.by, shot.result }) do
		assert(label.TextScaled and #label.Text > 0)
		assert(label.Position.X.Offset + label.Size.X.Offset <= w + 1)
		assert(label.Position.Y.Offset + label.Size.Y.Offset <= h + 1)
	end
end
local function play(id, mode, seq, finish)
	local j = {
		id = id,
		mode = mode,
		finish = finish,
		actor = 1,
		seq = seq,
		targets = if mode == "reverse" then { { seat = 2, count = 6 }, { seat = 3, count = 4 } } else {},
		origins = {},
		credits = if mode == "reverse" then 3 else nil,
		domain = mode == "reverse",
		profile = if mode == "unlock" then nil else modules.Profiles.byId[id],
	}
	assert(activation:push(j, 3))
	activation:step(0.11)
	return assert(activation.current.cutin)
end

local book = activation.folio
book:open(recipe, 0, 0, view.w, view.h, touch)
assert(not book.shot.motion)
book:show(false, true)
assert(book.shot.motion and voice.current and not next(voice.uses))
local first = book.shot
advance(0.27)
voice.current.TimeLength, voice.current.TimePosition = 5.17, 1.65
book:step(0.033)
assert(first.elapsed >= 1.90 and first.elapsed < 1.94)
local previous, previousTime = voice.current, first.elapsed
book:resize(0, 0, view.h, view.w)
assert(voice.current == previous and first == book.shot and first.elapsed == previousTime)
book:close()
assert(not voice.current and not first.root.Parent and freed == created)
book:open(recipe, 0, 0, view.w, view.h, touch)
book:show(false, true)
advance(0.29)
voice.current.Ended.fn()
book:step(6.1)
assert(not book.shot.motion and not book.elapsed and freed == created)
book:close()
hits = 0
local shot = play("C051", "unlock", 10)
assert(shot.motion and shot.duration == 6 and voice.uses[line] == 1)
bounds(shot)
activation:step(0.85)
assert(shot.elapsed == 0.26 and hits == 0)
advance(0.28)
local sound = voice.current
sound.TimeLength, sound.TimePosition = 5.17, 1.59
activation:step(0.034)
assert(if touch then shot.frame == 333 else shot.frame >= 89 and shot.frame <= 90)
local n = uploads
activation:step(0)
assert(uploads == n)
sound.TimePosition = 4.04
activation:step(0.06)
assert(hits == 1 and shot.frame == (if touch then 392 else 207))
sound.TimePosition = 4.62
activation:step(0.05)
assert(hits == 1)
sound.Ended.fn()
activation:step(1.35)
assert(not activation:busy() and not shot.root.Parent and freed == created)
assert(not play("C051", "attack", 11).motion and not voice.current)
activation:reset()
shot = play("C051", "reverse", 12, { match = false, text = "적청 융합" })
assert(shot.motion and voice.uses[line] == 2)
bounds(shot)
activation:setReduced(true)
activation:step(0.04)
assert(not shot.root.Visible and shot.poster.root.Visible)
activation:setReduced(false)
activation:step(0.04)
assert(shot.root.Visible)
voice:setEnabled(false)
activation:step(2)
assert(shot.elapsed > 2 and not voice.current)
assert(not shot.result.Text:find("판 승리"))
activation:step(2.4)
assert(shot.result.Text:find("판 승리") and shot.result.Text:find("적청 융합"))
activation:reset()
voice:setEnabled(true)
assert(not play("C051", "reverse", 13).motion and not voice.current)
activation:newMatch()
fail = true
assert(not play("C051", "unlock", 14).motion)
activation:reset()
fail = "large"
book:open(recipe, 0, 0, view.w, view.h, false)
book:show(false, true)
assert(book.shot.motion and book.shot.mobile and book.shot.size.X == 512)
book:close()
fail = false
shot = play("A164", "action", 15)
assert(shot.motion)
missing = true
activation:step(0.12)
assert(shot.poster.root.Visible and not shot.root.Visible)
activation:reset()
missing = false

local preview = activation.preview
local spent = voice.uses[line]
Input.InputBegan.fn({ KeyCode = Enum.KeyCode.F8 }, false)
click(assert(preview.panel), modules.Profiles.groups.gojo.name)
assert(preview.shot.motion)
click(preview.panel, "대사 듣기")
assert(preview.take and preview.shot.motion and voice.current)
advance(0.3)
voice.current.TimeLength, voice.current.TimePosition = 5.17, 4.04
preview:step(0.025)
assert(preview.shot.struck)
voice.current.Ended.fn()
preview:step(2)
assert(preview.held and not preview.shot.motion and freed == created)
Input.InputBegan.fn({ KeyCode = Enum.KeyCode.Escape }, false)
assert(voice.uses[line] == spent)
assert(freed == created and not voice.current)

-- A real four-seat sweep results in one order to the entire army. Retries
-- of that public packet and local reduced motion must not repeat the line.
local function wave(viewer)
	local example = cases.C052
	local after, tiles = example.after[viewer], {}
	for _, tile in ipairs(after.visible or {}) do
		tiles[tile.id] = tile
	end
	for _ = 1, 2 do
		activation:consume(after.events, example.before[viewer], after, tiles, {})
	end
	activation:step(0.11)
	local scene = assert(activation.current)
	assert(scene.job.id == "C052" and #scene.job.targets == 3 and #activation.queue.pending == 0)
	return scene.cutin
end
activation:newMatch()
local join = {
	id = "A160",
	mode = "join",
	seq = 16,
	actor = 1,
	joined = 1,
	soldiers = 4,
	targets = {},
	origins = {},
	profile = modules.Profiles.byId.A160,
}
assert(activation:push(join, 3))
activation:step(0.11)
assert(not activation.current.cutin.motion and not voice.current)
activation:reset()
-- The same sweep may contain both a defended target and a real hit.
local function guarded(amount)
	assert(activation:push({
		id = "C052",
		mode = "attack",
		actor = 1,
		seq = 17,
		attempt = true,
		targets = { { seat = 2, amount = 0 }, { seat = 3, amount = amount } },
		origins = {},
		profile = modules.Profiles.byId.C052,
	}, 3))
	activation:step(0.11)
	return activation.current.cutin
end
assert(not guarded(0).motion and not voice.current and not next(activation.films))
activation:reset()
assert(guarded(2).motion and voice.current and voice.uses[riseLine] == 1)
activation:newMatch()

hits = 0
shot = play("C052", "unlock", 18)
assert(shot.motion and shot.duration == 4.5 and shot.root.Name == "ShadowArise")
assert(shot.size.X == (if touch then 448 else 896) and voice.uses[riseLine] == 1)
bounds(shot)
activation:nextRound()
assert(activation.current.cutin == shot)
advance(0.3)
sound = voice.current
assert(sound and sound.SoundId == riseLine)
sound.TimeLength, sound.TimePosition = 2.792, 2.24
activation:step(0.03)
assert(hits == 0 and shot.frame == (if touch then 277 else 121))
sound.TimePosition = 2.54
activation:step(0.03)
assert(hits == 1 and shot.struck and lastCue == "arise")
sound.TimePosition = 2.76
activation:step(0.03)
sound.Ended.fn()
activation:step(0.6)
assert(not voice.current and shot.elapsed > 3.5 and shot.root.Visible and hits == 1)
activation:step(1)
assert(not activation:busy() and freed == created)
shot = wave(0)
assert(shot.motion and voice.uses[riseLine] == 2 and voice.current)
bounds(shot)
assert(shot.result.Text:find("병력") and shot.result.Text:find("총 +18장", 1, true), shot.result.Text)
activation:reset()
assert(not wave(1).motion and not voice.current)
activation:newMatch()
voice:setEnabled(false)
for i = 1, 3 do
	shot = wave(i)
	assert((shot.motion == true) == (i <= 2) and not voice.current)
	activation:reset()
end
voice:setEnabled(true)
activation:newMatch()
noArmy = true
assert(not play("C052", "unlock", 19).motion)
activation:reset()
noArmy = false
local monarch = C.comboById.C052
book:open(monarch, 0, 0, view.w, view.h, touch)
book:show(false, true)
assert(book.shot.motion and book.shot.duration == 4.5 and voice.current and voice.current.SoundId == riseLine)
book:close()
Input.InputBegan.fn({ KeyCode = Enum.KeyCode.F8 }, false)
click(assert(preview.panel), modules.Profiles.groups.jinwoo.name)
click(preview.panel, "대사 듣기")
assert(preview.shot.motion and preview.shot.duration == 4.5 and voice.current.SoundId == riseLine)
Input.InputBegan.fn({ KeyCode = Enum.KeyCode.Escape }, false)
assert(not next(activation.films) and not next(voice.uses) and freed == created)
assert(wave(1).motion and voice.current)
activation:reset()
assert(not voice.current and freed == created)
print("PASS motion", device[1], uploads, "frames, voice sync, fallbacks and release", created, freed)
