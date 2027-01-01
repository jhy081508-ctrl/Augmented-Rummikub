-- Test the real draw/voice/teardown paths with a generated span packet.
-- No private art, recording ID, or external service is required.
local preload = coroutine.create(Art.preload)
repeat
	assert(coroutine.resume(preload))
until coroutine.status(preload) == "dead"
local cases = requireFile("./tests/activation")("motion")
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
local sharedFilm = false
local pagedFilm, pageReads = false, 0
local fake = {}
local titles = {sukuna={"shrine-title",194},light={"verdict-title",226},luffy={"nika-title",232}}
local wideFilms = {luffy=true,naruto=true,saitama=true,tanjiro=true,sukuna=true}
local allFilms = {gojo=288,jinwoo=216,guy=228,sukuna=240,light=264,saitama=252,naruto=216,luffy=264,tanjiro=234,zilean=240}
function fake:FindFirstChild(name)
	if sharedFilm then
		local key = name:match("^motion(%a+)$")
		if key and allFilms[key] then
			if pagedFilm then
				local tail = if allFilms[key] % 4 == 2 then " 1 0" else ""
				return { Value = (if wideFilms[key] then "M3 640 1" else "M3 576 1") .. string.rep(" 1 0 -1 -1", allFilms[key] // 4) .. tail }
			end
			return { Value = (if wideFilms[key] then "M2 640 1" else "M2 576 1") .. string.rep(" 1 0 1 1", allFilms[key] // 4) .. (if allFilms[key] % 4 == 2 then " 1 0" else "") }
		end
	end
	if name == "motionjinwoo" then
		return if noArmy then nil else { Value = "M1" .. string.rep(" 1", 325) }
	end
	if name == "motiongojo" then
		return { Value = "M1" .. string.rep(" 1", 433) }
	end
	if missing then
		return nil
	end
	if sharedFilm then
		local key, number = name:match("^motion(%a+)_(%d+)_1$")
		local n = assert(tonumber(number))
		assert(n <= allFilms[key] and n % 4 ~= 2)
		if pagedFilm and n > 0 then
			assert(n % 4 == 1, "sought a page continuation as a standalone packet")
			pageReads += 1
			local count = if n + 3 > allFilms[key] then "1" else "3"
			return { Value = (if wideFilms[key] then "pagewide" else "page") .. count }
		end
		return { Value = if n == 0 then "book" elseif wideFilms[key] then "wide" else "shared" }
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
local shared, wide = sourceFor(576), sourceFor(640)
local old = services.EncodingService.DecompressBuffer
services.EncodingService.DecompressBuffer = function(o, data)
	local key = buffer.tostring(data)
	if key:sub(1, 4) == "page" then
		local n = tonumber(key:sub(-1))
		local packet = if key:find("wide") then wide else shared
		local offset = 4 * (n + 1)
		local page = buffer.create(offset + buffer.len(packet) * n)
		for i = 0, n do
			buffer.writeu32(page, i * 4, offset)
			if i < n then buffer.copy(page, offset, packet) end
			offset += buffer.len(packet)
		end
		return page
	end
	if key == "book" then
		return palette
	elseif key == "wide" then
		return wide
	elseif key == "shared" then
		return shared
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
	if not (table.find({ 1024, 512, 896, 448, 576, 640 }, opts.Size.X) and opts.Size.Y == opts.Size.X * 9 / 16) then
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
	assert(r.Visible and r.ClipsDescendants and math.abs(w-board.w)<=0.51 and math.abs(h-board.h)<=0.51)
	assert(math.abs(r.Position.X.Offset-board.x)<=0.51 and math.abs(r.Position.Y.Offset-board.y)<=0.51)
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
assert(shot.result.Text:find("3명 적중", 1, true) and shot.result.Text:find("총 +18장", 1, true), shot.result.Text)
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
sharedFilm = true
for _, small in ipairs({ false, true }) do
	book:open(recipe, 0, 0, view.w, view.h, small)
	book:show(false, true)
	local movie = book.shot
	assert(movie.motion and movie.shared and movie.size.X == 576 and movie.size.Y == 324)
	assert(movie:draw(book.size, 1.25 / 48, small, false) and movie.frame == 1)
	assert(movie:draw(book.size, 3.25 / 48, small, false) and movie.frame == (if small then 3 else 4))
	if small then
		for _ = 1, 12 do movie:advance(1 / 60) end
		assert(movie:draw(book.size, 11.25 / 48, true, false) and movie.frame == 12)
		movie:advance(0.09)
		assert(movie:draw(book.size, 15.25 / 48, true, false) and movie.frame == 16)
		for _ = 1, 5 do movie:advance(1 / 30) end
		assert(movie:draw(book.size, 23.25 / 48, true, false) and movie.frame == 23)
		for _ = 1, 14 do movie:advance(1 / 60) end
		assert(movie:draw(book.size, 35.25 / 48, true, false) and movie.frame == 36)
		assert(movie:draw(book.size, 37.25 / 48, true, false) and movie.frame == 37)
	end
	-- Simulate a 60 Hz screen whose sound clock updates at 12 Hz.
	local active = movie.take
	local take = { started = true, position = 0, sound = { TimePosition = 0 } }
	movie.take, movie.elapsed = take, 0.26
	for i = 1, 120 do
		take.sound.TimePosition = (i - i % 5) / 60
		local before = movie.elapsed
		local t = movie:advance(1 / 60)
		assert(t > before and math.abs(t - (0.26 + i / 60)) < 1 / 48)
	end
	take.sound.TimePosition = 2.8
	assert(math.abs(movie:advance(1 / 60) - 3.06) < 0.001)
	take.sound.TimePosition = 0
	assert(movie:advance(1 / 60) > 3.06)
	-- A stalled or reset playhead cannot make the impact run away.
	for _ = 1, 60 do movie:advance(1 / 60) end
	assert(math.abs(movie.elapsed - 3.16) < 0.001)
	take.sound.TimePosition = 3.65
	assert(math.abs(movie:advance(1 / 60) - 3.91) < 0.001)
	take.closed = true
	assert(movie:advance(1 / 60) > 3.91)
	movie.take = active
	book:close()
	assert(freed == created)
end
-- Page-local reads across holds, then a nonsequential jump and rewind.
pagedFilm = true
book:open(recipe, 0, 0, view.w, view.h, false)
book:show(false, true)
do
	local film = book.shot
	assert(film.motion and film.pages.paged and pageReads == 1)
	assert(film:draw(book.size, 3.25 / 48, false, false) and film.frame == 4 and pageReads == 1)
	assert(film:draw(book.size, 60.25 / 48, false, false) and film.frame == 61 and pageReads == 2)
	assert(film:draw(book.size, 2.25 / 48, false, false) and film.frame == 3 and pageReads == 3)
	book:close()
	assert(not film.pages and freed == created)
end
-- A shop reveal has no felt until the next round. Use the live event router
-- and switch to the board while the same texture and clock are active.
local function checkReveals()
	local previous = activation.view
	local screen = table.clone(previous())
	screen.felt = nil
	screen.hudBottom = 100
	activation.view = function() return screen end
	activation:newMatch()
	voice:setEnabled(false)
	local count = 0
	for i,def in ipairs(C.combos) do
		local id = def.id
		local ev = {kind="collab_unlock",source=id,seq=900+i,seat=1}
		if id == "C053" then
			ev.gate = 7
			activation:consume({ev},s,s,tiles,{})
			assert(not activation:busy())
			ev.gate = 8
		end
		-- C038 became the stage-five time family in season six. Its
		-- illustration and shot are still registered in Profiles.
		if modules.Profiles.byId[id] then
			activation:consume({ev},s,s,tiles,{})
			activation:consume({ev},s,s,tiles,{})
			activation:step(0.5)
			local film = assert(activation.current.cutin,id)
			assert(film.motion and film.shared and film.pages.paged and film.heading.Text == def.name, id)
			assert(film.result.Text:find(def.winCondition or def.summary,1,true))
			local function checkBox(stage)
				local f = film.root
				local w,h = f.Size.X.Offset, f.Size.Y.Offset
				local x,y = f.Position.X.Offset, f.Position.Y.Offset
				assert(film.surround.Size.X.Offset < screen.w and film.surround.Size.Y.Offset < screen.h)
				assert(x >= 0 and y >= 0 and x+w <= screen.w and y+h <= screen.h)
				local pw,ph = film.picture.Size.X.Offset, film.picture.Size.Y.Offset
				assert(math.abs(pw*9/16-ph)<1)
				assert(film.size.X == (if wideFilms[film.profile.key] then 640 else 576))
				local fx,fy,fw,fh = modules.BoardFrame.bounds(screen)
				assert(math.abs(x-fx)<=0.51 and math.abs(y-fy)<=0.51)
				assert(math.abs(w-fw)<=0.51 and math.abs(h-fh)<=0.51 and f.ClipsDescendants)
				local px,py = film.picture.Position.X.Offset,film.picture.Position.Y.Offset
				assert(px>=0 and py>=0 and px+pw<=w+1 and py+ph<=h+1)
				assert(pw>=math.min(fw,fh*16/9)*0.58-1)
				if titles[film.profile.key] then
					assert(not film.wash and film.backdrop and film.backdrop.Parent==f)
					assert(film.backdrop.Rotation==film.feather.Rotation)
					local copies=0
					for _,obj in ipairs(f:GetDescendants()) do
						if obj.ClassName=="ImageLabel" and obj.ImageContent==film.picture.ImageContent then
							copies+=1
						end
					end
					assert(copies==1,film.profile.key.." repeats lettering in the margins")
				else
					assert(film.wash.ImageContent==film.picture.ImageContent and not film.wash.Active)
					assert(film.wash.Size.X.Offset==w and film.wash.Size.Y.Offset==h)
				end
				assert(film.surround.Size.X.Offset==w and film.surround.Size.Y.Offset==h)
				local prev = 0
				for _,obj in ipairs({film.by,film.heading,film.result}) do
					local bx,by = obj.Position.X.Offset,obj.Position.Y.Offset
					assert(by >= prev and bx>=0 and bx+obj.Size.X.Offset<=w+1)
					prev = by + obj.Size.Y.Offset
					assert(prev<=h+1 and (bx>=px+pw-1 or by>=py+ph-1))
					if audit then
						print("TEST",device[1].."-"..id..stage,obj.Size.X.Offset,obj.Size.Y.Offset,obj.Font,obj.TextSize,
							obj.TextWrapped,obj.TextScaled,obj:FindFirstChildOfClass("UITextSizeConstraint").MinTextSize,(obj.Text:gsub("\n","|")))
					end
				end
				if audit and stage=="shop" and id=="C051" then print("PASS panel",device[1],w,h,pw,ph,screen.pixelScale) end
			end
			checkBox("shop")
			local image = film.image
			screen.felt = board
			activation:nextRound()
			activation:step(0.4)
			assert(activation.current.cutin==film and image==film.image)
			bounds(film)
			checkBox("board")
			if dump then
				-- Export only the layout and exposure index. The offline renderer
				-- reads the real 48 Hz image from the staged motion pages.
				local key=film.profile.key
				local at=if key=="jinwoo" then 2.90 elseif key=="light" then 3.54
					elseif key=="luffy" then 1.2 else math.max(0.85,film.impact*0.74)
				assert(film:draw(screen,at,touch,false))
				local asset="film"..key.."_"..film.frame
				film.picture.Name=asset
				if film.wash then film.wash.Name=asset.."_ambient" end
				capture("cinema-"..key)
				film.picture.Name="Shot"
				if film.wash then film.wash.Name="Ambient" end
			end
			local title=titles[film.profile.key]
			if title then
				-- The name is embedded in the late exposure, after the impact.
				assert(film:draw(screen,title[2]/48,touch,false))
				if modules.Portraits[film.profile.key].illustrated then
					assert(film.signed and film.signedAt, film.profile.key.." must hand the title to the image")
					assert(film.heading.Text=="판승 조건" and film.result.Text==def.winCondition)
					assert(film.heading.TextTransparency==0 and film.result.TextTransparency==0)
				else
					assert(film.heading.Text==def.name)
				end
				checkBox("legend")
				if dump then
					film.picture.Name="film"..film.profile.key.."_"..film.frame
					capture(title[1])
					film.picture.Name="Shot"
				end
			end
			-- Rotate during this same exposure. No replay, extra decoder or
			-- attempt to preserve stale coordinates from the previous board.
			local createdBefore,clockBefore=created,film.elapsed
			local ow,oh=screen.w,screen.h
			screen.w,screen.h=oh,ow
			screen.felt={x=10,y=22,w=oh-20,h=math.max(90,ow*0.57)}
			assert(film:draw(screen,clockBefore,touch,false))
			checkBox("rotation")
			assert(film.heading.Text==def.name, "early frame retained the final caption")
			assert(film.elapsed==clockBefore and film.image==image and created==createdBefore)
			screen.w,screen.h=ow,oh
			screen.felt = nil
			local ratio = screen.pixelScale
			screen.pixelScale = ratio * 1.5
			activation:step(0.15)
			checkBox("resize")
			screen.pixelScale = ratio
			activation:step(10)
			assert(not activation:busy() and freed==created)
			count += 1
		end
		local card = modules.Reveal.new(vfxLayer,K,Art,C,def,"테스트")
		assert(card:draw(screen,modules.Reveal.hold,false,true))
		local n = #def.requiredIds
		assert(card.count.Text == (if n==1 then "각성" else n.."   /   "..n))
		assert(card.w < screen.w and card.h < screen.h and card.surround.Size.X.Offset < screen.w)
		screen.felt=board
		assert(card:draw(screen,modules.Reveal.hold,false,true))
		assert(card.root.ClipsDescendants and math.abs(card.w-board.w)<1 and math.abs(card.h-board.h)<1)
		assert(math.abs(card.x-board.x)<1 and math.abs(card.y-board.y)<1)
		if audit then measureCard("still-"..def.id.."-"..device[1],card.root) end
		if dump and (def.id=="C051" or def.id=="C038") then capture("still-"..def.id) end
		screen.felt=nil
		card:destroy()
	end
	assert(count==10)
	activation.view = previous
	voice:setEnabled(true)
	activation:newMatch()
end
checkReveals()

-- End-to-end: the third material is bought from the shelf while the shop
-- is still open. The subsequent turn must keep the same film and move it.
do
	local m = TestEngine.new(24, 0, 2)
	local shop, owner = TestEngine.ShopService, m.players[1]
	for _, id in ipairs({"A161","A162"}) do assert(shop.grantAugment(m,owner,id)) end
	m:startRound(0)
	m:settle(2,1)
	owner.gold = 20
	shop.startShop(m, workspace:GetServerTimeNow())
	owner.offer[1] = {id="A163",tier=4}
	update(m:view(1),667)
	activation:reset()
	activation.silent = true
	assert(not shop.buy(m,owner,1) and owner.combos.C051)
	update(m:view(1),667)
	assert(not activation.view().felt)
	activation:step(1)
	local current = assert(activation.current and activation.current.cutin)
	assert(current.motion and current.profile.key=="gojo" and current.heading.Text==recipe.name)
	if dump then capture("completed-shop") end
	m:startRound(workspace:GetServerTimeNow())
	update(m:view(1),667)
	activation:step(0.57)
	assert(activation.view().felt and activation.current.cutin==current)
	if dump then capture("completed-board") end
	activation:reset()
	assert(freed==created)
	if dump then
		openRecipes("A161")
		capture("codex-goal")
	end
end
print("PASS motion", device[1], uploads, "frames, voice sync, fallbacks and release", created, freed)
