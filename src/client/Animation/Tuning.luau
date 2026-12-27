--!strict
-- Presentation-only numbers for Floor 1 procedural motion. Combat timings stay in
-- Combat/Timing.luau and the server Tuning modules. Claude can retune these in Studio.
return table.freeze({
	Player = table.freeze({
		spawnSeconds = 0.45,
		hitSeconds = 0.28,
		deathSeconds = 0.55,
		walkSpeed = 1.5,
		runSpeed = 12,
		breathHz = 0.35,
		breathPitch = 3.2,
		strideHz = 1.7,
		runStrideHz = 2.4,
		strideSwing = 18,
		armSwing = 14,
		dodgeLean = 12,
		hitPitch = 10,
		spawnDrop = 8,
		deathPitch = 28,
	}),
	Stalker = table.freeze({
		-- Must finish inside the 0.55 s swipe wind-up so the tell pose is fully readable.
		windupFade = 0.18,
		breathHz = 0.28,
		breathPitch = 2.4,
		menaceYaw = 3.5,
		strideHz = 1.55,
		strideSwing = 16,
		armSwing = 12,
		attackSwing = 22,
		hitPitch = 14,
		spawnDrop = 0.35,
		deathPitch = 32,
	}),
})
