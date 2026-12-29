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
local created, freed, uploads, hits = 0, 0, 0, 0
local fail, missing = false, false
local fake = {}
function fake:FindFirstChild(name)
	if name == "motiongojo" then
		return { Value = "M1" .. string.rep(" 1", 433) }
	end
	if missing then
		return nil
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
local phone = buffer.create(buffer.len(spans) - 13824 * 2)
buffer.copy(phone, 0, spans, 0, buffer.len(phone))
local old = services.EncodingService.DecompressBuffer
services.EncodingService.DecompressBuffer = function(o, data)
	local key = buffer.tostring(data)
	if key == "book" then
		return palette
	elseif key == "frame" then
		return spans
	elseif key == "small" then
		return phone
	end
	return old(o, data)
end
local create = services.AssetService.CreateEditableImage
services.AssetService.CreateEditableImage = function(o, opts)
	if not ((opts.Size.X == 1024 and opts.Size.Y == 576) or (opts.Size.X == 512 and opts.Size.Y == 288)) then
		return create(o, opts)
	end
	if fail == "large" and opts.Size.X == 1024 then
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
activation.audio.cutin = function()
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
activation:reset()
voice:newMatch()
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
print("PASS motion", device[1], uploads, "frames, voice sync, fallbacks and release", created, freed)
