-- RUMMY CHAOS v3.0 Engine facade combining all modular server services.
-- Preserves factory signature `require(".../Engine")(C, Rules)` for Roblox & standalone CLI tests.

local TilePool = require("./TilePool")
local MatchState = require("./MatchState")
local AttackResolver = require("./AttackResolver")
local ShopService = require("./ShopService")
local EffectQueue = require("./EffectQueue")
local TurnTransaction = require("./TurnTransaction")

return function(C, Rules)
	local Engine = {}
	Engine.TilePool = TilePool
	Engine.MatchState = MatchState
	Engine.AttackResolver = AttackResolver
	Engine.ShopService = ShopService
	Engine.EffectQueue = EffectQueue
	Engine.TurnTransaction = TurnTransaction

	local Methods = {}
	Methods.__index = Methods

	function Methods:command(seat, action, now)
		return TurnTransaction.command(self, seat, action, now)
	end

	function Methods:tick(now)
		return TurnTransaction.tick(self, now)
	end

	function Methods:setDisconnected(seat, flag, _now)
		local p = self.players[seat]
		if p then
			p.disconnected = flag == true
		end
	end

	-- Legacy helper for tests that simulate a player leaving.
	function Methods:leave(seat, now)
		self:setDisconnected(seat, true, now)
		return TurnTransaction.tick(self, now)
	end

	function Methods:settle(now, winnerSeat, reason)
		TurnTransaction.settleRound(self, winnerSeat, reason or "수동 정산", now)
	end

	function Methods:startRound(now)
		TurnTransaction.startRound(self, now)
	end

	-- Sanitized per-seat snapshot hiding opponent hands & draw pile.
	function Methods:view(seat)
		local me = self.players[seat]
		local visibleMap = {}
		local visible = {}
		local function addTile(id)
			if not visibleMap[id] and self.tiles[id] then
				visibleMap[id] = true
				local t = self.tiles[id]
				table.insert(visible, {
					id = t.id,
					n = t.n,
					c = t.c,
					joker = t.joker,
					converted = t.converted,
				})
			end
		end
		for _, g in ipairs(self.board) do
			for _, id in ipairs(g.ids) do
				addTile(id)
			end
		end
		if me then
			for _, id in ipairs(me.hand) do
				addTile(id)
			end
			if me.pendingDrawPick then
				for _, id in ipairs(me.pendingDrawPick) do
					addTile(id)
				end
			end
		end

		local playerViews = {}
		for i, p in ipairs(self.players) do
			local shieldCount = 0
			if MatchState.hasAugment(p, "A041") then
				shieldCount += math.max(0, (1 + (if MatchState.hasCollab(p, "C012") then 1 else 0)) - (p.roundUses.A041 or 0))
			end
			if MatchState.hasAugment(p, "A047") then
				shieldCount += math.max(0, 2 - (p.roundUses.A047 or 0))
			end
			shieldCount += (p.goldShield or 0)
			local reflectCount = 0
			if MatchState.hasAugment(p, "A050") then
				reflectCount += math.max(0, 1 - (p.roundUses.A050 or 0))
			end
			if MatchState.hasAugment(p, "A043") then
				local maxRef = 1 + (if MatchState.hasCollab(p, "C025") then 1 else 0)
				reflectCount += math.max(0, maxRef - (p.roundUses.A043 or 0))
			end
			table.insert(playerViews, {
				seat = i,
				vp = p.vp,
				score = p.vp, -- UI convenience
				count = #p.hand,
				gold = p.gold,
				vault = p.vaultStage,
				build = table.clone(p.build),
				tempAugment = p.tempAugment,
				combos = table.clone(p.comboIds or {}),
				names = table.clone(p.comboNames or {}),
				shield = shieldCount,
				reflect = reflectCount,
				ready = p.ready,
				disconnected = p.disconnected,
				curse = p.timeCurse + (if self.active == i then p.activeTurnCurse or 0 else 0),
			})
		end

		local offerView = {}
		local slotCount = if self.phase == "shop" then (C.shopSlots or 4) else 3
		if me then
			for slot = 1, slotCount do
				local o = me.offer[slot]
				if o and o ~= false then
					local def = C.byId[o.id]
					local cost, tag = if self.phase == "shop" then ShopService.quotePrice(self, me, def) else 0, nil
					offerView[slot] = {
						slot = slot,
						id = o.id,
						tier = o.tier,
						cost = cost,
						free = o.free == true or cost == 0,
						discountTag = tag,
						collabHint = o.collabHint == true,
						locked = o.locked == true,
					}
				elseif o == false then
					offerView[slot] = false
				end
			end
		end

		local manualRem = {}
		local usedMap = {}
		if me then
			for _, id in ipairs(me.build) do
				local def = C.byId[id]
				if def and def.kind ~= "passive" then
					local maxUses = def.limit.max or 1
					if id == "A015" and MatchState.hasCollab(me, "C028") then maxUses += 1
					elseif id == "A073" and MatchState.hasCollab(me, "C005") then maxUses += 1
					elseif id == "A076" and MatchState.hasCollab(me, "C017") then maxUses += 1
					elseif id == "A078" and MatchState.hasCollab(me, "C029") then maxUses += 1
					elseif id == "A102" and MatchState.hasCollab(me, "C042") then maxUses += 1 end
					manualRem[id] = math.max(0, maxUses - (me.roundUses[id] or 0))
					usedMap[id] = me.turnManualUsed[id] == self.turnId or manualRem[id] <= 0
				end
			end
			if me.tempAugment then
				local def = C.byId[me.tempAugment]
				if def and def.kind ~= "passive" then
					local maxUses = def.limit.max or 1
					if me.tempAugment == "A102" and MatchState.hasCollab(me, "C042") then maxUses += 1 end
					manualRem[me.tempAugment] = math.max(0, maxUses - (me.roundUses[me.tempAugment] or 0))
					usedMap[me.tempAugment] = me.turnManualUsed[me.tempAugment] == self.turnId or manualRem[me.tempAugment] <= 0
				end
			end
		end

		local goldActionRem = {}
		if me then
			for _, act in ipairs(C.goldActions or {}) do
				local used = me.roundUses["gold_" .. act.id] or 0
				goldActionRem[act.id] = {
					rem = math.max(0, (act.max or 1) - used),
					cost = EffectQueue.goldActionCost(self, me, act.id),
				}
			end
		end

		return {
			version = C.version,
			matchId = self.matchId,
			seed = self.seed,
			targetVP = self.targetVP,
			phase = self.phase,
			seat = seat,
			round = self.round,
			turn = self.turn,
			turnId = self.turnId,
			rev = self.revision,
			ver = self.turnId,
			active = self.active,
			isExtraTurn = self.isExtraTurn,
			first = self.first,
			roundDeadline = self.roundDeadline,
			deadline = self.deadline,
			pile = #self.pile,
			emptyPasses = self.emptyPasses,
			board = Rules.copyBoard(self.board),
			hand = if me then table.clone(me.hand) else {},
			visible = visible,
			players = playerViews,
			offer = offerView,
			freeRerolls = if me then me.freeRerolls else 0,
			rerollCost = C.rerollCost,
			shopItemsBought = if me then table.clone(me.shopItemsBought or {}) else {},
			goldActionRem = goldActionRem,
			pendingFreeOffers = if me then table.clone(me.pendingFreeOffers) else {},
			pendingFreeConvert = if me then me.pendingFreeConvert else 0,
			pendingHalfConvert = if me then me.pendingHalfConvert else 0,
			pendingScryTokens = if me then (me.pendingScryTokens or 0) else 0,
			retryActive = if me then me.retryActive else false,
			pendingDrawPick = if me and me.pendingDrawPick then table.clone(me.pendingDrawPick) else nil,
			pendingDrawMeta = if me and me.pendingDrawPickMeta then {
				source = me.pendingDrawPickMeta.source,
				title = me.pendingDrawPickMeta.title,
				endTurn = me.pendingDrawPickMeta.endTurn,
			} else nil,
			turnEdited = if me then me.turnEdited else false,
			selectedTarget = if me then (me.selectedTarget or MatchState.defaultTarget(self, seat)) else nil,
			manualRem = manualRem,
			used = usedMap,
			specialRem = if me then MatchState.specialRemaining(self, me) else {},
			results = table.clone(self.results),
			winner = self.winner,
			history = table.clone(self.history),
			events = table.clone(self.events),
			eventSeq = self.eventSeq,
		}
	end

	function Engine.new(rngOrSeed, now, seatCount, opts)
		local m = MatchState.new(C, Rules, TilePool, rngOrSeed, now or 0, seatCount, opts)
		setmetatable(m, Methods)
		ShopService.startDraft1(m, now or 0)
		return m
	end

	return Engine
end
