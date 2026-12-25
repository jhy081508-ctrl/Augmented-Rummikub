-- RUMMY CHAOS v4.0. Human players construct their own melds.
local MeldValidator = require("./MeldValidator")

local Rules = {}

Rules.MeldValidator = MeldValidator
Rules.SPECIAL_QUOTA = MeldValidator.SPECIAL_QUOTA
Rules.SPECIAL_ORDER = MeldValidator.SPECIAL_ORDER
Rules.idSetKey = MeldValidator.idSetKey
Rules.copyGroup = MeldValidator.copyGroup
Rules.copyBoard = MeldValidator.copyBoard
Rules.isJokerTile = MeldValidator.isJokerTile
Rules.checkNormal = MeldValidator.checkNormal
Rules.checkSpecial = MeldValidator.checkSpecial
Rules.listBindings = MeldValidator.listBindings
Rules.inferBinding = MeldValidator.inferBinding
Rules.validate = MeldValidator.validate
Rules.ownsRule = MeldValidator.ownsRule

function Rules.copy(board)
	return MeldValidator.copyBoard(board)
end

return Rules
