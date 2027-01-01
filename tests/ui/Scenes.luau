local function colorText(color)
	if not color then
		return ""
	end
	if type(color) == "number" then
		return tostring(color)
	end
	return string.format(
		"%02x%02x%02x",
		math.round(color.R * 255),
		math.round(color.G * 255),
		math.round(color.B * 255)
	)
end
local function sequence(seq)
	if not seq then
		return ""
	end
	local parts = {}
	for _, stop in ipairs(seq) do
		table.insert(parts, tostring(stop.Time) .. ":" .. colorText(stop.Value))
	end
	return table.concat(parts, ",")
end
local cornerFree
local function capture(name, frozenBoard, specimen)
	local count = 0
	if dump and specimen then
		print("FRAME", name, specimen.Size.X.Offset, specimen.Size.Y.Offset, 0, 0, 1, 0, "")
	elseif dump then
		-- Paint the full glass: the page sits inside the device insets.
		print("FRAME", name .. "_" .. device[1], device[2] / scale.Scale, device[3] / scale.Scale, safe.l / scale.Scale, safe.t / scale.Scale, scale.Scale, device[8], frozenBoard or "")
	end
	local drawW, drawH = W, H
	local function draw(node, depth, fw, fh)
		fw, fh = fw or drawW, fh or drawH
		if not node.Visible or not node:IsA("GuiObject") then
			return
		end
		count += 1
		local at, size = node.Position, node.Size
		local ww, hh = size.X.Offset + fw*size.X.Scale, size.Y.Offset + fh*size.Y.Scale
		assert(ww >= 0 and hh >= 0, name .. " negative UI size " .. node.Name .. " " .. ww .. "x" .. hh)
		assert(node.Text ~= "추천 조합" or (s.hints and myTurn()), "hint button requires opt-in")
		if dump then
			local stroke = node:FindFirstChildOfClass("UIStroke") or {}
			local grad = node:FindFirstChildOfClass("UIGradient") or {}
			local corner = node:FindFirstChildOfClass("UICorner")
			local safe = (node.Text or ""):gsub("\n", "|"):gsub("\t", " ")
			print(
				"F",
				depth,
				node.Name,
				at.X.Offset + fw * at.X.Scale,
				at.Y.Offset + fh * at.Y.Scale,
				ww,
				hh,
				node.Rotation or 0,
				colorText(node.BackgroundColor3),
				node.BackgroundTransparency,
				corner and corner.CornerRadius.Offset or 0,
				colorText(stroke.Color),
				stroke.Thickness or 0,
				stroke.Transparency or 0,
				safe,
				node.TextSize or 0,
				colorText(node.TextColor3),
				node.Font or "",
				node.TextXAlignment or "",
				node.TextWrapped or false,
				sequence(grad.Color),
				grad.Rotation or 0,
				sequence(grad.Transparency),
				node.ClipsDescendants or node.ClassName == "ScrollingFrame",
				node.ImageTransparency or 0,
				node.TextYAlignment or "",
				node.ZIndex,
				node.ClassName,
				grad.Offset and grad.Offset.X or 0,
				grad.Offset and grad.Offset.Y or 0,
				(node:FindFirstChildOfClass("UIScale") or {}).Scale or 1,
				node.AnchorPoint and node.AnchorPoint.X or 0,
				node.AnchorPoint and node.AnchorPoint.Y or 0,
				stroke.ApplyStrokeMode or "",
				node.TextScaled or false,
				node:FindFirstChildOfClass("UITextSizeConstraint") and node:FindFirstChildOfClass("UITextSizeConstraint").MinTextSize or 0,
				node.TextTransparency or 0,
				node.ImageRectOffset and node.ImageRectOffset.X or "",
				node.ImageRectOffset and node.ImageRectOffset.Y or "",
				node.ImageRectSize and node.ImageRectSize.X or "",
				node.ImageRectSize and node.ImageRectSize.Y or "",
				node.SliceCenter and table.concat({ node.SliceCenter.Min.X, node.SliceCenter.Min.Y, node.SliceCenter.Max.X, node.SliceCenter.Max.Y }, ",") or "",
				node.SliceScale or 1,
				colorText(node.ImageColor3)
			)
		end
		local children = node:GetChildren()
		for i, kid in ipairs(children) do
			kid.order = i
		end
		table.sort(children, function(a, b)
			if a.ZIndex == b.ZIndex then
				return a.order < b.order
			end
			return a.ZIndex < b.ZIndex
		end)
		for _, kid in ipairs(children) do
			draw(kid, depth + 1, ww, hh)
		end
	end
	if specimen then
		draw(specimen, 0)
		return
	end
	if panorama then
		draw(panorama, 0, device[2] / scale.Scale, device[3] / scale.Scale)
	end
	if dump then print("SAFE") end
	for _, n in ipairs(root:GetChildren()) do
		if n ~= vfxLayer then
			draw(n, 0)
		end
	end
	if dump and frozenBoard then print("FX") end
	draw(vfxLayer, 0)
	assert(count > 40, name)
	if cornerFree and not dump then cornerFree(name) end
end

local function click(parent, label)
	for _, element in ipairs(parent:GetDescendants()) do
		if element.Name == "Action · " .. label and element.Activated.fn then
			element.Activated.fn()
			return
		end
	end
	error("missing active button " .. label)
end
local function measureCard(name, host)
	for _, el in ipairs(host:GetDescendants()) do
		local lab = el.Text
		if lab and lab ~= "" then
			local constraint = el:FindFirstChildOfClass("UITextSizeConstraint")
			print(
				"TEST",
				name,
				el.Size.X.Offset,
				el.Size.Y.Offset,
				el.Font,
				el.TextSize,
				el.TextWrapped,
				el.TextScaled or false,
				constraint and constraint.MinTextSize or el.TextSize,
				(lab:gsub("\n", "|"))
			)
		end
	end
end
local function choose(id)
	for _, el in ipairs(popup:GetDescendants()) do
		if el.Name == "Preview " .. id then
			assert(el.Activated.fn)
			el.Activated.fn()
			return
		end
	end
	error("Missing cosmetic " .. id)
end
local profile = { wear = { tile = "ivory", felt = "ivory", aura = "ivory" }, owned = {}, admin = true, passes = {} }
for _, pack in ipairs(Wardrobe.packs) do
	profile.owned[pack.key] = true
end
local lobbyState =
	{ phase = "lobby", seat = 1, count = 1, players = { { name = "루나" }, {}, {}, {} }, profile = profile, session = 1 }
local function update(snapshot, session)
	snapshot.session = session or 1
	snapshot.profile = profile
	for i, p in ipairs(snapshot.players) do
		p.name = if p.bot then p.name elseif i == 1 then "루나" elseif i == 2 then "밤의 경비원" else "PLAYER " .. i
		p.wear = if i == 1 then profile.wear else { aura = Wardrobe.styles[i * 4].id, tile = "ivory" }
	end
	remote.OnClientEvent.fn(snapshot)
end
assert(requests[1].op == "hello")
assert(math.abs(W * scale.Scale - viewport.X) < 1.5, "page must fill the width")
assert(math.abs(H * scale.Scale - viewport.Y) < 1.5, "page must fill the height")
assert(panorama == nil or panorama.Size.X.Scale == 1)
assert(gui.ScreenInsets == Enum.ScreenInsets.DeviceSafeInsets and underlay.ScreenInsets == Enum.ScreenInsets.None)
assert(probe.Parent.ScreenInsets == Enum.ScreenInsets.TopbarSafeInsets)
if touch then
	assert(services.hidden[Enum.CoreGuiType.All] and services.hidden[Enum.CoreGuiType.Chat])
else
	-- The desktop chat stays, its icon is part of the reserved corner.
	assert(not services.hidden[Enum.CoreGuiType.All] and not services.hidden[Enum.CoreGuiType.Chat])
end
-- Nothing visible of ours may sit under the buttons Roblox keeps.
-- "Backdrop" holds only soft light behind the page, like the sky itself.
cornerFree = function(name)
	local limitX, limitY = device[8] / scale.Scale, (if touch then 51 else 56) / scale.Scale
	local function walk(node, ox, oy, depth)
		for _, kid in ipairs(node:GetChildren()) do
			if kid:IsA("GuiObject") and kid.Visible and kid ~= vfxLayer and kid.Name ~= "Backdrop" then
				local at, size = kid.Position, kid.Size
				local x, y = ox + at.X.Offset, oy + at.Y.Offset
				local full = size.X.Offset >= W and size.Y.Offset >= H
				if not full and size.X.Offset > 0 and size.X.Scale == 0 and kid.AnchorPoint == nil then
					assert(kid.Name == "Shade" or x >= limitX - 1 or y >= limitY - 1, name .. " covers the system corner: " .. kid.Name .. " " .. x .. "," .. y)
				elseif full then
					walk(kid, x, y, depth + 1)
				end
			end
		end
	end
	walk(root, 0, 0, 0)
end
-- One menu for the whole game: five keys on a wide desktop page, a sheet everywhere else.
local folded = touch or port
local function menu(label, inside)
	if folded then
		click(page, "메뉴")
		click(popup, inside or label)
	else
		click(page, label)
	end
end
-- Every key of the top row from left to right with its place, to compare the lobby with the table.
local function topRow()
	local keys = {}
	for _, el in ipairs(page:GetChildren()) do
		if el.Name:find("Action · ", 1, true) and el.Position.Y.Offset < layout.row / 2 then
			table.insert(keys, el)
		end
	end
	table.sort(keys, function(a, b) return a.Position.X.Offset < b.Position.X.Offset end)
	for i, el in ipairs(keys) do
		keys[i] = el.Name:sub(#"Action · " + 1) .. "@" .. el.Position.X.Offset .. "+" .. el.Size.X.Offset
	end
	return table.concat(keys, " ")
end
update({phase="lobby",players={},seat=0,count=0,rooms={}})
capture("empty")
-- The lobby skin may change pigment, never hitboxes, text placement or focus order.
if modules.Ink then
	local function action(caption)
		for _, child in ipairs(page:GetDescendants()) do
			if child.Name == "Action · " .. caption then return child end
		end
		error("No lobby control " .. caption)
	end
	local button = action("방 만들기")
	local face = button:FindFirstChildOfClass("Frame")
	local pos, size = button.Position, button.Size
	local label = face:FindFirstChildOfClass("TextLabel")
	local baseline = label.Position
	local focus
	for _, child in ipairs(button:GetChildren()) do
		if child.Name == "Focus" then focus = child end
	end
	assert(button.Active and button.Selectable and focus and not focus.Visible)
	assert(colorText(face.BackgroundColor3) == "f2dabb" and colorText(label.TextColor3) == "141214")
	button.SelectionGained.fn()
	assert(focus.Visible)
	button.MouseEnter.fn()
	assert(colorText(face.BackgroundColor3) == "ffe9c9")
	button.MouseButton1Down.fn()
	assert(colorText(face.BackgroundColor3) ~= "ffe9c9")
	assert(button.Position == pos and button.Size == size and label.Position == baseline)
	button.MouseButton1Up.fn()
	button.MouseLeave.fn()
	button.SelectionLost.fn()
	assert(not focus.Visible and colorText(face.BackgroundColor3) == "f2dabb")
end
local open = {
	{ id = 7, host = "루나", count = 2, hints = false, playing = false },
	{ id = 9, host = "밤의 경비원", count = 3, hints = true, playing = false, testMode = true },
	{ id = 11, host = "PLAYER 3", count = 4, hints = false, playing = true },
}
update({phase="lobby",players={},seat=0,count=0,rooms=open})
capture("lobby")
local homeRow = topRow()
assert(homeRow ~= "")
do
	-- Free seats come first, the running match last, and every row has its own way in.
	local seen = {}
	for _, el in ipairs(page:GetDescendants()) do
		if el.Text == "밤의 경비원의 방" or el.Text == "루나의 방" or el.Text == "PLAYER 3의 방" then table.insert(seen, el.Text) end
	end
	assert(table.concat(seen, ",") == "밤의 경비원의 방,루나의 방,PLAYER 3의 방", table.concat(seen, ","))
	click(page, "관전")
	assert(requests[#requests].op == "roomJoin" and requests[#requests].id == 11 and requests[#requests].watch)
	click(page, "입장")
	assert(requests[#requests].id == 9 and not requests[#requests].watch)
end
click(page,"추천 조합  끔")
click(page,"방 만들기")
assert(requests[#requests].op=="roomCreate" and requests[#requests].hints)
update({phase="lobby",players={},seat=0,count=0,rooms={}})
click(page,"바로 플레이")
assert(requests[#requests].op=="roomCreate" and requests[#requests].hints)
update(lobbyState)
capture("room")
if modules.Ink then
	local idle = false
	for _, el in ipairs(page:GetDescendants()) do
		if el.Name == "Action · 친구 또는 봇을 기다리는 중" then
			idle = true
			assert(not el.Active and not el.Selectable and not el.MouseEnter.fn and not el.Activated.fn)
		end
	end
	assert(idle)
	click(page, "추천 조합  끔")
	assert(requests[#requests].op == "setHints" and requests[#requests].hints)
	click(page, "3점 먼저 내기")
	assert(requests[#requests].op == "setMode" and requests[#requests].testMode)
end
click(page, "＋ 봇 추가")
assert(requests[#requests].op == "addBot" and requests[#requests].size == 1)
local botLobby = {phase="lobby", seat=1, count=2, botCount=1, players={{},{name="봇 · 단추", botName="단추", botIcon=8, bot=true, botId=9}}}
update(botLobby)
capture("roomBots")
if modules.Ink then
	click(page, "2명이서 시작")
	assert(requests[#requests].op == "start" and requests[#requests].size == 2)
end
click(page, "빼기")
assert(requests[#requests].op == "removeBot" and requests[#requests].botId == 9)
update(lobbyState)
if folded then
	click(page, "메뉴")
	capture("homemenu")
	show(nil)
end
menu("꾸미기")
capture("closet")
choose("quasar")
capture("purple")
click(popup, "퀘이사 착용")
assert(requests[#requests].op == "equip" and requests[#requests].id == "quasar" and requests[#requests].slot == "tile")
profile.wear.tile = "quasar"
profile.wear.felt = "orion"
profile.wear.aura = "lilac"
for _, label in ipairs({ "프로필", "보드", "타일", "이모티콘" }) do
	click(popup, label)
	capture("switch" .. label)
	if label == "이모티콘" then
		choose("16")
		click(popup, "감정 표현 보내기")
		assert(requests[#requests].op == "emote" and requests[#requests].id == 16)
	end
end
show(nil)
-- The match is shown in the clothes every player starts with.
profile.wear.tile, profile.wear.felt, profile.wear.aura = "ivory", "ivory", "ivory"
update(lobbyState)
click(page, "표현")
capture("stickers")
reactions.OnClientEvent.fn(s.session, 1, 3)
advance(3)
show(nil)
menu("관리자", "관리자 연습실")
click(popup, "신규")
local function searchLab(query, expected)
	for _, el in ipairs(popup:GetDescendants()) do
		if el.Name == "LabSearch" then
			el.Text = query
			el.FocusLost.fn(true)
			if expected then
				for _, node in ipairs(popup:GetDescendants()) do
					if node:IsA("TextLabel") and node.Text == expected then return end
				end
				error("missing lab result for " .. query .. " → " .. expected)
			end
			return
		end
	end
	error("missing search field")
end
searchLab("고죠사토루", "반전 술식")
searchLab("반전술식", "반전 술식")
searchLab("성진우", "그림자 추출")
searchLab("위조")
click(popup, "추가")
click(popup, "봇과 연습 시작")
assert(requests[#requests].ids[1] == "A055")
searchLab("a114")
click(popup, "추가")
click(popup, "봇과 연습 시작")
assert(requests[#requests].ids[2] == "A114")
click(popup, "전체")
click(popup, "다음")
click(popup, "콜라보")
searchLab("그림자 군단장", "그림자 군주 성진우")
searchLab("고죠 사토루", "최강 고죠 사토루")
searchLab("")
capture("lab")
click(popup, "연출")
advance(0.5)
capture("finale")
advance(3)
click(popup, "세트")
click(popup, "봇과 연습 시작")
assert(requests[#requests].op == "labStart")
local practice = TestLab.new(TestEngine, C, requests[#requests].ids, 4242, 0)
assert(practice and practice.match.players[1].combos[C.combos[1].id])
do
	-- The practice table: two seats, a few augments and a longer record.
	local lab = TestLab.new(TestEngine, C, { "A151", "A067" }, 77, 0)
	local state = lab.match:view(1)
	state.lab = true
	state.history = {
		"2번 1장 뽑기",
		"1번 3장 배치",
		"2번 능력 사용: 방패",
		"판 1 시작 (선공 1번)",
		"첫 번째 무료 증강 선택 (30초)",
	}
	update(state, 3)
	advance(3)
	vfxLayer:ClearAllChildren()
	capture("duel")
	assert(port or layout.inline, "two seats always fit beside the clock")
end
do
	-- One tap play joins the fullest open room and never a running match.
	update({phase="lobby",players={},seat=0,count=0,rooms={{id=3,host="A",count=4,playing=false},{id=5,host="B",count=2,playing=true},{id=8,host="C",count=1,playing=false},{id=9,host="D",count=3,playing=false}}})
	click(page,"바로 플레이")
	assert(requests[#requests].op=="roomJoin" and requests[#requests].id==9)
end
local match = TestEngine.new(16, 0, 4)
local function snapshot()
	local state = match:view(1)
	state.lab = false
	update(state, 2)
end
snapshot()
capture("draft")
local function checkCards(draft)
	local w, h
	for _, item in ipairs(page:GetDescendants()) do
		if item.Name == "OfferCard" then
			w = item.Size.X.Offset
			h = item.Size.Y.Offset
			break
		end
	end
	assert(w and h)
	for _, card in ipairs(C.items) do
		local host = box(page, 0, 0, w, h, c.base, 18)
		cardView(host, w, h, { id = card.id, cost = C.prices[card.tier], slot = 1 }, draft)
		measureCard(card.id .. "-" .. (if draft then "D" else "S") .. W .. "x" .. H, host)
		host:Destroy()
	end
end
if audit then
	checkCards(true)
end
for _, id in ipairs({ "A113", "A114", "A116", "A124", "A119", "A122", "A139" }) do
	assert(TestEngine.ShopService.grantAugment(match, match.players[1], id))
end
match:startRound(0)
snapshot()
advance(3)
advance(3)
vfxLayer:ClearAllChildren()
capture("turn")
do
	-- Exercise the same rack keys, picker and payload on phones and desktops.
	local before = {s.pendingReturn,s.pendingFreeConvert,s.pendingHalfConvert,s.active}
	local set = if Wardrobe.byId.portrait_jinwoo then "jinwoo" else nil
	if set then
		profile.wear.tile,profile.wear.felt,profile.wear.aura = "portrait_jinwoo","board_jinwoo","profile_jinwoo"
	end
	s.pendingReturn,s.pendingFreeConvert,s.pendingHalfConvert=2,3,1
	render()
	assert(roundTimer and roundTimer.Text==formatMMSS(s.roundDeadline-2))
	assert(roundTimer.TextTruncate==Enum.TextTruncate.None and roundTimer.Size.X.Offset>=49)
	if port then
		local base,corner,deadline=probe.AbsolutePosition,device[8],s.roundDeadline
		local oldName = s.players[2].name
		s.active, s.players[2].name, s.roundDeadline = 2,"아주아주긴플레이어닉네임",607
		for _,fraction in ipairs({0.38,0.54}) do
			device[8]=math.floor(viewport.X*fraction)
			probe.AbsolutePosition=Vector2.new(device[8],0)
			measure()
			assert(roundTimer and roundTimer.Text=="10:05" and timer.Text~="" and roundTimer.Size.X.Offset>=49)
			if audit then measureCard("portrait-clock-"..device[1],roundTimer.Parent) end
			if fraction>0.5 then capture("round-clock") end
		end
		s.active, s.players[2].name, s.roundDeadline=before[4],oldName,deadline
		probe.AbsolutePosition,device[8]=base,corner
		measure()
	end
	capture("tickets")
	local id,alt
	for _,tid in ipairs(s.hand) do
		if not Rules.isJokerTile(tiles[tid]) and not tiles[tid].sealed then
			if id then alt=tid break end
			id=tid
		end
	end
	local function pick(tid)
		for _,el in ipairs(popup:GetDescendants()) do
			if el.Name=="Tile "..tid then el.Activated.fn() return end
		end
		error("normal tile missing")
	end
	local newColor, newNumber = tiles[id].c%4+1,tiles[id].n%13+1
	local start = #requests
	click(page,"자유 변환권 3")
	assert(castMode=="free" and #requests==start)
	local ordered={}
	for _,tid in ipairs(Layout.order(s.hand,{},tiles,byNumber,recent)) do
		if not Rules.isJokerTile(tiles[tid]) and not tiles[tid].sealed then table.insert(ordered,"Tile "..tid) end
	end
	local seen=0
	for _,el in ipairs(popup:GetDescendants()) do
		if el.Name:match("^Tile %d+$") then
			seen+=1
			assert(el.Name==ordered[seen], "the picker must follow the rack order")
		end
	end
	assert(seen==#ordered)
	pick(alt)
	pick(id)
	assert(#chosenTiles==1 and chosenTiles[1]==id and not pcall(click,popup,"1장 변환"))
	click(popup,C.colors[newColor])
	click(popup,tostring(newNumber))
	if audit then measureCard("free-"..device[1],popup) end
	capture("ticket-free")
	click(popup,"1장 변환")
	local req=requests[#requests]
	assert(req.op=="convert" and req.mode=="free" and req.tile==id and req.color==newColor and req.number==newNumber)
	s.active=2
	render()
	click(page,"반자유 변환권 1")
	pick(id)
	click(popup,tostring(newNumber))
	click(popup,C.colors[newColor])
	assert(number==tiles[id].n)
	capture("ticket-half")
	click(popup,"1장 변환")
	req=requests[#requests]
	assert(req.op=="convert" and req.mode=="half" and req.color==newColor and req.number==nil)
	show("skills")
	capture("ticket-skills")
	click(popup,"반자유 변환권 1")
	pick(id)
	click(popup,C.colors[newColor])
	click(popup,tostring(newNumber))
	click(popup,"1장 변환")
	req=requests[#requests]
	assert(req.mode=="half" and req.number==newNumber and req.color==nil)
	click(page,"선택 반납 2")
	assert(castMode=="return")
	togglePickTile(id,2)
	capture("ticket-return")
	click(popup,"1장 반납")
	req=requests[#requests]
	assert(req.op=="returnChosen" and req.tiles[1]==id and #req.tiles==1)
	s.active=before[4]
	s.prison=1
	render()
	assert(not pcall(click,page,"선택 반납 2") and not pcall(click,page,"자유 변환권 3"))
	s.prison=0
	s.turnEdited=true
	redrawBoard()
	assert(not pcall(click,page,"반자유 변환권 1"))
	s.turnEdited=false
	redrawBoard()
	click(page,"자유 변환권 3")
	click(popup,"뒤로")
	assert(not modal and #requests==start+4)
	if touch and not port then
		local base,corner=probe.AbsolutePosition,device[8]
		device[8]=math.floor(viewport.X*0.36)
		probe.AbsolutePosition=Vector2.new(device[8],0)
		measure()
		local function clearOfFooter()
			local last,back
			for _,el in ipairs(popup:GetDescendants()) do
				if el.Name=="Action · 13" then last=el.Position.Y.Offset+el.Size.Y.Offset end
				if el.Name=="Action · 뒤로" then back=el.Position.Y.Offset end
			end
			assert(last and back and last<back,"all number choices must stay above the footer")
		end
		click(page,"자유 변환권 3")
		pick(id)
		clearOfFooter()
		if audit then measureCard("narrow-picker-"..device[1],popup) end
		show(nil)
		for _,def in ipairs(C.items) do
			if def.kind=="manual_free" or def.kind=="manual_half" then
				startCast(def.id)
				clearOfFooter()
				show(nil)
				break
			end
		end
		probe.AbsolutePosition,device[8]=base,corner
		measure()
	end
	show("settings")
	capture("board-settings")
	click(popup,"보드 꾸미기")
	assert(modal=="closet")
	if set then choose("board_jinwoo") end
	show(nil)
	profile.wear.tile,profile.wear.felt,profile.wear.aura = "ivory","ivory","ivory"
	s.pendingReturn,s.pendingFreeConvert,s.pendingHalfConvert=before[1],before[2],before[3]
	render()
end
for i = 1, 4 do assert(scoreRects[i] and scoreRects[i].w > 0) end
assert(timer.AbsoluteSize and barWidth>0)
click(page,"표현")
assert(modal=="emotes")
show(nil)
if touch then
	assert(gui.Parent.ScreenOrientation == "Sensor" and services.GuiService.TouchControlsEnabled == false)
end
if folded then
	assert(topRow() == homeRow, "the menu must not change between the lobby and the table")
	click(page, "메뉴")
	assert(modal == "mobileMenu")
	capture("menu")
	show(nil)
	if touch and port then
		click(page, "확대")
		assert(boardFocus)
		capture("focus")
		click(page, "원래대로")
		assert(not boardFocus)
	end
else
	-- An administrator finds the practice room in the lobby where a match shows the rules.
	local rules = homeRow:gsub("관리자", "규칙")
	assert(topRow() == rules, topRow() .. " / " .. homeRow)
	s.lab = true
	render()
	assert(topRow() == homeRow, "the menu must not change between the lobby and the table")
	s.lab = false
	render()
end
do
	-- Somebody else's turn, then the same table as a visitor sees it.
	local other = match:view(1)
	other.active = 2
	update(other, 2)
	capture("offturn")
	assert(not myTurn() and tableRect.h > 0)
	local mine = tableRect.h
	local visit = match:view(0)
	visit.roomId = 9
	update(visit, 2)
	vfxLayer:ClearAllChildren()
	capture("visitor")
	assert(me == nil and tableRect.h > mine and rackBox == nil, "a visitor gets the room of the hand")
	click(page, "나가기")
	assert(requests[#requests].op == "roomLeave")
	snapshot()
	vfxLayer:ClearAllChildren()
end
show("settings")
capture("settings")
show("skills")
capture("skills")
for _, el in ipairs(popup:GetDescendants()) do
	assert(not string.find(el.Name, "조커 변환 · 7G", 1, true))
end
show(nil)
for _, item in ipairs(C.items) do
	if item.kind ~= "passive" then
		startCast(item.id)
		assert(modal == "cast")
		if item.id == "A113" then
			capture("trade")
		end
	end
end
show(nil)
local selectedIds = {}
for i = 1, 3 do
	local id = s.hand[i]
	TestEngine.TilePool.convertTile(match.tiles, id, 4 + i, 2, false)
	table.insert(selectedIds, id)
end
snapshot()
for _, id in ipairs(selectedIds) do
	toggle(id)
end
move(0)
assert(currentCheck.valid and currentCheck.count == 3)
vfxLayer:ClearAllChildren()
capture("meld")
if touch then
	-- Drawing with a finished meld on the table asks once before it ends the turn.
	local before = #requests
	click(page, "패 먹기")
	assert(#requests == before and eatArmed)
	click(page, "진짜 먹기?")
	assert(requests[#requests].op == "draw" and not eatArmed)
	-- The same valid draft can be sent with one tap during an abbreviated
	-- turn, and drawing must not use up the window with a second prompt.
	local regular = s.turnDuration
	for _, duration in ipairs({ C.flashTurnSeconds, C.timeSkills.A059.seconds }) do
		s.turnDuration = duration
		refresh()
		before = #requests
		click(page, "3장 내기")
		assert(#requests == before + 1 and requests[#requests].op == "play")
		click(page, "패 먹기")
		assert(#requests == before + 2 and requests[#requests].op == "draw" and not eatArmed)
	end
	s.turnDuration = regular
	refresh()
end
for _,cid in ipairs({"C047","C048","C049","C050","C038","C055","C056","C057","C058","C059","C060"}) do
	local recipe=C.comboById[cid]
	Vfx.finale(vfxLayer,W,H,{kind="combo",isCollab=true,source=cid,text=recipe.summary},recipe,"루나",false,C)
	advance(2.5)
end
if touch then
	local function findButton(label)
		for _, el in ipairs(page:GetDescendants()) do
			if el.Name == label then
				return el
			end
		end
		error("missing touch target " .. label)
	end
	local function tap(label)
		local input = { UserInputType = "Touch", Position = Vector2.new(100, 180) }
		findButton(label).InputBegan.fn(input)
		Input.InputEnded.fn(input)
	end
	tap("Grip 1")
	assert(selected[selectedIds[1]] and selected[selectedIds[3]])
	click(page, "선택 해제")
	assert(next(selected) == nil)
	click(page, "되돌리기")
	assert(#draft == 0)
	tap("Tile " .. selectedIds[1])
	assert(selected[selectedIds[1]])
	findButton("Place on felt").Activated.fn()
	vfxLayer:ClearAllChildren()
	capture("select")
	assert(#draft == 1 and #draft[1].ids == 1)
	tap("Tile " .. selectedIds[2])
	tap("Tile " .. selectedIds[3])
	findButton("Attach 1").Activated.fn()
	assert(currentCheck.valid and currentCheck.count == 3)
	-- With nothing chosen the same key picks up the whole meld.
	findButton("Attach 1").Activated.fn()
	for _, chosen in ipairs(selectedIds) do assert(selected[chosen]) end
	click(page, "선택 해제")
	click(page,"나누기")
	tap("Tile "..draft[1].ids[2])
	assert(#draft==2 and #draft[1].ids==1)
	tap("Grip 1")
	click(page,"끼워 넣기")
	tap("Tile "..draft[2].ids[1])
	assert(#draft==1 and currentCheck.valid)
	undo()
	undo()
	-- Start a real drag on the rack, release on open felt, verify a single
	-- physical tile moved and survives the next identical server snapshot.
	local id = s.hand[4]
	local tile = findButton("Tile " .. id)
	assert(tile.Parent.ClassName=="Frame" and surface.area.ClassName=="Frame")
	local first = {UserInputType="Touch",Position=Vector2.new(120,500)}
	local second = {UserInputType="Touch",Position=Vector2.new(200,480)}
	-- Prelude defaults every widget to the whole viewport. Model the actual
	-- pressed button as well as the two drop surfaces for the drag test.
	tile.AbsolutePosition=Vector2.new(100,472)
	tile.AbsoluteSize=Vector2.new(40,56)
	rackBox.AbsolutePosition=Vector2.new(0,440)
	feltBox.AbsoluteSize=Vector2.new(600,400)
	surface.area.AbsoluteSize=Vector2.new(600,400)
	groupRects[1].frame.AbsoluteSize=Vector2.new(180,80)
	tile.InputBegan.fn(first)
	tile.InputBegan.fn(second)
	Input.InputEnded.fn(second)
	first.Position=Vector2.new(420,260)
	Input.InputChanged.fn(first)
	Input.InputEnded.fn(first)
	assert(#draft==2 and draft[2].ids[1]==id and currentCheck.placed[id])
	assert(math.abs(surface.spots[id].x-0.7)<0.001)
	snapshot()
	assert(#draft==2 and currentCheck.placed[id] and findButton("Tile "..id).Parent~=tile.Parent)
	undo()
	assert(currentCheck.valid and #draft==1)
	local freshTile=findButton("Tile "..id)
	first.Position=Vector2.new(120,500)
	freshTile.InputBegan.fn(first)
	Input.WindowFocusReleased.fn()
	Input.InputEnded.fn(first)
	assert(next(selected)==nil)
	-- Keep the same baseline for the history regression below.
	undo()
	undo()
	for _, id2 in ipairs(selectedIds) do
		toggle(id2)
	end
	move(0)
end
Input.InputBegan.fn({ KeyCode = Enum.KeyCode.H }, false)
assert(currentCheck.valid and currentCheck.count == 3)
undo()
assert(#draft == 0)
-- A traded tile must leave both a pending turn and its history, even when
-- the number of tiles in hand remains exactly the same.
for _, id in ipairs(selectedIds) do
	toggle(id)
end
move(0)
assert(#saved > 0)
local a, b = match.players[1].hand, match.players[2].hand
local removed = a[1]
toggle(removed)
chosenTiles = { removed }
refTile = removed
a[1], b[1] = b[1], a[1]
snapshot()
assert(#saved == 0 and not selected[removed] and not refTile and #chosenTiles == 0)
assert(not tiles[removed] and not table.find(s.hand, removed))
assert(recent[a[1]])
local ordered = Layout.order(s.hand,{},tiles,byNumber,recent)
assert(ordered[#ordered]==a[1])
snapshot()
assert(recent[a[1]])
for _,el in ipairs(page:GetDescendants()) do
	if el.Name=="Sort 1" then el.Activated.fn() break end
end
assert(not next(recent))
for _, g in ipairs(draft) do
	assert(not table.find(g.ids or g, removed))
end
clearDraft()
do
	vfxLayer:ClearAllChildren()
	local dark = match:view(1)
	dark.eclipsed, dark.board, dark.hints, dark.prison = true, {}, false, 2
	update(dark, 2)
	assert(feltBox.Name == "Eclipse" and rackBox and #draft == 0)
	capture("eclipse")
	for _, seconds in ipairs({ 0.2, 3 }) do
		local short = match:view(1)
		short.active, short.turnDuration, short.deadline = 1, seconds, 2 + seconds
		update(short, 2)
		assert(myTurn() and not vfxLayer.Visible and timer.Text == tostring(seconds) .. "초", timer.Text)
		capture(if seconds < 1 then "singularity" else "short")
	end
	snapshot()
	assert(vfxLayer.Visible and feltBox.Name ~= "Eclipse")
end
-- A genuine last play must be visible to spectators and must not steal
-- seconds from the next draft. This exercises the live room option.
do
	local room = TestEngine.new(16, 0, 2, { review = true })
	room:startRound(0)
	local seat = room.active
	local me = room.players[seat]
	while #me.hand > 3 do table.insert(room.pile, table.remove(me.hand)) end
	local ids = table.clone(me.hand)
	for i, id in ipairs(ids) do TestEngine.TilePool.convertTile(room.tiles, id, 4 + i, 1, false) end
	assert(not room:command(seat, { op = "play", board = { { ids = ids } } }, 1))
	local final = room:view(0)
	assert(final.phase == "review" and final.review.kind == "hand" and final.deadline == 5)
	assert(#final.board == 1 and #final.visible == 3 and #final.lastPlay.ids == 3)
	assert(not room:tick(4.99) and room:command(seat, { op = "draw" }, 4.99))
	room:settle(4.99, seat)
	assert(me.vp == 1 and room:tick(5.08) and room.phase == "round_draft")
	assert(room.deadline == 5.08 + C.draftSeconds and room:view(seat).review)
	room:startRound(8)
	assert(not room:view(seat).review and not room.lastPlay)
end
do
	-- A late round: twelve melds on the table and twenty-one tiles in hand.
	local state = match:view(1)
	local id = 9000
	local function add(n, color)
		id += 1
		table.insert(state.visible, { id = id, n = n, c = color })
		return id
	end
	state.board, state.hand = {}, {}
	for g = 1, 12 do
		local ids = {}
		for j = 1, (if g % 4 == 0 then 6 elseif g % 3 == 0 then 4 else 3) do
			table.insert(ids, if g % 2 == 0 then add(j + g % 5, g % 4 + 1) else add(g, j % 4 + 1))
		end
		table.insert(state.board, { ids = ids })
	end
	for i = 1, 21 do table.insert(state.hand, add(i % 13 + 1, i % 4 + 1)) end
	state.players[1].count = 21
	state.players[2].count = 2
	update(state, 2)
	vfxLayer:ClearAllChildren()
	assert(#groupRects == 12)
	toggle(state.hand[1])
	toggle(state.hand[2])
	toggle(state.board[1].ids[1])
	capture("busy")
	clearDraft()
	do
		local final = table.clone(state)
		final.players = {}
		final.results = {}
		final.phase, final.deadline, final.winner = "review", 8.5, 1
		final.review = { kind = "combo", seat = 1, matchRule = "target", seconds = C.finisherSeconds.C051, nextPhase = "over" }
		final.prismResult = { seat = 1, id = "C051", text = "허식 무라사키 · 적청 융합", points = 1, match = true }
		final.lastPlay = { seat = 1, ids = table.clone(final.board[3].ids) }
		for i, n in ipairs({ 4, 2, 6, 9 }) do
			local p = table.clone(state.players[i])
			p.count, p.vp = n, if i == 1 then 3 else 1
			final.players[i] = p
			final.results[i] = { seat = i, count = n, sum = n * 6 + 1, points = if i == 1 then 1 else 0 }
		end
		update(final, 2)
		capture("final-board")
		local between = table.clone(final)
		between.players, between.results = table.clone(final.players), table.clone(final.results)
		between.players[1], between.results[1] = table.clone(final.players[1]), table.clone(final.results[1])
		between.players[1].count, between.players[1].vp = 0, 1
		between.results[1].count, between.results[1].sum = 0, 0
		between.winner, between.prismResult, between.hand = nil, nil, {}
		between.review = { kind = "hand", seat = 1, seconds = C.boardReviewSeconds, nextPhase = "round_draft" }
		between.deadline = workspace:GetServerTimeNow() + C.boardReviewSeconds
		update(between, 2)
		capture("round-break")
		local nextPhase = table.clone(final)
		nextPhase.phase = "over"
		update(nextPhase, 2)
		click(page, "지난 판")
		capture("reopen-board")
		show(nil)
		update(state, 2)
		vfxLayer:ClearAllChildren()
	end
	if effects then
		(function()
		-- Additional cut-ins use the real server fixtures in Activation.luau.
		refresh()
		local original = events
		local function still(name, times, fn)
			vfxLayer:ClearAllChildren()
			events, tracks, motionTime, recording = {}, {}, 0, true
			fn()
			local previousTime = 0
			for _, at in ipairs(times) do
				if name == "judgment" then RunService.Heartbeat.fn(at - previousTime) end
				previousTime = at
				sample(at)
				if name == "judgment" then
					local revealed = false
					for _, obj in ipairs(vfxLayer:GetDescendants()) do
						if obj.Name == "PrismVictory" then revealed = true end
					end
					assert(revealed == (at >= modules.Profiles.impact and at < modules.Profiles.duration), "wrong frame for winner reveal")
				end
				capture("fx-" .. name .. string.format("-%03d", at * 100))
			end
			sample(6.5)
			assert(#vfxLayer:GetChildren() == 0, "stale effect " .. name)
			recording = false
		end
		local function event(id, kind, extra)
			local card = C.byId[id] or C.comboById[id]
			local ev = { source = id, name = card and card.name, tier = card and (if C.byId[id] then card.tier else card.tier + 1), kind = kind, seat = 1, isCollab = C.comboById[id] ~= nil, text = "표적에게 6장 공격!" }
			for k, v in pairs(extra or {}) do ev[k] = v end
			return ev
		end
		for _, item in ipairs({
			{ "A003", "attack", { from = 1, seat = 3, amount = 4 } },
			{ "A041", "block", { seat = 1 } },
			{ "A043", "reflect", { seat = 1, to = 2, amount = 3 } },
			{ "A024", "gold", { seat = 1, amount = 12 } },
			{ "A013", "joker", { seat = 1, count = 1 } },
			{ "A053", "time", { seat = 1, to = 2, seconds = 3, text = "2번 다음 턴 3초" } },
			{ "A054", "time", { seat = 1, to = 2, seconds = 3, text = "2번 다음 턴 3초" } },
			{ "A059", "time", { seat = 1, to = 2, seconds = 3, text = "2번 다음 턴 3초" } },
			{ "A060", "time", { seat = 1, to = 2, seconds = 0, text = "2번 다음 턴 봉인" } },
			{ "A083", "rulebreak", { seat = 1 } },
			{ "A063", "luck", { seat = 1 } },
			{ "A159", "attack", { from = 1, seat = 2, amount = 3, text = "Lv.5 · 전원 3장 공격!" } },
			{ "A164", "effect", { seat = 1 } },
			{ "A165", "theft", { seat = 1, to = 3 } },
			{ "A167", "attack", { from = 1, seat = 4, amount = 6 } },
			{ "A168", "attack", { from = 1, seat = 3, amount = 3 } },
			{ "A169", "attack", { from = 1, seat = 4, amount = 5 } },
			{ "A170", "attack", { from = 1, seat = 3, amount = 6 } },
			{ "A171", "joker", { seat = 1, count = 2 } },
			{ "A172", "convert", { seat = 1 } },
		}) do
			still(item[1], { 0.12, 0.3, 0.5 }, function() dispatchEvent(event(item[1], item[2], item[3])) end)
		end
		still("companion", { 0.75, 1.5 }, function()
			local batch = {
				event("C038", "combo", {skill = "A060", seconds=0.2, text = "상대 3명 · 다음 턴 0.2초 · 반납 +2"}),
				event("C036", "combo", {text = "모든 상대 10장 관통"}),
				event("C036", "attack", {from=1,seat=2,amount=10}),
				event("C036", "attack", {from=1,seat=3,amount=10}),
			}
			local top = activation:headline(batch, state.players, {}, state.round)
			assert(top.skill=="A060" and #top.trail==1 and string.find(top.trail[1],"총 +20장",1,true))
			dispatchEvent(top,true)
		end)
		still("link", { 0.7 }, function() Vfx.pair(vfxLayer, W, C.comboById.C056) end)
		still("prism", { 0.2, 0.85, 2.35, 2.72, 3.45 }, function()
			dispatchEvent(event("C046", "collab_unlock"), true)
		end)
		still("judgment", { 0.23, 0.76, 0.93, 1.26, 1.61 }, function()
			local old = lastEventSeq
			processEvents({
				event("A166", "trigger", {seq = old + 1, number = 7, to = 2}),
				event("C056", "prism_win", {seq = old + 2, match = true, points = 1, text = "상대가 기록한 숫자 7을 냈습니다"}),
				event(nil, "match_win", {seq = old + 3}),
			}, s)
			assert(activation:busy() and lastEventSeq == old + 3)
			lastEventSeq = old
		end)
		still("round", { 0.1, 0.3, 0.9 }, function() dispatchEvent(event(nil, "round_win", { name = "루나", text = "루나 · 1점 획득", tier = 0 })) end)
		still("match", { 0.3, 0.9 }, function() dispatchEvent(event(nil, "match_win", { name = "루나", text = "루나 · 최종 우승", tier = 0 })) end)
		still("jackpot", { 0.3, 0.9 }, function() dispatchEvent(event("A139", "luck", { jackpot = true, text = "777 골드 획득" })) end)
		for _, recipe in ipairs(C.combos) do
			local id = recipe.id
			if id=="C051" or id=="C052" or id=="C053" then continue end
			local duration, impact = Vfx.timing(id, false)
			still(id, { 0.2, 0.5, 0.75, 1.5, impact + 0.23, duration - 0.45 }, function() dispatchEvent(event(id, "combo", { text = C.comboById[id].summary }), true) end)
		end
		events = original
		end)()
	end
	advance(2)
	vfxLayer:ClearAllChildren()
	snapshot()
	vfxLayer:ClearAllChildren()
	clearDraft()
	refresh()
	local winner = match:view(1)
	winner.phase, winner.winner, winner.results = "over", 1, {}
	for i = 1, 4 do table.insert(winner.results, { seat = i, points = if i == 1 then 1 else 0, gold = 0 }) end
	update(winner, 2)
	vfxLayer:ClearAllChildren()
	capture("over")
	snapshot()
end
vfxLayer:ClearAllChildren()
show("combos")
capture("recipes")
click(popup,"증강")
assert(filter==4)
capture("augments")
click(popup,"전체")
assert(filter==0)
show(nil)
match.players[1].gold = 20
match:settle(4, 2)
TestEngine.ShopService.startShop(match, 6)
snapshot()
advance(9)
vfxLayer:ClearAllChildren()
capture("shop")
if audit then
	checkCards(false)
end
do
	local r = TestEngine.new(24, 0, 2)
	local user = r.players[1]
	for _, id in ipairs({"A161","A162","A168","A160"}) do
		assert(TestEngine.ShopService.grantAugment(r,user,id))
	end
	r:startRound(0)
	r:settle(2,1)
	user.gold=12
	TestEngine.ShopService.startShop(r, workspace:GetServerTimeNow())
	user.offer={{id="A171",tier=3},false,false,false}
	update(r:view(1),99)
	vfxLayer:ClearAllChildren()
	click(page, "콜라보 재료 주문  ·  1회")
	assert(modal=="orders")
	capture("orders")
	click(popup,"주문  12G")
	local order = requests[#requests]
	assert(order.op=="order" and order.id=="A163" and order.price==12 and order.recipe=="C051" and order.round==1)
	assert(not r:command(1,order,6))
	assert(user.gold==0 and user.combos.C051 and user.ordersLeft==0)
	update(r:view(1),99)
	vfxLayer:ClearAllChildren()
	snapshot()
end
if clip then
	-- Feed the actual unlock event and a real four-player turn to the client.
	-- Only the opening hand is arranged so the seven is always available.
	local original = events
	for j, cid in ipairs({ "C045", "C046" }) do
		local replay = TestEngine.new(5118, 0, 4)
		local player = replay.players[1]
		for _, id in ipairs(C.comboById[cid].requiredIds) do
			assert(TestEngine.ShopService.grantAugment(replay, player, id))
		end
		replay:startRound(0)
		local group = {}
		for i = 1, 3 do
			local tile = player.hand[i]
			TestEngine.TilePool.convertTile(replay.tiles, tile, 4 + i, 1, false)
			table.insert(group, tile)
		end
		local state = replay:view(1)
		local baseline = state.eventSeq
		state.events = {}
		update(state, j + 10)
		vfxLayer:ClearAllChildren()
		if j == 2 then
			assert(not replay:command(1, { op = "play", board = { { ids = group } } }, 1))
			assert(player.roundUses.C046 == 1)
		end
		local nextState = replay:view(1)
		local filtered = {}
		for _, ev in ipairs(nextState.events) do
			if (j == 1 and ev.kind == "collab_unlock" and ev.source == cid) or (j == 2 and ev.seq > baseline) then
				table.insert(filtered, ev)
			end
		end
		assert(#filtered > 0, cid .. " did not emit a replay event")
		nextState.events = filtered
		events, tracks, motionTime, recording = {}, {}, 0, true
		update(nextState, j + 10)
		for frame = 0, 83 do
			sample(frame / 20)
			capture(string.format("clip%03d", (j - 1) * 84 + frame), cid)
		end
		sample(6)
		assert(#vfxLayer:GetChildren() == 0, "stale finale")
		recording = false
	end
	events = original
end
local lock = { wear = Wardrobe.clean({ house = true }), owned = { house = true }, admin = false, passes = {} }
lobbyState.profile = lock
lobbyState.session = 4
remote.OnClientEvent.fn(lobbyState)
lounge.open(s)
click(popup, "타일")
choose("ruby")
capture("guest")
for _, el in ipairs(popup:GetDescendants()) do
	assert(not (el.Text or ""):find("Robux"))
	assert(el.Name ~= "Action · 루비 홀 착용")
end
show(nil)
if folded then show("mobileMenu") end
for _, host in ipairs({ page, popup or page }) do
	for _, e in ipairs(host:GetDescendants()) do
		assert(not e.Name:find("Action · 관리자", 1, true))
	end
end
show(nil)
print("PASS", "client", device[1], W, H, "catalog, practice, effects, manual play, guest")
