--!strict
-- Headless VFX-01 checks: quality presets, accessibility scaling, palette contrast,
-- distance LOD, Tell readability invariant, effect pooling, budget caps, and TellPlan.
-- No Roblox Instances required. Visual feel still requires Roblox Studio playtest.

local Budget = require("../src/client/VFX/Budget") :: any
local Pool = require("../src/client/VFX/Pool") :: any
local Presets = require("../src/client/VFX/Presets") :: any
local Settings = require("../src/client/VFX/Settings") :: any
local TellPlan = require("../src/client/VFX/TellPlan") :: any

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

local function near(actual: any, expected: number, label: string?)
	if type(actual) ~= "number" or math.abs(actual - expected) > 1e-4 then
		error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
	end
end

test("quality presets stay within D02/D03 arena ceilings and scale monotonically", function()
	local low = Settings.getPreset("Low")
	local med = Settings.getPreset("Medium")
	local high = Settings.getPreset("High")

	check(low.particleScale < med.particleScale and med.particleScale < high.particleScale, "particleScale monotonic")
	check(low.maxEmitters <= med.maxEmitters and med.maxEmitters <= high.maxEmitters, "maxEmitters monotonic")
	check(low.maxTrails <= med.maxTrails and med.maxTrails <= high.maxTrails, "maxTrails monotonic")
	check(low.maxLights <= med.maxLights and med.maxLights <= high.maxLights, "maxLights monotonic")
	check(high.maxEmitters <= Settings.ARENA_CEILING.maxEmitters, "High emitters within D02 cap")
	check(high.maxTrails <= Settings.ARENA_CEILING.maxTrails, "High trails within D02 cap")
	check(high.maxLights <= Settings.ARENA_CEILING.maxLights, "High lights within D02 cap")
	check(high.maxPoolParts <= Settings.ARENA_CEILING.maxPoolParts, "High pool within D02 cap")
	equal(low.maxLights, 0, "Low disables temporary lights")
	equal(low.enableGroundScorch, false, "Low disables ground scorch")
end)

test("settings clamp invalid numbers and enforce reduced-motion, reduced-flashing, and mobileSafe", function()
	local cfg = Settings.create({
		quality = "High",
		effectIntensity = 5,
		cameraShakeScale = -2,
	})
	near(cfg.effectIntensity, 1.0, "intensity clamped high")
	near(cfg.cameraShakeScale, 0.0, "shake clamped low")

	Settings.apply(cfg, { effectIntensity = 0 / 0, cameraShakeScale = 0.8 })
	near(cfg.effectIntensity, 1.0, "NaN intensity ignored")
	near(cfg.cameraShakeScale, 0.8, "valid shake applied")

	local reducedMotionCaps = Settings.resolve(cfg, true)
	equal(reducedMotionCaps.reducedMotion, true, "system reduced motion honored")
	equal(reducedMotionCaps.cameraShakeScale, 0, "reduced motion zeroes shake")
	equal(reducedMotionCaps.maxAfterimages, 1, "reduced motion keeps 1 afterimage")
	equal(reducedMotionCaps.enableGroundScorch, false, "reduced motion hides ground scorch")

	Settings.apply(cfg, { reducedFlashing = true, mobileSafe = true })
	local flashCaps = Settings.resolve(cfg, false)
	equal(flashCaps.quality, "Medium", "mobileSafe clamps High down to Medium")
	equal(flashCaps.maxLights, 0, "reducedFlashing disables temporary lights")
	equal(flashCaps.enableTemporaryLights, false, "temporary lights disabled")
	check(flashCaps.flashAlphaCap <= 0.45, "reducedFlashing caps flash opacity")

	Settings.reset(cfg)
	equal(cfg.quality, "Medium")
	equal(cfg.reducedFlashing, false)
	equal(cfg.mobileSafe, false)
end)

test("palette maintains hostile tell contrast and Flame vs Tell visual separation", function()
	local tellContrast = Presets.contrast(Presets.TELL.gold, Presets.TELL.arenaFloor)
	check(tellContrast >= Presets.TELL_CONTRAST_FLOOR, `tell contrast too low: {tellContrast}`)

	local flameToTell = Presets.colorDistance(Presets.ELEMENTS.Flame.primary, Presets.TELL.gold)
	check(flameToTell >= 90, `Flame primary too close to hostile tell gold: {flameToTell}`)

	local lightningToTell = Presets.colorDistance(Presets.ELEMENTS.Lightning.primary, Presets.TELL.gold)
	check(lightningToTell >= 120, `Lightning primary too close to hostile tell gold: {lightningToTell}`)

	local frostToTell = Presets.colorDistance(Presets.ELEMENTS.Frost.primary, Presets.TELL.gold)
	check(frostToTell >= 120, `Frost primary too close to hostile tell gold: {frostToTell}`)

	for name, uri in Presets.TEXTURES do
		check(Presets.isBuiltinTexture(uri), `texture {name} must be a built-in rbxasset:// texture`)
	end
end)

test("distance LOD scales combat effects and NEVER culls enemy attack warnings", function()
	for _, quality in { "Low", "Medium", "High" } do
		local cfg = Settings.create({ quality = quality, reducedMotion = true, reducedFlashing = true, mobileSafe = true })
		local caps = Settings.resolve(cfg, true)
		for _, dist in { 0, 20, 60, 120, 500 } do
			local tellLod = Budget.evaluateLod(dist, caps, "Tell")
			check(tellLod == "full" or tellLod == "readable", `Tell culled at {quality} / {dist} studs: {tellLod}`)
			local tellParticles = Budget.scaleParticles(8, caps, tellLod, "Tell")
			check(tellParticles >= 1, `Tell particles dropped to 0 at {quality} / {dist}`)
		end
	end

	local medCaps = Settings.resolve(Settings.create({ quality = "Medium" }), false)
	equal(Budget.evaluateLod(10, medCaps, "Combat"), "full")
	equal(Budget.evaluateLod(60, medCaps, "Combat"), "reduced")
	equal(Budget.evaluateLod(95, medCaps, "Combat"), "minimal")
	equal(Budget.evaluateLod(200, medCaps, "Combat"), "culled")
	equal(Budget.scaleParticles(20, medCaps, "culled", "Combat"), 0)
	equal(Budget.evaluateLod(95, medCaps, "Ambient"), "culled")
end)

test("budget tracker enforces caps and accessibility helpers bound shake and flash", function()
	local tracker = Budget.newTracker()
	equal(Budget.tryAcquire(tracker, "light", 2), true)
	equal(Budget.tryAcquire(tracker, "light", 2), true)
	equal(Budget.tryAcquire(tracker, "light", 2), false)
	equal(Budget.count(tracker, "light"), 2)
	equal(Budget.dropped(tracker, "light"), 1)
	Budget.release(tracker, "light")
	equal(Budget.tryAcquire(tracker, "light", 2), true)
	Budget.resetTracker(tracker)
	equal(Budget.count(tracker, "light"), 0)

	local flashCaps = Settings.resolve(Settings.create({ quality = "High", reducedFlashing = true, reducedMotion = true }), false)
	equal(Budget.scaleShake(0.8, flashCaps), 0, "shake disabled in reduced motion")
	equal(Budget.safeLightBrightness(2.5, flashCaps), 0, "lights disabled in reduced flashing")
	check(Budget.safeTransparency(0.1, flashCaps, true) >= 0.55, "flash transparency softened")
end)

test("effect pool reuses slots, blocks stale handles, sweeps expired TTLs, and cleans up", function()
	local created = 0
	local resets = 0
	local destroyed = 0
	local pool = Pool.new(2, function(index: number)
		created += 1
		return { id = index, active = false }
	end, function(item: any)
		resets += 1
		item.active = false
	end, function(item: any)
		destroyed += 1
		item.destroyed = true
	end)

	equal(created, 2, "pre-allocated capacity")
	equal(resets, 2, "reset on creation")

	local item1, h1 = Pool.acquire(pool, 10, 0.5)
	local item2, h2 = Pool.acquire(pool, 10, 1.0)
	check(item1 ~= nil and h1 ~= nil, "first acquire")
	check(item2 ~= nil and h2 ~= nil, "second acquire")
	local item3, h3 = Pool.acquire(pool, 10.1, 0.5)
	equal(item3, nil, "full pool returns nil")
	equal(h3, nil)
	equal(Pool.stats(pool).droppedTotal, 1)

	-- Release slot 1 and re-acquire it; stale h1 must fail to release the new owner.
	equal(Pool.release(pool, h1), true)
	local item1b, h1b = Pool.acquire(pool, 10.2, 0.5)
	check(item1b == item1 and h1b ~= nil, "reused slot 1")
	equal(Pool.release(pool, h1), false, "stale handle rejected")
	equal(Pool.isAlive(pool, h1b), true, "new owner stays alive")

	-- Sweep at t = 11.2 expires both slots automatically.
	local swept = Pool.sweep(pool, 11.2)
	equal(swept, 2, "both slots auto-swept")
	equal(Pool.stats(pool).active, 0)
	equal(Pool.stats(pool).idle, 2)

	-- Acquire and releaseAll / destroy cleanup.
	Pool.acquire(pool, 12, nil)
	equal(Pool.releaseAll(pool), 1)
	equal(Pool.stats(pool).active, 0)
	Pool.destroy(pool)
	equal(destroyed, 2, "all pooled items destroyed")
	equal(Pool.stats(pool).closed, true)
	local afterClose = Pool.acquire(pool, 13, 0.5)
	equal(afterClose, nil, "closed pool refuses acquire")
end)

test("TellPlan validates payloads, deduplicates tells, and preserves non-color-only progress", function()
	local tracker = TellPlan.newTracker()
	local bad, err = TellPlan.ingest(tracker, { sourceId = "s1", tellId = "StalkerSwipe", duration = -1, startedAt = 10 })
	equal(bad, nil)
	equal(err, "invalid-duration")

	local swipe, swipeErr = TellPlan.ingest(tracker, {
		sourceId = "s1",
		tellId = "StalkerSwipe",
		duration = 0.55,
		startedAt = 100,
	})
	check(swipe ~= nil and swipeErr == nil, "valid swipe tell")
	equal(swipe.spec.kind, "fan")
	equal(swipe.spec.reach, 7)
	equal(swipe.spec.arcDegrees, 90)
	equal(swipe.spec.damaging, true)

	local dup, dupErr = TellPlan.ingest(tracker, {
		sourceId = "s1",
		tellId = "StalkerSwipe",
		duration = 0.55,
		startedAt = 100,
	})
	equal(dup, nil)
	equal(dupErr, "duplicate-tell")

	local lowCaps = Settings.resolve(Settings.create({ quality = "Low", reducedMotion = true, reducedFlashing = true }), true)
	local early = TellPlan.sample(swipe, 100.0, lowCaps)
	local mid = TellPlan.sample(swipe, 100.275, lowCaps)
	local beforeEnd = TellPlan.sample(swipe, 100.54, lowCaps)
	-- Sample cleanly past 100 + 0.55 to avoid IEEE-754 rounding (100.55 - 100 < 0.55).
	local late = TellPlan.sample(swipe, 100.56, lowCaps)
	near(early.progress, 0)
	near(mid.progress, 0.5)
	equal(beforeEnd.expired, false, "not expired before wind-up finishes")
	near(late.progress, 1)
	equal(late.expired, true, "expired past wind-up duration")
	check(early.fillScale < mid.fillScale and mid.fillScale < late.fillScale, "progress fill grows monotonically")
	check(early.outlineTransparency < 0.3 and late.outlineTransparency < 0.3, "outline remains crisp at Low/Reduced")

	-- Lunge bounds must match src/server/Enemies/TellShape.luau (width 6, from -3 to 17).
	local lunge = TellPlan.ingest(tracker, {
		sourceId = "s1",
		tellId = "StalkerLunge",
		duration = 0.8,
		startedAt = 102,
	})
	check(lunge ~= nil, "lunge tell")
	equal(lunge.spec.kind, "lane")
	equal(lunge.spec.reach, 14)
	equal(lunge.spec.width, 6, "lunge width matches TellShape hitRadius * 2")
	equal(lunge.spec.from, -3, "lunge starts hitRadius behind Stalker")
	equal(lunge.spec.to, 17, "lunge extends hitRadius past 14-stud travel")
	equal(lunge.spec.to - lunge.spec.from, 20, "lunge total lane length")

	local recover = TellPlan.ingest(tracker, {
		sourceId = "s1",
		tellId = "StalkerRecover",
		duration = 0.45,
		startedAt = 103.2,
	})
	check(recover ~= nil, "recover tell")
	equal(recover.spec.damaging, false)
	local recSample = TellPlan.sample(recover, 103.3, lowCaps)
	equal(recSample.fillScale, 0, "recover tell draws no threat shape")
	equal(recSample.outlineTransparency, 1, "recover tell draws no threat outline")
end)

if #failures > 0 then
	error(`{#failures} of {count} VFX tests failed\n` .. table.concat(failures, "\n"))
end
print(`VFX: {count} tests passed`)
