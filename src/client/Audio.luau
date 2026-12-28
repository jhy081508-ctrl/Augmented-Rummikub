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

-- Free Creator Store effects by Pro Sound Effects. Each recipe uses
-- exactly one profile. Source links and usage scope in docs/collab-sound.md.
local collabSounds = {
	goldSeal = {
		{ id = "rbxassetid://9113704038", vol = 0.39, speed = 1.2, maxDur = 0.8 },
		{ id = "rbxassetid://9116394545", vol = 0.23, speed = 1.22, maxDur = 0.86, delay = 0.43 },
	},
	prismSeal = {
		{ id = "rbxassetid://9116395089", vol = 0.46, speed = 1.02, maxDur = 1.32, delay = 0.38 },
		{ id = "rbxassetid://9125805579", vol = 0.18, speed = 1.33, maxDur = 0.76 },
	},
	transcendentSeal = {
		{ id = "rbxassetid://9125404320", vol = 0.52, speed = 0.96, maxDur = 1.48, delay = 0.43 },
		{ id = "rbxassetid://9116395089", vol = 0.34, speed = 0.82, maxDur = 1.56, delay = 0.48 },
		{ id = "rbxassetid://9125805579", vol = 0.28, speed = 0.93, maxDur = 1.1 },
	},
	void = {
		{ id = "rbxassetid://9114858583", vol = 0.32, speed = 0.82, maxDur = 1.32, delay = 0.39 },
		{ id = "rbxassetid://9125805579", vol = 0.36, speed = 0.89, maxDur = 1.12 },
	},
	arise = {
		{ id = "rbxassetid://9125404320", vol = 0.4, speed = 0.82, maxDur = 1.1, delay = 0.43 },
		{ id = "rbxassetid://9120728815", vol = 0.33, speed = 0.82, maxDur = 0.76, delay = 0.08 },
	},
	chronos = {
		{ id = "rbxassetid://9113704038", vol = 0.26, speed = 0.74, maxDur = 0.19 },
		{ id = "rbxassetid://9113704038", vol = 0.30, speed = 0.91, maxDur = 0.19, delay = 0.44 },
		{ id = "rbxassetid://9113704038", vol = 0.36, speed = 1.13, maxDur = 0.19, delay = 0.75 },
		{ id = "rbxassetid://9116394545", vol = 0.30, speed = 0.64, maxDur = 1.22, delay = 1.04 },
	},
	instinct = {
		{ id = "rbxassetid://9125805579", vol = 0.38, speed = 1.12, maxDur = 0.89 },
		{ id = "rbxassetid://9114428740", vol = 0.27, speed = 0.92, maxDur = 1.12, delay = 0.44 },
		{ id = "rbxassetid://9126229255", vol = 0.23, speed = 1.38, maxDur = 0.38, delay = 0.88 },
	},
	cleave = {
		{ id = "rbxassetid://9120972321", vol = 0.4, speed = 0.95, maxDur = 0.55, delay = 0.06 },
		{ id = "rbxassetid://9119072660", vol = 0.34, speed = 0.9, maxDur = 0.78, delay = 0.43 },
	},
	page = {
		{ id = "rbxassetid://9117231552", vol = 0.33, speed = 1.15, maxDur = 0.84 },
		{ id = "rbxassetid://9125724621", vol = 0.21, speed = 0.86, maxDur = 0.91, delay = 0.44 },
	},
	blaze = {
		{ id = "rbxassetid://9114446852", vol = 0.5, speed = 0.96, maxDur = 0.84, delay = 0.25 },
		{ id = "rbxassetid://9119072660", vol = 0.32, speed = 1.23, maxDur = 0.57, delay = 0.49 },
	},
	rebound = {
		{ id = "rbxassetid://9118745348", vol = 0.35, speed = 1.32, maxDur = 0.8 },
		{ id = "rbxassetid://9126229255", vol = 0.49, speed = 0.86, maxDur = 1.05, delay = 0.54 },
	},
	strike = {
		{ id = "rbxassetid://9117969687", vol = 0.56, speed = 0.91, maxDur = 0.63, delay = 0.56 },
		{ id = "rbxassetid://9125404320", vol = 0.5, speed = 0.86, maxDur = 1.24, delay = 0.6 },
	},
	clones = {
		{ id = "rbxassetid://9126229255", vol = 0.43, speed = 1.31, maxDur = 0.71, delay = 0.34 },
		{ id = "rbxassetid://9120972321", vol = 0.4, speed = 0.95, maxDur = 0.53, delay = 0.51 },
	},
	-- Additional gallery motifs draw from the same preloaded, non-musical SFX.
	mirrorCut = {
		{ id = "rbxassetid://9114446852", vol = .26, speed = 1.18, maxDur = .47, delay = .27 },
		{ id = "rbxassetid://9114858583", vol = .32, speed = 1.16, maxDur = .8, delay = .56 },
	},
	halt = {
		{ id = "rbxassetid://9113704038", vol = .29, speed = 1.19, maxDur = .2, delay = .13 },
		{ id = "rbxassetid://9125404320", vol = .41, speed = .85, maxDur = .42, delay = .52 },
		{ id = "rbxassetid://9113704038", vol = .28, speed = .76, maxDur = .24, delay = 1.1 },
	},
	room = {
		{ id = "rbxassetid://9125805579", vol = .35, speed = .89, maxDur = .9, delay = .12 },
		{ id = "rbxassetid://9116394545", vol = .26, speed = 1.3, maxDur = .65, delay = .76 },
	},
	cards = {
		{ id = "rbxassetid://9117231552", vol = .26, speed = 1.3, maxDur = .35 },
		{ id = "rbxassetid://9113704038", vol = .21, speed = 1.34, maxDur = .24, delay = .36 },
		{ id = "rbxassetid://9125724621", vol = .29, speed = 1.26, maxDur = .54, delay = .75 },
	},
	echoTime = {
		{ id = "rbxassetid://9120728815", vol = .23, speed = .9, maxDur = .55, delay = .11 },
		{ id = "rbxassetid://9113704038", vol = .23, speed = .73, maxDur = .16, delay = .46 },
		{ id = "rbxassetid://9125805579", vol = .34, speed = 1.26, maxDur = .76, delay = .68 },
	},
	-- Two short, low drum-like hits from the existing impact layer.
	pulseDrum = {
		{ id = "rbxassetid://9125404320", vol = .39, speed = 1.2, maxDur = .22 },
		{ id = "rbxassetid://9125404320", vol = .35, speed = 1.45, maxDur = .23, delay = .24 },
	},
}
for key, layers in pairs(collabSounds) do Audio.CONFIG.sfx[key] = layers end

-- Warm the small shared set in the background. Do not fetch unused recordings
-- or start playback. Neither asset approval nor a slow device can delay a turn.
local warmed = false
function Audio.prime(clips)
	if warmed then return end
	warmed = true
	task.spawn(function()
		local seen, sounds = {}, {}
		local function add(id)
			if seen[id] then return end
			seen[id] = true
			local s = Instance.new("Sound")
			s.SoundId = id
			s.Volume = 0
			table.insert(sounds, s)
		end
		for _, id in pairs(clips) do add(id) end
		for _, layers in pairs(collabSounds) do
			for _, layer in ipairs(layers) do add(layer.id) end
		end
		pcall(function() game:GetService("ContentProvider"):PreloadAsync(sounds) end)
		for _, s in ipairs(sounds) do s:Destroy() end
	end)
end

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

-- Dialogue, the foreground cue and the score card can have different lifetimes.
-- Take the strongest reduction. A short click must never lift a quieter scene.
local voiceActive, inReview = false, false
local accents, stages = 0, 0
local liveEffects = setmetatable({}, { __mode = "k" })
local function roomLevel()
	if voiceActive then return 0.035 end
	if stages > 0 then return 0.14 end
	if inReview then return 0.26 end
	if accents > 0 then return 0.42 end
	return 1
end

local function updateBgmVolumes(fadeDur)
	fadeDur = fadeDur or 0.65
	for key, snd in pairs(bgmSounds) do
		local cfg = Audio.CONFIG.bgm[key]
		local want = if bgmEnabled and currentTrack == key then cfg.vol * Audio.CONFIG.bgmVolumeScale * roomLevel() else 0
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
	local previous = inReview
	inReview = phase == "review"
	if inReview and currentTrack then
		-- Keep the last chord under the board. The next room's track starts
		-- only when the new room actually appears.
		if not previous then updateBgmVolumes(0.19) end
		return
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
		if previous ~= inReview then updateBgmVolumes(0.78) end
		return
	end
	currentTrack = track
	updateBgmVolumes(0.75)
end

function Audio.setVoiceActive(active)
	if voiceActive == active then return end
	voiceActive = active
	if active then
		-- Also soften sounds that started before the actor entered.
		for sound in pairs(liveEffects) do
			if sound.Parent then safeFade(sound, sound.Volume * 0.16, 0.09) end
		end
	end
	updateBgmVolumes(if active then 0.16 else 1.06)
end

local function lower(stage)
	local before = roomLevel()
	if stage then stages += 1 else accents += 1 end
	if roomLevel() ~= before then updateBgmVolumes(if stage then 0.13 else 0.08) end
	local released = false
	return function()
		if released then return end
		released = true
		local active = roomLevel()
		if stage then stages -= 1 else accents -= 1 end
		if roomLevel() ~= active then updateBgmVolumes(if stage then 0.91 else 0.49) end
	end
end

local skillSounds = {attack=true,block=true,reflect=true,joker=true,convert=true,extra=true,combo=true,transcendent=true,reroll=true}
local sfxGeneration, showGeneration = 0, 0
local activeMix = {}
local function hold(stage)
	local release = lower(stage)
	activeMix[release] = true
	return function()
		activeMix[release] = nil
		release()
	end
end
function Audio.cancelCues()
	sfxGeneration += 1
	for release in pairs(activeMix) do release() end
	table.clear(activeMix)
end

-- The stage and sound share a strike time. Ungraded clicks and compact
-- notifications keep their original timing and cannot queue a second hit.
local prismLift = { id = "rbxassetid://9125805579", vol = 0.30, speed = 1.05, maxDur = 0.75 }
local prismBell = { id = "rbxassetid://9116395089", vol = 0.36, speed = 0.94, maxDur = 1.16 }
local prismDepth = { id = "rbxassetid://9125404320", vol = 0.42, speed = 0.9, maxDur = 0.94 }
function Audio.play(name, tierOrPitch, mixGain, immediate, impact, scope)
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
	local generation = sfxGeneration
	if impact and not scope then showGeneration += 1 end
	local show = showGeneration
	local function schedule(spec, delay)
		if scope and delay then delay /= scope.rate end
		local function playLayer()
			if scope and not scope.active then return end
			if not sfxEnabled or generation ~= sfxGeneration or (impact and not scope and show ~= showGeneration) then return end
			local snd = Instance.new("Sound")
			snd.SoundId = spec.id
			local gain = mixGain or 1
			if voiceActive then
				gain = if scope and scope.accent then math.min(gain, 0.29) else gain * 0.16
			end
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
			liveEffects[snd] = true
			if scope then table.insert(scope.sounds,snd) end
			snd:Play()
			local maxDur = spec.maxDur or 1.5
			if not scope and (skillSounds[name] or collabSounds[name] or name == "victory" or name == "draftPick") then
				task.delay(maxDur, hold(collabSounds[name] ~= nil or name == "victory"))
			end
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
		end
		if delay and delay > 0 and not immediate then
			task.delay(delay, function() pcall(playLayer) end)
		else
			pcall(playLayer)
		end
	end
	if scope and scope.accent then
		-- The supplied takes already contain effects. Just one low accent at
		-- the stressed syllable, with no lift, bell or extra stack of drums.
		schedule(layers[if name == "chronos" or name == "instinct" then #layers else 1], 0)
		return
	end
	for _, spec in ipairs(layers) do schedule(spec, spec.delay) end
	if collabSounds[name] and impact and not immediate then
		schedule(prismLift, impact - 0.63)
		schedule(prismDepth, impact)
		schedule(prismBell, impact + 0.06)
	end
end

-- A preview owns only its own sounds. Closing it cannot stop a live cue.
-- A stopped scope also cancels layers for which the delay has not elapsed.
function Audio.cutin(name, gain, rate, impact, accent)
	if not sfxEnabled then return function() end end
	local release = hold(true)
	local scope = { active = true, sounds = {}, rate = rate or 1, accent = accent }
	if name == "rebound" and not accent then Audio.play("pulseDrum",nil,gain,false,nil,scope) end
	Audio.play(name,nil,gain,false,impact,scope)
	return function()
		scope.active = false
		release()
		for _, s in ipairs(scope.sounds) do
			if s.Parent then s:Destroy() end
		end
		table.clear(scope.sounds)
	end
end

function Audio.setBgmEnabled(enabled)
	bgmEnabled = enabled == true
	updateBgmVolumes(0.35)
end

function Audio.setSfxEnabled(enabled)
	sfxEnabled = enabled == true
	if not sfxEnabled then Audio.cancelCues() end
	if not sfxEnabled and sfxFolder then
		for _, s in ipairs(sfxFolder:GetChildren()) do
			if s:IsA("Sound") then s:Stop() end
		end
	end
end

function Audio.isBgmEnabled()
	return bgmEnabled
end

function Audio.isSfxEnabled()
	return sfxEnabled
end

return Audio
