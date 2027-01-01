-- The season is explicit. Changing weeks resets only the three weekly tasks.
-- Completed matches and server-confirmed combos are the only sources of XP.
local Season = { id = "midnight-01", title = "월야의 결투", entryXP = 12, stepXP = 100, prize = 50 }
Season.gates = { 3, 7, 12, 17, 22, 28, 34, 40, 46, 52 }
Season.maxCoins = #Season.gates * Season.prize
Season.maxXP = #Season.gates * Season.stepXP

-- key, requirement, XP, caption, optional character for the mission seal
Season.quests = {
	{ "collabs", 1, 40, "첫 콜라보 완성" },
	{ "different", 4, 55, "서로 다른 콜라보 4종 완성" },
	{ "duel", 1, 45, "고죠 또는 스쿠나 콜라보 완성", "gojo" },
	{ "awaken", 1, 45, "성진우 또는 밤가이 각성", "jinwoo" },
	{ "crew", 1, 45, "루피 또는 나루토 콜라보 완성", "luffy" },
	{ "hero", 1, 45, "탄지로 또는 사이타마 콜라보 완성", "tanjiro" },
	{ "clock", 1, 45, "질리언 또는 데스노트 콜라보 완성" },
	{ "finishes", 1, 50, "콜라보 특수 조건으로 한 판 승리" },
	{ "commits", 60, 45, "타일 제출 60회" },
	{ "buys", 25, 35, "증강 상점에서 25회 구매" },
	{ "wins", 5, 50, "정규 경기 5회 최종 우승" },
	{ "different", 8, 65, "서로 다른 콜라보 8종 완성" },
}
local weekly = {
	{ "matches", 4, 25, "정규 경기 4회 완주" },
	{ "commits", 18, 20, "타일 제출 18회" },
	{ "collabs", 2, 25, "콜라보 2회 완성" },
	{ "buys", 8, 20, "증강 상점에서 8회 구매" },
	{ "rounds", 4, 25, "누적 승점 4점 획득" },
	{ "wins", 1, 20, "정규 경기 1회 최종 우승" },
	{ "different", 2, 25, "서로 다른 콜라보 2종 완성" },
}
local families = {
	C051="duel", C055="duel", C052="awaken", C053="awaken", C058="crew",
	C060="crew", C057="hero", C059="hero", C038="clock", C056="clock",
}

-- Monday at 00:00 KST. The client receives the server's week, never supplies it.
function Season.week(now)
	return math.floor((now + 9 * 3600 - 4 * 86400) / 604800)
end

function Season.weekly(week)
	local first = 2 + 2 * (week % 3)
	return { weekly[1], weekly[first], weekly[first + 1] }
end

local function counters(raw)
	local nextCounters = table.clone(raw or {})
	nextCounters.found = table.clone(nextCounters.found or {})
	return nextCounters
end

function Season.read(raw, week)
	if raw == nil then raw = { id = Season.id, xp = 0, claimed = 0 } end
	-- A newer or damaged record is not a fresh season. Never reissue old prizes.
	if type(raw) ~= "table" or raw.id ~= Season.id or type(raw.xp) ~= "number"
		or raw.xp % 1 ~= 0 or raw.xp < 0 or raw.xp > Season.maxXP
		or type(raw.claimed) ~= "number" or raw.claimed % 1 ~= 0 or raw.claimed < 0
		or raw.claimed > #Season.gates then return nil end
	for _, key in ipairs({ "total", "weekly" }) do
		local data = raw[key]
		if data ~= nil then
			if type(data) ~= "table" then return nil end
			for field, value in pairs(data) do
				if field == "found" then
					if type(value) ~= "table" then return nil end
				elseif type(value) ~= "number" or value < 0 or value % 1 ~= 0 then
					return nil
				end
			end
		end
	end
	if raw.week ~= nil and (type(raw.week) ~= "number" or raw.week % 1 ~= 0) then return nil end
	local current = math.max(week, raw.week or week)
	return {
		id = Season.id, xp = raw.xp, claimed = raw.claimed, week = current,
		total = counters(raw.total), weekly = counters(if raw.week == current then raw.weekly else nil),
	}
end

function Season.level(progress)
	local level = 0
	for i, games in ipairs(Season.gates) do
		if progress.xp < i * Season.stepXP or (progress.total.matches or 0) < games then break end
		level = i
	end
	return level
end

function Season.claimable(progress)
	return math.max(0, Season.level(progress) - progress.claimed) * Season.prize
end

function Season.snapshot(match, seat)
	local p = match.players[seat]
	local stats = p.stats or {}
	local completed = table.clone(stats.completedCollabs or {})
	for key, value in pairs(p.combos or {}) do
		if value then completed[key] = true end
	end
	return {
		commits = stats.commits or 0, buys = stats.shopBuys or 0, rounds = p.vp or 0,
		wins = if match.winner == seat then 1 else 0, finishes = stats.finishWins or 0, completed = completed,
	}
end

local function tally(values, result, tasks)
	local before, bonus = {}, 0
	for i, task in ipairs(tasks) do before[i] = (values[task[1]] or 0) end
	local function add(key, count)
		values[key] = (values[key] or 0) + count
	end
	add("matches", 1)
	for _, key in ipairs({ "commits", "buys", "rounds", "wins", "finishes" }) do
		add(key, result[key] or 0)
	end
	for id, active in pairs(result.completed or {}) do
		if active then
			add("collabs", 1)
			if not values.found[id] then
				add("different", 1)
				values.found[id] = true
			end
			if families[id] then add(families[id], 1) end
		end
	end
	for i, task in ipairs(tasks) do
		if before[i] < task[2] and (values[task[1]] or 0) >= task[2] then bonus += task[3] end
	end
	return bonus
end

function Season.advance(progress, result, week)
	local gain = Season.entryXP + tally(progress.total, result, Season.quests)
	if week == progress.week then
		gain += tally(progress.weekly, result, Season.weekly(week))
	end
	local old = progress.xp
	progress.xp = math.min(Season.maxXP, progress.xp + gain)
	return progress.xp - old
end

function Season.view(progress)
	local function redact(t)
		local result = table.clone(t)
		result.found = nil
		return result
	end
	return {
		xp = progress.xp, week = progress.week, total = redact(progress.total), weekly = redact(progress.weekly),
		claimed = progress.claimed, level = Season.level(progress), ready = Season.claimable(progress),
	}
end
return Season
