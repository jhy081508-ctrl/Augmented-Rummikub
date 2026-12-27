-- RUMMY CHAOS v4.0 client UI: BGM/SFX, augment/collab VFX, 30s/60s timers,
-- off-turn board planning, off-turn augment usage, and clear collab synergy cards.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local touch = Input.TouchEnabled == true
local boardFocus = false
if touch then
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	pcall(function() playerGui.ScreenOrientation = Enum.ScreenOrientation.Sensor end)
	pcall(function() game:GetService("GuiService").TouchControlsEnabled = false end)
end

pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

local shared = game:GetService("ReplicatedStorage"):WaitForChild("Chaos")
local C = require(shared:WaitForChild("Catalog"))
local Rules = require(shared:WaitForChild("Rules"))
local remote = shared:WaitForChild("Match")
local K = require(script:WaitForChild("Kit"))
local Layout = require(script:WaitForChild("Layout"))
local Audio = require(script:WaitForChild("Audio"))
local Vfx = require(script:WaitForChild("Vfx"))
local Art = require(script:WaitForChild("Art"))
local Wardrobe = require(shared:WaitForChild("Wardrobe"))
local reactions = shared:WaitForChild("Reactions")
local Lounge = require(script:WaitForChild("Lounge"))
local Mobile = require(script:WaitForChild("Mobile"))

Audio.init()

local c = K.c
local box, text, btn = K.box, K.text, K.button
local hex = Color3.fromHex

local underlay = Instance.new("ScreenGui")
underlay.Name = "ChaosBackground"
underlay.ResetOnSpawn = false
underlay.ScreenInsets = Enum.ScreenInsets.None
underlay.ClipToDeviceSafeArea = false
underlay.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
underlay.DisplayOrder = 1
local wash = box(underlay, 0, 0, 1, 1, c.bg)
wash.Size = UDim2.fromScale(1, 1)
underlay.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "RummyChaos"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 3
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Put the clock and menu in the actual free part of Roblox's system row.
-- The game board keeps the whole safe play area, even on notched phones.
local hud
if touch then
	local top = Instance.new("ScreenGui")
	top.Name = "ChaosControls"
	top.ResetOnSpawn = false
	top.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	top.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	top.DisplayOrder = 4
	top.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	hud = box(top,0,0,1,1,nil)
	hud.Size = UDim2.fromScale(1,1)
	top.Parent = gui.Parent
end

local backdrop = box(gui, 0, 0, 1, 1, c.bg)
backdrop.Size = UDim2.fromScale(1, 1)
if touch then
	backdrop.BackgroundTransparency = 1
	K.grad(wash, hex("153C46"), hex("06111E"), 63)
end
K.grad(backdrop, hex("153C46"), hex("06111E"), 63)

local root = box(backdrop, 0, 0, 1, 1, nil)
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
local scale = Instance.new("UIScale")
scale.Parent = root

-- Scaled non-blocking VFX overlay matching logical coordinates (W, H).
local vfxLayer = box(root, 0, 0, 1, 1, nil)
vfxLayer.Size = UDim2.fromScale(1, 1)
vfxLayer.ZIndex = 30
vfxLayer.Active = false

local flashOverlay = box(gui, 0, 0, 1, 1, c.white)
flashOverlay.Size = UDim2.fromScale(1, 1)
flashOverlay.BackgroundTransparency = 1
flashOverlay.ZIndex = 29
flashOverlay.Active = false

-- Unscaled non-blocking drag ghost & drop highlight overlay matching screen coordinates.
local dragLayer = box(gui, 0, 0, 1, 1, nil)
dragLayer.Size = UDim2.fromScale(1, 1)
dragLayer.ZIndex = 45
dragLayer.Active = false

local s, me, tiles, owned, activeCombos
local layout, W, H, P, port, compact
local page, turnBody, popup
local render, redrawBoard, show, clock
local timer, roundTimer, bar, barWidth, dialogTimer
local draft, selected, saved, positions = {}, {}, {}, {}
local hasLocalDraft = false
local serverBoardSig = ""
local modal, inspect, skill, castMode = nil, nil, nil, nil
local chosenTiles, refTile, color, number, delta, target = {}, nil, 1, 1, 1, nil
local pendingReplace = nil
local focusRecipe, filter = nil, 0
local recent, arrival, placement = {}, 0, nil
local note, byNumber, animate = "", false, false
local reduceMotion = game:GetService("GuiService").ReducedMotionEnabled
local nonceSeq = 0
local lastEventSeq = 0
local lastCountdownSec = nil
local wasMyTurn = false
local scoreRects = {}
local chipRefs = {}
local recentTriggered = {}
local tableRect = nil
local feltBox, rackBox = nil, nil
local groupRects = {}
local surface = { spots={}, seq=0 }
local function pin(ids,point)
	if not point then return end
	surface.seq+=1
	local mark={x=point.x,y=point.y,seq=surface.seq}
	for _,id in ipairs(ids) do surface.spots[id]=mark end
end
local gestures
local currentCheck = nil

local COLOR_SHORT = { "빨", "파", "검", "주" }

local function nextNonce()
	nonceSeq += 1
	return tostring(nonceSeq)
end

local function send(op, args)
	local payload = args or {}
	payload.op = op
	payload.session = s and s.session
	payload.matchId = s and s.matchId
	payload.turnId = s and s.turnId
	payload.nonce = nextNonce()
	remote:FireServer(payload)
end

local lounge = Lounge.new(send, function(which) show(which) end, function(item)
	Vfx.finale(vfxLayer,W,H,{source=item.id,kind="collab_unlock",isCollab=true,tier=item.tier+1},item,"연습실 미리보기",reduceMotion,C)
end)

local function myTurn()
	return s ~= nil and s.phase == "turn" and s.seat > 0 and s.active == s.seat
end

-- Allow planning melds during opponents' turns too!
local function canPlan()
	return s ~= nil and s.phase == "turn" and me ~= nil and not s.pendingDrawPick
end

-- Allow manual augments, conversions, and exchanges off-turn too!
local function canUseManual()
	if not s or s.phase ~= "turn" or not me or s.pendingDrawPick then
		return false
	end
	if myTurn() and (s.isExtraTurn or s.turnEdited or s.retryActive) then
		return false
	end
	return true
end

local function targetVP()
	return (s and s.targetVP) or C.target
end

local function boardSignature(board)
	local parts = {}
	for _, g in ipairs(board or {}) do
		local ids = table.clone(if type(g) == "table" and g.ids then g.ids else g)
		table.sort(ids)
		table.insert(parts, table.concat(ids, ",") .. ":" .. tostring(g.ruleId or ""))
	end
	table.sort(parts)
	return table.concat(parts, "|")
end

local function clearDraft(keepConfirmed)
	local retained={}
	if keepConfirmed then
		for _,group in ipairs(s.board or {}) do
			for _,id in ipairs(group.ids) do retained[id]=surface.spots[id] end
		end
	end
	surface.spots=retained
	draft, selected, saved = Rules.copyBoard(s and s.board or {}), {}, {}
	hasLocalDraft = false
	note = ""
end

local function normalizeGroup(ids, preferRule, preferJokers, prevOwner)
	local res = Rules.inferBinding(ids, tiles, owned, activeCombos, preferRule, preferJokers)
	if res then
		return {
			ids = res.orderedIds,
			jokers = res.jokers,
			ruleId = res.ruleId,
			owner = if res.ruleId then (prevOwner or s.seat) else nil,
		}
	end
	return { ids = ids, jokers = preferJokers, ruleId = nil, owner = nil }
end

-- Recheck planned rows with hand tiles: a conversion can change their numbers, colors or rule.
local function rebindDraft(handSet)
	for idx, g in ipairs(draft) do
		for _, id in ipairs(g.ids) do
			if handSet[id] then
				draft[idx] = normalizeGroup(table.clone(g.ids), g.ruleId, g.jokers, g.owner)
				break
			end
		end
	end
end

-- Keep pure-hand planned groups intact when the server board updates or an off-turn augment swaps tiles.
local function reconcileDraft(newBoard, newHand, boardChanged)
	local handSet = {}
	for _, id in ipairs(newHand or {}) do
		handSet[id] = true
	end
	local oldBoardSet = {}
	for _, g in ipairs(newBoard or {}) do
		for _, id in ipairs(g.ids) do
			oldBoardSet[id] = true
		end
	end
	if not boardChanged then
		-- Board unchanged (e.g. opponent drew/passed or someone used a manual ability):
		-- keep entire draft, only removing tile IDs that left our hand.
		for idx = #draft, 1, -1 do
			local g = draft[idx]
			local kept = {}
			for _, id in ipairs(g.ids) do
				if oldBoardSet[id] or handSet[id] then
					table.insert(kept, id)
				end
			end
			if #kept == 0 then
				table.remove(draft, idx)
			elseif #kept ~= #g.ids then
				local res = Rules.inferBinding(kept, tiles, owned, activeCombos, g.ruleId, g.jokers)
				if res then
					draft[idx] = { ids = res.orderedIds, jokers = res.jokers, ruleId = res.ruleId, owner = if res.ruleId then s.seat else nil }
				else
					draft[idx] = { ids = kept, jokers = g.jokers, ruleId = nil, owner = nil }
				end
			end
		end
		for id in pairs(selected) do
			if not oldBoardSet[id] and not handSet[id] then
				selected[id] = nil
			end
		end
		rebindDraft(handSet)
		return
	end
	-- Server board changed (opponent committed melds): adopt new server board and keep any pure-hand planned groups!
	local preserved = {}
	for _, g in ipairs(draft) do
		local allInHand = #g.ids > 0
		for _, id in ipairs(g.ids) do
			if not handSet[id] then
				allInHand = false
				break
			end
		end
		if allInHand then
			table.insert(preserved, Rules.copyGroup(g))
		end
	end
	draft = Rules.copyBoard(newBoard or {})
	for _, pg in ipairs(preserved) do
		table.insert(draft, pg)
	end
	rebindDraft(handSet)
	saved = {}
	selected = {}
	hasLocalDraft = #preserved > 0
	if #preserved > 0 then
		note = "상대가 테이블을 변경해 갱신했어요 (내 손패 구상 유지)"
	else
		note = "상대가 테이블을 변경해 보드를 갱신했어요"
	end
end

local function remember()
	table.insert(saved, {board=Rules.copyBoard(draft), edited=hasLocalDraft, spots=table.clone(surface.spots)})
	if #saved > 32 then
		table.remove(saved, 1)
	end
end

local function refresh(message)
	placement = nil
	note = message or ""
	redrawBoard()
end

local function undo()
	if not canPlan() then return end
	if #saved > 0 then
		local entry = table.remove(saved)
		draft, hasLocalDraft = entry.board, entry.edited
		surface.spots=entry.spots
	end
	selected = {}
	Audio.play("click")
	refresh()
end

local selectionSeq = 0
local function mark(id)
	selectionSeq += 1
	selected[id] = selectionSeq
end

local function selectionList()
	local ids = {}
	for id in pairs(selected) do table.insert(ids,id) end
	table.sort(ids,function(a,b) return selected[a] < selected[b] end)
	return ids
end

local function toggle(id)
	if not canPlan() then
		return
	end
	if selected[id] then
		selected[id] = nil
	else
		mark(id)
	end
	Audio.play("tileSelect")
	refresh()
end

local function clearDragVisuals(ps)
	if ps and ps.insertLine then ps.insertLine:Destroy() end
	local targetPs = ps
	if targetPs then
		if targetPs.ghost and targetPs.ghost.Parent then targetPs.ghost:Destroy() end
		if targetPs.dropHighlight and targetPs.dropHighlight.Parent then targetPs.dropHighlight:Destroy() end
		if targetPs.dropPill and targetPs.dropPill.Parent then targetPs.dropPill:Destroy() end
	end
end

local function cancelDrag()
	if gestures then gestures.cancel() end
end

local function moveIds(idsToMove, dest, insertIdx, successMsg, point)
	if not canPlan() then return false end
	if not idsToMove or #idsToMove == 0 then
		Audio.play("error")
		refresh("먼저 옮길 타일을 선택하세요.")
		return false
	end
	local handSet = {}
	for _, hid in ipairs(s.hand or {}) do
		handSet[hid] = true
	end
	local moveSet, moved = {}, {}
	for _, id in ipairs(idsToMove) do
		if not moveSet[id] then
			if dest == -1 and not handSet[id] then
				Audio.play("error")
				refresh("내 손패 타일만 돌릴 수 있어요. (조커는 손패로 회수 불가)")
				return false
			end
			moveSet[id] = true
			table.insert(moved, id)
		end
	end
	local destGroup = if dest > 0 then draft[dest] else nil
	local destination = destGroup and surface.spots[destGroup.ids[1]]
	if destGroup and not destination and groupRects[dest] and surface.area then
		local rect=groupRects[dest].frame
		local offset=rect.AbsolutePosition-surface.area.AbsolutePosition
		destination={x=(offset.X+rect.AbsoluteSize.X/2)/math.max(1,surface.area.AbsoluteSize.X),
			y=(offset.Y+rect.AbsoluteSize.Y/2)/math.max(1,surface.area.AbsoluteSize.Y)}
	end
	if dest > 0 and not destGroup then return false end
	local size = #moved
	if destGroup then
		for _, id in ipairs(destGroup.ids) do
			if not moveSet[id] then
				size += 1
			end
		end
	end
	if dest >= 0 and size > 13 then
		Audio.play("error")
		refresh("한 조합은 최대 13개예요.")
		return false
	end
	remember()
	hasLocalDraft = true
	for _,id in ipairs(moved) do surface.spots[id]=nil end
	local adjustedInsert = insertIdx
	for idx = #draft, 1, -1 do
		local g = draft[idx]
		local kept = {}
		local changed = false
		local removedBefore = 0
		for pos, id in ipairs(g.ids) do
			if moveSet[id] then
				changed = true
				if idx == dest and adjustedInsert and pos < adjustedInsert then
					removedBefore += 1
				end
			else
				table.insert(kept, id)
			end
		end
		if idx == dest and adjustedInsert then
			adjustedInsert -= removedBefore
		end
		if #kept == 0 and idx == dest then
			-- Keep the destination slot alive when the full group was selected.
			draft[idx] = {ids={},ruleId=g.ruleId,owner=g.owner}
		elseif #kept == 0 then
			table.remove(draft, idx)
			if dest > idx then dest -= 1 end
		elseif changed then
			draft[idx] = normalizeGroup(kept, g.ruleId, g.jokers, g.owner)
		end
	end
	if dest == 0 then
		pin(moved,point)
		table.insert(draft, normalizeGroup(moved, nil, nil, s.seat))
	elseif dest > 0 and draft[dest] then
		local g = draft[dest]
		local merged = table.clone(g.ids)
		local at = if adjustedInsert then math.clamp(adjustedInsert, 1, #merged + 1) else (#merged + 1)
		for i, id in ipairs(moved) do
			table.insert(merged, at + i - 1, id)
		end
		draft[dest] = normalizeGroup(merged, g.ruleId, g.jokers, g.owner)
		pin(merged,destination)
	end
	selected = {}
	Audio.play("tilePlace")
	refresh(successMsg or "")
	return true
end

local function move(dest)
	return moveIds(selectionList(), dest)
end

local function splitOrPeel()
	if not canPlan() then return end
	local selList = selectionList()
	if #selList == 0 then
		Audio.play("error")
		refresh("떼어내거나 쪼갤 타일을 먼저 선택하세요.")
		return
	end
	if #selList == 1 then
		local tid = selList[1]
		for idx, g in ipairs(draft) do
			local posIdx = table.find(g.ids, tid)
			if posIdx then
				if posIdx >= 2 then
					local leftIds, rightIds = {}, {}
					for j = 1, posIdx - 1 do table.insert(leftIds, g.ids[j]) end
					for j = posIdx, #g.ids do table.insert(rightIds, g.ids[j]) end
					remember()
					hasLocalDraft = true
					draft[idx] = normalizeGroup(leftIds, g.ruleId, g.jokers, g.owner)
					table.insert(draft, idx + 1, normalizeGroup(rightIds, g.ruleId, g.jokers, g.owner))
					selected = {}
					Audio.play("tilePlace")
					refresh("조합을 두 묶음으로 쪼갰어요!")
					return
				elseif #g.ids == 1 then
					refresh("이미 1장짜리 묶음이에요. 다른 조합으로 드래그하세요.")
					return
				end
				break
			end
		end
	end
	-- Check if selection is already an exact single existing group
	for _, g in ipairs(draft) do
		if #g.ids == #selList then
			local allSame = true
			for _, id in ipairs(g.ids) do
				if not selected[id] then allSame = false; break end
			end
			if allSame then
				refresh("이미 따로 떼어져 있어요. 다른 조합으로 드래그하세요.")
				return
			end
		end
	end
	moveIds(selList, 0, nil, "타일을 따로 떼어놓았어요! (드래그해서 붙이기)")
end

local function quickActionRightClick(id, groupIdx)
	if not canPlan() then return end
	if groupIdx == 0 then
		moveIds({ id }, 0, nil, "테이블에 내려놓았어요 (드래그해 붙이기)")
	else
		local handSet = {}
		for _, hid in ipairs(s.hand or {}) do handSet[hid] = true end
		if handSet[id] then
			moveIds({ id }, -1, nil, "손패로 되돌렸어요")
		elseif draft[groupIdx] and #draft[groupIdx].ids >= 2 then
			moveIds({ id }, 0, nil, "타일을 떼어놓았어요")
		else
			Audio.play("error")
			refresh("이미 1장짜리 묶음이에요.")
		end
	end
end

local function insideGui(guiObj, screenPos, pad)
	if not guiObj or not guiObj.Parent then return false end
	local p = pad or 0
	local ap, as = guiObj.AbsolutePosition, guiObj.AbsoluteSize
	return screenPos.X >= ap.X - p and screenPos.X <= ap.X + as.X + p
		and screenPos.Y >= ap.Y - p and screenPos.Y <= ap.Y + as.Y + p
end

local function allInHand(ids)
	local handSet = {}
	for _, hid in ipairs(s.hand or {}) do handSet[hid] = true end
	for _, id in ipairs(ids) do
		if not handSet[id] then return false end
	end
	return true
end

local function hitTestDrop(screenPos, ps)
	if insideGui(rackBox, screenPos, 6) then
		return { kind = "rack", allowed = allInHand(ps.ids) }
	end
	if not insideGui(feltBox, screenPos, 4) then return nil end
	for _, gr in ipairs(groupRects) do
		if insideGui(gr.frame.Parent,screenPos,0) and not (ps.isGroup and gr.idx == ps.sourceGroupIdx) and insideGui(gr.frame, screenPos, 8) then
			local insertIdx = #gr.tileFrames + 1
			for j, tf in ipairs(gr.tileFrames) do
				if tf.frame and tf.frame.Parent then
					local midX = tf.frame.AbsolutePosition.X + tf.frame.AbsoluteSize.X * 0.5
					if screenPos.X < midX then
						insertIdx = j
						break
					end
				end
			end
			return { kind = "group", idx = gr.idx, insertIdx = insertIdx, frame = gr.frame, allowed = true }
		end
	end
	if insideGui(feltBox, screenPos, 4) then
		local origin,size=surface.area.AbsolutePosition,surface.area.AbsoluteSize
		return {kind="felt",frame=feltBox,allowed=true,point={
			x=math.clamp((screenPos.X-origin.X)/math.max(1,size.X),0,1),
			y=math.clamp((screenPos.Y-origin.Y)/math.max(1,size.Y),0,1)
		}}
	end
	return nil
end

local function buildDragGhost(ps)
	local origin = dragLayer.AbsolutePosition
	local ghost = box(dragLayer, 0, 0, 120, 64, nil)
	ghost.Active = false
	ghost.ZIndex = 46
	local showMax = math.min(3, #ps.ids)
	for i = showMax, 1, -1 do
		local t = tiles[ps.ids[i]]
		if t then
			local mini = K.tile(ghost, (i - 1) * 14, (showMax - i) * 3, 44, 56, t, nil, true, false, false)
			mini.Active = false
			mini.ZIndex = 46 + i
			for _, d in ipairs(mini:GetDescendants()) do
				if d:IsA("GuiObject") then d.Active = false end
			end
		end
	end
	if #ps.ids > 1 then
		local badge = box(ghost, showMax * 14 + 26, -6, 40, 22, c.accent, 11)
		badge.Active = false
		badge.ZIndex = 52
		K.stroke(badge, c.deep, 1.5)
		local lbl = text(badge, 0, 0, 40, 22, #ps.ids .. "장", 12, c.deep, "center", "display")
		lbl.Active = false
		lbl.ZIndex = 53
	end
	local hl = box(dragLayer, 0, 0, 10, 10, nil, 12)
	hl.Visible = false
	hl.Active = false
	hl.ZIndex = 44
	K.stroke(hl, c.accent, 3, 0.05)

	local pill = box(dragLayer, 0, 0, 126, 26, c.deep, 13)
	pill.Visible = false
	pill.Active = false
	pill.ZIndex = 54
	K.stroke(pill, c.accent, 1.5, 0.1)
	local plbl = text(pill, 4, 0, 118, 26, "", 12, c.accent, "center", "display")
	plbl.Active = false
	plbl.ZIndex = 55

	ps.insertLine = box(dragLayer,0,0,4,32,c.accent,2)
	ps.insertLine.Visible = false
	ps.insertLine.ZIndex = 45
	ps.ghost = ghost
	ps.dropHighlight = hl
	ps.dropPill = pill
	ps.dropPillText = plbl
	ps.ghost.Position = UDim2.fromOffset(ps.lastPos.X - origin.X - 22, ps.lastPos.Y - origin.Y - 28)
end

local function updateDragVisuals(ps, screenPos)
	local origin = dragLayer.AbsolutePosition
	ps.lastPos = screenPos
	if not ps.ghost then
		buildDragGhost(ps)
	end
	local px,py=screenPos.X-origin.X,screenPos.Y-origin.Y
	local shift=if ps.touch then 82 else 28
	ps.ghost.Position = UDim2.fromOffset(math.clamp(px-22,0,math.max(0,dragLayer.AbsoluteSize.X-70)),math.max(0,py-shift))
	local hit = hitTestDrop(screenPos, ps)
	ps.target = hit
	ps.insertLine.Visible = false
	if hit and hit.kind=="group" then
		local frames = groupRects[hit.idx].tileFrames
		local before = frames[hit.insertIdx]
		local edge = (before or frames[#frames]).frame
		local offset = if before then -3 else edge.AbsoluteSize.X
		ps.insertLine.Position = UDim2.fromOffset(edge.AbsolutePosition.X-origin.X+offset,edge.AbsolutePosition.Y-origin.Y)
		ps.insertLine.Size = UDim2.fromOffset(4,edge.AbsoluteSize.Y)
		ps.insertLine.Visible = true
	end
	local hl, pill, plbl = ps.dropHighlight, ps.dropPill, ps.dropPillText
	if not hit then
		hl.Visible = false
		pill.Visible = false
		return
	end
	local tint = if not hit.allowed then c.danger elseif hit.kind == "group" then c.accent elseif hit.kind == "rack" then c.emerald else hex("FFB95A")
	local msg = if hit.kind == "rack"
		then (if hit.allowed then "손패로 복귀" else "손패 복귀 불가")
		elseif hit.kind == "group" then "여기에 붙이기"
		else "여기에 떼어놓기"
	local refFrame = if hit.kind == "rack" then rackBox elseif hit.kind == "group" then hit.frame else feltBox
	if refFrame and refFrame.Parent then
		hl.Visible = true
		hl.Position = UDim2.fromOffset(refFrame.AbsolutePosition.X - origin.X - 2, refFrame.AbsolutePosition.Y - origin.Y - 2)
		hl.Size = UDim2.fromOffset(refFrame.AbsoluteSize.X + 4, refFrame.AbsoluteSize.Y + 4)
		local st = hl:FindFirstChildOfClass("UIStroke")
		if st then st.Color = tint end
	end
	pill.Visible = true
	pill.Position = UDim2.fromOffset(math.clamp(px-63,0,math.max(0,dragLayer.AbsoluteSize.X-126)),math.max(0,py-shift-28))
	local pst = pill:FindFirstChildOfClass("UIStroke")
	if pst then pst.Color = tint end
	plbl.Text = msg
	plbl.TextColor3 = tint
end

local function finishDrag(ps)
	clearDragVisuals(ps)
	if not ps.dragging then
		if ps.isGroup then
			local full=true
			for _,id in ipairs(ps.ids) do if not selected[id] then full=false;break end end
			for _,id in ipairs(ps.ids) do if full then selected[id]=nil else mark(id) end end
			Audio.play("tileSelect")
			refresh()
		elseif ps.primaryId and placement and ps.sourceGroupIdx > 0 then
			local i = ps.sourceGroupIdx
			local at = table.find(draft[i].ids, ps.primaryId)
			if placement == "cut" then
				if at == 1 then refresh("두 번째 타일부터 자를 수 있어요") return end
				mark(ps.primaryId)
				splitOrPeel()
			else
				moveIds(selectionList(),i,at,"선택한 위치에 넣었어요")
			end
		elseif ps.primaryId then
			toggle(ps.primaryId)
		end
		return
	end
	local hit = ps.target
	if not hit then
		return
	end
	if hit.kind == "rack" then
		moveIds(ps.ids, -1, nil, "손패로 복귀했어요")
	elseif hit.kind == "group" then
		moveIds(ps.ids, hit.idx, hit.insertIdx, "조합에 붙였어요!")
	elseif hit.kind == "felt" then
		local source=draft[ps.sourceGroupIdx]
		if source and #source.ids==#ps.ids and (ps.isGroup or #ps.ids==1) then
			remember()
			hasLocalDraft=true
			pin(source.ids,hit.point)
			selected={}
			refresh()
			return
		end
		moveIds(ps.ids,0,nil,"",hit.point)
	end
end

gestures = Mobile.bind(Input,function()
	return canPlan() and not modal
end,updateDragVisuals,finishDrag,clearDragVisuals)

local function attachTileGestures(btnObj, id, groupIdx)
	if not canPlan() then
		return
	end
	btnObj.InputBegan:Connect(function(inp)
		local dragList = {}
		if selected[id] then
			dragList = selectionList()
		else
			dragList = { id }
		end
		gestures.begin(inp, dragList, id, groupIdx)
	end)
	btnObj.MouseButton2Click:Connect(function()
		if not modal then
			quickActionRightClick(id, groupIdx)
		end
	end)
end

local function attachGroupDrag(gripObj, groupIdx, ids)
	if not canPlan() then
		return
	end
	gripObj.InputBegan:Connect(function(inp)
		gestures.begin(inp, table.clone(ids), nil, groupIdx)
	end)
end

local function cycleJokerBinding()
	if not canPlan() then return end
	local selList = {}
	for id in pairs(selected) do table.insert(selList, id) end
	if #selList == 0 then
		Audio.play("error")
		refresh("조커가 있는 조합의 타일을 선택하세요.")
		return
	end
	for idx, g in ipairs(draft) do
		local match = false
		local hasJoker = false
		for _, id in ipairs(g.ids) do
			if selected[id] then match = true end
			if tiles[id] and Rules.isJokerTile(tiles[id]) then hasJoker = true end
		end
		if match and hasJoker then
			local list = Rules.listBindings(g.ids, tiles, owned, activeCombos, nil, 12)
			if #list <= 1 then
				refresh("변경할 다른 조커 지정이 없어요.")
				return
			end
			local curIdx = 1
			for i, b in ipairs(list) do
				local same = b.ruleId == g.ruleId
				if same and g.jokers and b.jokers then
					for jid, val in pairs(b.jokers) do
						local cur = g.jokers[jid]
						if not cur or cur.n ~= val.n or cur.c ~= val.c then
							same = false
							break
						end
					end
				end
				if same then curIdx = i; break end
			end
			local nxt = list[(curIdx % #list) + 1]
			remember()
			hasLocalDraft = true
			draft[idx] = {
				ids = nxt.orderedIds,
				jokers = nxt.jokers,
				ruleId = nxt.ruleId,
				owner = if nxt.ruleId then s.seat else nil,
			}
			Audio.play("click")
			refresh("조커 지정 변경됨")
			return
		end
	end
	refresh("선택한 타일이 조커 조합에 없어요.")
end

local function submit()
	if not myTurn() then return end
	local handSet = {}
	for _, id in ipairs(s.hand or {}) do handSet[id] = true end
	local res, err = Rules.validate(s.board, handSet, handSet, tiles, draft, owned, activeCombos, s.specialRem or {}, s.seat)
	if not res then
		Audio.play("error")
		refresh(err)
		return
	end
	Audio.play("submit")
	send("play", { board = draft })
end

local function openBuild(i)
	Audio.play("click")
	inspect = i
	show("build")
end

local function openRecipes(focus)
	Audio.play("click")
	focusRecipe, filter = focus, 0
	positions.combos = 0
	show("combos")
end

local function glide(v, i)
	if animate and not reduceMotion then
		K.arrive(v, 14, (i or 0) * 0.035)
	end
end

local function screenFlash(tint, punch)
	if reduceMotion then
		return
	end
	flashOverlay.BackgroundColor3 = tint
	flashOverlay.BackgroundTransparency = if punch then 0.80 else 0.88
	K.tween(flashOverlay, { BackgroundTransparency = 1 }, if punch then 0.34 else 0.24)
	local mag = if punch then 7 else 4
	local orig = UDim2.fromScale(0.5, 0.5)
	root.Position = UDim2.new(0.5, mag, 0.5, math.floor(mag * 0.6))
	K.tween(root, { Position = orig }, if punch then 0.22 else 0.16)
end

local function eventBurstLabel(ev)
	if ev.jackpot then return "777!" end
	if ev.kind == "attack" then
		return (if ev.duplicate then "중복패 +" else "+") .. tostring(ev.amount or 0) .. "장!"
	elseif ev.kind == "block" then
		return if ev.name then ev.name else "방어!"
	elseif ev.kind == "reflect" then
		return "반사 +" .. tostring(ev.amount or 0)
	elseif ev.kind == "gold" then
		return "+" .. tostring(ev.amount or 0) .. "G"
	elseif ev.kind == "joker" then
		return "조커 +" .. tostring(ev.count or 1)
	elseif ev.kind == "extra" then
		return "추가 턴!"
	elseif ev.kind == "convert" then
		return "변환!"
	elseif ev.kind == "rulebreak" then
		return "특수 규칙!"
	elseif ev.kind == "collab_unlock" then
		return "콜라보!"
	end
	return nil
end

local function eventTint(ev)
	if ev.isCollab or ev.kind == "collab_unlock" then
		return if (ev.tier or 0) >= 4 then K.grades[4] else c.purple
	elseif ev.kind == "attack" then
		return c.danger
	elseif ev.kind == "gold" then
		return c.gold
	elseif ev.kind == "block" or ev.kind == "reflect" then
		return c.blue
	elseif ev.kind == "convert" then
		return c.emerald
	elseif ev.kind == "rulebreak" then
		return hex("DF80FF")
	elseif ev.kind == "extra" or ev.kind == "round_win" or ev.kind == "match_win" or ev.kind == "luck" then
		return c.accent
	end
	return c.purple
end

local function dispatchEvent(ev, headline)
	local cardDef = if ev.source then (C.byId[ev.source] or C.comboById[ev.source]) else nil
	local actor = if ev.kind == "attack" then ev.from or ev.seat else ev.seat
	local p = if actor then s.players[actor] else nil
	local who = if p then p.name else ""
	local tint = eventTint(ev)
	local isAugment = ev.source and (string.sub(ev.source, 1, 1) == "A" or string.sub(ev.source, 1, 1) == "C")
	local isBig = ev.jackpot or ev.kind == "round_win" or ev.kind == "match_win" or (ev.tier or 0) >= 4

	if ev.source and (ev.seat == s.seat or ev.from == s.seat) then
		recentTriggered[ev.source] = os.clock() + 2.2
	end

	if ev.kind == "match_win" or ev.kind == "round_win" then
		Audio.play("victory")
	elseif headline or ev.jackpot then
		Audio.play("combo")
	elseif (ev.tier or 0) >= 4 and isAugment and not ev.isCollab then
		Audio.play("transcendent")
	elseif ev.kind == "attack" then
		Audio.play("attack")
	elseif ev.kind == "block" then
		Audio.play("block")
	elseif ev.kind == "reflect" then
		Audio.play("reflect")
	elseif ev.kind == "gold" then
		Audio.play("gold")
	elseif ev.kind == "joker" then
		Audio.play("joker")
	elseif ev.kind == "convert" then
		Audio.play("convert")
	elseif ev.kind == "extra" or ev.kind == "rulebreak" then
		Audio.play("extra")
	elseif ev.kind == "luck" or ev.kind == "free" then
		Audio.play("draftPick", ev.tier or 2)
	end

	if headline then
		Vfx.finale(vfxLayer, W, H, ev, cardDef, who, reduceMotion, C)
	elseif ev.isCollab or ev.kind == "trigger" then
		-- Consequent damage, sparks and beams belong to the same headline.
	elseif isBig then
		Vfx.showCutIn(vfxLayer, W, H, ev, cardDef, who, reduceMotion)
		screenFlash(tint, true)
	elseif isAugment then
		Vfx.showActivation(vfxLayer, W, H, ev, cardDef, who, reduceMotion)
		if ev.kind == "attack" then
			screenFlash(c.danger, false)
		elseif ev.kind == "reflect" then
			screenFlash(c.blue, false)
		end
	end

	if ev.kind == "theft" and ev.to and scoreRects[ev.to] and scoreRects[ev.seat] then
		Vfx.attackBeam(vfxLayer, scoreRects[ev.to], scoreRects[ev.seat], c.emerald, reduceMotion)
		Vfx.playerBurst(vfxLayer, scoreRects[ev.to], "손기술!", c.accent, reduceMotion)
	elseif ev.kind == "attack" and ev.from and ev.seat and scoreRects[ev.from] and scoreRects[ev.seat] then
		Vfx.attackBeam(vfxLayer, scoreRects[ev.from], scoreRects[ev.seat], c.danger, reduceMotion)
	elseif ev.kind == "reflect" and ev.seat and ev.to and scoreRects[ev.seat] and scoreRects[ev.to] then
		Vfx.attackBeam(vfxLayer, scoreRects[ev.seat], scoreRects[ev.to], c.blue, reduceMotion)
	end

	Vfx.playCategoryFx(vfxLayer, W, H, ev, scoreRects, tableRect, reduceMotion)

	local label = eventBurstLabel(ev)
	if label and ev.seat and scoreRects[ev.seat] then
		Vfx.playerBurst(vfxLayer, scoreRects[ev.seat], label, tint, reduceMotion)
	end

	if ev.source and chipRefs[ev.source] and (ev.seat == s.seat or ev.from == s.seat) then
		Vfx.pulseChip(chipRefs[ev.source], tint, reduceMotion)
	end
end

-- A multi-target attack can emit several events in one snapshot. Reserve a single
-- headline for the strongest recipe, then play damage and defense per seat.
local shownRecipes = {}
local function processEvents(newEvents)
	if not newEvents then
		return
	end
	local batch = {}
	for _, ev in ipairs(newEvents) do
		if ev.seq and ev.seq > lastEventSeq then
			lastEventSeq = ev.seq
			table.insert(batch, ev)
		end
	end
	local session = s.session
	local best, bestKey, weight, stack = nil, nil, -1, 0
	for _, ev in ipairs(batch) do
		if not ev.isCollab or ev.kind == "trigger" then
			continue
		end
		local actor = if ev.kind == "attack" then ev.from or ev.seat else ev.seat
		local key = ev.source .. "_" .. tostring(actor)
		local unlock = ev.kind == "collab_unlock"
		local burst = ev.kind == "combo"
		if not unlock and not burst and shownRecipes[key] == s.round then
			continue
		end
		local value = (ev.tier or 1) * 10 + (if unlock then 9 elseif burst then 7 else 1)
		if value > weight then
			best, bestKey, weight = ev, key, value
		end
	end
	if best then
		if best.kind ~= "collab_unlock" then
			shownRecipes[bestKey] = s.round
		end
		dispatchEvent(best, true)
	end
	for _, ev in ipairs(batch) do
		if ev.kind == "trigger" or ev == best then
			continue
		end
		if
			best
			and ev.kind ~= "attack"
			and ev.kind ~= "reflect"
			and ev.kind ~= "block"
			and ev.kind ~= "match_win"
			and ev.kind ~= "round_win"
		then
			continue
		end
		local delay = if best
			then (if ev.kind == "round_win" or ev.kind == "match_win" then 2.15 else 0.47)
			else math.min(1.4, stack * 0.16)
		if stack < 6 or ev.kind == "round_win" or ev.kind == "match_win" then
			task.delay(delay, function()
				if s and s.session == session then
					dispatchEvent(ev)
				end
			end)
			stack += 1
		end
	end
end

local function formatMMSS(sec)
	sec = math.max(0, math.ceil(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function drawHeader(page,W,P,port)
	local inner = W - P * 2
	if s.phase == "lobby" then
		K.logo(page, P, 9)
		local tw = if port then 64 else 82
		btn(page, W - P - tw * 4 - 24, 12, tw, 43, if Audio.isBgmEnabled() then "♪ 켬" else "♪ 끔", "quiet", function()
			Audio.setBgmEnabled(not Audio.isBgmEnabled())
			render()
		end, 13)
		btn(page, W - P - tw * 3 - 16, 12, tw, 43, if Audio.isSfxEnabled() then "음 켬" else "음 끔", "quiet", function()
			Audio.setSfxEnabled(not Audio.isSfxEnabled())
			render()
		end, 13)
		btn(page, W - P - tw * 2 - 8, 12, tw, 43, if port then "도감" else "콜라보", "quiet", function()
			openRecipes()
		end, 14)
		btn(page, W - P - tw, 12, tw, 43, if port then "규칙" else "도움말", "quiet", function()
			show("help")
		end, 14)
		return
	end
	if not port then
		K.logo(page, P, 8)
	end
	local x = if port then P else 280
	local title = if s.phase == "draft1"
		then "초반 선택 1/2"
		elseif s.phase == "draft2" then "초반 선택 2/2"
		elseif s.phase == "round_draft" then "판 종료 선택"
		elseif s.phase == "shop" then "상점 (" .. C.shopSeconds .. "초)"
		elseif s.phase == "over" then "경기 종료"
		else "판 " .. s.round .. (if s.isExtraTurn then " · 추가턴" else "")
	text(page, x, 10, if port then 142 else 172, 42, title, if port then 17 else 20, if s.isExtraTurn then c.gold else c.white)
	if s.phase == "turn" then
		roundTimer = text(page, x + (if port then 118 else 148), 11, 74, 40, "8:00", 16, c.sub, "left", "display")
	else
		roundTimer = nil
	end
	local ax = if port then 196 else 506
	local tw = if port then 72 else 112
	local active = s.players[s.active]
	local name = if myTurn()
		then "내 차례"
		elseif s.phase == "turn" and active then active.name
		elseif s.phase == "over" then "다음 경기"
		else "남은 시간"
	text(page, ax, 11, tw, 42, name, if port then 14 else 17, if myTurn() then c.accent else c.sub, "right")
	timer = text(page, ax + tw + 4, 7, 64, 49, "", 25, c.accent, "center", "display")

	if touch then
		local bw=if port then 98 else 126
		local bx=W-P-bw*3-16
		btn(page,bx,5,bw,52,if s.seat==0 then "나가기" else "표현","rune",function() if s.seat==0 then send("roomLeave") else show("emotes") end end,17)
		btn(page,bx+bw+8,5,bw,52,if s.lab then "관리자" else "도감","quiet",function()
			if s.lab then show("lab") else openRecipes() end
		end,17)
		btn(page,bx+(bw+8)*2,5,bw,52,"메뉴","secondary",function() show("mobileMenu") end,17)
	else
		local bw = if port then 55 else 84
		local bx = W - P - bw * 5 - 24
		btn(page,bx,11,bw,42,if s.seat==0 then "나가기" else "표현","rune",function() if s.seat==0 then send("roomLeave") else show("emotes") end end,14)
		btn(page,bx+bw+6,11,bw,42,"꾸미기","quiet",function() lounge.open(s) end,13)
		btn(page,bx+(bw+6)*2,11,bw,42,"설정","quiet",function() show("settings") end,13)
		btn(page,bx+(bw+6)*3,11,bw,42,"도감","quiet",function() openRecipes() end,13)
		btn(page,bx+(bw+6)*4,11,bw,42,if s.lab then "관리자" else "규칙",if s.lab then "primary" else "quiet",function()
			show(if s.lab then "lab" else "help")
		end,13)
	end
	barWidth = inner
	box(page, P, 62, inner, 5, c.tile, 3)
	bar = box(page, P, 62, inner, 5, c.accent, 3)
end

-- Reuse the original header artwork. Only its available rectangle changes.
local function phoneControls()
	if not hud or not s then return end
	hud:ClearAllChildren()
	timer,roundTimer,bar=nil,nil,nil
	local size=hud.AbsoluteSize
	local w,h=math.max(1,size.X),math.max(1,size.Y)
	local stacked = w/h < 7 or port
	local logical = if stacked then 336 else math.max(1100, math.min(W,w*68/h))
	local height = if stacked then 122 else 68
	local factor = math.min(w/logical,h/height)
	local host = box(hud,(w-logical*factor)/2,(h-height*factor)/2,logical,height,c.bg)
	host.BackgroundTransparency=if s.phase=="lobby" then 0.55 else 0.15
	local fit=Instance.new("UIScale")
	fit.Scale=factor
	fit.Parent=host
	if stacked then
		-- Wrap the original left and right halves instead of dropping controls.
		local row=box(host,0,0,680,68,nil)
		drawHeader(row,680,16,true)
		for _,child in ipairs(row:GetChildren()) do
			if child:IsA("GuiObject") then
				local at=child.Position
				if child.Size.X.Offset>600 then
					barWidth=316
					child.Position=UDim2.fromOffset(10,116)
					child.Size=UDim2.fromOffset(barWidth,5)
				elseif at.X.Offset>=340 then
					child.Position=UDim2.fromOffset(at.X.Offset-342,at.Y.Offset+51)
				end
			end
		end
	else
		drawHeader(host,logical,12,false)
	end
	if s.phase=="lobby" then box(host,0,height-1,logical,1,c.accent).BackgroundTransparency=0.52 end
	clock()
end

local function header()
	if hud then phoneControls() else drawHeader(page,W,P,port) end
end

local function scores()
	scoreRects = {}
	if touch then
		if boardFocus then return 6 end
		return Mobile.scores(page,s,W,P,targetVP(),scoreRects,function(i) send("target",{target=i}) end,openBuild)
	end
	local columns = if port then 2 else #s.players
	local sw = (W - 2 * P - (columns - 1) * 12) / columns
	local h = if compact then 76 else 88
	local tgt = targetVP()
	for i, p in ipairs(s.players) do
		local x = P + ((i - 1) % columns) * (sw + 12)
		local y = 74 + math.floor((i - 1) / columns) * (h + 8)
		scoreRects[i] = { x = x, y = y, w = sw, h = h }
		local active = s.active == i
		local isTarget = i ~= s.seat and s.selectedTarget == i
		local v = K.hit(page, x, y, sw, h, function()
			Audio.play("click")
			if i ~= s.seat and s.seat > 0 then
				send("target", { target = i })
			else
				openBuild(i)
			end
		end)
		local face = box(v, 0, 0, sw, h, if active then c.active else c.base, 14)
		local strokeColor = if isTarget then c.danger elseif active then c.accent else c.edge
		K.stroke(face, strokeColor, if isTarget or active then 2.2 else 1, if isTarget or active then 0.02 else 0.55)
		local sz = if compact then 34 else 40
		K.badge(face,10,8,sz,Wardrobe.style(p.wear and p.wear.aura))
		local tx = sz + 18
		local tag = if i == s.seat then " · 나" elseif isTarget then " · 표적" elseif p.disconnected then " · 이탈" else ""
		text(face, tx, 4, sw - tx - 66, 22, p.name .. tag, 15, if isTarget then c.danger else c.white)
		text(face, sw - 64, 4, 54, 22, p.vp .. "/" .. tgt, 16, if p.vp >= tgt - 1 then c.gold else c.sub, "right", "display")
		local stats = p.count .. "장 " .. p.gold .. "G 증강" .. #p.build
			.. (if p.vault and p.vault > 0 then " 금고" .. p.vault else "")
			.. (if p.guarding then " 경비" elseif p.shield > 0 then " 방" .. p.shield else "")
			.. (if p.returnStamp then " 반송" elseif p.reflect > 0 then " 반" .. p.reflect else "")
		text(face, tx, 26, sw - tx - 8, 20, stats, 12, if active then c.accent else c.sub)
		btn(face, sw - 62, h - 38, 52, 22, "빌드", "quiet", function()
			openBuild(i)
		end, 11)
		local unit = (sw - 78 - (tgt - 1) * 4) / tgt
		for j = 1, tgt do
			box(face, 12 + (j - 1) * (unit + 4), h - 15, unit, 6, if j <= p.vp then K.seats[i] else c.edge, 3)
		end
	end
	return 74 + math.ceil(#s.players / columns) * (h + 8) + 2
end

local function augmentStrip(topY)
	chipRefs = {}
	if not me or (touch and (boardFocus or H<760)) then return topY end
	local ids = table.clone(me.build or {})
	if me.tempAugment then table.insert(ids, me.tempAugment) end
	if me.stolen then table.insert(ids,1,me.stolen) end
	local comboIds = me.combos or {}
	if #ids == 0 and #comboIds == 0 then return topY end
	local h = if touch then 55 else 34
	local w = W - P * 2
	local strip = box(page, P, topY, w, h, c.deep, 10)
	strip.BackgroundTransparency = 0.25
	K.stroke(strip, c.edge, 1, 0.5)
	text(strip, 10, 0, 56, h, "내 증강", 12, c.dim, "left", "bold")
	local viewport = K.make("ScrollingFrame", strip, 68, 0, w - 76, h)
	viewport.ScrollBarThickness = 2
	viewport.ScrollBarImageColor3 = c.accent
	viewport.ScrollingDirection = Enum.ScrollingDirection.X
	local x = 3
	local nowT = os.clock()
	for _, cid in ipairs(comboIds) do
		local cdef = C.comboById[cid]
		if cdef then
			local hot = recentTriggered[cid] and recentTriggered[cid] > nowT
			local cw = math.min(188, math.max(86,(utf8.len(cdef.name) or 6)*(if touch then 16 else 12)+28))
			local chip = K.hit(viewport, x, 4, cw, h - 8, function()
				openRecipes()
			end, 7)
			chip.BackgroundColor3 = if hot then c.accent:Lerp(c.purple, 0.45) else c.purple:Lerp(c.deep, 0.55)
			chip.BackgroundTransparency = if hot then 0.0 else 0.1
			local tint = if hot then c.accent elseif cdef.tier >= 3 then K.grades[4] else c.purple
			K.stroke(chip, tint, if hot then 2.6 else 1.5, if hot then 0.0 else 0.1)
			text(chip, 4, 0, cw - 8, h - 8, "★ " .. cdef.name, if touch then 15 else 11, if hot then c.deep else c.white, "center", "bold")
			chipRefs[cid] = chip
			x += cw + 5
		end
	end
	for _, id in ipairs(ids) do
		local def = C.byId[id]
		if def then
			local isTemp = (id == me.tempAugment)
			local hot = recentTriggered[id] and recentTriggered[id] > nowT
			local isUsable = def.kind ~= "passive"
				and canUseManual()
				and ((s.manualRem and s.manualRem[id]) or 0) > 0
				and not (s.used and s.used[id])
			local label = (if isTemp then "임시 " elseif me.stolen==id then "탈취 " else "") .. def.name .. (if id=="A121" and me.luckyNumber then " "..me.luckyNumber elseif (id=="A056" and me.missStreak==1) or (id=="A139" and me.sevens==1) then " 1/2" else "")
			local cw = math.clamp((utf8.len(label) or 6)*(if touch then 15 else 11)+(if touch then 51 else 38),78,if touch then 230 else 166)
			local accent = K.grades[def.tier]
			local chip = K.hit(viewport, x, 4, cw, h - 8, function()
				if isUsable then
					Audio.play("click")
					skill = id
					castMode = nil
					chosenTiles, refTile = {}, nil
					color, number, delta = 1, 1, if id=="A124" then 2 else 1
					target = s.selectedTarget
					show("cast")
				else
					openBuild(s.seat)
				end
			end, 7)
			chip.BackgroundColor3 = if hot then c.accent:Lerp(c.bg, 0.35) elseif isUsable then accent:Lerp(c.bg, 0.55) else c.tile
			chip.BackgroundTransparency = if hot then 0.0 else 0.12
			K.stroke(chip, if hot then c.accent else accent, if hot then 2.6 elseif isUsable then 2 else 1.1, if hot or isUsable then 0.0 else 0.35)
			local side=if touch then 38 else 22
			K.emblem(chip,3,(h-8-side)/2,side,def,accent)
			text(chip, side+3, 0, cw - side - 6, h - 8, label, if touch then 15 else 11, if hot or isUsable then c.white else accent, "center", "bold")
			chipRefs[id] = chip
			x += cw + 5
		end
	end
	viewport.CanvasSize = UDim2.fromOffset(x, 0)
	viewport.CanvasPosition = Vector2.new(math.clamp(positions.chips or 0, 0, math.max(0, x-w+76)), 0)
	viewport:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		positions.chips = viewport.CanvasPosition.X
	end)
	return topY + h + 6
end

local panorama
local function scenery()
	local landscape = s.phase == "lobby"
	local h = if port and landscape then math.clamp(H - 620, W * 0.76, W * 1.15) else H
	local img
	if touch then
		local old = panorama
		if old then old:Destroy() end
		local canvas = box(wash,0,0,1,1,nil)
		panorama = canvas
		canvas.Name = "Panorama"
		canvas.Size = UDim2.fromScale(1,1)
		img = Art.rooftop(canvas,0,0,1,1)
		if img then
			img.Size = UDim2.fromScale(1, if port and landscape then 0.65 else 1)
			if port and landscape then
				local fade = Instance.new("UIGradient")
				fade.Rotation = 90
				fade.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(0.68,0),NumberSequenceKeypoint.new(1,1)})
				fade.Parent = img
			end
		end
	else
		img = Art.rooftop(page, 0, if port and landscape then 66 else 0, W, h)
	end
	if not img then
		K.glow(page, W * 0.68, H * 0.38, 540, c.gold)
		K.sigil(page, W * 0.68, H * 0.38, 400, c.gold, 0.48, true)
		K.emblem(page, W * 0.68 - 90, H * 0.38 - 90, 180, C.byId.A114, c.gold)
	elseif landscape then
		local shade = box(if touch then img.Parent else page, 0, 0, W, H, c.deep)
		if touch then shade.Size = UDim2.fromScale(1,1) end
		local g = Instance.new("UIGradient")
		g.Rotation = if port then 90 else 0
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if port then 0.1 else 0.06),
			NumberSequenceKeypoint.new(0.28, if port then 1 else 0.38),
			NumberSequenceKeypoint.new(0.56, if port then 0.2 else 1),
			NumberSequenceKeypoint.new(1, if port then 0 else 0.86),
		})
		g.Parent = shade
		if not touch then
			box(page, 0, 0, W, 66, c.bg).BackgroundTransparency = 0.13
			box(page, 0, 65, W, 1, c.accent).BackgroundTransparency = 0.52
		end
	else
		img.ImageTransparency = if s.phase == "turn" then 0.92 else 0.78
		if not touch then box(page, 0, 0, W, 68, c.bg).BackgroundTransparency = 0.15 end
	end
end

local createHints = false
local function lobby()
	local admin = s.profile and s.profile.admin
	local dockH = if port then 366 elseif touch then 174 else 192
	local dockY = H - dockH - P
	local heroTop = if touch then 4 else 72
	local heroH = dockY - heroTop
	local left = P + (if port then 18 else 38)
	local titleSize = if port then 64 else math.clamp(math.floor(heroH * 0.235), 67, 107)
	local titleY = if port then dockY - 220 else heroTop + math.max(18, math.floor((heroH - titleSize * 2 - 121) / 2))
	local heroW = if port then 400 else 550
	text(page, left + 3, titleY, heroW, 26, "M I D N I G H T    /    0 1", 15, c.accent, "left", "display")
	for i, word in ipairs({ "RUMMY", "CHAOS" }) do
		local y = titleY + 19 + (i - 1) * titleSize * 0.89
		local tint = if i == 1 then c.white else c.accent
		text(page, left, y + 5, heroW, titleSize + 20, word, titleSize, c.deep, "left", "display")
		local ink = text(page, left, y, heroW, titleSize + 20, word, titleSize, tint, "left", "display")
		if animate and not reduceMotion then
			K.arrive(ink, 12, 0.05 * i)
		end
	end
	local ty = titleY + titleSize * 1.85 + 37
	if port then
		text(
			page,
			left + 3,
			ty,
			heroW,
			31,
			"증강 " .. #C.items .. "종   ·   콜라보 " .. #C.combos .. "종",
			17,
			c.sub
		)
	else
		text(
			page,
			left + 3,
			ty,
			heroW,
			31,
			"달빛 옥상   /   증강 " .. #C.items .. "종   ·   콜라보 " .. #C.combos .. "종",
			17,
			c.sub
		)
	end
	local menuY = dockY - 60
	local menuX = if port then W - 174 else left
	local function menu(label, index, fn, style)
		local x = menuX + (if port then 0 else (index - 1) * 153)
		local y = menuY - (if port then ((if admin then 3 else 2) - index) * 54 else 0)
		btn(page, x, y, 142, 46, label, style, fn, 16)
	end
	menu("컬렉션", 1, function()
		lounge.open(s)
	end, "primary")
	menu("감정 표현", 2, function()
		show("emotes")
	end, "secondary")
	if admin then
		menu("관리자 연습실", 3, function()
			show("lab")
		end, "rune")
	end
	local w = W - P * 2
	local dock = box(page, P, dockY, w, dockH, c.deep, 20)
	K.grad(dock, hex("132F38"), hex("071720"), 85)
	K.stroke(dock, hex("A9B491"), 1.25, 0.39)
	local inner = w - 40
	if s.rooms then
		text(dock,20,10,inner-356,48,s.error or ("매칭 방   /   "..#s.rooms),22,c.white,"left","display")
		btn(dock,w-356,10,166,48,if createHints then "추천 조합  켬" else "추천 조합  끔",if createHints then "rune" else "secondary",function()
			createHints = not createHints
			render()
		end,16)
		btn(dock,w-180,10,160,48,"방 만들기","primary",function()
			send("roomCreate",{hints=createHints})
		end,18)
		local list = K.scroll(dock,20,68,inner,dockH-78,#s.rooms*72,positions,"rooms")
		if #s.rooms==0 then
			text(list,0,0,inner,dockH-84,"아직 열린 방이 없어요. 친구와 함께할 방을 만들어 보세요.",17,c.sub,"center")
		end
		for i,r in ipairs(s.rooms) do
			local row=box(list,0,(i-1)*72,inner-12,64,c.tile,12)
			local full = not r.playing and r.count>=C.seats
			text(row,16,0,inner-428,64,"#"..r.id.."   "..r.host,17,c.white)
			text(row,inner-408,0,260,64,r.count.." / 4    ·    "..(if r.testMode then "2점" else "3점").."    ·    추천 "..(if r.hints then "켬" else "끔"),16,if r.hints then c.accent else c.sub,"center")
			btn(row,inner-142,7,120,50,if full then "정원 마감" elseif r.playing then "관전" else "입장",if r.playing then "secondary" else "primary",if full then nil else function()
				send("roomJoin",{id=r.id,watch=r.playing})
			end,17)
		end
		return
	end
	text(dock,20,6,inner-316,40,"대기실  #"..(s.roomId or 1).."    "..s.count.." / 4",20,c.white,"left","display")
	btn(dock,w-324,5,174,42,if s.hints then "추천 조합  켬" else "추천 조합  끔",if s.hints then "rune" else "secondary",if s.seat==1 then function()
		send("setHints",{hints=not s.hints})
	end else nil,16)
	btn(dock,w-140,5,120,42,"방 나가기","quiet",function() send("roomLeave") end,16)
	local cols = if port then 2 else 4
	local step = (inner + 10) / cols
	local rh = if port then 78 else math.min(62,dockH-120)
	for i=1,C.seats do
		local p = s.players[i]
		local yes = i <= s.count
		local row = box(
			dock,
			20 + ((i - 1) % cols) * step,
			54 + math.floor((i - 1) / cols) * (rh + 10),
			step - 10,
			rh,
			if yes then c.tile else c.deep,
			12
		)
		K.stroke(row, if yes and i == s.seat then c.accent else c.edge, 1.3, if yes then 0.25 else 0.65)
		if yes then
			K.badge(row, 12, (rh - 42) / 2, 42, Wardrobe.style(p.wear and p.wear.aura))
			text(row, 66, 0, step - 143, rh, p.name, 16, c.white)
			text(
				row,
				step - 84,
				0,
				62,
				rh,
				if i == 1 then "방장" elseif i == s.seat then "나" else "참가",
				14,
				K.seats[i],
				"center"
			)
		else
			text(row, 16, 0, step - 38, rh, "+     빈자리  0" .. i, 16, c.dim)
		end
	end
	local y = if port then dockH - 124 else dockH - 62
	local mw = if port then inner else math.floor(inner * 0.54)
	if s.seat == 1 then
		btn(
			dock,
			20,
			y,
			mw,
			46,
			if s.testMode then "연습 경기  ·  2점 선취     ↔" else "정규 경기  ·  3점 선취     ↔",
			"secondary",
			function()
				send("setMode", { testMode = not s.testMode })
			end,
			16
		)
	else
		text(
			dock,
			20,
			y,
			mw,
			46,
			targetVP() .. "점 선취   ·   한 턴 60초   ·   한 판 8분",
			16,
			c.sub,
			"center"
		)
	end
	local action = if s.seat == 1 and s.count >= 2
		then function()
			send("start", { size = s.count })
		end
		else nil
	btn(
		dock,
		if port then 20 else 32 + mw,
		if port then y + 56 else y,
		if port then inner else inner - mw - 12,
		48,
		if s.count < 2
			then "친구를 기다리는 중"
			elseif action then s.count .. "인 경기 시작   →"
			else "방장의 시작 대기 중",
		"primary",
		action,
		18
	)
end

local function drawRail(parent, x, y, w, h)
	local active = myTurn()
	local card = box(parent, x, y, w, h, c.base, 18)
	K.stroke(card, c.edge, 1, 0.52)
	text(card, 16, 8, 150, 28, "최근 기록", 15, c.sub)
	text(card, w - 125, 8, 110, 28, "더미 " .. s.pile .. "장", 14, c.dim, "right")
	if not port then
		local reserve = if active then 158 else 52
		local room = h - reserve
		local num = math.clamp(math.floor(room / 24), 1, 7)
		for i = 1, num do
			if s.history[i] then
				local yy = 36 + 24 * (i - 1)
				box(card, 16, yy + 9, 5, 5, if i == 1 then c.accent else c.edge, 3)
				text(card, 28, yy, w - 38, 24, s.history[i], 13, if i == 1 then c.white else c.dim, nil, "regular")
			end
		end
	end
	if me then
		if not active then
			text(card, 14, h - 42, w - 28, 30, "내 턴 전 미리 구상·증강 사용 가능", 11, c.accent, "center")
		end
	end
	if not active then
		return
	end
	local top = if port then 38 else h - 140
	if not port then
		box(card, 14, top - 4, w - 28, 1, c.edge)
	end
	local rx = if port then 12 else 16
	local rw = if port then w - 24 else w - 32
	if s.pendingDrawPick then
		text(card, rx, top + 6, rw, 56, "중앙 화면에서\n탐색 패를 선택하세요", 13, c.gold, "center", "bold", true)
	elseif s.retryActive then
		if not port then
			text(card, rx, top + 2, rw, 24, "재시도 중 (남은 시간 배치 가능)", 13, c.gold)
		end
		btn(card, rx, if port then top else top + 32, rw, 46, "턴 넘기기 (재시도 종료)", "secondary", function()
			Audio.play("click")
			send("endRetry")
		end, 14)
	else
		local label = if s.pile > 0 then "패 먹기 (턴 넘기기)" else "턴 넘기기 (더미 소진)"
		btn(card, rx, if port then top else top + 12, rw, if port then 44 else 52, label, if s.pile > 0 then "secondary" else "quiet", function()
			Audio.play("draw")
			send("draw")
		end, if port then 13 else 15)
		if not port then
			text(card, rx, top + 70, rw, 48, "누르면 즉시 패를 1장 먹고 넘어갑니다. (P)", 11, c.dim, nil, "regular", true)
		end
	end
end

local function drawFelt(parent, x, y, w, h, check, selection)
	local active = myTurn()
	local planning = canPlan()
	local v = box(parent, x, y, w, h, c.felt, 19)
	feltBox = v
	tableRect = { x = x, y = y, w = w, h = h }
	groupRects = {}
	local felt=Wardrobe.style(K.wear.felt)
	K.grad(v,hex(felt.felt),hex(felt.shadow),76)
	K.stroke(v,hex(felt.foil),1.5,0.35)
	local inset=box(v,5,5,w-10,h-10,nil,15)
	K.stroke(inset,hex(felt.foil),0.85,0.76)
	Art.corners(v,felt,w,h)
	local diameter = math.min(156,h*0.54)
	local crest = Art.icon(v,felt.icon,(w-diameter)*0.5,h*0.54-diameter/2,diameter)
	if crest then
		crest.ImageTransparency = 0.90
	else
		K.motif(v,felt,w/2,h*0.54,diameter,hex(felt.foil),0.89)
	end
	local status
	if not active then
		if check.count > 0 and check.valid then
			status = "미리 구상 완료! (내 차례 되면 바로 제출 · " .. check.count .. "장)"
		elseif check.count > 0 and not check.valid then
			status = "구상 중 · " .. (check.error or "드래그해 조합 완성")
		elseif selection > 0 then
			status = selection .. "장 선택 · 드래그 / 묶기 / 떼기"
		else
			status = "상대 턴에도 타일을 옮겨 볼 수 있어요"
		end
	else
		status = if check.count > 0 and not check.valid then check.error
			elseif selection > 0 then selection .. "장 선택 · 드래그 / 새 조합 / 떼기"
			elseif check.valid then "제출 가능 · 내 타일 " .. (check.res and check.res.usedCount or check.count) .. "장"
			else "타일을 선택하고 새 조합을 누르거나 드래그하세요"
	end
	local accent = if check.count > 0 and not check.valid then c.danger elseif check.valid then c.accent else c.sub
	if not planning or #draft==0 then text(v, 18, 9, 150, 31, if active then "공용 테이블" else "테이블 (구상 중)", 17, c.white) end
	if touch then
		if selection>0 then
			status=selection.."장 선택  ·  묶기 또는 ＋"
		elseif check.count==0 then
			status=if me then "탭으로 선택  ·  바로 끌어 놓기" else "관전 중"
		end
		btn(v,w-118,3,108,41,if boardFocus then "원래대로" else "확대","secondary",function()
			boardFocus=not boardFocus
			render()
		end,16)
	end
	local startX = 170
	if planning and #draft > 0 then
		btn(v,10,3,146,41,if placement then "취소" elseif selection>0 then "끼워 넣기" else "나누기","secondary",function()
			placement = if placement then nil elseif selection>0 then "insert" else "cut"
			redrawBoard()
		end,16)
	end
	if active and planning and s.hints and not hasLocalDraft and selection==0 and not placement then
		btn(v,startX,3,120,41,"추천 조합","rune",function() send("suggest") end,16)
		startX += 128
	end
	text(v, startX, 8, w - startX - (if touch then 128 else 18), 33, if placement then "기준 타일을 탭하세요  ·  왼쪽에서 "..(if placement=="cut" then "나누기" else "넣기") elseif note ~= "" then note else status, if touch then 16 else 13, if note ~= "" then c.gold else accent, "right")
	box(v, 15, 46, w - 30, 1, hex("5C8B82"))
	local usable = w - 35
	local preferred=if touch then (if boardFocus then 100 elseif port then 72 else 76) elseif compact then 46 elseif port then 51 else 54
	local pack,zoom=Layout.surface(draft,usable,h-76,preferred,touch,surface.spots)
	local area=box(v,12,52,(w-22)/zoom,(h-59)/zoom,nil)
	area.Name="FreeTable"
	surface.area=area
	local fit=Instance.new("UIScale")
	fit.Scale=zoom
	fit.Parent=area
	if touch and selection>0 and planning then
		local blank=K.hit(area,0,0,usable/zoom,(h-59)/zoom,function(input)
			local point=input and hitTestDrop(input.Position,{})
			moveIds(selectionList(),0,nil,"",point and point.point)
		end)
		blank.Name="Place on felt"
	end
	if #draft == 0 then
		local message=if not me then "첫 조합을 기다리고 있어요" elseif touch and selection>0 then "여기를 탭해 새 조합 만들기" elseif touch then "손패를 탭하고 여기에 놓으세요" elseif active then "손패를 여기로 끌어 놓으세요" else "내 손패를 끌어와 미리 구상해 보세요"
		text(area, 10, (h - 90) * 0.5, w - 42, 31, message, if touch then 20 else 16, if selection>0 then c.accent else c.sub, "center")
		return
	end
	for i, g in ipairs(draft) do
		local pos = pack[i]
		local state = check.states[i]
		local staging = (state == "error" and #g.ids <= 2)
		local invalidBig = (state == "error" and #g.ids >= 3)
		local tint = if invalidBig then c.danger elseif staging then hex("FFB95A") elseif g.ruleId then c.purple elseif state == "new" then c.accent else hex("40736C")
		local bgCol = if invalidBig then c.red elseif staging then hex("3B2714") else hex("081F27")
		local group = box(area, 4 + pos.x, 8 + pos.y, pos.w, pos.h, bgCol, 12)
		group.BackgroundTransparency = if state == "base" then 0.35 else 0.1
		K.stroke(group, tint, if state == "base" then 1 else 1.9, if state == "base" then 0.25 else 0.08)

		-- Whole-group drag grip handle (⋮⋮) on left edge
		if touch then group.Active=true end
		local gripWidth=if touch then 42 else 14
		local grip = K.hit(group, 2, 4, gripWidth, pos.h - 8, if planning then function() end else nil, 6)
		grip.Name = "Grip " .. i
		grip.BackgroundColor3 = tint
		grip.BackgroundTransparency = if planning then 0.86 else 1
		local dotTint = if planning then tint:Lerp(c.white, 0.25) else c.dim
		for row = 0, 2 do
			local dy = (pos.h - 8) * 0.5 - 10 + row * 8
			for col = 0, 1 do
				box(grip, gripWidth*0.5-4 + col * 5, dy, 3, 3, dotTint, 2)
			end
		end
		if planning then
			attachGroupDrag(grip, i, g.ids)
		end

		local tileFrames = {}
		for j, id in ipairs(g.ids) do
			local t = tiles[id]
			local sub = nil
			if g.jokers and (g.jokers[id] or g.jokers[tostring(id)]) then
				local b = g.jokers[id] or g.jokers[tostring(id)]
				sub = "=" .. (COLOR_SHORT[b.c] or "") .. tostring(b.n)
			end
			local tileBtn = K.tile(
				group, gripWidth+4 + (j - 1) * pos.step, 8, pos.step - 4, pos.h - 16, t,
				if planning then function() end else nil,
				selected[id], check.private[id], false, sub
			)
			if planning then
				attachTileGestures(tileBtn, id, i)
			end
			if placement and (placement=="insert" or j>1) then
				box(group,gripWidth+1+(j-1)*pos.step,6,5,pos.h-12,c.accent,2).ZIndex=7
			end
			tileFrames[j] = { id = id, frame = tileBtn }
		end
		table.insert(groupRects, { idx = i, frame = group, tileFrames = tileFrames })

		if g.ruleId then
			local badge = box(group, 16, -8, 48, 16, c.purple, 5)
			badge.ZIndex = 3
			text(badge, 0, 0, 48, 16, g.ruleId, 10, c.night, "center", "display").ZIndex = 4
		elseif staging then
			local badge = box(group, 16, -8, 52, 16, hex("FFB95A"), 5)
			badge.ZIndex = 3
			text(badge, 0, 0, 52, 16, "작업 중", 10, c.night, "center", "display").ZIndex = 4
		elseif invalidBig then
			local badge = box(group, 16, -8, 58, 16, c.danger, 5)
			badge.ZIndex = 3
			text(badge, 0, 0, 58, 16, "조합 확인", 10, c.deep, "center", "display").ZIndex = 4
		elseif state == "new" then
			local badge = box(group, 16, -8, 22, 16, c.accent, 5)
			badge.ZIndex = 3
			box(badge, 5, 8, 6, 2, c.night, 1).Rotation = 42
			box(badge, 8, 7, 10, 2, c.night, 1).Rotation = -48
		end

		local side=if touch then 58 else 36
		local sx = pos.w - side - 6
		if planning then
			local add = K.hit(group, sx, 7, side, pos.h - 14, function()
				if touch and selection==0 then
					for _,id in ipairs(g.ids) do mark(id) end
					Audio.play("tileSelect")
					refresh()
				else move(i) end
			end, 9)
			add.Name="Attach "..i
			add.BackgroundColor3 = if selection > 0 then c.accent else c.tile
			add.BackgroundTransparency = if selection > 0 then 0.02 else 0.34
			local colorPlus = if selection > 0 then c.night elseif invalidBig then c.danger elseif staging then hex("FFB95A") else c.sub
			local d=if touch then 23 else 16
			box(add,(side-d)/2,(pos.h-17)/2,d,3,colorPlus,2)
			box(add,(side-3)/2,(pos.h-14-d)/2,3,d,colorPlus,2)
		else
			text(group, sx, 0, 36, pos.h, #g.ids .. "장", 12, c.dim, "center")
		end
	end
end

local startCast
local function rack(parent, x, y, w, h, check, selection)
	local v = box(parent, x, y, w, h, c.base, 18)
	rackBox = v
	K.stroke(v, c.edge, 1, 0.5)
	local hand = Layout.order(s.hand or {}, check.placed, tiles, byNumber, recent)
	local title = if not me then "관전 중" else "내 손패 " .. #hand .. "장"
	text(v, 18, 5, 145, 34, title, 18, c.white)
	if not me then return end
	local extraInfo = if me.luckyNumber then "행운 "..me.luckyNumber.."   " else ""
	if (s.pendingFreeConvert or 0) > 0 then extraInfo ..= "자유변환 " .. s.pendingFreeConvert .. "  " end
	if (s.pendingHalfConvert or 0) > 0 then extraInfo ..= "반자유변환 " .. s.pendingHalfConvert .. "  " end
	if next(recent) then extraInfo = "새 패  ·  정렬하면 합쳐져요" end
	if touch and selection>0 then extraInfo=selection.."장 선택" end
	if extraInfo == "" then
		extraInfo = if selection > 0 then selection .. "장 선택 · 테이블로 드래그" elseif #me.names > 0 then table.concat(me.names, " · ") elseif touch then "증강 "..#me.build.."개" else "증강 " .. #me.build .. "개 · 타일을 선택해 이동"
	end
	local infoX = 150
	if (s.pendingReturn or 0)>0 then
		btn(v,145,2,128,40,"선택 반납 "..s.pendingReturn,"primary",if canPlan() and not s.retryActive and #s.hand>1 then function() startCast(nil,"return") end else nil,16)
		infoX = 282
	end
	if s.jackpotChance and not next(recent) and selection==0 then extraInfo = "잭팟 "..s.jackpotChance.."%  ·  "..extraInfo end
	text(v,infoX,5,math.max(0,w-infoX-248-(if #hand>12 then 140 else 0)),34,extraInfo,if touch then 16 else 13,c.accent)
	local sw = if port then 96 else 108
	for j, mode in ipairs({ "색상순", "숫자순" }) do
		local chosenMode = (j == 2) == byNumber and not next(recent)
		local tab = K.hit(v, w - 16 - (3 - j) * (sw + 5), if touch then 2 else 6, sw, if touch then 40 else 31, function()
			Audio.play("click")
			recent, arrival = {}, 0
			byNumber = j == 2
			positions.hand = 0
			refresh()
		end, 8)
		tab.Name = "Sort "..j
		tab.BackgroundColor3 = if chosenMode then c.raised else c.tile
		tab.BackgroundTransparency = if chosenMode then 0 else 0.65
		text(tab, 0, 0, sw, if touch then 40 else 31, mode, if touch then 16 else 14, if chosenMode then c.accent else c.dim, "center")
	end
	local maxHeight = h - 44
	local rows = if port then 2 else 1
	local th = math.min(if touch then 106 else 89, math.floor(maxHeight / rows) - 12)
	local tw = if touch and not port then math.min(math.floor(th * 0.79), math.floor((w-26)/13)-8) else math.floor(th * 0.79)
	local step = tw + (if touch then 8 else 12)
	local columns = math.max(1, math.floor((w - 26) / step))
	local stride = th + 12
	local capacity=columns*rows
	local pages=math.max(1,math.ceil(#hand/capacity))
	local current=math.clamp(positions.hand or 1,1,pages)
	positions.hand=current
	if pages>1 then
		local px=w-16-2*(sw+5)-140
		btn(v,px,2,44,40,"◀","secondary",if current>1 then function() positions.hand=current-1 redrawBoard() end else nil,16)
		text(v,px+44,2,48,40,current.."/"..pages,14,c.white,"center")
		btn(v,px+92,2,44,40,"▶","secondary",if current<pages then function() positions.hand=current+1 redrawBoard() end else nil,16)
	end
	local list=box(v,9,41,w-18,maxHeight,nil)
	list.Name="FixedRack"
	local offset=(current-1)*capacity
	for i=1,math.min(capacity,#hand-offset) do
		local id=hand[offset+i]
		local row=math.floor((i-1)/columns)
		local n=math.min(columns,#hand-offset-row*columns)
		local xx = (w - 18 - (n - 1) * step - tw) / 2 + ((i - 1) % columns) * step
		local yy = 8 + row * stride
		local tileBtn = K.tile(
			list, xx, yy, tw, th, tiles[id],
			if canPlan() then function() end else nil,
			selected[id], false, false
		)
		if canPlan() then
			attachTileGestures(tileBtn, id, 0)
		end
		if s.armedNumber and tiles[id].n==s.armedNumber then
			local charge=box(tileBtn,(tw-44)/2,th-20,44,18,c.danger,6)
			charge.ZIndex=8
			text(charge,0,0,44,18,"폭탄",13,c.deep,"center","bold").ZIndex=9
		end
		if recent[id] then
			local badge = box(tileBtn, (tw-44)/2, -5, 44, 18, c.accent, 6)
			badge.ZIndex = 8
			text(badge,0,0,44,18,"새 패",13,c.deep,"center","bold").ZIndex = 9
			K.stroke(tileBtn,c.accent,2.5,0)
		end
	end
	if #hand == 0 then
		text(list, 0, 6, w - 18, maxHeight - 10, if check.valid and myTurn() then "제출하면 판 승리! (반사 주의)" else "모든 손패를 구상에 배치했어요", 17, c.accent, "center")
	end
end

redrawBoard = function()
	cancelDrag()
	feltBox, rackBox, groupRects = nil, nil, {}
	if turnBody then turnBody:Destroy() end
	turnBody = box(page, 0, 0, W, H, nil)
	local top = layout.tableTop
	local w = W - P * 2
	local check = Layout.check(s.board, draft, s.hand or {}, tiles, owned, activeCombos, s.specialRem or {}, s.seat, Rules)
	currentCheck = check
	local selection, canReturn = 0, true
	for id in pairs(selected) do
		selection += 1
		if not check.private[id] or not check.placed[id] then canReturn = false end
	end
	local ah = if touch then (if port then 66 else 62) elseif compact then 46 else 54
	local footer = if port and me then 2 * ah + 10 else ah
	local bottom = H - (if touch and not port then 24 elseif compact then 10 else 14) - footer
	local rackH = if touch and me then (if port then (if H>=1100 then 278 else 256) else 158) elseif port then 200 elseif compact then 110 else 136
	local ry = bottom - 10 - rackH
	local h = ry - top - 10
	local sideW = if port then w else 296
	if touch then
		drawFelt(turnBody,P,top,w,h,check,selection)
	else
		drawFelt(turnBody, P, top, if port then w else w - sideW - 12, if port then h - 104 else h, check, selection)
		drawRail(turnBody, if port then P else W - P - sideW, if port then ry - 100 else top, sideW, if port then 94 else h)
	end
	rack(turnBody, P, ry, w, rackH, check, selection)
	if not me then
		text(turnBody, P, bottom, w, ah, "관전 중입니다.", 16, c.dim, "center")
		return
	end
	if touch then
		Mobile.footer(turnBody,P,bottom,w,ah,port,s,myTurn(),selection,check,{
			group=if selection>0 then function() move(0) end else nil,
			split=if selection>0 then splitOrPeel else nil,
			back=if selection>0 and canReturn then function() move(-1) end else nil,
			joker=if selection>0 then cycleJokerBinding else nil,
			undo=if #saved>0 then undo else nil,
			clear=if selection>0 then function() selected={};refresh() end elseif #saved>0 or hasLocalDraft then function() clearDraft();refresh() end else nil,
			skill=function() show("skills") end,
			draw=function()
				Audio.play(if s.retryActive then "click" else "draw")
				send(if s.retryActive then "endRetry" else "draw")
			end,
			submit=submit
		})
		return
	end
	local x = P
	local function action(width, caption, style, fn, fsz)
		btn(turnBody, x, bottom, width, ah, caption, style, fn, fsz or 13)
		x += width + 8
	end
	local split = if port then (w - 40) / 6 else (w - 72) * 0.088
	action(split, if selection > 0 then "묶기 " .. selection else "새 조합", "secondary", if selection > 0 then function() move(0) end else nil)
	action(split, if port then "쪼개기" else "떼기/쪼개기", "split", if selection > 0 then splitOrPeel else nil, if port then 12 else 12)
	action(split, "손패 복귀", "quiet", if selection > 0 and canReturn then function() move(-1) end else nil)
	action(split, "조커 지정", "quiet", if selection > 0 then cycleJokerBinding else nil)
	action(split, "되돌리기", "quiet", if #saved > 0 then undo else nil)
	action(split, "초기화", "quiet", if #saved > 0 or selection > 0 or hasLocalDraft then function() Audio.play("click"); clearDraft(); refresh() end else nil)
	if port then
		bottom += ah + 10
		x = P
	end
	local rest = W - P - x
	local u = math.floor((rest - 8) * 0.45)
	local canUseSkill = canUseManual() and ((s.pendingFreeConvert or 0) > 0 or (s.pendingHalfConvert or 0) > 0)
	if not canUseSkill and canUseManual() then
		for id, rem in pairs(s.manualRem or {}) do
			if rem > 0 and not (s.used and s.used[id]) then canUseSkill = true; break end
		end
	end
	action(u, if canUseSkill then "능력/변환" else "내 증강", "ability", function() Audio.play("click"); show("skills") end, 14)
	if myTurn() then
		action(W - P - x, if check.valid then "확정 (" .. check.count .. "장) →" else "제출하기", "primary", if check.valid then submit else nil, 15)
	else
		local waitTxt = if check.count > 0 then "대기 (구상 " .. check.count .. "장)" else "내 차례 대기 중"
		action(W - P - x, waitTxt, "quiet", nil, 14)
	end
end

local function triggerReplace(op, slot, augId, accept)
	Audio.play("click")
	pendingReplace = { op = op, slot = slot, augId = augId, accept = accept }
	show("replace")
end

local function buildSynergyTexts(id, collabHint)
	local related = Layout.recipes(C.combos, owned, id)
	local nextRecipe = related[1]
	if not nextRecipe then
		return nil
	end
	local rec = nextRecipe.recipe
	local reqNames = {}
	for _, rid in ipairs(rec.requiredIds) do
		if rid ~= id and not owned[rid] then
			table.insert(reqNames, C.byId[rid].name)
		end
	end
	local headerTxt = if nextRecipe.left == 1 and not owned[id]
		then "완성 가능   ·   " .. rec.name
		elseif nextRecipe.left == 0 then "완성   ·   " .. rec.name
		elseif collabHint then "연계   ·   " .. rec.name .. " (" .. nextRecipe.have .. "/" .. #rec.requiredIds .. ")"
		else "콜라보   ·   " .. rec.name .. " (" .. nextRecipe.have .. "/" .. #rec.requiredIds .. ")"
	local accent = if nextRecipe.left <= 1 or collabHint then c.accent else K.grades[math.clamp(rec.tier + 1, 1, 4)]
	return {
		header = headerTxt,
		reqs = if #reqNames > 0 then "더 필요  ·  " .. table.concat(reqNames, " + ") elseif owned[id] then "모든 재료 보유" else "이 증강으로 완성",
		desc = rec.summary,
		accent = accent,
		hot = nextRecipe.left <= 1 or collabHint == true,
	}
end

local function cardView(v, w, h, o, isDraft)
	v.Name = "OfferCard"
	local id = o.id
	local card = C.byId[id]
	local t = card.tier
	local accent = K.cardFrame(v, w, h, t, not reduceMotion)
	local catName = C.categories[card.category] or ""
	local kindTag = if card.kind == "passive" then "자동" else "수동"
	local syn = buildSynergyTexts(id, o.collabHint)
	local m = Layout.cardMetrics(w, h, port, syn ~= nil)

	-- Wrap ALL foreground card content in ZIndex 3 so sheen/trim stay cleanly behind text & emblems!
	local content = box(v, 0, 0, w, h, nil)
	content.ZIndex = 3
	content.ClipsDescendants = true

	local atCap = me and #me.build >= C.limit
	local cost = if isDraft then 0 else o.cost
	local enough = isDraft or (me and me.gold >= cost)
	local actionLabel = if isDraft
		then (if atCap then "교체 선택" else "무료 선택")
		elseif not enough then (cost - me.gold) .. "G 부족"
		elseif cost == 0 then "0G 무료 구매"
		elseif atCap then cost .. "G 교체"
		else cost .. "G 구매"
	local onAct = if not enough then nil else function()
		if atCap then
			triggerReplace(if isDraft then "pick" else "buy", o.slot, id, true)
		else
			if isDraft then Audio.play("draftPick", t) else Audio.play("shopBuy") end
			send(if isDraft then "pick" else "buy", { slot = o.slot })
		end
	end
	local style = if isDraft or cost == 0 then "primary" else ({ "secondary", "primary", "ability", "red" })[t]

	local pillW = math.min(112, math.max(82, math.floor(w * 0.38)))
	local tagSize = if m.titleSize >= 24 then 13 else 11
	K.pill(content, if port then m.title.x else 14, m.pillY, pillW, 22,
		C.tiers[t] .. " · " .. (if card.gold then "골드 수급" else catName), accent, tagSize)

	if not isDraft then
		local locked = o.locked == true
		local lockBtn = btn(content, w - 68, m.pillY - 3, 54, 28, if locked then "잠금 중" else "잠금", if locked then "primary" else "quiet", function()
			Audio.play("click")
			send("toggleLock", { slot = o.slot })
		end, 12)
		lockBtn.ZIndex = 4
		text(content, w - 125, m.pillY, 48, 22, kindTag, tagSize, c.sub, "right")
	else
		text(content, w - 122, m.pillY, 104, 22, kindTag .. "   /   " .. id, tagSize, c.sub, "right")
	end

	K.relic(content, m.icon, card, accent, not reduceMotion, if not m.compactHead then w else nil)
	local titleAlign = if m.compactHead then "left" else "center"
	text(content, m.title.x, m.title.y, m.title.w, m.title.h, card.name, m.titleSize, c.white, titleAlign, "display")
	text(content, m.cond.x, m.cond.y, m.cond.w, m.cond.h, card.condition or "", tagSize, accent, titleAlign, "bold")

	local descBox = box(content, m.desc.x, m.desc.y, m.desc.w, m.desc.h, nil)
	descBox.ClipsDescendants = true
	local descLbl = text(descBox, 0, 0, m.desc.w, m.desc.h, card.desc, m.descFontSize, c.white, titleAlign, "regular", true)
	descLbl.TextYAlignment = if m.compactHead then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = m.descFontSize
	fit.MinTextSize = 10
	fit.Parent = descLbl
	descLbl.TextScaled = true

	if syn then
		local sbox = K.hit(content, m.syn.x, m.syn.y, m.syn.w, m.syn.h, function() openRecipes(id) end, 10)
		sbox.ClipsDescendants = true
		sbox.BackgroundColor3 = if syn.hot then c.gold:Lerp(c.deep, 0.81) else c.deep
		sbox.BackgroundTransparency = 0.18
		K.stroke(sbox, syn.accent, if syn.hot then 1.8 else 1, if syn.hot then 0.08 else 0.46)
		local sw = m.syn.w - 24
		local sy = if m.syn.h >= 62 then 7 else 3
		text(sbox, 12, sy, sw - 16, 18, syn.header, m.synFontSize, syn.accent, "left", "display")
		text(sbox, sw - 2, sy, 15, 18, "›", 17, syn.accent, "right")
		local needed = text(sbox, 12, sy + 19, sw, 17, syn.reqs, m.synFontSize, c.white, "left", "bold")
		local sizes = Instance.new("UITextSizeConstraint")
		sizes.MinTextSize, sizes.MaxTextSize = 10, m.synFontSize
		sizes.Parent = needed
		needed.TextScaled = true
		if m.syn.h >= 75 then
			local detail = text(sbox, 12, sy + 38, sw, m.syn.h - sy - 41, syn.desc, m.synFontSize - 1, c.sub, "left", "regular", true)
			detail.TextYAlignment = Enum.TextYAlignment.Top
			local cap = Instance.new("UITextSizeConstraint")
			cap.MinTextSize, cap.MaxTextSize = 10, m.synFontSize - 1
			cap.Parent = detail
			detail.TextScaled = true
		end
	else
		local cx, cy = m.syn.x + m.syn.w / 2, m.syn.y + m.syn.h / 2
		local segment = math.min(70, m.syn.w / 2 - 56)
		for _, sign in ipairs({-1, 1}) do
			box(content, if sign < 0 then cx - 47 - segment else cx + 47, cy, segment, 1, accent).BackgroundTransparency = 0.62
			K.diamond(content, cx + sign * 47, cy, 4, accent, 0.23)
		end
		text(content, cx - 39, cy - 12, 78, 24, "단독 효과", tagSize, accent, "center")
	end

	btn(content, m.btn.x, m.btn.y, m.btn.w, m.btn.h, actionLabel, style, onAct, if m.btn.h < 40 then 13 elseif m.btn.h > 46 then 17 else 15)
end

local function resultRows(y, h)
	local w = W - 2 * P
	local columns = if port then 2 else #s.results
	local sw = (w - 12 * (columns - 1)) / columns
	for i, r in ipairs(s.results) do
		local col = if port then (i - 1) % 2 else i - 1
		local row = if port then math.floor((i - 1) / 2) else 0
		local player = s.players[r.seat]
		local v = box(page, P + col * (sw + 12), y + row * (h + 10), sw, h, if r.seat == s.seat then c.active else c.base, 15)
		if i == 1 then K.stroke(v, c.gold, 1.5, 0.33) end
		K.badge(v,12,(h-38)/2,38,Wardrobe.style(player.wear and player.wear.aura))
		text(v, 60, h / 2 - 24, sw - 70, 24, i .. "위 " .. player.name .. " (" .. player.vp .. "/" .. targetVP() .. ")", 15, if i == 1 then c.gold else c.white)
		text(v, 60, h / 2 + 2, sw - 66, 22, "+" .. (r.points or 0) .. "점  +" .. (r.gold or 0) .. "G", 14, c.sub)
	end
	return y + (h + 10) * math.ceil(#s.results / columns)
end

local function readyCount()
	local done = 0
	for _, p in ipairs(s.players) do
		if p.ready then done += 1 end
	end
	return done, #s.players
end

local function market()
	local isDraft = s.phase == "draft1" or s.phase == "draft2" or s.phase == "round_draft"
	local w = W - 2 * P
	if s.phase == "over" then
		local p = s.players[s.winner]
		resultRows(H - (if port then 210 else 118), 80)
		local d = 170
		K.emblem(page, W / 2 - d / 2, 92, d, nil, c.gold)
		text(page, P, 98 + d, W - 2 * P, 44, if s.seat == s.winner then "최종 우승!" else "최종 우승자", 28, c.gold, "center")
		text(page, P, 150 + d, W - 2 * P, 66, (p and p.name or "") .. "  " .. (p and p.vp or 0) .. "승", 42, c.white, "center", "display")
		text(page, P, 222 + d, W - 2 * P, 50, if p and #p.names > 0 then table.concat(p.names, " · ") else "", 17, c.sub, "center", nil, true)
		return
	end
	local doneCnt, totalCnt = readyCount()
	local y = if s.phase == "draft1" or s.phase == "draft2" then (if touch then 8 else 80) else resultRows(if touch then 8 else 78, if compact then 56 else 64)
	if not me or me.ready then
		local start = y + 26
		if s.phase == "shop" and me and not s.canShop then
			text(page, P, start, w, 56, "이번 상점은 쉬어 갑니다 (" .. doneCnt .. "/" .. totalCnt .. "명 준비)", 28, c.accent, "center")
			text(page, P, start + 58, w, 60, "골드는 '골드 수급' 증강으로만 얻을 수 있어요. 다른 플레이어의 상점이 끝나면 다음 판이 시작됩니다.", 16, c.sub, "center", nil, true)
			return
		end
		text(page, P, start, w, 56, if me then "선택/준비 완료 (" .. doneCnt .. "/" .. totalCnt .. "명)" else "관전 중", 30, c.accent, "center")
		text(page, P, start + 58, w, 36, "모두 선택하면 즉시 다음 단계로 넘어갑니다!", 17, c.sub, "center")
		return
	end
	if isDraft then
		local title = if s.phase == "draft1" then "첫 증강을 선택하세요"
			elseif s.phase == "draft2" then "무료 증강 2/" .. C.freePicks
			else "무료 증강 " .. s.round + 2 .. "/" .. C.freePicks
		text(page, P, y, w, 40, title, 28, c.white, "center")
		text(page, P, y + 38, w, 24, "선택 완료 " .. doneCnt .. "/" .. totalCnt .. "명 · 모두 선택하면 즉시 진행 · 시간 초과 시 첫 후보", 14, c.accent, "center")
		y += 68
		local foot = 52
		local ch = if port then math.floor((H - foot - y - 24) / 3) else math.min(500, H - foot - y)
		local cw = if port then w else (w - 32) / 3
		for i = 1, 3 do
			local o = s.offer[i]
			local v = box(page, P + (if port then 0 else (i - 1) * (cw + 16)), y + (if port then (i - 1) * (ch + 12) else 0), cw, ch, c.base, 20)
			if o and o ~= false then
				cardView(v, cw, ch, o, true)
			else
				text(v, 0, 0, cw, ch, "선택 완료", 20, c.dim, "center")
			end
			glide(v, i)
		end
		if s.phase == "round_draft" and #me.build >= C.limit then
			btn(page, W / 2 - 110, H - 46, 220, 38, "건너뛰기", "quiet", function() Audio.play("click"); send("skip") end, 15)
		end
		return
	end

	if not s.shopOpen then
		text(page, P, y + 26, w, 56, "곧 다음 판이 시작됩니다", 30, c.accent, "center")
		btn(page, W / 2 - 130, y + 100, 260, 54, "준비 완료 (" .. doneCnt .. "/" .. totalCnt .. ") →", "primary", function() Audio.play("click"); send("ready") end, 17)
		return
	end

	-- Active 4-slot Shop + Mystery pack + Lock!
	text(page, P, y, w * 0.45, 38, "상점  ·  " .. me.gold .. "G", 24, c.gold)
	text(page, P + w * 0.35, y, w * 0.65, 38, "준비 " .. doneCnt .. "/" .. totalCnt .. "명 · 보유 " .. #me.build .. "/" .. C.limit .. " · 금고 " .. me.vault .. "단계", 14, c.sub, "right")
	y += 42
	if s.pendingFreeOffers and #s.pendingFreeOffers > 0 then
		local fo = s.pendingFreeOffers[1]
		local fdef = C.byId[fo.id]
		btn(page, P, y, w, 34, "무료 증강 대기: " .. fdef.name .. " (상한 교체/거절 클릭)", "primary", function()
			triggerReplace("claimFree", nil, fo.id, true)
		end, 14)
		y += 40
	end

	local slotCount = C.shopSlots or 4
	local itemBarH = 46
	local foot = 126
	if port then
		local listH = math.max(200, H - foot - y - 6)
		local ch = math.clamp(math.floor((H-foot-y-46)/4),206,255)
		local area = K.scroll(page, P, y, w, listH, slotCount * (ch + 10) + 4, positions, "shop")
		for i = 1, slotCount do
			local o = s.offer[i]
			local v = box(area, 0, (i - 1) * (ch + 10), w - 6, ch, c.base, 18)
			if o and o ~= false then
				cardView(v, w - 6, ch, o, false)
			else
				text(v, 0, 0, w - 6, ch, "구매 완료", 18, c.dim, "center")
			end
		end
	else
		local gap = 12
		local ch = math.min(500, H - foot - y)
		local cw = math.floor((w - gap * (slotCount - 1)) / slotCount)
		for i = 1, slotCount do
			local o = s.offer[i]
			local v = box(page, P + (i - 1) * (cw + gap), y, cw, ch, c.base, 20)
			if o and o ~= false then
				cardView(v, cw, ch, o, false)
			else
				text(v, 0, 0, cw, ch, "구매 완료", 18, c.dim, "center")
			end
			glide(v, i)
		end
	end

	-- Shop item bar
	local itemY = H - 118
	local items = C.shopItems or {}
	if #items > 0 then
		local iw = math.floor((w - 8 * (#items - 1)) / #items)
		for idx, it in ipairs(items) do
			local bought = s.shopItemsBought and s.shopItemsBought[it.id] == true
			local afford = me.gold >= it.cost
			local capTxt = if bought then it.name .. " ✓" else it.name .. " (" .. it.cost .. "G) · " .. it.desc
			local style = if bought then "quiet" elseif afford then "ability" else "quiet"
			btn(page, P + (idx - 1) * (iw + 8), itemY, iw, itemBarH, capTxt, style, if not bought and afford then function()
				if #me.build >= C.limit then
					pendingReplace = { op = "buyItem", item = it.id, augId = nil, accept = true }
					show("replace")
				else
					Audio.play("shopBuy")
					send("buyItem", { item = it.id })
				end
			end else nil, if port then 11 else 13)
		end
	end

	-- Bottom action bar
	local yy = H - 62
	local rr = if (s.freeRerolls or 0) > 0 then "무료 " .. s.freeRerolls .. "회" else s.rerollCost .. "G"
	local bw1 = math.floor((w - 20) * 0.32)
	local bw3 = math.floor((w - 20) * 0.3)
	local bw4 = w - bw1 - bw3 - 20
	btn(page, P, yy, bw1, 50, "리롤 (" .. rr .. ")", "secondary", if (s.freeRerolls or 0) > 0 or me.gold >= s.rerollCost then function() Audio.play("reroll"); send("reroll") end else nil, if port then 12 else 15)
	btn(page, P + bw1 + 10, yy, bw3, 50, "내 콜라보 (" .. #me.combos .. ")", "ability", function() openRecipes() end, if port then 12 else 15)
	btn(page, P + bw1 + bw3 + 20, yy, bw4, 50, "준비 완료 →", "primary", function() Audio.play("click"); send("ready") end, if port then 14 else 17)
end

-- Big centered Tile Discovery Overlay for 2-5 tile peek-and-pick (on-turn & off-turn!).
local function drawPickOverlay()
	if not s or s.phase ~= "turn" or not s.pendingDrawPick or #s.pendingDrawPick == 0 then
		return
	end
	local count = #s.pendingDrawPick
	local dimBg = box(page, 0, 0, W, H, c.deep)
	dimBg.BackgroundTransparency = 0.26
	dimBg.Active = true
	dimBg.ZIndex = 22

	local tw = if port then 76 else 88
	local th = if port then 98 else 114
	local gap = if port then 12 else 18
	local pw = math.min(W - 32, math.max(420, count * (tw + gap) + 56))
	local ph = if port then 266 else 284
	local px = (W - pw) * 0.5
	local py = (H - ph) * 0.5

	local panel = box(dimBg, px, py, pw, ph, c.base, 22)
	panel.ZIndex = 23
	K.grad(panel, hex("164957"), hex("0C1F2D"), 75)
	K.stroke(panel, c.gold, 2.4, 0.04)
	K.trim(panel, pw, ph, c.accent)

	local heading = (s.pendingDrawMeta and s.pendingDrawMeta.title) or "패 탐색: 원하는 1장을 선택하세요"
	text(panel, 18, 18, pw - 36, 34, heading, if port then 19 else 22, c.gold, "center", "display").ZIndex = 24
	text(panel, 18, 52, pw - 36, 22, "원하는 타일 1장을 클릭하세요 · 나머지는 더미로 돌아갑니다", 13, c.sub, "center").ZIndex = 24

	local rowW = count * tw + (count - 1) * gap
	local sx = (pw - rowW) * 0.5
	local ty = 90
	for i, tid in ipairs(s.pendingDrawPick) do
		local t = tiles[tid]
		if t then
			local b = K.tile(panel, sx + (i - 1) * (tw + gap), ty, tw, th, t, function()
				Audio.play("draw")
				send("pickDraw", { pick = i })
			end, false, true, false)
			b.ZIndex = 24
			local lbl = btn(panel, sx + (i - 1) * (tw + gap), ty + th + 12, tw, 30, "선택", "primary", function()
				Audio.play("draw")
				send("pickDraw", { pick = i })
			end, 13)
			lbl.ZIndex = 24
		end
	end
end

local tips = {
	{ "판과 승점", "2~4명이 12장씩 받습니다. 첫 제출 점수 제한은 없어요. 손패를 비우면 기본 1점, 먼저 3점(테스트 2점)이면 우승입니다." },
	{ "직접 배치", "같은 색 연속 숫자 3장 이상, 또는 같은 숫자 다른 색 3~4장을 고르고 묶으세요. 표의 모든 묶음이 유효하고 내 패를 1장 이상 썼으면 제출할 수 있어요." },
	{ "증강과 골드", "무료 증강은 총 " .. C.freePicks .. "개입니다. 골드는 카드에 '골드 수급'이 적힌 증강으로만 벌 수 있고, 상점 외에 내 능력의 금고에서도 판당 한 번 쓸 수 있습니다. 구매하면 최대 " .. C.limit .. "개까지 보유합니다." },
	{ "콜라보", "정해진 증강을 모두 모으면 완성됩니다. 모으기 어려운 대신 판을 뒤집을 만큼 강합니다. 골드를 버는 플레이어에게는 부족한 재료가 더 자주 나옵니다." },
	{ "자유 패 조작", "타일(또는 왼쪽 ⋮⋮ 손잡이로 조합 전체)을 끌어 빈 테이블·다른 조합·손패로 자유롭게 이동하세요! 우클릭 시 손패는 한 장 내려놓기, 테이블 타일은 복귀·떼어놓기." },
	{ "떼기/쪼개기", "나누기를 누르고 오른쪽 묶음의 첫 타일을 탭하세요. 타일을 선택한 뒤 끼워 넣기를 누르면 기준 타일 앞에 들어갑니다. ＋는 끝에 붙입니다." },
	{ "타이머", "증강 선택/상점 각 " .. C.draftSeconds .. "초(모두 완료 시 즉시 진행). 기본 턴 " .. C.turnSeconds .. "초, 추가 턴 " .. C.extraTurnSeconds .. "초. 패 먹기 시 다음 턴. 판 전체 " .. C.roundSeconds .. "초." },
	{ "상점", "4칸 진열, 기본 무료 리롤 1회, 🔒 잠금(리롤·다음 상점 유지), 미스터리 팩. 살 수 있는 것이 없으면 자동으로 준비 완료됩니다." },
	{ "패 탐색(보고 고르기)", "삼지선다·타일 교체 탐색·색상 탐색기·운명의 서고·비밀 봉투 발동 시 중앙에 최대 6장 선택창이 열리며 원하는 1장을 골라 가져옵니다." },
	{ "미리 구상/증강", "내 턴이 아니어도 손패를 미리 묶어 구상하고, 수동 증강·변환권을 미리 사용할 수 있습니다! (확정 제출·패 먹기만 내 턴)" },
	{ "조커/특수", "일반 조합당 조커 최대 1개·실제 타일 2개 이상. 색맹·평행세계·무한 순환·2장 콤보 등 강력한 규칙 파괴는 초월(X) 등급입니다." },
	{ "단축키", "E 감정 표현 · G 묶기 · X 떼기/쪼개기 · R 손패 복귀 · Z 되돌리기 · A 능력/변환 · P 패 먹기 · Enter 제출 · Esc 닫기" },
}

if touch then
	table.insert(tips,1,{"터치 조작","타일을 탭해서 고른 뒤 빈 테이블이나 ＋를 누르세요. 손잡이를 탭하면 조합 전체가 선택됩니다. 바로 끌어 놓으면 그 위치에 남습니다. 손패가 많으면 화살표로 넘기세요."})
	table.insert(tips,2,{"화면 확대","테이블의 확대를 누르면 타일이 커집니다. 원래대로를 누르면 점수판으로 돌아갑니다. 상대를 한 번 탭하면 표적이 되고 다시 탭하면 증강이 보입니다."})
end

startCast = function(id, mode)
	Audio.play("click")
	skill = id
	castMode = mode
	chosenTiles = {}
	refTile = nil
	color, number, delta = 1, 1, if id=="A124" then 2 else 1
	target = s.selectedTarget
	show("cast")
end

local function togglePickTile(tid, maxN)
	Audio.play("tileSelect")
	local idx = table.find(chosenTiles, tid)
	if idx then
		table.remove(chosenTiles, idx)
	elseif #chosenTiles < maxN then
		table.insert(chosenTiles, tid)
		-- Start from the tile's own values, so an untouched choice changes nothing.
		if #chosenTiles == 1 and tiles[tid] then
			number, color = tiles[tid].n, tiles[tid].c
		end
	end
	show("cast")
end

local function buildView(v, w, h)
	local use = modal == "skills"
	local seat = if use then s.seat else inspect
	local p = s.players[seat]
	if not p then return end
	local heading = p.name .. "  " .. p.gold .. "G  ·  " .. #p.build .. "/" .. C.limit .. "개"
	text(v, 23, 68, w - 46, 26, heading, 18, c.gold)
	local comboTxt = if #p.names == 0 then "활성 콜라보 없음" else "활성 콜라보: " .. table.concat(p.names, " · ")
	text(v, 23, 94, w - 260, 24, comboTxt, 14, c.accent)
	if use then
		text(v, w - 250, 94, 226, 24, "내 턴 아니어도 사용 가능!", 13, c.gold, "right", "bold")
	end
	local yOff = 124
	if use and ((s.pendingFreeConvert or 0) > 0 or (s.pendingHalfConvert or 0) > 0) then
		local canConv = canUseManual()
		if (s.pendingFreeConvert or 0) > 0 then
			btn(v, 23, yOff, 220, 38, "자유 변환권 (" .. s.pendingFreeConvert .. ")", "primary", if canConv then function() startCast(nil, "free") end else nil, 14)
		end
		if (s.pendingHalfConvert or 0) > 0 then
			btn(v, 253, yOff, 220, 38, "반자유 변환권 (" .. s.pendingHalfConvert .. ")", "ability", if canConv then function() startCast(nil, "half") end else nil, 14)
		end
		yOff += 46
	end
	if use and s.phase=="turn" then
		local prices=C.vaultPrices
		local available=canUseManual() and not s.vaultUsed
		local bw=(w-166)/3
		text(v,23,yOff,100,42,if s.vaultUsed then "금고 사용함" else "금고 · 판 1회",14,c.gold)
		for i,entry in ipairs({{"polish","숫자/색 변경"},{"discard","선택 반납"},{"wild","조커 변환"}}) do
			local mode,label=entry[1],entry[2]
			local cost=prices[mode]
			local ok=available and p.gold>=cost and (mode~="discard" or #s.hand>1)
			btn(v,127+(i-1)*(bw+8),yOff,bw,42,label.." · "..cost.."G",if mode=="wild" then "primary" else "secondary",
				if ok then function() startCast(nil,mode) end else nil,14)
		end
		yOff+=50
	end
	local listIds = table.clone(p.build)
	if p.tempAugment then table.insert(listIds, p.tempAugment) end
	if p.stolen then table.insert(listIds,1,p.stolen) end
	local rowH = 84
	local area = K.scroll(v, 17, yOff, w - 34, h - yOff - 16, rowH * #listIds + 6, positions, "build" .. seat)
	for i, id in ipairs(listIds) do
		local card = C.byId[id]
		local isTemp = (id == p.tempAugment)
		local row = box(area, 4, 4 + (i - 1) * rowH, w - 50, rowH - 8, c.tile, 12)
		local accent = K.grades[card.tier]
		K.emblem(row, 8, 10, 56, card, accent)
		text(row, 74, 8, 220, 26, card.name .. (if isTemp then " (임시)" elseif p.stolen==id then " (탈취)" elseif id=="A154" and use and s.eggNumber then " · "..s.eggNumber.."번 "..s.eggGold.."G" elseif id=="A121" and p.luckyNumber then " · "..p.luckyNumber elseif p.notes and p.notes[id] then " · "..p.notes[id] else ""), 16, accent)
		text(row, 74, 34, 220, 20, C.tierCodes[card.tier] .. " · " .. (C.categories[card.category] or "") .. " · " .. (if card.kind == "passive" then "자동" else "수동"), 11, c.dim)
		text(row, 290, 6, w - 455, 64, card.desc, 12, c.sub, nil, "regular", true)
		if use and card.kind ~= "passive" then
			local rem = (s.manualRem and s.manualRem[id]) or 0
			local can = canUseManual() and rem > 0 and not (s.used and s.used[id])
			btn(row, w - 155, 16, 96, 44, if can then "사용(" .. rem .. ")" else "완료", "ability", if can then function() startCast(id, nil) end else nil, 14)
		elseif seat == s.seat then
			btn(row, w - 155, 16, 96, 44, "시너지", "quiet", function() openRecipes(id) end, 14)
		end
	end
end

local function replaceView(v, w, h)
	if not pendingReplace then return end
	local newDef = if pendingReplace.augId then C.byId[pendingReplace.augId] else nil
	local newLabel = if newDef then (newDef.name .. " — " .. newDef.desc) else "미스터리 팩 (무작위 새 증강 1개)"
	text(v, 22, 74, w - 44, 30, "보유 상한(" .. C.limit .. "개): 교체할 기존 증강체 선택 (환불 없음)", 16, c.gold)
	text(v, 22, 104, w - 44, 24, "새 증강: " .. newLabel, 13, c.sub)
	local area = K.scroll(v, 18, 138, w - 36, h - 208, #me.build * 66 + 4, positions, "replace")
	for i, id in ipairs(me.build) do
		local def = C.byId[id]
		local row = box(area, 4, (i - 1) * 66, w - 52, 58, c.tile, 10)
		text(row, 14, 0, 210, 58, def.name .. " (" .. C.tierCodes[def.tier] .. ")", 15, K.grades[def.tier])
		text(row, 230, 4, w - 410, 50, def.desc, 12, c.sub, nil, "regular", true)
		btn(row, w - 168, 10, 104, 38, "교체하기", "red", function()
			local pr = pendingReplace
			pendingReplace = nil
			show(nil)
			Audio.play("draftPick", newDef and newDef.tier or 2)
			send(pr.op, { slot = pr.slot, item = pr.item, accept = pr.accept, replaceId = id })
		end, 14)
	end
	if pendingReplace.op == "claimFree" then
		btn(v, w / 2 - 90, h - 58, 180, 42, "무료 증강 포기", "quiet", function()
			pendingReplace = nil
			show(nil)
			Audio.play("click")
			send("claimFree", { accept = false })
		end, 14)
	end
end

local function recipes(v, w, h)
	local all = Layout.recipes(C.combos, owned, focusRecipe)
	local items = {}
	for _, item in ipairs(all) do
		if filter == 0 or filter == item.recipe.tier then table.insert(items, item) end
	end
	local tw = (w - 76) / 4
	for i, name in ipairs({ "전체", table.unpack(C.comboTierNames) }) do
		btn(v, 23 + (i - 1) * (tw + 10), 74, tw, 38, name, if filter == i - 1 then "primary" else "secondary", function()
			Audio.play("click")
			filter = i - 1
			positions.combos = 0
			show("combos")
		end, 15)
	end
	local area = K.scroll(v, 18, 124, w - 36, h - 140, #items * 116 + 4, positions, "combos")
	for i, item in ipairs(items) do
		local def = item.recipe
		local row = box(area, 5, 4 + (i - 1) * 116, w - 56, 108, if item.left == 0 then c.active else c.tile, 12)
		local names = {}
		for _, id in ipairs(def.requiredIds) do
			table.insert(names, (if owned[id] then "✓" else "·") .. C.byId[id].name)
		end
		text(row, 14, 8, 210, 26, def.id .. " " .. def.name, 16, if item.left == 0 then c.accent else K.grades[def.tier + 1])
		text(row, 14, 38, 180, 24, C.comboTierNames[def.tier] .. " · 보유 " .. item.have .. "/" .. #def.requiredIds, 13, c.sub)
		text(row, 224, 5, w - 292, 35, table.concat(names, "  +  "), 13, c.white, nil, "bold", true)
		text(row, 224, 42, w - 292, 61, def.desc, 13, c.sub, nil, "regular", true)
	end
end

local function castView(v, w, h)
	local card = if skill then C.byId[skill] else nil
	local returning = castMode=="return"
	local price = castMode and C.vaultPrices[castMode]
	local kind = if castMode=="polish" then "manual_half" elseif price then "manual_single" elseif returning then "return" elseif castMode == "free" then "manual_free"
		elseif castMode == "half" then "manual_half"
		else (card and card.kind)

	local heading, subDesc
	if card then
		heading, subDesc = card.name, card.desc
	elseif price then
		heading = "금고  ·  "..price.."G  /  보유 "..me.gold.."G"
		subDesc = (if castMode=="wild" then "고른 일반 패를 조커로 바꿉니다."
			elseif castMode=="discard" then "고른 일반 패 한 장을 더미로 돌려보냅니다. 한 장은 남겨야 합니다."
			else "고른 일반 패의 숫자 또는 색 하나를 바꿉니다.").." 확정하면 이번 판의 금고가 닫힙니다."
	elseif returning then
		heading, subDesc = "선택 반납권  ×  "..s.pendingReturn, "더미에 돌려보낼 일반 패를 고르세요. 한 장은 남겨야 하며 반납권은 이번 판에만 쓸 수 있어요."
	elseif castMode == "free" then
		heading, subDesc = "자유 변환권", "손패 일반 타일 1개의 숫자와 색을 모두 변경 (내 턴 아니어도 사용 가능)"
	elseif castMode == "half" then
		heading, subDesc = "반자유 변환권", "손패 일반 타일 1개의 숫자 또는 색 중 하나 변경 (내 턴 아니어도 사용 가능)"
	else
		heading, subDesc = "능력 발동", ""
	end
	text(v, 22, 74, w - 44, 30, heading, 22, c.accent)
	text(v, 22, 106, w - 44, 36, subDesc, 14, c.sub, nil, "regular", true)

	local partial = returning or skill=="A057"
	local maxTilePick = if partial then math.min(#s.hand-1,if returning then s.pendingReturn else 2)
		elseif kind == "manual_exchange" or kind == "manual_twin" or kind == "manual_omni_copy" then 2
		elseif kind == "manual_color3" or kind == "manual_num3" then 3
		elseif kind == "manual_color" or kind == "manual_delta" or kind == "manual_half" or kind == "manual_free"
			or kind == "manual_joker_copy" or kind == "manual_scry_swap" or kind == "manual_scry_color"
			or kind == "manual_mirror" or kind=="manual_single" or kind=="manual_trade" then 1
		else 0
	local needsColor = kind == "manual_color" or kind == "manual_color3" or kind == "manual_free" or kind == "manual_half" or kind == "manual_scry_color"
	local needsNum = kind == "manual_num3" or kind == "manual_free" or kind == "manual_half" or kind == "manual_twin"
	local needsDelta = kind == "manual_delta"
	local needsTarget = kind == "manual_target" or kind=="manual_trade"
	local needsRef = kind == "manual_omni_copy" or skill=="A051" or skill=="A147"

	if needsTarget then
		local tw = (w - 44 - 10 * math.max(0, #s.players - 2)) / math.max(1, #s.players - 1)
		local j = 0
		for i, p in ipairs(s.players) do
			if i ~= s.seat then
				local a = K.hit(v, 22 + j * (tw + 10), 156, tw, 110, function() Audio.play("click"); target = i; show("cast") end, 12)
				a.BackgroundColor3 = if target == i then c.active else c.tile
				K.stroke(a, if target == i then c.danger else c.edge, if target == i then 2 else 1)
				text(a, 10, 14, tw - 20, 28, p.name, 16, c.white, "center")
				text(a, 10, 48, tw - 20, 26, p.vp .. "승 · " .. p.count .. "장", 15, c.gold, "center")
				j += 1
			end
		end
	end
	if maxTilePick > 0 or partial then
		local offset = if needsTarget then 132 else 0
		text(v, 22, 146+offset, w - 44, 22, (if skill=="A147" then "남길 기준 패 → 상대에게 건넬 패" elseif skill=="A149" then "첫 패를 기준으로 두 번째 패를 연결합니다" elseif skill=="A051" then "먼저 남길 기준 패, 그다음 반납할 패를 고르세요" elseif needsRef then "기준 타일 1개 + 대상 2개 선택" elseif partial then "반납할 패 선택  ·  "..#chosenTiles.." / "..math.max(0,maxTilePick) else "일반 손패 " .. maxTilePick .. "개 선택"), 13, c.gold)
		local candidates = {}
		for _,id in ipairs(s.hand) do
			if not Rules.isJokerTile(tiles[id]) and (skill~="A057" or table.find(s.lastHit or {},id)) then
				table.insert(candidates,id)
			end
		end
		local large = castMode=="wild" or castMode=="discard" or partial or skill=="A149" or needsTarget or skill=="A051" or skill=="A143"
		local dx,dy = if large then 78 else 58, if large then 94 else 72
		local cols = math.max(1,math.floor((w-58)/dx))
		local handArea = K.scroll(v,22,170+offset,w-44,if large then h-258-offset else 120,math.ceil(#candidates/cols)*dy+4,positions,"castHand")
		if #candidates==0 then text(handArea,0,8,w-48,40,"선택할 수 있는 일반 패가 없어요",16,c.sub,"center") end
		for i,id in ipairs(candidates) do
			local t = tiles[id]
			local isChosen = table.find(chosenTiles,id) ~= nil or refTile==id
			local tile = K.tile(handArea,4+(i-1)%cols*dx,6+math.floor((i-1)/cols)*dy,dx-8,dy-10,t,function()
					if needsRef and not refTile then
						Audio.play("tileSelect")
						refTile = id
						show("cast")
					elseif needsRef and refTile == id then
						Audio.play("tileSelect")
						refTile = nil
						show("cast")
					else
						togglePickTile(id, maxTilePick)
					end
				end, isChosen, refTile == id)
			if (skill=="A051" or skill=="A147" or skill=="A149") and isChosen then
				local first=refTile==id or (skill=="A149" and chosenTiles[1]==id)
				local badge=box(tile,6,dy-32,dx-20,21,if first then c.accent else c.danger,5)
				text(badge,0,0,dx-20,21,if first then "기준" elseif skill=="A149" then "변환" elseif skill=="A147" then "교환" else "반납",14,c.deep,"center")
			end
		end
	end

	-- Number or color, not both: choosing one puts the other back.
	local picked = tiles[chosenTiles[1]]
	local function resetOther(which)
		if kind == "manual_half" and picked then
			if which == "color" then color = picked.c else number = picked.n end
		end
	end

	local ry = 304
	if needsColor then
		local bw = (w - 52) / 4
		for i = 1, 4 do
			btn(v, 22 + (i - 1) * (bw + 4), ry, bw, 40, C.colors[i], if color == i then "primary" else "secondary", function()
				Audio.play("click")
				color = i
				resetOther("number")
				show("cast")
			end, 14)
		end
		ry += 48
	end
	if needsNum then
		local bw = (w - 46) / 13
		for i = 1, 13 do
			btn(v, 22 + (i - 1) * bw, ry, bw - 3, 40, tostring(i), if number == i then "primary" else "secondary", function()
				Audio.play("click")
				number = i
				resetOther("color")
				show("cast")
			end, 14)
		end
		ry += 48
	end
	if needsDelta then
		local opts = if skill=="A124" then {-2,2} else {-1,1}
		local bw = (w - 46) / #opts
		for i, d in ipairs(opts) do
			btn(v, 22 + (i - 1) * bw, ry, bw - 6, 40, (if d > 0 then "+" else "") .. d, if delta == d then "primary" else "secondary", function()
				Audio.play("click")
				delta = d
				show("cast")
			end, 16)
		end
	end

	-- A single converted tile has to end up different, or the use would be wasted.
	local unchanged = false
	if picked and (kind == "manual_half" or kind == "manual_free") then
		unchanged = number == picked.n and color == picked.c
	elseif picked and kind == "manual_color" then
		unchanged = color == picked.c
	end
	local readyCast = (if returning then canPlan() and not s.retryActive else canUseManual()) and (not price or (not s.vaultUsed and me.gold>=price and (castMode~="discard" or #s.hand>1))) and not unchanged and (not needsTarget or target ~= nil)
		and (if partial then #chosenTiles>0 and #chosenTiles<=maxTilePick else maxTilePick == 0 or #chosenTiles == maxTilePick)
		and (not needsRef or refTile ~= nil)

	btn(v, 22, h - 74, 150, 50, "뒤로", "quiet", function() Audio.play("click"); show("skills") end, 16)
	btn(v, 186, h - 74, w - 208, 50, if readyCast and price then price.."G 사용 확정" elseif readyCast and partial then #chosenTiles.."장 반납" elseif readyCast then "능력 사용" else "선택 완료 필요", "ability", if readyCast then function()
		local payload = {}
		if price then
			payload.mode=castMode
			payload.tile=chosenTiles[1]
			if castMode=="polish" then payload.number,payload.color=number,color end
			show(nil)
			send("vault",payload)
		elseif returning then
			send("returnChosen",{tiles=chosenTiles})
			show(nil)
			Audio.play("tilePlace")
		elseif castMode then
			payload.mode = castMode
			payload.tile = chosenTiles[1]
			if castMode == "free" then
				payload.number, payload.color = number, color
			else
				local t = tiles[chosenTiles[1]]
				if number ~= t.n then payload.number = number else payload.color = color end
			end
			show(nil)
			Audio.play("convert")
			send("convert", payload)
		else
			payload.id = skill
			payload.target = target
			payload.tile = chosenTiles[1]
			payload.tiles = chosenTiles
			payload.refTile = refTile
			payload.color = color
			payload.number = number
			payload.delta = delta
			show(nil)
			Audio.play("click")
			send("use", payload)
		end
	end else nil, 17)
end

show = function(which)
	if which then cancelDrag() end
	if popup then popup:Destroy(); popup = nil end
	dialogTimer = nil
	modal = which
	if not which then return end
	popup = K.hit(root, 0, 0, W, H, function() show(nil) end, 0)
	popup.BackgroundColor3 = c.deep
	popup.BackgroundTransparency = 0.17
	local w = math.min(W - 38, 920)
	local h = math.min(H - 36, if port then 820 else 650)
	local v = box(popup, (W - w) / 2, (H - h) / 2, w, h, c.base, 20)
	v.Active = true
	K.stroke(v, c.accent, 1.4, 0.37)
	local title = ({
		mobileMenu = "게임 메뉴",
		closet = "컬렉션   /   외형 전용",
		settings = "환경 설정",
		lab = "관리자 연습실",
		emotes = "감정 표현",
		help = "플레이 방법",
		combos = "콜라보 도감 (" .. #C.combos .. "종)",
		skills = "내 증강체 · 변환권",
		cast = "능력 발동",
		build = "보유 증강체",
		replace = "증강 교체 (상한 " .. C.limit .. "개)",
	})[which] or ""
	text(v, 23, 11, w - 248, 45, title, 23, c.white)
	dialogTimer = text(v, w - 216, 12, 83, 43, "", 19, c.gold, "center")
	btn(v, w - 118, 13, 97, 42, "닫기", "secondary", function() Audio.play("click"); show(nil) end, 16)
	box(v, 22, 65, w - 44, 1, c.edge)
	if which=="mobileMenu" then
		Mobile.menu(v,w,h,s,show,lounge.open,openRecipes,function() show(nil) send("roomLeave") end)
	elseif which == "closet" then
		lounge.closet(v,w,h,s)
	elseif which == "lab" then
		lounge.lab(v,w,h,s)
	elseif which == "emotes" then
		lounge.emotes(v,w,h,s)
	elseif which == "settings" then
		local rows={
			{"배경 음악",Audio.isBgmEnabled(),function() Audio.setBgmEnabled(not Audio.isBgmEnabled()) end},
			{"효과음",Audio.isSfxEnabled(),function() Audio.setSfxEnabled(not Audio.isSfxEnabled()) end},
			{"모션 줄이기",reduceMotion,function() reduceMotion=not reduceMotion end},
		}
		for i,row in ipairs(rows) do
			local y=92+(i-1)*80
			text(v,30,y,w-250,56,row[1],20,c.white)
			btn(v,w-181,y,150,52,if row[2] then "켜짐" else "꺼짐",if row[2] then "rune" else "secondary",function()
				row[3]();render()
			end,16)
		end
		btn(v,24,h-84,w-48,56,"플레이 방법","secondary",function() show("help") end,17)
	elseif which == "help" then
		local area = K.scroll(v, 19, 77, w - 38, h - 94, #tips * 84, positions, "help")
		for i, tip in ipairs(tips) do
			local y = (i - 1) * 84
			text(area, 7, y, 150, 74, tip[1], 16, c.accent)
			text(area, 164, y, w - 230, 74, tip[2], 14, c.sub, nil, "regular", true)
			box(area, 6, y + 80, w - 64, 1, c.edge)
		end
	elseif which == "combos" then
		recipes(v, w, h)
	elseif which == "cast" then
		castView(v, w, h)
	elseif which == "replace" then
		replaceView(v, w, h)
	else
		buildView(v, w, h)
	end
	clock()
end

clock = function()
	if not timer or not s or not s.deadline then return end
	local nowT = workspace:GetServerTimeNow()
	local remaining = math.max(0, s.deadline - nowT)
	local secInt = math.ceil(remaining)
	local duration = if s.phase == "shop" then C.shopSeconds
		elseif s.phase == "draft1" or s.phase == "draft2" or s.phase == "round_draft" then C.draftSeconds
		elseif s.isExtraTurn then C.extraTurnSeconds
		else C.turnSeconds
	local caption = secInt .. "초"
	local tint = if remaining <= 5 then c.danger elseif remaining <= 10 then c.gold else c.accent
	timer.Text = caption
	timer.TextColor3 = tint
	if roundTimer and s.roundDeadline then
		roundTimer.Text = formatMMSS(s.roundDeadline - nowT)
	end
	if dialogTimer then
		dialogTimer.Text = caption
		dialogTimer.TextColor3 = tint
	end
	bar.BackgroundColor3 = tint
	bar.Size = UDim2.fromOffset(math.clamp(remaining / duration, 0, 1) * barWidth, 5)

	local urgent = myTurn() or ((s.phase == "draft1" or s.phase == "draft2" or s.phase == "round_draft" or s.phase == "shop") and me and not me.ready)
	if urgent and secInt >= 1 and secInt <= 5 then
		if lastCountdownSec ~= secInt then
			lastCountdownSec = secInt
			Audio.play("countdown")
		end
	else
		lastCountdownSec = nil
	end
end

render = function()
	cancelDrag()
	feltBox, rackBox, groupRects = nil, nil, {}
	if page then page:Destroy() end
	timer, roundTimer, bar, turnBody = nil, nil, nil, nil
	page = box(root, 0, 0, W, H, nil)
	if not s then
		text(page, 0, H / 2 - 28, W, 55, "RUMMY CHAOS v4.0 · 서버 연결 중", 22, c.accent, "center")
		return
	end
	K.wear = (s.profile and s.profile.wear) or {}
	K.players = s.players
	K.reduced = reduceMotion
	if s.phase~="turn" then scoreRects,chipRefs,tableRect={},{},nil end
	scenery()
	header()
	if s.phase == "lobby" then
		lobby()
	elseif s.phase == "turn" then
		local afterScores = scores()
		layout.tableTop = augmentStrip(afterScores)
		redrawBoard()
		drawPickOverlay()
	else
		market()
	end
	show(modal)
	clock()
	animate = false
end

local function measure()
	local size = backdrop.AbsoluteSize
	local nextLayout = Layout.screen(size.X, size.Y, touch)
	scale.Scale = nextLayout.scale
	if not layout or layout.w ~= nextLayout.w or layout.h ~= nextLayout.h then
		layout = nextLayout
		W, H, P, port, compact = layout.w, layout.h, layout.pad, layout.portrait, layout.compact
		root.Size = UDim2.fromOffset(W, H)
		positions = {hand = if next(recent) then math.huge else 0}
		render()
	end
end

measure()
backdrop:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
if hud then hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(phoneControls) end

remote.OnClientEvent:Connect(function(update)
	local prevPhase = s and s.phase
	if not s or s.session~=update.session then
		lastEventSeq=0
		vfxLayer:ClearAllChildren()
		recentTriggered={}
		shownRecipes={}
		scoreRects={}
		chipRefs={}
	end
	local prevRound = s and s.round
	local prevTurnId = s and s.turnId
	local prevSession = s and s.session
	local prevTurn = myTurn()
	local newStage = not s or prevSession ~= update.session or prevPhase ~= update.phase or prevRound ~= update.round
	local actionDone = newStage or prevTurnId ~= update.turnId
	local nextBoardSig = boardSignature(update.board)
	local boardChanged = (nextBoardSig ~= serverBoardSig)

	local previousTiles = tiles
	local previousHand = s and s.hand
	placement = nil
	if newStage then
		recent, arrival = {}, 0
	elseif update.phase == "turn" then
		for id in pairs(recent) do
			if not table.find(update.hand,id) then recent[id] = nil end
		end
		for _,id in ipairs(update.hand) do
			if not table.find(previousHand,id) then
				arrival += 1
				recent[id] = arrival
				positions.hand = math.huge
			end
		end
	end
	s = update
	me = s.players[s.seat]
	owned, activeCombos, tiles = {}, {}, {}
	for _, id in ipairs(if me then me.build or {} else {}) do owned[id] = true end
	for _, cid in ipairs(if me then me.combos or {} else {}) do activeCombos[cid] = true end
	for _, t in ipairs(s.visible or {}) do tiles[t.id] = t end

	local isMatchPoint = false
	for _, p in ipairs(s.players or {}) do
		if (p.vp or 0) >= targetVP() - 1 and targetVP() >= 2 then
			isMatchPoint = true
			break
		end
	end
	Audio.setPhase(s.phase, isMatchPoint)

	if newStage then
		boardFocus=false
		if modal ~= "help" and modal ~= "combos" then modal = nil end
		positions = {}
		animate = true
		clearDraft()
	elseif s.phase == "turn" then
		-- Swaps and conversions invalidate undo entries keyed to the old tile values.
		-- New draws by themselves leave those entries valid.
		local changed = {}
		for _, id in ipairs(previousHand or {}) do
			local before, after = previousTiles[id], tiles[id]
			if not before or not after or not table.find(s.hand, id) or
				before.n ~= after.n or before.c ~= after.c or before.joker ~= after.joker then
				changed[id] = true
				selected[id] = nil
			end
		end
		if next(changed) then
			saved = {}
			for i = #chosenTiles, 1, -1 do
				if changed[chosenTiles[i]] then table.remove(chosenTiles, i) end
			end
			if changed[refTile] then refTile = nil end
		end
		if modal == "cast" and (if castMode=="return" then not canPlan() or s.pendingReturn==0 else not canUseManual() or (not castMode and s.used[skill])) then
			modal = nil
		end
		-- Reset draft after OUR own turn finishes; otherwise keep off-turn planning alive!
		if prevTurn and actionDone then
			clearDraft(true)
		elseif hasLocalDraft then
			reconcileDraft(s.board, s.hand, boardChanged)
		elseif actionDone or boardChanged then
			clearDraft(true)
		end
	end
	serverBoardSig = nextBoardSig
	if s.suggested and s.hints and myTurn() and not hasLocalDraft and not next(selected) and not actionDone then
		remember()
		draft = Rules.copyBoard(s.suggested)
		hasLocalDraft = true
		note = "추천 초안  ·  직접 수정하거나 제출하세요"
	end

	if s.error then
		Audio.play("error")
		note = s.error
	end

	render()

	local nowMyTurn = myTurn()
	if nowMyTurn and (not prevTurn or actionDone) and not wasMyTurn then
		Audio.play("turnStart")
	end
	wasMyTurn = nowMyTurn

	processEvents(s.events)
end)

reactions.OnClientEvent:Connect(function(session,seat,id)
	if not s or session~=s.session then return end
	local rect=if s.phase=="turn" then scoreRects[seat] else nil
	if not rect then
		local sw=(W-P*2)/4
		rect={x=P+(seat-1)*sw,y=60,w=sw,h=80}
	end
	lounge.bubble(vfxLayer,rect,seat,id,reduceMotion)
end)

Input.InputBegan:Connect(function(input, processed)
	if processed or not s or Input:GetFocusedTextBox() then return end
	local key = input.KeyCode
	if key==Enum.KeyCode.E and not modal and not s.pendingDrawPick then show("emotes")
	elseif key == Enum.KeyCode.Escape then
		if modal then Audio.play("click"); show(nil)
		elseif canPlan() then selected = {}; refresh() end
	elseif s.phase == "turn" and me and not modal then
		if key == Enum.KeyCode.Z then undo()
		elseif key == Enum.KeyCode.G then move(0)
		elseif key == Enum.KeyCode.X then splitOrPeel()
		elseif key == Enum.KeyCode.R then move(-1)
		elseif key == Enum.KeyCode.A then Audio.play("click"); show("skills")
		elseif key == Enum.KeyCode.P and myTurn() and not s.pendingDrawPick then
			Audio.play(if s.retryActive then "click" else "draw")
			send(if s.retryActive then "endRetry" else "draw")
		elseif key == Enum.KeyCode.Return and myTurn() then submit() end
	end
end)

RunService.Heartbeat:Connect(clock)
remote:FireServer({ op = "hello" })
