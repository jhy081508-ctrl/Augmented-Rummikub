-- Deterministic scenarios against the production rules and command path.
local C = require("../src/shared/Catalog")
local Rules = require("../src/shared/Rules")
local Engine = require("../src/server/Engine")(C, Rules)
local Lab = require("../src/server/Lab")
local State = Engine.MatchState
local Effects = Engine.EffectQueue
local Shop = Engine.ShopService
local Attack = Engine.AttackResolver
local Pool = Engine.TilePool
local function grant(m, p, ids)
	for _, id in ipairs(ids or {}) do
		assert(Shop.grantAugment(m, p, id))
	end
end
local function fresh(ids, enemy, n, seed)
	local m = Engine.new(seed or 5118, 0, n or 2)
	local p, q = m.players[1], m.players[2]
	grant(m, p, ids)
	grant(m, q, enemy)
	m:startRound(0)
	return m, p, q
end
local function check(m)
	local seen = {}
	local count = 0
	local function put(ids)
		for _, id in ipairs(ids or {}) do
			local t = m.tiles[id]
			assert(t and t.id == id and not seen[id], "Duplicate or invalid physical tile " .. tostring(id))
			if t.joker then
				assert(t.c == 0 and t.n == 0)
			else
				assert(t.c >= 1 and t.c <= 4 and t.n >= 1 and t.n <= 13)
			end
			seen[id] = true
			count += 1
		end
	end
	put(m.pile)
	for _, g in ipairs(m.board) do
		put(g.ids)
	end
	for _, p in ipairs(m.players) do
		put(p.hand)
		put(p.pendingDrawPick)
		local meta = p.pendingDrawPickMeta
		if meta and meta.replaceHandId then
			assert(table.find(p.hand, meta.replaceHandId))
		end
		assert(p.gold >= 0 and p.gold <= C.maxGold and #p.build <= C.limit)
		assert(#p.hand > 0 or m.phase ~= "turn")
	end
	assert(count == 106, "Missing tiles " .. count)
end
local function send(m, seat, data, now)
	local err = m:command(seat, data, now or 1)
	assert(not err, (data.id or data.op) .. " " .. tostring(err))
	check(m)
end
local function refuse(m, seat, data)
	assert(m:command(seat, data, 1) ~= nil, "Unexpected success " .. (data.id or data.op))
	check(m)
end
local function set(m, p, index, n, c)
	local id = p.hand[index]
	assert(Pool.convertTile(m.tiles, id, n, c, n == 0))
	return id
end
local function extra(m, p, n)
	for _, id in ipairs(Pool.draw(m.pile, n)) do
		table.insert(p.hand, id)
	end
end
local function jokers(m, ids)
	local count = 0
	for _, id in ipairs(ids) do
		if m.tiles[id].joker then
			count += 1
		end
	end
	return count
end
local function has(list, id)
	return table.find(list, id) ~= nil
end
local function contains(m, id, kind)
	for _, e in ipairs(m.events) do
		if e.source == id and (not kind or e.kind == kind) then
			return true
		end
	end
	return false
end
local function normalHand(m, p)
	for i = 1, #p.hand do
		set(m, p, i, (i - 1) % 13 + 1, 1)
	end
end
local function meld(m, p, spec)
	local ids = {}
	for i, v in ipairs(spec) do
		ids[i] = set(m, p, i, v[1], v[2])
	end
	local board = Rules.copyBoard(m.board)
	table.insert(board, { ids = ids })
	send(m, p.seat, { op = "play", board = board })
	return ids
end
local function use(id, extraFields)
	local data = extraFields or {}
	data.id, data.op = id, "use"
	return data
end
local function normals(m,p,n)
	local list={}
	for _,id in ipairs(p.hand) do
		if not m.tiles[id].joker then table.insert(list,id) end
		if #list==n then break end
	end
	return list
end
local function redeem(m,p,n)
	assert(p.pendingReturn==n)
	local ids=normals(m,p,n)
	local before=#p.hand
	refuse(m,p.seat,{op="returnChosen",tiles={ids[1],ids[1]}})
	assert(#p.hand==before and p.pendingReturn==n)
	send(m,p.seat,{op="returnChosen",tiles=ids})
	assert(p.pendingReturn==0 and #p.hand==before-n)
	for _,id in ipairs(ids) do assert(table.find(m.pile,id)) end
	refuse(m,p.seat,{op="returnChosen",tiles=ids})
end
local function pass(m, p)
	send(m, p.seat, { op = "draw" })
end

-- Controlled misses, the guaranteed third spin and the pure-run shortcut.
do
	local m,p,q=fresh({"A067"})
	m.rng=function(n) return n end
	for i,odds in ipairs({25,50,100}) do
		assert(m:view(1).jackpotChance==odds and not m:view(2).jackpotChance)
		meld(m,p,{{i,1},{i,2},{i,3}})
		if i<3 then
			assert(p.pendingReturn==0 and p.gold==i)
			pass(m,q)
		end
	end
	assert(p.pendingReturn==0 and p.pendingFreeConvert==0 and p.gold==9 and p.bonusOrders==1 and p.roundUses.A067==1)
	assert(not m:view(1).jackpotChance and m:view(2).pendingReturn==0)
	refuse(m,1,{op="returnChosen",tiles={q.hand[1]}})
	Shop.startShop(m,1)
	assert(m:view(1).ordersLeft==2 and m:view(2).ordersLeft==1 and p.bonusOrders==0)
	m:startRound(2)
	assert(m:view(1).jackpotChance==25)
end
do
	local m,p=fresh({"A067"})
	m.rng=function(n) return n end
	meld(m,p,{{3,1},{4,1},{5,1},{6,1},{7,1}})
	assert(p.pendingReturn==0 and p.pendingFreeConvert==0 and p.gold==7 and p.bonusOrders==1)
end
do
	local m,p,q=fresh({})
	normalHand(m,q)
	set(m,q,1,11,3)
	local twin=m.pile[1]
	Pool.convertTile(m.tiles,twin,11,3,false)
	for i=2,#m.pile do Pool.convertTile(m.tiles,m.pile[i],0,0,true) end
	assert(Attack.resolve(m,1,2,1)==1 and q.hand[#q.hand]==twin and q.duplicateHit)
	assert(#m:view(1).lastHit==0 and m:view(2).lastHit[1]==twin)
	State.resetCycleCounters(m)
	assert(not q.duplicateHit)
	check(m)
end
do
	local m,p=fresh({"A104"})
	send(m,1,{op="draw"})
	assert(#p.pendingDrawPick==2 and jokers(m,p.pendingDrawPick)>=1)
	send(m,1,{op="pickDraw",pick=1})
end
print("PASS progressive jackpot, guaranteed run, private return credits, attack twin and standalone oracle")

do
	local m,p,q=fresh(C.comboById.C047.requiredIds,{"A041"},3)
	local id=set(m,p,1,8,1)
	send(m,1,use("A145",{tile=id}))
	assert(m:view(1).armedNumber==8 and not m:view(2).armedNumber)
	meld(m,p,{{8,1},{8,2},{8,3}})
	assert(p.roundUses.C047 and not p.armedNumber and p.pendingReturn==2)
	assert(#q.hand==12 and #m.players[3].hand==16 and contains(m,"C047","combo"))
end
do
	local m,p,q=fresh(C.comboById.C048.requiredIds)
	normalHand(m,p)
	normalHand(m,q)
	local key,payment,wanted=p.hand[1],p.hand[4],q.hand[2]
	refuse(m,1,use("A147",{tile=key,refTile=key}))
	send(m,1,use("A147",{tile=payment,refTile=key,target=2}))
	assert(has(p.hand,wanted) and has(q.hand,payment))
	q.gold=2
	meld(m,p,{{5,2},{6,2},{7,2},{8,2}})
	assert(m.active==2 and p.pendingFreeConvert==1 and p.pendingReturn==2 and p.gold==2 and q.gold==0)
	assert(contains(m,"C048","combo") and p.roundUses.C048==1)
end
do
	local m,_,q=fresh({},{"A148"})
	set(m,q,1,6,3)
	local id=m.pile[#m.pile]
	Pool.convertTile(m.tiles,id,6,3,false)
	assert(Attack.resolve(m,1,2,1)==1 and m.tiles[id].joker and q.roundUses.A148)
	check(m)
end

do
	local m,p,q=fresh({"A156"})
	local id=set(m,p,1,3,1)
	refuse(m,1,{op="vault",mode="wild",tile=id,cost=0})
	refuse(m,1,{op="vault",mode="polish",tile=q.hand[1],number=7})
	refuse(m,1,{op="vault",mode="polish",tile=id,number=3})
	refuse(m,1,{op="vault",mode="polish",tile=id,number=2,color=4})
	p.gold=14
	refuse(m,1,{op="vault",mode="wild",tile=id})
	refuse(m,1,{op="vault",mode="discard",tile=id})
	refuse(m,1,{op="vault",mode="polish",tile=id,number=7})
	refuse(m,1,{op="buy",slot=1})
	refuse(m,1,{op="order",id="A060",round=1,price=0})
	assert(p.gold==14 and m.tiles[id].n==3 and #p.hand==12 and not m:view(1).vaultUsed)
	assert(p.pendingReturn==0 and p.pendingFreeConvert==0 and p.pendingHalfConvert==0)
end
do
	local m,p,q=fresh(C.comboById.C049.requiredIds)
	meld(m,p,{{6,2},{7,2},{8,2}})
	assert(m.active==2 and p.gold==14 and p.pendingFreeConvert==2 and p.bonusOrders==1)
	assert(p.roundUses.A067 and contains(m,"C049","combo") and #q.hand==15)
	for _,ev in ipairs(m.events) do
		if ev.source=="C049" and ev.kind=="combo" then assert(string.find(ev.text,"+14G",1,true)) end
	end
end
do
	local m,p,q=fresh(C.comboById.C050.requiredIds,{"A157"})
	send(m,1,{op="draw"})
	local function row(i,n)
		return {ids={set(m,q,i,n,2),set(m,q,i+1,n+1,2),set(m,q,i+2,n+2,2)}}
	end
	send(m,2,{op="play",board={row(1,1),row(4,5)}})
	local ids=table.clone(m.board[1].ids)
	table.insert(ids,set(m,p,1,4,2))
	for _,id in ipairs(m.board[2].ids) do table.insert(ids,id) end
	send(m,1,{op="play",board={{ids=ids}}})
	assert(p.gold==7 and p.pendingFreeConvert==1 and p.pendingReturn==2 and contains(m,"C050","combo"))
	assert(#q.hand==10 and q.gold==2 and #p.hand==13)
end
do
	local m,p,q=fresh({"A154","A155","A158"})
	local id=set(m,p,1,2,1)
	send(m,1,use("A154",{tile=id}))
	assert(m:view(1).eggNumber==2 and not m:view(2).eggNumber)
	p.gold=7
	send(m,1,{op="draw"})
	send(m,2,{op="draw"})
	assert(m:view(1).eggGold==5 and p.pendingFreeConvert==0)
	meld(m,p,{{1,1},{2,1},{3,1}})
	assert(p.gold==12 and not p.eggNumber and p.pendingReturn==1 and #q.hand==15)
end
do
	local m,p,q=fresh(C.comboById.C049.requiredIds)
	p.roundUses.A067=1
	meld(m,p,{{7,1},{7,2},{7,3}})
	assert(p.gold==7 and p.pendingFreeConvert==2 and m.active==2 and #q.hand==15)
	assert(not contains(m,"A067","luck"))
end
do
	local m,p=fresh({"A151"})
	meld(m,p,{{5,1},{5,2},{5,3},{5,4}})
	assert(p.gold==2 and not p.roundUses.A151)
	send(m,2,{op="draw"})
	meld(m,p,{{6,2},{7,2},{8,2}})
	assert(p.gold==9 and p.pendingFreeConvert==1)
end
print("PASS no paid moves, 21 jackpot, seven-tile bridge and toll, egg growth, low ranks")

-- Awakened collection: match growth, rack reversal, charge-ups, traps and their recipes.
local function board(m, p, spec)
	normalHand(m, p)
	return meld(m, p, spec)
end
local function nextTurn(m)
	while m.active ~= 1 do pass(m, m.players[m.active]) end
end
local RUN3 = { { 1, 3 }, { 2, 3 }, { 3, 3 } }
do
	local m, p, q = fresh({ "A159" })
	p.hunterXp = 5
	local before = #q.hand
	board(m, p, RUN3)
	assert(p.hunterXp == 8 and p.pendingFreeConvert == 1 and #q.hand == before + 1)
	assert(string.find(m:view(2).players[1].notes.A159, "Lv.2 8/14", 1, true))
	m:settle(2, 2)
	assert(p.hunterXp == 8 and p.soldiers == 0)
end
do
	local m, p, q = fresh({ "A159" }, {}, 3)
	p.hunterXp = 36
	local r = m.players[3]
	local a, b = #q.hand, #r.hand
	board(m, p, RUN3)
	assert(#q.hand == a + 3 and #r.hand == b + 3)
end
do
	local m, p, q = fresh({ "A160" })
	Attack.resolve(m, 1, 2, 5, { sourceId = "A005", unbound = true })
	assert(p.soldiers == 1 and p.soldierAcc == 1)
	Attack.resolve(m, 1, 2, 12, { sourceId = "A005", unbound = true })
	assert(p.soldiers == 3 and p.soldierAcc == 0)
	State.resetCycleCounters(m)
	local before = #q.hand
	board(m, p, RUN3)
	assert(#q.hand == before + 3 and p.roundUses.A160 == 1 and p.soldiers == 3)
end
do
	local m, p, q = fresh({ "A159", "A160" })
	assert(p.soldiers == 3)
	Attack.resolve(m, 1, 2, 25, { sourceId = "A005", unbound = true })
	assert(p.soldiers == 6)
	local before = #q.hand
	board(m, p, { { 2, 3 }, { 2, 4 }, { 2, 1 } })
	assert(#q.hand > before and p.roundUses.A160 == 1 and contains(m, "C052", "attack"))
end
do
	local m, p, q = fresh({ "A161" })
	normalHand(m, q)
	local before = {}
	for _, id in ipairs(q.hand) do before[id] = m.tiles[id].n end
	send(m, 1, use("A161", { target = 2 }))
	local flipped = 0
	for _, id in ipairs(q.hand) do
		if m.tiles[id].n ~= before[id] then
			assert(m.tiles[id].n == 14 - before[id])
			flipped += 1
		end
	end
	assert(flipped == 4 and p.pendingReturn == 2)
end
do
	local m, _, q = fresh({}, { "A162" })
	assert(Attack.resolve(m, 1, 2, 1, {}) == 0)
	State.resetCycleCounters(m)
	assert(Attack.resolve(m, 1, 2, 5, {}) == 2 and q.roundUses.A162 == 2)
end
do
	local m, p, q = fresh({ "A163" }, { "A047", "A043" })
	local before, own = #q.hand, #p.hand
	normalHand(m, p)
	local ids = {}
	for i, v in ipairs({ { 4, 1 }, { 4, 2 }, { 4, 3 }, { 9, 1 }, { 9, 2 }, { 9, 4 } }) do ids[i] = set(m, p, i, v[1], v[2]) end
	send(m, 1, { op = "play", board = { { ids = { ids[1], ids[2], ids[3] } }, { ids = { ids[4], ids[5], ids[6] } } } })
	assert(#q.hand == before + 6 and #p.hand == own - 6)
end
do
	local m, p, q = fresh({ "A161", "A162", "A163" }, {}, 3)
	local r = m.players[3]
	send(m, 1, use("A161", { target = 2 }))
	normalHand(m, p)
	local a, b = #q.hand, #r.hand
	local ids = {}
	for i, v in ipairs({ { 4, 1 }, { 4, 2 }, { 4, 3 }, { 9, 1 }, { 9, 2 }, { 9, 4 } }) do ids[i] = set(m, p, i, v[1], v[2]) end
	send(m, 1, { op = "play", board = { { ids = { ids[1], ids[2], ids[3] } }, { ids = { ids[4], ids[5], ids[6] } } } })
	assert(#q.hand == a + 8 and #r.hand == b + 8 and q.eclipsed and r.eclipsed)
end
do
	local m, p, q = fresh({ "A164", "A003" }, { "A047" })
	send(m, 1, use("A164"))
	local before = #q.hand
	board(m, p, RUN3)
	assert(#q.hand == before + 3 and not q.roundUses.A047 and not p.domain)
end
do
	local m, p, q = fresh({ "A165" })
	for i = 1, #q.hand do set(m, q, i, 1, 1) end
	local a, b = set(m, q, 1, 5, 2), set(m, q, 2, 6, 2)
	send(m, 1, use("A165", { target = 2 }))
	assert(m.tiles[a].c ~= m.tiles[b].c and m.tiles[a].n == 5 and m.tiles[b].n == 6)
end
do
	local m, p, q = fresh({ "A166" })
	local id = set(m, p, 1, 5, 1)
	send(m, 1, use("A166", { tile = id, target = 2 }))
	assert(m:view(1).players[1].notes.A166 == "5번" and m:view(2).players[1].notes.A166 == nil)
	for _, e in ipairs(m:view(2).events) do assert(e.source ~= "A166" or not string.find(e.text, "5")) end
	pass(m, p)
	local before = #q.hand
	board(m, q, { { 5, 1 }, { 5, 2 }, { 5, 3 } })
	assert(#q.hand == before - 3 + 4 and not p.noteNumber)
end
do
	local m, p, q = fresh({ "A167", "A171" })
	pass(m, p)
	assert(p.ki == 1)
	Attack.resolve(m, 2, 1, 5, { unbound = true })
	assert(p.ki == 3 and p.limitBreak and p.roundUses.A171 == 1 and jokers(m, p.hand) >= 2)
	nextTurn(m)
	State.resetCycleCounters(m)
	local before = #q.hand
	board(m, p, RUN3)
	assert(#q.hand == before + 6 and p.ki == 0 and not p.limitBreak)
end
do
	local m, p, q = fresh({ "A168" })
	board(m, p, RUN3)
	nextTurn(m)
	local before = #q.hand
	board(m, p, RUN3)
	assert(#q.hand == before + 2 and p.dance == 2)
	nextTurn(m)
	pass(m, p)
	assert(p.dance == 0)
end
do
	local m, p, q = fresh({ "A169" })
	local before = #q.hand
	board(m, p, { { 1, 3 }, { 2, 3 }, { 3, 3 }, { 4, 3 }, { 5, 3 } })
	assert(#q.hand == before + 3)
end
do
	local m, p, q = fresh({ "A170" })
	board(m, p, RUN3)
	assert(p.boredom == 0)
	nextTurn(m)
	p.boredom = 3
	local before = #q.hand
	normalHand(m, p)
	local id = set(m, p, 1, 4, 3)
	local grown = Rules.copyBoard(m.board)
	table.insert(grown[1].ids, id)
	send(m, 1, { op = "play", board = grown })
	assert(#q.hand == before + 6 and p.roundUses.A170 == 1)
end
do
	local m, p = fresh({ "A172" })
	for i = 1, #p.hand do set(m, p, i, 13, 4) end
	local a, b = set(m, p, 1, 5, 1), set(m, p, 2, 9, 1)
	set(m, p, 3, 5, 2)
	send(m, 1, use("A172", { tiles = { a, b } }))
	assert(m.tiles[b].n == 5 and m.tiles[b].c >= 3 and m.tiles[a].c == 1)
	-- A copy that already shares the number must still change to a missing colour.
	for seed = 1, 40 do
		m, p = fresh({ "A172" }, nil, 2, seed)
		for i = 1, #p.hand do set(m, p, i, 13, 4) end
		a, b = set(m, p, 1, 5, 1), set(m, p, 2, 5, 2)
		send(m, 1, use("A172", { tiles = { a, b } }))
		assert(m.tiles[b].n == 5 and m.tiles[b].c >= 3)
	end
	m, p = fresh({ "A172" })
	for i = 1, #p.hand do set(m, p, i, 13, 4) end
	a, b = set(m, p, 1, 5, 1), set(m, p, 2, 5, 2)
	set(m, p, 3, 5, 3)
	set(m, p, 4, 5, 4)
	assert(m:command(1, use("A172", { tiles = { a, b } }), 1))
	assert(m.tiles[b].c == 2 and not p.roundUses.A172)
end
print("PASS awakened growth, reversal, traps, charge-ups and three recipes")

-- The hidden table stays on the server. Clients can still add a hand-only
-- group, but copying a known meld or guessing a hidden ID never edits it.
do
	local m, p, q = fresh(C.comboById.C054.requiredIds, {}, 3)
	send(m, 1, use("A164"))
	assert(p.domain and p.pendingReturn == 2 and p.pendingFreeConvert == 2)
	assert(contains(m, "C054", "combo") and q.eclipsed and not p.eclipsed)
	local committed = board(m, p, { { 5, 1 }, { 5, 2 }, { 5, 3 } })
	assert(p.pendingHalfConvert == 1 and p.roundUses.A173)
	assert(#m:view(0).board == 1 and #m:view(1).board == 1)
	local masked = m:view(2)
	assert(masked.eclipsed and #masked.board == 0 and #masked.visible == #q.hand)
	for _, tile in ipairs(masked.visible) do assert(not has(committed, tile.id)) end
	local hidden = Rules.copyBoard(m.board)
	refuse(m, q.seat, { op = "play", board = hidden })
	assert(#m.board == 1 and q.eclipsed)
	local run = { set(m,q,1,8,1), set(m,q,2,9,1), set(m,q,3,10,1) }
	send(m, q.seat, { op = "play", board = { { ids = run } } })
	assert(#m.board == 2 and not q.eclipsed and #m:view(2).board == 2)
	assert(m:view(3).eclipsed and #m:view(3).board == 0)
	pass(m, m.players[3])
	assert(not m:view(3).eclipsed and #m:view(3).board == 2)
end
do
	local m, p, q = fresh(C.comboById.C055.requiredIds, {}, 4)
	normalHand(m, q)
	for i = 1, #m.players[3].hand do set(m, m.players[3], i, 1, 1) end
	grant(m, m.players[4], { "A117" })
	send(m, 1, use("A165", { target = 2 }))
	assert(#q.hand == 20 and #m.players[3].hand == 16 and #m.players[4].hand == 12)
	assert(contains(m,"C055","combo") and not m.players[4].eclipsed)
	board(m,p,{{5,1},{5,2},{5,3}})
	assert(p.pendingReturn == 1 and p.roundUses.A174)
end
do
	local m, p, q = fresh(C.comboById.C056.requiredIds, { "A047" })
	send(m, 1, use("A166", { tile = set(m,p,1,7,1), target = 2 }))
	assert(m:view(1).players[1].notes.A166 and not m:view(2).players[1].notes.A166)
	board(m,p,{{7,1},{7,2},{7,3}})
	assert(p.pendingFreeConvert == 1 and p.roundUses.A175)
	board(m,q,{{6,1},{7,1},{8,1}})
	assert(contains(m,"C056","combo") and #q.hand == 19 and p.pendingReturn == 2 and not p.noteNumber)
end
do
	local m, p, q = fresh(C.comboById.C057.requiredIds, {}, 3)
	send(m, 1, { op = "target", target = 2 })
	board(m,p,RUN3)
	assert(not contains(m,"C057","combo"))
	nextTurn(m)
	local before = #q.hand
	board(m,p,RUN3)
	assert(#q.hand == before + 7 and p.pendingReturn == 3 and p.roundUses.A176 == 1 and contains(m,"C057","combo"))
	nextTurn(m)
	before = #q.hand
	board(m,p,RUN3)
	assert(#q.hand == before + 3 and p.pendingReturn == 3)
end
do
	local m, p, q = fresh(C.comboById.C058.requiredIds, {}, 3)
	send(m, 1, { op = "target", target = 2 })
	board(m,p,{{1,2},{2,2},{3,2},{4,2},{5,2},{6,2}})
	assert(#q.hand == 22 and #m.players[3].hand == 22 and p.pendingHalfConvert == 1 and contains(m,"C058","combo"))
	nextTurn(m)
	local before = #q.hand
	board(m,p,RUN3)
	assert(#q.hand == before + 1 and p.pendingHalfConvert == 1)
end
for _, immune in ipairs({ false, true }) do
	local m, p, q = fresh(C.comboById.C059.requiredIds, if immune then C.comboById.C034.requiredIds else { "A047", "A043" })
	board(m, p, RUN3)
	nextTurn(m)
	local before = #q.hand
	local proposal = Rules.copyBoard(m.board)
	table.insert(proposal[1].ids, set(m, p, 1, 4, 3))
	send(m, 1, { op = "play", board = proposal })
	assert(#q.hand == before + (if immune then 0 else 12) and p.pendingReturn == (if immune then 0 else 2))
	assert(p.roundUses.A170 == 1 and p.pendingHalfConvert == 1 and contains(m,"C059","combo"))
end
do
	local m, p = fresh(C.comboById.C060.requiredIds)
	normalHand(m,p)
	refuse(m, 1, use("A172", {tiles={p.hand[1],p.hand[1]}}))
	assert(not p.roundUses.C060 and p.pendingReturn == 0)
	send(m,1,use("A172",{tiles={p.hand[1],p.hand[2]}}))
	assert(p.pendingFreeConvert == 3 and p.pendingReturn == 2 and contains(m,"C060","combo"))
	board(m,p,{{7,1},{7,2},{7,3}})
	nextTurn(m)
	normalHand(m,p)
	send(m,1,use("A172",{tiles={p.hand[1],p.hand[2]}}))
	assert(p.pendingFreeConvert == 3 and p.pendingReturn == 3 and p.roundUses.A179 == 1)
end
print("PASS 7 awakened finishers and catalysts, immunity, eclipse views, submission and re-entry")

-- Every catalogue entry can be equipped on its own in a private lab. Exercise each
-- manual command, its prerequisites, resolution and the no-replay guarantee.
assert(#C.items == 179 and #C.combos == 39)
local manual, seen = 0, {}
for index, def in ipairs(C.items) do
	local id = def.id
	assert(id == string.format("A%03d", index) and not seen[id] and C.byId[id] == def)
	assert(C.categories[def.category] and has(C.byTier[def.tier], id))
	seen[id] = true
	local lab = assert(Lab.new(Engine, C, { id }, 4401 + index, 0))
	local m = lab.match
	local p, q = m.players[1], m.players[2]
	assert(p.owned[id] and #p.build == 1 and m.phase == "turn")
	check(m)
	if def.kind ~= "passive" then
		manual += 1
		normalHand(m, p)
		normalHand(m, q)
		local a, b, c = set(m, p, 1, 5, 1), set(m, p, 2, 9, 2), set(m, p, 3, 7, 3)
		if id == "A015" then
			set(m, p, 4, 0, 0)
		end
		if id == "A051" then
			Pool.convertTile(m.tiles, m.pile[1], 5, 2, false)
		end
		if id == "A057" then
			Attack.resolve(m, 2, 1, 3, { sourceId = "A005" })
		end
		if id == "A128" then
			set(m, p, 1, 1, 1)
		end
		if id == "A143" then
			extra(m, p, 5)
		end
		local data = use(id, {
			tile = a,
			refTile = c,
			target = 2,
			tiles = if id == "A076" or id == "A077" then { a, b, c } else { a, b },
			number = 8,
			color = if id == "A073" then 1 else 3,
			delta = if id == "A124" then 2 else 1,
		})
		if id=="A051" then data.refTile=a data.tile=b end
		if id=="A057" then data.tiles={p.lastAttackAddedIds[1],p.lastAttackAddedIds[2]} end
		assert(m:view(1).manualRem[id] > 0)
		send(m, 1, data)
		assert(p.roundUses[id] == 1 and m:view(1).used[id], id)
		if p.pendingDrawPick then
			send(m, 1, { op = "pickDraw", pick = 1 })
		end
		refuse(m, 1, data)
		assert(p.roundUses[id] == 1, id .. " charged twice")
		if id == "A113" then
			assert(has(q.hand, a) and not has(p.hand, a))
		end
		if id == "A114" then
			assert(p.stolen and not p.owned[p.stolen])
		end
		if id == "A118" then
			assert(has(p.hand, a) and m.tiles[a].c == 1)
		end
		if id == "A123" then
			assert(not has(p.hand, a) and not has(p.hand, b))
		end
		if id == "A124" then
			assert(m.tiles[a].n == 7)
		end
		if id == "A125" then
			assert(m.tiles[a].c == 2 and m.tiles[b].c == 1)
		end
		if id == "A126" then
			assert(m.tiles[a].n == 11)
		end
		if id == "A127" then
			assert(m.tiles[a].joker and not m.tiles[b].joker)
		end
		if id == "A128" then
			assert(m.tiles[a].n == 13)
		end
		if id == "A140" then
			assert(#q.hand >= 13 and #q.hand <= 16)
		end
		if id == "A143" then
			assert(#p.hand == 16)
		end
	end
	pass(m, p)
	if p.pendingDrawPick then
		send(m, 1, { op = "pickDraw", pick = 1 })
	end
	if p.retryActive then
		send(m, 1, { op = "endRetry" })
	end
	assert(m.active == 2 and Lab.tick(lab, 3), id)
	assert(m.active == 1, id)
	check(m)
	m:settle(5, 2)
	check(m)
end
for _, recipe in ipairs(C.combos) do
	local lab = assert(Lab.new(Engine, C, recipe.requiredIds, 43917, 0))
	local m = lab.match
	assert(m.players[1].combos[recipe.id] and contains(m, recipe.id, "collab_unlock"), recipe.id)
	check(m)
end
print("PASS", #C.items, "lab loadouts", manual, "manual casts", "#recipes", #C.combos)

-- Check a broad range of first offers, including the top tier with just one income source.
local tiers = {}
for seed = 1, 450 do
	local m = Engine.new(seed * 701, 0, 4)
	tiers[m.draftTier] = true
	for _, p in ipairs(m.players) do
		assert(#p.offer == 3 and C.byId[p.offer[3].id].gold)
		local offered = {}
		for _, o in ipairs(p.offer) do
			assert(not offered[o.id] and C.byId[o.id].tier == m.draftTier)
			offered[o.id] = true
		end
	end
end
assert(tiers[2] and tiers[3] and tiers[4])
print("PASS 1800 distinct three-card opening offers, reserved income option")

-- Identity, visibility and the contract of an actual stolen manual charge.
do
	local m, p, q = fresh({ "A114", "A074" }, { "A102", "A013", "A112" })
	local formerBuild = table.concat(q.build)
	send(m, 1, use("A114", { target = 2 }))
	assert(p.stolen == "A102" and not p.owned.A102 and not p.combos.C042)
	assert(m:view(1).manualRem.A102 == 1 and m:view(2).manualRem.A102 == 1)
	local chosen = set(m, p, 1, 8, 4)
	send(m, 1, use("A102", { tile = chosen }))
	assert(#p.pendingDrawPick == 3)
	local hidden = m:view(2)
	assert(not hidden.pendingDrawPick and #hidden.visible == #q.hand)
	send(m, 1, { op = "pickDraw", pick = 2 })
	assert(m:view(1).manualRem.A102 == 0 and table.concat(q.build) == formerBuild)
	pass(m, p)
	refuse(m, 1, use("A102", { tile = p.hand[1] }))
	m:startRound(4)
	assert(not p.stolen and not m:view(1).manualRem.A102 and m:view(2).manualRem.A102 == 2)
	check(m)
end
do
	local m, p, q = fresh({ "A114" }, { "A112", "A104" })
	send(m, 1, use("A114"))
	assert(p.pendingHalfConvert == 1 and not p.stolen and next(q.roundUses) == nil)
end
for _, id in ipairs({ "A055", "A108", "A113", "A114", "A115", "A116", "A118", "A161", "A165" }) do
	local m, p, q = fresh({ id }, { "A117", "A001" })
	local before = table.concat(q.hand, ",")
	local v = set(m, p, 1, 3, 1)
	send(m, 1, use(id, { tile = v }))
	assert(before == table.concat(q.hand, ",") and q.pendingHalfConvert == 1 and q.roundUses.A117 == 1)
	assert(not p.stolen and not q.roundUses.A001 and p.roundUses[id] == 1)
end
do
	local m, p, q = fresh({ "A113", "A115", "A116", "A118" })
	normalHand(m, p)
	normalHand(m, q)
	local ours, theirs = set(m, p, 1, 13, 3), set(m, q, 2, 13, 1)
	set(m, p, 3, 0, 0)
	set(m, q, 4, 0, 0)
	refuse(m, 1, use("A113", { tile = p.hand[3] }))
	refuse(m, 1, use("A113", { tile = q.hand[1] }))
	assert(not p.roundUses.A113)
	send(m, 1, use("A115",{tile=ours}))
	assert(has(p.hand, theirs) and has(q.hand, ours))
	local oldP, oldQ = table.clone(p.hand), table.clone(q.hand)
	local newId = m.pile[#m.pile]
	send(m, 1, use("A116",{tile=normals(m,p,1)[1]}))
	assert(#p.hand == C.opening and #q.hand == C.opening and has(q.hand, newId))
	local stolen = 0
	for _, id in ipairs(p.hand) do
		if not has(oldP, id) then
			assert(has(oldQ, id))
			stolen += 1
		end
	end
	assert(stolen == 1 and jokers(m, p.hand) == 1 and jokers(m, q.hand) >= 1)
	for i = 1, #q.hand do
		set(m, q, i, 8, 4)
	end
	local tile = set(m, p, 1, 1, 2)
	send(m, 1, use("A118", { tile = tile }))
	assert(has(p.hand, tile) and m.tiles[tile].n == 8 and m.tiles[tile].c == 2)
	local swapped = 0
	for _, id in ipairs(q.hand) do
		if m.tiles[id].n == 1 then
			assert(m.tiles[id].c == 4)
			swapped += 1
		end
	end
	assert(swapped == 1)
	local spectator = m:view(0)
	assert(#spectator.hand == 0 and #spectator.visible == 0 and not spectator.seed)
	for _, event in ipairs(spectator.events) do
		assert(not event.tile and not event.tiles)
	end
end

-- An off-turn pick reserves its physical tiles across a change of active seat.
for _, scry in ipairs({ "A102", "A122", "A103", "A112" }) do
	local m, p, q = fresh({ "A113", "A108", "A114" }, { scry })
	local a, b = set(m, p, 1, 1, 1), set(m, q, 1, 3, 3)
	send(m, 2, use(scry, { tile = b, color = 1 }))
	local offers = table.clone(q.pendingDrawPick)
	assert(#offers >= 2 and #offers <= 5)
	local before = table.concat(q.hand, ",")
	for _, id in ipairs({ "A113", "A108", "A114" }) do
		refuse(m, 1, use(id, { tile = a }))
		assert(not p.roundUses[id])
	end
	local invalidPicks: { number | string } = { 0, 0 / 0, -1, 1.25, #offers + 1, "1" }
	for _, invalid in ipairs(invalidPicks) do
		refuse(m, 2, { op = "pickDraw", pick = invalid })
	end
	assert(before == table.concat(q.hand, ","))
	local old = m.turnId
	pass(m, p)
	assert(m.active == 2 and q.pendingDrawPick[1] == offers[1])
	refuse(m, 2, { op = "draw" })
	send(m, 2, { op = "pickDraw", pick = 1, turnId = old })
	assert(has(q.hand, offers[1]) and not has(q.hand, b) and #q.hand == C.opening)
	refuse(m, 2, { op = "pickDraw", pick = 1 })
	send(m, 1, use("A113", { tile = a }))
	assert(has(q.hand, a))
end
for _, natural in ipairs({ false, true }) do
	local m, p, q = fresh({ "A101", "A103", "A104", "A112" }, { "A102" })
	for i = 0, 4 do
		Pool.convertTile(m.tiles, m.pile[#m.pile - i], 7, 3, false)
	end
	local first = m.pile[#m.pile]
	if natural then
		Pool.convertTile(m.tiles, first, 0, 0, true)
	end
	local a, b = set(m, p, 1, 1, 1), set(m, q, 1, 3, 3)
	send(m, 1, use("A112", { tile = a }))
	send(m, 2, use("A102", { tile = b }))
	local orig = p.pendingDrawPickMeta.tempJokerOrig
	assert((orig == nil) == natural and jokers(m, p.pendingDrawPick) == 1)
	m:settle(6, 1)
	assert(not q.pendingDrawPick and not p.pendingDrawPick)
	if natural then
		assert(m.tiles[first].joker)
	else
		assert(not m.tiles[orig.id].joker)
	end
	check(m)
end
do
	local m, p = fresh({ "A122" })
	local tile = set(m, p, 1, 3, 1)
	send(m, 1, use("A122", { tile = tile }))
	assert(m:tick(m.deadline))
	assert(m.active == 2 and not p.pendingDrawPick and #p.hand == C.opening + 1)
	check(m)
end
print("PASS exchanges, charge transfer, counterplay, visibility and concurrent picks")

-- One blast per round. Immunity, ordinary shields and equipment still matter.
do
	local m, p, q = fresh(C.comboById.C045.requiredIds, { "A117", "A005" }, 4)
	normalHand(m, p)
	normalHand(m, q)
	local t = p.hand[1]
	send(m, 1, use("A113", { tile = t }))
	assert(not p.roundUses.C045 and has(p.hand, t))
	send(m, 1, use("A114"))
	redeem(m,p,3)
	assert(p.roundUses.C045 == 1 and #p.hand == 9 and jokers(m, p.hand) == 2)
	assert(contains(m, "C045", "combo") and p.stolen == "A005" and q.owned.A005)
	for i = 2, 4 do
		assert(#m.players[i].hand == 15)
	end
	send(m, 1, use("A116",{tile=normals(m,p,1)[1]}))
	assert(#p.hand == 9 and #q.hand == 15 and p.roundUses.C045 == 1)
end
do
	local m, p, q = fresh(C.comboById.C046.requiredIds, { "A041" }, 4)
	grant(m, m.players[3], C.comboById.C034.requiredIds)
	m.players[4].attackAttemptsInCycle = 4
	m.players[4].attackAddedInCycle = 10
	normalHand(m, p)
	local boardIds = meld(m, p, { { 7, 1 }, { 7, 2 }, { 7, 3 } })
	assert(p.roundUses.C046 == 1 and not p.roundUses.A139)
	redeem(m,p,2)
	assert(p.pendingFreeConvert == 2 and #p.hand == 7 and contains(m, "C046", "combo"))
	assert(#q.hand == 12 and #m.players[3].hand == 12 and #m.players[4].hand == 19)
	for _, id in ipairs(boardIds) do
		assert(m.tiles[id].placedBy == 1)
	end
	for i = 2, 4 do
		pass(m, m.players[i])
	end
	meld(m, p, { { 6, 3 }, { 7, 3 }, { 8, 3 } })
	assert(p.pendingFreeConvert == 2 and #p.hand == 4 and #m.players[4].hand == 20)
	m:startRound(5)
	for _, id in ipairs(boardIds) do
		assert(not m.tiles[id].placedBy)
	end
end
do
	local m, p, q = fresh({ "A139" })
	meld(m, p, { { 5, 2 }, { 6, 2 }, { 7, 2 } })
	assert(p.sevens == 1 and not p.roundUses.A139 and m:view(1).players[1].sevens == 1)
	pass(m, q)
	meld(m, p, { { 7, 4 }, { 8, 4 }, { 9, 4 } })
	assert(p.sevens == 2 and p.roundUses.A139 == 1 and #q.hand == 16)
	pass(m, q)
	meld(m, p, { { 5, 3 }, { 6, 3 }, { 7, 3 } })
	assert(#q.hand == 17 and p.roundUses.A139 == 1)
	m:startRound(5)
	assert(p.sevens == 0)
end
print("PASS C045 and C046 real triggers, area damage, limits and counters")

-- Force boundaries for randomized effects so unlikely branches run in every test.
for roll = 1, 4 do
	local m, p, q = fresh({ "A119", "A122", "A140" })
	normalHand(m, p)
	m.rng = function(n)
		return if n == 4 then roll else n
	end
	send(m, 1, use("A119"))
	assert(p.pendingHalfConvert == (if roll <= 2 then 1 else 0))
	assert(jokers(m, p.hand) == (if roll == 3 then 1 else 0))
	assert(#q.hand == (if roll == 4 then 14 else 12))
	local tile = if m.tiles[p.hand[1]].joker then p.hand[2] else p.hand[1]
	send(m, 1, use("A122", { tile = tile }))
	assert(#p.pendingDrawPick == roll + 1)
	send(m, 1, { op = "pickDraw", pick = roll + 1 })
	assert(#p.hand == 12 and has(m.pile, tile))
	State.resetCycleCounters(m)
	local n = #q.hand
	send(m, 1, use("A140"))
	assert(#q.hand == n + roll)
end
for roll = 1, 10 do
	local m, p = fresh({ "A131" })
	p.gold = 0
	m.rng = function(n)
		return if n == 10 then roll else n
	end
	m:startRound(2)
	assert(p.gold == (if roll <= 5 then 3 elseif roll < 10 then 5 else 7))
	check(m)
end
for _, roll in ipairs({ 30, 31 }) do
	local m, p = fresh({ "A123" })
	normalHand(m, p)
	for j = 0, 1 do
		Pool.convertTile(m.tiles, m.pile[#m.pile - j], 8, 4, false)
	end
	m.rng = function(n)
		return if n == 100 then roll else n
	end
	send(m, 1, use("A123", { tiles = { p.hand[1], p.hand[2] } }))
	assert(jokers(m, p.hand) == (if roll == 30 then 2 else 0))
	assert(p.pendingFreeConvert == (if roll == 31 then 1 else 0))
end
for roll = 1, 2 do
	local m, p, q = fresh({ "A056", "A120", "A129", "A136" })
	m.rng = function(n)
		return if n == 2 then roll else n
	end
	for i = 1, 4 do
		pass(m, p)
		assert(p.gold == ({1,3,6,6})[i])
		if i == 1 then
			assert(p.guarding and p.pendingHalfConvert == (if roll == 1 then 1 else 0))
		end
		if i == 2 or i == 3 then
			assert(p.guarding)
			assert(Attack.resolve(m, 2, 1, 3) == 1 and not p.guarding)
		end
		pass(m, q)
		assert(m.deadline - m.turnStartTime == C.turnSeconds)
		assert(p.pendingFreeConvert == (if i >= 2 then 1 else 0))
	end
	assert(p.roundUses.A120 == 1 and p.roundUses.A136 == 2 and not p.guarding)
end
do
	local m, p, q = fresh({ "A121" })
	local chosen = p.luckyNumber
	local found = false
	for _, tid in ipairs(p.hand) do
		if m.tiles[tid].n == chosen then
			found = true
		end
	end
	assert(found)
	normalHand(m, p)
	meld(m, p, { { chosen, 1 }, { chosen, 2 }, { chosen, 3 } })
	redeem(m,p,2)
	assert(p.roundUses.A121 == 1 and #p.hand == 7)
	pass(m, q)
	meld(m, p, { { chosen, 1 }, { chosen, 2 }, { chosen, 3 } })
	assert(#p.hand == 4)
end
do
	local m, p = fresh({ "A124", "A125", "A127", "A128", "A123" })
	local a, b = set(m, p, 1, 12, 1), set(m, p, 2, 9, 1)
	refuse(m, 1, use("A124", { tile = a, delta = 1 }))
	refuse(m, 1, use("A124", { tile = a, delta = 2 }))
	refuse(m, 1, use("A125", { tiles = { a, b } }))
	refuse(m, 1, use("A127", { tiles = { a, b } }))
	refuse(m, 1, use("A128", { tile = a }))
	refuse(m, 1, use("A123", { tiles = { a, a } }))
	assert(not next(p.roundUses) and m.tiles[a].n == 12)
	send(m, 1, use("A124", { tile = a, delta = -2 }))
	assert(m.tiles[a].n == 10)
end
do
	local m, p, q = fresh({ "A130", "A132", "A138", "A139", "A141" })
	meld(m, p, { { 7, 1 }, { 7, 2 }, { 7, 3 } })
	assert(p.gold == 1 and p.pendingHalfConvert == 1 and #q.hand == 15)
	pass(m, q)
	meld(m, p, { { 8, 1 }, { 8, 2 }, { 8, 3 }, { 8, 4 } })
	assert(p.gold == 5 and p.roundUses.A138 == 1 and #q.hand == 18 and p.pendingHalfConvert == 1)
	local other, a, b = fresh({ "A138" })
	meld(other, a, { { 1, 1 }, { 2, 1 }, { 3, 1 } })
	pass(other, b)
	pass(other, a)
	pass(other, b)
	meld(other, a, { { 4, 1 }, { 5, 1 }, { 6, 1 } })
	assert(not a.roundUses.A138)
end
do
	local m, p, q = fresh({ "A137" })
	meld(m, p, { { 1, 1 }, { 2, 1 }, { 3, 1 } })
	for i = 4, 6 do
		pass(m, q)
		local before = #q.hand
		local group = Rules.copyBoard(m.board)
		table.insert(group[1].ids, set(m, p, 1, i, 1))
		send(m, 1, { op = "play", board = group })
		assert(#q.hand == before + (if i < 6 then 1 else 0))
	end
	assert(p.roundUses.A137 == 2)
end
do
	local m, p, q = fresh({ "A142" })
	meld(m, p, { { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 1 } })
	pass(m, q)
	local row = Rules.copyBoard(m.board)
	table.insert(row[1].ids, set(m, p, 1, 5, 1))
	table.insert(row[1].ids, set(m, p, 2, 6, 1))
	send(m, 1, { op = "play", board = row })
	assert(m.active == 2 and p.pendingReturn == 2 and p.roundUses.A142 == 1)
end
do
	local m, _, q = fresh({}, { "A133", "A134", "A135" })
	normalHand(m, q)
	for j = 0, 5 do
		Pool.convertTile(m.tiles, m.pile[#m.pile - j], 5, 4, false)
	end
	assert(Attack.resolve(m, 1, 2, 4) == 3)
	redeem(m,q,2)
	assert(#q.hand == 13 and jokers(m, q.hand) == 1)
	assert(q.roundUses.A133 == 1 and q.roundUses.A135 == 1)
	State.resetCycleCounters(m)
	assert(Attack.resolve(m, 1, 2, 1) == 0 and q.roundUses.A134 == 2)
	State.resetCycleCounters(m)
	assert(Attack.resolve(m, 1, 2, 3) == 3 and #q.hand == 16 and jokers(m, q.hand) == 1)
	check(m)
end
do
	local m, p, q = fresh({ "A143", "A144" }, {}, 3)
	refuse(m, 1, use("A143"))
	extra(m, p, 5)
	extra(m, q, 5)
	Effects.onBaseTurnStart(m, 1, 4)
	assert(#p.hand == 17 and not p.roundUses.A144)
	extra(m, p, 1)
	Effects.onBaseTurnStart(m, 1, 8)
	redeem(m,p,2)
	assert(#p.hand == 16 and p.pendingFreeConvert == 1 and p.roundUses.A144 == 1)
	check(m)
end
print("PASS luck boundaries, passive triggers, defenses, comeback and acrobat returns")

-- No loadout can alter the clock. These use the former duration modifier IDs.
do
	local m, p, q = fresh({ "A045", "A051", "A055", "A056", "A058", "A120" }, { "A045", "A055" })
	normalHand(m, p)
	normalHand(m, q)
	local deadline = m.deadline
	assert(deadline == C.turnSeconds)
	local key = set(m, p, 1, 3, 1)
	local mate = m.pile[#m.pile]
	Pool.convertTile(m.tiles, mate, 3, 4, false)
	send(m, 1, use("A051", { refTile=key,tile=p.hand[#p.hand] }))
	assert(has(p.hand, key) and #p.hand == C.opening)
	local different = false
	for _, tid in ipairs(p.hand) do
		local t = m.tiles[tid]
		if t.n == 3 and t.c ~= 1 then
			different = true
		end
	end
	assert(different)
	local before = table.concat(q.hand, ",")
	local chosen = set(m, p, 2, 8, 4)
	send(m, 1, use("A055", { tile = chosen }))
	assert(table.concat(q.hand, ",") == before and m.tiles[chosen].c == 1)
	assert(m.tiles[chosen].n >= 1 and m.tiles[chosen].n <= 12)
	send(m, 2, use("A055", { tile = q.hand[1] }))
	assert(m.deadline == deadline)
	send(m, 1, use("A045"))
	send(m, 2, use("A045"))
	assert(Attack.resolve(m, 2, 1, 3) == 2 and #p.hand == 14 and #q.hand == 13)
	assert(not p.returnStamp and q.returnStamp, "a reflection must not bounce again")
	assert(Attack.resolve(m, 1, 2, 2, { unbound = true, pierce = true }) == 2 and q.returnStamp)
	assert(m.deadline == deadline)
	meld(m, p, { { 3, 1 }, { 4, 1 }, { 5, 1 }, { 6, 1 }, { 7, 1 } })
	assert(p.pendingHalfConvert == 1 and jokers(m, p.hand) == 1 and p.roundUses.A058 == 1)
	assert(m.deadline - m.turnStartTime == C.turnSeconds and m:view(1).players[2].returnStamp)
	check(m)
	m:startRound(20)
	assert(not p.returnStamp and not q.returnStamp and m.deadline == 20 + C.turnSeconds)
end
do
	local m, p, q = fresh({ "A056", "A120" })
	m.rng = function(n)
		return n
	end
	pass(m, p)
	assert(#q.hand == 13 and p.missStreak == 1 and not p.roundUses.A056)
	pass(m, q)
	meld(m, p, { { 6, 1 }, { 7, 1 }, { 8, 1 } })
	assert(p.missStreak == 0)
	for i = 1, 4 do
		pass(m, q)
		pass(m, p)
		assert(m.deadline - m.turnStartTime == C.turnSeconds)
		assert(p.pendingFreeConvert == (if i >= 2 then 1 else 0))
	end
end
do
	local m, p, q = fresh({ "A051", "A055" })
	normalHand(m, p)
	normalHand(m, q)
	for _, id in ipairs(m.pile) do
		Pool.convertTile(m.tiles, id, 3, 4, false)
	end
	for i in ipairs(q.hand) do
		set(m, q, i, 1, 1)
	end
	refuse(m, 1, use("A051", { tile = p.hand[1] }))
	refuse(m, 1, use("A055", { tile = p.hand[1] }))
	assert(next(p.roundUses) == nil and m.deadline == C.turnSeconds)
	m.roundDeadline = 15
	pass(m, p)
	assert(m.deadline == 15)
end
print("PASS 6 timer replacements, ordinary timers, derived attack protection and round cap")

-- Rebalanced originals and shop/round boundaries.
do
	local m, p, q = fresh({ "A003", "A023", "A105" })
	assert(p.gold == 8 and Shop.rerollCost(m, p) == 1)
	normalHand(m, p)
	for i = 1, 3 do
		local n = #q.hand
		meld(m, p, { { i, 1 }, { i, 2 }, { i, 3 } })
		assert(#q.hand == n + (if i <= 2 then 2 else 0))
		if i ~= 3 then
			pass(m, q)
		end
	end
	assert(p.roundUses.A003 == 2)
	m:settle(2, 1)
	assert(p.gold == 15)
	local a, b = fresh({ "A013" })
	local c, d = fresh(C.comboById.C004.requiredIds)
	local baseline, user = fresh({})
	assert(jokers(a, b.hand) == jokers(baseline, user.hand) + 1)
	assert(jokers(c, d.hand) == jokers(baseline, user.hand) + 2)
	local e, f = fresh(C.comboById.C022.requiredIds)
	assert(jokers(e, f.hand) == jokers(baseline, user.hand) + 4 and f.pendingFreeConvert == 3)
end
for _, rule in ipairs({ "A083", "A111" }) do
	local m, p, q = fresh({ rule })
	local function make(i, n)
		local ids = { set(m, p, i, n, 1), set(m, p, i + 1, if rule == "A083" then n + 1 else n, 2) }
		if rule == "A083" then
			table.insert(ids, set(m, p, i + 2, n + 2, 3))
		end
		return { ruleId = rule, ids = ids }
	end
	local function playBoard(rows)
		return { op = "play", board = rows }
	end
	local one, two = make(1, 1), make(4, 4)
	refuse(m, 1, playBoard({ one, two }))
	assert(#m.board == 0 and not p.roundUses[rule] and State.specialRemaining(m, p)[rule] == 1)
	send(m, 1, playBoard({ one }))
	pass(m, q)
	send(m, 1, playBoard({ one, two }))
	pass(m, q)
	local three = make(1, 7)
	refuse(m, 1, playBoard({ one, two, three }))
	assert(p.roundUses[rule] == 2 and State.specialRemaining(m, p)[rule] == 0)
	m:startRound(12)
	assert(State.specialRemaining(m, p)[rule] == 1)
end
do
	local m, p = fresh({ "A083" })
	local run = {}
	for i = 1, 6 do
		run[i] = set(m, p, i, i, i % 4 + 1)
	end
	refuse(m, 1, { op = "play", board = { { ids = run, ruleId = "A083" } } })
	table.remove(run)
	send(m, 1, { op = "play", board = { { ids = run, ruleId = "A083" } } })
end
do
	local m, p, q = fresh({ "A108", "A113", "A114", "A116" }, { "A117" })
	send(m, 1, use("A108"))
	assert(not p.roundUses.C045 and q.roundUses.A117)
	send(m, 1, use("A116",{tile=normals(m,p,1)[1]}))
	assert(p.roundUses.C045)
	m:startRound(2)
	q.roundUses.A117 = 1
	send(m, 1, use("A108"), 3)
	assert(p.roundUses.C045 and contains(m, "A108", "theft"))
end
do
	local m, p, q = fresh({ "A118" })
	normalHand(m, p)
	for i = 1, #q.hand do
		set(m, q, i, 1, 4)
	end
	refuse(m, 1, use("A118", { tile = p.hand[1] }))
	assert(not p.roundUses.A118)
end
do
	local m, p = fresh(C.comboById.C039.requiredIds)
	grant(m, p, { "A003" })
	p.lockedOffers = { "A001", "A013" }
	for _ = 1, 30 do
		Shop.startShop(m, 3)
		for i = 1, C.shopSlots do
			assert(p.offer[i].tier >= 3)
		end
		p.offer[2] = { id = "A001", tier = 1, locked = true }
		assert(not Shop.reroll(m, p))
		assert(p.offer[2].tier >= 3)
	end
	local x, y = fresh({})
	Shop.startShop(x, 3)
	assert(not x.shopOpen)
	refuse(x, 1, { op = "reroll" })
	assert(y.freeRerolls == 1)
end
do
	local m, p, q = fresh({ "A107", "A001", "A005" }, { "A023" })
	send(m, 1, use("A001"))
	send(m, 1, use("A005"))
	assert(p.gold == 2 and q.gold == 4)
	pass(m, p)
	State.resetCycleCounters(m)
	Attack.resolve(m, 1, 2, 1, { sourceId = "A001" })
	assert(p.gold == 4 and q.gold == 2)
	check(m)
end
print("PASS rebalanced powers, mixed runs and pairs, heist blocking, gold and shop guarantees")

-- Sparse hands in a bot simulation rarely exercise the exact transition to
-- zero tiles. Arrange a legal winning run and drive the full command path.
do
	local trials = 0
	local function finish(ids, seatCount, enemy)
		trials += 1
		local m, p, q = fresh(ids, enemy, seatCount, 51013 + trials)
		assert(#p.hand >= 7 and #p.hand <= 13)
		for i, id in ipairs(p.hand) do
			Pool.convertTile(m.tiles, id, i, 1, false)
		end
		m.targetVP = if p.combos.C040 then 3 else 1
		local layout = { { ids = table.clone(p.hand) } }
		send(m, 1, { op = "play", board = layout })
		if enemy then
			-- Reflected damage resolves before the zero-tile win check.
			assert(q.roundUses.A043 == 1 and #p.hand > 0 and m.phase == "turn" and not m.winner)
		else
			assert(m.winner == 1 and m.phase == "over" and #p.hand == 0 and m.stats.roundTimeouts == 0, ids[1])
			assert(m.results[1].seat == 1 and not p.timeMark)
			assert(m:view(0).winner == 1 and #m:view(0).hand == 0)
		end
	end
	for seats = 2, 4 do
		for _, item in ipairs(C.items) do
			finish({ item.id }, seats)
		end
		for _, recipe in ipairs(C.combos) do
			finish(recipe.requiredIds, seats)
		end
		finish({ "A003" }, seats, { "A043" })
		finish(C.comboById.C046.requiredIds, seats, { "A043" })
	end
	print("PASS", trials, "endgames with full-hand submissions, reflection and spectator results")
end
