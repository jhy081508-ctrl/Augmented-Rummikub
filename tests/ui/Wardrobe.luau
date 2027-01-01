-- Run against an illustrated Rojo staging directory using --wardrobe.
-- Capture the widgets actually instantiated by the client, including the
-- table, the private shelf, the reaction pages and restricted slots.
local function recordShelf(name)
	if audit then measureCard(name .. "-" .. device[1], popup) end
	capture(name)
end
local function count(parent, pattern)
	local total = 0
	for _, el in ipairs(parent:GetDescendants()) do
		if el.Name:match(pattern) then total += 1 end
	end
	return total
end
local function findArt(parent, pattern, expected)
	if not texturesDisabled then
		assert(count(parent, pattern) >= expected, pattern .. " was not drawn")
	end
end
assert(#Wardrobe.shelf("tile") > #Wardrobe.shelf("felt"), "Pass the illustrated source directory in UI_SOURCE")
local preload = coroutine.create(Art.preload)
repeat
	assert(coroutine.resume(preload))
until coroutine.status(preload) == "dead"
local complete = Wardrobe.byId.portrait_gojo ~= nil
profile.coins, profile.trialOwned, profile.couponSerial, profile.operator = 1400, {}, 0, true
local market = services.MarketplaceService
local config = requireFile("./src/server/CommerceConfig")
local byAmount = {}
profile.coinOffers = {}
for id,amount in pairs(config.coinProducts) do
	byAmount[amount] = id
	market.quotes[id] = {PriceInRobux=amount,IsForSale=true,ProductId=id}
	table.insert(profile.coinOffers,{id=id,coins=amount})
end
table.sort(profile.coinOffers,function(a,b) return a.coins<b.coins end)
local pass = Wardrobe.Season.read(nil, 2940)
pass.total.matches, pass.total.duel, pass.total.different, pass.total.collabs, pass.total.wins = 17,1,3,8,4
pass.claimed, pass.xp = 2, 456
pass.weekly.matches, pass.weekly.commits, pass.weekly.collabs = 2, 12, 1
profile.season = Wardrobe.Season.view(pass)
update(lobbyState)
advance(1)
lounge.open(s)
choose("print_gojo")
findArt(popup, "^charcovers_", 1)
findArt(popup, "^charfaces_", 3)
recordShelf("wardrobe-shop")
local function pressNamed(name)
	for _, node in ipairs(popup:GetDescendants()) do
		if node.Name == name then
			assert(node.Activated.fn, name)()
			return
		end
	end
	error("Missing " .. name)
end
local before = #requests
for n = 1, 13 do pressNamed("Sample 1 · " .. n) end
assert(#requests == before and count(popup, "^Sample 1 · 1$") == 1)
assert(Wardrobe.firstReactionPage({ house = true }) == #Wardrobe.reactionPages)
assert(Wardrobe.firstReactionPage(profile.owned) == 1)
for _, style in ipairs(Wardrobe.shelf("tile")) do
	if style.tileOnly then
		assert(not Wardrobe.canSell(style.pack))
		assert(Wardrobe.canWear(profile.owned, "tile", style.id))
		assert(not Wardrobe.canWear(profile.owned, "felt", style.id))
		assert(not Wardrobe.canWear(profile.owned, "aura", style.id))
		assert(not Wardrobe.canWear({house = true}, "tile", style.id))
		choose(style.id)
		if audit then measureCard(style.id .. "-" .. device[1], popup) end
		if dump and style.id ~= "print_gojo" and device[1] == "pc" then capture("wardrobe-" .. style.id) end
		click(popup, style.name .. " 착용")
		local sent = requests[#requests]
		assert(sent.op == "equip" and sent.slot == "tile" and sent.id == style.id)
	end
end
for _, key in ipairs({"프로필", "보드"}) do
	click(popup, key)
	assert(count(popup, "^Preview print_") == 0)
end
if complete then
	assert(#Wardrobe.reactionPages==10 and #Wardrobe.emotes==109)
	assert(Wardrobe.emotes[17].name=="여유 만만" and Wardrobe.emotes[32].name=="결의")
	click(popup,"타일")
	choose("portrait_jinwoo")
	findArt(popup,"^charportraits_", 9)
	recordShelf("wardrobe-color")
	click(popup, "프로필")
	findArt(popup,"^charprofiles_", 9)
	recordShelf("wardrobe-profile")
	for _, item in ipairs(Wardrobe.shelf("aura")) do
		if item.profileOnly then
			assert(Wardrobe.canWear(profile.owned,"aura",item.id) and not Wardrobe.canWear(profile.owned,"tile",item.id))
			choose(item.id)
			click(popup, item.name .. " 착용")
			local sent = requests[#requests]
			assert(sent.op=="equip" and sent.slot=="aura" and sent.id==item.id)
		end
	end
	choose("profile_gojo")
	click(popup,"이모티콘")
	choose("33")
	findArt(popup, "^charexpressions_", 6)
	findArt(popup, "^charsleep_", 1)
	recordShelf("wardrobe-expressions")
	local beforeOrder = #requests
	click(popup,"코인 체험")
	click(popup,"세트 1,000코인")
	assert(#requests==beforeOrder)
	click(popup,"취소")
	click(popup,"전체 체험")
else
	click(popup,"이모티콘")
end
choose("17")
findArt(popup, "^charemotes_", 1)
recordShelf("wardrobe-collection")
click(popup, "감정 표현 보내기")
assert(requests[#requests].op == "emote" and requests[#requests].id == 17)
if complete then
	show(nil)
	lounge.open(s,"felt")
	choose("board_jinwoo")
	recordShelf("wardrobe-boards")
	findArt(popup,"^charboards_",10)
	click(popup,"그림자 성채 착용")
	assert(requests[#requests].id=="board_jinwoo" and requests[#requests].slot=="felt")
	profile.wear.felt="board_jinwoo"
	show(nil)
	for _,el in ipairs(page:GetDescendants()) do
		if el.Name=="Wallet" then el.Activated.fn() break end
	end
	assert(modal=="season" and lounge.season.charging(), "waiting-room wallet must open top-up directly")
	show(nil)
	lounge.season.open(s)
	recordShelf("wardrobe-pass")
	assert(count(popup,"^Reward %d+") == 10)
	click(popup,"100코인 받기")
	assert(requests[#requests].op=="passClaim")
	lobbyState.bonus = { op = "passClaim", status="ok", ok=true, message="패스 보상  +100 코인" }
	pass.claimed = 4
	profile.season = Wardrobe.Season.view(pass)
	update(lobbyState)
	lobbyState.bonus = nil
	click(popup,"도전과제")
	recordShelf("wardrobe-missions")
	click(popup,"쿠폰")
	recordShelf("wardrobe-coupon")
	click(popup,"코인 충전")
	click(popup,"1,000 코인")
	assert(count(popup,"^Action · 1,000코인 테스트 충전$")==1 and #market.prompts==0)
	recordShelf("wardrobe-charge-studio")
	click(popup,"1,000코인 테스트 충전")
	local simulated=requests[#requests]
	assert(simulated.op=="studioTopUp" and simulated.serial==0 and simulated.productId==byAmount[1000] and not simulated.coins)
	assert(count(popup,"^Action · 확인 중$")==1 and #market.prompts==0)
	profile.lastTopUp={serial=1,id=byAmount[1000],coins=1000,trial=true}
	profile.coins+=1000
	lobbyState.bonus={op="studioTopUp",ok=true}
	update(lobbyState)
	assert(count(popup,"^Action · 금액 선택$")==1 and #market.prompts==0)
	recordShelf("wardrobe-trial-paid")
	profile.coins-=1000
	profile.lastTopUp,lobbyState.bonus=nil,nil
	click(popup,"운영")
	assert(requests[#requests].op=="promoList")
	lobbyState.bonus = { op="promoList", ok=true, status="list", codes={} }
	update(lobbyState)
	click(popup,"5회")
	click(popup,"1,000코인 코드 만들기")
	click(popup,"발급 확정")
	assert(requests[#requests].op=="promoCreate" and requests[#requests].limit==5)
	-- Deliberately impossible demo string. No active code is stored or displayed.
	local ticket={code="RC-DEMO-ONLY-SHOW-CASE",user=0,limit=5,untilTime=1799434800}
	lobbyState.bonus = {op="promoCreate",ok=true,status="issued",codes={ticket},message="새 코드가 발급됐어요."}
	update(lobbyState)
	recordShelf("wardrobe-operator")
	click(popup,"쿠폰")
	click(popup,"최근 코드 넣기")
	for _, element in ipairs(popup:GetDescendants()) do
		if element.Name=="BetaCode" then assert(element.Text==ticket.code) end
	end
	click(popup,"쿠폰 사용")
	assert(requests[#requests].op=="promoRedeem" and requests[#requests].code==ticket.code and requests[#requests].serial==0)
	lobbyState.bonus = {op="promoRedeem",ok=true,status="ok",message="베타 쿠폰  +1000 코인  ·  남은 횟수 4회",left=4}
	profile.couponSerial=1
	update(lobbyState)
	click(popup,"쿠폰 사용")
	assert(requests[#requests].serial==1)
	update(lobbyState)
	lobbyState.bonus = nil
	show(nil)
end
profile.wear.tile = if complete then "portrait_gojo" else "print_gojo"
if complete then profile.wear.aura="profile_gojo_4" end
update(lobbyState)
capture("wardrobe-seat")
local match = TestEngine.new(16, 0, 4)
match:startRound(0)
local snap = match:view(1)
snap.lab = false
update(snap, 2)
advance(3)
advance(3)
vfxLayer:ClearAllChildren()
findArt(page, if complete then "^charportraits_" else "^charfaces_", 1)
capture("wardrobe-match")
if complete then
	for i,board in ipairs(Wardrobe.shelf("felt")) do
		if not board.stage then break end
		assert(Wardrobe.canWear(profile.owned,"felt",board.id))
		assert(not Wardrobe.canWear(profile.owned,"aura",board.id))
		profile.wear.felt = board.id
		profile.wear.tile = Wardrobe.byPack[board.pack].tiles[1].id
		update(snap,2)
		findArt(page,"^charboards_",1)
		if dump and device[1]=="iphone-landscape" then capture("wardrobe-"..board.id) end
	end
	profile.wear.felt="board_gojo"
	profile.wear.tile="portrait_gojo"
	update(snap,2)
end
show("emotes")
if complete then
	findArt(popup, "^charexpressions_", 7)
	findArt(popup,"^charsleep_",1)
end
recordShelf("wardrobe-reactions")
for i, entries in ipairs(Wardrobe.reactionPages) do
	if audit then measureCard("emoji-" .. i .. "-" .. device[1], popup) end
	for _, item in ipairs(entries) do
		assert(count(popup,"^Reaction " .. item.index .. "$")==1, item.name)
	end
	if i == #Wardrobe.reactionPages then recordShelf("wardrobe-classic") end
	click(popup,"›")
end
click(popup,"‹")
click(popup,"‹")
pressNamed("Reaction " .. Wardrobe.reactionPages[#Wardrobe.reactionPages - 1][1].index)
assert(requests[#requests].op == "emote")
show(nil)
reactions.OnClientEvent.fn(s.session, 1, if complete then Wardrobe.byPack.ink_gojo.entries[12].index else 17)
capture("wardrobe-bubble")
advance(3)
for _, style in ipairs(Wardrobe.shelf("tile")) do
	if style.tileOnly then
		profile.wear.tile = style.id
		update(snap, 2)
		findArt(page, "^" .. style.portrait.sheet .. "_", 1)
		if dump and device[1] == "iphone-landscape" then
			capture("wardrobe-play-" .. style.id)
		end
	end
end
-- Every face must have a separate number glyph. Shrinking and special states
-- have the normal number layout and do not lose the actionable surface.
local sample = box(page, 0, 0, 1, 1, nil)
for _, style in ipairs(Wardrobe.shelf("tile")) do
	if style.tileOnly then
		if dump and device[1] == "pc" then
			local rack = box(page, 0, 0, 96 * 13, 128 * 4, nil)
			for suit = 1, 4 do
				for value = 1, 13 do
					K.tile(rack, (value - 1) * 96 + 4, (suit - 1) * 128 + 6, 88, 115, { n = value, c = suit, skin = style.id })
				end
			end
			capture("swatch-" .. style.id, nil, rack)
			rack:Destroy()
		end
		if style.finish == "portrait" then
			local joker = K.tile(sample, 0, 0, 62, 83, { n = 0, joker = true, skin = style.id })
			findArt(joker, "^" .. (style.jokerArt or style.portrait).sheet .. "_", 1)
			findArt(joker, "^chrome_nJ$", 1)
			joker:Destroy()
			for _, state in ipairs({{sealed=1},{blocked=true},{small=true}}) do
				state.n, state.skin, state.c=12,style.id,4
				local hidden = K.tile(sample,0,0,if state.small then 23 else 45,55,state,nil,false,false,state.blocked)
				assert(count(hidden, "^charportraits_")==0)
				hidden:Destroy()
			end
		end
		for n = 1, 13 do
			local tile = K.tile(sample, 0, 0, 47, 61, {n = n, c = 1 + (n - 1) % 4, skin = style.id}, function() end)
			assert(tile.Size.X.Offset == 47 and tile.Size.Y.Offset == 61)
			findArt(tile, "^" .. style.portrait.sheet .. "_", 1)
			findArt(tile, "^chrome_n" .. n .. "$", 1)
			tile:Destroy()
		end
	end
end
for _, spec in ipairs({{n = 0, c = 1}, {n = 13, c = 1, sealed = 2}, {n = 10, c = 4, blocked = true}, {n = 12, c = 2, small = true}}) do
	spec.skin = "print_gojo"
	local tile = K.tile(sample, 0, 0, if spec.small then 23 else 45, 55, spec, nil, false, false, spec.blocked)
	assert(count(tile, "^charfaces_") == 0)
end
sample:Destroy()
-- Optional art proof. Same assets and runtime widgets, no runtime menu.
if dump and complete and device[1]=="pc" then
	local proof = box(page, 0, 0, 1080, 730, Color3.fromHex("10171E"))
	local foil = Color3.fromHex("EFD4A1")
	text(proof, 29, 18, 360, 24, "RUMMY  CHAOS     /     5.3.3", 13, foil, "left", "display")
	text(proof, 27, 45, 480, 46, "캐릭터 컬렉션", 35, K.c.white, "left", "display")
	text(proof, 530, 49, 519, 37, "타일 20종    ·    프로필 23종    ·    이모티콘 93종", 17, foil, "right", "bold")
	for i = 1, 9 do
		local style = Wardrobe.shelf("tile")[i]
		local pack = Wardrobe.byPack[style.pack]
		local swatch = box(proof, 26 + (i-1)%3 * 346, 108 + math.floor((i-1)/3) * 200, 335, 187, Color3.fromHex(style.shadow), 13)
		local highlight = Color3.fromHex(style.foil)
		K.grad(swatch, Color3.fromHex(style.felt), Color3.fromHex(style.shadow), 44)
		K.stroke(swatch, Color3.fromHex(style.rim),1,0.38)
		K.tile(swatch,14,21,112,146,{n=({7,11,1,8,13,4,12,9,3})[i], c=({2,1,3,2,1,4,4,1,2})[i],skin=style.id})
		K.badge(swatch,143,23,48,Wardrobe.style(pack.profiles[1].id))
		K.fit(text(swatch,200,19,127,32,pack.name,20,K.c.white,"left","bold"),13)
		text(swatch,201,50,127,23,Wardrobe.coinPrice(pack.key) .. " 코인",15,highlight,"left","bold")
		box(swatch,144,85,172,1,highlight).BackgroundTransparency=0.7
		local first = pack.originalReactions+1
		K.sticker(swatch,pack.entries[first+1].index,139,95,99,75)
		K.sticker(swatch,pack.entries[#pack.entries].index,246,96,69,75)
	end
	capture("wardrobe-lineup",nil,proof)
	proof:Destroy()
	local cuts=box(page,0,0,1160,794,Color3.fromHex("0A121B"))
	text(cuts,28,17,510,25,"RUMMY  CHAOS      /      5.3.3      +      SEASON  01",13,foil,"left","display")
	text(cuts,27,43,480,43,"월야의 결투",32,K.c.white,"left","display")
	text(cuts,610,48,520,33,"캐릭터 보드  9종     /     각 400 코인",17,foil,"right","bold")
	for i=1,9 do
		local style=Wardrobe.shelf("felt")[i]
		local holder=box(cuts,27+(i-1)%3*375,106+math.floor((i-1)/3)*225,356,211,nil)
		K.arena(holder,style,356,167,"preview")
		text(holder,3,173,224,32,style.name,18,K.c.white,"left","bold")
		text(holder,182,174,170,30,Wardrobe.byPack[style.pack].name,14,Color3.fromHex(style.foil),"right","bold")
	end
	capture("wardrobe-arenas",nil,cuts)
	cuts:Destroy()
end
if complete then
	local all = profile.owned
	profile.owned, profile.admin, profile.operator = {house=true}, false, false
	profile.wear = Wardrobe.clean(profile.owned)
	profile.coins = 100
	local originalStudio=services.RunService.IsStudio
	services.RunService.IsStudio=function() return false end
	update(lobbyState,3)
	lounge.open(s,"tile")
	choose("portrait_jinwoo")
	recordShelf("wardrobe-coins")
	local beforeBuy = #requests
	click(popup,"단품 300코인")
	click(popup,"코인 충전")
	advance(0)
	assert(count(popup, "^Action · 200 Robux로 충전$")==1 and #market.prompts==0)
	assert(count(popup, "^Action · [%d,]+ 코인$")==7 and #requests==beforeBuy)
	recordShelf("wardrobe-charge")
	click(popup,"200 Robux로 충전")
	advance(0)
	assert(#market.prompts==1 and market.prompts[1]==byAmount[200])
	market.PromptProductPurchaseFinished.fn(77,byAmount[300],false)
	market.PromptProductPurchaseFinished.fn(999,byAmount[200],false)
	assert(count(popup,"^Action · 확인 중$")==1)
	market.PromptProductPurchaseFinished.fn(77,byAmount[200],false)
	assert(profile.coins==100 and #requests==beforeBuy)
	click(popup,"200 Robux로 충전")
	advance(0)
	market.PromptProductPurchaseFinished.fn(77,byAmount[200],true)
	assert(profile.coins==100 and #requests==beforeBuy and #market.prompts==2)
	assert(count(popup,"^Action · 확인 중$")==1)
	profile.lastTopUp = {serial=1,id=byAmount[200],coins=200}
	profile.coins=300
	update(lobbyState,3)
	recordShelf("wardrobe-deposit")
	click(popup,"상품으로 돌아가기")
	recordShelf("wardrobe-confirm")
	assert(#requests==beforeBuy)
	click(popup,"300코인 사용")
	local order=requests[#requests]
	assert(order.op=="coinBuy" and order.key=="item/tile/portrait_jinwoo" and order.cost==nil and #requests==beforeBuy+1)
	assert(count(popup,"^Action · 구매 확인 중$")==1)
	profile.owned[order.key]=true
	profile.coins=0
	update(lobbyState,3)
	recordShelf("wardrobe-unlocked")
	click(popup,"성진우 착용")
	assert(requests[#requests].id=="portrait_jinwoo")
	assert(count(popup,"^Action · 세트 완성 700코인$")==1)
	choose("portrait_nightguy")
	assert(count(popup,"^Action · 단품 300코인$")==1)
	profile.owned.ink_jinwoo=true
	profile.wear.aura="profile_jinwoo"
	profile.wear.tile="portrait_jinwoo"
	update(lobbyState,3)
	show("emotes")
	findArt(popup,"^charexpressions_",7)
	click(popup,"›")
	assert(count(popup, "^Reaction 1$")==1)
	show(nil)
	local rooms = { phase="lobby", seat=0, count=0, rooms={}, players={} }
	update(rooms,4)
	capture("wardrobe-home")
	for _, el in ipairs(page:GetDescendants()) do
		if el.Name=="Wallet" then el.Activated.fn() break end
	end
	assert(modal=="season" and lounge.season.title()=="코인 충전")
	recordShelf("wardrobe-charge-full")
	click(popup,"300 코인")
	market.quotes[byAmount[300]].PriceInRobux=301
	click(popup,"300 Robux로 충전")
	advance(0)
	assert(#market.prompts==2 and not pcall(click,popup,"300 코인"))
	click(popup,"400 코인")
	market.quotes[byAmount[400]].IsForSale=false
	click(popup,"400 Robux로 충전")
	advance(0)
	assert(#market.prompts==2 and not pcall(click,popup,"400 코인"))
	click(popup,"500 코인")
	market.quotes[byAmount[500]]=nil
	click(popup,"500 Robux로 충전")
	advance(0)
	assert(#market.prompts==2 and not pcall(click,popup,"500 코인"))
	click(popup,"1,000 코인")
	click(popup,"1,000 Robux로 충전")
	profile.walletError=true
	update(rooms,4)
	advance(0)
	assert(#market.prompts==2, "a stale quote must stop when a wallet goes offline")
	profile.walletError=nil
	update(rooms,4)
	click(popup,"1,000 코인")
	click(popup,"1,000 Robux로 충전")
	show(nil)
	advance(0)
	assert(#market.prompts==2 and not modal, "a dismissed sheet must not launch a late prompt")
	services.RunService.IsStudio=originalStudio
	for _, el in ipairs(page:GetDescendants()) do
		if el.Name == "MyProfile" then el.Activated.fn() break end
	end
	assert(modal=="closet" and count(popup,"^Preview profile_jinwoo$")==1)
	recordShelf("wardrobe-myprofile")
	profile.owned, profile.admin=all,true
end
print("PASS wardrobe", device[1], #Wardrobe.styles, #Wardrobe.emotes)
