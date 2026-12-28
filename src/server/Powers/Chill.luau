--!strict
-- Frost's Chill on one enemy: stacks slow it, and full stacks freeze it. A boss is slowed instead. Nothing calls it yet.
local Tuning = require("./AbilityTuning").Chill

export type Chill = { stacks: number, endsAt: number, frozenUntil: number, slowedUntil: number }

local function new(): Chill
    return { stacks = 0, endsAt = -math.huge, frozenUntil = -math.huge, slowedUntil = -math.huge }
end

local function stacks(chill: Chill, now: number): number
    return if now < chill.endsAt then chill.stacks else 0
end

local function isFrozen(chill: Chill, now: number): boolean
    return now < chill.frozenUntil
end

-- `freeze` is how long full stacks freeze a regular enemy. Chill added while frozen is ignored, so freezes cannot chain.
local function apply(chill: Chill, added: number, isBoss: boolean, now: number, freeze: number?)
    if isFrozen(chill, now) then
        return
    end
    chill.stacks = math.min(stacks(chill, now) + added, Tuning.maxStacks)
    chill.endsAt = now + Tuning.duration
    if chill.stacks < Tuning.maxStacks then
        return
    end
    if isBoss then
        chill.stacks = Tuning.bossStacksLeft
        chill.slowedUntil = now + Tuning.bossSlow
    else
        chill.stacks = 0
        chill.frozenUntil = now + (freeze or Tuning.freeze)
    end
end

local function moveScale(chill: Chill, now: number): number
    if isFrozen(chill, now) then
        return 0
    elseif now < chill.slowedUntil then
        return Tuning.bossMoveMultiplier
    end
    return 1 - Tuning.slowPerStack * stacks(chill, now)
end

return table.freeze({ new = new, apply = apply, stacks = stacks, isFrozen = isFrozen, moveScale = moveScale })
