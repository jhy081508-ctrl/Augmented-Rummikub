local F=require("./MatchFixture")
local C,E=F.C,F.Engine
local Shop=E.ShopService
local function parts(id) return C.comboById[id].requiredIds end
for _,r in ipairs(C.combos) do
	if r.tier==1 then assert(#r.requiredIds==2) end
end
for _,id in ipairs({"C051","C055","C058","C059"}) do
	for _,a in ipairs(parts(id)) do assert(C.byId[a].tier==4) end
end
for _,id in ipairs({"A159","A167"}) do
	local m,p=F.fresh({id})
	assert(not Shop.grantAugment(m,p,"A001"))
	assert(E.MatchState.addGold(m,p,20)==0)
	Shop.startRoundDraft(m,2)
	assert(p.ready and #p.offer==0)
	m.players[2].gold=10 Shop.startShop(m,3)
	assert(p.ready and #p.offer==0)
end
for _,direct in ipairs({true,false}) do
	local m,p=F.fresh({"A161"})
	p.gold=60
	Shop.startShop(m,2)
	p.offer={{id="A162",tier=4},false,false,false}
	local function order(id)
		for _,a in ipairs(Shop.orders(m,p)) do
			if a.id==id then
				return Shop.order(m,p,{round=m.round,id=id,recipe=a.recipe,price=a.cost,slot=a.slot})
			end
		end
		error("missing offer")
	end
	if direct then
		p.gold=0
		assert(order("A163") and p.ordersLeft==1)
		p.gold=60
		assert(not order("A163") and p.ordersLeft==0 and p.offer[1])
		assert(not order("A162") and p.ordersLeft==0)
	else
		assert(not Shop.buy(m,p,1) and p.ordersLeft==1)
		assert(not order("A163") and p.ordersLeft==0)
	end
	Shop.startShop(m,4)
	assert(p.ordersLeft==0 and p.combos.C051)
	p.offer[1]={id=parts("C055")[1],tier=4}
	assert(not Shop.buy(m,p,1) and p.ordersLeft==0)
end
local m,p,q=F.fresh(parts("C051"),parts("C040"))
local function play(n)
	local board=F.Rules.copyBoard(m.board)
	for i=1,2 do
		local ids={}
		for c=1,3 do ids[c]=F.set(m,p,(i-1)*3+c,n+i,c) end
		table.insert(board,{ids=ids})
	end
	F.send(m,1,{op="play",board=board})
end
play(1)
assert(q.roundUses.resist==1 and m.phase=="turn" and not m.prismClaim)
F.send(m,2,{op="draw"})
table.insert(p.hand,table.remove(m.pile))
play(6)
assert(m.prismResult and m.prismResult.id=="C051" and p.vp==1)
print("PASS growth, gold pairs, material budget and two ultimate exchanges")
