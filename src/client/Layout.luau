-- Logical sizes use the player's safe area. Landscape opens a side rail, portrait stacks it.
local Layout = {}

function Layout.screen(w, h)
	w, h = math.max(w, 1), math.max(h, 1)
	local ratio = w / h
	local portrait = ratio < 1.06
	local narrow = ratio > 1.94
	local W = if portrait then 680 elseif narrow then 1200 else 1280
	local H = if portrait
		then math.clamp(math.round(W / ratio), 960, 1430)
		elseif narrow then 604
		else math.clamp(math.round(W / ratio), 670, 900)
	return {
		w = W,
		h = H,
		portrait = portrait,
		compact = narrow,
		scale = math.min(w / W, h / H),
		pad = if portrait then 16 else 24,
	}
end

local function groupIds(group)
	return if type(group) == "table" and group.ids then group.ids else group
end

-- Pack complete melds left to right. A 13-tile run never crosses a line.
function Layout.pack(groups, width, preferred)
	local x, y, rowHeight = 0, 0, 0
	local result = {}
	for index, group in ipairs(groups) do
		local ids = groupIds(group)
		local len = math.max(1, #ids)
		local step = math.min(preferred, math.floor((width - 62) / len))
		local w = step * len + 62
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

function Layout.order(hand, placed, tiles, byNumber)
	local result = {}
	for _, id in ipairs(hand) do
		if not placed[id] then
			table.insert(result, id)
		end
	end
	table.sort(result, function(a, b)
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

-- v3.0 draft board check with structured groups, joker bindings, and special meld rules.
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
		if match or not interested then
			table.insert(items, { recipe = recipe, have = have, left = #reqs - have, index = i })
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
		local btnH = 44
		local btnW = math.min(132, math.floor(w * 0.25))
		local btnX = w - btnW - 12
		local btnY = h - btnH - 10
		local synH = 48
		local synY = h - synH - 8
		local synW = btnX - 20
		local iconSize = math.clamp(math.min(68, synY - 18), 44, 68)
		local tx = iconSize + 22
		local descY = 58
		local descH = math.max(30, synY - descY - 6)
		return {
			compactHead = true,
			icon = { x = 12, y = 12, w = iconSize, h = iconSize },
			title = { x = tx, y = 32, w = math.max(60, w - tx - 14), h = 24 },
			cond = { x = tx + 104, y = 10, w = math.max(40, w - tx - 178), h = 20 },
			desc = { x = tx, y = descY, w = math.max(60, w - tx - 14), h = descH },
			syn = { x = 12, y = synY, w = math.max(60, synW), h = synH },
			btn = { x = btnX, y = btnY, w = btnW, h = btnH },
			descFontSize = if descH < 44 then 11 else 12,
			synFontSize = 10,
		}
	end

	local compactHead = (h < 395 or w < 325)
	local topEnd = 34
	local btnH = if h < 310 then 38 else 44
	local btnY = h - btnH - 8
	local icon, title, cond, headEnd

	if compactHead then
		local iconSize = math.clamp(if h < 280 then 44 else 52, 42, 54)
		icon = { x = 12, y = topEnd + 2, w = iconSize, h = iconSize }
		local tx = icon.x + iconSize + 10
		local tw = math.max(80, w - tx - 12)
		title = { x = tx, y = topEnd + 2, w = tw, h = 24 }
		cond = { x = tx, y = topEnd + 26, w = tw, h = math.max(18, iconSize - 24) }
		headEnd = math.max(icon.y + icon.h, cond.y + cond.h)
	else
		local iconSize = math.clamp(math.floor(h - 335), 54, 68)
		icon = { x = math.floor((w - iconSize) * 0.5), y = topEnd + 4, w = iconSize, h = iconSize }
		title = { x = 12, y = icon.y + iconSize + 4, w = w - 24, h = 28 }
		cond = { x = 14, y = title.y + 28, w = w - 28, h = 20 }
		headEnd = cond.y + cond.h
	end

	local bodyStart = headEnd + 4
	local bodyAvail = math.max(40, btnY - bodyStart - 12)
	local synH
	if hasSyn then
		synH = math.clamp(math.floor(bodyAvail * 0.44), 52, 96)
	else
		synH = math.clamp(math.floor(bodyAvail * 0.24), 34, 48)
	end
	local synY = btnY - synH - 6
	local descH = math.max(36, synY - bodyStart - 6)

	return {
		compactHead = compactHead,
		icon = icon,
		title = title,
		cond = cond,
		desc = { x = 14, y = bodyStart, w = w - 28, h = descH },
		syn = { x = 12, y = synY, w = w - 24, h = synH },
		btn = { x = 14, y = btnY, w = w - 28, h = btnH },
		descFontSize = if descH < 64 then 11 elseif descH < 84 then 12 else 13,
		synFontSize = if synH < 76 then 10 else 11,
	}
end

return Layout
