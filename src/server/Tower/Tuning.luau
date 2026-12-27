--!strict
-- Slice 0 run values from docs/SLICE_0_VERTICAL_SLICE.md. Server only. Times are seconds.
export type Floor = { encounter: string, xp: number, gold: number }

local floors: { [number]: Floor } = {
    [1] = table.freeze({ encounter = "F1-Stalkers", xp = 48, gold = 40 }) :: any,
}

return table.freeze({
    floors = table.freeze(floors),
    -- From defeat or clear to the Sanctuary respawn. The Slice 0 doc only gives the defeat time.
    returnDelay = 2.0,
    -- How often a failed grant is retried, and when Tower gives up. The Slice 0 doc gives no numbers.
    grantRetry = 1.0,
    grantGiveUp = 10.0,
})
