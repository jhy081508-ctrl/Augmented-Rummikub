-- RUMMY CHAOS MatchState: persistent/round state, helpers, ranking, target selection.
-- Zero Roblox globals.

local MatchState = {}

-- Stable fields shared by the turn and effect services. Service-specific counters
-- remain extensible, so adding a perk need not create a second copy of the state.
export type RoundPlayer = {
	seat:number, hand:{number}, build:{string}, owned:{[string]:boolean}, combos:{[string]:boolean},
	roundUses:{[string]:number}, turnManualUsed:{[string]:number}, gold:number, vp:number,
	pendingFreeConvert:number, pendingHalfConvert:number, [string]:any,
}
export type RoundState = {
	round:number, turnId:number, active:number, players:{RoundPlayer}, pile:{number},
	tiles:{{id:number, n:number, c:number, joker:boolean, [string]:any}},
	turnDuration:number, roundDeadline:number, deadline:number, [string]:any,
}



local function newPlayer(seat, startingGold)
	return {
		seat = seat,
		-- Match-persistent state
		vp = 0,
		gold = startingGold or 0,
		build = {},
		owned = {},
		combos = {},
		links = {},
		comboNames = {},
		vaultStage = 0,
		wasLastPrevRound = false,
		matchCounts = {},
		hunterXp = 0,
		soldiers = 0,
		soldierAcc = 0,
		ki = 0,
		dance = 0,
		boredom = 0,
		rage = 0,
		domain = false,
		eclipsed = false,
		prison = 0,
		prismSevens = 0,
		prismJokers = 0,
		flashMisses = 0,
		linkShields = 0,
		limitBreak = false,
		spentGoldTotal = 0,
		bonusOrders = 0,
		ordersLeft = 0,
		zeroRefund = false,
		futureInvestRounds = nil,
		lateBloomerRounds = nil,
		pendingFreePrism = 0,
		pendingFreeSilver = 0,
		pendingFreeOffers = {},
		lockedOffers = {},
		shopItemsBought = {},
		disconnected = false,
		seenNonces = {},
		stats = {
			commits = 0,
			draws = 0,
			timeouts = 0,
			attacksDealt = 0,
			attackTilesDealt = 0,
			attackTilesTaken = 0,
			shopBuys = 0,
			shopRerolls = 0,
			round1Triggers = 0,
			collabRound2 = false,
			completedCollabs = {},
		},
		-- Shop/draft state
		offer = {},
		ready = false,
		shopEntryGold = 0,
		shopBoughtCount = 0,
		usedBeggarFree = false,
		usedBlackMarketDiscount = false,
		freeRerolls = 0,
		-- Per-round state (reset each round)
		hand = {},
		seals = {},
		tempAugment = nil,
		roundUses = {},
		roundUsedTotal = 0,
		bombFactoryAcc = 0,
		artisanAcc = 0,
		artisanGold = 0,
		absorbGold = 0,
		goldArmorGain = 0,
		returnStamp = false,
		missStreak = 0,
		sevens = 0,
		clockGuard = false,
		skippedOnce = false,
		levels = table.create(8,0), missions = {}, nextTurnFreeConvert = 0,
		nextTurnHalfConvert = 0,
		pendingFreeConvert = 0,
		pendingHalfConvert = 0,
		pendingReturn = 0,
		jackpotRolls = 0,
		clownDraws = 0,
		vengeancePending = false,
		attackedSinceLastTurn = false,
		lastAttackAddedIds = {},
		handEntered1to3 = false,
		attackAttemptsInCycle = 0,
		attackAddedInCycle = 0,
		hadTranscendentInCycle = false,
		counteredInCycle = false,
		selectedTarget = nil,
		startedSoleLast = false,
		nextRoundBonusJoker = 0,
		retryActive = false,
		pendingDrawPick = nil,
		pendingDrawPickMeta = nil,
		turnEdited = false,
		turnManualUsed = {},
		turnSpecialUsed = {},
		turnH0 = {},
		turnH0Ids = {},
		turnB0 = {},
	}
end

local sequence = 0

function MatchState.new(C, Rules, TilePool, rngOrSeed, now, seatCount, opts)
	local seats = seatCount or C.seats
	assert(seats >= C.minSeats and seats <= C.seats, "Invalid seat count: " .. tostring(seats))
	sequence += 1
	local prng = TilePool.makeRng(rngOrSeed)
	local tiles = TilePool.newDeck()
	local players = {}
	for i = 1, seats do
		players[i] = newPlayer(i, C.startingGold)
	end
	local targetVP = if opts and opts.target then opts.target else C.target
	local m = {
		C = C,
		Rules = Rules,
		TilePool = TilePool,
		matchId = string.format("m%d_%d", sequence, math.floor((now or 0) * 1000)),
		seed = prng.seed,
		rng = prng.nextInt,
		targetVP = targetVP,
		showReview = opts ~= nil and opts.review == true,
		seats = seats,
		players = players,
		tiles = tiles,
		pile = {},
		board = {},
		round = 0,
		first = 1,
		active = 1,
		turn = 0,
		turnId = 0,
		turnDuration = C.turnSeconds,
		turnStartTime = now or 0,
		revision = 0,
		phase = "draft1",
		roundDeadline = 0,
		roundRemaining = C.roundSeconds,
		deadline = now or 0,
		emptyPasses = 0,
		cycleRound = 1,
		baseTurnsInCycle = 0,
		roundStartLeader = 1,
		results = {},
		winner = nil,
		history = {},
		events = {},
		eventSeq = 0,
		randomLog = {},
		stats = {
			rounds = 0,
			turns = 0,
			roundTimeouts = 0,
			turnTimeouts = 0,
			emptyEnds = 0,
		},
	}
	return m
end

function MatchState.rand(m, n)
	local val = m.rng(n)
	if #m.randomLog < 200 then
		table.insert(m.randomLog, { t = m.turnId, n = n, v = val })
	end
	return val
end

function MatchState.hasAugment(p, id)
	return p.owned[id] == true or p.tempAugment == id or p.stolen == id
end

function MatchState.hasCollab(p, cid)
	-- Temporary augment (A068) NEVER counts toward collabs.
	return p.combos[cid] == true
end

-- Uses per round of a manual augment.
function MatchState.maxUses(m, p, id)
	if p.stolen == id then return 1 end
	return m.C.byId[id].limit.max or 1
end

-- Rewards never take a tile without a choice. Unspent credits expire on redeal.
function MatchState.grantReturn(m, p, count, source, silent)
	local eligible = 0
	local reserved = p.pendingDrawPickMeta and p.pendingDrawPickMeta.replaceHandId
	for _, id in ipairs(p.hand) do
		local t = m.tiles[id]
		if id ~= reserved and not p.seals[id] and not t.joker and t.n ~= 0 then eligible += 1 end
	end
	local room = math.min(if source=="nuke" or source=="C036" or source=="C039" then #p.hand else 4, eligible, #p.hand - 1) - p.pendingReturn
	local granted = math.clamp(room, 0, count)
	if granted > 0 then
		p.pendingReturn += granted
		if not silent then MatchState.emitAugment(m, "effect", source, { seat = p.seat, text = "선택 반납권 +" .. granted }) end
	end
	return granted
end

-- Validate the entire request before changing either the rack or the pile.
function MatchState.returnChosen(m,p,ids,limit,source,attackOnly)
	if type(ids) ~= "table" or #ids < 1 or #ids > limit or #ids >= #p.hand or p.pendingDrawPick then
		return "반납할 패를 고르고 손에 한 장 이상 남기세요."
	end
	local seen = {}
	for i=1,#ids do
		local id = ids[i]
		local t = m.tiles[id]
		if not t or p.seals[id] or seen[id] or not table.find(p.hand,id) or t.joker or t.n == 0
			or (attackOnly and not table.find(p.lastAttackAddedIds,id)) then
			return "반납할 수 없는 패가 있어요."
		end
		seen[id] = true
	end
	m.TilePool.returnAndShuffle(m.pile,p.hand,ids,m.rng)
	MatchState.trimJokers(m, p)
	MatchState.addEvent(m,"effect",{seat=p.seat,source=source,text="선택 반납 · 손패 -"..#ids.."장"})
	m.revision += 1
	return nil
end

function MatchState.addGold(m, p, amount)
	if p.growth or amount <= 0 then
		return 0
	end
	local before = p.gold
	p.gold = math.min(m.C.maxGold, p.gold + amount)
	return p.gold - before
end

function MatchState.recomputeCombos(m, p)
	local before=p.levels
	p.levels=table.create(8,0)
	for _,d in ipairs(m.C.combos) do
		if d.stageIndex then p.levels[d.stageIndex]=m.C.stage(d,p.owned) end
	end
	if p.levels[3]==5 and not p.matchCounts.goldFive then
		p.matchCounts.goldFive=1
		MatchState.addGold(m,p,3)
	end
	local prev = p.combos or {}
	local oldLinks = p.links
	local activeMap, ids, names, links = m.C.comboList(p.owned)
	if p.awakened then
		activeMap[p.awakened]=true
		table.insert(ids,p.awakened)
		table.insert(names,m.C.comboById[p.awakened].name)
	end
	p.links = links
	for _, recipe in ipairs(m.C.combos) do
		if links[recipe.id] and not oldLinks[recipe.id] and not activeMap[recipe.id] then
			-- A pair is a quiet milestone. It must not enter the finale or voice queue.
			MatchState.addEvent(m, "pair", {
				seat = p.seat, recipe = recipe.id, text = recipe.pairName .. " · " .. recipe.pairDesc,
			})
		end
	end
	activeMap.rules=p.levels[8]
	p.combos = activeMap
	if m.phase=="turn" and p.roundUses.readyCombos then
		for _,recipe in ipairs(m.C.anime) do
			p.roundUses.readyCombos[recipe.id]=activeMap[recipe.id]
		end
	end
	p.comboNames = names
	p.comboIds = ids
	if m.round <= 2 and #ids > 0 then
		p.stats.collabRound2 = true
	end
	for _, cid in ipairs(ids) do
		local d=m.C.comboById[cid]
		if d.stageIndex then
			local level=p.levels[d.stageIndex]
			if level~=(before[d.stageIndex] or 0) then
				local key="max"..cid
				if level==5 and not p.matchCounts[key] then
					p.matchCounts[key]=1
					p.stats.completedCollabs[cid]=true
					MatchState.emitAugment(m,"collab_unlock",cid,{seat=p.seat,text=d.name.." · 5단계 완성"})
				else
					MatchState.addEvent(m,"pair",{seat=p.seat,text=d.family.." · "..level.."단계 활성"})
				end
			end
			continue
		end
		if not prev[cid] then
			p.stats.completedCollabs[cid] = true
			local cdef = m.C.comboById[cid]
			if cdef then MatchState.logHistory(m,p.seat.."번 · "..cdef.name.." · "..cdef.desc) end
			MatchState.emitAugment(m, "collab_unlock", cid, {
				seat = p.seat,
				gate = if cid=="C053" then p.opened else nil,
				text = (if cdef then cdef.name else cid) .. " · 완성!",
			})
		end
	end
	-- C039 immediate match-once reward: +8G
	if activeMap.C039 and not p.matchCounts.instant_C039 then
		p.matchCounts.instant_C039 = 1
		MatchState.addGold(m,p,8)
		MatchState.emitAugment(m,"gold","C039",{seat=p.seat,amount=8,text="신들의 경매장 +8G"})
	end
end

function MatchState.roundOrderOffset(m, seat)
	return ((seat - m.first) % #m.players)
end

-- §4.1 Default attack target: leader excluding self (VP desc -> fewer hand tiles -> round start order).
function MatchState.defaultTarget(m, selfSeat)
	local best = nil
	for _, p in ipairs(m.players) do
		if p.seat ~= selfSeat then
			if not best then
				best = p
			else
				if p.vp ~= best.vp then
					if p.vp > best.vp then best = p end
				elseif #p.hand ~= #best.hand then
					if #p.hand < #best.hand then best = p end
				elseif MatchState.roundOrderOffset(m, p.seat) < MatchState.roundOrderOffset(m, best.seat) then
					best = p
				end
			end
		end
	end
	return if best then best.seat else nil
end

function MatchState.getTarget(m, seat)
	local p = m.players[seat]
	if p.selectedTarget and p.selectedTarget ~= seat and m.players[p.selectedTarget] then
		return p.selectedTarget
	end
	return MatchState.defaultTarget(m, seat)
end

-- §1 Ranking: hand count asc -> tile sum (joker=30) asc -> round start order asc.
function MatchState.rankPlayers(m)
	local list = {}
	for _, p in ipairs(m.players) do
		table.insert(list, {
			seat = p.seat,
			count = #p.hand,
			sum = m.TilePool.tileSum(m.tiles, p.hand),
			order = MatchState.roundOrderOffset(m, p.seat),
		})
	end
	table.sort(list, function(a, b)
		if a.count ~= b.count then return a.count < b.count end
		if a.sum ~= b.sum then return a.sum < b.sum end
		return a.order < b.order
	end)
	return list
end

function MatchState.overallLeader(m)
	local best = m.players[1]
	for i = 2, #m.players do
		local p = m.players[i]
		if p.vp > best.vp then
			best = p
		elseif p.vp == best.vp and MatchState.roundOrderOffset(m, p.seat) < MatchState.roundOrderOffset(m, best.seat) then
			best = p
		end
	end
	return best.seat
end

function MatchState.maxVP(m)
	local best = 0
	for _, p in ipairs(m.players) do
		if p.vp > best then best = p.vp end
	end
	return best
end

function MatchState.soleLowestSeat(m)
	local low = math.huge
	local holder = nil
	local tied = false
	for _, p in ipairs(m.players) do
		if p.vp < low then
			low = p.vp
			holder = p.seat
			tied = false
		elseif p.vp == low then
			tied = true
		end
	end
	return if tied then nil else holder
end

local function enrichEvent(m, ev, sourceId)
	if not sourceId or not m.C then
		return
	end
	-- A pair can work in the absence of the third card. Keep its name but
	-- never promote the event to a card cut-in, a full recipe or a voice cue.
	if type(sourceId) == "string" and string.sub(sourceId, 1, 5) == "link:" then
		local pair = m.C.comboById[string.sub(sourceId, 6)]
		if pair then
			ev.link, ev.name, ev.isCollab = pair.id, pair.pairName, false
			if ev.text and not string.find(ev.text, pair.pairName, 1, true) then
				ev.text = pair.pairName .. " · " .. ev.text
			end
		end
		return
	end
	local aug = m.C.byId and m.C.byId[sourceId]
	local combo = m.C.comboById and m.C.comboById[sourceId]
	if aug then
		ev.source = sourceId
		ev.name = ev.name or aug.name
		ev.tier = ev.tier or aug.tier
		ev.category = ev.category or aug.category
		ev.isCollab = false
		if ev.text and not string.find(ev.text, aug.name, 1, true) then
			ev.text = aug.name .. " · " .. ev.text
		end
	elseif combo then
		ev.source = sourceId
		ev.name = ev.name or combo.name
		ev.tier = ev.tier or (combo.tier + 1)
		ev.category = ev.category or "combo"
		ev.isCollab = true
		if ev.text and not string.find(ev.text, combo.name, 1, true) then
			ev.text = combo.name .. " · " .. ev.text
		end
	end
end

-- A rack anchor belongs only to the player who can see the piece. Keep it
-- outside the replay log. Dropping the event also releases its weak key.
local privateAnchors = setmetatable({}, { __mode = "k" })

function MatchState.anchor(ev, seat, ids)
	privateAnchors[ev] = { seat = seat, ids = ids }
end

function MatchState.eventsFor(m, seat, visible)
	local events = table.clone(m.events)
	for i, ev in ipairs(events) do
		local mark = privateAnchors[ev]
		if mark and mark.seat == seat then
			local ids = {}
			for _, id in ipairs(mark.ids) do
				if visible[id] then table.insert(ids, id) end
			end
			if #ids > 0 then
				local copy = table.clone(ev)
				copy.fxTiles = ids
				events[i] = copy
			end
		end
	end
	return events
end

function MatchState.addEvent(m, kind, payload)
	m.eventSeq += 1
	local ev = payload or {}
	ev.seq = m.eventSeq
	ev.kind = kind
	enrichEvent(m, ev, ev.source)
	table.insert(m.events, ev)
	while #m.events > 36 do
		table.remove(m.events, 1)
	end
end

function MatchState.emitAugment(m, kind, sourceId, payload)
	local ev = payload or {}
	ev.source = sourceId
	enrichEvent(m, ev, sourceId)
	MatchState.addEvent(m, kind, ev)
end

function MatchState.logHistory(m, text)
	table.insert(m.history, 1, text)
	while #m.history > 12 do
		table.remove(m.history)
	end
end

-- Seals live on physical hand IDs. The face and ownership stay unchanged.
-- Only tiles from a resolved hit receive a timer. Never sample an existing hand.
function MatchState.playableHand(p)
	if not next(p.seals) then return p.hand end
	local free = {}
	for _, id in ipairs(p.hand) do
		if not p.seals[id] then table.insert(free, id) end
	end
	return free
end

-- Normal melds need two numbered tiles per joker. Count only tiles that
-- can actually be used. Neither a sealed tile nor a tile on the board moves.
local function jokerBalance(m, p, candidates)
	local count, playable = 0, 0
	for _, id in ipairs(p.hand) do
		if p.seals[id] then continue end
		playable += 1
		local t = m.tiles[id]
		if t.joker or t.n == 0 then
			count += 1
			if candidates then
				-- Keep natural jokers ahead of manufactured ones.
				if t.baseJoker and not t.jokerFromN then
					table.insert(candidates, 1, id)
				else
					table.insert(candidates, id)
				end
			end
		end
	end
	return math.min(3, math.floor(playable / 3)) - count
end

function MatchState.jokerRoom(m, p, wanted)
	if not p.combos.C037 then return wanted end
	return math.clamp(jokerBalance(m, p), 0, wanted)
end

function MatchState.trimJokers(m, p)
	if not p.combos.C037 then return end
	local ids = {}
	local excess = -jokerBalance(m, p, ids)
	for _ = 1, excess do
		local id = table.remove(ids)
		local t = m.tiles[id]
		local n, c = t.jokerFromN or t.baseN, t.jokerFromC or t.baseC
		if not n or n == 0 then
			-- A printed joker has no prior face. The owner can freely set it.
			n, c = MatchState.rand(m, 13), MatchState.rand(m, 4)
			p.pendingFreeConvert += 1
		end
		m.TilePool.convertTile(m.tiles, id, n, c, false)
	end
	if excess > 0 then
		MatchState.addEvent(m, "convert", {
			seat = p.seat, source = "C037", count = excess,
			text = "남는 조커 " .. excess .. "장 → 숫자패",
		})
	end
end

function MatchState.endEclipseTurn(p)
	for id, turns in pairs(p.seals) do
		p.seals[id] = if turns > 1 then turns - 1 else nil
	end
	p.prison = math.max(0, p.prison - 1)
	p.eclipsed = p.prison > 0
end

function MatchState.resetPlayerRound(p)
	p.hand, p.seals = {}, {}
	p.tempAugment = nil
	p.stolen = nil
	p.luckyNumber = nil
	p.armedNumber = nil
	p.fuse = false
	p.guarding = false
	p.returnStamp = false
	p.missStreak = 0
	p.sevens = 0
	p.ki, p.dance, p.boredom, p.rage = 0, 0, 0, 0
	p.domain, p.limitBreak, p.eclipsed = false, false, false
	p.prison, p.prismSevens, p.prismJokers = 0, 0, 0
	p.noteNumber, p.noteTarget = nil, nil
	p.roundUses = {}
	p.eggNumber, p.eggGold = nil, 0
	p.roundUsedTotal = 0
	p.bombFactoryAcc = 0
	p.artisanAcc = 0
	p.artisanGold = 0
	p.absorbGold = 0
	p.goldArmorGain = 0
	p.timeMark, p.clockGuard, p.skippedOnce = nil, false, false
	p.flashMisses = 0
	p.nextTurnFreeConvert = 0
	p.nextTurnHalfConvert = 0
	p.pendingFreeConvert = 0
	p.pendingHalfConvert = 0
	p.pendingReturn = 0
	p.jackpotRolls = 0
	p.clownDraws = 0
	p.vengeancePending = false
	p.attackedSinceLastTurn = false
	p.lastAttackAddedIds = {}
	p.handEntered1to3 = false
	p.attackAttemptsInCycle = 0
	p.duplicateHit = false
	p.attackAddedInCycle = 0
	p.hadTranscendentInCycle = false
	p.counteredInCycle = false
	p.selectedTarget = nil
	p.startedSoleLast = false
	p.retryActive = false
	p.pendingDrawPick = nil
	p.pendingDrawPickMeta = nil
	p.turnEdited = false
	p.turnManualUsed = {}
	p.turnSpecialUsed = {}
	p.turnH0 = {}
	p.turnH0Ids = {}
	p.turnB0 = {}
end

function MatchState.resetCycleCounters(m)
	m.cycleRound += 1
	m.baseTurnsInCycle = 0
	for _, p in ipairs(m.players) do
		p.attackAttemptsInCycle = 0
		p.duplicateHit = false
		p.attackAddedInCycle = 0
		p.hadTranscendentInCycle = false
		p.counteredInCycle = false
	end
end

function MatchState.specialRemaining(m, p)
	local rem = {}
	for rid, q in pairs(m.Rules.SPECIAL_QUOTA) do
		local used = if q.scope == "turn" then (p.turnSpecialUsed[rid] or 0) else (p.roundUses[rid] or 0)
		rem[rid] = math.clamp(q.max - used, 0, q.perTurn or q.max)
	end
	return rem
end

function MatchState.snapshotTurnStart(m, p)
	p.turnH0 = {}
	p.turnH0Ids = table.clone(p.hand)
	for _, id in ipairs(p.hand) do
		p.turnH0[id] = true
	end
	p.turnB0 = m.Rules.copyBoard(m.board)
	p.turnEdited = false
	p.turnManualUsed = {}
	p.turnSpecialUsed = {}
	p.retryActive = false
	-- An off-turn discovery still owns its reserved pile tiles when this turn starts.
end

function MatchState.recordUsed(p, id)
	p.roundUses[id] = (p.roundUses[id] or 0) + 1
end

return MatchState
