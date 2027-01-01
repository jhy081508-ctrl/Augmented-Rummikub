-- A bot is a room seat, never a Player. Every decision goes through the same
-- command/validation path as a human. No access to opponents' tiles or the pile.
local Bots = {}
local Special=require("./SpecialTiles")
local names = { "루나", "단추", "호두" }

function Bots.count(room)
	local n = 0
	for _, v in ipairs(room.seats) do
		if v.bot then
			n += 1
		end
	end
	return n
end

function Bots.add(room, id)
	local used = {}
	for _, v in ipairs(room.seats) do
		if v.bot then
			used[v.botName] = true
		end
	end
	for index, name in ipairs(names) do
		if not used[name] then
			table.insert(
				room.seats,
				{
					bot = true,
					botId = id,
					botName = name,
					botIcon = ({ 9, 8, 14 })[index],
					name = "봇 · " .. name,
				}
			)
			return true
		end
	end
	return false
end

function Bots.remove(room, id)
	for i, v in ipairs(room.seats) do
		if v.bot and v.botId == id then
			table.remove(room.seats, i)
			return true
		end
	end
	return false
end

-- Match pieces outrank raw rarity. Avoid spending slots on an incomplete
-- build if it would displace a completed collaboration.
local function weight(m, p, id)
	local def = m.C.byId[id]
	local bonus = 0
	for _, combo in ipairs(m.C.collabsFor(id)) do
		-- A solo path still needs training. A two-piece link is a passive
		-- bonus, not a complete three-piece finisher worth a whole slot.
		if #combo.requiredIds == 1 then continue end
		local missing = 0
		for _, other in ipairs(combo.requiredIds) do
			if other ~= id and not p.owned[other] then
				missing += 1
			end
		end
		if missing == 0 then
			bonus = math.max(bonus, if #combo.requiredIds == 3 then 100 else 9)
		elseif missing < #combo.requiredIds - 1 then
			bonus = math.max(bonus, 11)
		end
	end
	return bonus + def.tier * 6 + (if def.gold and m.round < 2 then 8 else 0)
end

local function draftOrBuy(m, p, engine, now)
	local shop = m.phase == "shop"
	local full = #p.build >= m.C.limit
	local function send(action)
		return m:command(p.seat, action, now) == nil
	end
	if shop and #p.pendingFreeOffers > 0 then
		if send({ op = "claimFree", accept = not full }) then
			return true
		end
		return send({ op = "claimFree", accept = false })
	end
	local best, score, replace, low = nil, -1, nil, math.huge
	if full then
		for _, id in ipairs(p.build) do
			local w = weight(m, p, id)
			if w < low then
				low, replace = w, id
			end
		end
	end
	for i, slot in ipairs(p.offer) do
		if slot and not p.owned[slot.id] then
			local price = if shop then engine.ShopService.quotePrice(m, p, m.C.byId[slot.id]) else 0
			local value = weight(m, p, slot.id)
			if price <= p.gold and value > score and (not full or (value >= 100 and low < 100)) then
				best, score = i, value
			end
		end
	end
	-- Buy a completing material directly if it beats the shelf. Preserve
	-- owned requirements when replacing an old card at the inventory cap.
	if shop and p.ordersLeft > 0 then
		for _, offer in ipairs(engine.ShopService.orders(m, p)) do
			if offer.slot or offer.cost > p.gold or offer.missing ~= 1 then
				continue
			end
			local recipe = m.C.comboById[offer.recipe]
			if #recipe.requiredIds < 3 then continue end
			if full and (low >= 100 or table.find(recipe.requiredIds, replace)) then
				continue
			end
			if weight(m, p, offer.id) > score and (not full or offer.missing == 1) then
				if
					send({
						op = "order",
						id = offer.id,
						recipe = offer.recipe,
						price = offer.cost,
						round = m.round,
						replaceId = replace,
					})
				then
					return true
				end
			end
		end
	end
	-- Use a free refresh to find an actual pair before taking a generic card.
	if shop and not full and score < 25 and p.freeRerolls > 0 and send({ op = "reroll" }) then
		return true
	end
	if best and send({ op = if shop then "buy" else "pick", slot = best, replaceId = replace }) then
		return true
	end
	return send({ op = if shop then "ready" else "skip" })
end

-- Prefer distinct colours of the same rank and consecutive tiles of the
-- same colour. Never throw away a joker or the last tile through an ability.
local function affinity(m, p, id)
	local tile = m.tiles[id]
	if tile.joker or tile.n == 0 then
		return 1000
	end
	local value = 0
	for _, other in ipairs(p.hand) do
		local t = m.tiles[other]
		if other ~= id and t.n ~= 0 and not t.joker then
			local dist = math.abs(t.n - tile.n)
			if dist == 0 then
				value += if t.c == tile.c then -4 else 3
			elseif t.c == tile.c and dist <= 2 then
				value += if dist == 1 then 3 else 1
			end
		end
	end
	return value
end

local function chooseTile(m, p)
	local worst, low = nil, 1000
	for _, id in ipairs(p.hand) do
		local n = affinity(m, p, id)
		if n < low then
			low, worst = n, id
		end
	end
	return worst
end

-- Keep a pair or neighbouring run intact. A bot can only see public tiles
-- and its own rack, so neither a theft nor a magnet assumes a hidden match.
local function chooseReference(m, p, payment, run)
	local best, high = nil, -1
	for _, id in ipairs(p.hand) do
		local t = m.tiles[id]
		if id == payment or t.joker or t.n == 0 then
			continue
		end
		local colors, score = { [t.c] = true }, 0
		for _, other in ipairs(p.hand) do
			local u = m.tiles[other]
			if other == payment or other == id or u.joker or u.n == 0 then
				continue
			end
			if run then
				if t.c == u.c and math.abs(t.n - u.n) <= 2 and u.n ~= t.n then
					score += 1
				end
			elseif u.n == t.n and not colors[u.c] then
				colors[u.c] = true
				score += 1
			end
		end
		if not run and score >= 3 then
			continue
		end
		if score > high then
			best, high = id, score
		end
	end
	return best
end

-- Some skills can build a complete natural group with one command. Group
-- by face instead of searching all triples in a large late-game rack.
local function makeGroup(m, p, available)
	local ranks, colors, distinct = {}, {}, {}
	for _, id in ipairs(p.hand) do
		local t = m.tiles[id]
		if t.joker or t.n == 0 then
			continue
		end
		if not colors[t.c] then
			colors[t.c] = true
			table.insert(distinct, id)
		end
		ranks[t.n] = id
	end
	if #distinct >= 3 then
		local a, b, c = distinct[1], distinct[2], distinct[3]
		if available.A019 then
			return { op = "use", id = "A019", refTile = a, tiles = { b, c } }
		end
		if available.A075 then
			return { op = "use", id = "A075", number = m.tiles[a].n, tiles = { b, c } }
		end
		if available.A077 then
			return { op = "use", id = "A077", number = m.tiles[a].n, tiles = { a, b, c } }
		end
	end
	if available.A076 then
		for n = 1, 11 do
			if ranks[n] and ranks[n + 1] and ranks[n + 2] then
				return { op = "use", id = "A076", color = m.tiles[ranks[n]].c, tiles = {
					ranks[n],
					ranks[n + 1],
					ranks[n + 2],
				} }
			end
		end
	end
end

-- Spend a conversion only when it immediately fills a gap. The input is
-- constructed from two normal rack tiles or a public normal table group.
local function conversion(m, p, engine)
	local half, free = p.pendingHalfConvert > 0, p.pendingFreeConvert > 0
	local available = {}
	for _, id in ipairs({
		"A019",
		"A071",
		"A072",
		"A073",
		"A075",
		"A076",
		"A077",
		"A078",
		"A109",
		"A124",
		"A125",
		"A126",
		"A128",
		"A149",
	}) do
		if engine.MatchState.hasAugment(p, id) and (p.roundUses[id] or 0) < engine.MatchState.maxUses(m, p, id) then
			available[id] = true
		end
	end
	if not half and not free and not next(available) then
		return nil
	end

	if available.A019 or available.A075 or available.A076 or available.A077 then
		local made = makeGroup(m, p, available)
		if made then
			return made
		end
		available.A019, available.A075, available.A076, available.A077 = nil, nil, nil, nil
		if not half and not free and not next(available) then
			return nil
		end
	end
	local function fill(n, c, keepA, keepB)
		if n < 1 or n > 13 then
			return nil
		end
		local fallback
		for _, id in ipairs(p.hand) do
			local t = m.tiles[id]
			if id == keepA or id == keepB or t.joker or t.n == 0 or (t.n == n and t.c == c) then
				continue
			end
			local one = t.n == n or t.c == c
			local delta = n - t.n
			local skill = if available.A071 and t.n == n
				then "A071"
				elseif available.A072 and t.c == c and math.abs(delta) == 1 then "A072"
				elseif available.A124 and t.c == c and math.abs(delta) == 2 then "A124"
				elseif available.A126 and t.c == c and (t.n + 5) % 13 + 1 == n then "A126"
				elseif available.A128 and t.c == c and (t.n == 1 or t.n == 13) and 14 - t.n == n then "A128"
				elseif available.A109 and t.c == c and 14 - t.n == n then "A109"
				elseif available.A073 and one then "A073"
				elseif available.A078 then "A078"
				else nil
			if one and half then
				return { op = "convert", mode = "half", tile = id, color = c, number = n }
			end
			if skill then
				return { op = "use", id = skill, tile = id, color = c, number = n, delta = delta }
			end
			if available.A149 or (available.A125 and t.n == n) then
				for _, ref in ipairs(p.hand) do
					local u = m.tiles[ref]
					if ref == id or u.joker or u.c ~= c then
						continue
					end
					if available.A149 and (if u.n == 13 then 12 else u.n + 1) == n then
						return { op = "use", id = "A149", tiles = { ref, id } }
					end
					if available.A125 and t.n == n and ref ~= keepA and ref ~= keepB then
						return { op = "use", id = "A125", tiles = { ref, id } }
					end
				end
			end
			if free then
				fallback = { op = "convert", mode = "free", tile = id, color = c, number = n }
			end
		end
		return fallback
	end

	-- Three from hand usually beat adding just one to a public meld.
	for i, a in ipairs(p.hand) do
		local t = m.tiles[a]
		if t.n == 0 or t.joker then
			continue
		end
		for j = i + 1, #p.hand do
			local b = p.hand[j]
			local u = m.tiles[b]
			if u.n == 0 or u.joker then
				continue
			end
			if t.n == u.n and t.c ~= u.c then
				for c = 1, 4 do
					if c ~= t.c and c ~= u.c then
						local req = fill(t.n, c, a, b)
						if req then
							return req
						end
					end
				end
			elseif t.c == u.c then
				local lo, hi = math.min(t.n, u.n), math.max(t.n, u.n)
				local req
				if hi - lo == 2 then
					req = fill(lo + 1, t.c, a, b)
				elseif hi - lo == 1 then
					req = fill(lo - 1, t.c, a, b) or fill(hi + 1, t.c, a, b)
				end
				if req then
					return req
				end
			end
		end
	end
	for _, g in ipairs(if p.eclipsed then {} else m.board) do
		if g.ruleId or #g.ids < 3 then
			continue
		end
		local first = m.tiles[g.ids[1]]
		local sameN, sameC = true, true
		local colors, lo, hi = {}, 14, 0
		for _, id in ipairs(g.ids) do
			local t = m.tiles[id]
			if t.joker or t.n == 0 then
				sameN, sameC = false, false
				break
			end
			sameN, sameC = sameN and t.n == first.n, sameC and t.c == first.c
			colors[t.c] = true
			lo, hi = math.min(lo, t.n), math.max(hi, t.n)
		end
		if sameN and #g.ids == 3 then
			for c = 1, 4 do
				if not colors[c] then
					local req = fill(first.n, c)
					if req then
						return req
					end
				end
			end
		elseif sameC and hi - lo == #g.ids - 1 then
			local req = fill(lo - 1, first.c) or fill(hi + 1, first.c)
			if req then
				return req
			end
		end
	end
	return nil
end

-- Do not break an existing play to fish for a new tile. Only try a swap
-- after the public board and all affordable transformations failed.
local function redraw(m, p, engine)
	local function ready(id)
		return engine.MatchState.hasAugment(p, id) and (p.roundUses[id] or 0) < engine.MatchState.maxUses(m, p, id)
	end
	if not (ready("A127") or ready("A074") or ready("A123") or ready("A103")) then
		return nil
	end
	local low1, low2, x, y = 1000, 1000, nil, nil
	local ranks, counts = {}, { 0, 0, 0, 0 }
	for _, id in ipairs(p.hand) do
		local t = m.tiles[id]
		if t.joker or t.n == 0 then
			continue
		end
		if ranks[14 - t.n] and ready("A127") then
			return { op = "use", id = "A127", tiles = { id, ranks[14 - t.n] } }
		end
		ranks[t.n] = id
		counts[t.c] += 1
		local score = affinity(m, p, id)
		if score < low1 then
			low2, y, low1, x = low1, x, score, id
		elseif score < low2 then
			low2, y = score, id
		end
	end
	if x and y and #m.pile >= 2 and (ready("A123") or ready("A074")) then
		return { op = "use", id = if ready("A123") then "A123" else "A074", tiles = { x, y } }
	end
	if x and #m.pile > 0 and ready("A103") then
		local color = 1
		for c = 2, 4 do
			if counts[c] > counts[color] then
				color = c
			end
		end
		return { op = "use", id = "A103", tile = x, color = color }
	end
	return nil
end

-- Plan only from the bot's own playable rack. Use one normal server
-- command per tick and recompute after each conversion.
local function finisherPlan(m,p)
	local u,c=p.roundUses,p.combos
	if p.retryActive or p.prison>0 or (u.silence or -1)>=(u.turns or 0) then return end
	local function play(i,ids) return {op="special",index=i,ids=ids} end
	if c.C053 and not u.used15 and #p.hand<=8 and not next(p.seals) then return play(15,{}) end
	local rack={}
	for _,id in ipairs(p.hand) do
		if not m.tiles[id].joker and not p.seals[id] then table.insert(rack,id) end
	end
	if c.C056 and not p.noteNumber and (not u.noteSeat or u.noteSeat==p.selectedTarget) and rack[1] and not p.extraTurn and (u.verdict or 0)<2 then
		return play(11,{rack[1]})
	end
	if c.C058 and not u.used4 and not p.taunt and not p.eclipsed and #m.board>=4 and #rack>=4 then
		local count=0
		for _,g in ipairs(m.board) do
			if Special.extension(m,g,rack[count+1]) then count+=1 end
			if count==4 then return play(4,{unpack(rack,1,4)}) end
		end
	end
	if c.C060 and not u.body and rack[1] then return play(10,{rack[1]}) end
	if c.C057 and not p.eclipsed and not p.taunt and u.breath~=0 then
		if not u.breath and not p.extraTurn then
			local byFace={}
			for _,id in ipairs(rack) do local t=m.tiles[id] byFace[t.c*20+t.n]=id end
			for key,id in pairs(byFace) do
				if byFace[key+1] and byFace[key+2] then return play(7,{id,byFace[key+1],byFace[key+2]}) end
			end
		elseif p.extraTurn and (u.breath==8 or u.breath==9) then
			for _,g in ipairs(m.board) do
				if not table.find(g.ids,u.anchor) then continue end
				for a,id in ipairs(rack) do
					local trial=table.clone(g.ids)
					table.insert(trial,id)
					if u.breath==8 and m.Rules.checkNormal(trial,nil,m.tiles) then return play(8,{id}) end
					if u.breath==9 then
						for b=a+1,#rack do
							trial[#g.ids+2]=rack[b]
							if m.Rules.checkNormal(trial,nil,m.tiles) then return play(9,{id,rack[b]}) end
						end
					end
				end
			end
		end
	end
	for _,i in ipairs({1,2,12,13,14,10}) do
		if u["used"..i] or not ((i<=2 and c.C051) or (i==12 and u.igris) or (i==13 and u.iron) or (i==14 and u.beru) or (i==10 and c.C060 and u.body)) then continue end
		local fixed=({[1]=1,[2]=2,[12]=3,[10]=u.bodyC})[i]
		for a,id in ipairs(rack) do
			local x=m.tiles[id]
			for b=a+1,#rack do
				local y=m.tiles[rack[b]]
				if i==10 and (id==u.body or rack[b]==u.body) then continue end
				local set=x.n==y.n and x.c~=y.c and fixed~=x.c and fixed~=y.c and (i~=10 or u.bodyN==x.n)
				local gap=math.abs(x.n-y.n)
				local run=i~=13 and x.c==y.c and (not fixed or fixed==x.c) and gap>=1 and gap<=2
				if i==10 and run then run=u.bodyN~=x.n and u.bodyN~=y.n and math.max(x.n,y.n,u.bodyN)-math.min(x.n,y.n,u.bodyN)==2 end
				if set or run then return play(i,{id,rack[b]}) end
			end
		end
	end
end

local function playTurn(m, p, state, engine, suggest, now)
	if next(p.seals) then
		p = table.clone(p)
		p.hand = engine.MatchState.playableHand(p)
	end
	local seat = p.seat
	local function send(action)
		return m:command(seat, action, now) == nil
	end
	if p.bet then
		local b=p.bet
		local lower=b.id=="A064" or b.id=="A067" or b.id=="A069"
		return send({op="bet",choice=if (b.a<b.b)==lower then 1 else 2})
	end
	if p.finish then
		if p.prison>0 or (p.roundUses.silence or -1)>=(p.roundUses.turns or 0) then return send({op="skipFinish"}) end
		return send({op="special",index=p.finish,ids={}})
	end
	if p.pendingDrawPick then
		local best, high = 1, -math.huge
		for i, id in ipairs(p.pendingDrawPick) do
			local n = affinity(m, p, id)
			if n > high then
				high, best = n, i
			end
		end
		return send({ op = "pickDraw", pick = best })
	end
	if p.combos.C055 and p.roundUses.slash then
		local seen={}
		for _,id in ipairs(p.hand) do
			local tile=m.tiles[id]
			if tile.joker or p.seals[id] then continue end
			local prior=seen[tile.n]
			if prior and m.tiles[prior].c~=tile.c and send({op="special",index=3,ids={prior,id}}) then return true end
			seen[tile.n]=id
		end
	end
	if p.prison == 0 and not p.retryActive and (m.turnDuration or 60) > 3 then
		local worst = chooseTile(m, p)
		if p.pendingReturn > 0 and #p.hand > 1 and worst and send({ op = "returnChosen", tiles = { worst } }) then
			return true
		end
		if state.usedTurn ~= m.turnId then
			state.usedTurn = m.turnId
			for _, id in ipairs(p.build) do
				if id=="A165" and p.combos.C055 then
					local n=0
					for _,g in ipairs(m.board) do for _,tid in ipairs(g.ids) do if not m.tiles[tid].special then n+=1 end end end
					if n<6 then continue end
				end
				if (p.roundUses[id] or 0) >= engine.MatchState.maxUses(m, p, id) then
					continue
				end
				local kind = m.C.byId[id].kind
				if id == "A051" or id == "A147" or id == "A172" then
					local ref = worst and chooseReference(m, p, worst, id == "A147")
					if ref then
						local act = if id == "A172"
							then { op = "use", id = id, tiles = { ref, worst } }
							else {
								op = "use",
								id = id,
								tile = worst,
								refTile = ref,
								target = engine.MatchState.defaultTarget(m, seat),
							}
						if send(act) then
							return true
						end
					end
					continue
				elseif id == "A057" then
					local ids = {}
					for _, tid in ipairs(p.lastAttackAddedIds or {}) do
						if table.find(p.hand, tid) and not m.tiles[tid].joker then
							table.insert(ids, tid)
						end
						if #ids >= math.min(2, #p.hand - 1) then
							break
						end
					end
					if #ids > 0 and #ids < #p.hand and send({ op = "use", id = id, tiles = ids }) then
						return true
					end
					continue
				elseif id == "A015" and worst and engine.MatchState.jokerRoom(m, p, 1) > 0 then
					if send({ op = "use", id = id, tile = worst }) then
						return true
					end
				elseif id == "A126" or id == "A128" then
					continue
				end
				local targeted = kind == "manual_target" or kind == "manual_instant"
				local single = kind == "manual_single" or kind == "manual_trade" or kind == "manual_scry_swap"
				if targeted or (single and worst and #p.hand > 1) then
					if
						send({
							op = "use",
							id = id,
							tile = worst,
							target = engine.MatchState.defaultTarget(m, seat),
						})
					then
						return true
					end
				end
			end
		end
	end
	local plan=finisherPlan(m,p)
	if plan and send(plan) then return true end
	local board =
		suggest(if p.eclipsed then {} else m.board, p.hand, m.tiles, p.owned, p.combos, engine.MatchState.specialRemaining(m, p), seat)
	if board and send({ op = "play", board = board }) then
		return true
	end
	if p.prison == 0 and not p.retryActive and not state.converted then
		state.converted = true
		local req = conversion(m, p, engine) or redraw(m, p, engine)
		if req and send(req) then
			return true
		end
	end
	return send({ op = if p.retryActive then "endRetry" else "draw" })
end

-- Schedule by phase and turn, not by broadcast count. At most one accepted
-- command per tick, with a visible pause for a draw or a skill.
function Bots.tick(room, now, engine, suggest)
	local m = room.match
	if m.phase == "over" or m.phase == "review" then
		return false
	end
	for i, v in ipairs(room.seats) do
		if not v.bot then
			continue
		end
		local p = m.players[i]
		local turn = m.phase == "turn"
		if turn and i ~= m.active and not p.pendingDrawPick then
			continue
		end
		if not turn and p.ready then
			continue
		end
		local state = room.botState[i]
		if not state or state.phase ~= m.phase or state.turn ~= m.turnId then
			state = { phase = m.phase, turn = m.turnId, due = now + (if turn and m.turnDuration==1 and (m.turnId+i)%3==0 then 0.3 elseif turn then 1.25 else 0.55) }
			room.botState[i] = state
		end
		if now >= state.due then
			state.due = now + (if turn then 0.85 else 0.4)
			if turn then
				return playTurn(m, p, state, engine, suggest, now)
			end
			return draftOrBuy(m, p, engine, now)
		end
	end
	return false
end

return Bots
