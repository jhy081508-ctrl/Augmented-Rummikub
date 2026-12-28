-- An anime recipe uses one recording for all of its techniques. Only a real
-- activation can speak. No sound IDs are taken from server events.
local Voice = {}
Voice.__index = Voice

local signature = {
	C038 = { "C038", "chronos" }, -- 시간의 특이점 · 개인 녹음 슬롯
	C051 = { "A164", "void" },    -- 고죠 · 무량공처
	C052 = { "A160", "arise" },   -- 성진우 · 일어나라
	C053 = { "A171", "instinct" }, -- 무의식의 극의
	C055 = { "A165", "cleave" },  -- 스쿠나 · 마다마다
	C056 = { "A166_verdict", "page" },
	C057 = { "A168", "blaze" },
	C058 = { "A169", "rebound" },
	C059 = { "A170", "strike" },
	C060 = { "A172", "clones" },
}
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
	local clips = {}
	for id, profile in pairs(signature) do
		local key = assetId(ids[profile[1]])
		if key then clips[id] = "rbxassetid://" .. key end
	end
	return setmetatable({ clips = clips, uses = {}, enabled = true, pending = {}, playClip = play, audio = audio }, Voice)
end

local function duck(self, active)
	if self.audio and self.audio.setVoiceActive then self.audio.setVoiceActive(active) end
end

function Voice:stop(keep)
	table.clear(self.pending)
	-- A 0.2s timeout may score while the original line is still playing.
	if keep and self.activeClip and self.activeClip == self.clips[keep] then return end
	self.activeClip = nil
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
local function begin(self, clip)
	self.activeClip = clip
	local sound
	local function clear()
		if self.current ~= sound then return end
		self.current, self.activeClip = nil, nil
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
		return
	end
	sound = Instance.new("Sound")
	self.current = sound
	sound.Name = "CollabVoice"
	sound.SoundId = clip
	sound.Volume = 0.8
	sound.Looped = false
	sound.Parent = game:GetService("SoundService")
	local started = false
	local function ready()
		if started or self.current ~= sound then return end
		started = true
		duck(self, true)
		task.delay(math.clamp(sound.TimeLength + 0.3, 1.5, 8), clear)
	end
	sound.Loaded:Connect(ready)
	sound.Ended:Connect(clear)
	task.delay(1.5, function()
		if self.current == sound and not sound.IsLoaded then clear() end
	end)
	if sound.IsLoaded then ready() end
	sound:Play()
end

function Voice:play(id, mode)
	local clip = self.clips[id]
	if not self.enabled or not clip or mode == "acquire" or mode == "unlock" or mode == "collab_unlock" then
		return false
	end
	-- Count by the actual recording across all seats and rounds in this match.
	-- A charge, dodge or the red/blue follow-through never repeats the line.
	if mode == "charge" or mode == "miss" or mode == "echo" then return false end
	if id == "C051" and mode ~= "reverse" then return false end
	if self.activeClip == clip then return false end
	if (self.uses[clip] or 0) >= 2 or table.find(self.pending, clip) then return false end
	self.uses[clip] = (self.uses[clip] or 0) + 1
	if self.current then
		table.insert(self.pending, clip)
	else
		begin(self, clip)
	end
	return true
end

return Voice
