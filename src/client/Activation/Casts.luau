-- Join existing measured jobs and public events, once per actor and cast.
-- No state writes, name matching, owner rack queries or synthetic game events.
local Casts = {}
local function isCast(ev)
	local id, kind = ev.source, ev.kind
	if kind == "attack" or kind == "trigger" then
		return true
	end
	if kind == "combo" then
		return true
	end
	if id == "A159" or id == "A172" then
		return kind == "convert"
	end
	if id == "A164" then
		return kind == "effect"
	end
	if id == "A165" then
		return kind == "theft"
	end
	if id == "A171" then
		return kind == "joker"
	end
	return kind == "time" and (id == "A053" or id == "A054" or id == "A060")
end

function Casts.collect(jobs, rest, previous, state, profiles, cues, catalog)
	local remaining, indexed = {}, {}
	local live = previous and previous.session == state.session
	for _, ev in ipairs(rest) do
		local id = ev.source
		local profile = profiles.byId[id]
		if not profile or not isCast(ev) then
			-- A lock expiring or refunding a tile is not a second Zilean cast.
			if id ~= "C038" or ev.kind ~= "effect" then
				table.insert(remaining, ev)
			end
			continue
		end
		local seat = if ev.kind == "attack" then ev.from else ev.seat
		if not live or not seat or not state.players[seat] then
			continue
		end
		local key = id .. "/" .. seat
		local j = indexed[key]
		if not j then
			j = { id = id, actor = seat, mode = "action", targets = {}, origins = {} }
			indexed[key] = j
			table.insert(jobs, j)
		end
		j.seq = ev.seq
		if ev.kind == "attack" then
			table.insert(j.targets, { seat = ev.seat, amount = ev.amount })
			if not j.summary then
				j.mode = "attack"
			end
		elseif ev.kind ~= "trigger" then
			j.mode, j.summary, j.attempt = "action", ev.text, nil
			j.skill = ev.skill
			if id == profile.recipe then
				j.skill = cues.legacy(ev, catalog)
			end
			j.miss = id == "C055" and ev.locked == 0 and ev.cuts == 0
		else
			-- Another target can still be hit by the same sweep.
			j.attempt = not j.summary
		end
	end
	-- Keep the full set of victims and the authoritative final counters.
	-- A charge plus its joker change or a release plus its new soldiers
	-- should read as one activation, not one animation per line of the log.
	local out, seen = {}, {}
	for _, j in ipairs(jobs) do
		local p = profiles.byId[j.id]
		if not p or j.mode == "acquire" or j.mode == "unlock" then
			table.insert(out, j)
			continue
		end
		j.profile = p
		local key = p.key .. "/" .. j.actor
		local index = seen[key]
		if not index then
			seen[key] = #out + 1
			table.insert(out, j)
		else
			local old = out[index]
			if j.mode == "ward" and old.mode == "ward" then
				old.before += j.before
				old.after += j.after
				old.seq = j.seq
			elseif j.id == p.recipe or (old.id ~= p.recipe and j.mode == "attack") then
				out[index] = j
			end
		end
	end
	return out, remaining
end

function Casts.finish(jobs, ev, profiles, cues, catalog)
	local p = profiles.byId[ev.source]
	if not p then
		return nil
	end
	for _, j in ipairs(jobs) do
		if j.actor == ev.seat and j.id == ev.source and j.profile then
			j.finish = ev
			return j
		end
	end
	return {
		profile = p,
		id = ev.source,
		seq = ev.seq,
		actor = ev.seat,
		skill = cues.legacy(ev, catalog),
		mode = "finish",
		targets = {},
		origins = {},
		finish = ev,
		-- A clock timeout resolves an earlier one-second cast.
		miss = ev.source == "C038",
	}
end

function Casts.score(ev, catalog)
	local recipe = catalog and catalog.comboById[ev.source]
	if recipe and recipe.winCondition then
		return (if ev.match then "매치 승리" else "판 승리") .. " · " .. recipe.winCondition
	end
	return (if ev.match then "매치 승리" else "판 승리") .. "  ·  " .. (ev.text or ("+" .. (ev.points or 1) .. "점"))
end

function Casts.describe(job, view, catalog, profiles, cues)
	local who = view.players[job.actor]
	local actor = if who then who.name or (job.actor .. "번") else nil
	local name = profiles.title(catalog, job.id)
	local by = job.profile.name
	if job.id == job.profile.recipe and job.skill and job.skill ~= job.id then
		by = profiles.title(catalog, job.skill) or by
	end
	local detail = job.summary or cues.result(job)
	if job.mode == "write" then
		detail = "숫자를 기록했습니다"
	elseif job.mode == "ward" then
		detail = string.format("공격 %d장 → %d장", job.before or 0, job.after or 0)
	elseif job.mode == "join" then
		detail = string.format("병사 +%d  ·  총 %d명", job.joined, job.soldiers)
	elseif job.mode == "verdict" then
		detail = if job.number then job.number .. "번 적중" else "기록 적중"
	elseif job.attempt and not detail then
		detail = "공격 무효"
	end
	return {
		title = name,
		byline = if actor then actor .. "   /   " .. by else by,
		detail = detail or job.profile.name,
		score = if job.finish then Casts.score(job.finish, catalog) else nil,
	}
end

return Casts
