-- Deterministic scenarios against the production rules and command path.
local C = require("../src/shared/Catalog")
local Rules = require("../src/shared/Rules")
local Engine = require("../src/server/Engine")(C, Rules)
local Shop = Engine.ShopService
local Pool = Engine.TilePool
local function grant(m, p, ids)
	for _, id in ipairs(ids or {}) do
		assert(Shop.grantAugment(m, p, id))
	end
end
local function fresh(ids, enemy, n, seed)
	local m = Engine.new(seed or 5118, 0, n or 2)
	local p, q = m.players[1], m.players[2]
	grant(m, p, ids)
	grant(m, q, enemy)
	m:startRound(0)
	return m, p, q
end
local function check(m)
	local seen = {}
	local count = 0
	local function put(ids)
		for _, id in ipairs(ids or {}) do
			local t = m.tiles[id]
			assert(t and t.id == id and not seen[id], "Duplicate or invalid physical tile " .. tostring(id))
			if t.joker then
				assert(t.c == 0 and t.n == 0)
			else
				assert(t.c >= 1 and t.c <= 4 and t.n >= 1 and t.n <= 13)
			end
			seen[id] = true
			count += 1
		end
	end
	put(m.pile)
	for _, g in ipairs(m.board) do
		put(g.ids)
	end
	for _, p in ipairs(m.players) do
		put(p.hand)
		put(p.pendingDrawPick)
		for id, turns in pairs(p.seals) do
			assert((turns==1 or turns==2) and table.find(p.hand,id), "Stale hand seal")
		end
		local meta = p.pendingDrawPickMeta
		if meta and meta.replaceHandId then
			assert(table.find(p.hand, meta.replaceHandId))
		end
		assert(p.gold >= 0 and p.gold <= C.maxGold and #p.build <= C.limit)
		assert(#p.hand > 0 or m.phase ~= "turn")
	end
	assert(count == 106, "Missing tiles " .. count)
end
local function send(m, seat, data, now)
	local err = m:command(seat, data, now or 1)
	assert(not err, (data.id or data.op) .. " " .. tostring(err))
	check(m)
end
local function refuse(m, seat, data)
	assert(m:command(seat, data, 1) ~= nil, "Unexpected success " .. (data.id or data.op))
	check(m)
end
local function set(m, p, index, n, c)
	local id = p.hand[index]
	assert(Pool.convertTile(m.tiles, id, n, c, n == 0))
	return id
end
return { C = C, Rules = Rules, Engine = Engine, grant = grant, fresh = fresh, check = check,
	send = send, refuse = refuse, set = set }
