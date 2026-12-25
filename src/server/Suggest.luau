-- One validated candidate. Never commits a move.
return function(MeldValidator)
	-- Helper: return normalized tile representation for hint solver.
	local function groupValidWithQuota(ids, tiles, owned, activeCombos, specialRemaining, seat, preferRuleId)
		local res = MeldValidator.inferBinding(ids, tiles, owned, activeCombos, preferRuleId)
		if not res then
			return nil
		end
		if res.ruleId then
			local q = MeldValidator.SPECIAL_QUOTA[res.ruleId]
			if q then
				local rem = specialRemaining[res.ruleId]
				if rem == nil then
					rem = q.max
				end
				if rem <= 0 then
					return nil
				end
			end
		end
		return {
			ids = res.orderedIds,
			jokers = res.jokers,
			ruleId = res.ruleId,
			owner = if res.ruleId then seat else nil,
		},
			res
	end

	local function cloneCounts(t)
		local out = {}
		for k, v in pairs(t or {}) do
			out[k] = v
		end
		return out
	end

	return function(oldBoard, handIds, tiles, owned, activeCombos, specialRemaining, seat)
		owned = owned or {}
		activeCombos = activeCombos or {}
		local remSpecial = cloneCounts(specialRemaining)
		local board = MeldValidator.copyBoard(oldBoard or {})
		local avail = {}
		local availList = {}
		for _, id in ipairs(handIds or {}) do
			if tiles[id] and not avail[id] then
				avail[id] = true
				table.insert(availList, id)
			end
		end
		table.sort(availList)

		local function consume(ids)
			for _, id in ipairs(ids) do
				avail[id] = nil
			end
		end

		local function spend(res)
			if res and res.ruleId and remSpecial[res.ruleId] ~= nil then
				remSpecial[res.ruleId] = math.max(0, remSpecial[res.ruleId] - 1)
			end
		end

		local changed = false

		-- 1) Try extending existing NORMAL board groups (sets of 3 -> 4, runs -> +1/+2).
		for i, group in ipairs(board) do
			if not group.ruleId then
				local added = true
				while added do
					added = false
					local ids = table.clone(group.ids)
					local realCount, jokerCount = 0, 0
					for _, id in ipairs(ids) do
						if MeldValidator.isJokerTile(tiles[id]) then
							jokerCount += 1
						else
							realCount += 1
						end
					end
					for _, hid in ipairs(availList) do
						if avail[hid] then
							local t = tiles[hid]
							if MeldValidator.isJokerTile(t) and jokerCount >= 1 then
								continue
							end
							local cand = table.clone(ids)
							table.insert(cand, hid)
							if #cand <= 13 then
								local nRes = MeldValidator.inferBinding(cand, tiles, {}, {})
								if nRes and not nRes.ruleId then
									group = {
										ids = nRes.orderedIds,
										jokers = nRes.jokers,
										ruleId = nil,
										owner = nil,
									}
									board[i] = group
									avail[hid] = nil
									changed = true
									added = true
									break
								end
							end
						end
					end
				end
			end
		end

		-- 2) Greedily extract pure normal melds from remaining hand tiles (4-color sets, pure runs, 3-sets).
		local function getLists()
			local byNum = {}
			local byColor = { {}, {}, {}, {} }
			local jokers = {}
			for _, id in ipairs(availList) do
				if avail[id] then
					local t = tiles[id]
					if MeldValidator.isJokerTile(t) then
						table.insert(jokers, id)
					else
						byNum[t.n] = byNum[t.n] or {}
						table.insert(byNum[t.n], id)
						table.insert(byColor[t.c], id)
					end
				end
			end
			return byNum, byColor, jokers
		end

		local progress = true
		while progress do
			progress = false
			local byNum, byColor, jokers = getLists()

			-- 2a) Pure 4-color sets first (high reward!).
			for n = 13, 1, -1 do
				local list = byNum[n]
				if list and #list >= 4 then
					local picked, seenC = {}, {}
					for _, id in ipairs(list) do
						local c = tiles[id].c
						if not seenC[c] then
							seenC[c] = true
							table.insert(picked, id)
						end
					end
					if #picked == 4 then
						local g = groupValidWithQuota(picked, tiles, owned, activeCombos, remSpecial, seat)
						if g then
							table.insert(board, g)
							consume(picked)
							changed, progress = true, true
							break
						end
					end
				end
			end
			if progress then
				continue
			end

			-- 2b) Longest pure runs (len >= 3).
			local bestRun = nil
			for c = 1, 4 do
				local byN = {}
				for _, id in ipairs(byColor[c]) do
					local n = tiles[id].n
					if not byN[n] then
						byN[n] = id
					end
				end
				local n = 1
				while n <= 13 do
					if byN[n] then
						local run = {}
						while n <= 13 and byN[n] do
							table.insert(run, byN[n])
							n += 1
						end
						if #run >= 3 and (not bestRun or #run > #bestRun) then
							bestRun = run
						end
					else
						n += 1
					end
				end
			end
			if bestRun then
				local g = groupValidWithQuota(bestRun, tiles, owned, activeCombos, remSpecial, seat)
				if g then
					table.insert(board, g)
					consume(bestRun)
					changed, progress = true, true
					continue
				end
			end

			-- 2c) Pure 3-color sets.
			for n = 13, 1, -1 do
				local list = byNum[n]
				if list and #list >= 3 then
					local picked, seenC = {}, {}
					for _, id in ipairs(list) do
						local c = tiles[id].c
						if not seenC[c] then
							seenC[c] = true
							table.insert(picked, id)
							if #picked == 3 then
								break
							end
						end
					end
					if #picked == 3 then
						local g = groupValidWithQuota(picked, tiles, owned, activeCombos, remSpecial, seat)
						if g then
							table.insert(board, g)
							consume(picked)
							changed, progress = true, true
							break
						end
					end
				end
			end
			if progress then
				continue
			end

			-- 2d) Normal melds using 1 joker + 2 real tiles.
			if #jokers >= 1 then
				local jid = jokers[1]
				-- Try 2-tile set + joker
				for n = 13, 1, -1 do
					local list = byNum[n]
					if list and #list >= 2 then
						local picked, seenC = {}, {}
						for _, id in ipairs(list) do
							local c = tiles[id].c
							if not seenC[c] then
								seenC[c] = true
								table.insert(picked, id)
								if #picked == 2 then
									break
								end
							end
						end
						if #picked == 2 then
							local cand = { picked[1], picked[2], jid }
							local g = groupValidWithQuota(cand, tiles, {}, {}, remSpecial, seat)
							if g then
								table.insert(board, g)
								consume(cand)
								changed, progress = true, true
								break
							end
						end
					end
				end
				if progress then
					continue
				end

				-- Try 2-tile run (diff 1 or 2) + joker
				for c = 1, 4 do
					local byN = {}
					for _, id in ipairs(byColor[c]) do
						if not byN[tiles[id].n] then
							byN[tiles[id].n] = id
						end
					end
					for n = 1, 12 do
						if byN[n] and (byN[n + 1] or byN[n + 2]) then
							local b = byN[n + 1] or byN[n + 2]
							local cand = { byN[n], b, jid }
							local g = groupValidWithQuota(cand, tiles, {}, {}, remSpecial, seat)
							if g then
								table.insert(board, g)
								consume(cand)
								changed, progress = true, true
								break
							end
						end
					end
					if progress then
						break
					end
				end
				if progress then
					continue
				end
			end

			-- 2e) Try common special rules if nothing normal remained and we own them.
			local remReal = {}
			for _, id in ipairs(availList) do
				if avail[id] and not MeldValidator.isJokerTile(tiles[id]) then
					table.insert(remReal, id)
				end
			end
			if #remReal >= 3 then
				for _, rid in ipairs({
					"A084",
					"A083",
					"A081",
					"A082",
					"A089",
					"A088",
					"A086",
					"A085",
					"A087",
					"A090",
					"C030",
				}) do
					if MeldValidator.ownsRule(rid, owned, activeCombos) then
						local q = MeldValidator.SPECIAL_QUOTA[rid]
						local rem = if q then remSpecial[rid] else 1
						if rem == nil then
							rem = q and q.max or 1
						end
						if rem > 0 then
							local found = nil
							if
								rid == "A081"
								or rid == "A083"
								or rid == "A086"
								or rid == "A088"
								or rid == "A082"
								or rid == "A089"
								or rid == "A084"
							then
								for a = 1, #remReal - 2 do
									for b = a + 1, #remReal - 1 do
										for d = b + 1, #remReal do
											local cand = { remReal[a], remReal[b], remReal[d] }
											local g, res = groupValidWithQuota(
												cand,
												tiles,
												owned,
												activeCombos,
												remSpecial,
												seat,
												rid
											)
											if g and res.ruleId == rid then
												found = { g = g, ids = cand, res = res }
												break
											end
										end
										if found then
											break
										end
									end
									if found then
										break
									end
								end
							elseif #remReal >= 4 and (rid == "A085" or rid == "A087" or rid == "A090") then
								for a = 1, math.min(#remReal - 3, 6) do
									for b = a + 1, math.min(#remReal - 2, 8) do
										for d = b + 1, math.min(#remReal - 1, 10) do
											for e = d + 1, math.min(#remReal, 12) do
												local cand = { remReal[a], remReal[b], remReal[d], remReal[e] }
												local g, res = groupValidWithQuota(
													cand,
													tiles,
													owned,
													activeCombos,
													remSpecial,
													seat,
													rid
												)
												if g and res.ruleId == rid then
													found = { g = g, ids = cand, res = res }
													break
												end
											end
											if found then
												break
											end
										end
										if found then
											break
										end
									end
									if found then
										break
									end
								end
							end
							if found then
								table.insert(board, found.g)
								consume(found.ids)
								spend(found.res)
								changed, progress = true, true
								break
							end
						end
					end
				end
			end
			if not changed and #remReal >= 2 and MeldValidator.ownsRule("A111", owned, activeCombos) then
				local rem = remSpecial.A111
				if rem == nil then
					rem = 1
				end
				if rem > 0 then
					for a = 1, #remReal - 1 do
						local foundA111 = false
						for b = a + 1, #remReal do
							local cand = { remReal[a], remReal[b] }
							local g, res =
								groupValidWithQuota(cand, tiles, owned, activeCombos, remSpecial, seat, "A111")
							if g and res.ruleId == "A111" then
								table.insert(board, g)
								consume(cand)
								spend(res)
								changed = true
								foundA111 = true
								break
							end
						end
						if foundA111 then
							break
						end
					end
				end
			end
		end

		if not changed then
			return nil
		end
		local handSet = {}
		for _, id in ipairs(handIds) do
			handSet[id] = true
		end
		local check = MeldValidator.validate(
			oldBoard or {},
			handSet,
			handSet,
			tiles,
			board,
			owned,
			activeCombos,
			specialRemaining,
			seat
		)
		if not check then
			return nil
		end
		return check.board
	end
end
