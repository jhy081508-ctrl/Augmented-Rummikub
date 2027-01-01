-- A compact view of the existing public match history. Never read private
-- event payloads or infer that two consecutive draws are the same turn.
local K = require(script.Parent:WaitForChild("Kit"))
local Ink = require(script.Parent:WaitForChild("Ink"))
local box, text, c = K.box, K.text, Ink.c
local Log = {}

-- The wire format is newest-first Korean strings, bounded to twelve.
-- Strip turn instructions, shop countdowns, internal codes and skill rules.
local function action(line)
	local round, first = line:match("^판 (%d+) 시작 %(선공 (%d+)번%)$")
	if first then return first, round .. "판 선공", "round", nil, true end
	local won, winner, points = line:match("^판 (%d+) 종료 %(.+%) · (%d+)번 %+(%d+)승점$")
	if winner then return winner, won .. "판 승리  +" .. points, "win" end
	local champion = line:match("^매치 종료! 최종 우승: (%d+)번$")
	if champion then return champion, "최종 우승", "win" end
	local seat, body = line:match("^(%d+)번 (.+)$")
	if not seat then return end
	local played = body:match("^(%d+)장 배치$")
	if played then return seat, played .. "장 제출", "play" end
	local drawn = body:match("^(%d+)장 뽑기$")
	if drawn then return seat, drawn .. "장 뽑음", "draw" end
	if body == "패스 (더미 소진)" then return seat, "차례 넘김", "draw" end
	if body == "· 이번 차례 봉인" then return seat, "차례 봉인", "stop" end
	if body == "· 추가 턴" then return seat, "추가 차례", "play" end
	if body:match("^시간 회수 · ") then return seat, "시간 회수", "skill" end
	if body:match("^초월 저항 · ") then return seat, "승리 저지", "stop" end
	local gold = body:match("^잭팟 (%+%d+G)$")
	if gold then return seat, "잭팟 " .. gold, "win" end
	local gate = body:match("^· (제%d+문 개방)$")
	if gate then return seat, gate, "skill" end
	local ability = body:match("^능력 사용: (.+)$")
	if ability then return seat, "능력 사용", "skill", ability end
	local combo = body:match("^· (.-) · .+")
	if combo then return seat, "콜라보 완성", "win", combo end
	local purchase = body:match("^상점 구매 · (.+) %(%d+G%)$") or body:match("^아이템 구매: (.+) %(%d+G%)$")
	if purchase then
		local name = purchase:gsub(" 구매 완료$", ""):gsub("^미스터리 팩: ", ""):gsub(" 획득!$", "")
		return seat, "구매", "draw", name
	end
end

function Log.entries(state)
	local result = {}
	for _, line in ipairs(state.history or {}) do
		if type(line) ~= "string" then continue end
		local id, label, kind, detail, start = action(line)
		if id then
			local seat = tonumber(id)
			local p = state.players and state.players[seat]
			local who = if seat == state.seat then "나" elseif p and p.name and p.name ~= "" then p.name else id .. "번"
			table.insert(result, { seat = seat, name = who, action = label, kind = kind, detail = detail })
			if start then break end
		end
	end
	return result
end

local tints = {
	play = K.c.emerald, draw = c.paper, win = c.gold, skill = K.c.purple, stop = c.danger, round = c.sub,
}

local function row(parent, x, y, w, h, item, latest, mobile)
	local font = if mobile then 17 else 15
	local bg = box(parent, x, y, w, h, if latest then Color3.fromHex("3B2C24") else nil, 5)
	bg.Name = "PlayRecord"
	if latest then
		box(bg, 0, 5, 3, h - 10, c.gold, 2)
	else
		box(bg, 9, h-1, w-18, 1, c.gold).BackgroundTransparency = 0.86
	end
	local reserve = if mobile then 136 else 100
	local main = if item.detail then h - (if mobile then 26 else 22) else h
	-- Only the name may ellipsize. Never let it steal space from the action.
	text(bg, 11, 0, w-reserve-16, main, item.name, font, if latest then c.white else K.c.sub, "left", "bold")
	text(bg, w-reserve-9, 0, reserve, main, item.action, font, tints[item.kind], "right", "bold")
	if item.detail then
		text(bg, 11, main-4, w-22, h-main+1, item.detail, font-1, c.sub, "left", "regular")
	end
end

local function title(p, x, y, w, h, size)
	box(p, x, y+(h-15)/2, 3, 15, c.vermilion, 1)
	text(p, x+11, y, w-11, h, "플레이 기록", size, c.white, "left", "bold")
end

function Log.rail(card, state, w, bottom, portrait)
	local items = Log.entries(state)
	text(card, w-116, 9, 100, 28, "남은 패 " .. state.pile .. "장", 14, K.c.accent, "right", "bold")
	if portrait and items[1] then
		row(card, 14, 8, w-141, 30, { name=items[1].name, action=items[1].action, kind=items[1].kind }, true, false)
		return
	end
	title(card, 17, 9, w-140, 28, 16)
	if portrait or bottom < 78 then return end
	local y = 43
	for i, item in ipairs(items) do
		local h = if item.detail then 55 else 35
		if y+h > bottom then break end
		row(card, 13, y, w-26, h, item, i==1, false)
		y += h+2
	end
	if #items==0 then text(card, 17, y, w-34, 30, "아직 플레이가 없어요", 14, c.sub, "left", "regular") end
end

function Log.menu(panel, state, w, h, top)
	local items = Log.entries(state)
	title(panel, 24, top, w-48, 32, 18)
	local height = math.max(1, h-top-54)
	-- Open at a whole row boundary even in short landscape windows.
	local content, visible = 0, 0
	for _, item in ipairs(items) do
		content += if item.detail then 72 else 46
		if content <= height then visible = content end
	end
	local list = K.scroll(panel, 23, top+38, w-46, if visible>0 then visible else height, content, {}, "log")
	list.Name = "PlayRecords"
	if #items==0 then text(list, 4, 0, w-62, 40, "아직 플레이가 없어요", 16, c.sub) end
	local y = 0
	for i, item in ipairs(items) do
		local tall = if item.detail then 70 else 44
		row(list, 1, y, w-58, tall, item, i==1, true)
		y += tall+2
	end
end

return Log
