--!strict
-- Run values from docs/SLICE_0_VERTICAL_SLICE.md, and from docs/MILESTONE_1_FIVE_FLOOR.md for Floors 2 to 5.
-- Server only. Times are seconds.
export type Floor = { encounter: string, xp: number, gold: number }

local floors: { [number]: Floor } = {
    [1] = table.freeze({ encounter = "F1-Stalkers", xp = 48, gold = 40 }) :: any,
    [2] = table.freeze({ encounter = "F2-MutedNave", xp = 57, gold = 55 }) :: any,
    [3] = table.freeze({ encounter = "F3-ReliquarySpan", xp = 72, gold = 75 }) :: any,
    [4] = table.freeze({ encounter = "F4-HollowChoir", xp = 110, gold = 95 }) :: any,
    [5] = table.freeze({ encounter = "F5-SentinelWell", xp = 120, gold = 100 }) :: any,
}

return table.freeze({
    floors = table.freeze(floors),
    -- A win on this floor ends the run. 1 is Slice 0: Floors 2 to 5 wait for the owner's go.
    lastFloor = 1,
    -- From a win to the next floor. Not approved yet.
    nextFloorDelay = 4.0,
    -- From stepping into a gate to the next floor. The player's screen shows them turning to light.
    gateSeconds = 1.2,
    -- From defeat to the Sanctuary respawn (C14).
    defeatDelay = 2.0,
    -- Owner decision: the countdown after a win. Skip ends it early.
    victoryDelay = 5.0,
    saveWait = 10.0, -- Release the room without canceling settlement.
    -- An unpaid reward is tried again after grantRetry, then after twice as long each time, up to grantRetryMax.
    -- The docs give no numbers.
    grantRetry = 1.0,
    grantRetryMax = 30.0,
})
