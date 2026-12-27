--!strict
-- Chooses one Floor 1 player presentation state from local observations.
-- Combat authority stays on the server; this only decides which motion to draw.
local Tuning = require("./Tuning")

export type Input = {
	alive: boolean,
	now: number,
	spawnedAt: number?,
	diedAt: number?,
	hitAt: number?,
	action: string?,
	moveSpeed: number,
}

local ACTION_STATE: { [string]: string } = {
	Basic1 = "attack",
	Basic2 = "attack",
	Basic3 = "attack",
	Skill1 = "attack",
	Dodge = "dodge",
	Block = "block",
	Parry = "parry",
}

local function derive(input: Input): string
	if not input.alive or input.diedAt ~= nil then
		return "death"
	end
	local spawnedAt = input.spawnedAt
	if spawnedAt ~= nil and input.now - spawnedAt < Tuning.Player.spawnSeconds then
		return "spawn"
	end
	local hitAt = input.hitAt
	if hitAt ~= nil and input.now - hitAt < Tuning.Player.hitSeconds then
		return "hit"
	end
	local action = input.action
	if action then
		local mapped = ACTION_STATE[action]
		if mapped then
			return mapped
		end
	end
	if input.moveSpeed >= Tuning.Player.runSpeed then
		return "run"
	end
	if input.moveSpeed >= Tuning.Player.walkSpeed then
		return "walk"
	end
	return "idle"
end

return table.freeze({ derive = derive })
