-- Local, in-memory substitutes for players, remotes and account services.
-- Both server scripts below are inserted verbatim by scripts/server.cjs.
local requireFile = require
local C = requireFile("./src/shared/Catalog")
local Wardrobe = requireFile("./src/shared/Wardrobe")
local modules = {
	Catalog = C,
	RoomBots = requireFile("./src/server/RoomBots"),
	Suggest = requireFile("./src/server/Suggest"),
	Rules = requireFile("./src/shared/Rules"),
	Wardrobe = Wardrobe,
	Engine = requireFile("./src/server/Engine"),
	["./Lab"] = requireFile("./src/server/Lab"),
	["./CommerceConfig"] = requireFile("./src/server/CommerceConfig"),
}
modules.Lab = modules["./Lab"]
local function signal()
	local event = {}
	function event:Connect(fn)
		self.fire = fn
	end
	return event
end
local function boot(studio, private)
	local clock = 0
	local oldProfiles, clients, remotes, online = {}, {}, {}, {}
	local PlayerService = {
		PlayerRemoving = signal(),
		GetPlayers = function()
			return online
		end,
	}
	local storeWrites, marketCalls = 0, 0
	local storage = {}
	function storage:GetAsync(id)
		return oldProfiles[id]
	end
	function storage:UpdateAsync(id, fn)
		storeWrites += 1
		oldProfiles[id] = fn(oldProfiles[id])
	end
	local market = { PromptGamePassPurchaseFinished = signal() }
	function market:UserOwnsGamePassAsync()
		marketCalls += 1
		error("Sales must stay disabled in this build")
	end
	local folder = {
		WaitForChild = function(_, key)
			return key
		end,
	}
	local services = {
		Players = PlayerService,
		MarketplaceService = market,
		DataStoreService = {
			GetDataStore = function()
				return storage
			end,
		},
		ReplicatedStorage = {
			WaitForChild = function()
				return folder
			end,
		},
		RunService = {
			IsStudio = function()
				return studio
			end,
		},
	}
	local game = { GameId = 921, CreatorType = "User", CreatorId = 1, PrivateServerId = private }
	function game:GetService(id)
		return assert(services[id], id)
	end
	function game:BindToClose(fn)
		self.close = fn
	end
	local task = {
		spawn = function(fn, ...)
			fn(...)
		end,
		wait = function()
			coroutine.yield()
		end,
	}
	local Enum = { CreatorType = { User = "User" } }
	local script = { Parent = folder }
	local function require(key)
		return assert(modules[key], key)
	end
	local workspace = {
		GetServerTimeNow = function()
			return clock
		end,
	}
	local Random = {
		new = function()
			return {
				NextInteger = function()
					return 8910
				end,
			}
		end,
	}
	local Instance = {}
	function Instance.new(class)
		assert(class == "RemoteEvent")
		local obj = { OnServerEvent = signal() }
		function obj:FireClient(player, view, seat, id)
			local data = assert(clients[player])
			if self.Name == "Match" then
				data.view = view
				data.updates += 1
			else
				assert(self.Name == "Reactions" and view == data.view.session)
				data.reacts += 1
				data.actor = seat
				data.emote = id
			end
		end
		table.insert(remotes, obj)
		return obj
	end

	modules.Dressing = (function()
		-- INSERT DRESSING
		return nil
	end)()
	local thread = coroutine.create(function()
		-- INSERT SERVER
	end)
	local function advance(seconds)
		clock += seconds
		local success, message = coroutine.resume(thread)
		assert(success, message)
	end
	advance(0)
	local match
	for _, signal in ipairs(remotes) do
		if signal.Name == "Match" then
			match = signal.OnServerEvent.fire
		end
	end
	assert(match)
	local function action(c, op, args, elapsed)
		local data = args or {}
		clock += elapsed or 0.11
		data.op = op
		data.session = data.session or (c.view and c.view.session)
		match(c.player, data)
		return c.view
	end
	local function join(userId)
		local p = { UserId = userId, DisplayName = "Seat " .. userId, Parent = PlayerService }
		local c = { player = p, updates = 0, reacts = 0 }
		clients[p] = c
		table.insert(online, p)
		action(c, "hello")
		return c
	end
	local function leave(c)
		table.remove(online, table.find(online, c.player))
		PlayerService.PlayerRemoving.fire(c.player)
		c.player.Parent = nil
	end
	local function verify(count)
		game.close()
		assert(marketCalls == 0 and storeWrites == count)
	end
	return join, leave, action, advance, verify, market
end

local config = modules["./CommerceConfig"]
assert(config.salesEnabled == false)
for _, id in pairs(config.passes) do
	assert(id == 0)
end
assert(#Wardrobe.packs == 7 and #Wardrobe.styles == 22 and #Wardrobe.emotes == 16)
local Lab = modules.Lab
assert(not Lab.allowed(false, "", true, 1, 1, { [1] = true }))
assert(not Lab.allowed(false, nil, true, 1, 1, { [1] = true }))
assert(not Lab.allowed(false, "lab", false, 1, 1, {}))
assert(Lab.allowed(false, "lab", false, 1, 2, { [2] = true }))
assert(not Lab.build(C, { "A001", "A001" }) and not Lab.build(C, { "A999" }))
assert(not Lab.build(C, { "A001", "A002", "A003", "A004", "A005", "A006", "A007", "A008" }))
do
	local join, leave, action, advance, verify, market = boot(false, "")
	local a, b = join(1), join(2)
	action(a,"roomCreate")
	assert(not a.view.hints and #b.view.rooms==1)
	action(b,"roomCreate",{hints=true})
	assert(b.view.hints and a.view.count==1 and not a.view.hints)
	action(b,"roomLeave")
	action(b,"roomJoin",{id=a.view.roomId})
	action(b,"setHints",{hints=true})
	assert(not a.view.hints)
	action(a,"setHints",{hints=true})
	assert(b.view.hints)
	assert(not a.view.profile.admin and next(a.view.profile.passes) == nil)
	action(a, "labStart", { ids = { "A083" } })
	assert(not a.view.lab and a.view.count == 2)
	market.PromptGamePassPurchaseFinished.fire(a.player, 1, true)
	for _, item in ipairs(Wardrobe.styles) do
		local result = action(a, "equip", { slot = "tile", id = item.id })
		assert((result.error == nil) == (item.pack == "house"))
	end
	assert(action(a, "equip", { slot = "felt", id = "sage" }).profile.wear.felt == "sage")
	assert(action(a, "equip", { slot = "gold", id = "sage" }).error)
	action(a, "emote", { id = 16 })
	assert(b.reacts == 0)
	action(a, "emote", { id = 4 })
	action(a, "emote", { id = 1 })
	assert(b.reacts == 1 and a.reacts == 1 and b.emote == 4)
	advance(3.1)
	action(a, "emote", { id = 2 })
	assert(b.reacts == 2 and b.actor == 1)
	leave(a)
	a = join(1)
	assert(a.view.profile.wear.felt == "sage" and not a.view.profile.owned.space)
	assert(b.view.seat == 1)
	action(a,"roomJoin",{id=b.view.roomId})
	action(b, "start", { size = 2 })
	assert(b.view.phase == "draft1")
	for i = 1, 2 do
		action(a, "pick", { slot = 1 })
		action(b, "pick", { slot = 1 })
		advance(0.2)
	end
	assert(a.view.phase == "turn" and #a.view.hand == 12)
	local seat = a.view.seat
	local hand = table.concat(a.view.hand, ",")
	leave(a)
	a = join(1)
	assert(a.view.seat == seat and table.concat(a.view.hand, ",") == hand)
	assert(a.view.profile.wear.felt == "sage")
	local active=if a.view.active==a.view.seat then a else b
	local before=active.updates
	action(active,"suggest",{turnId=active.view.turnId,matchId=active.view.matchId})
	assert(active.updates==before+1 and (active.view.suggested or active.view.error))
	local viewer = join(3)
	action(viewer,"roomJoin",{id=b.view.roomId,watch=true})
	assert(viewer.view.seat == 0 and #viewer.view.hand == 0 and #viewer.view.visible == 0)
	action(viewer, "emote", { id = 1 })
	assert(b.reacts == 2)
	verify(1)
end
print("PASS public lobby, persistence, sales lock, reactions, reconnect and spectator view")
for _, studio in ipairs({ false, true }) do
	local join, leave, action, advance, verify = boot(studio, "private")
	local admin, other = join(1), join(2)
	action(admin,"roomCreate")
	action(other,"roomJoin",{id=admin.view.roomId})
	assert(admin.view.profile.admin and other.view.profile.admin == studio)
	local lobbySession = admin.view.session
	for _, style in ipairs(Wardrobe.styles) do
		for _, slot in ipairs(Wardrobe.slots) do
			local state = action(admin, "equip", { slot = slot, id = style.id })
			assert(not state.error and state.profile.wear[slot] == style.id)
		end
	end
	for i = 1, #Wardrobe.emotes do
		action(admin, "emote", { id = i }, 3.1)
		assert(other.emote == i)
	end
	action(admin, "labStart", { ids = C.comboById.C046.requiredIds })
	assert(admin.view.lab and admin.view.seat == 1 and other.view.phase == "lobby" and other.view.count == 1)
	local previous = other.updates
	action(admin, "emote", { id = 9 }, 3.1)
	assert(other.reacts == 16 and admin.reacts == 17)
	action(admin, "draw", { session = lobbySession })
	assert(admin.view.active == 1)
	action(admin, "draw")
	assert(admin.view.active == 2)
	advance(1.6)
	assert(admin.view.active == 1 and previous == other.updates)
	action(admin, "labStart", { ids = { "A114" } })
	assert(admin.view.players[1].build[1] == "A114")
	local friend = join(3)
	action(friend,"roomJoin",{id=other.view.roomId})
	action(other, "start", { size = 2 })
	assert(other.view.phase == "draft1" and admin.view.lab)
	action(admin, "labExit")
	action(admin,"roomJoin",{id=other.view.roomId,watch=true})
	assert(admin.view.phase == "draft1" and admin.view.seat == 0 and #admin.view.offer == 0)
	assert(#friend.view.players == 2 and #friend.view.players[1].build == 0)
	leave(admin)
	verify(0)
end
print("PASS Studio and private lab, all 66 cosmetic slots + 16 reactions, public match isolation, no admin saves")

do
	local join, leave, action, advance = boot(false, "")
	local host, guest, viewer = join(51), join(52), join(53)
	action(host, "roomCreate")
	local id = host.view.roomId
	action(host, "addBot", {size=1})
	local botId = host.view.players[2].botId
	assert(botId and not host.view.players[2].disconnected and viewer.view.rooms[1].botCount == 1)
	action(host, "addBot", {size=1})
	assert(host.view.count == 2)
	action(guest, "roomJoin", {id=id})
	action(guest, "removeBot", {botId=botId})
	action(guest, "addBot", {size=3})
	assert(guest.view.count == 3 and guest.view.botCount == 1)
	action(host, "removeBot", {botId=botId})
	action(host, "addBot", {size=2})
	action(host, "removeBot", {botId=botId})
	assert(guest.view.players[3].botId ~= botId and guest.view.count == 3)
	action(host, "addBot", {size=3})
	action(host, "addBot", {size=4})
	assert(host.view.count == 4)
	action(host, "roomLeave")
	assert(guest.view.seat == 1 and guest.view.count == 3 and guest.view.botCount == 2)
	action(guest,"start",{size=3})
	action(viewer, "roomJoin", {id=id,watch=true})
	assert(viewer.view.seat==0 and not viewer.view.soloBots and guest.view.soloBots)
	for _ = 1, 2 do
		action(guest, "pick", {slot=1})
		advance(0.1) advance(1) advance(0.2)
	end
	assert(guest.view.phase=="turn" and viewer.view.phase=="turn" and #viewer.view.hand==0)
	for _=1,15 do
		local v=guest.view
		if v.pendingDrawPick then action(guest,"pickDraw",{pick=1})
		elseif v.active==1 then action(guest,"draw") end
		advance(1.5)
	end
	assert(guest.view.turnId >= 4 and not guest.view.players[2].disconnected)
	action(guest, "roomLeave")
	assert(guest.view.rooms and #guest.view.rooms==0 and viewer.view.rooms and #viewer.view.rooms==0)
	action(host,"roomCreate")
	action(host,"addBot",{size=1})
	action(guest,"roomJoin",{id=host.view.roomId})
	leave(host)
	assert(guest.view.seat==1 and guest.view.players[2].bot)
	leave(guest)
	assert(#viewer.view.rooms == 0)
	print("PASS host controls, stale removals, bot draft and turns, host transfer, solo exit and spectator cleanup")
end
