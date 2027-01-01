-- The pass, wallet and beta desk live in the lobby. The server sends only the
-- signed-in player's progress. The operator list is an explicit private reply.
local K = require(script.Parent:WaitForChild("Kit"))
local W = require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Wardrobe"))
local Ink = require(script.Parent:WaitForChild("Ink"))
local CoinTopUp = require(script.Parent:WaitForChild("CoinTopUp"))
local S = W.Season
local c, box, text, btn = K.c, K.box, K.text, K.button
local hex = Color3.fromHex
local SeasonView = {}

local function label(p, x, y, w, h, caption, size, ink, align, font)
	return K.fit(text(p, x, y, w, h, caption, size, ink, align or "left", font or "bold"), 10)
end

local function bar(p, x, y, w, progress, tint)
	local fill = K.gauge(p, x, y, w, 7, tint)
	fill.Size = UDim2.fromOffset(w * math.clamp(progress, 0, 1), 7)
end

local function input(p, key, x, y, w, h, value, placeholder, onEdit)
	local field = K.make("TextBox", p, x, y, w, h, c.deep, 7)
	field.Name, field.PlaceholderText, field.ClearTextOnFocus = key, placeholder, false
	field.PlaceholderColor3, field.TextColor3 = c.dim, if onEdit then c.white else c.accent
	field.Font, field.TextSize = Enum.Font.GothamBold, math.clamp(math.floor(w / 16), 12, 19)
	field.MultiLine, field.Text = false, value
	K.stroke(field, if onEdit then c.edge else c.gold, 1.3, 0.4)
	if onEdit then
		field:GetPropertyChangedSignal("Text"):Connect(function() onEdit(field.Text) end)
	else
		field.Focused:Connect(function()
			field.Text = value
			field.CursorPosition = #value + 1
			field.SelectionStart = 1
		end)
		field.FocusLost:Connect(function() field.Text = value end)
	end
	return field
end

local function progressBanner(v, x, y, width, height, state)
	local hero = box(v, x, y, width, height, hex("141B34"), 9)
	hero.ClipsDescendants = true
	local background = W.byId.board_gojo
	if background then
		K.arena(hero, background, width, height, "cover")
	else
		K.grad(hero, hex("261F47"), c.deep, 50)
		K.sigil(hero, width * 0.8, height * 0.48, height * 0.83, c.purple, 0.4, true)
	end
	local veil = box(hero, 0, 0, width, height, hex("090C1A"), 8)
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06), NumberSequenceKeypoint.new(0.55, 0.14),
		NumberSequenceKeypoint.new(0.84, 0.85), NumberSequenceKeypoint.new(1, 0.53),
	})
	g.Parent = veil
	local tw = width * 0.63 - 32
	local big = height >= 172
	local start = math.floor((height - (if big then 150 else 116)) * 0.5)
	local nextLevel = math.min(#S.gates, state.level + 1)
	local title = if state.level == #S.gates then "모든 단계 달성" else nextLevel .. "단계 목표"
	label(hero, 21, start, tw, 20, "SEASON   01     /     " .. S.title, 14, c.accent)
	label(hero, 20, start + 21, tw, if big then 47 else 35, title, if big then 31 else 24, c.white, "left", "display")
	local progressY = start + (if big then 72 else 57)
	local matches = state.total.matches or 0
	local target = nextLevel * S.stepXP
	local count = S.gates[nextLevel]
	local gap = math.min(24, tw * 0.045)
	local col = (tw - gap) / 2
	for j, pair in ipairs({ { "경험치", state.xp, target, c.purple }, { "완주", matches, count, c.emerald } }) do
		local ax = 22 + (j-1) * (col + gap)
		label(hero, ax, progressY, col, 23, pair[1] .. "   " .. pair[2] .. " / " .. pair[3], 15, c.white)
		bar(hero, ax, progressY + 27, col, pair[2] / pair[3], pair[4])
	end
	label(hero, 22, progressY + (if big then 44 else 36), tw, 22, "정규 3점 경기 완주  +" .. S.entryXP .. " XP   ·   봇전 포함", 13, c.sub)
	K.stroke(hero, c.gold, 1.2, 0.46)
end

local function track(v, x, y, width, height, state, rows)
	local cols = #S.gates / rows
	local gap = 6
	local step = (width + gap) / cols
	local ch = (height + gap) / rows - gap
	local cw = step - gap
	for i, matches in ipairs(S.gates) do
		local taken, open, nextStep = i <= state.claimed, i <= state.level, i == state.level + 1
		local ink = if taken then c.emerald elseif open then c.accent elseif nextStep then c.purple else c.dim
		local card = box(v, x + ((i-1) % cols) * step, y + math.floor((i-1)/cols) * (ch+gap), cw, ch, c.deep, 7)
		card.Name = "Reward " .. i
		K.grad(card, ink:Lerp(c.deep, if open then 0.68 else 0.84), c.deep, 78)
		K.stroke(card, ink, if open or nextStep then 1.6 else 1, if open or nextStep then 0.14 else 0.69)
		if open and not taken then K.halo(card, cw, ch, c.gold, 0.44) end
		label(card, 3, 4, cw-6, 22, string.format("%02d", i), 14, ink, "center", "display")
		local d = math.clamp(math.min(ch * 0.29, cw * 0.46), 16, 40)
		local mid = ch/2 - 9
		if taken then
			K.diamond(card, cw/2, mid, d * 0.60, c.emerald, 0.83)
			label(card, 1, mid - 17, cw-2, 34, "✓", 25, ink, "center")
		else
			K.coin(card, (cw-d)/2, mid - d/2, d)
		end
		label(card, 1, mid + d/2 + 1, cw-2, 22, if taken then "수령" else "+" .. S.prize, 15, ink, "center")
		label(card, 2, ch-25, cw-4, 22, if open then (if taken then "완료" else "받기 가능") else matches .. "경기", 12, ink, "center")
	end
end

local function missions(v, x, y, width, height, state, scroll)
	local cols = if width >= 715 then 2 else 1
	local step = 75
	local week = S.weekly(state.week)
	local firstHeight = 38 + math.ceil(#week / cols) * step
	local totalHeight = firstHeight + 38 + math.ceil(#S.quests / cols) * step + 10
	local list = K.scroll(v, x, y, width, height, totalHeight, scroll, "challenges")
	local column = (width - 9) / cols
	local function section(offset, title, tasks, counts)
		label(list, 2, offset, width-15, 30, title, 17, c.accent)
		for i, q in ipairs(tasks) do
			local value, goal = math.min(q[2], counts[q[1]] or 0), q[2]
			local complete = value >= goal
			local ink = if complete then c.emerald else c.purple
			local left, top = ((i - 1) % cols) * column, offset + 36 + math.floor((i - 1)/cols)*step
			local cw = column - 7
			local card = box(list, left+2, top, cw, step-8, c.base, 8)
			K.grad(card, hex("233340"), hex("101C24"), 35)
			K.stroke(card, if complete then c.emerald else c.edge, 1, if complete then 0.38 else 0.72)
			local portrait = q[5] and W.byId["profile_" .. q[5]]
			if portrait then K.badge(card, 9, 11, 44, portrait)
			else
				box(card, 12, 14, 39, 39, ink:Lerp(c.deep,0.8), 20)
				K.jewel(card, 31, 33, 20, ink)
			end
			label(card, 63, 7, cw-157, 26, q[4], 16, c.white)
			label(card, cw-93, 8, 81, 24, if complete then "획득 완료" else "+" .. q[3] .. " XP", 14, ink, "right")
			bar(card, 63, 43, cw-148, value / goal, ink)
			label(card, cw-78, 34, 66, 23, value .. " / " .. goal, 13, c.sub, "right")
		end
	end
	section(0, "주간 임무   ·   월요일 0시 갱신 (한국 시간)", week, state.weekly)
	section(firstHeight, "시즌 도전   ·   각 1회", S.quests, state.total)
end

function SeasonView.new(send, show)
	local api, scroll = {}, {}
	local tab, panel, pending, notice, bad = 1, nil, nil, nil, false
	local code, target, limit, confirm, list = "", "", 3, nil, nil
	local function refresh()
		show("season")
	end
	local topUp = CoinTopUp.new(function()
		return tab==5 and panel and panel.Parent
	end, refresh, send)
	local function request(op, payload)
		if pending then return end
		local token = { name = op }
		pending, notice, confirm = token, nil, nil
		send(op, payload or {})
		refresh()
		task.delay(12, function()
			if pending ~= token then return end
			pending, notice, bad = nil, "응답이 늦어지고 있어요. 잔액을 확인해 주세요.", true
			if panel and panel.Parent then refresh() end
		end)
	end
	local function navigate(key)
		tab, notice, bad, confirm = key, nil, false, nil
		if tab == 4 and not list and not pending then request("promoList") else refresh() end
	end
	function api.open(s)
		if s and s.phase == "lobby" and s.profile then navigate(1) end
	end
	function api.topUp(s,cost)
		if not s or s.phase~="lobby" or not s.profile then return end
		if not s.profile.coinOffers then api.open(s) return end
		topUp.open(s.profile,cost)
		navigate(5)
	end
	function api.charging()
		return tab==5
	end
	function api.title()
		return if api.charging() then "코인 충전" else "시즌 패스"
	end
	function api.receive(reply,profile)
		topUp.receive(profile,reply)
		if not reply or reply.op=="studioTopUp" then return end
		if pending and pending.name ~= reply.op then return end
		pending = nil
		notice, bad = reply.message, not reply.ok
		if reply.codes then
			list = reply.codes
			scroll.codes = 0
		end
		if reply.op == "promoRedeem" and reply.ok and reply.left == 0 then code = "" end
	end

	local function coupon(v, width, height, profile)
		local cw = math.min(width, 585)
		local ch = math.min(height, 340)
		local card = box(v, 22 + (width-cw)/2, 130+(height-ch)/2, cw, ch, c.base, 12)
		K.grad(card, hex("27243A"), hex("101A25"), 62)
		K.stroke(card, c.gold, 1.4, 0.33)
		local compact = ch < 262
		local top = (ch - (if compact then 176 else 242)) / 2
		local d = if compact then 43 else 54
		K.coin(card, 23, top+3, d)
		label(card, 94, top, cw-114, 26, "베타테스터 쿠폰", 17, c.sub)
		label(card, 94, top+(if compact then 20 else 23), cw-114, if compact then 32 else 38, "+" .. K.money(profile.couponValue or 1000) .. " 코인", if compact then 24 else 29, c.accent, "left", "display")
		box(card, 20, top+(if compact then 55 else 77), cw-40, 1, c.edge).BackgroundTransparency=0.45
		local function edit(value)
			code = value:sub(1,40)
		end
		local field = input(card, "BetaCode", 22, top+(if compact then 63 else 93), cw-44, if compact then 43 else 49, code, "RC-XXXX-XXXX-XXXX-XXXX", edit)
		local function redeem()
			edit(field.Text)
			if code:match("^%s*$") then notice,bad = "쿠폰 코드를 입력해 주세요.",true refresh() return end
			request("promoRedeem", { code=code, serial=profile.couponSerial })
		end
		field.FocusLost:Connect(function(enter) if enter then redeem() end end)
		label(card, 18, top+(if compact then 107 else 147), cw-36, if compact then 24 else 29, "발급 횟수만큼 같은 코드를 다시 사용할 수 있어요.", 14, c.sub, "center")
		local actionY, actionH = top + (if compact then 133 else 186), if compact then 41 else 52
		local recent = profile.operator and list and list[1]
		local split = if recent then (cw-44)*0.42 else 0
		if recent then
			btn(card,22,actionY,split-7,actionH,"최근 코드 넣기","secondary",if pending then nil else function()
				field.Text = recent.code
				edit(recent.code)
			end,15)
		end
		btn(card, 22+split, actionY, cw-44-split, actionH, "쿠폰 사용", "primary", if pending then nil else redeem, 18)
	end

	local function operator(v, width, height)
		local narrow = width < 685 and height >= 418
		local gap = 6
		local limits = { 1, 3, 5, 10 }
		local side = if narrow then width else math.min(348, width * 0.41)
		local y = 130
		local hint = "7일간 최대 " .. K.money(1000*limit) .. "코인"
		label(v, 22, y, side, 26, if height<210 then "계정당 사용 횟수   ·   " .. hint else "계정당 사용 횟수", 16, c.white)
		for j, n in ipairs(limits) do
			local bw = (side+gap)/#limits
			btn(v, 22+(j-1)*bw, y+29, bw-gap, 40, n .. "회", if limit==n then "primary" else "secondary", function()
				limit,confirm,notice = n,nil,nil
				refresh()
			end, 15)
		end
		local who = input(v, "BetaTarget", 22, y+78, side, 43, target, "대상 User ID  ·  비우면 공유용", function(value)
			target,confirm = value:sub(1,20),nil
		end)
		local function create()
			target = who.Text:match("^%s*(.-)%s*$")
			local user = if target == "" then 0 else tonumber(target)
			if target ~= "" and (not target:match("^%d+$") or not user or user < 1 or #target > 15) then
				notice,bad = "대상은 숫자 User ID로 입력해 주세요.",true
				refresh()
				return
			end
			local key = "create/" .. tostring(user) .. "/" .. limit
			if confirm ~= key then
				confirm,bad = key,false
				notice = (if user == 0 then "코드를 가진 모든 계정" else "ID " .. target) .. "에 최대 " .. limit .. "회 지급"
				refresh()
				return
			end
			request("promoCreate",{ limit=limit, user=user })
		end
		local confirmCreate = confirm and confirm:sub(1,7)=="create/"
		local buttonWidth = if confirmCreate then side*0.69 else side
		btn(v,22,y+131,buttonWidth,48,if confirmCreate then "발급 확정" else "1,000코인 코드 만들기","primary",if pending then nil else create,16)
		if confirmCreate then
			btn(v,22+buttonWidth+gap,y+131,side-buttonWidth-gap,48,"취소","quiet",function() confirm,notice=nil,nil refresh() end,14)
		end
		if height>=210 then label(v,22,y+184,side,23,"계정당 " .. hint,14,c.sub,"center") end

		local col = if narrow then 22 else 22+side+20
		local area = if narrow then width else width-side-20
		local top = if narrow then y+222 else y
		local available = height - (top-y) - 49
		label(v,col,top,area-108,38,"활성 코드   " .. #(list or {}),17,c.accent)
		btn(v,col+area-102,top,102,39,"새로고침","quiet",if pending then nil else function() request("promoList") end,14)
		local rows=K.scroll(v,col,top+46,area,math.max(30,available),#(list or {})*86,scroll,"codes")
		if not pending and list and #list==0 then
			label(rows,0,14,area-6,35,"사용 중인 코드가 없어요.",15,c.dim,"center")
		end
		for i,ticket in ipairs(list or {}) do
			local offset=(i-1)*86
			local row=box(rows,2,offset+2,area-12,78,c.base,7)
			K.stroke(row,if i==1 then c.gold else c.edge,1,0.52)
			input(row,"IssuedCode",8,7,area-105,37,ticket.code,"")
			local deleting=confirm==ticket.code
			btn(row,area-91,7,70,39,if deleting then "확정" else "중지",if deleting then "red" else "quiet",if pending then nil else function()
				if deleting then request("promoRevoke",{code=ticket.code})
				else
					notice,bad,confirm="이 코드의 추가 사용을 중지할까요?",true,ticket.code
					refresh()
				end
			end,14)
			local untilText=os.date("!%m/%d %H:%M",ticket.untilTime + 9*3600)
			local targetText=if ticket.user==0 then "공유" else "ID " .. string.format("%.0f",ticket.user)
			label(row,10,47,area-30,24,targetText .. "   ·   " .. ticket.limit .. "회   ·   " .. untilText .. " 만료 (한국)",13,c.sub)
		end
	end

	function api.draw(v, w, h, s)
		panel = v
		local profile = s.profile
		if not profile or s.phase ~= "lobby" then return end
		local state = profile.season
		if (not profile.operator and tab == 4) or (not profile.coinOffers and tab == 5) then tab = 1 end
		local width, height = w-44, h-222
		local header = math.clamp(width * 0.27, 132, 174)
		local control = if api.charging() then Ink.button else btn
		K.wallet(v,w-85-header,13,header,39,profile,if profile.coinOffers and tab~=5 then function() api.topUp(s) end else nil)
		control(v,w-195-header,13,102,40,"꾸미기","secondary",function() show("closet") end,15)
		local tabs = { {1,"패스 보상"}, {2,"도전과제"}, {3,"쿠폰"} }
		if profile.coinOffers then table.insert(tabs,{5,"코인 충전"}) end
		if profile.operator then table.insert(tabs,{4,"운영"}) end
		local step=(width+7)/#tabs
		for i,entry in ipairs(tabs) do
			local key,name=entry[1],entry[2]
			control(v,22+step*(i-1),75,step-7,42,name,if tab==key then "primary" else "secondary",function()
				if key==5 then api.topUp(s) else navigate(key) end
			end,16)
		end
		if not state or profile.walletError or profile.busy then
			label(v,22,140,width,height-20,if profile.busy then "코인 정보를 가져오는 중" else "코인 정보를 불러오지 못했어요.",18,c.sub,"center")
			btn(v,22,h-74,width,52,"다시 불러오기","secondary",if profile.busy then nil else function() send("closetRetry") end,17)
			return
		end
		if tab==5 then
			topUp.draw(v,w,h,profile,function() show("closet") end)
			return
		end
		local message
		if tab==1 then
			local rows = if width < 650 then 2 else 1
			local titleHeight = math.max(122, math.min(height*0.5, height-124*rows-20, if width<665 then 222 else 208))
			local minH = 124*rows + titleHeight + 20
			local content = math.max(height,minH)
			local host = if content==height then v else K.scroll(v,22,130,width,height,content,scroll,"rewards")
			local x, y = if host==v then 22 else 3, if host==v then 130 else 1
			local span=if host==v then width else width-12
			progressBanner(host,x,y,span,titleHeight,state)
			local trackHeight = math.min(170*rows,content-titleHeight-19)
			track(host,x,y+titleHeight+14,span,trackHeight,state,rows)
			message = "시즌 수령   " .. state.claimed*S.prize .. " / " .. S.maxCoins .. " 코인"
		elseif tab==2 then
			missions(v,22,130,width,height,state,scroll)
			message = "정규 경기 종료 시 경험치가 쌓여요."
		elseif tab==3 then
			coupon(v,width,height,profile)
			message = "쿠폰은 패스 보상과 별도로 지급돼요."
		elseif tab==4 and profile.operator then
			operator(v,width,height)
			message = "코드를 눌러 선택한 뒤 복사하세요."
		end
		local actionWidth=math.min(252,width*0.37)
		local sessionText = if profile.sessionOnly then "연습용  ·  저장 안 됨" else nil
		local info = if pending then "처리 중…" else notice or message
		if tab==4 and profile.sessionOnly then
			sessionText = if game:GetService("RunService"):IsStudio() then "Studio 전용 코드" else "실제 발급  ·  내 잔액은 연습용"
		end
		if sessionText then info ..= "\n" .. sessionText end
		K.fit(text(v,22,h-80,width-actionWidth-12,61,info,15,if bad then c.danger elseif notice then c.emerald else c.sub,"left","bold",true),10)
		if tab <= 2 and state.ready>0 then
			btn(v,w-22-actionWidth,h-74,actionWidth,52,state.ready .. "코인 받기","primary",if pending then nil else function() request("passClaim") end,17)
		else
			btn(v,w-22-actionWidth,h-74,actionWidth,52,if tab==1 then "도전과제 보기" elseif tab==2 then "보상 보기" else "꾸미기로","secondary",function()
				if tab<=2 then navigate(if tab==1 then 2 else 1) else show("closet") end
			end,16)
		end
	end
	return api
end
return SeasonView
