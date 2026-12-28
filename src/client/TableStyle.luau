-- Shared by the vector fallback, the register, the table and offer cards.
-- The painted versions of these finishes live in scripts/art/salon.cjs.
local hex = Color3.fromHex
local c = {
	bg = hex("101820"), deep = hex("070F16"), base = hex("14232C"),
	tile = hex("192E37"), raised = hex("2C444C"), edge = hex("75878B"),
	dim = hex("B8BDC3"), sub = hex("E0DACB"), white = hex("FBF6E9"),
	accent = hex("F1D194"), bronze = hex("89643A"), active = hex("235754"),
	night = hex("281B0B"), gold = hex("C5A365"), purple = hex("D5B9EE"),
	blue = hex("A8D4EB"), danger = hex("FF9585"), emerald = hex("9ADAC1"),
	felt = hex("123B32"), feltDark = hex("092620"), walnut = hex("35231D"),
	ivory = hex("F1E8D5"), red = hex("5C1D25"), leaf = hex("3F7F5D"),
	flag = hex("A83F3E"), mark = hex("CF5C54"), amber = hex("B27A30"),
	ink = hex("41628A"), plum = hex("70518A"),
}

-- Top, foot, edge, text, optional outline. The large play key is reserved for the lobby.
local buttons = {
	play = { hex("FFE7AC"), hex("DFA04B"), c.walnut, c.night },
	primary = { hex("F0D096"), hex("C08E4B"), c.walnut, c.night },
	go = { hex("38866A"), hex("143D33"), c.feltDark, c.white, c.feltDark },
	rune = { hex("356866"), hex("163336"), c.deep, c.white, c.deep },
	ability = { hex("3B5F70"), hex("142C40"), c.deep, c.white, c.deep },
	secondary = { hex("314651"), hex("182732"), c.deep, c.white, c.deep },
	nav = { c.tile, c.bg, c.deep, c.white, c.deep },
	quiet = { hex("1E2F38"), hex("111D26"), c.deep, c.sub, c.deep },
	off = { hex("1A272F"), hex("111B20"), c.deep, hex("99A6A8") },
	red = { hex("914641"), hex("421921"), c.walnut, c.white, c.deep },
	split = { hex("5B4768"), hex("282339"), c.deep, c.white, c.deep },
}

return {
	colors = c,
	buttons = buttons,
	grades = { hex("C2D5DE"), hex("F1CA80"), hex("CAB6FA"), hex("FFB384") },
	seats = { c.accent, hex("EB9F94"), hex("BFAFDF"), hex("9DCBD8") },
	-- Existing red, blue, black, orange and joker order.
	inks = { hex("B22B32"), hex("21508F"), hex("26231F"), hex("B86F17"), hex("774A92") },
}
