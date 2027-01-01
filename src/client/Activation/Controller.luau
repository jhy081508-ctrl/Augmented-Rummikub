-- The client owns one of these and drives it from its existing Heartbeat.
-- The Studio sandbox owns a second, isolated instance using synthetic jobs.
local folder = script.Parent
local Registry = require(folder:WaitForChild("Registry"))
local Events = require(folder:WaitForChild("Events"))
local Queue = require(folder:WaitForChild("Queue"))
local Pool = require(folder:WaitForChild("Pool"))
local Scene = require(folder:WaitForChild("Scene"))
local Cues = require(folder:WaitForChild("Cues"))
local Voice = require(folder:WaitForChild("Voice"))
local Recordings = require(folder:WaitForChild("Recordings"))
local Profiles = require(folder:WaitForChild("Profiles"))
local Casts = require(folder:WaitForChild("Casts"))
local Cutin = require(folder:WaitForChild("Cutin"))
local Reveal = require(folder:WaitForChild("Reveal"))
local Motion = require(script.Parent:WaitForChild("Motion"))
local Controller = {}
Controller.__index = Controller

function Controller.new(layer, kit, art, audio, catalog, view)
	local voice = Voice.new(Recordings, nil, audio)
	if audio and audio.prime then audio.prime(voice.clips) end
	return setmetatable({
		pool = Pool.new(layer, kit, art), queue = Queue.new(), audio = audio, voice = voice,
		catalog = catalog, view = view, clock = 0, deferred = {}, elapsed = 0, played = 0,
		pieces = {}, speed = 1, low = false, reduced = false, serial = false, films = {},
	}, Controller)
end

-- Take down whatever is on screen, including the shared collab finale.
function Controller:stop()
	if self.stopCue then self.stopCue() self.stopCue = nil end
	if self.current and self.current.cutin then self.current.cutin:destroy()
	elseif self.show then self.show:Destroy() end
	self.show, self.current = nil, nil
	self.pool:hide()
end

-- Respect an in-game toggle even when a long scene is already running.
-- Preserve its normalized time so the impact cue cannot repeat or skip.
function Controller:setReduced(value)
	self.reduced = value
	local scene = self.current
	if value and scene and not scene.cutin and not scene.simple then
		local job = scene.job
		if job.framed then
			self.show:Destroy()
			self.show, job.framed, scene.p = nil, nil, self.pool
		end
		self.elapsed *= 0.72 / job.duration
		job.duration = 0.72
		scene.simple = true
	end
end

function Controller:reset(keepVoice)
	self.carry = nil
	self:stop()
	self.voice:stop(keepVoice)
	if not self.sandbox and self.audio and self.audio.cancelCues then self.audio.cancelCues() end
	self.queue:clear()
	self.pool:destroy()
	self.elapsed, self.clock = 0, 0
	table.clear(self.deferred)
	self.pieces = {}
end

function Controller:newMatch()
	self:reset()
	self.voice:newMatch()
	table.clear(self.films)
end

-- A shop can end the instant the last buyer takes a third ingredient.
-- Keep that scene (or the last scoring blow), never stale single-card work.
function Controller:nextRound()
	local job = self.current and self.current.job
	local function keep(j)
		return j and (j.mode == "unlock" or j.finish ~= nil) and not j.preview
	end
	local pending = self.queue.pending
	for i = #pending, 1, -1 do
		if not keep(pending[i]) then table.remove(pending, i) end
	end
	if not keep(job) and not (self.carry and self.carry.Parent) and #pending == 0 then
		self:reset()
		return
	end
	if not keep(job) then self:stop() end
	table.clear(self.deferred)
	table.clear(self.queue.played)
	self.pieces = {}
end

function Controller:push(job, round, preview)
	-- The eighth gate is a single reveal, even if the opening also wins.
	if job.id == "C053" and job.mode ~= "unlock" then return false end
	local spec = Registry[job.id]
	if job.mode == "unlock" and self.catalog.comboById[job.id] then
		job.reveal = true
		-- The local player's first view of an earned win condition must
		-- survive a burst of simultaneous shop and draft completions.
		job.ownReveal = not preview and self.catalog.comboById[job.id].winCondition ~= nil
			and self.view().me == job.actor
		spec = { grade = 4, hit = Reveal.impact / Reveal.duration }
	elseif job.profile then
		spec = { grade = if job.profile.recipe == job.id then 3 else 2, hit = Profiles.impact/Profiles.duration }
	end
	if not spec then return false end
	job.enqueued = self.clock
	job.preview = preview == true
	job.skill = job.skill or Cues.skill(job.id, job.mode)
	return self.queue:push(job, spec, round or 0, preview)
end

function Controller:consume(batch, previous, state, tiles, recent, finish)
	local jobs, rest = Events.collect(batch, previous, state, tiles, Registry, self.catalog.comboById)
	jobs, rest = Casts.collect(jobs, rest, previous, state, Profiles, Cues, self.catalog)
	-- One score, one scene. Preserve the winning move's measured targets,
	-- but never play the individual components before/after a lethal hit.
	if finish then
		local winner = Casts.finish(jobs, finish, Profiles, Cues, self.catalog)
		if winner then
			self:push(winner, state.round)
			return {}
		end
		for _, job in ipairs(jobs) do
			if job.actor == finish.seat and job.id == finish.source and job.mode == "attack" then
				job.finish = finish
				if self:push(job, state.round) then return {} end
			end
		end
		return { finish }
	end
	local completions = {}
	for _, ev in ipairs(batch) do
		if ev.kind == "collab_unlock" and ev.seat then
			completions[ev.seat] = self.catalog.comboById[ev.source]
		end
	end
	for _, job in ipairs(jobs) do
		local recipe = completions[job.actor]
		if job.mode == "acquire" and recipe and table.find(recipe.requiredIds, job.id) then continue end
		if self:push(job, state.round) and job.actor == state.seat then
			recent[job.id] = os.clock() + 2.2
		end
	end
	return rest
end

function Controller:holdResult()
	self.queue:clear()
	table.clear(self.deferred)
	if self.current and (self.current.job.take or (self.current.cutin and self.current.cutin.motion)) then return end
	self:stop()
end

function Controller:busy()
	return self.current ~= nil or #self.queue.pending > 0
end

-- Legacy cut-ins and plates from the same snapshot play after the
-- dedicated scene, without guessing how long TweenService needs to finish.
function Controller:after(fn)
	if self:busy() then table.insert(self.deferred, fn) else fn() end
end

function Controller:recipe(id, actor)
	if not self.catalog.comboById[id] or not actor then return false end
	return self:push({ id = id, mode = "unlock", actor = actor, targets = {}, origins = {} }, 0, true)
end

local function sound(self, name)
	if name and self.audio and not self.silent then self.audio.play(name, nil, 0.28) end
end

-- Sounds are keyed by recipe, not by every victim or every tile.
function Controller:collab(id, mode, live, secondary, compact)
	if self.silent then return end
	local recipe = self.catalog.comboById[id]
	if not recipe then return end
	local voiced = live and not self.sandbox and self.voice:play(id, mode)
	if self.audio and not secondary then
		local gain = if voiced then 0.35 elseif mode == "unlock" then 0.8 else 1
		local hit
		if self.vfx and self.vfx.timing and not (self.reduced or compact) then
			local _, strike = self.vfx.timing(id, mode == "unlock", mode)
			hit = strike / self.speed
		end
		self.audio.play(Voice.effect(id, recipe.tier), nil, gain, self.reduced or compact, hit)
	end
end

-- The shared title band and the live seat animation use one impact time.
local function frame(self, j, scene)
	local view, vfx = self.view(), self.vfx
	local recipe = self.catalog.comboById[j.id]
	local actor = view.players[j.actor]
	local unlock = j.acquire
	local host, stage, top, middle = vfx.finale(self.pool.layer, view.w, view.h, {
		kind = if j.finish then "prism_win" elseif unlock then "collab_unlock" else "combo",
		match = j.finish and j.finish.match,
		points = j.finish and j.finish.points,
		name = recipe.name,
		skill = j.skill, mode = j.mode, soldiers = j.soldiers, power = j.power, dodge = j.dodge,
		technique = if j.domain then "영역 전개 · 무량공처"
			elseif j.id == "C053" and j.mode == "attack" then "밤가이 · 일격"
			elseif j.dodge then "밤가이 · 회피"
			elseif j.skill then self.catalog.byId[j.skill].name else nil,
		text = if j.finish then j.finish.text elseif unlock then recipe.summary else Cues.result(j) or scene:caption(),
	}, recipe, if actor then actor.name else "연습실", self.reduced, self.catalog, self.sandbox, view)
	if not host then return end
	self.show = host
	j.framed = { top = top, middle = middle, w = stage.Size.X.Offset, h = stage.Size.Y.Offset }
	local duration, impact = vfx.timing(j.id, unlock, if j.finish then "finish" else j.mode)
	j.duration = if self.reduced then vfx.finaleStill else duration
	j.impact = impact
	if not self.reduced then scene.p = Pool.new(stage, self.pool.kit, self.pool.art) end
end

-- What each player gained or lost, in the letters used by all other effects.
local function announce(self, scene)
	local view, vfx = self.view(), self.vfx
	for _, target in ipairs(scene.job.targets) do
		local label, rect = scene:label(target), view.seats[target.seat]
		if label and rect then
			vfx.playerBurst(self.pool.layer, view.w, rect, label, scene.color, self.reduced)
		end
	end
end

-- Normalized time of the scene. In a finale it waits for the burst.
local function progress(self, job)
	if job.framed and not self.current.simple then
		local burst = self.vfx.finaleBurst
		-- Keep the animation's hit frame on the spoken word, even for a long line.
		local now = math.max(burst, self.elapsed)
		local split = job.spec.hit
		if now <= job.impact then return (now - burst) / (job.impact - burst) * split end
		return math.min(1, split + (now - job.impact) / (job.duration - job.impact) * (1 - split))
	end
	return math.min(1, self.elapsed / job.duration)
end

-- Only player-facing shots spend a use. Limit the long scene even when
-- sound is muted or an unapproved recording cannot be fetched.
local function canShow(self, j, profile)
	if not profile then return false end
	if j.preview or self.sandbox then return true end
	local clip = self.voice.clips[profile.recipe]
	return (self.films[profile.key] or 0) < 2 and (not clip or (self.voice.uses[clip] or 0) < 2)
end

local function startFilm(self, j, shot)
	local live = not j.preview and not self.sandbox
	if live then
		local key = shot.profile.key
		self.films[key] = (self.films[key] or 0) + 1
	end
	local voice = if live and not self.silent then self.voice else nil
	shot:start(voice, if not self.silent then self.audio else nil, false)
	j.take = shot.take
end

function Controller:beginReveal(j)
	local view = self.view()
	local actor = view.players and view.players[j.actor]
	local name = if j.preview then "미리보기" elseif actor then actor.name or (j.actor .. "번") else ""
	local def = self.catalog.comboById[j.id]
	local shot = Reveal.new(self.pool.layer, self.pool.kit, self.pool.art, self.catalog, def, name)
	-- A purchase can complete several recipes in one update. Every family
	-- keeps a readable card, but old items do not build a long film queue.
	if self.reduced or (j.id ~= "C053" and not j.ownReveal and not self.serial and self.clock - j.enqueued > 2.5) then
		shot:shorten(self.reduced)
	elseif j.id == "C053" or canShow(self, j, shot.profile) then
		local caption = if j.preview then nil else {
			byline = self.catalog.comboTierNames[def.tier] .. (if #def.requiredIds == 1 then " 각성" else " 완성")
				.. (if def.character and not def.name:find(def.character, 1, true) then "  ·  " .. def.character else "")
				.. (if name ~= "" then "   /   " .. name else ""),
			title = def.name,
			condition = def.winCondition ~= nil,
			detail = def.winCondition or def.summary or def.name,
		}
		shot = Motion.wrap(shot, caption, self.low)
	end
	self.current = Scene.new(self.pool, j, false)
	self.current.cutin = shot
	self.show, j.duration = shot.root, shot.duration
	self.elapsed, self.played, self.hit = 0, self.played + 1, false
	if shot.motion then
		startFilm(self, j, shot)
	elseif self.audio and not self.silent then
		self.stopCue = shot:sound(self.audio, self.speed, self.reduced)
	end
end

-- Use these films on completion and on the winning play. Passive effects,
-- failed marks and ordinary casts still get the short action card.
local scoreFilms = { C038 = true, C056 = true, C057 = true, C058 = true, C059 = true, C060 = true }

function Controller:beginCast(j)
	local view = self.view()
	local labels = Casts.describe(j, view, self.catalog, Profiles, Cues)
	local shot = Cutin.new(self.pool.layer, self.pool.kit, self.pool.art, j.profile, labels)
	-- A recruitment or a fully blocked wave must not spend the monarch's
	-- next command. A sweep has one public job even with several targets.
	local audible = not j.miss and not j.attempt
	if j.mode == "attack" or j.mode == "verdict" then
		-- One defended seat can flag an attempt even when another took tiles.
		audible = false
		for _, target in ipairs(j.targets) do
			if (target.amount or 0) > 0 then audible = true break end
		end
	end
	local illustrated = Motion.available(j.profile.key)
	local scoring = j.finish ~= nil and scoreFilms[j.id] == true
	local special = scoring or j.id == "A165" or j.id == "A164" or (j.id == "C051" and j.mode == "reverse")
		or (j.id == "C052" and j.mode == "attack")
		or (j.id == "C055" and j.summary and not j.miss)
	local major = special and (scoring or self.serial or self.clock - j.enqueued < 2.25) and canShow(self, j, j.profile)
	if illustrated and major and (audible or scoring) and not self.reduced then
		shot = Motion.wrap(shot, if j.preview then nil else labels, self.low)
	end
	self.current = Scene.new(self.pool,j,false)
	self.current.cutin = shot
	self.show, j.duration = shot.root, shot.duration or Profiles.duration
	self.elapsed, self.played, self.hit = 0, self.played + 1, false
	if shot.motion then
		startFilm(self, j, shot)
		return
	end
	if self.silent then return end
	if audible and not self.sandbox and not j.preview and (not illustrated or major) then
		local _, take = self.voice:cast(j.profile.recipe)
		j.take, shot.take = take, take
	end
	if self.audio and not j.take then
		self.stopCue = self.audio.cutin(j.profile.sound, .62, self.speed)
	end
end

-- A one-second timeout can finish while a lock is still on the board.
-- The illustrated result owns its own film. Otherwise promote the active card.
function Controller:scoreCast(ev)
	if ev.source ~= "C038" then return false end
	if not self.reduced and Motion.available("zilean") and canShow(self, {}, Profiles.byId.C038) then return false end
	local scene = self.current
	local function clock(j)
		return j and j.profile and j.id == ev.source and j.actor == ev.seat
	end
	if scene and clock(scene.job) and self.show and self.show.Parent then
		scene.job.finish = ev
		scene.cutin.data.score = Casts.score(ev, self.catalog)
		table.clear(self.deferred)
		self.queue:clear()
		return true
	end
	for _, job in ipairs(self.queue.pending) do
		if clock(job) then
			job.finish = ev
			self:stop()
			table.clear(self.deferred)
			self.queue:clear()
			self:push(job, 0)
			return true
		end
	end
	return false
end

local function start(self, j)
	if j.reveal then self:beginReveal(j) return end
	if j.profile then self:beginCast(j) return end
	-- A repeat keeps its result readable and audible. Only a late backlog is rushed.
	j.late = not self.serial and not j.spec.frame and self.clock - j.enqueued > 2.25
	if j.spec.frame then j.short = false end
	local simple = j.late or j.short or self.reduced
	j.duration = if j.late then 0.32 elseif self.reduced then 0.72
		elseif j.short then math.min(0.8, j.spec.duration)
		elseif j.acquire then math.max(1.65, j.spec.duration) else j.spec.duration
	self.current = Scene.new(self.pool, j, simple)
	self.elapsed, self.played, self.hit = 0, self.played + 1, false
	-- Repeats and late backlogs stay compact name plates.
	if j.spec.frame and self.vfx and not j.short and j.duration > 0.32 then
		frame(self, j, self.current)
		-- A completed recipe hurts nobody, so the finale has no second beat.
		self.hit = j.acquire and j.framed ~= nil
	end
	j.collab = self.catalog.comboById[j.id] ~= nil
	if j.collab then
		local live = not j.preview
		if j.mode == "attack" and not j.finish then
			live = false
			for _, target in ipairs(j.targets) do
				if (target.amount or 0) > 0 then live = not j.preview break end
			end
		end
		self:collab(j.id, if j.finish then "finish" else j.mode, live, false, simple)
	elseif not simple and not j.acquire then
		sound(self, j.spec.intro)
	end
end

-- Unframed cards share the same recording table. Multi-target consequences
-- and acquisition events never repeat the spoken line.
function Controller:headline(batch, players, shown, round)
	return Cues.headline(batch, self.catalog, players, shown, round)
end

function Controller:legacy(ev, headline, live)
	if headline then
		ev.skill, ev.technique = Cues.legacy(ev, self.catalog)
	end
	if not headline or not live or self.sandbox or self.silent then return end
	-- Secondary procs are listed on the same card without queued dialogue.
	-- Time refunds and a subsequent timeout score are consequences of one cast.
	local speak = not (ev.source == "C038" and ev.kind ~= "combo")
		and not (ev.source == "C055" and ev.locked == 0 and ev.cuts == 0)
	local mode = if ev.kind == "collab_unlock" then "unlock" elseif ev.kind == "prism_win" then "finish" else "action"
	self:collab(ev.source, mode, speak, false)
end

function Controller:step(dt)
	if not self:busy() then return end
	local realTime = dt
	dt *= self.speed
	self.clock += dt
	if not self.current then
		if self.occupied and self.occupied() then return end
		start(self, self.queue:pop())
	end
	local scene = self.current
	local job = scene.job
	if scene.cutin and scene.cutin.motion then
		self.elapsed = scene.cutin:advance(realTime, self.speed)
	elseif job.take then
		local position, strike = job.take:step(realTime, Profiles.duration, Profiles.impact)
		self.elapsed = position
		if self.audio and not self.silent and not self.stopCue then
			if strike then
				self.stopCue = self.audio.cutin(job.profile.sound, 0.26, 1, nil, true)
			elseif job.take.closed and not job.take.started and not job.take.cancelled then
				self.stopCue = self.audio.cutin(job.profile.sound, 0.54, 1)
			end
		end
	else
		self.elapsed += dt
	end
	if scene.cutin and self.elapsed < job.duration then
		local view = self.view()
		view.catalog, view.layer, view.pieces = self.catalog, self.pool.layer, view.pieces or self.pieces
		if job.reveal then scene.t = self.elapsed/job.duration
		else scene:track(view,self.elapsed/job.duration,self.low) end
		if scene.cutin:draw(view, self.elapsed, self.low, self.reduced, scene) then return end
	end
	local t = if scene.cutin then 1 else progress(self, job)
	-- Another finale may have taken the screen.
	if job.framed and not self.show.Parent then t, self.hit = 1, true end
	if job.framed and t < 1 and not job.announced and t >= job.spec.hit then
		job.announced = true
		announce(self, scene)
	end
	if not scene.cutin and not self.hit and t >= job.spec.hit then
		self.hit = true
		local hit = if job.id == "A160" and job.mode == "attack" then "attack" else job.spec.impact
		if not job.late and not job.collab and not job.acquire then sound(self, hit) end
	end
	if t >= 1 then
		self:stop()
		if not self:busy() and #self.deferred > 0 then
			local jobs = self.deferred
			self.deferred = {}
			for _, fn in ipairs(jobs) do fn() end
		end
		return
	end
	local view = self.view()
	view.catalog, view.layer = self.catalog, self.pool.layer
	view.pieces = view.pieces or self.pieces
	view.chips = view.chips or {}
	if job.framed and self.elapsed < self.vfx.finaleBurst and not scene.simple then return end
	local pool = scene.p
	pool:begin()
	scene:track(view, t, self.low or not pool.ready)
	scene:draw()
	pool:finish()
end

return Controller
