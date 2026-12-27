-- RUMMY CHAOS visual effects: cut-ins, hits, wins and signature moves.
-- Painted parts on a layer above the page. Nothing on it takes input, and
-- without textures every effect falls back to its name plate and words.
local TweenService = game:GetService("TweenService")
local K = require(script.Parent:WaitForChild("Kit"))
local Art = require(script.Parent:WaitForChild("Art"))

local Vfx = {}
local c, box, text = K.c, K.box, K.text
local hex = Color3.fromHex
local Ease, Dir = Enum.EasingStyle, Enum.EasingDirection

local function tween(v, props, dur, style, dir)
	if v then
		TweenService:Create(v, TweenInfo.new(dur or 0.22, style or Ease.Quad, dir or Dir.Out), props):Play()
	end
end

local function untouchable(root)
	if root:IsA("GuiObject") then root.Active = false end
	for _, v in ipairs(root:GetDescendants()) do
		if v:IsA("GuiObject") then v.Active = false end
	end
end

-- A painted part placed by its centre.
local function put(p, name, x, y, w, h, tint, fade, z, turn)
	local v = Art.part(p, name, x, y, w, h, tint, fade)
	if v then
		v.AnchorPoint = Vector2.new(0.5, 0.5)
		v.ZIndex = z or 36
		v.Rotation = turn or 0
	end
	return v
end

local function swell(v, w, h, dur, style, dir)
	tween(v, { Size = UDim2.fromOffset(w, h) }, dur, style or Ease.Quart, dir)
end

-- Fade out after a while, then leave the screen.
local function melt(v, wait, dur)
	if not v then return end
	task.delay(wait, function()
		if not v.Parent then return end
		tween(v, { ImageTransparency = 1 }, dur)
		task.delay(dur, function()
			if v.Parent then v:Destroy() end
		end)
	end)
end

local function later(host, wait, fn)
	task.delay(wait, function()
		if host.Parent then fn() end
	end)
end

local function dissolve(root, dur, keep)
	for _, v in ipairs(root:GetDescendants()) do
		if v == keep then continue end
		if v:IsA("ImageLabel") then
			tween(v, { ImageTransparency = 1 }, dur)
		elseif v:IsA("TextLabel") then
			tween(v, { TextTransparency = 1 }, dur)
		elseif v:IsA("UIStroke") then
			tween(v, { Transparency = 1 }, dur)
		elseif v:IsA("Frame") and v.BackgroundTransparency < 1 then
			tween(v, { BackgroundTransparency = 1 }, dur)
		end
	end
end

---- Building blocks -----------------------------------------------------------

local function ring(p, x, y, from, to, tint, dur, z, fade)
	local v = put(p, "wave", x, y, from, from, tint, fade or 0.05, z)
	swell(v, to, to, dur, Ease.Quart)
	melt(v, dur * 0.3, dur * 0.7)
end

local function light(p, x, y, from, to, tint, dur, z)
	local v = put(p, "glow", x, y, from, from, tint, 0.05, z)
	swell(v, to, to, dur * 0.5)
	melt(v, dur * 0.35, dur * 0.65)
	return v
end

-- Crystal splinters or star glints thrown outwards.
local function spray(p, name, x, y, n, reach, tint, size, dur, z)
	for i = 1, n do
		local a = (i + i % 3 * 0.31) * math.pi * 2 / n
		local far = reach * (0.62 + i * 7 % 5 * 0.095)
		local d = size * (0.7 + i % 3 * 0.28)
		local slim = if name == "shard" then 0.6 else 1
		local turn = math.deg(a) + 90
		local v = put(p, name, x, y, d * slim, d, if i % 3 == 0 then c.white else tint, 0, z, turn)
		tween(v, {
			Position = UDim2.fromOffset(x + math.cos(a) * far, y + math.sin(a) * far),
			Rotation = turn + (if i % 2 == 0 then 130 else -110),
		}, dur, Ease.Quart)
		swell(v, d * slim * 0.35, d * 0.35, dur, Ease.Quad, Dir.In)
		melt(v, dur * 0.55, dur * 0.45)
	end
end

local function boom(p, x, y, d, tint, z)
	z = z or 36
	light(p, x, y, d * 0.7, d * 2.1, tint, 0.42, z)
	local star = put(p, "impact", x, y, d * 0.3, d * 0.3, tint:Lerp(c.white, 0.5), 0, z + 1, math.floor(x * 7 + y) % 90)
	swell(star, d * 1.15, d * 1.15, 0.16)
	melt(star, 0.11, 0.2)
	ring(p, x, y, d * 0.3, d * 1.9, tint, 0.44, z)
	spray(p, "shard", x, y, 9, d * 1.05, tint, d * 0.26, 0.52, z + 1)
end

-- One blade stroke: a coloured arc with a white edge on top.
local function cut(p, x, y, w, turn, tint, wait, z)
	later(p, wait or 0, function()
		z = z or 37
		for i, layer in ipairs({ { tint, 1, 0.2 }, { c.white, 0.62, 0.13 } }) do
			local v = put(p, "slash", x, y, w * 0.22, w * 0.4 * layer[2], layer[1], 0, z + i, turn)
			swell(v, w, w * 0.4 * layer[2], 0.12)
			melt(v, layer[3], 0.18)
		end
		spray(p, "flare", x, y, 4, w * 0.4, tint, w * 0.16, 0.34, z)
	end)
end

local function bolt(p, x, y, w, h, tint, turn, z)
	local v = put(p, "bolt", x, y, w, h, tint:Lerp(c.white, 0.45), 0, z or 37, turn)
	if not v then return end
	light(p, x, y, h * 0.5, h * 1.1, tint, 0.3, (z or 37) - 1)
	for i, fade in ipairs({ 0.7, 0, 0.5 }) do
		later(v, i * 0.045, function() v.ImageTransparency = fade end)
	end
	melt(v, 0.2, 0.16)
end

-- Tongues of fire that climb, stretch and thin out, each with a hotter heart.
local function flames(p, x, y, w, h, tint, n, z)
	z = z or 36
	for i = 1, n do
		local fx = x + ((i - 0.5) / n - 0.5) * w
		local tall = h * (0.7 + i * 3 % 5 * 0.12)
		later(p, i * 5 % 4 * 0.05, function()
			for heart = 0, 1 do
				local s = tall * (1 - heart * 0.46)
				local v = put(p, "flame", fx, y - s * 0.28, s * 0.8, s * 0.56, if heart == 1 then tint:Lerp(c.white, 0.7) else K.rich(tint), heart * 0.1, z + heart, (i % 3 - 1) * 7)
				tween(v, { Position = UDim2.fromOffset(fx, y - s * 0.56), Size = UDim2.fromOffset(s * 0.72, s * 1.12) }, 0.5)
				melt(v, 0.24, 0.3)
			end
		end)
	end
end

local function puffs(p, x, y, n, reach, tint, size, z)
	for i = 1, n do
		local a = i * math.pi * 2 / n + 0.4
		local d = size * (0.8 + i % 3 * 0.2)
		local v = put(p, "smoke", x, y, d * 0.4, d * 0.4, tint, 0.1, z or 35, i * 67)
		tween(v, { Position = UDim2.fromOffset(x + math.cos(a) * reach, y + math.sin(a) * reach * 0.7), Size = UDim2.fromOffset(d, d), Rotation = i * 67 + 40 }, 0.55, Ease.Quart)
		melt(v, 0.22, 0.36)
	end
end

-- Straight ray between two points with a hit at the far end.
local function lance(p, x1, y1, x2, y2, thick, tint, z)
	local dx, dy = x2 - x1, y2 - y1
	local len, turn = math.sqrt(dx * dx + dy * dy) * 1.3, math.deg(math.atan2(dy, dx))
	light(p, x1, y1, thick, thick * 2.6, tint, 0.4, z)
	for i, part in ipairs({ { tint, 1 }, { tint:Lerp(c.white, 0.4), 0.62 }, { c.white, 0.3 } }) do
		local v = put(p, "streak", (x1 + x2) / 2, (y1 + y2) / 2, len, 4, part[1], 0, z + i, turn)
		swell(v, len, thick * part[2] * 1.5, 0.11)
		melt(v, 0.17, 0.2)
	end
	later(p, 0.09, function() boom(p, x2, y2, thick * 1.8, tint, z + 3) end)
end

-- Letters slam in from large to their place, one after another.
local function slam(letters, gap)
	for i, item in ipairs(letters) do
		local v = item.view
		v.ImageTransparency = 1
		v.Size = UDim2.fromOffset(item.w * 2.2, item.h * 2.2)
		later(v, (i - 1) * gap, function()
			v.ImageTransparency = 0
			tween(v, { Size = UDim2.fromOffset(item.w, item.h) }, 0.22, Ease.Back)
		end)
	end
end

local function sheen(p, w, h, radius, dur, z)
	local v = box(p, 0, 0, w, h, c.white, radius)
	v.ZIndex = z or 7
	v.BackgroundTransparency = 0.45
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Rotation = 26
	g.Offset = Vector2.new(-1.15, 0)
	g.Parent = v
	tween(g, { Offset = Vector2.new(1.15, 0) }, dur or 0.55, Ease.Sine)
	return v
end

---- Colours and captions ------------------------------------------------------

local function summary(ev)
	local msg = ev.text or ""
	local prefix = (ev.name or "") .. " · "
	if ev.name and string.sub(msg, 1, #prefix) == prefix then return string.sub(msg, #prefix + 1) end
	return msg
end

local kindTints = {
	attack = c.danger, gold = c.gold, block = c.blue, reflect = c.blue, convert = c.emerald,
	rulebreak = hex("DF80FF"), extra = c.accent, round_win = c.accent, match_win = c.accent, luck = c.accent,
}
-- The awakened collection keeps one colour through its name plate and its strike.
local moveTints = {
	A159 = hex("9A6BFF"), A160 = hex("7A5BFF"), A161 = hex("FF5A3C"), A162 = hex("5CC8FF"), A163 = hex("C060FF"),
	A164 = hex("7C6BFF"), A165 = hex("FF4766"), A166 = hex("E03A4C"), A167 = hex("6FD4FF"), A168 = hex("46D8E8"),
	A169 = hex("FF9A3D"), A170 = hex("FFD23E"), A171 = hex("FFC83A"), A172 = hex("FFA64D"),
	C051 = hex("B07CFF"), C052 = hex("7A6BFF"), C053 = hex("FFD84A"),
}

local function tintOf(ev, card)
	if moveTints[ev.source] then return moveTints[ev.source] end
	if ev.isCollab or ev.kind == "collab_unlock" then
		return if (ev.tier or 0) >= 4 then K.grades[4] else c.purple
	end
	return kindTints[ev.kind] or K.grades[math.clamp(ev.tier or (card and card.tier) or 1, 1, 4)]
end

---- Name plate for everyday augments ------------------------------------------

local activeCards = {}
local plateHeight, plateGap = 72, 14

local function plateTop(tableRect)
	return (if tableRect then tableRect.y else 150) + 14
end

-- The line under the given number of plates, which hang from the top of the table.
function Vfx.underPlates(count, tableRect)
	return if count > 0 then plateTop(tableRect) + math.min(count, 3) * (plateHeight + plateGap) else 0
end

local function restack(W)
	for i, entry in ipairs(activeCards) do
		if entry.frame.Parent then
			tween(entry.frame, { Position = UDim2.fromOffset((W - entry.w) / 2, entry.top + (i - 1) * (plateHeight + plateGap)) }, 0.18)
		end
	end
end

-- Up to three plates over the top of the table, each readable for a little under two seconds.
function Vfx.showActivation(layer, W, _H, ev, card, who, reduced, tableRect)
	if not layer or not layer.Parent then return end
	local top = plateTop(tableRect)
	local w, h = if W < 800 then math.min(W - 44, 430) else 460, plateHeight
	local tier = math.clamp(ev.tier or (card and card.tier) or 1, 1, 4)
	local tint = tintOf(ev, card)
	while #activeCards >= 3 do
		local oldest = table.remove(activeCards, 1)
		if oldest.frame.Parent then oldest.frame:Destroy() end
	end
	local x, y = (W - w) / 2, top + #activeCards * (h + plateGap)
	local plate = box(layer, x, y, w, h, c.deep, 12)
	plate.ZIndex = 32
	if not K.dress(plate, "card_" .. tier, w, h, 4) then
		K.grad(plate, tint:Lerp(c.bg, 0.62), c.deep, 12)
		K.stroke(plate, tint, 2.2, 0.04)
	end
	local d = h + 20
	local shafts = put(plate, "rays", d / 2 - 12, h / 2, d * 1.9, d * 1.9, tint, 0.35, 1)
	put(plate, "glow", d / 2 - 12, h / 2, d * 1.6, d * 1.6, tint, 0.3, 1)
	local relic = K.emblem(plate, -12, (h - d) / 2, d, card, tint)
	relic.ZIndex = 4
	local tx = d - 6
	local title = text(plate, tx, 9, w - tx - 112, 30, ev.name or (card and card.name) or "증강 발동", 20, c.white, "left", "display")
	title.ZIndex = 5
	K.outline(K.fit(title, 13), c.deep, 2)
	local line = text(plate, tx, 39, w - tx - 20, 22, summary(ev), 14, tint:Lerp(c.white, 0.66), "left", "bold")
	line.ZIndex = 5
	K.fit(line, 10)
	for i = 1, tier do
		put(plate, "grade", w - 18 - (tier - i) * 17, 2, 22, 22, nil, 0, 6)
	end
	if who and who ~= "" then K.tag(plate, w - 112, 15, 96, 21, who, tint:Lerp(c.deep, 0.35), 12).ZIndex = 5 end

	local entry = { frame = plate, w = w, top = top }
	table.insert(activeCards, entry)
	if not reduced then
		local fit = Instance.new("UIScale")
		fit.Scale = 0.7
		fit.Parent = plate
		tween(fit, { Scale = 1 }, 0.24, Ease.Back)
		plate.Position = UDim2.fromOffset(x - 90, y)
		tween(plate, { Position = UDim2.fromOffset(x, y) }, 0.24, Ease.Back)
		tween(shafts, { Rotation = 60 }, 1.9, Ease.Linear)
		sheen(plate, w, h, 10, 0.6)
		local dash = put(layer, "streak", x + w * 0.2, y + h, w * 0.5, 14, tint:Lerp(c.white, 0.4), 0, 33)
		tween(dash, { Position = UDim2.fromOffset(x + w * 0.95, y + h) }, 0.42, Ease.Quart)
		melt(dash, 0.2, 0.24)
	end
	untouchable(plate)
	task.delay(1.72, function()
		if plate.Parent and not reduced then
			dissolve(plate, 0.2)
			tween(plate, { Position = UDim2.fromOffset(x, plate.Position.Y.Offset - 22) }, 0.22)
			task.wait(0.23)
		end
		if plate.Parent then plate:Destroy() end
		local at = table.find(activeCards, entry)
		if at then
			table.remove(activeCards, at)
			restack(W)
		end
	end)
end

---- Cut-in --------------------------------------------------------------------

-- Dim the whole glass, also beside the notch. Returns a function that lifts it.
local function shade(host, W, H, tint, depth)
	local dark = box(host, -500, -500, W + 1000, H + 1000, c.deep)
	dark.ZIndex = 0
	dark.BackgroundTransparency = 1
	tween(dark, { BackgroundTransparency = depth }, 0.16)
	local edge = put(host, "vignette", W / 2, H / 2, W + 460, H + 460, K.rich(tint):Lerp(c.deep, 0.8), 1, 0)
	tween(edge, { ImageTransparency = 0.1 }, 0.16)
	return function(dur)
		tween(dark, { BackgroundTransparency = 1 }, dur)
		tween(edge, { ImageTransparency = 1 }, dur)
	end
end

-- Tilted band across the glass with a relic on one side and its name on the other.
-- o: heading, title, sub, who, stars, relic(parent, d), foot(parent, x, y, w)
local function banner(host, W, cy, tint, o, reduced)
	local port = W < 800
	local h = if port then 178 else 172
	local span = if port then W - 8 else math.min(W - 40, 800)
	local left = (W - span) / 2
	local set = box(host, W / 2, cy, W, h, nil)
	set.AnchorPoint = Vector2.new(0.5, 0.5)
	set.Rotation = if reduced then 0 else -4
	set.ZIndex = 6
	local band = put(set, "band", W / 2, h / 2, W + 360, if reduced then h else 8, K.rich(tint):Lerp(c.white, 0.1), 0, 1)
	if band then
		if not reduced then swell(band, W + 360, h, 0.16) end
	else
		local flat = box(set, -180, 0, W + 360, h, tint:Lerp(c.deep, 0.76))
		K.stroke(flat, tint, 3)
	end
	local d = h * 1.12
	local rx = left + d / 2
	local shafts = put(set, "rays", rx, h / 2, h * 2.2, h * 2.2, tint:Lerp(c.white, 0.3), 0.15, 2)
	local seal = put(set, "sigil", rx, h / 2, h * 1.5, h * 1.5, tint:Lerp(c.white, 0.5), 0.35, 2)
	put(set, "glow", rx, h / 2, h * 1.7, h * 1.7, tint, 0.1, 2)
	local art = box(set, rx, h / 2, d, d, nil)
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.ZIndex = 4
	o.relic(art, d)
	local tx = left + d + 6
	local tw = left + span - tx - 6
	local head, letters = K.words(set, o.heading, tx, -9, tw, 90, c.accent)
	head.ZIndex = 6
	local title = text(set, tx, 77, tw, 40, o.title, if port then 27 else 33, c.white, "center", "display")
	title.ZIndex = 6
	K.outline(K.fit(title, 16), c.deep, 2.6)
	if o.foot then
		o.foot(set, tx, 117, tw)
	else
		local sub = text(set, tx, 116, tw, h - 128, o.sub or "", 17, tint:Lerp(c.white, 0.78), "center", "bold", true)
		sub.ZIndex = 6
		K.outline(K.fit(sub, 11), c.deep, 1.6)
	end
	if o.who and o.who ~= "" then K.tag(set, tx + tw - 132, h - 13, 128, 27, o.who, tint:Lerp(c.deep, 0.3), 14).ZIndex = 7 end
	for i = 1, o.stars or 0 do
		local star = put(set, "grade", rx + (i - (o.stars + 1) / 2) * 30, h - 2, 36, 36, nil, 0, 7)
		if star and not reduced then
			star.ImageTransparency = 1
			later(star, 0.2 + i * 0.055, function()
				star.ImageTransparency = 0
				star.Size = UDim2.fromOffset(84, 84)
				swell(star, 36, 36, 0.2, Ease.Back)
			end)
		end
	end
	untouchable(set)
	if not reduced then
		local fit = Instance.new("UIScale")
		fit.Scale = 2.3
		fit.Parent = art
		tween(fit, { Scale = 1 }, 0.2, Ease.Quad, Dir.In)
		art.Position = UDim2.fromOffset(rx - 60, h / 2 - 20)
		tween(art, { Position = UDim2.fromOffset(rx, h / 2) }, 0.2, Ease.Quad, Dir.In)
		tween(shafts, { Rotation = 95 }, 2.1, Ease.Linear)
		tween(seal, { Rotation = -80 }, 2.1, Ease.Linear)
		later(set, 0.19, function()
			ring(set, rx, h / 2, d * 0.6, d * 1.9, tint, 0.42, 5)
			spray(set, "shard", rx, h / 2, 10, d * 1.05, tint, 34, 0.5, 5)
		end)
		slam(letters, 0.035)
		title.Position = UDim2.fromOffset(tx + 120, 77)
		tween(title, { Position = UDim2.fromOffset(tx, 77) }, 0.26, Ease.Back)
		for i = 0, 1 do
			local glint = put(set, "streak", W * (0.1 + i * 0.8), 6 + i * (h - 12), W * 0.7, 20, c.white, 0.1, 6)
			tween(glint, { Position = UDim2.fromOffset(W * (0.95 - i * 0.9), 6 + i * (h - 12)) }, 0.75, Ease.Quart)
			melt(glint, 0.32, 0.4)
		end
	end
	return function(dur)
		swell(band, W + 360, 2, dur, Ease.Quart, Dir.In)
		dissolve(set, dur * 0.85, band)
	end
end

-- The running collab finale and the running cut-in.
local headline, cutIn

function Vfx.isShow(ev)
	return ev.jackpot or ev.kind == "round_win" or ev.kind == "match_win" or (ev.tier or 0) >= 4
end

-- X-tier augments, round and match wins, the jackpot.
function Vfx.showCutIn(layer, W, H, ev, card, who, reduced)
	if not layer or not layer.Parent then return end
	local won = ev.kind == "match_win" or ev.kind == "round_win"
	-- A finale owns the stage: hits that belong to it only show on the seats.
	if headline and headline.Parent and not won then return end
	if cutIn and cutIn.Parent then cutIn:Destroy() end
	local tint = tintOf(ev, card)
	local host = box(layer, 0, 0, W, H, nil)
	host.Name = "Cut-in"
	host.ZIndex = 34
	cutIn = host
	local title = ev.name or (card and card.name) or ev.text or ""
	local sub = summary(ev)
	local lift = shade(host, W, H, tint, if reduced then 0.75 else 0.42)
	local leave = banner(host, W, H * (if W < 800 then 0.36 else 0.43), tint, {
		heading = if ev.jackpot then "잭팟!" elseif ev.kind == "match_win" then "최종 우승!" elseif won then "판 승리!"
			elseif ev.kind == "collab_unlock" then "콜라보 완성!" elseif ev.isCollab then "콜라보 발동!" else "초월 발동!",
		title = title,
		sub = if sub ~= title then sub else "",
		who = who,
		stars = if won then 0 else math.clamp(ev.tier or 0, 0, 4),
		relic = function(p, d)
			if won and Art.part(p, "trophy", 0, d * 0.015, d, d * 0.97) then return end
			K.emblem(p, 0, 0, d, card, tint)
		end,
		foot = if not ev.jackpot then nil else function(p, x, y, w)
			-- Three reels stop one after another on the lucky seven.
			for reel = 1, 3 do
				local cell = K.well(p, x + w / 2 + (reel - 2) * 62 - 27, y - 2, 54, 58, c.accent, 8)
				cell.ZIndex = 6
				local digit = text(cell, 0, 0, 54, 58, "7", 38, c.accent, "center", "display")
				for step = 1, if reduced then 0 else 4 + reel * 3 do
					later(digit, step * 0.047, function()
						digit.Text = if step == 4 + reel * 3 then "7" else tostring((step * 3 + reel) % 10)
					end)
				end
			end
		end,
	}, reduced)
	if not reduced then
		spray(host, "flare", W / 2, H * 0.4, 12, math.min(W * 0.5, 420), tint, 46, 0.7, 7)
	end
	task.delay(1.62, function()
		if host.Parent and not reduced then
			leave(0.2)
			lift(0.2)
			task.wait(0.22)
		end
		if host.Parent then host:Destroy() end
		if cutIn == host then cutIn = nil end
	end)
end

---- Signature moves -----------------------------------------------------------

-- f: layer, W, H, hit, amount, actor point ax/ay, target point tx/ty, table centre cx/cy, tint
local moves = {}

function moves.A159(f)
	-- The hunter's aura: violet fire around the seat, twin daggers on a hit.
	flames(f.layer, f.ax, f.ay + 42, 150, 130, f.tint, 8, 35)
	flames(f.layer, f.ax, f.ay + 42, 100, 84, hex("4FB0FF"), 5, 36)
	ring(f.layer, f.ax, f.ay, 40, 230, f.tint, 0.5, 35)
	if f.hit then
		cut(f.layer, f.tx, f.ty, 190, 34, f.tint, 0.22)
		cut(f.layer, f.tx, f.ty, 190, -40, hex("4FB0FF"), 0.32)
	end
end

function moves.A160(f)
	-- Soldiers rise from the shadow and charge together.
	puffs(f.layer, f.ax, f.ay + 20, 6, 74, hex("35246E"), 90, 35)
	for i = -1, 1 do
		local x, y = f.ax + i * 46, f.ay + 8
		local soldier = Art.icon(f.layer, 50, x, y + 26, 54)
		if soldier then
			soldier.AnchorPoint = Vector2.new(0.5, 0.5)
			soldier.ZIndex = 37
			tween(soldier, { Position = UDim2.fromOffset(x, y - 12) }, 0.2, Ease.Back)
			later(soldier, 0.26 + math.abs(i) * 0.05, function()
				if f.hit then
					tween(soldier, { Position = UDim2.fromOffset(f.tx + i * 16, f.ty) }, 0.2, Ease.Quad, Dir.In)
					cut(f.layer, f.tx + i * 14, f.ty, 150, i * 38 + 12, f.tint, 0.18)
				end
				melt(soldier, 0.16, 0.14)
			end)
		end
	end
end

function moves.A161(f)
	-- Space folds inwards, then bursts out in red.
	for i = 0, 2 do
		later(f.layer, i * 0.07, function()
			local v = put(f.layer, "wave", f.tx, f.ty, 260 - i * 40, 260 - i * 40, f.tint, 0.2, 36)
			swell(v, 12, 12, 0.32 - i * 0.05, Ease.Quad, Dir.In)
			melt(v, 0.28 - i * 0.05, 0.05)
		end)
	end
	local core = put(f.layer, "sigil", f.tx, f.ty, 190, 190, f.tint:Lerp(c.white, 0.3), 0.1, 37)
	tween(core, { Rotation = 300, Size = UDim2.fromOffset(20, 20) }, 0.36, Ease.Quad, Dir.In)
	melt(core, 0.32, 0.05)
	later(f.layer, 0.36, function()
		boom(f.layer, f.tx, f.ty, 150, f.tint, 37)
		light(f.layer, f.tx, f.ty, 90, 20, hex("120208"), 0.3, 40)
	end)
end

function moves.A162(f)
	-- Whatever comes near slows down and never arrives.
	for i = 1, 4 do
		later(f.layer, (i - 1) * 0.06, function() ring(f.layer, f.ax, f.ay, 30, 70 + i * 42, f.tint, 0.66, 36, 0.1) end)
	end
	for i = 1, 8 do
		local a = i * math.pi / 4 + 0.3
		local v = put(f.layer, "shard", f.ax + math.cos(a) * 230, f.ay + math.sin(a) * 180, 20, 34, c.danger, 0, 37, math.deg(a) - 90)
		tween(v, { Position = UDim2.fromOffset(f.ax + math.cos(a) * 88, f.ay + math.sin(a) * 74) }, 0.6, Ease.Quart)
		melt(v, 0.44, 0.24)
	end
	light(f.layer, f.ax, f.ay, 60, 200, f.tint, 0.7, 35)
end

function moves.A163(f)
	-- Red and blue orbs spiral together and leave as one violet ray.
	for side = -1, 1, 2 do
		local tint = if side < 0 then hex("FF3B4E") else hex("3B8BFF")
		for i, d in ipairs({ 150, 62 }) do
			local orb = put(f.layer, "glow", f.cx + side * 170, f.cy - side * 56, d, d, if i == 2 then c.white else tint, 0, 37 + i)
			tween(orb, { Position = UDim2.fromOffset(f.cx + side * 60, f.cy + side * 60) }, 0.17, Ease.Sine)
			if orb then
				later(orb, 0.17, function()
					tween(orb, { Position = UDim2.fromOffset(f.cx, f.cy) }, 0.13, Ease.Quad, Dir.In)
					melt(orb, 0.13, 0.08)
				end)
			end
		end
	end
	later(f.layer, 0.3, function()
		boom(f.layer, f.cx, f.cy, 120, f.tint, 37)
		if f.hit then lance(f.layer, f.cx, f.cy, f.tx, f.ty, 120, f.tint, 38) end
	end)
end

function moves.A164(f)
	-- A dark dome swallows the table and shows its seal.
	local host = box(f.layer, 0, 0, f.W, f.H, nil)
	host.ZIndex = 31
	host.Active = false
	local lift = shade(host, f.W, f.H, f.tint, 0.4)
	local d = math.min(f.W, f.H) * 0.92
	local seal = put(host, "sigil", f.cx, f.cy, d * 0.2, d * 0.2, f.tint:Lerp(c.white, 0.35), 0.05, 2)
	swell(seal, d, d, 0.34, Ease.Back)
	tween(seal, { Rotation = 80 }, 1.1, Ease.Linear)
	ring(host, f.cx, f.cy, 40, math.max(f.W, f.H) * 1.5, f.tint, 0.7, 2)
	spray(host, "flare", f.cx, f.cy, 12, d * 0.6, f.tint, 34, 0.8, 3)
	task.delay(0.85, function()
		if not host.Parent then return end
		lift(0.24)
		tween(seal, { ImageTransparency = 1 }, 0.24)
		task.wait(0.26)
		if host.Parent then host:Destroy() end
	end)
end

function moves.A165(f)
	for i, turn in ipairs({ 32, -28, 4 }) do
		cut(f.layer, f.tx, f.ty, 230 + i * 14, turn, if i == 2 then c.white else f.tint, (i - 1) * 0.09)
	end
	for i = -1, 1, 2 do
		local line = put(f.layer, "streak", f.tx, f.ty, 40, 6, c.white, 0, 40, i * 28)
		swell(line, math.max(f.W, 700), 5, 0.14)
		melt(line, 0.24, 0.16)
	end
end

function moves.A166(f)
	-- Ink smoke, black feathers and the notebook itself over the marked player.
	puffs(f.layer, f.tx, f.ty, 7, 80, hex("1A1020"), 110, 35)
	light(f.layer, f.tx, f.ty, 60, 190, f.tint, 0.7, 36)
	local book = Art.icon(f.layer, 56, f.tx, f.ty - 34, 78)
	if book then
		book.AnchorPoint = Vector2.new(0.5, 0.5)
		book.ZIndex = 38
		book.Rotation = -14
		tween(book, { Position = UDim2.fromOffset(f.tx, f.ty), Rotation = 4 }, 0.34, Ease.Back)
		melt(book, 0.62, 0.22)
	end
	for i = 1, 7 do
		local x = f.tx + (i - 4) * 24
		local v = put(f.layer, "shard", x, f.ty - 76 - i % 3 * 16, 12, 28, hex("241628"), 0, 37, i * 40)
		tween(v, { Position = UDim2.fromOffset(x + (i % 2 * 2 - 1) * 26, f.ty + 66), Rotation = i * 40 + 170 }, 0.85, Ease.Sine)
		melt(v, 0.5, 0.3)
	end
end

function moves.A167(f)
	-- Sparks gather in the palms, then everything goes at once.
	for i = 1, 12 do
		local a = i * math.pi / 6
		local v = put(f.layer, "streak", f.ax + math.cos(a) * 130, f.ay + math.sin(a) * 110, 90, 10, f.tint, 0.1, 36, math.deg(a))
		tween(v, { Position = UDim2.fromOffset(f.ax, f.ay), Size = UDim2.fromOffset(16, 6) }, 0.2 + i % 3 * 0.05, Ease.Quad, Dir.In)
		melt(v, 0.24, 0.08)
	end
	local orb = put(f.layer, "glow", f.ax, f.ay, 20, 20, f.tint:Lerp(c.white, 0.5), 0, 37)
	swell(orb, 170, 170, 0.32, Ease.Quad, Dir.In)
	melt(orb, 0.42, 0.14)
	if f.hit then later(f.layer, 0.32, function() lance(f.layer, f.ax, f.ay, f.tx, f.ty, 130, f.tint, 38) end) end
end

function moves.A168(f)
	-- One more stroke for every step of the dance.
	for i = 1, math.clamp(f.amount, 1, 3) do
		cut(f.layer, f.tx, f.ty, 170 + i * 30, 50 - i * 46, ({ f.tint, hex("7FF0C8"), hex("FF8FC0") })[i], (i - 1) * 0.12)
	end
	ring(f.layer, f.tx, f.ty, 40, 210, f.tint, 0.55, 35)
end

function moves.A169(f)
	-- The fist crosses the whole table.
	local dx, dy = f.tx - f.ax, f.ty - f.ay
	local turn = math.deg(math.atan2(dy, dx))
	for i = 0, 3 do
		later(f.layer, i * 0.03, function()
			local fist = Art.icon(f.layer, 59, f.ax, f.ay, 104 - i * 18)
			if not fist then return end
			fist.AnchorPoint = Vector2.new(0.5, 0.5)
			fist.ZIndex = 40 - i
			fist.ImageTransparency = i * 0.25
			tween(fist, { Position = UDim2.fromOffset(f.tx, f.ty) }, 0.18, Ease.Quad, Dir.In)
			melt(fist, 0.24, 0.12)
		end)
	end
	local trail = put(f.layer, "streak", f.ax + dx / 2, f.ay + dy / 2, 40, 34, f.tint, 0.1, 36, turn)
	swell(trail, math.sqrt(dx * dx + dy * dy) * 1.2, 40, 0.2)
	melt(trail, 0.2, 0.18)
	later(f.layer, 0.18, function() boom(f.layer, f.tx, f.ty, 150, f.tint, 37) end)
end

function moves.A170(f)
	-- A lazy pause, and then the hardest hit in the game.
	later(f.layer, 0.16, function()
		boom(f.layer, f.tx, f.ty, 260, f.tint, 37)
		for i = 1, 3 do
			later(f.layer, i * 0.05, function() ring(f.layer, f.tx, f.ty, 60, 340 + i * 190, if i == 2 then c.white else f.tint, 0.55, 36) end)
		end
		puffs(f.layer, f.tx, f.ty, 8, 170, hex("E9DCC8"), 120, 35)
	end)
end

function moves.A171(f)
	flames(f.layer, f.ax, f.ay + 46, 170, 160, f.tint, 10, 35)
	light(f.layer, f.ax, f.ay, 80, 300, f.tint, 0.6, 34)
	for i = -1, 1 do
		later(f.layer, 0.08 + (i + 1) * 0.09, function() bolt(f.layer, f.ax + i * 56, f.ay - 20, 44, 128, f.tint, i * 16, 38) end)
	end
	ring(f.layer, f.ax, f.ay, 40, 280, f.tint, 0.55, 35)
end

function moves.A172(f)
	puffs(f.layer, f.ax, f.ay, 7, 86, c.white, 96, 37)
	for i = -1, 1 do
		local twin = Art.icon(f.layer, 62, f.ax, f.ay, 62)
		if twin then
			twin.AnchorPoint = Vector2.new(0.5, 0.5)
			twin.ZIndex = 36
			tween(twin, { Position = UDim2.fromOffset(f.ax + i * 66, f.ay - 6) }, 0.3, Ease.Back)
			melt(twin, 0.62, 0.24)
		end
	end
end

function moves.C051(f)
	if f.hit then moves.A163(f) else moves.A161(f) end
end
moves.C052 = moves.A160
function moves.C053(f)
	moves.A171(f)
	moves.A167(f)
end

---- Hits and gains by kind ----------------------------------------------------

local kinds = {}

function kinds.attack(f)
	boom(f.layer, f.tx, f.ty, 120, f.tint, 36)
	cut(f.layer, f.tx, f.ty, 170, -32, f.tint, 0.05)
end

function kinds.block(f)
	-- A crystal ward springs up, flashes and holds for a beat.
	local shield = put(f.layer, "sigil", f.ax, f.ay, 40, 40, hex("A8F5FF"), 0, 37)
	swell(shield, 170, 170, 0.22, Ease.Back)
	tween(shield, { Rotation = 45 }, 0.7, Ease.Linear)
	melt(shield, 0.4, 0.26)
	light(f.layer, f.ax, f.ay, 60, 210, c.blue, 0.6, 35)
	ring(f.layer, f.ax, f.ay, 60, 200, c.blue, 0.5, 36)
	spray(f.layer, "shard", f.ax, f.ay, 8, 92, hex("A8F5FF"), 28, 0.46, 38)
end

function kinds.reflect(f)
	light(f.layer, f.ax, f.ay, 60, 200, c.blue, 0.4, 35)
	cut(f.layer, f.ax, f.ay, 190, -30, c.blue)
	cut(f.layer, f.ax, f.ay, 150, 150, c.white, 0.08)
	ring(f.layer, f.ax, f.ay, 150, 40, c.blue, 0.3, 36)
end

function kinds.gold(f)
	-- Coins leap up and tumble back down.
	light(f.layer, f.ax, f.ay, 60, 180, c.gold, 0.6, 35)
	for i = 1, 9 do
		local dx = (i - 5) * 17
		local d = 26 + i % 3 * 6
		local coin = put(f.layer, "coin", f.ax + dx * 0.3, f.ay, d, d, nil, 0, 37, i * 40)
		local peak = f.ay - 66 - i * 7 % 4 * 15
		tween(coin, { Position = UDim2.fromOffset(f.ax + dx, peak), Rotation = i * 40 + 160 }, 0.3)
		if coin then
			later(coin, 0.3, function()
				tween(coin, { Position = UDim2.fromOffset(f.ax + dx * 1.7, peak + 120), Rotation = i * 40 + 340 }, 0.36, Ease.Quad, Dir.In)
				melt(coin, 0.18, 0.18)
			end)
		end
	end
	spray(f.layer, "flare", f.ax, f.ay, 5, 80, c.gold, 34, 0.55, 38)
end

local function charm(f)
	-- A magic circle under the rack: jokers arrive, tiles change.
	local x, y = f.W / 2, f.H - (if f.W < 800 then 250 else 130)
	local seal = put(f.layer, "sigil", x, y, 60, 60, f.tint, 0, 35)
	swell(seal, 230, 230, 0.3, Ease.Back)
	tween(seal, { Rotation = 130 }, 0.9, Ease.Quart)
	melt(seal, 0.44, 0.3)
	light(f.layer, x, y, 60, 260, f.tint, 0.7, 34)
	spray(f.layer, "flare", x, y, 10, 150, f.tint, 40, 0.62, 36)
end
kinds.joker, kinds.convert = charm, charm

function kinds.extra(f)
	for i = 1, 6 do
		local y = f.H * (0.2 + i * 0.1)
		local v = put(f.layer, "streak", -160, y, 330, 12 + i % 3 * 7, if i % 2 == 0 then c.white else f.tint, 0.1, 35)
		tween(v, { Position = UDim2.fromOffset(f.W + 220, y) }, 0.34 + i % 3 * 0.07, Ease.Quad, Dir.In)
		melt(v, 0.36, 0.14)
	end
	bolt(f.layer, f.ax, f.ay, 60, 130, f.tint, 14, 37)
end

function kinds.rulebreak(f)
	local r = f.felt
	local rim = put(f.layer, "rim", r.x + r.w / 2, r.y + r.h / 2, r.w + 16, r.h + 16, f.tint, 0, 34)
	swell(rim, r.w + 44, r.h + 44, 0.6)
	melt(rim, 0.24, 0.36)
	for i = 0, 3 do
		later(f.layer, i * 0.06, function()
			bolt(f.layer, r.x + r.w * (0.14 + i * 0.24), r.y + r.h * (0.3 + i % 2 * 0.36), 54, 138, if i % 2 == 0 then f.tint else hex("9CF4FF"), i * 17 - 24, 36)
		end)
	end
end

function kinds.luck(f)
	local seal = put(f.layer, "rays", f.ax, f.ay, 60, 60, c.gold, 0.1, 35)
	swell(seal, 250, 250, 0.4)
	tween(seal, { Rotation = 120 }, 0.8, Ease.Quart)
	melt(seal, 0.4, 0.34)
	spray(f.layer, "flare", f.ax, f.ay, 8, 90, c.accent, 38, 0.6, 37)
	ring(f.layer, f.ax, f.ay, 40, 170, c.gold, 0.5, 36)
end

-- Plays the signature move of the augment, or the burst for its kind.
function Vfx.playCategoryFx(layer, W, H, ev, seats, felt, reduced)
	if reduced or not layer or not layer.Parent then return end
	local play = moves[ev.source] or kinds[ev.kind]
	if not play then return end
	felt = felt or { x = 30, y = H * 0.25, w = W - 60, h = H * 0.4 }
	local hit = ev.kind == "attack"
	local function centre(seat)
		local r = seat and seats and seats[seat]
		if r then return r.x + r.w / 2, r.y + r.h / 2 end
		return felt.x + felt.w / 2, felt.y + felt.h / 2
	end
	local ax, ay = centre(if hit then ev.from or ev.seat else ev.seat)
	local tx, ty = centre(if hit then ev.seat else ev.to or ev.seat)
	play({
		layer = layer, W = W, H = H, hit = hit, amount = ev.amount or 1, felt = felt,
		ax = ax, ay = ay, tx = tx, ty = ty,
		cx = felt.x + felt.w / 2, cy = felt.y + felt.h / 2,
		tint = moveTints[ev.source] or kindTints[ev.kind] or c.purple,
	})
end

-- "+5장!" and friends jumping out of a player's plate.
function Vfx.playerBurst(layer, W, rect, label, tint, reduced)
	if not layer or not layer.Parent or not rect then return end
	local w, h = 200, 58
	local x, y = math.clamp(rect.x + rect.w / 2, w / 2 - 12, W - w / 2 + 12), rect.y + rect.h * 0.6
	local host = box(layer, x, y, w, h, nil)
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.ZIndex = 41
	local words, letters = Art.words(host, label, 0, 0, w, h, tint)
	if not words then K.tag(host, 26, 13, w - 52, 32, label, tint:Lerp(c.deep, 0.25), 17) end
	untouchable(host)
	if not reduced then
		if words then slam(letters, 0.03) end
		-- Seats in landscape touch the top edge, so the word may only climb a little there.
		local climb = math.clamp(y - h / 2, 4, 26)
		later(host, 0.24, function()
			tween(host, { Position = UDim2.fromOffset(x, y - climb) }, 0.6)
		end)
		later(host, 0.74, function() dissolve(host, 0.2) end)
	end
	task.delay(0.96, function()
		if host.Parent then host:Destroy() end
	end)
end

-- A comet from one player to another. The hit itself belongs to playCategoryFx.
function Vfx.attackBeam(layer, from, to, tint, reduced)
	if reduced or not layer or not layer.Parent or not from or not to then return end
	local x1, y1 = from.x + from.w / 2, from.y + from.h / 2
	local x2, y2 = to.x + to.w / 2, to.y + to.h / 2
	local turn = math.deg(math.atan2(y2 - y1, x2 - x1))
	local back = math.rad(turn)
	local dx, dy = math.cos(back) * 58, math.sin(back) * 58
	for i, item in ipairs({ { "streak", 170, 30, tint, dx, dy }, { "glow", 96, 96, tint, 0, 0 }, { "flare", 84, 84, c.white, 0, 0 } }) do
		local v = put(layer, item[1], x1 - item[5], y1 - item[6], item[2], item[3], item[4], 0, 38 + i, if i == 1 then turn else 0)
		tween(v, { Position = UDim2.fromOffset(x2 - item[5], y2 - item[6]) }, 0.24, Ease.Quad, Dir.In)
		melt(v, 0.23, 0.08)
	end
	light(layer, x1, y1, 40, 120, tint, 0.3, 36)
	later(layer, 0.24, function() ring(layer, x2, y2, 30, 170, tint, 0.36, 38) end)
end

-- Light up and punch an owned augment chip.
function Vfx.pulseChip(chip, tint, reduced)
	if not chip or not chip.Parent then return end
	local size = chip.Size
	melt(K.halo(chip, size.X.Offset, size.Y.Offset, tint or c.white), 0.6, 0.3)
	if not reduced then
		local fit = chip:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
		fit.Parent = chip
		fit.Scale = 1.24
		tween(fit, { Scale = 1 }, 0.3, Ease.Back)
	end
end

-- A group on the table just became legal.
function Vfx.seal(layer, x, y, w, h, tint, reduced)
	if reduced or not layer or not layer.Parent then return end
	local cx, cy = x + w / 2, y + h / 2
	local rim = put(layer, "rim", cx, cy, w + 8, h + 8, tint, 0, 31)
	swell(rim, w + 46, h + 46, 0.42)
	melt(rim, 0.12, 0.3)
	local glint = put(layer, "streak", x + w * 0.1, y, w * 0.7, 18, c.white, 0, 32)
	tween(glint, { Position = UDim2.fromOffset(x + w * 0.9, y) }, 0.34, Ease.Quart)
	melt(glint, 0.16, 0.2)
	for i = 1, 7 do
		local fx = x + w * (i - 0.5) / 7
		local v = put(layer, "flare", fx, y + h * (i % 2 * 0.7 + 0.15), 34, 34, if i % 2 == 0 then c.white else tint, 0, 32)
		tween(v, { Position = UDim2.fromOffset(fx, y - 18 - i % 3 * 12), Size = UDim2.fromOffset(12, 12), Rotation = 90 }, 0.5)
		melt(v, 0.24, 0.26)
	end
end

---- Collab finale -------------------------------------------------------------

-- Colour and three icons that fly out of the burst.
local themes = {
	C045 = { hex("78F3CA"), { 41, 43, 11 } }, C046 = { hex("FFC260"), { 19, 36, 6 } }, C047 = { hex("FF8045"), { 17, 1, 20 } },
	C048 = { hex("7DFADA"), { 42, 14, 41 } }, C049 = { hex("FFCD58"), { 7, 14, 7 } }, C050 = { hex("8CDAFF"), { 24, 14, 24 } },
	C051 = { moveTints.C051, { 51, 52, 53 } }, C052 = { moveTints.C052, { 50, 49, 50 } }, C053 = { moveTints.C053, { 57, 61, 57 } },
	C035 = { c.gold, { 14, 32, 4 } }, C039 = { c.accent, { 3, 27, 28 } },
}
for ids, theme in pairs({
	["C036 C021 C001 C002"] = { c.danger, { 1, 17, 20 } },
	["C004 C022 C037 C015 C027"] = { c.purple, { 33, 34, 7 } },
	["C012 C013 C025 C034"] = { c.blue, { 22, 5, 23 } },
	["C026 C038"] = { c.emerald, { 31, 29, 30 } },
	["C041 C042 C044"] = { c.purple, { 39, 37, 44 } },
	["C030 C040"] = { c.emerald, { 48, 40, 12 } },
}) do
	for _, id in ipairs(string.split(ids, " ")) do themes[id] = theme end
end

local function coins(host, W, H, cx, cy, n)
	for i = 1, n do
		local side = if i % 2 == 0 then 1 else -1
		local coin = put(host, "coin", cx + side * W * 0.5, cy + math.sin(i * 2) * H * 0.32, 44, 44, nil, 0, 5)
		tween(coin, { Position = UDim2.fromOffset(cx, cy), Rotation = side * 340 }, 0.34 + i * 0.03, Ease.Quad, Dir.In)
		melt(coin, 0.3 + i * 0.03, 0.06)
	end
end

-- Extra spectacle behind the band for the show-stoppers.
local shows = {
	C047 = function(host, W, _H, cx, cy, tint)
		for i = -1, 1 do
			later(host, (i + 1) * 0.12, function() boom(host, cx + i * math.min(W * 0.31, 320), cy + 130, 150, if i == 0 then c.gold else tint, 7) end)
		end
	end,
	C048 = function(host, W, H, cx, cy) coins(host, W, H, cx, cy, 16) end,
	C049 = function(host, W, H, cx, cy) coins(host, W, H, cx, cy, 22) end,
	C050 = function(host, W, H, cx, cy, tint)
		for i = 1, 8 do
			local y = cy + (i - 4.5) * H * 0.09
			local v = put(host, "streak", -200, y, 460, 16 + i % 3 * 9, if i % 2 == 0 then c.white else tint, 0.1, 5)
			tween(v, { Position = UDim2.fromOffset(W + 260, y) }, 0.32 + i % 4 * 0.06, Ease.Quad, Dir.In)
			melt(v, 0.4, 0.14)
		end
		bolt(host, cx - W * 0.28, cy - 90, 90, 220, tint, 12, 7)
		bolt(host, cx + W * 0.28, cy + 110, 90, 220, c.gold, -14, 7)
	end,
	C051 = function(host, W, H, cx, cy, tint)
		for i, shadeOf in ipairs({ hex("FF3B4E"), hex("3B8BFF") }) do
			local side = i * 2 - 3
			light(host, cx + side * W * 0.3, cy, 120, 460, shadeOf, 0.8, 3)
			ring(host, cx + side * W * 0.24, cy, 40, 420, shadeOf, 0.6, 5)
		end
		lance(host, cx - W * 0.5, cy + H * 0.02, cx + W * 0.5, cy - H * 0.02, 210, tint, 3)
	end,
	C052 = function(host, W, H, cx, _cy, tint)
		flames(host, cx, H + 40, W * 1.15, math.min(H * 0.62, 520), tint, 13, 5)
		flames(host, cx, H + 40, W, math.min(H * 0.34, 300), hex("4FB0FF"), 8, 5)
	end,
	C053 = function(host, W, H, cx, cy, tint)
		flames(host, cx, H + 40, W * 1.15, math.min(H * 0.6, 500), tint, 14, 5)
		for i = -1, 1 do
			later(host, 0.1 + math.abs(i) * 0.1, function() bolt(host, cx + i * W * 0.32, cy - 120 + math.abs(i) * 190, 100, 260, tint, i * 14, 7) end)
		end
	end,
}

-- The ingredients circle the seal, crash into it, and the collab takes the stage.
function Vfx.finale(layer, W, H, ev, recipe, who, reduced, C)
	if not layer or not layer.Parent or not recipe then return end
	if headline then headline:Destroy() end
	if cutIn and cutIn.Parent then cutIn:Destroy() end
	local theme = themes[recipe.id] or { c.gold, { 36, 10, 15 } }
	local tint = theme[1]
	local host = box(layer, 0, 0, W, H, nil)
	host.Name = "Collab " .. recipe.id
	host.ZIndex = 33
	headline = host
	local cx, cy = W / 2, math.floor(H * (if W < 800 then 0.4 else 0.45))
	local o = {
		heading = if ev.kind == "collab_unlock" then "콜라보 완성!" else "콜라보 발동!",
		title = recipe.name,
		sub = (if ev.kind == "combo" then summary(ev) else recipe.summary) or "",
		who = who,
		stars = math.clamp(recipe.tier + 1, 1, 4),
		relic = function(p, d) K.emblem(p, 0, 0, d, recipe, tint) end,
	}
	local lift = shade(host, W, H, tint, if reduced then 0.72 else 0.34)
	local leave
	if reduced then
		leave = banner(host, W, math.min(190, H * 0.36), tint, o, true)
	else
		local orbit = box(host, 0, 0, W, H, nil)
		orbit.ZIndex = 3
		local circle = put(orbit, "sigil", cx, cy, 330, 330, tint:Lerp(c.white, 0.3), 0.05, 1)
		tween(circle, { Rotation = 150, Size = UDim2.fromOffset(210, 210) }, 0.43, Ease.Quad, Dir.In)
		put(orbit, "glow", cx, cy, 420, 420, tint, 0.25, 0)
		local count = #recipe.requiredIds
		for i, id in ipairs(recipe.requiredIds) do
			local a = (i - 1) * math.pi * 2 / count - 1.1
			local x = cx + math.cos(a) * math.min(250, W * 0.36)
			local y = cy + math.sin(a) * math.min(190, H * 0.3)
			local medal = box(orbit, x, y, 104, 104, nil)
			medal.AnchorPoint = Vector2.new(0.5, 0.5)
			medal.ZIndex = 3
			put(medal, "glow", 52, 52, 190, 190, tint, 0.2, 0)
			put(medal, "medal", 52, 52, 108, 108, nil, 0, 1)
			K.emblem(medal, 13, 13, 78, C.byId[id], tint).ZIndex = 2
			medal.Rotation = math.cos(a) * 32
			tween(medal, { Rotation = 0, Position = UDim2.fromOffset(cx, cy) }, 0.32 + i * 0.026, Ease.Quart, Dir.In)
		end
		untouchable(orbit)
		later(host, 0.43, function()
			orbit:Destroy()
			boom(host, cx, cy, math.min(W * 0.62, 380), tint, 3)
			for i = 1, 2 do ring(host, cx, cy, 120, H * (0.9 + i * 0.4), if i == 1 then c.white else tint, 0.5 + i * 0.1, 2) end
			for i = 1, 16 do
				local a = (i + 0.15) * math.pi / 8
				local dx, dy = math.cos(a), math.sin(a)
				local far = math.min(W * 0.62, 640) * (0.8 + i % 3 * 0.12)
				local v = put(host, "streak", cx + dx * 60, cy + dy * 60, 70, 14, if i % 2 == 0 then tint else c.white, 0, 3, math.deg(a))
				tween(v, { Position = UDim2.fromOffset(cx + dx * far, cy + dy * far), Size = UDim2.fromOffset(260, 9) }, 0.34 + i % 3 * 0.06, Ease.Quart)
				melt(v, 0.2, 0.22)
			end
			for i = 1, 12 do
				local a = math.pi * 2 * i / 12 + 0.13
				local reach = math.min(520, W * 0.55) * (0.76 + i % 3 * 0.12)
				local token = Art.icon(host, theme[2][i % 3 + 1], cx, cy, 46 + i % 3 * 12)
				if token then
					token.AnchorPoint = Vector2.new(0.5, 0.5)
					token.ZIndex = 4
					tween(token, { Position = UDim2.fromOffset(cx + math.cos(a) * reach, cy + math.sin(a) * reach * 0.8), Rotation = math.cos(a) * 200 }, 0.7, Ease.Quart)
					melt(token, 0.42, 0.4)
				end
			end
			if shows[recipe.id] then shows[recipe.id](host, W, H, cx, cy, tint) end
			leave = banner(host, W, cy, tint, o, false)
		end)
	end
	task.delay(if reduced then 1.75 else 2.02, function()
		if not host.Parent then return end
		if not reduced then
			if leave then leave(0.2) end
			lift(0.2)
			task.wait(0.23)
		end
		host:Destroy()
		if headline == host then headline = nil end
	end)
end

---- Celebration ---------------------------------------------------------------

-- Cut gems and gold leaf from both sides. Only for wins and really big plays.
function Vfx.confetti(layer, W, H, count, reduced)
	if reduced or not layer or not layer.Parent then return end
	local shades = { "FFD24A", "FFF1B8", "33D08A", "FFB52E", "4AA8FF", "FF5570", "C98BFF" }
	for i = 1, count do
		local side = if i % 2 == 0 then 1 else -1
		local size = 12 + i % 4 * 5
		local tint = hex(shades[i % #shades + 1])
		local bit
		if i % 3 ~= 0 then bit = put(layer, "shard", W / 2 + side * W * 0.5, H * 0.74, size * 0.7, size * 1.3, tint, 0, 38, i * 31) end
		if not bit then
			bit = box(layer, W / 2 + side * W * 0.5, H * 0.74, size, size * (0.4 + i % 3 * 0.2), tint, 2)
			K.grad(bit, tint:Lerp(c.white, 0.5), tint, 40)
			bit.ZIndex = 38
			bit.Active = false
		end
		local x = W / 2 + side * W * (0.46 - i * 37 % 100 / 100 * 0.5)
		local y = H * (0.06 + i * 53 % 100 / 100 * 0.42)
		local rise = 0.42 + i % 5 * 0.05
		tween(bit, { Position = UDim2.fromOffset(x, y), Rotation = side * 260 }, rise)
		later(bit, rise, function()
			tween(bit, { Position = UDim2.fromOffset(x + side * 26, H + 60), Rotation = side * 700 }, 1.15 + i % 4 * 0.12, Ease.Sine, Dir.In)
			later(bit, 1.6, function() bit:Destroy() end)
		end)
	end
end

local shout

-- One big word that slams in, holds and leaves: turn calls and praise.
-- below: it stays under this line, where the name plates of augments end.
function Vfx.shout(layer, W, H, word, sub, tint, reduced, below)
	if not layer or not layer.Parent then return end
	if shout and shout.Parent then shout:Destroy() end
	local w, h = math.min(W - 16, 620), if W < 800 then 128 else 136
	local cy = math.min(math.max(H * 0.5, (below or 0) + h / 2), H - h / 2 - 34)
	local host = box(layer, W / 2, cy, w, h + 40, nil)
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.ZIndex = 35
	shout = host
	local words, letters = K.words(host, word, 0, 0, w, h, tint)
	words.ZIndex = 4
	if sub then K.tag(host, w / 2 - 118, h - 8, 236, 36, sub, tint:Lerp(c.deep, 0.4), 19).ZIndex = 5 end
	if not reduced then
		host.Rotation = -4
		local shafts = put(host, "rays", w / 2, h / 2, w * 0.4, w * 0.4, tint, 0.2, 1)
		swell(shafts, w * 1.05, w * 1.05, 0.3)
		tween(shafts, { Rotation = 50 }, 1.2, Ease.Linear)
		put(host, "glow", w / 2, h / 2, w * 1.1, h * 2.3, tint:Lerp(c.deep, 0.5), 0.05, 1)
		for i = 1, 2 do
			local v = put(host, "streak", w / 2, if i == 1 then 6 else h - 4, 60, 22, c.white, 0.05, 3)
			swell(v, w * 1.25, 14, 0.34)
			melt(v, 0.3, 0.4)
		end
		slam(letters, 0.045)
		later(host, 0.045 * #letters, function()
			spray(host, "shard", w / 2, h / 2, 12, w * 0.56, tint, 32, 0.6, 2)
			ring(host, w / 2, h / 2, w * 0.3, w * 1.2, tint, 0.5, 2)
		end)
		if #letters == 0 then
			local fit = Instance.new("UIScale")
			fit.Scale = 0.3
			fit.Parent = host
			tween(fit, { Scale = 1 }, 0.28, Ease.Back)
		end
	end
	untouchable(host)
	task.delay(if reduced then 0.9 else 1.1, function()
		if host.Parent and not reduced then
			dissolve(host, 0.16)
			tween(host, { Position = UDim2.fromOffset(W / 2, cy - 54) }, 0.18)
			task.wait(0.19)
		end
		if host.Parent then host:Destroy() end
		if shout == host then shout = nil end
	end)
end

return Vfx
