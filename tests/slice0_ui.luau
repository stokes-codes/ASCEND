--!strict
local UIState = require("../src/client/UI/Slice0UIState")

local function state(revision: number, health: number, mana: number, xp: number, gold: number, level: number?): UIState.VictoryStateView
    return {
        revision = revision,
        health = health,
        maxHealth = 100,
        mana = mana,
        maxMana = 100,
        level = level or 1,
        xp = xp,
        gold = gold,
    }
end

local combatFull = state(5, 100, 100, 0, 0)
local paidFull = state(6, 100, 100, 8, 40, 2)
local returnedFull = state(7, 100, 100, 8, 40, 2)
local combatHurt = state(5, 40, 55, 0, 0)
local paidHurt = state(6, 40, 55, 8, 40, 2)
local returnedAfterHurt = state(7, 100, 100, 8, 40, 2)

-- Unrelated full-resource updates during the countdown still do not dismiss.
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, combatFull, nil, 5, 10, false))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 10, false))

-- Payment snapshot with full HP/mana must not dismiss just because Skip is pending.
assert(UIState.isRewardSettlementSnapshot(combatFull, paidFull))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 10, true))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidHurt, combatHurt, 5, 10, true))

-- After Skip, a later full-resource snapshot with unchanged rewards is the return.
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedFull, paidFull, 5, 10, true))
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedAfterHurt, paidHurt, 5, 10, true))

-- Deadline return still waits for a non-settlement snapshot.
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 15, false))
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedFull, paidFull, 5, 15, false))

-- Missing baseline: first snapshot after Cleared is adopted, not treated as return.
assert(UIState.adoptVictoryBaseline(nil, nil, combatFull) == 5)
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, combatFull, nil, 5, 10, true))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 10, true))
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedFull, paidFull, 5, 16, false))

-- Skip RequestRejected is recognized; other request rejections are not.
assert(UIState.isSkipRequestRejected({request = "SkipReturn", reason = "WrongPhase"}))
assert(not UIState.isSkipRequestRejected({request = "StartRun", reason = "WrongPhase"}))
assert(not UIState.isSkipRequestRejected({reason = "WrongPhase"}))

-- Lost post-return recovery may use existing C13 RequestSnapshot only when present.
assert(UIState.shouldRequestVictorySnapshot("Cleared", 15, 16, false, true))
assert(UIState.shouldRequestVictorySnapshot("Cleared", 15, 10, true, true))
assert(not UIState.shouldRequestVictorySnapshot("Cleared", 15, 10, false, true))
assert(not UIState.shouldRequestVictorySnapshot("Cleared", 15, 16, false, false))
assert(not UIState.shouldRequestVictorySnapshot("Combat", 15, 16, true, true))

assert(UIState.canonicalSkipReturnPath() == "ASCEND.Network.SkipReturn")
local minWidth, minHeight = UIState.skipButtonMinSize()
assert(minWidth >= 48 and minHeight >= 48)

print("Slice 0 UI checks passed")
