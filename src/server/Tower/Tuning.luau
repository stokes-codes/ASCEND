--!strict
-- Slice 0 run values from docs/SLICE_0_VERTICAL_SLICE.md. Server only. Times are seconds.
export type Floor = { encounter: string, xp: number, gold: number }

local floors: { [number]: Floor } = {
    [1] = table.freeze({ encounter = "F1-Stalkers", xp = 48, gold = 40 }) :: any,
}

return table.freeze({
    floors = table.freeze(floors),
    -- From defeat to the Sanctuary respawn (C14).
    defeatDelay = 2.0,
    -- Owner decision: the countdown after a win. Skip ends it early.
    victoryDelay = 5.0,
    saveWait = 10.0, -- Limits arena occupancy only. Outstanding grants keep retrying.
    -- An unpaid reward is tried again after grantRetry, then after twice as long each time, up to grantRetryMax.
    -- The docs give no numbers.
    grantRetry = 1.0,
    grantRetryMax = 30.0,
})
