--!strict
-- Run values from docs/SLICE_0_VERTICAL_SLICE.md, and from docs/MILESTONE_1_FIVE_FLOOR.md for Floors 2 to 5.
-- Server only. Times are seconds.
local Climb = require("./Climb")

export type Floor = { encounter: string, xp: number, gold: number }

local floors: { [number]: Floor } = {
    [1] = table.freeze({ encounter = "F1-Stalkers", xp = 48, gold = 40 }) :: any,
    [2] = table.freeze({ encounter = "F2-MutedNave", xp = 57, gold = 55 }) :: any,
    [3] = table.freeze({ encounter = "F3-ReliquarySpan", xp = 72, gold = 75 }) :: any,
    [4] = table.freeze({ encounter = "F4-HollowChoir", xp = 110, gold = 95 }) :: any,
    [5] = table.freeze({ encounter = "F5-SentinelWell", xp = 120, gold = 100 }) :: any,
}

-- The floors above are paid like their fight, with more XP for more waves and higher floors. The numbers give one level per
-- floor, and stay under the largest single grant (Data/Tuning.maxGrant).
local BASE_XP: { [number]: number } = { [2] = 170, [3] = 180, [4] = 190 }
local XP_PER_FLOOR, XP_PER_WAVE = 0.03, 0.05
local function floorAt(floor: number): Floor?
    if floor <= Climb.BUILT or floor > Climb.TOP then
        return floors[floor]
    end
    local fight = Climb.fightOf(floor)
    return {
        encounter = `F{floor}-Climb`,
        xp = math.round(BASE_XP[fight] * (1 + XP_PER_FLOOR * (floor - 1)) * (1 + XP_PER_WAVE * Climb.extraWaves(floor))),
        gold = floors[fight].gold,
    }
end

-- Joshua, 2026-12-30: low floors pay less to players far above them. Full XP up to five levels above the floor, then a
-- tenth less for each level, and never under a tenth, because every run starts on Floor 1. Provisional.
local XP_LEAD, XP_LESS, XP_LEAST = 5, 0.10, 0.10
local function xpFor(floor: number, level: number?): number
    local full = (assert(floorAt(floor), "no such floor") :: Floor).xp
    if not level then
        return full
    end
    local share = math.clamp(1 - XP_LESS * (level - floor - XP_LEAD), XP_LEAST, 1)
    return math.max(1, math.round(full * share))
end

return table.freeze({
    floors = table.freeze(floors),
    floorAt = floorAt,
    xpFor = xpFor,
    -- Where a run begins. Only a test copy changes it.
    firstFloor = 1,
    -- A win on this floor ends the run. 1 is Slice 0: Floors 2 to 5 wait for the owner's go.
    lastFloor = 1,
    -- From a win to the next floor, or to its gate the first time. Joshua wants little waiting. Provisional.
    nextFloorDelay = 3.0,
    -- The shop holds that timer. This long is left at least when it closes.
    afterShop = 1.5,
    -- A team waits this long at most after a win for somebody in the shop. Provisional. Alone there is no limit.
    teamShopSeconds = 30.0,
    -- From stepping into a gate to the next floor. The player's screen shows them turning to light.
    gateSeconds = 1.2,
    -- From defeat to the Sanctuary respawn (C14).
    defeatDelay = 2.0,
    -- Owner decision: the countdown after a win. Skip ends it early.
    victoryDelay = 5.0,
    -- Teams, all provisional. How long a fallen player can still take a revive when nobody of their run stands,
    reviveSeconds = 15.0,
    -- and at most from opening the purchase window.
    holdSeconds = 60.0,
    -- Whoever got up again cannot be hurt for so long. Provisional.
    safeSeconds = 3.0,
    -- The developer product that pays for a revive. 0 until Joshua made one: then nothing is offered outside Studio.
    reviveProduct = 0,
    -- The same for a floor skip.
    skipProduct = 0,
    -- How long a new character may take to load before the run goes on without it.
    arriveSeconds = 20.0,
    -- From the first player in the gate until the whole team goes.
    callSeconds = 8.0,
    -- A boss turns to another player after this long.
    preySeconds = 8.0,
    -- An unpaid reward is tried again after grantRetry, then after twice as long each time, up to grantRetryMax.
    -- The docs give no numbers.
    grantRetry = 1.0,
    grantRetryMax = 30.0,
    -- Joshua, 2027-01-01: after Floor 100 staying is "coming soon". EndingPrompt has the same switch.
    isStayOpen = false,
})
