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
	"술식 해체로 전체 반환 후 즉시 추가 턴",
	"술식 해체 후 세계참과 같은 수 2색 제출 시 판승.")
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
	C051 = "고죠 사토루", C052 = "성진우", C053 = "밤가이",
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
goal("C051","혁과 창을 서로 다른 조합에 제출","혁과 창을 서로 다른 조합에 제출")
byId.C051.desc = "혁과 창을 서로 다른 조합에 제출"
byId.C051.summary = "혁과 창을 서로 다른 조합에 제출"
goal("C052","이그리트 · 아이언 · 베르 소환","이그리트 · 아이언 · 베르 소환")
byId.C052.desc = "이그리트 · 아이언 · 베르 소환"
byId.C052.summary = "이그리트 · 아이언 · 베르 소환"
goal("C053","밤가이로 남은 손패 8장 이하 소각","밤가이로 남은 손패 8장 이하 소각")
byId.C053.desc = "밤가이로 남은 손패 8장 이하 소각"
byId.C053.summary = "밤가이로 남은 손패 8장 이하 소각"

goal("C055","내 패 포함 6장 이상 반환 후 세계참과 같은 수 2색 제출","내 패 포함 6장 이상 반환 후 세계참과 같은 수 2색 제출")
byId.C055.desc = "내 패 포함 6장 이상 반환 후 세계참과 같은 수 2색 제출"
byId.C055.summary = "내 패 포함 6장 이상 반환 후 세계참과 같은 수 2색 제출"
goal("C056","같은 상대의 제출을 두 번 기록","같은 상대의 제출을 두 번 기록")
byId.C056.desc = "같은 상대의 제출을 두 번 기록"
byId.C056.summary = "같은 상대의 제출을 두 번 기록"
goal("C057","같은 연속 조합 3 → 4 → 6장","같은 연속 조합 3 → 4 → 6장")
byId.C057.desc = "같은 연속 조합 3 → 4 → 6장"
byId.C057.summary = "같은 연속 조합 3 → 4 → 6장"
goal("C058","기존 네 조합에 고무화 후 드럼 제출","기존 네 조합에 고무화 후 드럼 제출")
byId.C058.desc = "기존 네 조합에 고무화 후 드럼 제출"
byId.C058.summary = "기존 네 조합에 고무화 후 드럼 제출"
goal("C059","진심 펀치 적중 후 원펀치 제출","진심 펀치 적중 후 원펀치 제출")
byId.C059.desc = "진심 펀치 적중 후 원펀치 제출"
byId.C059.summary = "진심 펀치 적중 후 원펀치 제출"
goal("C060","본체와 두 분신을 서로 다른 세 조합에 제출","본체와 두 분신을 서로 다른 세 조합에 제출")
byId.C060.desc = "본체와 두 분신을 서로 다른 세 조합에 제출"
byId.C060.summary = "본체와 두 분신을 서로 다른 세 조합에 제출"
local A=require("./AugmentRegistry")
CollabRegistry.anime=table.clone(combos)
local tips={
	C051="영역 봉쇄 · 혁은 빨강, 창은 파랑 고정. 각각 숫자 패 2장 이상과 제출하면 4장 공격 / 3장 교란. 둘 다 성공하면 전원 8장 관통.",
	C052="첫 무료 선택 전용 · 6장 자유 변환, 12장 이그리트, 18장 아이언, 24장 + 상점 5회 베르. 병사마다 별도 조합.",
	C053="첫 무료 선택 전용 · 1~8을 직접 제출해 문 개방. 5번째 상점 이후 각성해 밤가이로 최대 8장 소각. 사용 후 8문 닫힘.",
	C055="술식 해체로 보드의 패를 각 제출자에게 돌려주고 즉시 추가 턴을 얻습니다. 내 패 포함 6장 이상이면 세계참을 받습니다.",
	C056="손패의 데스노트로 숫자를 몰래 기록합니다. 표적이 그 숫자를 내면 보드에서 숫자를 공개하고 4장 공격합니다. 첫 적중 후 데스노트가 손패로 돌아오며 같은 표적에 두 번 적중하면 판승합니다.",
	C057="물의 호흡 3연속 → 검무 추가 턴마다 같은 조합에 1장, 2장 추가. 공격 2 → 3 → 5장. 중단 시 종료.",
	C058="기어 5로 기존 조합마다 패 1장 자동 변환. 한 턴에 4곳 확장하면 해방의 드럼 단독 제출.",
	C059="기본 턴에 숫자 패 1장만 제출하면 50%로 8장 공격. 실패 다음은 확정. 3회 안에 실제 피해를 주면 원펀치 해금.",
	C060="내 숫자 패 하나를 본체로 지정. 같은 색과 숫자의 분신 둘을 각각 별도 조합으로 제출.",
}
for _,r in ipairs(combos) do
	r.condition=if #r.requiredIds==1 then "growth" else "recipe"
	r.benefit=tips[r.id]
	r.price=0
	for _,id in ipairs(r.requiredIds) do r.price+=A.prices[A.byId[id].tier] end
	r.pairName,r.pairDesc=r.name,"세 재료를 모두 모으면 활성화"
end
local codes={"C036","C037","C039","C034","C038","C027","C029","C040"}
local titles={"핵전쟁","광대의 신","신들의 경매장","신성한 방벽","시간의 특이점","카지노의 신","창조신","엑조디아"}
for i,id in ipairs(codes) do
	local ids={}
	local d={id=id,name=titles[i],family=A.synergyNames[i],stageIndex=i,condition="count",effects=A.synergyEffects[i],
		tier=3,requiredIds=ids,needs=ids,priority=tonumber(id:sub(2)),overrideIds={},summary=A.synergyEffects[i][5],desc=A.synergyEffects[i][5]}
	for _,item in ipairs(A.items) do
		if item.synergy==i then
			table.insert(ids,item.id)
			byAugment[item.id]=byAugment[item.id] or {}
			table.insert(byAugment[item.id],d)
		end
	end
	byId[id]=d
	table.insert(combos,d)
end
function CollabRegistry.stage(d,owned)
	local n,high=0,false
	for _,id in ipairs(d.requiredIds) do
		if owned[id] then n+=1 high=high or A.byId[id].tier>=3 end
	end
	local level=if n<2 then 0 else math.min(n,high and 5 or 4)
	return level,n,high
end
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
		if item.stageIndex then
			local stage=CollabRegistry.stage(item,owned)
			if stage>=2 then
				table.insert(ids,item.id)
				table.insert(names,item.name)
			end
			continue
		end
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
