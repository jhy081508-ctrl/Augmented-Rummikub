-- Read only the server's completed melds. No draft, selectable rack or drag
-- ghost can leak into this view. The same sheet reopens during the break.
local K = require(script.Parent:WaitForChild("Kit"))
local Art = require(script.Parent:WaitForChild("Art"))
local Review = {}
local c, hex = K.c, Color3.fromHex
local colour = { "빨", "파", "검", "주" }
local nextName = { over = "최종 결과", round_draft = "증강 선택", shop = "상점" }

local function label(parent, x, y, w, h, text, size, tint, align, face, wrap)
	return K.fit(K.text(parent, x, y, w, h, text, size, tint, align, face or "bold", wrap), math.min(12, size))
end

local function name(s, seat)
	local player = s.players[seat]
	return if player then player.name else tostring(seat) .. "번"
end

local function reason(s, catalog)
	local r, win = s.review, s.prismResult
	local first, second = s.results[1], s.results[2]
	if r.kind == "combo" and win then
		local recipe = catalog.comboById[win.id]
		if recipe and recipe.winCondition then
			return "판승 조건 달성   ·   " .. recipe.winCondition
		end
		return "판승 조건 달성   ·   " .. win.text
	end
	if r.kind == "hand" then
		return "손패를 모두 내려놓았습니다"
	end
	local endBy = if r.kind == "passes" then "더미 소진 후 " .. catalog.emptyPassLimit .. "연속 패스" else "시간 종료"
	if not second or first.count ~= second.count then
		return endBy .. "  ·  손패가 " .. first.count .. "장으로 가장 적습니다"
	end
	if first.sum ~= second.sum then
		return string.format("%s  ·  손패 %d장 동률, 합계 %d 대 %d로 승리", endBy, first.count, first.sum, second.sum)
	end
	return endBy .. "  ·  손패 수와 합계가 같아 먼저 시작한 좌석이 승리했습니다"
end

function Review.matchReason(s, catalog)
	local r = s.review
	if not r or not s.winner then return nil end
	if r.matchRule == "rule" then
		return "규칙 지배로 한 판 승리 즉시 우승"
	elseif r.matchRule == "cap" then
		local leader = s.players[s.winner].vp
		for i, p in ipairs(s.players) do
			if i ~= s.winner and p.vp == leader then
				return catalog.maxRounds .. "판 종료  ·  승점 동률, 이번 판 선 순서로 우승"
			end
		end
		return catalog.maxRounds .. "판 종료  ·  최다 승점 " .. leader .. "점"
	end
	return "목표 승점 " .. s.targetVP .. "점 달성"
end

function Review.finalReason(s, catalog)
	local result = Review.matchReason(s, catalog)
	if s.review and s.prismResult and s.prismResult.seat == s.winner then
		local def = catalog.comboById[s.prismResult.id]
		if def and def.winCondition then
			return (result or "최종 우승") .. "  ·  " .. def.name .. "\n" .. def.winCondition
		end
	end
	return result
end

local function summary(s, catalog)
	local first = s.results[1]
	local how = reason(s, catalog)
	local extra = Review.matchReason(s, catalog)
	if first.points == 2 then
		how ..= "  ·  기적의 역전 +2점"
	end
	if extra and s.winner ~= first.seat then
		extra = name(s, s.winner) .. " 우승  ·  " .. extra
	end
	return how, extra
end

-- No grab handles here. Fit whole melds into centred rows and find the
-- largest readable pip size that still leaves the entire table visible.
local function arrange(groups, width, height)
	local best, lo, hi = nil, 3, math.min(78, math.floor(height * 0.64))
	while lo <= hi do
		local step = math.floor((lo + hi) / 2)
		local gap = math.max(6, math.round(step * 0.38))
		local rowH = math.ceil(step * 1.24) + gap
		local row = { width = 0 }
		local rows = { row }
		local fits = true
		for _, group in ipairs(groups) do
			local w = #group.ids * step
			if w > width then fits = false break end
			if row.width > 0 and row.width + gap + w > width then
				row = { width = 0 }
				table.insert(rows, row)
			end
			local start = if row.width == 0 then 0 else row.width + gap
			table.insert(row, { group = group, x = start, width = w })
			row.width = start + w
		end
		if fits and #rows * rowH <= height then
			best = { rows = rows, step = step, gap = gap, row = rowH }
			lo = step + 1
		else
			hi = step - 1
		end
	end
	return best
end

local function surface(p, s, tiles, style, w, h, pieces)
	local base = if style.id == "ivory" then c.felt else hex(style.felt)
	local dark = if style.id == "ivory" then c.feltDark else base:Lerp(hex(style.shadow), 0.6)
	K.grad(p, base:Lerp(hex(style.foil), 0.05), dark, 86)
	if style.stage then
		K.arena(p, style, w, h, "review")
	else
		K.part(p, "cloth", 4, 4, w - 8, h - 8, nil, if style.id == "ivory" then 0.12 else 0.58)
		if not K.part(p, "table", -4, -4, w+8, h+8) then K.stroke(p, hex(style.foil), 2, 0.3) end
		Art.corners(p, style, w, h)
	end
	local newTiles, last = {}, s.lastPlay
	local total = 0
	for _, group in ipairs(s.board) do total += #group.ids end
	label(p, 22, 10, w * 0.44, 26, "최종 보드    " .. #s.board .. "조합  ·  " .. total .. "장", 16, c.white)
	if last and #last.ids > 0 then
		for _, id in ipairs(last.ids) do newTiles[id] = true end
		local txt = "마지막 제출   " .. name(s, last.seat) .. "  ·  " .. #last.ids .. "장"
		label(p, w * 0.46, 10, w * 0.54 - 47, 26, txt, 16, c.gold, "right")
		K.box(p, w - 39, 22, 16, 3, c.gold, 2)
	end
	local b = arrange(s.board, w - 36, h - 56)
	if total == 0 then
		local d = math.min(h * 0.35, 92)
		K.part(p, "sigil", (w - d) * 0.5, h * 0.48 - d * 0.65, d, d, c.gold, 0.53)
		label(p, 20, h * 0.52 + d * 0.35, w - 40, 30, "첫 조합이 놓이기 전에 판이 끝났습니다", 18, c.white, "center")
		return
	end
	if not b then return end
	local step, gap = b.step, math.max(1, math.round(b.step * 0.064))
	local top = 36 + (h - 49 - #b.rows * b.row) / 2
	for i, row in ipairs(b.rows) do
		local y = top + (i - 1) * b.row + b.gap * 0.42
		for _, item in ipairs(row) do
			local g, left = item.group, (w - row.width) * 0.5 + item.x
			for n, id in ipairs(g.ids) do
				local x = left + step * (n - 1) + gap * 0.5
				local binding = g.jokers and (g.jokers[id] or g.jokers[tostring(id)])
				local sub = if binding then "=" .. (colour[binding.c] or "") .. binding.n else nil
				local th = (step - gap) * 1.26
				local tile = K.tile(p, x, y, step-gap, th, tiles[id], nil, false, false, false, sub)
				if pieces then pieces[id] = tile end
				if newTiles[id] then
					K.box(p, x + gap, y + th + 2, step - gap * 3, math.clamp(step/13,3,5), c.gold, 2)
				end
			end
		end
	end
end

function Review.draw(parent, x, y, w, h, s, catalog, tiles, style, pieces)
	local root = K.box(parent, x, y, w, h, nil)
	root.Name = "RoundReview"
	local compact = w < 720
	local win = s.results[1]
	local r = s.review
	local why, extra = summary(s, catalog)
	local recipe = s.prismResult and catalog.comboById[s.prismResult.id]
	local twoLines = compact or (recipe and w < 1040)
	local descH = if twoLines then 42 else 24
	local head = 68 + descH + (if extra then (if compact then 38 else 21) else 0)
	local rows = if compact and #s.results > 2 then 2 else 1
	local columns = math.ceil(#s.results / rows)
	local line = if compact then 63 else 59
	local foot = rows * (line + 6)
	local title = K.panel(root, 0, 0, w, head, nil, nil, 13, "seat")
	local d = math.min(head - 26, if compact then 47 else 74)
	local emblemY = if compact then 8 else (head - d) / 2
	if recipe then
		K.emblem(title, 16, emblemY, d, recipe, c.gold)
	elseif not K.part(title, "trophy", 16, emblemY, d, d) then
		K.sigil(title, 16+d/2, emblemY+d/2, d, c.gold, 0, true)
	end
	local left, right = d + 31, if compact then 12 else 187
	local subtitle = "판 " .. s.round .. "   /   " .. (if s.winner == win.seat then "최종 우승" else "판 승리")
	if recipe then subtitle ..= "  ·  " .. recipe.name end
	local nameWidth = w - left - right
	local player = name(s, r.seat)
	local reviewing = s.phase == "review"
	local caption = if reviewing then "다음" else "지난 판"
	local nextStep = if reviewing then nextName[r.nextPhase] else s.round .. "판"
	local badge = player .. "    +" .. win.points .. "점"
	label(title, left, 7, if compact then nameWidth - 112 else nameWidth, 20, subtitle, 15, c.gold)
	label(title, left, 24, if compact then nameWidth-112 else nameWidth, if compact then 37 else 35, badge,
		if compact then 27 else 29, c.white, nil, "display")
	if compact then
		label(title, w-135, 10, 117, 20, caption, 15, c.sub, "right")
		label(title, w-135, 29, 117, 28, nextStep, 22, c.gold, "right", "display")
	else
		K.box(title, w-169, 17, 1, head-34, c.gold).BackgroundTransparency = 0.62
		label(title, w-164, head/2-25, 147, 21, caption, 16, c.sub, "center")
		label(title, w-164, head/2-4, 147, 30, nextStep, 24, c.gold, "center", "display")
	end
	local reasonLabel = label(title, if compact then 14 else left, 58, if compact then w - 28 else nameWidth,
		descH, why, if compact then 18 else 17, if recipe then hex("FFE3A5") else c.white, nil, "bold", true)
	reasonLabel.Name = "WinningCondition"
	if extra then
		label(title, left, 58 + descH, nameWidth, if compact then 38 else 21, extra, 16, c.gold, nil, "bold", true)
	end
	local top, bh = head + 7, h - head - foot - 14
	local felt = K.box(root, 0, top, w, bh, c.white, 19)
	felt.Name = "FinalBoard"
	surface(felt, s, tiles, style, w, bh, pieces)
	local partW = (w - 8 * (columns - 1)) / columns
	for i, score in ipairs(s.results) do
		local col, row = (i-1)%columns, math.floor((i-1)/columns)
		local p = s.players[score.seat]
		local box = K.panel(root, col*(partW+8), h-foot+6+row*(line+6), partW, line,
			nil, nil, 10, if i == 1 then "seat_live" else "seat")
		label(box, 13, 5, partW-91, 24, i .. "위   " .. p.name, 17, if i == 1 then c.gold else c.white)
		label(box, partW-84, 5, 69, 24, p.vp .. " / " .. s.targetVP .. "점", 16, c.gold, "right")
		label(box, 13, 29, partW-26, 21, "남은 패 " .. score.count .. "장   ·   합계 " .. score.sum,
			15, c.sub)
	end
	return { x = x, y = y+top, w = w, h = bh }
end

return Review
