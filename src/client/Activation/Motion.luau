-- Optional, locally packaged shots. The board, voice channel and queue
-- remain owned by their callers. This player never yields in a frame callback.
local Voice = require(script.Parent:WaitForChild("Voice"))
local Reveal = require(script.Parent:WaitForChild("Reveal"))
local Motion = { motion = true }
Motion.__index = Motion

-- M1 has separate desktop and half-size mobile frames. M2 stores a single
-- bounded 16:9 track. Both use the same local 48 Hz clock and impact cues.
local tracks = {
	luffy = { name = "SunGod", width = 1024, ticks = 264, impact = 203 / 48, ink = "180F2B", accent = "FFE38A" },
	naruto = { name = "SpiralSquad", width = 1024, ticks = 216, impact = 88 / 48, ink = "181037", accent = "87E9FF" },
	light = { name = "FinalStroke", width = 1024, ticks = 264, impact = 180 / 48, ink = "140612", accent = "FF9D8A" },
	saitama = { name = "SeriousPunch", width = 1024, ticks = 252, impact = 187 / 48, ink = "160C19", accent = "FFC690" },
	tanjiro = { name = "CrimsonDance", width = 1024, ticks = 234, impact = 135 / 48, ink = "27070E", accent = "FFCF81" },
	zilean = { name = "TimeSingularity", width = 1024, ticks = 240, impact = 140 / 48, ink = "05192B", accent = "7BF9F3" },
	guy = { name = "EighthGate", width = 1024, ticks = 228, impact = 150 / 48, ink = "1D070B", accent = "FFBB62" },
	sukuna = { name = "Shrine", width = 1024, ticks = 240, impact = 134 / 48, ink = "17040D", accent = "FF847D" },
	gojo = { name = "InfiniteVoid", width = 1024, ticks = 288, impact = 4.30 },
	jinwoo = { name = "ShadowArise", width = 896, ticks = 216, impact = 2.80 },
}
local dictionarySize = 8192 * 128 + 24576 * 32 + 32767 * 16
local function unpackPacket(self, index, count)
	local parts = table.create(count)
	for i = 1, count do
		local key = self.prefix .. index .. "_" .. i
		parts[i] = assert(self.bank:FindFirstChild(key), "Film still streaming").Value
	end
	local codec = game:GetService("EncodingService")
	local data = codec:Base64Decode(buffer.fromstring(table.concat(parts)))
	return codec:DecompressBuffer(data, Enum.CompressionAlgorithm.Zstd)
end

-- Each index is a horizontal span of 32, 8 or 4 pixels, with a literal for
-- exceptional details. No inter-frame dependency or full sequence in RAM.
local function decode(self, frame)
	local data = unpackPacket(self, frame, self.chunks[frame])
	local rgba, palette = self.rgba, self.palette
	local cursor, dst, stop = 0, 0, buffer.len(data)
	while cursor < stop do
		local token = buffer.readu16(data, cursor)
		cursor += 2
		if token < 8192 then
			buffer.copy(rgba, dst, palette, token * 128, 128)
			dst += 128
		elseif token < 32768 then
			buffer.copy(rgba, dst, palette, 786432 + token * 32, 32)
			dst += 32
		elseif token < 65535 then
			buffer.copy(rgba, dst, palette, 1310720 + token * 16, 16)
			dst += 16
		else
			buffer.copy(rgba, dst, data, cursor, 16)
			cursor += 16
			dst += 16
		end
	end
	assert(dst == buffer.len(rgba), "Truncated film frame")
	self.image:WritePixelsBuffer(Vector2.zero, self.size, rgba)
	self.frame = frame
end

local function init(self, header)
	local words = string.split(header, " ")
	local track = self.track
	local shared = words[1] == "M2"
	local offset = if shared then 3 else 2
	local total = if shared then track.ticks else track.ticks * 3 / 2
	assert((shared or words[1] == "M1") and #words == total + offset, "Unexpected film timeline")
	local width = if shared then tonumber(words[2]) else track.width
	assert(width and width >= 320 and width <= track.width and width % 64 == 0, "Unexpected film size")
	local size = Vector2.new(width, width * 9 / 16)
	self.shared = shared
	self.chunks = {}
	for frame = 0, total do
		local n = tonumber(words[frame + offset])
		assert(n and n % 1 == 0 and n >= 0 and n <= 40)
		if frame == 0 or frame > track.ticks or frame % 2 == 1 then
			assert(n > 0)
		end
		self.chunks[frame] = n
	end
	local service = game:GetService("AssetService")
	if not shared and not self.mobile then
		local ok, image = pcall(function()
			return service:CreateEditableImage({ Size = size })
		end)
		if ok then
			self.image = image
		end
	end
	self.secondary = not shared and not self.image
	if self.secondary then
		self.mobile = true
		size = Vector2.new(size.X / 2, size.Y / 2)
	end
	self.size = size
	if not self.image then
		self.image = assert(service:CreateEditableImage({ Size = self.size }), "No film texture memory")
	end
	self.palette = unpackPacket(self, 0, self.chunks[0])
	assert(buffer.len(self.palette) == dictionarySize)
	self.rgba = buffer.create(self.size.X * self.size.Y * 4)
	decode(self, if self.secondary then track.ticks + 1 else 1)
	local poster = self.poster
	local kit = poster.kit
	local ink = Color3.fromHex(track.ink or poster.profile.ink or "030919")
	local root = kit.box(poster.root.Parent, 0, 0, 1, 1, ink)
	self.root = root
	root.Name, root.Active, root.Visible, root.ClipsDescendants, root.ZIndex = track.name, false, false, true, 17
	local picture = Instance.new("ImageLabel")
	picture.BackgroundTransparency = 1
	picture.Name, picture.Active, picture.ZIndex = "Shot", false, 2
	picture.ImageContent = Content.fromObject(self.image)
	picture.Parent = root
	self.picture = picture
	if self.caption then
		local function fadeEdge(v, rotation, start)
			local g = Instance.new("UIGradient")
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(start, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
			g.Rotation, g.Parent = rotation, v
			return g
		end
		self.surround = kit.box(root.Parent, 0, 0, 1, 1, ink)
		self.surround.Name, self.surround.ZIndex, self.surround.Active = "Veil", 16, false
		self.surround.Visible = false
		self.feather = fadeEdge(picture, 0, 0.89)
		local accent = track.accent or poster.profile.light or "AACFEE"
		local rule = Color3.fromHex(accent)
		self.edge = kit.stroke(root, rule, 1, 1)
		self.trackLine = kit.box(root, 0, 0, 1, 2, rule)
		self.trackLine.Name, self.trackLine.ZIndex, self.trackLine.Active = "Playhead", 5, false
		self.leftRule = kit.box(root, 0, 0, 1, 1, rule)
		self.rightRule = kit.box(root, 0, 0, 1, 1, rule)
		fadeEdge(self.leftRule, 180, 0.05)
		fadeEdge(self.rightRule, 0, 0.05)
		self.gem = kit.box(root, 0, 0, 1, 1, Color3.fromHex(if track.accent then "FFE7C7" else "E4F4FF"))
		self.gem.AnchorPoint, self.gem.Rotation = Vector2.new(0.5, 0.5), 45
		local function printLabel(name, value, color)
			local label = kit.text(root, 0, 0, 1, 1, value, 26, Color3.fromHex(color), "center", "bold", true)
			label.Name, label.Active, label.ZIndex = name, false, 3
			return kit.fit(label, 8)
		end
		self.by = printLabel("Speaker", self.caption.byline, accent)
		self.heading = printLabel("Title", self.caption.title or poster.profile.name, "FFF9EC")
		self.result = printLabel("Result", self.caption.detail, if track.accent then "FFF6EB" else "F4FBFF")
	end
	poster.root.Visible = false
	if poster.surround then
		poster.surround.Visible = false
	end
end

local function release(self)
	if self.root then
		self.root:Destroy()
	end
	if self.surround then
		self.surround:Destroy()
	end
	if self.image then
		self.image:Destroy()
	end
	self.image, self.palette, self.rgba, self.bank, self.picture = nil, nil, nil, nil, nil
end

function Motion.available(key)
	if not tracks[key] then
		return nil
	end
	local bank = game:GetService("ReplicatedStorage"):FindFirstChild("ChaosMotion")
	return bank and bank:FindFirstChild("motion" .. key), bank
end

-- Keep the existing card alive until a real first frame is available. The
-- public place has no personal data or remote dependency and takes this exit.
function Motion.wrap(poster, caption, mobile)
	if not poster.profile or poster.missing or poster.compact or poster.kit.reduced then
		return poster
	end
	local key = poster.profile.key
	local header, bank = Motion.available(key)
	if not header then
		return poster
	end
	local track = tracks[key]
	local self = setmetatable({
		track = track,
		prefix = "motion" .. key .. "_",
		duration = track.ticks / 48,
		impact = track.impact,
		poster = poster,
		bank = bank,
		caption = caption,
		elapsed = 0,
		profile = poster.profile,
		mobile = mobile,
		cadence = 0,
		data = poster.data,
		title = poster.title,
	}, Motion)
	local ok, reason = pcall(init, self, header.Value)
	if not ok then
		release(self)
		warn("Motion unavailable", reason)
		return poster
	end
	return self
end

-- A preview never spends a live use. The original recording already has the
-- rising bed. Add only the existing quiet impact, never a second voice.
function Motion:start(voice, audio, audition)
	self.voice, self.audio = voice, audio
	if not voice then
		return
	end
	if audition then
		self.stopLine, self.take = voice:audition(self.profile.recipe)
	else
		local _, take = voice:cast(self.profile.recipe)
		self.take = take
	end
end

-- Shared films already contain the extra exposures. Prove that a phone
-- can present them before opting in, and back off faster than we opt in.
-- A long pause or tab switch must not count as a series of slow frames.
local function sampleCadence(self, dt)
	if not self.shared or not self.mobile or dt <= 0 then return end
	local step = if dt <= 1 / 46 then 1 elseif dt >= 1 / 38 then -3 else 0
	self.cadence = math.clamp(self.cadence + step, 0, 12)
	if self.cadence >= 10 then
		self.burst = true
	elseif self.cadence <= 3 then
		self.burst = false
	end
end

-- Sound can publish the same playhead across several Heartbeats. Let the
-- film coast between readings, then gently correct small timing errors.
-- Seek forward on a real jump and never rewind on stale/ended readings.
local function spokenTime(self, take, dt)
	local head = take.sound.TimePosition
	local t, predicted = self.elapsed, self.elapsed + dt
	-- Allow one sparse audio update (10 Hz) without letting the hit land
	-- seconds before a buffering voice. Voice closes a failed take.
	if type(head) ~= "number" or not (head > take.position and head < math.huge) then
		return math.max(t, math.min(predicted, Voice.lead + take.position + 0.10))
	end
	take.position = head
	local target = Voice.lead + head
	local drift = target - predicted
	if drift > 0.10 then return target end
	-- A callback that includes time spent loading isn't all playback time.
	if dt > 0.10 then return math.max(t, target) end
	return math.max(t, math.min(target + 0.10, predicted + math.clamp(drift * 0.36, -dt * 0.16, dt * 0.16)))
end

function Motion:advance(dt, rate)
	sampleCadence(self, dt)
	local take = self.take
	local t = self.elapsed
	if take and not take.closed then
		if take.started then
			t = spokenTime(self, take, dt)
		else
			t = math.min(t + dt, Voice.lead)
		end
	else
		t += dt * (if take then 1 else rate or 1)
	end
	if t >= self.impact and not self.struck then
		self.struck = true
		if self.audio and self.audio.cutin then
			local gain = if take and take.started then 0.26 else 0.62
			self.stopCue = self.audio.cutin(self.profile.sound, gain, 1, nil, true)
		end
	end
	self.elapsed = t
	return t
end

local function place(obj, x, y, w, h)
	obj.Position = UDim2.fromOffset(math.round(x), math.round(y))
	obj.Size = UDim2.fromOffset(math.max(1, math.round(w)), math.max(1, math.round(h)))
end

-- Limit the decoded picture in physical pixels, even when a UIScale
-- magnifies the board. Text and rules are native UI, outside the pixels.
local function layout(self, view, seconds)
	local live = self.caption ~= nil
	local x, y, width, height = Reveal.bounds(view)
	local scale = math.max(view.pixelScale or 1, 0.01)
	local score = if live and seconds >= self.impact then self.caption.score else nil
	if self.left == x and self.top == y and self.width == width and self.height == height
		and self.score == score and self.pixelScale == scale then return end
	self.score, self.pixelScale = score, scale
	self.left, self.top, self.width, self.height = x, y, width, height

	local pad = if live then math.clamp(height * 0.03, 4, 10) else 0
	local aw, ah = math.max(1, width - 2 * pad), math.max(1, height - 2 * pad)
	local side = live and aw >= ah * 1.42 and aw >= 492
	local rail = if side then math.clamp(aw * 0.345, 210, 286) else 0
	local footer = if live and not side then math.min(124, ah * 0.34) else 0
	local units = math.min((aw - rail) / 16, (ah - footer) / 9, self.size.X / (16 * scale))
	-- Whole 16×9 blocks avoid rounding the two axes to different ratios.
	if units >= 1 then units = math.floor(units) end
	local w, h = math.max(1, 16 * units), math.max(1, 9 * units)
	local cw = if side then rail else w
	local ch = if side then h else footer
	local totalW, totalH = w + rail, h + footer
	local left, top = x + (width - totalW) / 2, y + (height - totalH) / 2
	place(self.root, left, top, totalW, totalH)
	place(self.picture, 0, 0, w, h)
	if not live then return end
	place(self.surround, left - 4, top - 4, totalW + 8, totalH + 8)
	self.trackWidth, self.trackY = totalW, totalH - 2
	self.feather.Rotation = if side then 0 else 90
	local cx, cy = if side then w + cw / 2 else w / 2, if side then h / 2 else h + ch / 2
	local tw = cw * (if side then 0.89 else 0.94)
	local u = math.min(ch, if side then 208 else 124)
	local function label(obj, offset, fraction, size)
		local maximum = math.clamp(math.round(size), 10, 30)
		obj:FindFirstChildOfClass("UITextSizeConstraint").MaxTextSize = maximum
		obj.TextSize = maximum
		place(obj, cx - tw / 2, cy + u * offset, tw, u * fraction)
	end
	local detail = score or self.caption.detail
	self.result.Text = if self.caption.condition then "판승 조건  ·  " .. detail else detail
	label(self.by, -0.46, 0.17, math.min(16, u * 0.135))
	label(self.heading, -0.285, 0.25, math.min(cw * 0.108, u * 0.205))
	label(self.result, 0.056, 0.39, math.min(18, u * 0.145))
	local gap = math.clamp(u * 0.047, 5, 9)
	local length = math.min(tw * 0.37, 104)
	local mid = math.round(cy)
	place(self.leftRule, cx - gap - length, mid, length, 1)
	place(self.rightRule, cx + gap, mid, length, 1)
	place(self.gem, cx, mid, gap * 0.68, gap * 0.68)
end

function Motion:draw(view, seconds, low, reduced, scene)
	if not self.root.Parent or seconds >= self.duration then
		return false
	end
	self.low, self.reduced = low or reduced, reduced
	if not reduced and self.image then
		local tick = math.clamp(math.floor(seconds * 48), 0, self.track.ticks - 1)
		-- Even exposures are always present. Drop only optional in-betweens.
		if self.shared and self.mobile and not self.burst then
			tick -= tick % 2
		end
		local frame = if self.secondary
			then self.track.ticks + 1 + math.floor(tick / 2)
			elseif self.chunks[tick + 1] > 0 then tick + 1
			else tick
		if frame ~= self.frame then
			local ok, reason = pcall(decode, self, frame)
			if not ok then
				warn("Motion interrupted", reason)
				self.image:Destroy()
				self.image, self.rgba, self.palette = nil, nil, nil
			end
		end
	end
	local card = self.poster
	local playing = not reduced and self.image ~= nil
	self.root.Visible = playing
	if self.surround then
		self.surround.Visible = playing
	end
	card.root.Visible = not playing
	if card.surround then
		card.surround.Visible = not playing
	end
	if not playing then
		return card:draw(view, card.hold or 0.98, low, true, scene)
	end
	layout(self, view, seconds)
	local fade = math.clamp(math.max(1 - seconds / 0.12, (seconds - self.duration + 0.26) / 0.26), 0, 1)
	self.picture.ImageTransparency = fade
	self.root.BackgroundTransparency = fade
	if self.by then
		local light = math.clamp((seconds - 0.21) / 0.25, 0, 1) * (1 - fade)
		self.surround.BackgroundTransparency = 0.35 + fade * 0.65
		local pulse = math.clamp(1 - math.abs(seconds - self.impact) / 0.29, 0, 1)
		self.edge.Transparency = 1 - light * (0.47 + 0.47 * pulse)
		self.trackLine.BackgroundTransparency = 1 - light * 0.86
		place(self.trackLine, 0, self.trackY, self.trackWidth * seconds / self.duration, 2)
		self.heading.TextTransparency = 1 - light
		self.by.TextTransparency = 1 - light
		self.result.TextTransparency = 1 - light * math.clamp((seconds - 0.42) / 0.3, 0, 1)
		self.gem.BackgroundTransparency = 1 - light
		self.leftRule.BackgroundTransparency = 1 - light * 0.75
		self.rightRule.BackgroundTransparency = self.leftRule.BackgroundTransparency
	end
	return true
end

function Motion:finish()
	if self.stopLine then
		self.stopLine()
	elseif self.take and self.voice.take == self.take then
		self.voice:stop()
	end
	if self.stopCue then
		self.stopCue()
	end
	release(self)
	self.poster.root.Visible = true
	if self.poster.surround then
		self.poster.surround.Visible = true
	end
	return self.poster
end

function Motion:destroy()
	self:finish():destroy()
end

return Motion
