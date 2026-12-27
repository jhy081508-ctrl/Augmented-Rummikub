-- Times in seconds, beats in normalized scene time. The hit is only an
-- audiovisual cue. The server result has already arrived before this plays.
local folder = script.Parent
local function entry(id, grade, duration, hit, color, intro, impact, draw)
	return {
		id = id, grade = grade, duration = duration, hit = hit,
		color = Color3.fromHex(color), intro = intro, impact = impact, draw = draw,
	}
end

return {
	C052 = entry("C052", 3, 1.86, 0.69, "BB9AFF", "transcendent", "attack", require(folder:WaitForChild("C052"))),
	C051 = entry("C051", 3, 1.79, 0.63, "98E6FF", "transcendent", "reflect", require(folder:WaitForChild("C051"))),
	C053 = entry("C053", 3, 1.57, 0.64, "FFDA6A", "transcendent", "combo", require(folder:WaitForChild("C053"))),
	A161 = entry("A161", 1, 0.97, 0.54, "84F8D2", "reroll", "convert", require(folder:WaitForChild("A161"))),
	A162 = entry("A162", 1, 0.76, 0.48, "99E6FF", nil, "block", require(folder:WaitForChild("A162"))),
	A163 = entry("A163", 2, 1.48, 0.68, "E6ACFF", "transcendent", "attack", require(folder:WaitForChild("A163"))),
	A160 = entry("A160", 1, 1.12, 0.66, "AFA0FF", "reroll", "joker", require(folder:WaitForChild("A160"))),
	A166 = entry("A166", 2, 1.62, 0.71, "FF9E90", "tileSelect", "block", require(folder:WaitForChild("A166"))),
}
