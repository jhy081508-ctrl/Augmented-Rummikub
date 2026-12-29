-- Optional, locally packaged shots. The board, voice channel and queue
-- remain owned by their callers. This player never yields in a frame callback.
local Voice = require(script.Parent:WaitForChild("Voice"))
local Motion = { motion = true }
Motion.__index = Motion

-- The header is frame counts only. Dimensions, timing and selection
-- are trusted client data, never derived from a player or remote event.
local tracks = {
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
	local total = track.ticks * 3 / 2
	assert(#words == total + 2 and words[1] == "M1", "Unexpected film timeline")
	local size = Vector2.new(track.width, track.width * 9 / 16)
	local small = Vector2.new(size.X / 2, size.Y / 2)
	self.chunks = {}
	for frame = 0, total do
		local n = tonumber(words[frame + 2])
		assert(n and n % 1 == 0 and n >= 0 and n <= 40)
		if frame == 0 or frame > track.ticks or frame % 2 == 1 then
			assert(n > 0)
		end
		self.chunks[frame] = n
	end
	local service = game:GetService("AssetService")
	if not self.mobile then
		local ok, image = pcall(function()
			return service:CreateEditableImage({ Size = size })
		end)
		if ok then
			self.image = image
		end
	end
	if not self.image then
		self.image = assert(service:CreateEditableImage({ Size = small }), "No film texture memory")
		self.mobile = true
	end
	self.size = if self.mobile then small else size
	self.palette = unpackPacket(self, 0, self.chunks[0])
	assert(buffer.len(self.palette) == dictionarySize)
	self.rgba = buffer.create(self.size.X * self.size.Y * 4)
	decode(self, if self.mobile then track.ticks + 1 else 1)
	local poster = self.poster
	local kit = poster.kit
	local root = kit.box(poster.root.Parent, 0, 0, 1, 1, Color3.fromHex("030919"))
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
		self.surround = kit.box(root.Parent, 0, 0, 1, 1, Color3.fromHex("030919"))
		self.surround.Name, self.surround.ZIndex, self.surround.Active = "Veil", 16, false
		self.surround.Visible = false
		self.feather = fadeEdge(picture, 0, 0.89)
		local silver = Color3.fromHex("AACFEE")
		self.leftRule = kit.box(root, 0, 0, 1, 1, silver)
		self.rightRule = kit.box(root, 0, 0, 1, 1, silver)
		fadeEdge(self.leftRule, 180, 0.05)
		fadeEdge(self.rightRule, 0, 0.05)
		self.gem = kit.box(root, 0, 0, 1, 1, Color3.fromHex("E4F4FF"))
		self.gem.AnchorPoint, self.gem.Rotation = Vector2.new(0.5, 0.5), 45
		local function printLabel(name, value, color)
			local label = kit.text(root, 0, 0, 1, 1, value, 26, Color3.fromHex(color), "center", "bold", true)
			label.Name, label.Active, label.ZIndex = name, false, 3
			return kit.fit(label, 8)
		end
		self.by = printLabel("Speaker", self.caption.byline, "8AD6FB")
		self.result = printLabel("Result", self.caption.detail, "F4FBFF")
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

function Motion:advance(dt, rate)
	local take = self.take
	local t = self.elapsed
	if take and not take.closed then
		if take.started then
			local head = take.sound.TimePosition
			take.position = math.max(take.position, head)
			-- TimePosition may update less often than Heartbeat. Interpolate
			-- within one frame only; never accumulate drift over the speech.
			local spoken = Voice.lead + take.position
			t = math.max(t, spoken, math.min(t + dt, spoken + 1 / 48))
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

-- Keep the table's brass edge intact. The picture is never stretched or
-- cropped. Only live shots have a caption column and a table background.
local function layout(self, view, seconds)
	local felt = self.caption and view.felt
	local x, y = if felt then felt.x else 0, if felt then felt.y else 0
	local width, height = if felt then felt.w else view.w, if felt then felt.h else view.h
	local score = if self.caption and seconds >= self.impact then self.caption.score else nil
	if self.left == x and self.top == y and self.width == width and self.height == height and self.score == score then
		return
	end
	self.score = score
	self.left, self.top, self.width, self.height = x, y, width, height
	local pad = if felt then math.clamp(height * 0.026, 4, 10) else 0
	x, y, width, height = x + pad, y + pad, width - pad * 2, height - pad * 2
	local side = self.caption and width / height >= 2.2
	local footer = if self.caption and not side then math.min(77, height * 0.22, width * 0.2) else 0
	local w = math.min(width * (if side then 0.66 else 1), (height - footer) * 16 / 9)
	local h = w * 9 / 16
	local totalW, totalH = if side then math.min(width, h * 3.4) else w, h + footer
	place(self.root, x + (width - totalW) / 2, y + (height - totalH) / 2, totalW, totalH)
	place(self.picture, 0, 0, w, h)
	if self.caption then
		place(self.surround, x, y, width, height)
		self.feather.Rotation = if side then 0 else 90
		local detail = score or self.caption.detail
		local lines = string.split(detail, " · ")
		if side and #lines >= 2 then
			local split = math.ceil(#lines / 2)
			self.result.Text = table.concat(lines, " · ", 1, split) .. "\n" .. table.concat(lines, " · ", split + 1)
		else
			self.result.Text = detail
		end
		local cw, ch = if side then totalW - w else w, if side then h else footer
		local cx, cy = if side then w + cw / 2 else w / 2, if side then h / 2 else h + ch / 2
		local tw = cw * 0.91
		local u = if side then math.min(ch * 0.55, cw * 0.55, 163) else ch
		local function fit(label, n)
			local maximum = math.clamp(math.round(n), 10, 24)
			label:FindFirstChildOfClass("UITextSizeConstraint").MaxTextSize = maximum
			label.TextSize = maximum
		end
		place(self.by, cx - tw / 2, cy - 0.45 * u, tw, u * 0.29)
		place(self.result, cx - tw / 2, cy - 0.025 * u, tw, u * 0.48)
		fit(self.by, math.min(u * 0.215, cw * 0.057))
		fit(self.result, math.min(u * 0.25, cw * 0.074))
		local gap = math.clamp(u * 0.065, 5, 9)
		local length = math.min(tw * 0.31, u * 0.95)
		local mid = math.round(cy - u * 0.094)
		place(self.leftRule, cx - gap - length, mid, length, 1)
		place(self.rightRule, cx + gap, mid, length, 1)
		place(self.gem, cx, mid, gap * 0.66, gap * 0.66)
	end
end

function Motion:draw(view, seconds, low, reduced, scene)
	if not self.root.Parent or seconds >= self.duration then
		return false
	end
	self.low, self.reduced = low or reduced, reduced
	if not reduced and self.image then
		local tick = math.clamp(math.floor(seconds * 48), 0, self.track.ticks - 1)
		local frame = if self.mobile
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
		self.surround.BackgroundTransparency = 0.06 + fade * 0.94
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
