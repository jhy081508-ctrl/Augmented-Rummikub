-- Resolve the technique once for subtitles, the highlighted medal and voice.
-- Only public outcomes enter the caption (never inspect a hand for a result).
local Cues = {}

local techniques = {
	C051 = { reverse = "A161", attack = "A163" },
	C052 = { attack = "A160" },
	C053 = { charge = "A171", attack = "A167" },
}

function Cues.skill(id, mode)
	if mode == "unlock" or mode == "acquire" then
		return nil
	end
	local modes = techniques[id]
	return if modes then modes[mode] else id
end

function Cues.result(job)
	if job.mode == "charge" then
		return (if job.dodge then "회피 " .. job.dodge .. "장 · 완전 충전" else "기 완전 충전  ·  3 / 3")
			.. (if (job.jokers or 0) > 0 then "  ·  조커 +" .. job.jokers else "")
	end
	if job.mode ~= "attack" and job.mode ~= "reverse" then
		return nil
	end
	local sum, hits = 0, 0
	local reverse = job.mode == "reverse"
	for _, target in ipairs(job.targets) do
		local n = (if reverse then target.count else target.amount) or 0
		sum += n
		if n > 0 then
			hits += 1
		end
	end
	if #job.targets == 0 and not job.domain then
		return nil
	end
	local line = if hits == 0
		then "적중 없음"
		elseif reverse then hits .. "명  ·  " .. sum .. "장 반전"
		else hits .. "명 적중  ·  총 +" .. sum .. "장"
	if reverse and (job.credits or 0) > 0 then
		line ..= "  ·  반납 +" .. job.credits
	end
	if job.domain then
		line = "반전 " .. sum .. "장 · 전원 2턴 봉인 · 변환 +3 · 반납 +" .. (job.credits or 0)
	elseif job.id == "C051" then
		line ..= "  ·  암흑"
	elseif job.soldiers or job.free then
		line = (if job.soldiers then "병력 " .. job.soldiers .. " · " else "") .. "총 +" .. sum .. "장"
			.. " · 변환 +" .. (job.free or 0) .. " · 반납 +" .. (job.credits or 0)
	end
	return line
end

-- Some effects belong to the complete recipe, rather than a single component.
-- A server supplied skill (e.g. the particular theft or mirror) takes priority.
local component = {
	C025 = "A043",
	C027 = "A063",
	C036 = "A010",
	C038 = "A060",
	C046 = "A139",
	C047 = "A145",
	C048 = "A150",
	C049 = "A151",
	C050 = "A152",
	C051 = "A163",
	C052 = "A160",
	C053 = "A167",
	C055 = "A165",
	C056 = "A166",
	C057 = "A168",
	C058 = "A169",
	C059 = "A170",
	C060 = "A172",
}
local combined = {
	C029 = "자유 변환",
	C034 = "공격 무효",
	C035 = "역전 승리",
	C037 = "조커 소환",
	C039 = "경매장 개방",
	C040 = "즉시 승리",
	C044 = "예지",
	C045 = "합동 강탈",
}

function Cues.legacy(ev, catalog)
	if ev.kind == "collab_unlock" then
		return nil, nil
	end
	local id = ev.skill or component[ev.source]
	if ev.source == "C038" then return id, "시간 역행" end
	if ev.kind == "convert" and not ev.skill then
		return nil, "자유 변환"
	end
	if ev.source == "C034" and ev.kind == "effect" then
		return nil, "시작 패 반납"
	end
	if ev.source == "C037" and ev.kind == "effect" then
		return nil, "선택 반납"
	end
	local def = id and catalog.byId[id]
	return id, if def then def.name else combined[ev.source]
end

-- A single command can fire several recipes. Keep one headline per
-- recipe/actor, with the tile totals that actually survived mitigation.
local sweeps =
	{ C036 = true, C045 = true, C046 = true, C047 = true, C049 = true, C050 = true }

function Cues.headline(batch, catalog, players, shown, round)
	local entries, byKey, damage = {}, {}, {}
	for _, ev in ipairs(batch) do
		local actor = if ev.kind == "attack" then ev.from else ev.seat
		if ev.kind == "attack" and ev.source and actor then
			local source = ev.source
			local key = source .. "_" .. actor
			local hits = damage[key] or { tiles = 0, seats = 0 }
			hits.tiles += ev.amount or 0
			if (ev.amount or 0) > 0 then
				hits.seats += 1
			end
			damage[key] = hits
		end
		if ev.source == "C038" and ev.kind == "effect" then continue end
		if not actor or not ev.isCollab or ev.kind == "trigger" or not catalog.comboById[ev.source] then
			continue
		end
		local key = ev.source .. "_" .. actor
		local unlock = ev.kind == "collab_unlock"
		if not unlock and ev.kind ~= "combo" and shown[key] == round then
			continue
		end
		local weight = (ev.tier or 1) * 10 + (if unlock then 9 elseif ev.kind == "combo" then 7 else 1)
		local item = byKey[key]
		if not item then
			item = { key = key, actor = actor, weight = -1, index = #entries + 1 }
			byKey[key] = item
			table.insert(entries, item)
		end
		if weight > item.weight then
			item.ev, item.weight = ev, weight
		end
	end
	if #entries == 0 then
		return nil
	end
	table.sort(entries, function(a, b)
		if a.weight ~= b.weight then
			return a.weight > b.weight
		end
		return a.index < b.index
	end)
	local best = table.clone(entries[1].ev)
	best.trail, best.cues = {}, {}
	for i, item in ipairs(entries) do
		local ev = item.ev
		table.insert(best.cues, { source = ev.source, kind = ev.kind })
		local isUnlock = ev.kind == "collab_unlock"
		if not isUnlock then
			shown[item.key] = round
		end
		local _, tech = Cues.legacy(ev, catalog)
		local recipe = catalog.comboById[ev.source]
		local player = players[item.actor]
		local hits = damage[item.key]
		local result
		if not isUnlock and sweeps[ev.source] then
			result = if hits then hits.seats .. "명 적중 · 총 +" .. hits.tiles .. "장" else "적중 없음"
		end
		if i > 1 then
			local caption = (if player then player.name .. "  ·  " else "") .. recipe.name
			caption ..= "  /  " .. (if isUnlock then "완성" else tech or "발동")
			if result then
				caption ..= "  ·  " .. result
			end
			table.insert(best.trail, caption)
		elseif result then
			-- Preserve non-damage rewards without claiming attempted damage landed.
			local rewards = {}
			for section in string.gmatch(ev.text or "", "[^·]+") do
				local part = string.match(section, "^%s*(.-)%s*$")
				if
					part ~= ""
					and part ~= recipe.name
					and not string.find(part, "전원")
					and not string.find(part, "공격")
				then
					table.insert(rewards, part)
				end
			end
			table.insert(rewards, result)
			best.text = table.concat(rewards, "  ·  ")
		end
	end
	return best, entries[1].ev
end

return Cues
