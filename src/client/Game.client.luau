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

-- Phones: switch off every core widget (chat, players, backpack, emotes, captures).
-- Roblox keeps only its own logo button, and nothing of ours is placed under it.
-- Chat can come back while it is still loading, so ask again a few times.
local function quietChrome()
	pcall(function()
		local starter = game:GetService("StarterGui")
		if touch then
			starter:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
			starter:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
		end
		starter:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
end
quietChrome()
if touch then
	for _, delay in ipairs({ 1, 3, 8 }) do task.delay(delay, quietChrome) end
end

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
task.spawn(Art.preload)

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
-- Phones draw right up to the top edge. Only camera cutouts and the home bar are avoided.
gui.ClipToDeviceSafeArea = false
gui.ScreenInsets = if touch then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.CoreUISafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 3
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

-- An invisible probe of the free part of the system row. Its left edge tells
-- how much of the top-left corner the Roblox button occupies on this device.
local probe
if touch then
	local top = Instance.new("ScreenGui")
	top.Name = "ChaosTopbarProbe"
	top.ResetOnSpawn = false
	top.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	top.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	top.DisplayOrder = 2
	probe = box(top, 0, 0, 1, 1, nil)
	probe.Name = "TopbarProbe"
	probe.Size = UDim2.fromScale(1, 1)
	probe.Active = false
	top.Parent = gui.Parent
end

local backdrop = box(gui, 0, 0, 1, 1, c.bg)
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundTransparency = 1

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
local timer, roundTimer, bar, barWidth, dialogTimer, timerBase
local eatArmed = false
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
	eatArmed = false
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
					refresh("조합을 두 묶음으로 쪼갰어요")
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
	moveIds(selList, 0, nil, "타일을 따로 떼어놓았어요 (드래그해서 붙이기)")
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
			local mini = K.tile(ghost, (i - 1) * 15, (showMax - i) * 3, 52, 66, t, nil, true, false, false)
			mini.Active = false
			mini.ZIndex = 46 + i
			for _, d in ipairs(mini:GetDescendants()) do
				if d:IsA("GuiObject") then d.Active = false end
			end
		end
	end
	if #ps.ids > 1 then
		local badge = K.tag(ghost, showMax * 14 + 20, -10, 54, 26, #ps.ids .. "장", c.leaf, 15)
		badge.Active = false
		badge.ZIndex = 52
	end
	local hl = box(dragLayer, 0, 0, 10, 10, nil, 12)
	hl.Visible = false
	hl.Active = false
	hl.ZIndex = 44
	local bloom = K.halo(hl, 120, 120, c.accent, 0.05)
	if bloom then bloom.Size = UDim2.new(1, 14, 1, 14) end

	local pill = box(dragLayer, 0, 0, 126, 26, c.deep, 13)
	pill.Visible = false
	pill.Active = false
	pill.ZIndex = 54
	if not K.dress(pill, "chip", 126, 26, 1, K.rich(c.accent)) then K.stroke(pill, c.accent, 1.5, 0.1) end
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
	local tint = if not hit.allowed then c.danger elseif hit.kind == "group" then c.accent elseif hit.kind == "rack" then c.emerald else hex("E6B974")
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
		moveIds(ps.ids, hit.idx, hit.insertIdx, "조합에 붙였어요")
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
	if ev.jackpot then return "777" end
	if ev.kind == "attack" then
		return (if ev.duplicate then "중복패 +" else "+") .. tostring(ev.amount or 0) .. "장"
	elseif ev.kind == "block" then
		return if ev.name then ev.name else "방어"
	elseif ev.kind == "reflect" then
		return "반사 +" .. tostring(ev.amount or 0)
	elseif ev.kind == "gold" then
		return "+" .. tostring(ev.amount or 0) .. "G"
	elseif ev.kind == "joker" then
		return "조커 +" .. tostring(ev.count or 1)
	elseif ev.kind == "extra" then
		return "추가 턴"
	elseif ev.kind == "convert" then
		return "변환"
	elseif ev.kind == "rulebreak" then
		return "특수 규칙"
	elseif ev.kind == "collab_unlock" then
		return "콜라보"
	end
	return nil
end

local function eventTint(ev)
	if ev.isCollab or ev.kind == "collab_unlock" then
		return if (ev.tier or 0) >= 4 then K.grades[4] else c.purple
	elseif ev.kind == "attack" then
		return c.mark
	elseif ev.kind == "gold" then
		return c.gold
	elseif ev.kind == "block" or ev.kind == "reflect" then
		return c.blue
	elseif ev.kind == "convert" then
		return c.emerald
	elseif ev.kind == "rulebreak" then
		return hex("C79BDA")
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
	local isBig = Vfx.isShow(ev)

	if ev.source and (ev.seat == s.seat or ev.from == s.seat) then
		recentTriggered[ev.source] = os.clock() + 2.2
	end

	if ev.kind == "match_win" or ev.kind == "round_win" then
		Audio.play("victory")
		if ev.seat == s.seat or ev.kind == "match_win" then
			Vfx.confetti(vfxLayer, W, H, if ev.kind == "match_win" then 64 else 40, reduceMotion)
		end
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
		Vfx.showActivation(vfxLayer, W, H, ev, cardDef, who, reduceMotion, tableRect)
		if ev.kind == "attack" then
			screenFlash(c.mark, false)
		elseif ev.kind == "reflect" then
			screenFlash(c.blue, false)
		end
	end

	if ev.kind == "theft" and ev.to and scoreRects[ev.to] and scoreRects[ev.seat] then
		Vfx.attackBeam(vfxLayer, scoreRects[ev.to], scoreRects[ev.seat], c.emerald, reduceMotion)
		Vfx.playerBurst(vfxLayer, W, scoreRects[ev.to], "손기술", c.accent, reduceMotion)
	elseif ev.kind == "attack" and ev.from and ev.seat and scoreRects[ev.from] and scoreRects[ev.seat] then
		Vfx.attackBeam(vfxLayer, scoreRects[ev.from], scoreRects[ev.seat], c.mark, reduceMotion)
	elseif ev.kind == "reflect" and ev.seat and ev.to and scoreRects[ev.seat] and scoreRects[ev.to] then
		Vfx.attackBeam(vfxLayer, scoreRects[ev.seat], scoreRects[ev.to], c.blue, reduceMotion)
	end

	Vfx.playCategoryFx(vfxLayer, W, H, ev, scoreRects, tableRect, reduceMotion)

	local label = eventBurstLabel(ev)
	if label and ev.seat and scoreRects[ev.seat] then
		Vfx.playerBurst(vfxLayer, W, scoreRects[ev.seat], label, tint, reduceMotion)
	end

	if ev.source and chipRefs[ev.source] and (ev.seat == s.seat or ev.from == s.seat) then
		Vfx.pulseChip(chipRefs[ev.source], tint, reduceMotion)
	end
end

-- A multi-target attack can emit several events in one snapshot. Reserve a single
-- headline for the strongest recipe, then play damage and defense per seat.
local shownRecipes = {}
-- Returns whether a full-screen show was staged, so that nothing else shouts over it,
-- and the line under the name plates that are about to appear.
local function processEvents(newEvents)
	if not newEvents then
		return false, 0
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
	local staged, plates = best ~= nil, 0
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
		if not ev.isCollab then
			if Vfx.isShow(ev) then staged = true elseif ev.source then plates += 1 end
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
	return staged, Vfx.underPlates(plates, tableRect)
end

-- Shade the whole glass, also the strips beside the notch and the home bar.
local function dimScreen(parent, fade)
	local shade = box(parent, -W, -H, W * 3, H * 3, c.deep)
	shade.Name = "Shade"
	shade.ZIndex = 0
	shade.Active = false
	shade.BackgroundTransparency = fade
end

local function formatMMSS(sec)
	sec = math.max(0, math.ceil(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function drawHeader(page,W,P,port)
	local inner = W - P * 2
	if s.phase == "lobby" then
		-- The list of rooms already has the large sign.
		if not s.rooms then K.logo(page, P, 9) end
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

	local bw = if port then 55 else 84
	local bx = W - P - bw * 5 - 24
	btn(page,bx,11,bw,42,if s.seat==0 then "나가기" else "표현","quiet",function() if s.seat==0 then send("roomLeave") else show("emotes") end end,14)
	btn(page,bx+bw+6,11,bw,42,"꾸미기","quiet",function() lounge.open(s) end,13)
	btn(page,bx+(bw+6)*2,11,bw,42,"설정","quiet",function() show("settings") end,13)
	btn(page,bx+(bw+6)*3,11,bw,42,"도감","quiet",function() openRecipes() end,13)
	btn(page,bx+(bw+6)*4,11,bw,42,if s.lab then "관리자" else "규칙",if s.lab then "secondary" else "quiet",function()
		show(if s.lab then "lab" else "help")
	end,13)
	barWidth = inner
	box(page, P, 62, inner, 5, c.tile, 3)
	bar = box(page, P, 62, inner, 5, c.accent, 3)
end

local function selectSeat(i) send("target", { target = i }) end

local function phaseTitle()
	if s.phase == "draft1" or s.phase == "draft2" or s.phase == "round_draft" then return "증강 고르기" end
	if s.phase == "shop" then return "상점 시간" end
	if s.phase == "over" then return "경기 종료" end
	if s.pendingDrawPick then return "패 고르기" end
	if myTurn() then return if s.isExtraTurn then "추가 턴" else "내 차례" end
	local active = s.players[s.active]
	return if active then active.name else ""
end

local function phoneHeader()
	local lobbyRow = s.phase == "lobby"
	local actions
	if lobbyRow then
		local function toggle(icon, label, on, set)
			return { art = icon, label = label .. (if on then " 켬" else " 끔"), style = if on then "secondary" else "quiet", fn = function()
				set(not on)
				render()
			end }
		end
		actions = {
			toggle(66, "음악", Audio.isBgmEnabled(), Audio.setBgmEnabled),
			toggle(67, "소리", Audio.isSfxEnabled(), Audio.setSfxEnabled),
			{ art = 68, label = "하는 법", style = "secondary", fn = function() show("help") end },
		}
	else
		actions = {
			if s.seat == 0
				then { art = 30, label = "나가기", style = "red", fn = function() send("roomLeave") end }
				elseif s.phase == "turn" then { art = function(p, x, y, d) return K.sticker(p, 9, x, y, d) end, label = "표현", style = "secondary", fn = function() show("emotes") end }
				else { art = 39, label = "도감", style = "secondary", fn = function() openRecipes() end },
			{ art = K.bars, label = "메뉴", style = "secondary", fn = function() show("mobileMenu") end },
		}
	end
	local refs = Mobile.header(page, s, layout, {
		title = phaseTitle(),
		sub = if (s.round or 0) > 0 then "판 " .. s.round else "시작 전",
		mine = myTurn(),
		lobby = lobbyRow,
		target = targetVP(),
		rects = scoreRects,
		actions = actions,
		selectSeat = selectSeat,
		inspect = openBuild,
	})
	if refs then
		timer, bar, barWidth = refs.timer, refs.bar, refs.width
		roundTimer = if s.phase == "turn" then refs.sub else nil
	end
	layout.top = layout.row + 2
end

local function header()
	if touch then
		phoneHeader()
	else
		if s.phase ~= "lobby" then
			box(page, -W, 0, W * 3, 68, c.deep).BackgroundTransparency = 0.45
		end
		drawHeader(page,W,P,port)
		layout.top = 80
	end
	timerBase = timer and timer.TextSize
end

local function scores()
	if touch then
		-- Landscape already shows the seats inside the top row.
		if not port or boardFocus then return layout.top + 2 end
		return Mobile.scores(page,s,P,layout.top+3,W-P*2,82,targetVP(),scoreRects,selectSeat,openBuild)
	end
	scoreRects = {}
	local columns = if port then 2 else #s.players
	local sw = (W - 2 * P - (columns - 1) * 12) / columns
	local h = if compact then 76 else 88
	for i in ipairs(s.players) do
		local x = P + ((i - 1) % columns) * (sw + 12)
		local y = 74 + math.floor((i - 1) / columns) * (h + 8)
		scoreRects[i] = Mobile.seat(page, s, i, x, y, sw, h, targetVP(), selectSeat, openBuild)
	end
	return 74 + math.ceil(#s.players / columns) * (h + 8) + 2
end

-- Tinted glass chip. A ready one glows softly, one that just fired blazes.
local function dressChip(chip, w, h, tint, hot, ready)
	if K.dress(chip, "chip", w, h, 1, K.rich(if hot then c.accent elseif ready then tint else tint:Lerp(c.edge, 0.45))) then
		if hot then K.halo(chip, w, h, c.accent) elseif ready then K.halo(chip, w, h, tint, 0.55) end
		return
	end
	chip.BackgroundColor3 = if hot then c.accent:Lerp(c.bg, 0.35) elseif ready then tint:Lerp(c.bg, 0.55) else c.tile
	chip.BackgroundTransparency = if hot then 0 else 0.12
	K.stroke(chip, if hot then c.accent else tint, if hot then 2.6 elseif ready then 2 else 1.1, if hot or ready then 0 else 0.35)
end

local function augmentStrip(topY)
	chipRefs = {}
	if not me or (touch and (boardFocus or not port)) then return topY end
	local ids = table.clone(me.build or {})
	if me.tempAugment then table.insert(ids, me.tempAugment) end
	if me.stolen then table.insert(ids,1,me.stolen) end
	local comboIds = me.combos or {}
	if #ids == 0 and #comboIds == 0 then return topY end
	local h = if touch then 55 else 34
	local w = W - P * 2
	local strip = K.well(page, P, topY, w, h)
	text(strip, 10, 0, 58, h, "내 증강", if touch then 15 else 12, c.sub, "left", "bold")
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
			local side = if touch then 38 else 24
			local cw = math.min(212, math.max(86,(utf8.len(cdef.name) or 6)*(if touch then 16 else 14)+side+16))
			local chip = K.hit(viewport, x, 4, cw, h - 8, function()
				openRecipes()
			end, 7)
			local tint = if cdef.tier >= 3 then K.grades[4] else c.purple
			dressChip(chip, cw, h - 8, tint, hot, true)
			K.emblem(chip, 4, (h - 8 - side) / 2, side, cdef, tint)
			text(chip, side + 5, 0, cw - side - 11, h - 8, cdef.name, if touch then 15 else 13, c.white, "center", "bold")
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
			local cw = math.clamp((utf8.len(label) or 6)*(if touch then 15 else 13)+(if touch then 51 else 38),78,if touch then 230 else 166)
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
			dressChip(chip, cw, h - 8, accent, hot, isUsable)
			local side=if touch then 38 else 22
			K.emblem(chip,3,(h-8-side)/2,side,def,accent)
			text(chip, side+3, 0, cw - side - 6, h - 8, label, if touch then 15 else 13, if hot or isUsable then c.white else accent, "center", "bold")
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

-- The scenery lives in the full-bleed layer, behind notches and the home bar.
-- It is rebuilt only when the kind of screen changes, so its motion never restarts.
local panorama, panoramaKey
local function scenery()
	local landscape = s.phase == "lobby"
	local key = (if landscape then "lobby" else "play") .. tostring(port) .. tostring(reduceMotion)
	if panorama and panorama.Parent and panoramaKey == key then return end
	if panorama then panorama:Destroy() end
	panoramaKey = key
	if not landscape then
		panorama = K.sky(wash, reduceMotion)
		panorama.Name = "Panorama"
		return
	end
	local canvas = K.sky(wash, true)
	panorama = canvas
	canvas.Name = "Panorama"
	local img = Art.rooftop(canvas, 0, 0, 1, 1)
	if not img then return end
	img.Size = UDim2.fromScale(1, if port then 0.62 else 1)
	img.ZIndex = 2
	if port then
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.62, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = img
	else
		local shade = box(canvas, 0, 0, 1, 1, hex("06080D"))
		shade.Size = UDim2.fromScale(1, 1)
		shade.ZIndex = 3
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.34, 0.25),
			NumberSequenceKeypoint.new(0.6, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = shade
	end
end

local createHints = false
local function gameLogo(x, y, w, size)
	local mw = math.min(w * 0.86, size * 3.9)
	local mark = Art.wordmark(page, x - 6, y + 2, mw)
	if mark then
		if animate and not reduceMotion then K.arrive(mark, 26, 0.05) end
		return
	end
	for i, word in ipairs({ "RUMMY", "CHAOS" }) do
		local ink = text(page, x + (i - 1) * size * 0.22, y + (i - 1) * size * 0.86, w, size * 1.25, word, size, if i == 1 then c.white else c.accent, "left", "display")
		K.outline(ink, c.deep, math.max(5, size * 0.085))
		if animate and not reduceMotion then K.arrive(ink, 26, 0.07 * i) end
	end
end

-- One tap: enter the fullest open room, or open a new one.
local function quickPlay()
	local best
	for _, r in ipairs(s.rooms or {}) do
		if not r.playing and r.count < C.seats and (not best or r.count > best.count) then best = r end
	end
	Audio.play("click")
	if best then
		send("roomJoin", { id = best.id, watch = false })
	else
		send("roomCreate", { hints = createHints })
	end
end

local function roomList(x, y, w, h)
	local dock = K.panel(page, x, y, w, h, nil, nil, 18)
	K.outline(K.fit(text(dock, 18, 7, w - 36, 34, s.error or ("열린 방  " .. #s.rooms), 21, c.white, "left", "display"), 12), c.deep, 2)
	local list = K.scroll(dock, 12, 46, w - 24, h - 56, #s.rooms * 72, positions, "rooms")
	if #s.rooms == 0 then
		K.fit(text(list, 4, 0, w - 36, math.min(70, h - 60), "아직 열린 방이 없어요. 바로 플레이를 누르면 방이 생겨요.", 17, c.sub, "center", "bold", true), 11)
	end
	for i, r in ipairs(s.rooms) do
		local iw = w - 36
		local row = K.well(list, 0, (i - 1) * 72, iw, 65)
		local full = not r.playing and r.count >= C.seats
		K.fit(text(row, 14, 5, iw - 150, 29, r.host .. "의 방", 18, c.white), 11)
		K.fit(text(row, 14, 33, iw - 150, 24, r.count .. "/4명  ·  " .. (if r.testMode then "2점" else "3점") .. (if r.hints then "  ·  추천 켬" else ""), 15, if r.hints then c.accent else c.sub), 10)
		btn(row, iw - 126, 6, 118, 53, if full then "꽉 찼어요" elseif r.playing then "관전" else "입장", if r.playing then "secondary" else "go", if full then nil else function()
			send("roomJoin", { id = r.id, watch = r.playing })
		end, 20)
	end
end

local function waitingRoom(x, y, w, h)
	local dock = K.panel(page, x, y, w, h, nil, nil, 18)
	K.outline(K.fit(text(dock, 18, 9, w - 156, 38, "대기실  " .. s.count .. "/4", 24, c.white, "left", "display"), 13), c.deep, 2)
	btn(dock, w - 128, 8, 116, 44, "방 나가기", "red", function() send("roomLeave") end, 16)
	local host = s.seat == 1
	local step = (w - 24 + 8) / 2
	local sh = math.clamp((h - 56 - 128) / 2 - 8, 48, 84)
	for i = 1, C.seats do
		local p = s.players[i]
		local yes = i <= s.count
		local card = box(dock, 12 + ((i - 1) % 2) * step, 60 + math.floor((i - 1) / 2) * (sh + 8), step - 8, sh, c.deep, 14)
		if not K.dress(card, if not yes then "well" elseif i == s.seat then "seat_mine" else "seat", step - 8, sh) then
			card.BackgroundTransparency = if yes then 0.2 else 0.62
		end
		if yes then
			local d = math.min(sh - 12, 54)
			K.badge(card, 8, (sh - d) / 2, d, Wardrobe.style(p.wear and p.wear.aura))
			K.fit(text(card, d + 17, sh / 2 - 23, step - d - 32, 24, p.name, 17, c.white), 11)
			text(card, d + 17, sh / 2 + 1, step - d - 32, 20, if i == 1 then "방장" elseif i == s.seat then "나" else "참가 완료", 14, c.accent)
		else
			K.fit(text(card, 8, 0, step - 24, sh, "친구를 기다려요", 16, c.sub, "center"), 11)
		end
	end
	local by = h - 122
	local hw = (w - 32) / 2
	btn(dock, 12, by, hw, 46, if s.hints then "추천 조합  켬" else "추천 조합  끔", if s.hints then "rune" else "secondary", if host then function()
		send("setHints", { hints = not s.hints })
	end else nil, 17)
	btn(dock, 20 + hw, by, hw, 46, if s.testMode then "2점 먼저 내기" else "3점 먼저 내기", "secondary", if host then function()
		send("setMode", { testMode = not s.testMode })
	end else nil, 17)
	local able = host and s.count >= 2
	local start = btn(dock, 12, h - 70, w - 24, 60, if s.count < 2 then "친구를 기다리는 중" elseif able then s.count .. "명이서 시작" else "방장이 곧 시작해요", "go", if able then function()
		send("start", { size = s.count })
	end else nil, 25)
	if able then K.pulse(start, 1.014, 1.3) end
end

local function lobby()
	local admin = s.profile and s.profile.admin
	local nav = {
		{ 45, "꾸미기", "secondary", function() lounge.open(s) end },
		{ function(p, x, y, d) return K.sticker(p, 1, x, y, d) end, "감정 표현", "secondary", function() show("emotes") end },
		{ 39, "콜라보 도감", "secondary", function() openRecipes() end },
	}
	if admin then table.insert(nav, { 35, "관리자 연습실", "secondary", function() show("lab") end }) end
	local function playKeys(x, y, w)
		local play = btn(page, x, y, w, 88, "바로 플레이", "go", quickPlay, 38)
		K.pulse(play, 1.014, 1.3)
		local hw = (w - 8) / 2
		btn(page, x, y + 98, hw, 54, "방 만들기", "primary", function() send("roomCreate", { hints = createHints }) end, 20)
		btn(page, x + hw + 8, y + 98, hw, 54, if createHints then "추천 조합  켬" else "추천 조합  끔", if createHints then "rune" else "secondary", function()
			createHints = not createHints
			render()
		end, 18)
		return y + 162
	end
	local w = W - P * 2
	if port then
		local navH = 84
		local navY = H - navH - 10
		local nw = (w - (#nav - 1) * 8) / #nav
		for i, n in ipairs(nav) do
			K.iconButton(page, P + (i - 1) * (nw + 8), navY, nw, navH, n[1], n[2], n[3], n[4], 16)
		end
		local block = if s.rooms then 162 + 190 else 362
		local top = navY - 14 - block
		local size = math.min(122, W * 0.165)
		gameLogo(P + 14, top - size * 1.95 - 10, w, size)
		if s.rooms then
			roomList(P, playKeys(P, top, w), w, 190)
		else
			waitingRoom(P, top, w, 362)
		end
		return
	end
	-- The cat and the moon fill the right half of the picture. Controls stay left.
	local top = layout.top + 2
	local lw = math.clamp(math.floor(W * 0.42), 420, 540)
	local navW = math.min(140, (W - 2 * P - lw - 12) / #nav - 8)
	for i, n in ipairs(nav) do
		K.iconButton(page, W - P - (#nav - i + 1) * (navW + 8) + 8, H - 94, navW, 84, n[1], n[2], n[3], n[4], 16)
	end
	if s.rooms then
		local size = if H < 640 then 62 else 92
		gameLogo(P + 8, top, lw + 160, size)
		local y = playKeys(P, top + size * 1.95 + 8, lw)
		roomList(P, y, lw, H - 10 - y)
	else
		waitingRoom(P, top, lw, H - top - 10)
	end
end

local function drawRail(parent, x, y, w, h)
	local active = myTurn()
	local card = K.panel(parent, x, y, w, h)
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

-- Finished groups that already had their little celebration.
local melds = {}

local function drawFelt(parent, x, y, w, h, check, selection)
	local active = myTurn()
	local planning = canPlan()
	local v = box(parent, x, y, w, h, c.felt, 19)
	feltBox = v
	tableRect = { x = x, y = y, w = w, h = h }
	groupRects = {}
	local felt=Wardrobe.style(K.wear.felt)
	-- Cloth in the chosen colour, a lamp above the middle, then the walnut and brass rail.
	K.grad(v,hex(felt.felt):Lerp(hex(felt.foil),0.10),hex(felt.felt):Lerp(hex(felt.shadow),0.6),90)
	local lamp=K.part(v,"glow",w*0.05,-h*0.12,w*0.9,h*1.2,hex(felt.felt):Lerp(hex(felt.foil),0.5),0.5)
	if lamp then
		local round=math.min(h*0.82,w*0.6,430)
		K.part(v,"sigil",(w-round)/2,h*0.54-round/2,round,round,hex(felt.foil),0.88)
		K.part(v,"table",-4,-4,w+8,h+8)
	else
		K.stroke(v,hex(felt.foil),2,0.3)
	end
	Art.corners(v,felt,w,h)
	local diameter = math.min(156,h*0.54)
	local crest = Art.icon(v,felt.icon,(w-diameter)*0.5,h*0.54-diameter/2,diameter)
	if crest then
		crest.ImageTransparency = 0.82
	else
		K.motif(v,felt,w/2,h*0.54,diameter,hex(felt.foil),0.89)
	end
	local status
	if not active then
		if check.count > 0 and check.valid then
			status = "준비 완료 · 내 차례에 바로 낼 수 있어요"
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
	if not planning or #draft==0 then text(v, 28, 12, 150, 31, if active then "공용 테이블" else "테이블 (구상 중)", 17, c.white) end
	if touch then
		if selection>0 then
			status=selection.."장 골랐어요"
		elseif check.count==0 then
			status=if me then "패를 끌어다 놓으세요" else "관전 중"
		end
		if port then
			btn(v,w-116,11,98,40,if boardFocus then "원래대로" else "확대","quiet",function()
				boardFocus=not boardFocus
				render()
			end,16)
		end
	end
	local startX = if touch then 132 else 174
	if planning and #draft > 0 then
		btn(v,18,if touch then 11 else 9,if touch then 108 else 146,if touch then 40 else 38,if placement then "취소" elseif selection>0 then "끼워 넣기" else "나누기","secondary",function()
			placement = if placement then nil elseif selection>0 then "insert" else "cut"
			redrawBoard()
		end,16)
	end
	if active and planning and s.hints and not hasLocalDraft and selection==0 and not placement then
		btn(v,startX,if touch then 11 else 9,120,if touch then 40 else 38,"추천 조합","rune",function() send("suggest") end,16)
		startX += 128
	end
	if touch and #draft == 0 and note == "" then status = "" end
	local hint = text(v, startX, 13, w - startX - (if touch and port then 124 else 28), 34, if placement then "기준 타일을 탭하세요  ·  왼쪽에서 "..(if placement=="cut" then "나누기" else "넣기") elseif note ~= "" then note else status, if touch then 17 else 14, if note ~= "" then c.accent else accent:Lerp(c.white,0.35), if touch then "center" else "right")
	K.outline(K.fit(hint, 11), hex(felt.shadow), 1.6)
	local usable = w - 35
	local preferred=if touch then (if boardFocus then 88 elseif port then 70 else 72) elseif compact then 46 elseif port then 51 else 54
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
		melds = {}
		local message=if not me then "첫 조합을 기다리고 있어요" elseif touch and selection>0 then "여기를 톡 누르면 새 묶음이 돼요" elseif touch then "손패를 끌어다 여기에 놓으세요" elseif active then "손패를 여기로 끌어 놓으세요" else "내 손패를 끌어와 미리 구상해 보세요"
		-- Show the two legal shapes with real tiles. A picture beats the rule text.
		local demo = me ~= nil and h >= 230
		local ty = if demo then (h - 59) * 0.5 - 74 else (h - 90) * 0.5
		K.outline(K.fit(text(area, 10, ty, w - 42, 34, message, if touch then 23 else 19, if selection>0 then c.accent else c.white, "center", "display"), 13), hex(felt.shadow), 2.5)
		if demo then
			local tw, gap = 42, 46
			local pair = w - 42 >= 560
			for k, sample in ipairs({
				{ "같은 색 이어지는 수", { { 5, 2 }, { 6, 2 }, { 7, 2 } } },
				{ "같은 수 다른 색", { { 9, 1 }, { 9, 2 }, { 9, 4 } } },
			}) do
				local cx = (w - 22) * (if pair then (if k == 1 then 0.33 else 0.67) else (if k == 1 then 0.27 else 0.73))
				for j, n in ipairs(sample[2]) do
					local tile = K.tile(area, cx - gap * 1.5 + (j - 1) * gap, ty + 50, tw, 54, { n = n[1], c = n[2] })
					tile.Name = "Sample"
				end
				K.outline(K.fit(text(area, cx - 112, ty + 110, 224, 26, sample[1], 16, c.white, "center", "bold"), 11), hex(felt.shadow), 1.8)
			end
		end
		return
	end
	local fresh = {}
	for i, g in ipairs(draft) do
		local pos = pack[i]
		local state = check.states[i]
		if state == "new" then
			local key = table.concat(g.ids, "-")
			fresh[key] = true
			if not melds[key] then
				Audio.play("meld")
				Vfx.seal(vfxLayer, x + 12 + (4 + pos.x) * zoom, y + 52 + (8 + pos.y) * zoom, pos.w * zoom, pos.h * zoom, c.accent, reduceMotion)
			end
		end
		local staging = (state == "error" and #g.ids <= 2)
		local invalidBig = (state == "error" and #g.ids >= 3)
		local tint = if invalidBig then c.danger elseif staging then hex("E6B974") elseif g.ruleId then c.purple elseif state == "new" then c.accent else c.white
		local bgCol = if invalidBig then c.red elseif staging then hex("402D14") elseif g.ruleId then hex("2D2240") elseif state == "new" then hex("3B331C") else c.deep
		local group = box(area, 4 + pos.x, 8 + pos.y, pos.w, pos.h, bgCol, 12)
		if K.dress(group, if state == "base" then "well" else "chip", pos.w, pos.h, 1, if state == "base" then nil else tint) then
			if state == "new" then K.halo(group, pos.w, pos.h, tint, 0.1) end
		else
			group.BackgroundTransparency = if state == "base" then 0.55 else 0.25
			K.stroke(group, tint, if state == "base" then 1.5 else 3, if state == "base" then 0.55 else 0)
		end

		-- Whole-group drag grip handle (⋮⋮) on left edge
		if touch then group.Active=true end
		local gripWidth=if touch then 32 else 14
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

		local mark, shade
		if g.ruleId then mark, shade = g.ruleId, c.plum
		elseif staging then mark, shade = "작업 중", c.amber
		elseif invalidBig then mark, shade = "조합 확인", c.flag
		elseif state == "new" then mark, shade = "완성", c.leaf end
		if mark then K.tag(group, 13, -11, if utf8.len(mark) > 3 then 66 else 48, 20, mark, shade, 12).ZIndex = 8 end

		local side=if touch then 40 else 36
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
			K.dress(add, if selection > 0 then "btn_primary" else "well", side, pos.h - 14, 1)
			local colorPlus = if selection > 0 then c.night elseif invalidBig then c.danger elseif staging then hex("E6B974") else c.sub
			local d=if touch then 23 else 16
			box(add,(side-d)/2,(pos.h-17)/2,d,3,colorPlus,2)
			box(add,(side-3)/2,(pos.h-14-d)/2,3,d,colorPlus,2)
		else
			text(group, sx, 0, 36, pos.h, #g.ids .. "장", 12, c.dim, "center")
		end
	end
	melds = fresh
end

local startCast
local function rack(parent, x, y, w, h, check, selection)
	local v = K.panel(parent, x, y, w, h, nil, nil, 18)
	rackBox = v
	local hand = Layout.order(s.hand or {}, check.placed, tiles, byNumber, recent)
	local title = if not me then "관전 중" else "내 손패 " .. #hand .. "장"
	K.outline(text(v, 16, 6, 145, 34, title, if touch then 20 else 18, c.white, "left", "display"), c.deep, 2)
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
	if not touch and (s.pendingReturn or 0)>0 then
		btn(v,145,2,128,40,"선택 반납 "..s.pendingReturn,"primary",if canPlan() and not s.retryActive and #s.hand>1 then function() startCast(nil,"return") end else nil,16)
		infoX = 282
	end
	if s.jackpotChance and not next(recent) and selection==0 then extraInfo = "잭팟 "..s.jackpotChance.."%  ·  "..extraInfo end
	if not touch then
		text(v,infoX,5,math.max(0,w-infoX-248-(if #hand>12 then 140 else 0)),34,extraInfo,13,c.accent)
	end
	local sw = if touch then 78 elseif port then 96 else 108
	for j, mode in ipairs({ "색상순", "숫자순" }) do
		local chosenMode = (j == 2) == byNumber and not next(recent)
		local tab = K.hit(v, w - 16 - (3 - j) * (sw + 5), if touch then 5 else 6, sw, if touch then 40 else 31, function()
			Audio.play("click")
			recent, arrival = {}, 0
			byNumber = j == 2
			positions.hand = 0
			refresh()
		end, 8)
		tab.Name = "Sort "..j
		tab.BackgroundColor3 = if chosenMode then c.accent else c.deep
		tab.BackgroundTransparency = if chosenMode then 0 else 0.55
		K.dress(tab, if chosenMode then "btn_primary" else "well", sw, if touch then 40 else 31, 1)
		text(tab, 0, 0, sw, if touch then 36 else 28, mode, if touch then 16 else 14, if chosenMode then c.night else c.sub, "center")
	end
	local head = if touch then 50 else 44
	local maxHeight = h - head
	local rows = if port then 2 else 1
	local gap = if touch then 6 else 12
	local th = math.min(if touch then 96 else 89, math.floor(maxHeight / rows) - 10)
	local tw = math.floor(th * 0.79)
	if touch then
		-- Portrait fits seven across. A long hand first gets slimmer
		-- tiles, then pages, so all tiles stay visible as long as possible.
		local across = if port then math.clamp(math.ceil(#hand / 2), 7, 9) else math.clamp(#hand, 10, 18)
		tw = math.min(tw, math.floor((w - 22) / across) - gap)
	end
	local step = tw + gap
	local columns = math.max(1, math.floor((w - 22 + gap) / step))
	local stride = th + 10
	local capacity=columns*rows
	local pages=math.max(1,math.ceil(#hand/capacity))
	local current=math.clamp(positions.hand or 1,1,pages)
	positions.hand=current
	if pages>1 then
		local px=w-16-2*(sw+5)-136
		local py=if touch then 5 else 2
		btn(v,px,py,44,40,"◀","secondary",if current>1 then function() positions.hand=current-1 redrawBoard() end else nil,16)
		text(v,px+44,py,44,40,current.."/"..pages,14,c.white,"center")
		btn(v,px+88,py,44,40,"▶","secondary",if current<pages then function() positions.hand=current+1 redrawBoard() end else nil,16)
	end
	local list=box(v,9,head-3,w-18,maxHeight,nil)
	list.Name="FixedRack"
	local offset=(current-1)*capacity
	for i=1,math.min(capacity,#hand-offset) do
		local id=hand[offset+i]
		local row=math.floor((i-1)/columns)
		local n=math.min(columns,#hand-offset-row*columns)
		local xx = (w - 18 - (n - 1) * step - tw) / 2 + ((i - 1) % columns) * step
		local yy = 6 + row * stride
		local tileBtn = K.tile(
			list, xx, yy, tw, th, tiles[id],
			if canPlan() then function() end else nil,
			selected[id], false, false
		)
		if canPlan() then
			attachTileGestures(tileBtn, id, 0)
		end
		-- One label at the foot of the piece, clear of its number and of the keys above the hand.
		local armed = s.armedNumber and tiles[id].n == s.armedNumber
		if armed or recent[id] then
			K.tag(tileBtn, (tw - 46) / 2, th - 16, 46, 18, if armed then "폭탄" else "새 패", if armed then c.flag else c.leaf, 12).ZIndex = 8
		end
		if recent[id] then K.halo(tileBtn, tw, th - 4, c.accent) end
	end
	if #hand == 0 then
		text(list, 0, 6, w - 18, maxHeight - 10, if check.valid and myTurn() then "지금 내면 판 승리" else "손패를 모두 테이블에 놓았어요", 20, c.accent, "center")
	end
end

-- Phones: table, contextual edit keys, hand and three big decisions.
local function redrawPhone(top, w, check, selection, canReturn)
	local gap = 8
	local foot = H - 8
	local toolH = 48
	local rackH = if port then (if H >= 1040 then 254 else 226) else 148
	local actionH = 78
	local side = if port or not me then 0 else math.clamp(math.floor(W * 0.19), 180, 230)
	local rackY = if port and me then foot - actionH - gap - rackH else foot - rackH
	local toolY = if port and me then rackY - toolH - 5 else rackY + 4
	local feltH = (if port and me then toolY - 4 else rackY - gap) - top
	drawFelt(turnBody, P, top, if side > 0 then w - side - gap else w, feltH, check, selection)
	rack(turnBody, P, rackY, w, rackH, check, selection)
	if not me then return end

	local info = {}
	if s.jackpotChance then table.insert(info, "잭팟 " .. s.jackpotChance .. "%") end
	if me.luckyNumber then table.insert(info, "행운의 수 " .. me.luckyNumber) end
	if (s.pendingFreeConvert or 0) > 0 then table.insert(info, "자유 변환권 " .. s.pendingFreeConvert) end
	if (s.pendingHalfConvert or 0) > 0 then table.insert(info, "반자유 변환권 " .. s.pendingHalfConvert) end
	if #info == 0 and next(recent) then table.insert(info, "새 패가 끝에 들어왔어요") end
	local onBoard, hasJoker = false, false
	for id in pairs(selected) do
		if check.placed[id] then onBoard = true end
	end
	for _, g in ipairs(draft) do
		local hit, joker = false, false
		for _, id in ipairs(g.ids) do
			hit = hit or selected[id] ~= nil
			joker = joker or Rules.isJokerTile(tiles[id])
		end
		hasJoker = hasJoker or (hit and joker)
	end
	local tx = if port then P + 2 else P + 158
	local tw = if port then w - 4 else w - 158 - 180 - (if #s.hand > 15 then 146 else 0)
	Mobile.tools(turnBody, tx, toolY, tw, if port then toolH else 42, selection, {
		group = function() move(0) end,
		split = if onBoard then splitOrPeel else nil,
		back = if canReturn and selection > 0 then function() move(-1) end else nil,
		joker = if hasJoker then cycleJokerBinding else nil,
		undo = if #saved > 0 then undo else nil,
		clear = if selection > 0 then function() selected = {}; refresh() end
			elseif #saved > 0 or hasLocalDraft then function() clearDraft(); refresh() end
			else nil,
		returns = s.pendingReturn or 0,
		giveBack = if (s.pendingReturn or 0) > 0 and canPlan() and not s.retryActive and #s.hand > 1
			then function() startCast(nil, "return") end
			else nil,
	}, if #info > 0 then table.concat(info, "  ·  ") elseif port and #draft > 0 then "" elseif port then "톡 눌러 고르거나 바로 끌어 보세요" else "")

	local usable = 0
	if canUseManual() then
		for id, rem in pairs(s.manualRem or {}) do
			if rem > 0 and not (s.used and s.used[id]) then usable += 1 end
		end
		usable += (s.pendingFreeConvert or 0) + (s.pendingHalfConvert or 0)
	end
	local ax, ay, aw, ahh = P, foot - actionH, w, actionH
	if side > 0 then ax, ay, aw, ahh = W - P - side, top, side, feltH end
	Mobile.actions(turnBody, ax, ay, aw, ahh, port, s, myTurn(), check, {
		usable = usable,
		armed = eatArmed,
		skill = function() Audio.play("click"); show("skills") end,
		submit = submit,
		draw = function()
			-- Drawing ends the turn. With a finished meld on the table ask once more.
			if check.valid and check.count > 0 and not eatArmed and not s.retryActive then
				Audio.play("error")
				refresh("낼 수 있는 조합이 있어요. 그래도 먹으려면 한 번 더 누르세요")
				eatArmed = true
				redrawBoard()
				return
			end
			eatArmed = false
			Audio.play(if s.retryActive then "click" else "draw")
			send(if s.retryActive then "endRetry" else "draw")
		end,
	})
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
	if touch then
		redrawPhone(top, w, check, selection, canReturn)
		return
	end
	local ah = if compact then 46 else 54
	local footer = if port and me then 2 * ah + 10 else ah
	local bottom = H - (if compact then 10 else 14) - footer
	local rackH = if port then 200 elseif compact then 110 else 136
	local ry = bottom - 10 - rackH
	local h = ry - top - 10
	local sideW = if port then w else 296
	drawFelt(turnBody, P, top, if port then w else w - sideW - 12, if port then h - 104 else h, check, selection)
	drawRail(turnBody, if port then P else W - P - sideW, if port then ry - 100 else top, sideW, if port then 94 else h)
	rack(turnBody, P, ry, w, rackH, check, selection)
	if not me then
		text(turnBody, P, bottom, w, ah, "관전 중입니다.", 16, c.dim, "center")
		return
	end
	local x = P
	local function action(width, caption, style, fn, fsz)
		btn(turnBody, x, bottom, width, ah, caption, style, fn, fsz or 13)
		x += width + 8
	end
	local split = if port then (w - 40) / 6 else (w - 72) * 0.088
	action(split, if selection > 0 then "묶기 " .. selection else "새 조합", "secondary", if selection > 0 then function() move(0) end else nil)
	action(split, if port then "쪼개기" else "떼기/쪼개기", "secondary", if selection > 0 then splitOrPeel else nil, if port then 12 else 12)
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
	local style = if isDraft or cost == 0 then "primary" else ({ "ability", "primary", "split", "red" })[t]

	local pillW = math.min(112, math.max(82, math.floor(w * 0.38)))
	local tagSize = if m.titleSize >= 24 then 14 else 12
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
		text(content, w - 122, m.pillY, 104, 22, kindTag .. " 발동", tagSize, c.sub, "right")
	end

	K.relic(content, m.icon, card, accent, not reduceMotion, if not m.compactHead then w else nil)
	local titleAlign = if m.compactHead then "left" else "center"
	K.outline(K.fit(text(content, m.title.x, m.title.y, m.title.w, m.title.h, card.name, m.titleSize + 2, c.white, titleAlign, "display"), 13), c.deep, 2.5)
	K.fit(text(content, m.cond.x, m.cond.y, m.cond.w, m.cond.h, card.condition or "", tagSize, c.accent, titleAlign, "bold"), 9)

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
		if K.dress(sbox, "chip", m.syn.w, m.syn.h, 0, K.rich(syn.accent), if syn.hot then 0 else 0.15) then
			if syn.hot then K.halo(sbox, m.syn.w - 8, m.syn.h - 8, syn.accent, 0.35) end
		else
			sbox.BackgroundColor3 = if syn.hot then c.gold:Lerp(c.deep, 0.81) else c.deep
			sbox.BackgroundTransparency = 0.18
			K.stroke(sbox, syn.accent, if syn.hot then 1.8 else 1, if syn.hot then 0.08 else 0.46)
		end
		local sw = m.syn.w - 24
		local sy = if m.syn.h >= 62 then 7 else 3
		K.fit(text(sbox, 12, sy, sw - 16, 18, syn.header, m.synFontSize, syn.accent, "left", "display"), 9)
		text(sbox, sw - 2, sy, 15, 18, "›", 17, syn.accent, "right")
		local needed = text(sbox, 12, sy + 19, sw, 17, syn.reqs, m.synFontSize, c.white, "left", "bold")
		local sizes = Instance.new("UITextSizeConstraint")
		sizes.MinTextSize, sizes.MaxTextSize = 8, m.synFontSize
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

	btn(content, m.btn.x, m.btn.y, m.btn.w, m.btn.h, actionLabel, style, onAct, if m.btn.h < 40 then 17 elseif m.btn.h > 46 then 22 else 19)
end

local function resultRows(y, h)
	local w = W - 2 * P
	local columns = if port then 2 else #s.results
	local sw = (w - 12 * (columns - 1)) / columns
	for i, r in ipairs(s.results) do
		local col = if port then (i - 1) % 2 else i - 1
		local row = if port then math.floor((i - 1) / 2) else 0
		local player = s.players[r.seat]
		local v = K.panel(page, P + col * (sw + 12), y + row * (h + 10), sw, h, nil, nil, 14, if i == 1 then "seat_live" elseif r.seat == s.seat then "seat_mine" else "seat")
		K.badge(v,12,(h-38)/2,38,Wardrobe.style(player.wear and player.wear.aura))
		K.outline(K.fit(text(v, 60, h / 2 - 25, sw - 70, 25, i .. "위 " .. player.name .. " (" .. player.vp .. "/" .. targetVP() .. ")", 17, c.white), 10), c.deep, 1.6)
		text(v, 60, h / 2 + 2, sw - 66, 22, "+" .. (r.points or 0) .. "점  +" .. (r.gold or 0) .. "G", 15, if i == 1 then hex("F3E3BC") else c.sub)
	end
	return y + (h + 10) * math.ceil(#s.results / columns)
end

local function soldOut(v, w, h, caption)
	K.dress(v, "panel", w, h)
	local d = math.min(110, h * 0.5)
	local seal = K.part(v, "sigil", (w - d) / 2, h / 2 - d * 0.68, d, d, c.edge, 0.55)
	text(v, 0, if seal then h / 2 + d * 0.36 else 0, w, if seal then 32 else h, caption or "구매 완료", 20, c.dim, "center", "display")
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
		resultRows(H - (if port then 190 else 98), 80)
		local d = if compact then 186 elseif port then 330 else 260
		local oy = layout.top + (if compact then -8 elseif port then H * 0.07 else 4)
		local cx, cy = W / 2, oy + d / 2
		-- The cup stands in slowly turning light, glints drift over the metal.
		local light = box(page, 0, 0, W, H, c.bg)
		light.Name = "Backdrop"
		light.BackgroundTransparency = 1
		light.Active = false
		for i, k in ipairs({ 3.1, 2.2 }) do
			local shafts = K.part(light, "rays", cx, cy, d * k, d * k, if i == 1 then hex("D9A055") else c.accent, if i == 1 then 0.55 else 0.35)
			if shafts then
				shafts.AnchorPoint = Vector2.new(0.5, 0.5)
				K.spin(shafts, if i == 1 then 36 else -48)
			end
		end
		K.glow(light, cx, cy, d * 2.1, c.accent)
		if not K.part(page, "trophy", cx - d * 0.515, oy, d * 1.03, d) then K.emblem(page, cx - d / 2, oy, d, nil, c.gold) end
		for i, at in ipairs({ { -0.44, 0.2 }, { 0.46, 0.12 }, { 0.36, 0.74 }, { -0.34, 0.82 } }) do
			K.twinkle(page, cx + d * at[1], oy + d * at[2], 16 + i % 2 * 9, c.white)
		end
		local ty = oy + d + (if compact then -4 else 8)
		K.words(page, "최종 우승", P, ty, W - 2 * P, if compact then 78 elseif port then 120 else 104, c.accent)
		ty += if compact then 74 elseif port then 118 else 100
		K.outline(K.fit(text(page, P, ty, W - 2 * P, if compact then 40 else 58, (if s.seat == s.winner then "" else "우승자  ") .. (p and p.name or "") .. "  ·  " .. (p and p.vp or 0) .. "승", if compact then 30 else 42, c.white, "center", "display"), 18), c.deep, 3)
		if not compact then
			K.fit(text(page, P, ty + 60, W - 2 * P, 50, if p and #p.names > 0 then table.concat(p.names, " · ") else "", 17, c.sub, "center", nil, true), 11)
		end
		return
	end
	local doneCnt, totalCnt = readyCount()
	local y = if touch then layout.top + 4 else 80
	if s.phase ~= "draft1" and s.phase ~= "draft2" then
		if not touch then
			y = resultRows(78, if compact then 56 else 64)
		elseif port then
			y = Mobile.scores(page, s, P, y, w, 82, targetVP(), scoreRects, selectSeat, openBuild)
		end
	end
	if not me or me.ready then
		local start = y + 26
		if s.phase == "shop" and me and not s.canShop then
			text(page, P, start, w, 56, "이번 상점은 쉬어 갑니다 (" .. doneCnt .. "/" .. totalCnt .. "명 준비)", 28, c.accent, "center")
			text(page, P, start + 58, w, 60, "골드는 '골드 수급' 증강으로만 얻을 수 있어요. 다른 플레이어의 상점이 끝나면 다음 판이 시작됩니다.", 16, c.sub, "center", nil, true)
			return
		end
		text(page, P, start, w, 56, if me then "선택/준비 완료 (" .. doneCnt .. "/" .. totalCnt .. "명)" else "관전 중", 30, c.accent, "center")
		text(page, P, start + 58, w, 36, "모두 선택하면 바로 다음 단계로 넘어갑니다", 17, c.sub, "center")
		return
	end
	if isDraft then
		local title = if s.phase == "draft1" then "첫 증강을 선택하세요"
			elseif s.phase == "draft2" then "무료 증강 2/" .. C.freePicks
			else "무료 증강 " .. s.round + 2 .. "/" .. C.freePicks
		local slim = compact and touch
		K.outline(text(page, P, y, w, if slim then 34 else 44, title, if slim then 27 else 33, c.white, "center", "display"), c.deep, 3)
		if not slim then
			K.outline(K.fit(text(page, P, y + 42, w, 24, "선택 완료 " .. doneCnt .. "/" .. totalCnt .. "명  ·  시간이 다 되면 첫 번째 카드를 받아요", 16, c.accent, "center", "bold"), 11), c.deep, 1.8)
		end
		y += if slim then 51 else 82
		local skippable = s.phase == "round_draft" and #me.build >= C.limit
		local foot = if skippable then 62 else 12
		local ch = if port then math.min(330, math.floor((H - foot - y - 24) / 3)) else math.min(500, H - foot - y)
		local cw = if port then w else (w - 32) / 3
		for i = 1, 3 do
			local o = s.offer[i]
			local v = box(page, P + (if port then 0 else (i - 1) * (cw + 16)), y + (if port then (i - 1) * (ch + 12) else 0), cw, ch, c.base, 20)
			if o and o ~= false then
				cardView(v, cw, ch, o, true)
			else
				soldOut(v, cw, ch, "선택 완료")
			end
			glide(v, i)
		end
		if s.phase == "round_draft" and #me.build >= C.limit then
			btn(page, W / 2 - 120, H - 56, 240, 48, "건너뛰기", "quiet", function() Audio.play("click"); send("skip") end, 15)
		end
		return
	end

	if not s.shopOpen then
		text(page, P, y + 26, w, 56, "곧 다음 판이 시작됩니다", 30, c.accent, "center")
		btn(page, W / 2 - 150, y + 100, 300, 72, "준비 완료  " .. doneCnt .. "/" .. totalCnt, "go", function() Audio.play("click"); send("ready") end, 24)
		return
	end

	-- Active 4-slot Shop + Mystery pack + Lock!
	K.outline(text(page, P + 4, y, w * 0.45, 38, "상점   " .. me.gold .. "G", 28, c.accent, "left", "display"), c.deep, 3)
	K.outline(K.fit(text(page, P + w * 0.42, y, w * 0.58 - 4, 38, "준비 " .. doneCnt .. "/" .. totalCnt .. "명  ·  내 증강 " .. #me.build .. "/" .. C.limit, 17, c.white, "right", "bold"), 11), c.deep, 1.8)
	y += if port then 42 else 55
	if s.pendingFreeOffers and #s.pendingFreeOffers > 0 then
		local fo = s.pendingFreeOffers[1]
		local fdef = C.byId[fo.id]
		btn(page, P, y, w, 34, "무료 증강 대기: " .. fdef.name .. " (상한 교체/거절 클릭)", "primary", function()
			triggerReplace("claimFree", nil, fo.id, true)
		end, 14)
		y += 40
	end

	local slotCount = C.shopSlots or 4
	local itemBarH = if touch then 50 else 46
	local foot = if touch then 130 else 126
	if port then
		local listH = math.max(200, H - foot - y - 6)
		local ch = math.clamp(math.floor((H-foot-y-46)/4),206,255)
		-- Room above the first card for its crest.
		local area = K.scroll(page, P - 3, y - 6, w + 6, listH + 6, slotCount * (ch + 18) + 16, positions, "shop")
		for i = 1, slotCount do
			local o = s.offer[i]
			local v = box(area, 5, 18 + (i - 1) * (ch + 18), w - 10, ch, c.base, 18)
			if o and o ~= false then
				cardView(v, w - 10, ch, o, false)
			else
				soldOut(v, w - 10, ch)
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
				soldOut(v, cw, ch)
			end
			glide(v, i)
		end
	end

	-- Shop item bar
	local itemY = if touch then H - 122 else H - 118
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
			end else nil, if touch then 16 elseif port then 11 else 13)
		end
	end

	-- Bottom action bar
	local yy = if touch then H - 66 else H - 62
	local bh = if touch then 58 else 50
	local rr = if (s.freeRerolls or 0) > 0 then "무료 " .. s.freeRerolls .. "회" else s.rerollCost .. "G"
	local bw1 = math.floor((w - 20) * 0.32)
	local bw3 = math.floor((w - 20) * 0.3)
	local bw4 = w - bw1 - bw3 - 20
	btn(page, P, yy, bw1, bh, "리롤 (" .. rr .. ")", "secondary", if (s.freeRerolls or 0) > 0 or me.gold >= s.rerollCost then function() Audio.play("reroll"); send("reroll") end else nil, if touch then 18 elseif port then 12 else 15)
	btn(page, P + bw1 + 10, yy, bw3, bh, "내 콜라보 (" .. #me.combos .. ")", "secondary", function() openRecipes() end, if touch then 18 elseif port then 12 else 15)
	btn(page, P + bw1 + bw3 + 20, yy, bw4, bh, "준비 완료", "go", function() Audio.play("click"); send("ready") end, if touch then 22 elseif port then 14 else 17)
end

-- Big centered Tile Discovery Overlay for 2-5 tile peek-and-pick (on-turn & off-turn!).
local function drawPickOverlay()
	if not s or s.phase ~= "turn" or not s.pendingDrawPick or #s.pendingDrawPick == 0 then
		return
	end
	local count = #s.pendingDrawPick
	local dimBg = box(page, 0, 0, W, H, nil)
	dimScreen(dimBg, 0.26)
	dimBg.Active = true
	dimBg.ZIndex = 22

	local tw = if port then (if touch then 72 else 76) else 88
	local th = if port then 98 else 114
	local gap = if port then 10 else 18
	local pw = math.min(W - 32, math.max(420, count * (tw + gap) + 56))
	local ph = if port then 266 else 284
	local px = (W - pw) * 0.5
	local py = (H - ph) * 0.5

	local panel = box(dimBg, px, py, pw, ph, c.base, 22)
	panel.ZIndex = 23
	if not K.dress(panel, "panel", pw, ph) then
		K.stroke(panel, c.gold, 2.4, 0.04)
		K.trim(panel, pw, ph, c.accent)
	end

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
			local lbl = btn(panel, sx + (i - 1) * (tw + gap), ty + th + 12, tw, if touch then 46 else 30, "선택", "go", function()
				Audio.play("draw")
				send("pickDraw", { pick = i })
			end, 17)
			lbl.ZIndex = 24
		end
	end
end

local tips = {
	{ "판과 승점", "2~4명이 12장씩 받습니다. 첫 제출 점수 제한은 없어요. 손패를 비우면 기본 1점, 먼저 3점(테스트 2점)이면 우승입니다." },
	{ "직접 배치", "같은 색 연속 숫자 3장 이상, 또는 같은 숫자 다른 색 3~4장을 고르고 묶으세요. 표의 모든 묶음이 유효하고 내 패를 1장 이상 썼으면 제출할 수 있어요." },
	{ "증강과 골드", "무료 증강은 총 " .. C.freePicks .. "개입니다. 골드는 카드에 '골드 수급'이 적힌 증강으로만 벌 수 있고, 상점 외에 내 능력의 금고에서도 판당 한 번 쓸 수 있습니다. 구매하면 최대 " .. C.limit .. "개까지 보유합니다." },
	{ "콜라보", "정해진 증강을 모두 모으면 완성됩니다. 모으기 어려운 대신 판을 뒤집을 만큼 강합니다. 골드를 버는 플레이어에게는 부족한 재료가 더 자주 나옵니다." },
	{ "자유 패 조작", "타일(또는 왼쪽 ⋮⋮ 손잡이로 조합 전체)을 끌어 빈 테이블·다른 조합·손패로 자유롭게 이동하세요. 우클릭 시 손패는 한 장 내려놓기, 테이블 타일은 복귀·떼어놓기." },
	{ "떼기/쪼개기", "나누기를 누르고 오른쪽 묶음의 첫 타일을 탭하세요. 타일을 선택한 뒤 끼워 넣기를 누르면 기준 타일 앞에 들어갑니다. ＋는 끝에 붙입니다." },
	{ "타이머", "증강 선택/상점 각 " .. C.draftSeconds .. "초(모두 완료 시 즉시 진행). 기본 턴 " .. C.turnSeconds .. "초, 추가 턴 " .. C.extraTurnSeconds .. "초. 패 먹기 시 다음 턴. 판 전체 " .. C.roundSeconds .. "초." },
	{ "상점", "4칸 진열, 기본 무료 리롤 1회, 🔒 잠금(리롤·다음 상점 유지), 미스터리 팩. 살 수 있는 것이 없으면 자동으로 준비 완료됩니다." },
	{ "패 탐색(보고 고르기)", "삼지선다·타일 교체 탐색·색상 탐색기·운명의 서고·비밀 봉투 발동 시 중앙에 최대 6장 선택창이 열리며 원하는 1장을 골라 가져옵니다." },
	{ "미리 구상/증강", "내 턴이 아니어도 손패를 미리 묶어 구상하고, 수동 증강·변환권을 미리 사용할 수 있습니다. (확정 제출·패 먹기만 내 턴)" },
	{ "조커/특수", "일반 조합당 조커 최대 1개·실제 타일 2개 이상. 색맹·평행세계·무한 순환·2장 콤보 등 강력한 규칙 파괴는 초월(X) 등급입니다." },
	{ "단축키", "E 감정 표현 · G 묶기 · X 떼기/쪼개기 · R 손패 복귀 · Z 되돌리기 · A 능력/변환 · P 패 먹기 · Enter 제출 · Esc 닫기" },
}

if touch then
	table.insert(tips,1,{"터치 조작","타일을 탭해서 고른 뒤 빈 테이블이나 ＋를 누르세요. 손잡이를 탭하면 조합 전체가 선택됩니다. 바로 끌어 놓으면 그 위치에 남습니다. 손패가 많으면 화살표로 넘기세요."})
	table.insert(tips,2,{"화면 확대","세로 화면에서 테이블의 확대를 누르면 타일이 커집니다. 원래대로를 누르면 점수판으로 돌아갑니다. 상대를 한 번 탭하면 표적이 되고 다시 탭하면 증강이 보입니다."})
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
	text(v, 23, 68, w - 280, 26, heading, 19, c.white)
	local comboTxt = if #p.names == 0 then "활성 콜라보 없음" else "활성 콜라보: " .. table.concat(p.names, " · ")
	K.fit(text(v, 23, 94, w - 46, 24, comboTxt, 16, c.accent), 11)
	if use then
		K.fit(text(v, w - 250, 68, 226, 26, "언제든 쓸 수 있어요", 15, c.emerald, "right", "bold"), 11)
	end
	local yOff = 124
	if use and ((s.pendingFreeConvert or 0) > 0 or (s.pendingHalfConvert or 0) > 0) then
		local canConv = canUseManual()
		if (s.pendingFreeConvert or 0) > 0 then
			btn(v, 23, yOff, (w - 56) / 2, 48, "자유 변환권 (" .. s.pendingFreeConvert .. ")", "primary", if canConv then function() startCast(nil, "free") end else nil, 17)
		end
		if (s.pendingHalfConvert or 0) > 0 then
			btn(v, 33 + (w - 56) / 2, yOff, (w - 56) / 2, 48, "반자유 변환권 (" .. s.pendingHalfConvert .. ")", "ability", if canConv then function() startCast(nil, "half") end else nil, 17)
		end
		yOff += 56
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
			btn(v,127+(i-1)*(bw+8),yOff,bw,if touch then 50 else 42,label.." · "..cost.."G",if mode=="wild" then "primary" else "secondary",
				if ok then function() startCast(nil,mode) end else nil,16)
		end
		yOff+=if touch then 58 else 50
	end
	local listIds = table.clone(p.build)
	if p.tempAugment then table.insert(listIds, p.tempAugment) end
	if p.stolen then table.insert(listIds,1,p.stolen) end
	local stack = w < 700
	local rowH = if stack then 124 else 92
	local area = K.scroll(v, 14, yOff, w - 28, h - yOff - 14, rowH * #listIds + 6, positions, "build" .. seat)
	local rw = w - 42
	for i, id in ipairs(listIds) do
		local card = C.byId[id]
		local isTemp = (id == p.tempAugment)
		local accent = K.grades[card.tier]
		local row = K.row(area, 3, 3 + (i - 1) * rowH, rw, rowH - 9, accent)
		K.emblem(row, 8, 9, 60, card, accent)
		-- Per-match counters published by the server, such as charges and levels.
		local memo = p.notes and p.notes[id]
		local name = card.name .. (if isTemp then " (임시)" elseif p.stolen==id then " (탈취)" elseif id=="A154" and use and s.eggNumber then " · "..s.eggNumber.."번 "..s.eggGold.."G" elseif id=="A121" and p.luckyNumber then " · "..p.luckyNumber else "") .. (if memo then " · " .. memo else "")
		local meta = C.tiers[card.tier] .. " · " .. (C.categories[card.category] or "") .. " · " .. (if card.kind == "passive" then "자동" else "수동")
		local nameW = if stack then rw - 206 else 226
		K.fit(text(row, 78, 8, nameW, 28, name, 18, accent), 10)
		K.fit(text(row, 78, 36, nameW, 22, meta, 14, c.dim), 10)
		if stack then
			K.fit(text(row, 14, 70, rw - 28, 42, card.desc, 15, c.white, nil, "regular", true), 10)
		else
			K.fit(text(row, 312, 6, rw - 440, rowH - 21, card.desc, 15, c.white, nil, "regular", true), 10)
		end
		local by = if stack then 9 else (rowH - 9 - 54) / 2
		if use and card.kind ~= "passive" then
			local rem = (s.manualRem and s.manualRem[id]) or 0
			local can = canUseManual() and rem > 0 and not (s.used and s.used[id])
			btn(row, rw - 118, by, 108, 54, if can then "쓰기 " .. rem else "다 썼어요", "go", if can then function() startCast(id, nil) end else nil, if can then 20 else 15)
		elseif seat == s.seat then
			btn(row, rw - 118, by, 108, 54, "콜라보", "ability", function() openRecipes(id) end, 17)
		end
	end
end

local function replaceView(v, w, h)
	if not pendingReplace then return end
	local newDef = if pendingReplace.augId then C.byId[pendingReplace.augId] else nil
	local newLabel = if newDef then (newDef.name .. " — " .. newDef.desc) else "미스터리 팩 (무작위 새 증강 1개)"
	K.fit(text(v, 22, 72, w - 44, 28, "증강은 " .. C.limit .. "개까지예요. 바꿀 증강을 고르세요 (환불 없음)", 18, c.accent), 11)
	K.fit(text(v, 22, 100, w - 44, 34, "새 증강: " .. newLabel, 15, c.white, nil, "bold", true), 10)
	local rw = w - 44
	local area = K.scroll(v, 15, 140, w - 30, h - (if pendingReplace.op == "claimFree" then 214 else 154), #me.build * 84 + 4, positions, "replace")
	for i, id in ipairs(me.build) do
		local def = C.byId[id]
		local row = box(area, 3, (i - 1) * 84, rw, 76, c.deep, 14)
		row.BackgroundTransparency = 0.5
		K.emblem(row, 8, 11, 54, def, K.grades[def.tier])
		K.fit(text(row, 72, 5, rw - 196, 26, def.name, 18, K.grades[def.tier]), 11)
		K.fit(text(row, 72, 31, rw - 196, 41, def.desc, 14, c.white, nil, "regular", true), 9)
		btn(row, rw - 116, 12, 106, 52, "바꾸기", "red", function()
			local pr = pendingReplace
			pendingReplace = nil
			show(nil)
			Audio.play("draftPick", newDef and newDef.tier or 2)
			send(pr.op, { slot = pr.slot, item = pr.item, accept = pr.accept, replaceId = id })
		end, 19)
	end
	if pendingReplace.op == "claimFree" then
		btn(v, w / 2 - 110, h - 64, 220, 50, "무료 증강 포기", "quiet", function()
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
		btn(v, 23 + (i - 1) * (tw + 10), 74, tw, 46, name, if filter == i - 1 then "primary" else "secondary", function()
			Audio.play("click")
			filter = i - 1
			positions.combos = 0
			show("combos")
		end, 15)
	end
	local stack = w < 700
	local rowH = if stack then 168 else 122
	local area = K.scroll(v, 14, 130, w - 28, h - 144, #items * rowH + 4, positions, "combos")
	local rw = w - 42
	for i, item in ipairs(items) do
		local def = item.recipe
		local accent = K.grades[def.tier + 1]
		local row = K.row(area, 5, 6 + (i - 1) * rowH, rw - 4, rowH - 12, if item.left == 0 then c.emerald else accent)
		if item.left == 0 then K.halo(row, rw - 4, rowH - 12, c.emerald, 0.35) end
		K.emblem(row, 8, 8, 58, def, accent)
		local names = {}
		for _, id in ipairs(def.requiredIds) do
			table.insert(names, (if owned[id] then "✓ " else "") .. C.byId[id].name)
		end
		local nameW = if stack then rw - 88 else 200
		K.fit(text(row, 76, 8, nameW, 28, def.name, 19, accent, "left", "display"), 11)
		K.fit(text(row, 76, 37, nameW, 24, C.comboTierNames[def.tier] .. "  ·  재료 " .. item.have .. "/" .. #def.requiredIds, 15, c.white), 11)
		if stack then
			K.fit(text(row, 14, 70, rw - 28, 28, table.concat(names, "  +  "), 16, c.accent, nil, "bold"), 9)
			K.fit(text(row, 14, 98, rw - 28, 56, def.desc, 15, c.white, nil, "regular", true), 9)
		else
			K.fit(text(row, 290, 6, rw - 304, 36, table.concat(names, "  +  "), 16, c.accent, nil, "bold", true), 9)
			K.fit(text(row, 290, 43, rw - 304, 64, def.desc, 15, c.white, nil, "regular", true), 9)
		end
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
	text(v, 22, 72, w - 44, 30, heading, 24, c.accent, "left", "display")
	K.fit(text(v, 22, 104, w - 44, 40, subDesc, 16, c.white, nil, "regular", true), 10)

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
				local on = target == i
				if not K.dress(a, if on then "seat_mine" else "seat", tw, 110) then
					a.BackgroundTransparency = 0
					a.BackgroundColor3 = if on then c.active else c.tile
				end
				if on then
					K.halo(a, tw, 110, c.mark)
					K.tag(a, tw - 58, -9, 52, 23, "표적", c.flag, 14)
				end
				K.badge(a, (tw - 46) / 2, 8, 46, Wardrobe.style(p.wear and p.wear.aura))
				K.outline(K.fit(text(a, 8, 55, tw - 16, 25, p.name, 17, c.white, "center"), 11), c.deep, 1.5)
				text(a, 8, 80, tw - 16, 22, p.vp .. "승 · " .. p.count .. "장", 15, c.gold, "center")
				j += 1
			end
		end
	end
	if maxTilePick > 0 or partial then
		local offset = if needsTarget then 132 else 0
		text(v, 22, 146+offset, w - 44, 22, (if skill=="A147" then "남길 기준 패 → 상대에게 건넬 패" elseif skill=="A149" then "첫 패를 기준으로 두 번째 패를 연결합니다" elseif skill=="A051" then "먼저 남길 기준 패, 그다음 반납할 패를 고르세요" elseif needsRef then "기준 타일 1개 + 대상 2개 선택" elseif partial then "반납할 패 선택  ·  "..#chosenTiles.." / "..math.max(0,maxTilePick) else "일반 손패 " .. maxTilePick .. "개 선택"), if touch then 16 else 13, c.accent)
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
				K.tag(tile,5,dy-34,dx-18,22,if first then "기준" elseif skill=="A149" then "변환" elseif skill=="A147" then "교환" else "반납",if first then c.leaf else c.flag,14).ZIndex=8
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
			-- Every key wears the colour that it stands for.
			local key = btn(v, 22 + (i - 1) * (bw + 4), ry, bw, 44, (if color == i then "✓ " else "") .. C.colors[i], ({ "red", "ability", "quiet", "primary" })[i], function()
				Audio.play("click")
				color = i
				resetOther("number")
				show("cast")
			end, 16)
			if color == i then K.halo(key, bw, 42, c.white) end
		end
		ry += 48
	end
	if needsNum then
		local per = if w < 700 then 7 else 13
		local bw = (w - 44) / per
		for i = 1, 13 do
			btn(v, 22 + (i - 1) % per * bw, ry + math.floor((i - 1) / per) * 54, bw - 4, if per == 7 then 48 else 44, tostring(i), if number == i then "primary" else "secondary", function()
				Audio.play("click")
				number = i
				resetOther("color")
				show("cast")
			end, 20)
		end
		ry += 48 * math.ceil(13 / per)
	end
	if needsDelta then
		local opts = if skill=="A124" then {-2,2} else {-1,1}
		local bw = (w - 46) / #opts
		for i, d in ipairs(opts) do
			btn(v, 22 + (i - 1) * bw, ry, bw - 6, 48, (if d > 0 then "+" else "") .. d, if delta == d then "primary" else "secondary", function()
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

	btn(v, 22, h - 76, 150, 60, "뒤로", "quiet", function() Audio.play("click"); show("skills") end, 16)
	btn(v, 186, h - 76, w - 208, 60, if readyCast and price then price.."G 사용 확정" elseif readyCast and partial then #chosenTiles.."장 반납" elseif readyCast then "능력 사용" else "먼저 골라 주세요", "go", if readyCast then function()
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
	end else nil, 22)
end

local shownModal
show = function(which)
	if which then cancelDrag() end
	if popup then popup:Destroy(); popup = nil end
	dialogTimer = nil
	modal = which
	if not which then shownModal = nil return end
	popup = K.hit(root, 0, 0, W, H, function() show(nil) end, 0)
	dimScreen(popup, 0.32)
	-- Sheets start below the system row in portrait and beside it in landscape.
	local w = math.min(W - 38, 920)
	local h = math.min(H - 36, if port then 820 else 650)
	local x, y = (W - w) / 2, (H - h) / 2
	if touch and port then
		w = math.min(W - 2 * P, 720)
		h = math.min(H - layout.row - 14, if which == "mobileMenu" then 640 elseif which == "settings" then 460 elseif which == "emotes" then 690 else 900)
		x, y = (W - w) / 2, layout.row + 4 + (H - layout.row - 14 - h) / 2
	elseif touch then
		w = math.min(W - 2 * math.max(P, layout.corner + 4), 1000)
		h = math.min(H - 16, 660)
		x, y = (W - w) / 2, (H - h) / 2
	end
	local v = K.panel(popup, x, y, w, h, nil, nil, 18)
	v.Active = true
	if which ~= shownModal and not reduceMotion then K.arrive(v, 22) end
	shownModal = which
	local title = ({
		mobileMenu = "메뉴",
		closet = "꾸미기",
		settings = "환경 설정",
		lab = "관리자 연습실",
		emotes = "감정 표현",
		help = "플레이 방법",
		combos = "콜라보 도감  " .. #C.combos .. "종",
		skills = "내 능력",
		cast = "능력 쓰기",
		build = "보유 증강",
		replace = "증강 교체",
	})[which] or ""
	-- The practice room is a dense admin tool. Keep its own width and scale it.
	local board = v
	if which == "lab" and w < 660 then
		board = box(v, 0, 0, 660, h * 660 / w, nil)
		local fit = Instance.new("UIScale")
		fit.Scale = w / 660
		fit.Parent = board
		w, h, v = 660, h * 660 / w, board
	end
	K.outline(K.fit(text(v, 22, 10, w - (if which == "lab" then 452 else 208), 46, title, 28, c.white, "left", "display"), 13), c.deep, 2.5)
	dialogTimer = K.outline(text(v, w - 172, 12, 90, 43, "", 23, c.accent, "center", "display"), c.deep, 2)
	local close = K.cap(v, w - 72, 9, 58, 50, "red", function() Audio.play("click"); show(nil) end, "Action · 닫기")
	for _, angle in ipairs({ 45, -45 }) do
		local stroke = box(close, 17, 20, 24, 6, c.white, 3)
		stroke.Rotation = angle
		stroke.ZIndex = 3
	end
	box(v, 22, 65, w - 44, 2, c.white, 1).BackgroundTransparency = 0.8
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
			{66,"배경 음악",Audio.isBgmEnabled(),function() Audio.setBgmEnabled(not Audio.isBgmEnabled()) end},
			{67,"효과음",Audio.isSfxEnabled(),function() Audio.setSfxEnabled(not Audio.isSfxEnabled()) end},
			{31,"모션 줄이기",reduceMotion,function() reduceMotion=not reduceMotion end},
		}
		for i,row in ipairs(rows) do
			local y=84+(i-1)*84
			K.well(v,22,y,w-44,74)
			local pic=Art.icon(v,row[1],32,y+9,56)
			K.outline(text(v,if pic then 98 else 40,y+4,w-300,64,row[2],21,c.white,"left","display"),c.deep,1.8)
			btn(v,w-176,y+11,142,52,if row[3] then "켜짐" else "꺼짐",if row[3] then "go" else "secondary",function()
				row[4]();render()
			end,18)
		end
		btn(v,24,h-84,w-48,56,"플레이 방법","secondary",function() show("help") end,17)
	elseif which == "help" then
		local stack = w < 700
		local rh = if stack then 122 else 92
		local area = K.scroll(v, 16, 76, w - 32, h - 92, #tips * rh, positions, "help")
		for i, tip in ipairs(tips) do
			local card = K.well(area, 0, (i - 1) * rh, w - 46, rh - 8)
			if stack then
				text(card, 14, 6, w - 74, 26, tip[1], 18, c.accent, "left", "display")
				K.fit(text(card, 14, 32, w - 74, rh - 46, tip[2], 16, c.white, nil, "regular", true), 11)
			else
				K.fit(text(card, 14, 0, 146, rh - 8, tip[1], 18, c.accent, "left", "display"), 11)
				K.fit(text(card, 170, 4, w - 230, rh - 16, tip[2], 16, c.white, nil, "regular", true), 11)
			end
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
	-- The last five seconds tick visibly, even with the sound off.
	timer.TextSize = timerBase * (if remaining <= 5 and remaining > 0 and not reduceMotion then 1.22 - 0.22 * (remaining % 1) else 1)
	if roundTimer and s.roundDeadline then
		roundTimer.Text = formatMMSS(s.roundDeadline - nowT)
	end
	if dialogTimer then
		dialogTimer.Text = caption
		dialogTimer.TextColor3 = tint
	end
	K.pour(bar, tint)
	bar.Size = UDim2.fromOffset(math.clamp(remaining / duration, 0, 1) * barWidth, bar.Size.Y.Offset)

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
		K.outline(text(page, 0, H / 2 - 28, W, 55, "타일 섞는 중...", 30, c.accent, "center", "display"), c.deep, 4)
		return
	end
	K.wear = (s.profile and s.profile.wear) or {}
	K.players = s.players
	K.reduced = reduceMotion
	scoreRects, chipRefs = {}, {}
	if s.phase~="turn" then tableRect=nil end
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
	local corner
	if probe then
		local gap, origin = probe.AbsolutePosition, backdrop.AbsolutePosition
		corner = { w = math.max(0, gap.X - origin.X), h = math.max(0, gap.Y - origin.Y) + probe.AbsoluteSize.Y }
	end
	local nextLayout = Layout.screen(size.X, size.Y, touch, corner)
	scale.Scale = nextLayout.scale
	if not layout or layout.w ~= nextLayout.w or layout.h ~= nextLayout.h
		or layout.corner ~= nextLayout.corner or layout.row ~= nextLayout.row then
		layout = nextLayout
		W, H, P, port, compact = layout.w, layout.h, layout.pad, layout.portrait, layout.compact
		root.Size = UDim2.fromOffset(W, H)
		positions = {hand = if next(recent) then math.huge else 0}
		render()
	end
end

measure()
backdrop:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
if probe then
	probe:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
	probe:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)
end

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

	eatArmed = false
	render()
	local staged, below = processEvents(s.events)

	-- Celebrate what the player just laid down: hand tiles that are now on the table.
	local laid = 0
	if prevTurn and boardChanged and not newStage then
		local onTable = {}
		for _, g in ipairs(s.board or {}) do
			for _, id in ipairs(g.ids) do onTable[id] = true end
		end
		for _, id in ipairs(previousHand or {}) do
			if onTable[id] then laid += 1 end
		end
	end
	if laid > 0 and not staged then
		local word = if laid >= 9 then "전설의 한 수" elseif laid >= 7 then "놀라운 수" elseif laid >= 5 then "대단한 수" elseif laid >= 3 then "멋진 수" else "좋은 수"
		Vfx.shout(vfxLayer, W, H, word, "한 번에 " .. laid .. "장", if laid >= 5 then c.accent else c.emerald, reduceMotion, below)
		if laid >= 5 then Vfx.confetti(vfxLayer, W, H, math.min(44, laid * 5), reduceMotion) end
	end

	local nowMyTurn = myTurn()
	if nowMyTurn and (not prevTurn or actionDone) and not wasMyTurn then
		Audio.play("turnStart")
		if laid == 0 then
			-- Let a running cut-in leave the stage first.
			local session, callout = s.session, if s.isExtraTurn then "한 번 더" else "내 차례"
			local function call()
				if s and s.session == session and myTurn() then
					Vfx.shout(vfxLayer, W, H, callout, nil, c.accent, reduceMotion, below)
				end
			end
			if staged then task.delay(2.3, call) else call() end
		end
	end
	wasMyTurn = nowMyTurn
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
