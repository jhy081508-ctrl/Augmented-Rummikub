-- RUMMY CHAOS AttackResolver: exact §4.3 & §4.4 focus-fire, defense order, caps, reflect, echo, contagion.
-- Zero Roblox globals.

local MatchState = require("./MatchState")

local Prism = require("./Prism")
local AttackResolver = {}

local function pickOtherOpponent(m, attackerSeat, excludedSeat)
	local best = nil
	for _, p in ipairs(m.players) do
		if p.seat ~= attackerSeat and p.seat ~= excludedSeat then
			if not best then
				best = p
			elseif p.vp ~= best.vp then
				if p.vp > best.vp then best = p end
			elseif #p.hand ~= #best.hand then
				if #p.hand < #best.hand then best = p end
			elseif MatchState.roundOrderOffset(m, p.seat) < MatchState.roundOrderOffset(m, best.seat) then
				best = p
			end
		end
	end
	return if best then best.seat else nil
end

local function rewardGoldArmor(m, target)
	if MatchState.hasAugment(target, "A110") and (target.goldArmorGain or 0) < 6 then
		local g = math.min(3, 6 - (target.goldArmorGain or 0))
		target.goldArmorGain = (target.goldArmorGain or 0) + g
		MatchState.addGold(m, target, g)
		if m.round == 1 then target.stats.round1Triggers += 1 end
		MatchState.emitAugment(m, "gold", "A110", { seat = target.seat, amount = g, text = "황금 갑옷 +" .. g .. "G" })
	end
end

-- Only the dedicated cut-ins track exact hit tiles or need a zero-hit cue.
local tracked = { A160 = true, A163 = true, A166 = true, C051 = true, C052 = true, C053 = true }

-- opts.unbound ignores focus-fire and the per-cycle cap, opts.pierce also ignores defenses.
-- Returns actual number of tiles added to targetSeat.
function AttackResolver.resolve(m:MatchState.RoundState, attackerSeat, targetSeat, rawAmount, opts)
	opts = opts or {}
	local attacker = m.players[attackerSeat]
	local target = m.players[targetSeat]
	if not attacker or not target or rawAmount <= 0 then
		return 0
	end
	local isDerived = opts.isDerived == true
	local amount = rawAmount
	local wardEvent

	-- A002 추격자: 선두 대상 첫 공격 +1, 판 1회 (before defense).
	if not isDerived and MatchState.hasAugment(attacker, "A002") and (attacker.roundUses.A002 or 0) < 1 then
		local leader = MatchState.defaultTarget(m, attackerSeat)
		if targetSeat == leader then
			amount += 1
			MatchState.recordUsed(attacker, "A002")
			if m.round == 1 then attacker.stats.round1Triggers += 1 end
			MatchState.emitAugment(m, "effect", "A002", { seat = attackerSeat, text = "선두 공격 +1" })
		end
	end

	-- A164: until its caster's next base submission, direct attacks cannot be blocked or bounced.
	local pierce = opts.pierce
	if not isDerived and attacker.domain then
		amount += 1
		pierce = true
	end

	local function emitAttackTrigger()
		if not isDerived and opts.sourceId then
			MatchState.emitAugment(m, "trigger", opts.sourceId, {
				seat = attackerSeat,
				to = targetSeat,
				amount = rawAmount,
				text = "공격 발동! (+" .. tostring(rawAmount) .. "장 시도)",
			})
		end
	end

	-- 1) C034 신성한 방벽: immune to every attack.
	if MatchState.hasCollab(target, "C034") then
		emitAttackTrigger()
		if not isDerived and attacker ~= target then
			MatchState.recordUsed(target, "C034")
			if target.roundUses.C034 >= 2 then
				Prism.claim(m, target, "C034", "신성한 방벽 · 두 번째 공격 봉쇄")
			end
		end
		MatchState.emitAugment(m, "block", "C034", {
			seat = targetSeat, text = "직접 공격 봉쇄 " .. (target.roundUses.C034 or 0) .. "/2",
		})
		rewardGoldArmor(m, target)
		return 0
	end

	-- The first avoidable direct strike slips past. Piercing attacks, echoes
	-- and a second strike do not consume or repeat this response.
	if target.combos.C053 and attacker ~= target and amount > 0 and not isDerived
		and not pierce and not target.roundUses.instinct then
		MatchState.recordUsed(target, "instinct")
		emitAttackTrigger()
		target.ki, target.limitBreak = 3, true
		local changed = {}
		if not target.roundUses.A171 then
			MatchState.recordUsed(target, "A171")
			changed = m.TilePool.jokerizeRandom(m.tiles, MatchState.playableHand(target), 2, m.rng)
		end
		local ev = { seat = targetSeat, fx = "charge", dodge = amount, jokers = #changed,
			text = "회피 " .. amount .. "장 · 기 완전 충전" }
		MatchState.anchor(ev, targetSeat, changed)
		MatchState.emitAugment(m, "combo", "C053", ev)
		return 0
	end

	-- 2) Focus-fire limit per round cycle: 1st normal, 2nd ceil(n/2), 3rd+ immune.
	-- Blocked attempts STILL increment the attempt counter!
	target.attackAttemptsInCycle += 1
	if not opts.unbound then
		local attempt = target.attackAttemptsInCycle
		if attempt >= 3 then
			emitAttackTrigger()
			MatchState.addEvent(m, "block", { seat = targetSeat, source = "focus", text = "집중 공격 면역!" })
			return 0
		end
		if attempt == 2 then
			amount = math.ceil(amount / 2)
		end
	end

	if not pierce then
		-- 3) A041 보호막 before A047 절대 방패.
		-- Pair shields do not require either underlying active augment.
		if not isDerived and (target.roundUses.linkShield or 0) < (target.linkShields or 0) then
			MatchState.recordUsed(target, "linkShield")
			emitAttackTrigger()
			MatchState.addEvent(m, "block", { seat = targetSeat, text = "연계 방어!" })
			rewardGoldArmor(m, target)
			return 0
		end
		if MatchState.hasAugment(target, "A041") and not target.roundUses.A041 then
			MatchState.recordUsed(target, "A041")
			if m.round == 1 then target.stats.round1Triggers += 1 end
			emitAttackTrigger()
			MatchState.emitAugment(m, "block", "A041", { seat = targetSeat, text = "보호막!" })
			rewardGoldArmor(m, target)
			return 0
		end
		if MatchState.hasAugment(target, "A047") then
			if (target.roundUses.A047 or 0) < 2 then
				MatchState.recordUsed(target, "A047")
				if m.round == 1 then target.stats.round1Triggers += 1 end
				emitAttackTrigger()
				MatchState.emitAugment(m, "block", "A047", { seat = targetSeat, text = "절대 방패!" })
				rewardGoldArmor(m, target)
				return 0
			end
		end

		-- Resolve the actual return before granting a counter victory. A shield,
		-- immunity or an exhausted pile can still reduce the reflected hit to zero.
		if not isDerived and amount > 0 and attacker ~= target then
			local pair = target.links.C025
			local full = target.combos.C025
			local mirror
			if MatchState.hasAugment(target, "A050") and not target.roundUses.A050 then
				mirror = "A050"
			elseif (pair or MatchState.hasAugment(target, "A043"))
				and (target.roundUses.A043 or 0) < (if full then 4 else 1) then
				mirror = "A043"
			end
			if mirror then
				MatchState.recordUsed(target, mirror)
				if m.round == 1 then target.stats.round1Triggers += 1 end
				local back = if full or mirror == "A050" then amount * 2 else amount
				if pair and not target.roundUses.linkMirror then
					MatchState.recordUsed(target, "linkMirror")
					back += 2
				end
				emitAttackTrigger()
				rewardGoldArmor(m, target)
				local source = if mirror == "A043" and not MatchState.hasAugment(target, mirror) then "link:C025" else mirror
				local dealt = AttackResolver.resolve(m, targetSeat, attackerSeat, back, {
					sourceId = source, isDerived = true, isTranscendent = mirror == "A050", unbound = full,
				})
				MatchState.emitAugment(m, "reflect", if full then "C025" else source, {
					seat = targetSeat, to = attackerSeat, amount = dealt, text = "반사 +" .. dealt .. "장",
				})
				if full and dealt > 0 then
					Prism.claim(m, target, "C025", "반사 " .. dealt .. "장 적중")
				end
				return 0
			end
		end

		-- One stamped tile travels back as a derived attack. It cannot bounce indefinitely.
		if target.returnStamp and not isDerived and amount > 0 then
			target.returnStamp = false
			amount -= 1
			MatchState.emitAugment(m, "reflect", "A045", { seat=targetSeat, to=attackerSeat, amount=1, text="한 장 반송!" })
			rewardGoldArmor(m, target)
			AttackResolver.resolve(m, targetSeat, attackerSeat, 1, { sourceId="A045", isDerived=true })
		end
		-- 5) A042 철벽: -1 tile.
		if MatchState.hasAugment(target, "A042") then
			amount = math.max(0, amount - 1)
			MatchState.emitAugment(m, "block", "A042", { seat = targetSeat, text = "피해 -1" })
		end
		if amount > 0 and #target.hand >= 10 and target.owned.A134 and (target.roundUses.A134 or 0) < 2 then
			amount -= 1
			MatchState.recordUsed(target, "A134")
			MatchState.emitAugment(m, "block", "A134", {seat=targetSeat, text="피해 -1"})
		end
		if amount > 0 and target.guarding then
			target.guarding = false
			amount = math.max(0, amount - 2)
			MatchState.emitAugment(m, "block", "A136", {seat=targetSeat, text="경비 방어"})
		end
		if amount > 0 and MatchState.hasAugment(target, "A162") and (target.roundUses.A162 or 0) < 3 then
			MatchState.recordUsed(target, "A162")
			local incoming = amount
			amount = math.floor(amount / 2)
			wardEvent = {
				seat = targetSeat, incomingSeat = attackerSeat, incomingSource = opts.sourceId,
				before = incoming, after = amount, text = if amount == 0 then "닿지 않는다!" else "피해 절반",
			}
			MatchState.emitAugment(m, "block", "A162", wardEvent)
		end
		-- 6) A049 불굴: hand 1~3 tiles -> ceil(amount / 2).
		if MatchState.hasAugment(target, "A049") and #target.hand >= 1 and #target.hand <= 3 then
			amount = math.ceil(amount / 2)
			MatchState.emitAugment(m, "block", "A049", { seat = targetSeat, text = "절반 감소" })
		end
	end

	-- 7) Round cap (6 normal, 8 if transcendent attack involved) & pile limit.
	if opts.isTranscendent then
		target.hadTranscendentInCycle = true
	end
	local cap = if target.hadTranscendentInCycle then m.C.attackCapTranscendent else m.C.attackCapNormal
	local room = if opts.unbound then amount else math.max(0, cap - target.attackAddedInCycle)
	local actual = math.min(amount, room, #m.pile)
	if actual <= 0 then
		if tracked[opts.sourceId] then emitAttackTrigger() end
		return 0
	end

	-- One targeted duplicate per defender per cycle, taken from the real pile.
	-- Resolve after reflection, mitigation and caps. Never reveal the matched face.
	local duplicate
	if not target.duplicateHit then
		local faces = {}
		for _,id in ipairs(target.hand) do
			local t = m.tiles[id]
			if not t.joker then faces[t.c*16+t.n] = true end
		end
		for i=#m.pile,1,-1 do
			local t = m.tiles[m.pile[i]]
			if not t.joker and faces[t.c*16+t.n] then
				duplicate = table.remove(m.pile,i)
				target.duplicateHit = true
				break
			end
		end
	end
	-- Preserve jokers for voluntary draws while any ordinary tiles remain.
	local drawn = {}
	for i=#m.pile,1,-1 do
		if #drawn + (if duplicate then 1 else 0) >= actual then break end
		if not m.tiles[m.pile[i]].joker then table.insert(drawn,table.remove(m.pile,i)) end
	end
	while #drawn + (if duplicate then 1 else 0) < actual do table.insert(drawn,table.remove(m.pile)) end
	if duplicate then table.insert(drawn,1,duplicate) end
	for _, id in ipairs(drawn) do
		table.insert(target.hand, id)
		if opts.sealTurns then target.seals[id] = opts.sealTurns end
	end
	target.lastAttackAddedIds = table.clone(drawn)
	target.attackAddedInCycle += actual
	target.stats.attackTilesTaken += actual
	attacker.stats.attacksDealt += 1
	attacker.stats.attackTilesDealt += actual

	local hit = {
		from = attackerSeat,
		seat = targetSeat,
		amount = actual,
		sealTurns = opts.sealTurns,
		source = opts.sourceId or "attack",
		duplicate = duplicate ~= nil,
		text = string.format(if duplicate then "중복패 적중 +%d장" else "공격 +%d장", actual),
	}
	if wardEvent then MatchState.anchor(wardEvent, targetSeat, drawn) end
	if tracked[opts.sourceId] then
		MatchState.anchor(hit, targetSeat, drawn)
		hit.power = rawAmount
	end
	MatchState.addEvent(m, "attack", hit)

	-- 8) Post-hit effects (only if actual >= 1).
	target.attackedSinceLastTurn = true

	-- A160: soldiers stay for the whole match. A full army does not bank extra progress.
	if MatchState.hasAugment(attacker, "A160") then
		local slots = if MatchState.hasCollab(attacker, "C052") then 0 else 3
		if attacker.soldiers < slots then
			attacker.soldierAcc += actual
			local joined = math.min(slots - attacker.soldiers, attacker.soldierAcc // 4)
			if joined > 0 then
				attacker.soldiers += joined
				attacker.soldierAcc = if attacker.soldiers == slots then 0 else attacker.soldierAcc % 4
				local ev = {
					seat = attackerSeat, to = targetSeat, joined = joined, soldiers = attacker.soldiers,
					text = "그림자 병사 " .. attacker.soldiers .. "명",
				}
				MatchState.anchor(ev, targetSeat, drawn)
				MatchState.emitAugment(m, "effect", "A160", ev)
			end
		end
	end
	-- A171: the hit that fills the gauge can itself become a joker.
	if MatchState.hasAugment(target, "A171") and not target.roundUses.A171 then
		target.rage = math.min(5, target.rage + actual)
		if target.rage == 5 then
			MatchState.recordUsed(target, "A171")
			local changed = m.TilePool.jokerizeRandom(m.tiles, MatchState.playableHand(target), 2, m.rng)
			local count = #changed
			MatchState.emitAugment(m, "joker", "A171", { seat = targetSeat, count = count, text = "분노 폭발! 조커 +" .. count })
			if MatchState.hasCollab(target, "C053") then
				target.ki, target.limitBreak = 3, true
				local ev = { seat = targetSeat, fx = "charge", text = "기 완전 충전!" }
				MatchState.anchor(ev, targetSeat, changed)
				MatchState.emitAugment(m, "combo", "C053", ev)
			end
		end
	end

	if duplicate and not target.seals[duplicate] and target.owned.A148 and not target.roundUses.A148 then
		MatchState.recordUsed(target,"A148")
		m.TilePool.convertTile(m.tiles,duplicate,0,0,true)
		MatchState.emitAugment(m,"joker","A148",{seat=targetSeat,count=1,text="중복패를 삼켰다! 조커 +1"})
	end
	if actual >= 3 and not opts.sealTurns and target.owned.A133 and not target.roundUses.A133
		and #m.TilePool.jokerizeRandom(m.tiles, drawn, 1, m.rng) > 0 then
		MatchState.recordUsed(target, "A133")
		MatchState.emitAugment(m, "joker", "A133", {seat=targetSeat, text="공격 패가 조커로 변신"})
	end
	if #target.hand >= 15 and target.owned.A135 and not target.roundUses.A135
		and MatchState.grantReturn(m, target, 2, "A135") > 0 then
		MatchState.recordUsed(target, "A135")
	end
	if actual > 0 and not isDerived then rewardGoldArmor(m, target) end
	-- A048 흡수: +1G per tile taken, max 4G per round.
	if MatchState.hasAugment(target, "A048") and target.absorbGold < 4 then
		local gain = math.min(actual, 4 - target.absorbGold)
		target.absorbGold += gain
		MatchState.addGold(m, target, gain)
		if m.round == 1 then target.stats.round1Triggers += 1 end
		MatchState.addEvent(m, "gold", { seat = targetSeat, source = "A048", amount = gain, text = "흡수 +" .. gain .. "G" })
	end

	-- A044 복수심: mark pending for next base turn commit (max 2/round).
	if MatchState.hasAugment(target, "A044") and (target.roundUses.A044 or 0) < 2 then
		target.vengeancePending = true
	end

	-- A046 역습: single non-derived hit >= 3 actual tiles -> attacker +2 (1/cycle).
	if not isDerived and actual >= 3 and MatchState.hasAugment(target, "A046") and not target.counteredInCycle then
		target.counteredInCycle = true
		if m.round == 1 then target.stats.round1Triggers += 1 end
		MatchState.addEvent(m, "attack", { from = targetSeat, seat = attackerSeat, source = "A046", amount = 2, text = "역습!" })
		AttackResolver.resolve(m, targetSeat, attackerSeat, 2, {
			sourceId = "A046",
			isDerived = true,
		})
	end

	-- Attacker A107 소매치기: attack hit >= 1 -> steal up to 2G, 1/turn.
	if not isDerived and actual >= 1 and MatchState.hasAugment(attacker, "A107") and attacker.lastStealTurn ~= m.turnId and target.gold > 0 then
		local stolen = math.min(2, target.gold)
		target.gold -= stolen
		MatchState.addGold(m, attacker, stolen)
		attacker.lastStealTurn = m.turnId
		if m.round == 1 then attacker.stats.round1Triggers += 1 end
		MatchState.emitAugment(m, "gold", "A107", { seat = attackerSeat, from = targetSeat, amount = stolen, text = "소매치기 +" .. stolen .. "G" })
	end

	-- Attacker A008 전염성 폭탄: first successful single-target attack in round -> same actual to another opponent.
	if not isDerived and opts.isSingleTarget and opts.allowContagion ~= false
		and MatchState.hasAugment(attacker, "A008") and (attacker.roundUses.A008 or 0) < 1
	then
		local other = pickOtherOpponent(m, attackerSeat, targetSeat)
		if other then
			MatchState.recordUsed(attacker, "A008")
			if m.round == 1 then attacker.stats.round1Triggers += 1 end
			AttackResolver.resolve(m, attackerSeat, other, actual, {
				sourceId = "A008",
				isDerived = true,
			})
		end
	end

	-- Attacker A096 메아리: first successful single-target commit-triggered attack -> repeat the actual damage.
	if not isDerived and opts.fromCommit and opts.isSingleTarget and opts.allowEcho ~= false
		and MatchState.hasAugment(attacker, "A096") and (attacker.roundUses.A096 or 0) < 1
	then
		MatchState.recordUsed(attacker, "A096")
		if m.round == 1 then attacker.stats.round1Triggers += 1 end
		AttackResolver.resolve(m, attackerSeat, targetSeat, actual, {
			sourceId = "A096", isDerived = true,
		})
	end

	return actual
end

return AttackResolver
