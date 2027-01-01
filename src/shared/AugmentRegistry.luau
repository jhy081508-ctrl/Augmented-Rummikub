-- RUMMY CHAOS v4.4: 184 augments (A001-A184) + core constants.
-- Zero Roblox globals so the exact same module runs in Studio and standalone Luau CLI tests.

local AugmentRegistry = {}

AugmentRegistry.version = "6.0"
AugmentRegistry.seats = 4
AugmentRegistry.minSeats = 2
AugmentRegistry.target = 3
AugmentRegistry.testTarget = 2
AugmentRegistry.opening = 12
AugmentRegistry.maxRounds = 9
AugmentRegistry.freePicks = 5 -- two opening drafts, then one after each of the first rounds
AugmentRegistry.limit = 7 -- the rest can only be bought with gold
AugmentRegistry.maxGold = 99
-- Keep the basic silver purchase available at each shop.
AugmentRegistry.shopAllowance = 3
AugmentRegistry.secondShopBonus = 0
AugmentRegistry.roundSeconds = 480
AugmentRegistry.turnSeconds = 60
-- Zero seconds denotes a skipped seat. A later normal turn is protected.
AugmentRegistry.flashTurnSeconds = 1
AugmentRegistry.timeSkills = {
	A053 = { count = 3, meld = "handSet", seconds = 3 },
	A054 = { count = 3, meld = "handRun", seconds = 3 },
	A059 = { count = 4, seconds = 3 },
	A060 = { count = 5, seconds = 0 },
}
AugmentRegistry.draftSeconds = 30
AugmentRegistry.shopSeconds = 40
-- The board and any winning take share this interval. A finisher does not
-- add a second pause. All seats use one deadline regardless of mute status.
AugmentRegistry.boardReviewSeconds = 4
AugmentRegistry.finisherSeconds = {
	C038 = 5.5, C051 = 6.5, C052 = 5, C053 = 6, C055 = 5.5,
	C056 = 6, C057 = 5.5, C058 = 6, C059 = 5.5, C060 = 5,
}
AugmentRegistry.resultSeconds = 10 -- round results when nobody can shop
AugmentRegistry.overSeconds = 15
AugmentRegistry.emptyPassLimit = 4
AugmentRegistry.attackCapNormal = 6
AugmentRegistry.attackCapTranscendent = 8

AugmentRegistry.colors = { "빨강", "파랑", "검정", "주황" }
AugmentRegistry.tiers = { "실버", "골드", "프리즘", "초월" }
AugmentRegistry.tierCodes = { "S", "G", "P", "X" }
AugmentRegistry.startingGold = 0
AugmentRegistry.prices = { 3, 5, 8, 12 }
AugmentRegistry.shopSlots = 4
AugmentRegistry.rerollCost = 2

AugmentRegistry.characterOpening = 40
AugmentRegistry.collabHintSecond = 65
AugmentRegistry.collabHintDraft = 45
AugmentRegistry.transcendentDraftSlot = 35
AugmentRegistry.collabHintStock = 60
AugmentRegistry.collabHintShop = 30

AugmentRegistry.odds = {
	draft1 = { 0, 70, 25, 5 },
	character = { 0, 35, 25, 40 },
	draft2 = { 0, 85, 15, 0 },
	roundDraft = { 25, 62, 12, 1 },
	shop = { 15, 40, 33, 12 },
	blackMarket = { 5, 35, 42, 18 },
}

AugmentRegistry.shopItems = {
	{ id = "pack", name = "미스터리 팩", cost = 5, desc = "무작위 미보유 증강 1개 즉시 획득 (S20/G45/P27/X8%)" },
}

AugmentRegistry.categories = {
	trick = "손기술",
	attack = "공격",
	joker = "조커·복제",
	economy = "경제·상점",
	comeback = "역전·금고",
	defense = "방어",
	time = "턴 전술",
	luck = "확률",
	alchemy = "연금술",
	rulebreak = "규칙 파괴",
	combo = "조합·콤보",
}

AugmentRegistry.categoryOrder = {
	"trick",
	"attack",
	"joker",
	"economy",
	"comeback",
	"defense",
	"time",
	"luck",
	"alchemy",
	"rulebreak",
	"combo",
}

-- Optional income in addition to the allowance between rounds.
AugmentRegistry.goldPool = {
	"A021", "A023", "A024", "A026", "A028", "A030", "A031", "A033", "A035", "A036",
	"A048", "A061", "A067", "A091", "A092", "A095", "A105", "A107", "A110", "A129", "A130", "A131", "A132",
	"A151", "A152", "A153", "A154", "A155", "A156", "A157",
}

AugmentRegistry.starterPool = {
	"A003", "A004", "A013", "A033", "A023",
	"A043", "A053", "A073", "A101", "A102",
	"A017", "A078", "A047", "A060", "A020",
	"A010", "A030", "A083", "A111",
	"A113", "A114", "A115", "A119", "A122", "A123", "A131", "A138", "A144",
	"A145", "A146", "A147", "A148", "A149", "A150",
	"A151", "A152", "A153", "A154", "A155", "A156", "A157", "A158",
	"A159", "A160", "A161", "A162", "A163", "A166", "A167", "A168", "A169", "A172",
	"A164", "A165", "A170", "A171", "A173", "A174", "A175", "A176", "A177", "A178", "A179",
}

-- Gold starter-pool augments without instant rewards (for A068 운명의 상자).
AugmentRegistry.tempBoxPool = {
	"A003", "A004", "A013", "A033", "A043", "A053", "A073", "A101", "A102",
}

local function def(id, priority, tier, category, name, desc, trigger, condition, effect, limitScope, limitMax, target, kind)
	return {
		id = id,
		priority = priority,
		tier = tier,
		category = category,
		name = name,
		desc = desc,
		trigger = trigger,
		condition = condition,
		effect = effect,
		limit = { scope = limitScope or "none", max = limitMax },
		target = target or "none",
		kind = kind or "passive",
	}
end

local items = {
	def("A180",180,2,"combo","한 단계 위","최초 영구 획득 시 무작위 미보유 P 1개 영구 지급, 매치 1회","owned","영구 보유","A180","match",1,"self","passive"),
	def("A183",183,2,"combo","치트 코드","기본 턴 연속 3개 명령 성공 8G, 실패 초기화, 매치 보상 1회","owned","영구 보유","A183","match",1,"self","passive"),
	def("A181",181,3,"combo","초월 복권","최초 영구 획득 시 무작위 미보유 X 1개 영구 지급, 성장형 제외, 매치 1회","owned","영구 보유","A181","match",1,"self","passive"),
	def("A182",182,3,"combo","이동식 상점","자기 기본 턴에 직전 상점에서 구매 및 리롤","owned","영구 보유","A182","match",1,"self","passive"),
	def("A184",184,3,"combo","완벽한 시나리오","기본 턴 연속 3개 조합 임무 성공 12G, 실패 초기화, 매치 보상 1회","owned","영구 보유","A184","match",1,"self","passive"),
	-- 공격 (A001-A010)
	def("A001", 1, 1, "attack", "작은 폭탄", "버튼을 누르면 지정한 상대에게 타일 2장을 강제로 먹입니다. (판당 1회 · 내 턴이 아니어도 사용 가능)", "base_turn_start", "수동 버튼 (판 1회)", "attack:2", "round", 1, "target", "manual_target"),
	def("A002", 2, 1, "attack", "추격자", "현재 1등(자신 제외)을 처음 공격할 때 먹이는 타일이 1장 더 늘어납니다. (판당 1회 자동)", "on_attack", "선두 첫 공격", "attack_bonus:1", "round", 1, "target", "passive"),
	def("A003", 3, 2, "attack", "폭탄 배송", "내 손패를 3장 이상 내려놓아 확정하면, 표적 상대에게 타일 2장을 먹입니다. (기본 턴 · 판 2회)", "on_commit", "내 타일 3장+ 제출", "attack:2", "round", 2, "target", "passive"),
	def("A004", 4, 2, "attack", "연쇄 폭발", "같은 숫자의 서로 다른 4색 조합을 새로 완성하면 표적 상대에게 타일 3장을 먹입니다. (턴당 1회 자동)", "on_commit", "일반 4색 세트 완성", "attack:3", "turn", 1, "target", "passive"),
	def("A005", 5, 2, "attack", "저격수", "버튼을 누르면 지정한 상대에게 타일 3장을 강제로 먹입니다. (판당 1회 · 내 턴이 아니어도 사용 가능)", "base_turn_start", "수동 버튼 (판 1회)", "attack:3", "round", 1, "target", "manual_target"),
	def("A006", 6, 2, "attack", "폭탄 공장", "누적 7장을 내면 표적에게 3장 공격합니다. 남는 장수는 이월합니다. (제출당 최대 1회)", "on_commit", "판 누적 7장 배치마다", "attack:3", "turn", 1, "target", "passive"),
	def("A007", 7, 3, "attack", "융단 폭격", "조커 없이 내 손패만으로 같은 색 연속 5장 이상을 완성하면 모든 상대에게 타일 2장씩 먹입니다. (턴당 1회)", "on_commit", "순수 5연속 이상", "attack_all:2", "turn", 1, "all_opponents", "passive"),
	def("A008", 8, 3, "attack", "전염성 폭탄", "이번 판에 단일 상대 공격이 처음 성공하면, 실제로 들어간 타일 수만큼 다른 상대 1명에게도 추가로 먹입니다.", "on_attack_hit", "판 첫 단일 공격 성공", "contagion", "round", 1, "target", "passive"),
	def("A009", 9, 3, "attack", "최후의 폭격", "제출 후 내 손패가 처음으로 1~3장이 되면 모든 상대에게 타일 3장씩 먹입니다. (판당 1회 자동)", "on_commit", "남은 손패 1~3장 진입", "attack_all:3", "round", 1, "all_opponents", "passive"),
	def("A010", 10, 4, "attack", "종말", "조커 없이 내 손패 4장으로 4색 세트를 완성하면 모든 상대에게 타일 5장씩 먹입니다. (초월 · 판당 1회)", "on_commit", "순수 4색 세트 완성", "attack_all:5", "round", 1, "all_opponents", "passive"),

	-- 조커·복제 (A011-A020)
	def("A011", 11, 1, "joker", "조커 조각", "이번 판에서 처음으로 누적 5장을 사용하면 내 손패의 일반 타일 1장을 조커로 바꿉니다.", "on_commit", "판 누적 5장 사용", "jokerize:1", "round", 1, "self", "passive"),
	def("A012", 12, 1, "joker", "행운의 광대", "직접 뽑은 일반 패가 25% 확률로 조커가 됩니다. 세 번 빗나가면 네 번째 일반 패는 확정 조커입니다. (판 1회)", "on_draw", "일반 패 뽑기", "draw_joker:25", "round", 1, "self", "passive"),
	def("A013", 13, 2, "joker", "조커의 축복", "매 판 시작할 때 내 손패의 일반 타일 1장을 무작위로 조커로 바꿉니다.", "on_round_start", "매 판 시작 시 자동", "jokerize:1", "round", 1, "self", "passive"),
	def("A014", 14, 2, "joker", "광대의 선물", "조커 없이 내 손패 4장으로 4색 세트를 완성하면 남은 일반 손패 2장을 조커로 바꿉니다. (판당 1회)", "on_commit", "순수 4색 세트 완성", "jokerize:2", "round", 1, "self", "passive"),
	def("A015", 15, 2, "joker", "복제 거울", "손패에 조커가 있을 때, 고른 일반 타일 1장을 조커로 복제합니다. (판당 1회 · 내 턴 아니어도 가능)", "base_turn_start", "수동 버튼 (조커 보유)", "copy_joker:1", "round", 1, "self", "manual_joker_copy"),
	def("A016", 16, 2, "joker", "조커 회수", "테이블의 조커를 원래 숫자/색 타일로 교체해 꺼낸 뒤 같은 턴 다른 조합에 재사용하면 손패 1장을 조커로 바꿉니다. (판 1회)", "on_commit", "조커 교체 후 재사용", "jokerize:1", "round", 1, "self", "passive"),
	def("A017", 17, 3, "joker", "광대 왕국", "한 턴에 내 타일을 5장 이상 내려놓으면 남은 일반 손패 1장을 조커로 바꿉니다. (판당 2회)", "on_commit", "내 타일 5장+ 제출", "jokerize:1", "round", 2, "self", "passive"),
	def("A018", 18, 4, "joker", "이중 조커", "규칙상 보통 조합당 조커는 1장만 되지만, 실제 타일 2장 이상을 포함한 특수 조합 1개에 조커를 2장까지 넣을 수 있습니다. (초월)", "meld_rule", "상시 조합 규칙 확장", "rule:A018", "none", nil, "self", "passive"),
	def("A019", 19, 3, "joker", "만능 복제", "손패에서 기준 타일 1장을 고르고 다른 일반 타일 2장의 숫자를 기준과 똑같이 바꿉니다. 색은 유지됩니다. (판 1회)", "base_turn_start", "수동 버튼 (일반 3장+)", "omni_copy:2", "round", 1, "self", "manual_omni_copy"),
	def("A020", 20, 4, "joker", "조커의 신", "조커 없이 내 손패 4장으로 4색 세트를 완성하면 남은 일반 손패 2장을 조커로 바꿉니다. (초월 · 판당 2회)", "on_commit", "순수 4색 세트 완성", "jokerize:2", "round", 2, "self", "passive"),

	-- 경제·상점 (A021-A030)
	def("A021", 21, 1, "economy", "용돈", "획득 즉시 4G를 받습니다. (매치당 최초 1회, 교체 후 재획득 시 중복 지급 없음)", "on_acquire", "획득 즉시 (매치 1회)", "gold:4", "match", 1, "self", "passive"),
	def("A022", 22, 1, "economy", "알뜰 쇼핑", "매 상점에서 첫 번째 유료 구매 가격이 2G 할인됩니다. (유료 최소 가격 1G)", "shop", "상점 첫 구매 시", "discount_first:2", "none", nil, "self", "passive"),
	def("A023", 23, 2, "economy", "부자의 시작", "획득 즉시 4G를 받습니다.", "on_acquire", "획득 즉시", "gold:4", "none", nil, "self", "passive"),
	def("A024", 24, 2, "economy", "황금 손길", "내 타일을 써서 새 일반 조합을 만들 때마다 조합 1개당 1G를 받습니다. (턴당 최대 2G, 판당 최대 4G)", "on_commit", "신규 일반 조합마다", "gold_per_meld:1/round_cap:4", "turn", 2, "self", "passive"),
	def("A025", 25, 2, "economy", "황금 티켓", "상점마다 기본 무료 리롤 1회에 추가로 1회를 받습니다.", "shop", "상점 진입 시", "free_reroll:1", "none", nil, "self", "passive"),
	def("A026", 26, 2, "economy", "황금 타일", "조커 없이 네 색 세트를 완성하면 6G를 받습니다. (판 1회)", "on_commit", "순수 4색 세트 완성", "gold:6", "round", 1, "self", "passive"),
	def("A027", 27, 3, "economy", "암시장", "상점 등급 확률이 높아지고(S5/G35/P42/X18%), 매 상점 첫 프리즘(P) 구매가 2G 할인됩니다.", "shop", "상점 확률 강화", "black_market", "none", nil, "self", "passive"),
	def("A028", 28, 3, "economy", "장인 보너스", "이번 판에 누적 10장을 내려놓을 때마다 4G를 받습니다. (판당 최대 8G)", "on_commit", "판 누적 10장 배치마다", "artisan_gold:4", "round", 2, "self", "passive"),
	def("A029", 29, 3, "economy", "쇼핑 중독", "상점 구매·리롤로 누적 10G를 쓸 때마다 무작위 실버(S) 증강 1개를 무료로 받습니다. (매치 최대 2회)", "shop", "누적 10G 지출마다", "free_silver_on_spend:10", "match", 2, "self", "passive"),
	def("A030", 30, 4, "economy", "황금 왕좌", "획득 즉시 8G를 받고, 매 상점 첫 유료 구매가 4G 할인됩니다. (유료 최소 가격 1G)", "on_acquire", "획득 즉시 / 매 상점", "gold:8/discount_first:4", "none", nil, "self", "passive"),

	-- 역전·금고 (A031-A040)
	def("A031", 31, 1, "comeback", "패배 수당", "판이 끝났을 때 1등이 아니면(2~4위) 다음 상점에 2G를 추가로 받습니다.", "on_round_end", "판 2~4위 종료", "gold:2", "none", nil, "self", "passive"),
	def("A032", 32, 1, "comeback", "재도전", "판에서 꼴찌(최하위)를 하면 다음 판 시작 시 내 손패 1장이 조커로 변합니다.", "on_round_end", "판 최하위 종료", "next_joker:1", "none", nil, "self", "passive"),
	def("A033", 33, 2, "comeback", "지하 금고", "기본 턴에 타일을 못 내고 넘기면 금고 단계가 +1(최대 4, 다음 판까지 유지). 이후 기본 턴에 4장 이상 내면 단계별 2/4/6/8G를 받고 초기화됩니다.", "on_commit", "패 먹기 적립 / 4장+ 개방", "vault", "none", nil, "self", "passive"),
	def("A034", 34, 2, "comeback", "최후의 희망", "판 시작 시 1등보다 승수가 1점 이상 적으면 내 손패 일반 타일 1장이 조커로 변합니다.", "on_round_start", "선두보다 1점+ 뒤처짐", "jokerize:1", "round", 1, "self", "passive"),
	def("A035", 35, 2, "comeback", "복수의 서약", "직전 판에 꼴찌를 했다가 다음 판에 1등을 차지하면 6G를 크게 받습니다.", "on_round_end", "직전 꼴찌 → 이번 1위", "gold:6", "none", nil, "self", "passive"),
	def("A036", 36, 2, "comeback", "미래 투자", "획득 즉시 3G를 받고, 이후 비최종 판 2회가 끝나면 8G를 돌려받습니다. (매치당 1회)", "on_acquire", "즉시 / 2판 종료 후", "gold:3/delayed_gold:8", "match", 1, "self", "passive"),
	def("A037", 37, 3, "comeback", "행운의 거지", "상점에 들어갈 때 보유 골드가 5G 이하이면, 그 상점의 첫 실버(S) 증강 구매가 무료(0G)가 됩니다.", "shop", "상점 진입 5G 이하", "free_silver_entry", "none", nil, "self", "passive"),
	def("A038", 38, 3, "comeback", "왕의 귀환", "판 시작 시 단독 최하위였는데 그 판에서 1등을 하면 다음 상점에 무료 프리즘(P) 증강 1개를 받습니다. (매치 1회)", "on_round_end", "단독 최하위 → 1위", "free_prism:1", "match", 1, "self", "passive"),
	def("A039", 39, 3, "comeback", "대기만성", "획득 후 비최종 판 2회가 끝나면 무작위 프리즘(P) 증강 1개를 무료로 받습니다. (매치 1회)", "on_round_end", "2판 종료 후 자동", "delayed_prism:1", "match", 1, "self", "passive"),
	def("A040", 40, 4, "comeback", "역전의 계약", "판 시작 시 1등보다 2점 이상 뒤처지면 손패 2장을 조커로 바꾸고 자유 변환권 1장을 즉시 얻습니다. (매치 1회)", "on_round_start", "선두보다 2점+ 뒤처짐", "jokerize:2/free_convert:1", "match", 1, "self", "passive"),

	-- 방어 (A041-A050)
	def("A041", 41, 1, "defense", "보호막", "매 판 처음 맞는 타일 공격 1회를 완전히 막아냅니다.", "on_defense", "타일 공격 피격 시", "shield:1", "round", 1, "self", "passive"),
	def("A042", 42, 1, "defense", "철벽", "상대 공격으로 받는 추가 타일이 매번 1장씩 줄어듭니다. (상시)", "on_defense", "타일 공격 피격 시", "reduce:1", "none", nil, "self", "passive"),
	def("A043", 43, 2, "defense", "반사 거울", "매 판 처음 맞는 타일 공격을 그대로 공격자에게 되돌려 보냅니다.", "on_defense", "타일 공격 피격 시", "reflect:1", "round", 1, "attacker", "passive"),
	def("A044", 44, 2, "defense", "복수심", "실제로 공격 타일을 받은 뒤 내 다음 기본 턴에 타일을 확정해 내면 손패 1장이 조커로 변합니다. (판당 2회)", "on_commit", "피격 후 제출 시", "jokerize:1", "round", 2, "self", "passive"),
	def("A045", 45, 2, "defense", "반송 딱지", "미리 붙여 두면 다음 직접 공격에서 1장을 빼 공격자에게 돌려보냅니다. 반사나 관통 공격에는 소모되지 않습니다. (판 1회)", "manual", "수동 장착", "return_stamp:1", "round", 1, "self", "manual_instant"),
	def("A046", 46, 2, "defense", "역습", "한 번의 공격으로 실제로 3장 이상 받으면, 즉시 공격자에게 타일 2장을 반격으로 먹입니다. (라운드당 1회)", "on_defense", "한 번에 3장+ 피격", "counter:2", "cycle", 1, "attacker", "passive"),
	def("A047", 47, 3, "defense", "절대 방패", "매 판 처음 맞는 타일 공격 2회를 완전히 막아냅니다.", "on_defense", "타일 공격 피격 시", "shield:2", "round", 2, "self", "passive"),
	def("A048", 48, 3, "defense", "흡수", "공격으로 실제로 타일을 받을 때마다 1장당 1G를 얻습니다. (판당 최대 4G)", "on_defense", "실제 공격 타일 수령", "absorb_gold:4", "round", 4, "self", "passive"),
	def("A049", 49, 3, "defense", "불굴", "맞기 직전 내 손패가 1~3장뿐이면, 받는 타일 공격량이 절반(올림)으로 줄어듭니다. (상시)", "on_defense", "손패 1~3장일 때 피격", "halve_ceil", "none", nil, "self", "passive"),
	def("A050", 50, 4, "defense", "신의 거울", "매 판 처음 맞는 타일 공격을 2배로 뻥튀기해 공격자에게 반사합니다. (초월 · 판당 1회)", "on_defense", "타일 공격 피격 시", "reflect_double:1", "round", 1, "attacker", "passive"),

	-- 턴 전술과 손패 조작 (A051-A060)
	def("A051", 51, 1, "alchemy", "짝패 자석", "남길 기준 패와 반납할 일반 패를 직접 고릅니다. 더미에서 기준과 숫자가 같고 색이 다른 패를 받습니다. (판 1회)", "manual", "기준 패 선택", "magnet:1", "round", 1, "self", "manual_single"),
	def("A052", 52, 1, "time", "재시도", "판당 1회, 기본 턴에 패를 1장 뽑은 뒤 턴을 넘기지 않고 남은 시간에 바로 배치를 시도할 수 있습니다.", "on_draw", "기본 턴 패 먹기 시", "retry_draw", "round", 1, "self", "passive"),
	def("A053", 53, 2, "time", "달빛 봉인", "조커 없이 손에서 같은 숫자 3색 이상을 모아 내면 표적의 다음 턴은 3초입니다. (판 1회)", "on_commit", "손패 순수 세트 3색+", "time_control", "round", 1, "target", "passive"),
	def("A054", 54, 2, "time", "섬광 베기", "조커 없이 손에서 같은 색 3연속 이상을 내면 표적의 다음 턴은 3초입니다. (판 1회)", "on_commit", "손패 순수 연속 3장+", "time_control", "round", 1, "target", "passive"),
	def("A055", 55, 2, "trick", "위조 전문가", "내 일반 패 1장을 골라 상대의 무작위 일반 패와 똑같이 만듭니다. 이미 같은 패는 제외하고 원본은 상대에게 남습니다. (판 1회)", "manual", "상대와 내 패 선택", "forgery:1", "round", 1, "target", "manual_trade"),
	def("A056", 56, 2, "comeback", "와신상담", "기본 턴에 두 번 연속으로 한 장도 내지 못하고 넘기면 자유 변환권을 1장 받습니다. (판 1회)", "on_turn_end", "연속 2회 패 먹기·패스", "miss_streak:2", "round", 1, "self", "passive"),
	def("A057", 57, 3, "time", "시간 역행", "직전 공격으로 받은 일반 패 중 1~2장을 직접 골라 반납합니다. 손에 한 장은 남겨야 합니다. (판 1회)", "base_turn_start", "수동 버튼 (피격 후)", "rewind:2", "round", 1, "self", "manual_instant"),
	def("A058", 58, 3, "combo", "불꽃놀이", "조커 없이 손에서 같은 색 5연속 이상을 내면 남은 일반 패 1장이 조커로 변하고 반자유 변환권 1장을 받습니다. (판 1회)", "on_commit", "순수 5연속 이상", "jokerize:1/grant_half:1", "round", 1, "self", "passive"),
	def("A059", 59, 3, "time", "빙결 결계", "한 번에 손에서 4장 이상 내면 표적의 다음 턴은 3초입니다. (판 1회)", "on_commit", "내 타일 4장+ 제출", "time_control", "round", 1, "target", "passive"),
	def("A060", 60, 4, "time", "시간 정지", "한 번에 손에서 5장 이상 내면 표적의 다음 차례를 봉인합니다. 봉인된 차례에는 패를 먹지 않습니다. (판 1회)", "on_commit", "내 타일 5장+ 제출", "time_control", "round", 1, "target", "passive"),

	-- 확률 (A061-A070)
	def("A061", 61, 1, "luck", "행운의 동전", "기본 턴에 3장 이상 내면 앞면은 2G, 뒷면은 반자유 변환권 1장입니다. 뒷면이 한 번 나오면 그 판에는 계속 2G를 받습니다.", "on_commit", "내 타일 3장+ 제출", "coin_flip:2", "base_turn", 1, "self", "passive"),
	def("A062", 62, 1, "luck", "행운의 뽑기", "패 먹기에서 다른 탐색이 없으면 2장을 보고 원하는 1장을 가져옵니다. (판 2회)", "on_draw", "패 먹기", "draw_choice:2", "round", 2, "self", "passive"),
	def("A063", 63, 2, "luck", "신의 주사위", "주사위 1은 반자유 변환권 1장, 2~3은 조커 1장, 4~5는 자유 변환권 1장, 6은 조커 2장입니다. (판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "god_dice", "round", 1, "self", "manual_instant"),
	def("A064", 64, 2, "luck", "더블 오어 낫싱", "50% 확률로 일반 패 2장이 조커가 됩니다. 실패하면 패 1장을 먹습니다. (판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "double_nothing", "round", 1, "self", "manual_instant"),
	def("A065", 65, 2, "luck", "복불복 폭탄", "자신을 포함한 모든 플레이어 중 완전 무작위 1명에게 타일 3장을 먹입니다. (판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "roulette_bomb:3", "round", 1, "random_all", "manual_instant"),
	def("A066", 66, 2, "luck", "도박꾼", "기본 턴에 처음 패를 먹고 넘기거나 패스하면 반자유 변환권 1장. 더블 오어 낫싱과 올인 성공률이 65%로 오릅니다.", "passive", "첫 패스 · 도박 강화", "gambler_bonus", "none", nil, "self", "passive"),
	def("A067", 67, 3, "luck", "잭팟", "기본 턴에 3장 이상 내면 당첨률 25→50→100%. 순수 5연속은 즉시 당첨! 6G. 빗나가면 1G. (판 1회 당첨)", "on_commit", "기본 턴 3장 이상", "jackpot:5", "round", 1, "self", "passive"),
	def("A068", 68, 3, "luck", "운명의 상자", "매 판 시작할 때 보유하지 않은 골드 핵심 증강 1개를 그 판 동안만 임시로 빌려 씁니다. (콜라보 조건에는 불포함)", "on_round_start", "매 판 시작 시 자동", "temp_gold", "round", 1, "self", "passive"),
	def("A069", 69, 3, "luck", "올인", "50% 확률로 자유 변환권 3장을 얻습니다. 실패하면 패 1장을 먹습니다. (판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "all_in", "round", 1, "self", "manual_instant"),
	def("A070", 70, 4, "luck", "기적의 주사위", "주사위(1~6)를 굴려 자유 변환권을 얻습니다. 1~2: 2장 / 3~5: 3장 / 6: 4장. (초월 · 판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "miracle_dice", "round", 1, "self", "manual_instant"),

	-- 연금술 (A071-A080)
	def("A071", 71, 1, "alchemy", "색상 변경", "내 손패의 일반 타일 1장을 골라 원하는 색(빨/파/검/주)으로 바꿉니다. (판 1회 · 내 턴 아니어도 가능)", "base_turn_start", "수동 버튼 (판 1회)", "recolor:1", "round", 1, "self", "manual_color"),
	def("A072", 72, 1, "alchemy", "숫자 조정", "내 손패의 일반 타일 1장의 숫자를 ±1 바꿉니다. (예: 7→6 또는 8, 판 1회 · 내 턴 아니어도 가능)", "base_turn_start", "수동 버튼 (판 1회)", "nudge:1", "round", 1, "self", "manual_delta"),
	def("A073", 73, 2, "alchemy", "연금술사", "내 손패의 일반 타일 1장의 숫자 또는 색 중 하나를 원하는 대로 바꿉니다. (판 2회 · 내 턴 아니어도 가능)", "base_turn_start", "수동 버튼 (판 2회)", "half_convert:1", "round", 2, "self", "manual_half"),
	def("A074", 74, 2, "alchemy", "교환술", "내 일반 손패 2장을 더미의 새 타일 2장과 맞바꿉니다. (더미 2장 이상 필요, 판 2회)", "base_turn_start", "수동 버튼 (더미 2장+)", "exchange:2", "round", 2, "self", "manual_exchange"),
	def("A075", 75, 2, "alchemy", "쌍둥이", "내 일반 손패 2장을 골라 둘 다 같은 숫자로 통일합니다. 색은 유지됩니다. (판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "twin_num:2", "round", 1, "self", "manual_twin"),
	def("A076", 76, 2, "alchemy", "색상 통일", "내 일반 손패 3장을 골라 모두 같은 색으로 통일합니다. (판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "unify_color:3", "round", 1, "self", "manual_color3"),
	def("A077", 77, 3, "alchemy", "완벽한 숫자", "내 일반 손패 3장을 골라 원하는 같은 숫자(1~13)로 한꺼번에 바꿉니다. (판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "perfect_num:3", "round", 1, "self", "manual_num3"),
	def("A078", 78, 3, "alchemy", "창조의 손", "내 일반 손패 1장의 숫자와 색을 둘 다 자유롭게 바꿉니다. (판 2회 · 내 턴 아니어도 가능)", "base_turn_start", "수동 버튼 (판 2회)", "free_convert:1", "round", 2, "self", "manual_free"),
	def("A079", 79, 3, "alchemy", "대연금술", "매 판 시작할 때 '숫자 또는 색 변경권(반자유 변환권)' 2장을 즉시 지급받습니다. (내 턴 아니어도 사용 가능)", "on_round_start", "매 판 시작 시 자동", "grant_half:2", "round", 1, "self", "passive"),
	def("A080", 80, 4, "alchemy", "창조신", "조커 없이 내 손패 4장으로 4색 세트를 완성하면 자유 변환권 3장을 즉시 얻습니다. (초월 · 판 1회)", "on_commit", "순수 4색 세트 완성", "grant_free:3", "round", 1, "self", "passive"),

	-- 규칙 파괴 (A081-A090)
	def("A081", 81, 1, "rulebreak", "작은 예외", "색이 달라도 연속 숫자 3장을 한 조합으로 낼 수 있습니다. (예: 빨강5-파랑6-검정7 · 판 1회)", "meld_rule", "특수 조합 (판 1회)", "rule:A081", "round", 1, "self", "passive"),
	def("A082", 82, 1, "rulebreak", "순환 숫자", "같은 색으로 13에서 1로 이어지는 3장 조합을 허용합니다. (예: 빨강 12-13-1 또는 13-1-2 · 상시)", "meld_rule", "특수 조합 (상시)", "rule:A082", "none", nil, "self", "passive"),
	def("A083", 83, 4, "rulebreak", "색맹", "색이 달라도 연속 숫자 3~5장을 한 조합으로 낼 수 있습니다. (초월 · 턴당 1개, 판당 2개)", "meld_rule", "특수 조합 (판 2개)", "rule:A083", "round", 2, "self", "passive"),
	def("A084", 84, 4, "rulebreak", "평행세계", "같은 색에서 숫자가 2씩 뛰는 3장 이상 조합을 허용합니다. (예: 빨강 1-3-5 또는 4-6-8-10 · 초월 · 상시)", "meld_rule", "특수 조합 (상시)", "rule:A084", "none", nil, "self", "passive"),
	def("A085", 85, 3, "rulebreak", "쌍둥이 세계", "서로 다른 숫자의 2장짜리 페어 2쌍을 한 조합(4장)으로 묶을 수 있습니다. (예: 빨7-파7 + 검9-주9 · 판 2회)", "meld_rule", "특수 조합 (판 2회)", "rule:A085", "round", 2, "self", "passive"),
	def("A086", 86, 3, "rulebreak", "거울 세계", "조커 없이 같은 색 실제 타일 3장으로 a-b-a(차이 1) 대칭 조합을 허용합니다. (예: 빨강 5-6-5 · 상시)", "meld_rule", "특수 조합 (상시)", "rule:A086", "none", nil, "self", "passive"),
	def("A087", 87, 3, "rulebreak", "연결 고리", "같은 색의 연속 2장 묶음 두 개를 한 조합(4장)으로 낼 수 있습니다. 두 묶음 사이 간격은 2 이상. (예: 빨강 1-2 + 5-6 · 판 1회)", "meld_rule", "특수 조합 (판 1회)", "rule:A087", "round", 1, "self", "passive"),
	def("A088", 88, 4, "rulebreak", "색상의 지배자", "같은 숫자 3~4장 조합에서 딱 한 가지 색이 2장 중복되어도 허용합니다. (예: 빨7-빨7-파7 · 초월 · 상시)", "meld_rule", "특수 조합 (상시)", "rule:A088", "none", nil, "self", "passive"),
	def("A089", 89, 4, "rulebreak", "무한 순환", "같은 색으로 13 다음 1로 계속 이어지는 3~13장 순환 연속 조합을 허용합니다. (예: 빨강 11-12-13-1-2 · 초월 · 상시)", "meld_rule", "특수 조합 (상시)", "rule:A089", "none", nil, "self", "passive"),
	def("A090", 90, 4, "rulebreak", "절대 규칙", "같은 색으로 숫자 a, a+1, a+3, a+4(가운데 하나 건너뜀) 4장을 한 조합으로 냅니다. (예: 빨강 1-2-4-5 · 판 1회)", "meld_rule", "특수 조합 (판 1회)", "rule:A090", "round", 1, "self", "passive"),

	-- 조합·콤보 (A091-A100)
	def("A091", 91, 1, "combo", "은메달 수집가", "판이 끝났을 때 2위를 하면 2G를 추가로 받습니다.", "on_round_end", "판 2위 종료", "gold:2", "none", nil, "self", "passive"),
	def("A092", 92, 1, "combo", "콤보 입문", "한 턴에 내 타일을 4장 이상 사용하면 2G를 추가로 받습니다. (턴당 1회)", "on_commit", "내 타일 4장+ 사용", "gold:2", "turn", 1, "self", "passive"),
	def("A093", 93, 3, "combo", "도미노", "한 턴에 내 타일을 섞어 새 일반 조합을 2개 이상 만들면 표적 상대에게 타일 3장을 먹입니다. (턴당 1회)", "on_commit", "신규 일반 조합 2개+", "attack:3", "turn", 1, "target", "passive"),
	def("A094", 94, 3, "combo", "장거리 미사일", "같은 색 연속 숫자 7장 이상 조합을 새로 완성하면 표적 상대에게 타일 4장을 먹입니다. (판당 1회)", "on_commit", "일반 7연속 이상", "attack:4", "round", 1, "target", "passive"),
	def("A095", 95, 2, "combo", "현상금 사냥꾼", "이번 판 시작할 때 1등이었던 플레이어보다 더 높은 순위로 판을 마치면 3G를 받습니다.", "on_round_end", "시작 선두보다 상위", "gold:3", "none", nil, "self", "passive"),
	def("A096", 96, 2, "combo", "메아리", "이번 판에 내 조합 제출로 발생한 첫 단일 공격이 성공하면, 들어간 타일 수만큼 같은 상대에게 1번 더 먹입니다.", "on_attack_hit", "판 첫 단일 공격 성공", "echo", "round", 1, "target", "passive"),
	def("A097", 97, 3, "combo", "완벽주의자", "기본 턴에 5장 이상 내면 자유 변환권 1장, 6장 이상이면 선택 반납권 1장도 받습니다. (판 1회)", "on_commit", "내 타일 5장+ 제출", "grant_free:1", "round", 1, "self", "passive"),
	def("A098", 98, 3, "combo", "테이블의 지배자", "테이블 기존 타일 6장 이상의 묶음을 바꾸면서 내 타일 3장 이상을 내면 손패 1장이 조커로 변합니다. (판 2회)", "on_commit", "기존 6장+ 재조합", "jokerize:1", "round", 2, "self", "passive"),
	def("A099", 99, 3, "combo", "콤보 마스터", "한 번에 새 일반 조합을 2개 만들면 모든 상대에게 2장씩, 3개 이상이면 4장씩 공격합니다. (판 1회)", "on_commit", "신규 일반 조합 2개+", "attack_all:2", "round", 1, "all_opponents", "passive"),
	def("A100", 100, 4, "combo", "핵폭탄", "기본 턴에 내 타일을 8장 이상 한 번에 내려놓으면 모든 상대에게 타일 6장씩 먹입니다. (초월 · 판당 1회)", "on_commit", "내 타일 8장+ 제출", "attack_all:6", "round", 1, "all_opponents", "passive"),

	-- 신규 확장 (A101-A112)
	def("A101", 101, 2, "luck", "삼지선다", "기본 턴에 패를 먹을 때 무작위 1장 대신 더미에서 3장을 먼저 보고 원하는 1장을 골라 가져옵니다. (상시)", "on_draw", "타일 뽑기 시 (상시)", "scry_draw:3", "none", nil, "self", "passive"),
	def("A102", 102, 2, "alchemy", "타일 교체 탐색", "일반 손패 1장을 고른 뒤 더미에서 3장을 먼저 보고 원하는 1장과 맞바꿉니다. (판 2회 · 내 턴 아니어도 가능)", "base_turn_start", "수동 버튼 (판 2회)", "scry_swap:3", "round", 2, "self", "manual_scry_swap"),
	def("A103", 103, 3, "luck", "색상 탐색기", "원하는 색을 고르면 더미에서 그 색 타일 3장을 보여주고, 원하는 1장을 골라 일반 손패 1장과 교체합니다. (판 2회)", "base_turn_start", "수동 버튼 (판 2회)", "scry_color:3", "round", 2, "self", "manual_scry_color"),
	def("A104", 104, 3, "joker", "예언자의 조커", "탐색에 조커가 없으면 선택지 하나가 조커로 변합니다. 탐색 능력이 없어도 첫 패 먹기에 2장을 보고 고릅니다. (변환 판 1회)", "on_scry", "패 탐색 선택 시", "scry_joker:100", "round", 1, "self", "passive"),
	def("A105", 105, 1, "economy", "전술 보급상", "매 판 시작 시 2G를 받고, 상점의 유료 리롤 비용이 2G에서 1G로 줄어듭니다.", "on_round_start", "판 시작 / 상점 리롤", "round_gold:2/reroll_cost:1", "none", nil, "self", "passive"),
	def("A106", 106, 2, "economy", "단골 손님", "상점에서 증강을 유료 구매할 때마다 1G 캐시백을 받고, 매 상점 무료 리롤이 +1회 추가됩니다.", "shop", "상점 구매·진입 시", "cashback:1/free_reroll:1", "none", nil, "self", "passive"),
	def("A107", 107, 2, "attack", "소매치기", "손패 제출 시 표적에게 최대 2G 강탈. 판 3회 · 매치 4회, 총 6G. 실패도 소모.", "on_attack_hit", "공격 성공 시", "steal_gold:2", "turn", 1, "target", "passive"),
	def("A108", 108, 3, "attack", "혼돈의 바람", "지정한 상대의 일반 손패 2장을 강제로 더미의 무작위 새 타일 2장과 뒤섞어 바꿉니다. (판 1회 · 내 턴 아니어도 가능)", "base_turn_start", "수동 버튼 (판 1회)", "scramble_hand:2", "round", 1, "target", "manual_target"),
	def("A109", 109, 3, "alchemy", "숫자 미러", "내 일반 손패 1장의 숫자를 14에서 뺀 값으로 뒤집습니다. (예: 1↔13, 2↔12, 6↔8 · 색 유지 · 판 2회)", "base_turn_start", "수동 버튼 (판 2회)", "mirror_num:1", "round", 2, "self", "manual_mirror"),
	def("A110", 110, 2, "defense", "황금 갑옷", "직접 공격에 맞거나 방어·반사에 성공하면 3G를 받습니다. (판 최대 6G)", "on_defense", "방어·반사 또는 피격", "gold_armor:3", "none", nil, "self", "passive"),
	def("A111", 111, 4, "rulebreak", "2장 콤보", "조커 없이 같은 색 연속 2장(예: 빨5-6) 또는 같은 숫자 다른 색 2장(예: 빨7-파7)을 특수 조합으로 낼 수 있습니다. (초월 · 턴당 1개, 판당 2개)", "meld_rule", "특수 조합 (판 2개)", "rule:A111", "round", 2, "self", "passive"),
	def("A112", 112, 4, "luck", "운명의 서고", "일반 손패 1장을 고르고 더미에서 5장을 먼저 보고 원하는 1장과 맞바꾼 뒤, 자유 변환권 1장을 즉시 얻습니다. (초월 · 판 1회)", "base_turn_start", "수동 버튼 (판 1회)", "scry_swap:5/free_convert:1", "round", 1, "self", "manual_scry_swap"),

	-- Midnight rooftop collection
	def("A113", 113, 2, "trick", "소매 속 한 수", "내가 고른 일반 패와 표적의 무작위 일반 패를 한 장씩 맞바꿉니다. (판 1회)", "manual", "수동 버튼", "A113", "round", 1, "target", "manual_trade"),
	def("A114", 114, 3, "trick", "장발장", "상대의 실버·골드 수동 증강 중 하나에서 사용권 1회를 훔칩니다. 대상이 없으면 반자유 변환권 1장. (판 1회)", "manual", "수동 버튼", "A114", "round", 1, "target", "manual_target"),
	def("A115", 115, 2, "trick", "야시장 바꿔치기", "표적의 가장 높은 일반 패를 가져오고 내가 고른 일반 패를 건넵니다. (판 1회)", "manual", "수동 버튼", "A115", "round", 1, "target", "manual_trade"),
	def("A116", 116, 2, "trick", "슬쩍 한 입", "내가 고른 일반 패를 반납하고 표적의 무작위 일반 패를 가져옵니다. 표적은 더미에서 한 장을 보충합니다. (판 1회)", "manual", "수동 버튼", "A116", "round", 1, "target", "manual_trade"),
	def("A117", 117, 1, "trick", "빈 소매", "상대의 패 교란이나 사용권 도둑질을 한 번 막고 반자유 변환권 1장을 받습니다. (판 1회)", "midnight", "교란 방어", "A117", "round", 1, "self", "passive"),
	def("A118", 118, 3, "trick", "가면 무도회", "내가 고른 일반 패와 표적의 숫자가 다른 일반 패 1장이 서로 숫자만 바꿉니다. 내 색은 그대로입니다. (판 2회)", "manual", "수동 버튼", "A118", "round", 2, "target", "manual_trade"),
	def("A119", 119, 2, "luck", "캡슐 뽑기", "반자유 변환권 1장(50%), 조커 변환 1장(25%), 표적에 타일 2장(25%) 중 하나가 나옵니다. (판 1회)", "manual", "수동 버튼", "A119", "round", 1, "self", "manual_instant"),
	def("A120", 120, 1, "luck", "동전의 뒷면", "기본 턴에서 처음 패를 먹고 넘기거나 패스하면 앞면은 반자유 변환권 1장, 뒷면은 표적에게 타일 1장 공격입니다. (각 50% · 판 1회)", "on_turn_end", "첫 패 먹기·패스", "coin:half/attack", "round", 1, "self", "passive"),
	def("A121", 121, 3, "luck", "자정 열차", "판 시작에 정해진 행운의 숫자를 기본 턴에 손에서 내면 선택 반납권 2장을 받습니다. (판 1회)", "midnight", "행운의 숫자 제출", "A121", "round", 1, "self", "passive"),
	def("A122", 122, 2, "luck", "비밀 봉투", "더미에서 2~5장(각 25%, 남은 장수 한도)을 보고 1장을 골라 내 일반 패와 교환합니다. (판 1회)", "manual", "수동 버튼", "A122", "round", 1, "self", "manual_scry_swap"),
	def("A123", 123, 4, "luck", "유성우", "일반 패 2장을 더미와 교환합니다. 새 패마다 30%로 조커가 되고 둘 다 빗나가면 자유 변환권 1장. (판 1회)", "manual", "수동 버튼", "A123", "round", 1, "self", "manual_exchange"),
	def("A124", 124, 1, "alchemy", "한 칸 건너", "고른 일반 패의 숫자를 정확히 2만큼 올리거나 내립니다. (판 1회)", "manual", "수동 버튼", "A124", "round", 1, "self", "manual_delta"),
	def("A125", 125, 2, "alchemy", "쌍방 통행", "일반 패 2장의 색을 서로 교환합니다. 숫자는 그대로 유지됩니다. (판 1회)", "manual", "수동 버튼", "A125", "round", 1, "self", "manual_exchange"),
	def("A126", 126, 2, "alchemy", "시계 수리공", "일반 패의 숫자를 6칸 앞으로 돌립니다. 13 다음은 1입니다. (판 2회)", "manual", "수동 버튼", "A126", "round", 2, "self", "manual_single"),
	def("A127", 127, 3, "alchemy", "쌍둥이 별", "일반 패 2장의 숫자 합이 14라면 그중 먼저 고른 패가 조커로 변합니다. (판 1회)", "manual", "수동 버튼", "A127", "round", 1, "self", "manual_exchange"),
	def("A128", 128, 1, "alchemy", "끝과 시작", "1이나 13인 일반 패를 골라 반대편 끝으로 옮깁니다. 색은 유지됩니다. (판 2회)", "manual", "수동 버튼", "A128", "round", 2, "self", "manual_single"),
	def("A129", 129, 2, "economy", "야간 수당", "기본 턴에 패를 먹고 넘기거나 패스하면 차례로 1G, 2G, 3G를 받습니다. (판 3회)", "midnight", "패 먹기·패스", "A129", "round", 3, "self", "passive"),
	def("A130", 130, 1, "economy", "딱 맞는 거스름돈", "한 턴에 손에서 정확히 3장씩 내면 차례로 1G, 2G, 3G를 받습니다. (판 3회)", "midnight", "정확히 3장", "A130", "round", 3, "self", "passive"),
	def("A131", 131, 3, "economy", "행운의 급여일", "매 판 시작에 급여를 추첨합니다. 3G(50%), 4G(40%), 6G(10%).", "midnight", "판 시작", "A131", "round", 1, "self", "passive"),
	def("A132", 132, 2, "economy", "색종이 수집가", "한 번에 손에서 서로 다른 네 색을 모두 사용하면 4G를 받습니다. 조커는 제외합니다. (판 1회)", "midnight", "4색 동시 사용", "A132", "round", 1, "self", "passive"),
	def("A133", 133, 2, "defense", "에어백", "한 번에 공격 타일을 3장 이상 받으면 그중 1장을 조커로 바꿉니다. (판 1회)", "midnight", "3장 이상 피격", "A133", "round", 1, "self", "passive"),
	def("A134", 134, 1, "defense", "안전거리", "공격 직전 내 손패가 10장 이상이면 타일 피해를 1장 줄입니다. (판 2회)", "midnight", "손패 10장 이상", "A134", "round", 2, "self", "passive"),
	def("A135", 135, 2, "defense", "비상구", "공격을 받아 손패가 15장 이상이 되면 선택 반납권 2장을 받습니다. (판 1회)", "midnight", "피격 후 15장 이상", "A135", "round", 1, "self", "passive"),
	def("A136", 136, 3, "defense", "야간 경비", "기본 턴에 패를 먹거나 패스하면 다음 타일 공격을 2장 줄이는 방어막이 생깁니다. 중첩되지 않습니다. (판 2회)", "midnight", "패 먹기·패스", "A136", "round", 2, "self", "passive"),
	def("A137", 137, 3, "attack", "바늘 한 방", "기본 턴에 손에서 정확히 1장을 내면 표적에게 1장을 먹입니다. (판 2회)", "midnight", "1장 제출", "A137", "round", 2, "self", "passive"),
	def("A138", 138, 2, "attack", "도화선", "기본 턴 2회 연속으로 손에서 3장 이상을 내면 모든 상대에게 2장씩 먹입니다. (판 1회)", "midnight", "연속 3장 이상", "A138", "round", 1, "self", "passive"),
	def("A139", 139, 3, "attack", "일곱 번째 종", "이번 판에 손에서 낸 숫자 7이 두 장 쌓이면 모든 상대에게 3장씩 먹입니다. 두 턴에 나눠 내도 됩니다. (판 1회)", "midnight", "7 누적 2장", "A139", "round", 1, "self", "passive"),
	def("A140", 140, 2, "attack", "이판사판", "표적을 정해 1~4장 중 하나의 타일 공격을 합니다. 각 25%입니다. (판 1회)", "manual", "수동 버튼", "A140", "round", 1, "target", "manual_target"),
	def("A141", 141, 2, "combo", "삼색 깃발", "한 턴에 손에서 정확히 세 가지 색을 사용하면 반자유 변환권 1장을 받습니다. (판 1회)", "midnight", "3색 제출", "A141", "round", 1, "self", "passive"),
	def("A142", 142, 3, "combo", "곡예사", "테이블 타일 4장 이상을 옮기고 손에서 2장 이상 내면 선택 반납권 2장을 받습니다. (판 1회)", "midnight", "테이블 재배치", "A142", "round", 1, "self", "passive"),
	def("A143", 143, 2, "comeback", "막차 탑승", "다른 플레이어가 나보다 5장 이상 적게 들고 있으면 내 일반 패 1장을 직접 골라 반납합니다. (판 1회)", "manual", "수동 버튼", "A143", "round", 1, "self", "manual_single"),
	def("A144", 144, 4, "comeback", "월식", "기본 턴 시작 시 손패가 단독 최다이고 최저와 5장 이상 차이 나면 선택 반납권 2장과 자유 변환권 1장을 받습니다. (판 1회)", "midnight", "단독 최다 +5장", "A144", "round", 1, "self", "passive"),
	def("A145",145,2,"attack","숫자 시한폭탄","내 일반 패 하나의 숫자에 폭탄을 심습니다. 그 숫자를 손에서 내면 표적에게 2장 공격합니다. (판 1회)","manual","숫자 선택","A145","round",1,"self","manual_single"),
	def("A146",146,2,"combo","트리플 페이","같은 숫자 2장을 한 번에 내면 반자유 변환권 1장. 3장 이상이면 선택 반납권 1장도 받습니다. (판 1회)","midnight","같은 숫자 2장 이상","A146","round",1,"self","passive"),
	def("A147",147,3,"trick","고양이 낚싯대","기준 패와 건넬 패를 고릅니다. 표적에게서 기준과 같은 색의 앞뒤 숫자 한 장을 낚아 맞바꿉니다. 없으면 반자유 변환권 1장. (판 1회)","manual","기준과 교환 패 선택","A147","round",1,"target","manual_trade"),
	def("A148",148,2,"defense","폭탄 먹는 광대","상대가 중복패를 겨냥해 공격하면 그 공격으로 받은 중복패 한 장이 조커로 바뀝니다. (판 1회)","midnight","중복패 피격","A148","round",1,"self","passive"),
	def("A149",149,2,"alchemy","꼬리 붙이기","일반 패 두 장을 차례로 고릅니다. 두 번째 패를 첫 패와 같은 색의 다음 숫자로 바꿉니다. 13이면 12가 됩니다. (판 1회)","manual","기준과 변환 패 선택","A149","round",1,"self","manual_exchange"),
	def("A150",150,2,"attack","번개 볼링","기본 턴에 손에서 조커 없이 같은 색 3연속 이상을 내면 표적에게 1~3장 무작위 공격. 5연속 이상은 확정 3장입니다. (판 1회)","midnight","순수 3연속 이상","A150","round",1,"target","passive"),
	def("A151",151,3,"luck","스물하나","기본 턴에 낸 일반 패 합이 21이면 7G와 자유 변환권 1장! 20이면 2G를 받고 21에 다시 도전합니다. (각 판 1회)","midnight","합계 20·21","A151","round",1,"self","passive"),
	def("A152",152,3,"combo","오작교","서로 다른 두 묶음의 타일 사이에 내 패를 넣어 조커 없는 일반 연속을 만들면 5G와 선택 반납권 1장. (판 1회)","midnight","두 묶음 연결","A152","round",1,"self","passive"),
	def("A153",153,2,"economy","틈새 장사","테이블 패와 내 패를 섞어 일반 조합을 만들면 첫 성공에 2G, 두 번째에 4G를 받습니다. (판 2회)","midnight","기존 패와 조합","A153","round",2,"self","passive"),
	def("A154",154,2,"economy","황금알","손패의 숫자 하나를 찍습니다. 손에서 그 숫자를 내면 3G! 기다리면 내 기본 턴 시작마다 2G씩 쌓여 최대 9G입니다. (판 1회)","manual","숫자 지정","A154","round",1,"self","manual_single"),
	def("A155",155,2,"economy","금고지기","판 종료 시 기본 정산 전에 5G 이상 갖고 있다면 이자 2G를 추가로 받습니다.","midnight","정산 전","A155","round",1,"self","passive"),
	def("A156",156,2,"economy","빈털터리 마술사","상점에서 증강이나 팩에 잔액을 딱 맞춰 쓰면 3G를 돌려받습니다. (상점 1회)","shop","잔액 결제","A156","shop",1,"self","passive"),
	def("A157",157,3,"attack","통행료 징수원","상대가 내가 깔아 둔 패와 손패를 섞어 일반 조합을 만들면 은행에서 2G를 받고 그 상대를 1장 공격합니다. (판 2회)","midnight","내 타일에 상대가 연결","A157","round",2,"target","passive"),
	def("A158",158,2,"attack","꼬마들의 반란","손에서 2장 이상 내고 낸 패가 전부 1~5라면 표적에게 2장 공격하고 선택 반납권 1장을 받습니다. 조커 제외. (판 1회)","midnight","낮은 패만 제출","A158","round",1,"target","passive"),
	-- Awakened collection: original takes on familiar anime power fantasies
	def("A159",159,4,"attack","나 혼자만 레벨업","첫 선택 전용 · 누적 6장 자유 변환, 12장 이그리트, 18장 아이언, 24장과 다섯 번째 상점에 베르 해금.","awakened","패 제출 · 매치 성장","A159","none",nil,"target","passive"),
	def("A160",160,3,"attack","그림자 추출","내 공격이 먹인 타일 4장마다 그림자 병사 1명이 합류합니다. (최대 3명, 매치 내내 유지) 판의 첫 기본 턴 제출 때 전원에게 병사 수만큼 공격합니다.","awakened","공격 성공 · 매치 성장","A160","round",1,"all_opponents","passive"),
	def("A161",161,3,"trick","반전 술식","표적의 일반 패 최대 4장을 14에서 뺀 숫자로 뒤집고, 나는 선택 반납권 2장으로 회복합니다. 7은 뒤집히지 않습니다. (예: 1↔13, 5↔9 · 판 1회)","manual","수동 버튼","A161","round",1,"target","manual_target"),
	def("A162",162,3,"defense","무하한 주술","나에게 오는 타일 공격이 느려져 절반(내림)만 들어옵니다. 1장 공격은 아예 닿지 않습니다. (판 3회)","awakened","타일 공격 피격 시","A162","round",3,"self","passive"),
	def("A163",163,4,"attack","허식 무라사키","기본 턴에 손에서 빨강과 파랑을 각각 2장 이상 함께 내면 두 힘이 합쳐져 표적에게 6장 공격! 방패와 반사를 뚫습니다. 조커 제외. (판 1회)","awakened","빨강 2장+ 파랑 2장+","A163","round",1,"target","passive"),
	def("A164",164,3,"attack","영역 전개","영역을 펼치면 다음 기본 턴 제출이 끝날 때까지 내 직접 공격이 1장씩 늘고 방패와 반사를 무시합니다. (판 1회)","manual","수동 버튼","A164","round",1,"self","manual_instant"),
	def("A165",165,4,"trick","술식 해체","표적 손에서 같은 색으로 이어진 두 숫자를 찾아 한쪽의 색을 바꿔 끊습니다. 최대 2번 베고, 벨 곳이 없으면 2장 공격합니다. (판 1회)","manual","수동 버튼","A165","round",1,"target","manual_target"),
	def("A166",166,4,"attack","데스노트","내 일반 패를 골라 그 숫자를 몰래 적습니다. 이번 판에 표적이 그 숫자를 손에서 내면 4장 공격합니다. 고른 패는 그대로 남습니다. (판 1회)","manual","숫자와 표적 선택","A166","round",1,"target","manual_trade"),
	def("A167",167,4,"attack","팔문둔갑","첫 선택 전용 · 1~8을 제출하고 다섯 번째 상점 도달 시 밤가이로 최대 8장 소각.","awakened","수련","A167","none",nil,"target","passive"),
	def("A168",168,4,"attack","히노카미 카구라","기본 턴에 연속으로 패를 낼 때마다 표적을 1장, 2장, 3장으로 점점 세게 공격합니다. 못 내고 넘기면 1장부터 다시 시작합니다. (판 3회)","awakened","기본 턴 연속 제출","A168","round",3,"target","passive"),
	def("A169",169,4,"attack","고무고무 총","기본 턴에 손에서 조커 없이 같은 색 3연속 이상을 내면 표적에게 길이에서 2를 뺀 만큼 공격합니다. 최대 5장. (판 2회)","awakened","순수 3연속 이상","A169","round",2,"target","passive"),
	def("A170",170,4,"attack","진심 펀치","기본 턴에 손에서 딱 1장만 내면 25% 확률로 표적에게 6장 공격! 빗나갈 때마다 확률이 25%씩 오릅니다. (판 1회 적중)","awakened","정확히 1장 제출","A170","round",1,"target","passive"),
	def("A171",171,3,"comeback","분노의 각성","이번 판에 공격으로 받은 타일이 누적 5장이 되면 분노가 폭발해 일반 패 2장이 조커로 변합니다. (판 1회)","awakened","누적 5장 피격","A171","round",1,"self","passive"),
	def("A172",172,4,"alchemy","그림자 분신술","일반 패 두 장을 차례로 고릅니다. 두 번째 패가 첫 패와 같은 숫자, 아직 내 손에 없는 색의 분신으로 변합니다. 첫 성공 시 반자유 변환권 1장. (판 2회)","manual","원본과 변할 패 선택","A172","round",2,"self","manual_exchange"),
	def("A173",173,2,"alchemy","삼색 렌즈","한 번에 일반 패를 세 가지 색 이상 내면 반자유 변환권 1장을 받습니다. (판 1회)","awakened","일반 패 3색 이상","A173","round",1,"self","passive"),
	def("A174",174,3,"combo","쌍날 갈기","한 번에 같은 숫자의 일반 패를 두 장 이상 내면 선택 반납권 1장을 받습니다. (판 1회)","awakened","같은 숫자 2장 이상","A174","round",1,"self","passive"),
	def("A175",175,2,"alchemy","붉은 책갈피","일반 패 7을 내면 원하는 색과 숫자로 바꿀 수 있는 자유 변환권 1장을 받습니다. (판 1회)","awakened","일반 패 7 제출","A175","round",1,"self","passive"),
	def("A176",176,2,"combo","심호흡","이번 판에 패를 두 번 제출하면 선택 반납권 1장을 받습니다. 중간에 패를 뽑아도 됩니다. (판 1회)","awakened","두 번째 제출","A176","round",1,"self","passive"),
	def("A177",177,4,"alchemy","탄성 발판","손에서 조커 없이 같은 색 3연속 이상을 내면 반자유 변환권 1장을 받습니다. (판 1회)","awakened","순수 3연속 이상","A177","round",1,"self","passive"),
	def("A178",178,4,"alchemy","빈틈 포착","손에서 정확히 한 장만 내면 반자유 변환권 1장을 받습니다. (판 1회)","awakened","정확히 1장 제출","A178","round",1,"self","passive"),
	def("A179",179,3,"combo","삼색 인장","손에서 조커 없이 같은 숫자 세 가지 색 이상을 한 묶음으로 내면 선택 반납권 1장을 받습니다. (판 1회)","awakened","순수 세트 3색 이상","A179","round",1,"self","passive"),
}

local byId = {}
local byTier = { {}, {}, {}, {} }
local starterSet = {}
for _, id in ipairs(AugmentRegistry.starterPool) do
	starterSet[id] = true
end
local starterByTier = { {}, {}, {}, {} }

local goldSet = {}
for _, id in ipairs(AugmentRegistry.goldPool) do
	goldSet[id] = true
end
AugmentRegistry.synergyNames = {"폭격","광대","황금","수호","시간","도박","연금술","규칙"}
AugmentRegistry.synergyEffects = {{false,"판당 첫 비복제 직접 일반 공격의 공격량 +1장","판당 처음 2회 비복제 직접 일반 공격 각각 +1장","판당 처음 2회 비복제 직접 일반 공격 각각 +2장","4단계 효과 + 핵전쟁: 기본 턴에 손에서 처음 4장 이상 확정 제출 시 모든 상대 8장씩 관통 공격, 상대 궁극기 1턴 봉인, 공격 후 내 남은 손패 절반(내림) 선택반납. 판당 1회"},{false,"판 첫 일반 조커 포함 유효 제출 시 반자유변환권 1장","2단계 + 판 시작 조커가 최소 1장 있도록 일반 패 변환","2단계 + 판 시작 조커 최소 2장 + 두 번째 이후 기본 턴 시작 조커가 없으면 일반 패 1장 조커화","2단계 + 판 시작 조커 최소 3장 + 두 번째 이후 기본 턴 시작 조커 2장 미만이면 일반 패 1장 조커화 + 매 기본 턴 자유변환권 1장 + 판 첫 일반 조커 포함 유효 제출 후 추가 턴 1회"},{false,"매 상점 첫 유료 증강 구매 1G 할인","매 상점 첫 유료 증강 구매 2G 할인 + 매 판 시작 1G","매 상점 첫 유료 증강 구매 3G 할인 + 매 판 시작 2G","매 상점 첫 유료 증강 구매 5G 할인 + 매 판 시작 2G + 매치 최초 5단계 달성 시 3G + 상점마다 무료 리롤 1회 추가"},{false,"판당 첫 비관통 직접 피해량 1장 감소(완전 방어/반사에 성공한 공격에서는 소비하지 않음)","판당 완전 방어 최소 1회","판당 완전 방어 최소 2회 + 판 시작 선택반납권 1장","판당 완전 방어 최소 4회 + 판 시작 선택반납권 2장 + 직접 공격 방어 성공 시 자유변환권 1장, 판당 최대 2장"},{false,"판 첫 손패 3장 이상 유효 제출 시 지정 상대 다음 기본 턴 최대 5초","판 첫 손패 3장 이상 유효 제출 시 지정 상대 다음 기본 턴 최대 3초","판 첫 손패 3장 이상 유효 제출 시 모든 상대 다음 기본 턴 최대 3초","4단계의 시간 압박 1회 유지 + 내 세 번째 기본 턴부터 처음 손패 4장 이상 유효 제출 시 별도 특이점 시도 1회: 모든 상대 다음 기본 턴 최대 3초. 모든 상대가 그 턴에 정상 제출에 실패하면 특수 판승"},{false,"판 첫 적격 확률 실패 시 1G","2단계 + 판 첫 적격 확률/주사위 발동에서 독립 결과 2개 중 1개 선택","3단계 + 판 첫 적격 확률 성공 시 3G","판 첫 적격 확률 실패 1G + 판 처음 2회의 적격 확률/주사위 발동에서 각각 독립 결과 2개 중 1개 선택 + 판 첫 적격 확률 성공 시 5G 및 자유변환권 2장"},{false,"판 시작 반자유변환권 1장","판 시작 자유변환권 1장(2단계 보상 대체)","판 시작 자유변환권 1장 + 두 번째 이후 기본 턴마다 자유변환권 1장","판 시작 자유변환권 2장 + 두 번째 이후 기본 턴마다 자유변환권 1장 + 손에서 일반 네 색을 동시에 유효 제출할 때 판 첫 1회 선택반납권 2장"},{false,"색이 다른 연속 숫자 3장 특수 조합 허용, 판 1회","2단계 + 같은 색 13→1의 순환 3장 연속 특수 조합 허용, 상시","3단계 + 같은 색 숫자 간격 2인 3장 이상 특수 조합 허용, 상시 + 판 시작 반자유변환권 1장","색 무시·간격 2·13→1 순환을 각각 및 결합하여 사용 가능, 매 기본 턴 자유변환권 3장, 궁극기 봉인 면역. 내 두 번째 기본 턴부터 한 번의 제출에서 새로운 특수 조합 3개를 만들면 특수 판승"}}
local tags = {A001=1,A002=1,A011=2,A012=2,A021=3,A022=3,A031=3,A032=2,A041=4,A042=4,A051=7,A052=5,A061=6,A062=6,A071=7,A072=7,A081=8,A082=8,A091=3,A092=3,A105=3,A117=4,A120=6,A124=7,A128=7,A130=3,A134=4,A003=1,A004=1,A005=1,A006=1,A013=2,A014=2,A015=2,A016=2,A023=3,A024=3,A025=3,A026=3,A033=3,A034=2,A036=3,A043=4,A044=4,A045=4,A046=4,A053=5,A054=5,A056=5,A063=6,A064=6,A065=6,A066=6,A073=7,A074=7,A075=7,A076=7,A096=1,A101=6,A102=7,A106=3,A110=4,A119=6,A122=6,A125=7,A126=7,A129=5,A132=3,A133=4,A135=4,A138=5,A140=6,A141=8,A145=1,A146=7,A148=2,A149=8,A150=1,A153=8,A154=3,A155=3,A156=3,A158=1,A173=7,A176=5,A007=1,A008=1,A009=1,A017=2,A019=7,A027=3,A028=3,A029=3,A037=3,A039=5,A047=4,A048=4,A049=4,A057=5,A058=2,A059=5,A067=6,A069=6,A077=7,A078=7,A079=7,A085=8,A086=8,A087=8,A093=1,A094=1,A097=7,A098=8,A099=1,A103=7,A104=2,A109=7,A121=5,A127=2,A131=3,A136=5,A137=1,A139=1,A151=6,A160=1,A162=4,A164=1,A171=2,A179=8,A010=1,A018=2,A020=2,A030=3,A050=4,A060=5,A070=6,A080=7,A083=8,A084=8,A088=8,A089=8,A090=8,A100=1,A111=8,A112=7,A123=6,A169=1,A177=7}
for _, item in ipairs(items) do
	item.synergy = tags[item.id]
	if item.synergy then item.desc="["..AugmentRegistry.synergyNames[item.synergy].."] "..item.desc
	elseif item.id~="A159" and item.id~="A167" then item.desc="[독립] "..item.desc end
	item.gold = goldSet[item.id] == true
	byId[item.id] = item
	if item.id ~= "A159" and item.id ~= "A167" then table.insert(byTier[item.tier], item.id) end
	if starterSet[item.id] then
		table.insert(starterByTier[item.tier], item.id)
	end
end

AugmentRegistry.items = items
AugmentRegistry.byId = byId
AugmentRegistry.byTier = byTier
AugmentRegistry.starterSet = starterSet
AugmentRegistry.starterByTier = starterByTier

return AugmentRegistry
