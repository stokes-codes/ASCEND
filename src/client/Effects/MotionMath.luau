--!strict
-- Shared shapes for StalkerMotion and PlayerMotion.
local JOLT_IN = 0.04
local JOLT_SECONDS = 0.3

local function mix(a: number, b: number, part: number): number
    return a + (b - a) * part
end

local function approach(current: number, target: number, step: number): number
    return current + math.clamp(target - current, -step, step)
end

local function smooth(part: number): number
    local x = math.clamp(part, 0, 1)
    return x * x * (3 - 2 * x)
end

-- A quick knock that eases back to 0. `age` is the time since the hit.
local function jolt(age: number): number
    if age >= JOLT_SECONDS then
        return 0
    elseif age < JOLT_IN then
        return age / JOLT_IN
    end
    local left = 1 - (age - JOLT_IN) / (JOLT_SECONDS - JOLT_IN)
    return left * left
end

return table.freeze({ mix = mix, approach = approach, smooth = smooth, jolt = jolt })
