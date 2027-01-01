-- Each lab has a private engine. It cannot write a public seat, call MarketplaceService,
-- or contribute to persistent inventory. Lab previews use the real grant/turn/settle paths.
local Lab = {}

function Lab.allowed(studio, privateId, creatorIsUser, creator, user, allow)
	return studio == true
		or (
			type(privateId) == "string"
			and privateId ~= ""
			and ((creatorIsUser and user == creator) or allow[user] == true)
		)
end

function Lab.build(C, ids)
	if type(ids) ~= "table" or #ids > C.limit then
		return nil
	end
	local build, seen = {}, {}
	for _, id in ipairs(ids) do
		if type(id) ~= "string" or not C.byId[id] or seen[id] then
			return nil
		end
		seen[id] = true
		table.insert(build, id)
	end
	return build
end

function Lab.new(Engine, C, ids, seed, now)
	local build = Lab.build(C, ids)
	if not build then
		return nil
	end
	local m = Engine.new(seed, now, 2, { review = true })
	local p, bot = m.players[1], m.players[2]
	-- Discard opening offers before installing the exact practice loadout.
	for _,player in ipairs(m.players) do player.offer={} player.ready=false end
	for _,recipe in ipairs(C.combos) do
		if recipe.stageIndex and #build==5 then
			local matches=true
			for _,id in ipairs(build) do if not table.find(recipe.requiredIds,id) then matches=false break end end
			if matches then
				p.matchCounts.bonusA180=1
				p.matchCounts.bonusA181=1
				break
			end
		end
	end
	local function grant(who, id)
		assert(Engine.ShopService.grantAugment(m, who, id))
	end
	for _, id in ipairs(build) do
		grant(p, id)
	end
	for _, id in ipairs({ "A005", "A073", "A102", "A113" }) do
		grant(bot, id)
	end
	-- Make comeback effects available without playing through a real match.
	bot.vp = 2
	m:startRound(now)
	-- Guarantee a natural seven and a runnable 5-6-7 for test submissions.
	-- Trade physical IDs rather than duplicating cards or changing card fields.
	local anchors, have = {}, {}
	for _, id in ipairs(p.hand) do
		local t = m.tiles[id]
		if t.c == 1 and t.n >= 5 and t.n <= 7 and not have[t.n] then
			anchors[id], have[t.n] = true, true
		end
	end
	for n = 5, 7 do
		if have[n] then
			continue
		end
		for _, source in ipairs({ m.pile, bot.hand }) do
			for i, id in ipairs(source) do
				local t = m.tiles[id]
				if t.c == 1 and t.n == n then
					for j, old in ipairs(p.hand) do
						if not anchors[old] and not m.tiles[old].joker then
							p.hand[j], source[i] = id, old
							anchors[id], have[n] = true, true
							break
						end
					end
					break
				end
			end
			if have[n] then
				break
			end
		end
	end
	Engine.MatchState.snapshotTurnStart(m, p)
	return { match = m, build = build, botAt = now + 2 }
end

function Lab.tick(lab, now)
	local m = lab.match
	if m.phase == "over" then
		return false
	end
	if m:tick(now) then
		return true
	end
	if m.phase == "review" or now < lab.botAt then
		return false
	end
	if m.phase == "turn" and m.active == 2 then
		if not m.players[2].roundUses.A005 then
			m:command(2, { op = "use", id = "A005", target = 1 }, now)
		end
		m:command(2, { op = "draw" }, now)
		lab.botAt = now + 2
		return true
	elseif m.phase ~= "turn" and not m.players[2].ready then
		m:command(
			2,
			if m.phase == "shop" then { op = "ready" } else { op = "pick", slot = 1, replaceId = m.players[2].build[1] },
			now
		)
		lab.botAt = now + 2
		return true
	end
	return false
end
return Lab
