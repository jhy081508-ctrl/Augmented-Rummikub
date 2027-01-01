-- Cosmetics never enter the match RNG, inventories, prices, or victory calculation.
local Wardrobe = { Season = require("./Season") }
Wardrobe.slots = { "tile", "felt", "aura" }
Wardrobe.labels = { tile = "타일", felt = "보드", aura = "프로필", emote = "이모티콘" }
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
	{ "ivory", "house", "상아와 황동", "FFF5DF", "C99E5F", "1B5340", "0A2B21", "E9C88A", 15, "diamond" },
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
Wardrobe.styles, Wardrobe.byId, Wardrobe.byPack = {}, {}, {}
for _, pack in ipairs(Wardrobe.packs) do
	Wardrobe.byPack[pack.key] = pack
end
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
	Wardrobe.emotes[i] = { name = name, pack = pack, index = i }
end

-- The same inventory format supports legacy bundles and individually granted items.
Wardrobe.bundlePrice = 1000
Wardrobe.costs = { emote = 200, aura = 200, tile = 300, felt = 400 }
local stages = {
	ink_gojo = { 1, "무한의 밤", "271E50", "0B1028", "CAA9FF" },
	ink_sukuna = { 2, "붉은 달의 결계", "54182A", "1F0914", "FF8B82" },
	ink_jinwoo = { 3, "그림자 성채", "291747", "100F28", "B396FF" },
	ink_guy = { 4, "청춘의 대숲", "154037", "061E1E", "96E6BE" },
	ink_nightguy = { 5, "팔문의 잔화", "581E1A", "210D14", "FF9E77" },
	ink_saitama = { 6, "황혼의 도시", "58391E", "211722", "FFD074" },
	ink_naruto = { 7, "여우불 산맥", "65361B", "271521", "FFC57F" },
	ink_luffy = { 8, "자유의 항로", "164259", "08152F", "9DE4FF" },
	ink_tanjiro = { 9, "물결의 호흡", "11445B", "071E30", "76E1E5" },
}

-- Keep all legacy storybook reaction IDs stable, including 17..32. New
-- entries are appended after that pass, independent of display order.
local classic = table.clone(Wardrobe.styles)
local legacyEmotes = #Wardrobe.emotes
local characters = table.clone(require("./CharacterPacks"))
local function addReaction(pack, emote)
	local item = { pack = pack.key, name = emote.name, art = emote.art, index = #Wardrobe.emotes + 1 }
	table.insert(Wardrobe.emotes, item)
	table.insert(pack.entries, item)
end
local function addStyle(pack, source, slot)
	assert(not Wardrobe.byId[source.id])
	local style = {
		id = source.id, name = source.name, pack = pack.key,
		face = "FFF5DF", rim = pack.rim, foil = pack.foil,
		felt = pack.felt, shadow = pack.shadow, finish = source.finish,
		tileOnly = slot == "tile", profileOnly = slot == "aura",
		portrait = if slot == "tile" then source.art else nil,
		profileArt = if slot == "aura" then source.art else nil,
		jokerArt = source.joker,
	}
	Wardrobe.byId[style.id] = style
	table.insert(Wardrobe.styles, style)
end
for _, pack in ipairs(characters) do
	assert(not Wardrobe.byPack[pack.key] and #pack.tiles > 0 and #pack.reactions > 0)
	pack.illustrated = true
	pack.entries = {}
	Wardrobe.byPack[pack.key] = pack
	table.insert(Wardrobe.packs, pack)
	for _, tile in ipairs(pack.tiles) do addStyle(pack, tile, "tile") end
	for _, profile in ipairs(pack.profiles or {}) do addStyle(pack, profile, "aura") end
	for i = 1, pack.originalReactions or #pack.reactions do addReaction(pack, pack.reactions[i]) end
end
for _, pack in ipairs(characters) do
	for i = (pack.originalReactions or #pack.reactions) + 1, #pack.reactions do
		addReaction(pack, pack.reactions[i])
	end
end
if characters[1] and characters[1].order then
	table.sort(characters, function(a, b) return a.order < b.order end)
end
local shelves = { tile = {}, emote = {}, aura = {}, felt = {} }
Wardrobe.reactionPages = {}
Wardrobe.pageByPack = {}
local function addPage(entries, pack)
	assert(#entries >= 1 and #entries <= 16)
	table.insert(Wardrobe.reactionPages, entries)
	if pack then Wardrobe.pageByPack[pack] = #Wardrobe.reactionPages end
	for _, entry in ipairs(entries) do table.insert(shelves.emote, entry) end
end
-- Main portraits first, then the alternate finishes. A phone can access
-- all the characters without scrolling past every alternate pose.
for _, pack in ipairs(characters) do
	table.insert(shelves.tile, Wardrobe.byId[pack.tiles[1].id])
	if pack.profiles then table.insert(shelves.aura, Wardrobe.byId[pack.profiles[1].id]) end
	local definition = stages[pack.key]
	if definition and pack.order then
		local board = {
			id = "board_" .. pack.key:sub(5), name = definition[2], pack = pack.key,
			stage = definition[1], felt = definition[3], shadow = definition[4],
			foil = definition[5], rim = definition[5], boardOnly = true, finish = "arena",
			art = pack.tiles[1].art, hero = pack.hero,
		}
		pack.board = board
		Wardrobe.byId[board.id] = board
		table.insert(Wardrobe.styles, board)
		table.insert(shelves.felt, board)
	end
	if pack.order then addPage(pack.entries, pack.key) end
end
for _, pack in ipairs(characters) do
	for i = 2, #pack.tiles do table.insert(shelves.tile, Wardrobe.byId[pack.tiles[i].id]) end
	for i = 2, #(pack.profiles or {}) do table.insert(shelves.aura, Wardrobe.byId[pack.profiles[i].id]) end
end
for _, style in ipairs(classic) do
	table.insert(shelves.felt, style)
	table.insert(shelves.tile, style)
	table.insert(shelves.aura, style)
end
if #characters > 0 and not characters[1].order then
	local prints = {}
	for i = legacyEmotes + 1, #Wardrobe.emotes do table.insert(prints, Wardrobe.emotes[i]) end
	addPage(prints)
end
local basic = {}
for i = 1, legacyEmotes do table.insert(basic, Wardrobe.emotes[i]) end
addPage(basic)

function Wardrobe.shelf(slot)
	return shelves[slot]
end
-- Stable order within the original character's own pack, even when the
-- display pages or the network IDs of other families change.
local products, bySlot = {}, {}
for _, family in ipairs(Wardrobe.packs) do
	family.products = {}
	if family.key ~= "house" then
		products[family.key] = { key = family.key, pack = family.key, cost = Wardrobe.bundlePrice, bundle = true }
	end
end
for _, slot in ipairs({ "tile", "felt", "aura", "emote" }) do
	local lookup, ordinal = {}, {}
	bySlot[slot] = lookup
	for _, entry in ipairs(shelves[slot]) do
		local pack, id = entry.pack, entry.id or entry.index
		ordinal[pack] = (ordinal[pack] or 0) + 1
		local handle = if slot == "emote" then pack .. "/" .. ordinal[pack] else id
		local key = "item/" .. slot .. "/" .. handle
		assert(not lookup[id] and not products[key], key)
		lookup[id] = key
		if pack ~= "house" then
			products[key] = { key = key, pack = pack, slot = slot, id = id, cost = Wardrobe.costs[slot] }
			table.insert(Wardrobe.byPack[pack].products, key)
		end
	end
end

function Wardrobe.itemKey(slot, id)
	local lookup = bySlot[slot]
	return lookup and lookup[id]
end

function Wardrobe.product(key)
	if type(key) == "string" and #key <= 80 then return products[key] end
	return nil
end

function Wardrobe.owns(owned, key)
	local product = Wardrobe.product(key)
	return key == "house" or (owned and (owned[key] == true or (product and owned[product.pack] == true))) == true
end

-- Credit all singles from this family. A purchase that reaches the ceiling
-- finishes the set, so a player can never pay more than the bundle price.
function Wardrobe.quote(owned, key)
	local item = Wardrobe.product(key)
	if not item or Wardrobe.owns(owned, key) then return nil end
	local left = Wardrobe.bundlePrice
	for _, other in ipairs(Wardrobe.byPack[item.pack].products) do
		if owned[other] then left -= products[other].cost end
	end
	if item.bundle or item.cost >= left then return math.max(0, left), item.pack end
	return item.cost, key
end

function Wardrobe.coinPrice(key)
	local item = Wardrobe.product(key)
	return if item then item.cost else nil
end

function Wardrobe.hasReactions(owned, page)
	for _, entry in ipairs(page) do
		if Wardrobe.canWear(owned, "emote", entry.index) then return true end
	end
	return false
end

function Wardrobe.firstReactionPage(owned, wear)
	for _, slot in ipairs({ "aura", "tile" }) do
		local style = wear and Wardrobe.byId[wear[slot]]
		local page = style and Wardrobe.pageByPack[style.pack]
		if page and Wardrobe.hasReactions(owned, Wardrobe.reactionPages[page]) then return page end
	end
	for i, page in ipairs(Wardrobe.reactionPages) do
		if Wardrobe.hasReactions(owned, page) then return i end
	end
	return 1
end

function Wardrobe.canSell(key)
	local pack = Wardrobe.byPack[key]
	return pack ~= nil and key ~= "house" and (not pack.illustrated or pack.commercialApproved == true)
end

function Wardrobe.style(id)
	return Wardrobe.byId[id] or Wardrobe.styles[1]
end
function Wardrobe.canWear(owned, slot, id)
	if type(owned) ~= "table" or (if slot == "emote" then type(id) ~= "number" else type(id) ~= "string") then
		return false
	end
	local key = Wardrobe.itemKey(slot, id)
	if not key then return false end
	local item = if slot == "emote" then Wardrobe.emotes[id] else Wardrobe.byId[id]
	return owned[item.pack] == true or owned[key] == true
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
