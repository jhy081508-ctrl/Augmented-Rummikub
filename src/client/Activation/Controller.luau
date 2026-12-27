-- The client owns one of these and drives it from its existing Heartbeat.
-- The Studio sandbox owns a second, isolated instance using synthetic jobs.
local folder = script.Parent
local Registry = require(folder:WaitForChild("Registry"))
local Events = require(folder:WaitForChild("Events"))
local Queue = require(folder:WaitForChild("Queue"))
local Pool = require(folder:WaitForChild("Pool"))
local Scene = require(folder:WaitForChild("Scene"))
local Controller = {}
Controller.__index = Controller

function Controller.new(layer, kit, art, audio, catalog, view)
	return setmetatable({
		pool = Pool.new(layer, kit, art), queue = Queue.new(), audio = audio,
		catalog = catalog, view = view, clock = 0, deferred = {}, elapsed = 0, played = 0,
		pieces = {}, speed = 1, low = false, reduced = false, serial = false,
	}, Controller)
end

-- Respect an in-game toggle even when a long scene is already running.
-- Preserve its normalized time so the impact cue cannot repeat or skip.
function Controller:setReduced(value)
	self.reduced = value
	local scene = self.current
	if value and scene and not scene.simple then
		local job = scene.job
		self.elapsed *= 0.72 / job.duration
		job.duration = 0.72
		scene.simple = true
	end
end

function Controller:reset()
	self.queue:clear()
	self.pool:destroy()
	self.current, self.elapsed, self.clock = nil, 0, 0
	table.clear(self.deferred)
	self.pieces = {}
end

function Controller:push(job, round, preview)
	local spec = Registry[job.id]
	if not spec then return false end
	job.enqueued = self.clock
	return self.queue:push(job, spec, round or 0, preview)
end

function Controller:consume(batch, previous, state, tiles, recent)
	local jobs, rest = Events.collect(batch, previous, state, tiles, Registry)
	for _, job in ipairs(jobs) do
		if self:push(job, state.round) and job.actor == state.seat then
			recent[job.id] = os.clock() + 2.2
		end
	end
	return rest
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
	if not Registry[id] then return false end
	return self:push({ id = id, mode = "unlock", actor = actor, targets = {}, origins = {} }, 0, true)
end

local function sound(self, name)
	if name and self.audio and not self.silent then self.audio.play(name) end
end

local function start(self, j)
	-- A repeat keeps its result readable and audible. Only a late backlog is rushed.
	j.late = not self.serial and self.clock - j.enqueued > 2.25
	local simple = j.late or j.short or self.reduced
	j.duration = if j.late then 0.32 elseif self.reduced then 0.72
		elseif j.short then math.min(0.8, j.spec.duration)
		elseif j.acquire then math.max(1.65, j.spec.duration) else j.spec.duration
	self.current = Scene.new(self.pool, j, simple)
	self.elapsed, self.played, self.hit = 0, self.played + 1, false
	if not simple then sound(self, j.spec.intro) end
end

function Controller:step(dt)
	if not self:busy() then return end
	dt *= self.speed
	self.clock += dt
	if not self.current then
		if self.occupied and self.occupied() then return end
		start(self, self.queue:pop())
	end
	local scene = self.current
	local job = scene.job
	self.elapsed += dt
	local t = math.min(1, self.elapsed / job.duration)
	if not self.hit and t >= job.spec.hit then
		self.hit = true
		local hit = if job.acquire then "combo" elseif job.id == "A160" and job.mode == "attack" then "attack" else job.spec.impact
		if not job.late then sound(self, hit) end
	end
	if t >= 1 then
		self.pool:hide()
		self.current = nil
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
	self.pool:begin()
	scene:track(view, t, self.low or not self.pool.ready)
	scene:draw()
	self.pool:finish()
end

-- A quiet charge indicator lives under the redrawn UI, never in the pool.
-- Its lifetime is the authoritative note, including a late spectator's view.
function Controller:badges(page, players, seats)
	for i, player in ipairs(players) do
		local r = seats[i]
		if r and player.notes and player.notes.C053 then
			local kit, art = self.pool.kit, self.pool.art
			local x, y = r.x + 4, r.y + 1
			local icon = art.activation(page)
			if icon then
				icon.ImageRectOffset = Vector2.new(2, 386)
				icon.ImageRectSize = Vector2.new(124, 124)
				icon.Size = UDim2.fromOffset(20, 25)
				icon.Position = UDim2.fromOffset(x - 6, y)
				icon.ZIndex = 10
			end
			for j = 0, 2 do
				local pip = kit.box(page, x + 14 + j * 8, y, 6, 4, Registry.C053.color, 2)
				pip.Name = "C053Charged"
				pip.ZIndex = 10
			end
		end
	end
end

return Controller
