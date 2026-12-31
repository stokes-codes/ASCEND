--!strict
-- Sanctuary and Floor 1 arena (Cinder Landing). Collision and return values stay on the greybox contract.
-- Visual dressing lives in server/Art so later floors can reuse the gothic kit.
local WorldBuilder = require("../../Art/WorldBuilder")

export type Arena = WorldBuilder.Arena

return table.freeze({
	createSanctuary = WorldBuilder.createSanctuary,
	createLobby = WorldBuilder.createLobby,
	createBastion = WorldBuilder.createBastion,
	createArena = WorldBuilder.createArena,
})
