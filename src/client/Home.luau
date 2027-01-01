-- The lobby, laid out like a poster: the register of open rooms on one side,
-- the tabletop illustration on the other and the title at its feet.
local K = require(script.Parent:WaitForChild("Kit"))
local Art = require(script.Parent:WaitForChild("Art"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Layout = require(script.Parent:WaitForChild("Layout"))
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Chaos")
local C = require(shared:WaitForChild("Catalog"))
local Wardrobe = require(shared:WaitForChild("Wardrobe"))
local Ink = require(script.Parent:WaitForChild("Ink"))
local c, box, text, btn = Ink.c, K.box, K.text, Ink.button
local hex = Color3.fromHex
local Home = {}

local function fade(v, tint, rotation, stops)
	local shade = box(v, 0, 0, 1, 1, tint)
	shade.Size = UDim2.fromScale(1, 1)
	shade.ZIndex = 3
	local keys = {}
	for _, stop in ipairs(stops) do
		table.insert(keys, NumberSequenceKeypoint.new(stop[1], stop[2]))
	end
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new(keys)
	g.Parent = shade
	return shade
end

-- Fixed UI geometry shared by the title and its illustration. The drawing
-- follows the unoccupied space and never changes a control's bounds.
local function bounds(layout)
	local W, H, P = layout.w, layout.h, layout.pad
	if layout.portrait then
		local h = math.clamp(math.floor(H * 0.5), 440, 640)
		local top = H - h - P
		local mw = math.min(W * 0.62, (top - 10 - H * 0.335) * 512 / 252, 420)
		return top, W - 2 * P, h, W / 2, top - mw * 252 / 512 - 10, mw
	end
	local top = layout.row + 2
	local w = math.clamp(math.floor(W * 0.47), 480, 660)
	local free = W - P - w
	local mw = math.min(free * 0.6, (H - top) * 0.72, 460)
	return top, w, H - top - P, P + w + free / 2, H - mw * 252 / 512 - 20, mw
end

-- The original print has a blank right quarter. The texture includes only
-- the illustrated region and its gutter, at the same aspect as the source.
local function tablePrint(canvas, img, layout)
	local _, _, _, center, titleY = bounds(layout)
	local free = 2 * (layout.w - center)
	local top = layout.row * (if layout.portrait then 0.91 else 0.64)
	local height = math.min(free * 0.83, (titleY - top) / 0.825)
	local width = height * Art.inkTable
	local y = top + math.max(0, titleY - top - height * 0.825) / 2
	-- The artwork is on the full glass, the title is inside DeviceSafeInsets.
	-- Project both axes with the same scale so the print cannot stretch.
	local glass = layout.glass
	local sx, sy = layout.scale / glass.w, layout.scale / glass.h
	img.Position = UDim2.fromScale(glass.x / glass.w + (center - width * 0.48) * sx, glass.y / glass.h + y * sy)
	img.Size = UDim2.fromScale(width * sx, height * sy)
	img.ScaleType = Enum.ScaleType.Stretch
	local wash = Instance.new("UIGradient")
	wash.Rotation = 90
	wash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.10, 0.04),
		NumberSequenceKeypoint.new(0.18, 0), NumberSequenceKeypoint.new(0.775, 0),
		NumberSequenceKeypoint.new(0.84, 0.40), NumberSequenceKeypoint.new(0.94, 0.95),
		NumberSequenceKeypoint.new(1, 1),
	})
	wash.Parent = img
	local edge = fade(canvas, c.deep, 0, { { 0, 0 }, { 0.09, 1 }, { 0.85, 1 }, { 1, 0 } })
	edge.Position, edge.Size = img.Position, img.Size
end

-- Full-bleed picture behind the page. It darkens only where the register and the title stand.
function Home.scene(canvas, layout)
	canvas.BackgroundColor3 = c.deep
	local img = Art.rooftop(canvas, 0, 0, 1, 1)
	if not img then return end
	img.ZIndex = 2
	if Art.inkTable then return tablePrint(canvas, img, layout) end
	if layout.portrait then
		-- A wider frame than the screen: its right part holds the cat, the moon and the tiles.
		-- Below the cat the picture sinks into the dark, where the title stands.
		img.Position = UDim2.fromScale(-0.36, 0)
		img.Size = UDim2.fromScale(1.36, 0.62)
		local melt = Instance.new("UIGradient")
		melt.Rotation = 90
		melt.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(0.66, 0.66),
			NumberSequenceKeypoint.new(0.86, 0.93),
			NumberSequenceKeypoint.new(1, 1),
		})
		melt.Parent = img
		return
	end
	img.Size = UDim2.fromScale(1, 1)
	fade(canvas, c.deep, 0, { { 0, 0.1 }, { 0.41, 0.28 }, { 0.62, 1 }, { 1, 1 } })
	fade(canvas, c.deep, 90, { { 0, 0.6 }, { 0.15, 1 }, { 0.54, 1 }, { 0.78, 0.32 }, { 1, 0.04 } })
end

-- Tables with a free seat come first, the fullest on top. Running matches can be watched.
local function rank(room)
	return if room.playing then 2 elseif room.count >= C.seats then 3 else 1
end

local function sorted(rooms)
	local list = table.clone(rooms)
	table.sort(list, function(a, b)
		local x, y = rank(a), rank(b)
		if x ~= y then return x < y end
		if a.count ~= b.count then return a.count > b.count end
		return a.id < b.id
	end)
	return list
end

-- send(op, args) talks to the server, refresh() redraws the page.
function Home.new(send, refresh, openProfile)
	local api = {}
	local hints = false

	local function create()
		Audio.play("click")
		send("roomCreate", { hints = hints })
	end

	local function enter(room)
		Audio.play("click")
		send("roomJoin", { id = room.id, watch = room.playing == true })
	end

	local function title(page, cx, y, w)
		local h = w * 252 / 512
		local mark = Art.wordmark(page, cx - w / 2, y, w)
		if not mark then
			mark = box(page, cx - w / 2, y, w, h, nil)
			for i, word in ipairs({ "RUMMY", "CHAOS" }) do
				local ink = text(mark, 0, (i - 1) * h * 0.46, w, h * 0.54, word, math.floor(h * 0.44), if i == 1 then c.paper else c.vermilion, "center", "display")
				K.fit(ink, 14)
			end
		end
	end

	-- The panel's heading with a brass count right behind it.
	local function heading(dock, caption, count)
		local w = Layout.span(caption, 26)
		text(dock, 24, 12, w + 8, 38, caption, 26, c.white, "left", "display")
		text(dock, 24 + w + 12, 12, 60, 38, count, 26, c.gold, "left", "display")
	end

	-- One table: how full it is, whose it is, what is played, and the way in.
	local function roomRow(list, room, y, w, h)
		local state = rank(room)
		local open = state == 1
		local row = Ink.row(list, y, w, h, open)
		local d = h - 18
		local medal = Ink.medal(row, d, open)
		text(medal, 0, 0, d, d, room.count .. "/" .. C.seats, math.floor(d * 0.35), if open then c.gold else c.sub, "center", "display")
		local bw = 118
		local x = d + 28
		local rest = w - x - bw - 20
		K.fit(text(row, x, h / 2 - 29, rest, 30, room.host .. "의 방", 21, c.white, "left", "bold"), 12)
		local facts = { if open then (C.seats - room.count) .. "자리 남음" elseif state == 2 then "게임 중" else "꽉 찬 방" }
		table.insert(facts, if room.testMode then "2점 내기" else "3점 내기")
		if (room.botCount or 0) > 0 then table.insert(facts, "봇 " .. room.botCount) end
		if room.hints then table.insert(facts, "추천 조합") end
		K.fit(text(row, x, h / 2 + 2, rest, 23, table.concat(facts, "  ·  "), 15, if open then c.gold else c.sub, "left", "bold"), 10)
		btn(row, w - bw - 11, (h - 52) / 2, bw, 54, if state == 3 then "꽉 찼어요" elseif state == 2 then "관전" else "입장", "secondary", if state == 3 then nil else function()
			enter(room)
		end, if state == 3 then 17 else 21)
	end

	local function register(page, s, x, y, w, h, o)
		local rooms = sorted(s.rooms)
		local dock = Ink.panel(page, x, y, w, h)
		heading(dock, "열린 방", tostring(#rooms))
		if openProfile and s.profile and not s.error then
			local profile = s.profile
			local size = math.clamp(w*0.27, 122, 160)
			local link = K.hit(dock, w-68, 5, 49, 46, function() openProfile(s) end, 10)
			link.Name = "MyProfile"
			K.badge(link, 5, 4, 38, Wardrobe.style(profile.wear and profile.wear.aura))
			local function pass() openProfile(s, "season") end
			K.wallet(dock, w-76-size, 8, size, 39, profile, function() openProfile(s, "coins") end)
			local ready = profile.season and profile.season.ready > 0
			btn(dock, w-188-size, 8, 104, 42, if ready then "보상 받기" else "패스 · 쿠폰", if ready then "primary" else "quiet", pass, 15)
		else
			local note = s.error or (if #rooms > 0 then "빈자리가 있는 방부터 보여요" else "")
			K.fit(text(dock, 190, 14, w - 214, 36, note, 15, if s.error then c.danger else c.sub, "right", "bold"), 10)
		end
		box(dock, 22, 55, w - 44, 1, c.gold).BackgroundTransparency = 0.78

		local foot = 92
		local iw, ih = w - 32, h - 64 - foot - 28
		local step = 80
		local list = K.scroll(dock, 16, 64, iw, ih, #rooms * step, o.positions, "rooms")
		list.ScrollBarImageColor3 = c.gold
		local free = if #rooms * step > ih then 10 else 0
		for i, room in ipairs(rooms) do
			roomRow(list, room, (i - 1) * step, iw - free, step - 8)
		end
		if #rooms == 0 then
			local d = math.clamp(ih - 84, 0, 132)
			local top = (ih - d - 66) / 2
			if d >= 64 then Art.part(list, "trio", (iw - d) / 2, top + d * 0.27, d, d * 96 / 208, c.gold, 0.14) end
			K.fit(text(list, 10, top + d + 4, iw - 20, 32, "아직 열린 방이 없어요", 22, c.white, "center", "display"), 13)
			K.fit(text(list, 10, top + d + 36, iw - 20, 26, "방을 만들면 다른 사람에게 바로 보여요", 15, c.sub, "center", "bold"), 10)
		end

		-- Only the unused space at the bottom of a short list gets a watermark.
		local spare = ih - #rooms * step
		if #rooms > 0 and spare >= 78 then
			local mark = math.min(190, (spare - 24) * 208 / 96)
			Art.part(list, "trio", (iw - mark) / 2, ih - spare / 2 - mark * 48 / 208, mark, mark * 96 / 208, c.gold, 0.68)
		end
		-- The two ways in share the foot of the register.
		local by = h - foot - 18
		local side = math.floor((w - 48) * 0.36)
		local big = w - 48 - side - 8
		btn(dock, 24, by, big, foot, "바로 플레이", "play", function()
			local best = rooms[1]
			if best and rank(best) == 1 then enter(best) else create() end
		end, 34)
		btn(dock, 32 + big, by, side, 50, "방 만들기", "primary", create, 21)
		btn(dock, 32 + big, by + 54, side, foot - 54, if hints then "추천 조합  켬" else "추천 조합  끔", if hints then "on" else "quiet", function()
			hints = not hints
			refresh()
		end, 15)
	end

	local function waiting(page, s, x, y, w, h, o)
		local dock = Ink.panel(page, x, y, w, h)
		heading(dock, "대기실", s.count .. "/" .. C.seats)
		if s.error then
			K.fit(text(dock, 196, 14, w - 344, 36, s.error, 14, c.danger, "right", "bold"), 9)
		elseif s.profile and openProfile then
			local span = math.min(165, w - 336)
			K.wallet(dock, w - 154 - span, 10, span, 39, s.profile, function() openProfile(s, "coins") end)
		end
		btn(dock, w - 142, 9, 122, 44, "방 나가기", "secondary", function() send("roomLeave") end, 16)
		box(dock, 22, 59, w - 44, 1, c.gold).BackgroundTransparency = 0.78

		local host = s.seat == 1
		local by = h - 142
		local cw = (w - 40 - 10) / 2
		local ch = math.min(190, (by - 68 - 10 - 8) / 2)
		local top = 68 + (by - 78 - 2 * ch - 10) / 2
		for i = 1, C.seats do
			local p = s.players[i]
			local taken = i <= s.count
			local cx, cy = 20 + (i - 1) % 2 * (cw + 10), top + math.floor((i - 1) / 2) * (ch + 10)
			local card = Ink.seat(dock, cx, cy, cw, ch, taken, taken and i == s.seat)
			o.rects[i] = { x = x + cx, y = y + cy, w = cw, h = ch }
			local role = if i == 1 then "방장" elseif i == s.seat then "나" else "참가 완료"
			if not taken and host and i == s.count + 1 then
				local bh = math.min(60, ch - 10)
				btn(card, 8, (ch - bh) / 2, cw - 16, bh, "＋ 봇 추가", "secondary", function()
					send("addBot", { size = s.count })
				end, 19)
			elseif taken and p.bot then
				local d = math.min(ch - 12, 66)
				local tall = ch >= 126
				local left = if tall then 8 elseif cw >= 212 then d + 12 else 6
				local rw = if host and not tall then 74 else 6
				if tall or left > 6 then
					K.sticker(card, p.botIcon or 9, if tall then (cw - 52) / 2 else 6, if tall then 4 else (ch - d) / 2, if tall then 52 else d)
				end
				if not tall and p.botName then
					K.fit(text(card, left, ch/2-24, cw-left-rw, 26, p.botName, 19, c.white, "center", "bold"), 10)
					K.fit(text(card, left, ch/2+2, cw-left-rw, 20, "봇", 14, c.gold, "center", "bold"), 10)
				else
					K.fit(text(card, left, if tall then 54 else 0, cw - left - rw, if tall then 25 else ch, p.name, 19, c.gold, "center", "bold"), 10)
				end
				if host then
					local bw, bh = if tall then math.min(124, cw - 12) else 64, math.min(44, ch - 8)
					btn(card, if tall then (cw - bw) / 2 else cw - bw - 6, if tall then ch - bh - 4 else (ch - bh) / 2, bw, bh, "빼기", "secondary", function()
						send("removeBot", { botId = p.botId })
					end, 16)
				end
			elseif not taken then
				K.fit(text(card, 10, 0, cw - 20, ch, "빈자리", 17, c.sub, "center", "bold"), 11)
			elseif ch >= 124 then
				-- Room for a portrait: the badge stands above the name.
				local d = math.min(ch - 72, 96)
				local at = (ch - d - 54) / 2
				K.badge(card, (cw - d) / 2, at, d, Wardrobe.style(p.wear and p.wear.aura))
				K.fit(text(card, 12, at + d + 4, cw - 24, 26, p.name, 19, c.white, "center", "bold"), 11)
				text(card, 12, at + d + 29, cw - 24, 20, role, 14, if i == 1 then c.gold else c.white, "center")
			else
				local d = math.min(ch - 14, 60)
				K.badge(card, 10, (ch - d) / 2, d, Wardrobe.style(p.wear and p.wear.aura))
				K.fit(text(card, d + 20, ch / 2 - 25, cw - d - 30, 26, p.name, 18, c.white, "left", "bold"), 11)
				text(card, d + 20, ch / 2 + 1, cw - d - 30, 20, role, 14, if i == 1 then c.gold else c.white)
			end
			if i == s.seat and taken and openProfile then
				local hit = K.hit(card, 0, 0, cw, ch, function() openProfile(s) end, 8)
				hit.Name = "MyProfile"
			end
		end

		btn(dock, 20, by, cw, 48, if s.hints then "추천 조합  켬" else "추천 조합  끔", if s.hints then "selected" else "secondary", if host then function()
			send("setHints", { hints = not s.hints })
		end else nil, 18)
		btn(dock, 30 + cw, by, cw, 48, if s.testMode then "2점 먼저 내기" else "3점 먼저 내기", "secondary", if host then function()
			send("setMode", { testMode = not s.testMode })
		end else nil, 18)
		local able = host and s.count >= 2
		btn(dock, 20, by + 56, w - 40, 74, if s.count < 2 then (if host then "친구 또는 봇을 기다리는 중" else "친구를 기다리는 중") elseif able then s.count .. "명이서 시작" else "방장이 곧 시작해요", "primary", if able then function()
			send("start", { size = s.count })
		end else nil, 28)
	end

	-- o: positions, rects
	function api.draw(page, s, layout, o)
		local top, w, h, cx, ty, mw = bounds(layout)
		local board = if s.rooms then register else waiting
		if layout.portrait then title(page, cx, ty, mw) end
		board(page, s, layout.pad, top, w, h, o)
		if not layout.portrait then title(page, cx, ty, mw) end
	end

	return api
end

return Home
