--!strict
-- Headless checks for Floor2To5Specs (matching #100 AshCantor, VaultWarden & HollowSentinel tell IDs).
-- Visual polish requires Roblox Studio testing once #100 is wired.

local Specs = require("../src/client/VFX/Combat/Floor2To5Specs") :: any

local failures: { string } = {}
local count = 0

local function test(name: string, body: () -> ())
	count += 1
	local ok, err = pcall(body)
	if not ok then
		table.insert(failures, name .. "\n    " .. tostring(err))
	end
end

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function equal(a: any, b: any, label: string?)
	if a ~= b then
		error(`{label or "value"}: expected {b}, got {a}`, 2)
	end
end

test("all 12 Floor 2-5 tell/pose IDs exist and require actor cleanup", function()
	local ids = Specs.listTellIds()
	equal(#ids, 12, "tell/pose count")
	for _, id in ids do
		local s = Specs.getSpec(id)
		check(s ~= nil, "missing spec " .. id)
		equal(s.requiresActorCleanup, true, id .. " cleanup flag")
		equal(s.usesTemporaryLight, false, id .. " zero extra lights")
		check(#s.tintMeshSlots >= 1, id .. " has tint mesh slot")
	end
end)

test("SentinelRecover is a passive zero-particle Tell and SentinelKneel is PoseOnly", function()
	local rec = Specs.getSpec("SentinelRecover")
	equal(rec.signalKind, "Tell", "SentinelRecover signalKind")
	equal(rec.baseParticles, 0, "SentinelRecover zero particles")
	equal(rec.tellRimStyle, "ColdGuardSteel", "SentinelRecover not gold tell")
	local kneel = Specs.getSpec("SentinelKneel")
	equal(kneel.signalKind, "PoseOnly", "SentinelKneel signalKind")
end)

test("ring/glyph tells preserve usesCenter = true for server center forwarding", function()
	equal(Specs.getSpec("CantorHymn").usesCenter, true, "CantorHymn usesCenter")
	equal(Specs.getSpec("SentinelGlyph").usesCenter, true, "SentinelGlyph usesCenter")
end)

test("parryable vs unparryable attacks use distinct per-enemy rim styles (no gold/yellow)", function()
	equal(Specs.getSpec("WardenSweep").tellRimStyle, "SolidArchetype", "WardenSweep parryable")
	equal(Specs.getSpec("SentinelCleave").tellRimStyle, "SolidArchetype", "SentinelCleave parryable")
	equal(Specs.getSpec("WardenSlam").tellRimStyle, "DoubleDashedArchetype", "WardenSlam unparryable")
	equal(Specs.getSpec("SentinelRush").tellRimStyle, "DoubleDashedArchetype", "SentinelRush unparryable")
	equal(Specs.getSpec("CantorBolt").tellRimStyle, "DoubleDashedArchetype", "CantorBolt unparryable")
end)

test("mobileSafe and Low keep zero extra lights and readable tell alpha", function()
	local b = Specs.getBudget({ quality = "Low", effectIntensity = 1, reducedMotion = true, reducedFlashing = true, mobileSafe = true })
	equal(b.maxExtraShadowedLights, 0, "shadowed")
	equal(b.maxExtraUnshadowedLights, 0, "unshadowed")
	equal(b.maxActiveEmittersPerActor, 1, "low emitters")
	check(Specs.tellAlpha({ quality = "Low", effectIntensity = 1, reducedMotion = true, reducedFlashing = true, mobileSafe = true }) <= 0.5, "alpha readable")
end)

if #failures > 0 then
	error(`vfx_floor2_5_enemies: {#failures}/{count} failed\n  ` .. table.concat(failures, "\n  "))
end
print(`PASS: vfx_floor2_5_enemies ({count}/{count})`)
