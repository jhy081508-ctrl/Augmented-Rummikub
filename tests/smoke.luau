-- Plays bot matches through the real engine and checks the gold, augment and collab rules.
local C = require("../src/shared/Catalog")
local Rules = require("./BotRules")
local Engine = require("../src/server/Engine")(C, Rules)

local function has(list, id)
	return table.find(list, id) ~= nil
end

local function act(m, seat, action, now)
	action.turnId = m.turnId
	return m:command(seat, action, now)
end

-- One simple move for whoever has to act. `pick` chooses a draft card.
local function step(m, now, pick)
	if m.phase == "turn" then
		local p = m.players[m.active]
		for _, q in ipairs(m.players) do
			if q.pendingDrawPick then
				assert(not act(m, q.seat, { op = "pickDraw", pick = 1 }, now))
				return
			end
		end
		for _, id in ipairs(p.build) do
			-- Instant abilities only: the others need chosen tiles.
			local def = C.byId[id]
			if def.kind == "manual_instant" or def.kind == "manual_target" then
				act(m, p.seat, { op = "use", id = id }, now)
			end
		end
		local layout = Rules.quick(m.board, p.hand, m.tiles, p.owned, p.combos, m:view(p.seat).specialRem, p.seat)
		if not layout or act(m, p.seat, { op = "play", board = layout }, now) then
			if m.phase == "turn" and m.players[m.active] == p then
				act(m, p.seat, { op = "draw" }, now)
			end
		end
	elseif m.phase == "shop" then
		for _, p in ipairs(m.players) do
			if m.phase == "shop" and not p.ready then
				for slot = 1, C.shopSlots do
					if #p.build < C.limit then
						act(m, p.seat, { op = "buy", slot = slot }, now)
					end
				end
				act(m, p.seat, { op = "ready" }, now)
			end
		end
	else
		local phase = m.phase
		for _, p in ipairs(m.players) do
			if m.phase == phase and not p.ready then
				assert(not act(m, p.seat, { op = "pick", slot = pick(m, p), replaceId = p.build[1] }, now))
			end
		end
	end
end

local function checkTiles(m)
	local seen, count = {}, 0
	local function add(id)
		assert(not seen[id], "tile in two places")
		seen[id] = true
		count += 1
	end
	for _, id in ipairs(m.pile) do
		add(id)
	end
	for _, g in ipairs(m.board) do
		for _, id in ipairs(g.ids) do
			add(id)
		end
	end
	for _, p in ipairs(m.players) do
		for _, id in ipairs(p.hand) do
			add(id)
		end
		for _, id in ipairs(p.pendingDrawPick or {}) do
			add(id)
		end
	end
	assert(count == 106, "tiles missing: " .. count)
end

local function run(seed, pick, setup)
	local m = Engine.new(seed, 0, 4)
	if setup then
		setup(m)
		-- Engine.new rolled its opening offers before the test equipped a
		-- recipe. Re-deal against the actual starting inventory.
		Engine.ShopService.startDraft1(m, 0)
		for _, p in ipairs(m.players) do
			for _, offer in ipairs(p.offer) do
				assert(not p.owned[offer.id], "duplicate opening offer "..offer.id)
			end
		end
	end
	local now, steps = 0, 0
	while m.phase ~= "over" do
		now += 1
		steps += 1
		assert(steps < 5000, "match does not end")
		step(m, now, pick)
		m:tick(now)
		for seat in ipairs(m.players) do
			m:view(seat)
		end
		if m.phase == "turn" then
			checkTiles(m)
		end
	end
	return m
end

-- No income augments: two standard allowances carry over across shops.
for seed = 1, 6 do
	local m = Engine.new(seed, 0, 2)
	m:startRound(0)
	local p = m.players[1]
	m:settle(1, 1)
	assert(p.gold == C.shopAllowance and p.gold == 3)
	Engine.ShopService.startShop(m, 2)
	assert(m.shopOpen and #p.offer == C.shopSlots)
	m:startRound(3)
	m:settle(4, 1)
	assert(p.gold == 6 and C.secondShopBonus == 0)
	Engine.ShopService.startShop(m,5)
	assert(p.ordersLeft==1)
end
print("PASS baseline income and material budget")

-- Character materials are now optional in slot three. Take economy when offered.
local buys = 0
for seed = 1, 6 do
	local m = run(seed, function(m, p)
		if m.phase == "draft1" then
			assert(#p.offer == 3)
			local pick = 1
			for i, item in ipairs(p.offer) do
				local character = false
				for _, recipe in ipairs(C.collabsFor(item.id)) do
					if recipe.character then character = true end
				end
				assert(not character or (i == 3 and item.collabHint))
				if C.byId[item.id].gold then pick = i end
			end
			return pick
		end
		return 1
	end)
	for _, p in ipairs(m.players) do
		buys += p.stats.shopBuys
		assert(#p.build <= C.limit)
	end
end
assert(buys > 0)
print("PASS opening choices lead to purchases", buys)

-- Every collab survives a whole match in play.
for _, combo in ipairs(C.combos) do
	local m = run(combo.priority, function()
		return 1
	end, function(m)
		for _, id in ipairs(combo.requiredIds) do
			assert(Engine.ShopService.grantAugment(m, m.players[1], id))
		end
		local p=m.players[1]
		if #combo.requiredIds==1 then assert(p.growth==combo.requiredIds[1])
		elseif combo.tier==1 then assert(p.links[combo.id] and not p.combos[combo.id])
		else assert(p.combos[combo.id],combo.id) end
	end)
	assert(m.winner)
end
print("PASS", #C.combos, "collabs")
