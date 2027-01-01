-- A client quote is for display and the Roblox prompt only. The server alone
-- credits the wallet, including when a receipt arrives after the sheet closes.
local K = require(script.Parent:WaitForChild("Kit"))
local Ink = require(script.Parent:WaitForChild("Ink"))
local c, box, btn = K.c, K.box, Ink.button
local hex = Color3.fromHex
local CoinTopUp = {}

local function label(p,x,y,w,h,caption,size,ink,align,font)
	return K.fit(K.text(p,x,y,w,h,caption,size,ink,align or "center",font or "bold"),11)
end

local function option(p,x,y,w,h,item,quote,selected,choose)
	local card = K.hit(p,x,y,w,h,choose,9)
	local n = K.money(item.coins)
	card.Name = "Action · " .. n .. " 코인"
	local base = box(card,0,0,w,h-2,Ink.c.deep,7)
	local gold = if selected then hex("FFE1A1") else Ink.c.gold
	K.grad(base,if selected then hex("74472C") else hex("372C29"),if selected then hex("30201C") else hex("1A1617"),58)
	K.stroke(base,gold,if selected then 2 else 1.2,if selected then 0.02 else 0.64)
	if choose then K.hover(card,base,2) end
	local low = h < 116
	local d = math.min(w*0.26,h*0.43,54)
	local narrow = w < 198 or low
	local inset = if narrow then math.max(0,(w-185)/2) else 0
	local left = if narrow then inset+d+18 else 0
	local center = if narrow then inset+9+d/2 else w/2
	local cy = if narrow then h/2-2 else (h-65)/2
	local spread = math.min(10,d*0.2)
	if (not narrow or inset>20) and item.coins >= 300 then
		K.coin(base,center-d/2-spread,cy-d/2+2,d)
		if item.coins >= 500 then K.coin(base,center-d/2+spread,cy-d/2+2,d) end
	end
	K.coin(base,center-d/2,cy-d/2,d)
	local amountY = if narrow then h/2-29 else cy+d/2+3
	label(base,left+3,amountY,w-left-inset-6,30,n .. " 코인",if narrow then 19 else 23,if quote then c.white else c.dim,"center","display")
	label(base,left+4,amountY+29,w-left-inset-8,23,if quote then K.money(quote) .. " Robux" elseif quote==false then "판매 확인 필요" else "가격 확인 중",16,if quote then gold else c.dim)
	if selected then
		local edge = math.min(w*0.43,92)
		box(base,(w-edge)/2,h-5,edge,3,gold,2)
	end
end

function CoinTopUp.new(visible, refresh, send)
	local market = game:GetService("MarketplaceService")
	local player = game:GetService("Players").LocalPlayer
	local run = game:GetService("RunService")
	local api = {}
	local prices, loading, lastCheck = {}, nil, -math.huge
	local selected, targetCost, pending, message, issue
	local seen = { live=0, trial=0 }
	local live = false

	local function canBuy(profile)
		return profile and profile.coinOffers and profile.season and not run:IsStudio()
			and not profile.sessionOnly and not profile.walletError and not profile.busy
	end

	local function canTest(profile)
		return run:IsStudio() and send and profile and profile.admin and profile.coinOffers
			and profile.season and not profile.busy and not profile.walletError
	end

	local function repaint()
		if visible() then refresh() end
	end
	local function readPrice(item)
		local ok, data = pcall(function()
			return market:GetProductInfoAsync(item.id, Enum.InfoType.Product)
		end)
		-- Keep the seven denominations exact. A stale price, a personalized
		-- offer or a withdrawn product requires a fresh quote before checkout.
		if ok and type(data)=="table" and data.IsForSale==true and data.PriceInRobux==item.coins
			and (data.ProductId==nil or data.ProductId==item.id) then
			return data.PriceInRobux
		end
		return false
	end
	local function loadPrices(items)
		if loading or pending then return end
		local batch = {left=#items}
		loading, prices, lastCheck = batch, {}, os.clock()
		for _,item in ipairs(items) do
			task.defer(function()
				local price = readPrice(item)
				if loading~=batch then return end
				prices[item.id]=price
				batch.left-=1
				if batch.left==0 then loading=nil repaint() end
			end)
		end
		task.delay(12,function()
			if loading~=batch then return end
			loading=nil
			for _,item in ipairs(items) do
				if prices[item.id]==nil then prices[item.id]=false end
			end
			repaint()
		end)
	end
	local function settle(text,failed)
		pending,message,issue=nil,text,failed
		repaint()
	end
	local function testCharge(item,profile)
		if pending or not canTest(profile) or not visible() or selected~=item.coins then return end
		local token={id=item.id,phase="trial"}
		pending,message,issue=token,nil,false
		repaint()
		send("studioTopUp",{productId=item.id,serial=seen.trial})
		task.delay(12,function()
			if pending==token then settle("테스트 지갑 응답이 늦어지고 있어요. 잔액을 확인해 주세요.",true) end
		end)
	end
	local function checkout(item)
		if pending or loading or not live or not visible() or selected~=item.coins or prices[item.id]~=item.coins then return end
		local token={id=item.id,phase="check"}
		pending,message,issue=token,nil,false
		repaint()
		-- An item selection never prompts on its own. Check the current user's
		-- price once more after their explicit Robux button press.
		task.defer(function()
			local price=readPrice(item)
			if pending~=token then return end
			prices[item.id]=price
			if not visible() or not live then pending=nil return end
			if not price then settle("가격이나 판매 상태가 달라졌어요. 가격을 다시 확인해 주세요.",true) return end
			token.phase="prompt"
			task.delay(90,function()
				if pending==token and token.phase=="prompt" then token.timedOut=true repaint() end
			end)
			local ok=pcall(function() market:PromptProductPurchase(player,item.id) end)
			if not ok and pending==token then settle("결제창을 열지 못했어요. 잠시 후 다시 시도해 주세요.",true) end
		end)
		task.delay(15,function()
			if pending==token and token.phase=="check" then settle("가격 확인이 지연되고 있어요. 잠시 후 다시 시도해 주세요.",true) end
		end)
	end

	market.PromptProductPurchaseFinished:Connect(function(userId,productId,purchased)
		local token=pending
		if not token or token.phase~="prompt" or token.id~=productId or player.UserId~=userId then return end
		-- Closing the prompt isn't proof of payment. Never update coins here.
		if not purchased then settle("결제창을 닫았어요.",false) return end
		token.phase,token.timedOut="waiting",nil
		repaint()
		task.delay(22,function()
			if pending==token then token.phase="delayed" repaint() end
		end)
	end)

	function api.receive(profile,reply)
		live=canBuy(profile)
		if not live and pending and pending.phase=="check" then pending=nil end
		if reply and reply.op=="studioTopUp" and not reply.ok and pending and pending.phase=="trial" then
			pending,message,issue=nil,reply.message or "테스트 충전을 완료하지 못했어요.",true
		end
		local receipt=profile and profile.lastTopUp
		if not receipt then return end
		local key=if receipt.trial then "trial" else "live"
		if receipt.serial<=seen[key] then return end
		seen[key]=receipt.serial
		if pending and receipt.id~=pending.id then return end
		pending,selected,issue=nil,nil,false
		message=(if receipt.trial then "테스트  ·  " else "") .. K.money(receipt.coins) .. "코인 충전 완료  ·  잔액 " .. K.money(profile.coins) .. "코인"
	end

	function api.open(profile,cost)
		if pending and pending.phase~="check" then return end
		pending,selected,message,issue,targetCost=nil,nil,nil,false,cost
		if cost then
			for _,item in ipairs(profile.coinOffers or {}) do
				if item.coins==cost-(profile.coins or 0) then selected=item.coins break end
			end
		end
	end

	function api.draw(v,w,h,profile,returnToStore)
		local items = profile.coinOffers
		local trial = canTest(profile)
		live = canBuy(profile)
		if live and os.clock()-lastCheck>120 then loadPrices(items) end
		local width, height=w-44,h-222
		local compact=height<240
		local y=if compact then 169 else 177
		local gap=if compact then 7 else 10
		local cols=if width<650 then 2 else 4
		local rows=math.ceil(#items/cols)
		local step=(width+gap)/cols
		local ch=(height-(y-130)-(rows-1)*gap)/rows
		local missing=math.max(0,(targetCost or 0)-profile.coins)
		local head=if trial then "Studio 테스트" elseif missing>0 then "부족한 코인  " .. K.money(missing) else "꾸미기 전용"
		local titleW=math.min(222,width*0.4)
		label(v,23,128,titleW,37,"1 Robux  =  1 코인",18,c.accent,"left","display")
		local retry=live and not pending and not loading
		label(v,23+titleW,129,width-titleW-(if retry then 123 else 5),35,head,15,c.sub,"right")
		if retry then
			btn(v,w-134,127,112,36,"가격 새로고침","quiet",function()
				if os.clock()-lastCheck < 2 then return end
				message,issue=nil,false
				loadPrices(items)
				repaint()
			end,14)
		end

		local choice, unavailable
		for i,item in ipairs(items) do
			local col=(i-1)%cols
			local span=if i==#items then cols-col else 1
			local price=if live then prices[item.id] else item.coins
			if price==false then unavailable=true end
			local active=(selected==item.coins and price~=false)
			if active and price then choice=item end
			local function selectItem()
				if pending then return end
				selected,message,issue=item.coins,nil,false
				repaint()
			end
			option(v,22+col*step,y+math.floor((i-1)/cols)*(ch+gap),span*step-gap,ch,item,price,active,
				if price and not pending and not loading then selectItem else nil)
		end
		local info, caption, callback = message, "금액 선택", nil
		local ink=if issue then c.danger elseif message then c.emerald else c.sub
		if trial and pending then
			caption,info="확인 중","Studio 테스트 지갑을 확인하고 있어요."
		elseif trial and choice then
			caption=K.money(choice.coins) .. "코인 테스트 충전"
			info=info or "Robux 차감 없이 이번 Studio 세션에서만 지급돼요."
			callback=function() testCharge(choice,profile) end
		elseif trial and targetCost and missing==0 and returnToStore then
			caption,callback="상품으로 돌아가기",returnToStore
			info=info or "테스트 잔액으로 상품을 확인할 수 있어요."
		elseif trial then
			info=info or "금액을 선택하세요. 테스트 코인은 저장되지 않아요."
		elseif not live then
			caption="미리보기"
			info=if run:IsStudio() then "Studio에서는 실제 결제가 진행되지 않아요." else "연습용 지갑에서는 충전할 수 없어요."
		elseif pending then
			caption="확인 중"
			info=if pending.phase=="delayed" or pending.timedOut then "지급 확인이 늦어지고 있어요. 다시 결제하지 말고 재접속해 주세요."
				elseif pending.phase=="waiting" then "서버에서 결제 내역을 확인하고 있어요."
				else "Roblox에서 구매 정보를 확인하고 있어요."
		elseif loading then
			caption="가격 확인 중"
			info=info or "Roblox에서 판매 가격을 불러오고 있어요."
		elseif choice then
			caption=K.money(choice.coins) .. " Robux로 충전"
			info=info or "충전 후 잔액  " .. K.money(profile.coins+choice.coins) .. "코인"
			callback=function() checkout(choice) end
		elseif targetCost and missing==0 and returnToStore then
			caption="상품으로 돌아가기"
			info=info or "필요한 코인이 모였어요. 상품을 확인한 뒤 구매해 주세요."
			callback=returnToStore
		else
			info=info or (if unavailable then "일부 상품의 가격을 확인하지 못했어요. 가격을 새로고침해 주세요." else "금액을 선택하면 Roblox 결제 전에 잔액을 확인할 수 있어요.")
		end
		local actionWidth=math.min(265,width*0.42)
		K.fit(K.text(v,22,h-80,width-actionWidth-12,61,info,16,ink,"left","bold",true),11)
		btn(v,w-22-actionWidth,h-74,actionWidth,52,caption,"primary",callback,17)
	end
	return api
end
return CoinTopUp
