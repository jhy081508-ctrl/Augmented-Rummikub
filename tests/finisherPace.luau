-- Compare identical two-seat deals, swapping the seat with a complete build.
-- This checks pace under the shipped bot policy. It does not estimate PvP odds.
local fixture = require("./MatchFixture")
local Engine, C = fixture.Engine, fixture.C
local Bots = require("../src/server/RoomBots")
local suggest = require("../src/server/Suggest")(fixture.Rules.MeldValidator)
local repeats = tonumber((...)) or 24
assert(repeats > 0 and repeats % 1 == 0)

local function trial(seed, seat, id)
	local m = Engine.new(seed, 0, 2, { target = 1 })
	local owner = m.players[seat]
	if id ~= "control" then
		fixture.grant(m, owner, C.comboById[id].requiredIds)
		if id=="C053" or id=="C052" then
			owner.awakened=id
			owner.hunterXp=36
			owner.opened=8
			Engine.MatchState.recomputeCombos(m,owner)
		end
	end
	m:startRound(0)
	local room = { match = m, seats = { { bot = true, botId = 1 }, { bot = true, botId = 2 } }, botState = {} }
	local now, moves, blasts = 0, 0, 0
	local command = m.command
	function m:command(who, action, time)
		local cursor = self.eventSeq
		local err = command(self, who, action, time)
		if err then
			return err
		end
		if who == seat then
			if action.op == "play" then
				moves += 1
			end
			if id ~= "control" then
				for _, ev in ipairs(self.events) do
					if
						ev.seq > cursor
						and ev.source == id
						and (
							ev.kind == "combo"
							or ev.kind == "attack"
							or ev.kind == "theft"
							or ev.kind == "prism_win"
						)
					then
						blasts += 1
						break
					end
				end
			end
		end
		return nil
	end
	while m.phase == "turn" do
		now += 0.75
		assert(now < 540, id .. " stalled")
		if not m:tick(now) then
			Bots.tick(room, now, Engine, suggest)
		end
	end
	assert(m.phase == "over" and m.winner)
	fixture.check(m)
	return m.winner == seat, owner.roundUses.turns or 0, moves, owner.stats.attackTilesDealt, blasts
end

print("build", "wins", "games", "avg_owner_turns", "avg_plays", "avg_damage", "wins_by_2_turns", "avg_cast_commands")
for _, id in ipairs({ "control", "C038", "C051", "C052", "C053", "C055", "C056", "C057", "C058", "C059", "C060" }) do
	local wins, turns, moves, damage, fast, casts = 0, 0, 0, 0, 0, 0
	for i = 1, repeats do
		for seat = 1, 2 do
			local won, n, submitted, hits, bursts = trial(i * 701 + 103, seat, id)
			if won then
				wins += 1
				if n <= 2 then
					fast += 1
				end
			end
			turns += n
			moves += submitted
			damage += hits
			casts += bursts
		end
	end
	if id == "control" then
		assert(wins == repeats)
	end
	local function mean(n)
		return string.format("%.2f", n / (2 * repeats))
	end
	print(id, wins, 2 * repeats, mean(turns), mean(moves), mean(damage), fast, mean(casts))
end
