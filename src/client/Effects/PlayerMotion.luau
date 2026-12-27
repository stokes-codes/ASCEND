--!strict
-- What your own body adds to the normal Roblox animations: leaning into a run, a raised guard in a fight, the dive of
-- a dodge and the jolt of a hit. Degrees per joint, no Roblox instances. CombatPose still draws the attacks.
-- Floor, checkpoint and death sequences live here too, so they can be tested without a character.
local MotionMath = require("./MotionMath")

-- Degrees per second the body follows a change of direction, and a dodge. The dodge must keep up with its own curve.
local LEAN_SPEED = 60
local DIVE_SPEED = 420
local GUARD_SECONDS = 0.25
local DIVE = 28
local HURT = 14
-- Matches Config.CheckpointInterval. Kept here so this module stays free of Roblox requires.
local CHECKPOINT = 25
local FLOOR_SECONDS = 1.2
local CHECKPOINT_SECONDS = 1.7
local DEATH_SECONDS = 0.8

-- Positive pitch raises an arm or leans the body back. Positive yaw turns left, positive roll tips left.
export type Joint = { pitch: number, yaw: number, roll: number }
export type Cue = "None" | "Floor" | "Checkpoint" | "Death"
export type State = {
    pitch: number,
    roll: number,
    guard: number,
    dive: number,
    hurtAge: number,
    cue: Cue,
    cueAge: number,
    cueFloor: number,
    runId: string?,
    floor: number?,
    phase: string?,
    last: { [string]: Joint },
    deathFrom: { [string]: Joint },
    scratch: { [string]: Joint },
    cuePose: { [string]: Joint },
}
export type BodyCue = "Live" | "Death" | "Hold" | "Reset"
export type Input = {
    deltaTime: number,
    -- Walking direction seen from the body, from -1 to 1.
    forward: number,
    side: number,
    fighting: boolean,
    -- 0 to 1 during a dodge.
    dodge: number?,
    reduced: boolean,
}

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

local function copyInto(target: { [string]: Joint }, source: { [string]: Joint })
    for name, joint in source do
        local slot = target[name]
        if slot then
            writeJoint(slot, joint.pitch, joint.yaw, joint.roll)
        end
    end
end

local function clearJoints(target: { [string]: Joint })
    for _, joint in target do
        writeJoint(joint, 0, 0, 0)
    end
end

local function add(into: { [string]: Joint }, extra: { [string]: Joint })
    for name, joint in extra do
        local current = into[name]
        if current then
            current.pitch += joint.pitch
            current.yaw += joint.yaw
            current.roll += joint.roll
        else
            into[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
        end
    end
end

local function scale(amount: number, reduced: boolean): number
    return amount * (if reduced then 0.5 else 1)
end

-- 0 at the start, 1 through the hold, 0 again after the fall.
local function riseHoldFall(age: number, rise: number, hold: number, fall: number): number
    if age <= 0 then
        return 0
    elseif age < rise then
        return MotionMath.smooth(age / rise)
    elseif age < rise + hold then
        return 1
    elseif age < rise + hold + fall then
        return 1 - MotionMath.smooth((age - rise - hold) / fall)
    end
    return 0
end

local function isCheckpoint(floor: number): boolean
    return floor >= CHECKPOINT and floor % CHECKPOINT == 0
end

local function new(): State
    return {
        pitch = 0,
        roll = 0,
        guard = 0,
        dive = 0,
        hurtAge = math.huge,
        cue = "None",
        cueAge = 0,
        cueFloor = 0,
        runId = nil,
        floor = nil,
        phase = nil,
        last = joints(),
        deathFrom = joints(),
        scratch = joints(),
        cuePose = joints(),
    }
end

-- A hit into a raised guard is shown by the shield and not by the body.
local function hurt(state: State, guarding: boolean)
    if not guarding then
        state.hurtAge = 0
    end
end

local function beginDeath(state: State)
    if state.cue ~= "Death" then
        state.cue = "Death"
        state.cueAge = 0
        state.cueFloor = 0
        copyInto(state.deathFrom, state.last)
    end
end

local function revive(state: State)
    if state.cue == "Death" then
        state.cue = "None"
        state.cueAge = 0
        state.cueFloor = 0
        state.pitch = 0
        state.roll = 0
        state.guard = 0
        state.dive = 0
        state.hurtAge = math.huge
        clearJoints(state.last)
        clearJoints(state.deathFrom)
        clearJoints(state.scratch)
        clearJoints(state.cuePose)
    end
end

-- Sanctuary return sends no RunChanged. A replacement character means the last run is over.
-- A frozen Floor / Checkpoint cue must not resume on the new body.
local function leaveRun(state: State)
    state.runId = nil
    state.floor = nil
    state.phase = nil
    if state.cue ~= "Death" then
        state.cue = "None"
        state.cueAge = 0
        state.cueFloor = 0
    end
end

-- Starts the matching floor or checkpoint sequence. Death keeps the body until revive.
local function cueAdvance(state: State, floor: number)
    if state.cue == "Death" then
        return
    end
    if type(floor) ~= "number" or floor ~= floor or floor < 1 then
        return
    end
    state.cue = if isCheckpoint(floor) then "Checkpoint" else "Floor"
    state.cueAge = 0
    state.cueFloor = floor
end

local function watchHealth(state: State, health: number)
    if type(health) ~= "number" or health ~= health then
        return
    end
    if health <= 0 and state.phase ~= "Cleared" and state.phase ~= "Conquest" then
        beginDeath(state)
    end
end

local function watchAlive(state: State, alive: boolean)
    -- A living Humanoid does not cancel death: combat defeat can drop health before Humanoid.Health hits 0,
    -- and Defeat can arrive a frame later. Only revive() on a replacement character clears the collapse.
    if not alive and state.phase ~= "Cleared" and state.phase ~= "Conquest" then
        beginDeath(state)
    end
end

-- What the controller should do when the living body lookup fails.
-- Hold keeps motion while a Cleared / Conquest character is dead, so the next frame cannot forget the phase.
local function watchBody(state: State, present: boolean, alive: boolean): BodyCue
    if not present then
        return "Reset"
    elseif alive then
        return "Live"
    end
    watchAlive(state, false)
    return if state.cue == "Death" then "Death" else "Hold"
end

-- Reads a RunChanged snapshot. Floor increases, Cleared / Conquest and Defeat start the matching sequence.
local function watchRun(state: State, update: any)
    if type(update) ~= "table" or type(update.runId) ~= "string" or type(update.floor) ~= "number" then
        return
    end
    if type(update.phase) ~= "string" or update.floor ~= update.floor then
        return
    end
    local previousRun, previousFloor, previousPhase = state.runId, state.floor, state.phase
    state.runId = update.runId
    state.floor = update.floor
    state.phase = update.phase
    if update.phase == "Defeat" then
        beginDeath(state)
        return
    end
    -- A floor rise into Combat / Boss waits: the arrival gesture would sit on top of guard while tells start.
    if previousRun == update.runId and previousFloor ~= nil and update.floor > previousFloor then
        if update.phase ~= "Combat" and update.phase ~= "Boss" then
            cueAdvance(state, update.floor)
        end
    elseif (update.phase == "Cleared" or update.phase == "Conquest") and previousPhase ~= update.phase then
        -- Arrival already played this floor's cue. Do not repeat it on the clear.
        if state.cueFloor ~= update.floor then
            cueAdvance(state, update.floor)
        end
    elseif previousRun ~= nil and previousRun ~= update.runId and update.floor > 1 then
        if update.phase ~= "Combat" and update.phase ~= "Boss" then
            cueAdvance(state, update.floor)
        end
    end
end

local function floorPose(pose: { [string]: Joint }, age: number, reduced: boolean)
    local env = riseHoldFall(age, 0.28, 0.42, 0.5)
    clearJoints(pose)
    pose.Root.pitch = scale(6, reduced) * env
    pose.Waist.pitch = scale(14, reduced) * env
    pose.Neck.pitch = scale(22, reduced) * env
    pose.LeftShoulder.pitch = scale(48, reduced) * env
    pose.RightShoulder.pitch = scale(48, reduced) * env
end

local function checkpointPose(pose: { [string]: Joint }, floor: number, age: number, reduced: boolean)
    local env = riseHoldFall(age, 0.48, 0.62, 0.6)
    clearJoints(pose)
    local milestone = math.max(1, math.floor(floor / CHECKPOINT))
    local slot = ((milestone - 1) % 4) + 1
    local extra = math.max(0, milestone - 4)
    if slot == 1 then
        -- Floor 25: a one-sided bow, the first seal.
        pose.Root.pitch = scale(-8, reduced) * env
        pose.Waist.pitch = scale(-32, reduced) * env
        pose.Waist.yaw = scale(extra * 8, reduced) * env
        pose.Neck.pitch = scale(-12, reduced) * env
        pose.Neck.yaw = scale(extra * 6, reduced) * env
        pose.LeftShoulder.pitch = scale(18, reduced) * env
        pose.RightShoulder.pitch = scale(55, reduced) * env
        pose.RightShoulder.yaw = scale(-45, reduced) * env
    elseif slot == 2 then
        -- Floor 50: both arms high, chest open.
        pose.Root.pitch = scale(8, reduced) * env
        pose.Waist.pitch = scale(10, reduced) * env
        pose.Waist.yaw = scale(extra * 8, reduced) * env
        pose.Neck.pitch = scale(24, reduced) * env
        pose.LeftShoulder.pitch = scale(120, reduced) * env
        pose.RightShoulder.pitch = scale(120, reduced) * env
    elseif slot == 3 then
        -- Floor 75: a twist that looks back, then forward.
        pose.Root.roll = scale(14, reduced) * env
        pose.Waist.yaw = scale(40 + extra * 8, reduced) * env
        pose.Neck.yaw = scale(-25, reduced) * env
        pose.LeftShoulder.pitch = scale(70, reduced) * env
        pose.LeftShoulder.yaw = scale(30, reduced) * env
        pose.RightShoulder.pitch = scale(20, reduced) * env
    else
        -- Floor 100: a planted summit salute.
        pose.Root.pitch = scale(-12, reduced) * env
        pose.Waist.pitch = scale(20, reduced) * env
        pose.Waist.yaw = scale(extra * 8, reduced) * env
        pose.Neck.pitch = scale(28, reduced) * env
        pose.LeftShoulder.pitch = scale(145, reduced) * env
        pose.LeftShoulder.yaw = scale(20, reduced) * env
        pose.RightShoulder.pitch = scale(145, reduced) * env
        pose.RightShoulder.yaw = scale(-20, reduced) * env
    end
end

local function deathPose(state: State, reduced: boolean)
    local part = MotionMath.smooth(math.clamp(state.cueAge / DEATH_SECONDS, 0, 1))
    local pose = state.cuePose
    local from = state.deathFrom
    writeJoint(pose.Root, MotionMath.mix(from.Root.pitch, scale(-78, reduced), part), MotionMath.mix(from.Root.yaw, 0, part), MotionMath.mix(from.Root.roll, 0, part))
    writeJoint(pose.Waist, MotionMath.mix(from.Waist.pitch, scale(-42, reduced), part), MotionMath.mix(from.Waist.yaw, 0, part), MotionMath.mix(from.Waist.roll, scale(8, reduced), part))
    writeJoint(pose.Neck, MotionMath.mix(from.Neck.pitch, scale(-28, reduced), part), MotionMath.mix(from.Neck.yaw, 0, part), MotionMath.mix(from.Neck.roll, 0, part))
    writeJoint(pose.LeftShoulder, MotionMath.mix(from.LeftShoulder.pitch, scale(-24, reduced), part), MotionMath.mix(from.LeftShoulder.yaw, 0, part), MotionMath.mix(from.LeftShoulder.roll, 0, part))
    writeJoint(pose.RightShoulder, MotionMath.mix(from.RightShoulder.pitch, scale(-24, reduced), part), MotionMath.mix(from.RightShoulder.yaw, 0, part), MotionMath.mix(from.RightShoulder.roll, 0, part))
end

local function sequence(state: State, reduced: boolean): { [string]: Joint }?
    if state.cue == "Floor" then
        if state.cueAge >= FLOOR_SECONDS then
            state.cue = "None"
            return nil
        end
        floorPose(state.cuePose, state.cueAge, reduced)
        return state.cuePose
    elseif state.cue == "Checkpoint" then
        if state.cueAge >= CHECKPOINT_SECONDS then
            state.cue = "None"
            return nil
        end
        checkpointPose(state.cuePose, state.cueFloor, state.cueAge, reduced)
        return state.cuePose
    elseif state.cue == "Death" then
        deathPose(state, reduced)
        return state.cuePose
    end
    return nil
end

local function step(state: State, input: Input): { [string]: Joint }
    local deltaTime = input.deltaTime
    state.cueAge += deltaTime
    if state.cue == "Death" then
        deathPose(state, input.reduced)
        copyInto(state.last, state.cuePose)
        return state.cuePose
    end
    state.hurtAge += deltaTime
    local lean = -input.forward * (if input.forward > 0 then 7 else 4)
    state.pitch = MotionMath.approach(state.pitch, lean, LEAN_SPEED * deltaTime)
    state.roll = MotionMath.approach(state.roll, -input.side * 5, LEAN_SPEED * deltaTime)
    state.guard = MotionMath.approach(state.guard, if input.fighting then 1 else 0, deltaTime / GUARD_SECONDS)
    local dive = if input.dodge then -DIVE * math.sin(math.pi * math.clamp(input.dodge, 0, 1)) else 0
    state.dive = MotionMath.approach(state.dive, dive, DIVE_SPEED * deltaTime)
    local jolt = MotionMath.jolt(state.hurtAge) * HURT * (if input.reduced then 0.5 else 1)
    local guard = MotionMath.smooth(state.guard)
    local moved = state.scratch
    writeJoint(moved.Root, state.dive, 0, 0)
    writeJoint(moved.Waist, state.pitch + jolt, -8 * guard, state.roll)
    -- The head stays level and keeps looking ahead.
    writeJoint(moved.Neck, -state.pitch * 0.6 - state.dive * 0.7 + jolt * 0.6, 8 * guard, -state.roll * 0.6)
    writeJoint(moved.LeftShoulder, 26 * guard, -8 * guard, 0)
    writeJoint(moved.RightShoulder, 20 * guard, 8 * guard, 0)
    local extra = sequence(state, input.reduced)
    if extra then
        add(moved, extra)
    end
    copyInto(state.last, moved)
    return moved
end

local function cueKind(state: State): Cue
    return state.cue
end

return table.freeze({
    new = new,
    step = step,
    hurt = hurt,
    cueAdvance = cueAdvance,
    beginDeath = beginDeath,
    revive = revive,
    watchRun = watchRun,
    watchHealth = watchHealth,
    watchAlive = watchAlive,
    watchBody = watchBody,
    leaveRun = leaveRun,
    isCheckpoint = isCheckpoint,
    cueKind = cueKind,
    CHECKPOINT = CHECKPOINT,
    FLOOR_SECONDS = FLOOR_SECONDS,
    CHECKPOINT_SECONDS = CHECKPOINT_SECONDS,
    DEATH_SECONDS = DEATH_SECONDS,
})
