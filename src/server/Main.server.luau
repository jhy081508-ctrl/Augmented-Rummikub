-- RUMMY CHAOS v3.0 server entrypoint.
-- Supports 2-4 human players, 2-win test mode toggle, disconnect auto-pass, and UserId reconnect snapshot restore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Chaos")
local C = require(shared:WaitForChild("Catalog"))
local Rules = require(shared:WaitForChild("Rules"))
local Engine = require(script.Parent:WaitForChild("Engine"))(C, Rules)

Players.CharacterAutoLoads = false

local remote = Instance.new("RemoteEvent")
remote.Name = "Match"

local rng = Random.new()
local function now()
	return workspace:GetServerTimeNow()
end

local match
local session = 0
local testMode = false
local seats = {} -- [seat] = Player (during lobby or active match)
local seatUserIds = {} -- [seat] = UserId (locked during active match for reconnect!)
local seatNames = {} -- [seat] = DisplayName
local joined = {}
local limits = {}

local function seatedCount()
	local n = 0
	for i = 1, C.seats do
		if seats[i] then
			n += 1
		end
	end
	return n
end

local function connectedCount()
	local n = 0
	local maxSeats = if match then match.seats else C.seats
	for i = 1, maxSeats do
		if seats[i] and seats[i].Parent == Players then
			n += 1
		end
	end
	return n
end

local function seatForPlayer(player)
	for i = 1, C.seats do
		if seats[i] == player then
			return i
		end
	end
	return 0
end

local function seatForUserId(userId)
	for i = 1, C.seats do
		if seatUserIds[i] == userId then
			return i
		end
	end
	return 0
end

local function fillLobby()
	for _, player in ipairs(Players:GetPlayers()) do
		if not joined[player] or seatForPlayer(player) ~= 0 then
			continue
		end
		for i = 1, C.seats do
			if not seats[i] then
				seats[i] = player
				seatUserIds[i] = player.UserId
				seatNames[i] = player.DisplayName
				break
			end
		end
	end
end

local function compactLobbySeats()
	local nextSeats, nextIds, nextNames = {}, {}, {}
	local idx = 0
	for i = 1, C.seats do
		if seats[i] and seats[i].Parent == Players then
			idx += 1
			nextSeats[idx] = seats[i]
			nextIds[idx] = seats[i].UserId
			nextNames[idx] = seats[i].DisplayName
		end
	end
	seats, seatUserIds, seatNames = nextSeats, nextIds, nextNames
end

local function send(player, err)
	local seat = seatForPlayer(player)
	local s
	if match then
		s = match:view(seat)
	else
		s = {
			version = C.version,
			phase = "lobby",
			seat = seat,
			players = {},
			targetVP = if testMode then C.testTarget else C.target,
			testMode = testMode,
		}
	end
	s.session = session
	s.error = err
	s.count = seatedCount()
	s.testMode = testMode
	local total = if match then #match.players else C.seats
	for i = 1, total do
		local p = s.players[i] or {}
		p.name = seatNames[i] or (if seats[i] then seats[i].DisplayName else "참가 대기")
		if match then
			p.disconnected = match.players[i].disconnected
		end
		s.players[i] = p
	end
	remote:FireClient(player, s)
end

local function broadcast()
	for player in pairs(joined) do
		if player.Parent == Players then
			send(player)
		end
	end
end

local function startMatch()
	local n = seatedCount()
	if n < C.minSeats then
		return
	end
	session += 1
	seatUserIds, seatNames = {}, {}
	for i = 1, n do
		seatUserIds[i] = seats[i].UserId
		seatNames[i] = seats[i].DisplayName
	end
	local seed = rng:NextInteger(1, 2147483646)
	local targetVP = if testMode then C.testTarget else C.target
	match = Engine.new(seed, now(), n, { target = targetVP })
end

local function resetLobby()
	match = nil
	session += 1
	seats, seatUserIds, seatNames = {}, {}, {}
	fillLobby()
	if seatedCount() == C.seats then
		startMatch()
	end
	broadcast()
end

Players.PlayerRemoving:Connect(function(player)
	joined[player] = nil
	limits[player] = nil
	local seat = seatForPlayer(player)
	if seat == 0 then
		return
	end
	seats[seat] = nil
	if not match then
		compactLobbySeats()
		fillLobby()
		session += 1
		if seatedCount() == C.seats then
			startMatch()
		end
		broadcast()
		return
	end
	if match.phase == "over" then
		if connectedCount() == 0 then
			resetLobby()
		end
		return
	end
	-- §8: Disconnect -> auto-pass; keep seatUserId for reconnect; if all left -> end match.
	match:setDisconnected(seat, true, now())
	if connectedCount() == 0 then
		resetLobby()
		return
	end
	broadcast()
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

	if action.op == "hello" then
		if joined[player] then
			send(player)
			return
		end
		joined[player] = true
		if match then
			-- §8 Reconnect snapshot restore by UserId.
			local prevSeat = seatForUserId(player.UserId)
			if prevSeat > 0 then
				seats[prevSeat] = player
				seatNames[prevSeat] = player.DisplayName
				match:setDisconnected(prevSeat, false, t)
			end
			broadcast()
			return
		end
		fillLobby()
		session += 1
		if seatedCount() == C.seats then
			startMatch()
		end
		broadcast()
		return
	end

	local seat = seatForPlayer(player)
	if seat == 0 or action.session ~= session then
		return
	end

	if not match then
		if action.op == "setMode" and seat == 1 then
			testMode = action.testMode == true
			broadcast()
		elseif action.op == "start" and seat == 1 and seatedCount() >= C.minSeats and action.size == seatedCount() then
			startMatch()
			broadcast()
		end
		return
	end

	if match.phase == "over" then
		return
	end

	local err = match:command(seat, action, t)
	if err then
		send(player, err)
		return
	end
	broadcast()
end)

remote.Parent = shared

while true do
	task.wait(0.15)
	if not match then
		continue
	end
	local t = now()
	if match.phase == "over" then
		if t >= match.deadline then
			resetLobby()
		end
	elseif match:tick(t) then
		broadcast()
	end
end
