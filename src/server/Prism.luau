-- Only the server owns the pair rewards and the round-ending result.
-- A finish is a scoring condition. Never delete tiles or advance the phase in an effect hook.
local State = require("./MatchState")
local Prism = {}

local Six=require("./SeasonSix")
Prism.deal=Six.deal
Prism.start=Six.start
Prism.commit=Six.commit

function Prism.claim(m,p,id,text,verdict)
	local recipe = m.C.comboById[id]
	if not recipe or not recipe.winCondition or not p.combos[id] or m.phase ~= "turn" then return end
	local u=p.roundUses
	if not (p.levels[8]==5 or p.combos.C053)
		and (p.eclipsed or (u.silence or -1)>=(u.turns or 0)) then return end
	local rank=if p.seat==m.active then 3 else 1
	if m.prismClaim and m.prismClaim.rank>=rank then return end
	m.prismClaim={seat=p.seat,id=id,rank=rank,text=text,verdict=verdict}
end

function Prism.pick(m, p, id)
	if not p.combos.C044 or not m.tiles[id].joker then return end
	State.grantReturn(m,p,2,"C044",true)
end

return Prism
