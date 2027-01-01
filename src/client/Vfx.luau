-- RUMMY CHAOS visual effects: cut-ins, hits, wins and signature moves.
-- Painted parts on a layer above the page. Nothing on it takes input, and
-- without textures every effect falls back to its name plate and words.
local TweenService = game:GetService("TweenService")
local BoardFrame = require(script.Parent:WaitForChild("Activation"):WaitForChild("BoardFrame"))
local K = require(script.Parent:WaitForChild("Kit"))
local Art = require(script.Parent:WaitForChild("Art"))
local Signature = require(script.Parent:WaitForChild("Signature"))

-- pace is slowed or sped up only by the Studio preview.
local Vfx = { pace = 1 }
local c, box, text = K.c, K.box, K.text
local hex = Color3.fromHex
local Ease, Dir = Enum.EasingStyle, Enum.EasingDirection

local function tween(v, props, dur, style, dir)
	if v then
		TweenService:Create(v, TweenInfo.new((dur or 0.22) / Vfx.pace, style or Ease.Quad, dir or Dir.Out), props):Play()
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
	task.delay(wait / Vfx.pace, function()
		if not v.Parent then return end
		tween(v, { ImageTransparency = 1 }, dur)
		task.delay(dur / Vfx.pace, function()
			if v.Parent then v:Destroy() end
		end)
	end)
end

local function later(host, wait, fn)
	task.delay(wait / Vfx.pace, function()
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
				local v = put(p, "flame", fx, y - s * 0.28, s * 0.8, s * 0.56, if heart == 1 then K.rich(tint):Lerp(c.white, 0.24) else K.rich(tint), heart * 0.1, z + heart, (i % 3 - 1) * 7)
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

-- Letters are pressed into place one after another, like type on a card.
local function press(letters, gap)
	for i, item in ipairs(letters) do
		local v = item.view
		v.ImageTransparency = 1
		v.Size = UDim2.fromOffset(item.w * 1.45, item.h * 1.45)
		later(v, (i - 1) * gap, function()
			tween(v, { Size = UDim2.fromOffset(item.w, item.h), ImageTransparency = 0 }, 0.2, Ease.Quart)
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
	attack = c.mark, gold = c.gold, block = c.blue, reflect = c.blue, convert = c.emerald,
	rulebreak = hex("CE92E2"), time = c.accent, round_win = c.accent, match_win = c.accent, luck = c.accent,
}
-- The awakened collection keeps one colour through its name plate and its strike.
local moveTints = {
	A053 = hex("D39FFF"), A054 = hex("FFD47C"), A059 = hex("79DBFF"), A060 = hex("F8B259"),
	A159 = hex("9F82DE"), A160 = hex("8875DA"), A161 = hex("D4705D"), A162 = hex("76B9DB"), A163 = hex("B479DB"),
	A164 = hex("8C82DE"), A165 = hex("D66679"), A166 = hex("BB5762"), A167 = hex("85C4DE"), A168 = hex("61BAC3"),
	A169 = hex("D4975E"), A170 = hex("D4B95F"), A171 = hex("D4B25C"), A172 = hex("D8A16B"),
	C051 = hex("AF8FE1"), C052 = hex("8B82DE"), C053 = hex("84D6FF"),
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
	local shafts = put(plate, "rays", d / 2 - 12, h / 2, d * 1.9, d * 1.9, tint, 0.6, 1)
	put(plate, "glow", d / 2 - 12, h / 2, d * 1.5, d * 1.5, tint, 0.5, 1)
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
		fit.Scale = 0.92
		fit.Parent = plate
		tween(fit, { Scale = 1 }, 0.26, Ease.Quart)
		plate.Position = UDim2.fromOffset(x - 60, y)
		tween(plate, { Position = UDim2.fromOffset(x, y) }, 0.26, Ease.Quart)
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
local function shade(host, W, H, tint, depth, clipped)
	local dark = box(host, -500, -500, W + 1000, H + 1000, c.deep)
	dark.ZIndex = 0
	dark.BackgroundTransparency = 1
	tween(dark, { BackgroundTransparency = depth }, 0.16)
	local edge = put(host, "vignette", W / 2, H / 2, W + 460, H + 460, K.rich(tint):Lerp(c.deep, 0.8), 1, 0)
	if clipped then
		dark.Position, dark.Size = UDim2.fromScale(0, 0), UDim2.fromScale(1, 1)
		if edge then edge.Position, edge.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1.2, 1.2) end
	end
	tween(edge, { ImageTransparency = 0.1 }, 0.16)
	return function(dur)
		tween(dark, { BackgroundTransparency = 1 }, dur)
		tween(edge, { ImageTransparency = 1 }, dur)
	end
end

-- Title card across the glass with a relic on one side and its name on the other.
-- o: heading, title, sub, who, stars, relic(parent, d), foot(parent, x, y, w)
local function banner(host, W, cy, tint, o, reduced)
	local port = W < 800
	local h = if port then 178 else 172
	local bandHeight = h + 22
	local span = if port then W - 8 else math.min(W - 40, 800)
	local left = (W - span) / 2
	local set = box(host, W / 2, cy, W, h, nil)
	set.AnchorPoint = Vector2.new(0.5, 0.5)
	set.ZIndex = 6
	local band = put(set, "band", W / 2, h / 2, W + 360, if reduced then bandHeight else 8, K.rich(tint):Lerp(c.white, 0.1), 0, 1)
	if band then
		if not reduced then swell(band, W + 360, bandHeight, 0.16) end
	else
		local flat = box(set, -180, -11, W + 360, bandHeight, tint:Lerp(c.deep, 0.76))
		K.stroke(flat, tint, 3)
	end
	-- Keep the owner's name under the seal, leaving a separate fitted column
	-- for the technique and the measured outcome. The rays may bleed. Text may not.
	local d = math.min(h * 0.79, span * 0.29)
	local rx = left + d / 2 + 9
	local ry = h * 0.395
	local shafts = put(set, "rays", rx, ry, h * 2.2, h * 2.2, tint:Lerp(c.white, 0.3), 0.5, 2)
	local seal = put(set, "sigil", rx, ry, h * 1.5, h * 1.5, tint:Lerp(c.white, 0.5), 0.45, 2)
	put(set, "glow", rx, ry, h * 1.5, h * 1.5, tint, 0.35, 2)
	local art = box(set, rx, ry, d, d, nil)
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.ZIndex = 4
	o.relic(art, d)
	local tx = math.floor(left + d + 26)
	local tw = math.floor(left + span - tx - 18)
	local active = o.technique ~= nil
	local titleY = if active then 48 else 62
	local head, letters = K.words(set, if o.reveal then "프리즘 발동" else o.heading, tx + 6, 8, tw - 12, if active then 41 else 55, c.accent)
	head.ZIndex = 6
	local title = text(set, tx, titleY, tw, if active then 28 else 39, o.title, if active then 21 elseif port then 26 else 31, c.white, "center", "display")
	title.Name, title.ZIndex = "HeadlineTitle", 6
	K.outline(K.fit(title, 11), c.deep, 2.1)
	if active then
		local bw = math.min(tw, 348)
		local ribbon = box(set, tx + (tw - bw) / 2, 79, bw, 43, tint:Lerp(c.deep, 0.8), 10)
		ribbon.ZIndex, ribbon.Name = 7, "Technique"
		K.stroke(ribbon, tint:Lerp(c.white, 0.28), 1.4, 0.16)
		local inset = if o.ingredient then 50 else 10
		if o.ingredient then
			K.emblem(ribbon, 6, 2, 39, o.ingredient, tint).ZIndex = 8
		end
		local label = text(ribbon, inset, 2, bw - inset - 12, 39, o.technique, if port then 23 else 26, tint:Lerp(c.white, 0.66), "center", "display")
		label.Name, label.ZIndex = "ActiveSkill", 8
		K.outline(K.fit(label, 12), c.deep, 1.7)
		if not reduced then
			ribbon.Position = UDim2.fromOffset(tx + (tw - bw) / 2, 84)
			tween(ribbon, { Position = UDim2.fromOffset(tx + (tw - bw) / 2, 79) }, 0.21, Ease.Quart)
		end
	end
	if o.foot then
		o.foot(set, tx, 106, tw)
	else
		local y = if active then 125 else 102
		local sub = text(set, tx, y, tw, h - y - 7, o.primer or o.sub or "", if active then 17 else 19, tint:Lerp(c.white, 0.82), "center", "bold", true)
		sub.Name, sub.ZIndex = "HeadlineResult", 6
		K.outline(K.fit(sub, 10), c.deep, 1.5)
		if o.reveal or o.clock then
			local function showScore()
				if not head.Parent or not set.Parent then return end
				head:Destroy()
				local win, chars = K.words(set, o.heading, tx + 6, 8, tw - 12, if active then 41 else 55, c.accent)
				win.Name, win.ZIndex = "PrismVictory", 6
				sub.Text, sub.TextColor3 = o.sub, c.white
				press(chars, 0.025)
				local size = Instance.new("UIScale")
				win.AnchorPoint = Vector2.new(0.5, 0.5)
				win.Position = UDim2.fromOffset(tx + tw / 2, 8 + (if active then 20.5 else 27.5))
				size.Scale, size.Parent = 1.12, win
				tween(size, { Scale = 1 }, 0.25, Ease.Quart)
				untouchable(win)
			end
			later(set, o.reveal or o.clock, function()
				if o.reveal then showScore() else o.lateScore = showScore end
			end)
		end
	end
	if o.who and o.who ~= "" then
		local who = K.tag(set, rx - d / 2, h - 35, d, 25, o.who, tint:Lerp(c.deep, 0.3), 14)
		who.Name, who.ZIndex = "HeadlineOwner", 7
	end
	for i = 1, o.stars or 0 do
		local star = put(set, "grade", rx + (i - (o.stars + 1) / 2) * 26, h - 52, 30, 30, nil, 0, 7)
		if star and not reduced then
			star.ImageTransparency = 1
			later(star, 0.2 + i * 0.055, function()
				star.ImageTransparency = 0
				star.Size = UDim2.fromOffset(42, 42)
				swell(star, 30, 30, 0.2)
			end)
		end
	end
	untouchable(set)
	if not reduced then
		local fit = Instance.new("UIScale")
		fit.Scale = 1.5
		fit.Parent = art
		tween(fit, { Scale = 1 }, 0.2, Ease.Quad, Dir.In)
		art.Position = UDim2.fromOffset(rx - 25, ry - 10)
		tween(art, { Position = UDim2.fromOffset(rx, ry) }, 0.2, Ease.Quad, Dir.In)
		tween(shafts, { Rotation = 135 }, o.span or 2.1, Ease.Linear)
		tween(seal, { Rotation = -105 }, o.span or 2.1, Ease.Linear)
		later(set, 0.19, function()
			ring(set, rx, ry, d * 0.6, d * 1.9, tint, 0.42, 5)
			spray(set, "shard", rx, ry, 6, d * 0.95, tint, 26, 0.5, 5)
		end)
		press(letters, 0.035)
		title.Position = UDim2.fromOffset(tx, titleY + 5)
		tween(title, { Position = UDim2.fromOffset(tx, titleY) }, 0.28, Ease.Quart)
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

-- Only a new dedicated scene asks whether a legacy headline still owns
-- the stage. Existing shows keep their original duration and priority.
function Vfx.occupied()
	if (headline and headline.Parent) or (cutIn and cutIn.Parent) then return true end
	for _, entry in ipairs(activeCards) do
		if entry.frame.Parent then return true end
	end
	return false
end

function Vfx.isShow(ev)
	return ev.jackpot or (ev.tier or 0) >= 4
end

-- X-tier augments and the jackpot.
function Vfx.showCutIn(layer, W, H, ev, card, who, reduced)
	if not layer or not layer.Parent then return end
	-- A finale owns the stage: hits that belong to it only show on the seats.
	if headline and headline.Parent then return end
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
		heading = if ev.jackpot then "잭팟"
			elseif ev.kind == "collab_unlock" then "콜라보 완성" elseif ev.isCollab then "콜라보 발동" else "초월 발동",
		title = if ev.jackpot then sub else title,
		sub = if sub ~= title then sub else "",
		who = who,
		stars = math.clamp(ev.tier or 0, 0, 4),
		relic = function(p, d)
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
	flames(f.layer, f.ax, f.ay + 42, 100, 84, hex("6CA8D8"), 5, 36)
	ring(f.layer, f.ax, f.ay, 40, 230, f.tint, 0.5, 35)
	if f.hit then
		cut(f.layer, f.tx, f.ty, 190, 34, f.tint, 0.22)
		cut(f.layer, f.tx, f.ty, 190, -40, hex("6CA8D8"), 0.32)
	end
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
		cut(f.layer, f.tx, f.ty, 170 + i * 30, 50 - i * 46, ({ f.tint, hex("8FD5BC"), hex("E59DBD") })[i], (i - 1) * 0.12)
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
		puffs(f.layer, f.tx, f.ty, 8, 170, hex("DDD4C7"), 120, 35)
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

---- Hits and gains by kind ----------------------------------------------------

local kinds = {}

function kinds.attack(f)
	boom(f.layer, f.tx, f.ty, 120, f.tint, 36)
	cut(f.layer, f.tx, f.ty, 170, -32, f.tint, 0.05)
end

function kinds.block(f)
	-- A crystal ward springs up, flashes and holds for a beat.
	local shield = put(f.layer, "sigil", f.ax, f.ay, 40, 40, hex("B0E3EA"), 0, 37)
	swell(shield, 170, 170, 0.22, Ease.Back)
	tween(shield, { Rotation = 45 }, 0.7, Ease.Linear)
	melt(shield, 0.4, 0.26)
	light(f.layer, f.ax, f.ay, 60, 210, c.blue, 0.6, 35)
	ring(f.layer, f.ax, f.ay, 60, 200, c.blue, 0.5, 36)
	spray(f.layer, "shard", f.ax, f.ay, 8, 92, hex("B0E3EA"), 28, 0.46, 38)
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

-- A twelve-mark dial runs backwards and snaps shut on the targeted seat.
-- The same face appears behind the combination band, at a larger scale.
local function clockSeal(layer, x, y, radius, tint, z, lock)
	local d = radius * 2
	local face = box(layer, x, y, d, d, nil)
	face.Name, face.ZIndex = "ClockSeal", z
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	put(face, "glow", radius, radius, d * 1.5, d * 1.5, tint, 0.24, 1)
	local seal = put(face, "sigil", radius, radius, d * 1.14, d * 1.14, tint, 0.18, 2)
	tween(seal, { Rotation = -75 }, 0.45, Ease.Quart)
	local unit = radius / 90
	for i = 0, 11 do
		local angle = i * math.pi / 6
		local major = i % 3 == 0
		local tick = box(face, radius * (1 + 0.82 * math.sin(angle)), radius * (1 - 0.82 * math.cos(angle)),
			unit * (if major then 5 else 3), unit * (if major then 17 else 10), if major then c.gold else tint:Lerp(c.white,0.75), 2)
		tick.AnchorPoint, tick.Rotation, tick.ZIndex = Vector2.new(0.5,0.5), i*30, 3
	end
	for i = 1, 2 do
		local pivot = box(face, 0, 0, d, d, nil)
		pivot.Rotation, pivot.ZIndex = if i == 1 then 295 else 139, 4
		local length = radius * (if i == 1 then 0.7 else 0.5)
		box(pivot, radius - 2.5*unit, radius - length, 5*unit, length + 8*unit, if i == 1 then c.white else c.gold, 3)
		tween(pivot, {Rotation = if lock then 0 elseif i == 1 then 120 else 0}, 0.34, Ease.Quart)
	end
	put(face, "grade", radius, radius, 22*unit, 22*unit, nil, 0, 6)
	untouchable(face)
	later(face, 0.34, function()
		ring(face, radius, radius, d*0.7, d*1.28, c.white, 0.32, 7)
		if lock then
			for _, a in ipairs({ -38, 38 }) do
				local bar = put(face, "streak", radius, radius, 0, 12*unit, c.gold, 0, 6, a)
				swell(bar, d*1.2, 12*unit, 0.14)
			end
		end
	end)
	later(face, 0.79, function() dissolve(face, 0.23) end)
	later(face, 1.04, function() face:Destroy() end)
end

function kinds.time(f)
	local r = math.min(70, f.H * 0.13)
	local x, y = math.clamp(f.tx, r + 4, f.W - r - 4), math.clamp(f.ty, r + 4, f.H - r - 4)
	clockSeal(f.layer, x, y, r, f.tint, 35, f.seconds == 0)
end

function kinds.rulebreak(f)
	local r = f.felt
	local rim = put(f.layer, "rim", r.x + r.w / 2, r.y + r.h / 2, r.w + 16, r.h + 16, f.tint, 0, 34)
	swell(rim, r.w + 44, r.h + 44, 0.6)
	melt(rim, 0.24, 0.36)
	for i = 0, 3 do
		later(f.layer, i * 0.06, function()
			bolt(f.layer, r.x + r.w * (0.14 + i * 0.24), r.y + r.h * (0.3 + i % 2 * 0.36), 54, 138, if i % 2 == 0 then f.tint else hex("A7E0E8"), i * 17 - 24, 36)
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
		layer = layer, W = W, H = H, hit = hit, amount = ev.amount or 1, felt = felt, seconds = ev.seconds,
		ax = ax, ay = ay, tx = tx, ty = ty,
		cx = felt.x + felt.w / 2, cy = felt.y + felt.h / 2,
		tint = moveTints[ev.source] or kindTints[ev.kind] or c.purple,
	})
end

-- "+5장" and friends rising from a player's plate.
function Vfx.playerBurst(layer, W, rect, label, tint, reduced)
	if not layer or not layer.Parent or not rect then return end
	local w, h = math.clamp(rect.w - 5, 96, 200), 54
	local x = math.clamp(rect.x + rect.w / 2, w / 2 + 4, W - w / 2 - 4)
	local y = math.max(h / 2 + 6, rect.y + rect.h * 0.6)
	local host = box(layer, x, y, w, h, nil)
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.ZIndex = 41
	local words, letters = Art.words(host, label, 0, 0, w, h, tint)
	if not words then K.tag(host, 4, 11, w - 8, 32, label, tint:Lerp(c.deep, 0.25), 17) end
	untouchable(host)
	if not reduced then
		if words then press(letters, 0.03) end
		-- Seats in landscape touch the top edge, so the word may only climb a little there.
		local climb = math.clamp(y - h / 2 - 5, 0, 26)
		later(host, 0.24, function()
			tween(host, { Position = UDim2.fromOffset(x, y - climb) }, 0.6)
		end)
		later(host, 0.74, function() dissolve(host, 0.2) end)
	end
	task.delay(0.96 / Vfx.pace, function()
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
		fit.Scale = 1.12
		tween(fit, { Scale = 1 }, 0.3, Ease.Quart)
	end
end

---- Collab finale -------------------------------------------------------------

-- Colour and three icons that fly out of the burst.
local themes = {
	C025 = c.blue, C027 = c.gold, C029 = hex("70D9FF"), C034 = hex("89D9EE"),
	C035 = c.gold, C036 = c.mark, C037 = c.purple, C038 = c.emerald, C039 = c.accent,
	C040 = c.emerald, C044 = c.purple, C045 = hex("8AD6BD"), C046 = hex("DBB679"),
	C047 = hex("D68864"), C048 = hex("8FDDC9"), C049 = hex("DABB73"), C050 = hex("9BCDE4"),
	C051 = moveTints.C051, C052 = moveTints.C052, C053 = moveTints.C053, C055 = hex("FF596C"),
	C056 = hex("ED6B87"), C057 = hex("FF9439"), C058 = hex("F6784A"), C059 = hex("FFD342"),
	C060 = hex("65DCFF"),
}

local function coins(host, W, H, cx, cy, n)
	for i = 1, n do
		local side = if i % 2 == 0 then 1 else -1
		local coin = put(host, "coin", cx + side * W * 0.5, cy + math.sin(i * 2) * H * 0.32, 44, 44, nil, 0, 5)
		tween(coin, { Position = UDim2.fromOffset(cx, cy), Rotation = side * 340 }, 0.34 + i * 0.03, Ease.Quad, Dir.In)
		melt(coin, 0.3 + i * 0.03, 0.06)
	end
end

-- Extra spectacle behind the band for the show-stoppers.
local function clockFinale(host, W, H, cx, cy, tint, ev)
	clockSeal(host, cx, cy, math.min(H * 0.39, W * 0.37, 260), tint, 4, not ev.seconds or ev.seconds == 0)
end
-- Decorative copies only. They never enter the input router or a real meld.
local function cardFan(host, W, H, x, y, faces)
	local d = math.clamp(math.min(H, W) * 0.106, 42, 70)
	local gap = math.min(1.29 * d, (W - 44) / #faces)
	for i, n in ipairs(faces) do
		local k = i - (#faces + 1) / 2
		later(host, (i-1) * 0.048, function()
			local face = K.tile(host, x, y, d, d * 1.29, { n = n, c = (i-1) % 4 + 1, skin = "ivory" })
			face.ZIndex, face.Rotation, face.AnchorPoint = 4, k * 32, Vector2.new(0.5,0.5)
			untouchable(face)
			local ty = y - math.min(y - d * 0.74, 126 + d * 0.6) + math.abs(k) * 6
			tween(face, { Position = UDim2.fromOffset(x+k*gap, ty), Rotation = k * 11 }, 0.32, Ease.Back)
			later(face, 0.72, function()
				dissolve(face, 0.23)
				tween(face, { Position = UDim2.fromOffset(x + k * gap * 1.2, ty - 28) }, 0.26)
				later(face, 0.27, function() face:Destroy() end)
			end)
		end)
	end
end

local shows = {
	C025 = function(host, W, H, x, y, tint)
		local d = math.min(W, H)
		for _, side in ipairs({ -1, 1 }) do
			local ox = x + side * W * 0.3
			cut(host, ox, y, d * 1.12, 90 + 22 * side, tint, 0, 4)
			later(host, 0.19, function()
				cut(host, ox, y, d * 1.24, 90 - 22 * side, c.white, 0, 4)
				spray(host, "shard", ox, y, 10, d * 0.51, tint, 48, 0.65, 4)
			end)
		end
	end,
	C027 = function(host, W, H, x, y)
		coins(host, W, H, x, y, 10)
		cardFan(host, W, H, x, y, {6, 6})
	end,
	C029 = function(host, W, H, x, y)
		local d = math.min(W, H)
		for i, ink in ipairs(K.inks) do
			if i > 4 then break end
			local px = x + (i - 2.5) * math.min(W * 0.18, 156)
			later(host, (i-1)*0.09, function()
				bolt(host, px, y, 100, d * 1.12, ink, 0, 4)
				light(host, px, y - 134, 68, 185, ink:Lerp(c.white,0.25), 0.42, 4)
			end)
		end
	end,
	C034 = function(host, W, H, x, y, tint)
		local d = math.min(W * 0.38, H * 0.47)
		for i=1,6 do
			local a = i * math.pi / 3
			local px, py = x + d * math.sin(a), y + d * math.cos(a)
			local seal = put(host, "sigil", px, py, 42, 42, tint, 0.06, 4)
			tween(seal, {Rotation=i*60, Size=UDim2.fromOffset(d*0.93,d*0.93)}, 0.4, Ease.Quart)
			melt(seal, 0.55, 0.44)
		end
	end,
	C035 = function(host, W, H, x, y, tint)
		for i=1,3 do
			later(host, i*0.075, function()
				local px = x + (i-2)*math.min(120,W*0.18)
				local comet = put(host, "grade", px, H, 88, 88, tint, 0, 4)
				tween(comet, {Position=UDim2.fromOffset(px,H*0.1),Rotation=360}, 0.46, Ease.Quart)
				melt(comet, 0.42, 0.38)
				later(host, 0.25, function() ring(host,px,H*0.1,40,248,tint,0.53,4) end)
			end)
		end
	end,
	C036 = function(host, W, H, x, y, tint)
		local d = math.min(W, H)
		boom(host, x, y, d * 0.69, c.gold, 3)
		flames(host, x, y + H * 0.49, math.min(W, 1080), d * 0.48, tint, 11, 3)
	end,
	C037 = function(host, W, H, x, y) cardFan(host, W, H, x, y, {0, 0, 0, 0}) end,
	C039 = function(host, W, H, x, y) coins(host, W, H, x, y, 22) end,
	C040 = function(host, W, H, x, y) cardFan(host, W, H, x, y, {11, 13, 2}) end,
	C044 = function(host, W, H, x, y, tint)
		for i=1,3 do
			local lens = put(host, "wave", x, y, W*0.91, 36, tint, 0.18, 4, 0)
			swell(lens, math.min(W,930), math.min(H,W) * (0.46 + i * 0.14), 0.27 + i * 0.08)
			melt(lens, 0.55, 0.3)
		end
		cardFan(host,W,H,x,y,{0,0})
	end,
	C045 = function(host,W,H,x,y,tint)
		for i=-1,1,2 do
			puffs(host,x+i*W*0.32,y,7,math.min(W,H)*0.38,tint,132,3)
			cut(host,x,y,W*1.1,i*23,c.gold,0.18,4)
		end
	end,
	C046 = function(host, W, H, x, y)
		cardFan(host,W,H,x,y,{7,7,7})
		for _, side in ipairs({-1, 1}) do
			later(host,0.22,function() ring(host,x+side*W*0.39,y,30,H*0.92,c.gold,0.65,4) end)
		end
	end,
	-- Keep every extra element below the title band. No characters or
	-- external textures: all shapes are drawn by the existing effects kit.
	C055 = function(host, W, H, x, y, tint)
		for i, turn in ipairs({ 33, -33, 61, -61, 0 }) do
			cut(host, x + (i % 2 - 0.5) * W * 0.24, y, math.min(W, H * 1.38), turn, tint, (i - 1) * 0.085, 3)
		end
	end,
	C056 = function(host, W, H, x, y, tint)
		for i = 1, 9 do
			local p = Art.icon(host, 56, x, y, 48)
			if not p then continue end
			p.ZIndex = 4
			local dx = (i - 5) * math.min(W * 0.11, 94)
			p.Rotation = i * 11
			tween(p, { Position = UDim2.fromOffset(x + dx, y + (if i % 2 == 1 then -1 else 1) * H * 0.32),
				Rotation = dx * 0.3 }, 0.58, Ease.Quart)
			melt(p, 0.42, 0.4)
		end
		cut(host, x, y, W * 0.92, -17, tint, 0.16, 3)
	end,
	C057 = function(host, W, H, x, y, tint)
		local d = math.min(W * 0.8, H)
		flames(host, x, y + d * 0.3, d, d * 0.46, tint, 11, 3)
		for i = 1, 3 do cut(host, x, y, d * 1.23, 76 * i, tint, i * 0.11, 3) end
	end,
	C058 = function(host, W, H, x, y, tint)
		for i = 0, 4 do
			local a = (i * 144 - 90) * math.pi / 180
			local tx, ty = x + math.cos(a) * W * 0.35, y + math.sin(a) * H * 0.32
			later(host, i * 0.095, function()
				local ray = put(host, "streak", x, y, 20, 32, tint, 0.1, 3, math.deg(math.atan2(ty - y, tx - x)))
				tween(ray, { Position = UDim2.fromOffset(tx, ty), Size = UDim2.fromOffset(W * 0.36, 18) }, 0.16, Ease.Quad, Dir.In)
				melt(ray, 0.16, 0.11)
				later(host, 0.15, function() boom(host, tx, ty, 94, tint, 3) end)
			end)
		end
	end,
	C059 = function(host, W, H, x, y, tint)
		local d = math.min(W, H)
		later(host, 0.17, function()
			boom(host, x, y, d * 0.63, tint, 3)
			for i = 1, 3 do ring(host, x, y, 40, W * (0.65 + i * 0.17), c.white, 0.28 + i * 0.1, 4) end
		end)
	end,
	C060 = function(host, W, H, x, y, tint)
		for i = -2, 2 do
			local tx, ty = x + i * math.min(W * 0.18, 188), y - H * 0.29 + math.abs(i) * 23
			later(host, math.abs(i) * 0.085, function()
				puffs(host, tx, ty, 4, 66, tint, 82, 3)
				local twin = Art.icon(host, 62, x, y, 74)
				if not twin then return end
				twin.ZIndex, twin.AnchorPoint = 4, Vector2.new(0.5, 0.5)
				tween(twin, { Position = UDim2.fromOffset(tx, ty), Rotation = i * 12 }, 0.26, Ease.Back)
				melt(twin, 0.6, 0.26)
			end)
		end
	end,
	C038 = clockFinale,
	C047 = function(host, W, _H, cx, cy, tint)
		for i = -1, 1 do
			later(host, (i + 1) * 0.12, function() boom(host, cx + i * math.min(W * 0.31, 320), cy + 130, 150, if i == 0 then c.gold else tint, 7) end)
		end
	end,
	C048 = function(host, W, H, cx, cy) coins(host, W, H, cx, cy, 16) end,
	C049 = function(host, W, H, cx, cy) cardFan(host,W,H,cx,cy,{6,7,8}) end,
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
}

-- When the ingredients meet, and when the whole finale has left the screen.
Vfx.finaleBurst, Vfx.finaleLength, Vfx.finaleStill = 0.43, 4.05, 2.4

-- Seconds from the onset of the supplied takes. Keep a short tail for the
-- impact without stretching the voice. Unlocks are instrumental only.
local timing = {
	C038 = { 4.74, 2.65 }, C051 = { 5.45, 4.04 },
	C052 = { 4.0, 2.04 }, C053 = { 5.18, 3.90 },
	C055 = { 4.36, 2.53 }, C056 = { 4.94, 3.48 },
	C057 = { 4.0, 2.55 }, C058 = { 4.68, 3.97 },
	C059 = { 4.81, 3.64 }, C060 = { 4.0, 1.58 },
}
function Vfx.timing(id, unlock, mode)
	if not unlock and id == "C051" and mode == "attack" then return 3.36, 2.04 end
	if not unlock and id == "C053" and mode == "charge" then return 2.25, 1.22 end
	local cue = not unlock and timing[id]
	if cue then return cue[1], cue[2] end
	-- Reserve a clear look at the melds inside the four-second review.
	if not unlock and mode == "finish" then return 2.18, 1.02 end
	return Vfx.finaleLength, 2.54
end

local spectrum = {
	hex("FF817B"), hex("FFD97B"), hex("97F2B5"), hex("56DEFA"),
	hex("91A8FF"), hex("D299FF"), hex("FF92B0"),
}
local stops = {}
for i, color in ipairs(spectrum) do
	stops[i] = ColorSequenceKeypoint.new((i - 1) / (#spectrum - 1), color)
end
local iridescence = ColorSequence.new(stops)

-- A pair is an immediate perk, never a cut-in. It leaves the board usable.
-- Layout changes must not replay a tween, sound, or a scoring event.
-- A live shot uses felt coordinates, while the Studio gallery is isolated.
local fitPair, fitFinale
function Vfx.reflow(view)
	if fitPair and not fitPair(view) then fitPair = nil end
	if fitFinale and not fitFinale(view) then fitFinale = nil end
end

function Vfx.pair(layer, W, recipe, view)
	for _, v in ipairs(layer:GetChildren()) do
		if v.Name == "PairBonus" then v:Destroy() end
	end
	local width = math.min((if view then select(3, BoardFrame.bounds(view)) else W) - 28, 534)
	local p = box(layer, (W - width) / 2, 78, width, 64, c.deep, 13)
	if view then
		local scale = Instance.new("UIScale")
		scale.Parent = p
		p.AnchorPoint = Vector2.new(0.5, 0)
		fitPair = function(current)
			if not p.Parent then return false end
			local x, y, w, h = BoardFrame.bounds(current)
			p.Position = UDim2.fromOffset(x + w / 2, y + math.min(9, h * 0.05))
			scale.Scale = math.min((w - 12) / width, h / 72, 1)
			return true
		end
		fitPair(view)
	end
	p.ZIndex, p.Name = 31, "PairBonus"
	K.stroke(p, c.accent, 1.6, 0.08)
	K.emblem(p, 9, 6, 52, recipe, c.accent)
	K.fit(text(p, 72, 3, width - 84, 27, "2 / 3   ·   " .. recipe.pairName, 18, c.accent, "left", "display"), 12)
	K.fit(text(p, 72, 30, width - 84, 27, recipe.pairDesc, 16, c.white, "left", "bold"), 11)
	untouchable(p)
	later(p, 2.4, function()
		dissolve(p, 0.18)
		later(p, 0.2, function() p:Destroy() end)
	end)
end

-- The facets turn inward before the impact, then refract out through both
-- sides of the title. All repeating work belongs to this disposable host.
local function spectrumStage(host, W, H, x, y, tint, duration, impact, reduced)
	local d = math.min(W, H * 1.12, 810)
	local space = box(host, 0, 0, W, H, nil)
	space.ZIndex, space.Name = 2, "Prism"
	for i, side in ipairs({ -1, 1 }) do
		local edge = box(space, 0, y + side * (if W < 800 then 93 else 90) - 2, W, 4, c.white)
		edge.ZIndex = 5
		local glass = Instance.new("UIGradient")
		glass.Color, glass.Rotation, glass.Parent = iridescence, (i - 1) * 180, edge
		if reduced then continue end
		local sun = put(space, "glow", x + side * W * 0.35, y, d, d, spectrum[i * 3], 0.52, 1)
		tween(sun, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(d * 0.6, d * 0.6) },
			impact, Ease.Sine, Dir.In)
		melt(sun, impact, 0.23)
		local iris = put(space, if i == 1 then "sigil" else "rays", x, y, d, d, tint:Lerp(c.white, 0.28), 0.58, 1)
		tween(iris, { Rotation = 128 * side, Size = UDim2.fromOffset(d * 0.77, d * 0.77) }, impact, Ease.Linear)
		melt(iris, impact, 0.2)
	end
	untouchable(space)
	if reduced then return end
	for i = 1, 14 do
		local a, color = i * math.pi / 7, spectrum[(i - 1) % 7 + 1]
		local cX, cY = math.cos(a), math.sin(a)
		local reach = math.min(W * 0.54, 720)
		local shard = put(space, "shard", x + cX * reach, y + cY * H * 0.47,
			24 + (i % 3) * 8, 72 + (i % 3) * 24, color, 0.16, 3, i * 34)
		tween(shard, { Position = UDim2.fromOffset(x, y), Rotation = 90 + math.deg(a) }, impact, Ease.Quart, Dir.In)
		melt(shard, impact - 0.14, 0.14)
		later(space, impact, function()
			local ray = put(space, "streak", x, y, 48, 32, color, 0.02, 4, math.deg(a))
			tween(ray, { Position = UDim2.fromOffset(x + cX * reach, y + cY * H * 0.54),
				Size = UDim2.fromOffset(reach * 0.91, 6) }, 0.6, Ease.Quart)
			melt(ray, 0.27, 0.36)
		end)
	end
	later(space, impact, function()
		ring(space, x, y, 90, d * 1.58, c.white, 0.6, 4)
		local corona = put(space, "rays", x, y, d * 0.37, d * 0.37, tint, 0.09, 3)
		tween(corona, { Rotation = 76, Size = UDim2.fromOffset(d * 1.62, d * 1.62) }, duration - impact, Ease.Quart)
		for i, color in ipairs(spectrum) do
			spray(space, "shard", x, y, 3, d * (0.5 + 0.06 * i), color, 18 + i * 3, 0.54 + i * 0.11, 4)
		end
	end)
	later(space, duration - 0.3, function() dissolve(space, 0.24) end)
end

-- The ingredients circle the seal, crash into it, and the collab takes the stage.
-- Returns its host, plus a stage between the burst and the title band where a
-- dedicated scene can perform, and the top and centre of that band.
-- Fast timeouts usually resolve before the voice reaches its laugh. Promote
-- the same banner at impact instead of starting the clock and sound twice.
local liveClock
function Vfx.scoreClock(ev)
	local pending = liveClock
	if not pending or ev.source ~= "C038" or pending.seat ~= ev.seat then return nil end
	if not pending.host.Parent or pending.host ~= headline then return nil end
	local o = pending.options
	o.heading = if ev.match then "매치 우승" else "판 승리   +" .. (ev.points or 1) .. "점"
	o.reveal, o.primer, o.sub = o.clock, o.sub, ev.text
	if o.lateScore then o.lateScore() end
	liveClock = nil
	return pending.host
end

-- A sandboxed finale leaves the headline of the running match alone.
function Vfx.finale(layer, W, H, ev, recipe, who, reduced, C, sandbox, view)
	if not layer or not layer.Parent or not recipe then return end
	if not sandbox then
		if headline then headline:Destroy() end
		if cutIn and cutIn.Parent then cutIn:Destroy() end
	end
	local tint = themes[recipe.id] or c.gold
	view = view or { framed = true, w = W, h = H }
	local x, y, fw, fh = BoardFrame.bounds(view)
	local frame = box(layer, x, y, fw, fh, nil)
	frame.Name, frame.ZIndex = "Collab " .. recipe.id, 33
	frame.ClipsDescendants, frame.Active = true, false
	-- Title, recipe seals and trails are authored in fixed units. Scale this
	-- local canvas, never the player's rack or the entire screen.
	local trails = ev.trail and #ev.trail > 0
	local k = math.min(fw / 520, fh / (if trails then 390 else 310), 1.35)
	W, H = fw / k, fh / k
	local host = box(frame, 0, 0, W, H, nil)
	host.Name, host.Active, host.ZIndex = "Canvas", false, 2
	host.AnchorPoint, host.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = k, host
	if not sandbox then
		headline, liveClock = frame, nil
		fitFinale = function(current)
			if not frame.Parent then return false end
			local left, top, width, height = BoardFrame.bounds(current)
			frame.Position, frame.Size = UDim2.fromOffset(left, top), UDim2.fromOffset(width, height)
			scale.Scale = math.min(width / math.min(W, 840), height / H, 1.35)
			return true
		end
	end
	local cx, cy = W / 2, H * (if trails then 0.42 else 0.5)
	local unlock, win = ev.kind == "collab_unlock", ev.kind == "prism_win"
	local duration, impact = Vfx.timing(recipe.id, unlock, if win then "finish" else ev.mode)
	local unique = not unlock and not reduced and Art.signatureReady() and Signature[recipe.id]
	local o = {
		heading = if unlock then "콜라보 완성" elseif win and ev.match then "매치 우승"
			elseif win then "판 승리   +" .. (ev.points or 1) .. "점" else "프리즘 발동",
		title = recipe.name,
		span = duration - Vfx.finaleBurst,
		reveal = if win and not reduced then impact - Vfx.finaleBurst else nil,
		primer = if win and not reduced then recipe.summary else nil,
		sub = if ev.kind ~= "collab_unlock" and ev.text and summary(ev) ~= "" then summary(ev) else recipe.summary,
		technique = ev.technique,
		ingredient = ev.skill and C.byId[ev.skill],
		who = who,
		stars = math.clamp(recipe.tier + 1, 1, 4),
		relic = function(p, d) K.emblem(p, 0, 0, d, recipe, tint) end,
	}
	if not sandbox and not reduced and ev.kind == "combo" and recipe.id == "C038" then
		o.clock = impact - Vfx.finaleBurst
		liveClock = { seat = ev.seat, host = frame, options = o }
	end
	local lift = shade(frame, fw, fh, tint, if reduced then 0.40 elseif win then 0.13 else 0.25, true)
	local focusY = cy
	if unique then
		local extra = if ev.trail and #ev.trail > 0 then 36 else 0
		cy = math.floor(math.min(H - 110 - extra, H * .69))
		focusY = math.max(42,(cy - 90) * .52)
	else
		spectrumStage(host, W, H, cx, cy, tint, duration, impact, reduced)
	end
	local stage = box(host, 0, 0, W, H, nil)
	stage.Name, stage.ZIndex, stage.Active = "Stage", 5, false
	local leave
	local function showBanner(at)
		leave = banner(host,W,at,tint,o,reduced)
		local trail = ev.trail
		if not trail or #trail == 0 then return end
		local w = math.min(W - 44, 566)
		local rows = math.max(1,math.min(3,math.floor((H - at - 108)/36)))
		for i=1,math.min(rows,#trail) do
			local label = trail[i]
			if i == rows and #trail > rows then label ..= "  +" .. (#trail - rows) end
			local plate = K.tag(host,(W-w)/2,at+106+(i-1)*36,w,31,label,tint:Lerp(c.deep,0.52),16)
			plate.ZIndex,plate.Name,plate.Active = 8,"CompanionSkill",false
		end
	end
	if reduced then
		showBanner(cy)
	elseif unique then
		unique({
			p = stage, ev = ev, w = W, x = cx, y = focusY,
			d = math.max(76, math.min(W * .65, cy - 97, 418)),
			length = duration, hit = impact, now = 0,
			move = tween, delay = later, fade = melt, dissolve = dissolve, passive = untouchable,
			light = light, ring = ring, spray = spray,
		})
		later(host, Vfx.finaleBurst, function() showBanner(cy) end)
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
			local focus = id == ev.skill
			local medal = box(orbit, x, y, 104, 104, nil)
			medal.AnchorPoint = Vector2.new(0.5, 0.5)
			medal.ZIndex = if focus then 5 else 3
			if focus then ring(orbit, x, y, 80, 145, c.gold, 0.28, 3) end
			put(medal, "glow", 52, 52, 190, 190, tint, 0.2, 0)
			put(medal, "medal", 52, 52, 108, 108, nil, 0, 1)
			local pad = if focus then 3 else 13
			K.emblem(medal, pad, pad, 104 - pad * 2, C.byId[id], if focus then c.gold else tint).ZIndex = 2
			medal.Rotation = math.cos(a) * 32
			tween(medal, { Rotation = 0, Position = UDim2.fromOffset(cx, cy) }, 0.32 + i * 0.026, Ease.Quart, Dir.In)
		end
		untouchable(orbit)
		later(host, Vfx.finaleBurst, function()
			orbit:Destroy()
			boom(host, cx, cy, math.min(W * 0.62, 380), tint, 3)
			for i = 1, 2 do ring(host, cx, cy, 120, H * (0.9 + i * 0.4), if i == 1 then c.white else tint, 0.5 + i * 0.1, 2) end
			for i = 1, 12 do
				local a = (i + 0.15) * math.pi / 6
				local dx, dy = math.cos(a), math.sin(a)
				local far = math.min(W * 0.62, 640) * (0.8 + i % 3 * 0.12)
				local v = put(host, "streak", cx + dx * 60, cy + dy * 60, 70, 14, if i % 2 == 0 then tint else c.white, 0, 3, math.deg(a))
				tween(v, { Position = UDim2.fromOffset(cx + dx * far, cy + dy * far), Size = UDim2.fromOffset(260, 9) }, 0.34 + i % 3 * 0.06, Ease.Quart)
				melt(v, 0.2, 0.22)
			end
			for i = 1, 6 do
				local a = math.pi * 2 * i / 6 + 0.3
				local reach = math.min(520, W * 0.55) * (0.76 + i % 3 * 0.12)
				local ingredient = C.byId[recipe.requiredIds[(i - 1) % count + 1]]
				local token = Art.card(host, ingredient, cx, cy, 46 + i % 3 * 12)
				if token then
					token.AnchorPoint = Vector2.new(0.5, 0.5)
					token.ZIndex = 4
					tween(token, { Position = UDim2.fromOffset(cx + math.cos(a) * reach, cy + math.sin(a) * reach * 0.8), Rotation = math.cos(a) * 40 }, 0.7, Ease.Quart)
					melt(token, 0.42, 0.4)
				end
			end
			showBanner(cy)
		end)
		later(host, impact, function()
			if shows[recipe.id] then shows[recipe.id](host, W, H, cx, cy, tint, ev) end
			for _, side in ipairs({ -1, 1 }) do
				local bloom = put(host, "streak", cx, cy + side * 90, 60, 28, c.white, 0.12, 7)
				swell(bloom, W * 1.36, 6, 0.32)
				melt(bloom, 0.1, 0.28)
			end
		end)
	end
	task.delay((if reduced then Vfx.finaleStill else duration - 0.23) / Vfx.pace, function()
		if not host.Parent then return end
		if not reduced then
			if leave then leave(0.2) end
			lift(0.2)
			task.wait(0.23 / Vfx.pace)
		end
		frame:Destroy()
		if headline == frame then headline, liveClock, fitFinale = nil, nil, nil end
	end)
	return frame, stage, cy - (if W < 800 then 89 else 86), focusY
end

-- No glow, camera motion or particles over the next draft.
function Vfx.roundResult(layer, W, who, message)
	if not layer or not layer.Parent then return end
	local w = math.min(350, W - 36)
	local plate = box(layer, (W - w) / 2, 83, w, 34, c.deep, 9)
	plate.Name, plate.ZIndex, plate.Active = "RoundResult", 31, false
	K.fit(text(plate, 6, 0, w - 12, 34, who .. "   ·   " .. (message or "판 승리"), 16, c.accent, "center", "bold"), 11)
	task.delay(1.5, function()
		if plate.Parent then plate:Destroy() end
	end)
end

return Vfx
