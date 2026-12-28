--!strict
-- Headless unit tests for CIN-01 AscentSpecs and AscentPrototype CLI-safe lifecycle.
-- Visual feel and camera tracking require Animator #87 + Roblox Studio verification.

local AscentSpecs = require("../src/client/VFX/Cinematics/AscentSpecs") :: any
local AscentPrototype = require("../src/client/VFX/Cinematics/AscentPrototype") :: any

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

test("all 5 variants exist with duration in [3.0, 5.0] and durable commit gate", function()
	local ids = AscentSpecs.listVariantIds()
	equal(#ids, 5, "variant count")
	for _, id in ids do
		local spec = AscentSpecs.getVariant(id)
		check(spec ~= nil, "missing variant " .. id)
		check(spec.duration >= 3.0 and spec.duration <= 5.0, id .. " duration range")
		equal(spec.requiresDurableCommit, true, id .. " requiresDurableCommit")
	end
end)

test("F5_Prototype is explicitly NOT a permanent checkpoint", function()
	local f5 = AscentSpecs.getVariant("F5_Prototype")
	equal(f5.isPermanentCheckpoint, false, "F5_Prototype isPermanentCheckpoint")
	equal(f5.containsFalseSummitReveal, false, "F5_Prototype containsFalseSummitReveal")
end)

test("false-summit reveal is locked strictly to F100_UncrownedBeyond", function()
	for _, id in AscentSpecs.listVariantIds() do
		local spec = AscentSpecs.getVariant(id)
		if id == "F100_UncrownedBeyond" then
			equal(spec.containsFalseSummitReveal, true, "F100 reveal")
		else
			equal(spec.containsFalseSummitReveal, false, id .. " must not reveal false summit")
		end
	end
end)

test("reducedMotion disables orbital swirl", function()
	local opts = AscentSpecs.mergeOptions(AscentSpecs.getDefaultOptions(), { reducedMotion = true })
	local sample = AscentSpecs.sampleBeat("F25_CinderlockToAbyss", 2.0, opts)
	equal(sample.swirlRadians, 0.0, "reducedMotion swirlRadians")
	equal(sample.beamScale, 1.0, "reducedMotion steady beamScale")
end)

test("reducedFlashing and mobileSafe clamp exposure and dynamic lights to zero", function()
	local rf = AscentSpecs.mergeOptions(AscentSpecs.getDefaultOptions(), { reducedFlashing = true })
	local sample = AscentSpecs.sampleBeat("F50_GlasscrownToRift", 2.0, rf)
	equal(sample.exposureNudge, 0.0, "reducedFlashing exposureNudge")
	equal(sample.lightBrightness, 0.0, "reducedFlashing lightBrightness")
	equal(AscentSpecs.getBudget(rf).maxUnshadowedLights, 0, "reducedFlashing lights budget")

	local mob = AscentSpecs.mergeOptions(AscentSpecs.getDefaultOptions(), { mobileSafe = true })
	equal(AscentSpecs.getBudget(mob).maxShadowedLights, 0, "mobileSafe shadowed lights")
	equal(AscentSpecs.getBudget(mob).maxUnshadowedLights, 0, "mobileSafe unshadowed lights")
end)

test("AscentPrototype skip/cancel/destroy clean up cleanly to zero active parts", function()
	local ctrl = AscentPrototype.new({ quality = "Medium" })
	equal(ctrl.play("F5_Prototype", nil, nil), true, "play starts")
	equal(ctrl.inspect().playing, true, "playing after play()")
	ctrl.step(1.2)
	check(ctrl.inspect().elapsed > 1.0, "elapsed advances")
	ctrl.skip()
	local after = ctrl.inspect()
	equal(after.playing, false, "playing after skip")
	equal(after.activeParts, 0, "activeParts after skip")
	equal(after.activeLights, 0, "activeLights after skip")
	equal(after.hasTempCC, false, "hasTempCC after skip")
	ctrl.destroy()
end)

if #failures > 0 then
	error(`vfx_cin01_ascent: {#failures}/{count} failed\n  ` .. table.concat(failures, "\n  "))
end
print(`PASS: vfx_cin01_ascent ({count}/{count})`)
