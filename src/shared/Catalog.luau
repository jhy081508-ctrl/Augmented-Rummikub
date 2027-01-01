-- RUMMY CHAOS v3.0 Catalog facade combining AugmentRegistry and CollabRegistry.
local AugmentRegistry = require("./AugmentRegistry")
local CollabRegistry = require("./CollabRegistry")

local Catalog = {}

for k, v in pairs(AugmentRegistry) do
	Catalog[k] = v
end

Catalog.AugmentRegistry = AugmentRegistry
Catalog.CollabRegistry = CollabRegistry
Catalog.anime=CollabRegistry.anime
Catalog.stage=CollabRegistry.stage
Catalog.combos = CollabRegistry.combos
Catalog.comboById = CollabRegistry.byId
Catalog.comboTierNames = CollabRegistry.tierNames
Catalog.comboList = CollabRegistry.active
Catalog.progress = CollabRegistry.progress
Catalog.collabsFor = CollabRegistry.forAugment

-- Legacy-friendly aliases used by UI strings.
Catalog.seconds = AugmentRegistry.turnSeconds
Catalog.openingAugments = 2

return Catalog
