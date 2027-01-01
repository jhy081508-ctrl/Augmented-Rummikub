-- Approved Roblox image IDs only. Bundled images need no hosted ID.
-- Personal Studio builds read pixel dimensions from their bundled atlas.
-- For hosted images set width and height to their uploaded pixel dimensions.
-- aim = eye line centre, glints = optional paired light positions, in source UV.
local portraits = {
	jinwoo = { id = 0, aim = { 0.48, 0.43 }, glints = { 0.413, 0.437, 0.548, 0.428 } },
	gojo = { id = 0, aim = { 0.49, 0.294 }, glints = { 0.344, 0.326, 0.634, 0.261 } },
	guy = { id = 0, aim = { 0.50, 0.58 }, glints = { 0.38, 0.59, 0.615, 0.59 } },
	light = { id = 0, aim = { 0.50, 0.38 }, glints = { 0.409, 0.383, 0.598, 0.378 } },
	saitama = { id = 0, aim = { 0.60, 0.60 } },
	naruto = { id = 0, aim = { 0.51, 0.42 }, glints = { 0.444, 0.423, 0.576, 0.421 } },
	tanjiro = { id = 0, aim = { 0.39, 0.45 } },
	zilean = { id = 0, aim = { 0.59, 0.26 } },
	luffy = { id = 0, aim = { 0.47, 0.44 } },
	sukuna = { id = 0, aim = { 0.51, 0.37 }, glints = { 0.441, 0.352, 0.584, 0.352 } },
}

-- Full stills and the small gallery cells use the same 4:3 framing.
-- An older donor keeps its own eye coordinates.
if portraits.light.illustrated then
	portraits.light.aim = { 0.425, 0.37 }
	portraits.light.glints = { 0.396, 0.377, 0.454, 0.37 }
end
if portraits.luffy.illustrated then
	portraits.luffy.aim = { 0.464, 0.492 }
end

return portraits
