--!strict
-- Pre-Lobby First-Time Prologue & Tutorial tests.
-- Verifies Awaken -> Power Roll -> Tutorial -> Done (via completing 2 floors OR Skip Tutorial),
-- strict rejection of Skip before power roll, payload validation, and returning-player bypass.

local PrologueService = require("../src/server/Prologue/PrologueService")

-- 1. Payload validation.
assert(PrologueService.parseSkip(nil) == true)
assert(PrologueService.parseSkip({}) == true)
assert(PrologueService.parseSkip("bad") == false)
assert(PrologueService.parseSkip(123) == false)
assert(PrologueService.parseSkip({ extra = true }) == false)

-- 2. Path A: First-time player plays full 2-floor prologue before Lobby.
local log: { string } = {}
local graduated = 0
local svc = PrologueService.new({
    tutorialFloors = 2,
    onChanged = function(_p, stage, done)
        table.insert(log, `{stage}:{tostring(done)}`)
    end,
    onGraduate = function()
        graduated += 1
    end,
})

local newcomer = { UserId = 1001 }
assert(svc.OnJoin(newcomer, true, false) == "Awaken")
assert(svc.IsActive(newcomer) == true)
assert(svc.IsLearning(newcomer, 1) == false)
assert(svc.HasCompleted(newcomer) == false)

-- Skip BEFORE rolling power MUST fail.
local earlySkip = svc.Skip(newcomer, false, {})
assert(not earlySkip.ok and earlySkip.reason == "WrongPhase")
assert(not svc.Skip(newcomer, true, {}).ok, "Awaken stage still rejects Skip until OnPowerChosen runs")
assert(not svc.Skip(newcomer, true, { bad = 1 }).ok, "Invalid payload rejected")

-- Roll power -> unlocks Tutorial + Skip Tutorial.
svc.OnPowerChosen(newcomer)
assert(svc.StageOf(newcomer) == "Tutorial")
assert(svc.IsActive(newcomer) == true)
assert(svc.IsLearning(newcomer, 1) == true)
assert(svc.IsLearning(newcomer, 2) == true)
assert(svc.IsLearning(newcomer, 3) == false)

-- Clearing Floor 1 keeps player in Tutorial.
assert(svc.OnFloorCleared(newcomer, 1) == false)
assert(svc.StageOf(newcomer) == "Tutorial")
assert(svc.HasCompleted(newcomer) == false)

-- Clearing Floor 2 graduates player to Lobby ("Done").
assert(svc.OnFloorCleared(newcomer, 2) == true)
assert(svc.StageOf(newcomer) == "Done")
assert(svc.IsActive(newcomer) == false)
assert(svc.IsLearning(newcomer, 1) == false)
assert(svc.HasCompleted(newcomer) == true)

-- Rejoin on same UserId skips prologue permanently.
svc.CleanupPlayer(newcomer)
local rejoined = { UserId = 1001 }
assert(svc.OnJoin(rejoined, true, false) == "Done")
assert(svc.IsActive(rejoined) == false)
assert(svc.HasCompleted(rejoined) == true)

-- 3. Path B: First-time player rolls power, then clicks Skip Tutorial -> Lobby immediately.
local skipper = { UserId = 2002 }
assert(svc.OnJoin(skipper, true, false) == "Awaken")
svc.OnPowerChosen(skipper)
assert(not svc.Skip(skipper, false, {}).ok, "hasPower=false must still block skip")
assert(svc.Skip(skipper, true, {}).ok)
assert(graduated == 1)
assert(svc.StageOf(skipper) == "Done")
assert(svc.HasCompleted(skipper) == true)
assert(svc.IsLearning(skipper, 1) == false)
-- Double skip is rejected.
assert(not svc.Skip(skipper, true, {}).ok)

-- 4. Returning player (xp > 0 or level > 1) bypasses prologue entirely.
local veteran = { UserId = 3003 }
assert(svc.OnJoin(veteran, false, false) == "Done")
assert(svc.IsActive(veteran) == false)
assert(svc.HasCompleted(veteran) == true)

-- 5. Player who already has a power on a new profile starts straight in Tutorial.
local powered = { UserId = 4004 }
assert(svc.OnJoin(powered, true, true) == "Tutorial")
assert(svc.IsLearning(powered, 1) == true)

print("All Pre-Lobby Prologue checks passed")
