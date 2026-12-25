-- RUMMY CHAOS v3.0 AttackResolver: exact §4.3 & §4.4 focus-fire, defense order, caps, reflect, echo, contagion.
-- Zero Roblox globals.

local MatchState = require("./MatchState")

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

-- Returns actual number of tiles added to targetSeat.
function AttackResolver.resolve(m, attackerSeat, targetSeat, rawAmount, opts)
	opts = opts or {}
	local attacker = m.players[attackerSeat]
	local target = m.players[targetSeat]
	if not attacker or not target or rawAmount <= 0 then
		return 0
	end
	local isDerived = opts.isDerived == true
	local amount = rawAmount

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

	-- 1) Focus-fire limit per round cycle: 1st normal, 2nd ceil(n/2), 3rd+ immune.
	-- Blocked attempts STILL increment the attempt counter!
	target.attackAttemptsInCycle += 1
	local attempt = target.attackAttemptsInCycle
	if attempt >= 3 then
		emitAttackTrigger()
		MatchState.addEvent(m, "block", { seat = targetSeat, source = "focus", text = "집중 공격 면역!" })
		return 0
	end
	if attempt == 2 then
		amount = math.ceil(amount / 2)
	end

	-- 2) C034 신성한 방벽: nullifies the 2nd attack of a round once per round (BEFORE A041/A047).
	if attempt == 2 and MatchState.hasCollab(target, "C034") and (target.roundUses.C034 or 0) < 1 then
		MatchState.recordUsed(target, "C034")
		emitAttackTrigger()
		MatchState.emitAugment(m, "block", "C034", { seat = targetSeat, text = "신성한 방벽!" })
		rewardGoldArmor(m, target)
		return 0
	end

	-- 3) A041 보호막 & A047 절대 방패 & goldShield (ID order: A041 before A047 before goldShield).
	if MatchState.hasAugment(target, "A041") then
		local hasC012 = MatchState.hasCollab(target, "C012")
		local maxShield = 1 + (if hasC012 then 1 else 0)
		local used = target.roundUses.A041 or 0
		if used < maxShield then
			MatchState.recordUsed(target, "A041")
			if m.round == 1 then target.stats.round1Triggers += 1 end
			emitAttackTrigger()
			if used >= 1 and hasC012 then
				MatchState.emitAugment(m, "block", "C012", { seat = targetSeat, text = "철벽 요새 추가 방어!" })
			else
				MatchState.emitAugment(m, "block", "A041", { seat = targetSeat, text = "보호막!" })
			end
			rewardGoldArmor(m, target)
			return 0
		end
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
	if (target.goldShield or 0) > 0 then
		target.goldShield -= 1
		emitAttackTrigger()
		MatchState.addEvent(m, "block", { seat = targetSeat, source = "gold_shield", text = "긴급 방어막!" })
		rewardGoldArmor(m, target)
		return 0
	end

	-- 4) Reflect (A050 신의 거울 BEFORE A043 반사 거울). Derived attacks cannot reflect.
	if not isDerived and amount > 0 then
		local hasC013 = MatchState.hasCollab(target, "C013")
		local reflectBonus = if hasC013 then 1 else 0
		if MatchState.hasAugment(target, "A050") and (target.roundUses.A050 or 0) < 1 then
			MatchState.recordUsed(target, "A050")
			if m.round == 1 then target.stats.round1Triggers += 1 end
			local back = amount * 2 + reflectBonus
			emitAttackTrigger()
			if hasC013 then
				MatchState.emitAugment(m, "effect", "C013", { seat = targetSeat, text = "역반격 +1장 추가!" })
			end
			MatchState.emitAugment(m, "reflect", "A050", { seat = targetSeat, to = attackerSeat, amount = back, text = "신의 거울 반사 +" .. back })
			rewardGoldArmor(m, target)
			AttackResolver.resolve(m, targetSeat, attackerSeat, back, {
				sourceId = "A050",
				isDerived = true,
				isTranscendent = true,
			})
			return 0
		end
		if MatchState.hasAugment(target, "A043") then
			local hasC025 = MatchState.hasCollab(target, "C025")
			local maxRef = 1 + (if hasC025 then 1 else 0)
			local usedRef = target.roundUses.A043 or 0
			if usedRef < maxRef then
				MatchState.recordUsed(target, "A043")
				if m.round == 1 then target.stats.round1Triggers += 1 end
				local back = amount + reflectBonus
				emitAttackTrigger()
				if hasC013 then
					MatchState.emitAugment(m, "effect", "C013", { seat = targetSeat, text = "역반격 +1장 추가!" })
				end
				if usedRef >= 1 and hasC025 then
					MatchState.emitAugment(m, "reflect", "C025", { seat = targetSeat, to = attackerSeat, amount = back, text = "절대 반사 +" .. back })
				else
					MatchState.emitAugment(m, "reflect", "A043", { seat = targetSeat, to = attackerSeat, amount = back, text = "반사 거울 +" .. back })
				end
				rewardGoldArmor(m, target)
				AttackResolver.resolve(m, targetSeat, attackerSeat, back, {
					sourceId = "A043",
					isDerived = true,
				})
				return 0
			end
		end
	end

	-- 5) A042 철벽: -1 tile; A110 황금 갑옷: -1 tile when gold >= 10.
	if MatchState.hasAugment(target, "A042") then
		amount = math.max(0, amount - 1)
		MatchState.emitAugment(m, "block", "A042", { seat = targetSeat, text = "피해 -1" })
	end
	if MatchState.hasAugment(target, "A110") and target.gold >= 10 then
		amount = math.max(0, amount - 1)
		MatchState.emitAugment(m, "block", "A110", { seat = targetSeat, text = "황금 갑옷 피해 -1" })
	end

	-- 6) A049 불굴: hand 1~3 tiles -> ceil(amount / 2).
	if MatchState.hasAugment(target, "A049") and #target.hand >= 1 and #target.hand <= 3 then
		amount = math.ceil(amount / 2)
		MatchState.emitAugment(m, "block", "A049", { seat = targetSeat, text = "절반 감소" })
	end

	-- 7) Round cap (6 normal, 8 if transcendent attack involved) & pile limit.
	if opts.isTranscendent then
		target.hadTranscendentInCycle = true
	end
	local cap = if target.hadTranscendentInCycle then m.C.attackCapTranscendent else m.C.attackCapNormal
	local room = math.max(0, cap - target.attackAddedInCycle)
	local actual = math.min(amount, room, #m.pile)
	if actual <= 0 then
		return 0
	end

	local drawn = m.TilePool.draw(m.pile, actual)
	for _, id in ipairs(drawn) do
		table.insert(target.hand, id)
	end
	target.lastAttackAddedIds = table.clone(drawn)
	target.attackAddedInCycle += actual
	target.stats.attackTilesTaken += actual
	attacker.stats.attacksDealt += 1
	attacker.stats.attackTilesDealt += actual

	MatchState.addEvent(m, "attack", {
		from = attackerSeat,
		seat = targetSeat,
		amount = actual,
		source = opts.sourceId or "attack",
		text = string.format("공격 +%d장", actual),
	})

	-- 8) Post-hit effects (only if actual >= 1).
	target.attackedSinceLastTurn = true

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

	-- Attacker C009 황금 폭탄: attack success -> +1G, 1/turn.
	if not isDerived and MatchState.hasCollab(attacker, "C009") and not attacker.turnUsedC009 then
		attacker.turnUsedC009 = true
		MatchState.addGold(m, attacker, 1)
		MatchState.addEvent(m, "gold", { seat = attackerSeat, source = "C009", amount = 1, text = "황금 폭탄 +1G" })
	end

	-- Attacker A107 소매치기: attack hit >= 1 -> steal up to 2G, 1/turn.
	if not isDerived and actual >= 1 and MatchState.hasAugment(attacker, "A107") and not attacker.turnUsedA107 and target.gold > 0 then
		local stolen = math.min(2, target.gold)
		target.gold -= stolen
		MatchState.addGold(m, attacker, stolen)
		attacker.turnUsedA107 = true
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

	-- Attacker A096 메아리: first successful single-target commit-triggered attack -> repeat actual (+1 if C001 on A003).
	if not isDerived and opts.fromCommit and opts.isSingleTarget and opts.allowEcho ~= false
		and MatchState.hasAugment(attacker, "A096") and (attacker.roundUses.A096 or 0) < 1
	then
		MatchState.recordUsed(attacker, "A096")
		if m.round == 1 then attacker.stats.round1Triggers += 1 end
		local echoBonus = if MatchState.hasCollab(attacker, "C001") and opts.sourceId == "A003" then 1 else 0
		AttackResolver.resolve(m, attackerSeat, targetSeat, actual + echoBonus, {
			sourceId = if echoBonus > 0 then "C001" else "A096",
			isDerived = true,
		})
	end

	return actual
end

return AttackResolver
