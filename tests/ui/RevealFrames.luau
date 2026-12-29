-- Developer output for the same cue played by the in-game event router.
-- With no PREVIEW_ATLAS the public version uses recipe emblems exclusively.
local loading = coroutine.create(Art.preload)
repeat
	local ok, message = coroutine.resume(loading)
	if not ok then error(message) end
until coroutine.status(loading) == "dead"

local fixture = requireFile("./tests/activation")(true)
update(fixture.plain.after[1], 141)
advance(5)
activation.silent = true
for i, def in ipairs(C.combos) do
	activation:reset()
	vfxLayer:ClearAllChildren()
	activation:consume({ { kind = "collab_unlock", seq = 2000 + i, source = def.id, seat = 1, gate = if def.id == "C053" then 8 else nil } }, s, s, tiles, {})
	activation:step(.20)
	advance(5)
	if def.id == "C051" then capture("assemble-" .. def.id) end
	activation:step(.49)
	if def.id == "C051" then capture("closeup-" .. def.id) end
	activation:step(.95)
	if def.id == "C051" then capture("impact-" .. def.id) end
	activation:step(.96)
	capture("unlocked-" .. def.id)
end
activation:reset()
show("combos")
capture("codex-47")
activation.preview:toggle(W,H)
activation.preview:step(4)
advance(5)
activation.preview:step(0)
capture("gallery-47")
activation.preview:close()
