-- Cosmetics never enter the match RNG, inventories, prices, or victory calculation.
local Wardrobe = {}
Wardrobe.slots = { "tile", "felt", "aura" }
Wardrobe.labels = { tile = "타일", felt = "테이블", aura = "프로필", emote = "이모티콘" }
Wardrobe.packs = {
	{ key = "house", name = "라운지 기본" },
	{ key = "harbor", name = "항구의 불꽃" },
	{ key = "bloom", name = "꽃비 아래" },
	{ key = "space", name = "성운 관측소" },
	{ key = "court", name = "왕실의 초대" },
	{ key = "candy", name = "솜사탕 클럽" },
	{ key = "dawn", name = "새벽의 도둑" },
}
-- id, collection, localized name, face, rim, felt, felt shadow, foil, insignia, motif
local rows = {
	{ "ivory", "house", "상아와 황동", "FFF5DF", "C99E5F", "10554F", "082F33", "FFD287", 15, "diamond" },
	{ "porcelain", "house", "청화백자", "F3F9FF", "519BCB", "244E76", "102840", "A0DCFF", 5, "wave" },
	{ "sage", "house", "옥빛 비취", "DBFFEE", "189982", "195946", "0B2A2B", "76FFCB", 24, "leaf" },
	{ "paper", "house", "수묵", "FFFDF4", "69697A", "353744", "151A25", "DFE7FB", 11, "seal" },
	{ "ember", "harbor", "적동 불꽃", "FFF0DE", "FF623C", "742E2B", "291419", "FF9970", 19, "sun" },
	{ "navy", "harbor", "심해 탐사", "D7F3FF", "3F91DB", "103A60", "07152B", "4EE8FF", 21, "wave" },
	{ "brass", "harbor", "조선소 황동", "FFEECD", "BE7837", "654227", "241B1D", "FFCB68", 29, "bolt" },
	{ "peach", "bloom", "살구꽃", "FFF1E9", "F47983", "743855", "34162B", "FF9FB1", 36, "leaf" },
	{ "moss", "bloom", "비 오는 정원", "F0FFE4", "68A73C", "355437", "14271F", "CAFF79", 38, "leaf" },
	{ "lilac", "bloom", "등꽃 골목", "F9F0FF", "B080E5", "563D72", "241631", "E4BAFF", 47, "diamond" },
	{ "orion", "space", "오리온", "E9EEFF", "7384FF", "25307B", "100E34", "9FB4FF", 40, "star" },
	{ "quasar", "space", "퀘이사", "F2E4FF", "D863FF", "5C227B", "1C082F", "FC90EC", 37, "star" },
	{ "aurora", "space", "오로라", "DEFFFF", "24B3BF", "144C65", "170D3B", "6EFDDD", 16, "wave" },
	{ "royal", "court", "왕의 인장", "FFEAC4", "E49424", "543277", "201536", "FFD05A", 13, "seal" },
	{ "ruby", "court", "루비 홀", "FFE7E7", "BA1645", "611333", "290F23", "FF789D", 14, "diamond" },
	{ "sapphire", "court", "황실 사파이어", "EEF4FF", "B08C43", "172C61", "08142B", "EAD797", 23, "seal" },
	{ "soda", "candy", "소다 플로트", "DDF9FF", "79BCEC", "196B80", "183754", "8CDFFF", 7, "wave" },
	{ "berry", "candy", "딸기 크림", "FFF3FA", "ED7ABA", "854577", "382440", "FFBFE2", 33, "star" },
	{ "honey", "candy", "허니 버터", "FFF1CE", "DE8E34", "885630", "38221F", "FFE193", 35, "sun" },
	{ "eclipse", "dawn", "일식", "ECE8DF", "262636", "353442", "0D0C12", "FFAC4E", 15, "sun" },
	{ "neon", "dawn", "네온 추격전", "E8FFF9", "00AD9B", "15414E", "120D2D", "29FFD9", 42, "bolt" },
	{ "thief", "dawn", "검은 가면", "F8F0DD", "9B4242", "432C3C", "0D1423", "FF836F", 11, "seal" },
}
Wardrobe.styles, Wardrobe.byId = {}, {}
for index, r in ipairs(rows) do
	local style = {
		id = r[1],
		pack = r[2],
		name = r[3],
		face = r[4],
		rim = r[5],
		felt = r[6],
		shadow = r[7],
		foil = r[8],
		icon = r[9],
		motif = r[10],
		frame = if index > 4 then index - 4 else nil,
	}
	table.insert(Wardrobe.styles, style)
	Wardrobe.byId[r[1]] = style
end
Wardrobe.emotes = {}
for i, name in ipairs({
	"안녕!",
	"빵 터짐",
	"헉!",
	"감사해요",
	"찡긋",
	"폭풍 눈물",
	"부글부글",
	"여유 만만",
	"하트 뿅",
	"졸려요",
	"진땀",
	"쉿!",
	"왕관",
	"내 소중한 패",
	"대박!",
	"짝짝짝",
}) do
	local pack = if i <= 4 then "house" else Wardrobe.packs[2 + math.floor((i - 5) / 2)].key
	Wardrobe.emotes[i] = { name = name, pack = pack }
end
function Wardrobe.style(id)
	return Wardrobe.byId[id] or Wardrobe.styles[1]
end
function Wardrobe.canWear(owned, slot, id)
	if slot == "emote" then
		local item = Wardrobe.emotes[id]
		return type(id) == "number" and item ~= nil and owned[item.pack] == true
	end
	local item = Wardrobe.byId[id]
	return table.find(Wardrobe.slots, slot) ~= nil and item ~= nil and owned[item.pack] == true
end
function Wardrobe.clean(owned, input)
	local result = {}
	for _, slot in ipairs(Wardrobe.slots) do
		result[slot] = if type(input) == "table" and Wardrobe.canWear(owned, slot, input[slot])
			then input[slot]
			else "ivory"
	end
	return result
end
return Wardrobe
