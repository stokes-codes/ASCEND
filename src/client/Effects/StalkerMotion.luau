--!strict
-- The whole movement of an enemy on this screen: its stance, its walk, its attacks, being hit, rising and falling.
-- Plain numbers, no Roblox instances. StalkerAnimator puts them on the body. EnemyClips says how each attack is acted out.
-- The server decides which attack it is and when it lands, and this keeps to that clock. It never moves the root, which
-- is what hits are measured from. A warning is never bent by a hit.
local BossClips = require("./BossClips")
local CrimsonClips = require("./CrimsonClips")
local DepthsClips = require("./DepthsClips")
local FallenClips = require("./FallenClips")
local ShatteredClips = require("./ShatteredClips")
local EnemyClips = require("./EnemyClips")
local MotionMath = require("./MotionMath")

local TAU = math.pi * 2
local CHANNELS, STANCES = EnemyClips.CHANNELS, EnemyClips.STANCES
local START_WALKING = 0.2
local RISE_SECONDS, RISE_DEPTH = 0.6, 3.4
local FLINCH = 16
local ALERT_SECONDS = 0.4
local ALERT_IN = 0.1
local HUNT_SPEED = 2
local STILL_WALK = 0.22
-- An attack that arrives without its length.
local USUAL_WINDUP = 0.8
-- One without a warning would divide by nothing. Same as in EnemyTells.
local SHORTEST_WINDUP = 0.05
local RECOVER = "Recover$"
-- No attack is still being recovered from this long after its blow.
local LONGEST_RECOVERY = 3
-- Seconds to flow from one kind of movement into the next.
local INTO_ATTACK, INTO_HOLD, INTO_STANCE = 0.16, 0.12, 0.3

export type Motion = EnemyClips.Pose
export type State = {
    kind: string,
    time: number, stride: number, walk: number, seed: number,
    pose: string, poseAge: number, attack: string, attackAge: number, label: string,
    -- What was shown when the movement last changed, and how far the flow away from it is.
    shown: Motion, from: Motion, blend: number, blendSeconds: number,
    flinchAge: number, alertAge: number, hunting: boolean,
    motion: Motion,
}
export type Input = {
    deltaTime: number, speed: number, pose: string, age: number, reduced: boolean,
    -- The last attack the server warned of, how long ago, and how long its warning lasts.
    attack: string?, attackAge: number?, attackSeconds: number?,
}

local function blank(): Motion
    local motion: Motion = { footfall = 0 }
    for _, channel in CHANNELS do
        motion[channel] = 0
    end
    return motion
end

local function new(seed: number, kind: string?): State
    local own = if kind and STANCES[kind] then kind else "HollowStalker"
    return {
        kind = own, time = seed * 1.3, stride = seed * 2.4, walk = 0, seed = seed,
        pose = "Idle", poseAge = 0, attack = "", attackAge = 0, label = "", shown = blank(), from = blank(), blend = 1, blendSeconds = 1,
        flinchAge = math.huge, alertAge = math.huge, hunting = false,
        motion = blank(),
    }
end

local function flinch(state: State)
    state.flinchAge = 0
end

-- A short snap that comes back every `every` seconds.
local function twitch(time: number, every: number): number
    local age = time % every
    return if age < 0.09 then age / 0.09 elseif age < 0.3 then 1 - MotionMath.smooth((age - 0.09) / 0.21) else 0
end

-- How an enemy stands (walk 0) and walks (walk 1), on top of its stance. `strideStuds` is one left and one right step.
type Gait = { speed: number, strideStuds: number, heavy: boolean, add: (motion: Motion, walk: number, state: State, sway: number) -> () }
local GAITS: { [string]: Gait } = {
    -- A feral, uneven run, nearly on all fours. Standing, its head snaps about.
    HollowStalker = { speed = 14, strideStuds = 9, heavy = false, add = function(motion, walk, state, sway)
        local swing, bounce = math.sin(state.stride) * walk, math.abs(math.cos(state.stride)) * walk
        local still, breath = 1 - walk, math.sin(state.time * TAU / 2.6)
        local snap = twitch(state.time, 2.3) * still * sway
        motion.pitch += breath * 2 * still - 22 * walk + 5 * math.sin(state.stride * 2) * walk
        motion.drop += 0.35 * walk + 0.06 * breath * still
        motion.rise += 0.4 * bounce * sway
        motion.roll += swing * 8 * sway
        motion.yaw += (swing * 16 + 3 * math.sin(state.time * 0.9) * still) * sway
        motion.head += 24 * walk + breath * 2 * still - 8 * snap
        motion.headYaw += -swing * 14 * sway + 26 * snap
        motion.headRoll += 18 * snap
        motion.leftArm += 40 * walk - swing * 46 + breath * 3 * still
        motion.rightArm += 40 * walk + swing * 52 - breath * 3 * still
        motion.leftSpread += 8 * walk + breath * 4 * still
        motion.rightSpread += 8 * walk + breath * 4 * still
        motion.leftLeg += swing * 48 - 10 * walk
        motion.rightLeg += -swing * 40 + 8 * walk
        motion.dim += still * 0.15 * (1 + breath)
    end },
    -- It floats. Legs and arms trail behind.
    AshCantor = { speed = 11, strideStuds = 11, heavy = false, add = function(motion, walk, state, sway)
        local bob, slow = math.sin(state.time * TAU / 2.8), math.sin(state.time * TAU / 4.7)
        motion.rise += 0.14 * bob + 0.2 * walk
        motion.pitch += 2 * slow - 16 * walk
        motion.roll += (3 * slow + 3 * bob * walk) * sway
        motion.yaw += 5 * slow * sway
        motion.head += 3 * bob + 14 * walk
        motion.headRoll += 9 * math.sin(state.time * TAU / 6.1) * sway
        motion.leftArm += 5 * bob - 74 * walk
        motion.rightArm += 5 * bob - 80 * walk
        motion.leftSpread += 3 * slow + 34 * walk
        motion.rightSpread += 3 * slow + 34 * walk
        motion.leftLeg += 3 * bob - 16 * walk + 4 * math.sin(state.stride) * walk
        motion.rightLeg += 3 * slow - 18 * walk - 4 * math.sin(state.stride) * walk
        motion.dim += (1 - walk) * 0.12 * (1 + bob)
    end },
    -- Every step is a shift of weight, and the shield stays in front.
    VaultWarden = { speed = 7.5, strideStuds = 7.6, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath = math.sin(state.time * TAU / 3.8)
        -- Sinks as a foot lands.
        local stomp = math.abs(math.sin(state.stride)) ^ 6 * walk
        motion.pitch += breath * 1.6 * still - 6 * walk - 4 * stomp
        motion.roll += -swing * 9 * sway
        motion.yaw += swing * 9 * sway
        motion.side += -swing * 0.22 * sway
        motion.drop += 0.05 * breath * still + 0.2 * stomp
        motion.headYaw += -swing * 7 * sway
        motion.headRoll += swing * 5 * sway
        motion.leftArm += breath * 2 * still + 4 * swing
        motion.rightArm += breath * 2 * still + 26 * swing - 4 * walk
        motion.leftLeg += swing * 30 - 9 * walk
        motion.rightLeg += -swing * 30 + 9 * walk
        motion.dim += still * 0.12 * (1 + breath)
    end },
    -- Long, even, unhurried. Only the legs and the bar move.
    HollowSentinel = { speed = 7.5, strideStuds = 8.6, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath = math.sin(state.time * TAU / 4.6)
        motion.pitch += breath * 1.2 * still - 7 * walk
        motion.roll += -swing * 2 * sway
        motion.yaw += swing * 6 * sway - 8 * walk
        motion.drop += 0.03 * breath * still
        motion.head += 4 * walk
        motion.headYaw += -swing * 5 * sway + 7 * walk
        motion.leftArm += breath * 2 * still - swing * 18
        motion.rightArm += breath * 2 * still + swing * 9 - 16 * walk
        motion.rightSpread += 6 * walk
        motion.leftLeg += swing * 32 + 7 * walk
        motion.rightLeg += -swing * 32 - 7 * walk
        motion.wrist += -6 * walk + 4 * swing
        motion.dim += still * 0.1 * (1 + breath)
    end },
    -- Waddles from foot to foot like something that learned to walk a moment ago.
    SentinelShardling = { speed = 22, strideStuds = 11, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local hop, breath = math.abs(math.cos(state.stride)) * walk, math.sin(state.time * TAU / 1.9)
        motion.pitch += breath * 1.5 * still - 6 * walk
        motion.roll += -swing * 13 * sway
        motion.yaw += swing * 9 * sway
        motion.rise += 0.35 * hop * sway
        motion.drop += 0.04 * breath * still
        motion.headRoll += swing * 12 * sway + 8 * math.sin(state.time * 1.7) * still * sway
        motion.leftArm += breath * 3 * still + swing * 14
        motion.rightArm += breath * 3 * still - swing * 14
        motion.leftSpread += 14 * hop
        motion.rightSpread += 14 * hop
        motion.leftLeg += swing * 40
        motion.rightLeg += -swing * 40
        motion.dim += still * 0.15 * (1 + breath)
    end },
}
for _, realm in { DepthsClips, CrimsonClips, ShatteredClips, FallenClips, BossClips } :: { any } do
    for name, gait in realm.GAITS do
        GAITS[name] = gait :: any
    end
end

-- Stationary into a hunt: one crouch and head-snap. Coming out of the floor is not one.
local function watchHunt(state: State, input: Input, wasWalk: number)
    local idle = state.pose == "Idle"
    local huntingNow = idle and input.speed >= HUNT_SPEED
    if huntingNow and not state.hunting and wasWalk < STILL_WALK and input.age >= RISE_SECONDS then
        state.alertAge = 0
    end
    if huntingNow then
        state.hunting = true
    elseif not idle or input.speed < 0.6 then
        state.hunting = false
    end
    state.alertAge += input.deltaTime
end

local function addAlert(state: State, motion: Motion, scale: number)
    local age = state.alertAge
    if age >= ALERT_SECONDS then
        return
    end
    local live = (if age < ALERT_IN then MotionMath.smooth(age / ALERT_IN)
        else 1 - MotionMath.smooth((age - ALERT_IN) / (ALERT_SECONDS - ALERT_IN))) * scale
    motion.pitch += 12 * live
    motion.drop += 0.3 * live
    motion.head += 12 * live
    motion.leftSpread += 24 * live
    motion.rightSpread += 24 * live
end

local function step(state: State, input: Input): Motion
    local deltaTime, motion = input.deltaTime, state.motion
    local gait, stance = GAITS[state.kind], STANCES[state.kind]
    if input.pose ~= state.pose then
        state.pose, state.poseAge = input.pose, 0
        if EnemyClips.get(input.pose) then
            state.attack, state.attackAge = input.pose, 0
        elseif string.find(input.pose, RECOVER) == nil or state.attackAge > LONGEST_RECOVERY + USUAL_WINDUP then
            state.attack = ""
        end
    end
    if string.find(state.pose, RECOVER) then
        -- This screen may have missed the warning: then the server's word counts, never an attack of earlier. The word can
        -- come some frames after the pose.
        local named, age = input.attack, input.attackAge
        if named and age and named ~= state.attack and EnemyClips.get(named)
            and age < (input.attackSeconds or USUAL_WINDUP) + LONGEST_RECOVERY then
            state.attack, state.attackAge = named, age
        end
    end
    state.poseAge += deltaTime
    state.attackAge += deltaTime
    state.time += deltaTime
    state.flinchAge += deltaTime

    local pose = state.pose
    local isWarning = EnemyClips.get(pose) ~= nil
    local held = EnemyClips.HELD[pose]
    local enters = EnemyClips.ENTRANCES[pose] ~= nil
    -- The recover after an attack is the rest of that attack.
    local isAttack = not held and not enters and (isWarning or (string.find(pose, RECOVER) ~= nil and state.attack ~= ""))
    local isLoose = not held and not enters and not isAttack

    local wasWalk = state.walk
    state.walk = MotionMath.approach(state.walk, if isLoose then math.min(input.speed / gait.speed, 1) else 0, deltaTime / START_WALKING)
    local wasPlanted = math.cos(state.stride)
    if isLoose then
        state.stride += input.speed * deltaTime / gait.strideStuds * TAU
    end
    watchHunt(state, input, wasWalk)
    -- A foot lands each time the legs are the furthest apart.
    motion.footfall = if gait.heavy and state.walk > 0.5 and wasPlanted * math.cos(state.stride) < 0 then 1 else 0

    local label = if held or enters then pose elseif isAttack then state.attack else "Loose"
    if label ~= state.label or (isWarning and state.poseAge <= deltaTime) then
        for _, channel in CHANNELS do
            state.from[channel] = state.shown[channel]
        end
        -- The first frame of all has nothing to flow from.
        state.blend = if state.label == "" then 1 else 0
        state.blendSeconds = if held then INTO_HOLD elseif isAttack then INTO_ATTACK else INTO_STANCE
        state.label = label
    end
    state.blend = math.min(state.blend + deltaTime / state.blendSeconds, 1)

    local sway = if input.reduced then 0 else 1
    local shake = 0
    if isAttack then
        -- The server's clock, so the blow falls when the hit does.
        local isKnown = input.attack == state.attack and input.attackAge ~= nil
        local age = if isKnown then input.attackAge :: number else state.attackAge
        local seconds = math.max(if isKnown then input.attackSeconds or USUAL_WINDUP else USUAL_WINDUP, SHORTEST_WINDUP)
        if not isKnown and not isWarning then
            age = seconds + state.poseAge
        end
        EnemyClips.sample(motion, state.attack, stance, age, seconds)
        local clip = EnemyClips.get(state.attack) :: EnemyClips.Clip
        local part = age / seconds
        if part < 1 then
            shake = clip.shake * part * part * sway
        end
    elseif enters then
        -- By the server's clock, so it stands when the server lets it fight.
        EnemyClips.enter(motion, pose, stance, input.age)
    elseif held then
        EnemyClips.write(motion, held, held, stance, 1)
        if pose == "Stagger" then
            local age = state.poseAge
            motion.roll += (12 * math.exp(-7 * age) * math.sin(age * TAU * 3.5) + 0.9 * math.sin(age * 5)) * sway
        else
            motion.pitch += 1.5 * math.sin(state.time * 4) * sway
        end
    else
        EnemyClips.write(motion, stance, stance, stance, 1)
        gait.add(motion, MotionMath.smooth(state.walk), state, sway)
    end
    local mixed = MotionMath.smooth(state.blend)
    if mixed < 1 then
        for _, channel in CHANNELS do
            motion[channel] = MotionMath.mix(state.from[channel], motion[channel], mixed)
        end
    end
    for _, channel in CHANNELS do
        state.shown[channel] = motion[channel]
    end

    -- Everything below rides on top and is gone by itself, so it is not part of what the next movement flows from.
    motion.pitch += shake * math.sin(state.time * 61)
    motion.roll += shake * 0.7 * math.sin(state.time * 73 + 1)
    motion.rightArm += shake * math.sin(state.time * 67 + 2)
    motion.leftArm += shake * math.sin(state.time * 59 + 3)
    if isLoose then
        addAlert(state, motion, if input.reduced then 0.5 else 1)
    end
    if not isWarning and not enters then
        motion.pitch += FLINCH * MotionMath.jolt(state.flinchAge) * (if input.reduced then 0.5 else 1)
        if input.age < RISE_SECONDS then
            local left = 1 - MotionMath.smooth(input.age / RISE_SECONDS)
            motion.rise -= RISE_DEPTH * left
            motion.pitch -= 25 * left
        end
    end
    return motion
end

local fallen = blank()

-- A dead enemy folds forward, from however it stood. `progress` runs from 0 to 1 over the server's fade.
local function collapse(progress: number): Motion
    local part = math.clamp(progress, 0, 1) ^ 2
    fallen.pitch = -70 * part
    fallen.drop = 1.5 * part
    fallen.head = -20 * part
    fallen.leftArm = 40 * part
    fallen.rightArm = 40 * part
    return fallen
end

return table.freeze({ CHANNELS = CHANNELS, new = new, step = step, flinch = flinch, collapse = collapse })
