--!strict
-- VaultWarden behavior: walk in, warn, slam or sweep, recover, and guard after being hit. Decides only, like
-- HollowStalker. An attack keeps the direction it had when its tell started.
local FloorScaling = require("./FloorScaling")
local HitShape = require("../Combat/HitShape")
local Reach = require("./Reach")
local Tuning = require("./FutureTuning").VaultWarden

export type Pose = { position: vector, facing: vector }
export type TellId = "WardenSlam" | "WardenSweep" | "WardenGuard"
export type PoseId = TellId | "Idle" | "WardenRecover"
export type Body = {
    chase: (enemyId: string, position: vector, speed: number) -> (),
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    pose: (enemyId: string, poseId: PoseId) -> (),
    -- Shows an attack go off around a point. For the eye only.
    burst: (enemyId: string, center: vector, radius: number) -> (),
}
export type Senses = {
    body: Body,
    target: vector?,
    -- The player walked or acted in this encounter, so distance no longer matters.
    awake: boolean,
    random: (min: number, max: number) -> number,
    canTell: (tellId: TellId) -> boolean,
    tell: (enemyId: string, tellId: TellId, duration: number) -> (),
    hit: (enemyId: string, amount: number, canParry: boolean) -> (),
}
type Phase = "Idle" | "Hunting" | "Slam" | "Sweep" | "Raise" | "Guarding" | "Recover"
export type Warden = {
    id: string,
    phase: Phase,
    phaseEndsAt: number,
    hunting: boolean,
    aim: vector,
    -- Hit since its last guard.
    pressured: boolean,
    guardReadyAt: number,
    lastTell: TellId?,
    slamDamage: number,
    sweepDamage: number,
}

local function wait(warden: Warden, senses: Senses, now: number)
    warden.phase = "Idle"
    warden.phaseEndsAt = now + senses.random(Tuning.idle.min, Tuning.idle.max)
    senses.body.pose(warden.id, "Idle")
end

local function new(id: string, senses: Senses, now: number, floor: number): Warden
    local warden: Warden = {
        id = id,
        phase = "Idle",
        phaseEndsAt = now,
        hunting = false,
        aim = vector.create(0, 0, -1),
        pressured = false,
        guardReadyAt = -math.huge,
        lastTell = nil,
        slamDamage = FloorScaling.damage(Tuning.Slam.damage, floor),
        sweepDamage = FloorScaling.damage(Tuning.Sweep.damage, floor),
    }
    wait(warden, senses, now)
    return warden
end

-- A Parry negates the hit but never staggers a Warden.
local function stagger(): boolean
    return false
end

-- Call when a player damages this Warden.
local function struck(warden: Warden)
    warden.pressured = true
end

-- The share of a hit that gets through, for an attacker standing at `from`.
local function damageTaken(warden: Warden, position: vector, from: vector): number
    if warden.phase ~= "Guarding" then
        return 1
    end
    local offset = from - position
    local isFront = offset.x * warden.aim.x + offset.z * warden.aim.z >= 0
    return if isFront then Tuning.Guard.damageMultiplier else 1
end

local function beginTell(warden: Warden, senses: Senses, phase: Phase, tellId: TellId, duration: number, now: number)
    senses.body.halt(warden.id)
    senses.body.face(warden.id, warden.aim)
    warden.phase = phase
    warden.phaseEndsAt = now + duration
    warden.lastTell = tellId
    senses.body.pose(warden.id, tellId)
    senses.tell(warden.id, tellId, duration)
end

local function hunt(warden: Warden, senses: Senses, pose: Pose, now: number)
    local target, body = senses.target, senses.body
    local distance = if target then vector.magnitude(target - pose.position) else math.huge
    warden.hunting = target ~= nil and (warden.hunting or senses.awake or distance <= Tuning.aggroRange)
    if not target or not warden.hunting then
        body.halt(warden.id)
        return
    end
    warden.aim = Reach.flatDirection(pose.position, target, warden.aim)

    if warden.pressured and now >= warden.guardReadyAt and warden.lastTell ~= "WardenGuard" and senses.canTell("WardenGuard") then
        warden.pressured = false
        warden.guardReadyAt = now + Tuning.Guard.cooldown
        beginTell(warden, senses, "Raise", "WardenGuard", Tuning.Guard.windup, now)
        return
    end
    -- Both attacks reach the player from here.
    if distance > Tuning.Sweep.reach then
        body.chase(warden.id, target, Tuning.moveSpeed)
        return
    end
    local isSlam = senses.random(0, 1) < Tuning.slamShare
    local tellId: TellId = if isSlam then "WardenSlam" else "WardenSweep"
    if not senses.canTell(tellId) then
        body.halt(warden.id)
    elseif isSlam then
        beginTell(warden, senses, "Slam", tellId, Tuning.Slam.windup, now)
    else
        beginTell(warden, senses, "Sweep", tellId, Tuning.Sweep.windup, now)
    end
end

local function advance(warden: Warden, senses: Senses, pose: Pose, now: number)
    if warden.phase == "Slam" or warden.phase == "Sweep" then
        warden.phase = "Recover"
        warden.phaseEndsAt = now + Tuning.recover
        senses.body.pose(warden.id, "WardenRecover")
    elseif warden.phase == "Raise" then
        -- Keeps the shield pose.
        warden.phase = "Guarding"
        warden.phaseEndsAt = now + Tuning.Guard.duration
    elseif warden.phase == "Guarding" or warden.phase == "Recover" then
        wait(warden, senses, now)
    else
        warden.phase = "Hunting"
        hunt(warden, senses, pose, now)
    end
end

-- Moves through at most one phase per step, so a stall can never skip a tell.
local function step(warden: Warden, senses: Senses, pose: Pose, now: number)
    local isDue, target = now >= warden.phaseEndsAt, senses.target
    local damage: number? = nil
    if isDue and target then
        if warden.phase == "Slam" and vector.magnitude(target - pose.position) <= Tuning.Slam.radius then
            damage = warden.slamDamage
        elseif warden.phase == "Sweep"
            and HitShape.inArc(pose.position, warden.aim, target, Tuning.Sweep.reach, Tuning.Sweep.arcDegrees)
        then
            damage = warden.sweepDamage
        end
    end
    if isDue and warden.phase == "Slam" then
        senses.body.burst(warden.id, pose.position, Tuning.Slam.radius)
    end
    if isDue then
        advance(warden, senses, pose, now)
    end
    -- Last, because a hit can end the encounter and remove this Warden.
    if damage then
        senses.hit(warden.id, damage, true)
    end
end

local function maxHealth(floor: number): number
    return FloorScaling.health(Tuning.maxHealth, floor)
end

return table.freeze({
    maxHealth = maxHealth,
    new = new,
    stagger = stagger,
    struck = struck,
    damageTaken = damageTaken,
    step = step,
})
