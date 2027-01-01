local State=require("./MatchState")
local Attack=require("./AttackResolver")
local T={}
local recipes={"C051","C051","C055","C058","C058","C059","C057","C057","C057","C060","C056","C052","C052","C052","C053"}
function T.cards(p)
	local u=p.roundUses
	local c=u.readyCombos or {}
	local cards={}
	for i,id in ipairs(recipes) do
		local enabled=c[id] and p.combos[id]
		if i>=12 and i<=14 then enabled=({u.igris,u.iron,u.beru})[i-11] end
		if i==3 then enabled=enabled and u.slash end
		if i==15 then enabled=p.combos.C053 end
		if i>=7 and i<=9 then enabled=enabled and i==(u.breath or 7) end
		if enabled and not u["used"..i] and not (i==11 and (p.noteNumber or (u.verdict or 0)>=2)) then
			table.insert(cards,{index=i,locked=(i==5 and not u.drum) or (i==6 and not u.punch) or false})
		end
	end
	return cards
end
local function normal(m,id) return not m.tiles[id].joker and not m.tiles[id].special end
local function groupOf(board,id)
	for _,g in ipairs(board) do if table.find(g.ids,id) then return g end end
end
function T.allowed(m,p,board)
	for _,old in ipairs(m.board) do
		local g=groupOf(board,old.ids[1])
		local locked=p.taunt~=nil
		local beru=false
		for _,id in ipairs(old.ids) do
			if m.tiles[id].special then locked=true end
			if m.tiles[id].special==14 and m.tiles[id].placedBy==p.taunt then beru=true end
		end
		if locked then
			if not g or (p.taunt and not beru and #old.ids~=#g.ids) or g.ruleId~=old.ruleId then return false end
			for _,id in ipairs(old.ids) do if not table.find(g.ids,id) then return false end end
		end
	end
	return true
end
local function extension(m,g,id)
	if g.ruleId then return end
	local tiles=table.clone(m.tiles)
	local t=table.clone(tiles[id])
	tiles[id]=t
	local ids=table.clone(g.ids)
	table.insert(ids,id)
	for n=1,13 do for c=1,4 do
		t.n,t.c=n,c
		if m.Rules.checkNormal(ids,g.jokers,tiles) then return t end
	end end
end
T.extension=extension
function T.prepare(m,p,a)
	local u=p.roundUses
	local i=a.index
	local valid=false
	for _,card in ipairs(T.cards(p)) do if card.index==i and not card.locked then valid=true end end
	if not valid or (p.prison>0 and not (i==3 and u.slash or i==15 or i==5 or i==6)) or p.retryActive or (p.finish and p.finish~=i) then return "사용할 수 없는 특수 타일입니다." end
	if (u.silence or -1)>=(u.turns or 0) and p.levels[8]<5 and not p.combos.C053 then return "궁극기 봉인 중입니다." end
	local ids=a.ids
	if type(ids)~="table" or #ids>13 then return "손패 선택을 확인하세요." end
	local seen={}
	for j,id in pairs(ids) do
		if type(j)~="number" or j<1 or j>#ids or j%1~=0 or type(id)~="number" or seen[id] or not table.find(p.hand,id) or p.seals[id] or (i~=15 and not normal(m,id)) then return "사용 가능한 손패만 선택하세요." end
		seen[id]=true
	end
	for j=1,#ids do if ids[j]==nil then return "잘못된 선택입니다." end end
	local q=m.players[State.getTarget(m,p.seat)]
	local first=m.tiles[ids[1]]
	-- Selected order is significant. Try complete disjoint partitions before a single meld.
	if not a.single and ((i<=2 and #ids>=4 and not u.used1 and not u.used2)
		or (i==10 and u.body and not u.copies and seen[u.body] and #ids>=7)) then
		local start=1
		local bodyGroup
		if i==10 then
			for size=3,#ids-4 do
				local group={unpack(ids,1,size)}
				if table.find(group,u.body) and m.Rules.checkNormal(group,nil,m.tiles) then bodyGroup=group start=size+1 break end
			end
		end
		if i~=10 or bodyGroup then
			for split=start+1,#ids-2 do
				local _,_,left=T.prepare(m,p,{single=true,index=i,ids={unpack(ids,start,split)}})
				if not left then continue end
				local copy=table.clone(p)
				copy.roundUses=table.clone(u)
				if i==10 then copy.roundUses.copies=1 end
				local _,_,right=T.prepare(m,copy,{single=true,index=if i==10 then 10 else 3-i,ids={unpack(ids,split+1)}})
				if not right then continue end
				if bodyGroup then table.insert(left.board,{ids=bodyGroup}) end
				table.insert(left.board,right.board[#right.board])
				left.tiles[right.key]=right.tiles[right.key]
				left.second=right
				return nil,"play",left
			end
		end
	end
	if i==11 then
		if #ids~=1 or p.extraTurn or (u.noteSeat and u.noteSeat~=q.seat) then return "같은 표적과 내 숫자 패 1장을 지정하세요." end
		p.noteTarget,p.noteNumber,u.noteSeat=q.seat,first.n,q.seat
		u.revealedNote=nil
		State.addEvent(m,"luck",{seat=p.seat,to=q.seat,text="데스노트 · 비공개 기록"})
		return nil,"stay"
	elseif i==15 then
		if #p.hand<=8 then ids=table.clone(p.hand) elseif #ids~=8 then return "소각할 패 8장을 고르세요." end
		m.TilePool.returnAndShuffle(m.pile,p.hand,ids,m.rng)
		p.gates[8],p.opened,p.awakened,u.used15=nil,7,nil,true
		State.recomputeCombos(m,p)
		return nil,if #p.hand==0 then "C053" else "end"
	elseif i==5 or i==6 then
		if #ids>0 then return "다른 패를 선택 해제하세요." end
		return nil,recipes[i]
	elseif i==3 then
		local b=m.tiles[ids[2]]
		if #ids~=2 or first.n~=b.n or first.c==b.c then return "같은 숫자, 다른 색 두 장이 필요합니다." end
		m.TilePool.returnAndShuffle(m.pile,p.hand,ids,m.rng)
		return nil,"C055"
	elseif i==10 and not u.body then
		if #ids~=1 then return "본체로 쓸 패 1장을 선택하세요." end
		u.body,u.bodyN,u.bodyC=ids[1],first.n,first.c
		return nil,"stay"
	end
	local board=m.Rules.copyBoard(m.board)
	local plan={index=i,board=board,tiles=table.clone(m.tiles)}
	if i==4 then
		if p.taunt or p.eclipsed or #ids==0 then return "붙일 패를 순서대로 선택하세요." end
		local k=1
		for _,g in ipairs(board) do
			if not ids[k] then break end
			local t=extension(m,g,ids[k])
			if t then plan.tiles[ids[k]]=t table.insert(g.ids,ids[k]) k+=1 end
		end
		if k<=#ids then return "붙일 수 있는 기존 조합이 부족합니다." end
		plan.drum=#ids>=4
	elseif i>=7 and i<=9 then
		local group={ids=table.clone(ids)}
		if i==7 then
			if #ids~=3 or p.extraTurn then return "기본 턴에 같은 색 3연속을 선택하세요." end
			table.insert(board,group)
		else
			group=groupOf(board,u.anchor)
			if p.eclipsed or p.taunt or not p.extraTurn or not group or #group.ids~=(i==8 and 3 or 4) or #ids~=i-7 then return "같은 검무 조합에 이어 붙이세요." end
			for _,id in ipairs(ids) do table.insert(group.ids,id) end
		end
		local r=m.Rules.checkNormal(group.ids,nil,m.tiles)
		if not r or r.kind~="run" then return "같은 색 연속 숫자가 필요합니다." end
		plan.anchor=group.ids[1]
	else
		if #ids<2 or (i==10 and seen[u.body]) then return "별도 조합에 사용할 숫자 패 2장 이상을 고르세요." end
		local key=1000+m.round*1000+p.seat*100+i*2+(i==10 and (u.copies or 0) or 0)
		local t={id=key,special=i,joker=false,placedBy=p.seat}
		plan.tiles[key]=t
		local group=table.clone(ids)
		table.insert(group,key)
		local c=({[1]=1,[2]=2,[12]=3,[10]=u.bodyC})[i]
		for n=1,13 do
			if i==10 and n~=u.bodyN then continue end
			for color=1,4 do
				if c and color~=c then continue end
				t.c,t.n=color,n
				local r=m.Rules.checkNormal(group,nil,plan.tiles)
				if r and (i~=13 or r.kind=="set") then
					table.insert(board,{ids=group})
					plan.key=key
					return nil,"play",plan
				end
			end
		end
		return "선택한 패와 유효한 조합이 없습니다."
	end
	return nil,"play",plan
end
function T.apply(m,p,plan)
	local u=p.roundUses
	local q=m.players[State.getTarget(m,p.seat)]
	local function strike(source,n,all)
		for _,r in ipairs(m.players) do
			if r~=p and (all or r==q) then Attack.resolve(m,p.seat,r.seat,n,{sourceId=source,unbound=all,pierce=source=="C051" and all,isTranscendent=true}) end
		end
	end
	if plan then
		local i=plan.index
		u["used"..i]=true
		if i==1 then strike("C051",4)
		elseif i==2 then
			local n=0
			for _,id in ipairs(q.hand) do
				if normal(m,id) and not q.seals[id] and m.tiles[id].n~=7 then
					local t=m.tiles[id]
					t.n=14-t.n
					n+=1 if n==3 then break end
				end
			end
		elseif i==4 and plan.drum then u.drum=true p.finish=5
		elseif i>=7 and i<=9 then
			strike("C057",({2,3,5})[i-6])
			if i==9 then return "C057" end
			u.breath,u.anchor,u.extra=i+1,plan.anchor,1
			p.pendingFreeConvert+=1
		elseif i==10 then
			u.copies=(u.copies or 0)+1 u.used10=u.copies==2
			u["clone"..u.copies]=plan.key
		elseif i==12 then strike("C052",3)
		elseif i==13 then q.taunt=p.seat
		elseif i==14 then strike("C052",4,true) end
		if plan.second then return T.apply(m,p,plan.second) end
		if (i==1 or i==2) and u.used1 and u.used2 then strike("C051",8,true) return "C051" end
		if i>=12 and i<=14 and u.used12 and u.used13 and u.used14 then return "C052" end
	end
	if u.body and u.copies==2 then
		local a,b,c=groupOf(m.board,u.body),groupOf(m.board,u.clone1),groupOf(m.board,u.clone2)
		local t=m.tiles[u.body]
		if a and b and c and a~=b and a~=c and b~=c and t.n==u.bodyN and t.c==u.bodyC then return "C060" end
	end
end
return T