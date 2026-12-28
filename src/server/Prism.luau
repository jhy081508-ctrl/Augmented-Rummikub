-- Only the server owns the pair rewards and the round-ending result.
-- A finish is a scoring condition. Never delete tiles or advance the phase in an effect hook.
local State = require("./MatchState")
local Prism = {}

local function one(enabled)
	return if enabled then 1 else 0
end

function Prism.deal(m, p)
	local link, trio = p.links, p.combos
	p.linkShields = one(link.C034) + one(link.C051)
	if link.C027 then State.addGold(m, p, 2) end
	if link.C039 then p.bonusOrders += 1 end
	if link.C035 then State.grantReturn(m, p, 1, "C035", true) end
	if trio.C034 then State.grantReturn(m, p, 4, "C034", true) end
	if link.C052 then p.soldiers = if trio.C052 then 6 else math.clamp(p.soldiers, 2, 3)
	else p.soldiers = math.min(p.soldiers, 3) end
	if link.C053 then p.ki = 1 end
	p.pendingHalfConvert += one(link.C049) + 2 * (one(link.C040) + one(link.C060))
	p.pendingFreeConvert += one(link.C050) + one(link.C056) + one(link.C059)
	if link.C029 then p.pendingFreeConvert += if trio.C029 then 4 else 1 end
	if link.C044 then p.pendingFreeConvert += if trio.C044 then 3 else 1 end
end

-- A recorded number intercepts the move, then a successful counter, then the
-- submitter's condition. Ties at one priority follow resolution / seating order.
function Prism.claim(m, p, id, text, verdict)
	if not p.combos[id] or m.phase ~= "turn" then return end
	local rank = if id == "C056" then 3 elseif id == "C025" or id == "C034" then 2 else 1
	if m.prismClaim and m.prismClaim.rank >= rank then return end
	m.prismClaim = { seat = p.seat, id = id, rank = rank, text = text, verdict = verdict }
end

function Prism.pick(m, p, id)
	if not p.combos.C044 or not m.tiles[id].joker then return end
	p.prismJokers += 1
	if p.prismJokers >= 2 then
		Prism.claim(m, p, "C044", "두 번째 조커를 선택했습니다")
	else
		State.logHistory(m, p.seat .. "번 · 전지전능의 눈 1/2")
	end
end

local function first(p, id)
	local used = "link" .. id
	if not p.links[id] or p.roundUses[used] then return false end
	State.recordUsed(p, used)
	return true
end

-- Inspect the validated hand delta, never tiles which were on the table at turn start.
function Prism.commit(m, p, stats)
	local count = stats.placedCount or stats.usedCount
	local colors, ranks, distinct, jokers, sevens, duplicate = {}, {}, 0, 0, 0, false
	for id in pairs(stats.placedIds or stats.usedIds) do
		local tile = m.tiles[id]
		if tile.joker then
			jokers += 1
		else
			if not colors[tile.c] then distinct += 1 end
			colors[tile.c] = true
			if ranks[tile.n] then duplicate = true end
			ranks[tile.n] = true
			if tile.n == 7 then sevens += 1 end
		end
	end
	local c, used = p.combos, p.roundUses
	if first(p, "C057") then p.pendingHalfConvert += 1 end
	if duplicate then
		for _, id in ipairs({ "C047", "C055" }) do
			if first(p, id) then State.grantReturn(m, p, 1, id, true) end
		end
	end
	if (stats.handRun or 0) >= 3 then
		for _, id in ipairs({ "C048", "C058" }) do
			if first(p, id) then p.pendingHalfConvert += 1 end
		end
	end
	if sevens > 0 then
		p.prismSevens += sevens
		if first(p, "C046") and not c.C046 then p.pendingFreeConvert += 1 end
	end
	local function finish(id, text)
		Prism.claim(m, p, id, text)
	end
	if c.C040 and stats.prismRule then finish("C040", "세 규칙을 한 묶음에 결합") end
	if c.C035 then
		if p.startedSoleLast and count >= 4 then
			finish("C035", "단독 최하위에서 4장 이상 제출")
		elseif #p.hand <= 3 then
			finish("C035", "기적의 질주 · 남은 손패 " .. #p.hand .. "장")
		end
	end
	if c.C027 and used.A063 and used.A064 and count >= 3 then finish("C027", "주사위 6 · 더블 성공 · 3장 이상 제출") end
	if c.C029 and distinct == 4 then finish("C029", "네 가지 색 연성") end
	if c.C036 and count >= 5 then finish("C036", "한 번에 " .. count .. "장 폭발") end
	if c.C037 and jokers >= 2 then finish("C037", "두 조커 동시 제출") end
	if c.C045 and used.C045 then finish("C045", "강탈 후 탈출 성공") end
	if c.C046 and p.prismSevens >= 2 then finish("C046", "두 번째 7 · 종이 울렸다") end
	if c.C047 and used.C047 then finish("C047", "표식 세 장 동시 기폭") end
	if c.C048 and used.C048 then finish("C048", "금고 강탈 · 순수 4연속") end
	if c.C049 and stats.houseBreak then finish("C049", "손패 합계 21") end
	if c.C050 and used.C050 then finish("C050", "두 묶음 연결 · " .. stats.bridge .. "연속") end
	if c.C051 and used.A163 then finish("C051", "허식 무라사키 · 적청 융합") end
	if c.C055 and used.cutThrough and (stats.handSet or 0) >= 3 then finish("C055", "절단한 뒤 같은 수 세 색 제출") end
	if c.C058 then
		if (stats.handRun or 0) >= 5 then
			finish("C058", "순수 " .. stats.handRun .. "연속")
		elseif (stats.stretchedRun or 0) >= 5 then
			finish("C058", "반동 확장 · " .. stats.stretchedRun .. "연속")
		end
	end
	if c.C060 and used.C060 and (stats.handSet or 0) >= 3 then finish("C060", "분신으로 세 가지 색 완성") end
end

return Prism
