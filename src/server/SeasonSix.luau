local S=require("./MatchState")
local Attack=require("./AttackResolver")
local V={}
local function hit(m,p,id,n,all,pierce)
	local dealt=0
	for _,q in ipairs(m.players) do
		if q~=p and (all or q.seat==S.getTarget(m,p.seat)) then
			dealt+=Attack.resolve(m,p.seat,q.seat,n,{sourceId=id,unbound=all,pierce=pierce,isTranscendent=true,isSingleTarget=not all})
		end
	end
	return dealt
end
local function joker(m,p,min,cap)
	local n=0
	for _,i in ipairs(p.hand) do if m.tiles[i].joker then n+=1 end end
	if n<min then m.TilePool.jokerizeRandom(m.tiles,S.playableHand(p),math.min(cap,min-n),m.rng) end
end
local function growth(m,p)
	local u=p.roundUses
	if p.growth=="A159" then
		if p.hunterXp>=12 then u.igris=true end
		if p.hunterXp>=18 then u.iron=true end
		if p.hunterXp<24 or (m.shopNumber or 0)<5 then return end
		u.beru=true
		p.awakened="C052"
	elseif p.growth=="A167" and p.opened==8 and (m.shopNumber or 0)>=5 then p.awakened="C053"
		if not p.matchCounts.eighth then p.matchCounts.eighth=true p.roundUses.extra=1 end
	else return end
	if not p.combos[p.awakened] then S.recomputeCombos(m,p) end
end
function V.deal(m,p)
	local l,u=p.levels,p.roundUses
	p.bet=nil p.extraTurn=false
	p.taunt,p.timeCap,p.finish,p.rubber,p.singular=nil,nil,nil,nil,nil
	u.guard=({0,0,1,2,4})[l[4]] or 0
	if l[4]>=4 then S.grantReturn(m,p,l[4]-3,"guard",true) end
	if l[3]>=3 then S.addGold(m,p,math.min(2,l[3]-2)) end
	if l[2]>=3 then joker(m,p,l[2]-2,3) end
	if l[7]==2 then p.pendingHalfConvert+=1 elseif l[7]>=3 then p.pendingFreeConvert+=if l[7]==5 then 2 else 1 end
	if l[8]==4 then p.pendingHalfConvert+=1 end
	if p.growth=="A159" then
		if p.hunterXp>=6 then p.pendingFreeConvert+=1 else p.pendingHalfConvert+=1 end
	end
	growth(m,p)
	u.readyCombos=table.clone(p.combos)
end
function V.start(m,p)
	local l,u=p.levels,p.roundUses
	u.turns=(u.turns or 0)+1
	if u.turns>=2 then
		if l[2]>=4 then joker(m,p,l[2]-3,1) end
		if l[7]>=4 or p.combos.C058 then p.pendingFreeConvert+=1 end
	end
	if l[2]==5 then p.pendingFreeConvert+=1 end
	if l[8]==5 then p.pendingFreeConvert+=3 u.silence=nil end
end
function V.missions(m,p,r)
	if p.extraTurn or p.prison>0 then return end
	local count,colors,n=0,{},0
	local normal={}
	if r then
		for id in pairs(r.placedIds) do
			local t=m.tiles[id]
			if not t.joker and not t.special then
				normal[id]=true
				count+=1
				if not colors[t.c] then n+=1 colors[t.c]=true end
			end
		end
	end
	local set,run,append=false,false,false
	for _,g in ipairs(r and r.board or {}) do
		local fresh=0
		for _,id in ipairs(g.ids) do if normal[id] then fresh+=1 end end
		if fresh==#g.ids and not g.ruleId then
			if m.tiles[g.ids[1]].n==m.tiles[g.ids[2]].n and fresh==3 then set=true end
			if m.tiles[g.ids[1]].c==m.tiles[g.ids[2]].c and fresh>=3 then run=true end
		elseif fresh>0 and not g.ruleId then
			for _,old in ipairs(r.previous or {}) do
				local keep=not old.ruleId
				for _,id in ipairs(old.ids) do if not table.find(g.ids,id) then keep=false end end
				if keep then append=true end
			end
		end
	end
	for id,v in pairs(p.missions) do
		if p.owned[id] and v.step<3 and m.turnId>v.after then
			local ok=if id=="A183" then {count>=3,count==1,n>=3} else {set,run,append}
			v.step=if ok[v.step+1] then v.step+1 else 0
			v.status=if v.step==3 then "완료" elseif v.step>0 then "진행" elseif r then "조건 불일치" else "미제출"
			if v.step==3 then S.addGold(m,p,id=="A183" and 8 or 12) end
		end
	end
	if r and n==4 and p.levels[7]==5 and not p.roundUses.four then
		p.roundUses.four=true S.grantReturn(m,p,2,"alchemy",true)
	end
end
function V.commit(m,p,r)
	local u,l=p.roundUses,p.levels
	V.missions(m,p,r)
	local count,ordinary=0,0
	for id in pairs(r.placedIds) do
		local t=m.tiles[id]
		if t.special then continue end
		count+=1
		if t.joker then
			if l[2]>=2 and not u.clown then
				u.clown=true p.pendingHalfConvert+=1
				if l[2]==5 and not p.extraTurn then u.extra=1 end
			end
		else
			ordinary+=1
			if p.growth=="A167" and t.n<=8 and not p.gates[t.n] then
				p.gates[t.n]=true p.opened=(p.opened or 0)+1
				local key="gate"..t.n
				if not p.matchCounts[key] then
					p.matchCounts[key]=1
					if t.n<=5 then p.pendingHalfConvert+=1 else p.pendingFreeConvert+=1 end
				end
			end
		end
	end
	if p.growth=="A159" then
		if p.hunterXp<6 and p.hunterXp+count>=6 then p.pendingFreeConvert+=1 end
		p.hunterXp+=count
	end
	growth(m,p)
	if count>0 and S.hasAugment(p,"A107") and (u.pocket or 0)<3 and (p.matchCounts.pocket or 0)<4 then
		local q=m.players[S.getTarget(m,p.seat)]
		local stolen=S.addGold(m,p,math.min(q.gold,2,6-(p.matchCounts.stolen or 0)))
		q.gold-=stolen
		u.pocket=(u.pocket or 0)+1
		p.matchCounts.pocket=(p.matchCounts.pocket or 0)+1
		p.matchCounts.stolen=(p.matchCounts.stolen or 0)+stolen
	end
	if p.extraTurn then return end
	if l[1]==5 and count>=4 and not u.nuke then
		u.nuke=true hit(m,p,"nuke",8,true,true)
		for _,q in ipairs(m.players) do if q~=p and q.levels[8]<5 and not q.combos.C053 then q.roundUses.silence=(q.roundUses.turns or 0)+1 end end
		S.grantReturn(m,p,math.floor(#p.hand/2),"nuke",true)
	end
	local singular=l[5]==5 and u.turns>=3 and count>=4 and not u.singularity
	if singular or (l[5]>=2 and count>=3 and not u.pressure) then
		u.pressure=true
		if singular then u.singularity=true p.singular={} end
		for _,q in ipairs(m.players) do
			if q~=p and (l[5]>=4 or q.seat==S.getTarget(m,p.seat)) then
				q.timeCap=math.min(q.timeCap or 60,l[5]==2 and 5 or 3)
				if singular then p.singular[q.seat]=true end
			end
		end
	end
	if u.readyCombos.C059 and ordinary==1 and count==1 and not u.punch and (u.attempts or 0)<3 then
		u.attempts=(u.attempts or 0)+1
		if u.missed or S.rand(m,100)<=50 then
			u.missed=false
			if hit(m,p,"A170",8)>0 then u.punch=true p.finish=6 end
		else u.missed=true end
	end
end
return V