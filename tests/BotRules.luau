-- Offline bot and regression helper. Excluded from the Rojo DataModel.
local Rules=table.clone(require("../src/shared/Rules"))
local MeldValidator=Rules.MeldValidator
local arrange=require("./HintSolver")

Rules.quick = require("../src/server/Suggest")(MeldValidator)

-- Number patterns of the special rules, as { number, color slot } lists.
-- Slots with the same letter share a color, different letters differ, "*" is any color.
local function specialPatterns(rule)
	local list = {}
	local function run(length, first, gap, wrap, color)
		local slots = {}
		for k = 0, length - 1 do
			local n = first + k * gap
			if n > 13 then
				if not wrap then
					return
				end
				n = (n - 1) % 13 + 1
			end
			table.insert(slots, { n, color })
		end
		table.insert(list, slots)
	end
	for first = 1, 13 do
		if rule == "A081" then
			run(3, first, 1, false, "*")
		elseif rule == "A083" then
			for length = 5, 3, -1 do
				run(length, first, 1, false, "*")
			end
		elseif rule == "A082" and first >= 12 then
			run(3, first, 1, true, "a")
		elseif rule == "A089" then
			for length = 13, 3, -1 do
				if first + length - 1 > 13 then
					run(length, first, 1, true, "a")
				end
			end
		elseif rule == "C030" then
			for length = 5, 3, -1 do
				run(length, first, 2, true, "*")
			end
		elseif rule == "A018" then
			for length = 6, 4, -1 do
				run(length, first, 1, false, "a")
			end
			table.insert(list, { { first, "a" }, { first, "b" }, { first, "c" }, { first, "d" } })
		elseif rule == "A085" then
			for other = first + 1, 13 do
				table.insert(list, { { first, "a" }, { first, "b" }, { other, "c" }, { other, "d" } })
			end
		elseif rule == "A086" then
			for _, other in ipairs({ first - 1, first + 1 }) do
				if other >= 1 and other <= 13 then
					table.insert(list, { { first, "a" }, { other, "a" }, { first, "a" } })
				end
			end
		elseif rule == "A087" then
			for other = first + 3, 12 do
				table.insert(list, { { first, "a" }, { first + 1, "a" }, { other, "a" }, { other + 1, "a" } })
			end
		elseif rule == "A088" then
			table.insert(list, { { first, "a" }, { first, "a" }, { first, "b" }, { first, "c" } })
			table.insert(list, { { first, "a" }, { first, "a" }, { first, "b" } })
		elseif rule == "A090" and first <= 9 then
			table.insert(list, { { first, "a" }, { first + 1, "a" }, { first + 3, "a" }, { first + 4, "a" } })
		elseif rule == "A111" then
			table.insert(list, { { first, "a" }, { first, "b" } })
			if first < 13 then
				table.insert(list, { { first, "a" }, { first + 1, "a" } })
			end
		end
	end
	return list
end
local PATTERNS = {}
for _, rule in ipairs(MeldValidator.SPECIAL_ORDER) do
	if rule ~= "A084" then
		PATTERNS[rule] = specialPatterns(rule)
	end
end

-- Best layout for the hand, or nil when nothing can be played.
function Rules.hint(oldBoard, handIds, tiles, owned, activeCombos, specialRemaining, seat)
	oldBoard, owned, activeCombos = oldBoard or {}, owned or {}, activeCombos or {}
	specialRemaining = specialRemaining or {}
	local hand, handSet = {}, {}
	for _, id in ipairs(handIds or {}) do
		if tiles[id] and not handSet[id] then
			handSet[id] = true
			table.insert(hand, id)
		end
	end
	local best, played = nil, 0
	local function consider(layout)
		local res = layout
			and MeldValidator.validate(oldBoard, handSet, handSet, tiles, layout, owned, activeCombos, specialRemaining, seat)
		if res and res.placedCount > played then
			best, played = res.board, res.placedCount
			return true
		end
		return false
	end
	-- The greedy answer moves fewer tiles, so it wins ties.
	consider(Rules.quick(oldBoard, hand, tiles, owned, activeCombos, specialRemaining, seat))

	local step = owned.A084 == true
	local special, common = {}, {}
	for _, group in ipairs(oldBoard) do
		local free = not group.ruleId or (step and group.ruleId == "A084")
		table.insert(if free then common else special, MeldValidator.copyGroup(group))
	end

	-- Search everything that is not in `fixed`. `broken` marks special rows to take apart.
	local function try(broken, fixed)
		local gone, extra = {}, 0
		for _, group in ipairs(fixed) do
			for _, id in ipairs(group.ids) do
				gone[id] = true
				extra += if handSet[id] then 1 else 0
			end
		end
		local open, kept = {}, table.clone(fixed)
		local function add(group)
			local ids, whole = {}, true
			for _, id in ipairs(group.ids) do
				if gone[id] then
					whole = false
				else
					table.insert(ids, id)
				end
			end
			if #ids > 0 then
				table.insert(open, if whole then group else { ids = ids })
			end
		end
		for _, group in ipairs(common) do
			add(group)
		end
		for i, group in ipairs(special) do
			if broken[i] then
				add(group)
			else
				table.insert(kept, group)
			end
		end
		local pool = {}
		for _, id in ipairs(hand) do
			if not gone[id] then
				table.insert(pool, id)
			end
		end
		local floor = played - extra
		if #pool <= floor then
			return false
		end
		local layout, tooBig = arrange(open, pool, tiles, step, floor)
		if tooBig then
			-- Too many jokers to finish. Leave complete rows with a joker where they are.
			local plain = {}
			for _, group in ipairs(open) do
				table.insert(if group.jokers and not group.ruleId then kept else plain, group)
			end
			layout = arrange(plain, pool, tiles, step, floor)
		end
		if not layout then
			return false
		end
		for _, group in ipairs(kept) do
			table.insert(layout, group)
		end
		return consider(layout)
	end

	-- Take apart as few special rows as possible.
	try({}, {})
	local usable, tries = math.min(#special, 6), 0
	for size = 1, usable do
		for mask = 1, 2 ^ usable - 1 do
			local broken, amount = {}, 0
			for i = 1, usable do
				if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then
					broken[i] = true
					amount += 1
				end
			end
			if amount == size and tries < 12 and played < #hand then
				tries += 1
				try(broken, {})
			end
		end
	end

	-- New special rows: fix one, then search the rest around it.
	local rules = {}
	for _, rule in ipairs(MeldValidator.SPECIAL_ORDER) do
		if PATTERNS[rule] and MeldValidator.ownsRule(rule, owned, activeCombos) then
			table.insert(rules, rule)
		end
	end
	if #rules == 0 then
		return best
	end
	local function candidates(fixed)
		local busy, spent = {}, {}
		for _, group in ipairs(fixed) do
			spent[group.ruleId] = (spent[group.ruleId] or 0) + 1
			for _, id in ipairs(group.ids) do
				busy[id] = true
			end
		end
		-- Hand tiles first, then tiles of normal rows. One color per entry is enough.
		local mine, table_, jokers = {}, {}, {}
		local function index(into, id)
			local t = tiles[id]
			if busy[id] then
				return
			elseif MeldValidator.isJokerTile(t) then
				if handSet[id] then
					table.insert(jokers, id)
				end
				return
			end
			into[t.n] = into[t.n] or { {}, {}, {}, {} }
			table.insert(into[t.n][t.c], id)
		end
		for _, id in ipairs(hand) do
			index(mine, id)
		end
		for _, group in ipairs(common) do
			for _, id in ipairs(group.ids) do
				index(table_, id)
			end
		end
		local found = {}
		for _, rule in ipairs(rules) do
			local quota = MeldValidator.SPECIAL_QUOTA[rule]
			local remain = if quota then (specialRemaining[rule] or quota.max) - (spent[rule] or 0) else 1
			if remain <= 0 then
				continue
			end
			local allowed = if rule == "A018" then 2 elseif rule == "A086" or rule == "A111" then 0 else 1
			if rule == "A018" and #jokers < 2 then
				continue
			end
			for _, slots in ipairs(PATTERNS[rule]) do
				local count = 0
				local ids, bind, color, used = {}, {}, {}, {}
				local function fill(at, own, borrowed, wild)
					if count >= 4 then
						return
					end
					local slot = slots[at]
					if not slot then
						if own > 0 and (rule ~= "A018" or wild == 2) then
							count += 1
							table.insert(found, {
								own = own,
								value = own * 10 - borrowed - wild * 3,
								group = {
									ids = table.clone(ids),
									jokers = if wild > 0 then table.clone(bind) else nil,
									ruleId = rule,
									owner = seat,
								},
							})
						end
						return
					end
					local n, mark = slot[1], slot[2]
					for source = 1, 2 do
						local shelf = (if source == 1 then mine else table_)[n]
						if not shelf or (source == 2 and borrowed >= 2) then
							continue
						end
						for c = 1, 4 do
							local fits = mark == "*" or color[mark] == c
							if not fits and not color[mark] then
								fits = true
								for other, taken in pairs(color) do
									-- Pairs in A085 only need different colors within a pair.
									if taken == c and (rule ~= "A085" or (other > "b") == (mark > "b")) then
										fits = false
									end
								end
							end
							if not fits then
								continue
							end
							for _, id in ipairs(shelf[c]) do
								if not used[id] then
									local fresh = mark ~= "*" and not color[mark]
									if fresh then
										color[mark] = c
									end
									used[id] = true
									table.insert(ids, id)
									fill(
										at + 1,
										own + (if source == 1 then 1 else 0),
										borrowed + (if source == 2 then 1 else 0),
										wild
									)
									table.remove(ids)
									used[id] = nil
									if fresh then
										color[mark] = nil
									end
									break
								end
							end
						end
					end
					if wild < allowed and jokers[wild + 1] then
						local id = jokers[wild + 1]
						local c = if mark == "*" then 1 else color[mark]
						if not c then
							for try_ = 1, 4 do
								local free = true
								for _, taken in pairs(color) do
									free = free and taken ~= try_
								end
								if free then
									c = try_
									break
								end
							end
						end
						if c and (mark == "*" or color[mark]) or (c and slots[1][1] == slots[2][1]) then
							local fresh = mark ~= "*" and not color[mark]
							if fresh then
								color[mark] = c
							end
							bind[id] = { n = n, c = c }
							table.insert(ids, id)
							fill(at + 1, own + 1, borrowed, wild + 1)
							table.remove(ids)
							bind[id] = nil
							if fresh then
								color[mark] = nil
							end
						end
					end
				end
				fill(1, 0, 0, 0)
			end
		end
		table.sort(found, function(a, b)
			return a.value > b.value
		end)
		return found
	end
	local fixed = {}
	for _ = 1, 3 do
		local list, winner = candidates(fixed), nil
		for i = 1, math.min(#list, 24) do
			if played >= #hand then
				break
			end
			local group = list[i].group
			if MeldValidator.checkSpecial(group.ruleId, group.ids, group.jokers, tiles) then
				local trial = table.clone(fixed)
				table.insert(trial, group)
				-- With nothing else to add, the special row on its own may already be better.
				if try({}, trial) then
					winner = group
				else
					local alone = {}
					local gone = {}
					for _, g in ipairs(trial) do
						table.insert(alone, g)
						for _, id in ipairs(g.ids) do
							gone[id] = true
						end
					end
					local clean = true
					for _, g in ipairs(oldBoard) do
						for _, id in ipairs(g.ids) do
							clean = clean and not gone[id]
						end
						table.insert(alone, MeldValidator.copyGroup(g))
					end
					if clean and consider(alone) then
						winner = group
					end
				end
			end
		end
		if not winner then
			break
		end
		table.insert(fixed, winner)
	end
	return best
end

return Rules
