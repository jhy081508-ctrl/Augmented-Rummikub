-- RUMMY CHAOS ShopService: opening 2-step draft, round draft, shop, discounts, replacement at the cap.
-- Zero Roblox globals.

local MatchState = require("./MatchState")

local ShopService = {}

local function rollTier(m, weights)
	local total = weights[1] + weights[2] + weights[3] + weights[4]
	local roll = MatchState.rand(m, total)
	local acc = 0
	for tier = 1, 4 do
		acc += weights[tier]
		if roll <= acc then
			return tier
		end
	end
	return 2
end

local function pickUnownedFromList(m, p, list, excludeSet)
	local pool = {}
	for _, id in ipairs(list) do
		if not (#m.players==2 and id=="A091") and not ((id=="A159" or id=="A167") and (m.phase~="draft1" or #p.build>0)) and not p.owned[id] and not (excludeSet and excludeSet[id]) then
			table.insert(pool, id)
		end
	end
	if #pool == 0 then
		return nil
	end
	return pool[MatchState.rand(m, #pool)]
end

local function pickUnownedTier(m, p, tier, excludeSet, fallbackAny)
	local C = m.C
	local id = pickUnownedFromList(m, p, C.byTier[tier], excludeSet)
	if id then
		return id
	end
	if not fallbackAny then
		return nil
	end
	for _, t in ipairs({ 2, 1, 3, 4 }) do
		if t ~= tier then
			id = pickUnownedFromList(m, p, C.byTier[t], excludeSet)
			if id then return id end
		end
	end
	return nil
end

function ShopService.grantAugment(m, p, augId, replaceId)
	local C = m.C
	local def = C.byId[augId]
	if augId=="A091" and #m.players==2 then return false,"2인전 제외 증강입니다." end
	if not def then
		return false, "알 수 없는 증강체예요."
	end
	if p.growth or ((augId=="A159" or augId=="A167") and (m.phase~="draft1" or #p.build>0)) then return false,"단독 성장 전용입니다." end
	if p.owned[augId] then
		return false, "이미 보유한 증강체예요."
	end
	if #p.build >= C.limit then
		if not replaceId or not p.owned[replaceId] then
			return false, "보유 상한(" .. C.limit .. "개)이에요. 교체할 증강체를 선택하세요."
		end
		-- Replace without refund; NEVER clear matchCounts or roundUses!
		p.owned[replaceId] = nil
		for i, id in ipairs(p.build) do
			if id == replaceId then
				table.remove(p.build, i)
				break
			end
		end
	end
	table.insert(p.build, augId)
	p.owned[augId] = true
	if augId=="A159" or augId=="A167" then
		p.growth, p.gold, p.gates, p.training = augId, 0, {}, 0
	end
	-- A free pick or mystery pack can also grant a card on the shelf.
	if m.phase == "shop" or m.phase=="turn" then
		for slot, offer in ipairs(p.offer) do
			if offer and offer.id == augId then p.offer[slot] = false end
		end
	end

	-- Match-once instant rewards (never reset by replace/reacquire).
	local instantKey = "instant_" .. augId
	if not p.matchCounts[instantKey] then
		p.matchCounts[instantKey] = 1
		if augId == "A021" then
			local paid = MatchState.addGold(m, p, 4)
			MatchState.addEvent(m, "gold", { seat = p.seat, source = "A021", amount = paid, text = "용돈 +" .. paid .. "G" })
		elseif augId == "A023" then
			local paid = MatchState.addGold(m, p, 4)
			MatchState.addEvent(m, "gold", { seat = p.seat, source = "A023", amount = paid, text = "부자의 시작 +" .. paid .. "G" })
		elseif augId == "A030" then
			local paid = MatchState.addGold(m, p, 8)
			MatchState.addEvent(m, "gold", { seat = p.seat, source = "A030", amount = paid, text = "황금 왕좌 +" .. paid .. "G" })
		elseif augId == "A036" then
			MatchState.addGold(m, p, 3)
			p.futureInvestRounds = 0
			MatchState.addEvent(m, "gold", { seat = p.seat, source = "A036", amount = 3, text = "미래 투자 +3G" })
		elseif augId == "A039" then
			p.lateBloomerRounds = 0
		end
	end

	MatchState.recomputeCombos(m, p)
	if (augId=="A180" or augId=="A181") and not p.matchCounts["bonus"..augId] then
		p.matchCounts["bonus"..augId]=1
		local tier=def.tier+1
		local bonus=pickUnownedTier(m,p,tier,{A180=true,A181=true,A159=true,A167=true},false)
		if bonus then
			MatchState.addEvent(m,"effect",{seat=p.seat,source=augId,text=def.name.." · "..C.byId[bonus].name.." 획득"})
			if #p.build<C.limit then ShopService.grantAugment(m,p,bonus)
			else table.insert(p.pendingFreeOffers,{id=bonus,tier=tier,source=augId}) end
		end
	end
	if augId=="A183" or augId=="A184" then
		p.missions[augId]=p.missions[augId] or {step=0,after=m.turnId,status="대기"}
	end
	return true
end

-- Search permanent builds only. Among equally close recipes, the one
-- whose component was acquired most recently gets a second ticket.
local function collabCandidate(m, p, used, minTier, maxTier)
	local best, fewest, newest = {}, math.huge, 0
	for _, combo in ipairs(m.C.anime) do
		local missing = {}
		for _, id in ipairs(combo.requiredIds) do
			if not p.owned[id] then
				table.insert(missing, id)
			end
		end
		if #missing > 0 and #missing < #combo.requiredIds and #missing <= fewest then
			local recent = 0
			for _, part in ipairs(combo.requiredIds) do
				recent = math.max(recent, table.find(p.build, part) or 0)
			end
			for _, id in ipairs(missing) do
				local def = m.C.byId[id]
				if not used[id] and def.tier >= (minTier or 1) and def.tier <= (maxTier or 4) then
					if #missing < fewest then best, fewest, newest = {}, #missing, 0 end
					newest = math.max(newest, recent)
					table.insert(best, { id = id, recent = recent })
				end
			end
		end
	end
	if #best == 0 then return nil end
	local pool = {}
	for _, pick in ipairs(best) do
		table.insert(pool, pick.id)
		if pick.recent == newest then table.insert(pool, pick.id) end
	end
	return pool[MatchState.rand(m, #pool)]
end

-- A dedicated slot shows a character's signature augment, rather than
-- counting ordinary two-card links as character offers.
local function characterStarters(C, tier)
	local ids = {}
	for _, recipe in ipairs(C.anime) do
		local id = recipe.requiredIds[1]
		if recipe.character and C.byId[id].tier == tier then
			table.insert(ids, id)
		end
	end
	return ids
end

local function rollDraft(m, p, tier)
	if p.growth then p.ready,p.offer=true,{} return end
	p.ready = false
	p.offer = {}
	local used = {}
	local bonus = m.phase == "round_draft" and MatchState.rand(m, 100) <= m.C.transcendentDraftSlot
	local chance = if m.phase == "draft2" then m.C.collabHintSecond else m.C.collabHintDraft
	local first = if bonus then 4 else tier
	local focus
	if MatchState.rand(m, 100) <= chance then
		-- Only the first follow-up ignores rarity. Subsequent transcendent
		-- ingredients still require an elevated slot or a shop purchase.
		local ceiling = if m.phase == "draft2" or first == 4 then 4 else 3
		focus = collabCandidate(m, p, used, 1, ceiling)
	end
	local id = focus or (if bonus then pickUnownedTier(m, p, first, used, false) else nil)
	if id then
		used[id] = true
		table.insert(p.offer, { id = id, cost = 0, free = true, tier = m.C.byId[id].tier, collabHint = focus ~= nil })
	end
	while #p.offer < 3 do
		local id = pickUnownedTier(m, p, tier, used, true)
		if not id then
			break
		end
		used[id] = true
		table.insert(p.offer, { id = id, cost = 0, free = true, tier = m.C.byId[id].tier })
	end
end

local function starterCandidates(C, tier)
	local list = table.clone(C.starterByTier[tier] or {})
	if #list < 3 then
		-- §2 fallback: same tier non-economy augments first.
		local seen = {}
		for _, id in ipairs(list) do seen[id] = true end
		for _, id in ipairs(C.byTier[tier] or {}) do
			if not seen[id] and C.byId[id].category ~= "economy" then
				seen[id] = true
				table.insert(list, id)
			end
		end
		if #list < 3 then
			for _, id in ipairs(C.byTier[tier] or {}) do
				if not seen[id] then
					seen[id] = true
					table.insert(list, id)
				end
			end
		end
	end
	return list
end

function ShopService.startDraft1(m, now)
	local C = m.C
	local commonTier = rollTier(m, C.odds.draft1)
	-- Keep incidental character ingredients out of the ordinary opening slots.
	local ordinary = {}
	for _, id in ipairs(starterCandidates(C, commonTier)) do
		local character = false
		for _, recipe in ipairs(C.collabsFor(id)) do
			if recipe.character then character = true break end
		end
		if not character then table.insert(ordinary, id) end
	end
	-- All seats get the same rarity for the featured slot.
	local materials = characterStarters(C, rollTier(m, C.odds.character))
	m.phase = "draft1"
	m.deadline = now + C.draftSeconds
	m.draftTier = commonTier
	m.revision += 1
	for _, p in ipairs(m.players) do
		if p.growth then p.ready,p.offer=true,{} continue end
		p.ready = false
		p.offer = {}
		local used = {}
		local featured = if MatchState.rand(m, 100) <= C.characterOpening
			then pickUnownedFromList(m, p, materials, used) else nil
		for slot = 1, 3 do
			local id = (if slot == 3 and featured then featured else pickUnownedFromList(m, p, ordinary, used))
				or pickUnownedTier(m, p, commonTier, used, true)
			if id then
				used[id] = true
				table.insert(p.offer, { id = id, cost = 0, free = true, tier = C.byId[id].tier, collabHint = id == featured })
			end
		end
	end
	MatchState.logHistory(m, "첫 번째 무료 증강 선택 (" .. C.draftSeconds .. "초)")
end

function ShopService.startDraft2(m, now)
	local C = m.C
	local commonTier = rollTier(m, C.odds.draft2)
	m.phase = "draft2"
	m.deadline = now + C.draftSeconds
	m.draftTier = commonTier
	m.revision += 1
	for _, p in ipairs(m.players) do
		rollDraft(m, p, commonTier)
	end
	MatchState.logHistory(m, "두 번째 무료 증강 선택")
end

function ShopService.startRoundDraft(m, now)
	local C = m.C
	m.phase = "round_draft"
	m.deadline = now + C.draftSeconds
	m.revision += 1
	for _, p in ipairs(m.players) do
		rollDraft(m, p, rollTier(m, C.odds.roundDraft))
	end
	MatchState.logHistory(m, "판 종료 무료 증강 선택 (" .. C.draftSeconds .. "초)")
end

function ShopService.quotePrice(m, p, augDef)
	local C = m.C
	local base = C.prices[augDef.tier]
	-- Explicit free-purchase voucher only yields 0G (A037 행운의 거지).
	if augDef.tier == 1 and MatchState.hasAugment(p, "A037")
		and p.shopEntryGold <= 5 and not p.usedBeggarFree
	then
		return 0, "beggar"
	end
	local discount = 0
	local flags = {}
	if p.shopBoughtCount == 0 then
		if MatchState.hasAugment(p, "A022") then
			discount = math.max(discount,2)
			flags.first = true
		end
		if MatchState.hasAugment(p, "A030") then
			discount = math.max(discount,4)
			flags.first = true
		end
	end
	if MatchState.hasCollab(p, "C039") then
		discount = math.max(discount,4)
	end
	if augDef.tier == 3 and MatchState.hasAugment(p, "A027") and not p.usedBlackMarketDiscount then
		discount = math.max(discount,2)
		flags.blackMarket = true
	end
	if p.shopBoughtCount==0 then discount=math.max(discount,({0,1,2,3,5})[p.levels[3]] or 0) end
	local final = if discount > 0 then math.max(1, base - discount) else base
	return final, if flags.blackMarket then "bm" elseif flags.first then "first" else nil
end

function ShopService.rerollCost(m, p)
	return if MatchState.hasAugment(p, "A105") then 1 else m.C.rerollCost
end

-- The order list is derived from permanent pieces each time. A temporary
-- borrowed card cannot unlock orders, and a stocked card uses no order.
function ShopService.orders(m, p)
	if m.phase ~= "shop" or p.ready then return {} end
	local stocked, choices = {}, {}
	for slot, offer in ipairs(p.offer) do
		if offer then stocked[offer.id] = slot end
	end
	for _, recipe in ipairs(m.C.anime) do
		local missing = {}
		for _, id in ipairs(recipe.requiredIds) do
			if not p.owned[id] then table.insert(missing, id) end
		end
		if #missing == 0 or #missing == #recipe.requiredIds then continue end
		for _, id in ipairs(missing) do
			if p.ordersLeft <= 0 and not stocked[id] then continue end
			local def = m.C.byId[id]
			local cost = ShopService.quotePrice(m, p, def)
			table.insert(choices, {
				id = id, recipe = recipe.id, missing = #missing, cost = cost, slot = stocked[id],
			})
		end
	end
	table.sort(choices, function(a, b)
		if a.missing ~= b.missing then return a.missing < b.missing end
		if a.recipe ~= b.recipe then return a.recipe < b.recipe end
		if a.cost ~= b.cost then return a.cost < b.cost end
		return a.id < b.id
	end)
	return choices
end

-- Whether the shop has anything to do for this player.
function ShopService.canShop(m, p)
	if #p.pendingFreeOffers > 0 or p.gold >= ShopService.rerollCost(m, p) then
		return true
	end
	for _, slot in ipairs(p.offer) do
		if slot and ShopService.quotePrice(m, p, m.C.byId[slot.id]) <= p.gold then
			return true
		end
	end
	if p.ordersLeft > 0 then
		for _, order in ipairs(ShopService.orders(m, p)) do
			if order.cost <= p.gold then return true end
		end
	end
	return false
end

local function rollShopSlots(m, p, preserveLocked)
	local C = m.C
	local slotCount = C.shopSlots or 4
	local odds = if MatchState.hasAugment(p, "A027") then C.odds.blackMarket else C.odds.shop
	local used = {}
	local slots = {}
	local minTier = if MatchState.hasCollab(p,"C039") then 3 else 1

	if preserveLocked then
		for slot = 1, slotCount do
			local prev = p.offer[slot]
			if prev and prev ~= false and prev.locked and not p.owned[prev.id] then
				used[prev.id] = true
				slots[slot] = { id = prev.id, tier = prev.tier, locked = true, collabHint = prev.collabHint == true }
			end
		end
	elseif p.lockedOffers and #p.lockedOffers > 0 then
		local idx = 1
		for _, id in ipairs(p.lockedOffers) do
			if idx > slotCount then break end
			local def = C.byId[id]
			if def and not p.owned[id] and not used[id] then
				used[id] = true
				slots[idx] = { id = id, tier = def.tier, locked = true }
				idx += 1
			end
		end
		p.lockedOffers = {}
	end

	-- Stock and rerolls are independent of direct orders.
	local chance = if preserveLocked then C.collabHintShop else C.collabHintStock
	local candidate = if MatchState.rand(m,100)<=chance then collabCandidate(m,p,used,minTier) else nil
	-- Normal rolls can also offer materials, even before a recipe is started.
	for slot=1,slotCount do
		if slots[slot] then continue end
		local tier=math.max(minTier,rollTier(m,odds))
		local id=candidate or pickUnownedTier(m,p,tier,used,true)
		if id then
			used[id]=true
			slots[slot]={id=id,tier=C.byId[id].tier,collabHint=candidate~=nil}
		else slots[slot]=false end
		candidate=nil
	end
	if m.phase=="shop" and (m.shopNumber or 0)>=4 and not p.matchCounts.forced then
		local missing
		for _,recipe in ipairs(C.anime) do
			if #recipe.requiredIds~=3 then continue end
			local need={}
			for _,id in ipairs(recipe.requiredIds) do if not p.owned[id] then table.insert(need,id) end end
			if #need==1 then
				if p.focus==recipe.id then missing=need[1] break end
				missing=missing or need[1]
			end
		end
		if p.waiting~=missing then p.waiting=missing p.missCount=0 p.seenAt=nil end
		if missing then
			if not preserveLocked and (p.missCount or 0)>=2 then
				if not used[missing] then
					slots[1]={id=missing,tier=C.byId[missing].tier,collabHint=true}
					used[missing]=true
					p.matchCounts.forced=1
				end
			end
			if used[missing] then p.missCount=0 p.seenAt=m.shopNumber
			elseif not preserveLocked then p.missCount=(p.missCount or 0)+1 end
		end
	end
	p.offer = slots
	p.shelf=slots
end

local function enqueueFreeAugment(m, p, tier, source)
	local id = pickUnownedTier(m, p, tier, nil, true)
	if not id then
		return
	end
	if #p.build < m.C.limit then
		ShopService.grantAugment(m, p, id)
		MatchState.addEvent(m, "free", { seat = p.seat, source = source, id = id, text = m.C.byId[id].name .. " 무료 획득" })
	else
		table.insert(p.pendingFreeOffers, { id = id, tier = tier, source = source })
	end
end

function ShopService.startShop(m, now)
	local C = m.C
	m.shopNumber=(m.shopNumber or 0)+1
	m.phase = "shop"
	m.deadline = now + C.shopSeconds
	m.revision += 1
	for _, p in ipairs(m.players) do
		p.ready = false
		p.shopEntryGold = p.gold
		if p.growth then p.ready,p.offer=true,{} continue end
		p.ordersLeft = if p.matchCounts.material then 0 else 1
		p.zeroRefund = false
		p.shopBoughtCount = 0
		p.shopItemsBought = {}
		p.usedBeggarFree = false
		p.usedBlackMarketDiscount = false
		p.freeRerolls = (if p.levels[3]==5 then 2 else 1)
			+ (if MatchState.hasAugment(p, "A025") then 1 else 0)
			+ (if MatchState.hasAugment(p, "A106") then 1 else 0)
		local retained={}
		for _,bonus in ipairs(p.pendingFreeOffers) do
			if (bonus.source=="A180" or bonus.source=="A181") and not p.owned[bonus.id] then table.insert(retained,bonus) end
		end
		p.pendingFreeOffers=retained
		while p.pendingFreePrism > 0 do
			p.pendingFreePrism -= 1
			enqueueFreeAugment(m, p, 3, "free_prism")
		end
		while p.pendingFreeSilver > 0 do
			p.pendingFreeSilver -= 1
			enqueueFreeAugment(m, p, 1, "free_silver")
		end
		rollShopSlots(m, p, false)
	end
	-- Players who cannot buy anything do not hold up the rest.
	m.shopOpen = false
	for _, p in ipairs(m.players) do
		p.ready = p.growth ~= nil or not ShopService.canShop(m, p)
		m.shopOpen = m.shopOpen or not p.ready
	end
	if m.shopOpen then
		MatchState.logHistory(m, "상점 오픈 (" .. C.shopSeconds .. "초)")
		return
	end
	-- Nobody can: only show the round results for a moment.
	m.deadline = now + C.resultSeconds
	for _, p in ipairs(m.players) do
		p.ready = false
	end
end

local function recordSpend(m, p, spent)
	if spent <= 0 then
		return
	end
	p.spentGoldTotal += spent
	-- A029 쇼핑 중독: every 10G spent -> free Silver, max 2/match.
	if MatchState.hasAugment(p, "A029") then
		local used = p.matchCounts.A029_grants or 0
		local earned = math.min(2, math.floor(p.spentGoldTotal / 10))
		while used < earned do
			used += 1
			p.matchCounts.A029_grants = used
			enqueueFreeAugment(m, p, 1, "A029")
		end
	end
end

local function finishPurchase(m, p, cost, exactChange)
	p.stats.shopBuys += 1
	recordSpend(m, p, cost)
	if cost > 0 and MatchState.hasAugment(p, "A106") then
		local back = MatchState.addGold(m, p, 1)
		MatchState.emitAugment(m, "gold", "A106", { seat = p.seat, amount = back, text = "단골 캐시백 +" .. back .. "G" })
	end
	if exactChange and not p.zeroRefund then
		p.zeroRefund = true
		local back = MatchState.addGold(m, p, 3)
		MatchState.emitAugment(m, "gold", "A156", {seat = p.seat, amount = back, text = "딱 맞는 결제 +" .. back .. "G"})
	end
end

-- Same pricing, spending milestones and instant rewards at either counter.
local function purchase(m, p, id, replaceId, slotIndex)
	local def = m.C.byId[id]
	if not def or p.owned[id] then return "다시 구매할 수 없는 증강체예요." end
	local cost, tag = ShopService.quotePrice(m, p, def)
	if p.gold < cost then return "골드가 부족해요." end
	local exact = cost > 0 and p.gold == cost and p.owned.A156
	p.gold -= cost
	local ok, err = ShopService.grantAugment(m, p, id, replaceId)
	if not ok then
		p.gold += cost
		return err
	end
	if slotIndex == nil then
		p.matchCounts.material,p.ordersLeft=1,0
	end
	if tag == "beggar" then
		p.usedBeggarFree = true
	else
		p.shopBoughtCount += 1
		if tag == "bm" then p.usedBlackMarketDiscount = true end
	end
	finishPurchase(m, p, cost, exact)
	MatchState.logHistory(m, string.format("%d번 상점 구매 · %s (%dG)", p.seat, def.name, cost))
	return nil
end

function ShopService.buy(m, p, slotIndex, replaceId)
	local slot = p.offer[slotIndex]
	if not slot then return "이미 구매했거나 없는 슬롯이에요." end
	return purchase(m, p, slot.id, replaceId, slotIndex)
end

function ShopService.order(m, p, action)
	if action.round ~= m.round then return "이번 상점에서 다시 선택하세요." end
	for _, offer in ipairs(ShopService.orders(m, p)) do
		if offer.id == action.id and offer.recipe == action.recipe then
			if offer.cost ~= action.price then return "가격이 달라졌어요. 다시 확인하세요." end
			-- A stale shelf purchase must never spend a direct-order allowance.
			if offer.slot ~= action.slot then return "진열대가 바뀌었어요. 재료를 다시 확인하세요." end
			if not offer.slot and p.ordersLeft <= 0 then return "이번 매치의 지정 주문을 이미 썼어요." end
			if #p.build >= m.C.limit and table.find(m.C.comboById[offer.recipe].requiredIds, action.replaceId) then
				return "목표 콜라보의 재료는 남겨 주세요."
			end
			return purchase(m, p, offer.id, action.replaceId, offer.slot)
		end
	end
	return "보유한 증강과 이어지는 재료만 주문할 수 있어요."
end

function ShopService.reroll(m, p)
	local cost = 0
	if p.freeRerolls > 0 then
		p.freeRerolls -= 1
	else
		cost = ShopService.rerollCost(m, p)
		if p.gold < cost then
			return "리롤 골드(" .. cost .. "G)가 부족해요."
		end
		p.gold -= cost
		recordSpend(m, p, cost)
	end
	p.stats.shopRerolls += 1
	rollShopSlots(m, p, true)
	return nil
end

function ShopService.toggleLock(m, p, slotIndex)
	local maxSlots = m.C.shopSlots or 4
	if type(slotIndex) ~= "number" or slotIndex < 1 or slotIndex > maxSlots then
		return "잘못된 상점 슬롯이에요."
	end
	local slot = p.offer[slotIndex]
	if not slot or slot == false then
		return "잠글 수 없는 빈 슬롯이에요."
	end
	slot.locked = not slot.locked
	return nil
end

function ShopService.saveLockedForNextShop(p)
	local kept = {}
	for _, o in ipairs(p.offer or {}) do
		if o and o ~= false and o.locked and not p.owned[o.id] then
			table.insert(kept, o.id)
		end
	end
	p.lockedOffers = kept
end

function ShopService.buyItem(m, p, itemId, replaceId)
	local item = nil
	for _, it in ipairs(m.C.shopItems or {}) do
		if it.id == itemId then
			item = it
			break
		end
	end
	if not item then
		return "존재하지 않는 상점 아이템이에요."
	end
	p.shopItemsBought = p.shopItemsBought or {}
	if p.shopItemsBought[itemId] then
		return "이번 상점에서 이미 구매한 아이템이에요."
	end
	if p.gold < item.cost then
		return "골드가 부족해요."
	end
	local exact = p.gold == item.cost and p.owned.A156
	local noteText = item.name .. " 구매 완료"
	if itemId == "pack" then
		if #p.build >= m.C.limit and (not replaceId or not p.owned[replaceId]) then
			return "보유 상한(" .. m.C.limit .. "개)이에요. 교체할 증강체를 선택하세요."
		end
		local tier = rollTier(m, { 20, 45, 27, 8 })
		local exclude={}
		for _,r in ipairs(m.C.anime) do for _,id in ipairs(r.requiredIds) do exclude[id]=true end end
		local picked = pickUnownedTier(m, p, tier, exclude, true)
		if not picked then
			return "획득할 수 있는 새 증강체가 없어요."
		end
		p.gold -= item.cost
		local ok, err = ShopService.grantAugment(m, p, picked, replaceId)
		if not ok then
			p.gold += item.cost
			return err
		end
		noteText = "미스터리 팩: " .. m.C.byId[picked].name .. " 획득!"
		MatchState.emitAugment(m, "free", picked, { seat = p.seat, text = noteText })
	end
	p.shopItemsBought[itemId] = true
	finishPurchase(m, p, item.cost, exact)
	MatchState.logHistory(m, string.format("%d번 아이템 구매: %s (%dG)", p.seat, noteText, item.cost))
	return nil
end

function ShopService.pickDraft(m, p, slotIndex, replaceId)
	if p.ready then
		return "이미 선택했어요."
	end
	local slot = p.offer[slotIndex]
	if not slot then
		return "잘못된 후보예요."
	end
	local ok, err = ShopService.grantAugment(m, p, slot.id, replaceId)
	if not ok then
		return err
	end
	p.ready = true
	return nil
end

function ShopService.skipDraft(m, p)
	if p.ready then
		return "이미 선택했어요."
	end
	if m.phase ~= "round_draft" then
		return "초반 선택은 건너뛸 수 없어요."
	end
	p.ready = true
	return nil
end

function ShopService.claimFreeOffer(m, p, accept, replaceId)
	local offer = p.pendingFreeOffers[1]
	if not offer then
		return "대기 중인 무료 증강이 없어요."
	end
	if accept then
		local ok, err = ShopService.grantAugment(m, p, offer.id, replaceId)
		if not ok then
			return err
		end
	end
	table.remove(p.pendingFreeOffers, 1)
	return nil
end

function ShopService.resolveDraftTimeout(m)
	for _, p in ipairs(m.players) do
		if not p.ready then
			if #p.build >= m.C.limit and m.phase == "round_draft" then
				p.ready = true
			elseif p.offer[1] then
				ShopService.grantAugment(m, p, p.offer[1].id)
				p.ready = true
			else
				p.ready = true
			end
		end
	end
end

function ShopService.allReady(m)
	for _, p in ipairs(m.players) do
		if not p.ready then
			return false
		end
	end
	return true
end

return ShopService
