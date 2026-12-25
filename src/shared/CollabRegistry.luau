-- RUMMY CHAOS v4.0: 25 collabs. Hard to complete, meant to swing the round once they are.
-- IDs keep their original numbers, so there are gaps.
-- Pure ID-based matching; temporary augments (e.g. A068) MUST NOT be passed in `owned`.

local CollabRegistry = {}

-- Compact, shared copy for the shop and the two-second reveal.
local headlineText = {
	C001 = "메아리 추가 공격 +4장  ·  공격 제한 무시",
	C002 = "1등을 저격하면 8장  ·  공격 제한 무시",
	C004 = "판 시작 시 일반 패 2장을 조커로 변환",
	C012 = "판마다 공격 4회 방어",
	C013 = "반사에 4장 추가  ·  공격 제한 무시",
	C015 = "주사위 6 확정  ·  자유 변환권 +1",
	C041 = "5장 중 1장 선택  ·  조커 보장 최대 3회",
	C042 = "6장 중 1장 선택  ·  판마다 4회 교체",
	C021 = "3장 이상 제출 시 상대 전원 +4장  ·  판마다 2회",
	C022 = "조커 4장 변환  ·  자유 변환권 3장",
	C025 = "2배 반사  ·  반사할 때마다 손패 1장 반납",
	C026 = "추가 턴마다 손패 2장 반납",
	C027 = "주사위와 더블 성공 확정  ·  손패 2장 반납",
	C029 = "판 시작 시 자유 변환권 4장",
	C034 = "타일 공격 면역  ·  판 시작 시 손패 2장 반납",
	C035 = "단독 꼴찌로 시작해 승리하면 2점",
	C030 = "색 무시  ·  2칸 간격  ·  13에서 1로 순환",
	C036 = "모든 상대 +10장  ·  신성한 방벽만 방어 가능",
	C037 = "기본 턴마다 조커 1장 변환  ·  손패 1장 반납",
	C038 = "3장 이상 제출 시 추가 턴  ·  최대 6회",
	C039 = "완성 시 20G  ·  프리즘 이상 상점  ·  4G 할인",
	C040 = "이번 판에서 승리하면 즉시 최종 우승",
	C044 = "자유 변환권 3장  ·  탐색 시 조커 보장",
	C045 = "최대 3장 반납  ·  조커 최대 2장  ·  전원 +3",
	C046 = "기본 턴에 7 제출 시 상대 전원 +7장",
}

local function cdef(id, priority, tier, name, requiredIds, overrideIds, desc)
	return {
		id = id,
		priority = priority,
		tier = tier,
		name = name,
		requiredIds = requiredIds,
		needs = requiredIds,
		overrideIds = overrideIds or {},
		desc = desc,
		summary = assert(headlineText[id], id),
	}
end

local combos = {
	-- 골드 8종: 증강 2개
	cdef("C001", 1, 1, "이중 폭격", { "A003", "A096" }, {}, "폭탄 배송에 메아리가 발동하면 추가 공격이 +4장 더 커지고, 공격 제한(집중 공격 면역·한도)을 무시합니다."),
	cdef("C002", 2, 1, "추적 미사일", { "A005", "A002" }, {}, "저격수로 현재 1등을 맞히면 3장 대신 8장을 먹입니다. 공격 제한(집중 공격 면역·한도)을 무시합니다."),
	cdef("C004", 4, 1, "광대 형제", { "A013", "A015" }, {}, "판 시작 시 조커의 축복이 일반 패 1장 대신 2장을 조커로 바꿉니다."),
	cdef("C012", 12, 1, "철벽 요새", { "A041", "A042" }, {}, "보호막이 매 판 막아주는 공격 횟수가 1회에서 4회로 늘어납니다."),
	cdef("C013", 13, 1, "역반격", { "A043", "A046" }, {}, "반사 거울이나 신의 거울로 공격을 되돌릴 때 +4장을 더 얹고, 공격 제한을 무시하고 반사합니다."),
	cdef("C015", 15, 1, "행운 조작", { "A063", "A066" }, {}, "신의 주사위가 항상 6(조커 2장)이 나오고, 자유 변환권 1장을 함께 받습니다."),
	cdef("C041", 41, 1, "완벽한 예지", { "A101", "A062" }, {}, "삼지선다로 패를 뽑을 때 5장을 보고 1장을 고르며, 그중 1장이 반드시 조커입니다. (조커 판당 3회)"),
	cdef("C042", 42, 1, "보물 사냥꾼", { "A102", "A074" }, {}, "타일 교체 탐색을 판당 4회 쓸 수 있고, 매번 6장을 보고 1장을 고릅니다."),

	-- 프리즘 9종: 증강 3개
	cdef("C021", 21, 2, "융단 폭격", { "A003", "A096", "A004" }, { "A003", "A096" }, "기본 턴에 3장 이상 내면 폭탄 배송 대신 모든 상대에게 4장씩 먹입니다. 공격 제한을 무시합니다. (판당 2회)"),
	cdef("C022", 22, 2, "조커 군단", { "A013", "A015", "A017" }, { "C004" }, "판 시작 시 일반 패 4장을 조커로 바꾸고 자유 변환권 3장을 받습니다."),
	cdef("C025", 25, 2, "절대 반사", { "A043", "A042", "A046" }, {}, "반사 거울이 매 판 4번까지 공격을 2배로 되돌리고, 반사할 때마다 선택 반납권 1장을 받습니다."),
	cdef("C026", 26, 2, "시간 폭주", { "A053", "A054", "A059" }, {}, "추가 턴을 시작할 때마다 선택 반납권 2장을 받습니다."),
	cdef("C027", 27, 2, "카지노의 신", { "A063", "A066", "A064" }, { "C015" }, "신의 주사위는 항상 6, 더블 오어 낫싱은 항상 성공합니다. 두 능력을 쓸 때마다 선택 반납권 2장을 받습니다."),
	cdef("C029", 29, 2, "대마법사", { "A073", "A078", "A079" }, {}, "매 판 시작할 때 자유 변환권 4장을 받습니다."),
	cdef("C034", 34, 2, "신성한 방벽", { "A041", "A047", "A049" }, {}, "모든 타일 공격에 면역이 되고, 매 판 시작할 때 선택 반납권 2장을 받습니다."),
	cdef("C035", 35, 2, "기적의 역전", { "A034", "A038", "A098" }, {}, "판 시작 시 단독 최하위였는데 그 판을 이기면 1점이 아니라 2점을 얻습니다."),

	-- 초월 8종: 증강 4개 (규칙 파괴자는 3개)
	cdef("C030", 30, 3, "규칙 파괴자", { "A083", "A084", "A082" }, {}, "색 무시 + 간격 2 + 13→1 순환을 모두 합친 3~5장 특수 조합을 턴당 3개까지 냅니다. (예: 빨11-파13-검2-주4)"),
	cdef("C036", 36, 3, "핵전쟁", { "A003", "A096", "A004", "A010" }, { "A010", "A004", "A003", "A096", "C021", "A007" }, "매 판 처음 3장 이상 내면 모든 상대에게 10장씩 먹입니다. 방어막·반사·공격 제한을 모두 무시합니다. (신성한 방벽 제외)"),
	cdef("C037", 37, 3, "광대의 신", { "A013", "A015", "A017", "A020" }, {}, "내 기본 턴이 시작될 때마다 일반 손패 1장이 조커로 변하고, 선택 반납권 1장을 받습니다."),
	cdef("C038", 38, 3, "시간의 특이점", { "A053", "A054", "A059", "A060" }, {}, "3장 이상 낼 때마다 추가 턴을 받습니다. 연속 제한이 없고 판당 추가 턴이 6회로 늘어납니다."),
	cdef("C039", 39, 3, "신들의 경매장", { "A024", "A025", "A028", "A030" }, {}, "완성 즉시 20G(매치 1회)를 받고, 상점 모든 칸에 프리즘 이상만 나오며 모든 구매가 4G 할인됩니다."),
	cdef("C040", 40, 3, "엑조디아", { "A083", "A084", "A082", "A090" }, {}, "이 콜라보를 가진 채 판을 이기면 점수와 상관없이 매치에서 즉시 우승합니다."),
	cdef("C044", 44, 3, "전지전능의 눈", { "A101", "A103", "A104", "A112" }, {}, "매 판 시작할 때 자유 변환권 3장을 받고, 모든 패 탐색 선택지에 조커가 반드시 1장 나옵니다."),
	-- Two chase recipes. A stolen use never grants recipe ownership.
	cdef("C045", 45, 2, "달빛 강탈단", { "A113", "A114", "A116" }, {}, "판마다 첫 패 교란 또는 사용권 탈취에 성공하면 선택 반납권 3장을 받고 일반 패 최대 2장이 조커가 됩니다. 모든 상대에게 타일 3장씩을 먹입니다."),
	cdef("C046", 46, 3, "열세 시의 종", { "A119", "A122", "A123", "A139" }, { "A139" }, "일곱 번째 종을 대체합니다. 기본 턴에 손에서 일반 7을 내면 모든 상대에게 7장씩 공격합니다. 집중 제한을 무시하고 선택 반납권과 자유 변환권을 각 2장씩 받습니다. (판 1회)"),
}

local byId = {}
local byAugment = {}
for _, item in ipairs(combos) do
	byId[item.id] = item
	for _, req in ipairs(item.requiredIds) do
		byAugment[req] = byAugment[req] or {}
		table.insert(byAugment[req], item)
	end
end

CollabRegistry.combos = combos
CollabRegistry.byId = byId
CollabRegistry.tierNames = { "골드", "프리즘", "초월" }

function CollabRegistry.active(owned)
	local map, ids, names = {}, {}, {}
	for _, item in ipairs(combos) do
		local ok = true
		for _, req in ipairs(item.requiredIds) do
			if not owned[req] then
				ok = false
				break
			end
		end
		if ok then
			map[item.id] = true
			table.insert(ids, item.id)
			table.insert(names, item.name)
		end
	end
	return map, ids, names
end

function CollabRegistry.forAugment(augId)
	return byAugment[augId] or {}
end

return CollabRegistry
