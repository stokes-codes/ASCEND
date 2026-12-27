--!strict
-- The timing and the throw of a defeat: the killing hit holds for an instant, then the body goes limp.
-- Plain numbers, no Roblox instances. ImpactFrame draws the hit and Ragdoll moves the body.
local WHITE_SECONDS = 0.08
local IMPACT = 0.16
-- Studs per second, over the floor and upwards.
local PUSH = 20
local LIFT = 12
-- With reduced motion the body sinks where it stands.
local REDUCED_PUSH = 6

export type Stage = "White" | "Black" | "Hold" | "Limp"

-- One white and one black frame are a single flash. With reduced motion the hit only holds still.
local function stage(age: number, reduced: boolean): Stage
    if age >= IMPACT then
        return "Limp"
    elseif reduced then
        return "Hold"
    end
    return if age < WHITE_SECONDS then "White" else "Black"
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

return table.freeze({ IMPACT = IMPACT, PUSH = PUSH, stage = stage, push = push })
