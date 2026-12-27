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

function Voice.new(ids, play)
	local clips = {}
	for key, value in pairs(ids) do
		local id = assetId(value)
		if id then
			clips[key] = "rbxassetid://" .. id
		end
	end
	return setmetatable({ clips = clips, enabled = true, playClip = play, last = -math.huge }, Voice)
end

function Voice:stop()
	if self.current then
		local sound = self.current
		self.current = nil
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
	if not self.enabled or not id or mode == "acquire" or mode == "unlock" then
		return false
	end
	local suffix = "_" .. (mode or "effect")
	local clips = self.clips
	local clip = clips[id .. suffix] or clips[id] or (skill and (clips[skill .. suffix] or clips[skill]))
	if not clip then
		return false
	end
	local elapsed = now - self.last
	if elapsed < 0.55 or (clip == self.lastClip and elapsed < 1.6) then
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
		sound:Destroy()
	end
	sound.Ended:Connect(clear)
	task.delay(1.25, function()
		if self.current == sound and not sound.IsLoaded then
			clear()
		end
	end)
	task.delay(6, clear)
	sound:Play()
	return true
end

return Voice
