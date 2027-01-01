--!strict
-- Client-only flourishes for power-up acquisition and elemental empowerment. Degrees per joint, no Roblox instances.
-- These offsets layer over idle and movement. Combat poses still replace the joints they name.
local MotionMath = require("./MotionMath")

export type Joint = { pitch: number, yaw: number, roll: number }
export type Kind =
    "None"
    | "Relic"
    | "FlameSurge"
    | "LightningSurge"
    | "FrostSurge"
    | "Stormstride"
    | "Iceguard"
export type State = {
    kind: Kind,
    age: number,
    weight: number,
    powerId: string?,
    seenStatuses: { [string]: boolean },
    scratch: { [string]: Joint },
    peak: { [string]: Joint },
    rest: { [string]: Joint },
}
export type Input = {
    deltaTime: number,
    reduced: boolean,
    busy: boolean?,
    suppressed: boolean?,
}

local FADE = 0.18
local RELIC_SECONDS = 0.78
local SURGE_SECONDS = 0.86
local WARD_SECONDS = 0.70

local function zero(): Joint
    return { pitch = 0, yaw = 0, roll = 0 }
end

local function joints(): { [string]: Joint }
    return {
        Root = zero(),
        Waist = zero(),
        Neck = zero(),
        LeftShoulder = zero(),
        RightShoulder = zero(),
    }
end

local function writeJoint(target: Joint, pitch: number, yaw: number, roll: number)
    target.pitch = pitch
    target.yaw = yaw
    target.roll = roll
end

local function clearJoints(target: { [string]: Joint })
    for _, joint in target do
        writeJoint(joint, 0, 0, 0)
    end
end

local function scale(amount: number, reduced: boolean): number
    return amount * (if reduced then 0.5 else 1)
end

local function mixJoint(target: Joint, from: Joint, to: Joint, part: number)
    writeJoint(
        target,
        MotionMath.mix(from.pitch, to.pitch, part),
        MotionMath.mix(from.yaw, to.yaw, part),
        MotionMath.mix(from.roll, to.roll, part)
    )
end

local function mixPose(target: { [string]: Joint }, from: { [string]: Joint }, to: { [string]: Joint }, part: number)
    for name, joint in target do
        mixJoint(joint, from[name], to[name], part)
    end
end

local function duration(kind: Kind): number
    if kind == "Relic" then
        return RELIC_SECONDS
    elseif kind == "Stormstride" or kind == "Iceguard" then
        return WARD_SECONDS
    elseif kind == "None" then
        return 0
    end
    return SURGE_SECONDS
end

local function writePeak(state: State, kind: Kind, reduced: boolean)
    local peak = state.peak
    clearJoints(peak)
    if kind == "Relic" then
        -- Lift a found relic to the chest, then a short nod.
        writeJoint(peak.Root, scale(-4, reduced), 0, 0)
        writeJoint(peak.Waist, scale(6, reduced), scale(-8, reduced), 0)
        writeJoint(peak.Neck, scale(-10, reduced), scale(6, reduced), 0)
        writeJoint(peak.LeftShoulder, scale(48, reduced), scale(-22, reduced), scale(-8, reduced))
        writeJoint(peak.RightShoulder, scale(56, reduced), scale(18, reduced), scale(8, reduced))
    elseif kind == "FlameSurge" then
        -- Chest opens and both arms sweep down-out as heat rises.
        writeJoint(peak.Root, scale(4, reduced), 0, 0)
        writeJoint(peak.Waist, scale(14, reduced), scale(-10, reduced), scale(-4, reduced))
        writeJoint(peak.Neck, scale(12, reduced), scale(4, reduced), 0)
        writeJoint(peak.LeftShoulder, scale(38, reduced), scale(42, reduced), scale(-16, reduced))
        writeJoint(peak.RightShoulder, scale(44, reduced), scale(-38, reduced), scale(16, reduced))
    elseif kind == "LightningSurge" then
        -- A compact coil, then a snap upright. Faster and narrower than Flame.
        writeJoint(peak.Root, scale(-6, reduced), 0, scale(8, reduced))
        writeJoint(peak.Waist, scale(-8, reduced), scale(-18, reduced), scale(10, reduced))
        writeJoint(peak.Neck, scale(6, reduced), scale(12, reduced), scale(-4, reduced))
        writeJoint(peak.LeftShoulder, scale(18, reduced), scale(-36, reduced), scale(-14, reduced))
        writeJoint(peak.RightShoulder, scale(64, reduced), scale(28, reduced), scale(10, reduced))
    elseif kind == "FrostSurge" then
        -- Arms fold in, precise and crystalline, then settle.
        writeJoint(peak.Root, scale(-3, reduced), 0, 0)
        writeJoint(peak.Waist, scale(2, reduced), 0, 0)
        writeJoint(peak.Neck, scale(-8, reduced), 0, 0)
        writeJoint(peak.LeftShoulder, scale(52, reduced), scale(-48, reduced), scale(18, reduced))
        writeJoint(peak.RightShoulder, scale(52, reduced), scale(48, reduced), scale(-18, reduced))
    elseif kind == "Stormstride" then
        writeJoint(peak.Root, scale(2, reduced), 0, scale(-4, reduced))
        writeJoint(peak.Waist, scale(8, reduced), scale(10, reduced), scale(-6, reduced))
        writeJoint(peak.Neck, scale(6, reduced), scale(-6, reduced), 0)
        writeJoint(peak.LeftShoulder, scale(34, reduced), scale(20, reduced), scale(-8, reduced))
        writeJoint(peak.RightShoulder, scale(46, reduced), scale(-16, reduced), scale(8, reduced))
    elseif kind == "Iceguard" then
        writeJoint(peak.Root, scale(-2, reduced), 0, 0)
        writeJoint(peak.Waist, scale(-4, reduced), 0, 0)
        writeJoint(peak.Neck, scale(-6, reduced), 0, 0)
        writeJoint(peak.LeftShoulder, scale(58, reduced), scale(-54, reduced), scale(22, reduced))
        writeJoint(peak.RightShoulder, scale(58, reduced), scale(54, reduced), scale(-22, reduced))
    end
end

local function new(): State
    return {
        kind = "None",
        age = 0,
        weight = 0,
        powerId = nil,
        seenStatuses = {},
        scratch = joints(),
        peak = joints(),
        rest = joints(),
    }
end

local function clear(state: State)
    state.kind = "None"
    state.age = 0
    state.weight = 0
    clearJoints(state.scratch)
    clearJoints(state.peak)
end

-- A replacement body drops the pose. The last power and statuses stay, so a respawn does not replay empowerment.
local function leave(state: State)
    clear(state)
end

local function start(state: State, kind: Kind)
    if kind == "None" then
        return
    end
    state.kind = kind
    state.age = 0
    state.weight = 1
end

local function acquire(state: State, kind: string)
    if kind == "Relic" or kind == "FlameSurge" or kind == "LightningSurge" or kind == "FrostSurge" or kind == "Stormstride" or kind == "Iceguard" then
        start(state, kind :: Kind)
    end
end

local function empower(state: State, powerId: string)
    if powerId == "Flame" then
        start(state, "FlameSurge")
    elseif powerId == "Lightning" then
        start(state, "LightningSurge")
    elseif powerId == "Frost" then
        start(state, "FrostSurge")
    end
end

local STATUS_KIND: { [string]: Kind } = {
    Relic = "Relic",
    PowerUp = "Relic",
    Empower = "Relic",
    Flame = "FlameSurge",
    Lightning = "LightningSurge",
    Frost = "FrostSurge",
    FlameSurge = "FlameSurge",
    LightningSurge = "LightningSurge",
    FrostSurge = "FrostSurge",
    Stormstride = "Stormstride",
    Iceguard = "Iceguard",
}

-- Reads a StateChanged snapshot. A new power or a new status starts one flourish.
-- Dead or stunned snapshots clear the flourish and do not start another.
-- In the Sanctuary PlayerMotion plays the attune for a new power, so the surge stays out of its way.
local function watchState(state: State, update: any, sanctuary: boolean?)
    if type(update) ~= "table" then
        return
    end
    if type(update.health) == "number" and update.health <= 0 then
        clear(state)
        return
    end
    if update.isStunned == true then
        clear(state)
        return
    end
    local powerId = update.powerId
    if powerId == nil then
        -- Before the choice of a Limitless run. The same power may be picked again.
        state.powerId = nil
    end
    if type(powerId) == "string" and (powerId == "Flame" or powerId == "Lightning" or powerId == "Frost") then
        if state.powerId ~= powerId then
            state.powerId = powerId
            if not sanctuary then
                empower(state, powerId)
            end
        end
    end
    local statuses = update.activeStatuses
    if type(statuses) ~= "table" then
        return
    end
    local present: { [string]: boolean } = {}
    for _, status in statuses do
        if type(status) == "string" then
            present[status] = true
            if not state.seenStatuses[status] then
                state.seenStatuses[status] = true
                local kind = STATUS_KIND[status]
                if kind then
                    start(state, kind :: Kind)
                else
                    -- Unknown run relics still get the generic acquisition flourish.
                    start(state, "Relic")
                end
            end
        end
    end
    for status in state.seenStatuses do
        if not present[status] then
            state.seenStatuses[status] = nil
        end
    end
end

local function step(state: State, input: Input): { [string]: Joint }
    local moved = state.scratch
    if input.suppressed == true then
        clear(state)
        clearJoints(moved)
        return moved
    end
    if state.kind == "None" then
        clearJoints(moved)
        return moved
    end
    state.age += input.deltaTime
    local seconds = duration(state.kind)
    if input.busy == true then
        state.weight = MotionMath.approach(state.weight, 0, input.deltaTime / FADE)
    elseif state.age >= seconds then
        state.weight = MotionMath.approach(state.weight, 0, input.deltaTime / FADE)
    else
        state.weight = 1
    end
    if state.weight <= 1e-4 or (state.age >= seconds + FADE and input.busy ~= true) then
        clear(state)
        clearJoints(moved)
        return moved
    end
    writePeak(state, state.kind, input.reduced)
    local rise = math.min(state.age / 0.16, 1)
    local fall = if state.age < seconds then 1 else math.max(0, 1 - (state.age - seconds) / FADE)
    local envelope = MotionMath.smooth(rise) * MotionMath.smooth(fall) * state.weight
    mixPose(moved, state.rest, state.peak, envelope)
    return moved
end

local function kindOf(state: State): Kind
    return state.kind
end

return table.freeze({
    new = new,
    step = step,
    acquire = acquire,
    empower = empower,
    watchState = watchState,
    leave = leave,
    clear = clear,
    kindOf = kindOf,
    RELIC_SECONDS = RELIC_SECONDS,
    SURGE_SECONDS = SURGE_SECONDS,
    WARD_SECONDS = WARD_SECONDS,
})
