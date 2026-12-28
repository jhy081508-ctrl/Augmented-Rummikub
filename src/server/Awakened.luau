-- Awakened collection (A159-A179, C051-C060): powers that grow, charge up or turn a rival's rack inside out.
-- Defensive and on-hit hooks live in AttackResolver. Never put hidden numbers or tile IDs in public events.
local State = require("./MatchState")
local Attack = require("./AttackResolver")
local Midnight = require("./Midnight")
local Prism = require("./Prism")
local Awakened = {}

local say, claim = Midnight.say, Midnight.claim

-- Tiles played over the whole match to reach level 2, 3, 4 and 5.
local LEVELS = { 6, 14, 24, 36 }
local MANUAL = { A161 = true, A164 = true, A165 = true, A166 = true, A172 = true }

local function level(xp)
	local n = 1
	for _, need in ipairs(LEVELS) do
		if xp >= need then n += 1 end
	end
	return n
end

local function hit(m, p, id, amount, target)
	Attack.resolve(m, p.seat, target or State.getTarget(m, p.seat), amount, {
		sourceId = id,
		isSingleTarget = true,
		fromCommit = true,
	})
end

-- All finishers still consume actual tiles from the pile. The resolver
-- handles immunity, reflection and the per-player result, even on an empty pile.
local function finisher(m, p, id, power, target, pierce, sealTurns)
	local total, hits = 0, 0
	for _, q in ipairs(m.players) do
		if q ~= p and (not target or q == target) then
			local n = Attack.resolve(m, p.seat, q.seat, power, {
				sourceId = id, isSingleTarget = target ~= nil, allowEcho = false,
				unbound = true, pierce = pierce == true, sealTurns = sealTurns, isTranscendent = true,
			})
			if n > 0 then hits += 1 end
			total += n
		end
	end
	return if hits > 0 then hits .. "명 적중 · 총 +" .. total .. "장" else "적중 없음", total
end

local function reward(m, p, id, count)
	local n = State.grantReturn(m, p, count, id, true)
	return if n > 0 then " · 반납 +" .. n else ""
end

local function eclipse(m, p, turns)
	for _, other in ipairs(m.players) do
		if other ~= p then
			other.eclipsed = true
			other.prison = math.max(other.prison, turns or 0)
		end
	end
end

local function normals(m, p)
	local ids = {}
	for _, id in ipairs(p.hand) do
		local t = m.tiles[id]
		if not p.seals[id] and not t.joker and t.n > 0 then table.insert(ids, id) end
	end
	return ids
end

local function isNormal(m, p, id)
	return type(id) == "number" and table.find(normals(m, p), id) ~= nil
end

-- 7 is its own mirror image, so it never counts as a flip.
local function flippable(m, q)
	local ids = {}
	for _, id in ipairs(normals(m, q)) do
		if m.tiles[id].n ~= 7 then table.insert(ids, id) end
	end
	return ids
end

local function reverse(m, p, q)
	local targets = {}
	for _, r in ipairs(if p.combos.C051 then m.players else { q }) do
		if r ~= p and not r.pendingDrawPick and #flippable(m, r) > 0 then table.insert(targets, r) end
	end
	if #targets == 0 and not p.combos.C051 then return "지금은 뒤집을 수 있는 상대 패가 없어요." end
	local landed = false
	local source = if p.combos.C051 then "C051" else "A161"
	local first
	for _, r in ipairs(targets) do
		local ev = { seat = p.seat, to = r.seat, fx = "reverse" }
		first = first or ev
		if Midnight.block(m, r) then
			ev.count = 0
			State.emitAugment(m, "trigger", source, ev)
			continue
		end
		local ids = m.TilePool.shuffle(flippable(m, r), m.rng)
		local count = math.min(if p.combos.C051 then 6 else 4, #ids)
		for i = 1, count do
			local t = m.tiles[ids[i]]
			m.TilePool.convertTile(m.tiles, t.id, 14 - t.n, t.c, false)
		end
		landed = true
		ev.count, ev.text = count, "손패 " .. count .. "장 반전!"
		State.anchor(ev, r.seat, table.move(ids, 1, count, 1, {}))
		State.emitAugment(m, "theft", source, ev)
	end
	if p.combos.C051 then
		eclipse(m, p, 2)
		p.pendingFreeConvert += 3
		if not first then
			first = { seat = p.seat, fx = "reverse", count = 0 }
			State.emitAugment(m, "combo", "C051", first)
		end
		first.domain = true
		first.credits = State.grantReturn(m, p, 3, source, true)
	else
		first.credits = State.grantReturn(m, p, 2, "A161")
	end
	if landed then Midnight.heist(m, p, "A161") end
	return nil
end

-- Recolour one half of a neighbouring pair, so a prepared run falls apart.
local function sever(m, q)
	local pairsFound = {}
	local ids = normals(m, q)
	for _, a in ipairs(ids) do
		for _, b in ipairs(ids) do
			local x, y = m.tiles[a], m.tiles[b]
			if x.c == y.c and y.n == x.n + 1 then table.insert(pairsFound, { a, b }) end
		end
	end
	if #pairsFound == 0 then return false end
	local t = m.tiles[pairsFound[State.rand(m, #pairsFound)][State.rand(m, 2)]]
	m.TilePool.convertTile(m.tiles, t.id, t.n, (t.c + State.rand(m, 3) - 1) % 4 + 1, false)
	return true
end

local function clone(m, p, list)
	if type(list) ~= "table" or #list ~= 2 or list[1] == list[2]
		or not isNormal(m, p, list[1]) or not isNormal(m, p, list[2]) then
		return "서로 다른 일반 패 두 장을 고르세요."
	end
	local n = m.tiles[list[1]].n
	local held = {}
	for _, id in ipairs(normals(m, p)) do
		local t = m.tiles[id]
		if t.n == n then held[t.c] = true end
	end
	local free = {}
	for c = 1, 4 do
		if not held[c] then table.insert(free, c) end
	end
	if #free == 0 then return "그 숫자는 이미 네 색을 모두 가지고 있어요." end
	m.TilePool.convertTile(m.tiles, list[2], n, free[State.rand(m, #free)], false)
	if p.combos.C060 and not p.roundUses.C060 then
		State.recordUsed(p, "C060")
		p.pendingFreeConvert += 3
		say(m, p, "C060", "분신 대열 · 자유 변환 +3" .. reward(m, p, "C060", 2), "combo", nil, "A172")
	else
		say(m, p, "A172", "분신 등장!", "convert")
	end
	return nil
end

function Awakened.isManual(id)
	return MANUAL[id] == true
end

function Awakened.cast(m, p, a, target)
	local id = a.id
	local q = if target then m.players[target] else nil
	if id == "A164" then
		p.domain = true
		say(m, p, id, "다음 기본 턴 제출까지 직접 공격 +1 · 방패와 반사 무시")
		return nil
	elseif id == "A172" then
		return clone(m, p, a.tiles)
	end
	if not q or q == p then return "상대를 선택하세요." end
	if id == "A161" then
		return reverse(m, p, q)
	elseif id == "A165" then
		if p.combos.C055 then
			local slashes, total, available = 0, 0, false
			for _, other in ipairs(m.players) do
				if other == p or other.pendingDrawPick then continue end
				available = true
				if Midnight.block(m, other) then continue end
				local cuts = 0
				for _ = 1, 2 do
					if sever(m, other) then cuts += 1 end
				end
				slashes += cuts
				local _, dealt = finisher(m, p, "C055", 6 + cuts * 2, other, false, 2)
				total += dealt
			end
			if not available then return "상대의 패 탐색이 끝나면 다시 시도하세요." end
			if slashes > 0 then Midnight.heist(m, p, id) end
			if slashes > 0 or total > 0 then State.recordUsed(p, "cutThrough") end
			State.emitAugment(m, "combo", "C055", {
				seat = p.seat, skill = id, cuts = slashes, locked = total,
				text = "절단 " .. slashes .. "곳 · " .. total .. "장 2턴 봉인",
			})
			return nil
		end
		if q.pendingDrawPick then return "상대가 탐색 중이에요. 선택이 끝나면 다시 시도하세요." end
		if Midnight.block(m, q) then return nil end
		local cuts = 0
		for _ = 1, 2 do
			if sever(m, q) then cuts += 1 end
		end
		if cuts == 0 then
			Attack.resolve(m, p.seat, q.seat, 2, { sourceId = id, isSingleTarget = true })
		else
			say(m, p, id, "이어진 패 " .. cuts .. "곳 절단!", "theft", q.seat)
			Midnight.heist(m, p, "A165")
		end
		return nil
	elseif id == "A166" then
		if not isNormal(m, p, a.tile) then return "적을 숫자의 일반 패를 고르세요." end
		p.noteNumber, p.noteTarget = m.tiles[a.tile].n, q.seat
		local ev = { seat = p.seat, to = q.seat, fx = "write", text = "금지된 숫자를 적었다…" }
		State.anchor(ev, p.seat, { a.tile })
		State.emitAugment(m, "luck", id, ev)
		return nil
	end
	return "수동으로 쓸 수 없는 능력이에요."
end

local function grow(m, p, used)
	if not State.hasAugment(p, "A159") then return end
	local before = level(p.hunterXp)
	p.hunterXp += used
	local after = level(p.hunterXp)
	if after > before then
		p.pendingFreeConvert += after - before
		say(m, p, "A159", "레벨 업! Lv." .. after .. " · 자유 변환 +" .. after - before, "convert")
	end
end

local function catalysts(m, p, stats, colors, ranks, pair)
	local n = 0
	for _, count in ipairs(colors) do
		if count > 0 then n += 1 end
	end
	local played = stats.placedCount or stats.usedCount
	if played > 0 and State.hasAugment(p, "A176") then
		State.recordUsed(p, "breaths")
		if p.roundUses.breaths == 2 and claim(m, p, "A176") then State.grantReturn(m, p, 1, "A176") end
	end
	if pair and claim(m, p, "A174") then State.grantReturn(m, p, 1, "A174") end
	if ranks[7] and claim(m, p, "A175") then
		p.pendingFreeConvert += 1
		say(m, p, "A175", "자유 변환 +1", "convert")
	end
	if (stats.handSet or 0) >= 3 and claim(m, p, "A179") then State.grantReturn(m, p, 1, "A179") end
	local function half(id)
		if claim(m, p, id) then
			p.pendingHalfConvert += 1
			say(m, p, id, "반자유 변환 +1", "convert")
		end
	end
	if n >= 3 then half("A173") end
	if (stats.handRun or 0) >= 3 then half("A177") end
	if played == 1 then half("A178") end
end

function Awakened.commit(m, p, stats)
	local ranks, colors, pair = {}, { 0, 0, 0, 0 }, false
	for id in pairs(stats.placedIds or stats.usedIds) do
		local t = m.tiles[id]
		if not t.joker then
			if ranks[t.n] then pair = true end
			ranks[t.n] = true
			colors[t.c] += 1
		end
	end
	-- Rivals' notes spring on every submission.
	for _, q in ipairs(m.players) do
		if q ~= p and (q.noteTarget == p.seat or q.combos.C056) and ranks[q.noteNumber] then
			local n = q.noteNumber
			q.noteNumber, q.noteTarget = nil, nil
			if q.combos.C056 then
				Prism.claim(m, q, "C056", p.seat .. "번이 숨겨 둔 숫자 " .. n .. " 제출", n)
				continue
			end
			State.emitAugment(m, "luck", "A166", {
				seat = q.seat, to = p.seat, fx = "verdict", number = n, text = "적힌 숫자는 " .. n .. "!",
			})
			Attack.resolve(m, q.seat, p.seat, 4, { sourceId = "A166", isSingleTarget = true })
		end
	end
	catalysts(m, p, stats, colors, ranks, pair)
	grow(m, p, stats.usedCount)

	if colors[1] >= 2 and colors[2] >= 2 and claim(m, p, "A163") then
		local strongest = p.combos.C051
		if strongest then eclipse(m, p) end
		for _, q in ipairs(m.players) do
			if q ~= p and (strongest or q.seat == State.getTarget(m, p.seat)) then
				Attack.resolve(m, p.seat, q.seat, if strongest then 8 else 6, {
					sourceId = if strongest then "C051" else "A163",
					isSingleTarget = not strongest,
					fromCommit = true,
					allowEcho = false,
					isTranscendent = true,
					pierce = true,
					unbound = strongest,
				})
			end
		end
	end
	if stats.usedCount >= 3 and claim(m, p, "A159") then
		local lv = level(p.hunterXp)
		if lv == 5 then
			Midnight.sweep(m, p, "A159", 3, false)
		else
			hit(m, p, "A159", math.ceil(lv / 2))
		end
	end
	local army = p.combos.C052
	if army and p.soldiers > 0 then
		-- Measure actual damage once per wave. Every opponent faces the same
		-- army, even if earlier hits have already earned reinforcements.
		State.recordUsed(p, "A160")
		local power = p.soldiers
		local _, total = finisher(m, p, "C052", power)
		local recruited = math.min(12-power, total)
		p.soldiers += recruited
		local credits = State.grantReturn(m, p, math.min(4, math.floor(total/2)), "C052", true)
		local free = if total >= 6 then 2 else 0
		p.pendingFreeConvert += free
		State.emitAugment(m, "combo", "C052", {
			seat=p.seat, fx="attack", power=power, soldiers=p.soldiers, joined=recruited,
			credits=credits, free=free, text="병력 " .. p.soldiers .. "명 · 총 +" .. total .. "장",
		})
	elseif (p.links.C052 or State.hasAugment(p, "A160")) and p.soldiers > 0 and not p.roundUses.A160 then
		State.recordUsed(p, "A160")
		local source = if State.hasAugment(p, "A160") then "A160" else "link:C052"
		Midnight.sweep(m, p, source, p.soldiers, false)
	end
	if stats.usedCount >= 3 and p.ki > 0 then
		local full = p.ki == 3
		local power = p.ki * 2
		local all = p.combos.C053 and (full or not p.roundUses.C053)
		p.ki, p.limitBreak = 0, false
		if all then
			State.recordUsed(p, "C053")
			local surge = if full then 12 else 6
			local _, total = finisher(m, p, "C053", surge, nil, true)
			local credits = State.grantReturn(m, p, if full then 4 else 2, "C053", true)
			local free = if full then 3 else 1
			p.pendingFreeConvert += free
			State.emitAugment(m, "combo", "C053", {
				seat=p.seat, fx="attack", power=surge, credits=credits, free=free,
				text=(if full then "극의" else "반격") .. " · 총 +" .. total .. "장",
			})
		else
			hit(m, p, if State.hasAugment(p, "A167") then "A167" else "link:C053", power)
		end
	end
	if p.combos.C057 then
		p.dance = math.min(3, p.dance + 1)
		State.recordUsed(p, "A168")
		local power = p.dance * 4
		local result = finisher(m, p, "C057", power)
		local free = if (stats.handRun or 0) >= 3 then 2 else 1
		p.pendingFreeConvert += free
		local credits = State.grantReturn(m, p, p.dance, "C057", true)
		State.emitAugment(m, "combo", "C057", {
			seat=p.seat, skill="A168", heat=p.dance, text=result .. " · 변환 +" .. free .. " · 반납 +" .. credits,
		})
	elseif claim(m, p, "A168") then
		p.dance = math.min(3, p.dance + 1)
		hit(m, p, "A168", p.dance)
	end
	local run = stats.handRun or 0
	if run >= 3 and claim(m, p, "A169") then
		if p.combos.C058 and not p.roundUses.C058 then
			State.recordUsed(p, "C058")
			local result = finisher(m, p, "C058", math.min(10, run * 2))
			p.pendingFreeConvert += 2
			say(m, p, "C058", run .. "연속 · " .. result .. " · 변환 +2", "combo", nil, "A169")
		else
			hit(m, p, "A169", math.min(5, run - 2))
		end
	end
	if (stats.placedCount or stats.usedCount) == 1 and State.hasAugment(p, "A170") and not p.roundUses.A170 then
		p.boredom += 1
		if p.combos.C059 then
			claim(m, p, "A170")
			Prism.claim(m, p, "C059", "단 한 장으로 마무리")
		elseif State.rand(m, 100) <= p.boredom * 25 then
			claim(m, p, "A170")
			hit(m, p, "A170", 6)
		else
			say(m, p, "A170", "하암… 다음 확률 " .. (p.boredom + 1) * 25 .. "%", "luck")
		end
	end
	p.domain = false
end

function Awakened.pass(m, p)
	p.dance = 0
	if State.hasAugment(p, "A167") and p.ki < 3 then
		p.ki = if p.combos.C053 then 3 else p.ki + 1
		say(m, p, "A167", "기 " .. p.ki .. "/3 충전")
	end
end

-- Short progress labels for the augment list. The written number is only sent to its owner.
function Awakened.notes(p, own)
	local out = {}
	if State.hasAugment(p, "A159") then
		local lv = level(p.hunterXp)
		out.A159 = "Lv." .. lv .. (if LEVELS[lv] then " " .. p.hunterXp .. "/" .. LEVELS[lv] else " MAX")
	end
	if State.hasAugment(p, "A160") then
		out.A160 = "병사 " .. p.soldiers .. "명"
	end
	-- Only the owner gets progress counters. Never broadcast a hidden mark
	-- through a generic combo label or use it as a spectator's prompt.
	if own then
		local c, used = p.combos, p.roundUses
		if c.C034 then out.C034 = "방어 " .. (used.C034 or 0) .. "/2" end
		if c.C035 then out.C035 = if p.startedSoleLast then "4장 제출 · 2점" else "3장 남기기" end
		if c.C044 then out.C044 = "조커 " .. p.prismJokers .. "/2" end
		if c.C046 then out.C046 = "7 제출 " .. math.min(2, p.prismSevens) .. "/2" end
		if c.C052 then out.C052 = "병력 " .. p.soldiers .. "명" end
		if c.C055 and used.cutThrough then out.C055 = "절단 성공" end
		if c.C056 and p.noteNumber then out.C056 = "기록 " .. p.noteNumber end
		if c.C057 then out.C057 = "화력 " .. math.min(3,p.dance+1)*4 .. "장" end
		if c.C058 and used.C058 then out.C058 = "내 연속 늘리기" end
		if c.C060 and used.C060 then out.C060 = "분신 성공" end
	end
	if own and p.combos.C053 and not p.roundUses.instinct then out.C053 = "회피 대기" end
	if p.limitBreak or (p.combos.C053 and p.ki == 3) then out.C053 = "기 완전 충전" end
	if p.domain then out.A164 = "전개 중" end
	if own and p.noteNumber then out.A166 = p.noteNumber .. "번" end
	if State.hasAugment(p, "A167") then out.A167 = if p.combos.C053 and p.ki > 0 and not p.roundUses.C053 then "전원 방출 준비" else "기 " .. p.ki .. "/3" end
	if State.hasAugment(p, "A170") and not p.roundUses.A170 then
		out.A170 = if p.combos.C059 then "확정" else math.min(100, (p.boredom + 1) * 25) .. "%"
	end
	if State.hasAugment(p, "A171") and not p.roundUses.A171 then out.A171 = "분노 " .. p.rage .. "/5" end
	return out
end

return Awakened
