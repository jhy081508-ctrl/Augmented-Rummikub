-- Logical sizes use the player's safe area.
-- Phones get a small canvas, so a 16-unit label is still legible on glass.
local Layout = {}

-- corner: the physical size taken by the system buttons at the top left.
-- Nothing of ours is drawn there. The rest of that row belongs to the game.
-- The page always covers the whole window, whatever its proportions are.
function Layout.screen(w, h, touch, corner)
	w, h = math.max(w, 1), math.max(h, 1)
	local portrait = w / h < 1.06
	local scale
	if touch then
		local phone = math.min(w, h) < 600
		scale = if portrait
			then math.min(w / (if phone then 560 else 760), h / 900)
			else math.min(h / (if phone then 520 else 760), w / 900)
	else
		-- A small window keeps its type readable, a large one gives the table more room.
		scale = if portrait
			then math.min(w / 680, h / 960)
			else math.min(h / math.clamp(430 + h * 0.31, 600, 800), w / 1180)
	end
	local W, H = math.round(w / scale), math.round(h / scale)
	local cw = if corner then corner.w / scale else 0
	local ch = if corner then corner.h / scale else 0
	return {
		w = W,
		h = H,
		portrait = portrait,
		compact = not portrait and H < 660,
		scale = scale,
		pad = if touch then 10 else 12,
		corner = math.ceil(math.clamp(cw, 0, W * 0.42)),
		systemCorner = math.ceil(cw),
		systemHeight = math.ceil(ch),
		row = if touch then math.ceil(math.clamp(ch * 0.9, 64, 92)) else math.ceil(math.clamp(ch, 66, 72)),
	}
end

-- Rough width of a caption. Hangul takes a full square, the rest about half of one.
function Layout.span(caption, size)
	local units = 0
	for _, code in utf8.codes(caption) do
		units += if code > 0x2E7F then 0.94 else 0.56
	end
	return units * size
end

local function groupIds(group)
	return if type(group) == "table" and group.ids then group.ids else group
end

-- Grip 32, attach key 44 and the gaps around them.
Layout.touchPadding = 88

-- Pack complete melds left to right. A 13-tile run never crosses a line.
function Layout.pack(groups, width, preferred, touch)
	local padding = if touch then Layout.touchPadding else 62
	local x, y, rowHeight = 0, 0, 0
	local result = {}
	for index, group in ipairs(groups) do
		local ids = groupIds(group)
		local len = math.max(1, #ids)
		local step = math.min(preferred, math.floor((width - padding) / len))
		local w = step * len + padding
		local h = math.ceil((step - 4) * 1.22) + 16
		if x + w > width and x > 0 then
			y += rowHeight + 10
			x, rowHeight = 0, 0
		end
		result[index] = { x = x, y = y, w = w, h = h, step = step }
		x += w + 12
		rowHeight = math.max(rowHeight, h)
	end
	return result, y + rowHeight
end

-- A player's working positions are normalized to the visible felt. They are
-- never sent as move data. Keep the newest drop fixed and displace neighbours.
function Layout.surface(groups,width,height,preferred,touch,spots)
	width,height=math.max(1,width),math.max(1,height)
	local zoom=1
	local packed,total
	repeat
		packed,total=Layout.pack(groups,width/zoom,preferred,touch)
		if total<=height/zoom then break end
		zoom*=0.92
	until false
	local w,h=width/zoom,height/zoom
	local order={}
	for i,g in ipairs(groups) do
		local point
		for _,id in ipairs(g.ids) do
			local mark=spots[id]
			if mark and (not point or mark.seq>point.seq) then point=mark end
		end
		table.insert(order,{index=i,point=point,seq=if point then point.seq else 0})
	end
	table.sort(order,function(a,b)
		if a.seq==b.seq then return a.index<b.index end
		return a.seq>b.seq
	end)
	local placed={}
	for _,entry in ipairs(order) do
		local src=packed[entry.index]
		local point=entry.point
		local goalX=if point then point.x*w-src.w/2 else src.x
		local goalY=if point then point.y*h-src.h/2 else src.y
		local function fit(x,y)
			for _,other in pairs(placed) do
				if x<other.x+other.w+6 and x+src.w+6>other.x and y<other.y+other.h+8 and y+src.h+8>other.y then
					return false
				end
			end
			return true
		end
		local x=math.clamp(goalX,0,math.max(0,w-src.w))
		local y=math.clamp(goalY,0,math.max(0,h-src.h))
		if not fit(x,y) then
			local best=math.huge
			local xs,ys={0,x,w-src.w},{0,y,h-src.h}
			for _,other in pairs(placed) do
				table.insert(xs,other.x+other.w+8)
				table.insert(xs,other.x-src.w-8)
				table.insert(ys,other.y+other.h+10)
				table.insert(ys,other.y-src.h-10)
			end
			for _,a in ipairs(xs) do
				for _,b in ipairs(ys) do
					local cost=(a-goalX)^2+(b-goalY)^2
					if cost<best and a>=0 and b>=0 and a+src.w<=w and b+src.h<=h and fit(a,b) then
						x,y,best=a,b,cost
					end
				end
			end
			-- Dense boards always have the compact shelf layout as a fallback.
			if best==math.huge then return packed,zoom end
		end
		placed[entry.index]={x=x,y=y,w=src.w,h=src.h,step=src.step}
	end
	return placed,zoom
end

function Layout.order(hand, placed, tiles, byNumber, recent)
	local result = {}
	for _, id in ipairs(hand) do
		if not placed[id] then
			table.insert(result, id)
		end
	end
	table.sort(result, function(a, b)
		if recent and (recent[a] or recent[b]) then
			return (recent[a] or 0) < (recent[b] or 0)
		end
		local x, y = tiles[a], tiles[b]
		local xj = x.joker == true or x.n == 0
		local yj = y.joker == true or y.n == 0
		if xj or yj then
			if xj == yj then
				return a < b
			end
			return yj
		end
		if byNumber and x.n ~= y.n then
			return x.n < y.n
		end
		if x.c ~= y.c then
			return x.c < y.c
		end
		if x.n ~= y.n then
			return x.n < y.n
		end
		return a < b
	end)
	return result
end

local function key(group)
	local ids = table.clone(groupIds(group))
	table.sort(ids)
	return table.concat(ids, ",")
end

-- draft board check with structured groups, joker bindings, and special meld rules.
function Layout.check(old, draft, hand, tiles, owned, activeCombos, specialRem, seat, rules)
	local original, private, placed, states = {}, {}, {}, {}
	local handSet = {}
	for _, group in ipairs(old or {}) do
		original[key(group)] = group
	end
	for _, id in ipairs(hand or {}) do
		private[id] = true
		handSet[id] = true
	end
	local new = 0
	for index, group in ipairs(draft or {}) do
		local ids = groupIds(group)
		local hasNew = false
		for _, id in ipairs(ids) do
			placed[id] = true
			if private[id] then
				new += 1
				hasNew = true
			end
		end
		local og = original[key(group)]
		local ok = false
		if og and og.ruleId then
			ok = true
		elseif group.ruleId then
			ok = rules.ownsRule(group.ruleId, owned, activeCombos)
				and rules.checkSpecial(group.ruleId, ids, group.jokers, tiles) ~= nil
		else
			ok = rules.checkNormal(ids, group.jokers, tiles) ~= nil
		end
		states[index] = if not ok then "error" elseif hasNew then "new" else "base"
	end
	local res, err = rules.validate(old or {}, handSet, handSet, tiles, draft or {}, owned or {}, activeCombos or {}, specialRem or {}, seat or 1)
	return { placed = placed, states = states, private = private, count = new, valid = res ~= nil, error = err, res = res }
end

function Layout.recipes(recipes, owned, interested)
	local items = {}
	for i, recipe in ipairs(recipes) do
		local reqs = recipe.requiredIds or recipe.needs
		local have, match = 0, false
		for _, id in ipairs(reqs) do
			if owned[id] then
				have += 1
			end
			if id == interested then
				match = true
			end
		end
		if match or recipe.id==interested or not interested then
			table.insert(items, { recipe = recipe, have = have, left = if recipe.stageIndex then math.max(0,5-have) else #reqs - have, index = i })
		end
	end
	table.sort(items, function(a, b)
		if a.left ~= b.left then
			return a.left < b.left
		end
		if a.have ~= b.have then
			return a.have > b.have
		end
		return a.index < b.index
	end)
	return items
end

-- Pure non-overlapping rectangle calculator for augment cards (draft 3-col, shop 4-col, portrait).
function Layout.cardMetrics(w, h, portrait, hasSyn)
	if portrait then
		local big = h >= 256
		local extra = h >= 308
		local btnW = if big then 156 else 138
		local btnX = w - btnW - 16
		local synH = if extra then 92 elseif big then 74 else 56
		local synY = h - synH - (if big then 16 else 10)
		local iconSize = math.clamp(math.floor((synY - 16) * 0.68), 68, 156)
		local tx = math.floor(iconSize * 1.26) + 33
		local top = if extra then 30 else 12
		local th = if extra then 43 elseif big then 33 else 26
		local titleY = top + (if big then 32 else 25)
		local descY = titleY + th + (if big then 7 else 1)
		local descH = synY - descY - 6
		local btnH = if big then 58 else 50
		return {
			compactHead = true,
			pillY = top,
			icon = { x = (tx - iconSize) * 0.5, y = (synY - iconSize) * 0.5, w = iconSize, h = iconSize },
			title = { x = tx, y = titleY, w = w - tx - 22, h = th },
			titleSize = if extra then 29 elseif big then 24 else 20,
			cond = { x = tx + 124, y = top, w = w - tx - 240, h = 22 },
			desc = { x = tx, y = descY, w = w - tx - 22, h = descH },
			syn = { x = 16, y = synY, w = btnX - 26, h = synH },
			btn = { x = btnX, y = synY + (synH - btnH) * 0.5, w = btnW, h = btnH },
			descFontSize = if descH < 75 then 16 else 19,
			synFontSize = if big then 15 else 14,
		}
	end

	local compactHead = h < 400
	local btnH = if h < 310 then 38 elseif h >= 450 then 50 else 44
	local btnY = h - btnH - 12
	local icon, title, cond, headEnd
	if compactHead then
		local d = if h < 280 then 44 elseif h < 320 then 56 else 84
		icon = { x = 17, y = 40, w = d, h = d }
		local tx = icon.x + d + 16
		local tw = w - tx - 14
		local drop = (d - 48) / 2
		title = { x = tx, y = icon.y + drop, w = tw, h = 28 }
		cond = { x = tx, y = icon.y + drop + 28, w = tw, h = 20 }
		headEnd = math.max(icon.y + d, cond.y + 20) + 3
	else
		local d = math.clamp(math.floor(0.43 * (h - 206)), 66, 152)
		icon = { x = (w - d) * 0.5, y = 40 + d * 0.11, w = d, h = d }
		local th = if h >= 440 then 38 else 29
		title = { x = 12, y = icon.y + d * 1.15 + 5, w = w - 24, h = th }
		cond = { x = 14, y = title.y + th, w = w - 28, h = 20 }
		headEnd = cond.y + cond.h
	end

	local bodyStart = headEnd + 4
	local bodyAvail = btnY - bodyStart - 14
	local synH = if hasSyn then math.clamp(math.floor(bodyAvail * 0.49), 44, 110)
		else math.clamp(math.floor(bodyAvail * 0.27), 29, 52)
	local synY = btnY - synH - 8
	local descH = synY - bodyStart - 6
	return {
		compactHead = compactHead,
		pillY = 12,
		icon = icon,
		title = title,
		titleSize = if compactHead then (if h >= 320 then 24 else 18) elseif h >= 440 then 26 else 21,
		cond = cond,
		desc = { x = 18, y = bodyStart, w = w - 36, h = descH },
		syn = { x = 14, y = synY, w = w - 28, h = synH },
		btn = { x = 14, y = btnY, w = w - 28, h = btnH },
		descFontSize = if descH < 60 then 14 elseif descH < 75 then 16 else 18,
		synFontSize = if synH < 66 then 13 else 14,
	}
end

return Layout
