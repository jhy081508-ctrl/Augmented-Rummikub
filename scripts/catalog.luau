-- Prints CATALOG.md: luau scripts/catalog.luau > CATALOG.md
local C = require("../src/shared/Catalog")

print("# RUMMY CHAOS 증강체와 콜라보\n")
print(
	"`luau scripts/catalog.luau`로 만든 목록입니다. 숫자는 플레이테스트에 따라 조정합니다.\n"
)
print("## 콜라보 " .. #C.combos .. "종\n")
print(
	"첫 선택 전용 성장형 2종, 골드 2개 연계, 프리즘·초월 3개 완성. 초월은 상대 초월의 특수 판승을 판당 1회 저지합니다. 임시·탈취 증강은 제외합니다. 관리자 연습실에서는 이름이나 번호로 찾을 수 있습니다.\n"
)
print("| 번호 | 등급 | 이름 | 필요 증강체 | 2개 연계 | 최종 효과 |\n| --- | --- | --- | --- | --- | --- |")
for tier, tierName in ipairs(C.comboTierNames) do
	for _, combo in ipairs(C.combos) do
		if combo.tier == tier then
			local names = {}
			for _, id in ipairs(combo.requiredIds) do
				table.insert(names, C.byId[id].name .. " (" .. id .. ")")
			end
			print(
				string.format(
					"| %s | %s | %s | %s | %s | %s |",
					combo.id,
					tierName,
					combo.name,
					table.concat(names, " + "),
					combo.pairName .. " · " .. combo.pairDesc,
					combo.desc
				)
			)
		end
	end
end
print("\n## 증강체 " .. #C.items .. "종\n")
print(
	string.format("정규전 상점 기본 수입은 매번 %dG입니다. 수급 증강으로 추가 골드를 모아 상점에서만 씁니다. 초월 증강은 %dG입니다.\n",
		C.shopAllowance, C.prices[4])
)
print("| 번호 | 등급 | 분류 | 이름 | 사용 | 효과 | 골드 |\n| --- | --- | --- | --- | --- | --- | --- |")
for _, item in ipairs(C.items) do
	local gold = if item.gold then "수급" else ""
	print(
		string.format(
			"| %s | %s | %s | %s | %s | %s | %s |",
			item.id,
			C.tiers[item.tier],
			C.categories[item.category],
			item.name,
			if item.kind == "passive" then "자동" else "직접",
			item.desc,
			gold
		)
	)
end
