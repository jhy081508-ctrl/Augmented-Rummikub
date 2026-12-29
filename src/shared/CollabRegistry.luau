-- One permanent recipe per family. A pair is a passive milestone, never a second finale.
local CollabRegistry = {}
local combos, byId, byAugment = {}, {}, {}

local function trio(id, tier, name, parts, pairName, pairDesc, summary, desc)
	assert(#parts >= 1 and not byId[id], id)
	local item = {
		id = id, priority = tonumber(id:sub(2)), tier = tier, name = name,
		requiredIds = parts, needs = parts, overrideIds = {},
		pairName = pairName, pairDesc = pairDesc, summary = summary, desc = desc,
	}
	table.insert(combos, item)
	byId[id] = item
	for _, part in ipairs(parts) do
		assert(not byAugment[part], "duplicate family for " .. part)
		byAugment[part] = { item }
	end
end

trio("C025", 2, "절대 반사", { "A043", "A042", "A046" },
	"거울 조각", "첫 반사 +2장 · 거울이 없어도 1회 반사",
	"최대 4회 두 배 반사",
	"최대 4회 두 배 반사. 반사 적중 시 선택 반납 3장.")
trio("C027", 1, "카지노의 신", { "A063", "A066" },
	"하우스 우대", "주사위를 두 번 굴려 높은 값 적용",
	"주사위를 두 번 굴려 높은 값 적용",
	"주사위를 두 번 굴려 높은 값 적용")
trio("C029", 2, "대마법사", { "A073", "A078", "A079" },
	"연성", "판 시작 시 자유 변환권 1장",
	"시작 자유 변환 4장, 매 턴 2장",
	"시작 자유 변환 4장, 매 턴 2장. 네 색을 함께 내면 선택 반납 4장.")
trio("C034", 2, "신성한 방벽", { "A041", "A047", "A049" },
	"성벽", "직접 공격 방어 1회 추가",
	"타일 공격 방어",
	"시작 반납 4장 및 타일 공격 방어. 직접 공격 방어 시 자유 변환 1장.")
trio("C035", 1, "기적의 역전", { "A034", "A038" },
	"추격전", "단독 꼴찌로 시작하면 조커 변환 1장",
	"단독 꼴찌로 시작하면 조커 변환 1장",
	"단독 꼴찌로 시작하면 조커 변환 1장")
trio("C036", 3, "핵전쟁", { "A003", "A004", "A010" },
	"융단 폭격", "처음 3장 이상 내면 표적에 2장 공격",
	"첫 3장 이상 제출 시 전원 15장 관통, 궁극기 1턴 봉인 및 남은 손패 70% 선택 반납",
	"첫 3장 이상 제출 시 전원 15장 관통, 궁극기 1턴 봉인 및 남은 손패 70% 선택 반납.")
trio("C037", 3, "광대의 신", { "A013", "A015", "A020" },
	"광대 형제", "판 시작 시 조커 1장 추가",
	"시작 조커 최대 3장 · 첫 조커 제출 시 추가 턴",
	"사용 가능한 손패 3장당 조커 1장(최대 3장)으로 시작. 매 턴 부족한 조커 1장 보충, 자유 변환·선택 반납 각 1장. 초과 조커는 숫자패로 돌아오며 첫 조커 제출 시 추가 턴.")
trio("C038", 2, "질리언 · 시간의 특이점", { "A053", "A054", "A060" },
	"시간 폭주", "처음 3장 이상 내면 표적 턴 3초",
	"내 세 번째 턴부터 첫 3장 이상 제출 시 전원의 다음 턴 1초",
	"내 세 번째 턴부터 첫 3장 이상 제출 시 전원의 다음 턴 1초. 전원 시간 초과 시 판승.")
trio("C039", 3, "신들의 경매장", { "A024", "A025", "A030" },
	"우선 입찰", "판 시작 1G",
	"최초 완성 8G, 프리즘 이상 진열 및 4G 할인",
	"최초 완성 8G, 프리즘 이상 진열 및 4G 할인. 판 시작 선택 반납 5장.")
trio("C040", 3, "엑조디아", { "A083", "A084", "A082" },
	"규칙 파괴자", "판 시작 시 반자유 변환권 2장",
	"색·간격·순환 규칙 결합, 매 턴 자유 변환 5장",
	"색·간격·순환 규칙 결합, 매 턴 자유 변환 5장. 궁극기 봉인 면역.")
trio("C044", 2, "전지전능의 눈", { "A101", "A104", "A112" },
	"예지", "판 시작 시 자유 변환권 1장",
	"시작 자유 변환 3장",
	"시작 자유 변환 3장. 탐색에 조커가 등장하고 조커 선택 시 반납 2장.")
trio("C045", 1, "달빛 강탈단", { "A113", "A114" },
	"소매치기", "첫 손기술 성공 시 선택 반납권 1장",
	"첫 손기술 성공 시 선택 반납권 1장",
	"첫 손기술 성공 시 선택 반납권 1장")
trio("C046", 1, "열세 시의 종", { "A119", "A122" },
	"일곱 번째 종", "첫 7 제출 시 표적 3장 공격",
	"첫 7 제출 시 표적 3장 공격",
	"첫 7 제출 시 표적 3장 공격")
trio("C047", 1, "트리플 폭파쇼", { "A145", "A146" },
	"이중 도화선", "숫자 폭탄 피해 +2장",
	"숫자 폭탄 피해 +2장",
	"숫자 폭탄 피해 +2장")
trio("C048", 1, "달빛 금고 대탈주", { "A147", "A149" },
	"도주로", "첫 순수 4연속 제출 시 2G",
	"첫 순수 4연속 제출 시 2G",
	"첫 순수 4연속 제출 시 2G")
trio("C049", 1, "하우스 브레이커", { "A151", "A067" },
	"잭팟 예약", "합계 21 제출 시 남은 잭팟 확정",
	"합계 21 제출 시 남은 잭팟 확정",
	"합계 21 제출 시 남은 잭팟 확정")
trio("C050", 1, "대륙 횡단 특급", { "A152", "A153" },
	"환승권", "두 묶음 연결 시 선택 반납 2장",
	"두 묶음 연결 시 선택 반납 2장",
	"두 묶음 연결 시 선택 반납 2장")
trio("C051", 3, "최강 고죠 사토루", { "A161", "A162", "A163" },
	"무하한", "직접 공격 방어 1회 추가",
	"반전 술식으로 영역 봉쇄",
	"반전 술식으로 영역 봉쇄. 빨강과 파랑 각 2장 이상 동시 제출 시 전원 8장 관통과 판승.")
trio("C052", 2, "그림자 군주 성진우", { "A159" },
	"단독 성장", "첫 무료 선택 전용",
	"첫 선택 전용",
	"첫 선택 전용. 골드·추가 증강 불가. 누적 22장에 8명으로 각성. 적중량만큼 최대 3명씩 증원(최대 12명), 다음 판에도 유지. 매 판 두 번째 출격부터 10명 이상으로 적중 시 판승.")
trio("C053", 3, "마이트 가이 · 밤가이", { "A167" },
	"단독 성장", "첫 무료 선택 전용",
	"첫 선택 전용",
	"첫 선택 전용. 골드·추가 증강 불가. 1~8을 내고 3턴마다 부족한 문 하나 보충. 판별 3·6·8문 상한. 8문 개방 시 추가 턴, 4장 이상 내면 판승.")
trio("C055", 3, "잔월 연참", { "A165", "A174", "A093" },
	"칼날 갈기", "첫 같은 수 2장 이상 제출 시 반납 1장",
	"술식 해체로 전원 절단 및 타일 봉인",
	"술식 해체로 전원 절단 및 타일 봉인. 적중 후 같은 수 3색 세트 제출 시 판승.")
trio("C056", 2, "최후의 한 줄", { "A166", "A175", "A095" },
	"붉은 잉크", "판 시작 시 자유 변환권 1장",
	"기록한 수를 상대가 내면 4장 공격",
	"기록한 수를 상대가 내면 4장 공격. 두 번 적중하면 판승.")
trio("C057", 2, "홍련 검무", { "A168", "A176", "A058" },
	"호흡", "첫 제출 시 반자유 변환권 1장",
	"연속 제출 시 전원 4→8→12장 공격",
	"연속 제출 시 전원 4→8→12장 공격. 3장 이상씩 3턴 연속 제출하면 판승.")
trio("C058", 3, "태양의 신 니카", { "A169", "A177", "A094" },
	"탄력", "첫 순수 3연속에 반자유 변환권 1장",
	"봉인 면역",
	"봉인 면역. 첫 비관통 공격 2배 반송, 매 턴 자유 변환 3장. 두 번째 내 턴부터 순수 4연속 제출 시 판승.")
trio("C059", 3, "단 한 방", { "A170", "A178", "A137" },
	"약점 포착", "판 시작 시 자유 변환권 1장",
	"첫 턴 기력 2, 이후 매 턴 +1",
	"직접 피해 절반. 첫 턴 기력 2, 이후 매 턴·피격 시 +1. 기력 3에서 4장 이상 제출 시 판승.")
trio("C060", 2, "백영진", { "A172", "A179", "A141" },
	"그림자 훈련", "판 시작 시 반자유 변환권 2장",
	"첫 분신으로 변환 3장과 반납 2장",
	"첫 분신으로 변환 3장과 반납 2장. 내 세 번째 턴부터 분신 두 번 성공 후 같은 수 3색 세트 제출 시 판승.")

-- The first ingredient is the featured card. Single-card growth paths
-- are deliberately included here, never in the regular shop pool.
local characters = {
	C038 = "질리언", C051 = "고죠 사토루", C052 = "성진우", C053 = "밤가이",
	C055 = "스쿠나", C056 = "라이토", C057 = "탄지로", C058 = "루피",
	C059 = "사이타마", C060 = "나루토",
}
for id, name in pairs(characters) do
	byId[id].character = name
end

-- The same public condition drives the seat warning, the reveal, and the
-- completed board. No hand faces or secret prediction targets belong here.
local function goal(id, short, condition)
	local recipe = assert(byId[id], id)
	recipe.warning, recipe.winCondition = short, condition
end
goal("C038", "3턴째부터 전원 시간 초과", "내 3턴째부터 3장 이상 제출 후 상대 전원이 1초 제한 시간 초과")
goal("C051", "빨강 2장 + 파랑 2장", "빨강과 파랑을 각각 2장 이상 한 번에 제출")
goal("C052", "2차부터 병사 10명 출격", "매 판 두 번째 출격부터 병사 10명 이상으로 상대 1명 이상 적중")
goal("C053", "제8문 · 4장 이상", "제8문 개방 후 한 번에 4장 이상 제출")
goal("C055", "절단 후 같은 수 3색", "절단 적중 후 조커 없이 손패로 같은 수 3색 이상 제출")
goal("C056", "기록 2회 적중", "상대가 기록된 숫자를 제출해 한 판에 두 번 적중")
goal("C057", "3장씩 3턴 연속", "세 턴 연속으로 매번 손패 3장 이상 제출")
goal("C058", "2턴째부터 순수 4연속", "두 번째 자기 턴부터 조커 없이 같은 색 연속 숫자 4장 이상을 손에서 제출")
goal("C059", "기력 3 · 4장 이상", "기력 3을 채우고 한 번에 4장 이상 제출")
goal("C060", "3턴째부터 분신 2회 + 3색", "내 3턴째부터 분신 2회 성공 후 조커 없이 손패로 같은 수 3색 이상 제출")

-- Where the short summary only names a skill, give the codex the effect
-- separately from the win condition. The full description stays in the log.
byId.C051.benefit = "반전 술식으로 영역 봉쇄. 적청 융합 시 전원에게 8장 관통 공격."
byId.C052.benefit = "골드·추가 증강 포기. 누적 22장에 병사 8명으로 각성. 출격마다 적중량만큼 최대 3명씩 증원하고 다음 판에도 최대 12명 유지."
byId.C053.benefit = "골드·추가 증강 포기. 1~8을 내고 3턴마다 부족한 숫자 하나 보충. 판별 상한은 3·6·8문. 제8문 개방 시 추가 턴."
byId.C058.benefit = "봉인 면역. 첫 비관통 공격을 2배로 반송하고 매 턴 자유 변환권 3장 획득."
byId.C059.benefit = "직접 피해 절반. 첫 턴 기력 2로 시작하고 이후 매 턴과 피격 시 기력 1 증가."

CollabRegistry.combos = combos
CollabRegistry.byId = byId
CollabRegistry.tierNames = { "골드", "프리즘", "초월" }

function CollabRegistry.progress(item, owned)
	local n = 0
	for _, id in ipairs(item.requiredIds) do
		if owned[id] then n += 1 end
	end
	return n
end

-- Call with permanent augments only. A rental, theft or preview must not count.
function CollabRegistry.active(owned)
	local map, ids, names, links = {}, {}, {}, {}
	for _, item in ipairs(combos) do
		local n = CollabRegistry.progress(item, owned)
		if n >= 2 then links[item.id] = true end
		if n == 3 then
			map[item.id] = true
			table.insert(ids, item.id)
			table.insert(names, item.name)
		end
	end
	return map, ids, names, links
end

function CollabRegistry.forAugment(id)
	return byAugment[id] or {}
end

return CollabRegistry
