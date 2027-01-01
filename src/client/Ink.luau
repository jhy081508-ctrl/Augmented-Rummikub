-- Paper, ink and vermilion shared by the lobby and tabletop controls.
-- The actual tiles, felt and character illustrations keep their original colors.
local K = require(script.Parent:WaitForChild("Kit"))
local box, hex = K.box, Color3.fromHex
local Ink = {}
local c = {
	deep = hex("141214"), panel = hex("211B1B"), paper = hex("F2DABB"),
	white = hex("F8EBDD"), vermilion = hex("DD4935"), gold = hex("E7B364"),
	sub = hex("B8A89A"), danger = hex("FF9784"),
}
Ink.c = c

-- Inset strokes stay inside the original silhouette, even under a scroll clip.
local function line(v, w, h, r, inset, color, fade)
	local inner = box(v, inset, inset, w - inset * 2, h - inset * 2, nil, math.max(0, r - inset))
	K.stroke(inner, color, 1, fade)
	return inner
end

-- The small controls don't need the four corner ornaments of a full sheet.
function Ink.plate(p, x, y, w, h, fill, edge, fade)
	local face = box(p, x, y, w, h, fill or c.panel, 6)
	line(face, w, h, 6, 1, edge or c.gold, fade or 0.64)
	return face
end

function Ink.panel(p, x, y, w, h, compact)
	local v = box(p, x, y, w, h, c.panel, 7)
	v.BackgroundTransparency = 0.06
	line(v, w, h, 7, 1, c.gold, 0.52)
	line(v, w, h, 7, 5, c.gold, 0.88)
	-- Four short registration marks, interrupted where the two rules meet.
	for _, right in ipairs({ false, true }) do
		for _, lower in ipairs({ false, true }) do
			local u, t = if right then w - 6 else 6, if lower then h - 6 else 6
			box(v, if right then u - 24 else u, t, 24, 1, c.gold).BackgroundTransparency = 0.18
			box(v, u, if lower then t - 24 else t, 1, 24, c.gold).BackgroundTransparency = 0.18
			box(v, u - 1.5, t - 1.5, 4, 4, c.gold).Rotation = 45
		end
	end
	if not compact then box(v, 13, 21, 4, 21, c.vermilion) end
	return v
end

function Ink.row(list, y, w, h, open)
	local row = box(list, 0, y, w, h, if open then hex("322725") else hex("211F20"), 5)
	line(row, w, h, 5, 1, if open then c.gold else c.sub, if open then 0.71 else 0.83)
	return row
end

function Ink.medal(row, d, open)
	local medal = box(row, 13, 9, d, d, c.deep, d / 2)
	local tint = if open then c.gold else c.sub
	line(medal, d, d, d / 2, 1, tint, 0.22)
	line(medal, d, d, d / 2, 4, tint, 0.75)
	for _, y in ipairs({ 2, d - 2 }) do
		box(medal, d / 2 - 2, y - 2, 4, 4, tint).Rotation = 45
	end
	return medal
end

function Ink.seat(p, x, y, w, h, taken, mine)
	local card = box(p, x, y, w, h, if mine then hex("3C2A24") elseif taken then hex("302525") else c.deep, 14)
	card.BackgroundTransparency = if taken then 0.08 else 0.46
	line(card, w, h, 14, 1, if mine then c.gold else c.sub, if mine then 0.24 elseif taken then 0.58 else 0.76)
	if mine then line(card, w, h, 14, 5, c.gold, 0.82) end
	return card
end

-- Retain the same TextButton, corner radius and label baseline as Kit.cap.
-- Only pigment changes on input. No layout, scale or hit region tween.
function Ink.cap(p, x, y, w, h, style, fn, name)
	local r = math.min(5, math.floor(h * 0.12))
	local v = K.hit(p, x, y, w, h, fn, r)
	v.Name = name
	local primary = style == "primary"
	local selected = style == "selected"
	local quick = style == "play" or style == "go"
	local hot = style == "ability" or style == "rune"
	local paper = primary or selected
	local fill = if not fn then hex("2B2626") elseif paper then c.paper
		elseif quick then hex("842F25") elseif style == "on" then hex("513723")
		elseif style == "red" then hex("622724") elseif hot then hex("362821") else c.deep
	local color = if not fn then c.sub elseif paper then c.deep elseif style == "on" or hot then c.gold else c.white
	local face = box(v, 0, 0, w, h, fill, r)
	local edge = if paper then c.deep elseif quick or style == "red" then hex("FFAD82") elseif hot then c.gold else c.paper
	line(face, w, h, r, 1, edge, if not fn then 0.86 elseif paper then 0.89 else 0.55)
	if fn then
		local depth
		if paper then
			depth = box(face, 3, h - 3, w - 6, 2, c.deep, 1)
			depth.BackgroundTransparency = 0.66
		elseif quick then
			line(face, w, h, r, 5, c.paper, 0.72)
		end
		-- A blank native selection image prevents the default blue ring showing
		-- outside the button. Two inset rules remain visible on both pigments.
		local blank = Instance.new("Frame")
		blank.BackgroundTransparency = 1
		blank.Size = UDim2.fromScale(1, 1)
		v.SelectionImageObject = blank
		local focus = line(v, w, h, r, 2, c.deep, 0)
		focus.Name, focus.Visible, focus.ZIndex = "Focus", false, 3
		line(focus, w - 4, h - 4, r - 2, 1, c.gold, 0)
		local over, pressed = false, false
		local hover = if paper then hex("FFE9C9") else fill:Lerp(c.paper, 0.1)
		local down = fill:Lerp(Color3.new(0, 0, 0), 0.1)
		local function paint()
			local nextColor = if pressed then down elseif over then hover else fill
			if K.reduced then face.BackgroundColor3 = nextColor
			else K.tween(face, { BackgroundColor3 = nextColor }, 0.12) end
			if depth then depth.Visible = not pressed end
		end
		v.MouseEnter:Connect(function() over = true paint() end)
		v.MouseLeave:Connect(function() over, pressed = false, false paint() end)
		v.MouseButton1Down:Connect(function() pressed = true paint() end)
		v.MouseButton1Up:Connect(function() pressed = false paint() end)
		v.SelectionGained:Connect(function() focus.Visible = true end)
		v.SelectionLost:Connect(function()
			focus.Visible, pressed = false, false
			paint()
		end)
	end
	return v, face, { [4] = color }, h - (if h >= 60 then 6 elseif h >= 40 then 4 else 3)
end

function Ink.button(p, x, y, w, h, caption, style, fn, size)
	return K.button(p, x, y, w, h, caption, style, fn, size, nil, Ink.cap)
end

function Ink.iconButton(p, x, y, w, h, art, caption, style, fn, size, row)
	return K.iconButton(p, x, y, w, h, art, caption, style, fn, size, row, Ink.cap)
end

-- A switch is one target, including its caption. Color, text and thumb position
-- all indicate its state. Disabled voice playback cannot receive focus.
function Ink.switch(p, x, y, w, h, title, state, toggle)
	local caption = if not toggle then "미등록" elseif state then "켜짐" else "꺼짐"
	local key, face = Ink.cap(p, x, y, w, h, "quiet", toggle, "Action · " .. caption)
	local tint = if state and toggle then c.gold else c.sub
	local mark = box(face, 15, (h-6)/2, 6, 6, tint)
	mark.Rotation = 45
	K.fit(K.text(face, 33, 0, w-182, h, title, 19, c.white, "left", "bold"), 13)
	K.text(face, w-147, 0, 66, h, caption, 16, tint, "right", "bold")
	local track = box(face, w-67, (h-26)/2, 51, 26, if state and toggle then hex("843327") else hex("352F2C"), 13)
	line(track, 51, 26, 13, 1, tint, 0.38)
	box(track, if state and toggle then 28 else 4, 4, 18, 18, if state and toggle then c.paper else c.sub, 9)
	return key
end

return Ink
