-- RUMMY CHAOS client UI: sound, skill cues, variable turn timers,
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
local Ink = require(script:WaitForChild("Ink"))
local MatchLog = require(script:WaitForChild("MatchLog"))
local HandTickets = require(script:WaitForChild("HandTickets"))
local Layout = require(script:WaitForChild("Layout"))
local Audio = require(script:WaitForChild("Audio"))
local Vfx = require(script:WaitForChild("Vfx"))
local Art = require(script:WaitForChild("Art"))
local Wardrobe = require(shared:WaitForChild("Wardrobe"))
local reactions = shared:WaitForChild("Reactions")
local Lounge = require(script:WaitForChild("Lounge"))
local Mobile = require(script:WaitForChild("Mobile"))
local Home = require(script:WaitForChild("Home"))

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
-- Every device draws right up to the top edge. Only camera cutouts and the home bar are avoided.
gui.ClipToDeviceSafeArea = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 3
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
if typeof(shared) == "Instance" then
	local locale = require(shared:WaitForChild("Locale"))
	local service = game:GetService("LocalizationService")
	Art.useLocalizedText = locale.language(service.RobloxLocaleId) ~= "ko"
	locale.bind(gui, service, Players.LocalPlayer)
end

-- An invisible probe of the free part of the system row. Its left edge tells how much of
-- the top-left corner the Roblox buttons (logo, menu, chat) occupy on this device.
local probe
do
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

local activation = require(script:WaitForChild("Activation"):WaitForChild("Controller")).new(
	vfxLayer, K, Art, Audio, C, function()
		return {
			w = W, h = H, felt = tableRect, seats = scoreRects, chips = chipRefs,
			pixelScale = scale.Scale, hudBottom = layout and layout.top,
			players = s.players, me = s.seat, tiles = tiles, empty = #draft == 0,
		}
	end
)
activation.review = require(script:WaitForChild("RoundReview"))
activation.low = touch
activation.occupied = Vfx.occupied
activation.folio = require(script:WaitForChild("Activation"):WaitForChild("Folio")).new(root, K, Art, C, Audio, activation.voice)
activation.vfx = Vfx
if RunService:IsStudio() then
	activation.preview = require(script:WaitForChild("Activation"):WaitForChild("Preview")).new(root, K, Art, Audio, C, Vfx, activation.voice)
end

local lounge = Lounge.new(send, function(which) show(which) end, function(item)
	if activation:recipe(item.id, s.seat) then return end
	activation:collab(item.id, "unlock", false)
	Vfx.finale(vfxLayer,W,H,{source=item.id,kind="collab_unlock",isCollab=true,tier=item.tier+1},item,"연습실 미리보기",reduceMotion,C,false,activation.view())
end)

local function myTurn()
	return s ~= nil and s.phase == "turn" and s.seat > 0 and s.active == s.seat
end

-- Use the same response window for the clock, touch actions and overlays.
local function shortTurn()
	return myTurn() and (s.turnDuration or C.turnSeconds) < C.turnSeconds
end

-- Allow planning melds during opponents' turns too!
local function canPlan()
	return s ~= nil and s.phase == "turn" and me ~= nil and not s.pendingDrawPick
end

-- Allow manual augments, conversions, and exchanges off-turn too!
local function canUseManual()
	if not s or s.phase ~= "turn" or not me or s.pendingDrawPick or (s.prison or 0) > 0 then
		return false
	end
	if myTurn() and (s.turnEdited or s.retryActive) then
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
	K.specialIndex=nil K.pendingSpecial=nil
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

local function refresh(message, selectionOnly)
	placement = nil
	eatArmed = false
	note = message or ""
	redrawBoard(selectionOnly)
end

local function undo()
	if K.pendingSpecial then
		K.pendingSpecial=nil
		K.specialIndex=nil
		selected={}
		refresh()
		return
	end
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
	if tiles[id] and tiles[id].sealed then return end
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
	refresh(nil, true)
end

local function clearDragVisuals(ps)
	if not ps then return end
	ps.cleared = true
	if ps.ghost then ps.ghost:Destroy() end
	if ps.insertLine then ps.insertLine:Destroy() end
	if ps.dropHighlight then ps.dropHighlight:Destroy() end
	if ps.dropPill then ps.dropPill:Destroy() end
	for _, button in ipairs(ps.lifted or {}) do
		if button.Parent then button.Visible = true end
	end
	ps.lifted = nil
end

local function cancelDrag()
	if gestures then gestures.cancel() end
end

local function moveIds(idsToMove, dest, insertIdx, successMsg, point)
	if not canPlan() then return false end
	if K.pendingSpecial then
		if dest==-1 then undo() end
		return false
	end
	if K.specialIndex then
		if dest==-1 then K.specialIndex=nil selected={} refresh() return true end
		for _,id in ipairs(idsToMove or {}) do if not selected[id] then mark(id) end end
		local msg,ok,_,preview=K.specialHint()
		if not ok then refresh(msg) return false end
		if K.specialIndex==11 then preview.ids={-11} preview.source=table.clone(preview.source) end
		K.pendingSpecial=preview
		selected={}
		Audio.play("tileSelect")
		refresh()
		return true
	end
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
		if tiles[id] and tiles[id].sealed then return false end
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
	if K.specialIndex then move(0) return end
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
	ghost.Visible = false
	ghost.ZIndex = 46
	ps.ghost, ps.lifted = ghost, {}
	-- The top face follows the pressed tile even for a selection of four
	-- or more. Keep the user's selection order intact for the actual drop.
	local showMax = math.min(3, #ps.ids)
	local top = ps.primaryId and table.find(ps.ids, ps.primaryId)
	for _, id in ipairs(ps.ids) do
		local source = activation.pieces[id]
		if source and source.Visible then table.insert(ps.lifted, source) end
	end
	for i = showMax, 1, -1 do
		local index = if not top then i elseif i == showMax then top elseif i >= top then i + 1 else i
		local t = if ps.ids[index]<0 then {special=-ps.ids[index]} else tiles[ps.ids[index]]
		if t then
			local mini = K.tile(ghost, (i - 1) * 15, (showMax - i) * 3, 52, 66, t, nil, true, false, false)
			if ps.cleared then return end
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
	ps.dropHighlight = hl
	hl.ZIndex = 44
	local bloom = K.halo(hl, 120, 120, c.accent, 0.05)
	if ps.cleared then return end
	if bloom then bloom.Size = UDim2.new(1, 14, 1, 14) end

	local pill = box(dragLayer, 0, 0, 126, 26, c.deep, 13)
	pill.Visible = false
	pill.Active = false
	ps.dropPill = pill
	pill.ZIndex = 54
	if not K.dress(pill, "chip", 126, 26, 1, K.rich(c.accent)) then K.stroke(pill, c.accent, 1.5, 0.1) end
	if ps.cleared then return end
	local plbl = text(pill, 4, 0, 118, 26, "", 12, c.accent, "center", "display")
	plbl.Active = false
	plbl.ZIndex = 55

	ps.insertLine = box(dragLayer,0,0,4,32,c.accent,2)
	ps.insertLine.Visible = false
	ps.insertLine.ZIndex = 45
	ps.dropPillText = plbl
	-- Swap visibility only after the preview is ready. The rack slot stays
	-- exactly where it was, including when a gesture is cancelled.
	for _, button in ipairs(ps.lifted) do button.Visible = false end
	ghost.Visible = true
	ps.ghost.Position = UDim2.fromOffset(ps.lastPos.X - origin.X - 22, ps.lastPos.Y - origin.Y - 28)
end

local function updateDragVisuals(ps, screenPos)
	local origin = dragLayer.AbsolutePosition
	ps.lastPos = screenPos
	if not ps.ghost then
		buildDragGhost(ps)
	end
	if ps.cleared or not ps.insertLine then return end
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
	plbl.Text = if hit.allowed then msg else "×  " .. msg
	plbl.TextColor3 = tint
end

local function finishDrag(ps)
	clearDragVisuals(ps)
	if K.pendingSpecial then return end
	if ps.primaryId and ps.primaryId<0 then
		local idx=-ps.primaryId
		if not ps.dragging then
			K.specialIndex=if K.specialIndex==idx then nil else idx
			Audio.play("tileSelect")
			refresh()
		elseif ps.target and (ps.target.kind=="felt" or ps.target.kind=="group") then
			K.specialIndex=idx
			move(0)
		end
		return
	end
	if not ps.dragging then
		if ps.isGroup then
			local full=true
			for _,id in ipairs(ps.ids) do if not selected[id] then full=false;break end end
			for _,id in ipairs(ps.ids) do if full then selected[id]=nil else mark(id) end end
			Audio.play("tileSelect")
			refresh(nil, true)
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
		-- A cancelled hand-only drag changes neither the draft nor its undo stack.
		if ps.sourceGroupIdx == 0 then
			local fromBoard = false
			for _, id in ipairs(ps.ids) do
				if currentCheck.placed[id] then fromBoard = true break end
			end
			if not fromBoard then return end
		end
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
	if K.pendingSpecial or not canPlan() then return end
	btnObj.InputBegan:Connect(function(inp)
		local dragList = {}
		if selected[id] then
			dragList = selectionList()
		else
			dragList = { id }
		end
		gestures.begin(inp, dragList, id, groupIdx, btnObj)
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
	if K.specialIndex then
		local msg,ok=K.specialHint()
		if not ok then refresh(msg) return end
		send("special",{index=K.specialIndex,ids=if K.pendingSpecial then K.pendingSpecial.source else selectionList()})
		K.specialIndex=nil K.pendingSpecial=nil
		table.clear(selected)
		refresh()
		return
	end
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
	if reduceMotion or not vfxLayer.Visible then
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
		return (if ev.sealTurns then "봉인 +" elseif ev.duplicate then "중복패 +" else "+") .. tostring(ev.amount or 0) .. "장"
	elseif ev.kind == "block" then
		return if ev.name then ev.name else "방어"
	elseif ev.kind == "reflect" then
		return "반사 +" .. tostring(ev.amount or 0)
	elseif ev.kind == "gold" then
		return "+" .. tostring(ev.amount or 0) .. "G"
	elseif ev.kind == "joker" then
		return "조커 +" .. tostring(ev.count or 1)
	elseif ev.kind == "time" then
		return if ev.seconds == 0 then "턴 봉인" else tostring(ev.seconds or 0) .. "초"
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
	elseif ev.kind == "time" or ev.kind == "round_win" or ev.kind == "match_win" or ev.kind == "luck" then
		return c.accent
	end
	return c.purple
end

local function dispatchEvent(ev, headline, live)
	activation:legacy(ev, headline, live)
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
		-- The result screen already has the cup and standings. A round
		-- only needs the winner and points, never a second full-screen cut.
		if ev.kind == "round_win" then Vfx.roundResult(vfxLayer, W, who, ev.text) end
		return
	elseif headline or ev.isCollab then
		-- Dedicated and shared scenes have already mixed one cue per recipe.
	elseif ev.jackpot then
		Audio.play("combo", nil, 0.45)
	elseif (ev.tier or 0) >= 4 and isAugment and not ev.isCollab then
		Audio.play("transcendent", nil, 0.30)
	elseif ev.kind == "attack" then
		Audio.play("attack", nil, 0.30)
	elseif ev.kind == "block" then
		Audio.play("block", nil, 0.30)
	elseif ev.kind == "reflect" then
		Audio.play("reflect", nil, 0.30)
	elseif ev.kind == "gold" then
		Audio.play("gold", nil, 0.30)
	elseif ev.kind == "joker" then
		Audio.play("joker", nil, 0.30)
	elseif ev.kind == "convert" then
		Audio.play("convert", nil, 0.30)
	elseif ev.kind == "time" or ev.kind == "rulebreak" then
		Audio.play("extra", nil, 0.30)
	elseif ev.kind == "luck" or ev.kind == "free" then
		Audio.play("draftPick", ev.tier or 2)
	end

	if headline then
		local host = Vfx.finale(vfxLayer, W, H, ev, cardDef, who, reduceMotion, C, false, activation.view())
		if ev.kind == "collab_unlock" or ev.kind == "prism_win" then activation.carry = host end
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
	if label and ev.link and ev.name then label = ev.name .. (if Art.useLocalizedText then " · " else " ") .. label end
	local recipient = if ev.kind == "time" then ev.to else ev.seat
	if label and recipient and scoreRects[recipient] then
		Vfx.playerBurst(vfxLayer, W, scoreRects[recipient], label, tint, reduceMotion)
	end

	if ev.source and chipRefs[ev.source] and (ev.seat == s.seat or ev.from == s.seat) then
		Vfx.pulseChip(chipRefs[ev.source], tint, reduceMotion)
	end
end

-- A multi-target attack can emit several events in one snapshot. Reserve a single
-- headline for the strongest recipe, then play damage and defense per seat.
local shownRecipes = {}
local function processEvents(newEvents, previous)
	local batch = {}
	for _, ev in ipairs(newEvents or {}) do
		if ev.seq and ev.seq > lastEventSeq then
			lastEventSeq = ev.seq
			table.insert(batch, ev)
		end
	end
	local session = s.session
	local live = previous ~= nil and previous.session == session
	if s.phase == "review" and not live then return end
	if live then
		local finished = {}
		local opening
		for _, ev in ipairs(batch) do
			if ev.kind == "collab_unlock" and ev.source == "C053" and ev.gate == 8 then
				opening = ev
			end
		end
		-- A four-tile submission can both unlock and score. Keep one film
		-- through review instead of replacing the opening with a short cast.
		if opening then
			activation:reset()
			activation:push({
				id = "C053", mode = "unlock", actor = opening.seat, seq = opening.seq,
				targets = {}, origins = {},
			}, s.round)
			return
		end
		for _, ev in ipairs(batch) do
			if ev.kind == "collab_unlock" and ev.seat == s.seat then finished[ev.source] = true end
		end
		for _, ev in ipairs(batch) do
			if ev.kind == "prism_win" and C.comboById[ev.source] then
				-- A later win is shown by the review board. Do not replay the gate or interrupt it.
				if ev.source == "C053" then return end
				if activation:scoreCast(ev) then return end
				local clock = Vfx.scoreClock(ev)
				if clock then
					activation.carry = clock
					return
				end
				activation:reset(ev.source)
				vfxLayer:ClearAllChildren()
				local result = activation:consume(batch, previous, s, tiles, recentTriggered, ev)
				if #result > 0 then dispatchEvent(table.clone(ev), true, true) end
				return
			end
			if ev.kind == "pair" and ev.seat == s.seat and not finished[ev.recipe] and C.comboById[ev.recipe] then
				Vfx.pair(vfxLayer, W, C.comboById[ev.recipe], activation.view())
			end
		end
	end
	-- The final board replaces the old floating result banner. Do not replay
	-- the last tile and the income queue over the winning condition.
	if s.phase == "review" then
		if previous.phase ~= "review" then
			activation:holdResult()
			if not s.prismResult then Audio.play("victory", nil, 0.46) end
		end
		return
	end
	batch = activation:consume(batch, previous, s, tiles, recentTriggered)
	local round = s.round
	if #batch == 0 or (not live and not s.lab) then return end
	activation:after(function()
		if not s or s.session ~= session or s.round ~= round then return end
		local best, original = activation:headline(batch, s.players, shownRecipes, s.round)
		local stack = 0
		if best then dispatchEvent(best, true, live) end
		for _, ev in ipairs(batch) do
			if ev.kind == "trigger" or ev.kind == "pair" or ev == original then continue end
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
					if s and s.session == session and s.round == round and s.phase ~= "review" then
						dispatchEvent(ev, false, live)
					end
				end)
				stack += 1
			end
		end
	end)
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

local function selectSeat(i) send("target", { target = i }) end

local function phaseTitle()
	if s.phase == "draft1" or s.phase == "draft2" or s.phase == "round_draft" then return "증강 고르기" end
	if s.phase == "shop" then return "상점 시간" end
	if s.phase == "review" then return "판 결과" end
	if s.phase == "over" then return "경기 종료" end
	if s.pendingDrawPick then return "패 고르기" end
	if myTurn() then return if shortTurn() then "시간 단축" else "내 차례" end
	local active = s.players[s.active]
	return if active then active.name else ""
end

-- One menu for the whole game: the same keys in the same place at home and at the table.
-- Narrow screens keep the first key and fold the others into a sheet.
local function menuKeys()
	local home = s.phase == "lobby"
	local function key(art, label, fn, style)
		return { art = art, label = label, style = style or "secondary", fn = fn }
	end
	local leave = s.seat == 0 and not home and key(30, "나가기", function() send("roomLeave") end, "red")
	local emote = key(function(p, x, y, d) return K.sticker(p, 9, x, y, d) end, "표현", function() show("emotes") end)
	local codex = key(39, "도감", function() openRecipes() end)
	local review = s.review and s.phase ~= "review" and key(12, "지난 판", function() show("review") end)
	if touch or port then
		return {
			review or leave or (if home or s.phase == "turn" then emote else codex),
			key(K.bars, "메뉴", function() show("mobileMenu") end),
		}
	end
	local admin = if home then s.profile and s.profile.admin else s.lab
	return {
		leave or emote,
		review or key(45, "꾸미기", function() lounge.open(s) end),
		key(26, "설정", function() show("settings") end),
		codex,
		if s.soloBots then key(30, "봇전 종료", function() show("exitBots") end, "red") elseif admin then key(35, "관리자", function() show("lab") end) else key(68, "규칙", function() show("help") end),
	}
end

local function header()
	local refs = Mobile.header(page, s, layout, {
		title = phaseTitle(),
		sub = if (s.round or 0) > 0 then "판 " .. s.round else "시작 전",
		mine = myTurn(),
		lobby = s.phase == "lobby",
		target = targetVP(),
		rects = scoreRects,
		actions = menuKeys(),
		selectSeat = selectSeat,
		inspect = openBuild,
	})
	if refs then
		timer, bar, barWidth = refs.timer, refs.bar, refs.width
		roundTimer = if s.phase == "turn" then refs.round else nil
	end
	layout.top = layout.row + 2 + (layout.warningHeight or 0)
	timerBase = timer and timer.TextSize
end

local function scores()
	-- Wide screens already show the seats inside the top row.
	if layout.inline or boardFocus then return layout.top + 2 end
	return Mobile.scores(page,s,P,layout.top+3,W-P*2,if port then 82 else 58,targetVP(),scoreRects,selectSeat,openBuild)
end

-- Keep grade and activation colors on the thin inset, away from the label.
local function dressChip(chip, w, h, tint, hot, ready)
	chip.BackgroundColor3 = if hot then hex("773326") elseif ready then hex("392B23") else Ink.c.deep
	chip.BackgroundTransparency = 0
	K.stroke(chip, if hot then Ink.c.gold else tint, if hot then 2 else 1, if hot then 0 elseif ready then 0.32 else 0.67)
	if ready or hot then box(chip, 4, h*0.26, 2, h*0.48, tint, 1) end
end

-- My collabs and augments in one line. Returns nil while there are none.
-- A wide desktop narrows the chips a little when that keeps all of them in sight.
function K.stageText(def,bag)
	local level,n,high=C.stage(def,bag)
	if n<2 then return n.."/2 · 미활성" end
	local nextText=if level==5 then "최고 단계" elseif n>=5 and not high then "프리즘 이상 1개 필요" else "다음 "..(level+1).."개"
	return n.."개 · "..level.."단계 활성 · "..nextText
end

local function augmentChips(parent, left, topY, w, h)
	local size, side = if touch then 15 else 13, if touch then 38 else 24
	local nowT = os.clock()
	local entries, total = {}, 3
	local function add(id, def, label, tint, ready, fn)
		local width = math.clamp(Layout.span(label, size) + side + 20, 80, if touch then 230 else 180)
		table.insert(entries, { id = id, def = def, label = label, tint = tint, ready = ready, fn = fn, width = width, hot = (recentTriggered[id] or 0) > nowT })
		total += width + 5
	end
	for _, entry in ipairs(Layout.recipes(C.combos, owned)) do
		local def = entry.recipe
		local full = if def.stageIndex then C.stage(def,owned) >= 2 else activeCombos[def.id] == true
		if not full then continue end
		local track = me.notes and (me.notes[def.id] or me.notes[def.requiredIds[1]])
		local label = if def.stageIndex then def.family.." · "..K.stageText(def,owned)
			elseif #def.requiredIds==1 then def.character.." · "..(track or "성장 중")
			elseif track then def.name .. "  ·  " .. track else def.name
		add(def.id, def, label, if full then c.accent else c.emerald, true, function()
			openRecipes(def.id)
		end)
	end
	local ids = table.clone(me.build or {})
	if me.tempAugment then table.insert(ids, me.tempAugment) end
	if me.stolen then table.insert(ids,1,me.stolen) end
	if activeCombos.C056 then K.removeNoteSkill(ids) end
	for _, id in ipairs(ids) do
		local def = C.byId[id]
		if def then
			local usable = def.kind ~= "passive"
				and canUseManual()
				and ((s.manualRem and s.manualRem[id]) or 0) > 0
				and not (s.used and s.used[id])
			local label = (if id == me.tempAugment then "임시 " elseif me.stolen==id then "탈취 " else "") .. def.name .. (if id=="A121" and me.luckyNumber then " "..me.luckyNumber elseif (id=="A056" and me.missStreak==1) or (id=="A139" and me.sevens==1) then " 1/2" else "")
			if (id == "A159" or id == "A167" or id=="A183" or id=="A184") and me.notes and me.notes[id] then
				label = def.name .. "  ·  " .. me.notes[id]
			end
			add(id, def, label, K.grades[def.tier], usable, function()
				if usable then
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
			end)
		end
	end
	if #entries == 0 or w < 72 then return nil end
	local squeeze = math.min(1, (w - 3) / total)
	if touch or port or squeeze < 0.78 then squeeze = 1 end
	local viewport = K.make("ScrollingFrame", parent, left, topY, w, h)
	viewport.ScrollBarThickness = 2
	viewport.ScrollBarImageColor3 = c.accent
	viewport.ScrollingDirection = Enum.ScrollingDirection.X
	local x = 3
	for _, e in ipairs(entries) do
		local cw = math.max(math.floor(e.width * squeeze), math.ceil(Layout.span(e.label, 10) * 1.08) + side + 17)
		local chip = K.hit(viewport, x, 4, cw, h - 8, e.fn, 7)
		dressChip(chip, cw, h - 8, e.tint, e.hot, e.ready)
		K.cardIcon(chip, 4, (h - 8 - side) / 2, side, e.def, e.tint)
		-- One line high, so a narrow chip gets smaller letters and never a second line.
		K.fit(text(chip, side + 5, (h - 28) / 2, cw - side - 10, 20, e.label, size, if e.hot or e.ready then c.white else e.tint, "center", "bold"), 10)
		chipRefs[e.id] = chip
		x += cw + 5
	end
	viewport.CanvasSize = UDim2.fromOffset(x, 0)
	viewport.CanvasPosition = Vector2.new(math.clamp(positions.chips or 0, 0, math.max(0, x-w)), 0)
	viewport:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		positions.chips = viewport.CanvasPosition.X
	end)
	return viewport
end

-- Portrait gives the augments a row of their own. A desktop table keeps them above the hand,
-- a landscape phone behind the ability key.
local function augmentStrip(topY)
	if not me or not port or boardFocus then return topY end
	local h = if touch then 55 else 38
	local w = W - P * 2
	local strip = Ink.plate(page, P, topY, w, h)
	if not augmentChips(strip, 74, 0, w - 82, h) then
		strip:Destroy()
		return topY
	end
	text(strip, 10, 0, 62, h, "내 증강", if touch then 15 else 13, c.sub, "left", "bold")
	return topY + h + 6
end

-- The scenery lives in the full-bleed layer, behind notches and the home bar.
-- The lobby print uses the safe layout aspect. Gameplay keeps its existing scenery.
local panorama, panoramaKey
local function scenery()
	local lobby = s.phase == "lobby"
	local key = (if lobby then "lobby" else "play") .. tostring(port) .. tostring(reduceMotion)
	if lobby then key ..= layout.printKey end
	if panorama and panorama.Parent and panoramaKey == key then return end
	if panorama then panorama:Destroy() end
	panoramaKey = key
	panorama = if lobby then box(wash, 0, 0, 1, 1, c.deep) else K.sky(wash, reduceMotion)
	panorama.Name = "Panorama"
	if lobby then
		panorama.Size = UDim2.fromScale(1, 1)
		panorama.ClipsDescendants = true
		Home.scene(panorama, layout)
	end
end

local home = Home.new(send, function() render() end, function(state, which)
	if which == "season" then lounge.season.open(state)
	elseif which == "coins" then lounge.season.topUp(state)
	else lounge.open(state, "aura") end
end)

-- Beside the table: what just happened, and the draw pile with its key.
local function drawRail(parent, x, y, w, h)
	local active = myTurn()
	local card = Ink.panel(parent, x, y, w, h, true)
	local foot = if active then 98 elseif me then 40 else 12
	MatchLog.rail(card, s, w, h - foot - 8, port)
	if not port and foot > 12 then
		box(card, 18, h - foot - 2, w - 36, 1, c.gold).BackgroundTransparency = 0.6
	end
	if not active then
		if me then
			K.fit(text(card, 14, h - 38, w - 28, 28, "내 차례 전에 미리 조합해 보세요", 13, c.accent, "center", "bold"), 10)
		end
		return
	end
	local rx, rw = 14, w - 28
	local top = if port then 40 else h - foot + 8
	if s.pendingDrawPick then
		text(card, rx, top, rw, if port then 44 else 74, "가운데 화면에서\n가져올 패를 골라 주세요", 14, c.gold, "center", "bold", true)
		return
	end
	local caption = if s.retryActive then "재시도 끝내기" elseif s.pile > 0 then "패 먹기" else "턴 넘기기"
	Ink.iconButton(card, rx, top, rw, if port then 44 else 58, 12, caption, if s.pile > 0 or s.retryActive then "secondary" else "quiet", function()
		Audio.play(if s.retryActive then "click" else "draw")
		send(if s.retryActive then "endRetry" else "draw")
	end, if port then 16 else 19, true)
	if not port then
		K.fit(text(card, rx, top + 60, rw, 22, if s.retryActive then "남은 시간에는 배치만 할 수 있어요" elseif s.pile > 0 then "한 장 먹고 차례를 넘겨요 (P)" else "더미가 비었어요 (P)", 12, c.dim, "center", "regular"), 9)
	end
end

function K.removeNoteSkill(ids)
	for i=#ids,1,-1 do
		if ids[i]=="A166" then table.remove(ids,i) end
	end
end

-- Presentation state only. Never add a hidden rank to the public meld solver.
K.noteFlips={}
function K.syncNotes(previous)
	if not previous or previous.session~=s.session or previous.matchId~=s.matchId or previous.round~=s.round then
		K.noteFlips={}
		return
	end
	for seat,player in ipairs(s.players or {}) do
		local old=previous.players and previous.players[seat]
		if player.recordTarget then
			K.noteFlips[seat]=nil
		elseif old and player.revealedNote and (player.recordHits or 0)>(old.recordHits or 0) then
			local flip={number=player.revealedNote}
			K.noteFlips[seat]=flip
			task.delay(1.65,function()
				if K.noteFlips[seat]~=flip then return end
				K.noteFlips[seat]=nil
				if s and s.phase=="turn" and turnBody and turnBody.Parent then redrawBoard() end
			end)
		end
	end
end

function K.specialHint()
	local i=K.specialIndex
	if not i then return end
	local data=s.six or {}
	local titles={"술식 반전 · 혁","술식 순전 · 창","세계참","기어 5","해방의 드럼","원펀치","물의 호흡","히노카미 카구라","해의 호흡","그림자 분신","데스노트","이그리트","아이언","베르","밤가이"}
	local hints={"빨강 고정 · 2장 이상 선택 · 혁부터 창 순으로 동시 제출 가능","파랑 고정 · 함께 낼 숫자 패 2장 이상","같은 숫자 서로 다른 색 두 장","기존 조합마다 1장씩 · 4곳에 붙이면 드럼 해금","고무화로 네 조합 확장 후 단독 제출","숫자 패 단 한 장 제출 후 진심 펀치 적중","같은 색 3연속 선택","같은 조합에 숫자 패 한 장 추가","같은 조합에 숫자 패 두 장 추가",if data.body then "본체 조합 → 분신 1 → 분신 2 순서로 선택 · 분신 "..(data.copies or 0).."/2" else "본체 숫자 패 한 장 지정","표적과 숫자 패 한 장 지정 · 적중 "..(data.verdict or 0).."/2","검정 고정 · 숫자 패 2장 이상","같은 수 다른 색 2장 이상 · 도발","자유 조커 · 숫자 패 2장 이상","8장 이하 전부 소각 · 초과 시 8장 선택"}

	local card
	for _,v in ipairs(s.specialCards or {}) do if v.index==i then card=v end end
	if not card then K.specialIndex=nil K.pendingSpecial=nil return end
	local ids=if K.pendingSpecial then K.pendingSpecial.source else selectionList()
	local preview={preview=true,source=ids,ids=table.clone(ids),face={special=i}}
	table.insert(preview.ids,-i)
	local n=#ids
	local hint=hints[i]
	local ready=not card.locked and not hasLocalDraft and allInHand(ids)
	for _,id in ipairs(ids) do
		if not tiles[id] or tiles[id].sealed or (i~=15 and tiles[id].joker) then ready=false end
	end
	if i==1 or i==2 or i>=12 and i<=14 or i==10 and data.body then
		ready=ready and n>=2
		if ready then
			local fake={id=999999,joker=false}
			local bag=table.clone(tiles)
			bag[fake.id]=fake
			local function resolve(index,group,key)
				if #group<2 or #group>12 or index==10 and table.find(group,data.body) then return end
				table.insert(group,fake.id)
				local fixed=({[1]=1,[2]=2,[10]=data.bodyC,[12]=3})[index]
				for number=1,13 do
					if index==10 and number~=data.bodyN then continue end
					for color=1,4 do
						if fixed and fixed~=color then continue end
						fake.c,fake.n=color,number
						local result=Rules.checkNormal(group,nil,bag)
						if result and (index~=13 or result.kind=="set") then
							local order=table.clone(result.orderedIds)
							order[table.find(order,fake.id)]=key
							return {ids=order,face={special=index,n=number,c=color},preview=true}
						end
					end
				end
			end
			local partner
			if i<=2 then
				for _,v in ipairs(s.specialCards) do
					if v.index==3-i and not v.locked then partner=v.index end
				end
			end
			local first,body=1,nil
			if i==10 and not data.copies and n>=7 and table.find(ids,data.body) then
				for size=3,n-4 do
					local part={unpack(ids,1,size)}
					local r=table.find(part,data.body) and Rules.checkNormal(part,nil,tiles)
					if r then
						body={ids=r.orderedIds,preview=true}
						first=size+1
						partner=10
						break
					end
				end
			end
			if partner then
				for cut=first+1,n-2 do
					local left=resolve(i,{unpack(ids,first,cut)},-i)
					if not left then continue end
					local right=resolve(partner,{unpack(ids,cut+1)},-partner-20)
					if right then
						preview.groups={left,right}
						if body then table.insert(preview.groups,1,body) end
						preview.partner=partner
						break
					end
				end
			end
			if not preview.groups then
				local one=resolve(i,table.clone(ids),-i)
				if one then preview.groups={one} else ready=false hint="조합 불가 · "..hint end
			end
		end
	elseif i==3 then
		ready=ready and n==2 and tiles[ids[1]].n==tiles[ids[2]].n and tiles[ids[1]].c~=tiles[ids[2]].c
	elseif i==4 then ready=ready and n>0
	elseif i==5 or i==6 then
		ready=ready and n==0
		if i==6 then hint=if card.locked then "숫자 1장 제출 후 진심 펀치 적중 · 시도 "..(data.attempts or 0).."/3" else "단독 제출하면 즉시 판승" end
		if i==5 and not card.locked then hint="단독 제출하면 즉시 판승" end
	elseif i==7 then
		local r=if ready and n==3 then Rules.checkNormal(ids,nil,tiles) else nil
		ready=r and r.kind=="run"
	elseif i==15 then ready=ready and (#s.hand<=8 or n==8)
	else ready=ready and n==(i==9 and 2 or 1) end
	if s.bet then ready=false hint="추첨 결과를 먼저 선택하세요" end
	if hasLocalDraft then hint="보드 편집을 먼저 확정하거나 초기화하세요" end
	if i==11 and data.note then hint="기록 "..data.note.." · 적중 "..(data.verdict or 0).."/2" end
	if s.finish and s.finish~=i then ready=false hint="마무리 타일을 선택하세요" end
	return (card.locked and "봉인 · " or "")..titles[i].."   "..hint.."  ("..n.."장 선택)",ready==true,titles[i],preview
end

function K.seasonPanel(parent,w,h)
	if not me or not (s.bet or s.finish or s.mobile) then return end
	local function open()
		local width=math.min(540,W-32)
		local height=math.min(190,H-30)
		local v=box(parent,(W-width)/2-tableRect.x,(H-height)/2-tableRect.y,width,height,Color3.fromRGB(21,24,36),15)
		v.ZIndex=65
		v.Active=true
		local function label(x,y,ww,hh,msg,size,color)
			local t=text(v,x,y,ww,hh,msg,size,color or c.white,"center","bold")
			t.TextWrapped=true
			K.fit(t,10)
		end
		local function button(x,y,ww,hh,msg,fn,primary)
			return Ink.button(v,x,y,ww,hh,msg,if primary then "primary" else "secondary",fn,14)
		end
		local function close() v:Destroy() end
		local function dispatch(op,args) close() send(op,args) end
		label(10,6,width-80,34,if s.bet then "결과 선택" else "이동식 상점",18,c.accent)
		button(width-66,6,56,34,"닫기",close)
		if s.bet then
			local b=s.bet
			label(8,50,width-16,40,C.byId[b.id].name.."  ·  결과 선택",16)
			for j,roll in ipairs({b.a,b.b}) do
				local chance=b.odds or ((b.id=="A064" or b.id=="A069") and (owned.A066 and 65 or 50))
				local msg=if chance then (roll<=chance and "성공" or "실패") else tostring(roll)
				button(12+(j-1)*(width-24)/2,100,(width-30)/2,52,msg,function() dispatch("bet",{choice=j}) end,true)
			end
			return
		end
		if s.finish then button(12,height-50,width-24,39,"마무리 건너뛰기",function() dispatch("skipFinish",{}) end)
		elseif s.mobile then
			local dx=(width-24)/5
			for j,o in ipairs(s.offer) do
				if o then button(12+dx*(j-1),height-66,dx-3,54,C.byId[o.id].name.." "..o.cost.."G",function() dispatch("mobileBuy",{slot=j}) end) end
			end
			button(width-dx-12,height-66,dx,54,"리롤",function() dispatch("mobileRoll",{}) end)
		end
	end
	local b=Ink.button(parent,8,6,118,35,if s.bet then "결과 선택" elseif s.finish then "턴 종료" else "이동 상점","secondary",if s.finish and not s.bet then function() send("skipFinish") end else open,14)
	b.ZIndex=45
end

local function drawFelt(parent, x, y, w, h, check, selection)
	local btn = Ink.button
	local active = myTurn()
	local planning = canPlan()
	local v = box(parent, x, y, w, h, c.felt, 19)
	feltBox = v
	tableRect = { x = x, y = y, w = w, h = h }
	Vfx.reflow(activation.view())
	groupRects = {}
	local felt=Wardrobe.style(K.wear.felt)
	if s.eclipsed then
		-- Only newly drafted groups are drawn over this surface. Existing
		-- board tiles are withheld by the server for this seat.
		v.Name = "Eclipse"
		v.BackgroundColor3 = c.white
		K.grad(v, hex("14102B"), hex("040815"), 82)
		K.stroke(v, hex("988FFF"), 2, 0.22)
		local d = math.min(w * 0.57, h * 0.88, 420)
		local cx, cy = w / 2, h * 0.54
		K.part(v, "glow", cx - d, cy - d * 0.47, d * 2, d * 0.94, hex("4842C4"), 0.36)
		K.part(v, "sigil", cx - d / 2, cy - d / 2, d, d, hex("99D7FF"), 0.55)
		local core = box(v, cx - d * 0.3, cy - d * 0.3, d * 0.6, d * 0.6, hex("030411"), d * 0.3)
		K.stroke(core, hex("9AD1FF"), 1.6, 0.3)
		for i = 1, 18 do
			local dx = ((i * 37) % 101) / 108
			local dy = ((i * 53) % 97) / 108
			local dot = box(v, w * (0.04 + dx), h * (0.04 + dy), i % 3 + 1, i % 3 + 1, hex("CEF1FF"), 2)
			dot.BackgroundTransparency = 0.2 + (i % 5) * 0.13
		end
	elseif felt.stage then
		K.arena(v, felt, w, h, "play")
		K.stroke(v, hex(felt.foil), 1.8, 0.24)
	else
		-- Keep the grain, lamp and rim behind the original interactive area.
		local house = felt.id == "ivory"
		local cloth = if house then c.felt else hex(felt.felt)
		local shade = if house then c.feltDark else cloth:Lerp(hex(felt.shadow), 0.6)
		K.grad(v, cloth:Lerp(hex(felt.foil), 0.06), shade, 90)
		K.part(v, "glow", w*0.05, -h*0.12, w*0.9, h*1.2, cloth:Lerp(hex(felt.foil), 0.34), 0.69)
		K.part(v, "cloth", 4, 4, w-8, h-8, nil, if house then 0.13 else 0.58)
		if not K.part(v, "table", -4, -4, w+8, h+8) then
			K.stroke(v, hex(felt.foil), 2, 0.3)
		end
		Art.corners(v,felt,w,h)
		local diameter = math.min(156,h*0.54)
		local crest = Art.icon(v,felt.icon,(w-diameter)*0.5,h*0.54-diameter/2,diameter)
		if crest then
			crest.ImageTransparency = if house then 0.93 else 0.87
		else
			K.motif(v,felt,w/2,h*0.54,diameter,hex(felt.foil),0.89)
		end
	end
	local status
	if not me then
		status = ""
	elseif not active then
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
	if me and (s.bet or not K.specialIndex) then K.seasonPanel(v,w,h) end
	if not K.specialIndex and not s.bet then
		for seat,player in ipairs(s.players) do
			if player.recordTarget then
				status=seat.."번 ▣ 데스노트 → "..player.recordTarget.."번 · "..(player.recordHits or 0).."/2"
				break
			end
		end
	end
	if touch then
		if selection>0 then
			status=selection.."장 골랐어요"
		elseif check.count==0 and me then
			status="패를 끌어다 놓으세요"
		end
		if port then
			btn(v,w-116,11,98,40,if boardFocus then "원래대로" else "확대","quiet",function()
				boardFocus=not boardFocus
				render()
			end,16)
		end
	end
	local startX = if touch then 132 else 174
	if planning and #draft > 0 and not (K.specialIndex or s.mobile or s.finish or s.bet) then
		btn(v,18,if touch then 11 else 9,if touch then 108 else 146,if touch then 40 else 38,if placement then "취소" elseif selection>0 then "끼워 넣기" else "나누기","secondary",function()
			placement = if placement then nil elseif selection>0 then "insert" else "cut"
			redrawBoard()
		end,16)
	end
	if not K.specialIndex and active and planning and s.hints and not hasLocalDraft and selection==0 and not placement then
		btn(v,startX,if touch then 11 else 9,120,if touch then 40 else 38,"추천 조합","rune",function() send("suggest") end,16)
		startX += 128
	end
	if touch and #draft == 0 and note == "" and not string.find(status or "","데스노트") then status = "" end
	if K.specialIndex then startX=12 end
	local hint = text(v, startX, 13, w - startX - (if touch and port then 124 else 28), 34, if K.pendingSpecial then "묶음 선택 시 손패로 복귀 · 확정하면 제출" elseif K.specialIndex then K.specialHint() elseif placement then "기준 타일을 탭하세요  ·  왼쪽에서 "..(if placement=="cut" then "나누기" else "넣기") elseif note ~= "" then note else status, if touch then 17 else 14, if note ~= "" then c.accent else accent:Lerp(c.white,0.35), if touch then "center" else "right")
	hint.TextWrapped=true
	K.outline(K.fit(hint, 11), hex(felt.shadow), 1.6)
	local usable = w - 35
	local preferred=if touch then (if boardFocus then 88 elseif port then 70 else 72) elseif port then 51 else math.clamp(math.round(h/6.2),48,60)
	local display=draft
	if K.pendingSpecial then
		display=table.clone(draft)
		for _,group in ipairs(K.pendingSpecial.groups or {K.pendingSpecial}) do table.insert(display,group) end
		planning=false
	end
	for seat,player in ipairs(s.players) do
		local flip=K.noteFlips[seat]
		if player.recordTarget or flip then
			if display==draft then display=table.clone(draft) end
			table.insert(display,{ids={-100-seat},recordOwner=seat,target=player.recordTarget or player.recordSeat,reveal=flip and flip.number})
		end
	end
	local pack,zoom=Layout.surface(display,usable,h-76,preferred,touch,surface.spots)
	local area=box(v,12,52,(w-22)/zoom,(h-59)/zoom,nil)
	area.Name="FreeTable"
	surface.area=area
	local fit=Instance.new("UIScale")
	fit.Scale=zoom
	fit.Parent=area
	if (touch or K.specialIndex) and selection>0 and planning then
		local blank=K.hit(area,0,0,usable/zoom,(h-59)/zoom,function(input)
			local point=input and hitTestDrop(input.Position,{})
			moveIds(selectionList(),0,nil,"",point and point.point)
		end)
		blank.Name="Place on felt"
	end
	if #display == 0 and s.eclipsed then
		local ty = (h - 59) * 0.5
		local cw = w - 42
		K.outline(K.fit(text(area, 10, ty - 31, cw, 32, "무  량  공  처", 24, hex("DDE8FF"), "center", "display"), 15), hex("080923"), 2)
		K.outline(K.fit(text(area, 10, ty + 3, cw, 25, if (s.prison or 0) > 0 then "능력 봉인 " .. s.prison .. "턴  ·  손패로 새 조합만 가능" else "이번 차례까지 손패로 새 조합만 낼 수 있어요", 16, hex("B7C6FB"), "center"), 11), hex("080923"), 2)
		return
	end
	if #display == 0 then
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
	for i, g in ipairs(display) do
		local pos = pack[i]
		local state = if g.preview then "new" else check.states[i]
		local staging = (state == "error" and #g.ids <= 2)
		local invalidBig = (state == "error" and #g.ids >= 3)
		local tint = if invalidBig then c.danger elseif staging then hex("E6B974") elseif g.ruleId then c.purple elseif state == "new" then c.emerald else c.white
		local bgCol = if invalidBig then c.red elseif staging then hex("402D14") elseif g.ruleId then hex("2D2240") elseif state == "new" then c.felt else c.deep
		local group = box(area, 4 + pos.x, 8 + pos.y, pos.w, pos.h, bgCol, 12)
		if K.dress(group, if state == "base" then "well" else "chip", pos.w, pos.h, 1, if state == "base" then nil else tint) then
			if state == "new" then K.halo(group, pos.w, pos.h, tint, 0.1) end
		else
			group.BackgroundTransparency = if state == "base" then 0.55 else 0.25
			K.stroke(group, tint, if state == "base" then 1.5 else 3, if state == "base" then 0.55 else 0)
		end

		if g.recordOwner then
			group.Name="DeathNoteBoard"..g.recordOwner
			local tw,th=pos.step-4,pos.h-16
			local face=if g.reveal then {n=g.reveal,c=3,skin="ivory"} else {special=11}
			K.tile(group,6,8,tw,th,face)
			local label=if g.reveal then "적중!" else tostring(g.recordOwner).."→"..tostring(g.target)
			K.fit(text(group,tw+8,4,pos.w-tw-12,pos.h-8,label,14,if g.reveal then c.gold else c.white,"center","bold"),9)
			continue
		end
		if g.preview then
			group.Name="SpecialMeld"
			for j,id in ipairs(g.ids) do
				K.tile(group,(touch and 36 or 18)+(j-1)*pos.step,8,pos.step-4,pos.h-16,if id<0 then g.face else tiles[id],undo)
			end
			K.hit(group,0,0,pos.w,pos.h,undo,8)
			continue
		end
		-- Whole-group drag grip handle (⋮⋮) on left edge
		if touch then group.Active=true end
		local gripWidth=if touch then 32 else 14
		local grip = K.hit(group, 2, 4, gripWidth, pos.h - 8, if planning then function() end else nil, 6)
		grip.Name = "Grip " .. i
		grip.BackgroundColor3 = tint
		grip.BackgroundTransparency = if planning then 0.86 else 1
		local dotTint = if planning then tint:Lerp(c.white, 0.25) else c.dim
		-- The glyph is a child of the very same drag handle. Nothing is
		-- added to the placement model, even for an incomplete group.
		local glyph = if invalidBig then "error" elseif staging then "pending" elseif state == "new" then "new" else "base"
		local gw = math.min(gripWidth, 18, (pos.h - 8) * 2/3)
		if not K.part(grip, "grip_" .. glyph, (gripWidth-gw)/2, (pos.h-8-gw*1.5)/2, gw, gw*1.5, dotTint) then
			for row = 0, 2 do
				local dy = (pos.h - 8) * 0.5 - 10 + row * 8
				for col = 0, 1 do
					box(grip, gripWidth*0.5-4 + col * 5, dy, 3, 3, dotTint, 2)
				end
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
			activation.pieces[id] = tileBtn
			tileFrames[j] = { id = id, frame = tileBtn }
		end
		table.insert(groupRects, { idx = i, frame = group, tileFrames = tileFrames })

		local caption, shade
		if g.ruleId then caption, shade = g.ruleId, c.plum
		elseif staging then caption, shade = "작업 중", c.amber
		elseif invalidBig then caption, shade = "조합 확인", c.flag
		elseif state == "new" then caption, shade = "완성", c.leaf end
		if caption then K.tag(group, 13, -11, if utf8.len(caption) > 3 then 66 else 48, 20, caption, shade, 12).ZIndex = 8 end

		local side=if touch then 40 else 36
		local sx = pos.w - side - 6
		if planning then
			local add = Ink.cap(group, sx, 7, side, pos.h - 14, if selection > 0 then "selected" else "quiet", function()
				if touch and selection==0 then
					for _,id in ipairs(g.ids) do mark(id) end
					Audio.play("tileSelect")
					refresh(nil, true)
				else move(i) end
			end, "Attach "..i)
			local colorPlus = if selection > 0 then c.night elseif invalidBig then c.danger elseif staging then hex("E6B974") else c.sub
			local d=if touch then 23 else 16
			box(add,(side-d)/2,(pos.h-17)/2,d,3,colorPlus,2)
			box(add,(side-3)/2,(pos.h-14-d)/2,3,d,colorPlus,2)
		else
			text(group, sx, 0, 36, pos.h, #g.ids .. "장", 12, c.dim, "center")
		end
	end
end

-- Odds and vouchers: everything that changes how the hand is played right now.
local function handNotes()
	local info = {}
	local seals = 0
	for _,id in ipairs(s.hand or {}) do
		if tiles[id] and tiles[id].sealed then seals += 1 end
	end
	if seals > 0 then table.insert(info,"봉인 " .. seals .. "장") end
	if s.jackpotChance then table.insert(info, "잭팟 " .. s.jackpotChance .. "%") end
	if me.luckyNumber then table.insert(info, "행운의 수 " .. me.luckyNumber) end
	return table.concat(info, "  ·  ")
end

local startCast, ticketFromSkills
local function tickets()
	local returning = canPlan() and (s.prison or 0)==0 and not (myTurn() and s.retryActive)
	return HandTickets.list(s, tiles, returning, canUseManual(), startCast)
end

local function rack(parent, x, y, w, h, check)
	-- Changing selection must not re-create a portrait or move a hitbox.
	-- Only the board, hint and action controls depend on the selection.
	local function sync(id, slot)
		activation.pieces[id] = slot.button
		if selected[id] and not slot.mark then slot.mark = K.rackMark(slot.button) end
		if slot.mark then slot.mark.Visible = selected[id] ~= nil end
		if slot.glow then slot.glow.Visible = not selected[id] end
	end
	if rackBox and rackBox.Parent == parent then
		for id, slot in pairs(surface.rack) do sync(id, slot) end
		return
	end
	local slotsById = {}
	surface.rack = slotsById
	local v = Ink.panel(parent, x, y, w, h, true)
	rackBox = v
	local hand = Layout.order(s.hand or {}, check.placed, tiles, byNumber, recent)
	K.outline(text(v, 16, 6, 145, 34, "내 손패 " .. #hand .. "장", if touch then 20 else 18, c.white, "left", "display"), c.deep, 2)

	-- Artwork slots are never physical hand IDs. Keep them out of the solver.
	for j=#(s.specialCards or {}),1,-1 do
		local card=s.specialCards[j]
		if card.index==11 and K.noteFlips[s.seat] then continue end
		if not K.pendingSpecial or (card.index~=K.specialIndex and card.index~=K.pendingSpecial.partner) then table.insert(hand,1,card) end
	end
	-- Every tile stays in sight as long as possible: a long hand first gets slimmer
	-- pieces and only then pages. Portrait uses two rows.
	local slots = not touch and tickets()
	local head = if touch then 50 elseif port and #slots>0 then 90 else 44
	local maxHeight = h - head
	local rows = if port then 2 else 1
	local gap = if touch then 6 elseif #hand > 14 * rows then 8 else 12
	local th = math.min(if touch then 96 else 89, math.floor(maxHeight / rows) - 10)
	local each = math.ceil(#hand / rows)
	local across = if touch
		then (if port then math.clamp(each, 7, 9) else math.clamp(each, 10, 18))
		else (if port then math.clamp(each, 9, 12) else math.clamp(each, 12, 23))
	local tw = math.min(math.floor(th * 0.79), math.floor((w - 22) / across) - gap)
	local step = tw + gap
	local columns = math.max(1, math.floor((w - 22 + gap) / step))
	local stride = th + 10
	local capacity=columns*rows
	local pages=math.max(1,math.ceil(#hand/capacity))
	local current=math.clamp(positions.hand or 1,1,pages)
	-- Follow new draws, but never auto-jump to a page of unusable seals.
	-- A manual page selection still shows every locked tile and its clock.
	if positions.hand == math.huge then
		while current > 1 do
			local playable = false
			for i=(current-1)*capacity+1, math.min(current*capacity,#hand) do
				if type(hand[i])=="table" or not tiles[hand[i]].sealed then playable = true break end
			end
			if playable then break end
			current -= 1
		end
	end
	positions.hand=current

	local sw = if touch then 78 elseif port then 96 else 92
	for j, mode in ipairs({ "색상순", "숫자순" }) do
		local chosenMode = (j == 2) == byNumber and not next(recent)
		local tab = Ink.button(v,w-16-(3-j)*(sw+5),if touch then 5 else 6,sw,if touch then 40 else 33,mode,
			if chosenMode then "selected" else "quiet",function()
				Audio.play("click")
				recent, arrival = {}, 0
				byNumber = j == 2
				positions.hand = 0
				refresh()
			end, if touch then 16 else 14)
		tab.Name = "Sort "..j
	end
	if pages>1 then
		local px=w-16-2*(sw+5)-136
		local py=if touch then 5 else 3
		Ink.button(v,px,py,44,40,"◀","secondary",if current>1 then function() positions.hand=current-1 redrawBoard() end else nil,16)
		text(v,px+44,py,44,40,current.."/"..pages,14,c.white,"center")
		Ink.button(v,px+88,py,44,40,"▶","secondary",if current<pages then function() positions.hand=current+1 redrawBoard() end else nil,16)
	end
	if not touch then
		-- Desktop portrait has a dedicated line so three vouchers and hand
		-- pagination never squeeze each other. Wide windows share the header.
		local at, limit = 152, w - 24 - 2 * (sw + 5) - (if pages > 1 then 138 else 0)
		if port and #slots>0 then
			HandTickets.row(v,16,44,w-32,40,slots,w)
		elseif #slots>0 then
			at += HandTickets.row(v,at,3,limit-at,38,slots,141)
		end
		local notes = handNotes()
		if notes ~= "" and limit-at>64 then
			local nw = math.min(Layout.span(notes, 14) + 10, (limit - at) * (if port then 1 else 0.45))
			K.fit(text(v, at, 5, nw, 34, notes, 14, c.accent, "left", "bold"), 10)
			at += nw + 10
		end
		if not port then
			chipRefs = {}
			augmentChips(v, at, 3, limit - at, 38)
		end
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
		if type(id)=="table" then
			local index=id.index
			local b=K.tile(list,xx,yy,tw,th,{special=index,locked=id.locked},function(input)
				if K.pendingSpecial or (input and (input.UserInputType==Enum.UserInputType.Touch or input.UserInputType==Enum.UserInputType.MouseButton1)) then return end
				K.specialIndex=if K.specialIndex==index then nil else index
				Audio.play("tileSelect")
				refresh()
			end)
			b.Name="SpecialRack"..index
			activation.pieces[-index]=b
			b.InputBegan:Connect(function(input)
				if canPlan() and not K.pendingSpecial then
					local ids=selectionList()
					table.insert(ids,1,-index)
					gestures.begin(input,ids,-index,0,b)
				end
			end)
			if K.specialIndex==index then K.rackMark(b) end
			continue
		end
		local tileBtn, illustrated = K.tile(list, xx, yy, tw, th, tiles[id])
		local slot = { button = tileBtn }
		slotsById[id] = slot
		sync(id, slot)
		if tiles[id].sealed then continue end
		if canPlan() then
			tileBtn.Active, tileBtn.Selectable = true, true
			attachTileGestures(tileBtn, id, 0)
		end
		-- Character tiles put their number at the foot. Reserve the other
		-- top corner for the check, with the new-draw tag clear of both.
		local armed = s.armedNumber and tiles[id].n == s.armedNumber
		if armed or recent[id] then
			local tagW = math.min(44, if illustrated then tw - math.clamp(math.round(tw*0.34),13,19) - 3 else tw - 2)
			local tagH = math.clamp(math.floor(th * 0.21), 13, 17)
			local label = if armed then "폭탄" elseif tagW < 32 then "새" else "새 패"
			local tag = K.tag(tileBtn, if illustrated then 1 else (tw-tagW)/2, if illustrated then 1 else th-tagH,
				tagW, tagH, label, if armed then c.flag else c.leaf, if tagW < 32 then 10 else 12)
			tag.Name, tag.ZIndex = "RackNotice", 8
		end
		if recent[id] then
			slot.glow = K.halo(tileBtn, tw, th - 4, c.accent)
			if slot.glow then slot.glow.Visible = not selected[id] end
		end
	end
	if #hand == 0 then
		text(list, 0, 6, w - 18, maxHeight - 10, if check.valid and myTurn() then "지금 내면 판 승리" else "손패를 모두 테이블에 놓았어요", 20, c.accent, "center")
	end
end

-- Phones: table, contextual edit keys, hand and three big decisions.
local function redrawPhone(body, top, w, check, selection, canReturn)
	local gap = 8
	local foot = H - 8
	local toolH = 48
	if not me then
		drawFelt(body, P, top, w, foot - top, check, selection)
		return
	end
	local rackH = if port then (if H >= 1040 then 254 else 226) else 148
	local actionH = 78
	local side = if port then 0 else math.clamp(math.floor(W * 0.19), 180, 230)
	local rackY = if port then foot - actionH - gap - rackH else foot - rackH
	local toolY = if port then rackY - toolH - 5 else rackY + 4
	local feltH = (if port then toolY - 4 else rackY - gap) - top
	drawFelt(body, P, top, if side > 0 then w - side - gap else w, feltH, check, selection)
	if body ~= turnBody then return end
	rack(body, P, rackY, w, rackH, check)

	local notes = handNotes()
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
	local tw = if port then w - 4 else w - 158 - 196 - (if #s.hand > 15 then 146 else 0)
	Mobile.tools(body, tx, toolY, tw, if port then toolH else 42, selection, {
		group = function() move(0) end,
		split = if onBoard then splitOrPeel else nil,
		back = if canReturn and selection > 0 then function() move(-1) end else nil,
		joker = if hasJoker then cycleJokerBinding else nil,
		undo = if K.pendingSpecial or #saved > 0 then undo else nil,
		clear = if K.pendingSpecial then undo elseif K.specialIndex then function() K.specialIndex=nil selected={} refresh() end elseif selection > 0 then function() selected = {}; refresh(nil, true) end
			elseif #saved > 0 or hasLocalDraft then function() clearDraft(); refresh() end
			else nil,
		tickets = tickets(),
	}, if notes ~= "" then notes elseif next(recent) then "새 패가 끝에 들어왔어요" elseif port and #draft == 0 then "톡 눌러 고르거나 바로 끌어 보세요" else "")

	local usable = 0
	if canUseManual() then
		for id, rem in pairs(s.manualRem or {}) do
			if rem > 0 and not (s.used and s.used[id]) then usable += 1 end
		end
		usable += (s.pendingFreeConvert or 0) + (s.pendingHalfConvert or 0)
	end
	local ax, ay, aw, ahh = P, foot - actionH, w, actionH
	if side > 0 then ax, ay, aw, ahh = W - P - side, top, side, feltH end
	Mobile.actions(body, ax, ay, aw, ahh, port, s, myTurn(), check, {
		usable = usable,
		armed = eatArmed,
		skill = function() Audio.play("click"); show("skills") end,
		submit = submit,
		draw = function()
			-- Keep a one-tap response during 3s and 1s turns.
			if check.valid and check.count > 0 and not eatArmed and not s.retryActive and not shortTurn() then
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

redrawBoard = function(selectionOnly)
	cancelDrag()
	activation.pieces = {}
	feltBox, groupRects = nil, {}
	if selectionOnly and turnBody and rackBox and rackBox.Parent == turnBody then
		for _, child in ipairs(turnBody:GetChildren()) do
			if child ~= rackBox then child:Destroy() end
		end
	else
		if turnBody then turnBody:Destroy() end
		rackBox, surface.rack = nil, nil
		turnBody = box(page, 0, 0, W, H, nil)
	end
	local body = turnBody
	local top = layout.tableTop
	local w = W - P * 2
	local check = Layout.check(s.board, draft, s.hand or {}, tiles, owned, activeCombos, s.specialRem or {}, s.seat, Rules)
	if K.specialIndex then
		local _,ready,title=K.specialHint()
		if K.pendingSpecial then
			if K.specialIndex~=11 then for _,id in ipairs(K.pendingSpecial.source) do check.placed[id]=true end end
		end
		check.specialTitle=title
		check.valid=ready
	end
	currentCheck = check
	local selection, canReturn = if K.specialIndex and not K.pendingSpecial then 1 else 0, true
	for id in pairs(selected) do
		selection += 1
		if not check.private[id] or not check.placed[id] then canReturn = false end
	end
	if touch then
		redrawPhone(body, top, w, check, selection, canReturn)
		return
	end
	-- The table takes every row that the hand and the keys leave free. A visitor has neither.
	local ah = math.clamp(math.round(H * 0.076), 46, 56)
	local bottom = H - 10 - (if port then 2 * ah + 8 else ah)
	local rackH = if port then (if #tickets()>0 then 246 else 200) else math.clamp(math.round(H * 0.205), 122, 152)
	local ry = bottom - 8 - rackH
	local h = (if me then ry - 9 else H - 12) - top
	local sideW = if port then w else math.clamp(math.round(w * 0.215), 240, 300)
	drawFelt(body, P, top, if port then w else w - sideW - 9, if port then h - 104 else h, check, selection)
	if body ~= turnBody then return end
	drawRail(body, if port then P else W - P - sideW, if port then top + h - 91 else top, sideW, if port then 94 else h)
	if not me or body ~= turnBody then return end
	rack(body, P, ry, w, rackH, check)
	local x = P
	local function action(width, caption, style, fn, fsz)
		Ink.button(body, x, bottom, width, ah, caption, style, fn, fsz or 14)
		x += width + 8
	end
	local split = if port then (w - 40) / 6 else (w - 72) * 0.088
	action(split, if selection > 0 then "묶기 " .. selection else "새 조합", "secondary", if selection > 0 then function() move(0) end else nil)
	action(split, if port then "쪼개기" else "떼기/쪼개기", "secondary", if selection > 0 then splitOrPeel else nil, if port then 12 else 12)
	action(split, "손패 복귀", "quiet", if selection > 0 and canReturn then function() move(-1) end else nil)
	action(split, "조커 지정", "quiet", if selection > 0 then cycleJokerBinding else nil)
	action(split, "되돌리기", "quiet", if K.pendingSpecial or #saved > 0 then undo else nil)
	action(split, "초기화", "quiet", if #saved > 0 or selection > 0 or hasLocalDraft then function() Audio.play("click"); clearDraft(); refresh() end else nil)
	if port then
		bottom += ah + 8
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
		action(W - P - x, if check.specialTitle then check.specialTitle.." 확정" elseif check.valid then "확정 (" .. check.count .. "장) →" else "제출하기", "play", if check.valid then submit else nil, 15)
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
	local family,anime
	for _,item in ipairs(related) do
		if item.recipe.stageIndex then family=item.recipe else anime=item end
	end
	if family then
		local after=table.clone(owned)
		after[id]=true
		local level=C.stage(family,after)
		return {header=family.family.." · "..family.name,reqs=K.stageText(family,after),
			desc=if anime then anime.recipe.name.." · "..(anime.have+(owned[id] and 0 or 1)).."/3" else family.effects[math.max(2,level)],
			accent=c.accent,hot=level>=2}
	end
	local rec = nextRecipe.recipe
	local reqNames = {}
	for _, rid in ipairs(rec.requiredIds) do
		if rid ~= id and not owned[rid] then
			table.insert(reqNames, C.byId[rid].name)
		end
	end
	local after = nextRecipe.have + (if owned[id] then 0 else 1)
	if #rec.requiredIds==1 then
		return {
			character = rec.character, header = rec.character .. "  ·  단독 성장",
			reqs = "골드·상점·추가 증강 포기", desc = "판승  ·  " .. rec.winCondition,
			accent = c.accent, hot = true,
		}
	end
	if rec.tier==1 then
		return {header=after.."/2 · "..rec.name,reqs=rec.pairDesc,desc=if after==2 then "연계 완성" else "필요 · "..reqNames[1],accent=c.accent,hot=after==2}
	end
	local headerTxt = (if after == 3 then "3/3  "..C.comboTierNames[rec.tier] elseif after == 2 then "2/3  재료" else "1/3  재료")
		.. "  ·  " .. (rec.character or rec.name)
	local accent = if after >= 2 or collabHint then c.accent else K.grades[math.clamp(rec.tier + 1, 1, 4)]
	return {
		character = rec.character,
		header = headerTxt,
		reqs = if after == 3 then rec.summary elseif after == 2 then rec.pairDesc else "더 필요  ·  " .. table.concat(reqNames, " + "),
		desc = if after == 3 and rec.winCondition then "판승  ·  " .. rec.winCondition
			elseif after == 3 then "2단계  ·  " .. rec.pairDesc elseif after == 2 then "남은 재료  ·  " .. reqNames[1] else "2개  ·  " .. rec.pairDesc,
		accent = accent,
		hot = nextRecipe.left <= 1 or collabHint == true,
	}
end

local function cardView(v, w, h, o, isDraft)
	v.Name = "OfferCard"
	local id = o.id
	local card = C.byId[id]
	local t = card.tier
	local accent = K.cardFrame(v, w, h, t, not reduceMotion, animate)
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
		C.tiers[t] .. " · " .. (if syn and syn.character then "콜라보" elseif card.gold then "골드 수급" else catName), accent, tagSize)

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

	K.relic(content, m.icon, card, accent, if not m.compactHead then w else nil)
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

	-- Reuse the action button’s native press state. No additional hit area.
	local focus = onAct and K.part(v, "edge_light", -4, -4, w+8, h+8, accent, 1)
	btn(content, m.btn.x, m.btn.y, m.btn.w, m.btn.h, actionLabel, style, onAct,
		if m.btn.h < 40 then 17 elseif m.btn.h > 46 then 22 else 19, focus)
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
		local win = s.prismResult
		local recipe = win and win.seat == r.seat and C.comboById[win.id]
		local reward = "+" .. (r.points or 0) .. "점" .. (if recipe then "  ·  " .. recipe.name else "")
		K.fit(text(v, 60, h / 2 + 2, sw - 66, 22, reward, 15, if i == 1 then hex("F3E3BC") else c.sub), 10)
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
		local d = if port then 330 else math.clamp(H - 98 - layout.top - (if compact then 182 else 236), 116, 300)
		local oy = layout.top + (if port then H * 0.07 else 4)
		local cx, cy = W / 2, oy + d / 2
		-- The cup stands in slowly turning light, glints drift over the metal.
		local light = box(page, 0, 0, W, H, c.bg)
		light.Name = "Backdrop"
		light.ZIndex = 0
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
		if s.profile and s.profile.lastReward and s.profile.lastReward == s.session then
			local bw = math.min(228, W * 0.3)
			local ready = s.profile.season and s.profile.season.ready > 0
			local reward = if ready then "패스 보상 받기 가능" elseif (s.profile.rewardXP or 0) > 0 then "패스  +" .. s.profile.rewardXP .. " XP" else "패스  ·  경기 완주"
			K.pill(page, W - P - bw, layout.top + 12, bw, 34, reward, c.gold, 16)
		end
		if not compact or s.prismResult then
			K.fit(text(page, P, ty + (if compact then 40 else 60), W - 2 * P, if compact then 39 else 50, if s.review then activation.review.finalReason(s, C) elseif s.prismResult and s.prismResult.match then s.prismResult.text elseif p and #p.names > 0 then table.concat(p.names, " · ") else "", 17, c.sub, "center", nil, true), 11)
		end
		return
	end
	local doneCnt, totalCnt = readyCount()
	local y = layout.top + 4
	if not layout.inline and s.phase ~= "draft1" and s.phase ~= "draft2" then
		y = Mobile.scores(page, s, P, y, w, if port then 82 else 58, targetVP(), scoreRects, selectSeat, openBuild)
	end
	if not me or me.ready then
		local start = y + 26
		if s.phase == "shop" and me and not s.canShop then
			text(page, P, start, w, 56, "이번 상점은 쉬어 갑니다 (" .. doneCnt .. "/" .. totalCnt .. "명 준비)", 28, c.accent, "center")
			text(page, P, start + 58, w, 60, "다음 상점까지 골드는 유지됩니다. 다른 플레이어의 상점이 끝나면 다음 판이 시작됩니다.", 16, c.sub, "center", nil, true)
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
		local skippable = s.phase == "round_draft" and #me.build >= C.limit
		local foot = if skippable then 62 else 12
		local head = if slim then 51 else 82
		local room = H - foot - y - head
		local ch = if port then math.min(330, math.floor((room - 24) / 3)) else math.min(520, room)
		local cw = if port then w else (w - 32) / 3
		-- A tall window keeps the title with its cards in the middle.
		if not port then y += math.floor((room - ch) / 2) end
		K.outline(text(page, P, y, w, if slim then 34 else 44, title, if slim then 27 else 33, c.white, "center", "display"), c.deep, 3)
		if not slim then
			K.outline(K.fit(text(page, P, y + 42, w, 24, "선택 완료 " .. doneCnt .. "/" .. totalCnt .. "명  ·  시간이 다 되면 첫 번째 카드를 받아요", 16, c.accent, "center", "bold"), 11), c.deep, 1.8)
		end
		y += head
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
		if skippable then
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
		local ch = math.min(520, H - foot - y)
		local cw = math.floor((w - gap * (slotCount - 1)) / slotCount)
		y += math.floor((H - foot - y - ch) / 2)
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
	local orderWidth = math.floor(w * 0.56)
	local howMany = s.ordersLeft or 0
	btn(page, P, itemY, orderWidth, itemBarH, "콜라보 재료 주문  ·  " .. howMany .. "회", "rune", function() show("orders") end, 18)
	local items = C.shopItems or {}
	if #items > 0 then
		local iw = math.floor((w - orderWidth - 8 * #items) / #items)
		for idx, it in ipairs(items) do
			local bought = s.shopItemsBought and s.shopItemsBought[it.id] == true
			local afford = me.gold >= it.cost
			local capTxt = if bought then it.name .. " ✓" else it.name .. "  " .. it.cost .. "G" .. (if iw >= 510 then "  ·  " .. it.desc else "  ·  무작위")
			local style = if bought then "quiet" elseif afford then "ability" else "quiet"
			btn(page, P + orderWidth + 8 + (idx - 1) * (iw + 8), itemY, iw, itemBarH, capTxt, style, if not bought and afford then function()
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
	{ "판 종료", "마지막 보드에 승리 이유와 획득 승점이 잠시 표시됩니다. 밑줄은 마지막에 제출한 패예요. 증강 선택과 상점에서 ‘지난 판’을 누르면 다시 볼 수 있어요." },
	{ "직접 배치", "같은 색 연속 숫자 3장 이상, 또는 같은 숫자 다른 색 3~4장을 고르고 묶으세요. 표의 모든 묶음이 유효하고 내 패를 1장 이상 썼으면 제출할 수 있어요." },
	{ "증강과 골드", "무료 증강은 총 " .. C.freePicks .. "개입니다. 첫 선택에 캐릭터 콜라보 증강이 " .. C.characterOpening .. "% 확률로 등장하고 상점 기본 수입은 매번 " .. C.shopAllowance .. "G예요. 골드는 판 사이 상점에서만 쓰며 남은 돈은 이월됩니다. 증강은 최대 " .. C.limit .. "개까지 보유합니다." },
	{ "완성 보너스", "초월은 내 첫 두 턴에 자유 변환과 선택 반납 각 2장, 프리즘은 내 세 번째 턴부터 자유 변환 1장과 선택 반납 2장을 받습니다. 최상위 등급만 적용됩니다." },
	{ "판승 경고", "특수 승리 조건을 갖춘 상대의 프로필 아래에 WARNING이 표시됩니다. 경고를 눌러 정확한 조건을 확인하세요. 밤가이는 제8문이 열릴 때부터 표시됩니다." },
	{ "콜라보 17종", "일반 8종은 같은 계열 2~5개로 단계가 오릅니다. 최고 단계는 프리즘 이상 1개가 필요해요. 애니 7종은 재료 3개를 모으고, 성장 2종은 첫 선택 후 키우세요." },
	{ "재료 주문", "재료 하나부터 상점에서 빠진 재료를 골라 살 수 있어요. 지정 주문은 매치당 한 번이에요. 진열·리롤로 나온 재료를 사도 주문 횟수는 그대로예요. 재료를 교체하면 연계와 프리즘도 바뀝니다." },
	{ "자유 패 조작", "타일(또는 왼쪽 ⋮⋮ 손잡이로 조합 전체)을 끌어 빈 테이블·다른 조합·손패로 자유롭게 이동하세요. 우클릭 시 손패는 한 장 내려놓기, 테이블 타일은 복귀·떼어놓기." },
	{ "떼기/쪼개기", "나누기를 누르고 오른쪽 묶음의 첫 타일을 탭하세요. 타일을 선택한 뒤 끼워 넣기를 누르면 기준 타일 앞에 들어갑니다. ＋는 끝에 붙입니다." },
	{ "타이머", "증강 선택 " .. C.draftSeconds .. "초, 상점 " .. C.shopSeconds .. "초(모두 완료 시 즉시 진행). 기본 턴 " .. C.turnSeconds .. "초. 패 먹기 시 다음 턴. 판 전체 " .. C.roundSeconds .. "초." },
	{ "시간 기술", "단축은 표적 3초, 시간의 특이점은 상대 전원 1초예요. 전원이 시간을 넘기면 시전자가 이깁니다. 한 명이라도 미리 짠 조합을 내거나 패를 먹으면 막을 수 있어요." },
	{ "암흑 세계", "공용 보드가 가려지면 손패로 새 조합을 내거나 패를 먹을 수 있어요. 프리즘 무량공처는 두 차례 동안 내 능력과 변환·반납도 봉인해요." },
	{ "상점", "실버 3G · 골드 5G · 프리즘 8G · 초월 12G. 무료 리롤 1회. 잠근 카드는 다음 상점까지 유지돼요. 팩은 무작위 증강 1개입니다." },
	{ "패 탐색(보고 고르기)", "삼지선다·타일 교체 탐색·색상 탐색기·운명의 서고·비밀 봉투 발동 시 중앙에 최대 6장 선택창이 열리며 원하는 1장을 골라 가져옵니다." },
	{ "미리 구상/증강", "내 턴이 아니어도 손패를 미리 묶어 구상하고, 수동 증강·변환권을 미리 사용할 수 있습니다. (확정 제출·패 먹기만 내 턴)" },
	{ "조커/특수", "일반 조합당 조커 최대 1개·실제 타일 2개 이상. 색맹·평행세계·무한 순환·2장 콤보 등 강력한 규칙 파괴는 초월(X) 등급입니다." },
	{ "단축키", "E 감정 표현 · G 묶기 · X 떼기/쪼개기 · R 손패 복귀 · Z 되돌리기 · A 능력/변환 · P 패 먹기 · Enter 제출 · Esc 닫기" },
	{ "증강 문양", "Game-icons.net  ·  CC BY 3.0  ·  원본 도안에 금속 음영과 음각을 더했습니다.\nIcons made by Lorc, Delapouite, Skoll, Faithtoken, Willdabeast, DarkZaitzev, Andy Meneely, Caro Asercion, Aussiesim and Sbed." },
}

if touch then
	table.insert(tips,1,{"터치 조작","타일을 탭해서 고른 뒤 빈 테이블이나 ＋를 누르세요. 손잡이를 탭하면 조합 전체가 선택됩니다. 바로 끌어 놓으면 그 위치에 남습니다. 손패가 많으면 화살표로 넘기세요."})
	table.insert(tips,2,{"화면 확대","세로 화면에서 테이블의 확대를 누르면 타일이 커집니다. 원래대로를 누르면 점수판으로 돌아갑니다. 상대를 한 번 탭하면 표적이 되고 다시 탭하면 증강이 보입니다."})
end

startCast = function(id, mode)
	Audio.play("click")
	skill = id
	castMode = mode
	ticketFromSkills = modal=="skills"
	if mode then positions.ticketHand=0 end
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
	local btn = Ink.button
	local use = modal == "skills"
	local seat = if use then s.seat else inspect
	local p = s.players[seat]
	if not p then return end
	local heading = p.name .. "  " .. p.gold .. "G  ·  " .. #p.build .. "/" .. C.limit .. "개"
	K.fit(text(v, 23, 68, if use then w - 250 else w - 46, 26, heading, 19, c.white), 11)
	local comboTxt = if #p.names == 0 then "활성 콜라보 없음" else "활성 콜라보  ·  " .. table.concat(p.names, " · ")
	K.fit(text(v, 23, 94, w - 46, 24, comboTxt, 16, c.accent), 11)
	if use then
		K.fit(text(v, w - 250, 68, 226, 26, if (s.prison or 0)>0 then "능력 봉인 중" elseif not canUseManual() then "지금은 사용 불가" else "상대 턴에도 사용 가능" , 15, if canUseManual() then Ink.c.gold else c.danger, "right", "bold"), 11)
	end
	local yOff = 124
	for _, id in ipairs(p.combos or {}) do
		local recipe = C.comboById[id]
		if recipe and recipe.winCondition then
			local mine = seat == s.seat
			local accent = if mine then c.gold else hex("FF8881")
			local lineH = if w < 670 then 56 else 44
			local band = box(v, 23, yOff, w - 46, lineH, hex(if mine then "392A16" else "421623"), 7)
			K.stroke(band, accent, 1, 0.42)
			K.fit(text(band, 8, 1, 83, lineH - 2, if mine then "판승 조건" else "WARNING", 15,
				accent, "center", "bold"), 11)
			K.fit(text(band, 96, 2, w - 154, lineH - 4, recipe.name .. "  ·  " .. recipe.winCondition,
				16, c.white, "left", "bold", true), 10)
			yOff += lineH + 6
		end
	end
	if use then
		local slots = tickets()
		if #slots>0 then
			HandTickets.row(v,23,yOff,w-46,48,slots,w)
			yOff+=56
		end
	end
	local listIds = table.clone(p.build)
	if p.tempAugment then table.insert(listIds, p.tempAugment) end
	if p.stolen then table.insert(listIds,1,p.stolen) end
	if use and activeCombos.C056 then K.removeNoteSkill(listIds) end
	local stack = w < 700
	local rowH = if stack then 124 else 92
	local area = K.scroll(v, 14, yOff, w - 28, h - yOff - 14, rowH * #listIds + 6, positions, "build" .. seat)
	local rw = w - 42
	for i, id in ipairs(listIds) do
		local card = C.byId[id]
		if id=="A165" and table.find(p.combos or {},"C055") then
			card=table.clone(card)
			card.desc=C.comboById.C055.benefit
		end
		local isTemp = (id == p.tempAugment)
		local accent = K.grades[card.tier]
		local row = Ink.plate(area, 3, 3 + (i - 1) * rowH, rw, rowH - 9, Ink.c.deep, accent, 0.55)
		K.cardIcon(row, 8, 9, 60, card, accent)
		-- Per-match counters published by the server, such as charges and levels.
		local memo = p.notes and p.notes[id]
		local name = card.name .. (if isTemp then " (임시)" elseif p.stolen==id then " (탈취)" elseif id=="A154" and use and s.eggNumber then " · "..s.eggNumber.."번 "..s.eggGold.."G" elseif id=="A121" and p.luckyNumber then " · "..p.luckyNumber else "") .. (if memo then " · " .. memo else "")
		local families={}
		for _,recipe in ipairs(C.collabsFor(id)) do table.insert(families,recipe.family or recipe.character) end
		local meta = C.tiers[card.tier] .. " · " .. (if #families>0 then table.concat(families," / ") else "독립") .. " · " .. (if card.kind == "passive" then "자동" else "수동")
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
			btn(row, rw - 118, by, 108, 54, if can then "쓰기 " .. rem elseif id == "A015" and s.jokerFull and rem > 0 then "조커 한도" else "다 썼어요", "go", if can then function() startCast(id, nil) end else nil, if can then 20 else 15)
		elseif seat == s.seat then
			btn(row, rw - 118, by, 108, 54, "콜라보", "ability", function() openRecipes(id) end, 17)
		end
	end
end

local function orderView(v, w, h)
	if not me or s.phase ~= "shop" then return end
	local offers = s.orders or {}
	local left = s.ordersLeft or 0
	local narrow = w < 660
	local rw = w - 50
	local rh = if narrow then 168 else 132
	K.fit(text(v, 24, 70, w - 48, 30, "보유 " .. me.gold .. "G   ·   지정 주문 " .. left .. "회   ·   진열·리롤 구매는 차감 없음", 18, c.gold, "left", "bold"), 11)
	if #offers == 0 then
		K.fit(text(v, 28, 120, w - 56, 84, if left == 0 then "이번 매치의 지정 주문을 사용했어요. 진열·리롤로 나온 재료는 계속 구매할 수 있어요." else "콜라보 재료를 하나 보유하면 부족한 재료를 지정 주문할 수 있어요.", 20, c.sub, "center", "bold", true), 12)
		btn(v, w / 2 - 118, 220, 236, 54, "콜라보 도감", "ability", function() openRecipes() end, 18)
		return
	end
	local area = K.scroll(v, 16, 106, w - 32, h - 120, rh * #offers + 4, positions, "orders")
	for i, offer in ipairs(offers) do
		local def, recipe = C.byId[offer.id], C.comboById[offer.recipe]
		local accent = K.grades[def.tier]
		local row = K.row(area, 4, 2 + (i - 1) * rh, rw, rh - 10, accent)
		local note = if recipe.tier == 1 then "구매 시 2/2 연계" elseif offer.missing == 1 then "구매 시 완성" else "구매 시 2/3 연계"
		local status = if offer.slot then "진열" else "주문"
		local rwText = if narrow then rw - 24 else rw - 186
		K.cardIcon(row, 10, 10, 54, def, accent)
		K.fit(text(row, 74, 7, rwText - 62, 27, recipe.name .. "  ·  " .. note, 16, if offer.missing == 1 then c.emerald else c.sub, "left", "bold"), 10)
		K.fit(text(row, 74, 35, rwText - 62, 29, C.tiers[def.tier] .. "  " .. def.name, 21, accent, "left", "display"), 11)
		K.fit(text(row, 12, 66, rwText, if narrow then 35 else 48, if offer.missing == 1 then recipe.summary else recipe.pairName .. "  ·  " .. recipe.pairDesc, 15, c.white, "left", "regular", true), 9)
		local allowed = offer.slot ~= nil or left > 0
		local label = if not allowed then "주문 소진" elseif me.gold < offer.cost then (offer.cost - me.gold) .. "G 부족"
			else status .. "  " .. offer.cost .. "G" .. (if #me.build >= C.limit then " · 교체" else "")
		btn(row, if narrow then 12 else rw - 162, if narrow then 106 else 31, if narrow then rw - 24 else 150, if narrow then 44 else 60, label,
			if offer.missing == 1 then "go" else "ability", if allowed and me.gold >= offer.cost then function()
				local order = { id = offer.id, recipe = offer.recipe, price = offer.cost, round = s.round, slot = offer.slot }
				if #me.build >= C.limit then
					pendingReplace = { op = "order", augId = offer.id, order = order }
					show("replace")
				else
					show(nil)
					send("order", order)
					Audio.play("shopBuy")
				end
			end else nil, 17)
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
		local row = K.row(area, 3, (i - 1) * 84, rw, 76, K.grades[def.tier])
		K.cardIcon(row, 8, 11, 54, def, K.grades[def.tier])
		K.fit(text(row, 72, 5, rw - 196, 26, def.name, 18, K.grades[def.tier]), 11)
		K.fit(text(row, 72, 31, rw - 196, 41, def.desc, 14, c.white, nil, "regular", true), 9)
		local needed = pendingReplace.order and table.find(C.comboById[pendingReplace.order.recipe].requiredIds, id)
		btn(row, rw - 116, 12, 106, 52, if needed then "목표 재료" else "바꾸기", "red", if needed then nil else function()
			local pr = pendingReplace
			pendingReplace = nil
			show(nil)
			Audio.play("draftPick", newDef and newDef.tier or 2)
			local payload = pr.order or { slot = pr.slot, item = pr.item, accept = pr.accept }
			payload.replaceId = id
			send(pr.op, payload)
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

local function recipes(v, w, h, x, y)
	activation.folio:resize(x, y, w, h)
	local all = Layout.recipes(C.combos, owned, focusRecipe)
	local items = {}
	for _, item in ipairs(all) do
		local kind=if item.recipe.stageIndex then 1 elseif item.recipe.condition=="growth" then 3 else 2
		if filter==0 or filter==kind then table.insert(items,item) end
	end
	local tw = (w - 86) / 5
	for i, name in ipairs({ "전체", "일반", "애니", "성장", "증강" }) do
		btn(v, 23 + (i - 1) * (tw + 10), 74, tw, 46, name, if filter == i - 1 then "primary" else "secondary", function()
			Audio.play("click")
			filter = i - 1
			focusRecipe=nil
			positions.combos = 0
			show("combos")
		end, 15)
	end
	if filter==4 then
		local rh=if w<650 then 146 else 108
		local grade=positions.codexGrade or 0
		local step=(w-36)/5
		for i,label in ipairs({"전체","실버","골드","프리즘","초월"}) do
			btn(v,19+(i-1)*step,127,step-4,36,label,if grade==i-1 then "primary" else "secondary",function()
				positions.codexGrade=i-1
				positions.augments=0
				show("combos")
			end,14)
		end
		local list={}
		for tier=4,1,-1 do
			if grade~=0 and grade~=tier then continue end
			for _,def in ipairs(C.items) do if def.tier==tier then table.insert(list,def) end end
		end
		local area=K.scroll(v,14,170,w-28,h-182,#list*rh+4,positions,"augments")
		for i,def in ipairs(list) do
			local accent=K.grades[def.tier]
			local row=K.row(area,4,(i-1)*rh,w-46,rh-8,accent)
			K.cardIcon(row,10,8,44,def,accent)
			K.fit(text(row,64,6,w-126,24,def.id.."  "..def.name..(if owned[def.id] then "  ✓" else ""),18,accent,"left","display"),11)
			local family=C.collabsFor(def.id)[1]
			local affiliations={}
			for _,f in ipairs(C.collabsFor(def.id)) do table.insert(affiliations,f.family or f.character or f.name) end
			if family then
				K.hit(row,0,0,w-46,rh-8,function() openRecipes(def.id) end,10)
			end
			K.fit(text(row,64,30,w-126,22,C.tiers[def.tier].." · "..C.categories[def.category]..(if family then " · "..table.concat(affiliations," / ").."  ›" else " · 독립"),14,c.sub,"left"),10)
			K.fit(text(row,12,54,w-74,rh-68,def.desc,16,c.white,"left","regular",true),10)
		end
		return
	end
	local stack = w < 700
	local rowH = if stack then 222 else 158
	local total = 4
	for _, item in ipairs(items) do
		item.height = if item.recipe.stageIndex then (if stack then 388 else 292)+(if positions.expanded==item.recipe.id then math.ceil(#item.recipe.requiredIds/(stack and 2 or 3))*31+10 else 0) else rowH + (if item.recipe.winCondition then (if stack then 54 else 44) else 0)
		total += item.height
	end
	local area = K.scroll(v, 14, 130, w - 28, h - 144, total, positions, "combos")
	local top = 6
	local rw = w - 42
	for i, item in ipairs(items) do
		local def = item.recipe
		local accent = K.grades[def.tier + 1]
		if def.stageIndex then
			local level=C.stage(def,owned)
			local tint=if level>=2 then c.emerald else c.accent
			local row=K.row(area,5,top,rw-4,item.height-12,tint)
			top+=item.height
			K.cardIcon(row,12,10,48,def,tint)
			K.fit(text(row,70,7,rw-206,27,def.family.."   /   "..def.name,19,tint,"left","display"),11)
			K.fit(text(row,70,35,rw-90,24,K.stageText(def,owned),15,c.white,"left"),10)
			local expanded=positions.expanded==def.id
			btn(row,rw-132,5,114,30,if expanded then "접기" else "재료 "..#def.requiredIds.."개", "secondary", function()
				positions.expanded=if expanded then nil else def.id
				show("combos")
			end,14)
			K.fit(text(row,14,61,rw-34,23,"최고 단계만 적용   ·   5단계는 프리즘 이상 1개 필수",14,c.accent,"left"),10)
			local dy=86
			for stage=2,5 do
				local ht=if stage==5 then (stack and 110 or 73) else (stack and 55 or 36)
				local col=if stage==level then c.emerald elseif stage<level then c.accent else c.sub
				local state=if stage==level then "활성" elseif stage<level then "달성" else "잠금"
				K.fit(text(row,10,dy,62,ht,stage.." · "..state,14,col,"center","bold"),10)
				K.fit(text(row,78,dy,rw-100,ht,def.effects[stage],15,if stage==level then c.white else col,"left","regular",true),10)
				dy+=ht
			end
			if expanded then
				local cols=stack and 2 or 3
				local cell=(rw-28)/cols
				for j,id in ipairs(def.requiredIds) do
					local aug=C.byId[id]
					K.fit(text(row,12+((j-1)%cols)*cell,dy+math.floor((j-1)/cols)*31,cell-5,29,(owned[id] and "✓ " or "· ")..aug.name,14,if owned[id] then c.emerald else K.grades[aug.tier],"left"),10)
				end
			end
			continue
		end
		local solo = #def.requiredIds == 1
		local complete = if solo then activeCombos[def.id] == true else item.left == 0
		local row = K.row(area, 5, top, rw - 4, item.height - 12, if complete then c.emerald else accent)
		top += item.height
		if complete then K.halo(row, rw - 4, item.height - 12, c.emerald, 0.35) end
		K.cardIcon(row, 8, 8, 58, def, accent)
		local names = {}
		for _, id in ipairs(def.requiredIds) do
			table.insert(names, (if owned[id] then "✓ " else "") .. C.byId[id].name)
		end
		local bw = if stack then math.min(106, rw * .256) else 196
		local function openPrint()
			activation.folio:open(def, x, y, w, h, touch)
		end
		K.hit(row, 6, 6, 62, 62, openPrint).ZIndex = 3
		btn(row, if stack then rw-bw-14 else 76, if stack then 12 else 77, bw, 46, "미리보기", "secondary", openPrint, 15)
		local nameW = if stack then rw - 99 - bw else 200
		K.fit(text(row, 76, 8, nameW, 28, def.name, 19, accent, "left", "display"), 11)
		local progress = if solo then (if complete then "각성 완료" elseif item.have == 1 then "성장 중" else "단독 성장")
			else (if complete then "완성 " else "재료 ") .. item.have .. "/" .. #def.requiredIds
		K.fit(text(row, 76, 37, nameW, 24, C.comboTierNames[def.tier] .. "  ·  " .. progress, 15, if complete then c.emerald else c.white), 11)
		local tx, ty, width = if stack then 14 else 290, if stack then 68 else 6, if stack then rw - 34 else rw - 308
		K.fit(text(row, tx, ty, width, 30, table.concat(names, "  +  "), 16, c.accent, nil, "bold", true), 10)
		local pair = if solo then "첫 선택 전용 · "..((me and me.notes and me.notes[def.requiredIds[1]]) or "단독 성장").." · 상점 "..((s.six and s.six.shops) or 0).."/5"
			else "정가 "..def.price.."G · "..(complete and "특수 타일 사용 가능" or "세 재료를 모두 모으면 활성화")
		K.fit(text(row, tx, ty + 32, width, 28, pair, 15, if complete or item.have >= 2 then c.emerald else c.sub, nil, "bold", true), 10)
		K.fit(text(row, tx, ty + 62, width, rowH - ty - 80, (def.benefit or (if def.winCondition then def.summary else def.desc)), 15, c.white, nil, "regular", true), 10)
		if def.winCondition then
			local bh = item.height - rowH - 4
			local band = box(row, 10, rowH - 16, rw - 24, bh, hex("151726"), 5)
			band.Name = "Goal " .. def.id
			box(band, 0, 3, 3, bh - 6, accent)
			K.fit(text(band, 7, 0, 74, bh, "판승 조건", 15, accent, "center", "bold"), 11)
			K.fit(text(band, 86, 1, rw - 118, bh - 2, def.winCondition, 16, c.white, "left", "bold", true), 11)
		end
	end
end

local function ticketView(v,w,h)
	local item = HandTickets.find(tickets(),castMode)
	if not item or not item.enabled then show(nil) return end
	local function back()
		Audio.play("click")
		show(if ticketFromSkills then "skills" else nil)
	end
	HandTickets.picker(v,w,h,item,s,tiles,positions,chosenTiles,color,number,{
		order = Layout.order(s.hand,{},tiles,byNumber,recent),
		back = back,
		pick = function(id,limit)
			if castMode~="return" and id~=chosenTiles[1] then chosenTiles={} end
			togglePickTile(id,limit)
		end,
		change = function(nextColor,nextNumber)
			local t=tiles[chosenTiles[1]]
			if not t then return end
			Audio.play("click")
			color=nextColor or (if castMode=="half" then t.c else color)
			number=nextNumber or (if castMode=="half" then t.n else number)
			show("cast")
		end,
		apply = function()
			if modal~="cast" or not v.Parent or not item.enabled then return end
			show(nil)
			if castMode=="return" then
				send("returnChosen",{tiles=chosenTiles})
				Audio.play("tilePlace")
				return
			end
			local t=tiles[chosenTiles[1]]
			if not t or (t.n==number and t.c==color) then return end
			local payload = {mode=castMode, tile=chosenTiles[1]}
			if castMode=="free" or number~=t.n then payload.number=number end
			if castMode=="free" or color~=t.c then payload.color=color end
			Audio.play("convert")
			send("convert",payload)
		end,
	})
end

local function castView(v, w, h)
	local btn = Ink.button
	local card = if skill then C.byId[skill] else nil
	local kind = card and card.kind
	if skill=="A165" and activeCombos.C055 then
		card=table.clone(card)
		local count=0
		for _,g in ipairs(s.board) do
			for _,id in ipairs(g.ids) do if tiles[id] and not tiles[id].special then count+=1 end end
		end
		card.desc=C.comboById.C055.benefit
		kind="manual"
		K.fit(text(v,22,160,w-44,48,"현재 반환 "..count.."장  ·  "..(if count>=6 then "세계참 해금 가능" else "세계참까지 "..(6-count).."장 부족"),19,if count>=6 then c.emerald else c.gold,"center","bold"),11)
	end
	text(v, 22, 72, w - 44, 30, if card then card.name else "능력 발동", 24, c.accent, "left", "display")
	K.fit(text(v, 22, 104, w - 44, 40, if card then card.desc else "", 16, c.white, nil, "regular", true), 10)

	local partial = skill=="A057"
	local maxTilePick = if partial then math.min(#s.hand-1,2)
		elseif kind == "manual_exchange" or kind == "manual_twin" or kind == "manual_omni_copy" then 2
		elseif kind == "manual_color3" or kind == "manual_num3" then 3
		elseif kind == "manual_color" or kind == "manual_delta" or kind == "manual_half" or kind == "manual_free"
			or kind == "manual_joker_copy" or kind == "manual_scry_swap" or kind == "manual_scry_color"
			or kind == "manual_mirror" or kind=="manual_single" or kind=="manual_trade" then 1
		else 0
	local needsColor = kind == "manual_color" or kind == "manual_color3" or kind == "manual_free" or kind == "manual_half" or kind == "manual_scry_color"
	local needsNum = kind == "manual_num3" or kind == "manual_free" or kind == "manual_half" or kind == "manual_twin"
	local controlsY = if needsNum and needsColor and w<700 and h<550 then 278 else 304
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
		for _,id in ipairs(Layout.order(s.hand,{},tiles,byNumber,recent)) do
			if not tiles[id].sealed and not Rules.isJokerTile(tiles[id]) and (skill~="A057" or table.find(s.lastHit or {},id)) then
				table.insert(candidates,id)
			end
		end
		local large = partial or skill=="A149" or needsTarget or skill=="A051" or skill=="A143"
		local dx,dy = if large then 78 else 58, if large then 94 else 72
		local cols = math.max(1,math.floor((w-58)/dx))
		local handH = if needsNum or needsColor or needsDelta then controlsY-180-offset elseif large then h-258-offset else 120
		local handArea = K.scroll(v,22,170+offset,w-44,handH,math.ceil(#candidates/cols)*dy+4,positions,"castHand")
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

	local ry = controlsY
	if needsColor then
		local step = (w - 40) / 4
		for i = 1, 4 do
			HandTickets.choice(v, 22+(i-1)*step, ry, step-4, 44, C.colors[i], i, color==i, true, function()
				Audio.play("click")
				color = i
				resetOther("number")
				show("cast")
			end)
		end
		ry += 48
	end
	if needsNum then
		local per = if w < 700 then 7 else 13
		local bw = (w - 40) / per
		local step = math.min(52,math.floor((h-80-ry)/math.ceil(13/per)))
		for i = 1, 13 do
			HandTickets.choice(v, 22+(i-1)%per*bw, ry+math.floor((i-1)/per)*step, bw-4, step-5, tostring(i), nil, number==i, true, function()
				Audio.play("click")
				number = i
				resetOther("color")
				show("cast")
			end)
		end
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
	local readyCast = canUseManual() and not unchanged and (not needsTarget or target ~= nil)
		and (if partial then #chosenTiles>0 and #chosenTiles<=maxTilePick else maxTilePick == 0 or #chosenTiles == maxTilePick)
		and (not needsRef or refTile ~= nil)

	btn(v, 22, h - 76, 150, 60, "뒤로", "quiet", function() Audio.play("click"); show("skills") end, 16)
	btn(v, 186, h - 76, w - 208, 60, if readyCast and partial then #chosenTiles.."장 반납" elseif readyCast then "능력 사용" else "먼저 골라 주세요", "go", if readyCast then function()
		local payload = {
			id=skill, target=target, tile=chosenTiles[1], tiles=chosenTiles,
			refTile=refTile, color=color, number=number, delta=delta,
		}
		show(nil)
		Audio.play("click")
		send("use",payload)
	end else nil, 22)
end

local shownModal
show = function(which)
	if which ~= "combos" then activation.folio:close() end
	if which then cancelDrag() end
	if popup then popup:Destroy(); popup = nil end
	dialogTimer = nil
	modal = which
	if not which then shownModal = nil return end
	popup = K.hit(root, 0, 0, W, H, function() show(nil) end, 0)
	dimScreen(popup, 0.32)
	-- Sheets start below the system row in portrait and beside it in landscape.
	local w, h, x, y
	if port then
		w = math.min(W - 2 * P, 720)
		h = math.min(H - layout.row - 14, if which == "mobileMenu" then (if s.phase == "lobby" then 330 else 640) elseif which == "settings" then 440 elseif which == "emotes" then 690 else 900)
		x, y = (W - w) / 2, layout.row + 4 + (H - layout.row - 14 - h) / 2
	else
		w = math.min(W - 2 * math.max(P, layout.corner + 4), 1000)
		h = math.min(H - 16, if which == "mobileMenu" and s.phase == "lobby" then 330 elseif which == "settings" then 440 elseif which == "emotes" then 430 else 660)
		x, y = (W - w) / 2, (H - h) / 2
	end
	-- Keep the store and hand pickers clear of CoreGui without sacrificing the
	-- whole left and right strips of the screen to one corner.
	local handPicker = which == "cast" and castMode
	local storeSheet = which == "closet" or which == "season"
	local playSheet = which == "cast" or which == "settings" or which == "skills" or which == "build" or which == "mobileMenu" or which == "help"
	if not port and ((storeSheet and w < 740) or (playSheet and w < 660)) then
		local left = math.max(P, layout.corner + 4)
		w = math.min(W - left - P, 1000)
		x = left
		if w < 700 and storeSheet then
			x, y = P, layout.row + 4
			w, h = W - 2 * P, H - y - P
		end
	end
	if which == "exitBots" then
		local short = math.min(h, 242)
		y, h = y + (h - short) / 2, short
	elseif handPicker then
		local cap = if castMode == "return" then (if port then 570 else 490) elseif port then 750 else 660
		local fit = math.min(h, cap)
		y, h = y + (h - fit) / 2, fit
	end
	local printed = which == "settings" or which == "help" or which == "mobileMenu" or which == "skills"
		or which == "cast" or which == "build" or which == "exitBots" or which == "review"
		or (which == "season" and lounge.season.charging())
	local v = if printed then Ink.panel(popup,x,y,w,h) else K.panel(popup, x, y, w, h, nil, nil, 18)
	v.Active = true
	if which ~= shownModal and not reduceMotion then K.arrive(v, 22) end
	shownModal = which
	local title = ({
		mobileMenu = "메뉴",
		review = "지난 판  ·  최종 보드",
		exitBots = "봇전 종료",
		orders = "콜라보 재료 주문",
		closet = "꾸미기",
		season = lounge.season.title(),
		settings = "환경 설정",
		lab = if activation.preview then "연습실" else "관리자 연습실",
		emotes = "감정 표현",
		help = "플레이 방법",
		combos = "도감 · 콜라보 "..#C.combos.." / 증강 "..#C.items,
		skills = "내 능력",
		cast = if castMode=="return" then "선택 반납권" elseif castMode=="free" then "자유 변환권" elseif castMode=="half" then "반자유 변환권" else "능력 쓰기",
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
	K.outline(K.fit(text(v, 22, 10, if which == "closet" or which == "season" then math.min(176,w*0.22) else w - (if which == "lab" then 452 else 208), 46, title, 28, c.white, "left", "display"), 13), c.deep, 2.5)
	dialogTimer = K.outline(text(v, w - 172, 12, 90, 43, "", 23, c.accent, "center", "display"), c.deep, 2)
	local close = (if printed then Ink.cap else K.cap)(v, w - 72, 9, 58, 50, "red", function() Audio.play("click"); show(nil) end, "Action · 닫기")
	for _, angle in ipairs({ 45, -45 }) do
		local stroke = box(close, 17, 20, 24, 6, c.white, 3)
		stroke.Rotation = angle
		stroke.ZIndex = 3
	end
	box(v, 22, 65, w - 44, if printed then 1 else 2, if printed then Ink.c.gold else c.white, 1).BackgroundTransparency = if printed then 0.6 else 0.8
	if which == "exitBots" then
		local btn = Ink.button
		K.fit(text(v, 22, 76, w - 44, h - 166, "진행 중인 봇전을 끝내고 방 목록으로 돌아갈까요?", 21, c.white, "center", "bold"), 12)
		local bw = (w - 56) / 2
		btn(v, 22, h - 78, bw, 56, "계속하기", "secondary", function() show(nil) end, 20)
		btn(v, w - bw - 22, h - 78, bw, 56, "종료하기", "red", function() show(nil) send("roomLeave") end, 20)
	elseif which == "review" and s.review then
		activation.review.draw(v, 12, 72, w-24, h-84, s, C, tiles, Wardrobe.style(K.wear.felt))
	elseif which=="mobileMenu" then
		Mobile.menu(v,w,h,s,show,lounge.open,openRecipes,function() show(nil) send("roomLeave") end)
	elseif which == "season" then
		lounge.season.draw(v,w,h,s)
	elseif which == "closet" then
		lounge.closet(v,w,h,s)
	elseif which == "lab" then
		lounge.lab(v,w,h,s)
		if activation.preview then
			btn(v, 109, 14, 73, 39, "VFX", "secondary", function() activation.preview:toggle(W, H) end, 15)
		end
	elseif which == "emotes" then
		lounge.emotes(v,w,h,s)
	elseif which == "settings" then
		local rows={
			{"배경 음악",Audio.isBgmEnabled(),function() Audio.setBgmEnabled(not Audio.isBgmEnabled()) end},
			{"효과음",Audio.isSfxEnabled(),function() Audio.setSfxEnabled(not Audio.isSfxEnabled()) end},
			{"스킬 음성",activation.voice.enabled,function() activation.voice:setEnabled(not activation.voice.enabled) end, next(activation.voice.clips) == nil},
			{"모션 줄이기",reduceMotion,function() reduceMotion=not reduceMotion end},
		}
		local step=(h-168)/4
		for i,row in ipairs(rows) do
			Ink.switch(v,22,77+(i-1)*step,w-44,step-6,row[1],row[2],if row[4] then nil else function()
				row[3]()
				render()
			end)
		end
		local bw = (w-56)/2
		Ink.button(v,22,h-80,bw,56,"플레이 방법","secondary",function() show("help") end,17)
		Ink.button(v,34+bw,h-80,bw,56,"보드 꾸미기","primary",function() lounge.open(s,"felt") end,17)
	elseif which == "help" then
		local stack = w < 700
		local rh = if stack then 122 else 92
		local area = K.scroll(v, 16, 76, w - 32, h - 92, #tips * rh, positions, "help")
		for i, tip in ipairs(tips) do
			local card = Ink.plate(area, 0, (i - 1) * rh, w - 46, rh - 8, Ink.c.deep, Ink.c.sub, 0.79)
			if stack then
				text(card, 14, 6, w - 74, 26, tip[1], 18, c.accent, "left", "display")
				K.fit(text(card, 14, 32, w - 74, rh - 46, tip[2], 16, c.white, nil, "regular", true), 11)
			else
				K.fit(text(card, 14, 0, 146, rh - 8, tip[1], 18, c.accent, "left", "display"), 11)
				K.fit(text(card, 170, 4, w - 230, rh - 16, tip[2], 16, c.white, nil, "regular", true), 11)
			end
		end
	elseif which == "combos" then
		recipes(v, w, h, x, y)
	elseif which == "cast" then
		if castMode then ticketView(v,w,h) else castView(v, w, h) end
	elseif which == "orders" then
		orderView(v, w, h)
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
	local duration = if s.phase == "review" then s.review.seconds
		elseif s.phase == "over" then C.overSeconds
		elseif s.phase == "shop" then C.shopSeconds
		elseif s.phase == "draft1" or s.phase == "draft2" or s.phase == "round_draft" then C.draftSeconds
		else s.turnDuration or C.turnSeconds
	-- A freshly synced client clock can trail the server by a fraction.
	remaining = math.min(duration, remaining)
	local secInt = math.ceil(remaining)
	local caption = if duration < 1 or (s.phase == "review" and remaining > math.floor(duration)) then string.format("%.1f초", math.max(0, math.ceil(remaining * 10 - 1e-6)) / 10) else secInt .. "초"
	local tint = if s.phase == "review" then c.gold elseif remaining <= 5 then c.danger elseif remaining <= 10 then c.gold else c.accent
	timer.Text = caption
	timer.TextColor3 = tint
	-- The last five seconds tick visibly, even with the sound off.
	timer.TextSize = timerBase * (if duration < 1 then 0.90 elseif s.phase ~= "review" and remaining <= 5 and remaining > 0 and not reduceMotion then 1.22 - 0.22 * (remaining % 1) else 1)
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
	feltBox, rackBox, groupRects, surface.rack = nil, nil, {}, nil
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
	-- Do not cover the submit button or board during a 3s / 0.2s response window.
	vfxLayer.Visible = not shortTurn()
	activation:setReduced(reduceMotion)
	scoreRects, chipRefs = {}, {}
	if s.phase~="turn" then tableRect=nil activation.pieces = {} end
	scenery()
	header()
	if s.phase == "lobby" then
		home.draw(page, s, layout, { positions = positions, rects = scoreRects })
	elseif s.phase == "review" then
		tableRect = activation.review.draw(page, P, layout.top+2, W-2*P, H-layout.top-P-2,
			s, C, tiles, Wardrobe.style(K.wear.felt), activation.pieces)
	elseif s.phase == "turn" then
		local afterScores = scores()
		layout.tableTop = augmentStrip(afterScores)
		redrawBoard()
		drawPickOverlay()
	else
		market()
	end
	if s.phase ~= "turn" then Vfx.reflow(activation.view()) end
	show(modal)
	clock()
	animate = false
end

local function measure()
	local size = backdrop.AbsoluteSize
	local gap, origin = probe.AbsolutePosition, backdrop.AbsolutePosition
	local nextLayout = Layout.screen(size.X, size.Y, touch, {
		w = math.max(0, gap.X - origin.X),
		h = math.max(0, gap.Y - origin.Y) + probe.AbsoluteSize.Y,
	})
	local screen, start = wash.AbsoluteSize, wash.AbsolutePosition
	local glass = { w = math.max(1, screen.X), h = math.max(1, screen.Y), x = origin.X - start.X, y = origin.Y - start.Y }
	nextLayout.glass = glass
	nextLayout.printKey = table.concat({ nextLayout.w, nextLayout.h, nextLayout.row, nextLayout.scale, glass.w, glass.h, glass.x, glass.y }, "/")
	scale.Scale = nextLayout.scale
	if not layout or layout.w ~= nextLayout.w or layout.h ~= nextLayout.h
		or layout.corner ~= nextLayout.corner or layout.row ~= nextLayout.row
		or layout.systemCorner ~= nextLayout.systemCorner or layout.systemHeight ~= nextLayout.systemHeight
		or layout.printKey ~= nextLayout.printKey then
		layout = nextLayout
		W, H, P, port, compact = layout.w, layout.h, layout.pad, layout.portrait, layout.compact
		root.Size = UDim2.fromOffset(W, H)
		if activation.preview then activation.preview:resize(W, H, layout.corner, layout.row) end
		positions = {hand = if next(recent) then math.huge else 0}
		render()
	end
end

measure()
backdrop:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
backdrop:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)
wash:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
-- The chat icon can come and go, and the free part of the row moves with it.
probe:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
probe:GetPropertyChangedSignal("AbsolutePosition"):Connect(measure)

remote.OnClientEvent:Connect(function(update)
	lounge.season.receive(update.bonus,update.profile)
	local previous = s
	local prevPhase = s and s.phase
	if not s or s.session~=update.session then
		lastEventSeq=0
		activation:newMatch()
		vfxLayer:ClearAllChildren()
		recentTriggered={}
		shownRecipes={}
		scoreRects={}
		chipRefs={}
	elseif prevPhase == "review" and update.phase ~= "review" then
		-- A late audio load must never cover the first card or take time out
		-- of selection. All other seats have already entered this phase.
		activation:reset()
		vfxLayer:ClearAllChildren()
	elseif s.round ~= update.round then
		activation:nextRound()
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
	if previous and previous.eclipsed ~= update.eclipsed then
		selected, saved, surface.spots = {}, {}, {}
	end
	if update.finish and (not previous or not previous.finish) then positions.hand=1 end
	if not previous or previous.turnId~=update.turnId or previous.phase~=update.phase or previous.matchId~=update.matchId then K.specialIndex=nil K.pendingSpecial=nil end
	s = update
	K.syncNotes(previous)
	me = s.players[s.seat]
	owned, activeCombos, tiles = {}, {}, {}
	for _, id in ipairs(if me then me.build or {} else {}) do owned[id] = true end
	for _, cid in ipairs(if me then me.combos or {} else {}) do if C.comboById[cid] and not C.comboById[cid].stageIndex then activeCombos[cid] = true end end
	activeCombos.rules=(s.levels or {})[8] or 0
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
		if s.phase == "review" or (modal ~= "help" and modal ~= "combos") then modal = nil end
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
				before.n ~= after.n or before.c ~= after.c or before.joker ~= after.joker or (after.sealed and not before.sealed) then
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
		if modal == "cast" then
			if castMode then
				local item=HandTickets.find(tickets(),castMode)
				if not item or not item.enabled then modal=nil end
			elseif not canUseManual() or s.used[skill] then
				modal=nil
			end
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
	processEvents(s.events, previous)

	local nowMyTurn = myTurn()
	if nowMyTurn and (not prevTurn or actionDone) and not wasMyTurn then
		Audio.play("turnStart")
	end
	wasMyTurn = nowMyTurn
end)

reactions.OnClientEvent:Connect(function(session,seat,id)
	if not s or session~=s.session then return end
	local rect=scoreRects[seat]
	if not rect then
		local sw=(W-P*2)/4
		rect={x=P+(seat-1)*sw,y=layout.top,w=sw,h=80}
	end
	lounge.bubble(vfxLayer,rect,seat,id,reduceMotion)
end)

Input.InputBegan:Connect(function(input, processed)
	if processed or not s or Input:GetFocusedTextBox() then return end
	local key = input.KeyCode
	if activation.preview then
		if key == Enum.KeyCode.F8 or (activation.preview.open and key == Enum.KeyCode.Escape) then
			activation.preview:toggle(W, H)
			return
		end
		if activation.preview.open then return end
	end
	if key==Enum.KeyCode.E and not modal and not s.pendingDrawPick then show("emotes")
	elseif key == Enum.KeyCode.Escape then
		if activation.folio.panel then activation.folio:close()
		elseif modal then Audio.play("click"); show(nil)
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

activation.heartbeat = RunService.Heartbeat:Connect(function(dt)
	clock()
	activation:step(dt)
	activation.folio:step(dt)
	if activation.preview and activation.preview.open then activation.preview:step(dt) end
end)
-- PlayerGui persists across spawns. A shot belongs to the previous view,
-- but the recording cap belongs to the match, so don't reset that counter.
do
	local function clearPresentation()
		activation.folio:close()
		if activation.preview and activation.preview.open then
			activation.preview:close()
		end
		activation:reset()
	end
	activation.respawn = Players.LocalPlayer.CharacterAdded:Connect(clearPresentation)
	gui.Destroying:Connect(function()
		activation.heartbeat:Disconnect()
		activation.respawn:Disconnect()
		clearPresentation()
	end)
end
remote:FireServer({ op = "hello" })
