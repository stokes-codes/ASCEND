--!strict
-- The timing and the throw of a defeat: the killing hit holds for an instant, the body staggers, then it goes limp.
-- Plain numbers, no Roblox instances. ImpactFrame draws the hit, PlayerClips has the stagger and Ragdoll drops the body.
local WHITE_SECONDS = 0.08
local IMPACT = 0.16
-- The kill that clears the floor stays on screen longer. Nobody has to fall, and it is the last thing seen.
local FINISH = 0.32
-- As long as the falls in PlayerClips.
local STAGGER = 0.42
-- Studs per second, over the floor and upwards.
local PUSH = 20
local LIFT = 12
-- Upwards as the staggering body goes limp. The knees have already given way.
local DROP_LIFT = 3
-- With reduced motion the body sinks where it stands.
local REDUCED_PUSH = 6

export type Stage = "White" | "Black" | "Hold" | "Stagger" | "Limp"

-- One white and one black frame are a single flash. With reduced motion the hit only holds still.
-- `seconds` is how long all of it lasts. Only the black part grows, because a long white screen is hard on the eyes.
local function stage(age: number, reduced: boolean, seconds: number?): Stage
    if age >= (seconds or IMPACT) then
        return "Limp"
    elseif reduced then
        return "Hold"
    end
    return if age < WHITE_SECONDS then "White" else "Black"
end

-- The stages of a defeat. With reduced motion the body sinks without the stagger.
local function fall(age: number, reduced: boolean): Stage
    if not reduced and age >= IMPACT and age < IMPACT + STAGGER then
        return "Stagger"
    end
    return stage(age, reduced)
end

-- The part of the throw that is left while the body staggers. Fast off the blow, slow at the knees.
local function slide(age: number): number
    local left = 1 - math.clamp(age / STAGGER, 0, 1)
    return 0.3 + 0.7 * left * left
end

-- `awayX` and `awayZ` point from the attacker to the player. Without them the body falls backwards.
local function push(awayX: number, awayZ: number, lookX: number, lookZ: number, reduced: boolean): (number, number, number)
    local x, z = awayX, awayZ
    local length = math.sqrt(x * x + z * z)
    if not (length > 1e-3) then
        x, z = -lookX, -lookZ
        length = math.max(math.sqrt(x * x + z * z), 1e-3)
    end
    local speed = if reduced then REDUCED_PUSH else PUSH
    return x / length * speed, if reduced then 0 else LIFT, z / length * speed
end

return table.freeze({
    IMPACT = IMPACT, FINISH = FINISH, STAGGER = STAGGER, PUSH = PUSH, DROP_LIFT = DROP_LIFT, stage = stage, fall = fall, push = push, slide = slide,
})
