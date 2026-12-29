-- RUMMY CHAOS TilePool: 106 unique IDs, seeded PRNG, draw/exchange/convert/jokerize.
-- Zero Roblox globals.

local TilePool = {}

function TilePool.makeRng(seedOrFn)
	if type(seedOrFn) == "function" then
		return {
			seed = 0,
			nextInt = function(n)
				return seedOrFn(n)
			end,
		}
	end
	local rawSeed: any = seedOrFn
	local seed = if type(rawSeed) == "number" then math.floor(math.abs(rawSeed)) % 2147483647 else math.random(1, 2147483646)
	if seed == 0 then
		seed = 1234567
	end
	local state = seed
	local function nextInt(n)
		if n <= 1 then
			return 1
		end
		-- xorshift32 (pure Luau bit32, deterministic across CLI & Roblox)
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		state = bit32.band(state, 0x7FFFFFFF)
		return (state % n) + 1
	end
	return {
		seed = seed,
		nextInt = nextInt,
	}
end

function TilePool.newDeck()
	local tiles = {}
	local id = 0
	for _copy = 1, 2 do
		for c = 1, 4 do
			for n = 1, 13 do
				id += 1
				tiles[id] = {
					id = id,
					baseN = n,
					baseC = c,
					baseJoker = false,
					n = n,
					c = c,
					joker = false,
					converted = false,
				}
			end
		end
	end
	for _j = 1, 2 do
		id += 1
		tiles[id] = {
			id = id,
			baseN = 0,
			baseC = 0,
			baseJoker = true,
			n = 0,
			c = 0,
			joker = true,
			converted = false,
		}
	end
	return tiles
end

function TilePool.shuffle(list, rng)
	for i = #list, 2, -1 do
		local j = rng(i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

function TilePool.resetRound(tiles, rng)
	local pile = {}
	for id, t in ipairs(tiles) do
		t.n = t.baseN
		t.c = t.baseC
		t.joker = t.baseJoker
		t.converted = false
		t.placedBy = nil
		t.jokerFromN, t.jokerFromC = nil, nil
		pile[id] = id
	end
	return TilePool.shuffle(pile, rng)
end

function TilePool.draw(pile, count)
	local drawn = {}
	local actual = math.min(math.max(0, count), #pile)
	for i = 1, actual do
		drawn[i] = table.remove(pile)
	end
	return drawn
end

function TilePool.returnAndShuffle(pile, hand, ids, rng)
	local remSet = {}
	for _, id in ipairs(ids) do
		remSet[id] = true
	end
	local kept = {}
	local returned = {}
	for _, id in ipairs(hand) do
		if remSet[id] then
			remSet[id] = nil
			table.insert(returned, id)
			table.insert(pile, id)
		else
			table.insert(kept, id)
		end
	end
	table.clear(hand)
	for i, id in ipairs(kept) do
		hand[i] = id
	end
	if #returned > 0 then
		TilePool.shuffle(pile, rng)
	end
	return returned
end

-- §3 Exchange rule: only allowed when pile has enough tiles; draw first, then return & shuffle.
function TilePool.exchange(pile, hand, returnIds, rng)
	local count = #returnIds
	if count == 0 or #pile < count then
		return nil, "더미의 타일이 부족해서 교환할 수 없어요."
	end
	local drawn = TilePool.draw(pile, count)
	local returned = TilePool.returnAndShuffle(pile, hand, returnIds, rng)
	for _, id in ipairs(drawn) do
		table.insert(hand, id)
	end
	return { drawn = drawn, returned = returned }
end

function TilePool.convertTile(tiles, id, n, c, toJoker)
	local t = tiles[id]
	if not t then
		return false
	end
	if toJoker then
		-- Preserve the last actual face, including a player's prior conversion.
		if not t.joker and t.n > 0 then
			t.jokerFromN, t.jokerFromC = t.n, t.c
		end
		t.n = 0
		t.c = 0
		t.joker = true
	else
		t.jokerFromN, t.jokerFromC = nil, nil
		t.n = n
		t.c = c
		t.joker = false
	end
	t.converted = true
	return true
end

function TilePool.jokerizeRandom(tiles, hand, count, rng)
	local candidates = {}
	for _, id in ipairs(hand) do
		local t = tiles[id]
		if t and not t.joker and t.n ~= 0 then
			table.insert(candidates, id)
		end
	end
	TilePool.shuffle(candidates, rng)
	local changed = {}
	local actual = math.min(count, #candidates)
	for i = 1, actual do
		local id = candidates[i]
		TilePool.convertTile(tiles, id, 0, 0, true)
		table.insert(changed, id)
	end
	return changed
end

function TilePool.tileSum(tiles, hand)
	local total = 0
	for _, id in ipairs(hand) do
		local t = tiles[id]
		if t then
			total += if t.joker or t.n == 0 then 30 else t.n
		end
	end
	return total
end

return TilePool
