-- Shared pointer capture and touch-specific controls for the tabletop.
-- Selection always works by tap. In scrolling areas, hold before dragging
-- so a swipe through a crowded table never lifts a tile.
local K = require(script.Parent:WaitForChild("Kit"))
local Wardrobe = require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Wardrobe"))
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
		if ps and ps.frozen and ps.scroll and ps.scroll.Parent then
			ps.scroll.ScrollingEnabled = ps.previousScroll
		end
		return ps
	end
	function api.cancel()
		local old = release()
		if old then
			clear(old)
		end
	end
	local function movedScroll(ps)
		return ps.scroll and (not ps.scroll.Parent or math.abs(ps.scroll.CanvasPosition.Y - ps.scrollY) > 3)
	end
	function api.begin(press, ids, primary, source, scroll)
		if active or not canStart() then
			return
		end
		local touch = press.UserInputType == Enum.UserInputType.Touch
		if not touch and press.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local pos = point(press)
		local canScroll = touch and scroll and scroll.CanvasSize.Y.Offset > scroll.Size.Y.Offset + 2
		local ps = {
			inputObj = press,
			touch = touch,
			ids = ids,
			primaryId = primary,
			sourceGroupIdx = source,
			isGroup = primary == nil,
			startPos = pos,
			lastPos = pos,
			scroll = scroll,
			scrollY = scroll and scroll.CanvasPosition.Y or 0,
			armed = not canScroll,
			dragging = false,
		}
		active = ps
		if canScroll then
			task.delay(0.23, function()
				if active ~= ps then
					return
				end
				if movedScroll(ps) or not canStart() then
					api.cancel()
					return
				end
				ps.armed = true
				ps.previousScroll = scroll.ScrollingEnabled ~= false
				scroll.ScrollingEnabled = false
				ps.frozen = true
			end)
		end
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
			if movedScroll(ps) then
				api.cancel()
				return
			end
			if (pos - ps.startPos).Magnitude <= (if ps.touch then 10 else 6) then
				return
			end
			if not ps.armed then
				api.cancel()
				return
			end
			ps.dragging = true
		end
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
		if event.UserInputState == Enum.UserInputState.Cancel or not canStart() or movedScroll(ps) then
			api.cancel()
			return
		end
		if ps.touch then
			local pos = point(event)
			if ps.dragging then
				drag(ps, pos)
			elseif (pos - ps.startPos).Magnitude > 10 then
				api.cancel()
				return
			end
		end
		release()
		finish(ps)
	end)
	input.WindowFocusReleased:Connect(api.cancel)
	return api
end

-- Keep all four seats visible in one row on a narrow phone.
function Mobile.scores(page, s, width, pad, target, rects, selectSeat, inspect)
	local n = #s.players
	local w = (width - 2 * pad - (n - 1) * 8) / n
	local slim = width >= 1120
	local h = if slim then 52 elseif width < 800 then 96 else 76
	for i, p in ipairs(s.players) do
		local x = pad + (i - 1) * (w + 8)
		local chosen = s.seat ~= i and s.selectedTarget == i
		local playing = s.active == i
		local tint = if chosen then c.danger elseif playing then c.accent else c.edge
		rects[i] = { x = x, y = 6, w = w, h = h }
		local v = K.hit(page, x, 6, w, h, function()
			if s.seat == 0 or s.seat == i or chosen then
				inspect(i)
			else
				selectSeat(i)
			end
		end, 12)
		v.Name = "Seat " .. i
		v.BackgroundColor3 = if playing then c.active else c.base
		v.BackgroundTransparency = 0
		K.stroke(v, tint, if chosen or playing then 2 else 1, 0.08)
		local narrow = w < 208
		local d = if slim then 34 elseif narrow then 31 else 42
		K.badge(v, 9, 8, d, Wardrobe.style(p.wear and p.wear.aura))
		local marker = if p.disconnected
			then "이탈"
			elseif chosen then "표적"
			elseif s.seat == i then "나"
			else p.name
		local label = if marker ~= p.name and not narrow then marker .. " · " .. p.name else p.name
		local tx = d + 15
		if slim then
			local stats = p.count.."장   "..p.gold.."G"
			local effect = if p.returnStamp then "반송" elseif p.guarding or p.shield>0 then "방어" elseif p.reflect>0 then "반사" else ""
			text(v,tx,0,w-tx-139,h,label,16,if chosen then c.danger else c.white,"left","display")
			text(v,w-137,3,82,if effect=="" then 46 else 25,stats,15,c.sub,"center")
			if effect~="" then text(v,w-137,26,82,22,effect,13,c.accent,"center") end
			text(v,w-54,0,46,h,p.vp.."/"..target,17,c.accent,"center","display")
			continue
		end
		text(
			v,
			tx,
			6,
			w - tx - 7,
			if narrow then 32 else 25,
			label,
			16,
			if chosen then c.danger else c.white,
			"left",
			"display"
		)
		local y = if narrow then 42 else 31
		local start = if narrow then 9 else tx
		local effect = if p.returnStamp
			then "반송"
			elseif p.guarding or p.shield > 0 then "방어"
			elseif p.reflect > 0 then "반사"
			else ""
		text(
			v,
			start,
			y,
			w - start - 5,
			24,
			p.count .. "장  " .. p.gold .. "G" .. (if not narrow then "  " .. effect else ""),
			15,
			c.sub
		)
		if narrow then
			local role = if marker == p.name then "" else marker
			text(v, 9, 64, w - 62, 18, role .. " " .. effect, 13, if chosen then c.danger else c.accent)
		end
		text(
			v,
			w - 52,
			h - 29,
			44,
			22,
			p.vp .. "/" .. target,
			15,
			if playing then c.accent else c.sub,
			"right",
			"display"
		)
		local unit = (w - 66 - (target - 1) * 3) / target
		for j = 1, target do
			box(v, 9 + (j - 1) * (unit + 3), h - 12, unit, 6, if j <= p.vp then K.seats[i] else c.edge, 3)
		end
	end
	return 6 + h + 8
end

function Mobile.menu(panel, w, h, s, open, closet, recipes, leave)
	local bw = (w - 58) / 2
	local function cell(column, row, caption, style, fn)
		btn(panel, 22 + (column - 1) * (bw + 14), 86 + (row - 1) * 78, bw, 65, caption, style, fn, 19)
	end
	cell(1, 1, "컬렉션", "primary", function()
		closet(s)
	end)
	cell(2, 1, "감정 표현", "rune", function()
		open("emotes")
	end)
	cell(1, 2, "콜라보 도감", "ability", function()
		recipes()
	end)
	cell(2, 2, "환경 설정", "secondary", function()
		open("settings")
	end)
	cell(1, 3, "플레이 방법", "secondary", function()
		open("help")
	end)
	if s.roomId and s.seat==0 then
		cell(2,3,"관전 종료","secondary",leave)
	elseif s.lab then
		cell(2, 3, "관리자 연습실", "primary", function()
			open("lab")
		end)
	elseif s.seat > 0 and s.phase == "turn" then
		cell(2, 3, "내 증강체", "secondary", function()
			open("skills")
		end)
	end
	local history = s.history or {}
	text(panel, 24, 332, w - 48, 32, "최근 기록", 19, c.accent)
	local list = K.scroll(panel, 23, 378, w - 46, h - 400, math.max(1, #history) * 55, {}, "log")
	if #history == 0 then
		text(list, 0, 0, w - 62, 40, "아직 기록이 없어요", 16, c.dim)
	end
	for i, line in ipairs(history) do
		text(list, 0, (i - 1) * 55, w - 66, 53, line, 16, c.sub, "left", "regular", true)
	end
end

function Mobile.footer(parent, pad, y, width, height, portrait, s, active, selected, check, actions)
	local gap = 8
	local left = pad
	local editW = if portrait then width else math.floor(width * 0.59)
	local unit = (editW - 5 * gap) / 6
	local function item(w, name, color, fn, size)
		btn(parent, left, y, w, height, name, color, fn, size or 16)
		left += w + gap
	end
	item(unit, if selected > 0 then "묶기 " .. selected else "새 조합", "secondary", actions.group)
	item(unit, "쪼개기", "split", actions.split)
	item(unit, "복귀", "quiet", actions.back)
	item(unit, "조커", "quiet", actions.joker)
	item(unit, "되돌리기", "quiet", actions.undo)
	item(unit, if selected > 0 then "선택 해제" else "초기화", "quiet", actions.clear)
	if portrait then
		y += height + 10
		left = pad
	end
	local rest = width + pad - left
	local slot = math.floor((rest - 2 * gap) * 0.30)
	item(slot, "내 능력", "ability", actions.skill, 18)
	local label = if s.retryActive
		then "재시도 종료"
		elseif s.pile > 0 then "패 먹기 · " .. s.pile
		else "패스"
	item(slot, label, "secondary", if active and not s.pendingDrawPick then actions.draw else nil, 17)
	local confirm = if not active
		then "내 차례 대기"
		elseif check.valid then "확정  ·  " .. check.count .. "장"
		else "제출하기"
	item(width + pad - left, confirm, "primary", if active and check.valid then actions.submit else nil, 19)
end

return Mobile
