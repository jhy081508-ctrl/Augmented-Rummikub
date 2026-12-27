-- RUMMY CHAOS Midnight client visual effects for augments, collabs, attacks, shields, and victory.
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

local function eventSummary(ev)
	local msg=ev.text or ""
	local prefix=(ev.name or "").." · "
	if ev.name and string.sub(msg,1,#prefix)==prefix then return string.sub(msg,#prefix+1) end
	return msg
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
	local msg = eventSummary(ev)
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
	local rh = if ev.jackpot then 108 elseif W < 800 then 88 else 104
	local targetX = (W - rw) / 2
	local targetY = math.clamp(math.floor(H * 0.16), 86, 152)

	local heading
	if ev.jackpot then
		heading = "잭팟 당첨!"
	elseif ev.kind == "match_win" then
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
	if ev.jackpot then
		for reel=1,3 do
			local cell=box(ribbon,tx+(reel-1)*36,38,31,34,c.accent,6)
			local digit=text(cell,0,0,31,34,"7",26,c.deep,"center","display")
			if not reduceMotion then
				for step=1,4+reel*3 do
					task.delay(step*0.047,function()
						if not digit.Parent then return end
						digit.Text=if step==4+reel*3 then "7" else tostring((step*3+reel)%10)
					end)
				end
			end
		end
		text(ribbon,tx+116,38,rw-tx-132,36,"JACKPOT",26,c.white,"left","display")
	else
		text(ribbon, tx, 38, rw - tx - 26, 36, mainTitle, if W < 800 then 22 else 29, c.white, "left", "display")
	end
	local sub = eventSummary(ev)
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

-- Ingredient seals converge, the crest breaks open, then a themed spray fans out.
-- Keep one readable focal point even when one commit emits a dozen attack events.
local headline
local function burstTheme(id)
	if id=="C049" then return Color3.fromHex("FFCD58"),{7,14,7} end
	if id=="C050" then return Color3.fromHex("8CDAFF"),{24,14,24} end
	if id=="C047" then return Color3.fromHex("FF8045"),{17,1,20} end
	if id=="C048" then return Color3.fromHex("7DFADA"),{42,14,41} end
	if id == "C045" then
		return Color3.fromHex("78F3CA"), { 41, 43, 11 }
	end
	if id == "C046" then
		return Color3.fromHex("FFC260"), { 19, 36, 6 }
	end
	if id == "C036" or id == "C021" or id == "C001" or id == "C002" then
		return c.danger, { 1, 17, 20 }
	end
	if id == "C004" or id == "C022" or id == "C037" or id == "C015" or id == "C027" then
		return c.purple, { 33, 34, 7 }
	end
	if id == "C012" or id == "C013" or id == "C025" or id == "C034" then
		return c.blue, { 22, 5, 23 }
	end
	if id == "C026" or id == "C038" then
		return c.emerald, { 31, 29, 30 }
	end
	if id == "C041" or id == "C042" or id == "C044" then
		return c.purple, { 39, 37, 44 }
	end
	if id == "C035" then
		return c.gold, { 14, 32, 4 }
	end
	if id == "C039" then
		return c.accent, { 3, 27, 28 }
	end
	if id == "C030" or id == "C040" then
		return c.emerald, { 48, 40, 12 }
	end
	return c.gold, { 36, 10, 15 }
end

local function streaks(parent, cx, cy, reach, tint)
	for i = 1, 18 do
		local a = (i + 0.15) * math.pi / 9
		local dx, dy = math.cos(a), math.sin(a)
		local length = reach * (0.18 + (i % 4) * 0.052)
		local far = reach * (0.78 + (i % 3) * 0.1)
		local thick = if i % 3 == 0 then 4 else 2
		local trail =
			box(parent, cx - length / 2 + dx * 70, cy + dy * 70, length, thick, if i % 2 == 0 then tint else c.white, 2)
		trail.ZIndex = 2
		trail.Rotation = math.deg(a)
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new(1, 0.12)
		fade.Parent = trail
		tween(
			trail,
			{ Position = UDim2.fromOffset(cx + dx * far, cy + dy * far), Size = UDim2.fromOffset(3, 1), BackgroundTransparency = 1 },
			0.32 + (i % 3) * 0.08,
			Enum.EasingStyle.Quad
		)
	end
end

function Vfx.finale(layer, W, H, ev, recipe, who, reduced, C)
	if not layer or not layer.Parent or not recipe then
		return
	end
	if headline then
		headline:Destroy()
	end
	local Art = require(script.Parent:WaitForChild("Art"))
	local tint, spray = burstTheme(recipe.id)
	local unlock = ev.kind == "collab_unlock"
	local holder = box(layer, 0, 0, W, H, nil)
	holder.Name = "Collab " .. recipe.id
	holder.ZIndex = 12
	headline = holder
	local cx, cy = W * 0.5, math.floor(H * 0.41)
	local bw = math.min(W - 54, 650)
	local bh = if reduced then 82 else 130
	if reduced then
		cy = math.min(148, H * 0.25)
	end
	local banner = box(holder, cx - bw / 2, cy - bh / 2, bw, bh, c.bg, 15)
	banner.ZIndex = 4
	K.grad(banner, tint:Lerp(c.deep, 0.7), c.deep, 16)
	K.stroke(banner, tint, 2, 0.18)
	local caption = if unlock then "콜라보 완성" else "콜라보 발동"
	local offset = if reduced then 86 else 142
	if not reduced then
		K.trim(banner, bw, bh, tint)
		K.sigil(banner, 68, 65, 104, tint, 0.52, false)
		for i = 1, #recipe.requiredIds do
			K.diamond(banner, bw - 15 - i * 14, 25, 7, tint, 0.14)
		end
		local bar = box(banner, offset, 81, bw - offset - 30, 1, tint)
		bar.BackgroundTransparency = 0.62
	end
	text(
		banner,
		offset,
		if reduced then 6 else 13,
		bw - offset - 94,
		23,
		caption .. "    /    " .. who,
		15,
		tint,
		"left",
		"display"
	)
	text(
		banner,
		offset,
		if reduced then 28 else 31,
		bw - offset - 18,
		if reduced then 42 else 48,
		recipe.name,
		if reduced then 24 elseif W < 700 then 27 else 35,
		c.white,
		"left",
		"display"
	)
	if not reduced then
		local line = if ev.kind == "combo" then eventSummary(ev) else recipe.summary
		text(banner, offset, 84, bw - offset - 25, 34, line or recipe.name, 16, tint:Lerp(c.white, 0.6), "left", "bold")
	end
	local d = bh - 14
	K.emblem(banner, 8, 7, d, recipe, tint)
	if not reduced then
		banner.Visible = false
		local bg = box(holder, 0, 0, W, H, c.deep)
		bg.BackgroundTransparency = 1
		tween(bg, { BackgroundTransparency = 0.62 }, 0.21)
		local halo = box(holder, cx - 140, cy - 140, 280, 280, nil)
		halo.ZIndex = 2
		K.sigil(halo, 140, 140, 260, tint, 0.21, true)
		tween(halo, { Rotation = 62 }, 1.12, Enum.EasingStyle.Quart)
		local seals = box(holder, 0, 0, W, H, nil)
		seals.ZIndex = 3
		local count = #recipe.requiredIds
		for i, id in ipairs(recipe.requiredIds) do
			local a = (i - 1) * math.pi * 2 / count - 1.1
			local x = cx + math.cos(a) * math.min(234, W * 0.34)
			local y = cy + math.sin(a) * math.min(155, H * 0.23)
			local coin = box(seals, x - 40, y - 40, 80, 80, c.tile, 40)
			K.stroke(coin, tint, 2, 0.08)
			K.emblem(coin, 6, 6, 68, C.byId[id], tint)
			coin.Rotation = math.cos(a) * 32
			tween(
				coin,
				{ Rotation = 0, Position = UDim2.fromOffset(cx - 40, cy - 40) },
				0.32 + i * 0.026,
				Enum.EasingStyle.Quart,
				Enum.EasingDirection.In
			)
		end
		task.delay(0.43, function()
			if not holder.Parent then
				return
			end
			seals:Destroy()
			halo:Destroy()
			banner.Visible = true
			local from = banner.Position
			banner.Position = UDim2.fromOffset(cx - bw / 2 - 80, cy - bh / 2)
			tween(banner, { Position = from }, 0.26, Enum.EasingStyle.Back)
			addSheenSweep(banner, bw, bh, 15, 0.6)
			streaks(holder, cx, cy, math.min(W * 0.45, 490), tint)
			if recipe.id=="C050" then
				for i=-3,3 do
					task.delay((3-math.abs(i))*0.09,function()
						if not holder.Parent then return end
						spawnRadialSparks(holder,cx+i*math.min(W*0.12,116),cy+94,if i==0 then 24 else 8,
							if i==0 then 165 else 65,if i==0 then c.gold else tint,10,0.42,5)
					end)
				end
			elseif recipe.id=="C047" then
				for i=-1,1 do
					task.delay((i+1)*0.13,function()
						if not holder.Parent then return end
						local x=cx+i*math.min(W*0.31,320)
						spawnRadialSparks(holder,x,cy+105,16,142,if i==0 then c.gold else tint,13,0.46,5)
					end)
				end
			elseif recipe.id=="C048" or recipe.id=="C049" then
				for i=1,(if recipe.id=="C049" then 21 else 16) do
					local direction=if i%2==0 then 1 else -1
					local coin=Art.icon(holder,14,cx+direction*W*0.46,cy+math.sin(i*2)*H*0.32,34)
					if coin then
						coin.ZIndex=5
						tween(coin,{Position=UDim2.fromOffset(cx-17,cy+100),Rotation=direction*340,ImageTransparency=1},0.36+i*0.038,Enum.EasingStyle.Quad,Enum.EasingDirection.In)
					end
				end
			end
			spawnRadialSparks(holder, cx, cy, 24, math.min(W * 0.46, 470), tint, 12, 0.58, 3)
			for i = 1, 3 do
				local radius = 100 + i * 18
				local wave = box(holder, cx - radius / 2, cy - radius / 2, radius, radius, nil, 500)
				local stroke = K.stroke(wave, tint, 5 - i, 0.15)
				wave.ZIndex = 2
				local endSize = H * (0.57 + 0.18 * i)
				tween(
					wave,
					{ Size = UDim2.fromOffset(endSize, endSize), Position = UDim2.fromOffset(
						cx - endSize / 2,
						cy - endSize / 2
					) },
					0.39 + i * 0.09,
					Enum.EasingStyle.Quart
				)
				tween(stroke, { Transparency = 1, Thickness = 1 }, 0.46 + i * 0.09)
			end
			for i = 1, 12 do
				local a = math.pi * 2 * i / 12 + 0.13
				local dir = Vector2.new(math.cos(a), math.sin(a))
				local reach = math.min(480, W * 0.47) * (0.76 + (i % 3) * 0.11)
				local size = 32 + (i % 3) * 9
				local token = Art.icon(holder, spray[i % 3 + 1], cx - size / 2, cy - size / 2, size)
				if token then
					token.ZIndex = 3
					tween(
						token,
						{
							Position = UDim2.fromOffset(
								cx + dir.X * reach - size / 2,
								cy + dir.Y * reach * 0.55 - size / 2
							),
							Rotation = dir.X * 160,
						},
						0.61,
						Enum.EasingStyle.Quart
					)
					task.delay(0.44, function()
						if token.Parent then
							tween(token, { ImageTransparency = 1 }, 0.36)
						end
					end)
				end
			end
			tween(bg, { BackgroundTransparency = 1 }, 0.91)
		end)
	end
	task.delay(if reduced then 1.75 else 2.02, function()
		if not holder.Parent then
			return
		end
		if not reduced then
			tween(
				banner,
				{ Position = UDim2.fromOffset(cx - bw / 2, -bh - 10) },
				0.24,
				Enum.EasingStyle.Quart,
				Enum.EasingDirection.In
			)
			task.wait(0.25)
		end
		holder:Destroy()
		if headline == holder then
			headline = nil
		end
	end)
end

-- Paper confetti from both sides. Used only for wins and really big plays.
function Vfx.confetti(layer, W, H, count, reduced)
	if reduced or not layer or not layer.Parent then return end
	local shades = { "FF4777", "FFD93B", "35D66B", "3FA9FF", "C46BFF", "FF9A3D" }
	for i = 1, count do
		local side = if i % 2 == 0 then 1 else -1
		local size = 9 + i % 4 * 4
		local bit = box(layer, W / 2 + side * W * 0.5, H * 0.72, size, size * (0.5 + i % 3 * 0.3), Color3.fromHex(shades[i % #shades + 1]), 3)
		bit.ZIndex = 38
		bit.Active = false
		local peakX = W / 2 + side * W * (0.46 - (i * 37 % 100) / 100 * 0.5)
		local peakY = H * (0.08 + (i * 53 % 100) / 100 * 0.4)
		local rise = 0.42 + i % 5 * 0.05
		tween(bit, { Position = UDim2.fromOffset(peakX, peakY), Rotation = side * 260 }, rise)
		task.delay(rise, function()
			if not bit.Parent then return end
			tween(bit, { Position = UDim2.fromOffset(peakX + side * 26, H + 30), Rotation = side * 700 }, 1.15 + i % 4 * 0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
			task.delay(1.6, function()
				if bit.Parent then bit:Destroy() end
			end)
		end)
	end
end

-- One big word that pops, holds and leaves: turn starts and praise.
local shout
function Vfx.shout(layer, W, H, word, sub, tint, reduced)
	if not layer or not layer.Parent then return end
	if shout and shout.Parent then shout:Destroy() end
	local w, h = math.min(W - 24, 560), if sub then 122 else 92
	local host = box(layer, W / 2, H * 0.36, w, h, nil)
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.ZIndex = 35
	shout = host
	local size = if W < 700 then 56 else 64
	K.outline(K.fit(text(host, 0, 0, w, 84, word, size, tint, "center", "display"), 26), c.deep, 6)
	if sub then
		K.outline(K.fit(text(host, 0, 82, w, 34, sub, 24, c.white, "center", "display"), 14), c.deep, 3)
	end
	makeNonBlocking(host)
	if not reduced then
		local sc = Instance.new("UIScale")
		sc.Scale = 0.3
		sc.Parent = host
		host.Rotation = -7
		tween(sc, { Scale = 1 }, 0.3, Enum.EasingStyle.Back)
		tween(host, { Rotation = -2 }, 0.3, Enum.EasingStyle.Back)
		spawnRadialSparks(layer, W / 2, H * 0.36, 12, math.min(W * 0.4, 260), tint, 20, 0.5, 34)
	end
	task.delay(if reduced then 0.9 else 1.05, function()
		if not host.Parent then return end
		if not reduced then
			tween(host, { Position = UDim2.fromOffset(W / 2, H * 0.36 - 60) }, 0.16)
			local sc = host:FindFirstChildOfClass("UIScale")
			if sc then tween(sc, { Scale = 0.2 }, 0.16) end
			task.wait(0.17)
		end
		if host.Parent then host:Destroy() end
		if shout == host then shout = nil end
	end)
end

return Vfx
