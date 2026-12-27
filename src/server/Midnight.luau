-- Active abilities in the Midnight collection. Never send exchanged tile IDs in public events.
local State = require("./MatchState")
local Attack = require("./AttackResolver")
local Midnight = {}

local function say(m, p, source, message, kind, to)
	State.emitAugment(m, kind or "effect", source, { seat = p.seat, text = message, to = to })
end

local function claim(m, p, id)
	if not State.hasAugment(p, id) or (p.roundUses[id] or 0) >= m.C.byId[id].limit.max then
		return false
	end
	State.recordUsed(p, id)
	if m.round == 1 then
		p.stats.round1Triggers += 1
	end
	return true
end

local function gold(m, p, id, n)
	local amount = State.addGold(m, p, n)
	State.emitAugment(m, "gold", id, { seat = p.seat, amount = amount, text = "+" .. amount .. "G" })
	return amount
end

local function half(m, p, id)
	p.pendingHalfConvert += 1
	say(m, p, id, "반자유 변환권 +1", "convert")
end

local function sweep(m, p, id, n, unbound)
	for _, q in ipairs(m.players) do
		if q ~= p then
			Attack.resolve(
				m,
				p.seat,
				q.seat,
				n,
				{ sourceId = id, isSingleTarget = false, unbound = unbound, isTranscendent = unbound }
			)
		end
	end
end

local function normal(m, p, id)
	local tile = m.tiles[id]
	return tile and not tile.joker and tile.n > 0 and table.find(p.hand, id)
end

local function candidates(m, p)
	local ids = {}
	for _, tid in ipairs(p.hand) do
		if not m.tiles[tid].joker then
			table.insert(ids, tid)
		end
	end
	return ids
end

local function highest(m, ids)
	local best = ids[1]
	for _, id in ipairs(ids) do
		if m.tiles[id].n > m.tiles[best].n then
			best = id
		end
	end
	return best
end

function Midnight.block(m: State.RoundState, q: State.RoundPlayer)
	if claim(m, q, "A117") then
		half(m, q, "A117")
		say(m, q, "A117", "손기술 무효", "block")
		return true
	end
	return false
end

local function takeCharge(m, p, q)
	-- Transfer one remaining activation only. Never move permanent ownership,
	-- temporary box items, recipe progress or the target's actual card.
	local eligible = {}
	for _, id in ipairs(q.build) do
		local item = m.C.byId[id]
		if
			item.kind ~= "passive"
			and item.tier <= 2
			and not State.hasAugment(p, id)
			and (q.roundUses[id] or 0) < State.maxUses(m, q, id)
		then
			table.insert(eligible, id)
		end
	end
	if #eligible == 0 then
		half(m, p, "A114")
		return false
	end
	local id = eligible[State.rand(m, #eligible)]
	State.recordUsed(q, id)
	p.stolen = id
	say(m, p, "A114", m.C.byId[id].name .. " 사용권 1회 탈취", "theft", q.seat)
	return true
end

function Midnight.heist(m: State.RoundState, p: State.RoundPlayer)
	if p.combos.C045 and not p.roundUses.C045 then
		State.recordUsed(p, "C045")
		local removed = State.grantReturn(m, p, 3, "C045")
		local converted = m.TilePool.jokerizeRandom(m.tiles, p.hand, 2, m.rng)
		say(m, p, "C045", "반납권 +" .. removed .. " · 조커 " .. #converted .. "장 · 전원 +3", "combo")
		sweep(m, p, "C045", 3, false)
	end
end

local function trick(m, p, q, a)
	local id = a.id
	if not q or q == p then
		return "상대를 선택하세요."
	end
	if q.pendingDrawPick then
		return "상대가 탐색 중이에요. 선택이 끝나면 다시 시도하세요."
	end
	if id == "A114" then
		if Midnight.block(m, q) or not takeCharge(m, p, q) then
			return nil
		end
	else
		local ours, theirs = candidates(m, p), candidates(m, q)
		if #ours == 0 or #theirs == 0 then
			return "두 사람 모두 일반 패가 필요해요."
		end
		if not normal(m, p, a.tile) then
			return "내 일반 패를 한 장 고르세요."
		end
		if id == "A118" then
			for i = #theirs, 1, -1 do
				if m.tiles[theirs[i]].n == m.tiles[a.tile].n then
					table.remove(theirs, i)
				end
			end
			if #theirs == 0 then
				return "상대에게 교환할 다른 숫자가 없어요."
			end
		end
		if id == "A116" and #m.pile == 0 then
			return "교체할 더미가 비었어요."
		end
		if Midnight.block(m, q) then
			return nil
		end
		local from = a.tile
		local other = if id == "A115" then highest(m, theirs) else theirs[State.rand(m, #theirs)]
		local i, j = table.find(p.hand, from), table.find(q.hand, other)
		if id == "A118" then
			local one, two = m.tiles[from], m.tiles[other]
			local n = one.n
			m.TilePool.convertTile(m.tiles, from, two.n, one.c, false)
			m.TilePool.convertTile(m.tiles, other, n, two.c, false)
		elseif id == "A116" then
			q.hand[j] = table.remove(m.pile)
			p.hand[i] = other
			table.insert(m.pile, from)
			m.TilePool.shuffle(m.pile, m.rng)
		else
			p.hand[i], q.hand[j] = other, from
		end
		say(
			m,
			p,
			id,
			if id == "A118"
				then "숫자 맞교환"
				elseif id == "A116" then "한 장 슬쩍!"
				else "한 장 바꿔치기",
			"theft",
			q.seat
		)
	end
	Midnight.heist(m, p)
	return nil
end

-- The reference tile stays in hand. Choose both physical IDs before moving either.
local function magnet(m, p, reference, payment)
	if not normal(m, p, reference) then
		return "기준으로 쓸 일반 패를 고르세요."
	end
	local kept = m.tiles[reference]
	local found = {}
	if payment == reference or not normal(m,p,payment) then return "반납할 다른 일반 패를 고르세요." end
	for i, tid in ipairs(m.pile) do
		local t = m.tiles[tid]
		if not t.joker and t.n == kept.n and t.c ~= kept.c then
			table.insert(found, i)
		end
	end
	if #found == 0 then
		return "더미에 맞는 짝이 없어요. 다른 패를 골라보세요."
	end
	local i, j = table.find(p.hand,payment), found[State.rand(m, #found)]
	p.hand[i], m.pile[j] = m.pile[j], p.hand[i]
	m.TilePool.shuffle(m.pile, m.rng)
	say(m, p, "A051", "짝패 획득!", "luck")
	return nil
end

local function forge(m, p, q, tile)
	if not q or q == p then
		return "상대를 고르세요."
	end
	if not normal(m, p, tile) then
		return "바꿀 일반 패를 고르세요."
	end
	local own = m.tiles[tile]
	local list = {}
	for _, tid in ipairs(q.hand) do
		local t = m.tiles[tid]
		if not t.joker and (t.n ~= own.n or t.c ~= own.c) then
			table.insert(list, t)
		end
	end
	if #list == 0 then
		return "복사할 수 있는 일반 패가 없어요."
	end
	if Midnight.block(m, q) then
		return nil
	end
	local copy = list[State.rand(m, #list)]
	m.TilePool.convertTile(m.tiles, tile, copy.n, copy.c, false)
	say(m, p, "A055", "복사 완료!", "theft", q.seat)
	return nil
end

type ManualRequest = { id: string, refTile: number?, tile: number?, tiles: { number }?, delta: number? }
type PickRequest = { count: number, source: string, replaceHandId: number?, title: string }

function Midnight.cast(
	m: State.RoundState,
	p: State.RoundPlayer,
	a: ManualRequest,
	target: number?,
	openPick: (State.RoundState, State.RoundPlayer, PickRequest) -> (boolean, string?)
): string?
	local id = a.id
	local opponent = if target then m.players[target] else nil
	if id == "A154" then
		if not normal(m,p,a.tile) then return "황금알에 새길 일반 패를 고르세요." end
		p.eggNumber, p.eggGold = m.tiles[a.tile].n, 3
		say(m,p,id,"황금알 3G · 부화 준비","gold")
	elseif id == "A145" then
		if not normal(m,p,a.tile) then return "폭탄을 심을 일반 패를 고르세요." end
		p.armedNumber=m.tiles[a.tile].n
		say(m,p,id,"시한폭탄 장전!","luck")
	elseif id == "A147" then
		if not opponent or opponent==p or opponent.pendingDrawPick then return "지금은 낚을 수 없는 표적이에요." end
		if not normal(m,p,a.refTile) or not normal(m,p,a.tile) or a.tile==a.refTile then
			return "남길 기준 패와 교환할 패를 각각 고르세요."
		end
		if Midnight.block(m,opponent) then return nil end
		local key=m.tiles[a.refTile]
		local matches={}
		for j,tid in ipairs(opponent.hand) do
			local t=m.tiles[tid]
			if not t.joker and t.c==key.c and math.abs(t.n-key.n)==1 then table.insert(matches,j) end
		end
		if #matches==0 then
			half(m,p,id)
		else
			local i=table.find(p.hand,a.tile)
			local j=matches[State.rand(m,#matches)]
			p.hand[i],opponent.hand[j]=opponent.hand[j],p.hand[i]
			say(m,p,id,"연속패를 낚았다!","theft",opponent.seat)
			Midnight.heist(m,p)
		end
	elseif id == "A149" then
		local list=a.tiles
		if type(list)~="table" or #list~=2 or list[1]==list[2] or not normal(m,p,list[1]) or not normal(m,p,list[2]) then
			return "서로 다른 일반 패 두 장을 고르세요."
		end
		local key,t=m.tiles[list[1]],m.tiles[list[2]]
		local n=if key.n==13 then 12 else key.n+1
		if t.n==n and t.c==key.c then return "이미 이어진 패예요." end
		m.TilePool.convertTile(m.tiles,list[2],n,key.c,false)
		say(m,p,id,key.n.." → "..n.." 연결!","convert")
	elseif id == "A045" then
		p.returnStamp = true
		say(m, p, id, "반송 대기 중")
	elseif id == "A051" then
		return magnet(m, p, a.refTile, a.tile)
	elseif id == "A055" then
		return forge(m, p, opponent, a.tile)
	elseif id == "A113" or id == "A114" or id == "A115" or id == "A116" or id == "A118" then
		return trick(m, p, opponent, a)
	elseif id == "A119" then
		local roll = State.rand(m, 4)
		if roll <= 2 then
			half(m, p, id)
		elseif roll == 3 then
			if #m.TilePool.jokerizeRandom(m.tiles, p.hand, 1, m.rng) > 0 then
				say(m, p, id, "조커 +1", "joker")
			else
				half(m, p, id)
			end
		else
			Attack.resolve(m, p.seat, target, 2, { sourceId = id, isSingleTarget = true })
		end
	elseif id == "A122" then
		if not normal(m, p, a.tile) or #m.pile == 0 then
			return "일반 패와 남은 더미가 필요해요."
		end
		local n = math.min(#m.pile, State.rand(m, 4) + 1)
		local ok, err = openPick(
			m,
			p,
			{ count = n, source = id, replaceHandId = a.tile, title = "비밀 봉투 · " .. n .. "장 중 선택" }
		)
		if not ok then
			return err
		end
		say(m, p, id, n .. "장 탐색", "luck")
	elseif id == "A123" or id == "A125" or id == "A127" then
		local pair = a.tiles
		if
			type(pair) ~= "table"
			or #pair ~= 2
			or pair[1] == pair[2]
			or not normal(m, p, pair[1])
			or not normal(m, p, pair[2])
		then
			return "서로 다른 일반 패 두 장을 고르세요."
		end
		local x, y = m.tiles[pair[1]], m.tiles[pair[2]]
		if id == "A123" then
			local result, err = m.TilePool.exchange(m.pile, p.hand, pair, m.rng)
			if not result then
				return err
			end
			local count = 0
			for _, tid in ipairs(result.drawn) do
				if State.rand(m, 100) <= 30 then
					m.TilePool.convertTile(m.tiles, tid, 0, 0, true)
					count += 1
				end
			end
			if count == 0 then
				p.pendingFreeConvert += 1
			end
			say(m, p, id, if count == 0 then "자유 변환권 +1" else "조커 +" .. count, "luck")
		elseif id == "A125" then
			if x.c == y.c then
				return "두 타일의 색이 같아요."
			end
			local c = x.c
			m.TilePool.convertTile(m.tiles, x.id, x.n, y.c, false)
			m.TilePool.convertTile(m.tiles, y.id, y.n, c, false)
			say(m, p, id, "색 교환", "convert")
		else
			if x.n + y.n ~= 14 then
				return "두 숫자의 합이 14여야 해요."
			end
			m.TilePool.convertTile(m.tiles, x.id, 0, 0, true)
			say(m, p, id, "첫 타일이 조커로 변신", "joker")
		end
	elseif id == "A124" or id == "A126" or id == "A128" then
		local tile = a.tile
		if not tile or not normal(m, p, tile) then
			return "일반 패를 고르세요."
		end
		local t = m.tiles[tile]
		local n
		if id == "A124" then
			if a.delta ~= 2 and a.delta ~= -2 then
				return "두 칸만 이동할 수 있어요."
			end
			n = t.n + a.delta
			if n < 1 or n > 13 then
				return "1~13 범위를 벗어나요."
			end
		elseif id == "A126" then
			n = (t.n + 5) % 13 + 1
		else
			if t.n ~= 1 and t.n ~= 13 then
				return "1 또는 13을 고르세요."
			end
			n = 14 - t.n
		end
		m.TilePool.convertTile(m.tiles, t.id, n, t.c, false)
		say(m, p, id, "숫자 변환", "convert")
	elseif id == "A140" then
		Attack.resolve(m, p.seat, target, State.rand(m, 4), { sourceId = id, isSingleTarget = true })
	elseif id == "A143" then
		local least = #p.hand
		for _, q in ipairs(m.players) do
			least = math.min(least, #q.hand)
		end
		if #p.hand - least < 5 then
			return "손패 차이 5장과 일반 패 1장이 필요해요."
		end
		return State.returnChosen(m,p,{a.tile},1,id)
	else
		return "수동으로 쓸 수 없는 능력이에요."
	end
	return nil
end

function Midnight.deal(m: State.RoundState, p: State.RoundPlayer)
	for _,id in ipairs({"A155","A156"}) do
		if State.hasAugment(p,id) then gold(m,p,id,2) end
	end
	if claim(m, p, "A131") then
		local roll = State.rand(m, 10)
		gold(m, p, "A131", if roll <= 5 then 2 elseif roll <= 9 then 4 else 7)
		if roll<=5 then half(m,p,"A131") elseif roll==10 then State.grantReturn(m,p,1,"A131") end
	end
	if p.owned.A121 then
		local hand = candidates(m, p)
		p.luckyNumber = if #hand > 0 then m.tiles[hand[State.rand(m, #hand)]].n else State.rand(m, 13)
		say(m, p, "A121", "행운의 숫자 " .. p.luckyNumber, "luck")
	end
end

function Midnight.beginTurn(m: State.RoundState, p: State.RoundPlayer)
	if p.eggNumber then p.eggGold = math.min(9,p.eggGold+2) end
	if p.gold>=7 and claim(m,p,"A155") then
		p.pendingFreeConvert+=1
		say(m,p,"A155","7G 예치 · 자유 변환 +1","convert")
	end
	if not p.owned.A144 or p.roundUses.A144 or p.pendingDrawPick then
		return
	end
	local least = #p.hand
	for _, q in ipairs(m.players) do
		if q ~= p then
			if #q.hand >= #p.hand then
				return
			end
			least = math.min(least, #q.hand)
		end
	end
	if #p.hand - least >= 5 and claim(m, p, "A144") then
		State.grantReturn(m, p, 2, "A144")
		p.pendingFreeConvert += 1
		say(m, p, "A144", "자유 변환권 +1", "convert")
	end
end

function Midnight.pass(m: State.RoundState, p: State.RoundPlayer)
	p.fuse = false
	if p.owned.A056 and not p.roundUses.A056 then
		p.missStreak += 1
		if p.missStreak == 2 and claim(m, p, "A056") then
			p.pendingFreeConvert += 1
			p.missStreak = 0
			say(m, p, "A056", "자유 변환권 +1", "convert")
		end
	end
	if claim(m, p, "A120") then
		if State.rand(m, 2) == 1 then
			half(m, p, "A120")
		else
			Attack.resolve(m, p.seat, State.getTarget(m, p.seat), 1, { sourceId = "A120", isSingleTarget = true })
		end
	end
	if State.hasAugment(p,"A066") and not p.roundUses.A066 then
		State.recordUsed(p,"A066")
		half(m,p,"A066")
	end
	if claim(m, p, "A129") then
		gold(m, p, "A129", 1)
		if p.roundUses.A129==2 then State.grantReturn(m,p,1,"A129") end
	end
	if not p.guarding and claim(m, p, "A136") then
		p.guarding = true
		say(m, p, "A136", "경비 시작")
	end
end

function Midnight.onSpend(m,p)
	if p.gold==0 and claim(m,p,"A156") then
		State.grantReturn(m,p,1,"A156")
		half(m,p,"A156")
	end
end

-- Resolve the score before A067 rolls, then resolve the attack after the
-- normal extra-turn checks. A previously claimed jackpot stays spent.
function Midnight.scoreTwentyOne(m,p,stats,extra)
	if extra or not State.hasAugment(p,"A151") then return end
	local total = 0
	for id in pairs(stats.placedIds or stats.usedIds) do
		local t = m.tiles[id]
		if not t.joker then total += t.n end
	end
	if total==20 and not p.roundUses.near21 and not p.roundUses.A151 then
		p.roundUses.near21=1
		gold(m,p,"A151",2)
	elseif total==21 and claim(m,p,"A151") then
		local amount=State.addGold(m,p,7)
		p.pendingFreeConvert+=1
		say(m,p,"A151","21! +"..amount.."G · 자유 변환 +1","luck")
		stats.houseGold = amount
		stats.houseBreak = p.combos.C049 and not p.roundUses.C049
	end
end

local function tableRewards(m,p,stats,ranks)
	if p.eggNumber and ranks[p.eggNumber] then
		local amount=State.addGold(m,p,p.eggGold)
		p.eggNumber, p.eggGold=nil,0
		say(m,p,"A154","황금알 부화! +"..amount.."G","gold")
	end
	local routeGold = 0
	if stats.mixed and claim(m,p,"A153") then
		routeGold = gold(m,p,"A153",2)
		if p.roundUses.A153==2 then half(m,p,"A153") end
	end
	if (stats.bridge or 0)>0 and claim(m,p,"A152") then
		routeGold += gold(m,p,"A152",5)
		local express=p.combos.C050 and not p.roundUses.C050
		local credits=State.grantReturn(m,p,if express then 2 else 1,"A152",express)
		if express then
			State.recordUsed(p,"C050")
			sweep(m,p,"C050",4,false)
			if stats.bridge>=7 then p.pendingFreeConvert+=1 end
			say(m,p,"C050",stats.bridge.."연속 +"..routeGold.."G · 전원 4장 · 반납 +"..credits..(if stats.bridge>=7 then " · 자유 변환 +1" else ""),"combo")
		end
	end
	if stats.houseBreak then
		State.recordUsed(p,"C049")
		sweep(m,p,"C049",3,false)
		local extra=not p.extraQueued and p.extraTurnsUsed<m.C.maxExtraPerRound
		if extra then p.extraQueued="C049" else p.pendingFreeConvert+=1 end
		say(m,p,"C049","21! +"..stats.houseGold.."G · 전원 3장 · "..(if extra then "추가 턴!" else "자유 변환 +1"),"combo")
	end
	for _,q in ipairs(m.players) do
		if stats.tollOwners and stats.tollOwners[q.seat] and q~=p and claim(m,q,"A157") then
			gold(m,q,"A157",2)
			Attack.resolve(m,q.seat,p.seat,1,{sourceId="A157",isSingleTarget=true})
		end
	end
	local count=0
	for id in pairs(stats.placedIds or stats.usedIds) do
		local t=m.tiles[id]
		if t.joker or t.n>5 then return end
		count+=1
	end
	if count>=2 and claim(m,p,"A158") then
		Attack.resolve(m,p.seat,State.getTarget(m,p.seat),2,{sourceId="A158",isSingleTarget=true,fromCommit=true})
		State.grantReturn(m,p,1,"A158")
	end
end

function Midnight.commit(m: State.RoundState, p: State.RoundPlayer, stats, extra)
	local colors, unique, sevens, lucky = {}, 0, 0, false
	local ranks,largest={},0
	local handRun=stats.handRun or stats.maxPureRun
	for id in pairs(stats.placedIds or stats.usedIds) do
		local t=m.tiles[id]
		if not t.joker then
			ranks[t.n]=(ranks[t.n] or 0)+1
			largest=math.max(largest,ranks[t.n])
		end
	end
	for id in pairs(stats.usedIds) do
		local t = m.tiles[id]
		if not t.joker then
			if not colors[t.c] then
				colors[t.c] = true
				unique += 1
			end
			if t.n == 7 then
				sevens += 1
			end
			if t.n == p.luckyNumber then
				lucky = true
			end
		end
	end
	tableRewards(m,p,stats,ranks)
	local bomb=p.armedNumber and ranks[p.armedNumber] or 0
	local show=p.combos.C047 and bomb>=3 and not p.roundUses.C047
	if bomb>0 then
		p.armedNumber=nil
		if show then
			State.recordUsed(p,"C047")
			local hits=if bomb>=4 then 6 else 4
			sweep(m,p,"C047",hits,false)
			local credits=State.grantReturn(m,p,2,"C047",true)
			say(m,p,"C047","전원 "..hits.."장 공격 · 반납권 +"..credits,"combo")
		else
			Attack.resolve(m,p.seat,State.getTarget(m,p.seat),2,{sourceId="A145",isSingleTarget=true,fromCommit=true})
		end
	end
	if largest>=2 and claim(m,p,"A146") then
		half(m,p,"A146")
		if largest>=3 and not show then State.grantReturn(m,p,1,"A146") end
	end
	if not extra and handRun>=3 and claim(m,p,"A150") then
		local hits=if handRun>=5 then 3 else State.rand(m,3)
		Attack.resolve(m,p.seat,State.getTarget(m,p.seat),hits,{sourceId="A150",isSingleTarget=true,fromCommit=true})
	end
	if not extra and handRun>=4 and p.combos.C048 and not p.roundUses.C048 then
		State.recordUsed(p,"C048")
		local stolen=0
		for _,q in ipairs(m.players) do
			if q~=p then
				local gain=State.addGold(m,p,math.min(2,q.gold))
				q.gold-=gain
				stolen+=gain
			end
		end
		local credits=State.grantReturn(m,p,2,"C048",true)
		local bonus=not p.extraQueued and p.extraTurnsUsed<m.C.maxExtraPerRound
		if bonus then p.extraQueued="C048" else p.pendingFreeConvert+=1 end
		say(m,p,"C048","강탈 +"..stolen.."G · 반납권 +"..credits..(if bonus then " · 추가 턴!" else " · 자유 변환 +1"),"combo")
	end
	if stats.usedCount == 3 and claim(m, p, "A130") then
		gold(m, p, "A130", 1)
		if p.roundUses.A130==2 then half(m,p,"A130") end
	end
	if unique == 4 and claim(m, p, "A132") then
		gold(m, p, "A132", 4)
	end
	if unique == 3 and claim(m, p, "A141") then
		half(m, p, "A141")
	end

	if not extra and sevens >= 1 and p.combos.C046 and not p.roundUses.C046 then
		State.recordUsed(p, "C046")
		sweep(m, p, "C046", 7, true)
		local removed = State.grantReturn(m, p, 2, "C046")
		say(m, p, "C046", "전원 +7 · 반납권 +" .. removed .. " · 자유 변환 +2", "combo")
		p.pendingFreeConvert += 2
	elseif p.owned.A139 and not p.combos.C046 and not p.roundUses.A139 and sevens > 0 then
		p.sevens = math.min(2, p.sevens + sevens)
		if p.sevens == 2 and claim(m, p, "A139") then
			sweep(m, p, "A139", 3, false)
		else
			say(m, p, "A139", "첫 번째 종 · 1/2")
		end
	end
	if extra then
		return
	end
	p.missStreak = 0
	if lucky and claim(m, p, "A121") then
		State.grantReturn(m, p, 2, "A121")
	end
	if stats.usedCount == 1 and claim(m, p, "A137") then
		Attack.resolve(
			m,
			p.seat,
			State.getTarget(m, p.seat),
			1,
			{ sourceId = "A137", fromCommit = true, isSingleTarget = true }
		)
	end
	local qualifying = stats.usedCount >= 3
	if p.fuse and qualifying and claim(m, p, "A138") then
		sweep(m, p, "A138", 2, false)
	end
	p.fuse = qualifying
	-- Respect both the global turn budget and higher-priority queued extra turns.
	if
		not p.extraQueued
		and p.extraTurnsUsed < m.C.maxExtraPerRound
		and stats.existingMovedCount >= 4
		and stats.usedCount >= 2
		and claim(m, p, "A142")
	then
		p.extraQueued = "A142"
		say(m, p, "A142", "추가 턴", "extra")
	end
end

Midnight.say, Midnight.claim, Midnight.sweep = say, claim, sweep

return Midnight
