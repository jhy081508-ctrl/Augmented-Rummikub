-- The catalogue is available to every player, including on touch devices.
-- A local proof is never enqueued on the match controller or its voice budget.
local Reveal = require(script.Parent:WaitForChild("Reveal"))
local Profiles = require(script.Parent:WaitForChild("Profiles"))
local Motion = require(script.Parent:WaitForChild("Motion"))
local Folio = {}
Folio.__index = Folio

function Folio.new(parent, kit, art, catalog, audio, voice)
	return setmetatable({ parent = parent, kit = kit, art = art, catalog = catalog, audio = audio, voice = voice }, Folio)
end

function Folio:clear()
	if self.stopCue then
		self.stopCue()
	end
	if self.shot then
		self.shot:destroy()
	end
	if self.view then
		self.view:Destroy()
	end
	self.view, self.shot, self.stopCue, self.photo = nil, nil, nil, nil
	self.quality, self.elapsed = nil, nil
end

function Folio:close()
	self:clear()
	if self.panel then
		self.panel:Destroy()
	end
	self.panel, self.recipe, self.profile = nil, nil, nil
end

local labels = {
	full = "원화",
	album = "미리보기",
	loading = "원화 불러오는 중",
	failed = "원화 로드 실패  ·  다시 시도",
	none = "전용 문장",
}

local function state(self)
	return self.profile and self.art.portraitState(self.profile.key) or "none"
end

local function drawPhoto(self, quality)
	local v, iw, ih = self.art.portrait(self.view, self.profile.key)
	if not v then
		return false
	end
	local w, h = self.size.w, self.size.h
	local scale = math.min(w / iw, h / ih, 1 / self.size.pixelScale)
	v.Size = UDim2.fromOffset(iw * scale, ih * scale)
	v.Position = UDim2.fromOffset((w - iw * scale) * 0.5, (h - ih * scale) * 0.5)
	self.photo = v
	self.quality = quality
	return true
end

function Folio:step(dt)
	if not self.panel then
		return
	end
	local quality = state(self)
	if self.quality == "full" and quality == "album" then
		quality = "full"
	end
	local motion = self.elapsed
	local changed = self.quality ~= quality
	if changed then
		self.info.Text = if self.profile and quality == "none"
			then "원화 미포함 · 전용 문장"
			else labels[quality]
		if self.expand then
			local face = quality == "album" or quality == "full"
			self.expand.Text = if face and self.original
				then "카드 보기"
				elseif quality == "failed" then "다시 시도"
				else "원화 크게"
		end
	end
	if not changed and not motion then
		return
	end
	if self.original and (quality == "album" or quality == "full") and changed then
		self:clear()
		self.view = self.kit.box(self.panel, 0, self.head, self.size.w, self.size.h, nil)
		if drawPhoto(self, quality) then
			return
		end
		self.original = false
		self.shot = Reveal.new(self.view, self.kit, self.art, self.catalog, self.recipe, "")
	end
	self.quality = quality
	if not self.shot then
		return
	end
	if motion then
		motion = if self.shot.motion then self.shot:advance(dt, 1) else motion + dt
		if motion >= self.shot.duration then
			if self.stopCue then
				self.stopCue()
			end
			if self.shot.motion then
				self.shot = self.shot:finish()
			end
			motion, self.stopCue = nil, nil
		end
		self.elapsed = motion
	end
	self.shot:draw(self.size, motion or Reveal.hold, self.low, self.kit.reduced or not motion)
end

function Folio:show(original, play)
	self:clear()
	self.original = original
	local group = self.profile and self.profile.key
	if group then
		self.art.preparePortrait(group, true)
	end
	self.view = self.kit.box(self.panel, 0, self.head, self.size.w, self.size.h, nil)
	self.shot = Reveal.new(self.view, self.kit, self.art, self.catalog, self.recipe, "")
	if play then
		self.original, self.elapsed = false, 0
		self.shot = Motion.wrap(self.shot, nil, self.low)
		if self.shot.motion then
			self.shot:start(self.voice, self.audio, true)
		else
			self.stopCue = self.shot:sound(self.audio, 1, self.kit.reduced)
		end
	end
	self:step(0)
end

-- A new snapshot rebuilds the list behind this panel. Preserve the poster
-- and its playhead across those updates. Reflow only when geometry changes.
function Folio:resize(x, y, w, h)
	if not self.recipe or (self.x == x and self.y == y and self.w == w and self.h == h and self.panel) then
		return
	end
	local k = self.kit
	-- Reparent an in-flight film across a rotation so the audio channel,
	-- texture, and exact frame survive rebuilding just the panel controls.
	local keep = self.shot and self.shot.motion and self.elapsed
	if keep then self.view.Parent = nil else self:clear() end
	if self.panel then
		self.panel:Destroy()
	end
	self.x, self.y, self.w, self.h = x, y, w, h
	local head = math.clamp(math.floor(h * 0.13), 48, 66)
	local foot = math.clamp(math.floor(h * 0.136), 55, 76)
	local panel = k.box(self.parent, x, y, w, h, k.c.deep, 10)
	panel.Active, panel.Name, panel.ZIndex = true, "RecipeProof", 63
	self.panel, self.head = panel, head
	local scale = self.parent:FindFirstChildOfClass("UIScale")
	self.size = { w = w, h = h - head - foot, framed = true, pixelScale = if scale then scale.Scale else 1 }
	local bw = math.clamp(w * 0.18, 68, 120)
	k.fit(k.text(panel, 17, 4, w - bw - 37, head - 8, self.recipe.name, 22, k.c.white, nil, "display"), 10)
	k.button(panel, w - bw - 10, 6, bw, head - 12, "닫기", "secondary", function()
		self:close()
	end, 16)
	local fw = math.min(175, w * 0.298)
	local function action(px, style, callback)
		local b, face, palette, fh = k.cap(panel, px, h - foot + 7, fw, foot - 14, style, callback, "Illustration")
		local label = k.fit(k.text(face, 4, 0, fw - 8, fh, "", 17, palette[4], "center"), 10)
		return label
	end
	self.expand = nil
	local available = state(self) ~= "none"
	local ix = w - 10 - fw
	action(ix, "primary", function()
		self:show(false, true)
	end).Text = "연출 재생"
	if available then
		ix -= fw + 7
		self.expand = action(ix, "secondary", function()
			self:show(not self.original or state(self) == "failed", false)
		end)
	end
	self.info = k.fit(k.text(panel, 14, h - foot, ix - 24, foot, "", 15, k.c.sub, nil, "bold", true), 9)
	if keep then
		self.view.Position = UDim2.fromOffset(0, head)
		self.view.Size = UDim2.fromOffset(w, self.size.h)
		self.view.Parent = panel
		self.quality = nil
		self:step(0)
	else
		self:show(self.original, false)
	end
end

function Folio:open(recipe, x, y, w, h, low)
	self:close()
	self.recipe, self.low, self.original = recipe, low, false
	self.profile = Profiles.byId[recipe.id]
	self:resize(x, y, w, h)
end

return Folio
