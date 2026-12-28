-- Studio-only tab. Use the same renderer as the public feed; there is no
-- network handle here and even the five unattached presets have no card ID.
local folder = script.Parent
local Profiles = require(folder:WaitForChild("Profiles"))
local Cutin = require(folder:WaitForChild("Cutin"))
local Gallery = {}

function Gallery.clear(p, keepLine)
	if not keepLine and p.stopLine then
		p.stopLine()
		p.stopLine = nil
	end
	if p.shot then
		p.shot:destroy()
	end
	if p.stopCue then
		p.stopCue()
	end
	p.shot, p.stopCue = nil, nil
end

local function title(p, profile)
	local id = profile.ids[p.move]
	return if id then Profiles.title(p.catalog, id) else "미연결 프리셋"
end

function Gallery.play(p, audition)
	if not game:GetService("RunService"):IsStudio() then
		return
	end
	Gallery.clear(p)
	p.kind, p.elapsed = "one", 0
	local profile = Profiles.order[p.tourIndex or p.index]
	p.shot = Cutin.new(p.runner.pool.layer, p.kit, p.art, profile, {
		title = if p.tourIndex and profile.recipe then Profiles.title(p.catalog, profile.recipe) else title(p, profile),
		byline = profile.name,
		detail = if p.hideArt then "에셋 누락 테스트" else "연출 미리보기",
	}, p.hideArt)
	if audition and p.voice then
		p.stopLine = p.voice:audition(profile.recipe)
	end
	if p.sound and p.audio and p.audio.cutin then
		p.stopCue = p.audio.cutin(profile.sound, if p.stopLine then 0.32 else 0.62, p.rate or 1)
	end
end

function Gallery.step(p, dt, rate)
	if not p.shot then
		return
	end
	p.elapsed += dt * rate
	if p.elapsed >= Profiles.duration then
		Gallery.clear(p, true)
		if p.series then
			p.tourIndex = p.tourIndex % #Profiles.order + 1
			p.series -= 1
			if p.series == 0 then
				p.series, p.tourIndex = nil, nil
			else
				Gallery.play(p)
			end
		elseif p.loop then
			Gallery.play(p)
		end
		if not p.shot then
			p.status.Text = "재생 완료"
			return
		end
	end
	p.shot:draw(p.view, p.elapsed, p.low, p.still or p.kit.reduced)
	p.status.Text = string.format(
		"%02d   %s  ·  %s  ·  %.2f s",
		p.tourIndex or p.index,
		p.shot.profile.name,
		if p.shot.slot then "원화" else "실루엣",
		p.elapsed
	)
end

function Gallery.controls(p, key, nextRow)
	local profile = Profiles.order[p.index]
	local function change()
		p.kind, p.series, p.tourIndex = "one", nil, nil
		p:draw()
	end
	for i, card in ipairs(Profiles.order) do
		key(card.name, (i - 1) % 3, 3, p.index == i, function()
			p.index, p.move = i, 1
			change()
		end)
		if i % 3 == 0 then
			nextRow()
		end
	end
	local line = p.voice and p.voice.clips[profile.recipe]
	key(if #profile.ids > 1 then "기술 변경  ·  " .. title(p, profile) else title(p, profile), 0, 3, false, function()
		if #profile.ids > 1 then
			p.move = p.move % #profile.ids + 1
		end
		change()
	end, if line then 2 else 3)
	if line then
		key(if p.voice.enabled then "대사 듣기" else "음성 꺼짐", 2, 3, false, function()
			if not p.voice.enabled then
				return
			end
			p.loop, p.series, p.tourIndex = false, nil, nil
			Gallery.play(p, true)
			if not p.stopLine then
				p.status.Text = "경기 대사 재생 중"
			end
		end)
	end
	nextRow()
	key("다시 재생", 0, 3, true, function()
		p.series, p.tourIndex = nil, nil
		Gallery.play(p)
	end)
	key("15종 연속", 1, 3, false, function()
		p.loop, p.series, p.tourIndex = false, #Profiles.order, p.index
		Gallery.play(p)
	end)
	key("정지", 2, 3, false, function()
		p.loop, p.series, p.kind, p.tourIndex = false, nil, "stop", nil
		Gallery.clear(p)
		p.status.Text = "정지"
	end)
	nextRow()
	key(if p.hideArt then "원화 복귀" else "누락 테스트", 0, 3, p.hideArt, function()
		p.hideArt = not p.hideArt
		change()
	end)
	key("저사양", 1, 3, p.low, function()
		p.low = not p.low
		change()
	end)
	key("모션 감소", 2, 3, p.still, function()
		p.still = not p.still
		change()
	end)
	nextRow()
	key(if p.sound then "효과음 켬" else "효과음 끔", 0, 3, p.sound, function()
		p.sound = not p.sound
		change()
	end)
	key(if p.loop then "반복 켬" else "반복 끔", 1, 3, p.loop, function()
		p.loop = not p.loop
		change()
	end)
	key(p.speedLabel, 2, 3, false, function()
		p:cycleSpeed()
		change()
	end)
	nextRow()
end

return Gallery
