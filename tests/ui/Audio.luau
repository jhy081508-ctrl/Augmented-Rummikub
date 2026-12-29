-- Real audio mixer with in-memory Roblox objects. No network or sound output.
function common:FindFirstChild(name)
	for _, child in ipairs(self:GetChildren()) do
		if child.Name == name then return child end
	end
end
function common:Stop()
	self.IsPlaying = false
end
local loaded = {}
services.ContentProvider = {
	PreloadAsync = function(_, objects)
		for _, s in ipairs(objects) do
			assert(s.Volume == 0 and not s.IsPlaying and not loaded[s.SoundId])
			loaded[s.SoundId] = true
		end
	end,
}
local voice = modules.Voice.new({ A164 = 101, A160 = 102, A170 = 0 }, nil, mixer)
mixer.init()
mixer.prime(voice.clips)
mixer.prime(voice.clips)
advance(0)
local svc = services.SoundService
local effects = assert(svc:FindFirstChild("ChaosSFX"))
local music = assert(svc:FindFirstChild("ChaosBGM")):FindFirstChild("BGM_battle")
local function count()
	return #effects:GetChildren()
end
local n = 0
for _ in pairs(loaded) do n += 1 end
assert(n == 18 and loaded["rbxassetid://101"] and loaded["rbxassetid://102"])
assert(not loaded["rbxassetid://0"])
mixer.setPhase("turn")
local full = music.Volume
assert(full > 0)
mixer.play("transcendentSeal")
assert(count() == 1)
advance(0.42)
assert(count() == 1)
advance(0.44)
assert(count() == 2)
advance(0.50)
assert(count() == 3)
advance(5)
advance(5)
assert(count() == 0)
-- The shared accents wait for the actual line. A new show cancels the old tail.
recording, motionTime = true, 0
mixer.play("page", nil, nil, false, 3.48)
sample(2.84)
assert(count() == 0, "the sting fired before the voice")
sample(2.86)
assert(count() == 1, "missing wind-up")
sample(3.49)
assert(count() == 2, "missing impact")
sample(3.55)
assert(count() == 3, "missing ring")
sample(6)
assert(count() == 0)
mixer.play("void", nil, nil, false, 4.04)
mixer.cancelCues()
sample(11)
assert(count() == 0, "a scheduled strike survived a session change")
mixer.play("void", nil, nil, false, 4.04)
sample(11.15)
mixer.play("goldSeal", nil, nil, false, 1.2)
sample(15.2)
assert(count() == 0, "superseded impact")
recording, motionTime = false, 0
mixer.play("strike")
mixer.setSfxEnabled(false)
mixer.setSfxEnabled(true)
advance(1)
assert(count() == 0, "a muted delayed impact leaked")
mixer.play("rebound", nil, nil, true)
assert(count() == 2)
advance(5)
assert(count() == 0)
assert(voice:play("C051","reverse") and music.Volume < full)
local first = voice.current
assert(voice:play("C052","attack") and voice.current == first)
first.Ended.fn()
assert(voice.current.SoundId == "rbxassetid://102" and not first.Parent and music.Volume < full)
voice.current.Ended.fn()
assert(not voice.current and music.Volume == full)
local play = common.Play
function common:Play() end
assert(not voice:play("C051","attack"))
assert(voice:play("C051","reverse"))
advance(1.51)
assert(not voice.current and music.Volume == full)
common.Play = play
mixer.setBgmEnabled(false)
assert(voice:play("C052","attack"))
voice:setEnabled(false)
assert(not voice.current and music.Volume == 0)
advance(9)
assert(count() == 0 and #svc:GetChildren() == 2)
print("PASS real mixer: 16 effects, deduplicated voice load, timing, mute, queue, missing asset, cleanup")

-- The live channel takes precedence over an explicit Studio audition.
mixer.setBgmEnabled(true)
voice:newMatch()
voice:setEnabled(true)
local release=assert(voice:audition("C051"))
assert(next(voice.uses)==nil and voice.current and music.Volume<full)
assert(voice:cast("C052"))
release()
assert(voice.current and voice.current.SoundId==voice.clips.C052 and music.Volume<full)
assert(not voice:cast("C051") and not voice:audition("C051") and #voice.pending==0)
voice.current.Ended.fn()
assert(voice:cast("C052"))
voice.current.Ended.fn()
assert(not voice:cast("C052") and voice:cast("C051"))
voice.current.Ended.fn()
voice:setEnabled(false)
assert(not voice:audition("C051") and music.Volume==full)
advance(9)
local function tour(muted)
	mixer.setSfxEnabled(not muted)
	for _,profile in ipairs(modules.Profiles.order) do
		local stop=mixer.cutin(profile.sound,.55,1)
		advance(.81)
		if muted then
			assert(count()==0,profile.key)
		else
			assert(count()>0,profile.key)
		end
		stop()
		stop()
		advance(6)
		assert(count()==0,"leak "..profile.key)
	end
end
tour(false)
tour(true)
mixer.setSfxEnabled(true)
local stopA=mixer.cutin("rebound",.45,1)
local stopB=mixer.cutin("arise",.72,.5)
-- Both groups are audible here. Stopping the first must leave the other playing.
advance(.20)
local overlap=count()
stopA()
assert(count()>0 and count()<overlap)
stopB()
advance(8)
assert(count()==0)
print("PASS all 10 cue groups, scoped cancel, mute, manual audition, no voice overlap, two live uses")

-- An overlapping effect cannot restore the music over a line. A late
-- audio frame tracks the sound, rather than racing the visual clock.
voice:newMatch()
voice:setEnabled(true)
mixer.setPhase("turn")
local ok, take = voice:cast("C051")
assert(ok and take and math.abs(music.Volume/full - .035) < .001)
local line = voice.current
advance(.21)
assert(not take.started)
advance(.27)
assert(take.started)
line.TimeLength, line.TimePosition = 5.17, 2.51
local held = take:step(2.51, 1.55, .87)
assert(held < .87 and take.hush == 1)
assert(take:step(3, 1.55, .87) == held)
local endCue = mixer.cutin("void", .26, 1, nil, true)
line.TimePosition = 4.19
local hit, ring = take:step(.01, 1.55, .87)
assert(hit == .87 and ring and take.hush == 0)
assert(not select(2, take:step(.06, 1.55, .87)))
endCue()
mixer.setPhase("review")
assert(math.abs(music.Volume/full - .035) < .001)
line.Ended.fn()
assert(take:step(.4, 1.55, .87) == 1.55)
assert(math.abs(music.Volume/full - .26) < .001)
mixer.setPhase("turn")
assert(music.Volume == full)
print("PASS lead, real playback position, single accent and layered music release")
