-- Real commands and attack resolutions shared by the offline VFX fixtures.
-- Leave the public log intact while testing each recipient, including seat 0.
local C = require("../src/shared/Catalog")
local Rules = require("../src/shared/Rules")
local Engine = require("../src/server/Engine")(C, Rules)
local State, Attack = Engine.MatchState, Engine.AttackResolver

local function fresh(build, target, n)
	local m = Engine.new(5118, 0, n or 3)
	for seat, ids in ipairs({build or {}, target or {}}) do
		for _, id in ipairs(ids) do assert(Engine.ShopService.grantAugment(m, m.players[seat], id)) end
	end
	m:startRound(0)
	return m, m.players[1], m.players[2]
end

local function command(m, seat, data)
	local err = m:command(seat, data, 1)
	assert(not err, tostring(err))
end

local function value(m, p, i, n, c)
	local id = p.hand[i]
	assert(Engine.TilePool.convertTile(m.tiles, id, n, c, false))
	return id
end

local function submit(m, seat, both)
	local p, board = m.players[seat], {}
	for i = 1, (if both then 2 else 1) do
		local ids = {}
		for suit = 1, 3 do table.insert(ids, value(m, p, 3*(i-1)+suit, if i == 1 then 5 else 9, suit)) end
		table.insert(board, { ids = ids })
	end
	command(m, seat, { op = "play", board = board })
end

local function results(m, callback)
	local base = m.eventSeq
	local before, after = {}, {}
	for i = 0, #m.players do
		before[i] = m:view(i)
		before[i].events = {}
	end
	callback()
	for i = 0, #m.players do
		local view = m:view(i)
		local events = {}
		for _, ev in ipairs(view.events) do
			if ev.seq > base then
				if ev.fxTiles then
					assert(i > 0)
					for _, id in ipairs(ev.fxTiles) do assert(table.find(view.hand, id), "non-owner tile leaked") end
				end
				table.insert(events, ev)
			end
		end
		view.events = events
		after[i] = view
	end
	for _, ev in ipairs(m.events) do
		assert(not ev.fxTiles, "private anchors must never enter the public log")
	end
	return { before = before, after = after }
end

local function find(case, viewer, source, kind)
	for _, ev in ipairs(case.after[viewer].events) do
		if ev.source == source and ev.kind == kind then return ev end
	end
	error("Missing " .. source .. " " .. kind .. " event")
end

-- The motion player needs a plain table and a three-target server packet.
-- Its playback contract is independent of the season's win conditions.
local function renderCases(mode)
	local data = {}
	local m = fresh()
	data.plain = results(m, function() submit(m, 1, true) end)
	if mode == "motion" then
		m = fresh({}, {}, 4)
		data.C052 = results(m, function()
			for seat = 2, 4 do
				assert(Attack.resolve(m, 1, seat, 6, { sourceId = "C052", unbound = true }) == 6)
			end
		end)
		return data
	end
	-- Test the actual unlock packet for each 6.0 recipe. The two growth
	-- recipes activate on awakening and the time family needs five items.
	for _, recipe in ipairs(C.combos) do
		if recipe.stageIndex and recipe.id ~= "C038" then continue end
		local id = recipe.id
		local list = table.clone(recipe.requiredIds)
		if recipe.stageIndex then
			table.sort(list, function(a,b)
				local x,y = C.byId[a].tier,C.byId[b].tier
				return x > y or (x == y and a < b)
			end)
			while #list > 5 do table.remove(list) end
		end
		local last = if #list > 1 then table.remove(list) else nil
		local game, actor = fresh(list, {}, 4)
		data[id] = results(game, function()
			if last then
				assert(Engine.ShopService.grantAugment(game, actor, last))
			else
				actor.awakened = id
				if id == "C053" then actor.opened = 8 end
				State.recomputeCombos(game, actor)
			end
		end)
		assert(find(data[id], 0, id, "collab_unlock"))
	end
	return data
end

local function cases(includeSingles)
	if includeSingles == "motion" or includeSingles == "unlock" then return renderCases(includeSingles) end
	local data = {}
	do
		local m, p, q = fresh({ "A161" })
		local old = {}
		for _, id in ipairs(q.hand) do old[id] = m.tiles[id].n end
		data.A161 = results(m, function() command(m, 1, { op = "use", id = "A161", target = 2 }) end)
		for i = 0, 3 do
			local ev = find(data.A161, i, "A161", "theft")
			assert(ev.count == 4 and ev.credits == 2 and ev.to == 2 and ev.seat == 1)
			if i == 2 then
				assert(#ev.fxTiles == 4)
				for _, id in ipairs(ev.fxTiles) do assert(m.tiles[id].n == 14 - old[id] and old[id] ~= 7) end
			else assert(not ev.fxTiles) end
		end
		assert(p.pendingReturn == 2)
		m,p,q = fresh({ "A161" }, { "A117" })
		p.pendingReturn = 3
		data.blocked = results(m, function() command(m, 1, { op = "use", id = "A161", target = 2 }) end)
		local noFlip = find(data.blocked, 2, "A161", "trigger")
		assert(noFlip.count == 0 and noFlip.credits == 1 and not noFlip.fxTiles and p.pendingReturn == 4)
	end
	do
		local m, p, q = fresh({}, { "A162" })
		data.A162 = results(m, function() assert(Attack.resolve(m, 1, 2, 5, { sourceId = "A160" }) == 2) end)
		local ev = find(data.A162, 0, "A162", "block")
		assert(ev.before == 5 and ev.after == 2 and ev.incomingSeat == 1 and ev.incomingSource == "A160")
		assert(not ev.fxTiles and #find(data.A162, 2, "A162", "block").fxTiles == 2)
		State.resetCycleCounters(m)
		data.zero = results(m, function() assert(Attack.resolve(m, 1, 2, 1, { sourceId = "A160" }) == 0) end)
		assert(find(data.zero, 0, "A162", "block").after == 0 and find(data.zero, 1, "A160", "trigger"))
		assert(q.roundUses.A162 == 2)
		m,p,q = fresh({}, { "A162" })
		data.wards = results(m, function()
			assert(Attack.resolve(m, 1, 2, 4, { sourceId = "A003" }) == 2)
			assert(Attack.resolve(m, 3, 2, 2, { sourceId = "A160" }) == 0)
		end)
		assert(q.roundUses.A162 == 2)
	end
	do
		local m, p, q = fresh({ "A160" })
		data.A160 = results(m, function() assert(Attack.resolve(m, 1, 2, 4, {}) == 4) end)
		local ev = find(data.A160, 2, "A160", "effect")
		assert(ev.soldiers == 1 and ev.joined == 1 and ev.to == 2 and #ev.fxTiles == 4 and p.soldiers == 1)
		State.resetCycleCounters(m)
		data.sortie = results(m, function() submit(m, 1) end)
		assert(find(data.sortie, 0, "A160", "attack").amount == 1)
	end
	do
		local m, p, q = fresh({ "A163" }, { "A047", "A043" }, 2)
		data.A163 = results(m, function() submit(m, 1, true) end)
		local ev = find(data.A163, 2, "A163", "attack")
		assert(ev.from == 1 and ev.seat == 2 and ev.amount == 6 and #ev.fxTiles == 6)
		assert(not find(data.A163, 1, "A163", "attack").fxTiles)
		assert(not q.roundUses.A047 and not q.roundUses.A043)
		m,p,q = fresh({ "A163" }, {}, 2)
		q.attackAddedInCycle = 8
		data.cap = results(m, function() submit(m, 1, true) end)
		assert(find(data.cap, 1, "A163", "trigger").to == 2)
	end
	do
		local m, p = fresh({ "A166" }, {}, 2)
		local id = value(m, p, 1, 5, 1)
		data.A166 = results(m, function() command(m, 1, { op = "use", id = "A166", tile = id, target = 2 }) end)
		for i = 0, 2 do
			local ev = find(data.A166, i, "A166", "luck")
			assert(ev.fx == "write" and not ev.number and not string.find(ev.text, "5"))
			if i == 1 then assert(ev.fxTiles[1] == id and data.A166.after[i].players[1].notes.A166 == "5번")
			else assert(not ev.fxTiles and not data.A166.after[i].players[1].notes.A166) end
		end
		command(m, 1, {op = "draw"})
		data.verdict = results(m, function() submit(m, 2) end)
		local reveal = find(data.verdict, 0, "A166", "luck")
		assert(reveal.fx == "verdict" and reveal.number == 5 and not p.noteNumber)
		assert(find(data.verdict, 0, "A166", "attack").amount == 4)
	end
	if includeSingles == "routing" then
		for id, capture in pairs(renderCases("unlock")) do data[id] = capture end
	else
	do
		local m = fresh({ "A161", "A162", "A163" }, {}, 4)
		data.reverseAll = results(m, function() command(m, 1, { op = "use", id = "A161", target = 2 }) end)
		data.C051 = results(m, function() submit(m, 1, true) end)
		for i = 2, 4 do
			local n = 0
			for _, ev in ipairs(data.C051.after[i].events) do
				if ev.source == "C051" and ev.kind == "attack" then
					assert(ev.amount == 8 and (ev.fxTiles ~= nil) == (ev.seat == i))
					n += 1
				end
			end
			assert(n == 3)
		end
	end
	do
		local m, p = fresh(C.comboById.C052.requiredIds, {}, 4)
		p.awakened,p.soldiers="C052",6
		State.recomputeCombos(m,p)
		State.resetCycleCounters(m)
		data.C052 = results(m, function() submit(m, 1) end)
		local ev = find(data.C052, 0, "C052", "attack")
		assert(ev.power == 6 and ev.amount == 6 and p.roundUses.A160 == 1)
	end
	do
		local m, p = fresh(C.comboById.C053.requiredIds)
		data.C053=results(m,function()
			p.opened,p.awakened=8,"C053"
			State.recomputeCombos(m,p)
		end)
		assert(find(data.C053,0,"C053","collab_unlock").gate==8)
		data.gateBlock=results(m,function() assert(Attack.resolve(m,2,1,5,{unbound=true})==0) end)
		assert(data.C053.after[0].players[1].notes.C053)
		data.release=results(m,function() submit(m,1,true) end)
	end
	do
		local m = fresh()
		data.plain = results(m, function() submit(m, 1, true) end)
		m = fresh({"A159"})
		data.unlock=results(m,function() m.players[1].awakened="C052" State.recomputeCombos(m,m.players[1]) end)
		assert(find(data.unlock, 2, "C052", "collab_unlock"))
	end
	-- Real, server-authoritative casts for the shared stage. The final
	-- example spends the match point on the opponent's submission.
	for _, id in ipairs({ "C055", "C060" }) do
		local m, p, q = fresh(C.comboById[id].requiredIds, {}, 4)
		for i=1,#q.hand do value(m,q,i,i,1) end
		local request
		if id == "C055" then
			request = { op = "use", id = "A165", target = 2 }
		elseif id == "C060" then
			request = { op = "use", id = "A172", tiles = {value(m,p,1,2,1),value(m,p,2,4,2)} }
		end
		data[id] = results(m, function() command(m,1,request) end)
		assert(find(data[id], 0, id, "combo"))
	end
	do
		local m,p = fresh(C.comboById.C056.requiredIds, {}, 3)
		p.roundUses.verdict=1
		p.vp = m.targetVP - 1
		command(m,1,{op="use",id="A166",tile=value(m,p,1,5,1),target=3})
		command(m,1,{op="draw"})
		data.C056 = results(m, function() submit(m,2) end)
		local verdict = find(data.C056, 0, "C056", "prism_win")
		assert(verdict.match and verdict.verdict == 5 and m.phase == "over")
	end
	for _,id in ipairs({ "C038", "C057", "C058" }) do
		local m,p = fresh(C.comboById[id].requiredIds, {}, 3)
		if id=="C038" then p.roundUses.turns=3 end
		local ids = {}
		for i=1,4 do ids[i]=value(m,p,i,i+6,1) end
		data[id] = results(m, function() command(m,1,{op="play",board={{ids=ids}}}) end)
		assert(find(data[id],0,id,"combo"))
		if id == "C038" then
			data.timeWin = results(m, function()
				assert(m:tick(m.deadline))
				assert(m:tick(m.deadline))
			end)
			assert(find(data.timeWin,0,"C038","prism_win"))
		end
	end
	do
		local m,p = fresh(C.comboById.C059.requiredIds, {}, 2)
		command(m,1,{op="draw"})
		submit(m,2)
		local board = Rules.copyBoard(m.board)
		table.insert(board[1].ids, value(m,p,1,5,4))
		table.insert(board,{ids={value(m,p,2,9,1),value(m,p,3,9,2),value(m,p,4,9,3)}})
		data.C059 = results(m, function() command(m,1,{op="play",board=board}) end)
		assert(find(data.C059,0,"C059","prism_win"))
	end
	end
	if includeSingles then
		-- Capture the remaining linked IDs through the actual rule engine.
		for _, id in ipairs({"A053","A054","A060","A159","A164","A165","A167","A168","A169","A170","A171","A172"}) do
			local m,p,q=fresh({id},{},2)
			local request
			if id=="A164" then
				request={op="use",id=id}
			elseif id=="A165" then
				for i=1,#q.hand do value(m,q,i,i,1) end
				request={op="use",id=id,target=2}
			elseif id=="A172" then
				request={op="use",id=id,tiles={value(m,p,1,2,1),value(m,p,2,4,2)}}
			elseif id=="A054" or id=="A169" then
				local group={}
				for i=1,4 do group[i]=value(m,p,i,i+5,1) end
				request={op="play",board={{ids=group}}}
			elseif id=="A170" then
				command(m,1,{op="draw"})
				submit(m,2)
				p.boredom=3
				local board=Rules.copyBoard(m.board)
				table.insert(board[1].ids,value(m,p,1,5,4))
				request={op="play",board=board}
			elseif id=="A167" then
				command(m,1,{op="draw"})
				command(m,2,{op="draw"})
			end
			data[id]=results(m,function()
				if request then command(m,1,request)
				elseif id=="A171" then Attack.resolve(m,2,1,5,{unbound=true})
				else submit(m,1,id=="A060" or id=="A159") end
			end)
			local produced=false
			for _,ev in ipairs(data[id].after[0].events) do
				if ev.source==id then produced=true end
			end
			if id=="A167" then
				assert(not produced,"training must be quiet")
			elseif id=="A159" and includeSingles=="routing" then
				-- Season six awards the level bonus quietly. Keep testing the
				-- client's ability to render the previous public replay format.
				assert(not produced and p.hunterXp==6)
				data[id]=results(m,function()
					State.emitAugment(m,"convert",id,{seat=1,text="레벨 업! · 자유 변환 +1"})
				end)
			else
				assert(produced,id.." missing from public feed")
			end
		end
	end
	return data
end

return cases
