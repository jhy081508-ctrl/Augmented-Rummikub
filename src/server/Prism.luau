-- Only the server owns the pair rewards and the round-ending result.
-- A finish is a scoring condition. Never delete tiles or advance the phase in an effect hook.
local State = require("./MatchState")
local Prism = {}

local function one(enabled)
	return if enabled then 1 else 0
end

function Prism.deal(m, p)
	local link, trio = p.links, p.combos
	p.linkShields = one(link.C034) + one(link.C051)
	if link.C039 then State.addGold(m,p,1) end
	if trio.C034 then State.grantReturn(m, p, 4, "C034", true) end
	p.soldiers=if trio.C052 then math.max(8,p.soldiers) else math.min(p.soldiers,3)
	if trio.C039 then State.grantReturn(m,p,5,"C039",true) end
	p.pendingHalfConvert += 2 * (one(link.C040) + one(link.C060))
	p.pendingFreeConvert += one(link.C056) + one(link.C059)
	if link.C029 then p.pendingFreeConvert += if trio.C029 then 4 else 1 end
	if link.C044 then p.pendingFreeConvert += if trio.C044 then 3 else 1 end
end

function Prism.start(m,p)
	local u,c=p.roundUses,p.combos
	u.turns=(u.turns or 0)+1
	-- Support is per seat, not per equipped recipe.
	local tier=0
	for _,id in ipairs(p.comboIds or {}) do tier=math.max(tier,m.C.comboById[id].tier) end
	if tier==3 and u.turns<=2 then
		p.pendingFreeConvert+=2
		State.grantReturn(m,p,2,"ultimate",true)
	elseif tier==2 and u.turns>=3 then
		p.pendingFreeConvert+=1
		State.grantReturn(m,p,2,"prism",true)
	end
	if c.C059 then u.power=math.min(3,(u.power or 1)+1) end
	if c.C037 then
		State.trimJokers(m, p)
		if State.jokerRoom(m, p, 1) > 0 then
			m.TilePool.jokerizeRandom(m.tiles, State.playableHand(p), 1, m.rng)
		end
		p.pendingFreeConvert += 1
	end
	if c.C058 then p.prison,p.eclipsed=0,false end
	p.pendingFreeConvert+=5*one(c.C040)+3*one(c.C058)+2*one(c.C029)
	if p.growth=="A167" then
		p.training+=1
		if p.training%3==0 then
			for i=1,8 do if not p.gates[i] then p.gates[i]=true break end end
		end
		if (p.opened or 0)>=4 then p.pendingFreeConvert+=1 end
	end
end

function Prism.claim(m,p,id,text,verdict)
	local recipe = m.C.comboById[id]
	if not recipe or not recipe.winCondition or not p.combos[id] or m.phase ~= "turn" then return end
	local u=p.roundUses
	if not (p.combos.C040 or p.combos.C058 or p.combos.C053)
		and (p.eclipsed or (u.silence or -1)>=(u.turns or 0)) then return end
	local rank=if id=="C056" then 3 else 1
	if m.prismClaim and m.prismClaim.rank>=rank then return end
	m.prismClaim={seat=p.seat,id=id,rank=rank,text=text,verdict=verdict}
end

function Prism.pick(m, p, id)
	if not p.combos.C044 or not m.tiles[id].joker then return end
	State.grantReturn(m,p,2,"C044",true)
end

local function first(p, id)
	local used = "link" .. id
	if not p.links[id] or p.roundUses[used] then return false end
	State.recordUsed(p, used)
	return true
end

-- Inspect the validated hand delta, never tiles which were on the table at turn start.
function Prism.commit(m, p, stats)
	local count = stats.placedCount or stats.usedCount
	local colors, ranks, distinct, jokers, sevens, duplicate = {}, {}, 0, 0, 0, false
	for id in pairs(stats.placedIds or stats.usedIds) do
		local tile = m.tiles[id]
		if tile.joker then
			jokers += 1
		else
			if not colors[tile.c] then distinct += 1 end
			colors[tile.c] = (colors[tile.c] or 0)+1
			if ranks[tile.n] then duplicate = true end
			ranks[tile.n] = true
			if tile.n == 7 then sevens += 1 end
		end
	end
	local c, used = p.combos, p.roundUses
	if first(p, "C057") then p.pendingHalfConvert += 1 end
	if duplicate then
		for _, id in ipairs({ "C055" }) do
			if first(p, id) then State.grantReturn(m, p, 1, id, true) end
		end
	end
	if (stats.handRun or 0) >= 3 then
		if stats.handRun>=4 and first(p,"C048") then State.addGold(m,p,2) end
		for _, id in ipairs({ "C058" }) do
			if first(p, id) then p.pendingHalfConvert += 1 end
		end
	end
	if sevens > 0 then
		p.prismSevens += sevens

	end
	local function finish(id, text)
		Prism.claim(m, p, id, text)
	end
	if c.C037 and jokers>0 and not used.jokerTurn then
		used.jokerTurn,used.extra=1,1
	end
	if c.C029 and distinct==4 then State.grantReturn(m,p,4,"C029",true) end
	if p.growth=="A167" and not p.awakened then
		-- Training stays on the owner’s progress counter until gate eight.
		for n in pairs(ranks) do if n>=1 and n<=8 then p.gates[n]=true end end
		p.opened=p.opened or 0
		local cap=math.min(8,m.round*3)
		while p.opened<cap and p.gates[p.opened+1] do
			p.opened+=1
			p.pendingFreeConvert+=1
			State.logHistory(m,p.seat.."번 · 제"..p.opened.."문 개방")
		end
		if p.opened==8 then
			p.pendingFreeConvert+=4
			p.roundUses.extra=1
			p.awakened="C053"
			State.recomputeCombos(m,p)
		end
	end
	if c.C053 and count>=4 then finish("C053","밤가이 · 4장 돌파") end
	if c.C051 and (colors[1] or 0)>=2 and (colors[2] or 0)>=2 then finish("C051","적청 융합") end
	if c.C055 and used.cutThrough and (stats.handSet or 0)>=3 then finish("C055","세 색 절단") end
	if c.C058 and (used.turns or 0)>=2 and (stats.handRun or 0)>=4 then finish("C058","바주랑 건") end
	if c.C059 and (used.power or 0)>=3 and count>=4 then
		used.power=0
		finish("C059","진심 펀치")
	end
	if c.C060 and (used.turns or 0)>=3 and (used.A172 or 0)>=2 and (stats.handSet or 0)>=3 then finish("C060","나선수리검") end
	if c.C057 then
		used.chain=if count>=3 then (used.chain or 0)+1 else 0
		if used.chain>=3 then finish("C057","해의 호흡") end
	end
end

return Prism
