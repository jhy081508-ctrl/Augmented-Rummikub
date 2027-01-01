-- Drive the live input callbacks. A physical ID, never its number or suit,
-- identifies a piece. Test the fourth tile of both rows, and real twins.
local match = TestEngine.new(16, 0, 4)
match:startRound(0)
local function deal(count)
	local snap = match:view(1)
	snap.hand, snap.visible, snap.active = {}, {}, 1
	for i=1,count do
		local n = 1 + (i-1)%7
		table.insert(snap.hand,i)
		table.insert(snap.visible,{id=i,c=1+math.floor((i-1)/7)%4,n=n})
	end
	return snap
end

local function visible(rootNode)
	local ids, count = {}, 0
	local function walk(node)
		if node.Visible==false then return end
		local id = tonumber((node.Name or ""):match("^Tile (%d+)$"))
		if id then
			assert(not ids[id],"two visible copies of physical tile "..id)
			ids[id]=node
			count+=1
		end
		for _,child in ipairs(node:GetChildren()) do walk(child) end
	end
	walk(rootNode)
	return ids,count
end

local function press(tile)
	local x,y = 100, if port and tile.Position.Y.Offset>45 then 650 else 560
	tile.AbsolutePosition=Vector2.new(x-20,y-21)
	tile.AbsoluteSize=Vector2.new(42,54)
	local input={UserInputType=if touch then "Touch" else "MouseButton1",Position=Vector2.new(x,y)}
	tile.InputBegan.fn(input)
	return input
end
local function moveTo(input,x,y)
	input.Position=Vector2.new(x,y)
	Input.InputChanged.fn(if touch then input else {UserInputType="MouseMovement",Position=input.Position})
end
local function tap(tile,drift)
	local input=press(tile)
	if drift then
		moveTo(input,109,input.Position.Y-3)
		visible(gui)
		assert(#dragLayer:GetChildren()==0,"small motion inside the tile spawned a second picture")
	end
	Input.InputEnded.fn(input)
end
local function check(count)
	local refs,n=visible(gui)
	assert(n==count,"tile count "..n.." vs "..count)
	for id,btn in pairs(refs) do
		assert(activation.pieces[id]==btn,"stale tile reference "..id)
	end
	return refs
end
do
	local arena=TestEngine.new(303,0,2)
	for _,id in ipairs(C.comboById.C055.requiredIds) do assert(TestEngine.ShopService.grantAugment(arena,arena.players[1],id)) end
	arena:startRound(0)
	local ids={}
	for i=1,6 do
		local id=table.remove(arena.pile)
		arena.tiles[id].placedBy=1
		table.insert(ids,id)
	end
	arena.board={{ids=ids}}
	local before=arena:view(1)
	before.session=89
	local seq=arena.eventSeq
	assert(not arena:command(1,{op="use",id="A165"},1))
	local after=arena:view(1)
	after.session=89
	local batch={}
	for _,ev in ipairs(after.events) do if ev.seq>seq then table.insert(batch,ev) end end
	update(after,89)
	local board=activation.view().felt
	local runner=modules.Controller.new(vfxLayer,K,Art,nil,C,function()
		return {w=W,h=H,felt=board,seats={},players=after.players,tiles=tiles,me=1}
	end)
	runner:consume(batch,before,after,tiles,{},nil)
	runner:step(0.1)
	assert(runner.current and runner.current.job.id=="C055" and runner.current.cutin,"missing Sukuna cutin")
	runner:stop()
	local snap=deal(12)
	snap.specialCards={{index=1,locked=false},{index=6,locked=true}}
	snap.six={}
	update(snap,90)
	advance(3)
	local function find(node,name)
		if node.Name==name then return node end
		for _,child in ipairs(node:GetChildren()) do
			local found=find(child,name)
			if found then return found end
		end
	end
	find(gui,"SpecialRack6").Activated.fn()
	assert(K.specialIndex==6 and not currentCheck.valid)
	find(gui,"SpecialRack1").Activated.fn()
	local refs=check(12)
	tap(refs[1])
	tap(refs[3])
	assert(currentCheck.valid and K.specialIndex==1)
	assert(move(0))
	assert(find(gui,"SpecialMeld") and not find(gui,"SpecialRack1"))
	assert(find(gui,"SpecialTile1") and currentCheck.valid)
	undo()
	assert(find(gui,"SpecialRack1") and not find(gui,"SpecialMeld"))
	find(gui,"SpecialRack1").Activated.fn()
	refs=check(12)
	tap(refs[1])
	tap(refs[3])
	assert(move(0))
	submit()
	assert(requests[#requests].op=="special" and requests[#requests].index==1)
	assert(#requests[#requests].ids==2)
	local confirmed=deal(12)
	table.remove(confirmed.hand,3)
	table.remove(confirmed.hand,1)
	table.insert(confirmed.visible,{id=999,c=1,n=2,special=1,placedBy=1})
	confirmed.board={{ids={1,999,3}}}
	update(confirmed,91)
	advance(3)
	local placed=find(gui,"SpecialTile1")
	local normal=find(gui,"Tile 1")
	assert(placed and normal and placed.Size.X.Offset==normal.Size.X.Offset and placed.Size.Y.Offset==normal.Size.Y.Offset)
	for _,object in ipairs(placed:GetDescendants()) do
		assert(not object:IsA("TextLabel"),"unexpected special caption")
	end
	local written=deal(12)
	written.players[1].recordTarget=2
	written.players[1].combos={"C056"}
	written.players[1].build={"A166"}
	written.specialCards={}
	update(written,92)
	assert(find(gui,"DeathNoteBoard1") and find(gui,"SpecialTile11") and not find(gui,"SpecialRack11"))
	local hit=deal(12)
	hit.players[1].recordHits=1
	hit.players[1].recordSeat=2
	hit.players[1].revealedNote=7
	hit.specialCards={{index=11}}
	update(hit,92)
	local book=find(gui,"DeathNoteBoard1")
	assert(book and find(book,"Tile 7") and not find(gui,"SpecialRack11"))
	advance(2)
	assert(not find(gui,"DeathNoteBoard1") and find(gui,"SpecialRack11"))
	openRecipes()
	positions.expanded="C037"
	show("combos")
	show(nil)
	positions.expanded=nil
end
for run,skin in ipairs({"ivory","portrait_jinwoo","quasar"}) do
	profile.wear.tile=skin
	local snap=deal(14)
	update(snap,100+run)
	advance(3)
	vfxLayer:ClearAllChildren()
	local fixed=check(14)
	if port then assert(fixed[11].Position.Y.Offset>fixed[4].Position.Y.Offset,"expected two rows") end
	local tray=rackBox
	rackBox.AbsolutePosition=Vector2.new(0,440)
	rackBox.AbsoluteSize=Vector2.new(700,300)
	for _,id in ipairs({4,11,2,12,2,4,4,12,2}) do
		local expected=not selected[id]
		tap(fixed[id],id==4)
		assert((selected[id]~=nil)==expected,"wrong tap "..id)
		assert(rackBox==tray,"checking a tile rebuilt the rack")
		local refs=check(14)
		for tid,button in pairs(refs) do
			assert(button==fixed[tid],"checking replaced a tile")
			local badges=0
			for _,item in ipairs(button:GetDescendants()) do
				if item.Name=="RackCheck" and item.Visible then badges+=1 end
			end
			assert(badges==(if selected[tid] then 1 else 0),"check count "..tid)
		end
	end
	assert(#selectionList()==3)
	capture("rack-"..skin)
	local input=press(fixed[4])
	feltBox.AbsoluteSize=Vector2.new(600,400)
	surface.area.AbsoluteSize=Vector2.new(600,400)
	moveTo(input,400,200)
	assert(#dragLayer:GetChildren()>0)
	visible(gui)
	Input.WindowFocusReleased.fn()
	Input.InputEnded.fn(input)
	assert(#dragLayer:GetChildren()==0 and fixed[4].Visible)
	check(14)
	input=press(fixed[4])
	moveTo(input,400,200)
	Input.InputEnded.fn(input)
	assert(#draft==1 and #draft[1].ids==3 and currentCheck.count==3)
	assert(#dragLayer:GetChildren()==0)
	check(14)
	undo()
	check(14)
	assert(not next(selected))
	-- Genuine twins must stay selectable independently.
	snap=deal(14)
	snap.visible[11].c=snap.visible[4].c
	update(snap,200+run)
	fixed=check(14)
	tap(fixed[4])
	assert(selected[4] and not selected[11])
	tap(fixed[11])
	assert(#selectionList()==2)
	check(14)
end
-- A draw can be both fresh and checked, including when it starts row two.
-- It keeps one outline and the small label may never cover the number.
profile.wear.tile=if Wardrobe.byId.portrait_jinwoo then "portrait_jinwoo" else "ivory"
update(deal(10),440)
update(deal(14),440)
local fresh=check(14)
assert(recent[11] and recent[14])
tap(fresh[11],true)
assert(check(14)[11]==fresh[11])
local slot=surface.rack[11]
if slot.glow then assert(not slot.glow.Visible) end
local function findNotice(button)
	for _, child in ipairs(button:GetChildren()) do
		if child.Name=="RackNotice" then return child end
	end
end
local info=findNotice(fresh[11])
assert(info and info.Size.X.Offset<=fresh[11].Size.X.Offset)
if not texturesDisabled and Wardrobe.byId.portrait_jinwoo then
	assert(info.Position.Y.Offset+info.Size.Y.Offset < fresh[11].Size.Y.Offset*0.5)
end
capture("rack-new")
tap(fresh[11])
if slot.glow then assert(slot.glow.Visible) end
for _, key in ipairs(rackBox:GetDescendants()) do
	if key.Name=="Sort 2" then key.Activated.fn() break end
end
assert(not next(recent) and not findNotice(check(14)[11]))
byNumber=false

-- Public strings from MatchState. Skip configuration chatter and stop
-- at the actual opening of the current round, without merging real plays.
local snap = deal(14)
snap.history = {
	"2번 3장 배치",
	"1번 1장 뽑기",
	"4번 능력 사용: 선택 반납",
	"4번 1장 뽑기",
	"3번 3장 배치",
	"2번 · 그림자 군단 · 비공개 테스트 문구",
	"판 1 시작 (선공 2번)",
	"두 번째 무료 증강 선택",
	"3번 10장 배치",
}
local rows=MatchLog.entries(snap)
assert(#rows==7 and rows[1].action=="3장 제출" and rows[2].name=="나")
assert(rows[3].detail=="선택 반납" and rows[6].detail=="그림자 군단")
assert(rows[7].action=="1판 선공")
local hidden=MatchLog.entries({history={"알 수 없는 메시지","첫 번째 무료 증강 선택 (30초)","상점 오픈 (45초)"}})
assert(#hidden==0)
local extra=MatchLog.entries({seat=0,history={"매치 종료! 최종 우승: 1번","판 3 종료 (판 시간 종료) · 1번 +1승점",
	"3번 잭팟 +5G","2번 초월 저항 · C038 판승 저지","4번 · 이번 차례 봉인","2번 1장 뽑기","2번 1장 뽑기"}})
assert(#extra==7 and extra[1].name=="1번" and extra[2].action=="3판 승리  +1")
assert(extra[3].action=="잭팟 +5G" and extra[4].action=="승리 저지" and extra[5].action=="차례 봉인")
snap.board={{ids={21,22,23}},{ids={24,25,26}}}
for i,face in ipairs({{1,9},{2,9},{3,9},{4,4},{4,5},{4,6}}) do
	table.insert(snap.visible,{id=20+i,c=face[1],n=face[2],placedBy=if i<=3 then 3 else 2})
end
profile.wear.tile=if Wardrobe.byId.portrait_jinwoo then "portrait_jinwoo" else "ivory"
snap.pile=math.max(0,106-6-14-12*3)
snap.players[1].count=14
update(snap,600)
advance(3)
vfxLayer:ClearAllChildren()
local before=tableRect
local fixed=check(20)
for _, id in ipairs({4,11,3,12}) do tap(fixed[id],true) end
assert(#selectionList()==4 and tableRect.w==before.w and tableRect.h==before.h)
capture("play-log")
-- Move the fourth checked tile, then return to the rack without dropping.
-- The leading face in the preview must be the one under the finger.
local held=press(fixed[12])
local historySize=#saved
rackBox.AbsolutePosition=Vector2.new(0,440)
rackBox.AbsoluteSize=Vector2.new(700,300)
moveTo(held,350,500)
local dragged,count=visible(gui)
assert(count==19 and dragged[12] and dragged[12]~=fixed[12])
for _,id in ipairs({4,11,3,12}) do assert(not fixed[id].Visible) end
Input.InputEnded.fn(held)
assert(#saved==historySize and #selectionList()==4)
assert(check(20)[12]==fixed[12])
tap(fixed[4])
tap(fixed[11])
assert(#selectionList()==2)
if touch or port then
	click(page,"메뉴")
	assert(modal=="mobileMenu")
	capture("play-menu")
end
local n=0
local host=if touch or port then popup else page
for _, item in ipairs(host:GetDescendants()) do
	if item.Name=="PlayRecord" then
		n+=1
		if audit then measureCard("history-"..device[1].."-"..n,item) end
	end
	if item.ClassName=="TextLabel" then
		assert(not item.Text:find("비공개 테스트 문구",1,true))
		assert(not item.Text:find("10장 제출",1,true))
		assert(not item.Text:find("번 3장 배치",1,true))
	end
end
assert(n>0,"missing recent plays")
if modal then show(nil) end
local longName=string.rep("긴닉네임",5)
s.players[2].name=longName
render()
for _, t in ipairs(page:GetDescendants()) do
	if t.ClassName=="TextLabel" and t.Text==longName and t.Parent.Name=="PlayRecord" then
		assert(not t.TextWrapped and not t.TextScaled and t.TextTruncate==Enum.TextTruncate.AtEnd)
	end
end
print("PASS","rack",device[1],"gesture, single physical ID, real twins, history")
