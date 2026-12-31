--!strict
-- VaultWarden behavior: walk in, warn, slam or sweep, recover, and guard after being hit. Decides only, like
-- HollowStalker. An attack keeps the direction it had when its tell started.
local EnemyTuning = require("./Tuning")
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
    pressure: EnemyTuning.Pressure?,
    -- The player walked or acted in this encounter, so distance no longer matters.
    awake: boolean,
    random: (min: number, max: number) -> number,
    canTell: (tellId: TellId) -> boolean,
    tell: (enemyId: string, tellId: TellId, duration: number) -> (),
    -- Teammates in the same room. An attack hits everybody who stands in it.
    who: any?,
    others: { Reach.Person }?,
    -- `who` is nil for the player it is after.
    hit: (enemyId: string, amount: number, canParry: boolean, who: any?) -> (),
}
type Phase = "Idle" | "Hunting" | "Slam" | "Sweep" | "Raise" | "Guarding" | "Between" | "Recover"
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
    -- The next blow is the second of a chain.
    chained: boolean,
    slamDamage: number,
    sweepDamage: number,
}

local function pressureOf(senses: Senses): EnemyTuning.Pressure
    return senses.pressure or EnemyTuning.calm
end

local function wait(warden: Warden, senses: Senses, now: number)
    local idle = pressureOf(senses).idle or Tuning.idle
    warden.phase = "Idle"
    warden.phaseEndsAt = now + senses.random(idle.min, idle.max)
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
        chained = false,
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

local function chainsOn(senses: Senses, pose: Pose): boolean
    local chance, target = pressureOf(senses).chain, senses.target
    return chance > 0
        and target ~= nil
        and vector.magnitude(target - pose.position) <= Tuning.Slam.radius + EnemyTuning.chainReach
        and senses.random(0, 1) < chance
end

-- The other blow, right after the first.
local function strikeAgain(warden: Warden, senses: Senses, pose: Pose, now: number): boolean
    local target = senses.target
    local isSlam = warden.lastTell == "WardenSweep"
    local tellId: TellId = if isSlam then "WardenSlam" else "WardenSweep"
    if not target or not senses.canTell(tellId) then
        return false
    end
    warden.aim = Reach.flatDirection(pose.position, target, warden.aim)
    if isSlam then
        beginTell(warden, senses, "Slam", tellId, Tuning.Slam.windup, now)
    else
        beginTell(warden, senses, "Sweep", tellId, Tuning.Sweep.windup, now)
    end
    return true
end

local function advance(warden: Warden, senses: Senses, pose: Pose, now: number)
    if (warden.phase == "Slam" or warden.phase == "Sweep") and not warden.chained and chainsOn(senses, pose) then
        warden.chained = true
        warden.phase = "Between"
        warden.phaseEndsAt = now + EnemyTuning.chainGap
    elseif warden.phase == "Between" and strikeAgain(warden, senses, pose, now) then
        return
    elseif warden.phase == "Slam" or warden.phase == "Sweep" or warden.phase == "Between" then
        warden.chained = false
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
    local isDue = now >= warden.phaseEndsAt
    local hits: { Reach.Person } = {}
    local damage = if warden.phase == "Slam" then warden.slamDamage else warden.sweepDamage
    if isDue and (warden.phase == "Slam" or warden.phase == "Sweep") then
        for _, one in Reach.everybody(senses) do
            if
                if warden.phase == "Slam"
                    then vector.magnitude(one.position - pose.position) <= Tuning.Slam.radius
                    else HitShape.inArc(pose.position, warden.aim, one.position, Tuning.Sweep.reach, Tuning.Sweep.arcDegrees)
            then
                table.insert(hits, one)
            end
        end
    end
    if isDue and warden.phase == "Slam" then
        senses.body.burst(warden.id, pose.position, Tuning.Slam.radius)
    end
    if isDue then
        advance(warden, senses, pose, now)
    end
    -- Last, because a hit can end the encounter and remove this Warden.
    for _, one in hits do
        senses.hit(warden.id, damage, true, one.who)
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
