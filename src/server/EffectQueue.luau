-- RUMMY CHAOS v3.0 EffectQueue: deterministic ID-ordered execution of all 100 augments & 40 collabs.
-- Zero Roblox globals.

local MatchState = require("./MatchState")
local AttackResolver = require("./AttackResolver")
local ShopService = require("./ShopService")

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

function EffectQueue.onRoundStart(m)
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
		-- Promote shop consumable items purchased for this round.
		if (p.nextRoundHalfConvert or 0) > 0 then
			p.pendingHalfConvert += p.nextRoundHalfConvert
			p.nextRoundHalfConvert = 0
		end
		if (p.nextRoundScry or 0) > 0 then
			p.pendingScryTokens += p.nextRoundScry
			p.nextRoundScry = 0
		end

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

		-- A013 조커의 축복 + C004/C022 (NO double-stacking between C004 and C022!).
		if MatchState.hasAugment(p, "A013") then
			local count = 2
			if MatchState.hasCollab(p, "C022") or MatchState.hasCollab(p, "C004") then
				count += 1
			end
			jokerize(m, p, count, "A013")
			markR1(m, p)
		end

		-- Carryover bonus jokers (A032 재도전, C033 영원한 2인자, shop item).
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

		-- A105 전술 보급상: +3G every round start.
		if MatchState.hasAugment(p, "A105") then
			gainGold(m, p, 3, "A105")
			markR1(m, p)
		end

		-- C044 전지전능의 눈: +1 free conversion every round start.
		if MatchState.hasCollab(p, "C044") then
			p.pendingFreeConvert += 1
			markR1(m, p)
			MatchState.emitAugment(m, "convert", "C044", { seat = p.seat, text = "전지전능의 눈 자유 변환권 +1" })
		end
	end

	MatchState.logHistory(m, string.format("판 %d 시작 (선공 %d번)", m.round, m.first))
end

function EffectQueue.onBaseTurnStart(m, seat, now)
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

	-- Timer calculation: A051 (+3s) + savedTime (0..4) - timeCurse (max-only, min 10s).
	local base = C.turnSeconds
		+ (if MatchState.hasAugment(p, "A051") then 3 else 0)
		+ p.savedTime
	p.savedTime = 0
	p.activeTurnCurse = p.timeCurse
	p.timeCurse = 0
	local dur = math.max(C.minTurnSeconds, base - p.activeTurnCurse)
	p.turnBaseDur = base

	m.isExtraTurn = false
	m.turnStartTime = now
	m.deadline = now + dur
	MatchState.snapshotTurnStart(m, p)
	return dur
end

function EffectQueue.onExtraTurnStart(m, seat, now)
	local p = m.players[seat]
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

function EffectQueue.executeConvert(m, seat, action)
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

function EffectQueue.openTilePick(m, p, opts)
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

	-- A104 예언자의 조커 (25%, round 2) / C044 전지전능의 눈 (100%, round 2)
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
		if MatchState.hasCollab(p, "C044") and (p.roundUses.C044_joker or 0) < 2 then
			p.roundUses.C044_joker = (p.roundUses.C044_joker or 0) + 1
			triggered = "C044"
		elseif MatchState.hasAugment(p, "A104") and (p.roundUses.A104 or 0) < 2 and MatchState.rand(m, 100) <= 25 then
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
		bonusGold = opts.bonusGold or 0,
		bonusFreeConvert = opts.bonusFreeConvert or 0,
		tempJokerOrig = tempJokerOrig,
	}
	m.revision += 1
	return true
end

function EffectQueue.resolveTilePick(m, p, idx)
	if not p.pendingDrawPick or #p.pendingDrawPick == 0 then
		return nil, nil
	end
	local pickIdx = if type(idx) == "number" then math.clamp(math.floor(idx), 1, #p.pendingDrawPick) else 1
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

	if meta.bonusGold and meta.bonusGold > 0 then
		gainGold(m, p, meta.bonusGold, meta.source or "scry")
	end
	if meta.bonusFreeConvert and meta.bonusFreeConvert > 0 then
		p.pendingFreeConvert += meta.bonusFreeConvert
		MatchState.addEvent(m, "convert", { seat = p.seat, source = meta.source or "scry", text = "자유 변환권 +" .. meta.bonusFreeConvert })
	end
	return chosen, meta
end

function EffectQueue.goldActionCost(m, p, kind)
	local base = 0
	for _, act in ipairs(m.C.goldActions or {}) do
		if act.id == kind then
			base = act.cost
			break
		end
	end
	if base <= 0 then
		return 0
	end
	local discount = if MatchState.hasCollab(p, "C043") then 2 elseif MatchState.hasAugment(p, "A105") then 1 else 0
	return math.max(1, base - discount)
end

function EffectQueue.executeGoldAction(m, seat, action)
	local p = m.players[seat]
	local C = m.C
	local kind = action.kind
	if m.phase ~= "turn" then
		return "진행 중인 판에서만 사용할 수 있어요."
	end
	if p.pendingDrawPick then
		return "먼저 탐색 타일을 선택하세요."
	end
	if kind == "scry_token" then
		if (p.pendingScryTokens or 0) <= 0 then
			return "보유한 3장 탐색권이 없어요."
		end
		if not isNormalInHand(m, p, action.tile) then
			return "교체할 일반 손패 1장을 선택하세요."
		end
		if #m.pile < 1 then
			return "더미에 남은 타일이 없어요."
		end
		local ok, err = EffectQueue.openTilePick(m, p, {
			count = 3,
			source = "scry_token",
			title = "3장 탐색권: 가져올 1장 선택",
			endTurn = false,
			replaceHandId = action.tile,
		})
		if not ok then return err end
		p.pendingScryTokens -= 1
		MatchState.addEvent(m, "luck", { seat = seat, source = "scry_token", text = "3장 탐색권 사용!" })
		return nil
	end

	local def = nil
	for _, act in ipairs(C.goldActions or {}) do
		if act.id == kind then
			def = act
			break
		end
	end
	if not def then
		return "알 수 없는 골드 전술이에요."
	end
	local useKey = "gold_" .. kind
	if (p.roundUses[useKey] or 0) >= (def.max or 1) then
		return "이번 판 사용 횟수를 모두 썼어요."
	end
	local cost = EffectQueue.goldActionCost(m, p, kind)
	if p.gold < cost then
		return "골드가 부족해요. (" .. cost .. "G 필요)"
	end

	if kind == "scry" then
		if not isNormalInHand(m, p, action.tile) then
			return "교체할 일반 손패 1장을 선택하세요."
		end
		if #m.pile < 1 then
			return "더미에 남은 타일이 없어요."
		end
		local ok, err = EffectQueue.openTilePick(m, p, {
			count = 3,
			source = "gold_scry",
			title = "골드 3장 탐색: 가져올 1장 선택",
			endTurn = false,
			replaceHandId = action.tile,
		})
		if not ok then return err end
	elseif kind == "half" then
		p.pendingHalfConvert += 1
		MatchState.addEvent(m, "convert", { seat = seat, source = "gold_half", text = "반자유 변환권 즉시 구매 +1" })
	elseif kind == "shield" then
		p.goldShield = (p.goldShield or 0) + 1
		MatchState.addEvent(m, "block", { seat = seat, source = "gold_shield", text = "긴급 방어막 +1 장착!" })
	elseif kind == "bomb" then
		local targetSeat = action.target
		if not targetSeat or targetSeat == seat or not m.players[targetSeat] then
			targetSeat = MatchState.getTarget(m, seat)
		end
		if not targetSeat then
			return "공격 대상이 없어요."
		end
		AttackResolver.resolve(m, seat, targetSeat, 2, { sourceId = "gold_bomb", isSingleTarget = true })
	elseif kind == "joker" then
		if not isNormalInHand(m, p, action.tile) then
			return "조커로 바꿀 일반 손패 1장을 선택하세요."
		end
		m.TilePool.convertTile(m.tiles, action.tile, 0, 0, true)
		MatchState.addEvent(m, "joker", { seat = seat, source = "gold_joker", count = 1, text = "황금 조커 연성 완료!" })
	end

	p.gold -= cost
	p.roundUses[useKey] = (p.roundUses[useKey] or 0) + 1
	ShopService.recordSpend(m, p, cost)
	MatchState.logHistory(m, string.format("%d번 골드 전술: %s (-%dG)", seat, def.name, cost))
	return nil
end

function EffectQueue.executeManualAbility(m, seat, action, now)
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

	-- Determine max round uses (including collab bonuses).
	local maxUses = def.limit.max or 1
	if id == "A015" and MatchState.hasCollab(p, "C028") then
		maxUses += 1
	elseif id == "A073" and MatchState.hasCollab(p, "C005") then
		maxUses += 1
	elseif id == "A076" and MatchState.hasCollab(p, "C017") then
		maxUses += 1
	elseif id == "A078" and MatchState.hasCollab(p, "C029") then
		maxUses += 1
	elseif id == "A102" and MatchState.hasCollab(p, "C042") then
		maxUses += 1
	end
	if (p.roundUses[id] or 0) >= maxUses then
		return "이번 판 사용 횟수를 모두 썼어요."
	end

	local targetSeat = action.target
	if not targetSeat or targetSeat == seat or not m.players[targetSeat] then
		targetSeat = MatchState.getTarget(m, seat)
	end

	if id == "A001" then
		if not targetSeat then return "공격 대상이 없어요." end
		AttackResolver.resolve(m, seat, targetSeat, 2, { sourceId = "A001", isSingleTarget = true })
	elseif id == "A005" then
		if not targetSeat then return "공격 대상이 없어요." end
		local amt = 3
		if MatchState.hasCollab(p, "C002") and targetSeat == MatchState.defaultTarget(m, seat) then
			amt += 2
		end
		AttackResolver.resolve(m, seat, targetSeat, amt, { sourceId = "A005", isSingleTarget = true })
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
	elseif id == "A045" then
		if p.activeTurnCurse <= 0 and p.timeCurse <= 0 then
			return "제거할 시간 저주가 없어요."
		end
		local refund = p.activeTurnCurse
		p.activeTurnCurse = 0
		p.timeCurse = 0
		if refund > 0 then
			local newDur = math.max(C.minTurnSeconds, p.turnBaseDur)
			m.deadline = math.max(m.deadline, m.turnStartTime + newDur)
		end
		MatchState.addEvent(m, "effect", { seat = seat, source = "A045", text = "시간 저주 정화!" })
	elseif id == "A055" then
		if not targetSeat then return "대상이 없어요." end
		local tp = m.players[targetSeat]
		tp.timeCurse = math.max(tp.timeCurse, 5)
		MatchState.addEvent(m, "effect", { seat = targetSeat, source = "A055", text = "시간 저주 -5초" })
	elseif id == "A057" then
		if #p.hand <= 1 or #p.lastAttackAddedIds == 0 then
			return "되돌릴 공격 타일이 없어요."
		end
		local handSet = {}
		for _, hid in ipairs(p.hand) do handSet[hid] = true end
		local candidates = {}
		for _, aid in ipairs(p.lastAttackAddedIds) do
			if handSet[aid] then
				table.insert(candidates, aid)
			end
		end
		if #candidates == 0 then
			return "직전 공격으로 받은 타일이 손패에 없어요."
		end
		local maxReturn = math.min(2, #candidates, #p.hand - 1) -- preserve min 1 hand tile!
		if maxReturn <= 0 then
			return "손패 최소 1개는 유지해야 해요."
		end
		local toReturn = {}
		for i = 1, maxReturn do
			table.insert(toReturn, candidates[i])
		end
		m.TilePool.returnAndShuffle(m.pile, p.hand, toReturn, m.rng)
		p.lastAttackAddedIds = {}
		MatchState.addEvent(m, "effect", { seat = seat, source = "A057", text = "시간 역행 -" .. #toReturn .. "장" })
	elseif id == "A063" then
		local roll = MatchState.rand(m, 6)
		if roll == 1 and MatchState.hasCollab(p, "C015") then
			roll = MatchState.rand(m, 6) -- forced single reroll
			MatchState.emitAugment(m, "luck", "C015", { seat = seat, text = "눈 1 재굴림 → " .. tostring(roll) })
		end
		if roll == 1 then
			-- Draw 1 normal tile if available.
			if #m.pile > 0 then
				local found = nil
				for i = #m.pile, 1, -1 do
					local t = m.tiles[m.pile[i]]
					if not t.joker and t.n ~= 0 then
						found = table.remove(m.pile, i)
						break
					end
				end
				if not found then found = table.remove(m.pile) end
				table.insert(p.hand, found)
			end
		elseif roll <= 3 then
			jokerize(m, p, 1, "A063")
		elseif roll <= 5 then
			p.pendingFreeConvert += 1
		else
			jokerize(m, p, 2, "A063")
		end
		if roll >= 4 and MatchState.hasCollab(p, "C016") then
			gainGold(m, p, 2, "C016")
		end
		MatchState.addEvent(m, "luck", { seat = seat, source = "A063", text = "신의 주사위: " .. roll })
	elseif id == "A064" then
		local bonus = if MatchState.hasAugment(p, "A066") then p.gamblerBonus else 0
		local chance = math.min(100, 50 + bonus)
		local win = MatchState.rand(m, 100) <= chance
		if not win and MatchState.hasCollab(p, "C027") and (p.roundUses.C027 or 0) < 1 then
			MatchState.recordUsed(p, "C027")
			win = MatchState.rand(m, 100) <= chance
			MatchState.emitAugment(m, "luck", "C027", { seat = seat, text = "실패 재판정! → " .. (if win then "성공" else "실패") })
		end
		if win then
			jokerize(m, p, 2, "A064")
			p.gamblerBonus = 0
			MatchState.addEvent(m, "luck", { seat = seat, source = "A064", text = "더블 성공!" })
		else
			penaltySelfDraw(m, p, 2, "A064")
			if MatchState.hasAugment(p, "A066") then
				p.gamblerBonus = math.min(20, p.gamblerBonus + 10)
				MatchState.emitAugment(m, "luck", "A066", { seat = seat, text = "다음 확률 +" .. p.gamblerBonus .. "%p" })
			end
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
		local bonus = if MatchState.hasAugment(p, "A066") then p.gamblerBonus else 0
		local chance = math.min(100, 50 + bonus)
		if MatchState.rand(m, 100) <= chance then
			p.pendingFreeConvert += 3
			p.gamblerBonus = 0
			MatchState.addEvent(m, "convert", { seat = seat, source = "A069", text = "올인 성공! 변환권 +3" })
		else
			penaltySelfDraw(m, p, 3, "A069")
			if MatchState.hasAugment(p, "A066") then
				p.gamblerBonus = math.min(20, p.gamblerBonus + 10)
				MatchState.emitAugment(m, "luck", "A066", { seat = seat, text = "다음 확률 +" .. p.gamblerBonus .. "%p" })
			end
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
		local maxDelta = if MatchState.hasCollab(p, "C018") then 2 else 1
		local delta: any = action.delta
		if type(delta) ~= "number" or delta == 0 or delta % 1 ~= 0 or math.abs(delta) > maxDelta then
			return "조정 폭은 ±" .. maxDelta .. " 이내여야 해요."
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
		local cnt = if hasC042 then 4 else 3
		local title = if hasC042 then "보물 사냥꾼: 4장 중 1장 선택" else "타일 교체 탐색: 3장 중 1장 선택"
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
		m.TilePool.shuffle(normals, m.rng)
		local swapCount = math.min(2, #normals, #m.pile)
		local toSwap = {}
		for i = 1, swapCount do
			toSwap[i] = normals[i]
		end
		local res, err = m.TilePool.exchange(m.pile, tp.hand, toSwap, m.rng)
		if not res then
			return err
		end
		MatchState.emitAugment(m, "attack", "A108", {
			from = seat,
			seat = targetSeat,
			amount = swapCount,
			text = "혼돈의 바람! 손패 " .. swapCount .. "장 강제 교체",
		})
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
function EffectQueue.onCommit(m, seat, stats, isExtraTurn)
	local p = m.players[seat]
	local targetSeat = MatchState.getTarget(m, seat)
	local opps = allOpponents(m, seat)

	-- 1) Base gold (ONLY on base turn, stackable, each once per base turn; H0 usedCount only!).
	if not isExtraTurn then
		local baseG = 1
		if stats.usedCount >= 4 then baseG += 2 end
		if stats.has4ColorSet then baseG += 2 end
		if stats.maxPureRun >= 5 then baseG += 3 end
		if stats.usedCount >= 8 then baseG += 5 end
		gainGold(m, p, baseG, "base")
	end

	-- 2) Accumulate H0 placement totals.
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

	-- 3) Freeze collab overrides for this commit event.
	local override = {}
	local fireC036 = false
	local fireC021 = false
	local fireC037 = false

	if MatchState.hasCollab(p, "C036") and stats.hasPure4Color and (p.roundUses.C036 or 0) < 1 then
		fireC036 = true
		for _, oid in ipairs({ "A010", "A004", "A003", "A096", "C021", "A007" }) do
			override[oid] = true
		end
	end
	if not override.C021 and MatchState.hasCollab(p, "C021") and not isExtraTurn
		and stats.usedCount >= 3 and MatchState.hasAugment(p, "A003") and (p.roundUses.C021 or 0) < 1
	then
		fireC021 = true
		override.A003 = true
		override.A096 = true
	end
	if MatchState.hasCollab(p, "C037") and stats.hasPure4Color and (p.roundUses.C037 or 0) < 2 then
		fireC037 = true
		override.A020 = true
	end

	local allowEcho = not override.A096

	-- 4) Attack/Defense phase (ID ascending).
	-- A003 폭탄 배송
	if not override.A003 and MatchState.hasAugment(p, "A003") and not isExtraTurn and stats.usedCount >= 3 then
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
			local dmg = 3 + (if stats.hasPure4Color and MatchState.hasCollab(p, "C020") then 1 else 0)
			AttackResolver.resolve(m, seat, targetSeat, dmg, {
				sourceId = "A004", fromCommit = true, isSingleTarget = true, allowEcho = allowEcho,
			})
		end
	end
	-- A006 폭탄 공장
	local factoryCost = if MatchState.hasCollab(p, "C003") then 8 else 10
	if MatchState.hasAugment(p, "A006") and p.bombFactoryAcc >= factoryCost then
		p.bombFactoryAcc -= factoryCost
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
		if MatchState.hasCollab(p, "C019") then
			gainGold(m, p, 2, "C019")
		end
	end
	-- A099 콤보 마스터
	if MatchState.hasAugment(p, "A099") and stats.newNormalMelds >= 3 and (p.roundUses.A099 or 0) < 1 then
		MatchState.recordUsed(p, "A099")
		markR1(m, p)
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 2, {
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
	-- C021 융단 폭격 (Special collab)
	if fireC021 then
		MatchState.recordUsed(p, "C021")
		MatchState.addEvent(m, "combo", { seat = seat, source = "C021", text = "콜라보: 융단 폭격!" })
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 2, {
				sourceId = "C021", fromCommit = true, isSingleTarget = false, allowEcho = false,
			})
		end
	end
	-- C036 핵전쟁 (Transcendent collab)
	if fireC036 then
		MatchState.recordUsed(p, "C036")
		MatchState.addEvent(m, "combo", { seat = seat, source = "C036", text = "초월 콜라보: 핵전쟁!" })
		for _, os in ipairs(opps) do
			AttackResolver.resolve(m, seat, os, 6, {
				sourceId = "C036", fromCommit = true, isSingleTarget = false, isTranscendent = true, allowEcho = false,
			})
		end
	end

	-- 5) Gold / Joker / Conversion / Curse phase (ID ascending).
	-- A011 조커 조각
	if MatchState.hasAugment(p, "A011") and prevUsed < 5 and p.roundUsedTotal >= 5 and (p.roundUses.A011 or 0) < 1 then
		MatchState.recordUsed(p, "A011")
		markR1(m, p)
		jokerize(m, p, 1, "A011")
		if MatchState.hasCollab(p, "C006") then
			gainGold(m, p, 3, "C006")
		end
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
	if not override.A020 and MatchState.hasAugment(p, "A020") and stats.hasPure4Color and (p.roundUses.A020 or 0) < 2 then
		MatchState.recordUsed(p, "A020")
		markR1(m, p)
		jokerize(m, p, 2, "A020")
	end
	-- A024 황금 손길
	if MatchState.hasAugment(p, "A024") and stats.newNormalMelds > 0 then
		local cap = 3 + (if MatchState.hasCollab(p, "C023") then 2 else 0)
		local gain = math.min(cap, stats.newNormalMelds)
		gainGold(m, p, gain, "A024")
		markR1(m, p)
	end
	-- A026 황금 타일
	if MatchState.hasAugment(p, "A026") and stats.hasPure4Color then
		gainGold(m, p, 3, "A026")
		markR1(m, p)
	end
	-- A028 장인 보너스
	if MatchState.hasAugment(p, "A028") then
		local goldCap = 8 + (if MatchState.hasCollab(p, "C007") then 4 else 0)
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
		local pay = VAULT_PAYOUT[stage] + (if MatchState.hasCollab(p, "C010") then 2 else 0)
		gainGold(m, p, pay, "A033")
		markR1(m, p)
		MatchState.addEvent(m, "effect", { seat = seat, source = "A033", text = string.format("지하 금고 %d단계 개방 +%dG", stage, pay) })
		if stage == 4 then
			if MatchState.hasCollab(p, "C024") and not p.matchCounts.C024_paid then
				p.matchCounts.C024_paid = 1
				p.pendingFreePrism += 1
				MatchState.addEvent(m, "combo", { seat = seat, source = "C024", text = "인생 역전! 무료 프리즘 예약" })
			end
			if MatchState.hasCollab(p, "C031") and (p.roundUses.C031 or 0) < 1 then
				MatchState.recordUsed(p, "C031")
				MatchState.addEvent(m, "combo", { seat = seat, source = "C031", text = "폭발하는 금고!" })
				for _, os in ipairs(opps) do
					AttackResolver.resolve(m, seat, os, 3, {
						sourceId = "C031", fromCommit = true, isSingleTarget = false, allowEcho = false,
					})
				end
			end
		end
	end
	-- A044 복수심
	if MatchState.hasAugment(p, "A044") and not isExtraTurn and p.vengeancePending and (p.roundUses.A044 or 0) < 2 then
		p.vengeancePending = false
		MatchState.recordUsed(p, "A044")
		markR1(m, p)
		jokerize(m, p, 1, "A044")
	end
	-- A058 시간 도둑
	if MatchState.hasAugment(p, "A058") and stats.maxPureRun >= 5 and (p.roundUses.A058 or 0) < 1 then
		MatchState.recordUsed(p, "A058")
		markR1(m, p)
		if targetSeat then
			m.players[targetSeat].timeCurse = math.max(m.players[targetSeat].timeCurse, 5)
			MatchState.addEvent(m, "effect", { seat = targetSeat, source = "A058", text = "시간 도둑 -5초" })
		end
	end
	-- A061 행운의 동전
	if MatchState.hasAugment(p, "A061") and not isExtraTurn and stats.usedCount >= 3 then
		if MatchState.rand(m, 2) == 1 then
			gainGold(m, p, 2, "A061")
			markR1(m, p)
		end
	end
	-- A067 잭팟
	if MatchState.hasAugment(p, "A067") and stats.maxPureRun >= 5 and (p.roundUses.A067 or 0) < 1 then
		if MatchState.rand(m, 100) <= 20 then
			MatchState.recordUsed(p, "A067")
			gainGold(m, p, 8, "A067")
			markR1(m, p)
		end
	end
	-- A080 창조신
	if MatchState.hasAugment(p, "A080") and stats.hasPure4Color and (p.roundUses.A080 or 0) < 1 then
		MatchState.recordUsed(p, "A080")
		p.nextTurnFreeConvert += 3
		markR1(m, p)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A080", text = "창조신 변환권 +3" })
	end
	-- A092 콤보 입문
	if MatchState.hasAugment(p, "A092") and stats.usedCount >= 4 then
		gainGold(m, p, 2, "A092")
		markR1(m, p)
	end
	-- A097 완벽주의자
	if MatchState.hasAugment(p, "A097") and not isExtraTurn and stats.usedCount >= 6 and (p.roundUses.A097 or 0) < 1 then
		MatchState.recordUsed(p, "A097")
		p.nextTurnFreeConvert += 1
		markR1(m, p)
		MatchState.addEvent(m, "convert", { seat = seat, source = "A097", text = "완벽주의자 변환권 +1" })
	end
	-- A098 테이블의 지배자
	if MatchState.hasAugment(p, "A098") and stats.existingMovedCount >= 6 and stats.usedCount >= 3 and (p.roundUses.A098 or 0) < 2 then
		MatchState.recordUsed(p, "A098")
		markR1(m, p)
		jokerize(m, p, 1, "A098")
	end
	-- C026 시간 폭주
	if isExtraTurn and MatchState.hasCollab(p, "C026") and stats.usedCount >= 3 and (p.roundUses.C026 or 0) < 1 then
		MatchState.recordUsed(p, "C026")
		jokerize(m, p, 1, "C026")
		MatchState.addEvent(m, "combo", { seat = seat, source = "C026", text = "시간 폭주!" })
	end
	-- C037 광대의 신
	if fireC037 then
		MatchState.recordUsed(p, "C037")
		jokerize(m, p, 3, "C037")
		MatchState.addEvent(m, "combo", { seat = seat, source = "C037", text = "초월 콜라보: 광대의 신!" })
	end
	-- C040 엑조디아
	if not isExtraTurn and MatchState.hasCollab(p, "C040") and not p.matchCounts.C040_paid then
		local prog = p.exodiaProgress
		local usedThisTurn = false
		local function checkEx(key, ok)
			if ok and not usedThisTurn and not prog[key] then
				prog[key] = m.turnId
				usedThisTurn = true
			end
		end
		checkEx("c4", stats.has4ColorSet)
		checkEx("p5", stats.maxPureRun >= 5)
		checkEx("a84", stats.hasRule and stats.hasRule.A084)
		checkEx("cyc", stats.hasRule and (stats.hasRule.A082 or stats.hasRule.A089))
		checkEx("a90", stats.hasRule and stats.hasRule.A090)
		if prog.c4 and prog.p5 and prog.a84 and prog.cyc and prog.a90 then
			p.matchCounts.C040_paid = 1
			p.nextTurnFreeConvert += 3
			MatchState.addEvent(m, "combo", { seat = seat, source = "C040", text = "엑조디아 완성! 변환권 +3" })
		end
	end

	-- 6) Extra turn queue (§4.5: max 1/base turn, max 2 consecutive via C038 only, max 3/round).
	p.extraQueued = nil
	if p.extraTurnsUsed < m.C.maxExtraPerRound then
		if isExtraTurn then
			if p.lastExtraSource == "A060" and MatchState.hasCollab(p, "C038")
				and (p.roundUses.C038 or 0) < 1 and stats.usedCount >= 3
				and p.consecutiveExtra < m.C.maxConsecutiveExtra
			then
				MatchState.recordUsed(p, "C038")
				p.extraQueued = "C038"
				MatchState.addEvent(m, "extra", { seat = seat, source = "C038", text = "시간의 특이점! 추가 턴" })
			end
		else
			local sprintMax = 1 + (if MatchState.hasCollab(p, "C014") then 1 else 0)
			if MatchState.hasAugment(p, "A053") and stats.hasPure4Color and (p.roundUses.A053 or 0) < sprintMax then
				MatchState.recordUsed(p, "A053")
				p.extraQueued = "A053"
				markR1(m, p)
				if MatchState.hasCollab(p, "C011") and p.attackedSinceLastTurn then
					jokerize(m, p, 1, "C011")
				end
				if MatchState.hasCollab(p, "C032") and (p.roundUses.C032 or 0) < 1 then
					MatchState.recordUsed(p, "C032")
					jokerize(m, p, 1, "C032")
				end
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

	if not isExtraTurn then
		p.attackedSinceLastTurn = false
	end
end

function EffectQueue.onBaseTurnZeroPlace(m, seat)
	local p = m.players[seat]
	-- A033 지하 금고: stage +1 (max 4), persists across rounds!
	if MatchState.hasAugment(p, "A033") then
		p.vaultStage = math.min(4, p.vaultStage + 1)
		markR1(m, p)
		MatchState.addEvent(m, "effect", { seat = seat, source = "A033", text = "금고 단계 " .. p.vaultStage })
	end
	-- A056 시간 저장: +2s (max +4s) for next base turn.
	if MatchState.hasAugment(p, "A056") then
		p.savedTime = math.min(4, p.savedTime + 2)
		markR1(m, p)
		MatchState.emitAugment(m, "effect", "A056", { seat = seat, text = "다음 턴 +" .. p.savedTime .. "초" })
	end
	-- Base turn gold (+1G for draw/pass).
	gainGold(m, p, 1, "base")
	p.attackedSinceLastTurn = false
end

function EffectQueue.onNonFinalRoundEnd(m, results)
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
		rowGold += gainGold(m, p, m.C.roundEndGold, "round_end")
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
		if MatchState.hasCollab(p, "C033") and rankIdx == 2 then
			rowGold += gainGold(m, p, 3, "C033")
			p.nextRoundBonusJoker += 1
		end
		if MatchState.hasCollab(p, "C035") and p.startedSoleLast and rankIdx == 1 and not p.matchCounts.C035_paid then
			p.matchCounts.C035_paid = 1
			rowGold += gainGold(m, p, 6, "C035")
		end
		r.gold = rowGold
		p.wasLastPrevRound = (rankIdx == #results)
	end
end

return EffectQueue
