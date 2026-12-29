-- Studio-only tab. Use the same renderer as the public feed; there is no
-- network handle here and even the five unattached presets have no card ID.
local folder = script.Parent
local Profiles = require(folder:WaitForChild("Profiles"))
local Cutin = require(folder:WaitForChild("Cutin"))
local Reveal = require(folder:WaitForChild("Reveal"))
local Motion = require(script.Parent:WaitForChild("Motion"))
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
	p.shot, p.stopCue, p.held, p.frozen, p.take = nil, nil, nil, nil, nil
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
	local def = profile.recipe and p.catalog.comboById[profile.recipe]
	if def and (p.move == 1 or p.tourIndex) then
		p.shot = Reveal.new(p.runner.pool.layer, p.kit, p.art, p.catalog, def, profile.name, p.hideArt)
	else
		p.shot = Cutin.new(p.runner.pool.layer, p.kit, p.art, profile, {
			title = title(p, profile),
			byline = profile.name,
			detail = if p.hideArt then "에셋 누락 테스트" else "연출 미리보기",
		}, p.hideArt)
	end
	if not (p.still or p.kit.reduced) and (p.move == 1 or p.tourIndex or profile.ids[p.move] == "A164") then
		p.shot = Motion.wrap(p.shot, nil, p.low)
	end
	if p.shot.motion then
		p.shot:start(if audition then p.voice else nil, if p.sound then p.audio else nil, true)
		p.take = p.shot.take
		return
	end
	if audition and p.voice then
		p.stopLine, p.take = p.voice:audition(profile.recipe)
		p.shot.take = p.take
	end
	if not p.take and p.sound and p.audio and p.audio.cutin then
		if p.shot.sound then
			p.stopCue = p.shot:sound(p.audio, p.rate, p.still or p.kit.reduced)
		else
			p.stopCue = p.audio.cutin(profile.sound, 0.62, p.rate or 1)
		end
	end
end

function Gallery.step(p, dt, rate)
	if not p.shot then
		return
	end
	local duration = p.shot.duration or Profiles.duration
	if not p.held then
		if p.shot.motion then
			p.elapsed = p.shot:advance(dt, rate)
		elseif p.take then
			local position, strike = p.take:step(dt, duration, p.shot.impact or Profiles.impact)
			p.elapsed = position
			if strike and p.sound and p.audio and p.audio.cutin then
				p.stopCue = p.audio.cutin(p.shot.profile.sound, 0.26, 1, nil, true)
			end
		else
			p.elapsed += dt * rate
		end
	end
	if p.elapsed >= duration and not p.held then
		if p.series then
			p.series -= 1
			if p.series > 0 then
				p.tourIndex = p.tourIndex % #Profiles.order + 1
				Gallery.play(p)
			else
				p.series, p.tourIndex = nil, nil
			end
		elseif p.loop then
			Gallery.play(p)
		end
		if p.elapsed >= duration then
			-- Finishing never returns to a blank board. Keep the illustrated
			-- pose until the user changes selection, presses Stop or exits.
			p.held = true
			if p.shot.motion then
				p.shot, p.take = p.shot:finish(), nil
			end
			if p.stopCue then
				p.stopCue()
				p.stopCue = nil
			end
		end
	end
	local quality = if p.hideArt then "none" else p.art.portraitState(p.shot.profile.key)
	if p.held and p.frozen == quality then
		return
	end
	local t = if p.held then p.shot.hold or 0.98 else p.elapsed
	p.shot:draw(p.view, t, p.low, p.held or p.still or p.kit.reduced)
	local label = if p.shot.motion and not p.held and p.shot.image then "모션 원화" elseif quality == "full"
		then "원화"
		elseif quality == "album" then "미리보기"
		elseif quality == "loading" then "불러오는 중"
		elseif quality == "failed" then "로드 실패 · 다시 재생"
		elseif p.hideArt then "누락 테스트"
		else "원화 미포함"
	if p.held then
		p.frozen = quality
	end
	p.status.Text = string.format(
		"%s  ·  %s  ·  %s",
		p.shot.profile.name,
		label,
		if p.held then "정지 화면" else string.format("%.2f s", if p.take then p.take.position else p.elapsed)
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
		end, 1, card)
		if i % 3 == 0 or i == #Profiles.order then
			nextRow()
		end
	end
	local line = p.voice and p.voice.clips[profile.recipe]
	key(
		if #profile.ids > 1 then "기술 변경  ·  " .. title(p, profile) else title(p, profile),
		0,
		3,
		false,
		function()
			if #profile.ids > 1 then
				p.move = p.move % #profile.ids + 1
			end
			change()
		end,
		if line then 2 else 3
	)
	if line then
		key(if p.voice.enabled then "대사 듣기" else "음성 꺼짐", 2, 3, false, function()
			if not p.voice.enabled then
				return
			end
			p.loop, p.series, p.tourIndex = false, nil, nil
			Gallery.play(p, true)
			if not p.stopLine and not p.take then
				p.status.Text = "경기 대사 재생 중"
			end
		end)
	end
	nextRow()
	key("다시 재생", 0, 3, true, function()
		p.series, p.tourIndex = nil, nil
		if not p.hideArt then
			p.art.preparePortrait(profile.key, true)
		end
		Gallery.play(p)
	end)
	key(#Profiles.order .. "종 연속", 1, 3, false, function()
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
