-- A card belongs to a performer only by stable ID. Supporting ingredients,
-- display strings and two-piece bonuses are deliberately not cast triggers.
local Profiles = { order = {}, groups = {}, byId = {}, duration = 1.55, impact = 0.87 }

local function add(key, name, effect, ink, main, light, sound, ids)
	local profile = {
		key = key,
		name = name,
		effect = effect,
		ink = ink,
		main = main,
		light = light,
		sound = sound,
		ids = ids,
		recipe = ids[1],
	}
	assert(not Profiles.groups[key], key)
	Profiles.groups[key] = profile
	table.insert(Profiles.order, profile)
	for _, id in ipairs(ids) do
		assert(not Profiles.byId[id], id)
		Profiles.byId[id] = profile
	end
end

add("jinwoo", "성진우", "ShadowRise", "0C0B27", "7472FF", "86E7FF", "arise", { "C052", "A159", "A160" })
add("gojo", "고죠 사토루", "SpaceDistortion", "0C1033", "9274FF", "68EDFF", "void", { "C051", "A161", "A162", "A163", "A164" })
add("goku", "손오공", "SolarSurge", "2A0D0A", "FF8C25", "FFED8A", "instinct", { "C053", "A167", "A171" })
add("light", "야가미 라이토", "LastStroke", "14060F", "E8244C", "FFB998", "page", { "C056", "A166" })
add("saitama", "사이타마", "Pressure", "151519", "F2343E", "FFF9ED", "strike", { "C059", "A170" })
add("naruto", "우즈마키 나루토", "Spiral", "361509", "FF8322", "FFF4AD", "clones", { "C060", "A172" })
add("tanjiro", "카마도 탄지로", "FireCircle", "290912", "FF3F1F", "FFD975", "blaze", { "C057", "A168" })
add("zilean", "질리언", "Rewind", "03242B", "22D7DD", "FFDD8C", "chronos", { "C038", "A053", "A054", "A060" })
add("luffy", "몽키 D. 루피", "Rubber", "21123B", "B886FF", "FFF6E6", "rebound", { "C058", "A169" })
add("aizen", "아이젠 소스케", "Mirror", "180F36", "AD82FF", "F6EFFF", "mirrorCut", {})
add("dio", "디오", "Halt", "1E230F", "9FDE42", "FFDC59", "halt", {})
add("law", "트라팔가 로", "Room", "021A36", "2F97FF", "C4FAFF", "room", {})
add("sukuna", "료멘 스쿠나", "Carve", "210510", "EF163B", "FF8C69", "cleave", { "C055", "A165" })
add("twisted_fate", "트위스티드 페이트", "Cards", "131127", "6D97FF", "FFD364", "cards", {})
add("ekko", "에코", "Afterimage", "021F25", "13DDC6", "D3FFEF", "echoTime", {})

function Profiles.title(catalog, id)
	local def = catalog.byId[id] or catalog.comboById[id]
	return def and def.name
end

return Profiles
