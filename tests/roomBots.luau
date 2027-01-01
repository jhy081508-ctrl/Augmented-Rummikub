-- Run the production bot controller against the real command path, without
-- replacing opponents with test solvers. The lobby itself still requires a host.
local C = require("../src/shared/Catalog")
local Rules = require("../src/shared/Rules")
local Engine = require("../src/server/Engine")(C, Rules)
local Bots = require("../src/server/RoomBots")
local suggest = require("../src/server/Suggest")(Rules.MeldValidator)
local n = tonumber((...)) or 12
local turns, plays, purchases, combos, stamps = 0, 0, 0, 0, 0
local function audit(m)
	local seen, count = {}, 0
	local function put(ids)
		for _, id in ipairs(ids or {}) do
			assert(not seen[id] and m.tiles[id], "tile duplicated or missing")
			if not m.tiles[id].special then count += 1 end
			seen[id] = true
		end
	end
	put(m.pile)
	for _, g in ipairs(m.board) do
		put(g.ids)
	end
	for _, p in ipairs(m.players) do
		put(p.hand)
		put(p.pendingDrawPick)
		assert(#p.build <= C.limit and p.gold >= 0 and p.gold <= C.maxGold)
	end
	assert(count == 106, count)
end

-- Give the bot a dead rack. The skill must be accepted by the production
-- command handler and the resulting set or run must actually be playable.
local threeColors = { { 3, 1 }, { 6, 2 }, { 10, 3 } }
local cases = {
	{ "A019", threeColors },
	{ "A075", threeColors },
	{ "A077", threeColors },
	{ "A076", { { 3, 1 }, { 4, 2 }, { 5, 3 } } },
	{ "A109", { { 3, 1 }, { 5, 1 }, { 10, 1 } } },
	{ "A125", { { 3, 1 }, { 5, 1 }, { 4, 2 }, { 10, 1 } } },
	{ "A126", { { 9, 1 }, { 11, 1 }, { 4, 1 } } },
	{ "A128", { { 2, 1 }, { 3, 1 }, { 13, 1 } } },
	{ "A149", { { 4, 1 }, { 6, 1 }, { 13, 2 } } },
	{ "A127", { { 2, 1 }, { 12, 2 }, { 5, 1 } }, true },
	{ "A074", threeColors, true },
	{ "A123", threeColors, true },
	{ "A103", threeColors, true },
}
for _, entry in ipairs(cases) do
	local id, faces, draw = table.unpack(entry)
	local m = Engine.new(781, 0, 2)
	local p = m.players[1]
	assert(Engine.ShopService.grantAugment(m, p, id))
	m:startRound(0)
	while #p.hand > #faces do
		table.insert(m.pile, table.remove(p.hand))
	end
	for index, face in ipairs(faces) do
		assert(Engine.TilePool.convertTile(m.tiles, p.hand[index], face[1], face[2], false))
	end
	Engine.MatchState.snapshotTurnStart(m, p)
	local room = { match = m, seats = { { bot = true }, {} }, botState = {} }
	assert(not Bots.tick(room, 0, Engine, suggest))
	assert(Bots.tick(room, 2, Engine, suggest) and p.roundUses[id] == 1, id .. " not used")
	audit(m)
	if not draw then
		assert(Bots.tick(room, 3, Engine, suggest) and #m.board > 0, id .. " failed to submit")
		audit(m)
	elseif p.pendingDrawPick then
		assert(Bots.tick(room, 3, Engine, suggest) and not p.pendingDrawPick, id .. " did not pick")
		audit(m)
	end
end
print("PASS", #cases, "bot conversion and draw choices")

for size = 2, 4 do
	for seed = 1, n do
		local m = Engine.new(271 * seed + size, 0, size)
		local room = { match = m, seats = {}, botState = {} }
		for i = 1, size do
			room.seats[i] = { bot = true, botId = i }
		end
		local now, last, accepted = 0, 0, 0
		local picks, buys = 0, 0
		local command = m.command
		function m:command(seat, action, at)
			local err = command(self, seat, action, at)
			if not err then
				accepted += 1
				if action.op == "play" then
					plays += 1
				end
				if action.op == "order" then
					stamps += 1
				end
				if action.op == "pick" then
					picks += 1
				end
				if action.op == "buy" or action.op == "order" then
					buys += 1
				end
			elseif action.op ~= "use" and action.op ~= "play" and action.op ~= "claimFree" then
				error(action.op .. " rejected · " .. err)
			end
			return err
		end
		while m.phase ~= "over" do
			now += 0.75
			local count = accepted
			assert(
				now < 6000 and now - last < 12,
				string.format("stalled size=%d seed=%d phase=%s", size, seed, m.phase)
			)
			if not m:tick(now) and Bots.tick(room, now, Engine, suggest) then
				assert(accepted == count + 1, "one accepted command per tick")
				last = now
			end
			if m.phase == "turn" or m.phase == "over" then
				audit(m)
			end
		end
		assert(m.winner and picks >= size * 2)
		assert(m.players[m.winner].vp >= C.target or m.round == C.maxRounds or m.players[m.winner].combos.C040)
		turns += m.stats.turns
		purchases += buys
		for _, p in ipairs(m.players) do
			combos += #p.comboIds
		end
	end
end
assert(plays > 0 and purchases > 0 and combos > 0 and stamps > 0)
print(
	"PASS rooms",
	n * 3,
	"turns",
	turns,
	"plays",
	plays,
	"purchases",
	purchases,
	"direct orders",
	stamps,
	"final combos",
	combos
)

-- Force every winning line through the sealed tile. A bot must draw for
-- two personal turns, then play the same group when that exact ID unlocks.
do
	local m = Engine.new(4709,0,2)
	m:startRound(0)
	local p = m.players[1]
	while #p.hand>3 do table.insert(m.pile,table.remove(p.hand)) end
	for i,id in ipairs(p.hand) do assert(Engine.TilePool.convertTile(m.tiles,id,8,i,false)) end
	local locked = p.hand[2]
	p.seals[locked] = 2
	Engine.MatchState.snapshotTurnStart(m,p)
	local room = { match=m, seats={{bot=true},{}}, botState={} }
	for i=1,3 do
		local now = i*5
		assert(not Bots.tick(room,now,Engine,suggest))
		assert(Bots.tick(room,now+2,Engine,suggest))
		audit(m)
		if i<3 then
			assert(#m.board==0 and #p.hand==4 and (p.seals[locked] or 0)==2-i)
			assert(m.active==2)
			table.insert(m.pile,table.remove(p.hand))
			assert(m:command(2,{op="draw"},now+3)==nil)
		else
			assert(#m.board==1 and table.find(m.board[1].ids,locked) and m.results[1].seat==1)
		end
	end
end
print("PASS bot respects sealed groups and plays after release")
