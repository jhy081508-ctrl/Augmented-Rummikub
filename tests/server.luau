-- Local, in-memory substitutes for players, remotes and account services.
-- Both server scripts below are inserted verbatim by scripts/server.cjs.
local requireFile = require
local C = requireFile("./src/shared/Catalog")
local Wardrobe = requireFile("./src/shared/Wardrobe")
local modules = {
	Catalog = C,
	RoomBots = requireFile("./src/server/RoomBots"),
	Suggest = requireFile("./src/server/Suggest"),
	Rules = requireFile("./src/shared/Rules"),
	Wardrobe = Wardrobe,
	Season = Wardrobe.Season,
	["./PromoCodes"] = requireFile("./src/server/PromoCodes"),
	Engine = requireFile("./src/server/Engine"),
	["./Lab"] = requireFile("./src/server/Lab"),
	["./CommerceConfig"] = requireFile("./src/server/CommerceConfig"),
	["./ClosetWallet"] = requireFile("./src/server/ClosetWallet"),
}
modules.Lab = modules["./Lab"]
local function signal()
	local event = {}
	function event:Connect(fn)
		self.fire = fn
	end
	return event
end
local function boot(studio, private, universeId, existing)
	local clock = 0
	local oldProfiles, clients, remotes, online = existing or {}, {}, {}, {}
	local PlayerService = {
		PlayerRemoving = signal(),
		GetPlayerByUserId = function(_, id)
			for _, player in ipairs(online) do
				if player.UserId == id then return player end
			end
			return nil
		end,
		GetPlayers = function()
			return online
		end,
	}
	local storeWrites, marketCalls = 0, 0
	local storage = {}
	function storage:GetAsync(id)
		if self.unavailable then error("offline read") end
		return oldProfiles[id]
	end
	function storage:UpdateAsync(id, fn)
		if self.rejected then error("offline write") end
		if self.hold then self.hold = false coroutine.yield() end
		local record, users = fn(oldProfiles[id])
		if record == nil then return nil end
		assert(users and (id == "BetaCodes_v1" or users[1] == tonumber(string.match(id, "%d+$"))))
		storeWrites += 1
		oldProfiles[id] = record
		if self.lostReply then self.lostReply = false error("ack lost") end
		return record
	end
	local market = { PromptGamePassPurchaseFinished = signal() }
	function market:UserOwnsGamePassAsync()
		marketCalls += 1
		error("Legacy passes must stay disabled in this build")
	end
	local folder = {
		WaitForChild = function(_, key)
			return key
		end,
	}
	local serial = 0
	local services = {
		HttpService = { GenerateGUID = function()
			serial += 1
			return string.format("abcc1234-fae1-4194-b324-abcdefab%04x",serial)
		end },
		Players = PlayerService,
		MarketplaceService = market,
		DataStoreService = {
			GetDataStore = function()
				return storage
			end,
		},
		ReplicatedStorage = {
			WaitForChild = function()
				return folder
			end,
		},
		RunService = {
			IsStudio = function()
				return studio
			end,
		},
	}
	local game = { GameId = universeId or 921, CreatorType = "User", CreatorId = 1, PrivateServerId = private }
	function game:GetService(id)
		return assert(services[id], id)
	end
	function game:BindToClose(fn)
		self.close = fn
	end
	local task = {
		spawn = function(fn, ...)
			fn(...)
		end,
		wait = function()
			coroutine.yield()
		end,
	}
	local Enum = {
		CreatorType = { User = "User" }, CurrencyType = { Robux = "Robux" },
		ProductPurchaseDecision = { PurchaseGranted = "granted", NotProcessedYet = "retry" },
	}
	local script = { Parent = folder }
	local function require(key)
		return assert(modules[key], key)
	end
	local workspace = {
		GetServerTimeNow = function()
			return clock
		end,
	}
	local Random = {
		new = function()
			return {
				NextInteger = function()
					return 8910
				end,
			}
		end,
	}
	local Instance = {}
	function Instance.new(class)
		if class == "DataStoreGetOptions" then return {} end
		assert(class == "RemoteEvent")
		local obj = { OnServerEvent = signal() }
		function obj:FireClient(player, view, seat, id)
			local data = assert(clients[player])
			if self.Name == "Match" then
				data.view = view
				data.updates += 1
			else
				assert(self.Name == "Reactions" and view == data.view.session)
				data.reacts += 1
				data.actor = seat
				data.emote = id
			end
		end
		table.insert(remotes, obj)
		return obj
	end

	modules.Dressing = (function()
		-- INSERT DRESSING
		return nil
	end)()
	local thread = coroutine.create(function()
		-- INSERT SERVER
	end)
	local function advance(seconds)
		clock += seconds
		local success, message = coroutine.resume(thread)
		assert(success, message)
	end
	advance(0)
	local match
	for _, signal in ipairs(remotes) do
		if signal.Name == "Match" then
			match = signal.OnServerEvent.fire
		end
	end
	assert(match)
	local function action(c, op, args, elapsed)
		local data = args or {}
		clock += elapsed or 0.11
		data.op = op
		data.session = data.session or (c.view and c.view.session)
		match(c.player, data)
		return c.view
	end
	local function join(userId)
		local p = { UserId = userId, DisplayName = "Seat " .. userId, Parent = PlayerService }
		local c = { player = p, updates = 0, reacts = 0 }
		clients[p] = c
		table.insert(online, p)
		action(c, "hello")
		return c
	end
	local function leave(c)
		table.remove(online, table.find(online, c.player))
		PlayerService.PlayerRemoving.fire(c.player)
		c.player.Parent = nil
	end
	local function verify(count)
		game.close()
		assert(marketCalls == 0 and storeWrites == count)
	end
	return join, leave, action, advance, verify, market, oldProfiles, storage
end

local config = modules["./CommerceConfig"]
assert(config.salesEnabled == false)
for _, id in pairs(config.passes) do
	assert(id == 0)
end
-- The server receives these only through MarketplaceService. No client signal
-- may create a paid order. Duplicate delivery includes simultaneous servers.
do
	local universe = config.coinUniverseId
	local join, leave, action, advance, verify, market, saved, storage = boot(false,"",universe)
	local a,b = join(77), join(78)
	action(a,"roomCreate")
	action(b,"roomJoin",{id=a.view.roomId})
	local otherUpdates=b.updates
	local offers = a.view.profile.coinOffers
	assert(#offers==7 and not a.view.profile.sessionOnly)
	local function receipt(key, index)
		local offer = offers[index or 1]
		return { PurchaseId = key, ProductId = offer.id, CurrencySpent = offer.coins, CurrencyType = "Robux", PlayerId = 77 }
	end
	local process = market.ProcessReceipt
	assert(process and not market.PromptProductPurchaseFinished)
	action(a,"robux",receipt("forged"))
	action(a,"studioTopUp",{productId=offers[7].id,serial=0,coins=50000})
	assert(a.view.profile.coins==0 and saved.Coins_77==nil)
	for k, value in pairs({PlayerId=888,ProductId=0,PurchaseId="",CurrencySpent=0,CurrencyType="Tickets"}) do
		local bad = receipt("invalid")
		bad[k]=value
		assert(process(bad)=="retry" and saved.Coins_77==nil)
	end
	assert(process(nil)=="retry" and process({})=="retry")
	local total=0
	for i,amount in ipairs({50,100,200,300,400,500,1000}) do
		local r=receipt("paid/"..i,i)
		assert(config.coinProducts[r.ProductId]==amount and offers[i].coins==amount)
		assert(process(r)=="granted")
		total += amount
		assert(saved.Coins_77.coins==total and a.view.profile.coins==total)
		assert(a.view.profile.lastTopUp.coins==amount and a.view.profile.lastTopUp.serial==i)
		assert(process(r)=="granted" and a.view.profile.coins==total and a.view.profile.lastTopUp.serial==i)
	end
	assert(process(receipt("paid/1",2))=="retry")
	assert(total==2550 and not a.view.profile.purchases and not saved.Coins_78 and b.updates==otherUpdates)
	local adjusted=receipt("different-price",3)
	adjusted.CurrencySpent=175
	assert(process(adjusted)=="granted" and a.view.profile.coins==2725)
	local secondJoin,_,_,_,_,secondMarket=boot(false,"",universe,saved)
	local copy=secondJoin(77)
	assert(copy.view.profile.coins==2725)
	storage.hold=true
	local delayed=coroutine.create(process)
	assert(coroutine.resume(delayed,receipt("race",4)) and coroutine.status(delayed)=="suspended")
	assert(secondMarket.ProcessReceipt(receipt("race",4))=="granted" and copy.view.profile.coins==3025)
	local ok, ack = coroutine.resume(delayed)
	assert(ok and ack=="granted" and a.view.profile.coins==3025 and saved.Coins_77.coins==3025)
	storage.lostReply=true
	local lost=coroutine.create(process)
	assert(coroutine.resume(lost,receipt("uncertain",2)) and coroutine.status(lost)=="suspended")
	assert(saved.Coins_77.coins==3125 and a.view.profile.coins==3025)
	ok,ack=coroutine.resume(lost)
	assert(ok and ack=="granted" and a.view.profile.coins==3125 and saved.Coins_77.coins==3125)
	storage.rejected=true
	local retry=coroutine.create(process)
	assert(coroutine.resume(retry,receipt("offline",2)))
	assert(coroutine.resume(retry))
	ok,ack=coroutine.resume(retry)
	assert(ok and ack=="retry" and a.view.profile.coins==3125 and not saved.Coins_77.purchases.offline)
	storage.rejected=false
	leave(a)
	assert(process(receipt("offline",2))=="retry")
	a=join(77)
	assert(process(receipt("offline",2))=="granted" and a.view.profile.coins==3225)
	assert(process(receipt("paid/1"))=="granted" and a.view.profile.coins==3225)
	assert(action(a,"coinBuy",{key="harbor"},1).profile.coins==2225)
	assert(process(receipt("paid/1"))=="granted" and a.view.profile.coins==2225)
	assert(a.view.profile.season.ready==0 and a.view.profile.couponSerial==0)
	local studioJoin,studioLeave,studioAction,_,_,studioMarket,studioSaved=boot(true,"",universe)
	local trial=studioJoin(77)
	assert(trial.view.profile.sessionOnly and #trial.view.profile.coinOffers==7)
	assert(studioMarket.ProcessReceipt(receipt("trial"))=="retry" and trial.view.profile.coins==0)
	local trialCoins=0
	for i,offer in ipairs(offers) do
		local request={productId=offer.id,serial=i-1,coins=999999}
		local profile=studioAction(trial,"studioTopUp",request,1).profile
		trialCoins+=offer.coins
		assert(profile.coins==trialCoins and profile.lastTopUp.trial and profile.lastTopUp.serial==i)
		assert(studioAction(trial,"studioTopUp",request,1).bonus.status=="stale")
		assert(trial.view.profile.coins==trialCoins)
	end
	assert(studioAction(trial,"studioTopUp",{productId=0,serial=7},1).bonus.status=="invalid")
	studioLeave(trial)
	assert(not studioSaved.Coins_77 and studioJoin(77).view.profile.coins==0)
	local altJoin,_,_,_,_,altMarket=boot(false,"",921)
	assert(not altJoin(77).view.profile.coinOffers and altMarket.ProcessReceipt(receipt("foreign"))=="retry")
	local adminJoin,_,_,_,_,privateMarket,privateSaved=boot(false,"private",universe)
	local admin=adminJoin(1)
	local delayedReceipt=receipt("private")
	delayedReceipt.PlayerId=1
	assert(privateMarket.ProcessReceipt(delayedReceipt)=="granted")
	assert(privateSaved.Coins_1.coins==50 and admin.view.profile.coins==0 and admin.view.profile.sessionOnly)
	print("PASS seven repeatable products, atomic deposits, cross-server retry, failure, reconnect, trial isolation")
end

local characterPacks = requireFile("./src/shared/CharacterPacks")
local tileCount, reactionCount = 22, 16
for _, pack in ipairs(characterPacks) do
	assert(not Wardrobe.canSell(pack.key))
	tileCount += #pack.tiles + #(pack.profiles or {}) + (if pack.board then 1 else 0)
	reactionCount += #pack.reactions
end
assert(#Wardrobe.packs == 7 + #characterPacks and #Wardrobe.styles == tileCount and #Wardrobe.emotes == reactionCount)
local Lab = modules.Lab
assert(not Lab.allowed(false, "", true, 1, 1, { [1] = true }))
assert(not Lab.allowed(false, nil, true, 1, 1, { [1] = true }))
assert(not Lab.allowed(false, "lab", false, 1, 1, {}))
assert(Lab.allowed(false, "lab", false, 1, 2, { [2] = true }))
assert(not Lab.build(C, { "A001", "A001" }) and not Lab.build(C, { "A999" }))
assert(not Lab.build(C, { "A001", "A002", "A003", "A004", "A005", "A006", "A007", "A008" }))
do
	local join, leave, action, advance, verify, market = boot(false, "")
	local a, b = join(1), join(2)
	action(a,"roomCreate")
	assert(not a.view.hints and #b.view.rooms==1)
	action(b,"roomCreate",{hints=true})
	assert(b.view.hints and a.view.count==1 and not a.view.hints)
	action(b,"roomLeave")
	action(b,"roomJoin",{id=a.view.roomId})
	action(b,"setHints",{hints=true})
	assert(not a.view.hints)
	action(a,"setHints",{hints=true})
	assert(b.view.hints)
	assert(not a.view.profile.admin and next(a.view.profile.passes) == nil)
	action(a, "labStart", { ids = { "A083" } })
	assert(not a.view.lab and a.view.count == 2)
	market.PromptGamePassPurchaseFinished.fire(a.player, 1, true)
	for _, item in ipairs(Wardrobe.styles) do
		local result = action(a, "equip", { slot = "tile", id = item.id })
		assert((result.error == nil) == (item.pack == "house"))
	end
	assert(action(a, "equip", { slot = "felt", id = "sage" }).profile.wear.felt == "sage")
	assert(action(a, "equip", { slot = "gold", id = "sage" }).error)
	action(a, "emote", { id = 16 })
	for i = 17, #Wardrobe.emotes do action(a, "emote", { id = i }) end
	assert(b.reacts == 0)
	action(a, "emote", { id = 4 })
	action(a, "emote", { id = 1 })
	assert(b.reacts == 1 and a.reacts == 1 and b.emote == 4)
	advance(3.1)
	action(a, "emote", { id = 2 })
	assert(b.reacts == 2 and b.actor == 1)
	leave(a)
	a = join(1)
	assert(a.view.profile.wear.felt == "sage" and not a.view.profile.owned.space)
	assert(b.view.seat == 1)
	action(a,"roomJoin",{id=b.view.roomId})
	action(b, "start", { size = 2 })
	assert(b.view.phase == "draft1")
	for i = 1, 2 do
		action(a, "pick", { slot = 1 })
		action(b, "pick", { slot = 1 })
		advance(0.2)
	end
	assert(a.view.phase == "turn" and #a.view.hand == 12)
	local seat = a.view.seat
	local hand = table.concat(a.view.hand, ",")
	leave(a)
	a = join(1)
	assert(a.view.seat == seat and table.concat(a.view.hand, ",") == hand)
	assert(a.view.profile.wear.felt == "sage")
	local active=if a.view.active==a.view.seat then a else b
	local before=active.updates
	action(active,"suggest",{turnId=active.view.turnId,matchId=active.view.matchId})
	assert(active.updates==before+1 and (active.view.suggested or active.view.error))
	local viewer = join(3)
	action(viewer,"roomJoin",{id=b.view.roomId,watch=true})
	assert(viewer.view.seat == 0 and #viewer.view.hand == 0 and #viewer.view.visible == 0)
	action(viewer, "emote", { id = 1 })
	assert(b.reacts == 2)
	verify(1)
end
print("PASS public lobby, persistence, sales lock, reactions, reconnect and spectator view")
for _, studio in ipairs({ false, true }) do
	local join, leave, action, advance, verify = boot(studio, "private")
	local admin, other = join(1), join(2)
	action(admin,"roomCreate")
	action(other,"roomJoin",{id=admin.view.roomId})
	assert(admin.view.profile.admin and other.view.profile.admin == studio)
	local lobbySession = admin.view.session
	for _, style in ipairs(Wardrobe.styles) do
		for _, slot in ipairs(Wardrobe.slots) do
			local state = action(admin, "equip", { slot = slot, id = style.id })
			if (style.tileOnly and slot ~= "tile") or (style.profileOnly and slot ~= "aura") or (style.boardOnly and slot ~= "felt") then
				assert(state.error and state.profile.wear[slot] ~= style.id)
			else
				assert(not state.error and state.profile.wear[slot] == style.id)
			end
		end
	end
	for i = 1, #Wardrobe.emotes do
		action(admin, "emote", { id = i }, 3.1)
		assert(other.emote == i)
	end
	action(admin, "labStart", { ids = C.comboById.C057.requiredIds })
	assert(admin.view.lab and admin.view.seat == 1 and other.view.phase == "lobby" and other.view.count == 1)
	local previous = other.updates
	action(admin, "emote", { id = 9 }, 3.1)
	assert(other.reacts == reactionCount and admin.reacts == reactionCount + 1)
	action(admin, "draw", { session = lobbySession })
	assert(admin.view.active == 1)
	action(admin, "draw")
	assert(admin.view.active == 2)
	advance(1.6)
	assert(admin.view.active == 1 and previous == other.updates)
	action(admin, "labStart", { ids = { "A114" } })
	assert(admin.view.players[1].build[1] == "A114")
	local friend = join(3)
	action(friend,"roomJoin",{id=other.view.roomId})
	action(other, "start", { size = 2 })
	assert(other.view.phase == "draft1" and admin.view.lab)
	action(admin, "labExit")
	action(admin,"roomJoin",{id=other.view.roomId,watch=true})
	assert(admin.view.phase == "draft1" and admin.view.seat == 0 and #admin.view.offer == 0)
	assert(#friend.view.players == 2 and #friend.view.players[1].build == 0)
	leave(admin)
	verify(0)
end
print("PASS Studio and private lab, cosmetic slots and reactions, public match isolation, no admin saves", tileCount, reactionCount)

do
	local join, leave, action, advance = boot(false, "")
	local host, guest, viewer = join(51), join(52), join(53)
	action(host, "roomCreate")
	local id = host.view.roomId
	action(host, "addBot", {size=1})
	local botId = host.view.players[2].botId
	assert(botId and not host.view.players[2].disconnected and viewer.view.rooms[1].botCount == 1)
	action(host, "addBot", {size=1})
	assert(host.view.count == 2)
	action(guest, "roomJoin", {id=id})
	action(guest, "removeBot", {botId=botId})
	action(guest, "addBot", {size=3})
	assert(guest.view.count == 3 and guest.view.botCount == 1)
	action(host, "removeBot", {botId=botId})
	action(host, "addBot", {size=2})
	action(host, "removeBot", {botId=botId})
	assert(guest.view.players[3].botId ~= botId and guest.view.count == 3)
	action(host, "addBot", {size=3})
	action(host, "addBot", {size=4})
	assert(host.view.count == 4)
	action(host, "roomLeave")
	assert(guest.view.seat == 1 and guest.view.count == 3 and guest.view.botCount == 2)
	action(guest,"start",{size=3})
	action(viewer, "roomJoin", {id=id,watch=true})
	assert(viewer.view.seat==0 and not viewer.view.soloBots and guest.view.soloBots)
	for _ = 1, 2 do
		action(guest, "pick", {slot=1})
		advance(0.1) advance(1) advance(0.2)
	end
	assert(guest.view.phase=="turn" and viewer.view.phase=="turn" and #viewer.view.hand==0)
	for _=1,15 do
		local v=guest.view
		if v.pendingDrawPick then action(guest,"pickDraw",{pick=1})
		elseif v.active==1 then action(guest,"draw") end
		advance(1.5)
	end
	assert(guest.view.turnId >= 4 and not guest.view.players[2].disconnected)
	action(guest, "roomLeave")
	assert(guest.view.rooms and #guest.view.rooms==0 and viewer.view.rooms and #viewer.view.rooms==0)
	action(host,"roomCreate")
	action(host,"addBot",{size=1})
	action(guest,"roomJoin",{id=host.view.roomId})
	leave(host)
	assert(guest.view.seat==1 and guest.view.players[2].bot)
	leave(guest)
	assert(#viewer.view.rooms == 0)
	print("PASS host controls, stale removals, bot draft and turns, host transfer, solo exit and spectator cleanup")
end

local Wallet, Season = modules["./ClosetWallet"], Wardrobe.Season
local now = os.time()
do
	local codes = modules["./PromoCodes"].new(nil,function() return "00000000-1234-4234-809A-ABCDEF012345" end)
	local list, status = codes.manage("promoCreate",{user=0,limit=10},now)
	assert(status=="issued" and #list==1)
	local ticket = list[1]
	local expiry = now + 7*86400
	assert(ticket.untilTime==expiry and ticket.limit==10)
	assert(codes.lookup(ticket.code:lower():gsub("-"," "),6,expiry-1)==ticket)
	assert(not codes.lookup(ticket.id,6,expiry) and #codes.manage("promoList",{},expiry)==0)
	local bought, granted = Wallet.apply(nil,{kind="redeem",serial=0,uid=6,ticket=ticket,now=now},Wardrobe)
	assert(granted=="ok" and bought.coins==1000)
	local stale, expired = Wallet.apply(bought,{kind="redeem",serial=1,uid=6,ticket=ticket,now=expiry},Wardrobe)
	assert(expired=="expired" and stale.coins==1000 and not next(stale.coupons))
	assert(not codes.manage("promoCreate",{user=-1,limit=1},now))
	assert(not codes.manage("promoCreate",{user=6,limit=999},now))
	assert(Season.week(4*86400-9*3600-1)==-1 and Season.week(4*86400-9*3600)==0)
	assert(not Season.read({id=Season.id,xp=100,claimed=0,total={wins="broken"}},0))
	print("PASS coupon lifetime, expired history, invalid targets, KST boundary and corrupt record handling")
end

do
	-- Buy one of each slot. Singles never transfer to a different slot, and
	-- crossing 1,000 automatically grants every item in just that family.
	for _, family in ipairs(Wardrobe.packs) do
		local bySlot = {}
		for _, key in ipairs(family.products) do
			local item = Wardrobe.product(key)
			bySlot[item.slot] = bySlot[item.slot] or key
		end
		if bySlot.felt and bySlot.tile and bySlot.aura and bySlot.emote then
			local wallet = Wallet.read(nil,Season,now)
			wallet.coins = 1000
			local function buy(slot, expected)
				local key = bySlot[slot]
				local price, grant = Wardrobe.quote(wallet.unlocked,key)
				assert(price==expected and grant==(if slot=="emote" then family.key else key))
				local updated, status, charge = Wallet.apply(wallet,{kind="buy", key=key, quoted=price, now=now},Wardrobe)
				assert(status=="ok" and charge==expected and updated.coins==wallet.coins-price)
				assert(Wardrobe.owns(updated.unlocked,key) and not Wardrobe.owns(wallet.unlocked,key))
				wallet = updated
			end
			buy("felt",400)
			assert(not Wardrobe.owns(wallet.unlocked,bySlot.tile) and not Wardrobe.owns(wallet.unlocked,bySlot.aura))
			buy("tile",300)
			buy("aura",200)
			assert(Wardrobe.quote(wallet.unlocked,family.key)==100 and wallet.coins==100)
			buy("emote",100)
			assert(wallet.unlocked[family.key] and wallet.coins==0)
			for _, key in ipairs(family.products) do assert(not Wardrobe.quote(wallet.unlocked,key)) end
			for _, other in ipairs(Wardrobe.packs) do
				if other~=family and other.key~="house" then assert(Wardrobe.quote(wallet.unlocked,other.key)==1000) end
			end
		end
	end
	print("PASS credit across all four slots, capped cost and family isolation")
end
do
	local blank = Wallet.read(nil, Season, now)
	assert(blank.coins == 0 and not next(blank.unlocked))
	local old = Wallet.read({version=1,coins=400,unlocked={harbor=true},receipts={}},Season,now)
	assert(old.coins==400 and old.unlocked.harbor and old.pass.xp==0)
	assert(not Wallet.read({coins=400}, Season, now))
	local r = blank
	local function step(state, kind, i, stamp)
		return Wallet.apply(state, {kind=kind, now=stamp or now, receipt="job/"..i,
			result={commits=10,buys=5,rounds=2,wins=1,finishes=1,completed={C051=true,C055=true}}},Wardrobe)
	end
	local first = step(r,"match",1)
	assert(first.pass.total.duel==2 and first.pass.total.different==2 and first.pass.total.matches==1 and first.coins==0)
	assert(blank.pass.xp==0 and not next(blank.pass.total.found))
	local replay, code=step(first,"match",1)
	assert(code=="recorded" and replay.pass.xp==first.pass.xp)
	local weekly=step(replay,"match",2,now+604800)
	assert(weekly.pass.weekly.matches==1 and weekly.pass.total.matches==2 and weekly.pass.week==first.pass.week+1)
	for i=1,110 do
		r=step(r,"match",i)
		assert(r.coins<=500)
		if i<52 then assert(r.coins+Season.claimable(r.pass)<500) end
		if i==40 then assert(r.pass.total.different==2) end
		if i%5==0 then r=step(r,"claim",i) end
	end
	assert(r.coins==500 and r.pass.claimed==10 and #r.receipts==32 and step(r,"claim",112).coins==500)
	print("PASS 500 ceiling, XP, weekly reset, match thresholds, receipt idempotency")
end

do
	local join, leave, action, advance, verify, _, saved, storage = boot(false, "")
	saved["58"] = { tile="sage", aura="paper", felt="porcelain", reserved="keep" }
	saved.Coins_58 = {version=1,coins=1000,unlocked={},receipts={}}
	local a = join(58)
	local item = if Wardrobe.byPack.ink_gojo then "ink_gojo" else "harbor"
	local tile = if item=="ink_gojo" then Wardrobe.byPack[item].tiles[1].id else "navy"
	local reaction = if item=="ink_gojo" then Wardrobe.byPack[item].entries[1].index else 5
	local emoteKey = Wardrobe.itemKey("emote", reaction)
	local tileKey = Wardrobe.itemKey("tile",tile)
	assert(a.view.profile.coins==1000 and a.view.profile.wear.tile=="sage")
	for _, key in ipairs({"house", "ink_missing", "ivory", 400, false, {}}) do
		assert(action(a,"coinBuy",{key=key}).error and a.view.profile.coins==1000)
	end
	assert(action(a,"coinBuy",{key=emoteKey,cost=-1,amount=9e6,coins=10000}).profile.coins==800)
	assert(not a.view.profile.owned[item] and Wardrobe.canWear(a.view.profile.owned,"emote",reaction))
	assert(not Wardrobe.canWear(a.view.profile.owned,"emote",reaction+1))
	assert(not action(a,"coinBuy",{key=emoteKey}).error and a.view.profile.coins==800)
	assert(action(a,"equip",{slot="tile",id=tile}).error)
	assert(action(a,"coinBuy",{key=tileKey},1).profile.coins==500)
	assert(not action(a,"equip",{slot="tile",id=tile}).error)
	assert(Wardrobe.quote(a.view.profile.owned,item)==500)
	leave(a)
	a=join(58)
	assert(a.view.profile.coins==500 and a.view.profile.wear.tile==tile and not a.view.profile.owned[item])
	assert(not action(a,"coinBuy",{key=item},1).error and a.view.profile.coins==0 and a.view.profile.owned[item])
	assert(not action(a,"coinBuy",{key=tileKey}).error and a.view.profile.coins==0)
	if Wardrobe.byId.profile_gojo then
		assert(not action(a,"equip",{slot="aura",id="profile_gojo"}).error)
		assert(action(a,"equip",{slot="felt",id="profile_gojo"}).error)
		assert(not action(a,"equip",{slot="felt",id="board_gojo"}).error)
		assert(action(a,"equip",{slot="aura",id="board_gojo"}).error)
		assert(action(a,"coinBuy",{key="ink_saitama"},1).error and not a.view.profile.owned.ink_saitama)
		local other = join(60)
		action(other,"roomCreate")
		action(a,"roomJoin",{id=other.view.roomId})
		assert(other.view.players[2].wear.aura=="profile_gojo" and other.view.players[2].wear.felt=="board_gojo")
		assert(other.view.profile.coins==0 and not other.view.players[2].coins)
		assert(not other.view.profile.owned[item] and other.view.players[2].wear.tile==tile)
		local itemId=Wardrobe.byPack[item].entries[#Wardrobe.byPack[item].entries].index
		action(a,"emote",{id=itemId})
		assert(other.emote==itemId)
	end
	leave(a)
	assert(saved["58"].reserved=="keep" and saved.Coins_58.coins==0)
	a=join(58)
	assert(a.view.profile.coins==0 and a.view.profile.owned[item] and a.view.profile.wear.tile==tile)
	storage.unavailable=true
	local b=join(62)
	assert(b.view.profile.walletError and not b.view.profile.coins)
	assert(action(b,"coinBuy",{key=item}).error and not saved.Coins_62)
	storage.unavailable=false
	saved.Coins_62 = { version=1, coins=1000, unlocked={}, receipts={} }
	action(b,"closetRetry")
	assert(b.view.profile.coins==1000)
	saved.Coins_62 = { version=1, coins=10, unlocked={}, receipts={} }
	assert(action(b,"coinBuy",{key=item}).error and b.view.profile.coins==10)
	assert(not b.view.profile.owned[item] and saved.Coins_62.coins==10)
	verify(if Wardrobe.byId.profile_gojo then 5 else 4)
end

for _,studio in ipairs({false,true}) do
	local join, leave, action, advance, verify, _, saved = boot(studio, "")
	local ops, a, b = join(1), join(85), join(86)
	assert(ops.view.profile.operator and a.view.profile.operator==studio)
	if not studio then
		assert(action(a,"promoCreate",{limit=3,user=0}).bonus.status=="denied")
		assert(action(a,"promoList",{},1).bonus.codes==nil)
	end
	local made=action(ops,"promoCreate",{limit=3,user=85,amount=50000},1).bonus
	assert(made.ok and #made.codes==1 and made.codes[1].limit==3)
	local code=made.codes[1].code
	assert(not a.view.bonus or not a.view.bonus.codes)
	assert(action(b,"promoRedeem",{code=code,serial=0},2).bonus.status=="bad")
	for i=0,2 do
		local view=action(a,"promoRedeem",{code=code:lower(),serial=i,amount=4000},2)
		assert(view.bonus.ok and view.bonus.left==2-i and view.profile.coins==1000*(i+1))
		assert(action(a,"promoRedeem",{code=code,serial=i},2).bonus.status=="stale")
	end
	assert(action(a,"promoRedeem",{code=code,serial=3},2).bonus.status=="spent")
	assert(action(a,"coinBuy",{key="harbor"},1).profile.coins==2000)
	if studio then
		assert(a.view.profile.trialOwned.harbor and not next(saved))
	else
		leave(a)
		a=join(85)
		assert(a.view.profile.coins==2000 and a.view.profile.owned.harbor)
		assert(action(a,"promoRedeem",{code=code,serial=3},2).bonus.status=="spent")
	end
	local everyone=action(ops,"promoCreate",{limit=1,user=0},1).bonus.codes[1].code
	assert(action(ops,"promoRevoke",{code=everyone},1).bonus.ok)
	assert(action(b,"promoRedeem",{code=everyone,serial=0},2).bonus.status=="bad")
	verify(if studio then 0 else 7)
end
print("PASS operator authorization, targeting, repeatable beta codes, retries and revocation")

-- Let both players take an actual turn. Then expire clocks until the
-- authoritative engine awards the match. A spectator never gets credit.
for _, quick in ipairs({false,true}) do
	local join, leave, action, advance, verify, _, saved = boot(false, "")
	local a,b = join(71),join(72)
	action(a,"roomCreate")
	if quick then action(a,"setMode",{testMode=true}) end
	action(a,"addBot",{size=1})
	action(a,"start",{size=2})
	assert(action(a,"coinBuy",{pack="harbor"}).error and a.view.profile.coins==0)
	action(b,"roomJoin",{id=a.view.roomId,watch=true})
	local played=false
	for n=1,450 do
		local v=a.view
		if v.phase=="over" then break end
		if v.phase=="turn" and v.active==1 and not played then
			action(a,"draw")
			played=not a.view.error
		else
			advance(if v.phase=="turn" then 63 else 100)
		end
	end
	assert(played and a.view.winner and a.view.phase=="over")
	advance(0.1)
	assert(a.view.profile.coins==0 and (a.view.profile.season.total.matches or 0) == (if quick then 0 else 1))
	assert(b.view.profile.coins==0 and saved.Coins_72==nil)
	if not quick then
		assert(a.view.profile.lastReward==a.view.session)
		assert(#saved.Coins_71.receipts==1 and saved.Coins_71.coins==0 and a.view.profile.rewardXP>=12)
	end
	verify(if quick then 0 else 1)
end
print("PASS permanent coin sets, duplicate orders, legacy outfits, offline and stale wallets, trial mode, pass earnings")
