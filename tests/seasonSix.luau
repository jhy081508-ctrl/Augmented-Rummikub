local C=require("../src/shared/Catalog")
local R=require("../src/shared/Rules")
local E=require("../src/server/Engine")(C,R)
local Lab=require("../src/server/Lab")
for _,recipe in ipairs(C.combos) do
	local ids=table.clone(recipe.requiredIds)
	if recipe.stageIndex then
		table.sort(ids,function(a,b)
			local x,y=C.byId[a].tier,C.byId[b].tier
			if x==y then return a<b end
			return x>y
		end)
		while #ids>5 do table.remove(ids) end
	end
	local lab=Lab.new(E,C,ids,303,0)
	local seat=lab.match:view(1).players[1]
	assert(table.concat(ids,",")==table.concat(seat.build,",") and not seat.tempAugment and not seat.stolen,recipe.id)
end
print("PASS 17 lab sets")
local counts={0,0,0,0}
for _,d in ipairs(C.items) do counts[d.tier]+=1 end
assert(#C.items==184 and #C.combos==17 and #C.anime==9 and table.concat(counts,",")=="27,69,58,30")
local function game(ids,n)
	local m=E.new(303,0,n or 2)
	local p=m.players[1]
	for _,id in ipairs(ids) do assert(E.ShopService.grantAugment(m,p,id)) end
	m.first=1
	E.TurnTransaction.startRound(m,1)
	assert(m:view(1))
	return m,p
end
for _,r in ipairs(C.anime) do
	local m,p=game(r.requiredIds)
	assert(m:view(1).specialCards)
end
local m,p=game({"A183","A184","A181","A180"})
assert(#p.build==6)
print("PASS draft")
local function give(m,p,arr)
	p.hand={}
	for i,n in ipairs(arr) do
		local t=m.tiles[i]
		t.n,t.c,t.joker=n%100,math.floor(n/100),false
		table.insert(p.hand,i)
	end
	E.MatchState.snapshotTurnStart(m,p)
end
local function use(m,i,ids)
	local e=m:command(1,{op="special",ids=ids,index=i},2)
	assert(not e,tostring(e))
end
m,p=game(C.comboById.C051.requiredIds)
give(m,p,{105,107,209,211,404})
assert(m:command(1,{op="special",ids={1,1},index=1},2))
assert(#p.hand==5 and #m.board==0)
use(m,1,{1,2})
assert(#p.hand==3 and #m.board==1)
m.active=1
E.MatchState.snapshotTurnStart(m,p)
use(m,2,{3,4})
assert(p.vp==1)
print("PASS purple")
m,p=game(C.comboById.C057.requiredIds)
give(m,p,{105,106,107,108,109,110,411})
use(m,7,{1,2,3})
use(m,8,{4})
use(m,9,{5,6})
assert(p.vp==1 and p.roundUses.turns==1)
print("PASS breathing")
m,p=game(C.comboById.C055.requiredIds)
give(m,p,{105,205,304})
m.board={{ids={21,22,23}},{ids={24,25,26}}}
assert(#m:view(1).specialCards==0 and m:command(1,{op="special",index=3,ids={}},2))
for i=21,26 do m.tiles[i].placedBy=1 end
m.active=2
local before=#p.hand
assert(not m:command(1,{op="use",id="A165"},2))
assert(m.active==1 and #p.hand==before+6 and m:view(1).specialCards[1].index==3)
assert(m:command(1,{op="use",id="A165"},2))
assert(p.extraTurn and #m.board==0)
use(m,3,{1,2})
assert(p.vp==1)
for _,ev in ipairs(m:view(1).events) do
	if ev.source=="C055" and ev.kind=="combo" then assert(ev.cuts==6) end
end
for _,count in ipairs({5,6}) do
	local game3,caster=game(C.comboById.C055.requiredIds,3)
	game3.active=2
	local other=game3.players[2]
	local oldA,oldB=#caster.hand,#other.hand
	local ids={}
	for i=1,count do
		local id=table.remove(game3.pile)
		game3.tiles[id].placedBy=if i<=3 then 1 else 2
		table.insert(ids,id)
	end
	game3.board={{ids=ids}}
	assert(not game3:command(1,{op="use",id="A165"},2))
	assert(#caster.hand==oldA+3 and #other.hand==oldB+count-3)
	assert(game3.active==1 and caster.extraTurn and #game3.board==0)
	assert(#game3:view(1).specialCards==(if count==6 then 1 else 0))
	local emitted=false
	for _,ev in ipairs(game3:view(1).events) do if ev.source=="C055" and ev.kind=="combo" then emitted=true end end
	assert(emitted)
	assert(not game3:command(1,{op="draw"},3))
	assert(game3.active==3)
end
print("PASS slash")
m,p=game(C.comboById.C058.requiredIds)
give(m,p,{105,205,304,411,112})
for i=1,4 do
	local g={ids={}}
	for j=1,3 do local id=30+i*3+j m.tiles[id].n=j m.tiles[id].c=i table.insert(g.ids,id) end
	table.insert(m.board,g)
end
use(m,4,{1,2,3,4})
assert(p.finish==5)
use(m,5,{})
assert(p.vp==1)
print("PASS drum")

local function again(m,p)
	m.active=p.seat m.turnId+=1
	E.MatchState.snapshotTurnStart(m,p)
end
local function play(m,p,ids)
	local b=R.copyBoard(m.board)
	table.insert(b,{ids=ids})
	local e=m:command(p.seat,{op="play",board=b},2)
	assert(not e,tostring(e))
end
m,p=game({"A159"})
p.hunterXp=21 m.shopNumber=5
give(m,p,{101,102,103,305,306,207,307,212,213,404})
play(m,p,{1,2,3})
assert(p.awakened=="C052")
again(m,p) use(m,12,{4,5})
again(m,p) use(m,13,{6,7})
again(m,p) use(m,14,{8,9})
assert(p.vp==1)
print("PASS shadow")
m,p=game({"A167"})
m.shopNumber=5
give(m,p,{101,102,103,104,105,106,107,108,212,213})
play(m,p,{1,2,3,4,5,6,7,8})
again(m,p) use(m,15,{})
assert(p.vp==1 and p.opened==7)
print("PASS gates")
m,p=game(C.comboById.C060.requiredIds)
give(m,p,{107,207,307,105,106,108,109,412})
use(m,10,{1})
play(m,p,{1,2,3})
again(m,p) use(m,10,{4,5})
again(m,p) use(m,10,{6,7})
assert(p.vp==1)
print("PASS clones")
m,p=game(C.comboById.C056.requiredIds)
give(m,p,{107,108,109,110})
local q=m.players[2]
q.hand={20,21,22,23,24,25,26}
for j=20,26 do m.tiles[j].n=j-13 m.tiles[j].c=j<23 and 2 or 3 end
m.tiles[23].n=8 m.tiles[24].n=9 m.tiles[25].n=10
use(m,11,{1})
local function hasNote()
	for _,card in ipairs(m:view(1).specialCards) do if card.index==11 then return true end end
	return false
end
assert(not hasNote() and m:view(1).manualRem.A166==nil)
assert(m:view(2).players[1].recordTarget==2 and not m:view(2).players[1].revealedNote)
assert(m:view(2).six.note==nil and m:view(1).six.note==7)
again(m,q) play(m,q,{20,21,22})
assert(p.roundUses.verdict==1)
assert(hasNote() and m:view(2).players[1].revealedNote==7)
assert(not m:view(2).players[1].recordTarget)
again(m,p) use(m,11,{2})
again(m,q) play(m,q,{23,24,25})
assert(p.vp==1)
print("PASS note")
m,p=game(C.comboById.C059.requiredIds)
give(m,p,{104,211,412})
m.board={{ids={31,32,33}}}
for i=31,33 do m.tiles[i].c=1 m.tiles[i].n=i-30 end
p.roundUses.missed=true
assert(not m:command(1,{op="play",board={{ids={31,32,33,1}}}},2))
assert(p.finish==6)
use(m,6,{})
assert(p.vp==1)
print("PASS punch")
for tag=1,8 do
	local ids={}
	for _,d in ipairs(C.items) do if d.synergy==tag then table.insert(ids,d.id) end end
	table.sort(ids,function(a,b) return C.byId[a].tier>C.byId[b].tier end)
	m,p=game({unpack(ids,1,5)})
	assert(p.levels[tag]==5,tag)
end
print("PASS 8 tags")
m,p=game({"A182"})
E.ShopService.startShop(m,2)
p.gold=50
E.TurnTransaction.startRound(m,3)
again(m,p)
local o=p.offer[1]
local before=m.shopNumber
assert(m:view(1).mobile)
local err=m:command(1,{op="mobileBuy",slot=1},4)
assert(not err,tostring(err))
assert(p.owned[o.id] and m.shopNumber==before and not p.offer[1])
print("PASS mobile")
m,p=game({"A063","A064","A069"})
assert(not m:command(1,{op="use",id="A063"},2))
assert(p.bet and not m:view(2).bet)
assert(not m:command(1,{op="bet",choice=1},2))
assert(not p.bet and m:command(1,{op="bet",choice=2},2))
print("PASS gamble")
m,p=game({"A183","A184"})
give(m,p,{101,201,301,104,105,106,401,202,302,402,112})
play(m,p,{1,2,3})
assert(p.missions.A183.step==1 and p.missions.A184.step==1)
again(m,p)
assert(not m:command(1,{op="play",board={{ids={1,2,3,7}}}},2))
assert(p.missions.A183.step==2 and p.missions.A184.step==0)
again(m,p)
play(m,p,{8,9,10})
assert(p.missions.A183.step==3)
print("PASS missions")
m,p=game({"A022","A030","A027"})
p.shopBoughtCount=0
assert(E.ShopService.quotePrice(m,p,C.byId.A067)==4)
print("PASS discounts")
m,p=game({})
give(m,p,{113,202,304,108,109})
assert(R.checkSpecial("R5",{1,2,3},{},m.tiles))
assert(not R.checkSpecial("R4",{1,2,3},{},m.tiles))
for n=1,4 do
	local owned={}
	local tags={}
	for _,d in ipairs(C.items) do
		if d.synergy and d.tier<=2 then owned[d.id]=true tags[d.synergy]=(tags[d.synergy] or 0)+1 end
	end
	p.owned=owned
	E.MatchState.recomputeCombos(m,p)
	for j,count in pairs(tags) do assert(p.levels[j]==math.min(count,4)) end
end
print("PASS cap")
m,p=game(C.comboById.C051.requiredIds)
give(m,p,{105,107,209,211,404})
use(m,1,{1,2,3,4})
assert(p.vp==1 and #m.board==2)
m,p=game(C.comboById.C060.requiredIds)
give(m,p,{107,207,307,105,106,108,109,412})
use(m,10,{1})
use(m,10,{1,2,3,4,5,6,7})
assert(p.vp==1 and #m.board==3)
print("PASS multi")
do
	local ids={}
	for _,r in ipairs(C.combos) do
		assert(not ids[r.id])
		ids[r.id]=true
		if r.stageIndex then
			assert(#r.requiredIds>=5)
			for i=2,5 do assert(#r.effects[i]>0) end
		end
	end
	local match,owner=game({"A161","A162"})
	assert(not owner.links.C051 and #match:view(1).specialCards==0)
	assert(E.ShopService.grantAugment(match,owner,"A163"))
	assert(#match:view(1).specialCards==2)
	assert(#C.collabsFor("A162")==2)
	local count=#owner.hand
	assert(match:command(1,{op="special",index=6,ids={}},2))
	assert(#owner.hand==count)
	local bag={A011=true,A012=true}
	assert(C.stage(C.comboById.C037,bag)==2)
	print("PASS v3 registry, instant completion, rack separation")
end
