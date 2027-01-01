--!strict
-- What your own body adds to the normal Roblox animations: leaning into a run, a raised guard in a fight, a held
-- Block brace, a Parry window, the dive of a dodge, the absorb of a blocked hit, the jolt of an open hit, idle
-- breathing, a combat-enter ready-up, a Sanctuary power attune, a stunned sway, a guard-break recoil, and the
-- floor-cleared / checkpoint flourish, the win that ends a run, and the waking up of the opening. Degrees per joint, no Roblox instances. CombatPose still draws the attacks.
-- CombatController writes these offsets on Motor6D.Transform. Death stays with the defeat owner.
local MotionMath = require("./MotionMath")
local PlayerClips = require("./PlayerClips")

-- Degrees per second the body follows a change of direction, and a dodge. The dodge must keep up with its own curve.
local LEAN_SPEED = 60
local DIVE_SPEED = 420
local GUARD_SECONDS = 0.25
local BLOCK_SECONDS = 0.16
local PARRY_SECONDS = 0.10
local DIVE = 28
local HURT = 16
local ABSORB = 7
local FLOURISH = 18
local BLOCK_ARM = 16
local BLOCK_BRACE = 8
-- Matches Config.CheckpointInterval. Kept here so this module stays free of Roblox requires.
local CHECKPOINT = 25
-- Three beats: brace, flourish, then a composed ascent stance that holds until the run ends.
local FLOOR_BRACE = 0.32
local FLOOR_SURGE = 0.68
local FLOOR_SETTLE = 0.58
local FLOOR_SECONDS = FLOOR_BRACE + FLOOR_SURGE + FLOOR_SETTLE
local CHECKPOINT_BRACE = 0.42
local CHECKPOINT_SURGE = 0.86
local CHECKPOINT_SETTLE = 0.78
local CHECKPOINT_SECONDS = CHECKPOINT_BRACE + CHECKPOINT_SURGE + CHECKPOINT_SETTLE
local CUE_FADE = 0.22
-- Somebody who still runs at the last blow poses when they stop. After WAIT_SECONDS the moment is over.
local WAIT_SECONDS = 2.5
local STARTED = 0.3
local TAU = math.pi * 2
local IDLE_BREATH = 3.4
local IDLE_SHIFT = 5.2
local STUN_SWAY = 0.72
local STUN_BLEND = 0.12
local BREAK_SECONDS = 0.24
local READY_SECONDS = 0.28
local ATTUNE_SECONDS = 0.48
local STAND_EPS = 0.08

-- Positive pitch raises an arm or leans the body back. Positive yaw turns left, positive roll tips left.
export type Joint = { pitch: number, yaw: number, roll: number }
export type Cue = "None" | "Floor" | "Checkpoint" | "Victory" | "Arise"
export type Beat = "None" | "Brace" | "Surge" | "Settle" | "Hold"
export type State = {
    pitch: number,
    roll: number,
    guard: number,
    dive: number,
    block: number,
    parry: number,
    hurtAge: number,
    absorbAge: number,
    flourishAge: number,
    cue: Cue,
    cueAge: number,
    cueFloor: number,
    cueWeight: number,
    -- Time since the clear, also while the pose waits for the player to stand still.
    cueSince: number,
    -- The scene that asked for the pose is over.
    cueEnds: boolean,
    runId: string?,
    floor: number?,
    phase: string?,
    playedFloor: number?,
    -- Kept for a new body, so a repeated report never shows the same defeat twice.
    defeatedRun: string?,
    idleTime: number,
    stun: number,
    stunTime: number,
    breakAge: number,
    readyAge: number,
    attuneAge: number,
    attunePower: string?,
    powerId: string?,
    seenPower: boolean,
    dead: boolean,
    scratch: { [string]: Joint },
    rest: { [string]: Joint },
    cuePose: { [string]: Joint },
    bracePose: { [string]: Joint },
    surgePose: { [string]: Joint },
    settlePose: { [string]: Joint },
    attunePose: { [string]: Joint },
    limbs: { [string]: Joint },
}
export type Input = {
    deltaTime: number,
    -- Walking direction seen from the body, from -1 to 1.
    forward: number,
    side: number,
    fighting: boolean,
    -- 0 to 1 during a dodge.
    dodge: number?,
    reduced: boolean,
    blocking: boolean?,
    parrying: boolean?,
    -- An attack is playing, so Block and Parry extras yield to CombatPose.
    busy: boolean?,
    stunned: boolean?,
    dead: boolean?,
    airborne: boolean?,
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

local function isCheckpoint(floor: number): boolean
    return floor >= CHECKPOINT and floor % CHECKPOINT == 0
end

local function new(): State
    return {
        pitch = 0,
        roll = 0,
        guard = 0,
        dive = 0,
        block = 0,
        parry = 0,
        hurtAge = math.huge,
        absorbAge = math.huge,
        flourishAge = math.huge,
        cue = "None",
        cueAge = 0,
        cueFloor = 0,
        cueWeight = 0,
        cueSince = 0,
        cueEnds = false,
        runId = nil,
        floor = nil,
        phase = nil,
        playedFloor = nil,
        defeatedRun = nil,
        idleTime = 0,
        stun = 0,
        stunTime = 0,
        breakAge = math.huge,
        readyAge = math.huge,
        attuneAge = math.huge,
        attunePower = nil,
        powerId = nil,
        seenPower = false,
        dead = false,
        scratch = joints(),
        rest = PlayerClips.new(),
        cuePose = PlayerClips.new(),
        bracePose = PlayerClips.new(),
        surgePose = PlayerClips.new(),
        settlePose = PlayerClips.new(),
        attunePose = joints(),
        limbs = PlayerClips.new(),
    }
end

-- An open hit jolts the body. A hit into Block is a short absorb, not a full flinch.
local function hurt(state: State, guarding: boolean)
    if guarding then
        state.absorbAge = 0
    else
        state.hurtAge = 0
    end
end

-- A successful Parry, as HitFeed already reports it from the server snapshot.
local function parried(state: State)
    state.flourishAge = 0
end

local function clearCue(state: State)
    state.cue = "None"
    state.cueAge = 0
    state.cueFloor = 0
    state.cueWeight = 0
    state.cueSince = 0
    state.cueEnds = false
    clearJoints(state.cuePose)
    clearJoints(state.bracePose)
    clearJoints(state.surgePose)
    clearJoints(state.settlePose)
end

local function knownPower(powerId: any): string?
    if powerId == "Flame" or powerId == "Lightning" or powerId == "Frost" then
        return powerId
    end
    return nil
end

local function clearAttune(state: State)
    state.attuneAge = math.huge
    state.attunePower = nil
    clearJoints(state.attunePose)
end

-- Snapshot health, Humanoid health, or Defeat. A dead body never keeps a floor flourish.
local function noteDead(state: State, dead: boolean)
    state.dead = dead
    if dead then
        clearCue(state)
        clearAttune(state)
        state.readyAge = math.huge
        state.breakAge = math.huge
        state.stun = 0
    end
end

local function guardBreak(state: State)
    if not state.dead then
        state.breakAge = 0
    end
end

local function readyUp(state: State)
    if not state.dead then
        state.readyAge = 0
        clearAttune(state)
    end
end

-- Sanctuary power bind. The first snapshot only records powerId; a later change plays the attune.
-- The power of a run counts for nothing here: a Limitless run has its own, and after it the old one is back.
local function watchState(state: State, update: any, sanctuary: boolean)
    if type(update) ~= "table" then
        return
    end
    if type(update.health) == "number" and update.health <= 0 then
        noteDead(state, true)
    elseif type(update.health) == "number" and update.health > 0 and state.phase ~= "Defeat" then
        state.dead = false
    end
    local power = knownPower(update.powerId)
    if sanctuary and not state.dead and power ~= nil and state.seenPower and state.powerId ~= power then
        state.attuneAge = 0
        state.attunePower = power
    elseif not sanctuary or state.dead then
        if not sanctuary then
            clearAttune(state)
        end
    end
    if sanctuary and (update.powerId == nil or power ~= nil) then
        state.powerId = power
        state.seenPower = true
    end
end

-- Sanctuary return, leaving a run, or a replacement character. A leftover flourish must not freeze on the new body.
-- The last cleared run and floor stay, so a stale Cleared snapshot cannot replay the flourish.
local function leaveRun(state: State)
    state.pitch = 0
    state.roll = 0
    state.guard = 0
    state.dive = 0
    state.block = 0
    state.parry = 0
    state.hurtAge = math.huge
    state.absorbAge = math.huge
    state.flourishAge = math.huge
    state.phase = nil
    state.idleTime = 0
    state.stun = 0
    state.stunTime = 0
    state.breakAge = math.huge
    state.readyAge = math.huge
    state.dead = false
    clearAttune(state)
    clearCue(state)
    clearJoints(state.scratch)
end

local function writeFloorKeys(state: State, reduced: boolean)
    local brace, surge, settle = state.bracePose, state.surgePose, state.settlePose
    -- Beat 1: grounded drop, shoulders pulled back as the fight resolves.
    writeJoint(brace.Root, scale(-11, reduced), 0, scale(3, reduced))
    writeJoint(brace.Waist, scale(-18, reduced), scale(4, reduced), scale(5, reduced))
    writeJoint(brace.Neck, scale(-8, reduced), scale(-3, reduced), scale(-3, reduced))
    writeJoint(brace.LeftShoulder, scale(-16, reduced), scale(-22, reduced), scale(-8, reduced))
    writeJoint(brace.RightShoulder, scale(-14, reduced), scale(20, reduced), scale(8, reduced))
    -- Beat 2: chest opens, weapon hand thrusts skyward, off-hand counterbalances, head looks up.
    writeJoint(surge.Root, scale(9, reduced), scale(-4, reduced), scale(-3, reduced))
    writeJoint(surge.Waist, scale(20, reduced), scale(-16, reduced), scale(-4, reduced))
    writeJoint(surge.Neck, scale(28, reduced), scale(6, reduced), scale(3, reduced))
    writeJoint(surge.LeftShoulder, scale(34, reduced), scale(28, reduced), scale(-18, reduced))
    writeJoint(surge.RightShoulder, scale(152, reduced), scale(-10, reduced), scale(8, reduced))
    -- Beat 3: athletic forward-facing ascent stance. Holds; it does not snap back to idle.
    writeJoint(settle.Root, scale(2, reduced), 0, 0)
    writeJoint(settle.Waist, scale(8, reduced), scale(-3, reduced), 0)
    writeJoint(settle.Neck, scale(7, reduced), 0, 0)
    writeJoint(settle.LeftShoulder, scale(20, reduced), scale(-12, reduced), scale(-4, reduced))
    writeJoint(settle.RightShoulder, scale(36, reduced), scale(10, reduced), scale(4, reduced))
    -- The legs load in the brace, drive up in the surge and stand wide at the end.
    writeJoint(brace.LeftHip, scale(40, reduced), 0, scale(-4, reduced))
    writeJoint(brace.RightHip, scale(14, reduced), 0, scale(4, reduced))
    writeJoint(brace.LeftKnee, scale(-58, reduced), 0, 0)
    writeJoint(brace.RightKnee, scale(-50, reduced), 0, 0)
    writeJoint(brace.LeftElbow, scale(38, reduced), 0, 0)
    writeJoint(brace.RightElbow, scale(56, reduced), 0, 0)
    writeJoint(surge.LeftHip, scale(6, reduced), 0, scale(-8, reduced))
    writeJoint(surge.RightHip, scale(-20, reduced), 0, scale(8, reduced))
    writeJoint(surge.LeftKnee, scale(-8, reduced), 0, 0)
    writeJoint(surge.RightKnee, scale(-6, reduced), 0, 0)
    writeJoint(surge.LeftElbow, scale(46, reduced), 0, 0)
    writeJoint(surge.RightElbow, scale(6, reduced), 0, 0)
    writeJoint(settle.LeftHip, scale(8, reduced), 0, scale(-6, reduced))
    writeJoint(settle.RightHip, scale(-8, reduced), 0, scale(6, reduced))
    writeJoint(settle.LeftKnee, scale(-10, reduced), 0, 0)
    writeJoint(settle.RightKnee, scale(-6, reduced), 0, 0)
    writeJoint(settle.LeftElbow, scale(28, reduced), 0, 0)
    writeJoint(settle.RightElbow, scale(24, reduced), 0, 0)
end

local function writeCheckpointKeys(state: State, floor: number, reduced: boolean)
    local brace, surge, settle = state.bracePose, state.surgePose, state.settlePose
    local milestone = math.max(1, math.floor(floor / CHECKPOINT))
    local slot = ((milestone - 1) % 4) + 1
    local extra = math.max(0, milestone - 4)
    local yaw = scale(extra * 10, reduced)
    if slot == 1 then
        -- Floor 25: first seal. Deep plant, one-arm brandish, fist to the chest.
        writeJoint(brace.Root, scale(-16, reduced), yaw * 0.3, scale(6, reduced))
        writeJoint(brace.Waist, scale(-28, reduced), scale(8, reduced) + yaw, scale(8, reduced))
        writeJoint(brace.Neck, scale(-14, reduced), scale(-6, reduced), scale(-4, reduced))
        writeJoint(brace.LeftShoulder, scale(-8, reduced), scale(-28, reduced), scale(-10, reduced))
        writeJoint(brace.RightShoulder, scale(-18, reduced), scale(24, reduced), scale(12, reduced))
        writeJoint(surge.Root, scale(6, reduced), yaw * 0.2, scale(-4, reduced))
        writeJoint(surge.Waist, scale(16, reduced), scale(-22, reduced) + yaw, scale(-6, reduced))
        writeJoint(surge.Neck, scale(32, reduced), scale(10, reduced), scale(4, reduced))
        writeJoint(surge.LeftShoulder, scale(42, reduced), scale(-18, reduced), scale(-22, reduced))
        writeJoint(surge.RightShoulder, scale(168, reduced), scale(-18, reduced), scale(10, reduced))
        writeJoint(settle.Root, scale(-4, reduced), yaw * 0.15, 0)
        writeJoint(settle.Waist, scale(10, reduced), scale(-6, reduced) + yaw * 0.4, 0)
        writeJoint(settle.Neck, scale(10, reduced), scale(2, reduced), 0)
        writeJoint(settle.LeftShoulder, scale(28, reduced), scale(-20, reduced), scale(-8, reduced))
        writeJoint(settle.RightShoulder, scale(48, reduced), scale(14, reduced), scale(6, reduced))
    elseif slot == 2 then
        -- Floor 50: both arms sweep high and wide, chest fully open.
        writeJoint(brace.Root, scale(-14, reduced), yaw * 0.2, 0)
        writeJoint(brace.Waist, scale(-22, reduced), yaw, scale(-4, reduced))
        writeJoint(brace.Neck, scale(-10, reduced), 0, 0)
        writeJoint(brace.LeftShoulder, scale(-20, reduced), scale(-30, reduced), scale(-12, reduced))
        writeJoint(brace.RightShoulder, scale(-20, reduced), scale(30, reduced), scale(12, reduced))
        writeJoint(surge.Root, scale(12, reduced), 0, 0)
        writeJoint(surge.Waist, scale(24, reduced), yaw, 0)
        writeJoint(surge.Neck, scale(34, reduced), 0, 0)
        writeJoint(surge.LeftShoulder, scale(164, reduced), scale(26, reduced), scale(-16, reduced))
        writeJoint(surge.RightShoulder, scale(164, reduced), scale(-26, reduced), scale(16, reduced))
        writeJoint(settle.Root, scale(4, reduced), 0, 0)
        writeJoint(settle.Waist, scale(12, reduced), yaw * 0.3, 0)
        writeJoint(settle.Neck, scale(12, reduced), 0, 0)
        writeJoint(settle.LeftShoulder, scale(54, reduced), scale(18, reduced), scale(-8, reduced))
        writeJoint(settle.RightShoulder, scale(54, reduced), scale(-18, reduced), scale(8, reduced))
    elseif slot == 3 then
        -- Floor 75: look back down the climb, then whip forward into a skyward thrust.
        writeJoint(brace.Root, scale(-13, reduced), scale(10, reduced) + yaw * 0.2, scale(10, reduced))
        writeJoint(brace.Waist, scale(-20, reduced), scale(28, reduced) + yaw, scale(12, reduced))
        writeJoint(brace.Neck, scale(-6, reduced), scale(22, reduced), scale(-6, reduced))
        writeJoint(brace.LeftShoulder, scale(-12, reduced), scale(16, reduced), scale(-14, reduced))
        writeJoint(brace.RightShoulder, scale(-10, reduced), scale(8, reduced), scale(10, reduced))
        writeJoint(surge.Root, scale(8, reduced), scale(-8, reduced), scale(-8, reduced))
        writeJoint(surge.Waist, scale(18, reduced), scale(-32, reduced) + yaw, scale(-10, reduced))
        writeJoint(surge.Neck, scale(30, reduced), scale(-16, reduced), scale(6, reduced))
        writeJoint(surge.LeftShoulder, scale(78, reduced), scale(36, reduced), scale(-20, reduced))
        writeJoint(surge.RightShoulder, scale(160, reduced), scale(-22, reduced), scale(12, reduced))
        writeJoint(settle.Root, scale(2, reduced), 0, scale(-2, reduced))
        writeJoint(settle.Waist, scale(9, reduced), scale(-8, reduced) + yaw * 0.35, 0)
        writeJoint(settle.Neck, scale(8, reduced), scale(-4, reduced), 0)
        writeJoint(settle.LeftShoulder, scale(32, reduced), scale(8, reduced), scale(-6, reduced))
        writeJoint(settle.RightShoulder, scale(44, reduced), scale(-6, reduced), scale(6, reduced))
    else
        -- Floor 100: summit. Deepest drop, both arms explode into a high V, proud settle.
        writeJoint(brace.Root, scale(-18, reduced), yaw * 0.2, 0)
        writeJoint(brace.Waist, scale(-30, reduced), yaw, 0)
        writeJoint(brace.Neck, scale(-16, reduced), 0, 0)
        writeJoint(brace.LeftShoulder, scale(-22, reduced), scale(-34, reduced), scale(-14, reduced))
        writeJoint(brace.RightShoulder, scale(-22, reduced), scale(34, reduced), scale(14, reduced))
        writeJoint(surge.Root, scale(14, reduced), 0, 0)
        writeJoint(surge.Waist, scale(26, reduced), yaw, 0)
        writeJoint(surge.Neck, scale(36, reduced), 0, 0)
        writeJoint(surge.LeftShoulder, scale(176, reduced), scale(22, reduced), scale(-18, reduced))
        writeJoint(surge.RightShoulder, scale(176, reduced), scale(-22, reduced), scale(18, reduced))
        writeJoint(settle.Root, scale(-6, reduced), 0, 0)
        writeJoint(settle.Waist, scale(14, reduced), yaw * 0.25, 0)
        writeJoint(settle.Neck, scale(14, reduced), 0, 0)
        writeJoint(settle.LeftShoulder, scale(62, reduced), scale(16, reduced), scale(-10, reduced))
        writeJoint(settle.RightShoulder, scale(62, reduced), scale(-16, reduced), scale(10, reduced))
    end
end

local function cueDuration(cue: Cue): number
    if cue == "Victory" or cue == "Arise" then
        return PlayerClips.seconds(cue)
    end
    return if cue == "Checkpoint" then CHECKPOINT_SECONDS else FLOOR_SECONDS
end

local function braceSeconds(cue: Cue): number
    return if cue == "Checkpoint" then CHECKPOINT_BRACE else FLOOR_BRACE
end

local function surgeSeconds(cue: Cue): number
    return if cue == "Checkpoint" then CHECKPOINT_SURGE else FLOOR_SURGE
end

local function beatAt(cue: Cue, age: number): Beat
    if cue == "None" then
        return "None"
    end
    local brace = braceSeconds(cue)
    local surge = surgeSeconds(cue)
    if age < brace then
        return "Brace"
    elseif age < brace + surge then
        return "Surge"
    elseif age < cueDuration(cue) then
        return "Settle"
    end
    return "Hold"
end

local function sampleCue(state: State, reduced: boolean)
    local cue: Cue = state.cue
    if cue == "Floor" then
        writeFloorKeys(state, reduced)
    elseif cue == "Checkpoint" then
        writeCheckpointKeys(state, state.cueFloor, reduced)
    elseif cue == "Victory" or cue == "Arise" then
        PlayerClips.sample(state.cuePose, if reduced then "Calm" else cue, state.cueAge)
        return
    else
        clearJoints(state.cuePose)
        return
    end
    -- The old solver does not narrow state.cue after the branch above.
    local kind: Cue = if cue == "Checkpoint" then "Checkpoint" else "Floor"
    local age = state.cueAge
    local brace = braceSeconds(kind)
    local surge = surgeSeconds(kind)
    local settle = cueDuration(kind) - brace - surge
    if age <= 0 then
        clearJoints(state.cuePose)
    elseif age < brace then
        mixPose(state.cuePose, state.rest, state.bracePose, MotionMath.smooth(age / brace))
    elseif age < brace + surge then
        mixPose(state.cuePose, state.bracePose, state.surgePose, MotionMath.smooth((age - brace) / surge))
    elseif age < brace + surge + settle then
        mixPose(state.cuePose, state.surgePose, state.settlePose, MotionMath.smooth((age - brace - surge) / settle))
    else
        mixPose(state.cuePose, state.settlePose, state.settlePose, 1)
    end
end

-- Starts the matching sequence once per cleared floor. `endsRun` is true when the way leads home and not to a gate.
local function cueAdvance(state: State, floor: number, endsRun: boolean?)
    if type(floor) ~= "number" or floor ~= floor or floor < 1 then
        return
    end
    if state.playedFloor == floor then
        return
    end
    -- Remember the clear so a later living snapshot cannot replay it, but never pose a dead body.
    state.playedFloor = floor
    if state.dead then
        clearCue(state)
        return
    end
    state.cue = if isCheckpoint(floor) then "Checkpoint" elseif endsRun then "Victory" else "Floor"
    state.cueAge = 0
    state.cueSince = 0
    state.cueFloor = floor
    state.cueWeight = 1
end

-- The opening scene. The body is on its knees from the first frame. False when it cannot be shown now.
local function arise(state: State): boolean
    if state.dead or (state.phase ~= nil and state.phase ~= "Defeat") then
        return false
    end
    clearCue(state)
    state.cue = "Arise"
    state.cueWeight = 1
    return true
end

local function settle(state: State)
    if state.cue == "Arise" then
        state.cueEnds = true
    end
end

-- Reads a RunChanged snapshot. The flourish waits for Cleared / Conquest and never starts in Combat or Boss.
-- True the first time a run reports its defeat.
local function watchRun(state: State, update: any): boolean
    if type(update) ~= "table" or type(update.runId) ~= "string" or type(update.floor) ~= "number" then
        return false
    end
    if type(update.phase) ~= "string" or update.floor ~= update.floor then
        return false
    end
    local previousRun = state.runId
    if previousRun ~= nil and previousRun ~= update.runId then
        state.playedFloor = nil
        clearCue(state)
    end
    state.runId = update.runId
    state.floor = update.floor
    state.phase = update.phase
    if update.phase == "Combat" or update.phase == "Boss" then
        if state.cue ~= "None" then
            clearCue(state)
        end
        clearAttune(state)
        -- Up again: the next fall of this run is a new one.
        state.defeatedRun = nil
        return false
    end
    if update.phase == "Defeat" then
        -- Floor flourish never shares the body with defeat. Death itself is owned elsewhere.
        noteDead(state, true)
        local isNew = state.defeatedRun ~= update.runId
        state.defeatedRun = update.runId
        return isNew
    end
    if update.phase ~= "Cleared" and update.phase ~= "Conquest" then
        return false
    end
    -- Same floor already played this clear, including a held settle. Repeated snapshots do not restart it.
    if state.playedFloor == update.floor then
        if state.dead then
            clearCue(state)
        end
        return false
    end
    cueAdvance(state, update.floor, update.returnsAt ~= nil)
    return false
end

local function applyCue(moved: { [string]: Joint }, cue: { [string]: Joint }, weight: number)
    if weight <= 0 then
        return
    end
    for name, joint in cue do
        local current = moved[name]
        if current then
            current.pitch += joint.pitch * weight
            current.yaw += joint.yaw * weight
            current.roll += joint.roll * weight
        end
    end
end

local function beatEnvelope(age: number, seconds: number): number
    if age >= seconds or age < 0 then
        return 0
    end
    local rise = seconds * 0.28
    if age < rise then
        return MotionMath.smooth(age / rise)
    end
    return 1 - MotionMath.smooth((age - rise) / (seconds - rise))
end

local function writeAttune(state: State, reduced: boolean)
    local pose = state.attunePose
    local power = state.attunePower
    if power == "Flame" then
        writeJoint(pose.Root, scale(-2, reduced), 0, 0)
        writeJoint(pose.Waist, scale(8, reduced), scale(-6, reduced), scale(3, reduced))
        writeJoint(pose.Neck, scale(6, reduced), scale(4, reduced), 0)
        writeJoint(pose.LeftShoulder, scale(10, reduced), scale(-14, reduced), scale(-6, reduced))
        writeJoint(pose.RightShoulder, scale(28, reduced), scale(10, reduced), scale(8, reduced))
    elseif power == "Lightning" then
        writeJoint(pose.Root, scale(3, reduced), scale(-4, reduced), scale(-4, reduced))
        writeJoint(pose.Waist, scale(4, reduced), scale(-14, reduced), scale(-6, reduced))
        writeJoint(pose.Neck, scale(-2, reduced), scale(10, reduced), scale(-3, reduced))
        writeJoint(pose.LeftShoulder, scale(6, reduced), scale(8, reduced), scale(-4, reduced))
        writeJoint(pose.RightShoulder, scale(36, reduced), scale(-16, reduced), scale(10, reduced))
    elseif power == "Frost" then
        writeJoint(pose.Root, scale(-5, reduced), 0, 0)
        writeJoint(pose.Waist, scale(-8, reduced), 0, 0)
        writeJoint(pose.Neck, scale(-4, reduced), 0, 0)
        writeJoint(pose.LeftShoulder, scale(16, reduced), scale(-18, reduced), scale(-10, reduced))
        writeJoint(pose.RightShoulder, scale(16, reduced), scale(18, reduced), scale(10, reduced))
    else
        clearJoints(pose)
    end
end

-- The second and third values are only there during a win: every joint of it, and how far the body sinks in parts of the
-- hip height. The five joints of the first value already have their share of it.
local function step(state: State, input: Input): ({ [string]: Joint }, { [string]: Joint }?, number)
    local deltaTime = input.deltaTime
    if input.dead == true then
        noteDead(state, true)
    end
    local moved = state.scratch
    if state.dead then
        clearCue(state)
        clearAttune(state)
        clearJoints(moved)
        return moved, nil, 0
    end

    state.hurtAge += deltaTime
    state.absorbAge += deltaTime
    state.flourishAge += deltaTime
    state.breakAge += deltaTime
    state.readyAge += deltaTime
    state.attuneAge += deltaTime
    state.idleTime += deltaTime
    state.stunTime += deltaTime
    local lean = -input.forward * (if input.forward > 0 then 7 else 4)
    state.pitch = MotionMath.approach(state.pitch, lean, LEAN_SPEED * deltaTime)
    state.roll = MotionMath.approach(state.roll, -input.side * 5, LEAN_SPEED * deltaTime)
    state.guard = MotionMath.approach(state.guard, if input.fighting then 1 else 0, deltaTime / GUARD_SECONDS)
    local dodging = input.dodge ~= nil
    local busy = dodging or input.busy == true
    state.block = MotionMath.approach(state.block, if input.blocking and not busy then 1 else 0, deltaTime / BLOCK_SECONDS)
    state.parry = MotionMath.approach(state.parry, if input.parrying and not busy then 1 else 0, deltaTime / PARRY_SECONDS)
    state.stun = MotionMath.approach(state.stun, if input.stunned then 1 else 0, deltaTime / STUN_BLEND)
    local dive = if input.dodge then -DIVE * math.sin(math.pi * math.clamp(input.dodge, 0, 1)) else 0
    state.dive = MotionMath.approach(state.dive, dive, DIVE_SPEED * deltaTime)
    local reducedScale = if input.reduced then 0.5 else 1
    -- A dodge or attack keeps its own pose; the hit still reads on the neck and root.
    local hitKeep = if busy then 0.35 else 1
    local jolt = MotionMath.jolt(state.hurtAge) * HURT * reducedScale * hitKeep
    local absorb = MotionMath.jolt(state.absorbAge) * ABSORB * reducedScale
    local flourish = MotionMath.jolt(state.flourishAge) * FLOURISH * reducedScale
    local broken = beatEnvelope(state.breakAge, BREAK_SECONDS) * reducedScale
    local ready = beatEnvelope(state.readyAge, READY_SECONDS) * reducedScale
    local attune = beatEnvelope(state.attuneAge, ATTUNE_SECONDS)
    local guard = MotionMath.smooth(state.guard)
    local block = MotionMath.smooth(state.block)
    local parry = MotionMath.smooth(state.parry)
    local stun = MotionMath.smooth(state.stun)
    local standing = math.abs(input.forward) < STAND_EPS and math.abs(input.side) < STAND_EPS
    local idleLive = standing
        and not busy
        and input.blocking ~= true
        and stun < 0.2
        and state.cue == "None"
        and attune <= 0
        and ready <= 0
        and broken <= 0
    local sway = if input.reduced then 0 else 1
    local breath = if idleLive then math.sin(state.idleTime / IDLE_BREATH * TAU) else 0
    local shift = if idleLive then math.sin(state.idleTime / IDLE_SHIFT * TAU) else 0
    local stunSway = if stun > 0 and not input.reduced then math.sin(state.stunTime / STUN_SWAY * TAU) else 0

    writeJoint(
        moved.Root,
        state.dive - jolt * 0.2 - absorb * 0.35 - 3 * block - 4 * broken - 2 * ready,
        flourish * 0.25,
        0
    )
    writeJoint(
        moved.Waist,
        state.pitch + jolt + absorb - BLOCK_BRACE * block - 3 * parry + breath * 1.5 * reducedScale
            - 10 * stun * reducedScale + 8 * broken - 3 * ready,
        -8 * guard - 12 * parry + flourish + stunSway * 7 * stun * reducedScale + 6 * broken,
        state.roll + shift * 1.2 * reducedScale * sway + stunSway * 4 * stun * reducedScale
    )
    -- The head stays level and keeps looking ahead. Neck is free of CombatPose Block and Parry, so absorb and
    -- the deflection still read while those holds own the arms.
    writeJoint(
        moved.Neck,
        -state.pitch * 0.6 - state.dive * 0.7 + jolt * 0.6 + absorb * 0.8 + 4 * block - breath * 0.7 * reducedScale
            - 8 * stun * reducedScale + 6 * broken - 2 * ready,
        8 * guard + 6 * parry - flourish * 0.7 + stunSway * 9 * stun * reducedScale - 5 * broken,
        -state.roll * 0.6 + stunSway * 5 * stun * reducedScale
    )
    writeJoint(
        moved.LeftShoulder,
        26 * guard + BLOCK_ARM * block + 18 * parry - absorb * 0.5 - jolt * 0.25 - 14 * stun * reducedScale
            - 8 * broken + 10 * ready,
        -8 * guard - 10 * parry - flourish * 0.4 - 6 * stun * reducedScale,
        0
    )
    writeJoint(
        moved.RightShoulder,
        20 * guard + (BLOCK_ARM + 4) * block + 8 * parry - absorb * 0.5 - jolt * 0.25 - 14 * stun * reducedScale
            - 8 * broken + 12 * ready,
        8 * guard + 4 * parry + flourish * 0.5 + 6 * stun * reducedScale,
        0
    )

    if input.fighting or state.cueEnds then
        clearAttune(state)
        if state.cue ~= "None" then
            state.cueWeight = MotionMath.approach(state.cueWeight, 0, deltaTime / CUE_FADE)
            if state.cueWeight <= 1e-4 then
                clearCue(state)
            end
        end
    elseif state.cue ~= "None" then
        state.cueSince += deltaTime
        local still = standing and input.airborne ~= true
        state.cueWeight = MotionMath.approach(state.cueWeight, if still then 1 else 0, deltaTime / CUE_FADE)
        if still then
            state.cueAge += deltaTime
        elseif state.cueWeight <= 1e-4 then
            if state.cueAge >= STARTED or state.cueSince > WAIT_SECONDS then
                clearCue(state)
            else
                state.cueAge = 0
            end
        end
    end

    if attune > 0 and not input.fighting then
        writeAttune(state, input.reduced)
        applyCue(moved, state.attunePose, attune)
    end

    if state.cue ~= "None" and state.cueWeight > 0 then
        sampleCue(state, input.reduced)
        applyCue(moved, state.cuePose, state.cueWeight)
        for name, joint in state.limbs do
            mixJoint(joint, state.rest[name], state.cuePose[name], state.cueWeight)
        end
        return moved, state.limbs, PlayerClips.plant(state.limbs)
    end
    return moved, nil, 0
end

local function cueKind(state: State): Cue
    return state.cue
end

local function cueBeat(state: State): Beat
    return beatAt(state.cue, state.cueAge)
end

return table.freeze({
    new = new,
    step = step,
    arise = arise,
    settle = settle,
    hurt = hurt,
    parried = parried,
    cueAdvance = cueAdvance,
    watchRun = watchRun,
    watchState = watchState,
    leaveRun = leaveRun,
    noteDead = noteDead,
    guardBreak = guardBreak,
    readyUp = readyUp,
    isCheckpoint = isCheckpoint,
    cueKind = cueKind,
    cueBeat = cueBeat,
    CHECKPOINT = CHECKPOINT,
    WAIT_SECONDS = WAIT_SECONDS,
    FLOOR_SECONDS = FLOOR_SECONDS,
    CHECKPOINT_SECONDS = CHECKPOINT_SECONDS,
    FLOOR_BRACE = FLOOR_BRACE,
    FLOOR_SURGE = FLOOR_SURGE,
    FLOOR_SETTLE = FLOOR_SETTLE,
    BREAK_SECONDS = BREAK_SECONDS,
    READY_SECONDS = READY_SECONDS,
    ATTUNE_SECONDS = ATTUNE_SECONDS,
})
