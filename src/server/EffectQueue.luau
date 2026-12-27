-- RUMMY CHAOS EffectQueue: deterministic ID-ordered execution of augments & collabs.
-- Zero Roblox globals.

local MatchState = require("./MatchState")
local AttackResolver = require("./AttackResolver")

local Midnight = require("./Midnight")
local Awakened = require("./Awakened")
local EffectQueue = {}

local VAULT_PAYOUT = { 2, 5, 9, 14 }

local function markR1(m, p)
	if m.round == 1 then
		p.stats.round1Triggers += 1
	end
end

local function jokerize(m, p, count, source)
	local ids = m.TilePool.jokerizeRandom(m.tiles, p.hand, count, m.rng)
	if #ids > 0 then
		MatchState.addEvent(m, "joker", { seat = p.seat, source = source, count = #ids, text = "조커화 +" .. #ids })
	end
	return #ids
end

local function gainGold(m, p, amount, source)
	local gained = MatchState.addGold(m, p, amount)
	if gained > 0 then
		MatchState.addEvent(m, "gold", { seat = p.seat, source = source, amount = gained, text = "+" .. gained .. "G" })
	end
	return gained
end

local function allOpponents(m, selfSeat)
	local list = {}
	for _, p in ipairs(m.players) do
		if p.seat ~= selfSeat then
			table.insert(list, p.seat)
		end
	end
	return list
end

local function penaltySelfDraw(m, p, count, source)
	local drawn = m.TilePool.draw(m.pile, count)
	for _, id in ipairs(drawn) do
		table.insert(p.hand, id)
	end
	if #drawn > 0 then
		if source == "A065" then
			p.lastAttackAddedIds = table.clone(drawn)
		end
		MatchState.addEvent(m, "attack", { seat = p.seat, source = source, amount = #drawn, text = "실패 +" .. #drawn .. "장" })
	end
	return #drawn
end

function EffectQueue.onRoundStart(m:MatchState.RoundState)
	local C = m.C
	m.round += 1
	m.stats.rounds += 1
	if m.round > 1 then
		m.first = (m.first % #m.players) + 1
	end
	m.pile = m.TilePool.resetRound(m.tiles, m.rng)
	m.board = {}
	m.active = m.first
	m.turn = 0
	m.isExtraTurn = false
	m.emptyPasses = 0
	m.cycleRound = 1
	m.baseTurnsInCycle = 0
	m.roundStartLeader = MatchState.overallLeader(m)
	local maxVP = MatchState.maxVP(m)
	local soleLast = MatchState.soleLowestSeat(m)

	for _, p in ipairs(m.players) do
		MatchState.resetPlayerRound(p)
		p.startedSoleLast = (soleLast == p.seat)
		local dealt = m.TilePool.draw(m.pile, C.opening)
		for _, id in ipairs(dealt) do
			table.insert(p.hand, id)
		end
	end

	-- Apply round-start augments & carryover bonuses.
	for _, p in ipairs(m.players) do
		-- A068 운명의 상자: temporary Gold augment from starter pool without instant reward (no collab credit).
		if p.owned.A068 then
			local pool = {}
			for _, tid in ipairs(C.tempBoxPool) do
				if not p.owned[tid] then
					table.insert(pool, tid)
				end
			end
			if #pool > 0 then
				p.tempAugment = pool[MatchState.rand(m, #pool)]
				markR1(m, p)
				MatchState.addEvent(m, "effect", { seat = p.seat, source = "A068", text = "운명의 상자: " .. C.byId[p.tempAugment].name })
			end
		end

		-- C004 and C022 upgrade the same opening effect. Only the top tier applies.
		if MatchState.hasAugment(p, "A013") then
			local source = if MatchState.hasCollab(p, "C022") then "C022" elseif MatchState.hasCollab(p, "C004") then "C004" else "A013"
			local count = if source == "C022" then 4 elseif source == "C004" then 2 else 1
			jokerize(m, p, count, source)
			markR1(m, p)
		end

		-- Carryover bonus jokers (A032 재도전).
		if p.nextRoundBonusJoker > 0 then
			jokerize(m, p, p.nextRoundBonusJoker, "carryover")
			p.nextRoundBonusJoker = 0
		end

		-- A034 최후의 희망: trailing leader by >= 1 VP.
		if MatchState.hasAugment(p, "A034") and (maxVP - p.vp) >= 1 then
			jokerize(m, p, 1, "A034")
			markR1(m, p)
		end

		-- A040 역전의 계약: trailing leader by >= 2 VP, match once.
		if MatchState.hasAugment(p, "A040") and (maxVP - p.vp) >= 2 and not p.matchCounts.A040_used then
			p.matchCounts.A040_used = 1
			jokerize(m, p, 2, "A040")
			p.pendingFreeConvert += 1
			markR1(m, p)
		end

		-- A079 대연금술: up to 2 half-conversions usable right away (even before first turn).
		if MatchState.hasAugment(p, "A079") then
			p.pendingHalfConvert += 2
			markR1(m, p)
			MatchState.emitAugment(m, "convert", "A079", { seat = p.seat, text = "반자유 변환권 +2 지급" })
		end

		-- A105 전술 보급상: +2G every round start.
		if MatchState.hasAugment(p, "A105") then
			gainGold(m, p, 2, "A105")
			markR1(m, p)
		end

		-- Collabs that start every round with free conversions.
		for cid, count in pairs({ C022 = 3, C029 = 4, C044 = 3 }) do
			if MatchState.hasCollab(p, cid) then
				p.pendingFreeConvert += count
				markR1(m, p)
				MatchState.emitAugment(m, "convert", cid, { seat = p.seat, text = "자유 변환권 +" .. count })
			end
		end

		-- C034 신성한 방벽: two tiles fewer.
		if MatchState.hasCollab(p, "C034") then
			MatchState.grantReturn(m, p, 2, "C034")
		end
		Midnight.deal(m, p)
	end

	MatchState.logHistory(m, string.format("판 %d 시작 (선공 %d번)", m.round, m.first))
end

function EffectQueue.onBaseTurnStart(m:MatchState.RoundState, seat, now)
	local p = m.players[seat]
	local C = m.C
	-- Promote pending conversion rights.
	if p.nextTurnFreeConvert > 0 then
		p.pendingFreeConvert += p.nextTurnFreeConvert
		p.nextTurnFreeConvert = 0
	end
	if p.nextTurnHalfConvert > 0 then
		p.pendingHalfConvert += p.nextTurnHalfConvert
		p.nextTurnHalfConvert = 0
	end

	-- The same time budget applies regardless of build.
	local dur = C.turnSeconds

	Midnight.beginTurn(m, p)
	-- C037 광대의 신
	if MatchState.hasCollab(p, "C037") then
		jokerize(m, p, 1, "C037")
		MatchState.grantReturn(m, p, 1, "C037")
	end

	m.isExtraTurn = false
	m.turnStartTime = now
	m.deadline = now + dur
	MatchState.snapshotTurnStart(m, p)
	return dur
end

function EffectQueue.onExtraTurnStart(m:MatchState.RoundState, seat, now)
	local p = m.players[seat]
	-- C026 시간 폭주
	if MatchState.hasCollab(p, "C026") then
		MatchState.grantReturn(m, p, 2, "C026")
	end
	m.isExtraTurn = true
	m.turnStartTime = now
	m.deadline = now + m.C.extraTurnSeconds
	MatchState.snapshotTurnStart(m, p)
	return m.C.extraTurnSeconds
end

local function isNormalInHand(m, p, tileId)
	if type(tileId) ~= "number" or not table.find(p.hand, tileId) then
		return false
	end
	local t = m.tiles[tileId]
	return t ~= nil and not t.joker and t.n ~= 0
end

local function isJokerInHand(m, p, tileId)
	if type(tileId) ~= "number" or not table.find(p.hand, tileId) then
		return false
	end
	local t = m.tiles[tileId]
	return t ~= nil and (t.joker or t.n == 0)
end

local function validColor(c)
	return type(c) == "number" and c >= 1 and c <= 4 and c % 1 == 0
end

local function validNum(n)
	return type(n) == "number" and n >= 1 and n <= 13 and n % 1 == 0
end

local function distinctIds(list)
	local seen = {}
	for _, id in ipairs(list) do
		if seen[id] then return false end
		seen[id] = true
	end
	return true
end

-- One purchase per round. Only the server chooses the price. Ordinary
-- conversion credits and shop counters stay independent of the vault.
function EffectQueue.openVault(m, p, action)
	local mode, tid = action.mode, action.tile
	local price = m.C.vaultPrices[mode]
	if not price or p.vaultUsed or p.pendingDrawPick then return "지금은 금고를 열 수 없어요." end
	if p.seat == m.active and (m.isExtraTurn or p.turnEdited or p.retryActive) then
		return "기본 턴에 금고를 열어 주세요."
	end
	if p.gold < price then return "골드가 부족해요." end
	if not isNormalInHand(m,p,tid) then return "손에 있는 일반 패를 선택하세요." end
	local label
	if mode == "polish" then
		local tile = m.tiles[tid]
		local n = if action.number == nil then tile.n else action.number
		local c = if action.color == nil then tile.c else action.color
		if not validNum(n) or not validColor(c) or (n == tile.n) == (c == tile.c) then
			return "숫자 또는 색 하나를 바꿔 주세요."
		end
		m.TilePool.convertTile(m.tiles,tid,n,c,false)
		label = "반자유 변환"
	elseif mode == "discard" then
		local err = MatchState.returnChosen(m,p,{tid},1,"vault")
		if err then return err end
		label = "선택 반납"
	elseif mode == "wild" then
		m.TilePool.convertTile(m.tiles,tid,0,0,true)
		label = "황금 조커"
	else
		return "금고 선택을 확인해 주세요."
	end
	p.gold -= price
	p.vaultUsed = true
	if mode ~= "discard" then m.revision += 1 end
	local msg = label.." · 금고 -"..price.."G"
	MatchState.addEvent(m,if mode=="wild" then "joker" else "effect",{seat=p.seat,source="vault",text=msg})
	MatchState.logHistory(m,p.seat.."번 "..msg)
	Midnight.onSpend(m,p)
	return nil
end

function EffectQueue.executeConvert(m:MatchState.RoundState, seat, action)
	local p = m.players[seat]
	if m.phase ~= "turn" then
		return "진행 중인 판에서만 변환권을 쓸 수 있어요."
	end
	if seat == m.active and (m.isExtraTurn or p.turnEdited) then
		return "내 차례에서는 타일을 움직이기 전 기본 턴에만 변환권을 쓸 수 있어요."
	end
	local mode = action.mode -- "free" or "half"
	local tid = action.tile
	if not isNormalInHand(m, p, tid) then
		return "손패의 일반 타일만 변환할 수 있어요."
	end
	local t = m.tiles[tid]
	if mode == "free" then
		if p.pendingFreeConvert <= 0 then
			return "사용 가능한 자유 변환권이 없어요."
		end
		if not validNum(action.number) or not validColor(action.color) then
			return "바꿀 숫자와 색을 올바르게 지정하세요."
		end
		m.TilePool.convertTile(m.tiles, tid, action.number, action.color, false)
		p.pendingFreeConvert -= 1
	elseif mode == "half" then
		if p.pendingHalfConvert <= 0 then
			return "사용 가능한 변환권이 없어요."
		end
		local changeN = action.number ~= nil and action.number ~= t.n
		local changeC = action.color ~= nil and action.color ~= t.c
		if changeN and changeC then
			return "숫자 또는 색 중 하나만 바꿀 수 있어요."
		end
		local newN = if action.number ~= nil then action.number else t.n
		local newC = if action.color ~= nil then action.color else t.c
		if not validNum(newN) or not validColor(newC) then
			return "변경 값이 올바르지 않아요."
		end
		m.TilePool.convertTile(m.tiles, tid, newN, newC, false)
		p.pendingHalfConvert -= 1
	else
		return "변환 유형이 올바르지 않아요."
	end
	MatchState.addEvent(m, "convert", { seat = seat, source = "convert", tile = tid, text = "타일 변환 완료" })
	return nil
end

function EffectQueue.openTilePick(m:MatchState.RoundState, p, opts): (boolean, string?)
	if p.pendingDrawPick then return false, "이미 선택 중이에요." end
	local count = math.max(1, opts.count or 3)
	if #m.pile == 0 then
		return false, "더미에 남은 타일이 없어요."
	end
	local picked = {}
	if opts.colorFilter then
		local kept = {}
		for i = #m.pile, 1, -1 do
			local tid = m.pile[i]
			local t = m.tiles[tid]
			if #picked < count and t and not t.joker and t.n ~= 0 and t.c == opts.colorFilter then
				table.insert(picked, tid)
			else
				table.insert(kept, tid)
			end
		end
		-- Restore pile order for remaining tiles
		table.clear(m.pile)
		for i = #kept, 1, -1 do
			table.insert(m.pile, kept[i])
		end
		if #picked < count and #m.pile > 0 then
			local extra = m.TilePool.draw(m.pile, count - #picked)
			for _, tid in ipairs(extra) do
				table.insert(picked, tid)
			end
		end
	else
		picked = m.TilePool.draw(m.pile, count)
	end
	if #picked == 0 then
		return false, "더미에 남은 타일이 없어요."
	end

	-- A104 예언자의 조커 (first ordinary reveal) / C044 전지전능의 눈 (always) / C041 완벽한 예지 (draws, round 3)
	local hasJokerAlready = false
	for _, tid in ipairs(picked) do
		local t = m.tiles[tid]
		if t and (t.joker or t.n == 0) then
			hasJokerAlready = true
			break
		end
	end
	local tempJokerOrig = nil
	if not hasJokerAlready then
		local triggered = nil
		if MatchState.hasCollab(p, "C044") then
			triggered = "C044"
		elseif opts.source == "C041" and (p.roundUses.C041 or 0) < 3 then
			MatchState.recordUsed(p, "C041")
			triggered = "C041"
		elseif MatchState.hasAugment(p, "A104") and not p.roundUses.A104 then
			MatchState.recordUsed(p, "A104")
			triggered = "A104"
		end
		if triggered then
			local jIdx = MatchState.rand(m, #picked)
			local jid = picked[jIdx]
			local jt = m.tiles[jid]
			tempJokerOrig = { id = jid, n = jt.n, c = jt.c, joker = jt.joker, converted = jt.converted }
			m.TilePool.convertTile(m.tiles, jid, 0, 0, true)
			markR1(m, p)
			MatchState.emitAugment(m, "joker", triggered, { seat = p.seat, count = 1, text = "탐색 선택지 조커 출현!" })
		end
	end

	p.pendingDrawPick = picked
	p.pendingDrawPickMeta = {
		source = opts.source or "scry",
		title = opts.title or "패 탐색: 원하는 1장을 선택하세요",
		endTurn = opts.endTurn == true,
		replaceHandId = opts.replaceHandId,
		bonusFreeConvert = opts.bonusFreeConvert or 0,
		tempJokerOrig = tempJokerOrig,
	}
	m.revision += 1
	return true, nil
end

function EffectQueue.resolveTilePick(m:MatchState.RoundState, p, idx)
	if not p.pendingDrawPick or #p.pendingDrawPick == 0 or type(idx) ~= "number" or idx % 1 ~= 0 or not p.pendingDrawPick[idx] then
		return nil, nil
	end
	local pickIdx = idx
	local chosen = p.pendingDrawPick[pickIdx]
	local meta = p.pendingDrawPickMeta or {}

	for k, tid in ipairs(p.pendingDrawPick) do
		if k ~= pickIdx then
			-- Revert temporary A104/C044 joker if player picked a different tile!
			if meta.tempJokerOrig and meta.tempJokerOrig.id == tid then
				local t = m.tiles[tid]
				if t then
					t.n = meta.tempJokerOrig.n
					t.c = meta.tempJokerOrig.c
					t.joker = meta.tempJokerOrig.joker
					t.converted = meta.tempJokerOrig.converted
				end
			end
			table.insert(m.pile, tid)
		end
	end

	p.pendingDrawPick = nil
	p.pendingDrawPickMeta = nil

	if meta.replaceHandId then
		local pos = table.find(p.hand, meta.replaceHandId)
		if pos then
			table.remove(p.hand, pos)
			table.insert(m.pile, meta.replaceHandId)
		end
	end

	m.TilePool.shuffle(m.pile, m.rng)

	if meta.bonusFreeConvert and meta.bonusFreeConvert > 0 then
		p.pendingFreeConvert += meta.bonusFreeConvert
		MatchState.addEvent(m, "convert", { seat = p.seat, source = meta.source or "scry", text = "자유 변환권 +" .. meta.bonusFreeConvert })
	end
	return chosen, meta
end

function EffectQueue.executeManualAbility(m:MatchState.RoundState, seat, action, now)
	local p = m.players[seat]
	local C = m.C
	local id = action.id
	local def = C.byId[id]
	if not def or def.kind == "passive" then
		return "수동으로 사용할 수 없는 증강체예요."
	end
	if not MatchState.hasAugment(p, id) then
		return "보유하지 않은 증강체예요."
	end
	if m.phase ~= "turn" then
		return "진행 중인 판에서만 능력을 쓸 수 있어요."
	end
	if seat == m.active and (m.isExtraTurn or p.turnEdited) then
		return "내 차례에서는 타일을 움직이기 전 기본 턴에만 사용할 수 있어요."
	end
	if p.turnManualUsed[id] == m.turnId then
		return "이 턴에 이미 사용한 능력이에요."
	end

	local maxUses = MatchState.maxUses(m, p, id)
	if (p.roundUses[id] or 0) >= maxUses then
		return "이번 판 사용 횟수를 모두 썼어요."
	end

	local targetSeat = action.target
	if not targetSeat or targetSeat == seat or not m.players[targetSeat] then
		targetSeat = MatchState.getTarget(m, seat)
	end

	if Awakened.isManual(id) then
		local err = Awakened.cast(m, p, action, targetSeat)
		if err then return err end
	elseif def.trigger == "manual" then
		local err = Midnight.cast(m, p, action, targetSeat, EffectQueue.openTilePick)
		if err then return err end
	elseif id == "A001" then
		if not targetSeat then return "공격 대상이 없어요." end
		AttackResolver.resolve(m, seat, targetSeat, 2, { sourceId = "A001", isSingleTarget = true })
	elseif id == "A005" then
		if not targetSeat then return "공격 대상이 없어요." end
		local amt, homing = 3, false
		if MatchState.hasCollab(p, "C002") and targetSeat == MatchState.defaultTarget(m, seat) then
			amt, homing = 8, true
			MatchState.addEvent(m, "combo", { seat = seat, source = "C002", text = "콜라보: 추적 미사일!" })
		end
		AttackResolver.resolve(m, seat, targetSeat, amt, { sourceId = "A005", isSingleTarget = true, unbound = homing })
	elseif id == "A015" then
		local jid = action.jokerTile
		local nid = action.tile
		if not jid then
			for _, hid in ipairs(p.hand) do
				if isJokerInHand(m, p, hid) then jid = hid; break end
			end
		end
		if not isJokerInHand(m, p, jid) then
			return "손패에 조커가 있어야 해요."
		end
		if not isNormalInHand(m, p, nid) then
			return "복제 대상 일반 타일을 선택하세요."
		end
		m.TilePool.convertTile(m.tiles, nid, 0, 0, true)
		MatchState.addEvent(m, "joker", { seat = seat, source = "A015", count = 1, text = "복제 거울 조커화" })
	elseif id == "A019" then
		local refId = action.refTile
		local list = action.tiles
		if not isNormalInHand(m, p, refId) or type(list) ~= "table" or #list ~= 2 then
			return "기준 타일 1개와 변경할 일반 타일 2개를 선택하세요."
		end
		if not distinctIds({ refId, list[1], list[2] }) then
			return "서로 다른 타일을 선택해야 해요."
		end
		if not isNormalInHand(m, p, list[1]) or not isNormalInHand(m, p, list[2]) then
			return "일반 손패 타일만 변환할 수 있어요."
		end
		local refN = m.tiles[refId].n
		for _, tid in ipairs(list) do
			m.TilePool.convertTile(m.tiles, tid, refN, m.tiles[tid].c, false)
		end
		MatchState.addEvent(m, "convert", { seat = seat, source = "A019", text = "만능 복제 완료" })
	elseif id == "A057" then
		local err = MatchState.returnChosen(m,p,action.tiles,2,"A057",true)
		if err then return err end
		p.lastAttackAddedIds = {}
	elseif id == "A063" then
		local roll = MatchState.rand(m, 6)
		if MatchState.hasCollab(p, "C027") then
			roll = 6
			p.pendingFreeConvert += 1
			MatchState.emitAugment(m, "luck", "C027", { seat = seat, text = "주사위 6 · 자유 변환권 +1" })
		elseif MatchState.hasCollab(p, "C015") then
			roll = 6
			p.pendingFreeConvert += 1
			MatchState.emitAugment(m, "luck", "C015", { seat = seat, text = "무조건 6! 자유 변환권 +1" })
		end
		if roll == 1 then
			p.pendingHalfConvert += 1
		elseif roll <= 3 then
			jokerize(m, p, 1, "A063")
		elseif roll <= 5 then
			p.pendingFreeConvert += 1
		else
			jokerize(m, p, 2, "A063")
		end
		if MatchState.hasCollab(p, "C027") then
			MatchState.grantReturn(m, p, 2, "C027")
		end
		MatchState.addEvent(m, "luck", { seat = seat, source = "A063", text = "신의 주사위: " .. roll })
	elseif id == "A064" then
		local bonus = if MatchState.hasAugment(p, "A066") then 15 else 0
		local chance = math.min(100, 50 + bonus)
		local casino = MatchState.hasCollab(p, "C027")
		local win = casino or MatchState.rand(m, 100) <= chance
		if win then
			jokerize(m, p, 2, "A064")
			MatchState.addEvent(m, "luck", { seat = seat, source = "A064", text = "더블 성공!" })
			if casino then
				MatchState.grantReturn(m, p, 2, "C027")
			end
		else
			penaltySelfDraw(m, p, 1, "A064")
		end
	elseif id == "A065" then
		local luckySeat = MatchState.rand(m, #m.players)
		if luckySeat == seat then
			penaltySelfDraw(m, p, 3, "A065")
		else
			AttackResolver.resolve(m, seat, luckySeat, 3, { sourceId = "A065", isSingleTarget = true })
		end
		MatchState.addEvent(m, "luck", { seat = luckySeat, source = "A065", text = "복불복 폭탄!" })
	elseif id == "A069" then
		local bonus = if MatchState.hasAugment(p, "A066") then 15 else 0
		local chance = math.min(100, 50 + bonus)
		if MatchState.rand(m, 100) <= chance then
			p.pendingFreeConvert += 3
			MatchState.addEvent(m, "convert", { seat = seat, source = "A069", text = "올인 성공! 변환권 +3" })
		else
			penaltySelfDraw(m, p, 2, "A069")
		end
	elseif id == "A070" then
		local roll = MatchState.rand(m, 6)
		local gain = if roll <= 2 then 1 elseif roll <= 5 then 2 else 3
		p.pendingFreeConvert += gain
		MatchState.addEvent(m, "convert", { seat = seat, source = "A070", text = string.format("기적의 주사위 %d → 변환권 +%d", roll, gain) })
	elseif id == "A071" then
		if not isNormalInHand(m, p, action.tile) or not validColor(action.color) then
			return "일반 타일과 변경할 색을 선택하세요."
		end
		local t = m.tiles[action.tile]
		m.TilePool.convertTile(m.tiles, action.tile, t.n, action.color, false)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A071", text = "색상 변경 완료" })
	elseif id == "A072" then
		if not isNormalInHand(m, p, action.tile) then
			return "일반 타일을 선택하세요."
		end
		local delta: any = action.delta
		if type(delta) ~= "number" or delta == 0 or delta % 1 ~= 0 or math.abs(delta) > 1 then
			return "조정 폭은 ±1이어야 해요."
		end
		local t = m.tiles[action.tile]
		local newN = t.n + delta
		if not validNum(newN) then
			return "숫자는 1~13 범위여야 해요."
		end
		m.TilePool.convertTile(m.tiles, action.tile, newN, t.c, false)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A072", text = "숫자 조정 완료" })
	elseif id == "A073" then
		if not isNormalInHand(m, p, action.tile) then
			return "일반 타일을 선택하세요."
		end
		local t = m.tiles[action.tile]
		local newN = if action.number ~= nil then action.number else t.n
		local newC = if action.color ~= nil then action.color else t.c
		if newN ~= t.n and newC ~= t.c then
			return "숫자 또는 색 중 하나만 바꿀 수 있어요."
		end
		if not validNum(newN) or not validColor(newC) then
			return "변경 값이 올바르지 않아요."
		end
		m.TilePool.convertTile(m.tiles, action.tile, newN, newC, false)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A073", text = "연금술 변환 완료" })
	elseif id == "A074" then
		local list = action.tiles
		if type(list) ~= "table" or #list ~= 2 or not distinctIds(list) then
			return "교환할 일반 손패 2개를 선택하세요."
		end
		if not isNormalInHand(m, p, list[1]) or not isNormalInHand(m, p, list[2]) then
			return "일반 손패만 교환할 수 있어요."
		end
		local res, err = m.TilePool.exchange(m.pile, p.hand, list, m.rng)
		if not res then
			return err
		end
		MatchState.addEvent(m, "effect", { seat = seat, source = "A074", text = "교환술 2장 교체" })
	elseif id == "A075" then
		local list = action.tiles
		if type(list) ~= "table" or #list ~= 2 or not distinctIds(list) then
			return "동일 숫자로 바꿀 일반 타일 2개를 선택하세요."
		end
		if not isNormalInHand(m, p, list[1]) or not isNormalInHand(m, p, list[2]) then
			return "일반 손패만 변경할 수 있어요."
		end
		local num = action.number or m.tiles[list[1]].n
		if not validNum(num) then
			return "숫자는 1~13이어야 해요."
		end
		for _, tid in ipairs(list) do
			m.TilePool.convertTile(m.tiles, tid, num, m.tiles[tid].c, false)
		end
		MatchState.addEvent(m, "convert", { seat = seat, source = "A075", text = "쌍둥이 변환 완료" })
	elseif id == "A076" then
		local list = action.tiles
		if type(list) ~= "table" or #list ~= 3 or not distinctIds(list) then
			return "색을 통일할 일반 타일 3개를 선택하세요."
		end
		if not validColor(action.color) then
			return "통일할 색을 선택하세요."
		end
		for _, tid in ipairs(list) do
			if not isNormalInHand(m, p, tid) then
				return "일반 손패만 변경할 수 있어요."
			end
		end
		for _, tid in ipairs(list) do
			m.TilePool.convertTile(m.tiles, tid, m.tiles[tid].n, action.color, false)
		end
		MatchState.addEvent(m, "convert", { seat = seat, source = "A076", text = "색상 통일 완료" })
	elseif id == "A077" then
		local list = action.tiles
		if type(list) ~= "table" or #list ~= 3 or not distinctIds(list) then
			return "변경할 일반 타일 3개를 선택하세요."
		end
		if not validNum(action.number) then
			return "목표 숫자를 선택하세요."
		end
		for _, tid in ipairs(list) do
			if not isNormalInHand(m, p, tid) then
				return "일반 손패만 변경할 수 있어요."
			end
		end
		for _, tid in ipairs(list) do
			m.TilePool.convertTile(m.tiles, tid, action.number, m.tiles[tid].c, false)
		end
		MatchState.addEvent(m, "convert", { seat = seat, source = "A077", text = "완벽한 숫자 완료" })
	elseif id == "A078" then
		if not isNormalInHand(m, p, action.tile) or not validNum(action.number) or not validColor(action.color) then
			return "일반 타일과 숫자/색을 선택하세요."
		end
		m.TilePool.convertTile(m.tiles, action.tile, action.number, action.color, false)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A078", text = "창조의 손 완료" })
	elseif id == "A102" then
		if p.pendingDrawPick then
			return "먼저 탐색 타일을 선택하세요."
		end
		if not isNormalInHand(m, p, action.tile) then
			return "교체할 일반 손패 1장을 선택하세요."
		end
		if #m.pile < 1 then
			return "더미에 남은 타일이 없어요."
		end
		local hasC042 = MatchState.hasCollab(p, "C042")
		local cnt = if hasC042 then 6 else 3
		local title = if hasC042 then "보물 사냥꾼: 6장 중 1장 선택" else "타일 교체 탐색: 3장 중 1장 선택"
		local ok, err = EffectQueue.openTilePick(m, p, {
			count = cnt,
			source = if hasC042 then "C042" else "A102",
			title = title,
			endTurn = false,
			replaceHandId = action.tile,
		})
		if not ok then return err end
		MatchState.emitAugment(m, "luck", if hasC042 then "C042" else "A102", { seat = seat, text = title })
	elseif id == "A103" then
		if p.pendingDrawPick then
			return "먼저 탐색 타일을 선택하세요."
		end
		if not isNormalInHand(m, p, action.tile) or not validColor(action.color) then
			return "교체할 일반 타일과 찾을 색상을 선택하세요."
		end
		if #m.pile < 1 then
			return "더미에 남은 타일이 없어요."
		end
		local title = "색상 탐색기 (" .. C.colors[action.color] .. "): 1장 선택"
		local ok, err = EffectQueue.openTilePick(m, p, {
			count = 3,
			colorFilter = action.color,
			source = "A103",
			title = title,
			endTurn = false,
			replaceHandId = action.tile,
		})
		if not ok then return err end
		MatchState.emitAugment(m, "luck", "A103", { seat = seat, text = title })
	elseif id == "A108" then
		if not targetSeat then
			return "대상이 없어요."
		end
		local tp = m.players[targetSeat]
		if tp.pendingDrawPick then return "상대가 탐색 중이에요." end
		local normals = {}
		for _, hid in ipairs(tp.hand) do
			local t = m.tiles[hid]
			if t and not t.joker and t.n ~= 0 then
				table.insert(normals, hid)
			end
		end
		if #normals == 0 or #m.pile < 1 then
			return "상대에게 교체할 일반 타일이 없거나 더미가 비어 있어요."
		end
		if not Midnight.block(m, tp) then
			m.TilePool.shuffle(normals, m.rng)
			local swapCount = math.min(2, #normals, #m.pile)
			local toSwap = table.move(normals, 1, swapCount, 1, {})
			local res, err = m.TilePool.exchange(m.pile, tp.hand, toSwap, m.rng)
			if not res then return err end
			MatchState.emitAugment(m, "theft", "A108", {
				seat = seat,
				to = targetSeat,
				amount = swapCount,
				text = "혼돈의 바람! 손패 " .. swapCount .. "장 강제 교체",
			})
			Midnight.heist(m, p)
		end
	elseif id == "A109" then
		if not isNormalInHand(m, p, action.tile) then
			return "뒤집을 일반 손패 1장을 선택하세요."
		end
		local t = m.tiles[action.tile]
		local oldN = t.n
		local newN = 14 - oldN
		m.TilePool.convertTile(m.tiles, action.tile, newN, t.c, false)
		MatchState.emitAugment(m, "convert", "A109", {
			seat = seat,
			text = "숫자 미러 (" .. oldN .. " → " .. newN .. ")",
		})
	elseif id == "A112" then
		if p.pendingDrawPick then
			return "먼저 탐색 타일을 선택하세요."
		end
		if not isNormalInHand(m, p, action.tile) then
			return "교체할 일반 손패 1장을 선택하세요."
		end
		if #m.pile < 1 then
			return "더미에 남은 타일이 없어요."
		end
		local ok, err = EffectQueue.openTilePick(m, p, {
			count = 5,
			source = "A112",
			title = "운명의 서고: 5장 중 1장 선택 (+자유 변환권)",
			endTurn = false,
			replaceHandId = action.tile,
			bonusFreeConvert = 1,
		})
		if not ok then return err end
		MatchState.emitAugment(m, "luck", "A112", { seat = seat, text = "운명의 서고! 5장 탐색 개방" })
	else
		return "아직 지원되지 않는 수동 능력이에요."
	end

	m.revision += 1
	p.turnManualUsed[id] = m.turnId
	MatchState.recordUsed(p, id)
	markR1(m, p)
	MatchState.logHistory(m, tostring(seat) .. "번 능력 사용: " .. def.name)
	-- Ensure turn deadline is fresh if still valid (does not extend past round deadline).
	if m.deadline > m.roundDeadline then
		m.deadline = m.roundDeadline
	end
	return nil
end

-- §4.2 Exact atomic post-commit effect pipeline (ID-ascending order, collab overrides, no derived cascades).
type CommitStats = {
	handRun:number, placedIds:{[number]:boolean}, usedCount: number, usedIds: {[number]:boolean}, specialSpent: {[string]:number}, newSpecialRules: {string},
	has4ColorSet:boolean, maxPureRun:number, hasPure4Color:boolean, newNormalMelds:number, maxNormalRun:number,
	jokerRecovered:boolean, existingMovedCount:number, mixed:boolean?, bridge:number?, tollOwners:{[number]:boolean}?,
	houseBreak:boolean?, houseGold:number?
}
function EffectQueue.onCommit(m:MatchState.RoundState, seat:number, stats:CommitStats, isExtraTurn:boolean)
	local p = m.players[seat]
	local targetSeat = MatchState.getTarget(m, seat)
	local opps = allOpponents(m, seat)

	-- 1) Accumulate H0 placement totals.
	local prevUsed = p.roundUsedTotal
	p.roundUsedTotal += stats.usedCount
	p.bombFactoryAcc += stats.usedCount
	p.artisanAcc += stats.usedCount

	-- Track special meld quotas spent this commit.
	for rid, cnt in pairs(stats.specialSpent or {}) do
		local q = m.Rules.SPECIAL_QUOTA[rid]
		if q then
			if q.scope == "turn" then
				p.turnSpecialUsed[rid] = (p.turnSpecialUsed[rid] or 0) + cnt
			else
				p.roundUses[rid] = (p.roundUses[rid] or 0) + cnt
			end
		end
	end
	for _, rid in ipairs(stats.newSpecialRules or {}) do
		MatchState.emitAugment(m, "rulebreak", rid, { seat = seat, text = "특수 조합 규칙 발동!" })
	end

	-- 2) Freeze collab overrides for this commit event.
	local override = {}
	local fireC036 = false
	local fireC021 = false

	if MatchState.hasCollab(p, "C036") and stats.usedCount >= 3 and (p.roundUses.C036 or 0) < 1 then
		fireC036 = true
		for _, oid in ipairs({ "A010", "A004", "A003", "A096", "C021", "A007" }) do
			override[oid] = true
		end
	end
	if not override.C021 and MatchState.hasCollab(p, "C021") and not isExtraTurn
		and stats.usedCount >= 3 and MatchState.hasAugment(p, "A003") and (p.roundUses.C021 or 0) < 2
	then
		fireC021 = true
		override.A003 = true
		override.A096 = true
	end
	local allowEcho = not override.A096

	-- 3) Attack/Defense phase (ID ascending).
	-- A003 폭탄 배송
	if not override.A003 and MatchState.hasAugment(p, "A003") and not isExtraTurn and stats.usedCount >= 3 and (p.roundUses.A003 or 0) < 2 then
		MatchState.recordUsed(p, "A003")
		markR1(m, p)
		if targetSeat then
			AttackResolver.resolve(m, seat, targetSeat, 2, {
				sourceId = "A003", fromCommit = true, isSingleTarget = true, allowEcho = allowEcho,
			})
		end
	end
	-- A004 연쇄 폭발
	if not override.A004 and MatchState.hasAugment(p, "A004") and stats.has4ColorSet then
		markR1(m, p)
		if targetSeat then
			AttackResolver.resolve(m, seat, targetSeat, 3, {
				sourceId = "A004", fromCommit = true, isSingleTarget = true, allowEcho = allowEcho,
			})
		end
	end
	-- A006 폭탄 공장
	if MatchState.hasAugment(p, "A006") and p.bombFactoryAcc >= 7 then
		p.bombFactoryAcc -= 7
		markR1(m, p)
		if targetSeat then
			AttackResolver.resolve(m, seat, targetSeat, 3, {
				sourceId = "A006", fromCommit = true, isSingleTarget = true, allowEcho = allowEcho,
			})
		end
	end
	-- A007 융단 폭격 (Prism augment)
	if not override.A007 and MatchState.hasAugment(p, "A007") and stats.maxPureRun >= 5 then
		markR1(m, p)
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 2, {
				sourceId = "A007", fromCommit = true, isSingleTarget = false, allowEcho = false,
			})
		end
	end
	-- A009 최후의 폭격
	if not p.handEntered1to3 and #p.hand >= 1 and #p.hand <= 3 then
		p.handEntered1to3 = true
		if MatchState.hasAugment(p, "A009") and (p.roundUses.A009 or 0) < 1 then
			MatchState.recordUsed(p, "A009")
			markR1(m, p)
			for _, os in ipairs(opps) do
				AttackResolver.resolve(m, seat, os, 3, {
					sourceId = "A009", fromCommit = true, isSingleTarget = false, allowEcho = false,
				})
			end
		end
	end
	-- A010 종말
	if not override.A010 and MatchState.hasAugment(p, "A010") and stats.hasPure4Color and (p.roundUses.A010 or 0) < 1 then
		MatchState.recordUsed(p, "A010")
		markR1(m, p)
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 5, {
				sourceId = "A010", fromCommit = true, isSingleTarget = false, isTranscendent = true, allowEcho = false,
			})
		end
	end
	-- A093 도미노
	if MatchState.hasAugment(p, "A093") and stats.newNormalMelds >= 2 then
		markR1(m, p)
		if targetSeat then
			AttackResolver.resolve(m, seat, targetSeat, 3, {
				sourceId = "A093", fromCommit = true, isSingleTarget = true, allowEcho = allowEcho,
			})
		end
	end
	-- A094 장거리 미사일
	if MatchState.hasAugment(p, "A094") and stats.maxNormalRun >= 7 and (p.roundUses.A094 or 0) < 1 then
		MatchState.recordUsed(p, "A094")
		markR1(m, p)
		if targetSeat then
			AttackResolver.resolve(m, seat, targetSeat, 4, {
				sourceId = "A094", fromCommit = true, isSingleTarget = true, allowEcho = allowEcho,
			})
		end
	end
	-- A099 콤보 마스터
	if MatchState.hasAugment(p, "A099") and stats.newNormalMelds >= 2 and (p.roundUses.A099 or 0) < 1 then
		MatchState.recordUsed(p, "A099")
		markR1(m, p)
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, if stats.newNormalMelds >= 3 then 4 else 2, {
				sourceId = "A099", fromCommit = true, isSingleTarget = false, allowEcho = false,
			})
		end
	end
	-- A100 핵폭탄
	if MatchState.hasAugment(p, "A100") and not isExtraTurn and stats.usedCount >= 8 and (p.roundUses.A100 or 0) < 1 then
		MatchState.recordUsed(p, "A100")
		markR1(m, p)
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 6, {
				sourceId = "A100", fromCommit = true, isSingleTarget = false, isTranscendent = true, allowEcho = false,
			})
		end
	end
	-- C021 융단 폭격 (Prism collab)
	if fireC021 then
		MatchState.recordUsed(p, "C021")
		MatchState.addEvent(m, "combo", { seat = seat, source = "C021", text = "콜라보: 융단 폭격!" })
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 4, {
				sourceId = "C021", fromCommit = true, isSingleTarget = false, allowEcho = false, unbound = true,
			})
		end
	end
	-- C036 핵전쟁 (Transcendent collab)
	if fireC036 then
		MatchState.recordUsed(p, "C036")
		MatchState.addEvent(m, "combo", { seat = seat, source = "C036", text = "초월 콜라보: 핵전쟁!" })
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 10, {
				sourceId = "C036", fromCommit = true, isSingleTarget = false, isTranscendent = true, allowEcho = false,
				unbound = true, pierce = true,
			})
		end
	end

	-- 4) Gold / Joker / Conversion phase (ID ascending).
	-- A011 조커 조각
	if MatchState.hasAugment(p, "A011") and prevUsed < 5 and p.roundUsedTotal >= 5 and (p.roundUses.A011 or 0) < 1 then
		MatchState.recordUsed(p, "A011")
		markR1(m, p)
		jokerize(m, p, 1, "A011")
	end
	-- A014 광대의 선물
	if MatchState.hasAugment(p, "A014") and stats.hasPure4Color and (p.roundUses.A014 or 0) < 1 then
		MatchState.recordUsed(p, "A014")
		markR1(m, p)
		jokerize(m, p, 2, "A014")
	end
	-- A016 조커 회수
	if MatchState.hasAugment(p, "A016") and stats.jokerRecovered and (p.roundUses.A016 or 0) < 1 then
		MatchState.recordUsed(p, "A016")
		markR1(m, p)
		jokerize(m, p, 1, "A016")
	end
	-- A017 광대 왕국
	if MatchState.hasAugment(p, "A017") and stats.usedCount >= 5 and (p.roundUses.A017 or 0) < 2 then
		MatchState.recordUsed(p, "A017")
		markR1(m, p)
		jokerize(m, p, 1, "A017")
	end
	-- A020 조커의 신
	if MatchState.hasAugment(p, "A020") and stats.hasPure4Color and (p.roundUses.A020 or 0) < 2 then
		MatchState.recordUsed(p, "A020")
		markR1(m, p)
		jokerize(m, p, 2, "A020")
	end
	-- A024 황금 손길
	if MatchState.hasAugment(p, "A024") and stats.newNormalMelds > 0 then
		local gain = math.min(3, stats.newNormalMelds)
		gainGold(m, p, gain, "A024")
		markR1(m, p)
	end
	-- A026 황금 타일
	if MatchState.hasAugment(p, "A026") and stats.hasPure4Color then
		gainGold(m, p, 4, "A026")
		if not p.roundUses.A026 then
			MatchState.recordUsed(p,"A026")
			p.pendingFreeConvert += 1
			MatchState.emitAugment(m,"convert","A026",{seat=seat,text="네 색 완성 · 자유 변환 +1"})
		end
		markR1(m, p)
	end
	-- A028 장인 보너스
	if MatchState.hasAugment(p, "A028") then
		local goldCap = 8
		while p.artisanAcc >= 10 and p.artisanGold < goldCap do
			p.artisanAcc -= 10
			local g = math.min(4, goldCap - p.artisanGold)
			p.artisanGold += g
			gainGold(m, p, g, "A028")
			markR1(m, p)
		end
	end
	-- A033 지하 금고 (open on base turn with >= 4 H0 tiles placed)
	if MatchState.hasAugment(p, "A033") and not isExtraTurn and stats.usedCount >= 4 and p.vaultStage > 0 then
		local stage = p.vaultStage
		p.vaultStage = 0
		local pay = VAULT_PAYOUT[stage]
		gainGold(m, p, pay, "A033")
		markR1(m, p)
		MatchState.addEvent(m, "effect", { seat = seat, source = "A033", text = string.format("지하 금고 %d단계 개방 +%dG", stage, pay) })
	end
	-- A044 복수심
	if MatchState.hasAugment(p, "A044") and not isExtraTurn and p.vengeancePending and (p.roundUses.A044 or 0) < 2 then
		p.vengeancePending = false
		MatchState.recordUsed(p, "A044")
		markR1(m, p)
		jokerize(m, p, 1, "A044")
	end
	-- A058 불꽃놀이
	if MatchState.hasAugment(p, "A058") and stats.maxPureRun >= 5 and not p.roundUses.A058 then
		MatchState.recordUsed(p, "A058")
		markR1(m, p)
		jokerize(m, p, 1, "A058")
		p.pendingHalfConvert += 1
		MatchState.emitAugment(m, "convert", "A058", { seat = seat, text = "반자유 변환권 +1" })
	end
	-- A061: either outcome helps, with a single conversion per round.
	if MatchState.hasAugment(p,"A061") and not isExtraTurn and stats.usedCount>=3 then
		if not p.roundUses.A061 and MatchState.rand(m,2)==2 then
			MatchState.recordUsed(p,"A061")
			p.pendingHalfConvert+=1
			MatchState.emitAugment(m,"convert","A061",{seat=seat,text="뒷면 · 반자유 변환 +1"})
		else
			gainGold(m,p,2,"A061")
		end
		markR1(m,p)
	end
	Midnight.scoreTwentyOne(m,p,stats,isExtraTurn)
	if MatchState.hasAugment(p,"A067") and not isExtraTurn and (stats.usedCount>=3 or stats.houseBreak) and not p.roundUses.A067 then
		p.jackpotRolls += 1
		local odds = ({25,50,100})[p.jackpotRolls]
		if stats.houseBreak or stats.maxPureRun>=5 or odds==100 or MatchState.rand(m,100)<=odds then
			MatchState.recordUsed(p,"A067")
			local gold = MatchState.addGold(m,p,5)
			if stats.houseBreak then stats.houseGold = (stats.houseGold or 0) + gold end
			p.pendingFreeConvert+=1
			local credits = MatchState.grantReturn(m,p,1,"A067",true)
			local msg = "+"..gold.."G · 자유 변환 +1"..(if credits>0 then " · 반납 +1" else "")
			MatchState.emitAugment(m,"luck","A067",{seat=seat,jackpot=true,name="777  JACKPOT",text=msg})
			MatchState.logHistory(m,seat.."번 잭팟 "..msg)
		else
			local gold = MatchState.addGold(m,p,1)
			MatchState.emitAugment(m,"luck","A067",{seat=seat,text="+"..gold.."G · 다음 당첨 "..(odds*2).."%"})
		end
		markR1(m,p)
	end
	-- A080 창조신
	if MatchState.hasAugment(p, "A080") and stats.hasPure4Color and (p.roundUses.A080 or 0) < 1 then
		MatchState.recordUsed(p, "A080")
		p.pendingFreeConvert += 3
		markR1(m, p)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A080", text = "창조신 변환권 +3" })
	end
	-- A092 콤보 입문
	if MatchState.hasAugment(p, "A092") and stats.usedCount >= 4 then
		gainGold(m, p, 2, "A092")
		markR1(m, p)
	end
	-- A097 완벽주의자
	if MatchState.hasAugment(p, "A097") and not isExtraTurn and stats.usedCount >= 5 and (p.roundUses.A097 or 0) < 1 then
		MatchState.recordUsed(p, "A097")
		if stats.usedCount >= 6 then MatchState.grantReturn(m,p,1,"A097") end
		p.pendingFreeConvert += 1
		markR1(m, p)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A097", text = "완벽주의자 변환권 +1" })
	end
	-- A098 테이블의 지배자
	if MatchState.hasAugment(p, "A098") and stats.existingMovedCount >= 6 and stats.usedCount >= 3 and (p.roundUses.A098 or 0) < 2 then
		MatchState.recordUsed(p, "A098")
		markR1(m, p)
		jokerize(m, p, 1, "A098")
	end
	-- 5) Extra turn queue (§4.5: max 1/base turn, max 3/round; C038 chains up to 6/round).
	p.extraQueued = nil
	local singularity = MatchState.hasCollab(p, "C038")
	if p.extraTurnsUsed < (if singularity then m.C.maxExtraSingularity else m.C.maxExtraPerRound) then
		if singularity then
			if stats.usedCount >= 3 then
				p.extraQueued = "C038"
				MatchState.addEvent(m, "extra", { seat = seat, source = "C038", text = "시간의 특이점! 추가 턴" })
			end
		elseif not isExtraTurn then
			if MatchState.hasAugment(p, "A053") and stats.hasPure4Color and (p.roundUses.A053 or 0) < 1 then
				MatchState.recordUsed(p, "A053")
				p.extraQueued = "A053"
				markR1(m, p)
			elseif MatchState.hasAugment(p, "A054") and stats.usedCount >= 5 and (p.roundUses.A054 or 0) < 1 then
				MatchState.recordUsed(p, "A054")
				p.extraQueued = "A054"
				markR1(m, p)
			elseif MatchState.hasAugment(p, "A059") and stats.usedCount >= 4 and (p.roundUses.A059 or 0) < 1 then
				MatchState.recordUsed(p, "A059")
				p.extraQueued = "A059"
				markR1(m, p)
			elseif MatchState.hasAugment(p, "A060") and stats.usedCount >= 5 and (p.roundUses.A060 or 0) < 2 then
				MatchState.recordUsed(p, "A060")
				p.extraQueued = "A060"
				markR1(m, p)
			end
			if p.extraQueued then
				MatchState.addEvent(m, "extra", { seat = seat, source = p.extraQueued, text = "추가 턴 획득!" })
			end
		end
	end

	Midnight.commit(m, p, stats, isExtraTurn)
	Awakened.commit(m, p, stats, isExtraTurn)
	if not isExtraTurn then
		p.attackedSinceLastTurn = false
	end
end

function EffectQueue.onBaseTurnZeroPlace(m:MatchState.RoundState, seat)
	local p = m.players[seat]
	Midnight.pass(m, p)
	Awakened.pass(m, p)
	-- A033 지하 금고: stage +1 (max 4), persists across rounds!
	if MatchState.hasAugment(p, "A033") then
		p.vaultStage = math.min(4, p.vaultStage + 1)
		markR1(m, p)
		MatchState.addEvent(m, "effect", { seat = seat, source = "A033", text = "금고 단계 " .. p.vaultStage })
	end
	p.attackedSinceLastTurn = false
end

function EffectQueue.onNonFinalRoundEnd(m:MatchState.RoundState, results)
	local leaderRankIdx = #results
	for idx, r in ipairs(results) do
		if r.seat == m.roundStartLeader then
			leaderRankIdx = idx
			break
		end
	end
	for rankIdx, r in ipairs(results) do
		local p = m.players[r.seat]
		local rowGold = 0
		if MatchState.hasAugment(p, "A023") then
			rowGold += gainGold(m, p, 2, "A023")
		end
		if MatchState.hasAugment(p, "A031") and rankIdx > 1 then
			rowGold += gainGold(m, p, 2, "A031")
		end
		if MatchState.hasAugment(p, "A032") and rankIdx == #results then
			p.nextRoundBonusJoker += 1
			MatchState.emitAugment(m, "joker", "A032", { seat = r.seat, count = 1, text = "다음 판 시작 조커 +1 예약" })
		end
		if MatchState.hasAugment(p, "A035") and p.wasLastPrevRound and rankIdx == 1 then
			rowGold += gainGold(m, p, 6, "A035")
		end
		if MatchState.hasAugment(p, "A036") and p.futureInvestRounds ~= nil and not p.matchCounts.A036_paid then
			p.futureInvestRounds += 1
			if p.futureInvestRounds >= 2 then
				p.matchCounts.A036_paid = 1
				rowGold += gainGold(m, p, 10, "A036")
			end
		end
		if MatchState.hasAugment(p, "A038") and p.startedSoleLast and rankIdx == 1 and not p.matchCounts.A038_paid then
			p.matchCounts.A038_paid = 1
			p.pendingFreePrism += 1
			MatchState.emitAugment(m, "free", "A038", { seat = r.seat, text = "다음 상점 무료 프리즘 예약" })
		end
		if MatchState.hasAugment(p, "A039") and p.lateBloomerRounds ~= nil and not p.matchCounts.A039_paid then
			p.lateBloomerRounds += 1
			if p.lateBloomerRounds >= 2 then
				p.matchCounts.A039_paid = 1
				p.pendingFreePrism += 1
				MatchState.emitAugment(m, "free", "A039", { seat = r.seat, text = "다음 상점 무료 프리즘 예약" })
			end
		end
		if MatchState.hasAugment(p, "A091") and rankIdx == 2 then
			rowGold += gainGold(m, p, 2, "A091")
		end
		if MatchState.hasAugment(p, "A095") and rankIdx < leaderRankIdx then
			rowGold += gainGold(m, p, 3, "A095")
		end
		r.gold = rowGold
		p.wasLastPrevRound = (rankIdx == #results)
	end
end

return EffectQueue
