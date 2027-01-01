-- RUMMY CHAOS server-authoritative meld validator & event snapshot extractor.
-- Zero Roblox globals; runs identically in Studio and standalone Luau CLI tests.

local MeldValidator = {}

local STEP2_CYCLE = { 1, 3, 5, 7, 9, 11, 13, 2, 4, 6, 8, 10, 12 }
local STEP2_POS = {}
for i, n in ipairs(STEP2_CYCLE) do
	STEP2_POS[n] = i
end

-- Special meld rules and their ownership/quota constraints.
local SPECIAL_QUOTA = {
	A081 = { scope = "round", max = 1 },
	A083 = { scope = "round", max = 2, perTurn = 1 },
	A085 = { scope = "round", max = 2 },
	A087 = { scope = "round", max = 1 },
	A090 = { scope = "round", max = 1 },
	A111 = { scope = "round", max = 2, perTurn = 1 },
	R2 = { scope = "round", max = 1 },
}
MeldValidator.SPECIAL_QUOTA = SPECIAL_QUOTA

local SPECIAL_ORDER = {
	"A081", "A082", "A083", "A084", "A085", "A086",
	"A087", "A088", "A089", "A090", "A018", "A111", "R5","R4","R3","R2",
}
MeldValidator.SPECIAL_ORDER = SPECIAL_ORDER

local function isArray(t)
	if type(t) ~= "table" then
		return false
	end
	local count = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or k % 1 ~= 0 then
			return false
		end
		count += 1
	end
	return count == #t
end

local function isJokerTile(t)
	return t ~= nil and (t.joker == true or t.n == 0)
end
MeldValidator.isJokerTile = isJokerTile

function MeldValidator.idSetKey(ids)
	local sorted = table.clone(ids)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

function MeldValidator.copyGroup(g)
	local ids = if g.ids then table.clone(g.ids) else table.clone(g)
	local jokers = nil
	if g.jokers then
		jokers = {}
		for id, b in pairs(g.jokers) do
			jokers[id] = { n = b.n, c = b.c }
		end
	end
	return {
		ids = ids,
		jokers = jokers,
		ruleId = g.ruleId,
		owner = g.owner,
	}
end

function MeldValidator.copyBoard(board)
	local out = {}
	for i, g in ipairs(board or {}) do
		out[i] = MeldValidator.copyGroup(g)
	end
	return out
end

local function sameBindings(a, b, jokerIds)
	for _, id in ipairs(jokerIds) do
		-- RemoteEvents turn the numeric keys into strings.
		local ba = a and (a[id] or a[tostring(id)])
		local bb = b and (b[id] or b[tostring(id)])
		if not ba or not bb or ba.n ~= bb.n or ba.c ~= bb.c then
			return false
		end
	end
	return true
end

local function extractGroupFields(group)
	if type(group) ~= "table" then
		return nil
	end
	local ids = group.ids or group
	if not isArray(ids) or #ids == 0 then
		return nil
	end
	for _, id in ipairs(ids) do
		if type(id) ~= "number" or id < 1 or id % 1 ~= 0 then
			return nil
		end
	end
	local jokers = if type(group.jokers) == "table" then group.jokers else nil
	local ruleId = if type(group.ruleId) == "string" then group.ruleId else nil
	local owner = if type(group.owner) == "number" then group.owner else nil
	return ids, jokers, ruleId, owner
end

local function resolveEffective(ids, jokers, tiles)
	local eff = {}
	local jokerIds = {}
	local seen = {}
	local realCount = 0
	for i, id in ipairs(ids) do
		if seen[id] then
			return nil, "중복 타일이 포함되어 있어요."
		end
		seen[id] = true
		local t = tiles[id]
		if not t then
			return nil, "알 수 없는 타일이 포함되어 있어요."
		end
		if isJokerTile(t) then
			table.insert(jokerIds, id)
			local b = jokers and jokers[id]
			if type(b) ~= "table" then
				b = jokers and jokers[tostring(id)]
			end
			if type(b) ~= "table" or type(b.n) ~= "number" or type(b.c) ~= "number" then
				return nil, "조커의 대체 숫자와 색을 지정해야 해요."
			end
			if b.n < 1 or b.n > 13 or b.n % 1 ~= 0 or b.c < 1 or b.c > 4 or b.c % 1 ~= 0 then
				return nil, "조커 대체 값이 올바르지 않아요."
			end
			eff[i] = { id = id, n = b.n, c = b.c, joker = true }
		else
			realCount += 1
			eff[i] = { id = id, n = t.n, c = t.c, joker = false }
		end
	end
	return eff, nil, jokerIds, realCount
end

local function normalizeJokers(jokerIds, jokers)
	if #jokerIds == 0 then
		return nil
	end
	local out = {}
	for _, id in ipairs(jokerIds) do
		local b = jokers[id] or jokers[tostring(id)]
		out[id] = { n = b.n, c = b.c }
	end
	return out
end

local function isNormalSet(eff)
	if #eff < 3 or #eff > 4 then
		return false
	end
	local num = eff[1].n
	local usedC = {}
	for _, e in ipairs(eff) do
		if e.n ~= num or usedC[e.c] then
			return false
		end
		usedC[e.c] = true
	end
	return true
end

local function isNormalRun(eff)
	if #eff < 3 or #eff > 13 then
		return false
	end
	local color = eff[1].c
	local copy = table.clone(eff)
	table.sort(copy, function(a, b)
		if a.n ~= b.n then
			return a.n < b.n
		end
		return a.id < b.id
	end)
	for i, e in ipairs(copy) do
		if e.c ~= color then
			return false
		end
		if i > 1 and e.n ~= copy[i - 1].n + 1 then
			return false
		end
	end
	local order = {}
	for i, e in ipairs(copy) do
		order[i] = e.id
	end
	return true, order
end

local function isConsecutiveAnyColor(eff, minLen, maxLen)
	if #eff < minLen or #eff > maxLen then
		return false
	end
	local copy = table.clone(eff)
	table.sort(copy, function(a, b)
		if a.n ~= b.n then
			return a.n < b.n
		end
		return a.id < b.id
	end)
	for i = 2, #copy do
		if copy[i].n ~= copy[i - 1].n + 1 then
			return false
		end
	end
	local order = {}
	for i, e in ipairs(copy) do
		order[i] = e.id
	end
	return true, order
end

local function isCyclicRunSameColor(eff, minLen, maxLen, requireWrap)
	if #eff < minLen or #eff > maxLen then
		return false
	end
	local color = eff[1].c
	local seenN = {}
	local nums = {}
	local byN = {}
	for _, e in ipairs(eff) do
		if e.c ~= color or seenN[e.n] then
			return false
		end
		seenN[e.n] = true
		table.insert(nums, e.n)
		byN[e.n] = e.id
	end
	table.sort(nums)
	-- Try each number as start of a cyclic arc of length #nums.
	for _, start in ipairs(nums) do
		local ok = true
		local order = {}
		local wraps = false
		for k = 0, #nums - 1 do
			local val = ((start - 1 + k) % 13) + 1
			if not seenN[val] then
				ok = false
				break
			end
			if k > 0 and val == 1 then
				wraps = true
			end
			table.insert(order, byN[val])
		end
		if ok and (not requireWrap or wraps) then
			return true, order, wraps
		end
	end
	return false
end

local function isCyclicStep2AnyColor(eff, minLen, maxLen)
	if #eff < minLen or #eff > maxLen then
		return false
	end
	local seenP = {}
	local posList = {}
	local byP = {}
	for _, e in ipairs(eff) do
		local p = STEP2_POS[e.n]
		if not p or seenP[p] then
			return false
		end
		seenP[p] = true
		table.insert(posList, p)
		byP[p] = e.id
	end
	table.sort(posList)
	for _, start in ipairs(posList) do
		local ok = true
		local order = {}
		for k = 0, #posList - 1 do
			local pv = ((start - 1 + k) % 13) + 1
			if not seenP[pv] then
				ok = false
				break
			end
			table.insert(order, byP[pv])
		end
		if ok then
			return true, order
		end
	end
	return false
end

function MeldValidator.checkNormal(ids, jokers, tiles)
	if #ids < 3 or #ids > 13 then
		return nil, "일반 조합은 3~13개여야 해요."
	end
	local eff, err, jokerIds, realCount = resolveEffective(ids, jokers, tiles)
	if not eff then
		return nil, err
	end
	if #jokerIds > 1 then
		return nil, "일반 조합에는 조커를 최대 1개만 넣을 수 있어요."
	end
	if realCount < 2 then
		return nil, "실제 일반 타일이 최소 2개 필요해요."
	end
	local normJokers = normalizeJokers(jokerIds, jokers)
	if isNormalSet(eff) then
		local order = table.clone(eff)
		table.sort(order, function(a, b)
			if a.c ~= b.c then
				return a.c < b.c
			end
			return a.id < b.id
		end)
		local oids = {}
		for i, e in ipairs(order) do
			oids[i] = e.id
		end
		return {
			kind = "set",
			orderedIds = oids,
			jokers = normJokers,
			hasJoker = #jokerIds > 0,
			len = #eff,
			ruleId = nil,
		}
	end
	local runOk, runOrder = isNormalRun(eff)
	if runOk then
		return {
			kind = "run",
			orderedIds = runOrder,
			jokers = normJokers,
			hasJoker = #jokerIds > 0,
			len = #eff,
			ruleId = nil,
		}
	end
	return nil, "올바른 일반 조합이 아니에요."
end

function MeldValidator.checkSpecial(ruleId, ids, jokers, tiles)
	local eff, err, jokerIds, realCount = resolveEffective(ids, jokers, tiles)
	if not eff then
		return nil, err
	end
	if realCount < 2 then
		return nil, "특수 조합에도 실제 일반 타일이 최소 2개 필요해요."
	end
	if ruleId == "A018" then
		if #jokerIds ~= 2 then
			return nil, "이중 조커는 조커 2개를 포함해야 해요."
		end
		if isNormalSet(eff) then
			local order = table.clone(eff)
			table.sort(order, function(a, b)
				if a.c ~= b.c then return a.c < b.c end
				return a.id < b.id
			end)
			local oids = {}
			for i, e in ipairs(order) do oids[i] = e.id end
			return { kind = "special", sub = "set", orderedIds = oids, jokers = normalizeJokers(jokerIds, jokers), hasJoker = true, len = #eff, ruleId = "A018" }
		end
		local ok, order = isNormalRun(eff)
		if ok then
			return { kind = "special", sub = "run", orderedIds = order, jokers = normalizeJokers(jokerIds, jokers), hasJoker = true, len = #eff, ruleId = "A018" }
		end
		return nil, "이중 조커 조합이 올바르지 않아요."
	end
	if ruleId == "A086" then
		if #jokerIds ~= 0 or realCount ~= 3 or #eff ~= 3 then
			return nil, "거울 세계는 실제 일반 타일 3개가 필요해요."
		end
		local c = eff[1].c
		if eff[2].c ~= c or eff[3].c ~= c then
			return nil, "거울 세계는 같은 색이어야 해요."
		end
		local counts = {}
		for _, e in ipairs(eff) do
			counts[e.n] = (counts[e.n] or 0) + 1
		end
		local a, b
		for n, cnt in pairs(counts) do
			if cnt == 2 then a = n elseif cnt == 1 then b = n end
		end
		if a and b and math.abs(a - b) == 1 then
			local outer, mid = {}, nil
			for _, e in ipairs(eff) do
				if e.n == a then table.insert(outer, e.id) else mid = e.id end
			end
			return { kind = "special", orderedIds = { outer[1], mid, outer[2] }, jokers = nil, hasJoker = false, len = 3, ruleId = "A086" }
		end
		return nil, "거울 세계(a-b-a, 차이 1) 형식이 아니에요."
	end

	-- All remaining special rules allow at most 1 joker.
	if #jokerIds > 1 then
		return nil, "이 특수 조합은 조커를 최대 1개만 넣을 수 있어요."
	end
	local normJokers = normalizeJokers(jokerIds, jokers)

	if ruleId=="R2" or ruleId=="R3" or ruleId=="R4" or ruleId=="R5" then
		local top=ruleId=="R5"
		local seen={}
		local same=true
		for _,e in ipairs(eff) do
			if seen[e.n] then return nil,"중복 숫자" end
			seen[e.n]=e.id
			if e.c~=eff[1].c then same=false end
		end
		for _,e in ipairs(eff) do
			for step=1,2 do
				local order={}
				local last=e.n+(#eff-1)*step
				local valid=top or (ruleId=="R2" and not same and step==1 and #eff==3 and last<=13)
					or (ruleId=="R3" and same and #eff==3 and step==1 and last>13)
					or (ruleId=="R4" and same and step==2 and last<=13)
				if not valid or #eff<3 or #eff>13 then continue end
				for k=0,#eff-1 do
					local id=seen[(e.n+k*step-1)%13+1]
					if not id then break end
					table.insert(order,id)
				end
				if #order==#eff then return {kind="special",orderedIds=order,jokers=normJokers,hasJoker=#jokerIds>0,len=#eff,ruleId=ruleId} end
			end
		end
		return nil,"규칙 시너지 조건 불일치"
	end
	if ruleId == "A081" then
		local ok, order = isConsecutiveAnyColor(eff, 3, 3)
		if ok then
			return { kind = "special", orderedIds = order, jokers = normJokers, hasJoker = #jokerIds > 0, len = 3, ruleId = "A081" }
		end
		return nil, "작은 예외는 연속 숫자 3개여야 해요."
	elseif ruleId == "A082" then
		if #eff == 3 then
			local ok, order = isCyclicRunSameColor(eff, 3, 3, true)
			if ok then
				return { kind = "special", orderedIds = order, jokers = normJokers, hasJoker = #jokerIds > 0, len = 3, ruleId = "A082" }
			end
		end
		return nil, "순환 숫자는 같은 색 12-13-1 또는 13-1-2여야 해요."
	elseif ruleId == "A083" then
		local ok, order = isConsecutiveAnyColor(eff, 3, 5)
		if ok then
			return { kind = "special", orderedIds = order, jokers = normJokers, hasJoker = #jokerIds > 0, len = #eff, ruleId = "A083" }
		end
		return nil, "색맹은 연속 숫자 3~5개여야 해요."
	elseif ruleId == "A084" then
		if #eff >= 3 then
			local color = eff[1].c
			local copy = table.clone(eff)
			table.sort(copy, function(a, b)
				if a.n ~= b.n then return a.n < b.n end
				return a.id < b.id
			end)
			local ok = true
			for i, e in ipairs(copy) do
				if e.c ~= color then ok = false; break end
				if i > 1 and e.n ~= copy[i - 1].n + 2 then ok = false; break end
			end
			if ok then
				local order = {}
				for i, e in ipairs(copy) do order[i] = e.id end
				return { kind = "special", orderedIds = order, jokers = normJokers, hasJoker = #jokerIds > 0, len = #eff, ruleId = "A084" }
			end
		end
		return nil, "평행세계는 같은 색 숫자 간격 2인 3개 이상이어야 해요."
	elseif ruleId == "A085" then
		if #eff == 4 then
			local byN = {}
			local nums = {}
			for _, e in ipairs(eff) do
				if not byN[e.n] then
					byN[e.n] = {}
					table.insert(nums, e.n)
				end
				table.insert(byN[e.n], e)
			end
			if #nums == 2 then
				local p1, p2 = byN[nums[1]], byN[nums[2]]
				if #p1 == 2 and #p2 == 2 and p1[1].c ~= p1[2].c and p2[1].c ~= p2[2].c then
					table.sort(nums)
					local a, b = byN[nums[1]], byN[nums[2]]
					return { kind = "special", orderedIds = { a[1].id, a[2].id, b[1].id, b[2].id }, jokers = normJokers, hasJoker = #jokerIds > 0, len = 4, ruleId = "A085" }
				end
			end
		end
		return nil, "쌍둥이 세계는 서로 다른 숫자의 2색 페어 2개여야 해요."
	elseif ruleId == "A087" then
		if #eff == 4 then
			local color = eff[1].c
			local copy = table.clone(eff)
			table.sort(copy, function(a, b)
				if a.n ~= b.n then return a.n < b.n end
				return a.id < b.id
			end)
			local okColor = true
			for _, e in ipairs(copy) do
				if e.c ~= color then okColor = false; break end
			end
			if okColor then
				local n1, n2, n3, n4 = copy[1].n, copy[2].n, copy[3].n, copy[4].n
				if n2 == n1 + 1 and n4 == n3 + 1 and n3 >= n1 + 3 then
					return { kind = "special", orderedIds = { copy[1].id, copy[2].id, copy[3].id, copy[4].id }, jokers = normJokers, hasJoker = #jokerIds > 0, len = 4, ruleId = "A087" }
				end
			end
		end
		return nil, "연결 고리는 같은 색 연속 2쌍(간격 2 이상)이어야 해요."
	elseif ruleId == "A088" then
		if #eff >= 3 and #eff <= 4 then
			local num = eff[1].n
			local colorCounts = {}
			local okNum = true
			for _, e in ipairs(eff) do
				if e.n ~= num then okNum = false; break end
				colorCounts[e.c] = (colorCounts[e.c] or 0) + 1
			end
			if okNum then
				local dupColors = 0
				local maxCount = 0
				for _, cnt in pairs(colorCounts) do
					if cnt == 2 then dupColors += 1 end
					if cnt > maxCount then maxCount = cnt end
				end
				if dupColors == 1 and maxCount == 2 then
					local copy = table.clone(eff)
					table.sort(copy, function(a, b)
						if a.c ~= b.c then return a.c < b.c end
						return a.id < b.id
					end)
					local order = {}
					for i, e in ipairs(copy) do order[i] = e.id end
					return { kind = "special", orderedIds = order, jokers = normJokers, hasJoker = #jokerIds > 0, len = #eff, ruleId = "A088" }
				end
			end
		end
		return nil, "색상의 지배자는 같은 숫자 3~4개에서 정확히 한 색만 2개 중복되어야 해요."
	elseif ruleId == "A089" then
		local ok, order = isCyclicRunSameColor(eff, 3, 13, true)
		if ok then
			return { kind = "special", orderedIds = order, jokers = normJokers, hasJoker = #jokerIds > 0, len = #eff, ruleId = "A089" }
		end
		return nil, "무한 순환은 같은 색 13→1 순환 연속(3~13개)이어야 해요."
	elseif ruleId == "A090" then
		if #eff == 4 then
			local color = eff[1].c
			local copy = table.clone(eff)
			table.sort(copy, function(a, b)
				if a.n ~= b.n then return a.n < b.n end
				return a.id < b.id
			end)
			local okColor = true
			for _, e in ipairs(copy) do
				if e.c ~= color then okColor = false; break end
			end
			if okColor then
				local a = copy[1].n
				if a >= 1 and a + 4 <= 13 and copy[2].n == a + 1 and copy[3].n == a + 3 and copy[4].n == a + 4 then
					return { kind = "special", orderedIds = { copy[1].id, copy[2].id, copy[3].id, copy[4].id }, jokers = normJokers, hasJoker = #jokerIds > 0, len = 4, ruleId = "A090" }
				end
			end
		end
		return nil, "절대 규칙은 같은 색 a, a+1, a+3, a+4여야 해요."
	elseif ruleId == "A111" then
		if #eff == 2 and #jokerIds == 0 and realCount == 2 then
			local a, b = eff[1], eff[2]
			if a.c == b.c and math.abs(a.n - b.n) == 1 then
				local order = if a.n < b.n then { a.id, b.id } else { b.id, a.id }
				return { kind = "special", orderedIds = order, jokers = nil, hasJoker = false, len = 2, ruleId = "A111" }
			elseif a.n == b.n and a.c ~= b.c then
				local order = if a.c < b.c then { a.id, b.id } else { b.id, a.id }
				return { kind = "special", orderedIds = order, jokers = nil, hasJoker = false, len = 2, ruleId = "A111" }
			end
		end
		return nil, "2장 콤보는 조커 없이 같은 색 연속 2장 또는 같은 숫자 다른 색 2장이어야 해요."
	elseif ruleId == "C040" then
		local ok, order = isCyclicStep2AnyColor(eff, 3, 5)
		if ok then
			return { kind = "special", orderedIds = order, jokers = normJokers, hasJoker = #jokerIds > 0, len = #eff, ruleId = "C040" }
		end
		return nil, "규칙 파괴자는 색 무관·간격 2·13→1 순환 3~5개여야 해요."
	end
	return nil, "알 수 없는 특수 규칙이에요."
end

local function ownsRule(ruleId, owned, activeCombos)
	if type(ruleId)=="string" and ruleId:match("^R[2-5]$") then return ((activeCombos and activeCombos.rules) or 0)>=tonumber(ruleId:sub(2)) end
	if ruleId == "C040" then
		return activeCombos and activeCombos.C040 == true
	end
	return owned and owned[ruleId] == true
end
MeldValidator.ownsRule = ownsRule

local function checkCandidateWithBindings(ids, jokers, tiles, owned, activeCombos, preferRuleId)
	local normal = MeldValidator.checkNormal(ids, jokers, tiles)
	if normal and not preferRuleId then
		return normal
	end
	if preferRuleId and ownsRule(preferRuleId, owned, activeCombos) then
		local sp = MeldValidator.checkSpecial(preferRuleId, ids, jokers, tiles)
		if sp then
			return sp
		end
	end
	for _, rid in ipairs(SPECIAL_ORDER) do
		if ownsRule(rid, owned, activeCombos) then
			local sp = MeldValidator.checkSpecial(rid, ids, jokers, tiles)
			if sp then
				return sp
			end
		end
	end
	return normal
end

local function addBindingCandidates(jokerIds, ids, tiles, owned, activeCombos, preferRuleId, limit, results, seenKeys)
	if #results >= limit then
		return
	end
	-- Collect smart candidate numbers and colors from real tiles to stay very fast.
	local real = {}
	local colorSet, numSet = {}, {}
	for _, id in ipairs(ids) do
		local t = tiles[id]
		if t and not isJokerTile(t) then
			table.insert(real, t)
			colorSet[t.c] = true
			numSet[t.n] = true
		end
	end
	local candColors = {}
	for c = 1, 4 do
		if colorSet[c] then table.insert(candColors, c) end
	end
	if #candColors < 4 then
		for c = 1, 4 do
			if not colorSet[c] then table.insert(candColors, c) end
		end
	end
	local candNums = {}
	local numAdded = {}
	local function pushNum(n)
		if n >= 1 and n <= 13 and not numAdded[n] then
			numAdded[n] = true
			table.insert(candNums, n)
		end
	end
	for n in pairs(numSet) do
		pushNum(n)
		pushNum(n - 1)
		pushNum(n + 1)
		pushNum(n - 2)
		pushNum(n + 2)
		if n == 1 then pushNum(13); pushNum(12) end
		if n == 13 then pushNum(1); pushNum(2) end
		if n == 2 then pushNum(13) end
		if n == 12 then pushNum(1) end
	end
	for n = 1, 13 do pushNum(n) end

	local cur = {}
	local function record(res)
		local key = (res.ruleId or res.kind) .. "|"
		for _, jid in ipairs(jokerIds) do
			local b = cur[jid]
			key ..= jid .. ":" .. b.n .. ":" .. b.c .. ";"
		end
		if not seenKeys[key] then
			seenKeys[key] = true
			table.insert(results, res)
		end
	end

	local function dfs(idx)
		if #results >= limit then
			return
		end
		if idx > #jokerIds then
			local res = checkCandidateWithBindings(ids, cur, tiles, owned, activeCombos, preferRuleId)
			if res then
				record(res)
			end
			return
		end
		local jid = jokerIds[idx]
		for _, n in ipairs(candNums) do
			for _, c in ipairs(candColors) do
				cur[jid] = { n = n, c = c }
				dfs(idx + 1)
				if #results >= limit then
					return
				end
			end
		end
		cur[jid] = nil
	end

	dfs(1)
end

-- List valid interpretations (bindings + rule) for a group of tile IDs.
function MeldValidator.listBindings(ids, tiles, owned, activeCombos, preferRuleId, limit)
	limit = limit or 12
	local jokerIds = {}
	for _, id in ipairs(ids) do
		local t = tiles[id]
		if not t then
			return {}
		end
		if isJokerTile(t) then
			table.insert(jokerIds, id)
		end
	end
	local results = {}
	if #jokerIds == 0 then
		local normal = MeldValidator.checkNormal(ids, nil, tiles)
		if normal then table.insert(results, normal) end
		for _, rid in ipairs(SPECIAL_ORDER) do
			if ownsRule(rid, owned, activeCombos) then
				local sp = MeldValidator.checkSpecial(rid, ids, nil, tiles)
				if sp then table.insert(results, sp) end
			end
		end
		return results
	end
	if #jokerIds > 2 or (#jokerIds == 2 and (not owned or not owned.A018 or #ids < 4)) then
		return {}
	end
	-- A normal group with one joker is either missing a color in a set or
	-- missing a number in a single-color interval. Avoid trying all 52 bindings.
	local onlyNormal = not (activeCombos and (activeCombos.rules or 0)>=2)
	if onlyNormal and owned then
		for _,rid in ipairs(SPECIAL_ORDER) do
			if owned[rid] then onlyNormal=false;break end
		end
	end
	if onlyNormal and #jokerIds==1 then
		if #ids<3 or #ids>13 then return {} end
		local seenC,seenN={},{}
		local color,lowest,highest=nil,14,0
		local set,run=#ids<=4,true
		for _,id in ipairs(ids) do
			if id~=jokerIds[1] then
				local t=tiles[id]
				if seenC[t.c] then set=false end
				if seenN[t.n] or (color and color~=t.c) then run=false end
				seenC[t.c],seenN[t.n]=true,true
				color=t.c
				lowest,highest=math.min(lowest,t.n),math.max(highest,t.n)
			end
		end
		local function bind(n,c)
			if #results<limit then
				local res=MeldValidator.checkNormal(ids,{[jokerIds[1]]={n=n,c=c}},tiles)
				if res then table.insert(results,res) end
			end
		end
		if set and lowest==highest then
			for c=1,4 do if not seenC[c] then bind(lowest,c) end end
		elseif run and highest-lowest<#ids then
			for n=math.max(1,lowest-1),math.min(13,highest+1) do
				if not seenN[n] and math.max(n,highest)-math.min(n,lowest)<#ids then bind(n,color) end
			end
		end
		return results
	end
	local seenKeys = {}
	-- First pass: prefer normal (unless preferRuleId given).
	addBindingCandidates(jokerIds, ids, tiles, owned or {}, activeCombos or {}, preferRuleId, limit, results, seenKeys)
	return results
end

-- Infer best valid binding for a tile group (normal preferred unless preferRuleId matches).
function MeldValidator.inferBinding(ids, tiles, owned, activeCombos, preferRuleId, preferJokers)
	if preferJokers then
		local res = checkCandidateWithBindings(ids, preferJokers, tiles, owned, activeCombos, preferRuleId)
		if res then
			return res
		end
	end
	local list = MeldValidator.listBindings(ids, tiles, owned, activeCombos, preferRuleId, 4)
	-- Prefer normal meld if present (when no explicit preferRuleId).
	if not preferRuleId then
		for _, r in ipairs(list) do
			if not r.ruleId then
				return r
			end
		end
	end
	return list[1]
end

local function buildOldMaps(oldBoard)
	local oldKeySet = {}
	local oldTileGroup = {}
	local oldGroupByKey = {}
	local oldTiles = {}
	local oldTileCount = 0
	for _, raw in ipairs(oldBoard or {}) do
		local ids, jokers, ruleId, owner = extractGroupFields(raw)
		if ids then
			local key = MeldValidator.idSetKey(ids)
			oldKeySet[key] = true
			oldGroupByKey[key] = {
				ids = ids,
				jokers = jokers,
				ruleId = ruleId,
				owner = owner,
				key = key,
			}
			for _, id in ipairs(ids) do
				oldTileGroup[id] = key
				oldTiles[id] = true
				oldTileCount += 1
			end
		end
	end
	return oldKeySet, oldTileGroup, oldGroupByKey, oldTiles, oldTileCount
end

-- Full §3 server-authoritative validation and event snapshot extraction.
function MeldValidator.validate(oldBoard, H0Set, currentHandSet, tiles, proposalBoard, owned, activeCombos, specialRemaining, seat)
	if not isArray(proposalBoard) then
		return nil, "보드 데이터 형식이 올바르지 않아요."
	end
	owned = owned or {}
	activeCombos = activeCombos or {}
	specialRemaining = specialRemaining or {}

	local _oldKeySet, oldTileGroup, oldGroupByKey, oldTiles, oldTileCount = buildOldMaps(oldBoard)

	local seenAll = {}
	local newBoard = {}
	local newGroupInfo = {}
	local usedIds = {}
	local placedIds, handRun, handSet, stretchedRun = {}, 0, 0, 0
	local mixed, bridge, tollOwners = false, 0, {}
	local usedCount = 0
	local placedCount = 0
	local keptOldCount = 0
	local newNormalMelds = 0
	local has4ColorSet = false
	local hasPure4Color = false
	local maxPureRun = 0
	local maxNormalRun = 0
	local newSpecialRules = {}
	local prismRule = false
	local specialSpent = {}
	local preservedSpecialKeys = {}
	local newTileGroup = {}

	local function checkQuota(rid)
		local q = SPECIAL_QUOTA[rid]
		if not q then
			return true
		end
		local already = specialSpent[rid] or 0
		local remain = specialRemaining[rid]
		if remain == nil then
			remain = q.max
		end
		return already + 1 <= math.min(remain, q.perTurn or q.max)
	end

	for _, raw in ipairs(proposalBoard) do
		local ids, jokers, ruleId, owner = extractGroupFields(raw)
		if not ids then
			return nil, "잘못된 조합 형식이 포함되어 있어요."
		end
		local jokerIds = {}
		local groupPlaced = 0
		local groupH0 = 0
		local allH0 = true
		for _, id in ipairs(ids) do
			if seenAll[id] then
				return nil, "중복된 타일 ID가 있어요."
			end
			seenAll[id] = true
			local t = tiles[id]
			if not t then
				return nil, "존재하지 않는 타일 ID예요."
			end
			if isJokerTile(t) then
				table.insert(jokerIds, id)
			end
			if oldTiles[id] then
				keptOldCount += 1
				allH0 = false
			elseif currentHandSet[id] then
				placedCount += 1
				placedIds[id] = true
				groupPlaced += 1
				if H0Set[id] then
					usedIds[id] = true
					usedCount += 1
					groupH0 += 1
				else
					allH0 = false
				end
			else
				return nil, "소유하지 않은 타일이 포함되어 있어요."
			end
		end

		local key = MeldValidator.idSetKey(ids)
		local oldGroup = oldGroupByKey[key]
		local isExactOld = oldGroup ~= nil
		local isPreservedSpecial = false
		local res, err

		-- Check if an existing special meld is kept completely unchanged (ID set + bindings).
		if isExactOld and oldGroup.ruleId then
			local jMatch = sameBindings(oldGroup.jokers, jokers, jokerIds)
			if jMatch then
				res = MeldValidator.checkSpecial(oldGroup.ruleId, ids, oldGroup.jokers, tiles)
				if res then
					isPreservedSpecial = true
					preservedSpecialKeys[key] = true
					ruleId = oldGroup.ruleId
					owner = oldGroup.owner
				end
			else
				-- Bindings changed: treated as modified special meld, requires ownership!
				if not ownsRule(oldGroup.ruleId, owned, activeCombos) then
					return nil, "권한 없는 특수 조합의 조커 지정을 바꿀 수 없어요."
				end
			end
		end

		if not res then
			if ruleId then
				if not ownsRule(ruleId, owned, activeCombos) then
					return nil, "보유하지 않은 특수 조합 규칙이에요."
				end
				if not isExactOld and not checkQuota(ruleId) then
					return nil, "특수 조합 사용 횟수를 초과했어요."
				end
				res, err = MeldValidator.checkSpecial(ruleId, ids, jokers, tiles)
				if not res then
					return nil, err
				end
				if not isExactOld then
					specialSpent[ruleId] = (specialSpent[ruleId] or 0) + 1
					table.insert(newSpecialRules, ruleId)
				end
				owner = seat
			else
				local nRes, nErr = MeldValidator.checkNormal(ids, jokers, tiles)
				if nRes then
					res = nRes
					owner = nil
				else
					-- Auto-match owned special rule only if not explicitly rejected? No, validate supports explicit ruleId;
					-- fail fast if not specified so client always sends ruleId for special melds.
					return nil, nErr
				end
			end
		end

		-- Store normalized group.
		local normGroup = {
			ids = res.orderedIds,
			jokers = res.jokers,
			ruleId = res.ruleId,
			owner = if res.ruleId then (if isPreservedSpecial then owner else seat) else nil,
		}
		table.insert(newBoard, normGroup)
		for _, id in ipairs(ids) do
			newTileGroup[id] = key
		end
		table.insert(newGroupInfo, {
			key = key,
			res = res,
			isExactOld = isExactOld,
			groupPlaced = groupPlaced,
			groupH0 = groupH0,
			allH0 = allH0,
			hasJoker = res.hasJoker,
			jokers = res.jokers,
			ids = res.orderedIds,
			idSet = nil,
		})

		-- The instant match win needs all three properties, not a normal
		-- same-colour step-two run or a relabelled group of old table tiles.
		if res.ruleId == "C040" and not isExactOld and groupPlaced > 0 then
			local firstColor, lastNumber, mixed, wrapped
			for _, id in ipairs(res.orderedIds) do
				local face = (res.jokers and res.jokers[id]) or tiles[id]
				firstColor = firstColor or face.c
				if face.c ~= firstColor then mixed = true end
				if lastNumber and face.n < lastNumber then wrapped = true end
				lastNumber = face.n
			end
			if mixed and wrapped then prismRule = true end
		end

		-- Count exchanged tiles placed this turn, but never reuse old table
		-- tiles, special rules or jokers for a natural set or run.
		if not res.ruleId and not res.hasJoker and groupPlaced == #ids then
			if res.kind == "run" then handRun = math.max(handRun, #ids) end
			if res.kind == "set" then handSet = math.max(handSet, #ids) end
		end
		-- Use validated order and the original group keys. Rearranging a single
		-- old run cannot manufacture a bridge or a toll without a hand tile.
		if not res.ruleId and groupPlaced > 0 and groupPlaced < #ids then
			mixed = true
			local ownedOnBoard = 0
			for i, id in ipairs(normGroup.ids) do
				if oldTiles[id] then
					local builder = tiles[id].placedBy
					if builder and builder ~= seat then tollOwners[builder] = true end
					if builder and builder == seat then ownedOnBoard += 1 end
				elseif res.kind == "run" and not res.hasJoker and i > 1 and i < #ids then
					local left, right = oldTileGroup[normGroup.ids[i-1]], oldTileGroup[normGroup.ids[i+1]]
					if left and right and left ~= right then bridge = math.max(bridge, #ids) end
				end
			end
			-- Stretch needs a new hand tile and at least three of the
			-- current player's earlier tiles in this same natural run.
			if ownedOnBoard >= 3 and res.kind == "run" and not res.hasJoker then
				stretchedRun = math.max(stretchedRun, #ids)
			end
		end
		-- Event flags for new NORMAL melds only (special melds NEVER count as normal/pure).
		if not res.ruleId and not isExactOld and groupH0 >= 1 then
			newNormalMelds += 1
			if res.kind == "set" and res.len == 4 then
				has4ColorSet = true
				if allH0 and not res.hasJoker then
					hasPure4Color = true
				end
			elseif res.kind == "run" then
				if res.len > maxNormalRun then
					maxNormalRun = res.len
				end
				if allH0 and not res.hasJoker and res.len > maxPureRun then
					maxPureRun = res.len
				end
			end
		end
	end

	if keptOldCount ~= oldTileCount then
		return nil, "테이블의 기존 타일은 모두 남아 있어야 해요."
	end
	if placedCount < 1 then
		return nil, "손패 타일을 최소 1개 이상 놓아야 해요."
	end

	-- Existing tile group-membership change count (A098).
	local existingMovedCount = 0
	for id, oldKey in pairs(oldTileGroup) do
		if newTileGroup[id] ~= oldKey then
			existingMovedCount += 1
		end
	end

	-- Joker recovery check (A016):
	-- Replacing an existing table joker with a hand tile matching its declared (n, c)
	-- in a group sharing >= 2 remaining tiles from that old group, and reusing that joker
	-- in a DIFFERENT valid group in B1.
	local jokerRecovered = false
	for _, oldGroup in pairs(oldGroupByKey) do
		if oldGroup.jokers then
			for jid, binding in pairs(oldGroup.jokers) do
				local oldKey = oldGroup.key
				local jNewKey = newTileGroup[jid]
				if jNewKey and jNewKey ~= oldKey then
					-- Find if a hand tile matching (binding.n, binding.c) sits with the old group's remaining tiles.
					local restSet = {}
					local restCount = 0
					for _, oid in ipairs(oldGroup.ids) do
						if oid ~= jid then
							restSet[oid] = true
							restCount += 1
						end
					end
					for _, ng in ipairs(newGroupInfo) do
						if ng.key ~= jNewKey then
							local shared = 0
							local hasMatching = false
							for _, nid in ipairs(ng.ids) do
								if restSet[nid] then
									shared += 1
								elseif currentHandSet[nid] then
									local nt = tiles[nid]
									if nt and not isJokerTile(nt) and nt.n == binding.n and nt.c == binding.c then
										hasMatching = true
									end
								end
							end
							if hasMatching and shared >= math.min(2, restCount) then
								jokerRecovered = true
								break
							end
						end
					end
				end
				if jokerRecovered then break end
			end
		end
		if jokerRecovered then break end
	end

	-- Build remaining special rule counts after this commit.
	local hasRule = {}
	for _, rid in ipairs(newSpecialRules) do
		hasRule[rid] = true
	end

	return {
		board = newBoard,
		placedCount = placedCount,
		placedIds = placedIds,
		handRun = handRun,
		stretchedRun = stretchedRun,
		handSet = handSet,
		mixed = mixed, bridge = bridge, tollOwners = tollOwners,
		usedIds = usedIds,
		usedCount = usedCount,
		newNormalMelds = newNormalMelds,
		has4ColorSet = has4ColorSet,
		hasPure4Color = hasPure4Color,
		maxPureRun = maxPureRun,
		maxNormalRun = maxNormalRun,
		existingMovedCount = existingMovedCount,
		jokerRecovered = jokerRecovered,
		newSpecialRules = newSpecialRules,
		specialSpent = specialSpent,
		hasRule = hasRule,
		prismRule = prismRule,
	}
end

return MeldValidator
