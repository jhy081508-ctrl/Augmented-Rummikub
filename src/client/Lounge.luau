-- The boutique, reactions and practice room share the real in-game widgets.
local K = require(script.Parent:WaitForChild("Kit"))
local Art = require(script.Parent:WaitForChild("Art"))
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Chaos")
local C = require(shared:WaitForChild("Catalog"))
local W = require(shared:WaitForChild("Wardrobe"))
local Marketplace = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local c = K.c
local box, text, btn = K.box, K.text, K.button
local hex = Color3.fromHex
local Lounge = {}
-- Keep legacy names searchable without changing saved IDs or network requests.
local labAliases = {
	A159 = "밤의 각성자 성진우",
	A160 = "그림자 징집 성진우 일어나라",
	A161 = "뒤집힌 술식 고죠 사토루 고조 사토루",
	A162 = "닿지 않는 거리 고죠 사토루 고조 사토루 무한",
	A163 = "적청 융합포 고죠 사토루 고조 사토루 허식 자",
	A164 = "결계 전개 고죠 사토루 고조 사토루 무량공처",
	A165 = "끊어 베기 스쿠나",
	A166 = "사신의 메모장 야가미 라이토",
	A167 = "기 모아 한 방 마이트 가이 밤가이",
	A168 = "이어지는 검무 탄지로",
	A169 = "쭉 늘어나는 주먹 루피",
	A170 = "심심풀이 한 방 사이타마",
	A171 = "분노 각성 마이트 가이",
	A172 = "분신 소동 나루토",
	C051 = "하늘 아래 최강 고조 사토루 무량공처 무한 회랑 영역 전개",
	C052 = "그림자 군단장",
	C053 = "한계 돌파 사문 마이트 가이 무의식의 극치 극의",
	C038 = "시간 역행 시계 질리언",
	C055 = "술식 해체 스쿠나 마다마다",
	C056 = "데스노트 계획대로야 라이토",
	C057 = "검무 히노카미 카구라 탄지로",
	C058 = "고무고무 총 루피",
	C059 = "진심 펀치 사이타마",
	C060 = "그림자 분신술 나루토 다중그림자분신술",
}

local function matchesLab(item, query)
	if query == "" or item.id:find(query, 1, true) then return true end
	local labels = item.name .. " " .. (labAliases[item.id] or "")
	return labels:gsub("%s+", ""):find(query, 1, true) ~= nil
end

local prices = {}
local function price(pass, button, label)
	if not pass then
		return
	end
	local info = prices[pass]
	if not info then
		local ok, value = pcall(Marketplace.GetProductInfoAsync, Marketplace, pass, Enum.InfoType.GamePass)
		if not (ok and value.IsForSale and type(value.PriceInRobux) == "number") then
			if label.Parent then
				label.Text = "판매 정보 없음"
			end
			return
		end
		info = value
		prices[pass] = value
	end
	if not label.Parent then
		return
	end
	label.Text = "패스 구매  ·  " .. info.PriceInRobux .. " Robux"
	button.Active = true
	button.Selectable = true
	button.Activated:Connect(function()
		if not button.Active then
			return
		end
		button.Active = false
		local ok = pcall(Marketplace.PromptGamePassPurchase, Marketplace, Players.LocalPlayer, pass)
		if not ok then
			label.Text = "구매창을 열 수 없어요"
		end
		task.delay(3, function()
			if button.Parent then
				button.Active = true
			end
		end)
	end)
end

local function packItems(pack)
	local labels = {}
	for i, emote in ipairs(W.emotes) do
		if emote.pack == pack then
			table.insert(labels, emote.name)
		end
	end
	return table.concat(labels, " · ")
end

function Lounge.new(send, show, preview)
	local api = {}
	local slot = "tile"
	local chosen = 1
	local styleIndex = 1
	local labIds = {}
	local tab, page = 0, 1
	local query = ""
	local scroll = {}
	local muted = false

	function api.open(s)
		if s.profile and s.profile.wear then
			for i, style in ipairs(W.styles) do
				if style.id == s.profile.wear[slot] then
					styleIndex = i
				end
			end
		end
		show("closet")
	end

	function api.closet(v, w, h, s)
		local profile = s.profile
		if not profile then
			return
		end
		local gap = 7
		local bw = (w - 44 - gap * 3) / 4
		for i, key in ipairs({ "tile", "felt", "aura", "emote" }) do
			btn(
				v,
				22 + (i - 1) * (bw + gap),
				76,
				bw,
				42,
				W.labels[key],
				if key == slot then "primary" else "secondary",
				function()
					slot = key
					api.open(s)
				end,
				16
			)
		end
		local stickers = slot == "emote"
		local style = W.styles[styleIndex]
		local emote = W.emotes[chosen]
		local pack = if stickers then emote.pack else style.pack
		local available = profile.owned[pack]
		local selected = not stickers and profile.wear[slot] == style.id
		local name = if stickers then emote.name else style.name
		local packName = ""
		for _, set in ipairs(W.packs) do
			if set.key == pack then
				packName = set.name
			end
		end
		local wide = w > 760
		-- Phones in portrait stack the big preview above the shelf.
		local tall = w < 640 and h > w
		local lw = if tall then w - 44 elseif wide then 370 else 270
		local x = if tall then 22 else lw + 34
		local rw = w - x - 22
		local top = 132
		local height = if tall then 264 else h - top - 92
		local shelfY = if tall then top + height + 12 else top
		local shelfH = if tall then h - shelfY - 92 else height
		local display = box(v, 22, top, lw, height, hex(style.shadow), 8)
		display.ClipsDescendants = true
		local tint = hex(style.foil)
		K.grad(display, hex(style.felt), hex(style.shadow), 60)
		K.rim(box(v, 22, top, lw, height, nil), lw, height, tint)
		local band = if tall then 136 else math.min(height * 0.56, 240)
		if slot == "felt" then
			Art.corners(display, style, lw, height)
		end
		local d = math.min(band * 0.76, lw * 0.59)
		local center = band / 2 + 10
		K.sigil(display, lw / 2, center, d * 1.36, tint, 0.70, true)
		if stickers then
			local sticker = K.sticker(display, chosen, (lw - d) / 2, center - d / 2, d)
			if not K.reduced then
				K.arrive(sticker, 12)
			end
		elseif slot == "aura" then
			K.badge(display, (lw - d * 0.76) / 2, center - d * 0.38, d * 0.76, style)
		else
			local tw = math.min(lw * 0.235, d * 0.54)
			local th = tw * 1.31
			for i = 1, 3 do
				local tile = K.tile(
					display,
					lw / 2 + (i - 2) * tw * 0.86 - tw / 2,
					center - th / 2 + math.abs(i - 2) * 9,
					tw,
					th,
					{ n = 5 + i, c = i, skin = if slot == "tile" then style.id else profile.wear.tile }
				)
				tile.Rotation = (i - 2) * 10
			end
		end
		text(display, 8, band + 6, lw - 16, 32, name, 23, c.white, "center", "display")
		text(display, 6, band + 38, lw - 12, 24, packName .. "  /  " .. W.labels[slot], 14, tint, "center")
		local description = if pack == "house"
			then "모두에게 열려 있는 기본 컬렉션"
			else "타일 · 테이블 · 프로필 각 3종\n이모티콘 2종  " .. packItems(pack)
		text(display, 8, band + 66, lw - 16, 50, description, 14, c.sub, "center", "regular", true)
		local entries = if stickers then W.emotes else W.styles
		local cols = if wide or tall then 4 else 3
		local step = math.floor((rw - 9) / cols)
		local rowH = math.min(129, step + 10)
		local area = K.scroll(v, x, shelfY, rw, shelfH, math.ceil(#entries / cols) * rowH + 10, scroll, "boutique" .. slot)
		for i, item in ipairs(entries) do
			local focus = if stickers then chosen == i else styleIndex == i
			local isOwned = profile.owned[item.pack]
			local equipped = not stickers and item.id == profile.wear[slot]
			local card = K.hit(
				area,
				4 + ((i - 1) % cols) * step,
				4 + math.floor((i - 1) / cols) * rowH,
				step - 8,
				rowH - 9,
				function()
					if stickers then
						chosen = i
					else
						styleIndex = i
					end
					show("closet")
				end,
				7
			)
			card.Name = "Preview " .. (if stickers then tostring(i) else item.id)
			card.BackgroundColor3 = if stickers then c.tile else hex(item.shadow)
			card.BackgroundTransparency = 0
			if not stickers then
				K.grad(card, hex(item.felt), hex(item.shadow), 75)
			end
			K.rim(card, step - 8, rowH - 9, if focus then c.accent else hex(item.foil or "B7A98A"):Lerp(c.edge, 0.4), if focus then 0 else 0.15)
			if focus then K.halo(card, step - 8, rowH - 9, c.accent) end
			local size = math.min(step - 42, rowH - 49)
			local cx = (step - 8) / 2
			if stickers then
				K.sticker(card, i, cx - size / 2, 7, size)
			elseif slot == "tile" then
				local tile = K.tile(card, cx - size * 0.36, 7, size * 0.72, size, { n = 7, c = 1, skin = item.id })
				tile.Interactable = false
			elseif slot == "aura" then
				K.badge(card, cx - size / 2, 7, size, item)
			else
				Art.inlay(card, item, 0, 0, step - 8, rowH - 9, 0.60)
				K.motif(card, item, cx, 7 + size / 2, size * 0.7, hex(item.foil), 0.12)
			end
			K.fit(text(card, 3, rowH - 36, step - 14, 25, item.name, 15, if focus then c.accent else c.white, "center"), 9)
			if equipped or not isOwned then
				K.pill(
					card,
					step - 45,
					5,
					32,
					17,
					if equipped then "착용" else "패스",
					if equipped then c.emerald else c.accent,
					10
				)
			end
		end

		local message = if profile.admin
			then "관리자 체험 · 모든 외형 자유 사용"
			elseif available then (if profile.sessionOnly
				then "현재 서버에서 사용"
				else "보유 중 · 외형만 변경")
			else "패스 사전 체험 · 게임 능력 변화 없음"
		if tall then
			-- The status sits beside the action, not across the full width.
			x, rw, lw = 190, w - 212, 154
		end
		text(v, 22, h - 79, lw + 6, 60, message, 14, c.sub, "left", "regular", true)
		local pass = profile.passes[pack]
		if profile.busy then
			btn(v, x, h - 74, rw, 52, "보유 목록 확인 중", "quiet", nil, 16)
		elseif available then
			if stickers then
				btn(
					v,
					x,
					h - 74,
					rw,
					52,
					"감정 표현 보내기",
					"primary",
					if s.seat > 0
						then function()
							show(nil)
							send("emote", { id = chosen })
						end
						else nil,
					16
				)
			else
				btn(
					v,
					x,
					h - 74,
					rw,
					52,
					if selected then "착용 중" else name .. " 착용",
					"primary",
					if not selected
						then function()
							send("equip", { slot = slot, id = style.id })
						end
						else nil,
					16
				)
			end
		elseif pass and s.phase == "lobby" then
			local action = K.hit(v, x, h - 74, rw, 52, nil, 10)
			action.BackgroundColor3 = c.gold
			action.BackgroundTransparency = 0
			local label = text(action, 6, 0, rw - 12, 52, "가격 확인 중", 16, c.deep, "center")
			task.spawn(price, pass, action, label)
		else
			btn(
				v,
				x,
				h - 74,
				rw,
				52,
				if pass then "대기실에서 구매 가능" else "미리보기 전용 · 판매 준비 중",
				"quiet",
				nil,
				15
			)
		end
	end

	function api.lab(v, w, h, s)
		if not s.profile or not s.profile.admin then
			return
		end
		-- The query never leaves this client. The server receives validated IDs only.
		local width = math.min(326, w - 405)
		local field = K.make("TextBox", v, w - 216 - width, 15, width - 68, 37, c.deep, 8)
		field.Name = "LabSearch"
		field.PlaceholderText = "이름 또는 번호"
		field.PlaceholderColor3 = c.dim
		field.TextColor3 = c.white
		field.TextSize = 14
		field.Font = Enum.Font.GothamMedium
		field.ClearTextOnFocus = false
		field.Text = query
		K.rim(field, width - 68, 37, c.edge)
		local function search()
			query = string.upper((field.Text:gsub("%s+", "")))
			page = 1
			show("lab")
		end
		field.FocusLost:Connect(function(enter)
			if enter then
				search()
			end
		end)
		btn(v, w - 278, 15, 54, 37, "검색", "secondary", search, 13)
		local tabs = { "전체", "실버", "골드", "프리즘", "초월", "콜라보", "신규" }
		local tw = (w - 40) / #tabs
		for i, name in ipairs(tabs) do
			btn(v, 21 + (i - 1) * tw, 74, tw - 5, 38, name, if tab == i - 1 then "primary" else "secondary", function()
				tab = i - 1
				query = ""
				page = 1
				show("lab")
			end, 14)
		end
		local combos = tab == 5
		local ids = if combos then C.combos else C.items
		local rows = {}
		for _, item in ipairs(ids) do
			local changed = item.priority >= 113
				or item.id == "A045"
				or item.id == "A051"
				or item.id == "A055"
				or item.id == "A056"
				or item.id == "A058"
			local selected = combos or tab == 0 or tab == item.tier or (tab == 6 and changed)
			if selected and matchesLab(item, query) then
				table.insert(rows, item)
			end
		end
		local count = math.max(3, math.floor((h - 310) / 76))
		local pages = math.max(1, math.ceil(#rows / count))
		if #rows == 0 then
			text(
				v,
				22,
				155,
				w - 44,
				80,
				"검색 결과가 없어요. 전체 탭에서 다시 찾아보세요.",
				16,
				c.sub,
				"center"
			)
		end
		page = math.clamp(page, 1, pages)
		local rowH = math.floor((h - 302) / count)
		for i = 1, count do
			local item = rows[(page - 1) * count + i]
			if not item then
				break
			end
			local active = table.find(labIds, item.id)
			local accent = K.grades[item.tier + (if combos then 1 else 0)]
			local row = K.well(v, 20, 122 + (i - 1) * rowH, w - 40, rowH - 6, if active then c.accent else nil)
			local d = math.min(56, rowH - 18)
			K.cardIcon(row, 8, (rowH - d - 6) / 2, d, item, accent)
			text(row, 74, 6, 164, 26, item.name, 16, accent)
			text(
				row,
				74,
				32,
				164,
				24,
				item.id .. "   /   " .. (if combos then C.comboTierNames[item.tier] else C.tiers[item.tier]),
				12,
				c.dim
			)
			local endW = if combos then 158 else 90
			text(
				row,
				233,
				4,
				w - 284 - endW,
				rowH - 14,
				item.desc,
				if w < 700 then 12 else 14,
				c.white,
				"left",
				"regular",
				true
			)
			if combos then
				btn(row, w - 202, rowH / 2 - 21, 70, 38, "연출", "secondary", function()
					preview(item)
				end, 13)
			end
			local enabled = combos or active or #labIds < C.limit
			btn(
				row,
				w - 123,
				rowH / 2 - 21,
				73,
				38,
				if combos then "세트" elseif active then "빼기" else "추가",
				if active then "quiet" else "primary",
				if enabled
					then function()
						if combos then
							labIds = table.clone(item.requiredIds)
						elseif active then
							table.remove(labIds, active)
						else
							table.insert(labIds, item.id)
						end
						show("lab")
					end
					else nil,
				14
			)
		end
		local y = h - 176
		btn(
			v,
			21,
			y,
			74,
			36,
			"이전",
			"quiet",
			if page > 1
				then function()
					page -= 1
					show("lab")
				end
				else nil,
			14
		)
		text(v, 96, y, 94, 36, page .. " / " .. pages, 14, c.sub, "center")
		btn(
			v,
			192,
			y,
			74,
			36,
			"다음",
			"quiet",
			if page < pages
				then function()
					page += 1
					show("lab")
				end
				else nil,
			14
		)
		btn(v, w - 131, y, 110, 36, "선택 초기화", "secondary", function()
			labIds = {}
			show("lab")
		end, 14)
		local names = {}
		for _, id in ipairs(labIds) do
			table.insert(names, C.byId[id].name)
		end
		text(
			v,
			22,
			h - 132,
			w - 44,
			51,
			if #names > 0
				then #names .. "/" .. C.limit .. "   " .. table.concat(names, "  ·  ")
				else "증강을 고르거나 콜라보 탭에서 세트를 선택하세요. 전용 봇과 연습합니다.",
			15,
			c.accent,
			"left",
			"regular",
			true
		)
		local action = if s.lab then "다시 시작" else "봇과 연습 시작"
		local split = math.floor(w * 0.4)
		btn(
			v,
			22,
			h - 73,
			split - 26,
			50,
			if s.lab then "연습 종료" else "꾸미기 열기",
			"secondary",
			function()
				if s.lab then
					send("labExit")
				else
					api.open(s)
				end
			end,
			16
		)
		btn(v, split + 6, h - 73, w - split - 28, 50, action, "primary", function()
			send("labStart", { ids = table.clone(labIds) })
		end, 17)
	end

	local lastSent = -math.huge
	function api.emotes(v, w, h, s)
		local cols = if w > h * 1.3 then 8 else 4
		local step = math.min(math.floor((h - 158) / (16 / cols)), math.floor((w - 40) / cols))
		local ox = (w - step * cols) / 2
		local oy = 80 + math.max(0, h - 158 - step * 16 / cols) / 2
		for i, item in ipairs(W.emotes) do
			local allowed = s.profile.owned[item.pack]
			local card = K.hit(
				v,
				ox + ((i - 1) % cols) * step + 4,
				oy + math.floor((i - 1) / cols) * step,
				step - 8,
				step - 8,
				function()
					if allowed and s.seat > 0 then
						if os.clock() - lastSent < 3 then
							return
						end
						lastSent = os.clock()
						show(nil)
						send("emote", { id = i })
					else
						slot = "emote"
						chosen = i
						show("closet")
					end
				end,
				12
			)
			if not K.dress(card, "chip", step - 8, step - 8, 1, if allowed then hex("B4BAC4") else hex("6C7079")) then
				card.BackgroundTransparency = 0
				card.BackgroundColor3 = if allowed then c.tile else c.deep
			end
			local d = step - 40
			K.sticker(card, i, (step - 8 - d) / 2, 3, d)
			text(
				card,
				1,
				step - 35,
				step - 10,
				24,
				(if allowed then "" else "패스 · ") .. item.name,
				12,
				if allowed then c.white else c.dim,
				"center"
			)
		end
		btn(v, 22, h - 68, 161, 50, if muted then "표현 다시 보기" else "표현 숨기기", "quiet", function()
			muted = not muted
			show("emotes")
		end, 14)
		text(v, 185, h - 65, w - 371, 43, "3초에 한 번", 15, c.sub, "center")
		btn(v, w - 180, h - 68, 158, 50, "꾸미기", "primary", function()
			slot = "emote"
			show("closet")
		end, 15)
	end
	local bubbles = {}
	function api.bubble(layer, rect, seat, id, reduced)
		if muted or not W.emotes[id] or not rect then
			return
		end
		if bubbles[seat] then
			bubbles[seat]:Destroy()
		end
		local d = if reduced then 60 else 88
		local badge = box(layer, rect.x + rect.w - d - 6, rect.y + 15, d, d, c.deep, d / 2)
		if not K.dress(badge, "medal", d, d, 5) then
			badge.BackgroundTransparency = 0.1
			K.stroke(badge, c.accent, 1.5, 0.12)
		end
		K.sticker(badge, id, 1, 1, d - 2)
		bubbles[seat] = badge
		if not reduced then
			badge.Rotation = -14
			K.arrive(badge, 24)
			K.tween(badge, { Rotation = 7 }, 0.27)
		end
		task.delay(2.1, function()
			if bubbles[seat] == badge then
				bubbles[seat] = nil
			end
			badge:Destroy()
		end)
	end
	return api
end
return Lounge
