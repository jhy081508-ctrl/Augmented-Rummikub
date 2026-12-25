-- RUMMY CHAOS v3.0 client UI: BGM/SFX, augment/collab VFX, 30s/60s timers,
-- off-turn board planning, off-turn augment usage, and clear collab synergy cards.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")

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

Audio.init()

local c = K.c
local box, text, btn = K.box, K.text, K.button
local hex = Color3.fromHex

local underlay = Instance.new("ScreenGui")
underlay.Name = "ChaosBackground"
underlay.ResetOnSpawn = false
underlay.ScreenInsets = Enum.ScreenInsets.None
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

local backdrop = box(gui, 0, 0, 1, 1, c.bg)
backdrop.Size = UDim2.fromScale(1, 1)
K.grad(backdrop, hex("341653"), hex("10081F"), 63)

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
local note, byNumber, animate = "", false, false
local reduceMotion = false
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
local pressState = nil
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

local function myTurn()
	return s ~= nil and s.phase == "turn" and s.seat > 0 and s.active == s.seat
end

-- Allow planning melds during opponents' turns too!
local function canPlan()
	return s ~= nil and s.phase == "turn" and me ~= nil and not s.pendingDrawPick
end

-- Allow manual augments, conversions, and gold tactical actions off-turn too!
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

local function clearDraft()
	draft, selected, saved = Rules.copyBoard(s and s.board or {}), {}, {}
	hasLocalDraft = false
	note = ""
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
	table.insert(saved, Rules.copyBoard(draft))
	if #saved > 32 then
		table.remove(saved, 1)
	end
end

local function refresh(message)
	note = message or ""
	redrawBoard()
end

local function undo()
	if not canPlan() then return end
	if #saved > 0 then
		draft = table.remove(saved)
	end
	selected = {}
	Audio.play("click")
	refresh()
end

local function toggle(id)
	if not canPlan() then
		return
	end
	if selected[id] then
		selected[id] = nil
	else
		selected[id] = true
	end
	Audio.play("tileSelect")
	refresh()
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

local function clearDragVisuals(ps)
	local targetPs = ps or pressState
	if targetPs then
		if targetPs.ghost and targetPs.ghost.Parent then targetPs.ghost:Destroy() end
		if targetPs.dropHighlight and targetPs.dropHighlight.Parent then targetPs.dropHighlight:Destroy() end
		if targetPs.dropPill and targetPs.dropPill.Parent then targetPs.dropPill:Destroy() end
	end
end

local function cancelDrag()
	clearDragVisuals(pressState)
	pressState = nil
end

local function moveIds(idsToMove, dest, insertIdx, successMsg)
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
	local size = #moved
	if destGroup then
		for _, id in ipairs(destGroup.ids) do
			if not moveSet[id] then
				size += 1
			end
		end
	end
	if dest > 0 and size > 13 then
		Audio.play("error")
		refresh("한 조합은 최대 13개예요.")
		return false
	end
	remember()
	hasLocalDraft = true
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
		if #kept == 0 then
			table.remove(draft, idx)
			if dest > idx then dest -= 1 end
		elseif changed then
			draft[idx] = normalizeGroup(kept, g.ruleId, g.jokers, g.owner)
		end
	end
	if dest == 0 then
		positions.board = math.huge
		table.insert(draft, normalizeGroup(moved, nil, nil, s.seat))
	elseif dest > 0 and draft[dest] then
		local g = draft[dest]
		local merged = table.clone(g.ids)
		local at = if adjustedInsert then math.clamp(adjustedInsert, 1, #merged + 1) else (#merged + 1)
		for i, id in ipairs(moved) do
			table.insert(merged, at + i - 1, id)
		end
		draft[dest] = normalizeGroup(merged, g.ruleId, g.jokers, g.owner)
	end
	selected = {}
	Audio.play("tilePlace")
	refresh(successMsg or "")
	return true
end

local function move(dest)
	local list = {}
	for id in pairs(selected) do
		table.insert(list, id)
	end
	table.sort(list)
	return moveIds(list, dest)
end

local function splitOrPeel()
	if not canPlan() then return end
	local selList = {}
	for id in pairs(selected) do table.insert(selList, id) end
	table.sort(selList)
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
				if #g.ids >= 4 and posIdx >= 2 and posIdx <= #g.ids - 1 then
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
		-- Hand tile: smart quick-attach to first valid table group extension, else drop onto felt
		for idx, g in ipairs(draft) do
			if #g.ids < 13 then
				local merged = table.clone(g.ids)
				table.insert(merged, id)
				if Rules.inferBinding(merged, tiles, owned, activeCombos, g.ruleId, g.jokers) then
					moveIds({ id }, idx, nil, "조합에 바로 붙였어요!")
					return
				end
			end
		end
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
	for _, gr in ipairs(groupRects) do
		if not (ps.isGroup and gr.idx == ps.sourceGroupIdx) and insideGui(gr.frame, screenPos, 8) then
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
		return { kind = "felt", frame = feltBox, allowed = true }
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
	ps.ghost.Position = UDim2.fromOffset(screenPos.X - origin.X - 22, screenPos.Y - origin.Y - 28)
	local hit = hitTestDrop(screenPos, ps)
	ps.target = hit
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
	pill.Position = UDim2.fromOffset(screenPos.X - origin.X - 63, screenPos.Y - origin.Y - 56)
	local pst = pill:FindFirstChildOfClass("UIStroke")
	if pst then pst.Color = tint end
	plbl.Text = msg
	plbl.TextColor3 = tint
end

local function finishDrag(ps)
	clearDragVisuals(ps)
	if not ps.dragging then
		if not ps.isGroup and ps.primaryId then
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
		if ps.isGroup then
			return
		end
		if ps.sourceGroupIdx > 0 and draft[ps.sourceGroupIdx] and #draft[ps.sourceGroupIdx].ids == 1 and #ps.ids == 1 then
			return
		end
		moveIds(ps.ids, 0, nil, "테이블에 따로 떼어놓았어요")
	end
end

local function attachTileGestures(btnObj, id, groupIdx)
	if not canPlan() then return end
	btnObj.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			local dragList = {}
			if selected[id] then
				for sid in pairs(selected) do table.insert(dragList, sid) end
				table.sort(dragList)
			else
				dragList = { id }
			end
			local p = Vector2.new(inp.Position.X, inp.Position.Y)
			pressState = {
				ids = dragList,
				primaryId = id,
				sourceGroupIdx = groupIdx,
				isGroup = false,
				startPos = p,
				lastPos = p,
				inputObj = inp,
				dragging = false,
			}
		end
	end)
	btnObj.MouseButton2Click:Connect(function()
		quickActionRightClick(id, groupIdx)
	end)
end

local function attachGroupDrag(gripObj, groupIdx, ids)
	if not canPlan() then return end
	gripObj.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			local p = Vector2.new(inp.Position.X, inp.Position.Y)
			pressState = {
				ids = table.clone(ids),
				primaryId = nil,
				sourceGroupIdx = groupIdx,
				isGroup = true,
				startPos = p,
				lastPos = p,
				inputObj = inp,
				dragging = false,
			}
		end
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

local function hint()
	if not canPlan() then return end
	local proposal = Rules.hint(s.board, s.hand or {}, tiles, owned, activeCombos, s.specialRem or {}, s.seat)
	if not proposal then
		Audio.play("error")
		refresh(if myTurn() then "추천 조합이 없어요. 직접 재배치하거나 패 먹기를 누르세요." else "현재 손패 기준 추천 조합이 없어요.")
		return
	end
	remember()
	hasLocalDraft = true
	draft, selected = proposal, {}
	positions.board = math.huge
	Audio.play("tilePlace")
	refresh(if myTurn() then "추천 배치를 확인하고 제출하세요." else "미리 구상 완료! 내 차례가 되면 바로 제출할 수 있어요.")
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
	local orig = root.Position
	root.Position = UDim2.new(0.5, mag, 0.5, math.floor(mag * 0.6))
	K.tween(root, { Position = orig }, if punch then 0.22 else 0.16)
end

local function eventBurstLabel(ev)
	if ev.kind == "attack" then
		return "+" .. tostring(ev.amount or 0) .. "장!"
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

local function dispatchEvent(ev)
	local cardDef = if ev.source then (C.byId[ev.source] or C.comboById[ev.source]) else nil
	local p = if ev.seat then s.players[ev.seat] else nil
	local who = if p then p.name else ""
	local tint = eventTint(ev)
	local isAugment = ev.source and (string.sub(ev.source, 1, 1) == "A" or string.sub(ev.source, 1, 1) == "C")
	local isBig = ev.isCollab == true
		or ev.kind == "collab_unlock"
		or ev.kind == "round_win"
		or ev.kind == "match_win"
		or (ev.tier or 0) >= 4

	if ev.source and (ev.seat == s.seat or ev.from == s.seat) then
		recentTriggered[ev.source] = os.clock() + 2.2
	end

	if ev.kind == "match_win" or ev.kind == "round_win" then
		Audio.play("victory")
	elseif ev.kind == "collab_unlock" or (ev.isCollab and ev.kind == "combo") then
		Audio.play("combo")
	elseif (ev.tier or 0) >= 4 and isAugment then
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

	if isBig then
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

	if ev.kind == "attack" and ev.from and ev.seat and scoreRects[ev.from] and scoreRects[ev.seat] then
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

local function processEvents(newEvents)
	if not newEvents then return end
	local batch = {}
	for _, ev in ipairs(newEvents) do
		if ev.seq and ev.seq > lastEventSeq then
			lastEventSeq = ev.seq
			table.insert(batch, ev)
		end
	end
	for idx, ev in ipairs(batch) do
		local delay = math.min(0.9, (idx - 1) * 0.14)
		if delay == 0 then
			dispatchEvent(ev)
		else
			task.delay(delay, function()
				if s then dispatchEvent(ev) end
			end)
		end
	end
end

local function formatMMSS(sec)
	sec = math.max(0, math.ceil(sec))
	return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function header()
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

	local bw = if port then 54 else 72
	local bx = W - P - bw * 5 - 24
	btn(page, bx, 11, bw, 42, if Audio.isBgmEnabled() then "♪켬" else "♪끔", "quiet", function()
		Audio.setBgmEnabled(not Audio.isBgmEnabled())
		render()
	end, 12)
	btn(page, bx + bw + 6, 11, bw, 42, if Audio.isSfxEnabled() then "음켬" else "음끔", "quiet", function()
		Audio.setSfxEnabled(not Audio.isSfxEnabled())
		render()
	end, 12)
	btn(page, bx + (bw + 6) * 2, 11, bw, 42, if reduceMotion then "연출끔" else "연출켬", "quiet", function()
		reduceMotion = not reduceMotion
		render()
	end, 12)
	btn(page, bx + (bw + 6) * 3, 11, bw, 42, if port then "도감" else "콜라보", "quiet", function()
		openRecipes()
	end, 13)
	btn(page, bx + (bw + 6) * 4, 11, bw, 42, if port then "규칙" else "도움말", "quiet", function()
		show("help")
	end, 13)
	barWidth = inner
	box(page, P, 62, inner, 5, c.tile, 3)
	bar = box(page, P, 62, inner, 5, c.accent, 3)
end

local function scores()
	scoreRects = {}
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
		K.avatar(face, 10, 8, sz, i)
		local tx = sz + 18
		local tag = if i == s.seat then " · 나" elseif isTarget then " · 표적" elseif p.disconnected then " · 이탈" else ""
		text(face, tx, 4, sw - tx - 66, 22, p.name .. tag, 15, if isTarget then c.danger else c.white)
		text(face, sw - 64, 4, 54, 22, p.vp .. "/" .. tgt, 16, if p.vp >= tgt - 1 then c.gold else c.sub, "right", "display")
		local stats = p.count .. "장 " .. p.gold .. "G 증강" .. #p.build
			.. (if p.vault and p.vault > 0 then " 금고" .. p.vault else "")
			.. (if p.shield > 0 then " 방" .. p.shield else "")
			.. (if p.reflect > 0 then " 반" .. p.reflect else "")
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
	if not me then return topY end
	local ids = table.clone(me.build or {})
	if me.tempAugment then table.insert(ids, me.tempAugment) end
	local comboIds = me.combos or {}
	if #ids == 0 and #comboIds == 0 then return topY end
	local h = 34
	local w = W - P * 2
	local strip = box(page, P, topY, w, h, c.deep, 10)
	strip.BackgroundTransparency = 0.25
	K.stroke(strip, c.edge, 1, 0.5)
	text(strip, 10, 0, 56, h, "내 증강", 12, c.dim, "left", "bold")
	local x = 68
	local maxW = w - 10
	local nowT = os.clock()
	for _, cid in ipairs(comboIds) do
		local cdef = C.comboById[cid]
		if cdef and x + 104 <= maxW then
			local hot = recentTriggered[cid] and recentTriggered[cid] > nowT
			local cw = math.min(118, math.max(76, #cdef.name * 10 + 24))
			local chip = K.hit(strip, x, 4, cw, h - 8, function()
				openRecipes()
			end, 7)
			chip.BackgroundColor3 = if hot then c.accent:Lerp(c.purple, 0.45) else c.purple:Lerp(c.deep, 0.55)
			chip.BackgroundTransparency = if hot then 0.0 else 0.1
			local tint = if hot then c.accent elseif cdef.tier >= 3 then K.grades[4] else c.purple
			K.stroke(chip, tint, if hot then 2.6 else 1.5, if hot then 0.0 else 0.1)
			text(chip, 4, 0, cw - 8, h - 8, "★ " .. cdef.name, 11, if hot then c.deep else c.white, "center", "bold")
			chipRefs[cid] = chip
			x += cw + 5
		end
	end
	for _, id in ipairs(ids) do
		local def = C.byId[id]
		if def and x + 70 <= maxW then
			local isTemp = (id == me.tempAugment)
			local hot = recentTriggered[id] and recentTriggered[id] > nowT
			local isUsable = def.kind ~= "passive"
				and canUseManual()
				and ((s.manualRem and s.manualRem[id]) or 0) > 0
				and not (s.used and s.used[id])
			local cw = math.min(110, math.max(66, #def.name * 9 + (if hot then 28 else 18)))
			local accent = K.grades[def.tier]
			local chip = K.hit(strip, x, 4, cw, h - 8, function()
				if isUsable then
					Audio.play("click")
					skill = id
					castMode = nil
					chosenTiles, refTile = {}, nil
					color, number, delta = 1, 1, 1
					target = s.selectedTarget
					show("cast")
				else
					openBuild(s.seat)
				end
			end, 7)
			chip.BackgroundColor3 = if hot then c.accent:Lerp(c.bg, 0.35) elseif isUsable then accent:Lerp(c.bg, 0.55) else c.tile
			chip.BackgroundTransparency = if hot then 0.0 else 0.12
			K.stroke(chip, if hot then c.accent else accent, if hot then 2.6 elseif isUsable then 2 else 1.1, if hot or isUsable then 0.0 else 0.35)
			local label = (if hot then "★" else "") .. (if isTemp then "임시:" else "") .. def.name
			text(chip, 4, 0, cw - 8, h - 8, label, 11, if hot or isUsable then c.white else accent, "center", "bold")
			chipRefs[id] = chip
			x += cw + 5
		end
	end
	return topY + h + 6
end

local function poster(v, w, h)
	local scaleArt = math.min(w / 650, h / 540)
	local art = box(v, (w - 650 * scaleArt) / 2, (h - 540 * scaleArt) / 2, 650, 540, nil)
	local u = Instance.new("UIScale")
	u.Scale = scaleArt
	u.Parent = art
	K.glow(art, 325, 243, 552, hex("9237FF"))
	K.sigil(art, 325, 234, 469, hex("E9AFFF"), 0.57, true)
	K.filigree(art, 143, 221, 364, c.accent)
	local title = box(art, 0, 7, 650, 190, nil)
	K.jewel(art, 325, 0, 31, hex("9E5DFF"))
	for i, word in ipairs({ "RUMMY", "CHAOS" }) do
		local y = (i - 1) * 89 - 11
		for _, j in ipairs({ 9, 5, 0 }) do
			text(
				title, 0, y + j, 650, 130, word, 106,
				if j == 9 then c.deep elseif j == 5 then (if i == 1 then c.edge else c.bronze) elseif i == 1 then hex("FFF4CA") else hex("FFC856"),
				"center", "royal"
			)
		end
	end
	for j, idx in ipairs({ 1, 4, 2, 3 }) do
		local dy = math.abs(j - 2.5) * 39
		local parent = box(art, 77 + (j - 1) * 116, 221 + dy, 142, 192, nil)
		parent.Rotation = (j - 2.5) * 13
		K.tile(parent, 0, 0, 142, 192, { n = 9, c = idx, joker = false }, nil)
		glide(parent, j)
	end
	text(art, 8, 489, 634, 43, "선택 " .. C.draftSeconds .. "초 · 턴 " .. C.turnSeconds .. "초 · " .. targetVP() .. "승제", 18, c.sub, "center")
end

local function lobby()
	local w = if port then W - 2 * P else 463
	local h = if port then math.min(H * 0.49, 620) else math.min(600, H - 97)
	local x = if port then P else W - P - w - 16
	local y = if port then H - h - 22 else (H - h + 53) * 0.5
	local left = box(page, P, 66, if port then W - 2 * P else x - P - 20, if port then y - 76 else H - 86, nil)
	poster(left, if port then W - 2 * P else x - P - 20, if port then y - 76 else H - 86)
	local v = box(page, x, y, w, h, c.base, 26)
	K.grad(v, hex("492869"), hex("1C0B35"))
	K.stroke(v, c.accent, 1.7, 0.18)
	K.trim(v, w, h, c.accent)
	text(v, 28, 19, w - 168, 48, "대기실", 31, c.white)
	K.pill(v, w - 134, 28, 106, 32, s.count .. " / 4명", c.accent, 16)
	text(v, 28, 67, w - 52, 25, "2명부터 방장 시작 · 4명 자동 시작", 16, c.sub, nil, "regular")
	local step = (h - 265) / 4
	for i, p in ipairs(s.players) do
		local yes = i <= s.count
		local row = box(v, 25, 104 + (i - 1) * step, w - 50, step - 9, if yes then c.tile else c.base, 14)
		if yes and i == s.seat then K.stroke(row, c.accent, 1, 0.52) end
		local sz = math.min(44, step - 22)
		K.avatar(row, 13, (step - 9 - sz) / 2, sz, i, not yes)
		text(row, sz + 28, 0, w - sz - 180, step - 9, if yes then p.name else "플레이어 대기 중", 17, if yes then c.white else c.dim)
		if yes then
			K.pill(row, w - 135, (step - 37) / 2, 69, 28, if i == 1 then "방장" elseif i == s.seat then "나" else "참가", K.seats[i], 14)
		end
	end
	if s.seat == 1 then
		btn(v, 25, h - 156, w - 50, 38, if s.testMode then "모드: 2승 테스트 (클릭 전환)" else "모드: 3승 정규 (클릭 전환)", "secondary", function()
			Audio.play("click")
			send("setMode", { testMode = not s.testMode })
		end, 15)
	end
	btn(
		v, 25, h - 106, w - 50, 60,
		if s.count < 2 then "친구를 기다리는 중" elseif s.seat == 1 then s.count .. "인 경기 시작  →" else "방장의 시작 대기 중",
		"primary",
		if s.seat == 1 and s.count >= 2 then function() Audio.play("click"); send("start", { size = s.count }) end else nil,
		20
	)
end

local function drawRail(parent, x, y, w, h)
	local active = myTurn()
	local canGold = canUseManual()
	local card = box(parent, x, y, w, h, c.base, 18)
	K.stroke(card, c.edge, 1, 0.52)
	text(card, 16, 8, 150, 28, "최근 기록", 15, c.sub)
	text(card, w - 125, 8, 110, 28, "더미 " .. s.pile .. "장", 14, c.dim, "right")
	if not port then
		local reserve = if active then 214 else 102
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
		local goldLabel = "⚡ 골드 전술 (" .. me.gold .. "G)" .. (if (s.pendingScryTokens or 0) > 0 then " · 탐색" .. s.pendingScryTokens else "")
		local gy = if port then 38 else (if active then h - 190 else h - 94)
		local gx = if port then 12 else 16
		local gw = if port then math.floor((w - 34) * 0.52) else w - 32
		btn(card, gx, gy, gw, 44, goldLabel, if canGold then "primary" else "quiet", if canGold then function() Audio.play("click"); show("gold") end else nil, 13)
		if not port and not active then
			text(card, 14, h - 42, w - 28, 30, "내 턴 전 미리 구상·증강·골드 전술 가능 (B)", 11, c.accent, "center")
		end
	end
	if not active then
		return
	end
	local top = if port then 38 else h - 140
	if not port then
		box(card, 14, top - 4, w - 28, 1, c.edge)
	end
	local rx = if port then (math.floor((w - 34) * 0.52) + 22) else 16
	local rw = if port then (w - rx - 12) else w - 32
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
			text(card, rx, top + 70, rw, 48, "누르면 즉시 패를 1장 먹고 넘어갑니다. (P) · 골드 전술 (B)", 11, c.dim, nil, "regular", true)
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
	K.grad(v, c.felt, c.feltDark, 80)
	K.stroke(v, hex("B783CA"), 1.5, 0.22)
	local status
	if not active then
		if check.count > 0 and check.valid then
			status = "미리 구상 완료! (내 차례 되면 바로 제출 · " .. check.count .. "장)"
		elseif check.count > 0 and not check.valid then
			status = "구상 중 · " .. (check.error or "드래그해 조합 완성")
		elseif selection > 0 then
			status = selection .. "장 선택 · 드래그 / 묶기 / 떼기"
		else
			status = "드래그로 자유롭게 붙이기·떼기 · 우클릭 빠른 이동"
		end
	else
		status = if check.count > 0 and not check.valid then check.error
			elseif selection > 0 then selection .. "장 선택 · 드래그 / 새 조합 / 떼기"
			elseif check.valid then "제출 가능 · 내 타일 " .. (check.res and check.res.usedCount or check.count) .. "장"
			else "드래그·우클릭으로 패를 자유롭게 붙이고 떼세요"
	end
	local accent = if check.count > 0 and not check.valid then c.danger elseif check.valid then c.accent else c.sub
	text(v, 18, 9, 150, 31, if active then "공용 테이블" else "테이블 (구상 중)", 17, c.white)
	text(v, 170, 8, w - 188, 33, if note ~= "" then note else status, 13, if note ~= "" then c.gold else accent, "right")
	box(v, 15, 46, w - 30, 1, hex("704B89"))
	local usable = w - 35
	local pack, total = Layout.pack(draft, usable, if compact then 46 elseif port then 51 else 54)
	local area = K.scroll(v, 12, 52, w - 22, h - 59, total + 14, positions, "board")
	if #draft == 0 then
		text(area, 10, (h - 90) * 0.5, w - 42, 31, if active then "타일을 테이블로 끌어오거나 우클릭해 놓아보세요 (30점 제한 없음)" else "내 손패를 테이블로 끌어와 미리 구상해보세요", 16, c.sub, "center")
		return
	end
	for i, g in ipairs(draft) do
		local pos = pack[i]
		local state = check.states[i]
		local staging = (state == "error" and #g.ids <= 2)
		local invalidBig = (state == "error" and #g.ids >= 3)
		local tint = if invalidBig then c.danger elseif staging then hex("FFB95A") elseif g.ruleId then c.purple elseif state == "new" then c.accent else hex("6E4B8C")
		local bgCol = if invalidBig then c.red elseif staging then hex("3B2714") else hex("190C2E")
		local group = box(area, 4 + pos.x, 8 + pos.y, pos.w, pos.h, bgCol, 12)
		group.BackgroundTransparency = if state == "base" then 0.35 else 0.1
		K.stroke(group, tint, if state == "base" then 1 else 1.9, if state == "base" then 0.25 else 0.08)

		-- Whole-group drag grip handle (⋮⋮) on left edge
		local grip = K.hit(group, 2, 4, 14, pos.h - 8, if planning then function() end else nil, 6)
		grip.Name = "Grip " .. i
		grip.BackgroundColor3 = tint
		grip.BackgroundTransparency = if planning then 0.86 else 1
		local dotTint = if planning then tint:Lerp(c.white, 0.25) else c.dim
		for row = 0, 2 do
			local dy = (pos.h - 8) * 0.5 - 10 + row * 8
			for col = 0, 1 do
				box(grip, 3 + col * 5, dy, 3, 3, dotTint, 2)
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
				group, 18 + (j - 1) * pos.step, 8, pos.step - 4, pos.h - 16, t,
				if planning then function() end else nil,
				selected[id], check.private[id], false, sub
			)
			if planning then
				attachTileGestures(tileBtn, id, i)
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
			text(badge, 0, 0, 22, 16, "✓", 11, c.night, "center", "display").ZIndex = 4
		end

		local sx = pos.w - 42
		if planning then
			local add = K.hit(group, sx, 7, 36, pos.h - 14, function() move(i) end, 9)
			add.BackgroundColor3 = if selection > 0 then c.accent else c.tile
			add.BackgroundTransparency = if selection > 0 then 0.02 else 0.34
			local colorPlus = if selection > 0 then c.night elseif invalidBig then c.danger elseif staging then hex("FFB95A") else c.sub
			box(add, 10, (pos.h - 17) / 2, 16, 3, colorPlus, 2)
			box(add, 16.5, (pos.h - 30) / 2, 3, 16, colorPlus, 2)
		else
			text(group, sx, 0, 36, pos.h, #g.ids .. "장", 12, c.dim, "center")
		end
	end
end

local function rack(parent, x, y, w, h, check, selection)
	local v = box(parent, x, y, w, h, c.base, 18)
	rackBox = v
	K.stroke(v, c.edge, 1, 0.5)
	local hand = Layout.order(s.hand or {}, check.placed, tiles, byNumber)
	local title = if not me then "관전 중" else "내 손패 " .. #hand .. "장"
	text(v, 18, 5, 145, 34, title, 18, c.white)
	if not me then return end
	local extraInfo = ""
	if (s.pendingFreeConvert or 0) > 0 then extraInfo ..= "자유변환 " .. s.pendingFreeConvert .. "  " end
	if (s.pendingHalfConvert or 0) > 0 then extraInfo ..= "반자유변환 " .. s.pendingHalfConvert .. "  " end
	if (s.pendingScryTokens or 0) > 0 then extraInfo ..= "탐색권 " .. s.pendingScryTokens .. "  " end
	if extraInfo == "" then
		extraInfo = if selection > 0 then selection .. "장 선택 · 테이블로 드래그" elseif #me.names > 0 then table.concat(me.names, " · ") else "증강 " .. #me.build .. "개 · 우클릭 자동 붙이기"
	end
	text(v, 150, 5, w - 410, 34, extraInfo, 13, c.accent)
	local sw = if port then 96 else 108
	for j, mode in ipairs({ "색상순", "숫자순" }) do
		local chosenMode = (j == 2) == byNumber
		local tab = K.hit(v, w - 16 - (3 - j) * (sw + 5), 6, sw, 31, function()
			Audio.play("click")
			byNumber = j == 2
			positions.hand = 0
			refresh()
		end, 8)
		tab.BackgroundColor3 = if chosenMode then c.raised else c.tile
		tab.BackgroundTransparency = if chosenMode then 0 else 0.65
		text(tab, 0, 0, sw, 31, mode, 14, if chosenMode then c.accent else c.dim, "center")
	end
	local maxHeight = h - 44
	local rows = if port then 2 else 1
	local th = math.min(89, math.floor(maxHeight / rows) - 12)
	local tw = math.floor(th * 0.79)
	local step = tw + (if port then 10 else 12)
	local columns = math.max(1, math.floor((w - 26) / step))
	local stride = th + 12
	local countRows = math.ceil(#hand / columns)
	local list = K.scroll(v, 9, 41, w - 18, maxHeight, countRows * stride + 2, positions, "hand")
	for i, id in ipairs(hand) do
		local row = math.floor((i - 1) / columns)
		local n = math.min(columns, #hand - row * columns)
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
	end
	if #hand == 0 then
		text(list, 0, 6, w - 18, maxHeight - 10, if check.valid and myTurn() then "제출하면 판 승리! (반사 주의)" else "모든 손패를 구상에 배치했어요", 17, c.accent, "center")
	end
end

redrawBoard = function()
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
	local u = math.floor((rest - 16) * 0.30)
	local canUseSkill = canUseManual() and ((s.pendingFreeConvert or 0) > 0 or (s.pendingHalfConvert or 0) > 0)
	if not canUseSkill and canUseManual() then
		for id, rem in pairs(s.manualRem or {}) do
			if rem > 0 and not (s.used and s.used[id]) then canUseSkill = true; break end
		end
	end
	action(u, if myTurn() then "추천 배치" else "추천 구상", "rune", hint, 14)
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
		local mark = if owned[rid] then "✓" elseif rid == id then "★" else "·"
		table.insert(reqNames, mark .. C.byId[rid].name)
	end
	local headerTxt = if nextRecipe.left == 1 and not owned[id]
		then "★ 지금 고르면 즉시 완성!  " .. rec.name
		elseif nextRecipe.left == 0 then "★ 완성된 콜라보  " .. rec.name
		elseif collabHint then "★ 콜라보 보장!  " .. rec.name .. " (" .. nextRecipe.have .. "/" .. #rec.requiredIds .. ")"
		else "연계 콜라보: " .. rec.name .. " (" .. nextRecipe.have .. "/" .. #rec.requiredIds .. ")"
	local accent = if nextRecipe.left <= 1 or collabHint then c.accent else K.grades[math.clamp(rec.tier + 1, 1, 4)]
	return {
		header = headerTxt,
		reqs = table.concat(reqNames, "  +  "),
		desc = rec.desc,
		accent = accent,
		hot = nextRecipe.left <= 1 or collabHint == true,
	}
end

local function cardView(v, w, h, o, isDraft)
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
	K.pill(content, if port then m.icon.x + m.icon.w + 10 else 12, 10, pillW, 22, C.tierCodes[t] .. " · " .. catName, accent, 11)

	if not isDraft then
		local locked = o.locked == true
		local lockBtn = btn(content, w - 66, 9, 54, 22, if locked then "🔒잠김" else "잠금", if locked then "primary" else "quiet", function()
			Audio.play("click")
			send("toggleLock", { slot = o.slot })
		end, 10)
		lockBtn.ZIndex = 4
		text(content, w - 118, 10, 48, 22, kindTag, 11, c.sub, "right")
	else
		text(content, w - 116, 10, 104, 22, kindTag .. " · " .. (if card.kind == "passive" then "자동" else "수동"), 11, c.sub, "right")
	end

	K.emblem(content, m.icon.x, m.icon.y, m.icon.w, card, accent)
	local titleAlign = if m.compactHead then "left" else "center"
	local titleSize = if port then 18 elseif m.compactHead then 16 elseif compact then 19 else 21
	text(content, m.title.x, m.title.y, m.title.w, m.title.h, card.name, titleSize, c.white, titleAlign, "display")
	if not port then
		local condLbl = text(content, m.cond.x, m.cond.y, m.cond.w, m.cond.h, card.condition or "", 11, accent, titleAlign, "bold")
		condLbl.TextTruncate = Enum.TextTruncate.AtEnd
	else
		local condLbl = text(content, m.cond.x, m.cond.y, m.cond.w, m.cond.h, card.condition or "", 11, accent, "left", "regular")
		condLbl.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local descBox = box(content, m.desc.x, m.desc.y, m.desc.w, m.desc.h, nil)
	descBox.ClipsDescendants = true
	local descLbl = text(descBox, 0, 0, m.desc.w, m.desc.h, card.desc, m.descFontSize, c.white, if port or m.compactHead then "left" else "center", "regular", true)
	descLbl.TextYAlignment = if port or m.compactHead then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center

	local sbox = K.hit(content, m.syn.x, m.syn.y, m.syn.w, m.syn.h, if syn then function() openRecipes(id) end else nil, 9)
	sbox.ClipsDescendants = true
	sbox.BackgroundColor3 = if syn and syn.hot then c.gold:Lerp(c.deep, 0.78) else c.deep
	sbox.BackgroundTransparency = 0.22
	if syn then
		K.stroke(sbox, syn.accent, if syn.hot then 1.8 else 1.2, 0.18)
		text(sbox, 8, 3, m.syn.w - 16, 16, syn.header, m.synFontSize, syn.accent, "left", "display")
		if port or m.syn.h < 68 then
			local detail = text(sbox, 8, 19, m.syn.w - 16, m.syn.h - 22, syn.reqs .. " → " .. syn.desc, m.synFontSize, c.sub, "left", "regular", true)
			detail.TextYAlignment = Enum.TextYAlignment.Top
		else
			text(sbox, 8, 20, m.syn.w - 16, 16, syn.reqs, m.synFontSize, c.white, "left", "bold")
			local detail = text(sbox, 8, 38, m.syn.w - 16, m.syn.h - 42, syn.desc, m.synFontSize, c.sub, "left", "regular", true)
			detail.TextYAlignment = Enum.TextYAlignment.Top
		end
	else
		K.stroke(sbox, c.edge, 1, 0.55)
		text(sbox, 6, 0, m.syn.w - 12, m.syn.h, "독립 효과 (콜라보 없음)", if m.syn.h < 40 then 11 else 12, c.dim, "center")
	end

	btn(content, m.btn.x, m.btn.y, m.btn.w, m.btn.h, actionLabel, style, onAct, if port or m.btn.h < 40 then 13 else 15)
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
		K.avatar(v, 12, (h - 38) / 2, 38, r.seat)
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
	local y = if s.phase == "draft1" or s.phase == "draft2" then 80 else resultRows(78, if compact then 56 else 64)
	if not me or me.ready then
		local start = y + 26
		text(page, P, start, w, 56, if me then "선택/준비 완료 (" .. doneCnt .. "/" .. totalCnt .. "명)" else "관전 중", 30, c.accent, "center")
		text(page, P, start + 58, w, 36, "모두 선택하면 즉시 다음 단계로 넘어갑니다!", 17, c.sub, "center")
		return
	end
	if isDraft then
		local title = if s.phase == "draft1" then "초반 무료 증강 1/2 (빌드 핵심)"
			elseif s.phase == "draft2" then "초반 무료 증강 2/2 (콜라보 보장)"
			else "판 종료 무료 증강 (" .. C.draftSeconds .. "초)"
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

	-- Active 4-slot Shop + Consumables + Sell + Lock!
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
		local ch = 196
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

	-- Consumable Shop Item Bar (4 items)
	local itemY = H - 118
	local items = C.shopItems or {}
	if #items > 0 then
		local iw = math.floor((w - 8 * (#items - 1)) / #items)
		for idx, it in ipairs(items) do
			local bought = s.shopItemsBought and s.shopItemsBought[it.id] == true
			local afford = me.gold >= it.cost
			local capTxt = if bought then it.name .. " ✓" else it.name .. " (" .. it.cost .. "G)"
			local style = if bought then "quiet" elseif it.id == "pack" then "ability" elseif afford then "rune" else "quiet"
			btn(page, P + (idx - 1) * (iw + 8), itemY, iw, itemBarH, capTxt, style, if not bought and afford then function()
				if it.id == "pack" and #me.build >= C.limit then
					pendingReplace = { op = "buyItem", item = "pack", augId = nil, accept = true }
					show("replace")
				else
					Audio.play("shopBuy")
					send("buyItem", { item = it.id })
				end
			end else nil, if port then 11 else 13)
		end
	end

	-- Bottom 4-button action bar
	local yy = H - 62
	local rr = if (s.freeRerolls or 0) > 0 then "무료 " .. s.freeRerolls .. "회" else C.rerollCost .. "G"
	local bw1 = math.floor((w - 30) * 0.24)
	local bw2 = math.floor((w - 30) * 0.22)
	local bw3 = math.floor((w - 30) * 0.22)
	local bw4 = w - bw1 - bw2 - bw3 - 30
	btn(page, P, yy, bw1, 50, "리롤 (" .. rr .. ")", "secondary", if (s.freeRerolls or 0) > 0 or me.gold >= C.rerollCost then function() Audio.play("reroll"); send("reroll") end else nil, if port then 12 else 15)
	btn(page, P + bw1 + 10, yy, bw2, 50, "증강 판매 (+G)", "red", if #me.build > 0 then function() Audio.play("click"); show("sell") end else nil, if port then 12 else 15)
	btn(page, P + bw1 + bw2 + 20, yy, bw3, 50, "내 콜라보 (" .. #me.combos .. ")", "ability", function() openRecipes() end, if port then 12 else 15)
	btn(page, P + bw1 + bw2 + bw3 + 30, yy, bw4, 50, "준비 완료 →", "primary", function() Audio.play("click"); send("ready") end, if port then 14 else 17)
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
	K.grad(panel, hex("442468"), hex("1A0B30"), 75)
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
	{ "판과 승점", "4인 기본, 12장 배분, 최초 30점 제한 없음. 손패 0장 1위만 +1점, 먼저 3점(테스트 2점)이면 우승." },
	{ "자유 패 조작", "타일(또는 왼쪽 ⋮⋮ 손잡이로 조합 전체)을 끌어 빈 테이블·다른 조합·손패로 자유롭게 이동하세요! 우클릭 시 손패는 자동 붙이기/내려놓기, 테이블 타일은 복귀·떼어놓기." },
	{ "떼기/쪼개기", "4장 이상 조합의 가운데 타일 1장을 선택하고 X(또는 떼기/쪼개기)를 누르면 두 묶음으로 쪼개집니다. 1~2장 임시 배치는 주황색 '작업 중'으로 표시됩니다." },
	{ "타이머", "증강 선택/상점 각 " .. C.draftSeconds .. "초(모두 완료 시 즉시 진행). 플레이어 턴 " .. C.turnSeconds .. "초(패 먹기/턴 넘기기 시 즉시 다음 턴). 판 전체 " .. C.roundSeconds .. "초." },
	{ "상점 활성화", "4칸 진열, 기본 무료 리롤 1회, 🔒 잠금(리롤·다음 상점 유지), 증강 판매(+G), 하단 소비 아이템 4종(변환권·탐색권·조커·미스터리 팩)을 활용하세요!" },
	{ "골드 전술 상점", "판 진행 중에도 B(또는 우측 골드 전술 버튼)로 3장 탐색 교체·반자유 변환권·긴급 방어막·미니 폭탄·황금 조커 연성을 즉시 사용할 수 있습니다. (내 턴 아니어도 가능)" },
	{ "패 탐색(보고 고르기)", "삼지선다·타일 교체 탐색·색상 탐색기·운명의 서고 발동 시 중앙에 3~5장 선택창이 열리며 원하는 1장을 골라 가져옵니다." },
	{ "미리 구상/증강", "내 턴이 아니어도 손패를 미리 묶어 구상하고, 수동 증강·변환권·골드 전술을 미리 사용할 수 있습니다! (확정 제출·패 먹기만 내 턴)" },
	{ "조커/특수", "일반 조합당 조커 최대 1개·실제 타일 2개 이상. 색맹·평행세계·무한 순환·2장 콤보 등 강력한 규칙 파괴는 초월(X) 등급입니다." },
	{ "단축키", "H 추천 · G 묶기 · X 떼기/쪼개기 · R 손패 복귀 · Z 되돌리기 · A 능력/변환 · B 골드 전술 · P 패 먹기 · Enter 제출 · Esc 닫기" },
}

local function startCast(id, mode)
	Audio.play("click")
	skill = id
	castMode = mode
	chosenTiles = {}
	refTile = nil
	color, number, delta = 1, 1, 1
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
	local listIds = table.clone(p.build)
	if p.tempAugment then table.insert(listIds, p.tempAugment) end
	local rowH = 84
	local area = K.scroll(v, 17, yOff, w - 34, h - yOff - 16, rowH * #listIds + 6, positions, "build" .. seat)
	for i, id in ipairs(listIds) do
		local card = C.byId[id]
		local isTemp = (id == p.tempAugment)
		local row = box(area, 4, 4 + (i - 1) * rowH, w - 50, rowH - 8, c.tile, 12)
		local accent = K.grades[card.tier]
		K.emblem(row, 8, 10, 56, card, accent)
		text(row, 74, 8, 220, 26, card.name .. (if isTemp then " (임시)" else ""), 16, accent)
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
	text(v, 22, 74, w - 44, 30, "보유 상한(10개): 교체할 기존 증강체 선택 (환불 없음)", 16, c.gold)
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

local function sellView(v, w, h)
	if not me then return end
	text(v, 22, 74, w - 44, 28, "보유 증강 판매  ·  현재 " .. me.gold .. "G  (" .. #me.build .. "/" .. C.limit .. ")", 17, c.gold)
	text(v, 22, 102, w - 44, 22, "판매가: 실버 2G · 골드 3G · 프리즘 6G · 초월 9G (즉시 보상 재획득 불가)", 12, c.sub)
	local area = K.scroll(v, 18, 134, w - 36, h - 150, #me.build * 80 + 6, positions, "sell")
	if #me.build == 0 then
		text(area, 0, 40, w - 52, 40, "판매할 증강체가 없어요.", 16, c.dim, "center")
		return
	end
	for i, id in ipairs(me.build) do
		local def = C.byId[id]
		local refund = (C.sellPrices and C.sellPrices[def.tier]) or 2
		local row = box(area, 4, 4 + (i - 1) * 80, w - 50, 72, c.tile, 12)
		local accent = K.grades[def.tier]
		K.emblem(row, 8, 10, 52, def, accent)
		text(row, 70, 8, 200, 26, def.name .. " (" .. C.tierCodes[def.tier] .. ")", 15, accent)
		text(row, 70, 36, 200, 20, C.categories[def.category] or "", 11, c.dim)
		text(row, 272, 6, w - 438, 60, def.desc, 11, c.sub, nil, "regular", true)
		btn(row, w - 158, 16, 98, 40, "+" .. refund .. "G 판매", "primary", function()
			Audio.play("gold")
			send("sell", { id = id })
		end, 13)
	end
end

local function goldShopView(v, w, h)
	if not me then return end
	local canUse = canUseManual()
	local discTxt = if activeCombos.C043 then " · 황금 백화점 -2G 할인!" elseif owned.A105 then " · 전술 보급상 -1G 할인!" else ""
	text(v, 22, 74, w - 44, 28, "보유 골드: " .. me.gold .. "G" .. discTxt, 19, c.gold, "left", "display")
	text(v, 22, 104, w - 44, 22, "내 턴이 아니어도 사용 가능! (단축키 B · 최소 비용 1G)", 12, c.sub)
	local yOff = 136
	if (s.pendingScryTokens or 0) > 0 then
		btn(v, 22, yOff, w - 44, 44, "무료 3장 탐색권 사용 (보유 " .. s.pendingScryTokens .. "장) — 더미 3장 보고 1장 교체", "rune", if canUse then function()
			startCast(nil, "gold_scry_token")
		end else nil, 14)
		yOff += 54
	end
	local acts = C.goldActions or {}
	local rowH = 82
	local area = K.scroll(v, 18, yOff, w - 36, h - yOff - 16, #acts * rowH + 6, positions, "goldShop")
	for i, act in ipairs(acts) do
		local info = s.goldActionRem and s.goldActionRem[act.id]
		local rem = if info then info.rem else (act.max or 1)
		local cost = if info then info.cost else act.cost
		local ok = canUse and rem > 0 and me.gold >= cost
		local row = box(area, 4, 4 + (i - 1) * rowH, w - 50, rowH - 8, if ok then c.tile else c.deep, 12)
		K.stroke(row, if ok then c.gold else c.edge, if ok then 1.6 else 1, 0.3)
		text(row, 16, 8, 250, 26, act.name, 16, if ok then c.accent else c.dim, "left", "display")
		text(row, 16, 36, 250, 22, "이번 판 남은 횟수: " .. rem .. "/" .. (act.max or 1), 12, if rem > 0 then c.sub else c.danger)
		text(row, 264, 10, w - 454, 54, act.desc, 12, c.sub, nil, "regular", true)
		local lbl = if rem <= 0 then "완료" elseif me.gold < cost then cost .. "G 부족" else cost .. "G 사용"
		btn(row, w - 180, 16, 120, 42, lbl, if ok then "primary" else "quiet", if ok then function()
			if act.kind == "instant" then
				show(nil)
				Audio.play("gold")
				send("goldAction", { kind = act.id })
			else
				startCast(nil, "gold_" .. act.id)
			end
		end else nil, 14)
	end
end

local function recipes(v, w, h)
	local all = Layout.recipes(C.combos, owned, focusRecipe)
	local items = {}
	for _, item in ipairs(all) do
		if filter == 0 or filter == item.recipe.tier then table.insert(items, item) end
	end
	local tw = (w - 76) / 4
	for i, name in ipairs({ "전체", "일반", "특수", "초월" }) do
		btn(v, 23 + (i - 1) * (tw + 10), 74, tw, 38, name, if filter == i - 1 then "primary" else "secondary", function()
			Audio.play("click")
			filter = i - 1
			positions.combos = 0
			show("combos")
		end, 15)
	end
	local area = K.scroll(v, 18, 124, w - 36, h - 140, #items * 98 + 4, positions, "combos")
	for i, item in ipairs(items) do
		local def = item.recipe
		local row = box(area, 5, 4 + (i - 1) * 98, w - 56, 90, if item.left == 0 then c.active else c.tile, 12)
		local names = {}
		for _, id in ipairs(def.requiredIds) do
			table.insert(names, (if owned[id] then "✓" else "·") .. C.byId[id].name)
		end
		text(row, 14, 8, 210, 26, def.id .. " " .. def.name, 16, if item.left == 0 then c.accent else K.grades[def.tier + 1])
		text(row, 14, 38, 180, 24, ({ "일반", "특수", "초월" })[def.tier] .. " · 보유 " .. item.have .. "/" .. #def.requiredIds, 13, c.sub)
		text(row, 224, 6, w - 292, 26, table.concat(names, "  +  "), 13, c.white, nil, "bold", true)
		text(row, 224, 34, w - 292, 50, def.desc, 13, c.sub, nil, "regular", true)
	end
end

local function castView(v, w, h)
	local card = if skill then C.byId[skill] else nil
	local isGoldMode = castMode ~= nil and string.sub(castMode, 1, 5) == "gold_"
	local goldKind = if isGoldMode then string.sub(castMode, 6) else nil
	local kind = if castMode == "free" then "manual_free"
		elseif castMode == "half" then "manual_half"
		elseif isGoldMode then castMode
		else (card and card.kind)

	local heading, subDesc
	if card then
		heading, subDesc = card.name, card.desc
	elseif castMode == "free" then
		heading, subDesc = "자유 변환권", "손패 일반 타일 1개의 숫자와 색을 모두 변경 (내 턴 아니어도 사용 가능)"
	elseif castMode == "half" then
		heading, subDesc = "반자유 변환권", "손패 일반 타일 1개의 숫자 또는 색 중 하나 변경 (내 턴 아니어도 사용 가능)"
	elseif castMode == "gold_scry_token" then
		heading, subDesc = "3장 탐색권", "교체할 일반 손패 1장을 고르면 더미 3장 중 원하는 1장을 골라 바꿉니다."
	elseif castMode == "gold_scry" then
		heading, subDesc = "타일 3장 탐색 교체", "교체할 일반 손패 1장을 고르면 더미 3장 중 원하는 1장을 골라 바꿉니다."
	elseif castMode == "gold_joker" then
		heading, subDesc = "황금 조커 연성", "조커로 바꿀 일반 손패 1장을 선택하세요."
	elseif castMode == "gold_bomb" then
		heading, subDesc = "미니 폭탄 투척", "타일 2장 공격을 보낼 상대 표적을 선택하세요."
	else
		heading, subDesc = "능력 발동", ""
	end
	text(v, 22, 74, w - 44, 30, heading, 22, c.accent)
	text(v, 22, 106, w - 44, 36, subDesc, 14, c.sub, nil, "regular", true)

	local maxTilePick = if kind == "manual_exchange" or kind == "manual_twin" or kind == "manual_omni_copy" then 2
		elseif kind == "manual_color3" or kind == "manual_num3" then 3
		elseif kind == "manual_color" or kind == "manual_delta" or kind == "manual_half" or kind == "manual_free"
			or kind == "manual_joker_copy" or kind == "manual_scry_swap" or kind == "manual_scry_color"
			or kind == "manual_mirror" or kind == "gold_scry" or kind == "gold_scry_token" or kind == "gold_joker" then 1
		else 0
	local needsColor = kind == "manual_color" or kind == "manual_color3" or kind == "manual_free" or kind == "manual_half" or kind == "manual_scry_color"
	local needsNum = kind == "manual_num3" or kind == "manual_free" or kind == "manual_half" or kind == "manual_twin"
	local needsDelta = kind == "manual_delta"
	local needsTarget = kind == "manual_target" or kind == "gold_bomb"
	local needsRef = kind == "manual_omni_copy"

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
	elseif maxTilePick > 0 then
		text(v, 22, 146, w - 44, 22, (if needsRef then "기준 타일 1개 + 대상 2개 선택" else "일반 손패 " .. maxTilePick .. "개 선택"), 13, c.gold)
		local cols = math.max(1, math.floor((w - 58) / 58))
		local handArea = K.scroll(v, 22, 170, w - 44, 120, math.ceil(#s.hand / cols) * 72 + 4, positions, "castHand")
		for i, id in ipairs(s.hand) do
			local t = tiles[id]
			if not Rules.isJokerTile(t) then
				local isChosen = table.find(chosenTiles, id) ~= nil or refTile == id
				K.tile(handArea, 4 + (i - 1) % cols * 58, 6 + math.floor((i - 1) / cols) * 72, 50, 62, t, function()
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
			end
		end
	end

	local ry = 304
	if needsColor then
		local bw = (w - 52) / 4
		for i = 1, 4 do
			btn(v, 22 + (i - 1) * (bw + 4), ry, bw, 40, C.colors[i], if color == i then "primary" else "secondary", function()
				Audio.play("click")
				color = i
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
				show("cast")
			end, 14)
		end
		ry += 48
	end
	if needsDelta then
		local opts = if activeCombos.C018 then { -2, -1, 1, 2 } else { -1, 1 }
		local bw = (w - 46) / #opts
		for i, d in ipairs(opts) do
			btn(v, 22 + (i - 1) * bw, ry, bw - 6, 40, (if d > 0 then "+" else "") .. d, if delta == d then "primary" else "secondary", function()
				Audio.play("click")
				delta = d
				show("cast")
			end, 16)
		end
	end

	local readyCast = (not needsTarget or target ~= nil)
		and (maxTilePick == 0 or #chosenTiles == maxTilePick)
		and (not needsRef or refTile ~= nil)

	btn(v, 22, h - 74, 150, 50, "뒤로", "quiet", function() Audio.play("click"); show(if isGoldMode then "gold" else "skills") end, 16)
	btn(v, 186, h - 74, w - 208, 50, if readyCast then "발동 (롤백 불가)" else "선택 완료 필요", "ability", if readyCast then function()
		local payload = {}
		if isGoldMode then
			payload.kind = goldKind
			payload.tile = chosenTiles[1]
			payload.target = target
			show(nil)
			Audio.play(if goldKind == "bomb" then "attack" elseif goldKind == "joker" then "joker" else "gold")
			send("goldAction", payload)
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
		help = "플레이 방법 (v3.0)",
		combos = "콜라보 도감 (" .. #C.combos .. "종)",
		skills = "내 증강체 · 변환권",
		cast = "능력 발동",
		build = "보유 증강체",
		replace = "증강 교체 (상한 10개)",
		sell = "증강 판매",
		gold = "골드 전술 상점",
	})[which] or ""
	text(v, 23, 11, w - 248, 45, title, 23, c.white)
	dialogTimer = text(v, w - 216, 12, 83, 43, "", 19, c.gold, "center")
	btn(v, w - 118, 13, 97, 42, "닫기", "secondary", function() Audio.play("click"); show(nil) end, 16)
	box(v, 22, 65, w - 44, 1, c.edge)
	if which == "help" then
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
	elseif which == "sell" then
		sellView(v, w, h)
	elseif which == "gold" then
		goldShopView(v, w, h)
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
		text(page, 0, H / 2 - 28, W, 55, "RUMMY CHAOS v3.0 · 서버 연결 중", 22, c.accent, "center")
		return
	end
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
	local nextLayout = Layout.screen(size.X, size.Y)
	scale.Scale = nextLayout.scale
	if not layout or layout.w ~= nextLayout.w or layout.h ~= nextLayout.h then
		layout = nextLayout
		W, H, P, port, compact = layout.w, layout.h, layout.pad, layout.portrait, layout.compact
		root.Size = UDim2.fromOffset(W, H)
		positions = {}
		render()
	end
end

measure()
backdrop:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)

remote.OnClientEvent:Connect(function(update)
	local prevPhase = s and s.phase
	local prevRound = s and s.round
	local prevTurnId = s and s.turnId
	local prevSession = s and s.session
	local prevTurn = myTurn()
	local newStage = not s or prevSession ~= update.session or prevPhase ~= update.phase or prevRound ~= update.round
	local actionDone = newStage or prevTurnId ~= update.turnId
	local nextBoardSig = boardSignature(update.board)
	local boardChanged = (nextBoardSig ~= serverBoardSig)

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
		if modal ~= "help" and modal ~= "combos" then modal = nil end
		positions = {}
		animate = true
		clearDraft()
	elseif s.phase == "turn" then
		-- Reset draft after OUR own turn finishes; otherwise keep off-turn planning alive!
		if prevTurn and actionDone then
			clearDraft()
		elseif hasLocalDraft then
			reconcileDraft(s.board, s.hand, boardChanged)
		elseif actionDone or boardChanged then
			clearDraft()
		end
	end
	serverBoardSig = nextBoardSig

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

Input.InputBegan:Connect(function(input, processed)
	if processed or not s or Input:GetFocusedTextBox() then return end
	local key = input.KeyCode
	if key == Enum.KeyCode.Escape then
		if modal then Audio.play("click"); show(nil)
		elseif canPlan() then selected = {}; refresh() end
	elseif s.phase == "turn" and me and not modal then
		if key == Enum.KeyCode.H then hint()
		elseif key == Enum.KeyCode.Z then undo()
		elseif key == Enum.KeyCode.G then move(0)
		elseif key == Enum.KeyCode.X then splitOrPeel()
		elseif key == Enum.KeyCode.R then move(-1)
		elseif key == Enum.KeyCode.A then Audio.play("click"); show("skills")
		elseif key == Enum.KeyCode.B and canUseManual() then Audio.play("click"); show("gold")
		elseif key == Enum.KeyCode.P and myTurn() and not s.pendingDrawPick then
			Audio.play(if s.retryActive then "click" else "draw")
			send(if s.retryActive then "endRetry" else "draw")
		elseif key == Enum.KeyCode.Return and myTurn() then submit() end
	end
end)

Input.InputChanged:Connect(function(input)
	if not pressState or modal then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or (input.UserInputType == Enum.UserInputType.Touch and input == pressState.inputObj)
	then
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		if not pressState.dragging and (pos - pressState.startPos).Magnitude > 7 then
			pressState.dragging = true
		end
		if pressState.dragging then
			updateDragVisuals(pressState, pos)
		end
	end
end)

Input.InputEnded:Connect(function(input)
	if not pressState then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or (input.UserInputType == Enum.UserInputType.Touch and input == pressState.inputObj)
	then
		local ps = pressState
		pressState = nil
		finishDrag(ps)
	end
end)

RunService.Heartbeat:Connect(clock)
remote:FireServer({ op = "hello" })
