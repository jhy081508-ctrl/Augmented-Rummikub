-- RUMMY CHAOS TurnTransaction: nonce/matchId/turnId dedup, atomic commit, draw/retry, round settlement & timers.
-- Zero Roblox globals.

local MatchState = require("./MatchState")
local ShopService = require("./ShopService")
local EffectQueue = require("./EffectQueue")

local TimeControl = require("./TimeControl")
local Prism = require("./Prism")
local Six=require("./SeasonSix")
local Special=require("./SpecialTiles")
local TurnTransaction = {}

local function beginTurn(m:MatchState.RoundState, seat, now, extra)
	m.active = seat
	m.turn += 1
	m.turnId += 1
	m.revision += 1
	m.stats.turns += 1
	local player=m.players[seat]
	player.extraTurn=extra==true
	if extra then
		m.turnStartTime=now
		m.deadline=now+m.C.turnSeconds
		MatchState.snapshotTurnStart(m,player)
	else
		EffectQueue.onBaseTurnStart(m, seat, now)
		if player.timeCap then m.deadline=math.min(m.deadline,now+player.timeCap) player.timeCap=nil end
	end
	if m.deadline > m.roundDeadline then
		m.deadline = m.roundDeadline
	end
end

local function startRound(m:MatchState.RoundState, now)
	m.cleaveResume=nil
	m.prismClaim, m.prismResult, m.review, m.lastPlay = nil, nil, nil, nil
	for id,t in pairs(m.tiles) do if t.special then m.tiles[id]=nil end end
	EffectQueue.onRoundStart(m)
	m.phase = "turn"
	m.roundDeadline = now + m.C.roundSeconds
	m.revision += 1
	beginTurn(m, m.first, now)
end

-- Sole VP-modification site in the entire codebase (§1).
local function awardRoundWin(m:MatchState.RoundState, winnerSeat)
	local p = m.players[winnerSeat]
	local points = 1
	p.vp += points
	return points
end

-- Freeze an already-scored board for the room. The next clock starts on
-- the actual transition, so no time is borrowed from the shop or the draft.
local function exitReview(m, now)
	if m.winner then
		m.phase = "over"
		m.deadline = now + m.C.overSeconds
		m.revision += 1
	elseif m.round + 2 <= m.C.freePicks then
		ShopService.startRoundDraft(m, now)
	else
		ShopService.startShop(m, now)
	end
end

local function settleRound(m:MatchState.RoundState, forcedWinnerSeat, reason, now)
	if m.phase == "review" or m.phase == "over" then return end
	-- Safely return any unresolved tile discovery options to the pile without altering hands.
	for _, pl in ipairs(m.players) do
		if pl.pendingDrawPick then
			local meta = pl.pendingDrawPickMeta
			for _, id in ipairs(pl.pendingDrawPick) do
				if meta and meta.tempJokerOrig and meta.tempJokerOrig.id == id then
					local t = m.tiles[id]
					if t then
						t.n = meta.tempJokerOrig.n
						t.c = meta.tempJokerOrig.c
						t.joker = meta.tempJokerOrig.joker
						t.converted = meta.tempJokerOrig.converted
					end
				end
				table.insert(m.pile, id)
			end
			pl.pendingDrawPick = nil
			pl.pendingDrawPickMeta = nil
		end
	end

	for _, player in ipairs(m.players) do MatchState.trimJokers(m, player) end
	local ranked = MatchState.rankPlayers(m)
	if forcedWinnerSeat then
		-- A hand-clear or a server-confirmed finisher ranks ahead of hand size.
		for i, r in ipairs(ranked) do
			if r.seat == forcedWinnerSeat then
				table.remove(ranked, i)
				table.insert(ranked, 1, r)
				break
			end
		end
	end
	local winSeat = ranked[1].seat
	local points = awardRoundWin(m, winSeat)
	for i, r in ipairs(ranked) do
		r.rank = i
		r.points = if i == 1 then points else 0
		r.gold = 0
	end
	m.results = ranked
	local finish = m.prismClaim
	m.prismClaim = nil
	MatchState.logHistory(m, string.format("판 %d 종료 (%s) · %d번 +%d승점", m.round, reason, winSeat, points))

	local matchWinner, matchRule
	local special = finish ~= nil
	if m.players[winSeat].vp >= m.targetVP then
		matchWinner, matchRule = winSeat, "target"
	elseif m.round >= m.C.maxRounds then
		matchWinner, matchRule = MatchState.overallLeader(m), "cap"
	end

	-- The round winner and the match winner may differ at the round cap.
	if finish and finish.seat == winSeat then
		local stats = m.players[winSeat].stats
		stats.finishWins = (stats.finishWins or 0) + 1
		m.prismResult = { seat = winSeat, id = finish.id, text = finish.text,
			points = points, match = matchWinner == winSeat }
		MatchState.emitAugment(m, "prism_win", finish.id, {
			seat = winSeat, text = finish.text, verdict = finish.verdict, points = points, match = matchWinner == winSeat,
		})
	end

	if matchWinner then
		m.winner = matchWinner
		MatchState.addEvent(m, "match_win", { seat = matchWinner, text = "최종 우승!" })
		MatchState.logHistory(m, string.format("매치 종료! 최종 우승: %d번", matchWinner))
	else
		MatchState.addEvent(m, "round_win", { seat = winSeat, text = "판 " .. m.round .. " 승리! +" .. points .. "승점" })
		EffectQueue.onNonFinalRoundEnd(m, ranked)
	end

	if m.showReview then
		local span = (finish and m.C.finisherSeconds[finish.id]) or m.C.boardReviewSeconds
		local kind = if special then "combo"
			elseif forcedWinnerSeat then "hand"
			elseif #m.pile == 0 and m.emptyPasses >= m.C.emptyPassLimit then "passes" else "clock"
		m.review = {
			kind = kind, seat = winSeat, matchRule = matchRule, seconds = span,
			nextPhase = if matchWinner then "over" elseif m.round + 2 <= m.C.freePicks then "round_draft" else "shop",
		}
		m.phase, m.deadline = "review", now + span
		m.revision += 1
	else
		exitReview(m, now)
	end
end

-- Settle only after all effects in the successful command have resolved.
local function settlePrism(m, now)
	local claim = m.prismClaim
	if not claim then return false end
	settleRound(m, claim.seat, m.C.comboById[claim.id].name, now)
	return true
end

TurnTransaction.settleRound = settleRound
TurnTransaction.startRound = startRound

local function advanceTurn(m:MatchState.RoundState, now)
	local p = m.players[m.active]
	p.finish=nil
	if not p.extraTurn then
		p.taunt=nil
		MatchState.endEclipseTurn(p)
	end
	-- Promote earned conversion rights right away so the player can use them off-turn too.
	if p.nextTurnFreeConvert > 0 then
		p.pendingFreeConvert += p.nextTurnFreeConvert
		p.nextTurnFreeConvert = 0
	end
	if p.nextTurnHalfConvert > 0 then
		p.pendingHalfConvert += p.nextTurnHalfConvert
		p.nextTurnHalfConvert = 0
	end
	if p.roundUses.extra then
		p.roundUses.extra=nil
		MatchState.logHistory(m,p.seat.."번 · 추가 턴")
		beginTurn(m,p.seat,now,true)
	else
		if m.cleaveResume then
			m.active=m.cleaveResume
			m.cleaveResume=nil
		end
		beginTurn(m, TimeControl.nextSeat(m), now)
	end
end

local function finishZeroPlaceTurn(m:MatchState.RoundState, seat, drew, now)
	if drew then
		m.emptyPasses = 0
	else
		m.emptyPasses += 1
	end
	local player=m.players[seat]
	Six.missions(m,player,nil)
	if player.roundUses.breath then player.roundUses.breath=0 end
	if not player.extraTurn then
		for _,caster in ipairs(m.players) do
			if caster.singular and caster.singular[seat] then
				caster.singular[seat]=nil
				if not next(caster.singular) then settleRound(m,caster.seat,"시간 특이점",now) return end
			end
		end
	end
	EffectQueue.onBaseTurnZeroPlace(m, seat)
	if settlePrism(m, now) then return end
	if #m.pile == 0 and m.emptyPasses >= m.C.emptyPassLimit then
		m.stats.emptyEnds += 1
		settleRound(m, nil, "더미 소진 4연속 패스", now)
		return
	end
	advanceTurn(m, now)
end

local function applyDrawTile(m:MatchState.RoundState, p, tileId)
	table.insert(p.hand, tileId)
	local t = m.tiles[tileId]
	-- The fourth eligible draw guarantees the once-per-round joker.
	if t and not t.joker and t.n ~= 0 and MatchState.hasAugment(p, "A012") and not p.roundUses.A012 then
		p.clownDraws += 1
		if p.clownDraws>=4 or MatchState.rand(m,100)<=25 then
			MatchState.recordUsed(p,"A012")
			m.TilePool.convertTile(m.tiles, tileId, 0, 0, true)
			if m.round == 1 then p.stats.round1Triggers += 1 end
			MatchState.addEvent(m, "joker", { seat = p.seat, source = "A012", count = 1, text = "행운의 광대!" })
		end
	end
end

local function afterDraw(m:MatchState.RoundState, p, now)
	-- A052 재시도: once per round on base turn, stay in turn to try placing in remaining time (drawn tile NOT in H0!).
	if not p.retryActive and MatchState.hasAugment(p, "A052")
		and (p.roundUses.A052 or 0) < 1 and now < m.deadline
	then
		MatchState.recordUsed(p, "A052")
		p.retryActive = true
		p.turnEdited = false
		if m.round == 1 then p.stats.round1Triggers += 1 end
		m.revision += 1
		MatchState.addEvent(m, "effect", { seat = p.seat, source = "A052", text = "재시도! 남은 시간에 배치 가능" })
		return
	end
	finishZeroPlaceTurn(m, p.seat, true, now)
end

local function doDraw(m:MatchState.RoundState, seat, now)
	local p = m.players[seat]
	if #m.pile == 0 then
		MatchState.logHistory(m, string.format("%d번 패스 (더미 소진)", seat))
		finishZeroPlaceTurn(m, seat, false, now)
		return
	end
	p.stats.draws += 1
	-- A101 draws offer three tiles. C044 adds two more choices.
	if #m.pile >= 2 and not p.pendingDrawPick and MatchState.hasAugment(p, "A101") then
		local eye = MatchState.hasCollab(p, "C044")
		local cnt = if eye then 5 else 3
		local title = if eye then "전지전능의 눈 · 5장 중 1장 선택" else "삼지선다: 3장 중 1장 선택"
		local ok = EffectQueue.openTilePick(m, p, {
			count = cnt,
			source = if eye then "C044" else "A101",
			title = title,
			endTurn = true,
		})
		if ok then
			if m.round == 1 then p.stats.round1Triggers += 1 end
			MatchState.emitAugment(m, "luck", if eye then "C044" else "A101", { seat = seat, text = title })
			return
		end
	end
	-- A104 also opens its own reveal, even without a second augment.
	if #m.pile >= 2 and MatchState.hasAugment(p,"A104") and not p.roundUses.A104 and not p.roundUses.oraclePeek then
		if EffectQueue.openTilePick(m,p,{count=2,source="A104",title="예언자의 조커 · 2장 중 선택",endTurn=true}) then
			p.roundUses.oraclePeek=1
			return
		end
	end
	if #m.pile >= 2 and not p.pendingDrawPick and MatchState.hasAugment(p, "A062")
		and ((p.roundUses.A062 or 0)<2)
	then
		local ok = EffectQueue.openTilePick(m, p, {
			count = 2,
			source = "A062",
			title = "행운의 뽑기: 2장 중 1장 선택",
			endTurn = true,
		})
		if ok then
			MatchState.recordUsed(p,"A062")
			if m.round == 1 then p.stats.round1Triggers += 1 end
			MatchState.addEvent(m, "luck", { seat = seat, source = "A062", text = "행운의 뽑기! 2장 중 선택" })
			return
		end
	end
	local drawn = m.TilePool.draw(m.pile, 1)
	applyDrawTile(m, p, drawn[1])
	MatchState.logHistory(m, string.format("%d번 1장 뽑기", seat))
	afterDraw(m, p, now)
end

local function checkNonce(p, action)
	if action.nonce == nil then
		return true
	end
	local key = tostring(action.nonce)
	if p.seenNonces[key] then
		return false
	end
	p.seenNonces[key] = true
	-- Keep bounded memory.
	local cnt = 0
	for _ in pairs(p.seenNonces) do
		cnt += 1
	end
	if cnt > 256 then
		table.clear(p.seenNonces)
		p.seenNonces[key] = true
	end
	return true
end

local function command(m:MatchState.RoundState, seat, action, now)
	local p = m.players[seat]
	if not p then
		return "존재하지 않는 플레이어예요."
	end
	if type(action) ~= "table" or type(action.op) ~= "string" then
		return "잘못된 요청이에요."
	end
	if action.matchId ~= nil and action.matchId ~= m.matchId then
		return "매치 ID가 일치하지 않아요."
	end
	if m.phase == "review" then return "마지막 보드를 확인하는 중이에요." end
	if not checkNonce(p, action) then
		return "중복 요청이에요."
	end

	local latePick = action.op == "pickDraw"
	local op: string = action.op
	if m.phase == "turn" and action.turnId ~= nil and action.turnId ~= m.turnId and not latePick then
		return "턴이 이미 변경됐어요."
	end
	if op == "target" then
		if m.phase ~= "turn" then
			return "진행 중인 판이 아니에요."
		end
		local t = action.target
		if t == nil then
			p.selectedTarget = nil
			return nil
		end
		if type(t) ~= "number" or t == seat or not m.players[t] then
			return "공격 대상이 올바르지 않아요."
		end
		p.selectedTarget = t
		return nil
	end

	-- Draft phases
	if m.phase == "draft1" or m.phase == "draft2" or m.phase == "round_draft" then
		if op == "pick" then
			local err = ShopService.pickDraft(m, p, action.slot or 1, action.replaceId)
			if err then return err end
			if ShopService.allReady(m) then
				if m.phase == "draft1" then
					ShopService.startDraft2(m, now)
				elseif m.phase == "draft2" then
					startRound(m, now)
				else
					ShopService.startShop(m, now)
				end
			end
			return nil
		elseif op == "skip" then
			local err = ShopService.skipDraft(m, p)
			if err then return err end
			if ShopService.allReady(m) then
				ShopService.startShop(m, now)
			end
			return nil
		end
		return "선택 단계에서 허용되지 않은 요청이에요."
	end

	-- Shop phase
	if m.phase == "shop" then
		local readyOnly = op == "ready"
		if not m.shopOpen and not readyOnly then return "상점이 열리지 않았어요." end
		if op == "buy" then
			if p.ready then return "이미 준비 완료했어요." end
			return ShopService.buy(m, p, action.slot, action.replaceId)
		elseif op == "order" then
			if p.ready then return "이미 준비 완료했어요." end
			return ShopService.order(m,p,action)
		elseif op == "reroll" then
			if p.ready then return "이미 준비 완료했어요." end
			return ShopService.reroll(m, p)
		elseif op == "toggleLock" then
			if p.ready then return "이미 준비 완료했어요." end
			return ShopService.toggleLock(m, p, action.slot)
		elseif op == "buyItem" then
			if p.ready then return "이미 준비 완료했어요." end
			return ShopService.buyItem(m, p, action.item, action.replaceId)
		elseif op == "claimFree" then
			if p.ready then return "이미 준비 완료했어요." end
			return ShopService.claimFreeOffer(m, p, action.accept == true, action.replaceId)
		elseif op == "ready" then
			p.ready = true
			if ShopService.allReady(m) then
				for _, pl in ipairs(m.players) do
					ShopService.saveLockedForNextShop(pl)
				end
				startRound(m, now)
			end
			return nil
		end
		return "상점 단계에서 허용되지 않은 요청이에요."
	end

	if m.phase ~= "turn" then
		return "현재 입력을 받을 수 없는 상태예요."
	end
	if now >= m.roundDeadline then
		settleRound(m, nil, "판 시간 종료", now)
		return nil
	end

	-- The network request can arrive after the deadline but before the next server tick.
	if seat == m.active and now >= m.deadline then
		return "턴 시간이 초과됐어요."
	end

	if p.bet then
		if op~="bet" or (action.choice~=1 and action.choice~=2) then return "추첨 결과를 선택하세요." end
		local close=p.bet.id=="A067"
		EffectQueue.resolveBet(m,p,action.choice)
		if close and not p.finish then advanceTurn(m,now) end
		return nil
	end
	if p.finish and op~="special" then
		if op=="skipFinish" and seat==m.active then advanceTurn(m,now) return nil end
		return "마무리 타일을 사용하거나 턴을 종료하세요."
	end
	if op=="mobileBuy" or op=="mobileRoll" then
		if not p.owned.A182 or seat~=m.active or p.extraTurn or p.pendingDrawPick or p.retryActive or p.turnEdited or p.prison>0 or not p.shelf or p.offer~=p.shelf then return "기본 턴의 안전한 구간에서 이용하세요." end
		if op=="mobileBuy" then return ShopService.buy(m,p,action.slot,action.replaceId) end
		return ShopService.reroll(m,p)
	end
	-- Allow ANY seat to complete their pending tile discovery pick (on-turn or off-turn!).
	if op == "pickDraw" then
		if not p.pendingDrawPick then
			return "선택할 뽑기 카드가 없어요."
		end
		local chosen, meta = EffectQueue.resolveTilePick(m, p, action.pick or 1)
		if not chosen then
			return "선택할 뽑기 카드가 없어요."
		end
		-- Count actual selections only, before any A012 conversion on receipt.
		Prism.pick(m, p, chosen)
		if meta and meta.endTurn then
			applyDrawTile(m, p, chosen)
			if not settlePrism(m, now) then afterDraw(m, p, now) end
		else
			table.insert(p.hand, chosen)
			m.revision += 1
			MatchState.addEvent(m, "luck", { seat = seat, source = (meta and meta.source) or "scry", text = "탐색 타일 획득!" })
			settlePrism(m, now)
		end
		return nil
	end

	if p.prison > 0 and (op == "use" or op == "returnChosen" or op == "convert") then
		return "무량공처에서 벗어나면 능력을 쓸 수 있어요."
	end

	if (op == "use" or op == "returnChosen" or op == "convert") and next(p.seals) then
		local denied = "봉인된 패는 사용할 수 없어요."
		if p.seals[action.tile] or p.seals[action.refTile] or p.seals[action.jokerTile] then return denied end
		if type(action.tiles) == "table" then
			for _, id in ipairs(action.tiles) do
				if p.seals[id] then return denied end
			end
		end
	end
	if op == "use" then
		if p.pendingDrawPick or (seat == m.active and p.retryActive) then
			return "지금은 능력을 쓸 수 없어요."
		end
		local cleave=action.id=="A165" and p.combos.C055
		local current=m.players[m.active]
		if cleave and (current.pendingDrawPick or current.bet or current.finish or current.retryActive or m.cleaveResume) then
			return "진행 중인 선택이나 마무리 턴이 끝나면 사용하세요."
		end
		local err = EffectQueue.executeManualAbility(m, seat, action, now)
		if not err and cleave then
			m.cleaveResume=m.active
			if not current.extraTurn then
				current.taunt=nil
				MatchState.endEclipseTurn(current)
			end
			current.roundUses.breath=nil
			m.turnDuration=m.C.turnSeconds
			m.flashCaster=nil
			beginTurn(m,seat,now,true)
			return nil
		end
		if not err then settlePrism(m, now) end
		return err
	elseif op == "returnChosen" then
		if seat == m.active and p.retryActive then return "재시도 중에는 반납할 수 없어요." end
		local err = MatchState.returnChosen(m,p,action.tiles,p.pendingReturn,"return")
		if not err then p.pendingReturn -= #action.tiles end
		return err
	elseif op == "convert" then
		if p.pendingDrawPick or (seat == m.active and p.retryActive) then
			return "지금은 변환권을 쓸 수 없어요."
		end
		return EffectQueue.executeConvert(m, seat, action)
	end

	if seat ~= m.active then
		return "내 차례가 아니에요."
	end

	if p.pendingDrawPick then
		return "먼저 탐색 타일 중 1장을 선택하세요."
	end

	local plan
	if op=="special" then
		if action.turnId==nil and action.session~=nil then return "턴 정보를 다시 확인하세요." end
		local err,mode,data=Special.prepare(m,p,action)
		if err then return err end
		if mode=="stay" then return nil end
		if mode=="end" then advanceTurn(m,now) return nil end
		if mode~="play" then
			m.prismClaim={seat=seat,id=mode,text=m.C.comboById[mode].summary,rank=1}
			settlePrism(m,now)
			return nil
		end
		plan=data
		op="play"
	end
	if op == "endRetry" then
		if not p.retryActive then return "재시도 상태가 아니에요." end
		p.retryActive = false
		finishZeroPlaceTurn(m, seat, true, now)
		return nil
	elseif op == "draw" then
		-- This seat responded before the deadline. Optional discovery and retry
		-- prompts can still expire, but the caster cannot collect a C038 bonus.
		m.flashCaster = nil
		if p.retryActive then
			p.retryActive = false
			finishZeroPlaceTurn(m, seat, true, now)
			return nil
		end
		doDraw(m, seat, now)
		return nil
	elseif op == "play" then
		local handSet = {}
		for _, id in ipairs(p.hand) do
			if not p.seals[id] then handSet[id] = true end
		end
		local specialRem = MatchState.specialRemaining(m, p)
		local proposal = if plan then plan.board else action.board
		if plan and plan.key then handSet[plan.key]=true end
		if plan and plan.second then handSet[plan.second.key]=true end
		if p.eclipsed and not plan then
			-- The player sees a blank surface. Append only their new melds to the
			-- authoritative board. The normal validator rejects duplicate/foreign tiles.
			if type(proposal) ~= "table" or #proposal > #p.hand then
				return "암흑 속에서는 손패만으로 새 조합을 만드세요."
			end
			local merged = m.Rules.copyBoard(m.board)
			for _, group in ipairs(proposal) do table.insert(merged, group) end
			proposal = merged
		end
		local res, err = m.Rules.validate(m.board, p.turnH0, handSet, if plan then plan.tiles else m.tiles, proposal, p.owned, p.combos, specialRem, seat)
		if not res then
			return err
		end
		for id in pairs(res.placedIds or res.usedIds) do
			if p.seals[id] then return "봉인된 패는 보드에 놓을 수 없어요." end
		end
		if not Special.allowed(m,p,res.board) then return "도발 또는 특수 타일로 고정된 조합입니다." end
		res.previous=m.board
		if plan then
			m.tiles=plan.tiles
			for _,part in ipairs({plan,plan.second}) do
				if not part.key then continue end
				res.placedIds[part.key]=nil
				res.placedCount-=1
				handSet[part.key]=nil
			end
		end
		if not p.extraTurn then
			for _,caster in ipairs(m.players) do if caster.singular and caster.singular[seat] then caster.singular=nil end end
		end
		-- Atomic commit!
		m.board = res.board
		local placedSet = {}
		m.lastPlay = { seat = seat, ids = {} }
		for _, g in ipairs(res.board) do
			for _, id in ipairs(g.ids) do
				placedSet[id] = true
				if handSet[id] then
					m.tiles[id].placedBy = seat
					table.insert(m.lastPlay.ids, id)
				end
			end
		end
		local nextHand = {}
		for _, id in ipairs(p.hand) do
			if not placedSet[id] then
				table.insert(nextHand, id)
			end
		end
		p.hand = nextHand
		p.retryActive = false
		p.turnEdited = true
		p.stats.commits += 1
		m.emptyPasses = 0
		MatchState.logHistory(m, tostring(seat) .. "번 " .. tostring(res.placedCount) .. "장 배치")

		-- §4.2 Pipeline: effects -> attack/defense/reflect -> gold/convert -> next-seat clock marks.
		if p.roundUses.breath and not plan then p.roundUses.breath=0 end
		res.purple=plan and ((plan.second and plan.index<=2) or (plan.index==1 and p.roundUses.used2) or (plan.index==2 and p.roundUses.used1))
		local wentOut=#p.hand==0
		m.submissionId=(m.submissionId or 0)+1
		res.submissionId=m.submissionId
		res.breathCast=plan and plan.index>=7 and plan.index<=9
		res.baseTurn=not p.extraTurn
		if p.extraTurn then
			-- Do not reapply base-turn income or submission passives.
			local awakened=require("./Awakened")
			awakened.notesOnCommit(m,p,res)
			if res.breathCast then awakened.countBreath(m,p) end
		else
			EffectQueue.onCommit(m, seat, res)
		end
		local winner=Special.apply(m,p,plan)
		if winner then Prism.claim(m,p,winner,m.C.comboById[winner].summary) end
		Prism.commit(m, p, res)
		if m.prismClaim and m.prismClaim.seat~=seat and wentOut then
			m.prismClaim=nil settleRound(m,seat,"손패 0장 승리",now) return nil
		end
		if settlePrism(m, now) then return nil end

		if p.levels[8]==5 and not p.extraTurn and p.roundUses.turns>=2 and #res.newSpecialRules>=3 then
			settleRound(m,seat,"규칙 해방",now) return nil
		end
		-- §4.4 Win check MUST happen AFTER reflect/attacks (attacker hand may increase from reflect!).
		if #p.hand == 0 then
			settleRound(m, seat, "손패 0장 승리", now)
			return nil
		end

		if not p.finish and not p.bet then advanceTurn(m, now) end
		return nil
	end
	return "알 수 없는 명령이에요."
end

local function tick(m:MatchState.RoundState, now)
	if m.phase == "review" then
		if now < m.deadline then return false end
		exitReview(m, now)
		return true
	end
	if m.phase == "over" then
		return false
	end
	if m.phase == "draft1" or m.phase == "draft2" or m.phase == "round_draft" then
		local changed = false
		for _, pl in ipairs(m.players) do
			if pl.disconnected and not pl.ready then
				if #pl.build >= m.C.limit and m.phase == "round_draft" then
					pl.ready = true
				elseif pl.offer[1] then
					ShopService.grantAugment(m, pl, pl.offer[1].id)
					pl.ready = true
				else
					pl.ready = true
				end
				changed = true
			end
		end
		if ShopService.allReady(m) or now >= m.deadline then
			ShopService.resolveDraftTimeout(m)
			if m.phase == "draft1" then
				ShopService.startDraft2(m, now)
			elseif m.phase == "draft2" then
				startRound(m, now)
			else
				ShopService.startShop(m, now)
			end
			return true
		end
		return changed
	elseif m.phase == "shop" then
		local changed = false
		for _, pl in ipairs(m.players) do
			if pl.disconnected and not pl.ready then
				pl.ready = true
				changed = true
			end
		end
		if ShopService.allReady(m) or now >= m.deadline then
			for _, pl in ipairs(m.players) do
				ShopService.saveLockedForNextShop(pl)
			end
			startRound(m, now)
			return true
		end
		return changed
	elseif m.phase == "turn" then
		if now >= m.roundDeadline then
			m.stats.roundTimeouts += 1
			settleRound(m, nil, "판 제한 " .. m.C.roundSeconds .. "초 종료", now)
			return true
		end
		local p = m.players[m.active]
		if p and p.bet and (p.disconnected or now>=m.deadline) then
			local close=p.bet.id=="A067"
			EffectQueue.resolveBet(m,p,1)
			if close then advanceTurn(m,now) return true end
		end
		if p and p.finish and (p.disconnected or now>=m.deadline) then advanceTurn(m,now) return true end
		if p and p.disconnected then
			-- §8 Disconnect auto-pass.
			if p.pendingDrawPick then
				local chosen, meta = EffectQueue.resolveTilePick(m, p, 1)
				if chosen then
					if meta and meta.endTurn then
						applyDrawTile(m, p, chosen)
						finishZeroPlaceTurn(m, p.seat, true, now)
					else
						table.insert(p.hand, chosen)
						doDraw(m, p.seat, now)
					end
				else
					doDraw(m, p.seat, now)
				end
			elseif p.retryActive then
				p.retryActive = false
				finishZeroPlaceTurn(m, p.seat, true, now)
			else
				doDraw(m, p.seat, now)
				if p.pendingDrawPick then
					local chosen, meta = EffectQueue.resolveTilePick(m, p, 1)
					if chosen then
						applyDrawTile(m, p, chosen)
						if meta and meta.endTurn then
							finishZeroPlaceTurn(m, p.seat, true, now)
						end
					end
				end
			end
			return true
		end
		if now >= m.deadline then
			m.stats.turnTimeouts += 1
			p.stats.timeouts += 1
			TimeControl.timeout(m)
			if p.pendingDrawPick then
				local chosen, meta = EffectQueue.resolveTilePick(m, p, 1)
				if chosen and meta and meta.endTurn then
					applyDrawTile(m, p, chosen)
					finishZeroPlaceTurn(m, p.seat, true, now)
				else
					if chosen then table.insert(p.hand, chosen) end
					if #m.pile == 0 then
						finishZeroPlaceTurn(m, p.seat, false, now)
					else
						local drawn = m.TilePool.draw(m.pile, 1)
						applyDrawTile(m, p, drawn[1])
						finishZeroPlaceTurn(m, p.seat, true, now)
					end
				end
			elseif p.retryActive then
				p.retryActive = false
				finishZeroPlaceTurn(m, p.seat, true, now)
			else
				-- Timeout auto-draw (no A052 retry triggered since 0s remaining).
				if #m.pile == 0 then
					finishZeroPlaceTurn(m, p.seat, false, now)
				else
					local drawn = m.TilePool.draw(m.pile, 1)
					applyDrawTile(m, p, drawn[1])
					finishZeroPlaceTurn(m, p.seat, true, now)
				end
			end
			return true
		end
	end
	return false
end

-- Resolve the final rack, including off-turn trades, released seals and
-- reflected attacks. Never edit a proposed board or a rejected command.
local function trimRacks(m)
	if m.phase ~= "turn" then return end
	for _, player in ipairs(m.players) do
		MatchState.trimJokers(m, player)
	end
end

function TurnTransaction.command(m:MatchState.RoundState, seat, action, now)
	local err = command(m, seat, action, now)
	if not err and action.op ~= "target" then trimRacks(m) end
	return err
end

function TurnTransaction.tick(m:MatchState.RoundState, now)
	local changed = tick(m, now)
	if changed then trimRacks(m) end
	return changed
end

return TurnTransaction
