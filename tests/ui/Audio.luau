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
