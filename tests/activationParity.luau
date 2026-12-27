-- Optional differential test. See docs/activation-vfx.md for the baseline export.
-- Both engines consume the same catalog, rules and deterministic commands.
-- Ignore presentation activity. Retired fields and 4.1 additions must be idle in these combat cases.
local C = require("../src/shared/Catalog")
local Rules = require("../src/shared/Rules")
-- The 4.0 engine reads these even with no extra-turn cards equipped.
local oldConfig = table.clone(C)
oldConfig.maxExtraPerRound, oldConfig.maxExtraSingularity, oldConfig.extraTurnSeconds = 3, 6, 30
local oldEngine = require("../tools/vfx-baseline/src/server/Engine")(oldConfig, Rules)
local newEngine = require("../src/server/Engine")(C, Rules)
local fields, snapshots, views, scenarios = 0, 0, 0, 0
local function same(a, b, name)
	if type(a) ~= "table" then
		fields += 1
		if a ~= b then
			error(name .. " mismatched " .. tostring(a) .. " vs " .. tostring(b))
		end
		return
	end
	assert(type(b) == "table", name .. " is missing")
	for k, v in pairs(a) do
		same(v, b[k], name .. "." .. tostring(k))
	end
	for k, v in pairs(b) do
		assert(a[k] ~= nil, name .. " unexpected " .. tostring(k))
	end
end
local function neutralClock(copy)
	assert(not copy.isExtraTurn and (copy.turnDuration or C.turnSeconds) == C.turnSeconds)
	copy.isExtraTurn, copy.turnDuration = nil, nil
	local players = {}
	for i, player in ipairs(copy.players) do
		local p = table.clone(player)
		assert((p.extraTurnsUsed or 0) == 0 and not p.vaultUsed and not p.timeMark and not p.clockGuard and not p.skippedOnce)
		assert((p.bonusOrders or 0) == 0 and (p.ordersLeft or 0) == 0 and not p.zeroRefund)
		p.extraTurnsUsed, p.vaultUsed, p.clockGuard, p.skippedOnce = nil, nil, nil, nil
		p.bonusOrders, p.ordersLeft, p.zeroRefund = nil, nil, nil
		players[i] = p
	end
	copy.players = players
end
local function normalized(m)
	local copy = table.clone(m)
	copy.C, copy.Rules, copy.TilePool, copy.rng, copy.events, copy.eventSeq = nil, nil, nil, nil, nil, nil
	neutralClock(copy)
	return copy
end
local function display(m, i)
	local v = m:view(i)
	v.events, v.eventSeq = nil, nil
	if v.vaultUsed ~= nil then assert(v.vaultUsed == (i == 0)) end
	v.vaultUsed = nil
	neutralClock(v)
	assert((v.ordersLeft or 0) == 0 and (not v.orders or not next(v.orders)))
	v.orders, v.ordersLeft = nil, nil
	for _, p in ipairs(v.players) do
		if p.notes then
			p.notes.C053 = nil
		end
	end
	return v
end
-- Model only the intentional 4.2 changes on the *expected* side. Compare
-- everything else, including every hidden tile and the next random result.
local function check(a, b, name)
	local expected = normalized(a)
	local dark = string.find(name, "C051 after", 1, true) ~= nil
	for i, p in ipairs(expected.players) do p.eclipsed = dark and i ~= 1 end
	if name == "C052 before" then expected.players[1].soldiers = 3 end
	if name == "C053 after 3" then
		expected.players[1].roundUses = table.clone(expected.players[1].roundUses)
		expected.players[1].roundUses.C053 = 1
		for i = 2, #a.players do expected.players[i].hadTranscendentInCycle = true end
	end
	same(expected, normalized(b), name)
	snapshots += 1
	for i = 0, #a.players do
		local view = display(a, i)
		if name == "C052 before" then view.players[1].notes.A160 = "병사 3명" end
		if name == "C053 after 1" or name == "C053 after 2" then
			assert(view.players[1].notes.A167 == "기 3/3")
			view.players[1].notes.A167 = "전원 방출 준비"
		end
		if dark and i > 1 then
			view.eclipsed, view.board = true, {}
			local handOnly = {}
			for _, tile in ipairs(view.visible) do
				if table.find(view.hand, tile.id) then table.insert(handOnly, tile) end
			end
			view.visible = handOnly
		end
		same(view, display(b, i), name .. "/view" .. i)
		views += 1
	end
end
local function fresh(Engine, seed, build, target, n)
	local m = Engine.new(seed, 0, n or 3)
	for seat, ids in ipairs({ build or {}, target or {} }) do
		for _, id in ipairs(ids) do
			assert(Engine.ShopService.grantAugment(m, m.players[seat], id))
		end
	end
	m:startRound(0)
	return m
end
local function cmd(m, n, t)
	local err = m:command(n, t, 1)
	assert(not err, tostring(err))
end
local function submit(m, n, both)
	local p, board = m.players[n], {}
	for i = 1, (if both then 2 else 1) do
		local ids = {}
		for suit = 1, 3 do
			local id = p.hand[3 * (i - 1) + suit]
			assert(m.TilePool.convertTile(m.tiles, id, if i == 1 then 5 else 9, suit, false))
			table.insert(ids, id)
		end
		table.insert(board, { ids = ids })
	end
	cmd(m, n, { op = "play", board = board })
end
local function reverse(m)
	cmd(m, 1, { op = "use", id = "A161", target = 2 })
end
local function reset(m, E)
	E.MatchState.resetCycleCounters(m)
end
local function attack(x, y, amount, options)
	return function(m, E)
		E.AttackResolver.resolve(m, x, y, amount, options)
	end
end
local function play(m)
	submit(m, 1)
end
local function playBoth(m)
	submit(m, 1, true)
end
for seq = 1, 32 do
	local seed = 5118 + (seq - 1) * 521
	local function run(name, build, target, n, steps)
		local a, b = fresh(oldEngine, seed, build, target, n), fresh(newEngine, seed, build, target, n)
		check(a, b, name .. " before")
		for j, fn in ipairs(steps) do
			fn(a, oldEngine)
			fn(b, newEngine)
			check(a, b, name .. " after " .. j)
		end
		assert(a.rng(2000) == b.rng(2000))
		scenarios += 1
	end
	run("A161", { "A161" }, {}, 3, { reverse })
	run("A161-block", { "A161" }, { "A117" }, 3, {
		function(m)
			m.players[1].pendingReturn = 3
		end,
		reverse,
	})
	run(
		"A162",
		{},
		{ "A162" },
		3,
		{
			attack(1, 2, 5, { sourceId = "A160" }),
			reset,
			attack(1, 2, 1, { sourceId = "A160" }),
			reset,
			attack(1, 2, 4, { sourceId = "A160" }),
			reset,
			attack(1, 2, 7, { sourceId = "A160" }),
		}
	)
	run(
		"A162-double",
		{},
		{ "A162" },
		3,
		{ attack(1, 2, 4, { sourceId = "A003" }), attack(3, 2, 2, { sourceId = "A160" }) }
	)
	run("A160", { "A160" }, {}, 3, { attack(1, 2, 4, {}), reset, play })
	run("A163", { "A163" }, { "A047", "A043" }, 2, { playBoth })
	run("A163-cap", { "A163" }, {}, 2, {
		function(m)
			m.players[2].attackAddedInCycle = 8
		end,
		playBoth,
	})
	run("A166", { "A166" }, {}, 2, {
		function(m)
			local id = m.players[1].hand[1]
			assert(m.TilePool.convertTile(m.tiles, id, 5, 1, false))
			cmd(m, 1, { op = "use", id = "A166", tile = id, target = 2 })
		end,
		function(m)
			cmd(m, 1, { op = "draw" })
		end,
		function(m)
			submit(m, 2)
		end,
	})
	run("C051", { "A161", "A162", "A163" }, {}, 4, { reverse, playBoth })
	run("C052", { "A159", "A160" }, {}, 4, { attack(1, 2, 24, { unbound = true }), reset, play })
	run("C053", { "A167", "A171" }, {}, 3, { attack(2, 1, 5, { unbound = true }), reset, play })
	run("plain", {}, {}, 3, { playBoth })
	run("unlock", { "A159" }, {}, 3, {
		function(m, E)
			assert(E.ShopService.grantAugment(m, m.players[1], "A160"))
		end,
	})
end
print("PASS", scenarios, "scenarios", snapshots, "server states", views, "individual views", fields, "leaf values")
