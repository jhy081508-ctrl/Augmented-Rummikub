-- Local playback only. Empty slots do not touch SoundService or request data.
-- One channel per client. A late or inaccessible recording must not talk over
-- the next scene. Only locally configured asset IDs can be played.
local Voice = {}
Voice.__index = Voice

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
	local clips = {}
	for key, value in pairs(ids) do
		local id = assetId(value)
		if id then
			clips[key] = "rbxassetid://" .. id
		end
	end
	return setmetatable({ clips = clips, audio = audio, enabled = true, playClip = play, last = -math.huge }, Voice)
end

local accents = {
	A160 = { 2.08, "reroll", 0.27 },
	C052_unlock = { 1.52, "joker", 0.24 },
	C051_unlock = { 1.48, "convert", 0.22 },
	A166_verdict = { 3.22, "tilePlace", 0.32 },
	A165 = { 2.83, "attack", 0.19 },
	A162 = { 2.14, "block", 0.18 },
}

local function release(self)
	if self.audio and self.audio.setVoiceActive then
		self.audio.setVoiceActive(false)
	end
end

function Voice:stop()
	if self.current then
		local sound = self.current
		self.current = nil
		release(self)
		sound:Destroy()
	end
	self.last, self.lastClip = -math.huge, nil
end

function Voice:setEnabled(value)
	self.enabled = value == true
	if not self.enabled then
		self:stop()
	end
end

function Voice:play(id, mode, skill, now)
	if not self.enabled or not id or mode == "acquire" then
		return false
	end
	local suffix = "_" .. (mode or "effect")
	local clips = self.clips
	local key = id .. suffix
	if not clips[key] and mode ~= "unlock" then
		if clips[id] then
			key = id
		elseif skill and clips[skill .. suffix] then
			key = skill .. suffix
		elseif skill then
			key = skill
		end
	end
	local clip = clips[key]
	if not clip then
		return false
	end
	local elapsed = now - self.last
	if
		elapsed < 0.55
		or (clip == self.lastClip and elapsed < 4)
		or (self.current and not self.playClip and elapsed < 2.5 and mode ~= "unlock" and not skill)
	then
		return false
	end
	self:stop()
	self.last, self.lastClip = now, clip
	if self.playClip then
		self.current = self.playClip(clip)
		return true
	end
	local sound = Instance.new("Sound")
	self.current = sound
	sound.Name = "SkillVoice"
	sound.SoundId = clip
	sound.Volume = 0.8
	sound.Looped = false
	sound.Parent = game:GetService("SoundService")
	local function clear()
		if self.current ~= sound then
			return
		end
		self.current = nil
		release(self)
		sound:Destroy()
	end
	local started = false
	local function begin()
		if started or self.current ~= sound then
			return
		end
		started = true
		if self.audio and self.audio.setVoiceActive then
			self.audio.setVoiceActive(true)
		end
		local cue = accents[key]
		if cue and self.audio then
			task.delay(cue[1], function()
				if self.current == sound and sound.IsPlaying then
					self.audio.play(cue[2], nil, cue[3])
				end
			end)
		end
		task.delay(6, clear)
	end
	sound.Loaded:Connect(begin)
	sound.Ended:Connect(clear)
	task.delay(1.25, function()
		if self.current == sound and not sound.IsLoaded then
			clear()
		end
	end)
	if sound.IsLoaded then
		begin()
	end
	sound:Play()
	return true
end

return Voice
