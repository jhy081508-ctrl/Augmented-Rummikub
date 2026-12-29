-- Clock effects only mark a future seat. They cannot change the running
-- player's timer, extend a round, or submit / draw on another player's behalf.
local State = require("./MatchState")
local Prism = require("./Prism")
local TimeControl = {}

local function mark(player, source, caster, seconds)
	if player.combos.C058 or player.combos.C053 or player.timeMark or player.clockGuard then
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
		if (p.roundUses.turns or 0)<3 then return end
		id, skill, seconds, special = "C038", "A060", m.C.flashTurnSeconds, true
	elseif p.links.C038 and not p.roundUses.linkTime then
		id, skill, seconds = "linkTime", "A053", m.C.timeSkills.A053.seconds
	else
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
	local marked = mark(q, id, p.seat, seconds)
	local affected = if marked then 1 else 0
	if id == "C038" then
		for _, other in ipairs(m.players) do
			if other ~= p and other ~= q and mark(other, id, p.seat, seconds) then
				affected += 1
			end
		end
	end
	if affected == 0 then
		return
	end
	State.recordUsed(p, id)
	if id == "linkTime" then
		-- Spend the pair instead of double-marking with both ingredients.
		for _, part in ipairs({ "A053", "A054" }) do
			if p.owned[part] then State.recordUsed(p, part) end
		end
		id, skill = "link:C038", nil
	end
	if m.round == 1 then
		p.stats.round1Triggers += 1
	end
	local credits = if special then State.grantReturn(m, p, 2, id, true) else 0
	local effects = {}
	if id == "C038" then
		table.insert(effects, "상대 " .. affected .. "명 · 다음 턴 " .. seconds .. "초")
	else
		table.insert(
			effects,
			target .. "번 " .. (if seconds == 0 then "다음 턴 봉인" else "다음 턴 " .. seconds .. "초")
		)
	end
	if credits > 0 then
		table.insert(effects, "반납 +" .. credits)
	end
	State.emitAugment(m, if special then "combo" else "time", id, {
		seat = p.seat,
		to = if marked and id ~= "C038" then target else nil,
		skill = skill,
		seconds = seconds,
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
		State.endEclipseTurn(p)
		State.logHistory(m, seat .. "번 · 이번 차례 봉인")
	end
	return seat
end

function TimeControl.start(m, p)
	local markInfo = p.timeMark
	p.timeMark = nil
	m.flashCaster = if markInfo and markInfo.source == "C038" then markInfo.caster else nil
	-- A marked seat must receive one full ordinary turn before any new mark.
	p.clockGuard = markInfo ~= nil
	m.turnDuration = if markInfo then math.min(m.C.turnSeconds, markInfo.seconds) else m.C.turnSeconds
	return m.turnDuration
end

-- Only a server timeout pays out. A fast valid play, a voluntary draw,
-- a normal shortened turn or a disconnect cannot grant this bonus.
function TimeControl.timeout(m)
	local caster = m.flashCaster and m.players[m.flashCaster]
	m.flashCaster = nil
	if not caster or caster.seat == m.active then return end
	caster.pendingFreeConvert += 1
	local granted = State.grantReturn(m, caster, 1, "C038", true)
	local note = "시간 회수 · 자유 변환 +1" .. (if granted > 0 then " · 반납 +1" else "")
	State.emitAugment(m, "effect", "C038", { seat = caster.seat, to = m.active, text = note })
	State.logHistory(m, caster.seat .. "번 " .. note)
	-- The once-per-round mark is consumed when each victim starts their turn.
	-- A guard, voluntary draw, disconnect, or successful play breaks unanimity.
	caster.flashMisses += 1
	if caster.flashMisses == #m.players - 1 then
		Prism.claim(m, caster, "C038", "시간 정지 · 전원 1초 초과")
	end
end

return TimeControl
