--!strict
-- VFX-01 Phase 6 tests: quality presets, distance culling, rolling particle budget,
-- accessibility (reducedFlash / reducedShake / reducedMotion), and Settings integration.
-- Verifies enemy attack warnings (isCriticalTell == true) stay readable on every preset.

local VfxQuality = require("../src/client/Effects/VfxQuality")
local Settings = require("../src/client/UI/Settings")

local low, med, high = VfxQuality.PRESETS.Low, VfxQuality.PRESETS.Medium, VfxQuality.PRESETS.High

-- 1. Preset ordering.
assert(low.particleScale < med.particleScale and med.particleScale < high.particleScale)
assert(low.maxParticlesPerBurst < med.maxParticlesPerBurst and med.maxParticlesPerBurst < high.maxParticlesPerBurst)
assert(low.maxParticlesPerSecond < med.maxParticlesPerSecond and med.maxParticlesPerSecond < high.maxParticlesPerSecond)
assert(low.maxActiveLights < med.maxActiveLights and med.maxActiveLights < high.maxActiveLights)
assert(low.cullDistance < med.cullDistance and med.cullDistance < high.cullDistance)
assert(low.shakeScale < med.shakeScale and med.shakeScale < high.shakeScale)
assert(low.flashScale < med.flashScale and med.flashScale < high.flashScale)
assert(not low.allowPointLights and med.allowPointLights and high.allowPointLights)
assert(low.tellMinScale == 1.0 and med.tellMinScale == 1.0 and high.tellMinScale == 1.0)

-- 2. Default quality.
assert(VfxQuality.defaultQuality(true) == "Medium")
assert(VfxQuality.defaultQuality(false) == "High")
assert(VfxQuality.presetOf("Bogus").quality == "High")

-- 3. Distance culling preserves critical enemy tells.
assert(VfxQuality.distanceFactor(20, "Low", false) == 1.0)
assert(VfxQuality.distanceFactor(65, "Low", false) == 0.0)
assert(VfxQuality.distanceFactor(120, "Low", false) == 0.0)
local midLow = VfxQuality.distanceFactor(52.5, "Low", false)
assert(midLow > 0.45 and midLow < 0.55)
assert(VfxQuality.distanceFactor(250, "Low", true) == 1.0, "critical tell must stay readable at any distance on Low")
assert(VfxQuality.distanceFactor(250, "Medium", true) == 1.0)

-- 4. Accessibility scaling.
assert(VfxQuality.effectiveShake(1.0, "High", true, false) == 0)
assert(VfxQuality.effectiveShake(1.0, "High", false, true) == 0)
assert(VfxQuality.effectiveShake(1.0, "Low", false, false) == 0.5)
assert(VfxQuality.effectiveFlash(1.0, "High", false, false) == 1.0)
assert(VfxQuality.effectiveFlash(1.0, "High", false, true) < 0.4)
assert(VfxQuality.effectiveFlash(1.0, "Low", false, true) < 0.2)

-- 5. Point light limits.
assert(not VfxQuality.allowLight("Low", false, false, 0, 5))
assert(not VfxQuality.allowLight("High", true, false, 0, 5))
assert(not VfxQuality.allowLight("High", false, true, 0, 5))
assert(not VfxQuality.allowLight("Medium", false, false, 3, 5))
assert(not VfxQuality.allowLight("High", false, false, 0, 200))
assert(VfxQuality.allowLight("Medium", false, false, 2, 20))

-- 6. Rolling 1-second particle budget.
local budget = VfxQuality.newBudget()
assert(budget.take(0, 100, "Low", false, 5, false) == low.maxParticlesPerBurst)
assert(budget.take(0, 20, "Low", false, 120, false) == 0, "far non-tell culled")
-- Saturate Low's 80/s budget.
for i = 1, 10 do
    budget.take(0.1 + i * 0.01, 40, "Low", false, 5, false)
end
assert(budget.take(0.5, 40, "Low", false, 5, false) == 0, "budget exhausted")
assert(budget.take(0.5, 16, "Low", false, 200, true) >= 8, "critical tell bypasses saturated budget")
-- Refills after 1s.
assert(budget.take(2.0, 20, "Low", false, 5, false) > 0)

-- 7. Settings integration.
Settings.reset()
assert(Settings.hud().vfxQuality == "High")
assert(Settings.hud().reducedFlash == false and Settings.hud().reducedShake == false)
assert(Settings.nextVfxQuality() == "Medium")
Settings.setHud("vfxQuality", "Medium")
assert(Settings.nextVfxQuality() == "Low")
Settings.setHud("vfxQuality", "Ultra")
assert(Settings.hud().vfxQuality == "Medium", "invalid quality ignored")
Settings.setHud("reducedFlash", true)
Settings.setHud("reducedShake", true)
assert(Settings.hud().reducedFlash == true and Settings.hud().reducedShake == true)
Settings.reset()
assert(Settings.hud().vfxQuality == "High" and not Settings.hud().reducedFlash and not Settings.hud().reducedShake)

print("All VFX-01 Phase 6 quality & accessibility checks passed")
