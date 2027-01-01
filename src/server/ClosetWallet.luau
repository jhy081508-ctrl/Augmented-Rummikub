-- Server-only. These transforms are pure and may be retried by UpdateAsync.
-- Legacy balances, bundles and outfits survive the move to individual items.
local Wallet = { welcome = 0, couponValue = 1000 }
local receiptLimit = 32

local function integer(value)
	return type(value) == "number" and value >= 0 and value % 1 == 0
end

function Wallet.read(value, season, now)
	if value == nil then
		value = { version = 1, coins = Wallet.welcome, unlocked = {}, receipts = {} }
	end
	if type(value) ~= "table" or value.version ~= 1 or not integer(value.coins)
		or type(value.unlocked) ~= "table" or type(value.receipts) ~= "table"
		or (value.coupons ~= nil and type(value.coupons) ~= "table")
		or (value.purchases ~= nil and type(value.purchases) ~= "table")
		or (value.serial ~= nil and not integer(value.serial)) then
		return nil
	end
	local copy = table.clone(value)
	copy.unlocked = table.clone(value.unlocked)
	copy.receipts = table.clone(value.receipts)
	copy.serial = value.serial or 0
	-- This history is separate from the short rolling list of match receipts.
	-- Clone it only on a paid order, never prune it when a season ends.
	copy.purchases = value.purchases or {}
	copy.coupons = {}
	for key, use in pairs(value.coupons or {}) do
		if type(use) ~= "table" or not integer(use.untilTime) or not integer(use.count) then return nil end
		if use.untilTime > now then copy.coupons[key] = table.clone(use) end
	end
	copy.pass = season.read(value.pass, season.week(now))
	if not copy.pass then return nil end
	return copy
end

-- Called exclusively by MarketplaceService.ProcessReceipt on the server.
-- The paid amount comes from Roblox, never a prompt or a client RemoteEvent.
function Wallet.fromReceipt(receipt, products, robux)
	if type(receipt) ~= "table" or receipt.CurrencyType ~= robux
		or not integer(receipt.PlayerId) or receipt.PlayerId < 1
		or not integer(receipt.ProductId) or not products[receipt.ProductId]
		or type(receipt.PurchaseId) ~= "string" or receipt.PurchaseId == ""
		or not integer(receipt.CurrencySpent) or receipt.CurrencySpent < 1 then return nil end
	return {
		kind = "robux", uid = receipt.PlayerId, purchaseId = receipt.PurchaseId,
		product = receipt.ProductId, amount = receipt.CurrencySpent,
	}
end

function Wallet.apply(previous, order, wardrobe)
	local season, now = wardrobe.Season, order.now
	local record = Wallet.read(previous, season, now)
	if not record then return nil, "invalid" end
	if order.kind == "robux" then
		local mark = tostring(order.product) .. "/" .. tostring(order.amount)
		local last = record.purchases[order.purchaseId]
		if last ~= nil then
			return record, if last == mark then "recorded" else "conflict"
		end
		-- One UpdateAsync writes both the grant and its idempotency key.
		record.purchases = table.clone(record.purchases)
		record.purchases[order.purchaseId] = mark
		record.coins += order.amount
		return record, "ok"
	elseif order.kind == "buy" then
		if not wardrobe.product(order.key) then return record, "invalid" end
		local cost, grant = wardrobe.quote(record.unlocked, order.key)
		if not cost then return record, "owned" end
		if cost > order.quoted then return record, "changed" end
		if record.coins < cost then return record, "short" end
		record.coins -= cost
		record.unlocked[grant] = true
		return record, "ok", cost
	elseif order.kind == "match" then
		if table.find(record.receipts, order.receipt) then return record, "recorded" end
		local xp = season.advance(record.pass, order.result, season.week(now))
		table.insert(record.receipts, order.receipt)
		if #record.receipts > receiptLimit then table.remove(record.receipts, 1) end
		return record, "ok", xp
	elseif order.kind == "claim" then
		local amount = season.claimable(record.pass)
		if amount <= 0 then return record, "empty" end
		record.pass.claimed = season.level(record.pass)
		record.coins += amount
		return record, "ok", amount
	elseif order.kind == "redeem" then
		-- Serial belongs to the account. A repeated click with an old serial
		-- is a retry. Only a fresh redemption can consume another beta use.
		if order.serial ~= record.serial then return record, "stale" end
		local ticket = order.ticket
		if not ticket or ticket.untilTime <= now or (ticket.user ~= 0 and ticket.user ~= order.uid) then
			return record, "expired"
		end
		local use = record.coupons[ticket.id] or { count = 0, untilTime = ticket.untilTime }
		if use.count >= ticket.limit then return record, "spent" end
		use.count += 1
		record.coupons[ticket.id] = use
		record.serial += 1
		record.coins += Wallet.couponValue
		return record, "ok", ticket.limit - use.count
	end
	return record, "invalid"
end

return Wallet
