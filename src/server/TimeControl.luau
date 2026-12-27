-- Clock effects only mark a future seat. They cannot change the running
-- player's timer, extend a round, or submit / draw on another player's behalf.
local State = require("./MatchState")
local TimeControl = {}

local function mark(player, source, caster, seconds)
	if player.timeMark or player.clockGuard then
		return false
	end
	-- A seat can lose its turn only once in the entire round.
	if seconds == 0 and player.skippedOnce then
		return false
	end
	player.timeMark = { source = source, caster = caster, seconds = seconds }
	return true
end

function TimeControl.commit(m, p, stats)
	local count = stats.placedCount or stats.usedCount
	if #p.hand == 0 or count < 3 then
		return
	end
	local target = State.getTarget(m, p.seat)
	local q = m.players[target]
	if not q then
		return
	end
	local id, skill, seconds
	local special = false
	-- Combined clock techniques replace their component triggers. The
	-- entire build can put at most one mark on any seat per submission.
	if p.combos.C038 then
		id, skill, seconds, special = "C038", "A060", 0, true
	elseif p.combos.C026 and count >= 4 then
		id, skill, seconds, special = "C026", "A059", 0, true
	elseif not p.combos.C026 then
		for _, candidate in ipairs({ "A060", "A059", "A053", "A054" }) do
			local rule = m.C.timeSkills[candidate]
			if
				State.hasAugment(p, candidate)
				and not p.roundUses[candidate]
				and count >= rule.count
				and (not rule.meld or (stats[rule.meld] or 0) >= rule.count)
			then
				id, skill, seconds = candidate, candidate, rule.seconds
				break
			end
		end
	end
	if not id or p.roundUses[id] then
		return
	end
	local sealed = mark(q, id, p.seat, seconds)
	local slowed = 0
	if id == "C038" then
		for _, other in ipairs(m.players) do
			if other ~= p and other ~= q and mark(other, id, p.seat, 20) then
				slowed += 1
			end
		end
	end
	if not sealed and slowed == 0 then
		return
	end
	State.recordUsed(p, id)
	if m.round == 1 then
		p.stats.round1Triggers += 1
	end
	local credits = if special then State.grantReturn(m, p, 2, id, true) else 0
	local effects = {}
	if sealed then
		table.insert(
			effects,
			target .. "번 " .. (if seconds == 0 then "다음 턴 봉인" else "다음 턴 " .. seconds .. "초")
		)
	end
	if slowed > 0 then
		table.insert(effects, "다른 " .. slowed .. "명 20초")
	end
	if credits > 0 then
		table.insert(effects, "반납 +" .. credits)
	end
	State.emitAugment(m, if special then "combo" else "time", id, {
		seat = p.seat,
		to = if sealed then target else nil,
		skill = skill,
		seconds = if sealed then seconds else 20,
		text = table.concat(effects, " · "),
	})
end

-- A skipped seat counts towards attack-cycle resets. It never counts as
-- a pass, a missed play, an income trigger, a timeout or a turn start.
function TimeControl.nextSeat(m)
	local seat = m.active
	for _ = 1, #m.players do
		m.baseTurnsInCycle += 1
		if m.baseTurnsInCycle >= #m.players then
			State.resetCycleCounters(m)
		end
		seat = seat % #m.players + 1
		local p = m.players[seat]
		local markInfo = p.timeMark
		if not markInfo or markInfo.seconds ~= 0 then
			return seat
		end
		p.timeMark, p.clockGuard, p.skippedOnce = nil, true, true
		State.logHistory(m, seat .. "번 · 이번 차례 봉인")
	end
	return seat
end

function TimeControl.start(m, p)
	local markInfo = p.timeMark
	p.timeMark = nil
	-- A marked seat must receive one full ordinary turn before any new mark.
	p.clockGuard = markInfo ~= nil
	m.turnDuration = if markInfo then math.min(m.C.turnSeconds, markInfo.seconds) else m.C.turnSeconds
	return m.turnDuration
end

return TimeControl
