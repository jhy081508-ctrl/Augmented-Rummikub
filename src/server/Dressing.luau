-- Profile state is ephemeral in Studio and for admins. No saves while loading,
-- and no client-supplied ownership or price can unlock a cosmetic.
local Players = game:GetService("Players")
local Marketplace = game:GetService("MarketplaceService")
local Run = game:GetService("RunService")
local Store = game:GetService("DataStoreService")
local Wardrobe = require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Wardrobe"))
local Config = require("./CommerceConfig")
local Wallet = require("./ClosetWallet")
local Promo = require("./PromoCodes")
local Season = Wardrobe.Season
local Lab = require("./Lab")
local Dressing = {}
local profiles = {}
local saving = 0
local store
if not Run:IsStudio() and game.GameId > 0 then
	store = Store:GetDataStore("MidnightWardrobe_v1")
end

local fresh = Instance.new("DataStoreGetOptions")
fresh.UseCache = false
local codes = Promo.new(store, function()
	return game:GetService("HttpService"):GenerateGUID(false)
end, fresh)

local function operator(player)
	return Run:IsStudio() or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
		or Config.promoAdmins[player.UserId] == true
end

local function readWallet(value)
	return Wallet.read(value, Season, os.time())
end

function Dressing.isAdmin(player)
	return Lab.allowed(
		Run:IsStudio(),
		game.PrivateServerId,
		game.CreatorType == Enum.CreatorType.User,
		game.CreatorId,
		player.UserId,
		Config.admins
	)
end

local function configured()
	local ids = {}
	if Config.salesEnabled and game.GameId > 0 and not Run:IsStudio() then
		local seen = {}
		for pack, id in pairs(Config.passes) do
			if Wardrobe.canSell(pack) and type(id) == "number" and id > 0 and id % 1 == 0 and not seen[id] then
				seen[id] = true
				ids[pack] = id
			end
		end
	end
	return ids
end
local ids = configured()

-- Only the signed-in lobby client needs the product list. Unpublished copies
-- in Studio can preview it, but a Robux checkout needs the live wallet.
local linked = game.GameId == Config.coinUniverseId
local coinOffers = {}
if linked or Run:IsStudio() then
	for productId, amount in pairs(Config.coinProducts) do
		if amount > 0 then table.insert(coinOffers, { id = productId, coins = amount }) end
	end
	table.sort(coinOffers, function(a,b) return a.coins < b.coins end)
end

local function owns(player, id)
	local ok, yes = pcall(Marketplace.UserOwnsGamePassAsync, Marketplace, player.UserId, id)
	return ok and yes == true, ok
end

local function walletKey(player)
	return "Coins_" .. player.UserId
end

local function installWallet(p, wallet)
	p.wallet = wallet
	if wallet then
		for pack, yes in pairs(wallet.unlocked) do
			if yes == true and Wardrobe.product(pack) then p.owned[pack] = true end
		end
	end
end

local function loadProfile(player, p)
	p.busy = true
	task.spawn(function()
		local saved, wallet, canSave = nil, nil, true
		if store then
			local ok, data = pcall(store.GetAsync, store, tostring(player.UserId))
			if ok then saved = data else canSave = false end
			local loaded, value = pcall(store.GetAsync, store, walletKey(player), fresh)
			if loaded then wallet = readWallet(value) end
		else
			wallet = readWallet(nil)
		end
		for pack, id in pairs(ids) do
			local yes, ok = owns(player, id)
			if not ok then canSave = false end
			if yes then p.owned[pack] = true end
		end
		p.busy = false
		if profiles[player] ~= p then return end
		installWallet(p, wallet)
		p.save = canSave and wallet ~= nil
		p.wear = Wardrobe.clean(p.owned, saved)
		p.refresh()
	end)
end

function Dressing.join(player, refresh)
	if profiles[player] then return end
	local admin = Dressing.isAdmin(player)
	local owned = { house = true }
	local p = { owned = owned, admin = admin, wear = Wardrobe.clean(owned), refresh = refresh, dirty = false }
	profiles[player] = p
	if admin then
		for _, pack in ipairs(Wardrobe.packs) do owned[pack.key] = true end
		installWallet(p, readWallet(nil))
	else
		loadProfile(player, p)
	end
end

function Dressing.retry(player, now)
	local p = profiles[player]
	if not p or p.admin or p.busy or p.writing or p.save or now < (p.nextRetry or 0) then return end
	p.nextRetry = now + 4
	loadProfile(player, p)
end

function Dressing.view(player, inLobby)
	local p = profiles[player]
	if not p then return nil end
	local pass = p.wallet and p.wallet.pass
	if pass and pass.week < Season.week(os.time()) then pass = Season.read(pass, Season.week(os.time())) end
	return {
		wear = p.wear, owned = p.owned, admin = p.admin, busy = p.busy, passes = ids,
		sessionOnly = p.admin or not store or not p.save,
		coins = p.wallet and p.wallet.coins,
		coinOffers = if inLobby and #coinOffers > 0 then coinOffers else nil,
		lastTopUp = p.lastTopUp,
		trialOwned = if p.admin then p.wallet.unlocked else nil,
		season = if pass then Season.view(pass) else nil, operator = operator(player),
		couponSerial = p.wallet and p.wallet.serial, couponValue = Wallet.couponValue,
		walletError = not p.busy and not p.admin and not p.save,
		lastReward = p.lastReward, rewardXP = p.rewardXP,
	}
end

local function commit(player, p, order)
	order.now = os.time()
	if order.kind == "robux" then
		-- A live receipt must never be acknowledged against a lab/trial wallet.
		if not store or not linked or order.uid ~= player.UserId then return "invalid" end
	elseif p.admin or not store then
		local nextWallet, result, detail = Wallet.apply(p.wallet, order, Wardrobe)
		installWallet(p, nextWallet)
		return result, detail
	end
	p.writing = true
	saving += 1
	local result, nextWallet, detail
	for attempt = 1, 3 do
		local ok, saved = pcall(store.UpdateAsync, store, walletKey(player), function(latest, info)
			nextWallet, result, detail = Wallet.apply(latest, order, Wardrobe)
			-- Abort writes on already owned packs, duplicate receipts or a stale quote.
			if result ~= "ok" then return nil end
			return nextWallet, { player.UserId }, if info then info:GetMetadata() else {}
		end)
		if ok then
			if result == "ok" then nextWallet = saved and readWallet(saved) end
			if not nextWallet then
				result = "invalid"
			elseif not p.admin then
				installWallet(p, nextWallet)
			end
			break
		end
		result = "failed"
		if attempt < 3 then task.wait(attempt) end
	end
	saving -= 1
	p.writing = false
	return result, detail
end

-- Roblox may deliver before the client's hello, after a cancellation of
-- the UI flow, on rejoin, or concurrently on another server. ProcessReceipt
-- is the only way to grant paid coins. Nothing is inferred from prompt close.
local function deposit(receipt)
	if not linked or not store then return false end
	local order = Wallet.fromReceipt(receipt, Config.coinProducts, Enum.CurrencyType.Robux)
	if not order then return false end
	local player = Players:GetPlayerByUserId(order.uid)
	if not player then return false end
	local p = profiles[player]
	local deadline = os.clock() + 60
	while not p or p.busy or p.writing or p.promoBusy do
		if player.Parent ~= Players or os.clock() >= deadline then return false end
		task.wait(0.1)
		p = profiles[player]
	end
	local known = p.wallet and p.wallet.purchases[order.purchaseId]
	local status = commit(player, p, order)
	if status ~= "ok" and status ~= "recorded" then return false end
	if profiles[player] == p and not p.admin and not known then
		local serial = if p.lastTopUp then p.lastTopUp.serial + 1 else 1
		p.lastTopUp = { serial = serial, id = order.product, coins = order.amount }
		-- The grant is already durable. Failure to paint a notification must
		-- not undo or repeat payment. Send the new balance only to the buyer.
		local sent = pcall(p.refresh, true)
		if not sent then warn("Unable to refresh coin balance after purchase") end
	end
	return true
end

Marketplace.ProcessReceipt = function(receipt)
	local ok, granted = pcall(deposit, receipt)
	if ok and granted then return Enum.ProductPurchaseDecision.PurchaseGranted end
	if not ok then warn("Could not settle a coin purchase. Awaiting Roblox retry.") end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function ready(p)
	return p and not p.busy and not p.writing and not p.promoBusy and p.wallet and (p.admin or p.save)
end

function Dressing.buy(player, key, now)
	local p = profiles[player]
	if not Wardrobe.product(key) or not ready(p) then return "코인과 상품을 다시 확인해 주세요." end
	if (not p.admin and Wardrobe.owns(p.owned, key)) or Wardrobe.owns(p.wallet.unlocked, key) then return nil end
	local cost = Wardrobe.quote(p.wallet.unlocked, key)
	if not cost or p.wallet.coins < cost then return "꾸미기 코인이 부족해요." end
	if now < (p.nextBuy or 0) then return "잠시 후 다시 시도해 주세요." end
	p.nextBuy = now + 0.6
	local result = commit(player, p, { kind = "buy", key = key, quoted = cost })
	if result == "short" then return "꾸미기 코인이 부족해요." end
	if result ~= "ok" and result ~= "owned" then return "구매 확인에 실패했어요. 다시 시도해 주세요." end
	return nil
end

local replies = {
	busy = "잠시 뒤 다시 시도해 주세요.", denied = "운영자 전용 기능이에요.",
	empty = "아직 받을 보상이 없어요.", spent = "이 쿠폰을 모두 사용했어요.",
	stale = "잔액이 갱신됐어요. 같은 요청은 한 번만 처리해요.",
	expired = "만료된 쿠폰이에요.", bad = "코드, 유효 기간과 지급 대상을 확인해 주세요.",
	invalid = "지급 대상과 횟수를 확인해 주세요.", failed = "저장소에 연결하지 못했어요. 다시 시도해 주세요.",
	issued = "새 코드가 발급됐어요.", revoked = "코드를 중지했어요.", missing = "이미 종료된 코드예요.",
	full = "진행 중인 코드가 40개예요. 기존 코드를 중지해 주세요.",
}
local function reply(status, message, list)
	return {
		ok = status == "ok" or status == "issued" or status == "revoked" or status == "list",
		status = status, message = message or replies[status], codes = list,
	}
end

-- These replies are attached to exactly one unicast, never to a room broadcast.
function Dressing.bonus(player, action, now)
	local p, op = profiles[player], action.op
	if not ready(p) or now < (p.nextBonus or 0) then return reply("busy") end
	p.nextBonus = now + 0.55
	-- Studio has no store. Exercise the same seven product mappings without
	-- a Marketplace prompt, a persisted grant, or any client-supplied amount.
	if op == "studioTopUp" then
		if not Run:IsStudio() or store or not p.admin then return reply("denied") end
		local id = action.productId
		local coins = if type(id) == "number" then Config.coinProducts[id] else nil
		if not coins then return reply("invalid") end
		local serial = if p.lastTopUp then p.lastTopUp.serial else 0
		if action.serial ~= serial then return reply("stale") end
		p.wallet.coins += coins
		p.lastTopUp = { serial = serial + 1, id = id, coins = coins, trial = true }
		return reply("ok")
	end
	if op == "passClaim" then
		if Season.claimable(p.wallet.pass) == 0 then return reply("empty") end
		local status, coins = commit(player, p, { kind = "claim" })
		return reply(status, if status == "ok" then "패스 보상  +" .. coins .. " 코인" else nil)
	end
	if op == "promoRedeem" then
		if action.serial ~= p.wallet.serial then return reply("stale") end
		if now < (p.nextCode or 0) then return reply("busy") end
		p.nextCode = now + 1.5
		p.promoBusy = true
		local ticket, reason = codes.lookup(action.code, player.UserId, os.time())
		p.promoBusy = false
		if not ticket then return reply(reason) end
		if profiles[player] ~= p or not ready(p) then return reply("busy") end
		local status, left = commit(player, p, {
			kind = "redeem", ticket = ticket, serial = action.serial, uid = player.UserId,
		})
		local result = reply(status)
		if status == "ok" then
			result.message = "베타 쿠폰  +" .. Wallet.couponValue .. " 코인  ·  남은 횟수 " .. left .. "회"
			result.left = left
		end
		return result
	end
	if not operator(player) then return reply("denied") end
	p.promoBusy = true
	saving += 1
	local list, status = codes.manage(op, action, os.time())
	saving -= 1
	p.promoBusy = false
	return reply(status, nil, list)
end

-- Settlement is queued after a server-confirmed result. There is no remote
-- accepting awards, amounts, winners or client-generated receipt keys.
function Dressing.reward(player, receipt, session, facts)
	local p = profiles[player]
	if not p then return end
	saving += 1
	task.spawn(function()
		while p.busy or p.writing or p.promoBusy do task.wait(0.1) end
		local result, xp = commit(player, p, { kind = "match", receipt = receipt, result = facts })
		saving -= 1
		if result == "ok" or result == "recorded" then
			p.lastReward, p.rewardXP = session, xp or 0
			if profiles[player] == p then p.refresh() end
		else
			warn("Wardrobe reward failed", result)
		end
	end)
end

function Dressing.style(player)
	local p = profiles[player]
	return p and p.wear
end

function Dressing.equip(player, slot, id)
	local p = profiles[player]
	if not p or p.busy or slot == "emote" or not Wardrobe.canWear(p.owned, slot, id) then
		return false
	end
	p.wear[slot] = id
	p.dirty = true
	return true
end

function Dressing.react(player, id, now)
	local p = profiles[player]
	if not p or now < (p.nextEmote or 0) or not Wardrobe.canWear(p.owned, "emote", id) then
		return false
	end
	p.nextEmote = now + 3
	return true
end

function Dressing.leave(player)
	local p = profiles[player]
	profiles[player] = nil
	if store and p and p.dirty and p.save and not p.admin then
		saving += 1
		local data = table.clone(p.wear)
		for attempt = 1, 3 do
			local ok = pcall(store.UpdateAsync, store, tostring(player.UserId), function(latest, info)
				local nextLook = if type(latest) == "table" then table.clone(latest) else {}
				for slot, id in pairs(data) do nextLook[slot] = id end
				return nextLook, { player.UserId }, if info then info:GetMetadata() else {}
			end)
			if ok then
				saving -= 1
				return
			end
			if attempt < 3 then
				task.wait(attempt)
			end
		end
		saving -= 1
		warn("Wardrobe save failed")
	end
end

Marketplace.PromptGamePassPurchaseFinished:Connect(function(player, id, purchased)
	local p = profiles[player]
	if not p or p.admin or not purchased then
		return
	end
	for pack, passId in pairs(ids) do
		if id == passId and owns(player, passId) and profiles[player] == p and player.Parent == Players then
			p.owned[pack] = true
			p.refresh()
			return
		end
	end
end)
game:BindToClose(function()
	local pending = 0
	for player in pairs(table.clone(profiles)) do
		pending += 1
		task.spawn(function()
			Dressing.leave(player)
			pending -= 1
		end)
	end
	while pending > 0 or saving > 0 do
		task.wait()
	end
end)
return Dressing
