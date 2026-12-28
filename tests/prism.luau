-- Pair permutations and end-to-end scoring through the production command path.
local Fixture = require("./MatchFixture")
local C, Rules, Engine = Fixture.C, Fixture.Rules, Fixture.Engine
local State, Effects, Shop = Engine.MatchState, Engine.EffectQueue, Engine.ShopService
local Attack, Pool = Engine.AttackResolver, Engine.TilePool
local grant, fresh, check = Fixture.grant, Fixture.fresh, Fixture.check
local send, refuse, set = Fixture.send, Fixture.refuse, Fixture.set

local function parts(id)
	return C.comboById[id].requiredIds
end

local function events(m, kind, recipe)
	local n = 0
	for _, ev in ipairs(m.events) do
		if ev.kind == kind and (not recipe or (ev.recipe or ev.source) == recipe) then
			if kind == "pair" then assert(not ev.isCollab and not ev.source) end
			n += 1
		end
	end
	return n
end

-- Test every combination and order, including replacement at capacity.
local seen, permutations = {}, 0
for _, recipe in ipairs(C.combos) do
	local key, ids = recipe.id, recipe.requiredIds
	assert(#ids == 3 and #recipe.pairDesc > 0 and #recipe.desc > 0)
	for _, id in ipairs(ids) do
		assert(not seen[id] and C.byId[id] and #C.collabsFor(id) == 1, key)
		seen[id] = key
	end
	for a = 1, 3 do
		for b = 1, 3 do
			if a == b then continue end
			local x, y, z = ids[a], ids[b], ids[6-a-b]
			local m = Engine.new(814, 0, 2)
			local p = m.players[1]
			grant(m, p, {x})
			p.tempAugment, p.stolen = y, z
			State.recomputeCombos(m, p)
			assert(not p.links[key] and not p.combos[key], key)
			p.tempAugment = nil
			grant(m, p, {y})
			assert(p.links[key] and not p.combos[key] and not next(p.comboIds))
			assert(events(m, "pair", key) == 1 and events(m, "collab_unlock", key) == 0)
			p.stolen = nil
			grant(m, p, {z})
			State.recomputeCombos(m, p)
			assert(p.links[key] and p.combos[key] and p.comboIds[1] == key)
			assert(events(m, "pair", key) == 1 and events(m, "collab_unlock", key) == 1)
			for _, id in ipairs({"A001", "A002", "A005", "A006", "A007", "A008", "A009"}) do
				if not p.owned[id] then
					if #p.build == C.limit then
						assert(Shop.grantAugment(m,p,id,z))
						assert(p.links[key] and not p.combos[key])
						local gold, orders = p.gold, p.bonusOrders
						assert(Shop.grantAugment(m,p,z,id))
						assert(p.combos[key] and p.gold == gold and p.bonusOrders == orders)
						break
					end
					grant(m,p,{id})
				end
			end
			assert(#p.build == C.limit)
			permutations += 1
		end
	end
end
assert(#C.combos == 26 and permutations == 156 and not C.comboById.C054)
print("PASS trios", #C.combos, "orders", permutations, "pair / full / rental / replacement")

local function board(m, p, spec, rule)
	local ids = {}
	for i, face in ipairs(spec) do
		ids[i] = set(m, p, i, face[1], face[2])
	end
	local v = m:view(p.seat)
	local draft = Rules.copyBoard(v.board)
	table.insert(draft, {ids = ids, ruleId = rule})
	send(m, p.seat, {op = "play", board = draft})
end
local function draw(m, p)
	send(m, p.seat, {op = "draw"})
end
local RUN = {{8, 1}, {9, 1}, {10, 1}}
local function run(n)
	local data = {}
	for i = 1, n do data[i] = {i, 3} end
	return data
end
local victories = 0
local function victory(m, p, id, points)
	local win = assert(m.prismResult, "missing win " .. id)
	assert(m.phase ~= "turn" and not m.prismClaim and win.id == id and win.seat == p.seat, id)
	assert(m.results[1].seat == p.seat and win.points == (points or 1))
	assert(events(m, "prism_win", id) == 1 and events(m, "prism_win") == 1)
	assert(events(m, "match_win") + events(m, "round_win") == 1)
	for i = 0, #m.players do
		local visible = m:view(i).prismResult
		assert(visible.text == win.text and visible.id == id and visible.match == (m.winner == p.seat))
	end
	local score = p.vp
	refuse(m, p.seat, {op="play", board={}})
	assert(p.vp == score and events(m, "prism_win") == 1)
	victories += 1
end

-- A spring can finish by stretching an earlier run. A borrowed
-- table run or a joker cannot substitute for the owner's three anchors.
for _, mode in ipairs({"own", "rival", "joker", "pair"}) do
	local ids = parts("C058")
	local m,p,q = fresh(if mode == "pair" then {ids[1], ids[2]} else ids)
	if mode == "rival" then
		draw(m,p)
		board(m,q,RUN)
	else
		board(m,p,RUN)
		assert(p.pendingFreeConvert == (if mode == "pair" then 0 else 2))
		draw(m,q)
	end
	local draft = Rules.copyBoard(m.board)
	local g = draft[1]
	table.insert(g.ids, set(m,p,1,11,1))
	if mode == "joker" then
		local joker = set(m,p,2,0,0)
		table.insert(g.ids,joker)
		g.jokers = {[joker]={n=12,c=1}}
	else
		table.insert(g.ids,set(m,p,2,12,1))
	end
	send(m,1,{op="play", board=draft})
	if mode == "own" then
		victory(m,p,"C058")
	else
		assert(m.phase == "turn" and not m.prismResult,mode)
	end
	check(m)
end

-- No missing third card, framed finale or signature voice on a two-piece trigger.
for _, row in ipairs({
	{"C025", {"A042", "A046"}, "reflect", "A043"},
	{"C036", {"A004", "A010"}, "attack", "A003"},
	{"C037", {"A015", "A020"}, "joker", "A013"},
	{"C038", {"A054", "A060"}, "time", "A053"},
	{"C052", {"A159", "A136"}, "attack", "A160"},
	{"C053", {"A171", "A056"}, "attack", "A167"},
}) do
	local key, pair, kind, missing = table.unpack(row)
	local m,p = fresh(pair)
	assert(not p.owned[missing] and p.links[key] and not p.combos[key])
	if key == "C025" then
		Attack.resolve(m,2,1,2,{sourceId="A003"})
	elseif key ~= "C037" then
		board(m,p,RUN)
	end
	local found
	for _, ev in ipairs(m.events) do
		assert(ev.source ~= missing, key .. " credited an absent card")
		if ev.kind == kind and ev.link == key then
			assert(ev.name == C.comboById[key].pairName and not ev.isCollab and not ev.tier, key)
			found = true
		end
	end
	assert(found and not m.prismResult, key .. " missing pair activation")
	check(m)
end
print("PASS six two-piece triggers without the third card")

-- Auction rewards are useful in the shop that completes the recipe.
-- Paying for a shelf item leaves the direct-order budget intact.
for _, stocked in ipairs({false,true}) do
	local m,p = fresh({"A025","A030"})
	Shop.startShop(m,2)
	assert(p.links.C039 and not p.combos.C039 and p.ordersLeft==2)
	for i=1,C.shopSlots do p.offer[i] = false end
	if stocked then p.offer[1] = { id = "A024", tier = 2 } end
	local order = Shop.orders(m,p)[1]
	assert(order.recipe=="C039" and order.id=="A024" and order.missing==1 and order.cost==1)
	local gold = p.gold
	send(m,1,{op="order",recipe=order.recipe,id=order.id,price=order.cost,slot=order.slot,round=m.round},3)
	assert(p.combos.C039 and p.gold==math.min(C.maxGold,gold-1+20) and p.bonusOrders==0)
	assert(p.ordersLeft==(if stocked then 4 else 3))
	assert(Shop.quotePrice(m,p,C.byId.A060)==math.max(1,C.prices[C.byId.A060.tier]-4))
	State.recomputeCombos(m,p)
	assert(p.gold==math.min(C.maxGold,gold-1+20) and p.ordersLeft==(if stocked then 4 else 3))
	check(m)
end
print("PASS auction via direct order and shelf, immediate gold and next purchase discount")
-- Reflection only scores when at least one tile made it back.
for _, shield in ipairs({false,true}) do
	local m,p,q = fresh(if shield then {"A003", "A041"} else {"A003"}, parts("C025"))
	board(m,p,RUN)
	if shield then
		assert(not m.prismResult and m.phase == "turn" and q.roundUses.A043)
	else
		victory(m,q,"C025")
	end
end
do
	local m,p = fresh(parts("C027"))
	send(m,1,{op="use", id="A063"})
	send(m,1,{op="use", id="A064"})
	assert(not m.prismResult)
	board(m,p,RUN)
	victory(m,p,"C027")
end
do
	local m,p = fresh(parts("C029"))
	assert(p.pendingFreeConvert == 4)
	board(m,p,{{7,1},{7,2},{7,3},{7,4}})
	victory(m,p,"C029")
end
do
	local m,p,q = fresh(parts("C034"))
	local n = #p.hand
	assert(p.pendingReturn == 4)
	Attack.resolve(m,2,1,9,{sourceId="C036",isTranscendent=true,unbound=true})
	assert(#p.hand == n and not m.prismResult)
	check(m)
end
do
	local m = Engine.new(300,0,3)
	local p = m.players[1]
	grant(m,p,parts("C035"))
	m.players[2].vp, m.players[3].vp = 1,2
	m:startRound(0)
	assert(p.startedSoleLast)
	board(m,p,run(4))
	victory(m,p,"C035",2)
end
do
	local m,p = fresh(parts("C036"),{},4)
	board(m,p,run(5))
	victory(m,p,"C036")
	for seat=2,4 do assert(#m.players[seat].hand == 22) end
end

do
	local m,p = fresh(parts("C037"))
	local proposal = {}
	for i = 1,2 do
		local a = (i-1)*3
		local ids = {set(m,p,a+1,2,i), set(m,p,a+2,3,i), set(m,p,a+3,0,0)}
		table.insert(proposal, {ids=ids, jokers={[ids[3]]={n=4,c=i}}})
	end
	send(m,1,{op="play",board=proposal})
	victory(m,p,"C037")
end
do
	local m,p,q = fresh(parts("C038"))
	board(m,p,RUN)
	assert(m:tick(m.deadline) and q.stats.timeouts == 1)
	victory(m,p,"C038")
end
do
	local m,p = fresh(parts("C040"))
	board(m,p,{{11,1},{13,3},{2,4}}, "C040")
	victory(m,p,"C040")
	assert(m.winner == p.seat and m.phase == "over" and p.vp < m.targetVP)
end
do
	local m,p,q = fresh(parts("C044"))
	for turn=1,2 do
		draw(m,p)
		assert(#p.pendingDrawPick == 5)
		local pick
		for i,id in ipairs(p.pendingDrawPick) do if m.tiles[id].joker then pick = i end end
		refuse(m,1,{op="pickDraw",pick=8})
		assert(p.prismJokers == turn-1)
		send(m,1,{op="pickDraw",pick=assert(pick)})
		if turn == 1 then assert(not m.prismResult) draw(m,q) end
	end
	victory(m,p,"C044")
end
do
	local m,p = fresh(parts("C044"))
	draw(m,p)
	assert(m:tick(m.deadline) and p.prismJokers == 0 and not m.prismResult)
	check(m)
end
do
	local m,p,q = fresh(parts("C045"))
	send(m,1,{op="use",id="A113",tile=set(m,p,1,8,1)})
	assert(p.roundUses.C045 and not m.prismResult)
	board(m,p,RUN)
	victory(m,p,"C045")
end
do
	local m,p,q = fresh(parts("C046"))
	board(m,p,{{6,1},{7,1},{8,1}})
	assert(p.prismSevens == 1 and not m.prismResult)
	draw(m,q)
	board(m,p,{{6,2},{7,2},{8,2}})
	victory(m,p,"C046")
end
do
	local m,p = fresh(parts("C051"),{},4)
	local sets = {}
	for i=1,2 do
		local n = #sets*3
		local ids = {set(m,p,n+1,i,1),set(m,p,n+2,i,2),set(m,p,n+3,i,3)}
		table.insert(sets,{ids=ids})
	end
	send(m,1,{op="play",board=sets})
	victory(m,p,"C051")
end
do
	local m,p,q = fresh(parts("C052"))
	board(m,p,RUN)
	assert(p.soldiers==12 and p.roundUses.A160 == 1 and p.pendingReturn >= 3 and not m.prismResult)
	draw(m,q)
	local before = #q.hand
	board(m,p,run(3))
	assert(#q.hand >= before+12 and p.pendingReturn == 4 and p.soldiers == 12 and not m.prismResult)
	check(m)
end
do
	local m,p,q = fresh(parts("C053"))
	draw(m,p)
	assert(p.ki==3)
	draw(m,q)
	local before = #q.hand
	board(m,p,RUN)
	assert(#q.hand >= before+12 and p.pendingReturn == 4 and p.pendingFreeConvert >= 3 and not m.prismResult)
	check(m)
end
do
	local m,p,q = fresh(parts("C051"),{"A001"})
	q.pendingReturn, q.pendingHalfConvert, q.pendingFreeConvert = 1,1,1
	send(m,1,{op="use",id="A161",target=2})
	for left=2,1,-1 do
		assert(m:view(2).prison == left and m:view(1).prison == 0)
		refuse(m,2,{op="use",id="A001"})
		refuse(m,2,{op="returnChosen",tiles={q.hand[1]}})
		refuse(m,2,{op="convert",kind="free",tile=q.hand[1],n=5,c=1})
		draw(m,p)
		assert(m:view(2).prison == left)
		draw(m,q)
	end
	assert(not q.eclipsed and q.prison==0 and q.pendingReturn==1)
	send(m,2,{op="use",id="A001"})
end
-- The recorded number intercepts a non-target's last three tiles. An
-- invalid placement of that same number must leave the mark in place.
do
	local m,p,q = fresh(parts("C056"),{},3)
	local r = m.players[3]
	send(m,1,{op="use",id="A166",tile=set(m,p,1,7,1),target=2})
	draw(m,p)
	draw(m,q)
	while #r.hand>3 do table.insert(m.pile,table.remove(r.hand)) end
	refuse(m,3,{op="play",board={{ids={set(m,r,1,7,1)}}}})
	assert(p.noteNumber == 7 and not m.prismResult)
	board(m,r,{{7,1},{7,2},{7,3}})
	victory(m,p,"C056")
	assert(#r.hand==0 and r.vp==0 and not p.noteNumber)
end
do
	local m,p,q = fresh(parts("C057"))
	local before = #q.hand
	board(m,p,RUN)
	assert(p.dance == 1 and #q.hand == before+4 and not m.prismResult)
	draw(m,q)
	draw(m,p)
	assert(p.dance == 0)
	for step = 1,3 do
		draw(m,q)
		before = #q.hand
		board(m,p,run(3))
		assert(p.dance == step and #q.hand == before+step*4 and not m.prismResult)
		check(m)
	end
end
-- Two shields stop an offensive build even if it wins on the very same action.
do
	local m,p,q = fresh({"A003"}, parts("C034"))
	board(m,p,RUN)
	assert(q.roundUses.C034 == 1 and not m.prismResult)
	assert(m:view(2).players[2].notes.C034 == "방어 1/2" and not m:view(1).players[2].notes.C034)
	Attack.resolve(m,1,2,4,{sourceId="A043",isDerived=true})
	assert(q.roundUses.C034 == 1 and not m.prismResult)
	draw(m,q)
	board(m,p,run(3))
	victory(m,q,"C034")
end
do
	local m,p = fresh(parts("C035"))
	assert(not p.startedSoleLast)
	board(m,p,run(#p.hand - 3))
	victory(m,p,"C035")
end
for _, faces in ipairs({
	{{1,1},{3,1},{5,1}}, {{11,2},{13,2},{2,2}}, {{4,1},{6,3},{8,4}},
}) do
	local m,p = fresh(parts("C040"))
	board(m,p,faces,"C040")
	assert(m.phase=="turn" and not m.prismResult)
end
-- A successful reflection outranks the attacker's own four-colour finisher.
do
	local m,p,q = fresh(parts("C029"),parts("C025"))
	grant(m,p,{"A003"})
	board(m,p,{{3,1},{3,2},{3,3},{3,4}})
	assert(events(m,"reflect","C025") == 1)
	victory(m,q,"C025")
end
-- A death note wins the race against both the submitter's prism and a mirror.
do
	local m,p,q = fresh(parts("C056"), parts("C029"), 3)
	grant(m,q,{"A003"})
	grant(m,m.players[3],parts("C025"))
	send(m,1,{op="use",id="A166",tile=set(m,p,1,3,1),target=3})
	assert(m:view(1).players[1].notes.C056 == "기록 3")
	for i=2,3 do assert(not m:view(i).players[1].notes.C056) end
	draw(m,p)
	send(m,2,{op="target",target=3})
	board(m,q,{{3,1},{3,2},{3,3},{3,4}})
	assert(events(m, "reflect", "C025") == 1 and m.players[3].roundUses.A043)
	victory(m,p,"C056")
end
print("PASS", victories, "physical finisher scenarios, counterplay, simultaneous wins, 106 tiles conserved")

-- A severed rack keeps its old faces playable. Only tiles dealt by the hit
-- have timers. All inputs go back through the public match command.
do
	local m,p,q = fresh(parts("C055"),{"A074","A057","A172","A051"})
	local before = table.clone(q.hand)
	for i=1,#q.hand do set(m,q,i,i,1) end
	send(m,1,{op="use",id="A165",target=2})
	assert(#q.hand == #before+10 and #State.playableHand(q)==#before)
	for _,id in ipairs(before) do assert(not q.seals[id]) end
	local sealed = q.hand[#before+1]
	local function timers(remain)
		local total = 0
		for _,face in ipairs(m:view(2).visible) do
			if face.sealed then
				assert(face.sealed == remain and q.seals[face.id] == remain)
				total += 1
			end
		end
		assert(total == (if remain then 10 else 0))
		for seat=0,1 do
			for _,face in ipairs(m:view(seat).visible) do assert(not face.sealed and face.id ~= sealed) end
		end
	end
	timers(2)
	draw(m,p)
	timers(2)
	q.pendingFreeConvert,q.pendingReturn = 1,1
	local ids = {set(m,q,1,8,1),set(m,q,2,9,1),set(m,q,#before+1,10,1)}
	local valid = {op="play",board={{ids=ids}}}
	for _,action in ipairs({
		valid, {op="returnChosen",tiles={sealed}}, {op="convert",kind="free",tile=sealed,n=4,c=4},
		{op="use",id="A074",tiles={ids[1],sealed}}, {op="use",id="A057",tiles={sealed}},
		{op="use",id="A051",tile=ids[2],refTile=sealed}, {op="use",id="A172",tiles={sealed,ids[2]}},
	}) do
		refuse(m,2,action)
	end
	assert(#m.board==0 and q.pendingFreeConvert==1 and q.pendingReturn==1 and m.tiles[sealed].n==10)
	draw(m,q)
	timers(1)
	draw(m,p)
	timers(1)
	refuse(m,2,valid)
	draw(m,q)
	timers(nil)
	draw(m,p)
	send(m,2,valid)
	assert(#m.board==1 and not table.find(q.hand,sealed))
end

-- No phantom seals or soldiers when an attack cannot deliver its face value.
for _,shield in ipairs({"A041","A043"}) do
	local m,p,q = fresh(parts("C055"),{shield})
	local n = #q.hand
	send(m,1,{op="use",id="A165",target=2})
	assert(#q.hand==n and not next(q.seals) and not next(p.seals))
	for _,ev in ipairs(m.events) do
		if ev.kind=="combo" and ev.source=="C055" then assert(ev.locked==0) end
	end
end
do
	local m,p,q = fresh(parts("C055"))
	-- Only two physical tiles are left for a much larger requested attack.
	while #m.pile>2 do table.insert(p.hand,table.remove(m.pile)) end
	send(m,1,{op="use",id="A165",target=2})
	assert(#m.pile==0 and #q.hand==14 and #State.playableHand(q)==12)
	State.resetPlayerRound(q)
	assert(not next(q.seals))
end
do
	local m,p,q = fresh(parts("C052"),{"A047"})
	board(m,p,RUN)
	assert(p.soldiers==6 and #q.hand==12 and p.pendingReturn==0 and p.pendingFreeConvert==0)
end
do
	local m,p,q = fresh(parts("C053"))
	assert(Attack.resolve(m,2,1,1,{pierce=true,unbound=true})==1 and not p.roundUses.instinct)
	assert(Attack.resolve(m,2,1,1,{isDerived=true,unbound=true})==1 and not p.roundUses.instinct)
	assert(Attack.resolve(m,2,1,4,{unbound=true})==0 and p.roundUses.instinct==1 and p.ki==3)
	assert(Attack.resolve(m,2,1,4,{unbound=true})==4 and p.roundUses.instinct==1)
	check(m)
end
do
	local m,p,q = fresh(parts("C051"))
	for i=1,#q.hand do set(m,q,i,7,1) end
	send(m,1,{op="use",id="A161",target=2})
	assert(q.prison==2 and q.eclipsed and p.pendingReturn==3 and p.pendingFreeConvert==3)
end
print("PASS physical seals, privacy, two personal turns, mitigation, army, evasion, empty mirroring")
