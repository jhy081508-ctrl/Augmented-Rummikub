-- Fixed deals and both seats, one round per game, no shop. This is a relative
-- stress test of selected opening powers, not an estimate of human win rates.
local C = require("../src/shared/Catalog")
local Rules = require("../src/shared/Rules")
local Bot = require("./BotRules")
local Engine = require("../src/server/Engine")(C, Rules)
local State = Engine.MatchState
local trials, seconds, family = ...
local samples = tonumber(trials) or 48
local step = tonumber(seconds) or 12
assert(samples > 0 and samples % 1 == 0 and step > 0 and step <= C.turnSeconds)
print("paired deals", samples, "seconds per step", step)
local ids = { "control", "A067", "A062", "A104", "A003", "A013", "A083", "A111", "A101", "A123", "A139", "P037", "C045", "C046",
	"A053", "A054", "A059", "A060", "P038", "C038" }
if family == "time" then
	ids = { "control", "A053", "A054", "A059", "A060", "P038", "C038" }
end
local function normals(m, p)
	local list = {}
	for _, id in ipairs(p.hand) do
		if not m.tiles[id].joker then
			table.insert(list, id)
		end
	end
	return list
end
local function play(seed, seat, trial)
	local m = Engine.new(seed, 0, 2, { target = 1 })
	local user = m.players[seat]
	if trial ~= "control" then
		local ids = if trial == "P037" then { "A013", "A015" }
			elseif trial == "P038" then { "A053", "A054" }
			elseif C.byId[trial] then { trial } else C.comboById[trial].requiredIds
		for _, id in ipairs(ids) do
			assert(Engine.ShopService.grantAugment(m, user, id))
		end
	end
	m:startRound(0)
	local now = 0
	local function act(p, action)
		assert(not m:command(p.seat, action, now))
	end
	local function choose(p)
		local idx = 1
		for i, id in ipairs(p.pendingDrawPick) do
			if m.tiles[id].joker then
				idx = i
				break
			end
		end
		act(p, { op = "pickDraw", pick = idx })
	end
	while m.phase == "turn" do
		now += step
		if m:tick(now) then
			continue
		end
		local p = m.players[m.active]
		for _, id in ipairs(p.build) do
			local def = C.byId[id]
			if def.kind == "passive" or p.roundUses[id] then
				continue
			end
			local list = normals(m, p)
			if #list < 2 or #m.pile < 2 then
				continue
			end
			if id == "A015" and #list == #p.hand then
				continue
			end
			if id == "A113" or id == "A116" then
				if #normals(m, m.players[3 - p.seat]) == 0 then
					continue
				end
			end
			-- Discard high tiles without seeing the opponent's hand.
			table.sort(list, function(a, b)
				if m.tiles[a].n == m.tiles[b].n then
					return a < b
				end
				return m.tiles[a].n > m.tiles[b].n
			end)
			act(p, { op = "use", id = id, target = 3 - p.seat, tile = list[1], tiles = { list[1], list[2] } })
			if p.pendingDrawPick then
				choose(p)
			end
		end
		if p.pendingReturn>0 and #p.hand>1 then
			local list=normals(m,p)
			local count=math.min(#list,#p.hand-1,p.pendingReturn)
			if count>0 then
				act(p,{op="returnChosen",tiles=table.move(list,1,count,1,{})})
			end
		end
		local layout = Bot.quick(if p.eclipsed then {} else m.board, p.hand, m.tiles, p.owned, p.combos, State.specialRemaining(m, p), p.seat)
		if layout then
			act(p, { op = "play", board = layout })
		else
			act(p, { op = "draw" })
			if p.pendingDrawPick then
				choose(p)
			end
		end
	end
	assert(m.phase == "over" and m.winner)
	return m.winner == seat,
		m.stats.turns,
		m.stats.roundTimeouts,
		user.stats.attackTilesDealt,
		user.roundUses[trial] ~= nil,
		#m.players[m.winner].hand == 0
end
print("trial", "wins", "games", "mean turns", "timeouts", "attack tiles", "round use recorded", "empty hand")
for _, trial in ipairs(ids) do
	local wins, turns, timeouts, attack, hits, clears = 0, 0, 0, 0, 0, 0
	for i = 1, samples do
		for seat = 1, 2 do
			local win, n, to, damage, activated, clear = play(i * 701 + 103, seat, trial)
			if win then
				wins += 1
			end
			turns += n
			timeouts += to
			attack += damage
			if activated then
				hits += 1
			end
			if clear then
				clears += 1
			end
		end
	end
	if trial == "control" then
		assert(wins == samples)
	end
	print(trial, wins, 2 * samples, string.format("%.2f", turns / (2 * samples)), timeouts, attack, hits, clears)
end
