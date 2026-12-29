-- Pointer capture, the seats, the top row and the touch controls of the tabletop.
-- The rack and felt are fixed surfaces. Capture one pointer until release.
local K = require(script.Parent:WaitForChild("Kit"))
local Art = require(script.Parent:WaitForChild("Art"))
local Wardrobe = require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Wardrobe"))
local C = require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Catalog"))
local Ink = require(script.Parent:WaitForChild("Ink"))
local Mobile = {}
local c, box, text, btn = K.c, K.box, K.text, K.button
local function point(input)
	return Vector2.new(input.Position.X, input.Position.Y)
end

function Mobile.bind(input, canStart, drag, finish, clear)
	local active = nil
	local api = {}
	local function release()
		local ps = active
		active = nil
		return ps
	end
	function api.cancel()
		local old = release()
		if old then
			clear(old)
		end
	end
	function api.begin(press, ids, primary, source)
		if active or not canStart() then
			return
		end
		local touch = press.UserInputType == Enum.UserInputType.Touch
		if not touch and press.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local pos = point(press)
		local ps = {
			inputObj = press,
			touch = touch,
			ids = ids,
			primaryId = primary,
			sourceGroupIdx = source,
			isGroup = primary == nil,
			startPos = pos,
			lastPos = pos,
			dragging = false,
		}
		active = ps
	end
	input.InputChanged:Connect(function(event)
		local ps = active
		if not ps then
			return
		end
		if ps.touch then
			if event ~= ps.inputObj then
				return
			end
		elseif event.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		if not canStart() or event.UserInputState == Enum.UserInputState.Cancel then
			api.cancel()
			return
		end
		local pos = point(event)
		if not ps.dragging then
			if (pos-ps.startPos).Magnitude <= (if ps.touch then 7 else 5) then return end
			ps.dragging = true
		end
		ps.lastPos=pos
		drag(ps, pos)
	end)
	input.InputEnded:Connect(function(event)
		local ps = active
		if not ps then
			return
		end
		if ps.touch then
			if event ~= ps.inputObj then
				return
			end
		elseif event.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if event.UserInputState == Enum.UserInputState.Cancel or not canStart() then
			api.cancel()
			return
		end
		-- A quick flick can end before a move event. MouseButton1 has stale
		-- coordinates on some clients, so use MouseMovement for mouse drops.
		if ps.touch then
			local pos=point(event)
			if (pos-ps.startPos).Magnitude>7 then ps.dragging=true end
			if ps.dragging then drag(ps,pos) end
		end
		release()
		finish(ps)
	end)
	input.WindowFocusReleased:Connect(api.cancel)
	return api
end

local hex = Color3.fromHex

-- One seat: portrait, name, tiles left, gold and the race to the target score.
function Mobile.seat(page, s, i, x, y, w, h, target, selectSeat, inspect)
	local p = s.players[i]
	local mine = s.seat == i
	local chosen = not mine and s.phase == "turn" and s.selectedTarget == i
	local playing = s.phase == "turn" and s.active == i
	local v = K.hit(page, x, y, w, h, function()
		if s.phase ~= "turn" or s.seat == 0 or mine or chosen then
			inspect(i)
		else
			selectSeat(i)
		end
	end, 15)
	v.Name = "Seat " .. i
	v.BackgroundTransparency = 0
	if not K.dress(v, if playing then "seat_live" elseif mine then "seat_mine" else "seat", w, h) then
		if playing then
			K.grad(v, hex("7B5726"), hex("2B1A0A"))
		elseif mine then
			K.grad(v, hex("2C4459"), hex("111E2A"))
		else
			K.grad(v, hex("2B323F"), hex("12151C"))
		end
		K.stroke(v, c.edge, 1.5, 0.4)
	end
	if chosen then K.halo(v, w, h, c.mark) end
	-- A landscape phone leaves one thin row: the badge takes its full height,
	-- the tag hangs on the badge and the pips sit under the words.
	local slim = h < 74
	local d = math.min(h - (if slim then 15 else 28), w * 0.3, 46)
	K.badge(v, 6, if slim then (h - d) / 2 - 2 else 5, d, Wardrobe.style(p.wear and p.wear.aura))
	local tx = d + 12
	K.outline(K.fit(text(v, tx, if slim then 2 else 3, w - tx - 6, if slim then 19 else 24, p.name, if slim then 15 else 16, c.white, "left", "bold"), 10), c.deep, 1.5)
	local low = s.phase == "turn" and p.count <= 3
	local line = if slim then 19 else 25
	local marked = p.clockMark ~= nil
	local short = playing and (s.turnDuration or C.turnSeconds) < C.turnSeconds
	local info = if marked then (if p.clockMark == 0 then "봉인" else p.clockMark .. "초")
		elseif short then "단축" elseif p.clockGuard then "보호" else p.gold .. "G"
	local half = math.floor((w - tx - 9) * 0.57)
	K.outline(K.fit(text(v, tx, line, half, 22, p.count .. "장", 18, if low then hex("F2CF82") else c.white, "left", "display"), 12), c.deep, 1.5)
	K.outline(K.fit(text(v, tx + half, line, w - tx - half - 8, 22, info, if w < 132 then 13 else 15, if marked or short then c.danger else c.accent, "right", "bold"), 9), c.deep, 1.5)
	local gain
	if s.phase ~= "turn" then
		for _, r in ipairs(s.results or {}) do
			if r.seat == i and (r.points or 0) > 0 then gain = "+" .. r.points .. "점" end
		end
	end
	local tag = if p.disconnected then "이탈"
		elseif gain then gain
		elseif s.phase ~= "turn" then (if p.ready then "준비" else nil)
		elseif chosen then "표적"
		elseif p.returnStamp then "반송"
		elseif p.guarding or p.shield > 0 then "방어"
		elseif p.reflect > 0 then "반사"
		elseif low then "위험"
		elseif mine then "나"
		else nil
	if tag then
		local tint = if chosen or low or p.disconnected then c.flag elseif mine then c.leaf else c.ink
		if slim then
			K.tag(v, 2, h - 21, d + 9, 18, tag, tint, 12).ZIndex = 4
		else
			K.tag(v, w - 53, h - 24, 48, 20, tag, tint, 13).ZIndex = 4
		end
	end
	local from = if slim then tx else 7
	local unit = (w - from - 7 - (if tag and not slim then 48 else 0) - (target - 1) * 2) / target
	for j = 1, target do
		local won = j <= p.vp
		local px = from + (j - 1) * (unit + 2)
		if not K.part(v, if won then "pip_on" else "pip_off", px - 1, h - (if slim then 17 else 21), unit + 2, if slim then 12 else 16) then
			box(v, px, h - 15, unit, if slim then 7 else 9, if won then c.accent else c.deep, 5).BackgroundTransparency = if won then 0 else 0.35
		end
	end
	return { x = x, y = y, w = w, h = h }
end

-- These conditions are derived from the current public build on each
-- snapshot. Rejoining, changing seats or replacing an ingredient cannot
-- leave a stale warning. Growth recipes enter combos only after awakening.
local function warningRow(page, s, seat, rect, inspect)
	local conditions = {}
	for _, id in ipairs(s.players[seat].combos or {}) do
		local recipe = C.comboById[id]
		if recipe and recipe.warning then table.insert(conditions, recipe.warning) end
	end
	if #conditions == 0 then return 0 end
	local own, narrow = s.seat == seat, rect.w < 220
	local ink = hex(if own then "3D2C12" else "481621")
	local accent = hex(if own then "FFD276" else "FF7772")
	local caption = hex(if own then "FFF3CB" else "FFF0DF")
	local h = (if narrow then 17 else 4) + 18 * #conditions + 3
	local w = rect.w
	local panel = K.hit(page, rect.x, rect.y + rect.h + 3, w, h, function() inspect(seat) end, 6)
	panel.Name = "WinCondition " .. seat
	panel.BackgroundColor3, panel.BackgroundTransparency = ink, 0.04
	K.stroke(panel, accent, 1, 0.36)
	local markW = if narrow then w else 72
	local markY = if narrow then 1 else (h - 16) / 2
	local tag = if own then "내 판승 조건" else "WARNING"
	local title = K.fit(text(panel, 3, markY, markW - 6, 16, tag, 13, accent, "center", "bold"), 10)
	title.Name = "Signal"
	if not narrow then
		box(panel, markW, 5, 1, h - 10, accent).BackgroundTransparency = 0.48
	end
	local left, top = if narrow then 3 else markW + 4, if narrow then 17 else 3
	for j, condition in ipairs(conditions) do
		local line = K.fit(text(panel, left, top + 18 * (j - 1), w - left - 3, 18, condition,
			if narrow then 14 else 15, caption, "center", "bold"), 9)
		line.Name = "Goal " .. j
	end
	return h + 3
end

function Mobile.scores(page, s, x, y, width, h, target, rects, selectSeat, inspect)
	local n = #s.players
	local w = (width - (n - 1) * 7) / n
	local extra = 0
	local show = s.phase == "turn" or s.phase == "round_draft" or s.phase == "shop"
	for i = 1, n do
		rects[i] = Mobile.seat(page, s, i, x + (i - 1) * (w + 7), y, w, h, target, selectSeat, inspect)
		if show then extra = math.max(extra, warningRow(page, s, i, rects[i], inspect)) end
	end
	return y + h + 9 + extra, extra
end

-- The whole top row is ours except the corner under the Roblox buttons.
-- Wide screens put the seats, the clock and the keys on that one line.
-- o: title, sub, mine, lobby, target, rects, actions
function Mobile.header(page, s, layout, o)
	local W, P, row = layout.w, layout.pad, layout.row
	local left = math.max(P, layout.corner + 4)
	local h = row - 8
	local many = #o.actions > 2
	local bw = if many then 60 else math.max(62, h)
	local gap = if many then 5 else 7
	local x = W - P + gap
	for i = #o.actions, 1, -1 do
		local a = o.actions[i]
		x -= bw + gap
		K.iconButton(page, x, 4, bw, h, a.art, a.label, if a.style == "secondary" then "nav" else a.style, a.fn, if many then 13 else 14, nil, if o.lobby then Ink.cap else nil)
	end
	x -= gap
	layout.inline, layout.warningHeight = false, 0
	if o.lobby then return nil end
	local room = x - left
	local n = #s.players
	local pw = math.clamp(room * 0.24, 158, 236)
	-- A seat below this width can no longer show its name, tiles and gold.
	layout.inline = not layout.portrait and n > 0 and (room - pw - n * 7) / n >= 104
	if layout.inline then
		local _, extra = Mobile.scores(page, s, left, 4, room - pw - 7, h + 1, o.target, o.rects, o.selectSeat, o.inspect)
		layout.warningHeight = extra
		left += room - pw
	else
		pw = room
	end
	local pill = K.panel(page, left, 4, pw, h, if o.mine then hex("2F6A4C") else hex("2B323F"), if o.mine then hex("103224") else hex("12151C"), 16, if o.mine then "seat_turn" else "seat")
	local small = not layout.portrait
	local tw = if small then 66 else 92
	local label = text(pill, 13, 3, pw - tw - 18, (h - 14) * 0.52, o.title, if small then 18 else 23, c.white, "left", "display")
	K.outline(K.fit(label, 11), c.deep, 1.8)
	local sub = text(pill, 13, 2 + (h - 14) * 0.52, pw - tw - 18, (h - 14) * 0.37, o.sub or "", if small then 13 else 15, c.sub, "left", "bold")
	K.fit(sub, 9)
	local timer = text(pill, pw - tw - 5, 1, tw, h - 13, "", if small then 27 else 34, c.accent, "center", "display")
	K.outline(timer, c.deep, 2.2)
	local bar = K.gauge(pill, 11, h - 15, pw - 22, 9, c.accent)
	return { timer = timer, sub = sub, bar = bar, width = pw - 22 }
end

function Mobile.menu(panel, w, h, s, open, closet, recipes, leave)
	local bw = (w - 58) / 2
	local function cell(column, row, icon, caption, style, fn)
		K.iconButton(panel, 22 + (column - 1) * (bw + 14), 82 + (row - 1) * 78, bw, 68, icon, caption, style, fn, 19, true)
	end
	cell(1, 1, 45, "꾸미기", "secondary", function()
		closet(s)
	end)
	cell(2, 1, function(p, x, y, d) return K.sticker(p, 9, x, y, d) end, "감정 표현", "secondary", function()
		open("emotes")
	end)
	cell(1, 2, 39, "콜라보 도감", "secondary", function()
		recipes()
	end)
	cell(2, 2, 26, "환경 설정", "secondary", function()
		open("settings")
	end)
	cell(1, 3, 68, "플레이 방법", "secondary", function()
		open("help")
	end)
	if s.soloBots then
		cell(2, 3, 30, "봇전 종료", "red", function() open("exitBots") end)
	elseif s.roomId and s.seat==0 then
		cell(2,3,30,"관전 종료","red",leave)
	elseif s.lab or (s.phase == "lobby" and s.profile and s.profile.admin) then
		cell(2, 3, 35, "관리자 연습실", "secondary", function()
			open("lab")
		end)
	elseif s.seat > 0 and s.phase == "turn" then
		cell(2, 3, 10, "내 증강체", "secondary", function()
			open("skills")
		end)
	end
	if s.phase == "lobby" then return end
	local history = s.history or {}
	text(panel, 24, 318, w - 48, 32, "최근 기록", 19, c.accent)
	local list = K.scroll(panel, 23, 356, w - 46, h - 372, math.max(1, #history) * 55, {}, "log")
	if #history == 0 then
		text(list, 0, 0, w - 62, 40, "아직 기록이 없어요", 16, c.dim)
	end
	for i, line in ipairs(history) do
		text(list, 0, (i - 1) * 55, w - 66, 53, line, 16, c.sub, "left", "regular", true)
	end
end

-- Only the edits that work right now are shown, so there is no wall of grey keys.
function Mobile.tools(parent, x, y, width, h, selected, actions, info)
	local keys = {}
	local function add(label, style, fn, weight)
		if fn then table.insert(keys, { label, style, fn, weight or 1 }) end
	end
	if selected > 0 then
		add("새 묶음 " .. selected, "primary", actions.group, 1.35)
		add("쪼개기", "secondary", actions.split)
		add("손패로", "secondary", actions.back)
		add("조커 바꾸기", "secondary", actions.joker, 1.15)
		add("선택 해제", "quiet", actions.clear)
	else
		add("선택 반납 " .. actions.returns, "primary", actions.giveBack, 1.3)
		add("되돌리기", "secondary", actions.undo)
		add("처음부터", "quiet", actions.clear)
	end
	local total = 0
	for _, k in ipairs(keys) do total += k[4] end
	local unit = math.min(132, (width - 7 * math.max(0, #keys - 1)) / math.max(1, total))
	local at = x
	for _, k in ipairs(keys) do
		local w = unit * k[4]
		btn(parent, at, y, w, h, k[1], k[2], k[3], 17)
		at += w + 7
	end
	local rest = x + width - at
	if selected == 0 and rest > 90 and info ~= "" then
		K.outline(K.fit(text(parent, at + 4, y, rest - 8, h - 4, info, 16, c.accent, if #keys == 0 then "center" else "right", "bold"), 11), c.deep, 1.6)
	end
end

-- Portrait keeps the three big decisions under the thumbs. Landscape stacks
-- them at the right edge, so the table gets every remaining pixel.
function Mobile.actions(parent, x, y, width, h, portrait, s, active, check, o)
	local skillArt, eatArt = 10, 12
	local drawing = active and not s.pendingDrawPick
	local eat = if s.retryActive then "재시도 끝" elseif o.armed then "진짜 먹기?" elseif s.pile > 0 then "패 먹기" else "패스"
	local ready = active and check.valid
	local go = if ready then check.count .. "장 내기"
		elseif active then "조합을 만들어요"
		elseif check.valid and check.count > 0 then "준비 완료  " .. check.count .. "장"
		else "상대 차례"
	local skill, confirm, draw
	if portrait then
		local a, b = math.floor(width * 0.24), math.floor(width * 0.25)
		local cw = width - a - b - 16
		skill = K.iconButton(parent, x, y, a, h, skillArt, "내 능력", "ability", o.skill, 16)
		draw = K.iconButton(parent, x + a + 8, y, b, h, eatArt, eat, if o.armed then "red" else "secondary", if drawing then o.draw else nil, 16)
		confirm = btn(parent, x + a + b + 16, y, cw, h, go, "go", if ready then o.submit else nil, if ready then 27 else 19)
	else
		local small = math.floor((h - 16) * 0.29)
		local big = h - 2 * small - 16
		skill = K.iconButton(parent, x, y, width, small, skillArt, "내 능력", "ability", o.skill, 19, true)
		draw = K.iconButton(parent, x, y + small + 8, width, small, eatArt, eat, if o.armed then "red" else "secondary", if drawing then o.draw else nil, 19, true)
		confirm = btn(parent, x, y + 2 * small + 16, width, big, go, "go", if ready then o.submit else nil, if ready then 28 else 18)
	end
	if ready then K.pulse(confirm, 1.018, 0.9) end
	if o.usable > 0 then
		K.dot(skill, skill.Size.X.Offset - 12, 8, tostring(o.usable))
	end
	if s.pile > 0 and not s.retryActive then
		K.dot(draw, draw.Size.X.Offset - 15, 8, tostring(s.pile), "blue")
	end
end

return Mobile
