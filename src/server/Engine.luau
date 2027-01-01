-- RUMMY CHAOS Engine facade combining all modular server services.
-- Preserves factory signature `require(".../Engine")(C, Rules)` for Roblox & standalone CLI tests.

local Special=require("./SpecialTiles")
local TilePool = require("./TilePool")
local MatchState = require("./MatchState")
local AttackResolver = require("./AttackResolver")
local ShopService = require("./ShopService")
local EffectQueue = require("./EffectQueue")
local Awakened = require("./Awakened")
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
			if not flag then
				-- A rejoined client counts its nonces from 1 again.
				p.seenNonces = {}
			end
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
		local eclipsed = self.phase == "turn" and me ~= nil and me.eclipsed == true
		local publicBoard = if eclipsed then {} else self.board
		local visibleMap = {}
		local visible = {}
		local function addTile(id)
			if not visibleMap[id] and self.tiles[id] then
				visibleMap[id] = true
				local t = self.tiles[id]
				table.insert(visible, {
					id = t.id, special=t.special,
					n = t.n,
					c = t.c,
					joker = t.joker,
					converted = t.converted,
					sealed = if me then me.seals[id] else nil,
					placedBy = t.placedBy,
				})
			end
		end
		for _, g in ipairs(publicBoard) do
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
			local shieldCount = math.max(0, (p.linkShields or 0) - (p.roundUses.linkShield or 0))
			if MatchState.hasAugment(p, "A041") then
				shieldCount += math.max(0, 1 - (p.roundUses.A041 or 0))
			end
			if MatchState.hasAugment(p, "A047") then
				shieldCount += math.max(0, 2 - (p.roundUses.A047 or 0))
			end
			local reflectCount = 0
			if MatchState.hasAugment(p, "A050") then
				reflectCount += math.max(0, 1 - (p.roundUses.A050 or 0))
			end
			if MatchState.hasAugment(p, "A043") or p.links.C025 then
				local maxRef = if MatchState.hasCollab(p, "C025") then 4 else 1
				reflectCount += math.max(0, maxRef - (p.roundUses.A043 or 0))
			end
			table.insert(playerViews, {
				seat = i,
				vp = p.vp,
				score = p.vp, -- UI convenience
				count = #p.hand,
				gold = p.gold,
				clockMark = if self.phase == "turn" and p.timeMark then p.timeMark.seconds else nil,
				clockGuard = self.phase == "turn" and p.clockGuard or false,
				vault = p.vaultStage,
				build = table.clone(p.build),
				tempAugment = p.tempAugment,
				stolen = p.stolen,
				luckyNumber = p.luckyNumber,
				guarding = p.guarding,
				combos = table.clone(p.comboIds or {}),
				names = table.clone(p.comboNames or {}),
				shield = shieldCount,
				reflect = reflectCount,
				ready = p.ready,
				disconnected = p.disconnected,
				returnStamp = p.returnStamp,
				missStreak = p.missStreak,
				sevens = p.sevens,
				recordTarget=if p.combos.C056 and p.noteNumber then p.noteTarget else nil,
				recordHits=p.roundUses.verdict, revealedNote=p.roundUses.revealedNote, recordSeat=p.roundUses.noteSeat, notes = (function()
					local notes=Awakened.notes(p,i==seat)
					if i==seat then
						for id,mission in pairs(p.missions) do
							if p.owned[id] then notes[id]=mission.step.."/3 · "..mission.status end
						end
					end
					return notes
				end)(),
			})
		end

		local offerView = {}
		local mobile = me and me.owned.A182 and self.phase=="turn" and me.shelf and me.offer==me.shelf
		local slotCount = if mobile or self.phase == "shop" then (C.shopSlots or 4) else 3
		if me then
			for slot = 1, slotCount do
				local o = me.offer[slot]
				if o and o ~= false then
					local def = C.byId[o.id]
					local cost, tag = 0, nil
					if mobile or self.phase=="shop" then cost,tag=ShopService.quotePrice(self,me,def) end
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

		local jokerFull = self.phase == "turn" and me and me.combos.C037 and MatchState.jokerRoom(self, me, 1) == 0
		local manualRem = {}
		local usedMap = {}
		if me then
			for _, id in ipairs(me.build) do
				local def = C.byId[id]
				if def and def.kind ~= "passive" then
					local maxUses = MatchState.maxUses(self, me, id)
					manualRem[id] = math.max(0, maxUses - (me.roundUses[id] or 0))
					usedMap[id] = me.turnManualUsed[id] == self.turnId or manualRem[id] <= 0
				end
			end
			if me.stolen then
				local id = me.stolen
				manualRem[id] = math.max(0, 1 - (me.roundUses[id] or 0))
				usedMap[id] = manualRem[id] == 0
			end
			if me.tempAugment then
				local def = C.byId[me.tempAugment]
				if def and def.kind ~= "passive" then
					local maxUses = MatchState.maxUses(self, me, me.tempAugment)
					manualRem[me.tempAugment] = math.max(0, maxUses - (me.roundUses[me.tempAugment] or 0))
					usedMap[me.tempAugment] = me.turnManualUsed[me.tempAugment] == self.turnId or manualRem[me.tempAugment] <= 0
				end
			end
		end

		if me and me.combos.C056 then manualRem.A166=nil usedMap.A166=nil end
		if jokerFull then usedMap.A015 = true end
		return {
			jokerFull = jokerFull == true,
			version = C.version,
			matchId = self.matchId,
			targetVP = self.targetVP,
			phase = self.phase,
			seat = seat,
			round = self.round,
			turn = self.turn,
			turnId = self.turnId,
			rev = self.revision,
			ver = self.turnId,
			active = self.active,
			turnDuration = self.turnDuration or C.turnSeconds,
			first = self.first,
			roundDeadline = self.roundDeadline,
			deadline = self.deadline,
			pile = #self.pile,
			emptyPasses = self.emptyPasses,
			board = Rules.copyBoard(publicBoard),
			eclipsed = eclipsed or nil,
			prison = if eclipsed then me.prison else 0,
			prismResult = self.prismResult and table.clone(self.prismResult),
			hand = if me then table.clone(me.hand) else {},
			visible = visible,
			specialCards=if me and self.phase=="turn" then Special.cards(me) else {},
			levels=if me then table.clone(me.levels) else {},
			missions=if me then table.clone(me.missions) else {},
			bet=me and me.bet, mobile=mobile==true,finish=me and me.finish,
			six=if me then {slash=me.roundUses.slash,shrine=me.roundUses.shrine,body=me.roundUses.body,copies=me.roundUses.copies,note=me.noteNumber,verdict=me.roundUses.verdict,attempts=me.roundUses.attempts,missed=me.roundUses.missed,bodyN=me.roundUses.bodyN,bodyC=me.roundUses.bodyC,xp=me.hunterXp,shops=self.shopNumber} else {},
			players = playerViews,
			offer = offerView,
			orders = if me then ShopService.orders(self, me) else {},
			ordersLeft = if me and self.phase == "shop" then me.ordersLeft else 0,
			freeRerolls = if me then me.freeRerolls else 0,
			rerollCost = if me then ShopService.rerollCost(self, me) else C.rerollCost,
			shopOpen = self.shopOpen == true,
			canShop = me ~= nil and self.phase == "shop" and ShopService.canShop(self, me),
			shopItemsBought = if me then table.clone(me.shopItemsBought or {}) else {},
			pendingFreeOffers = if me then table.clone(me.pendingFreeOffers) else {},
			pendingFreeConvert = if me then me.pendingFreeConvert else 0,
			pendingHalfConvert = if me then me.pendingHalfConvert else 0,
			eggNumber = if me then me.eggNumber else nil,
			eggGold = if me then me.eggGold else nil,
			pendingReturn = if me and me.prison == 0 then me.pendingReturn else 0,
			lastHit = if me then table.clone(me.lastAttackAddedIds) else {},
			armedNumber = if me then me.armedNumber else nil,
			jackpotChance = if me and me.owned.A067 and not me.roundUses.A067 then ({25,50,100})[me.jackpotRolls+1] else nil,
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
			review = self.review and table.clone(self.review),
			lastPlay = if self.review and self.lastPlay then {
				seat = self.lastPlay.seat, ids = table.clone(self.lastPlay.ids),
			} else nil,
			winner = self.winner,
			history = table.clone(self.history),
			events = MatchState.eventsFor(self, seat, visibleMap),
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
