--!strict
-- Exact Sanctuary and Floor 1 gameplay contracts from Greybox.luau / TowerRuntime.luau.
-- Decorative dressing must not change these sizes, positions, or return values.

local Layout = {
	wallHeight = 16,
	wallThickness = 2,
	standHeight = 3.5,
	sanctuary = table.freeze({
		width = 40,
		depth = 40,
		floorThickness = 2,
		spawnPadSize = table.freeze({ x = 8, y = 0.4, z = 8 }),
		spawnPadOffset = table.freeze({ x = 0, y = 0.2, z = 10 }),
		keeperSize = table.freeze({ x = 2, y = 6, z = 2 }),
		keeperOffset = table.freeze({ x = -9, y = 3, z = -8 }),
		keeperLightRange = 45,
		gatePostSize = table.freeze({ x = 1.5, y = 11, z = 1.5 }),
		gatePostX = 4,
		gatePostY = 5.5,
		gatePostZ = -19,
		-- The way in behind the gate, through the north wall: half its width, its height, and how far it goes from the wall's face.
		passage = table.freeze({ half = 3.3, height = 11, depth = 10 }) :: { half: number, height: number, depth: number },
		gateLintelSize = table.freeze({ x = 9.5, y = 1.5, z = 1.5 }),
		gateLintelY = 11.7,
		trimHeight = 0.4,
		trimInset = 19.8,
	}),
	-- The room to pick a way to play in, away from the tower. As large as the shell of Gemini's ART-11A.
	-- shared/Modes says whose gate is where.
	lobby = table.freeze({
		width = 80,
		depth = 40,
		wallHeight = 20,
		gateX = table.freeze({ -14, 14 }),
		gateZ = -19,
		spawnPadOffset = table.freeze({ x = 0, y = 0.2, z = 10 }),
		-- The shop stands against the east wall.
		shop = table.freeze({ x = 37, z = 4 }),
	}),
	arena = table.freeze({
		name = "CinderLanding",
		width = 80,
		depth = 60,
		floorThickness = 2,
		pillarSize = table.freeze({ x = 6, y = 4.5, z = 6 }),
		pillarX = 13,
		pillarY = 2.25,
		southGateSize = table.freeze({ x = 1.5, y = 11, z = 0.5 }),
		southGateX = 4,
		southGateY = 5.5,
		southGateZ = 29.7,
		entranceOffset = table.freeze({ x = 0, y = 3.5, z = 24 }),
		spawnOffsets = table.freeze({
			table.freeze({ x = -24, y = 0, z = -22 }),
			table.freeze({ x = 0, y = 0, z = -24 }),
			table.freeze({ x = 24, y = 0, z = -22 }),
			table.freeze({ x = -34, y = 0, z = -6 }),
			table.freeze({ x = 34, y = 0, z = -6 }),
		}),
		spawnClearRadius = 3,
	}),
}

return table.freeze(Layout)
