-- Hint coverage: known misses, then random tables checked by brute force.
local Rules = require("../src/shared/Rules")
local tiles, nextId = {}, 0
local function make(list)
	local ids = {}
	for _, item in ipairs(list) do
		nextId += 1
		local c, n = item[1], item[2]
		tiles[nextId] = { id = nextId, n = n, c = c, joker = n == 0 }
		table.insert(ids, nextId)
	end
	return ids
end
local function row(list, rule)
	local ids = make(list)
	local res = Rules.inferBinding(ids, tiles, if rule then { [rule] = true } else {}, {}, rule)
	assert(res, "bad row in test")
	return { ids = res.orderedIds, jokers = res.jokers, ruleId = res.ruleId, owner = if rule then 2 else nil }
end
local function play(name, board, hand, expected, owned, combos)
	local set = {}
	for _, id in ipairs(hand) do
		set[id] = true
	end
	local layout = Rules.hint(board, hand, tiles, owned, combos, {}, 1)
	local placed = 0
	if layout then
		local res, err = Rules.validate(board, set, set, tiles, layout, owned, combos, {}, 1)
		assert(res, name .. ": " .. tostring(err))
		placed = res.placedCount
	end
	assert(placed == expected, string.format("%s: %d placed, expected %d", name, placed, expected))
	print("PASS", name)
end
-- Colors: 1 red, 2 blue, 3 black, 4 orange. Number 0 is a joker.
play("set in hand beats extending a run", { row({ { 1, 4 }, { 1, 5 }, { 1, 6 } }) }, make({ { 1, 7 }, { 2, 7 }, { 3, 7 } }), 3)
play("run in hand beats extending a set", { row({ { 1, 3 }, { 3, 3 }, { 4, 3 } }) }, make({ { 2, 3 }, { 2, 4 }, { 2, 5 } }), 3)
play("run gives a tile to a set", {}, make({ { 1, 3 }, { 1, 4 }, { 1, 5 }, { 1, 6 }, { 2, 6 }, { 3, 6 } }), 6)
play("four of a kind gives a tile to a run", {}, make({ { 1, 7 }, { 2, 7 }, { 3, 7 }, { 4, 7 }, { 1, 8 }, { 1, 9 } }), 6)
play("split a long table run", { row({ { 1, 1 }, { 1, 2 }, { 1, 3 }, { 1, 4 }, { 1, 5 } }) }, make({ { 1, 3 } }), 1)
play("borrow from two table runs", {
	row({ { 1, 3 }, { 1, 4 }, { 1, 5 }, { 1, 6 } }),
	row({ { 2, 3 }, { 2, 4 }, { 2, 5 }, { 2, 6 } }),
}, make({ { 3, 6 } }), 1)
play("one joker per row", {}, make({ { 1, 5 }, { 1, 6 }, { 0, 0 }, { 0, 0 } }), 3)
play("each joker in its own row", {}, make({ { 1, 5 }, { 1, 6 }, { 0, 0 }, { 0, 0 }, { 2, 9 }, { 3, 9 } }), 6)
play("free a table joker", { row({ { 1, 5 }, { 0, 0 }, { 1, 7 } }) }, make({ { 1, 6 }, { 3, 9 }, { 3, 10 } }), 3)
play("nothing to play", {}, make({ { 1, 5 }, { 2, 6 }, { 3, 9 } }), 0)
play("mixed colors", {}, make({ { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }), 4, { A083 = true })
play("mixed colors next to a normal run", {}, make({ { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 1 }, { 4, 2 }, { 4, 3 } }), 6, { A081 = true })
play("mixed colors with a joker", {}, make({ { 1, 5 }, { 0, 0 }, { 3, 7 } }), 3, { A083 = true })
play("steps of two", {}, make({ { 1, 5 }, { 1, 7 }, { 1, 9 }, { 1, 11 } }), 4, { A084 = true })
play("steps of two over a set", {}, make({ { 1, 5 }, { 1, 7 }, { 1, 9 }, { 2, 9 }, { 3, 9 }, { 4, 9 } }), 6, { A084 = true })
play("wrap around", {}, make({ { 1, 12 }, { 1, 13 }, { 1, 1 } }), 3, { A082 = true })
play("two pairs", {}, make({ { 1, 7 }, { 2, 7 }, { 1, 9 }, { 4, 9 } }), 4, { A085 = true })
play("mirror", {}, make({ { 1, 5 }, { 1, 6 }, { 1, 5 } }), 3, { A086 = true })
play("links", {}, make({ { 1, 1 }, { 1, 2 }, { 1, 5 }, { 1, 6 } }), 4, { A087 = true })
play("double color", {}, make({ { 1, 7 }, { 1, 7 }, { 2, 7 } }), 3, { A088 = true })
play("gap", {}, make({ { 1, 1 }, { 1, 2 }, { 1, 4 }, { 1, 5 } }), 4, { A090 = true })
play("two tiles", {}, make({ { 1, 5 }, { 1, 6 } }), 2, { A111 = true })
play("two jokers", {}, make({ { 1, 5 }, { 1, 6 }, { 0, 0 }, { 0, 0 } }), 4, { A018 = true })
play("another player's special row stays", { row({ { 1, 3 }, { 2, 4 }, { 3, 5 } }, "A083") }, make({ { 1, 9 }, { 2, 9 }, { 3, 9 } }), 3)
play("another player's special row comes apart", { row({ { 1, 3 }, { 2, 4 }, { 3, 5 } }, "A083") }, make({
	{ 1, 4 }, { 1, 5 }, { 2, 3 }, { 2, 5 }, { 3, 3 }, { 3, 4 },
}), 6)
do
	-- String keys, as they arrive through a RemoteEvent.
	local special = row({ { 1, 3 }, { 0, 0 }, { 3, 5 } }, "A083")
	local keyed = {}
	for id, b in pairs(special.jokers) do
		keyed[tostring(id)] = b
	end
	special.jokers = keyed
	play("special row with a joker from the network", { special }, make({ { 1, 7 }, { 2, 7 }, { 3, 7 } }), 3)
end

-- Brute force: best number of hand tiles over all partitions into normal rows.
local function brute(board, hand)
	local all, must = {}, {}
	for _, g in ipairs(board) do
		for _, id in ipairs(g.ids) do
			table.insert(all, id)
			must[id] = true
		end
	end
	for _, id in ipairs(hand) do
		table.insert(all, id)
	end
	table.sort(all, function(a, b)
		if (must[a] or false) ~= (must[b] or false) then
			return must[a] == true
		end
		return a < b
	end)
	local groups, by = {}, {}
	local function grow(at, ids)
		if #ids >= 3 and Rules.inferBinding(ids, tiles, {}, {}) then
			local set = table.clone(ids)
			table.insert(groups, set)
			for _, id in ipairs(set) do
				by[id] = by[id] or {}
				table.insert(by[id], set)
			end
		end
		if #ids < 5 then
			for i = at, #all do
				table.insert(ids, all[i])
				grow(i + 1, ids)
				table.remove(ids)
			end
		end
	end
	grow(1, {})
	local used, best = {}, -1
	local function cover(at, played)
		while all[at] and used[all[at]] do
			at += 1
		end
		if not all[at] then
			best = math.max(best, played)
			return
		end
		local id = all[at]
		for _, g in ipairs(by[id] or {}) do
			local free, own = true, 0
			for _, x in ipairs(g) do
				free = free and not used[x]
				own += if must[x] then 0 else 1
			end
			if free then
				for _, x in ipairs(g) do
					used[x] = true
				end
				cover(at + 1, played + own)
				for _, x in ipairs(g) do
					used[x] = nil
				end
			end
		end
		if not must[id] then
			used[id] = true
			cover(at + 1, played)
			used[id] = nil
		end
	end
	cover(1, 0)
	return best
end
math.randomseed(7)
local rounds = tonumber((...)) or 120
for case = 1, rounds do
	table.clear(tiles)
	nextId = 0
	local board = {}
	for _ = 1, math.random(0, 2) do
		local n, c = math.random(1, 6), math.random(1, 3)
		local list = if math.random(2) == 1
			then { { c, n }, { c, n + 1 }, { c, n + 2 } }
			else { { 1, n }, { 2, n }, { 3, n } }
		if math.random(4) == 1 then
			list[math.random(3)] = { 0, 0 }
		end
		table.insert(board, row(list))
	end
	local list = {}
	for _ = 1, math.random(3, 8) do
		table.insert(list, if math.random(9) == 1 then { 0, 0 } else { math.random(1, 3), math.random(1, 8) })
	end
	local hand = make(list)
	local set = {}
	for _, id in ipairs(hand) do
		set[id] = true
	end
	local layout = Rules.hint(board, hand, tiles, {}, {}, {}, 1)
	local got = 0
	if layout then
		got = assert(Rules.validate(board, set, set, tiles, layout, {}, {}, {}, 1)).placedCount
	end
	local best = brute(board, hand)
	assert(got == best, string.format("case %d: hint %d, best %d", case, got, best))
end
print("PASS", rounds, "random tables match brute force")
