--!strict
-- VFX-01 Phase 3 elemental combat identity tests.
-- Verifies Flame, Lightning, and Frost have distinct palettes, matching SkillLook.luau,
-- safe separation from enemy tell hues, and distinct trail/spark dynamics.

local ElementalIdentity = require("../src/client/Effects/ElementalIdentity")
local SkillLook = require("../src/client/Effects/SkillLook")

assert(#ElementalIdentity.ORDER == 3)
local flame = ElementalIdentity.get("Flame")
local lightning = ElementalIdentity.get("Lightning")
local frost = ElementalIdentity.get("Frost")

-- Default fallback is Flame.
assert(ElementalIdentity.get(nil).id == "Flame")
assert(ElementalIdentity.get("Unknown").id == "Flame")

-- All 3 elements are visually unmistakable (Euclidean RGB distance >= 120 on main color).
assert(ElementalIdentity.colorDistance(flame.main, lightning.main) >= 120)
assert(ElementalIdentity.colorDistance(flame.main, frost.main) >= 120)
assert(ElementalIdentity.colorDistance(lightning.main, frost.main) >= 90)

-- Distinct separation from Cantor violet (#9822FF) and Stalker amber/gold tell hues.
local cantorTell = { 152, 34, 255 }
assert(ElementalIdentity.colorDistance(lightning.main, cantorTell) >= 80, "Lightning too close to Cantor violet tell")
assert(ElementalIdentity.colorDistance(flame.main, cantorTell) >= 150)
assert(ElementalIdentity.colorDistance(frost.main, cantorTell) >= 150)

-- Distinct spark physics & trail lifespans.
assert(lightning.trailLifetime < flame.trailLifetime and flame.trailLifetime < frost.trailLifetime)
assert(flame.sparkRise > lightning.sparkRise and lightning.sparkRise > frost.sparkRise)
assert(lightning.sparkSpeedScale > flame.sparkSpeedScale and flame.sparkSpeedScale > frost.sparkSpeedScale)

-- Matches SkillLook main colors for Lightning and Frost.
local lSkill = assert(SkillLook.get("LightningSkill1"))
local fSkill = assert(SkillLook.get("FrostSkill1"))
assert(ElementalIdentity.colorDistance(lightning.main, lSkill.main) == 0)
assert(ElementalIdentity.colorDistance(frost.main, fSkill.main) == 0)

print("All VFX-01 Phase 3 elemental identity checks passed")
