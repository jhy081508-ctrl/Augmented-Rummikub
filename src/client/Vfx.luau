-- RUMMY CHAOS v3.0 client visual effects for augments, collabs, attacks, shields, and victory.
-- All elements are strictly non-blocking (Active = false) inside the scaled root UI layer.

local TweenService = game:GetService("TweenService")
local K = require(script.Parent:WaitForChild("Kit"))

local Vfx = {}
local c = K.c
local box, text = K.box, K.text

local TIER_LABELS = { "S", "G", "P", "X" }
local activeCards = {}
local activeCutIn = nil

local function tween(inst, props, dur, style, dir)
	local ok, t = pcall(function()
		return TweenService:Create(
			inst,
			TweenInfo.new(dur or 0.22, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
			props
		)
	end)
	if ok and t then
		t:Play()
	end
	return t
end

local function makeNonBlocking(root)
	if root:IsA("GuiObject") then
		root.Active = false
	end
	for _, desc in ipairs(root:GetDescendants()) do
		if desc:IsA("GuiObject") then
			desc.Active = false
		end
	end
end

local function tierAccent(ev, cardDef)
	if ev.isCollab or ev.kind == "collab_unlock" then
		return if (ev.tier or 0) >= 4 then K.grades[4] else c.purple
	end
	if ev.kind == "attack" then
		return c.danger
	elseif ev.kind == "gold" then
		return c.gold
	elseif ev.kind == "block" or ev.kind == "reflect" then
		return c.blue
	elseif ev.kind == "convert" then
		return c.emerald
	elseif ev.kind == "rulebreak" then
		return Color3.fromHex("DF80FF")
	elseif ev.kind == "extra" or ev.kind == "round_win" or ev.kind == "match_win" or ev.kind == "luck" then
		return c.accent
	end
	local t = (ev.tier or (cardDef and cardDef.tier) or 1)
	return K.grades[math.clamp(t, 1, 4)]
end

local function addSheenSweep(parent, w, h, radius, dur)
	local sheen = box(parent, 0, 0, w, h, c.white, radius)
	sheen.Active = false
	sheen.ZIndex = parent.ZIndex + 1
	sheen.ClipsDescendants = true
	sheen.BackgroundTransparency = 0.78
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.50, 0.25),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Rotation = 26
	g.Offset = Vector2.new(-1.15, 0)
	g.Parent = sheen
	tween(g, { Offset = Vector2.new(1.15, 0) }, dur or 0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	return sheen
end

local function spawnRadialSparks(layer, cx, cy, count, dist, tint, size, dur, z)
	for i = 1, count do
		local ang = (i - 1) * (math.pi * 2 / count) + (i % 2) * 0.14
		local sp = K.spark(layer, cx, cy, size, if i % 2 == 0 then c.white else tint)
		sp.ZIndex = z or 36
		makeNonBlocking(sp)
		local tx = cx + math.cos(ang) * dist
		local ty = cy + math.sin(ang) * dist
		tween(sp, { Position = UDim2.fromOffset(tx - size / 2, ty - size / 2), Rotation = 90 }, dur or 0.48)
		task.delay(dur or 0.48, function()
			if sp.Parent then sp:Destroy() end
		end)
	end
end

local function restackCards(W)
	for i, entry in ipairs(activeCards) do
		if entry.frame and entry.frame.Parent then
			local targetX = (W - entry.w) * 0.5
			local targetY = 166 + (i - 1) * (entry.h + 8)
			tween(entry.frame, { Position = UDim2.fromOffset(targetX, targetY) }, 0.18)
		end
	end
end

-- Center-top spotlight banner for augment activations (max 3 stacked, readable 1.75s duration).
function Vfx.showActivation(layer, W, _H, ev, cardDef, playerName, reduceMotion)
	if not layer or not layer.Parent then
		return
	end
	local cw = if W < 800 then math.min(W - 28, 390) else 448
	local ch = if W < 800 then 64 else 70
	local accent = tierAccent(ev, cardDef)
	local tIdx = math.clamp(ev.tier or (cardDef and cardDef.tier) or 1, 1, 4)
	local tierCode = if ev.isCollab or ev.kind == "collab_unlock" then "C" else TIER_LABELS[tIdx]

	while #activeCards >= 3 do
		local oldest = table.remove(activeCards, 1)
		if oldest.frame and oldest.frame.Parent then
			oldest.frame:Destroy()
		end
	end

	local idx = #activeCards + 1
	local targetX = (W - cw) * 0.5
	local targetY = 166 + (idx - 1) * (ch + 8)
	local startY = if reduceMotion then targetY else targetY - 26

	local card = box(layer, targetX, startY, cw, ch, c.deep, 15)
	card.BackgroundTransparency = 0.03
	card.ZIndex = 32
	K.grad(card, accent:Lerp(c.bg, 0.62), c.deep, 12)
	K.stroke(card, accent, 2.2, 0.04)

	-- Accent bars flanking the spotlight card
	box(card, 0, 8, 5, ch - 16, accent, 3)
	box(card, cw - 5, 8, 5, ch - 16, accent, 3)

	-- Emblem (48x48 on desktop)
	local embSize = if W < 800 then 42 else 48
	K.emblem(card, 12, (ch - embSize) * 0.5, embSize, cardDef, accent)

	-- Top row: Tier badge + Name + Player
	local tx = embSize + 24
	K.pill(card, tx, 9, 30, 20, tierCode, accent, 12)
	local title = ev.name or (cardDef and cardDef.name) or "증강 발동"
	text(card, tx + 36, 6, cw - tx - 122, 26, title, 16, c.white, "left", "display")
	if playerName and playerName ~= "" then
		text(card, cw - 86, 9, 72, 20, playerName, 12, c.accent, "right", "bold")
	end

	-- Bottom row: Effect summary
	local msg = ev.text or ""
	text(card, tx, 34, cw - tx - 18, 26, msg, 13, accent:Lerp(c.white, 0.58), "left", "bold")

	if not reduceMotion then
		K.spark(card, cw - 16, 10, 15, c.white)
		K.spark(card, tx - 6, ch - 10, 12, accent)
		addSheenSweep(card, cw, ch, 15, 0.52)
	end

	makeNonBlocking(card)

	local entry = { frame = card, w = cw, h = ch }
	table.insert(activeCards, entry)
	restackCards(W)

	if not reduceMotion then
		local sc = Instance.new("UIScale")
		sc.Scale = 0.88
		sc.Parent = card
		tween(sc, { Scale = 1.0 }, 0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		tween(card, { Position = UDim2.fromOffset(targetX, targetY) }, 0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end

	task.delay(1.75, function()
		if card.Parent then
			if not reduceMotion then
				tween(card, { Position = UDim2.fromOffset(targetX, card.Position.Y.Offset - 18), BackgroundTransparency = 1 }, 0.24)
				task.wait(0.26)
			end
			if card.Parent then
				card:Destroy()
			end
		end
		local pos = table.find(activeCards, entry)
		if pos then
			table.remove(activeCards, pos)
			restackCards(W)
		end
	end)
end

-- Wide sleek cut-in ribbon for Collabs, X-tier augments, and Round/Match Wins (~1.85s).
function Vfx.showCutIn(layer, W, H, ev, cardDef, playerName, reduceMotion)
	if not layer or not layer.Parent then
		return
	end
	if activeCutIn and activeCutIn.Parent then
		activeCutIn:Destroy()
		activeCutIn = nil
	end

	local accent = tierAccent(ev, cardDef)
	local rw = math.min(W - 36, math.floor(W * 0.76))
	local rh = if W < 800 then 88 else 104
	local targetX = (W - rw) / 2
	local targetY = math.clamp(math.floor(H * 0.16), 86, 152)

	local heading
	if ev.kind == "match_win" then
		heading = "최종 우승!"
	elseif ev.kind == "round_win" then
		heading = "판 승리!"
	elseif ev.kind == "collab_unlock" then
		heading = "콜라보 완성!"
	elseif ev.isCollab then
		heading = "콜라보 발동!"
	elseif (ev.tier or 0) >= 4 then
		heading = "초월 발동!"
	else
		heading = "강력 발동!"
	end

	local ribbon = box(layer, targetX, targetY, rw, rh, c.deep, 19)
	ribbon.ZIndex = 34
	ribbon.BackgroundTransparency = 0.03
	K.grad(ribbon, accent:Lerp(c.bg, 0.48), c.deep, 0)
	K.stroke(ribbon, accent, 2.8, 0.0)

	local inner = box(ribbon, 5, 5, rw - 10, rh - 10, nil, 15)
	K.stroke(inner, c.white, 1, 0.56)

	local embSize = rh - 24
	if not reduceMotion then
		local sig = K.sigil(ribbon, 18 + embSize / 2, rh / 2, embSize + 30, accent, 0.36, false)
		tween(sig, { Rotation = 90 }, 1.85, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
		local halo = box(ribbon, 12, 6, embSize + 12, embSize + 12, nil, embSize)
		K.stroke(halo, c.white, 1.5, 0.38)
	end
	K.emblem(ribbon, 18, 12, embSize, cardDef, accent)

	local tx = embSize + 40
	K.pill(ribbon, tx, 14, 122, 22, heading, accent, 12)
	if playerName and playerName ~= "" then
		text(ribbon, rw - 164, 14, 144, 22, playerName, 14, c.accent, "right", "bold")
	end

	local mainTitle = ev.name or (cardDef and cardDef.name) or ev.text or ""
	text(ribbon, tx, 38, rw - tx - 26, 36, mainTitle, if W < 800 then 22 else 29, c.white, "left", "display")
	local sub = ev.text or ""
	if sub ~= mainTitle then
		text(ribbon, tx, rh - 28, rw - tx - 26, 22, sub, 13, accent:Lerp(c.white, 0.55), "left", "bold")
	end

	if not reduceMotion then
		K.spark(ribbon, rw - 34, rh * 0.48, 26, c.white)
		K.spark(ribbon, rw - 68, rh * 0.24, 16, accent)
		addSheenSweep(ribbon, rw, rh, 19, 0.65)
	end

	local sc = Instance.new("UIScale")
	sc.Scale = if reduceMotion then 1 else 0.70
	sc.Parent = ribbon

	makeNonBlocking(ribbon)
	activeCutIn = ribbon

	if not reduceMotion then
		tween(sc, { Scale = 1.0 }, 0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		local cx = targetX + rw / 2
		local cy = targetY + rh / 2
		local wave = box(layer, targetX, targetY, rw, rh, nil, 19)
		wave.ZIndex = 33
		wave.Active = false
		K.stroke(wave, accent, 3.5, 0.12)
		local ws = Instance.new("UIScale")
		ws.Parent = wave
		wave.AnchorPoint = Vector2.new(0.5, 0.5)
		wave.Position = UDim2.fromOffset(cx, cy)
		tween(ws, { Scale = 1.22 }, 0.42)
		for _, child in ipairs(wave:GetChildren()) do
			if child:IsA("UIStroke") then
				tween(child, { Transparency = 1 }, 0.42)
			end
		end
		task.delay(0.45, function()
			if wave.Parent then wave:Destroy() end
		end)
		spawnRadialSparks(layer, cx, cy, 10, math.min(200, rw * 0.42), accent, 18, 0.58, 36)
	end

	task.delay(1.85, function()
		if ribbon.Parent then
			if not reduceMotion then
				tween(sc, { Scale = 1.08 }, 0.22)
				tween(ribbon, { BackgroundTransparency = 1 }, 0.22)
				task.wait(0.24)
			end
			if ribbon.Parent then
				ribbon:Destroy()
			end
		end
		if activeCutIn == ribbon then
			activeCutIn = nil
		end
	end)
end

-- Category-specific visual effect burst for unmistakable augment feedback.
function Vfx.playCategoryFx(layer, W, H, ev, scoreRects, tableRect, reduceMotion)
	if reduceMotion or not layer or not layer.Parent then
		return
	end
	local kind = ev.kind
	local targetRect = ev.seat and scoreRects and scoreRects[ev.seat]
	local cx = if targetRect then (targetRect.x + targetRect.w * 0.5) elseif tableRect then (tableRect.x + tableRect.w * 0.5) else W * 0.5
	local cy = if targetRect then (targetRect.y + targetRect.h * 0.5) elseif tableRect then (tableRect.y + tableRect.h * 0.5) else H * 0.45

	if kind == "attack" then
		-- Crimson expanding blast rings + sharp spark burst on target
		for i = 1, 2 do
			local r0 = 26 + i * 10
			local ring = box(layer, cx - r0 / 2, cy - r0 / 2, r0, r0, nil, r0)
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromOffset(cx, cy)
			ring.ZIndex = 36
			K.stroke(ring, if i == 1 then c.danger else c.gold, 3.5, 0.05)
			local rs = Instance.new("UIScale")
			rs.Parent = ring
			tween(rs, { Scale = 2.6 + i * 0.6 }, 0.38 + i * 0.08)
			for _, ch in ipairs(ring:GetChildren()) do
				if ch:IsA("UIStroke") then tween(ch, { Transparency = 1 }, 0.38 + i * 0.08) end
			end
			makeNonBlocking(ring)
			task.delay(0.5, function() if ring.Parent then ring:Destroy() end end)
		end
		spawnRadialSparks(layer, cx, cy, 8, 66, c.danger, 14, 0.42, 36)
	elseif kind == "block" then
		-- Cyan crystalline diamond shield barrier on defender
		local shield = K.diamond(layer, cx, cy, 62, c.blue, 0.72)
		shield.ZIndex = 36
		K.stroke(shield, Color3.fromHex("A8F5FF"), 3.2, 0.05)
		local sc = Instance.new("UIScale")
		sc.Scale = 0.5
		sc.Parent = shield
		makeNonBlocking(shield)
		tween(sc, { Scale = 1.45 }, 0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		task.delay(0.28, function()
			if shield.Parent then
				tween(shield, { BackgroundTransparency = 1 }, 0.26)
				for _, ch in ipairs(shield:GetChildren()) do
					if ch:IsA("UIStroke") then tween(ch, { Transparency = 1 }, 0.26) end
				end
				task.delay(0.28, function() if shield.Parent then shield:Destroy() end end)
			end
		end)
	elseif kind == "reflect" then
		-- Diagonal icy mirror slash flashing across defender
		local slash = box(layer, cx - 72, cy - 4, 144, 8, Color3.fromHex("B9F6FF"), 4)
		slash.Rotation = -28
		slash.ZIndex = 37
		K.stroke(slash, c.blue, 2, 0.1)
		makeNonBlocking(slash)
		tween(slash, { BackgroundTransparency = 1, Size = UDim2.fromOffset(190, 3) }, 0.34)
		spawnRadialSparks(layer, cx, cy, 6, 54, c.blue, 14, 0.38, 37)
		task.delay(0.36, function() if slash.Parent then slash:Destroy() end end)
	elseif kind == "gold" then
		-- Rising gold coin fountain from player scorecard
		for i = 1, 6 do
			local dx = (i - 3.5) * 16
			local coin = box(layer, cx + dx - 7, cy, 14, 14, c.gold, 7)
			coin.ZIndex = 36
			K.stroke(coin, c.white, 1.2, 0.25)
			makeNonBlocking(coin)
			tween(coin, { Position = UDim2.fromOffset(cx + dx * 1.6 - 7, cy - 48 - (i % 3) * 16), BackgroundTransparency = 1 }, 0.56 + i * 0.04)
			task.delay(0.8, function() if coin.Parent then coin:Destroy() end end)
		end
	elseif kind == "joker" or kind == "convert" then
		-- Violet-emerald star swirl pulsing above the hand rack
		local rx = W * 0.5
		local ry = H - 140
		local tint = if kind == "convert" then c.emerald else c.purple
		local sig = K.sigil(layer, rx, ry, 108, tint, 0.30, false)
		sig.ZIndex = 35
		makeNonBlocking(sig)
		tween(sig, { Rotation = 120 }, 0.65)
		spawnRadialSparks(layer, rx, ry, 8, 78, tint, 16, 0.52, 36)
		task.delay(0.68, function() if sig.Parent then sig:Destroy() end end)
	elseif kind == "extra" then
		-- Horizontal golden speed streaks zooming across screen
		for i = 1, 4 do
			local sy = math.floor(H * (0.28 + i * 0.12))
			local streak = box(layer, -180, sy, 220, 4, if i % 2 == 0 then c.accent else c.gold, 2)
			streak.BackgroundTransparency = 0.25
			streak.ZIndex = 35
			makeNonBlocking(streak)
			tween(streak, { Position = UDim2.fromOffset(W + 60, sy), BackgroundTransparency = 1 }, 0.38 + i * 0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.7, function() if streak.Parent then streak:Destroy() end end)
		end
	elseif kind == "rulebreak" then
		-- Electric violet sparks along the felt table border
		local r = tableRect or { x = 40, y = 180, w = W - 80, h = H * 0.42 }
		local glowBorder = box(layer, r.x, r.y, r.w, r.h, nil, 19)
		glowBorder.ZIndex = 34
		local st = K.stroke(glowBorder, Color3.fromHex("E287FF"), 3.5, 0.08)
		makeNonBlocking(glowBorder)
		tween(st, { Transparency = 1 }, 0.62)
		for i = 0, 3 do
			local px = r.x + r.w * (0.15 + i * 0.23)
			spawnRadialSparks(layer, px, r.y + 8, 3, 28, Color3.fromHex("9CF4FF"), 12, 0.44, 36)
			spawnRadialSparks(layer, px, r.y + r.h - 8, 3, 28, Color3.fromHex("E287FF"), 12, 0.44, 36)
		end
		task.delay(0.65, function() if glowBorder.Parent then glowBorder:Destroy() end end)
	elseif kind == "luck" then
		-- Spinning gold sparkle ring
		local sig = K.sigil(layer, cx, cy, 88, c.gold, 0.25, false)
		sig.ZIndex = 36
		makeNonBlocking(sig)
		tween(sig, { Rotation = 180 }, 0.58)
		spawnRadialSparks(layer, cx, cy, 6, 56, c.accent, 14, 0.46, 36)
		task.delay(0.62, function() if sig.Parent then sig:Destroy() end end)
	end
end

-- Floating callout badge popping from a player's scorecard rectangle.
function Vfx.playerBurst(layer, rect, label, tint, reduceMotion)
	if not layer or not layer.Parent or not rect then
		return
	end
	local bw = 118
	local bh = 30
	local sx = rect.x + rect.w - bw - 8
	local sy = rect.y + 8
	local badge = box(layer, sx, sy, bw, bh, tint, 10)
	badge.ZIndex = 36
	K.stroke(badge, c.white, 1.2, 0.30)
	text(badge, 4, 0, bw - 8, bh, label, 14, c.deep, "center", "display")
	makeNonBlocking(badge)

	if not reduceMotion then
		local sc = Instance.new("UIScale")
		sc.Scale = 0.65
		sc.Parent = badge
		tween(sc, { Scale = 1.08 }, 0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		tween(badge, { Position = UDim2.fromOffset(sx, sy - 28) }, 0.80)
	end
	task.delay(0.95, function()
		if badge.Parent then
			badge:Destroy()
		end
	end)
end

-- Fast energy orb traveling from attacker scorecard to target scorecard.
function Vfx.attackBeam(layer, fromRect, toRect, tint, reduceMotion)
	if reduceMotion or not layer or not layer.Parent or not fromRect or not toRect then
		return
	end
	local x1 = fromRect.x + fromRect.w / 2
	local y1 = fromRect.y + fromRect.h / 2
	local x2 = toRect.x + toRect.w / 2
	local y2 = toRect.y + toRect.h / 2

	local orb = box(layer, x1 - 12, y1 - 12, 24, 24, tint, 12)
	orb.ZIndex = 37
	orb.Active = false
	K.stroke(orb, c.white, 2, 0.1)
	K.spark(orb, 12, 12, 28, c.white)
	makeNonBlocking(orb)

	tween(orb, { Position = UDim2.fromOffset(x2 - 12, y2 - 12) }, 0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.28, function()
		if orb.Parent then
			orb:Destroy()
		end
		if layer.Parent then
			local ring = box(layer, x2 - 20, y2 - 20, 40, 40, nil, 20)
			ring.ZIndex = 37
			ring.Active = false
			K.stroke(ring, tint, 3.5, 0.05)
			local rs = Instance.new("UIScale")
			rs.Parent = ring
			tween(rs, { Scale = 2.4 }, 0.30)
			for _, ch in ipairs(ring:GetChildren()) do
				if ch:IsA("UIStroke") then
					tween(ch, { Transparency = 1 }, 0.30)
				end
			end
			task.delay(0.32, function()
				if ring.Parent then ring:Destroy() end
			end)
		end
	end)
end

-- Light up and punch an owned augment chip inside the always-visible Augment Strip.
function Vfx.pulseChip(chip, tint, reduceMotion)
	if not chip or not chip.Parent then
		return
	end
	local stroke = chip:FindFirstChildOfClass("UIStroke")
	if stroke then
		local prevColor = stroke.Color
		local prevThick = stroke.Thickness
		stroke.Color = tint or c.white
		stroke.Thickness = 3.2
		task.delay(0.65, function()
			if stroke.Parent then
				tween(stroke, { Color = prevColor, Thickness = prevThick }, 0.28)
			end
		end)
	end
	if not reduceMotion then
		local sc = chip:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		sc.Parent = chip
		sc.Scale = 1.26
		tween(sc, { Scale = 1.0 }, 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end
end

return Vfx
