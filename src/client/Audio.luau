-- RUMMY CHAOS v3.0 client audio manager (BGM + SFX).
-- All SoundIds are verified public Roblox Creator Store APM Music / Pro Sound Effects assets.
-- Swap any SoundId, Volume, Speed, or MaxDur right here in Audio.CONFIG.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Audio = {}

Audio.CONFIG = {
	bgmVolumeScale = 1.0,
	sfxVolumeScale = 1.0,
	bgm = {
		lobby = { id = "rbxassetid://1848354536", vol = 0.24, speed = 1.0 },   -- Relaxed Scene (APM)
		draft = { id = "rbxassetid://1837119646", vol = 0.24, speed = 1.0 },   -- The Jazz Crowd (APM)
		battle = { id = "rbxassetid://1839938801", vol = 0.24, speed = 1.0 },  -- Sugar Pusher (APM)
		intense = { id = "rbxassetid://9039541726", vol = 0.26, speed = 1.0 }, -- Made of Wax (APM)
	},
	sfx = {
		click = {
			{ id = "rbxassetid://9119730203", vol = 0.42, speed = 1.25, maxDur = 0.35 },
		},
		tileSelect = {
			{ id = "rbxassetid://9120097730", vol = 0.40, speed = 1.35, jitter = 0.08, maxDur = 0.30 },
		},
		tilePlace = {
			{ id = "rbxassetid://9120943182", vol = 0.48, speed = 1.35, jitter = 0.08, maxDur = 0.35 },
		},
		meld = {
			{ id = "rbxassetid://9119220873", vol = 0.26, speed = 1.75, maxDur = 0.40 },
		},
		draw = {
			{ id = "rbxassetid://9120102202", vol = 0.42, speed = 1.20, maxDur = 0.45 },
		},
		submit = {
			{ id = "rbxassetid://9120907213", vol = 0.45, speed = 1.25, maxDur = 0.40 },
			{ id = "rbxassetid://9119220873", vol = 0.38, speed = 1.40, maxDur = 0.45 },
		},
		error = {
			{ id = "rbxassetid://9113085663", vol = 0.34, speed = 0.90, maxDur = 0.32 },
		},
		countdown = {
			{ id = "rbxassetid://9119730203", vol = 0.38, speed = 1.75, maxDur = 0.22 },
		},
		turnStart = {
			{ id = "rbxassetid://9113804436", vol = 0.36, speed = 1.90, maxDur = 0.75 },
		},
		draftPick = {
			{ id = "rbxassetid://9114444008", vol = 0.42, speed = 1.35, maxDur = 0.55 },
			{ id = "rbxassetid://9119220873", vol = 0.44, speed = 1.15, maxDur = 0.65, tierScale = true },
		},
		gold = {
			{ id = "rbxassetid://9119220873", vol = 0.48, speed = 1.18, maxDur = 0.65 },
		},
		shopBuy = {
			{ id = "rbxassetid://9119220873", vol = 0.48, speed = 1.18, maxDur = 0.65 },
		},
		reroll = {
			{ id = "rbxassetid://9114462930", vol = 0.40, speed = 1.45, maxDur = 0.45 },
		},
		attack = {
			{ id = "rbxassetid://9125402735", vol = 0.65, speed = 1.05, maxDur = 1.20 },
		},
		block = {
			{ id = "rbxassetid://9125370141", vol = 0.55, speed = 1.20, maxDur = 0.75 },
		},
		reflect = {
			{ id = "rbxassetid://9113756075", vol = 0.55, speed = 1.45, maxDur = 0.80 },
		},
		joker = {
			{ id = "rbxassetid://9119220873", vol = 0.48, speed = 1.42, maxDur = 0.70 },
		},
		convert = {
			{ id = "rbxassetid://9119220873", vol = 0.48, speed = 1.42, maxDur = 0.70 },
		},
		extra = {
			{ id = "rbxassetid://9114444008", vol = 0.55, speed = 1.50, maxDur = 0.65 },
		},
		combo = {
			{ id = "rbxassetid://9125402735", vol = 0.60, speed = 1.00, maxDur = 1.20 },
			{ id = "rbxassetid://9119220873", vol = 0.58, speed = 1.15, maxDur = 1.35 },
		},
		transcendent = {
			{ id = "rbxassetid://9125402735", vol = 0.62, speed = 0.92, maxDur = 1.40 },
			{ id = "rbxassetid://9119220873", vol = 0.60, speed = 1.12, maxDur = 1.55 },
		},
		victory = {
			{ id = "rbxassetid://9119220873", vol = 0.62, speed = 1.05, maxDur = 2.20 },
		},
	},
}

local TIER_SPEEDS = { 1.05, 1.15, 1.28, 1.42 }

local bgmFolder
local sfxFolder
local bgmSounds = {}
local currentTrack = nil
local bgmEnabled = true
local sfxEnabled = true
local initialized = false
local rng = Random.new()

local function safeFade(sound, targetVol, dur)
	pcall(function()
		TweenService:Create(sound, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = targetVol }):Play()
	end)
end

function Audio.init()
	if initialized then
		return
	end
	initialized = true
	pcall(function()
		bgmFolder = SoundService:FindFirstChild("ChaosBGM") or Instance.new("Folder")
		bgmFolder.Name = "ChaosBGM"
		bgmFolder.Parent = SoundService

		sfxFolder = SoundService:FindFirstChild("ChaosSFX") or Instance.new("Folder")
		sfxFolder.Name = "ChaosSFX"
		sfxFolder.Parent = SoundService

		for key, cfg in pairs(Audio.CONFIG.bgm) do
			local snd = bgmFolder:FindFirstChild("BGM_" .. key) or Instance.new("Sound")
			snd.Name = "BGM_" .. key
			snd.SoundId = cfg.id
			snd.Looped = true
			snd.Volume = 0
			snd.PlaybackSpeed = cfg.speed or 1.0
			snd.Parent = bgmFolder
			bgmSounds[key] = snd
		end
	end)
end

local voiceActive = false
local function updateBgmVolumes(fadeDur)
	fadeDur = fadeDur or 0.65
	for key, snd in pairs(bgmSounds) do
		local cfg = Audio.CONFIG.bgm[key]
		local want = if bgmEnabled and currentTrack == key then cfg.vol * Audio.CONFIG.bgmVolumeScale * (if voiceActive then 0.24 else 1) else 0
		if want > 0 then
			pcall(function()
				if not snd.IsPlaying then
					snd:Play()
				end
			end)
			safeFade(snd, want, fadeDur)
		else
			safeFade(snd, 0, fadeDur)
			task.delay(fadeDur + 0.08, function()
				if (not bgmEnabled or currentTrack ~= key) and snd.Parent then
					pcall(function()
						if snd.Volume <= 0.005 then
							snd:Stop()
						end
					end)
				end
			end)
		end
	end
end

function Audio.setPhase(phase, isMatchPoint)
	if not initialized then
		Audio.init()
	end
	local track
	if phase == "lobby" then
		track = "lobby"
	elseif phase == "draft1" or phase == "draft2" or phase == "round_draft" or phase == "shop" then
		track = "draft"
	elseif phase == "over" then
		track = "lobby"
	else
		track = if isMatchPoint then "intense" else "battle"
	end
	if track == currentTrack then
		return
	end
	currentTrack = track
	updateBgmVolumes(0.75)
end

function Audio.setVoiceActive(active)
	if voiceActive == active then return end
	voiceActive = active
	updateBgmVolumes(if active then 0.10 else 0.42)
end

local skillSounds = {attack=true,block=true,reflect=true,joker=true,convert=true,extra=true,combo=true,transcendent=true,reroll=true}
function Audio.play(name, tierOrPitch, mixGain)
	if not sfxEnabled then
		return
	end
	if not initialized then
		Audio.init()
	end
	local layers = Audio.CONFIG.sfx[name]
	if not layers or not sfxFolder then
		return
	end
	for _, spec in ipairs(layers) do
		pcall(function()
			local snd = Instance.new("Sound")
			snd.SoundId = spec.id
			local gain = mixGain or (if voiceActive and skillSounds[name] then 0.14 else 1)
			snd.Volume = spec.vol * Audio.CONFIG.sfxVolumeScale * gain
			local speed = spec.speed or 1.0
			if spec.tierScale and type(tierOrPitch) == "number" then
				local idx = math.clamp(math.floor(tierOrPitch), 1, 4)
				speed = TIER_SPEEDS[idx]
			elseif not spec.tierScale and type(tierOrPitch) == "number" then
				speed = speed * tierOrPitch
			end
			if spec.jitter then
				speed += rng:NextNumber(-spec.jitter, spec.jitter)
			end
			snd.PlaybackSpeed = math.max(0.25, speed)
			snd.Parent = sfxFolder
			snd:Play()
			local maxDur = spec.maxDur or 1.5
			task.delay(math.max(0.08, maxDur - 0.08), function()
				if snd.Parent then
					safeFade(snd, 0, 0.08)
				end
			end)
			task.delay(maxDur + 0.05, function()
				if snd.Parent then
					pcall(function() snd:Stop() end)
					snd:Destroy()
				end
			end)
		end)
	end
end

function Audio.setBgmEnabled(enabled)
	bgmEnabled = enabled == true
	updateBgmVolumes(0.35)
end

function Audio.setSfxEnabled(enabled)
	sfxEnabled = enabled == true
end

function Audio.isBgmEnabled()
	return bgmEnabled
end

function Audio.isSfxEnabled()
	return sfxEnabled
end

return Audio
