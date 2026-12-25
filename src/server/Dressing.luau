-- Profile state is ephemeral in Studio and for admins. No saves while loading,
-- and no client-supplied ownership or price can unlock a cosmetic.
local Players = game:GetService("Players")
local Marketplace = game:GetService("MarketplaceService")
local Run = game:GetService("RunService")
local Store = game:GetService("DataStoreService")
local Wardrobe = require(game:GetService("ReplicatedStorage"):WaitForChild("Chaos"):WaitForChild("Wardrobe"))
local Config = require("./CommerceConfig")
local Lab = require("./Lab")
local Dressing = {}
local profiles = {}
local saving = 0
local store
if not Run:IsStudio() and game.GameId > 0 then
	store = Store:GetDataStore("MidnightWardrobe_v1")
end

function Dressing.isAdmin(player)
	return Lab.allowed(
		Run:IsStudio(),
		game.PrivateServerId,
		game.CreatorType == Enum.CreatorType.User,
		game.CreatorId,
		player.UserId,
		Config.admins
	)
end

local function configured()
	local ids = {}
	if Config.salesEnabled and game.GameId > 0 and not Run:IsStudio() then
		local seen = {}
		for pack, id in pairs(Config.passes) do
			if type(id) == "number" and id > 0 and id % 1 == 0 and not seen[id] then
				seen[id] = true
				ids[pack] = id
			end
		end
	end
	return ids
end
local ids = configured()

local function owns(player, id)
	local ok, yes = pcall(Marketplace.UserOwnsGamePassAsync, Marketplace, player.UserId, id)
	return ok and yes == true, ok
end

function Dressing.join(player, refresh)
	if profiles[player] then
		return
	end
	local admin = Dressing.isAdmin(player)
	local owned = { house = true }
	if admin then
		for _, pack in ipairs(Wardrobe.packs) do
			owned[pack.key] = true
		end
	end
	local p =
		{ owned = owned, admin = admin, wear = Wardrobe.clean(owned), busy = not admin, refresh = refresh, dirty = false }
	profiles[player] = p
	if admin then
		return
	end
	task.spawn(function()
		local saved, canSave = nil, true
		if store then
			local ok, data = pcall(store.GetAsync, store, tostring(player.UserId))
			if ok then
				saved = data
			else
				canSave = false
			end
		end
		for pack, id in pairs(ids) do
			local yes, ok = owns(player, id)
			if not ok then
				canSave = false
			end
			owned[pack] = yes
		end
		if profiles[player] ~= p then
			return
		end
		p.busy = false
		p.save = canSave
		p.wear = Wardrobe.clean(owned, saved)
		refresh()
	end)
end

function Dressing.view(player)
	local p = profiles[player]
	if not p then
		return nil
	end
	return {
		wear = p.wear,
		owned = p.owned,
		admin = p.admin,
		busy = p.busy,
		passes = ids,
		sessionOnly = p.admin or not store or not p.save,
	}
end

function Dressing.style(player)
	local p = profiles[player]
	return p and p.wear
end

function Dressing.equip(player, slot, id)
	local p = profiles[player]
	if not p or p.busy or slot == "emote" or not Wardrobe.canWear(p.owned, slot, id) then
		return false
	end
	p.wear[slot] = id
	p.dirty = true
	return true
end

function Dressing.react(player, id, now)
	local p = profiles[player]
	if not p or now < (p.nextEmote or 0) or not Wardrobe.canWear(p.owned, "emote", id) then
		return false
	end
	p.nextEmote = now + 3
	return true
end

function Dressing.leave(player)
	local p = profiles[player]
	profiles[player] = nil
	if store and p and p.dirty and p.save and not p.admin then
		saving += 1
		local data = table.clone(p.wear)
		for attempt = 1, 3 do
			local ok = pcall(store.UpdateAsync, store, tostring(player.UserId), function()
				return data
			end)
			if ok then
				saving -= 1
				return
			end
			if attempt < 3 then
				task.wait(attempt)
			end
		end
		saving -= 1
		warn("Wardrobe save failed")
	end
end

Marketplace.PromptGamePassPurchaseFinished:Connect(function(player, id, purchased)
	local p = profiles[player]
	if not p or p.admin or not purchased then
		return
	end
	for pack, passId in pairs(ids) do
		if id == passId and owns(player, passId) and profiles[player] == p and player.Parent == Players then
			p.owned[pack] = true
			p.refresh()
			return
		end
	end
end)
game:BindToClose(function()
	local pending = 0
	for player in pairs(table.clone(profiles)) do
		pending += 1
		task.spawn(function()
			Dressing.leave(player)
			pending -= 1
		end)
	end
	while pending > 0 or saving > 0 do
		task.wait()
	end
end)
return Dressing
