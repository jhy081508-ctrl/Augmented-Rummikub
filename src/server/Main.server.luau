-- RUMMY CHAOS server entrypoint.
-- Supports 2-4 players including optional bots, 2-win test mode toggle, disconnect auto-pass, and UserId reconnect snapshot restore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Chaos")
local C = require(shared:WaitForChild("Catalog"))
local Rules = require(shared:WaitForChild("Rules"))
local Season = require(shared:WaitForChild("Season"))
local Engine = require(script.Parent:WaitForChild("Engine"))(C, Rules)

local Dressing = require(script.Parent:WaitForChild("Dressing"))
local RoomBots = require(script.Parent:WaitForChild("RoomBots"))
local Lab = require(script.Parent:WaitForChild("Lab"))
local labs, labSequence = {}, 0
local reactions = Instance.new("RemoteEvent")
reactions.Name = "Reactions"
reactions.Parent = shared
Players.CharacterAutoLoads = false

local remote = Instance.new("RemoteEvent")
remote.Name = "Match"

local rng = Random.new()
local function now()
	return workspace:GetServerTimeNow()
end

local suggest = require(script.Parent:WaitForChild("Suggest"))(Rules.MeldValidator)
local rooms, joined, limits = {}, {}, {}
local serial = 0
local function token()
	serial += 1
	return serial
end

-- The browser has no seats. Only an active game holds a disconnected seat.
local function directory()
	local list = {}
	for id, r in pairs(rooms) do
		table.insert(
			list,
			{ id = id, host = r.seats[1].name, count = #r.seats, botCount = RoomBots.count(r), playing = r.match ~= nil, hints = r.hints, testMode = r.testMode }
		)
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

local function seatOf(r, player)
	if r then
		for i, v in ipairs(r.seats) do
			if v.player == player then
				return i
			end
		end
	end
	return 0
end

local function send(player, err, candidate, bonus)
	local lab = labs[player]
	if lab then
		local view = lab.match:view(1)
		view.session = lab.session
		view.lab = true
		view.count = 2
		view.error = err
		view.profile = Dressing.view(player)
		view.players[1].name = player.DisplayName
		view.players[1].wear = Dressing.style(player)
		view.players[2].name = "야간 경비원 · 봇"
		remote:FireClient(player, view)
		return
	end

	local r = joined[player]
	local seat = seatOf(r, player)
	local test = r and r.testMode or false
	local s = if r and r.match
		then r.match:view(seat)
		else {
			version = C.version,
			phase = "lobby",
			seat = seat,
			players = {},
			targetVP = if test then C.testTarget else C.target,
		}
	s.session = if r then r.session else 0
	s.count = if r then #r.seats else 0
	s.profile = Dressing.view(player, s.phase == "lobby")
	s.bonus = bonus
	s.error = err
	s.testMode = test
	if r then
		s.roomId = r.id
		s.botCount = RoomBots.count(r)
		s.soloBots = r.match ~= nil and seat > 0 and s.botCount == #r.seats - 1
		s.hints = r.hints and not s.eclipsed
		s.suggested = candidate
		for i, v in ipairs(r.seats) do
			local p = s.players[i] or {}
			p.name = v.name
			p.bot, p.botId = v.bot, v.botId
			p.botName, p.botIcon = v.botName, v.botIcon
			p.wear = if v.bot then {} else Dressing.style(v.player)
			p.disconnected = not v.bot and v.player == nil
			s.players[i] = p
		end
	else
		s.rooms = directory()
	end
	remote:FireClient(player, s)
end

local function settleCosmetics(r)
	local match = r.match
	if not match or not match.winner or r.testMode or r.paidSession == r.session then return end
	r.paidSession = r.session
	local receipt = (game.JobId or "offline") .. "/" .. r.session
	for index, seat in ipairs(r.seats) do
		if seat.player and not seat.bot and seat.playedSession == r.session then
			Dressing.reward(seat.player, receipt, r.session, Season.snapshot(match, index))
		end
	end
end

local function broadcast(r, refreshList)
	settleCosmetics(r)
	for player, current in pairs(joined) do
		if not labs[player] and player.Parent == Players and (current == r or (refreshList and not current)) then
			send(player)
		end
	end
end

local function compact(r)
	for i = #r.seats, 1, -1 do
		if not r.seats[i].player and not r.seats[i].bot then
			table.remove(r.seats, i)
		end
	end
	-- A room always has a human host. Never promote a bot or keep a
	-- bot-only game alive after the last human leaves.
	if #r.seats == RoomBots.count(r) then
		table.clear(r.seats)
	elseif r.seats[1].bot then
		for i, v in ipairs(r.seats) do
			if v.player then
				table.insert(r.seats, 1, table.remove(r.seats, i))
				break
			end
		end
	end
	r.botState = nil
	r.session = token()
	if #r.seats == 0 then
		rooms[r.id] = nil
		for player, current in pairs(joined) do
			if current == r then
				joined[player] = false
			end
		end
	end
end

local function detach(player, disconnect)
	local r = joined[player]
	local seat = seatOf(r, player)
	if disconnect then
		joined[player] = nil
	else
		joined[player] = false
	end
	if not r then
		return
	end
	if seat > 0 then
		r.seats[seat].player = nil
		if r.match then
			r.match:setDisconnected(seat, true, now())
			for _, v in ipairs(r.seats) do
				if v.player then
					broadcast(r, false)
					return
				end
			end
		end
		compact(r)
	end
	broadcast(r, true)
end

Players.PlayerRemoving:Connect(function(player)
	labs[player], limits[player] = nil, nil
	detach(player, true)
	task.spawn(Dressing.leave, player)
end)

remote.OnServerEvent:Connect(function(player, action)
	if type(action) ~= "table" then
		return
	end
	local t = now()
	local rate = limits[player]
	if not rate or t - rate.t >= 1 then
		rate = { t = t, n = 0 }
		limits[player] = rate
	end
	rate.n += 1
	if rate.n > 15 then
		return
	end

	local op = action.op
	if op == "hello" then
		if joined[player] ~= nil then
			send(player)
			return
		end
		joined[player] = false
		for _, r in pairs(rooms) do
			if not r.match then
				continue
			end
			for i, v in ipairs(r.seats) do
				if v.uid == player.UserId then
					v.player = player
					joined[player] = r
					r.match:setDisconnected(i, false, t)
					break
				end
			end
		end
		Dressing.join(player, function(personal)
			if joined[player] == nil then
				return
			end
			if personal or labs[player] or not joined[player] then
				send(player)
			else
				broadcast(joined[player], false)
			end
		end)
		if joined[player] then
			broadcast(joined[player], false)
		else
			send(player)
		end
		return
	end
	local r = joined[player]
	if r == nil then
		return
	end
	local lab = labs[player]
	local session = if lab then lab.session elseif r then r.session else 0
	if action.session ~= session then
		return
	end
	local seat = seatOf(r, player)
	if op == "passClaim" or op == "promoRedeem" or op == "promoCreate" or op == "promoRevoke" or op == "promoList"
		or (op == "studioTopUp" and game:GetService("RunService"):IsStudio()) then
		if lab or (r and r.match) then
			send(player, "대기실에서 이용할 수 있어요.")
			return
		end
		local bonus = Dressing.bonus(player, action, t)
		bonus.op = op
		if joined[player] ~= nil and player.Parent == Players then send(player, nil, nil, bonus) end
		return
	elseif op == "coinBuy" or op == "closetRetry" then
		if lab or (r and r.match) then
			send(player, "대기실에서 구매할 수 있어요.")
			return
		end
		if op == "closetRetry" then
			Dressing.retry(player, t)
		else
			local message = Dressing.buy(player, action.key or action.pack, t)
			if joined[player] ~= nil and player.Parent == Players then send(player, message) end
		end
		return
	elseif op == "equip" then
		if not Dressing.equip(player, action.slot, action.id) then
			send(player, "사용할 수 없는 꾸미기 아이템이에요.")
		elseif r then
			broadcast(r, false)
		else
			send(player)
		end
		return
	elseif op == "emote" then
		if (r and seat == 0) or not Dressing.react(player, action.id, t) then
			return
		end
		if not r then
			reactions:FireClient(player, session, 1, action.id)
		else
			for other, current in pairs(joined) do
				if current == r then
					reactions:FireClient(other, session, seat, action.id)
				end
			end
		end
		return
	elseif op == "labStart" then
		if not Dressing.isAdmin(player) or (r and r.match) then
			return
		end
		if lab and t < lab.restartAt then
			return
		end
		local nextLab = Lab.new(Engine, C, action.ids, rng:NextInteger(1, 2147483646), t)
		if not nextLab then
			send(player, "증강 선택을 다시 확인하세요.")
			return
		end
		labSequence += 1
		nextLab.session = -labSequence
		nextLab.restartAt = t + 0.6
		labs[player] = nextLab

		if r then
			detach(player, false)
		end
		send(player)
		return
	elseif op == "labExit" and lab then
		labs[player] = nil
		send(player)
		return
	elseif lab then
		local err = lab.match:command(1, action, t)
		if lab.match.active == 2 then
			lab.botAt = t + 1.4
		end
		send(player, err)
		return
	end

	if not r then
		if op == "roomCreate" then
			local id = token()
			r = { id = id, session = id, seats = {}, hints = action.hints == true, testMode = false }
			rooms[id] = r
		elseif op == "roomJoin" and type(action.id) == "number" then
			r = rooms[action.id]
			if not r then
				send(player, "이미 닫힌 방이에요.")
				return
			end
			if r.match then
				if action.watch == true then
					joined[player] = r
					send(player)
				else
					send(player, "이미 시작한 경기예요.")
				end
				return
			end
			if action.watch or #r.seats >= C.seats then
				send(player, "방 목록을 다시 확인하세요.")
				return
			end
		else
			return
		end
		table.insert(r.seats, { uid = player.UserId, name = player.DisplayName, player = player })
		joined[player] = r
		broadcast(r, true)
		return
	end
	local match = r.match
	if op == "roomLeave" and (not match or seat == 0 or #r.seats == RoomBots.count(r) + 1) then
		detach(player, false)
		return
	end
	if seat == 0 then
		return
	end
	if not match then
		if seat ~= 1 then
			return
		end
		if op == "addBot" then
			if action.size ~= #r.seats or #r.seats >= C.seats or not RoomBots.add(r, token()) then return end
		elseif op == "removeBot" then
			if not RoomBots.remove(r, action.botId) then return end
		elseif op == "setMode" then
			r.testMode = action.testMode == true
		elseif op == "setHints" then
			r.hints = action.hints == true
		elseif op == "start" and #r.seats >= C.minSeats and action.size == #r.seats then
			r.session = token()
			r.botState = {}
			r.match = Engine.new(
				rng:NextInteger(1, 2147483646),
				t,
				#r.seats,
				{ target = if r.testMode then C.testTarget else C.target, review = true }
			)
		else
			return
		end
		broadcast(r, true)
		return
	end
	if match.phase == "over" or match.phase == "review" then
		return
	end
	if op == "suggest" then
		if
			not r.hints
			or match.players[seat].eclipsed
			or match.phase ~= "turn"
			or match.active ~= seat
			or match.turnId ~= action.turnId
			or match.matchId ~= action.matchId
		then
			return
		end
		local v = r.seats[seat]
		if v.nextHint and v.nextHint > t then
			return
		end
		v.nextHint = t + 1
		local p = match.players[seat]
		local board = suggest(
			match.board,
			Engine.MatchState.playableHand(p),
			match.tiles,
			p.owned,
			p.combos,
			Engine.MatchState.specialRemaining(match, p),
			seat
		)
		send(player, if board then nil else "지금 추천할 조합을 찾지 못했어요.", board)
		return
	end
	local err = match:command(seat, action, t)
	if err then
		send(player, err)
	else
		if op == "play" or op == "draw" or op == "pickDraw" then
			r.seats[seat].playedSession = r.session
		end
		broadcast(r, false)
	end
end)

remote.Parent = shared
while true do
	task.wait(0.15)
	local t = now()
	for player, lab in pairs(labs) do
		if Lab.tick(lab, t) then
			send(player)
		end
	end
	for _, r in pairs(rooms) do
		local match = r.match
		if not match then
			continue
		end
		if match.phase == "over" then
			if t >= match.deadline then
				r.match = nil
				for player, current in pairs(joined) do
					if current == r and seatOf(r, player) == 0 then
						joined[player] = false
					end
				end
				compact(r)
				broadcast(r, true)
			end
		elseif match:tick(t) or RoomBots.tick(r, t, Engine, suggest) then
			broadcast(r, false)
		end
	end
end
