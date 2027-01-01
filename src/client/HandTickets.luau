-- The rack, touch tools and ability sheet expose the very same tickets.
-- They only open a picker. A confirmation still uses the original server op.
local K = require(script.Parent:WaitForChild("Kit"))
local Ink = require(script.Parent:WaitForChild("Ink"))
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Chaos")
local Rules = require(shared:WaitForChild("Rules"))
local C = require(shared:WaitForChild("Catalog"))
local box, text, c, hex = K.box, K.text, Ink.c, Color3.fromHex
local Tickets = {}
local specs = {
	{ mode="return", key="pendingReturn", name="선택 반납", short="반납", style="play",
		hint="더미로 돌려보낼 패를 골라요. 손에는 한 장 이상 남겨요." },
	{ mode="free", key="pendingFreeConvert", name="자유 변환권", short="자유", style="primary",
		hint="일반 패 한 장의 숫자와 색을 원하는 대로 바꿔요." },
	{ mode="half", key="pendingHalfConvert", name="반자유 변환권", short="반자유", style="ability",
		hint="숫자와 색 중 마지막으로 고른 한 가지만 바뀌어요." },
}

local function eligible(tile)
	return tile and not tile.sealed and not Rules.isJokerTile(tile)
end

function Tickets.list(s, tiles, returning, converting, open)
	local items, normal = {}, false
	for _,id in ipairs(s.hand or {}) do
		if eligible(tiles[id]) then normal=true break end
	end
	for _,spec in ipairs(specs) do
		local count = s[spec.key] or 0
		if count > 0 then
			local enabled = normal and (if spec.mode=="return" then returning and #s.hand>1 else converting)
			table.insert(items, {
				spec=spec, count=count, enabled=enabled,
				use=if enabled and open then function() open(nil,spec.mode) end else nil,
			})
		end
	end
	return items
end

function Tickets.find(items, mode)
	for _,item in ipairs(items) do
		if item.spec.mode==mode then return item end
	end
end

function Tickets.key(parent,x,y,w,h,item)
	local spec, count = item.spec, tostring(item.count)
	local tag = spec.name .. " " .. count
	local key,face,palette = Ink.cap(parent,x,y,w,h,spec.style,item.use,"Action · " .. tag)
	local seal = math.min(h-11, if w<104 then 23 else 29)
	local edge = w-seal-6
	local label = if w<99 then spec.short elseif w<133 then spec.name:gsub("권$","") else spec.name
	K.fit(text(face,4,0,edge-8,h,label,if h>42 then 17 else 15,palette[4],"center","bold"),10)
	local badge = box(face,edge,(h-seal)/2,seal,seal,if not item.use then hex("3A3433") elseif spec.mode=="free" then hex("513723") else c.paper,4)
	K.fit(text(badge,1,0,seal-2,seal,count,16,if not item.use then c.sub elseif spec.mode=="free" then c.paper else c.deep,"center","display"),10)
	return key
end

function Tickets.row(parent,x,y,w,h,items,limit)
	local gap = 6
	local size = math.min(limit, (w+gap)/math.max(1,#items)-gap)
	for i,item in ipairs(items) do Tickets.key(parent,x+(i-1)*(size+gap),y,size,h,item) end
	return (size+gap)*#items
end

function Tickets.choice(parent,x,y,w,h,caption,tone,on,enabled,fn)
	local key,face = Ink.cap(parent,x,y,w,h,if on then "selected" else "quiet",if enabled then fn else nil,"Action · " .. caption)
	local color = if not enabled then c.sub elseif on then c.deep else c.white
	if tone then
		local d = math.min(18,h*0.38)
		local dot = box(face,10,(h-d)/2,d,d,K.inks[tone],d/2)
		K.stroke(dot,c.paper,1,0.2)
		K.fit(text(face,14+d,0,w-d-22,h,caption,17,color,"center","bold"),10)
	else
		K.fit(text(face,2,0,w-4,h,caption,21,color,"center","display"),12)
	end
	return key
end

local function preview(parent, x, y, w, h, picked, color, number, changed)
	local band = Ink.plate(parent,x,y,w,h,c.deep,c.gold,0.76)
	band.Name="ConversionPreview"
	if not picked then
		K.fit(text(band,8,0,w-16,h,"바꿀 패를 먼저 골라 주세요",17,c.sub,"center","bold"),12)
		return
	end
	local function sample(left,tint,n)
		local cell=box(band,left,(h-31)/2,113,31,c.paper,4)
		box(cell,11,10,11,11,K.inks[tint],6)
		K.fit(text(cell,26,0,80,31,C.colors[tint].." "..n,18,K.inks[tint],"center","display"),13)
	end
	sample(w/2-143,picked.c,picked.n)
	local shade=if changed then c.gold else c.sub
	box(band,w/2-14,h/2-1,26,2,shade)
	for _,dir in ipairs({-1,1}) do
		box(band,w/2+4,h/2-1+dir*3.3,10,2,shade).Rotation=-dir*45
	end
	sample(w/2+30,color,number)
end

-- Lay out from both ends: the confirmation and every number always fit,
-- even in a sideways phone window where the Roblox menu narrows the sheet.
function Tickets.picker(v,w,h,item,s,tiles,positions,chosen,color,number,actions)
	local spec = item.spec
	local returning = spec.mode=="return"
	local limit = if returning then math.min(item.count,#s.hand-1) else 1
	local picked = tiles[chosen[1]]
	local changed = picked and (picked.n~=number or picked.c~=color)
	local ok = item.enabled and #chosen>0 and #chosen<=limit and (returning or changed)
	local height = if h>=640 then 56 else 44
	local margin, width, foot = 22, w-44, h-74
	local per = if width<634 then 7 else 13
	local rows = math.ceil(13/per)
	local bottom = foot-13
	local numberY = bottom-(height+6)*rows+6
	local colorY = numberY-height-8
	local previewY = colorY-56
	local handY = 119
	local handH = (if returning then bottom else previewY-7)-handY
	local hint = if returning then "반납할 패 선택  ·  " .. #chosen .. " / " .. limit .. "장   (손에 1장 이상 남기기)" else spec.hint
	K.fit(text(v,margin,71,width-109,42,hint,16,c.white,"left","bold",true),11)
	K.fit(text(v,w-126,71,101,42,"보유 " .. item.count .. "장",17,c.gold,"right","bold"),11)
	local tray=Ink.plate(v,margin,handY,width,handH,c.deep,c.sub,0.78)
	local candidates = {}
	for _,id in ipairs(actions.order) do if eligible(tiles[id]) then table.insert(candidates,id) end end
	local space = width-20
	local desired = math.clamp(math.floor((handH-12)/1.29),53,if w<640 then 76 else 83)
	local cols = math.max(1,math.floor(space/desired))
	if #candidates>cols and #candidates<=math.floor(space/53) and handH<190 then cols=#candidates end
	if #candidates>cols then
		-- Balance incomplete rows, keeping the last tile in the same reading order.
		cols=math.ceil(#candidates/math.ceil(#candidates/cols))
	end
	local dx = math.min(desired,math.floor(space/cols))
	local dy = math.floor((dx-8)*1.28)+10
	local contentH=math.ceil(#candidates/cols)*dy+8
	local viewport=K.scroll(tray,4,3,width-8,handH-6,contentH,positions,"ticketHand")
	local oy=math.max(0,(handH-6-contentH)/2)
	for i,id in ipairs(candidates) do
		local row, col = math.floor((i-1)/cols),(i-1)%cols
		local n = math.min(cols,#candidates-row*cols)
		local x = (space-n*dx)/2+col*dx+4
		K.tile(viewport,x,oy+row*dy+9,dx-8,dy-10,tiles[id],function()
			actions.pick(id,limit)
		end,table.find(chosen,id)~=nil)
	end
	if not returning then
		preview(v,margin,previewY,width,48,picked,color,number,changed)
		local cw, nw = (width+6)/4,(width+5)/per
		for i=1,4 do
			Tickets.choice(v,margin+(i-1)*cw,colorY,cw-6,height,C.colors[i],i,picked and color==i,picked,function() actions.change(i,nil) end)
		end
		for i=1,13 do
			Tickets.choice(v,margin+(i-1)%per*nw,numberY+math.floor((i-1)/per)*(height+6),nw-5,height,tostring(i),nil,picked and number==i,picked,function() actions.change(nil,i) end)
		end
	end
	local caption = if ok then (if returning then #chosen.."장 반납" else "1장 변환")
		elseif not picked then "먼저 골라 주세요" else "숫자나 색을 바꾸세요"
	local back=math.min(168,width*0.32)
	Ink.button(v,margin,foot,back,54,"뒤로","quiet",actions.back,17)
	Ink.button(v,margin+back+10,foot,width-back-10,54,caption,"play",if ok then actions.apply else nil,21)
end

return Tickets
