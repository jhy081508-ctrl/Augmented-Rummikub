-- The boutique, reactions and practice room share the real in-game widgets.
local K = require(script.Parent:WaitForChild("Kit"))
local Art = require(script.Parent:WaitForChild("Art"))
local SeasonView = require(script.Parent:WaitForChild("SeasonView"))
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Chaos")
local C = require(shared:WaitForChild("Catalog"))
local W = require(shared:WaitForChild("Wardrobe"))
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
	local api = { season = SeasonView.new(send, show) }
	local slot = "tile"
	local chosen = W.shelf("emote")[1].index
	local styleId = "ivory"
	local reactionPage
	local labIds = {}
	local tab, page = 0, 1
	local query = ""
	local scroll = {}
	local muted = false

	local trial = false
	local confirming, pending, purchased, activePanel
	local function inventory(profile)
		if trial and profile.admin and profile.trialOwned then
			local owned = table.clone(profile.trialOwned)
			owned.house = true
			return owned
		end
		return profile.owned
	end

	local function selectShelf(profile, key, family)
		confirming, purchased = nil, nil
		slot = key
		if slot == "emote" then
			local first = family and family.entries and family.entries[1]
			if not first and family then
				for _, item in ipairs(W.emotes) do
					if item.pack == family.key then first = item break end
				end
			end
			if first then chosen = first.index end
		else
			local worn = W.style(profile.wear[slot])
			local options = family and (if key == "aura" then family.profiles elseif key == "tile" then family.tiles else nil)
			if key == "felt" and family and family.board then
				styleId = family.board.id
			elseif options and family.key ~= worn.pack then
				styleId = options[1].id
			elseif not family and worn.id == "ivory" and W.shelf(slot)[1].pack ~= "house" then
				styleId = W.shelf(slot)[1].id
			else
				styleId = worn.id
			end
		end
		show("closet")
	end

	function api.open(s, requested)
		if not s.profile then return end
		selectShelf(s.profile, requested or slot)
	end

	-- Keep a purchase pending across lobby refreshes. An old button can't
	-- confirm a different product. The server computes the actual price.
	local function requestBuy(key)
		if pending or confirming ~= key then return end
		local order = { key = key }
		confirming, pending = nil, order
		send("coinBuy", { key = key })
		show("closet")
		task.delay(12, function()
			if pending ~= order then return end
			pending = nil
			-- A dropped response must not leave a disabled button or reopen a
			-- dismissed sheet. Repeating the order remains safe on the server.
			if activePanel and activePanel.Parent then show("closet") end
		end)
	end

	local function coinHeader(v, w, profile, s)
		if s.phase ~= "lobby" then return end
		local width = math.clamp(w * 0.24, 118, 164)
		local left = w - 84 - width
		local function openPass()
			confirming, purchased = nil, nil
			api.season.open(s)
		end
		K.wallet(v, left, 13, width, 39, profile, function() api.season.topUp(s) end)
		local passWidth = math.min(125, w*0.19)
		left -= passWidth + 8
		btn(v, left, 13, passWidth, 41, "패스 · 쿠폰", "split", openPass, 14)
		if profile.admin and profile.trialOwned then
			local size = math.min(117, left - 128)
			btn(v, left - size - 7, 13, size, 41, if trial then "전체 체험" else "코인 체험", "secondary", if not pending then function()
				trial = not trial
				reactionPage = nil
				confirming, purchased = nil, nil
				show("closet")
			end else nil, 14)
		end
	end

	local function flipBook(v, x, y, width, list, index, navigate)
		local page = list[index]
		local group = W.byPack[page[1].pack]
		local name = if not page[1].art then "기본" elseif group.order then group.name else "캐릭터"
		local bw = math.min(52, math.floor(width * 0.24))
		btn(v, x, y, bw, 42, "‹", "secondary", function() navigate((index - 2) % #list + 1) end, 22)
		K.fit(text(v, x + bw, y, width - 2 * bw, 38, name .. "  " .. index .. "/" .. #list, 16, c.white, "center", "bold"), 9)
		btn(v, x + width - bw, y, bw, 42, "›", "secondary", function() navigate(index % #list + 1) end, 22)
	end

	function api.closet(v, w, h, s)
		local profile = s.profile
		if not profile then
			return
		end
		activePanel = v
		local owned = inventory(profile)
		if pending and (W.owns(owned, pending.key) or s.error) then
			purchased = if W.owns(owned, pending.key) then pending.key else nil
			pending = nil
		end
		coinHeader(v, w, profile, s)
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
					local family = if slot == "emote" then W.emotes[chosen].pack else W.style(styleId).pack
					selectShelf(profile, key, W.byPack[family])
				end,
				16
			)
		end
		local stickers = slot == "emote"
		local emote = W.emotes[chosen]
		local style = W.style(if stickers then nil else styleId)
		local pack = if stickers then emote.pack else style.pack
		local set = W.byPack[pack]
		if stickers and set.illustrated then style = W.style(set.tiles[1].id) end
		local available = W.canWear(owned, slot, if stickers then chosen else style.id)
		local selected = not stickers and profile.wear[slot] == style.id
		local name = if stickers then emote.name else style.name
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
		if style.stage then
			local paper = box(display, 0, 0, lw, band+5, nil)
			K.arena(paper, style, lw, band+5, "preview")
		elseif slot == "felt" then
			Art.corners(display, style, lw, height)
		end
		local d = math.min(band * 0.76, lw * 0.59)
		local center = band / 2 + 10
		local room, focusX = lw, lw / 2
		if set.hero and not style.stage and slot ~= "aura" and style.finish ~= "portrait" and not (stickers and set.order) then
			local aspect = set.hero.w / set.hero.h
			local ph = math.min(band * 0.96, lw * 0.39 / aspect)
			local pw = ph * aspect
			if Art.print(display, set.hero, 10, center - ph / 2, pw, ph) then
				room = lw - pw - 26
				focusX = lw - room / 2 - 6
			end
		end
		if not style.stage then K.sigil(display, focusX, center, math.min(room, d * 1.36), tint, 0.70, true) end
		if stickers then
			local width = if emote.art then math.min(room * 0.94, d * emote.art.w / emote.art.h) else d
			local sticker = K.sticker(display, chosen, focusX - width / 2, center - d / 2, width, d)
			if not K.reduced then
				K.arrive(sticker, 12)
			end
		elseif style.stage then
			local sw = math.min(33, band*0.225)
			for i=1,3 do
				K.tile(display,lw*0.42+(i-2)*sw*1.08-sw/2,band-sw*1.34-6,sw,sw*1.31,
					{n=5+i,c=2,skin=profile.wear.tile}).Interactable=false
			end
		elseif slot == "aura" then
			K.badge(display, (lw - d) / 2, center - d / 2, d, style)
		else
			local tw = math.min(room * (if set.illustrated then 0.313 else 0.235), d * (if style.finish == "portrait" then 0.79 else 0.54))
			local th = tw * 1.31
			local values = if set.illustrated then { 1, 7, 13 } else { 6, 7, 8 }
			-- Only these local samples change. No equip, match or RNG requests.
			for i = 1, 3 do
				local tx = focusX + (i - 2) * tw * (if set.illustrated then 1.015 else 0.86) - tw / 2
				local ty = center - th / 2 + math.abs(i - 2) * (if set.illustrated then 5 else 9)
				local specimen = { n = values[i], c = i, skin = if slot == "tile" then style.id else profile.wear.tile }
				local tile
				local function drawSample()
					if tile then
						tile:Destroy()
						specimen.n = specimen.n % 13 + 1
						specimen.c = specimen.c % 4 + 1
					end
					tile = K.tile(display, tx, ty, tw, th, specimen, if set.illustrated then drawSample else nil)
					tile.Rotation = (i - 2) * (if set.illustrated then 4 else 10)
					if set.illustrated then tile.Name = "Sample " .. i .. " · " .. specimen.n end
				end
				drawSample()
			end
		end
		K.fit(text(display, 8, band + 6, lw - 16, 32, name, 23, c.white, "center", "display"), 14)
		local subtitle = if set.name == name then "일러스트  /  " .. W.labels[slot] else set.name .. "  /  " .. W.labels[slot]
		K.fit(text(display, 6, band + 38, lw - 12, 24, subtitle, 14, tint, "center"), 10)
		local description = if pack == "house"
			then "모두에게 열려 있는 기본 컬렉션"
			elseif set.illustrated then "타일 " .. #set.tiles .. (if set.board then " · 보드 1" else "")
				.. (if set.profiles then " · 프로필 " .. #set.profiles else "") .. " · 이모티콘 " .. #set.reactions
				.. "\n" .. (if stickers then "게임 중 3초에 한 번" elseif slot == "aura" then "타일과 따로 장착할 수 있어요" elseif style.stage then "내 화면과 최종 보드에 적용" else "타일을 눌러 숫자와 색상 변경")
			else "타일 · 보드 · 프로필 각 3종\n이모티콘 2종  " .. packItems(pack)
		if height >= band + 106 then
			K.fit(text(display, 8, band + 65, lw - 16, math.min(50, height-band-69), description, 14, c.sub, "center", "regular", true), 11)
		end
		local entries = W.shelf(slot)
		local scrollKey = "boutique" .. slot
		if stickers and #W.reactionPages > 2 then
			local index = W.pageByPack[pack] or #W.reactionPages
			entries = W.reactionPages[index]
			scrollKey ..= index
			flipBook(v, x, shelfY, rw, W.reactionPages, index, function(nextIndex)
				confirming, purchased = nil, nil
				chosen = W.reactionPages[nextIndex][1].index
				show("closet")
			end)
			shelfY += 47
			shelfH -= 47
		end
		local cols = if slot == "felt" then (if rw >= 490 then 3 else 2) else math.clamp(math.floor((rw - 9) / 86), 1, if wide or tall then 4 else 3)
		local step = math.floor((rw - 9) / cols)
		local rowH = if slot=="felt" then math.min(164, math.floor(step*0.61)+37) else math.min(129, step+10)
		local area = K.scroll(v, x, shelfY, rw, shelfH, math.ceil(#entries / cols) * rowH + 10, scroll, scrollKey)
		for i, item in ipairs(entries) do
			local focus = if stickers then chosen == item.index else styleId == item.id
			local series = W.byPack[item.pack]
			local isOwned = W.canWear(owned, slot, item.index or item.id)
			local itemCost = W.quote(owned, W.itemKey(slot,item.index or item.id))
			local equipped = isOwned and not stickers and item.id == profile.wear[slot]
			local showTag = equipped or not isOwned or (isOwned and item.pack ~= "house" and not owned[item.pack])
			local card = K.hit(
				area,
				4 + ((i - 1) % cols) * step,
				4 + math.floor((i - 1) / cols) * rowH,
				step - 8,
				rowH - 9,
				function()
					confirming, purchased = nil, nil
					if stickers then
						chosen = item.index
					else
						styleId = item.id
					end
					show("closet")
				end,
				7
			)
			card.Name = "Preview " .. (if stickers then tostring(item.index) else item.id)
			card.BackgroundColor3 = if stickers then c.tile else hex(item.shadow)
			card.BackgroundTransparency = 0
			if stickers and series.illustrated then
				K.grad(card, hex(series.felt), hex(series.shadow), 75)
			elseif not stickers then
				K.grad(card, hex(item.felt), hex(item.shadow), 75)
			end
			K.rim(card, step - 8, rowH - 9, if focus then c.accent else hex(item.foil or series.foil or "B7A98A"):Lerp(c.edge, 0.4), if focus then 0 else 0.15)
			if focus then K.halo(card, step - 8, rowH - 9, c.accent) end
			local size = math.max(16, math.min(step - 32, rowH - 49))
			local cx = (step - 8) / 2
			if showTag and (slot == "tile" or slot == "aura") then
				local half = if slot == "tile" then 0.36 else 0.50
				size = math.min(size, (step - 42) / (2 * half))
				cx = math.max(4 + size * half, math.min(cx, step - 39 - size * half))
			end
			if stickers then
				local width = if item.art then math.min(step - 16, size * item.art.w / item.art.h) else size
				K.sticker(card, item.index, cx - width / 2, if showTag then 14 else 7, width, if showTag then size-6 else size)
			elseif slot == "tile" then
				local tile = K.tile(card, cx - size * 0.36, 7, size * 0.72, size, { n = 7, c = 1, skin = item.id })
				tile.Interactable = false
			elseif slot == "aura" then
				K.badge(card, cx - size / 2, 7, size, item)
			elseif item.stage then
				local preview = box(card,3,3,step-14,rowH-41,nil)
				K.arena(preview,item,step-14,rowH-41,"card")
			else
				Art.inlay(card, item, 0, 0, step - 8, rowH - 9, 0.60)
				K.motif(card, item, cx, 7 + size / 2, size * 0.7, hex(item.foil), 0.12)
			end
			K.fit(text(card, 3, rowH - 36, step - 14, 25, item.name, 15, if focus then c.accent else c.white, "center"), 9)
			if showTag then
				K.pill(
					card,
					step - 40,
					5,
					28,
					17,
					if equipped then "착용" elseif isOwned then "보유" else tostring(itemCost or "—"),
					if equipped then c.emerald else c.accent,
					10
				)
			end
		end

		local key = W.itemKey(slot, if stickers then chosen else style.id)
		local singleCost, singleGrant = W.quote(owned, key)
		local fullCost = W.quote(owned, pack)
		local balance = profile.coins
		local shop = s.phase == "lobby" and balance ~= nil and not profile.walletError
		local canBundle = shop and fullCost ~= nil
		local offer = if confirming == key or confirming == pack then confirming else nil
		local cost = if offer then W.quote(owned, offer) else nil
		local setLabel = if fullCost and fullCost < W.bundlePrice then "세트 완성" else "세트"
		local message = if profile.walletError then "코인 정보를 다시 불러와 주세요."
			elseif pending then "구매 확인 중"
			elseif offer and cost and balance then
				(if offer == pack then set.name .. " 세트" else name .. " 단품") .. (if tall then "\n" else "  ·  ")
				.. (if balance >= cost then "구매 후 " .. K.money(balance-cost) .. "코인" else K.money(cost-balance) .. "코인 부족")
			elseif purchased == pack then set.name .. " 세트 해금 완료"
			elseif purchased == key then name .. " 영구 해금 완료"
			elseif profile.admin and not trial then "전체 체험 중  ·  저장 안 됨"
			elseif trial and profile.admin then "코인 체험  ·  저장 안 됨"
			elseif pack == "house" then "기본 컬렉션"
			elseif not shop then (if available then "영구 보유" else "대기실에서 해금 가능")
			elseif fullCost and fullCost < W.bundlePrice then "세트 가격에서 " .. K.money(W.bundlePrice-fullCost) .. "코인 차감"
			elseif not fullCost then "세트 영구 보유"
			else "단품 구매액만큼 세트 가격이 내려가요."
		if s.error and not pending then message = s.error end
		if tall then x, rw, lw = 172, w - 194, 138 end
		K.fit(text(v, 22, h-79, lw, 60, message, 15, if s.error then c.danger else c.sub, "left", "regular", true), 10)
		local function action(label, kind, callback)
			btn(v, x, h-74, rw, 52, label, kind, callback, if rw<215 then 14 else 17)
		end
		local function chooseOrder(target)
			if not pending then confirming,purchased=target,nil show("closet") end
		end
		if profile.busy or pending then
			action(if pending then "구매 확인 중" else "보유 목록 확인 중", "quiet", nil)
		elseif profile.walletError and s.phase == "lobby" then
			action("다시 불러오기", "secondary", function() send("closetRetry") end)
		elseif offer and cost and shop then
			local back = math.min(108, math.floor(rw*0.31))
			btn(v,x,h-74,back,52,"취소","quiet",function() chooseOrder(nil) end,15)
			if balance >= cost then
				btn(v,x+back+6,h-74,rw-back-6,52,K.money(cost) .. "코인 사용","primary",function() requestBuy(offer) end,17)
			else
				btn(v,x+back+6,h-74,rw-back-6,52,if profile.coinOffers then "코인 충전" else "패스 · 쿠폰","primary",function()
					-- Keep the original item selected. Returning from checkout
					-- always requires an explicit second click to spend coins.
					api.season.topUp(s,cost)
				end,16)
			end
		else
			local function equip()
				if stickers then
					show(nil)
					send("emote", { id = chosen })
				else
					reactionPage = nil
					send("equip", { slot=slot, id=style.id })
				end
			end
			local sendable = if stickers then s.seat > 0 else not selected
			local equippedLabel = if stickers then (if sendable then "감정 표현 보내기" else "영구 보유")
				elseif selected then "착용 중" else name .. " 착용"
			if canBundle then
				local two = available or (singleCost and singleGrant~=pack)
				local bx, size = x, rw
				if two then
					local first = math.floor((rw-7)*0.49)
					if available then
						btn(v,x,h-74,first,52,equippedLabel,"primary",if sendable then equip else nil,16)
					else
						btn(v,x,h-74,first,52,"단품 " .. K.money(singleCost) .. "코인","primary",function() chooseOrder(key) end,16)
					end
					bx, size = x+first+7, rw-first-7
				end
				btn(v,bx,h-74,size,52,setLabel .. " " .. K.money(fullCost) .. "코인",if two then "split" else "primary",function() chooseOrder(pack) end,16)
			elseif available then
				action(equippedLabel, "primary", if sendable then equip else nil)
			else
				action("대기실에서 구매 가능", "quiet", nil)
			end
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
							if item.stageIndex then
								table.sort(labIds,function(a,b)
									local left,right=C.byId[a],C.byId[b]
									if left.tier==right.tier then return a<b end
									return left.tier>right.tier
								end)
								while #labIds>5 do table.remove(labIds) end
							end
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
		local owned = inventory(s.profile)
		local active = W.firstReactionPage(owned, s.profile.wear)
		local books, preferred = {}, 1
		for index, group in ipairs(W.reactionPages) do
			if not group[1].art or W.hasReactions(owned,group) or not W.byPack[group[1].pack].order then
				table.insert(books, group)
				if index == active then preferred = #books end
			end
		end
		reactionPage = if reactionPage and books[reactionPage] then reactionPage else preferred
		local pages = #books
		local entries = books[reactionPage]
		local cols = if w > h * 1.3 then math.ceil(#entries / 2) else 4
		local rows = math.ceil(#entries / cols)
		local step = math.min(math.floor((h - 158) / rows), math.floor((w - 40) / cols))
		local ox = (w - step * cols) / 2
		local oy = 80 + math.max(0, h - 158 - step * rows) / 2
		for cell, item in ipairs(entries) do
			local i = item.index -- Network IDs stay stable across pages.
			local allowed = W.canWear(owned,"emote",i)
			local card = K.hit(
				v,
				ox + ((cell - 1) % cols) * step + 4,
				oy + math.floor((cell - 1) / cols) * step,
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
						confirming, purchased = nil, nil
						slot = "emote"
						chosen = i
						show("closet")
					end
				end,
				12
			)
			card.Name = "Reaction " .. i
			if not K.dress(card, "chip", step - 8, step - 8, 1, if allowed then hex("B4BAC4") else hex("6C7079")) then
				card.BackgroundTransparency = 0
				card.BackgroundColor3 = if allowed then c.tile else c.deep
			end
			local d = math.max(12, step - 40)
			local width = if item.art then math.min(step - 14, d * item.art.w / item.art.h) else d
			K.sticker(card, i, (step - 8 - width) / 2, 3, width, d)
			K.fit(text(
				card,
				1,
				step - 35,
				step - 10,
				24,
				(if allowed then "" else "미보유 · ") .. item.name,
				12,
				if allowed then c.white else c.dim,
				"center"
			), 8)
		end
		local side = math.min(158, math.max(88, math.floor((w - 246) / 2)))
		btn(v, 22, h - 68, side, 50, if muted then "표현 다시 보기" else "표현 숨기기", "quiet", function()
			muted = not muted
			show("emotes")
		end, 14)
		if pages > 1 then
			flipBook(v, 30 + side, h - 65, w - 60 - 2 * side, books, reactionPage, function(index)
				reactionPage = index
				show("emotes")
			end)
		else
			text(v, 30 + side, h - 65, w - 60 - 2 * side, 43, "3초에 한 번", 15, c.sub, "center")
		end
		btn(v, w - side - 22, h - 68, side, 50, "꾸미기", "primary", function()
			confirming, purchased = nil, nil
			slot = "emote"
			chosen = entries[1].index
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
		local art = W.emotes[id].art
		local badge
		if art then
			local width = math.min(math.max(24, rect.w - 12), d * art.w / art.h)
			local height = width * art.h / art.w
			badge = K.sticker(layer, id, rect.x + rect.w - width - 6, rect.y + 15, width, height)
		else
			badge = box(layer, rect.x + rect.w - d - 6, rect.y + 15, d, d, c.deep, d / 2)
			if not K.dress(badge, "medal", d, d, 5) then
				badge.BackgroundTransparency = 0.1
				K.stroke(badge, c.accent, 1.5, 0.12)
			end
			K.sticker(badge, id, 1, 1, d - 2)
		end
		bubbles[seat] = badge
		if not reduced then
			badge.Rotation = if art then -5 else -14
			K.arrive(badge, 24)
			K.tween(badge, { Rotation = if art then 2 else 7 }, 0.27)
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
