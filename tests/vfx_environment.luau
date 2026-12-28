--!strict
-- Headless VFX-01 Phase 4 (P2) checks: Sanctuary/Arena budgets, ART-02 landmark alignment,
-- Keeper lantern & Tower entrance animation curves, progression/prototype cue specs,
-- power unlock palettes, texture provenance, and accessibility scaling.
-- No Roblox Instances required. Visual feel still requires Roblox Studio playtest.

local Specs = require("../src/client/VFX/Environment/Specs") :: any

local failures: { string } = {}
local count = 0

local function test(name: string, body: () -> ())
	count += 1
	local ok, err = pcall(body)
	if not ok then
		table.insert(failures, name .. "\n    " .. tostring(err))
	end
end

local function check(condition: boolean, message: string)
	if not condition then
		error(message, 2)
	end
end

local function equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end

test("steady-state Sanctuary and Arena budgets add zero extra unshadowed PointLights", function()
	local sanc = Specs.getZoneBudget("Sanctuary")
	local arena = Specs.getZoneBudget("Arena")
	equal(sanc.maxExtraUnshadowedLights, 0, "Sanctuary steady extra lights")
	equal(arena.maxExtraUnshadowedLights, 0, "Arena steady extra lights")
	check(sanc.maxSteadyEmitters <= 2, "Sanctuary steady emitters bounded")
	check(arena.maxSteadyEmitters <= 2, "Arena steady emitters bounded")
end)

test("all required Phase 4 cues exist, use built-in textures, and mark chest prototype", function()
	for _, id in {
		"FloorTransition",
		"SanctuaryPortal",
		"LevelUp",
		"RewardCollect",
		"ChestOpenPrototype",
		"BossEntranceAtmosphere",
	} do
		local cue = Specs.getCue(id)
		check(cue ~= nil, "missing cue " .. id)
		check(cue.duration > 0, id .. " duration > 0")
		check(cue.baseParticles > 0, id .. " baseParticles > 0")
		check(Specs.isBuiltinTexture(cue.texture), id .. " must use rbxasset:// texture")
	end
	equal(Specs.getCue("ChestOpenPrototype").prototypeOnly, true, "chest opening stays prototype-only")
	equal(Specs.getCue("LevelUp").prototypeOnly, false)
	equal(Specs.getCue("UnknownCue"), nil)
end)

test("options clamp invalid values and gate temporary lights on mobile, Low, and reduced modes", function()
	local opts = Specs.createOptions({
		quality = "High",
		effectIntensity = 9,
		reducedFlashing = false,
		mobileSafe = false,
	})
	equal(opts.effectIntensity, 1.0)
	local levelCue = Specs.getCue("LevelUp")
	equal(Specs.allowTemporaryLight(levelCue, opts, false), true, "desktop High allows brief LevelUp light")

	Specs.applyOptions(opts, { effectIntensity = 0 / 0, mobileSafe = true })
	equal(opts.effectIntensity, 1.0, "NaN ignored")
	equal(Specs.allowTemporaryLight(levelCue, opts, false), false, "mobileSafe disables extra light")

	local lowOpts = Specs.createOptions({ quality = "Low" })
	equal(Specs.allowTemporaryLight(levelCue, lowOpts, false), false, "Low disables extra light")

	local flashOpts = Specs.createOptions({ quality = "High", reducedFlashing = true })
	equal(Specs.allowTemporaryLight(levelCue, flashOpts, false), false, "reducedFlashing disables extra light")
	check(Specs.safeGlowTransparency(0.2, flashOpts) >= 0.58, "reducedFlashing softens glow")
end)

test("Keeper lantern and Tower entrance stop pulsing in reducedMotion / reducedFlashing", function()
	local normal = Specs.createOptions({ quality = "High" })
	local reduced = Specs.createOptions({ quality = "High", reducedMotion = true, reducedFlashing = true })

	local l1 = Specs.sampleKeeperLantern(0.0, reduced, false)
	local l2 = Specs.sampleKeeperLantern(1.2, reduced, false)
	equal(l1.scale, 1.0, "steady scale in reduced mode")
	equal(l2.scale, 1.0, "no pulse drift in reduced mode")
	equal(l1.transparency, l2.transparency, "no transparency strobe in reduced mode")

	local n1 = Specs.sampleKeeperLantern(0.0, normal, false)
	local n2 = Specs.sampleKeeperLantern(0.8, normal, false)
	check(n1.scale ~= n2.scale, "gentle breathing active in normal mode")

	local p1 = Specs.sampleTowerEntrance(0.0, reduced, false)
	local p2 = Specs.sampleTowerEntrance(1.1, reduced, false)
	equal(p1.ringScale, 1.0, "steady portal scale in reduced mode")
	equal(p1.shimmerTransparency, p2.shimmerTransparency, "steady portal shimmer in reduced mode")
	check(p1.moteRate < Specs.sampleTowerEntrance(0.0, normal, false).moteRate, "reduced mode thins portal motes")
end)

test("power unlock palettes stay distinct across Flame, Lightning, and Frost", function()
	local f1, f2 = Specs.powerUnlockColors("Flame")
	local l1, l2 = Specs.powerUnlockColors("Lightning")
	local fr1, fr2 = Specs.powerUnlockColors("Frost")
	check(f1.r ~= l1.r or f1.g ~= l1.g or f1.b ~= l1.b, "Flame != Lightning")
	check(l1.r ~= fr1.r or l1.g ~= fr1.g or l1.b ~= fr1.b, "Lightning != Frost")
	check(f1.r ~= fr1.r or f1.g ~= fr1.g or f1.b ~= fr1.b, "Flame != Frost")
	check(f2 ~= nil and l2 ~= nil and fr2 ~= nil, "core colors present")
end)

test("progression and room floor cues stay clearly distinct from hostile tellGold (235, 200, 110)", function()
	local tellR, tellG, tellB = 235, 200, 110
	for _, id in { "LevelUp", "RewardCollect", "ChestOpenPrototype", "FloorTransition", "SanctuaryPortal" } do
		local cue = Specs.getCue(id)
		check(cue ~= nil, "missing cue " .. id)
		local c = cue.primaryColor
		local dr = c.r - tellR
		local dg = c.g - tellG
		local db = c.b - tellB
		local dist = math.sqrt(dr * dr + dg * dg + db * db)
		check(dist >= 120, id .. " primaryColor too close to hostile tellGold (dist=" .. tostring(dist) .. ")")
	end
end)

if #failures > 0 then
	error(`{#failures} of {count} environment VFX tests failed\n` .. table.concat(failures, "\n"))
end
print(`Environment VFX: {count} tests passed`)
