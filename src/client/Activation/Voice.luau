-- An anime recipe uses one recording for all of its techniques. Only a real
-- activation can speak. No sound IDs are taken from server events.
local Voice = {}
Voice.__index = Voice

local signature = {
	C038 = { "C038", "chronos" }, -- 시간의 특이점 · 개인 녹음 슬롯
	C051 = { "A164", "void" },    -- 고죠 · 무량공처
	C052 = { "A160", "arise" },   -- 성진우 · 일어나라
	C053 = { "NightGate", "instinct" }, -- 밤가이
	C055 = { "A165", "cleave" },  -- 스쿠나 · 마다마다
	C056 = { "A166_verdict", "page" },
	C057 = { "A168", "blaze" },
	C058 = { "A169", "rebound" },
	C059 = { "A170", "strike" },
	C060 = { "A172", "clones" },
}
-- Playback trim per supplied recording. Do not modify the uploaded originals.
-- Speech RMS target -18 dBFS with peak and gain ceilings. The public bank is empty.
local levels = { C038 = 1.063, C051 = 1.139, C052 = 1.043, C053 = .967, C055 = .862,
	C056 = .970, C058 = .530, C059 = 1.450, C060 = .998 }
local grades = { "goldSeal", "prismSeal", "transcendentSeal" }

-- Recipe tiers are 1..3. Public event tiers are 2..4 and must not be used here.
function Voice.effect(id, recipeTier)
	local profile = signature[id]
	return if profile then profile[2] else grades[recipeTier] or grades[1]
end

local function assetId(value)
	if type(value) == "number" then
		if value <= 0 or value % 1 ~= 0 or value > 9007199254740991 then
			return nil
		end
		return string.format("%.0f", value)
	end
	if type(value) ~= "string" then
		return nil
	end
	local digits = string.match(value, "^rbxassetid://([1-9]%d*)$") or string.match(value, "^([1-9]%d*)$")
	if digits and #digits <= 20 then
		return digits
	end
	return nil
end

function Voice.new(ids, play, audio)
	local clips, gains = {}, {}
	for id, profile in pairs(signature) do
		local key = assetId(ids[profile[1]])
		if key then
			clips[id] = "rbxassetid://" .. key
			gains[clips[id]] = levels[id] or .8
		end
	end
	return setmetatable({ clips = clips, gains = gains, uses = {}, enabled = true, pending = {}, playClip = play, audio = audio }, Voice)
end

local function duck(self, active)
	if self.audio and self.audio.setVoiceActive then self.audio.setVoiceActive(active) end
end

-- Timing in seconds from the start of the supplied voice takes. TimePosition
-- owns the reveal while a take is live. Only the short lead and exit use dt.
local stresses = {
	C038 = 2.65, C051 = 4.04, C052 = 2.54, C053 = 2.865, C055 = 2.53,
	C056 = 3.48, C057 = 2.55, C058 = 3.97, C059 = 3.64, C060 = 1.58,
}
Voice.lead = 0.26
local Take = {}
Take.__index = Take

local function newTake(id)
	return setmetatable({ id = id, age = 0, pose = 0, position = 0, hush = 1 }, Take)
end

local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Map a take onto either the short technique or the long gallery reveal.
-- Hold on the actor. Keep the fast stroke and the final shutter at natural
-- speed, even if an asset loads late or a slow phone skips a video frame.
function Take:step(dt, span, hit)
	self.age += dt
	local position = self.position
	local pose, accent
	if self.closed then
		self.hush = 0
		if not self.started then
			-- No permission, no load, or the voice switch was turned off.
			pose = self.pose + dt
		elseif self.cancelled then
			pose = math.max(self.pose, span - 0.32) + dt
		else
			-- TimePosition can reset to zero on Ended. Use the last pose.
			pose = math.max(self.pose, span - 0.37) + dt
		end
	elseif self.started then
		local length = self.sound.TimeLength
		local playhead = self.sound.TimePosition
		position = math.max(position, if type(playhead) == "number" then playhead else position + dt)
		self.position = position
		local endAt = if length and length > 0 then length else (stresses[self.id] or 2) + 0.68
		local strike = math.clamp(stresses[self.id] or endAt * 0.7, 0.12, math.max(0.12, endAt - 0.16))
		local hold = hit * 0.64
		local wind = math.max(0, strike - 0.32)
		local arrive = math.min(wind, 0.39)
		-- Keep light out of the face during speech. Release only into the strike.
		self.hush = 1 - smooth((position - wind) / (strike - wind))
		if position < arrive then
			pose = hit * 0.27 + (hold - hit * 0.27) * smooth(position / arrive)
		elseif position < wind then
			pose = hold + hit * 0.056 * smooth((position - arrive) / (wind - arrive))
		elseif position < strike then
			pose = hit * (0.696 + 0.304 * smooth((position - wind) / (strike - wind)))
		else
			if not self.struck then self.struck, accent = true, true end
			local tail = math.max(0.01, endAt - strike)
			local release = math.min(tail, if span > 2 then 0.76 else 0.32)
			local rest = span - hit - 0.37
			pose = hit + rest * (0.8 * math.clamp((position - strike) / release, 0, 1)
				+ 0.2 * smooth((position - strike) / tail))
			if accent then pose = hit end
		end
	else
		pose = hit * 0.27 * smooth(self.age / Voice.lead)
	end
	self.pose = math.min(span, math.max(self.pose, pose))
	return self.pose, accent
end

local function finishTake(self, cancelled)
	local take = self.take
	if take then
		take.closed, take.cancelled, take.sound = true, cancelled, nil
		self.take = nil
	end
end

function Voice:stop(keep)
	table.clear(self.pending)
	-- A 0.2s timeout may score while the original line is still playing.
	if keep and self.activeClip and self.activeClip == self.clips[keep] then return end
	finishTake(self, true)
	self.activeClip, self.previewSound = nil, nil
	local sound = self.current
	if sound then
		self.current = nil
		sound:Destroy()
		duck(self, false)
	end
end

function Voice:newMatch()
	self:stop()
	table.clear(self.uses)
end

function Voice:setEnabled(value)
	self.enabled = value == true
	if not self.enabled then self:stop() end
end

-- Never layer two lines. An inaccessible asset releases the channel and
-- music mix quickly. The next queued line does not block any UI or action.
local function begin(self, clip, take)
	self.activeClip, self.take = clip, take
	local sound
	local function clear()
		if self.current ~= sound then return end
		finishTake(self, false)
		self.current, self.activeClip, self.previewSound = nil, nil, nil
		sound:Destroy()
		local nextClip = table.remove(self.pending, 1)
		if nextClip then
			begin(self, nextClip)
		else
			duck(self, false)
		end
	end
	if self.playClip then
		sound = self.playClip(clip, clear)
		self.current = sound
		if take then take.sound, take.started = sound, true end
		return
	end
	sound = Instance.new("Sound")
	self.current = sound
	sound.Name = "CollabVoice"
	sound.SoundId = clip
	sound.Volume = self.gains[clip] or .8
	sound.Looped = false
	sound.Parent = game:GetService("SoundService")
	local armed, started = false, false
	duck(self, true)
	local function ready()
		if not armed or started or self.current ~= sound then return end
		started = true
		if take then take.sound, take.started = sound, true end
		task.delay(math.clamp(if sound.TimeLength > 0 then sound.TimeLength + 0.42 else 7.8, 1.5, 8), clear)
	end
	sound.Loaded:Connect(ready)
	sound.Ended:Connect(clear)
	task.delay(1.5, function()
		if self.current == sound and not sound.IsLoaded then clear() end
	end)
	local function play()
		if self.current ~= sound then return end
		armed = true
		sound:Play()
		if sound.IsLoaded then ready() end
	end
	if take then task.delay(Voice.lead, play) else play() end
end

-- A manual Studio audition uses the same channel and mute switch. It must
-- neither spend one of the two match plays nor cut off a real announcement.
function Voice:audition(id)
	if not self.enabled or self.current or not self.clips[id] then return nil end
	local take = newTake(id)
	begin(self, self.clips[id], take)
	local preview = self.current
	self.previewSound = preview
	return function()
		if preview and self.current == preview then self:stop() end
	end, take
end

function Voice:play(id, mode, take)
	local clip = self.clips[id]
	if not self.enabled or not clip or mode == "acquire" or mode == "unlock" or mode == "collab_unlock" then
		return false
	end
	-- Count by the actual recording across all seats and rounds in this match.
	-- A charge, dodge or the red/blue follow-through never repeats the line.
	if mode == "charge" or mode == "miss" or mode == "echo" then return false end
	if id == "C051" and mode ~= "reverse" and mode ~= "cast" then return false end
	if self.previewSound then self:stop() end
	if self.activeClip == clip then return false end
	if (self.uses[clip] or 0) >= 2 or table.find(self.pending, clip) then return false end
	self.uses[clip] = (self.uses[clip] or 0) + 1
	if self.current then
		table.insert(self.pending, clip)
	else
		begin(self, clip, take)
	end
	return true, take
end

-- A new short cast never queues dialogue behind a long previous recording.
-- Let that line finish. Later shots still receive their own quiet SFX.
function Voice:cast(recipe)
	if (self.current and not self.previewSound) or not recipe then return false end
	return self:play(recipe, "cast", newTake(recipe))
end

return Voice
