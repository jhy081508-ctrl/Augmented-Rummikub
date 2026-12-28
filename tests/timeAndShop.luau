-- Server-side integration: a clock mark is not an extra move or a timeout.
local C = require("../src/shared/Catalog")
local Rules = require("../src/shared/Rules")
local Engine = require("../src/server/Engine")(C, Rules)
local Shop, Pool = Engine.ShopService, Engine.TilePool
local Voice = require("../src/client/Activation/Voice")
local Cues = require("../src/client/Activation/Cues")

local function grant(m, p, ids)
	for _, id in ipairs(ids or {}) do
		assert(Shop.grantAugment(m, p, id))
	end
end
local function fresh(ids, n, seed)
	local m = Engine.new(seed or 97, 0, n or 2)
	local p, q = m.players[1], m.players[2]
	grant(m, p, ids)
	m:startRound(0)
	assert(m.active == 1)
	return m, p, q
end
local function send(m, seat, action, t)
	local err = m:command(seat, action, t or 1)
	assert(not err, action.op .. " " .. tostring(err))
end
local function meld(m, p, n, colors)
	local board, ids = Rules.copyBoard(m.board), {}
	for i = 1, n do
		local id = p.hand[i]
		assert(Pool.convertTile(m.tiles, id, if colors then 6 else i, if colors then i else 3, false))
		table.insert(ids, id)
	end
	table.insert(board, { ids = ids })
	send(m, p.seat, { op = "play", board = board })
end

for _, spec in ipairs({ { "A053", 3, 3 }, { "A053", 4, 3 }, { "A054", 3, 3 }, { "A059", 4, 3 } }) do
	local id, count, duration = table.unpack(spec)
	local m, p, q = fresh({ id })
	meld(m, p, count, id == "A053")
	assert(m.active == 2 and m.turnDuration == duration and m.deadline == 1 + duration)
	assert(p.roundUses[id] == 1 and q.clockGuard and not q.timeMark)
	assert(m:view(0).turnDuration == duration and m:view(0).players[2].clockGuard)
	send(m, 2, { op = "draw" }, 2)
	assert(m.active == 1 and m.deadline == 2 + C.turnSeconds)
	send(m, 1, { op = "draw" }, 3)
	assert(m.active == 2 and m.deadline == 3 + C.turnSeconds and not q.clockGuard)
end

for _, id in ipairs({ "A053", "A054" }) do
	local m, p = fresh({ id })
	meld(m, p, 3, id == "A054")
	assert(m.active == 2 and m.turnDuration == C.turnSeconds and not p.roundUses[id])
	local n, a = fresh({ id })
	local ids = { a.hand[1], a.hand[2], a.hand[3] }
	for i = 1, 2 do
		assert(
			Pool.convertTile(n.tiles, ids[i], if id == "A053" then 6 else i, if id == "A053" then i else 3, false)
		)
	end
	assert(Pool.convertTile(n.tiles, ids[3], 0, 0, true))
	local joker = { n = if id == "A053" then 6 else 3, c = 3 }
	send(n, 1, { op = "play", board = { { ids = ids, jokers = { [ids[3]] = joker } } } })
	assert(n.turnDuration == C.turnSeconds and not a.roundUses[id])
end

do
	local m, p, q = fresh({ "A060" }, 3)
	grant(m, q, { "A129", "A033" })
	local before = table.clone(q.hand)
	send(m, 1, { op = "target", target = 2 })
	meld(m, p, 5)
	assert(m.active == 3 and q.skippedOnce and q.clockGuard and p.roundUses.A060 == 1)
	assert(q.gold == 0 and q.vaultStage == 0 and q.stats.draws == 0 and #q.hand == #before and m.emptyPasses == 0)
	for i, id in ipairs(before) do
		assert(q.hand[i] == id)
	end
	assert(m.turnId == 2 and m.turn == 2 and m.baseTurnsInCycle == 2)
	assert(m:command(2, { op = "play", board = m.board }, 2) ~= nil)
	local other = m.players[3]
	grant(m, other, { "A059" })
	send(m, 3, { op = "target", target = 2 })
	meld(m, other, 4)
	assert(not q.timeMark and not other.roundUses.A059)
	send(m, 1, { op = "draw" }, 4)
	assert(m.active == 2 and m.turnDuration == C.turnSeconds and not q.clockGuard)
	send(m, 2, { op = "draw" }, 5)
	grant(m, other, { "A060" })
	meld(m, other, 5)
	assert(not q.timeMark or q.timeMark.seconds > 0, "cannot skip the same player twice")
	m:startRound(9)
	assert(not q.clockGuard and not q.skippedOnce and not q.timeMark)
end
do
	local m, p, q = fresh(C.comboById.C038.requiredIds, 4)
	send(m, 1, { op = "target", target = 3 })
	meld(m, p, 3)
	assert(m.active == 2 and m.turnDuration == 0.2 and m:view(0).players[3].clockMark == 0.2)
	assert(m:view(1).players[4].clockMark == 0.2 and p.pendingReturn == 2)
	assert(p.roundUses.C038 == 1 and not p.roundUses.A060)
	assert(m:command(2, { op = "draw" }, m.deadline) ~= nil)
	assert(m:tick(m.deadline) and q.stats.timeouts == 1)
	assert(p.pendingReturn == 3 and p.pendingFreeConvert == 1)
	assert(m.active == 3 and m.turnDuration == 0.2 and not m.players[3].skippedOnce)
	send(m, 3, { op = "draw" }, m.deadline - 0.01)
	assert(m.active == 4 and m.turnDuration == 0.2)
	send(m, 4, { op = "draw" }, m.deadline - 0.01)
	assert(p.pendingReturn == 3 and p.pendingFreeConvert == 1 and not m.flashCaster)
	assert(m.active == 1 and m.turnDuration == 60)
end
do
	local m, p, q = fresh({ "A053", "A054" })
	meld(m, p, 3)
	assert(m.active == 2 and p.roundUses.linkTime and not p.combos.C038 and p.links.C038)
	assert(m.turnDuration == 3 and not q.skippedOnce)
	send(m, 2, { op = "draw" })
	assert(m.active == 1 and m.turnDuration == 60)
end
do
	local m, p = fresh({ "A059" })
	m.roundDeadline = 2
	meld(m, p, 4)
	assert(m.deadline == 2)
end
do
	local m, p, q = fresh(C.comboById.C038.requiredIds)
	meld(m, p, 3)
	local board, ids = Rules.copyBoard(m.board), {}
	for i=1,3 do
		ids[i] = q.hand[i]
		assert(Pool.convertTile(m.tiles, ids[i], 8+i, 1, false))
	end
	table.insert(board, { ids = ids })
	local play = { op = "play", board = board }
	assert(m.active == 2 and m.turnDuration == 0.2 and m.deadline == 1.2)
	assert(m:command(2, play, 1.2) ~= nil)
	send(m, 2, play, 1.199)
	assert(m.active == 1 and #m.board == 2 and q.stats.timeouts == 0)
	assert(p.pendingReturn == 2 and p.pendingFreeConvert == 0 and not m.flashCaster)
end
do
	local m, p = fresh(C.comboById.C038.requiredIds, 4)
	meld(m, p, 3)
	for seat=2,4 do
		assert(m.active == seat and m:tick(m.deadline))
	end
	assert(m.phase ~= "turn" and p.pendingReturn == 4 and p.pendingFreeConvert == 3)
	assert(m.prismResult.id == "C038" and m.prismResult.seat == 1 and p.vp == 1 and not m.flashCaster)
end
-- Even if all marked seats fail, a guarded opponent prevents the finish.
do
	local m, p, q = fresh(C.comboById.C038.requiredIds, 4)
	q.clockGuard = true
	meld(m, p, 3)
	assert(m.turnDuration == C.turnSeconds)
	send(m, 2, { op = "draw" }, m.deadline - 1)
	for seat = 3, 4 do assert(m.active == seat and m:tick(m.deadline)) end
	assert(m.active == 1 and not m.prismResult and p.flashMisses == 2)
end
-- An on-time request to draw is already a valid response. A choice or
-- retry screen must not convert that response into a C038 timeout reward.
for _, id in ipairs({ "A052", "A062", "A101", "A104" }) do
	local m, p, q = fresh(C.comboById.C038.requiredIds)
	grant(m, q, { id })
	meld(m, p, 3)
	local before = #q.hand
	send(m, 2, { op = "draw" }, m.deadline - 0.001)
	assert(m.active == 2 and (q.pendingDrawPick or q.retryActive), id)
	assert(m:tick(m.deadline) and m.active == 1)
	assert(#q.hand == before + 1 and not q.pendingDrawPick and not q.retryActive, id)
	assert(p.pendingReturn == 2 and p.pendingFreeConvert == 0 and not m.flashCaster, id)
end
do
	local m, p, q = fresh(C.comboById.C038.requiredIds)
	meld(m, p, 3)
	assert(m:command(2, { op = "play", board = {} }, m.deadline - 0.001))
	assert(m:tick(m.deadline) and m.prismResult.id == "C038" and q.stats.timeouts == 1)
	assert(p.pendingReturn == 3 and p.pendingFreeConvert == 1)
end
print("PASS 4 clock techniques, pair and trio, cycle, normal-turn protection and round boundary")

local function order(m, p, id, recipe)
	local price = Shop.quotePrice(m, p, C.byId[id])
	local stocked
	for index, item in ipairs(p.offer) do
		if item and item.id == id then
			stocked = index
		end
	end
	return { op = "order", recipe = recipe, id = id, round = m.round, price = price, slot = stocked }
end
do
	local m, p, q = fresh({ "A162" })
	m:settle(2, 1)
	assert(p.gold == 5 and q.gold == 5)
	Shop.startShop(m, 3)
	assert(
		m:view(0).ordersLeft == 0 and #m:view(0).orders == 0 and #m:view(1).orders == 2 and #m:view(2).orders == 0
	)
	assert(m:command(1, order(m, p, "A161", "C051"), 4) ~= nil)
	m:startRound(5)
	m:settle(6, 1)
	assert(p.gold == 12 and q.gold == 12)
	Shop.startShop(m, 7)
	local bad = order(m, p, "A161", "C051")
	bad.price = 0
	assert(m:command(1, bad, 8) ~= nil)
	bad.price, bad.round = 12, 1
	assert(m:command(1, bad, 8) ~= nil)
	assert(m:command(1, order(m, p, "A060", "C051"), 8) ~= nil)
	p.offer = { false, false, false, false }
	p.offer[3] = { id = "A161", tier = 4 }
	local stale = order(m, p, "A161", "C051")
	p.offer[3] = false
	assert(m:command(1, stale, 8) ~= nil and p.gold == 12 and p.ordersLeft == 1)
	local req = order(m, p, "A161", "C051")
	send(m, 1, req, 8)
	assert(p.gold == 0 and p.ordersLeft == 0 and p.owned.A161 and p.spentGoldTotal == 12)
	assert(m:command(1, req, 8) ~= nil)
	p.gold = 12
	assert(m:command(1, order(m, p, "A163", "C051"), 8) ~= nil)
	p.offer[1] = { id = "A163", tier = 4, locked = true }
	send(m, 1, order(m, p, "A163", "C051"), 8)
	assert(p.gold == 0 and p.combos.C051 and not p.offer[1] and p.ordersLeft == 0)
	m:startRound(9)
	m:settle(10, 1)
	assert(m.phase == "over" and p.gold == 0 and q.gold == 12 and m.results[1].gold == 0)
end
do
	local m, p = fresh({ "A162", "A161", "A001", "A002", "A003", "A004", "A005" })
	p.gold = 12
	Shop.startShop(m, 2)
	p.offer = { false, false, false, false }
	local req = order(m, p, "A163", "C051")
	assert(m:command(1, req, 3) ~= nil and p.gold == 12)
	req.replaceId = "A161"
	assert(m:command(1, req, 3) ~= nil and p.gold == 12 and p.ordersLeft == 1)
	req.replaceId = "A001"
	send(m, 1, req, 4)
	assert(#p.build == C.limit and p.combos.C051 and not p.owned.A001 and p.gold == 0)
end
do
	local m, p = fresh({ "A155", "A156", "A022", "A003" })
	assert(p.gold == 4 and p.pendingFreeConvert == 0)
	p.gold = 5
	m:settle(1, 2)
	assert(p.gold == 12 and m.results[2].allowance == 5 and m.results[2].gold == 7)
	Shop.startShop(m, 2)
	p.offer = { false, false, false, false }
	local req = order(m, p, "A004", "C036")
	assert(req.price == C.prices[2] - 2)
	p.gold = req.price
	send(m, 1, req, 3)
	assert(p.gold == 3 and p.zeroRefund and p.links.C036 and not p.combos.C036 and p.ordersLeft == 0)
	p.offer[1] = { id = "A041", tier = 1 }
	send(m, 1, { op = "buy", slot = 1 }, 4)
	assert(p.gold == 0 and p.pendingReturn == 0 and p.pendingHalfConvert == 0)
end
do
	local m, p, q = fresh({}, 2)
	grant(m, q, { "A110" })
	for _, wallet in ipairs({ 0, 10 }) do
		q.gold = wallet
		Engine.MatchState.resetCycleCounters(m)
		assert(Engine.AttackResolver.resolve(m, 1, 2, 2, { sourceId = "A001" }) == 2)
		assert(q.gold == wallet + 3)
	end
end
print("PASS income, priced collab orders, shelf, cap swaps, refund, gold-independent damage and final settlement")

local played, destroyed, finish = {}, 0, nil
local voice = Voice.new({ A164 = 111, A160 = "rbxassetid://222", A170 = 0, A166_verdict = "bad" },
	function(clip, done)
		table.insert(played, clip)
		finish = done
		return { Destroy = function() destroyed += 1 end }
	end)
assert(not voice:play("C051", "unlock") and not voice:play("A164", "attack"))
assert(not voice:play("C059", "combo") and not voice:play("C056", "combo"))
assert(voice:play("C051", "reverse") and not voice:play("C051", "attack") and voice:play("C052", "attack"))
assert(not voice:play("C051","reverse") and not voice:play("C052","attack"))
assert(#played == 1 and played[1] == "rbxassetid://111")
local stale = finish
finish()
assert(played[2] == "rbxassetid://222" and destroyed == 1)
stale()
assert(#played == 2 and destroyed == 1)
finish()
assert(voice:play("C051","reverse") and played[3] == played[1] and destroyed == 2)
voice:stop("C051")
assert(destroyed == 2 and not voice:play("C051","reverse"))
voice:setEnabled(false)
finish()
assert(#played == 3 and not voice:play("C051", "attack") and destroyed == 3 and #voice.pending == 0)
voice:setEnabled(true)
assert(not voice:play("C051","reverse"))
voice:newMatch()
assert(voice:play("C051","reverse"))
finish()
assert(Cues.skill("C053", "attack") == "A167" and Cues.skill("C053", "charge") == "A171")
assert(
	Cues.result({ mode = "attack", targets = { { amount = 0 }, { amount = 2 }, { amount = 1 } } })
		== "2명 적중  ·  총 +3장"
)
assert(Cues.result({ mode = "reverse", targets = { { count = 0 } } }) == "적중 없음")
print("PASS local audio ID selection, suppression, cleanup, private and blocked results")

-- With completely ordinary income the second shop must let a saver take
-- an X card even if the other three cards are locked. A fully pinned shelf
-- takes precedence. No RNG-dependent reroll is required.
for seed = 1, 192 do
	local m, p = fresh({ "A162" }, 2 + seed % 3, seed * 17)
	m:settle(2, 1)
	Shop.startShop(m, 3)
	assert(p.gold == 5)
	m:startRound(4)
	m:settle(5, 2)
	Shop.startShop(m, 6)
	assert(p.gold == 12)
	local x = false
	for _, offer in ipairs(p.offer) do
		if offer and offer.tier == 4 then
			x = true
		end
	end
	assert(x, "no X in second shop")
	local locked = {}
	for i = 1, 4 do
		local id = string.format("A%03d", i)
		locked[i] = { id = id, tier = C.byId[id].tier, locked = i < 4 }
	end
	p.offer = locked
	send(m, 1, { op = "reroll" }, 7)
	for i = 1, 3 do
		assert(p.offer[i].locked and p.offer[i].id == locked[i].id)
	end
	assert(p.offer[4].tier == 4 and (p.offer[4].id == "A161" or p.offer[4].id == "A163"))
	p.offer[4].locked = true
	local last = p.offer[4].id
	send(m, 1, { op = "reroll" }, 8)
	assert(p.offer[4].id == last and p.offer[4].locked)
	grant(m, p, { last })
	assert(p.offer[4] == false and p.gold == 10)
end
print("PASS 192 shop seeds: 5+7G, X reservation, three/four locks, free item stock")

do
	local shown = {}
	local first = {
		source = "C036",
		isCollab = true,
		kind = "combo",
		seat = 1,
		tier = 3,
		text = "전원 공격 · 반납 +1",
	}
	local second = { source = "C038", kind = "combo", seat = 1, isCollab = true, tier = 3, skill = "A060" }
	local hit = { source = "C036", isCollab = true, kind = "attack", seat = 2, from = 1, amount = 3, tier = 3 }
	local headline, original = Cues.headline({ first, hit, second }, C, { { name = "봇" } }, shown, 1)
	assert(original == first and #headline.trail == 1 and string.find(headline.trail[1], "시간 역행", 1, true))
	assert(string.find(headline.text, "총 +3장", 1, true) and string.find(headline.text, "반납 +1", 1, true))
	assert(not first.trail and not Cues.headline({ hit }, C, {}, shown, 1))
	assert(Cues.headline({ first }, C, {}, shown, 2).text == "반납 +1  ·  적중 없음")
end
print("PASS simultaneous skill labels, actual totals and per-round deduplication")

-- Every recipe resolves to a real owned component or an explicit combined effect.
for _, recipe in ipairs(C.combos) do
	local id = recipe.id
	local modes = if id == "C051"
		then { "attack", "reverse" }
		elseif id == "C052" then { "attack" }
		elseif id == "C053" then { "charge", "attack" }
		else {}
	if #modes > 0 then
		for _, mode in ipairs(modes) do
			assert(table.find(recipe.requiredIds, Cues.skill(id, mode)), id)
		end
	else
		local component, label = Cues.legacy({ source = id, kind = "combo" }, C)
		assert(label and #label > 0 and (not component or table.find(recipe.requiredIds, component)), id)
	end
end
print("PASS technique identity for all", #C.combos, "recipes")

do
	local ids = {
		A160 = 1,
		C052_unlock = 2,
		A161 = 3,
		C051_reverse = 4,
		A162 = 5,
		A163 = 6,
		A164 = 7,
		C051_unlock = 8,
		A165 = 9,
		A166_verdict = 10,
		A167 = 11,
		A171 = 12,
		A172 = 13, C038 = 14, A169 = 15, A170 = 16,
	}
	local call, finishLine
	local v = Voice.new(ids, function(path, done)
		call, finishLine = path, done
		return { Destroy = function() end }
	end)
	for _, row in ipairs({
		{ "C051", "reverse", 7 }, { "C052", "attack", 1 },
		{ "C053", "attack", 12 }, { "C038", "action", 14 }, { "C058", "action", 15 }, { "C059", "action", 16 },
		{ "C055", "action", 9 }, { "C056", "action", 10 }, { "C060", "action", 13 },
	}) do
		assert(v:play(row[1], row[2]))
		assert(call == "rbxassetid://" .. row[3])
		finishLine()
	end
	for _, aug in ipairs(C.items) do assert(not v:play(aug.id, "attack")) end
	local grades = {}
	for _, recipe in ipairs(C.combos) do
		assert(not v:play(recipe.id, "unlock") and not v:play(recipe.id, "acquire"))
		local key = Voice.effect(recipe.id, recipe.tier)
		if recipe.priority <= 50 and recipe.id ~= "C038" then
			assert(not v:play(recipe.id, "action"))
			grades[recipe.tier] = grades[recipe.tier] or key
			assert(grades[recipe.tier] == key)
		else
			assert(key ~= "goldSeal" and key ~= "prismSeal" and key ~= "transcendentSeal")
		end
	end
	assert(#grades == 3 and grades[1] ~= grades[2] and grades[2] ~= grades[3] and grades[1] ~= grades[3])
	assert(Voice.effect("C038", 3) == "chronos" and Voice.effect("C053", 3) == "instinct")
	assert(not v:play("C051","attack") and not v:play("C053","charge") and not v:play("C053","miss"))
end
print("PASS 3 shared rarity cues, signature lines, two per match, no standalone or unlock speech")

-- Hold the tier constant to measure the extra roll independently from
-- the rarity lottery and from naturally rolled recipe pieces.
do
	local m, p, q = fresh({ "A166", "A165" })
	local config = table.clone(C)
	config.odds = table.clone(C.odds)
	for _, key in ipairs({ "draft2", "roundDraft", "shop" }) do config.odds[key] = {0, 100, 0, 0} end
	m.C = config
	p.gold, q.tempAugment = 5, "A164"
	local function hints(pl, slots)
		local seen, count = {}, 0
		assert(#pl.offer == slots)
		for _, offer in ipairs(pl.offer) do
			assert(not seen[offer.id] and not pl.owned[offer.id])
			assert(offer.tier == 2 or (pl == q and slots == 4 and offer == q.offer[4] and offer.tier == 1))
			seen[offer.id] = true
			if offer.collabHint then
				assert(offer.id == "A175" or offer.id == "A095" or offer.id == "A174" or offer.id == "A093")
				count += 1
			end
		end
		return count
	end
	local n, early, later, bonus, recent = 4000, 0, 0, 0, 0
	for i = 1, n do
		Shop.startDraft2(m, i)
		early += hints(p,3)
		assert(hints(q,3) == 0, "borrowed cards cannot focus a draft")
		Shop.startRoundDraft(m, i)
		later += hints(p,3)
		Shop.startShop(m,i)
		local count = hints(p,4)
		assert(count == 1 or count == 2)
		bonus += count - 1
		if p.offer[4].id == "A174" or p.offer[4].id == "A093" then recent += 1 end
		assert(hints(q,4) == 0)
	end
	assert(math.abs(early / n - 0.3) < 0.035 and math.abs(later / n - 0.6) < 0.035)
	assert(math.abs(bonus / n - 0.25) < 0.035 and math.abs(recent / n - 2/3) < 0.045)
	-- Forced bonus: no promotion when the two compatible cards are gold.
	config.collabHintSecond = 100
	config.odds.draft2 = {0, 0, 100, 0}
	Shop.startDraft2(m,0)
	for _, offer in ipairs(p.offer) do assert(offer.tier == 3 and not offer.collabHint) end
	print("PASS eligible-tier draws", n, "second", early, "round", later, "bonus", bonus, "recent", recent)
end
