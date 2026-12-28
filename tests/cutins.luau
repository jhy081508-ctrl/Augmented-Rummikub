-- Headless contract for the optional character presentations. Use the real
-- catalog, event collector, queue and recording router. No simulated cards.
local C = require("./MatchFixture").C
local Profiles = require("../src/client/Activation/Profiles")
local Casts = require("../src/client/Activation/Casts")
local Events = require("../src/client/Activation/Events")
local Queue = require("../src/client/Activation/Queue")
local Voice = require("../src/client/Activation/Voice")
local Cues = require("../src/client/Activation/Cues")
local ids = require("../src/client/Activation/Recordings")
local portraits = require("../src/client/Activation/Portraits")

local measured = { A160 = true, A161 = true, A162 = true, A163 = true, A166 = true, C051 = true, C052 = true, C053 = true }
local expected = {
	jinwoo = "C052 A159 A160",
	gojo = "C051 A161 A162 A163 A164",
	goku = "C053 A167 A171",
	light = "C056 A166",
	saitama = "C059 A170",
	naruto = "C060 A172",
	tanjiro = "C057 A168",
	zilean = "C038 A053 A054 A060",
	luffy = "C058 A169",
	sukuna = "C055 A165",
	aizen = "",
	dio = "",
	law = "",
	twisted_fate = "",
	ekko = "",
}
local solo = {
	A053 = "time",
	A054 = "time",
	A060 = "time",
	A159 = "convert",
	A160 = "effect",
	A161 = "theft",
	A162 = "block",
	A163 = "attack",
	A164 = "effect",
	A165 = "theft",
	A166 = "luck",
	A167 = "attack",
	A168 = "attack",
	A169 = "attack",
	A170 = "attack",
	A171 = "joker",
	A172 = "convert",
}
local players = { { name = "달" }, { name = "별" }, { name = "해" }, { name = "바다" } }
local state = { session = 7, round = 2, players = players, seat = 1 }
local function collect(batch, prev)
	local before = if prev == false then nil else prev or state
	local jobs, others = Events.collect(batch, before, state, {}, measured)
	return Casts.collect(jobs, others, before, state, Profiles, Cues, C)
end
local function event(id, kind, seq, seat)
	local actor = seat or 1
	local attack = kind == "attack"
	return {
		source = id,
		seq = seq or 10,
		kind = kind,
		seat = if attack then 2 else actor,
		to = if not attack then 2 else nil,
		from = if attack then actor else nil,
		text = "효과 적용",
		fx = if id == "A166" then "write" elseif id == "C052" or id == "C051" then "attack" else nil,
		soldiers = 9,
		joined = 3,
		amount = 4,
		count = 3,
		before = 5,
		after = 2,
		fxTiles = { 13 },
	}
end
local total, groups, recipes = 0, 0, 0
local effects, heard = {}, {}
for _, p in ipairs(Profiles.order) do
	groups += 1
	assert(Profiles.groups[p.key] == p and table.concat(p.ids, " ") == expected[p.key], p.key)
	assert(portraits[p.key] and not effects[p.effect] and not heard[p.sound], p.key)
	effects[p.effect], heard[p.sound] = true, true
	if p.recipe then
		recipes += 1
		assert(C.comboById[p.recipe] and Voice.effect(p.recipe) == p.sound, p.recipe)
	end
	for _, id in ipairs(p.ids) do
		total += 1
		assert(Profiles.byId[id] == p and Profiles.title(C, id), id)
		local ev = event(id, solo[id] or "combo")
		local jobs, rest = collect({ ev })
		assert(#jobs == 1 and #rest == 0 and jobs[1].profile == p and jobs[1].actor == 1, id)
		local job = jobs[1]
		local labels = Casts.describe(job, state, C, Profiles, Cues)
		assert(labels.title == Profiles.title(C, id) and labels.detail and labels.byline, id)
		if id == "A166" then
			assert(not string.find(labels.detail, "13") and not string.find(labels.byline, "13"))
		end
		assert(#collect({ ev }, false) == 0 and #collect({ ev }, { session = 3 }) == 0, "history " .. id)
		assert(ev.seq == 10 and ev.text == "효과 적용" and ev.fxTiles[1] == 13)
	end
end
assert(total == 27 and groups == 15 and recipes == 10)
assert(Profiles.duration == 1.55 and Profiles.impact > 0 and Profiles.impact < Profiles.duration)
for _, id in ipairs({ "A059", "A175", "linkTime", "고죠 사토루", "A1590", "C054" }) do
	assert(not Profiles.byId[id])
end
local noncast = collect({ event("A167", "draw"), event("A170", "commit"), event("C038", "effect") })
assert(#noncast == 0)
local unlock = collect({ event("C052", "collab_unlock") })
assert(#unlock == 1 and unlock[1].mode == "unlock" and not unlock[1].profile)
local wards = collect({ event("A162", "block", 4), event("A162", "block", 5) })
assert(#wards == 1 and wards[1].before == 10 and wards[1].after == 4 and wards[1].seq == 5)
local charge = collect({ event("A171", "joker"), event("C053", "combo", 11) })
assert(#charge == 1 and charge[1].mode == "charge" and charge[1].jokers == 3)
local twins =
	collect({ event("A160", "effect"), event("A159", "convert", 11), event("C052", "combo", 12), event("A160", "effect", 13, 3) })
assert(#twins == 2 and twins[1].id == "C052" and twins[2].actor == 3)
for _, order in ipairs({ { "trigger", "combo", "attack" }, { "attack", "combo", "trigger" } }) do
	local batch = {}
	for i, kind in ipairs(order) do
		table.insert(batch, event("C058", kind, i))
	end
	local burst = collect(batch)
	assert(#burst == 1 and not burst[1].attempt and burst[1].seq == 3 and #burst[1].targets == 1)
end
for _, id in ipairs({ "C038", "C056", "C059" }) do
	local ev = event(id, "prism_win")
	local win = Casts.finish({}, ev, Profiles, Cues, C)
	assert(win.profile == Profiles.byId[id] and win.finish == ev)
	assert(Casts.describe(win, state, C, Profiles, Cues).score)
end
local queue = Queue.new()
local function push(seq, id)
	local j = collect({ event(id or "A164", "effect", seq) })[1]
	return queue:push(j, { grade = 2 }, 2, false)
end
assert(push(9) and not push(9) and not push(8))
assert(queue:pop().seq == 9 and not push(9))
assert(push(10) and push(11) and not push(12))
local fin = Casts.finish({}, event("C059", "prism_win", 13), Profiles, Cues, C)
assert(queue:push(fin, { grade = 3 }, 2, false) and #queue.pending == 2)
assert(queue:pop() == fin and queue:pop().seq == 10 and not queue:pop())
queue:clear()
assert(push(1))
-- Invalid or missing IDs never make it as far as SoundService.
local invalid = table.clone(ids)
invalid.A164, invalid.A160, invalid.A165 = "rbxassetid://0", "not an id", -1
local v = Voice.new(invalid)
assert(not v:cast("C051") and not v:cast("C052") and not v:cast("C055"))
print("PASS 15 shared profiles, 27 catalog IDs, public events, hidden mark, burst priority, replay and missing voices")
