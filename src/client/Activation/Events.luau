-- Turn public results into visual cues, without inferring attack damage,
-- checking combinations or looking at another player's rack.
local Events = {}

local function playedTiles(prev, s, tiles)
	local placed, old = {}, {}
	if not prev or prev.session ~= s.session or prev.round ~= s.round or prev.eclipsed or s.eclipsed then return placed end
	for _, g in ipairs(prev.board or {}) do
		for _, id in ipairs(g.ids) do old[id] = true end
	end
	for _, g in ipairs(s.board or {}) do
		for _, id in ipairs(g.ids) do
			local t = tiles[id]
			if not old[id] and t and not t.joker then table.insert(placed, t) end
		end
	end
	return placed
end

local function mode(ev)
	if ev.kind == "collab_unlock" then return "unlock" end
	if ev.fx then return ev.fx end
	if ev.kind == "block" and ev.source == "A162" then return "ward" end
	if ev.kind == "effect" and ev.source == "A160" and ev.joined then return "join" end
	if ev.kind == "theft" then return "reverse" end
	if ev.kind == "attack" or ev.kind == "trigger" then
		return if ev.source == "A166" then "verdict" else "attack"
	end
	if ev.source == "C053" and ev.kind == "combo" then return "charge" end
	return nil
end

local function putTarget(job, seat, ev)
	if not seat then return end
	local found
	for _, target in ipairs(job.targets) do
		if target.seat == seat then found = target break end
	end
	if not found then
		found = { seat = seat }
		table.insert(job.targets, found)
	end
	found.tiles = ev.fxTiles or found.tiles
	if ev.kind == "attack" then found.amount = ev.amount end
	if ev.kind == "trigger" then found.amount = 0 end
	if ev.count ~= nil then found.count = ev.count end
end

function Events.collect(batch, previous, s, tiles, specs, recipes)
	local rest, jobs, indexed = {}, {}, {}
	local played
	local initial = not previous or previous.session ~= s.session
	for _, ev in ipairs(batch) do
		local id = ev.source
		if id == "C053" and ev.kind == "collab_unlock" and ev.gate ~= 8 then continue end
		local unlock = ev.kind == "collab_unlock" and recipes and recipes[id]
		local kind = if specs[id] or unlock then mode(ev) else nil
		if not kind then
			-- The separate A161 grant is included in the reverse scene.
			if id ~= "A161" or ev.kind ~= "effect" then table.insert(rest, ev) end
			continue
		end
		-- The initial snapshot carries a replay buffer. Keep only unlocks
		-- granted while entering a new practice match.
		if initial and not (s.lab and kind == "unlock" and (s.turn or 0) <= 1) then continue end
		local actor = if ev.kind == "attack" then ev.from else ev.seat
		if not actor or not s.players[actor] then continue end
		local key = id .. "/" .. actor .. "/" .. kind
		-- An area attack fans out to multiple seats. Each ward instead has its own
		-- incoming source and before/after values, even in the same snapshot.
		if kind == "ward" then key ..= "/" .. tostring(ev.seq) end
		local job = indexed[key]
		if not job then
			job = { id = id, actor = actor, mode = kind, targets = {}, origins = {}, seq = ev.seq }
			indexed[key] = job
			table.insert(jobs, job)
		end
		job.seq = ev.seq
		if kind == "ward" then
			job.incoming, job.source = ev.incomingSeat, ev.incomingSource
			job.before, job.after = ev.before, ev.after
			putTarget(job, actor, ev)
		elseif kind == "charge" then
			job.dodge, job.jokers = ev.dodge, ev.jokers
			putTarget(job, actor, ev)
		elseif kind == "join" then
			job.joined = (job.joined or 0) + ev.joined
			job.soldiers = ev.soldiers
			putTarget(job, ev.to, ev)
		elseif kind == "write" then
			-- The mark's FACE is never serialized by this code. Only the
			-- owner's private clone can supply its visible tile anchor.
			job.origins = ev.fxTiles or {}
			putTarget(job, ev.to, {})
		elseif kind == "reverse" then
			job.domain = ev.domain or job.domain
			job.credits = ev.credits or job.credits
			putTarget(job, ev.to, ev)
		elseif kind == "attack" or kind == "verdict" then
			job.soldiers, job.joined = ev.soldiers or job.soldiers, ev.joined or job.joined
			job.credits, job.free = ev.credits or job.credits, ev.free or job.free
			job.power = ev.power or job.power or (if ev.kind == "trigger" then ev.amount else nil)
			job.number = ev.number or job.number
			putTarget(job, if ev.kind == "attack" then ev.seat else ev.to, ev)
		end
	end
	for _, job in ipairs(jobs) do
		if job.mode == "reverse" and previous and previous.seat == s.seat then
			for _, target in ipairs(job.targets) do
				if target.tiles and target.seat == s.seat then
					for _, before in ipairs(previous.visible or {}) do
						local after = tiles[before.id]
						if after and table.find(target.tiles, before.id) and before.n ~= after.n then
							job.flip = { before = before.n, after = after.n }
							break
						end
					end
				end
			end
		elseif job.mode == "attack" or job.mode == "verdict" then
			played = played or playedTiles(previous, s, tiles)
			for _, t in ipairs(played) do
				if job.mode == "verdict" then
					if t.n == job.number then table.insert(job.origins, t.id) end
				elseif job.id == "C051" or job.id == "A163" then
					if t.c == 1 or t.c == 2 then table.insert(job.origins, t.id) end
				else
					table.insert(job.origins, t.id)
				end
			end
		end
	end
	-- Transformation and full charge share one scene and one spoken cue.
	-- Keep the joker count on the scene and leave standalone transformations alone.
	for i = #rest, 1, -1 do
		local ev = rest[i]
		if ev.kind == "joker" and ev.source == "A171" and ev.seat then
			local charge = indexed["C053/" .. ev.seat .. "/charge"]
			if charge then
				charge.jokers = ev.count
				table.remove(rest, i)
			end
		end
	end
	-- Acquisition is local. Do not replay an entire build on reconnect or
	-- when a spectator starts observing a different seat.
	local old = previous and previous.seat == s.seat and previous.session == s.session and previous.players[s.seat]
	local me = s.players[s.seat]
	if old and me then
		for _, id in ipairs(me.build or {}) do
			if specs[id] and not table.find(old.build or {}, id) then
				table.insert(jobs, { id = id, mode = "acquire", actor = s.seat, targets = {}, origins = {} })
			end
		end
	end
	return jobs, rest
end

return Events
