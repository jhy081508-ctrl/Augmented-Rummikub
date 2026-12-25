-- Exhaustive layout search behind Rules.hint. Zero Roblox globals.
local MeldValidator = require("../src/shared/MeldValidator")

-- Full search behind the hint. It walks the numbers 1 to 13 once and keeps every distinct way
-- runs can still be open, so splits, middle tiles and changes across many rows are all covered.
-- A normal row holds one joker at most, so open runs are counted by kind, one base-5 digit each:
-- 1 = one tile, 2 = one joker, 3 = two tiles, 4 = tile and joker, 5 = three or more,
-- 6 = three or more with a joker. Kinds 5 and 6 may stop here.
local BASE = 5
local DIGIT = { 1, 5, 25, 125, 625, 3125 }
local LANE = 15625
local BY_TILE = { 3, 4, 5, 6, 5, 6 }
local BY_WILD = { 4, nil, 6, nil, 6, nil }
-- Safety stops for tables with many jokers. Past them, rows with jokers are left alone.
local WORK, NODES = 12000, 5000

-- Returns the layout that plays the most hand tiles, if that is more than `floor`.
-- The second result is true when the search was too large to finish.
local function arrange(board, hand, tiles, step, floor)
	local ids, need, count, total = {}, {}, {}, {}
	for n = 0, 15 do
		ids[n], need[n], count[n], total[n] = {}, {}, {}, {}
		for c = 0, 4 do
			ids[n][c], need[n][c], count[n][c] = {}, 0, 0
		end
		for lane = 1, 4 do
			total[n][lane] = 0
		end
	end
	local function put(id, fixed)
		local t = tiles[id]
		table.insert(ids[t.n][t.c], id)
		count[t.n][t.c] += 1
		need[t.n][t.c] += if fixed then 1 else 0
		if t.n > 0 then
			total[t.n][t.c] += 1
		end
	end
	for _, group in ipairs(board) do
		for _, id in ipairs(group.ids) do
			put(id, true)
		end
	end
	for _, id in ipairs(hand) do
		put(id, false)
	end
	local wilds, wildNeed = count[0][0], need[0][0]

	-- Pack open runs, leaving out finished ones that nobody can extend.
	local function pack(kinds, room)
		local code = 0
		for kind = 1, 4 do
			if kinds[kind] >= BASE then
				return nil
			end
			code += kinds[kind] * DIGIT[kind]
		end
		local most = math.clamp(room, 0, BASE - 1)
		return code + math.min(kinds[5], most) * DIGIT[5] + math.min(kinds[6], most) * DIGIT[6]
	end

	-- Every way to place `real` tiles of number n on the open runs of one lane.
	-- A track packs runs that expect n, step runs that expect n, and step runs that expect n + 1.
	local function advance(track, real, n, lane, spare)
		local slots, found, merged = {}, {}, {}
		for from = 1, 2 do
			local code = math.floor(track / (if from == 1 then 1 else LANE)) % LANE
			for kind = 1, 6 do
				local amount = math.floor(code / DIGIT[kind]) % BASE
				if amount > 0 then
					table.insert(slots, { from = from, kind = kind, amount = amount })
				end
			end
		end
		local waiting = math.floor(track / LANE / LANE)
		-- Unfinished step runs from the previous number still claim n + 1 and n + 3.
		local claimOne = waiting % BASE + math.floor(waiting / DIGIT[2]) % BASE
		local claimShort = claimOne + math.floor(waiting / DIGIT[3]) % BASE + math.floor(waiting / DIGIT[4]) % BASE
		local room = {}
		for ahead = 1, 4 do
			room[ahead] = if n + ahead <= 13 then total[n + ahead][lane] else 0
		end
		local out = { { 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0 } }
		local moves = {}
		local function start(left, jokers)
			for wide = 0, (if step and n <= 9 then left else 0) do
				local plain = left - wide
				if plain > 0 and n > 11 then
					continue
				end
				-- A joker only has to lead a run that is pushed against the top end.
				for wildPlain = 0, (if n >= 9 and n <= 11 then spare - jokers else 0) do
					for wildWide = 0, (if step and n >= 4 and n <= 9 then spare - jokers - wildPlain else 0) do
						out[1][1] += plain
						out[1][2] += wildPlain
						out[2][1] += wide
						out[2][2] += wildWide
						local near, far = out[1], out[2]
						local nearOne, farOne = near[1] + near[2], far[1] + far[2]
						local a, b
						-- Unfinished runs need a tile at each number they wait for. Jokers fill the gaps.
						local one = nearOne + near[3] + near[4] + claimShort
						local two = nearOne + farOne + far[3] + far[4]
						local free = spare - jokers - wildPlain - wildWide
						local gaps = math.max(0, one - room[1])
							+ math.max(0, two - room[2])
							+ math.max(0, claimOne - room[3])
							+ math.max(0, farOne - room[4])
						if (n > 12 and one > 0) or (n > 11 and two > 0) or (n > 10 and claimOne > 0) then
							gaps = math.huge
						end
						if gaps <= free then
							a = pack(near, room[1] + free - one)
							b = pack(far, room[2] + free - two)
						end
						out[1][1] -= plain
						out[1][2] -= wildPlain
						out[2][1] -= wide
						out[2][2] -= wildWide
						if a and b then
							local used = jokers + wildPlain + wildWide
							local code = a + waiting * LANE + b * LANE * LANE
							local opened = plain + wide + wildPlain + wildWide
							local mark = code .. ":" .. used
							local old = merged[mark]
							if not old or opened < old.opened then
								local entry = old or {}
								if not old then
									merged[mark] = entry
									table.insert(found, entry)
								end
								entry.track, entry.jokers, entry.opened = code, used, opened
								entry.moves = table.clone(moves)
								entry.new = { plain, wildPlain, wide, wildWide }
							end
						end
					end
				end
			end
		end
		local function visit(at, left, jokers)
			local slot = slots[at]
			if not slot then
				start(left, jokers)
				return
			end
			local kind, open = slot.kind, out[slot.from]
			for real2 = 0, math.min(left, slot.amount) do
				local rest = slot.amount - real2
				local byTile, byWild = BY_TILE[kind], BY_WILD[kind]
				for wild = (if kind >= 5 then 0 else rest), rest do
					if jokers + wild > spare or (wild > 0 and not byWild) then
						break
					end
					open[byTile] += real2
					if wild > 0 then
						open[byWild] += wild
					end
					table.insert(moves, { slot.from, kind, real2, wild, byTile, byWild })
					visit(at + 1, left - real2, jokers + wild)
					table.remove(moves)
					open[byTile] -= real2
					if wild > 0 then
						open[byWild] -= wild
					end
				end
			end
		end
		visit(1, real, 0)
		return found
	end

	-- Every way to spend number n on sets: tiles per color, number of sets and jokers in them.
	local function setsFor(n)
		local options = {}
		local have = count[n]
		for a = 0, have[1] do
			for b = 0, have[2] do
				for c = 0, have[3] do
					for d = 0, have[4] do
						local spend, sum = { a, b, c, d }, a + b + c + d
						for m = math.max(a, b, c, d), math.min(math.floor(sum / 2), math.floor((sum + wilds) / 3)) do
							for jokers = math.max(0, 3 * m - sum), math.min(wilds, m, 4 * m - sum) do
								table.insert(options, {
									spend = spend,
									sum = sum,
									sets = m,
									jokers = jokers,
								})
							end
						end
					end
				end
			end
		end
		return options
	end

	local options, caches = {}, {}
	for n = 1, 13 do
		options[n], caches[n] = setsFor(n), {}
	end
	local function ways(n, lane, track, real, spare)
		local mark = (track * 4 + lane - 1) .. ":" .. real * 200 + spare
		local list = caches[n][mark]
		if not list then
			list = advance(track, real, n, lane, spare)
			caches[n][mark] = list
		end
		return list
	end

	-- One color on its own is small enough to map completely. Nodes are its open runs before
	-- number n, edges are the ways to spend n on sets, runs and jokers.
	local entry, sequence = {}, {}
	local setPrice, jokerPrice, restPrice = {}, 0, {}
	local function mapLane(lane)
		local nodes = {}
		local function visit(n, track, used)
			nodes[n] = nodes[n] or {}
			-- Jokers spent so far are part of the node, which keeps joker-heavy hands small.
			local mark = track .. ":" .. used
			local node = nodes[n][mark]
			if node then
				return node
			end
			if #sequence > NODES then
				return { dead = true }
			end
			node = { n = n, lane = lane, edges = {}, gain = 0, dead = false }
			nodes[n][mark] = node
			if n == 14 then
				return node
			end
			local have, must = count[n][lane], need[n][lane]
			for spend = 0, have do
				local partners = wilds
				for color = 1, 4 do
					partners += if color == lane then 0 else math.min(spend, count[n][color])
				end
				if partners < 2 * spend then
					break
				end
				for real = math.max(0, must - spend), have - spend do
					for _, way in ipairs(ways(n, lane, track, real, wilds - used)) do
						local target = if used + way.jokers <= wilds
							then visit(n + 1, way.track, used + way.jokers)
							else nil
						if target and not target.dead then
							table.insert(node.edges, {
								spend = spend,
								jokers = way.jokers,
								gain = spend + real - must + way.jokers,
								target = target,
								way = way,
							})
						end
					end
				end
			end
			node.dead = #node.edges == 0
			if #sequence > NODES then
				node.dead = true
			end
			-- Children are finished first, so this order works for the backward pass.
			table.insert(sequence, node)
			return node
		end
		return visit(1, 0, 0)
	end
	-- Colors only meet in sets and in the shared jokers. Pricing both lets every color be judged
	-- alone, and the sum is an upper limit on the hand tiles that can still be played.
	local function appraise()
		for _, node in ipairs(sequence) do
			local top, choice = -math.huge, nil
			local price = setPrice[node.n][node.lane]
			for _, edge in ipairs(node.edges) do
				local gain = edge.gain + price * edge.spend - jokerPrice * edge.jokers + edge.target.gain
				if gain > top then
					top, choice = gain, edge
				end
			end
			node.gain, node.choice = top, choice
		end
		restPrice[14] = 0
		local chosen = {}
		for n = 13, 1, -1 do
			local top = -math.huge
			for _, option in ipairs(options[n]) do
				local gain = option.jokers * (1 - jokerPrice)
				for color = 1, 4 do
					gain -= setPrice[n][color] * option.spend[color]
				end
				if gain > top then
					top, chosen[n] = gain, option
				end
			end
			restPrice[n] = restPrice[n + 1] + top
		end
		return chosen
	end
	local function bound(n, state)
		if n > 13 then
			return if state.jokers >= wildNeed then state.played + state.jokers - wildNeed else nil
		end
		local sum = state.played + state.jokers - wildNeed + restPrice[n] + jokerPrice * (wilds - state.jokers)
		for _, node in ipairs(state.tracks) do
			sum += node.gain
		end
		return math.floor(sum + 1e-6)
	end
	local first = { tracks = { 0 }, jokers = 0, played = 0 }
	do
		for lane = 1, 4 do
			entry[lane] = mapLane(lane)
			if entry[lane].dead then
				return nil, #sequence > NODES
			end
		end
		first.tracks = entry
		for n = 1, 13 do
			setPrice[n] = { 0, 0, 0, 0 }
		end
		local lowest, saved, stale, pace = math.huge, nil, 0, 1
		for _ = 1, 80 do
			local chosen = appraise()
			local limit = -wildNeed + restPrice[1] + jokerPrice * wilds
			for lane = 1, 4 do
				limit += entry[lane].gain
			end
			if limit < lowest - 1e-3 then
				lowest, stale = limit, 0
				saved = { jokerPrice }
				for n = 1, 13 do
					table.insert(saved, table.clone(setPrice[n]))
				end
			else
				stale += 1
				if stale % 4 == 0 then
					pace /= 2
				end
			end
			if lowest < floor + 1 - 1e-6 then
				return nil
			end
			-- Raise the price where sets ask for more than the colors offer, and the reverse.
			local slope, size, spare = {}, 0, wilds
			for n = 1, 13 do
				slope[n] = {}
				spare -= chosen[n].jokers
				for lane = 1, 4 do
					slope[n][lane] = -chosen[n].spend[lane]
				end
			end
			for lane = 1, 4 do
				local node = entry[lane]
				while node.choice do
					slope[node.n][lane] += node.choice.spend
					spare -= node.choice.jokers
					node = node.choice.target
				end
				for n = 1, 13 do
					size += slope[n][lane] ^ 2
				end
			end
			size += spare ^ 2
			if size == 0 then
				break
			end
			local stride = pace * math.max(limit - floor - 0.5, 0.1) / size
			for n = 1, 13 do
				for lane = 1, 4 do
					setPrice[n][lane] -= stride * slope[n][lane]
				end
			end
			jokerPrice -= stride * spare
			if wildNeed < wilds then
				jokerPrice = math.max(0, jokerPrice)
			end
		end
		jokerPrice = saved[1]
		for n = 1, 13 do
			setPrice[n] = saved[n + 1]
		end
		appraise()
	end

	-- Best first: exhaust every state that could reach `goal` tiles before settling for one less.
	local queue, best, work = {}, nil, 0
	local seen = {}
	for n = 1, 14 do
		seen[n] = {}
	end
	local serial = 0
	local function push(n, state)
		local mark = tostring(state.jokers)
		for _, track in ipairs(state.tracks) do
			if not track.id then
				serial += 1
				track.id = serial
			end
			mark ..= "," .. track.id
		end
		local old = seen[n][mark]
		if old and old >= state.played then
			return
		end
		local goal = bound(n, state)
		if not goal or goal <= floor then
			return
		end
		seen[n][mark] = state.played
		queue[goal] = queue[goal] or {}
		queue[goal][n] = queue[goal][n] or {}
		table.insert(queue[goal][n], state)
	end
	local function expand(n, state)
		for _, option in ipairs(options[n]) do
			if state.jokers + option.jokers > wilds then
				continue
			end
			local tracks, picks = {}, {}
			local function lay(lane, jokers, played)
				if lane > 4 then
					work += 1
					push(n + 1, {
						tracks = table.clone(tracks),
						picks = table.clone(picks),
						jokers = jokers,
						played = played,
						option = option,
						prev = state,
					})
				else
					for _, edge in ipairs(state.tracks[lane].edges) do
						if edge.spend == option.spend[lane] and jokers + edge.jokers <= wilds then
							tracks[lane], picks[lane] = edge.target, edge.way
							lay(lane + 1, jokers + edge.jokers, played + edge.gain - edge.jokers)
						end
					end
				end
			end
			lay(1, state.jokers + option.jokers, state.played)
		end
	end
	push(1, first)
	for goal = #hand, floor + 1, -1 do
		local levels = queue[goal]
		while levels and not best do
			-- Deepest first reaches a full layout quickly when one exists.
			local n = 14
			while n > 0 and not (levels[n] and #levels[n] > 0) do
				n -= 1
			end
			if n == 0 then
				break
			end
			local state = table.remove(levels[n])
			if n == 14 then
				best = state
			else
				expand(n, state)
			end
			if work > WORK then
				return nil, true
			end
		end
		queue[goal] = nil
		if best then
			break
		end
	end
	if not best then
		return nil
	end

	-- Replay the winning path with tile values.
	local path = {}
	local cursor = best
	while cursor.prev do
		table.insert(path, 1, cursor)
		cursor = cursor.prev
	end
	local layout, runs = {}, {}
	for lane = 1, 4 do
		runs[lane] = { { {}, {}, {}, {}, {}, {} }, { {}, {}, {}, {}, {}, {} }, { {}, {}, {}, {}, {}, {} } }
	end
	local taken = {}
	local function draw(n, c)
		local mark = n * 5 + c
		taken[mark] = (taken[mark] or 0) + 1
		return ids[n][c][taken[mark]]
	end
	for n, state in ipairs(path) do
		local option = state.option
		local made = {}
		for i = 1, option.sets do
			made[i] = {}
			table.insert(layout, made[i])
		end
		local function smallest()
			table.sort(made, function(a, b)
				return #a < #b
			end)
		end
		for color = 1, 4 do
			smallest()
			for i = 1, option.spend[color] do
				table.insert(made[i], draw(n, color))
			end
		end
		smallest()
		for i = 1, option.jokers do
			table.insert(made[i], draw(0, 0))
		end
		for lane = 1, 4 do
			local pick = state.picks[lane]
			local open = runs[lane]
			local out = { { {}, {}, {}, {}, {}, {} }, { {}, {}, {}, {}, {}, {} } }
			local amount = pick.new[1] + pick.new[3]
			for _, move in ipairs(pick.moves) do
				amount += move[3]
			end
			-- Table tiles always sit at the front of ids, so they are used before hand tiles.
			local supply = {}
			for _ = 1, amount do
				table.insert(supply, draw(n, lane))
			end
			for _, move in ipairs(pick.moves) do
				local from, kind, real, wild, byTile, byWild = table.unpack(move)
				for i = 1, real + wild do
					local run = table.remove(open[from][kind])
					table.insert(run, if i <= real then table.remove(supply) else draw(0, 0))
					table.insert(out[from][if i <= real then byTile else byWild], run)
				end
			end
			for i, amountNew in ipairs(pick.new) do
				for _ = 1, amountNew do
					local run = { if i % 2 == 1 then table.remove(supply) else draw(0, 0) }
					table.insert(layout, run)
					table.insert(out[if i <= 2 then 1 else 2][if i % 2 == 1 then 1 else 2], run)
				end
			end
			runs[lane] = { out[1], open[3], out[2] }
		end
	end

	-- Equal tiles are interchangeable. Give untouched rows their own tiles back.
	local function face(group)
		local list = {}
		for i, id in ipairs(group) do
			list[i] = tiles[id].n * 5 + tiles[id].c
		end
		table.sort(list)
		return table.concat(list, ",")
	end
	local function solve(group)
		return MeldValidator.inferBinding(group, tiles, {}, {})
			or (step and MeldValidator.inferBinding(group, tiles, { A084 = true }, {}, "A084"))
	end
	-- Join runs that simply continue each other.
	local function ends(row)
		local first, last = row.orderedIds[1], row.orderedIds[#row.orderedIds]
		local a = if row.jokers and row.jokers[first] then row.jokers[first] else tiles[first]
		local b = if row.jokers and row.jokers[last] then row.jokers[last] else tiles[last]
		return a, b
	end
	local rows = {}
	for _, group in ipairs(layout) do
		local row = solve(group)
		if not row then
			return nil
		end
		table.insert(rows, row)
	end
	local joined = true
	while joined do
		joined = false
		for i, x in ipairs(rows) do
			for j, y in ipairs(rows) do
				if i == j or x.ruleId ~= y.ruleId or x.kind == "set" or y.kind == "set" or (x.jokers and y.jokers) then
					continue
				end
				local _, tail = ends(x)
				local head = ends(y)
				if tail.c == head.c and head.n == tail.n + (if x.ruleId then 2 else 1) then
					local whole = table.clone(x.orderedIds)
					table.move(y.orderedIds, 1, #y.orderedIds, #whole + 1, whole)
					local row = solve(whole)
					if row then
						rows[i] = row
						table.remove(rows, j)
						joined = true
						break
					end
				end
			end
			if joined then
				break
			end
		end
	end

	local spare, faces, result = {}, {}, {}
	for _, row in ipairs(rows) do
		local f = face(row.orderedIds)
		faces[f] = faces[f] or {}
		table.insert(faces[f], row)
		for _, id in ipairs(row.orderedIds) do
			spare[id] = true
		end
	end
	local settled = {}
	for _, group in ipairs(board) do
		local same = faces[face(group.ids)]
		if same and #same > 0 then
			settled[table.remove(same)] = true
			table.insert(result, MeldValidator.copyGroup(group))
			for _, id in ipairs(group.ids) do
				spare[id] = nil
			end
		end
	end
	local left = {}
	local function release(ids)
		for _, id in ipairs(ids) do
			if spare[id] then
				local f = tiles[id].n * 5 + tiles[id].c
				left[f] = left[f] or {}
				table.insert(left[f], id)
			end
		end
	end
	release(hand)
	for _, group in ipairs(board) do
		release(group.ids)
	end
	for _, row in ipairs(rows) do
		if not settled[row] then
			local fixed = {}
			for i, id in ipairs(row.orderedIds) do
				fixed[i] = table.remove(left[tiles[id].n * 5 + tiles[id].c])
			end
			local final = solve(fixed)
			if not final then
				return nil
			end
			table.insert(result, { ids = final.orderedIds, jokers = final.jokers, ruleId = final.ruleId })
		end
	end
	return result
end

return arrange
