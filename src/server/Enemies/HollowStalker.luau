--!strict
-- HollowStalker behavior: hunt, tell, attack, recover, wait. Decides only; EnemyService owns health and waves.
-- An attack keeps the direction it had when its tell started, so the fan or line shown to the player stays true.
local HitShape = require("../Combat/HitShape")
local StalkerPose = require("./StalkerPose")
local Tuning = require("./Tuning").HollowStalker

export type Pose = { position: vector, facing: vector }
export type Body = {
    getPose: (enemyId: string) -> Pose?,
    isPathClear: (from: vector, to: vector) -> boolean,
    -- Walk toward a point until told otherwise. Called every step while hunting.
    chase: (enemyId: string, position: vector, speed: number) -> (),
    -- Stops walking and any lunge in progress.
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    lunge: (enemyId: string, direction: vector, distance: number, duration: number) -> (),
    -- Held until the next pose.
    pose: (enemyId: string, poseId: StalkerPose.PoseId) -> (),
}
export type TellId = "StalkerSwipe" | "StalkerLunge" | "StalkerRecover"
export type Senses = {
    body: Body,
    -- nil when the encounter has no living player.
    target: vector?,
    -- The player walked or acted in this encounter, so distance no longer matters.
    awake: boolean,
    random: (min: number, max: number) -> number,
    -- False while another enemy started the same tell too recently.
    canTell: (tellId: TellId) -> boolean,
    tell: (enemyId: string, tellId: TellId, duration: number) -> (),
    hit: (enemyId: string, amount: number) -> (),
}
type Phase = "Idle" | "Hunting" | "Swipe" | "Lunge" | "Lunging" | "Recover" | "Staggered"
export type Stalker = {
    id: string,
    phase: Phase,
    phaseEndsAt: number,
    hunting: boolean,
    aim: vector,
    lungeReadyAt: number,
    -- Where the lunge was on the last step, until it hits.
    sweepFrom: vector?,
}

local function waitBeforeTell(stalker: Stalker, senses: Senses, now: number)
    stalker.phase = "Idle"
    stalker.phaseEndsAt = now + senses.random(Tuning.idle.min, Tuning.idle.max)
    senses.body.pose(stalker.id, "Idle")
end

local function new(id: string, senses: Senses, now: number): Stalker
    local stalker: Stalker = {
        id = id,
        phase = "Idle",
        phaseEndsAt = now,
        hunting = false,
        aim = vector.create(0, 0, -1),
        lungeReadyAt = -math.huge,
        sweepFrom = nil,
    }
    waitBeforeTell(stalker, senses, now)
    return stalker
end

local function stagger(stalker: Stalker, body: Body, seconds: number, now: number)
    body.halt(stalker.id)
    stalker.phase = "Staggered"
    stalker.phaseEndsAt = now + seconds
    body.pose(stalker.id, "Stagger")
end

local function beginTell(stalker: Stalker, senses: Senses, phase: Phase, tellId: TellId, duration: number, now: number)
    stalker.phase = phase
    stalker.phaseEndsAt = now + duration
    senses.body.pose(stalker.id, tellId)
    senses.tell(stalker.id, tellId, duration)
end

local function beginAttack(stalker: Stalker, senses: Senses, pose: Pose, target: vector, isLunge: boolean, now: number)
    local offset = target - pose.position
    local flat = vector.create(offset.x, 0, offset.z)
    if vector.magnitude(flat) < 1e-3 then
        flat = vector.create(pose.facing.x, 0, pose.facing.z)
    end
    -- Facing straight up or down has no horizontal direction. Keep the previous one.
    if vector.magnitude(flat) >= 1e-3 then
        stalker.aim = vector.normalize(flat)
    end
    senses.body.halt(stalker.id)
    senses.body.face(stalker.id, stalker.aim)
    if isLunge then
        stalker.lungeReadyAt = now + Tuning.Lunge.cooldown
        beginTell(stalker, senses, "Lunge", "StalkerLunge", Tuning.Lunge.windup, now)
    else
        beginTell(stalker, senses, "Swipe", "StalkerSwipe", Tuning.Swipe.windup, now)
    end
end

local function hunt(stalker: Stalker, senses: Senses, pose: Pose, now: number)
    local target = senses.target
    local distance = if target then vector.magnitude(target - pose.position) else math.huge
    stalker.hunting = target ~= nil and (stalker.hunting or senses.awake or distance <= Tuning.aggroRange)
    if not target or not stalker.hunting then
        senses.body.halt(stalker.id)
        return
    end

    local lunge = Tuning.Lunge
    local canSwipe = distance <= Tuning.Swipe.reach
    local canLunge = distance >= lunge.minRange
        and distance <= lunge.maxRange
        and now >= stalker.lungeReadyAt
        and senses.body.isPathClear(pose.position, target)
    if not canSwipe and not canLunge then
        senses.body.chase(stalker.id, target, Tuning.moveSpeed)
    elseif senses.canTell(if canLunge then "StalkerLunge" else "StalkerSwipe") then
        beginAttack(stalker, senses, pose, target, canLunge, now)
    else
        senses.body.halt(stalker.id)
    end
end

-- Whether the lunge reached the player since the last step. Checks the whole path, so a slow frame cannot
-- skip past them, and counts once per lunge.
local function lungeHits(stalker: Stalker, target: vector?, position: vector): boolean
    local from = stalker.sweepFrom
    if not from then
        return false
    end
    stalker.sweepFrom = position
    if not target then
        return false
    end
    local path = position - from
    local lengthSquared = vector.dot(path, path)
    local along = if lengthSquared > 0 then math.clamp(vector.dot(target - from, path) / lengthSquared, 0, 1) else 0
    if vector.magnitude(target - (from + path * along)) > Tuning.Lunge.hitRadius then
        return false
    end
    stalker.sweepFrom = nil
    return true
end

local function swipeHits(stalker: Stalker, target: vector?, position: vector): boolean
    local swipe = Tuning.Swipe
    return target ~= nil and HitShape.inArc(position, stalker.aim, target, swipe.reach, swipe.arcDegrees)
end

local function advance(stalker: Stalker, senses: Senses, pose: Pose, now: number)
    if stalker.phase == "Swipe" then
        beginTell(stalker, senses, "Recover", "StalkerRecover", Tuning.recover, now)
    elseif stalker.phase == "Lunge" then
        stalker.phase = "Lunging"
        stalker.phaseEndsAt = now + Tuning.Lunge.duration
        stalker.sweepFrom = pose.position
        senses.body.lunge(stalker.id, stalker.aim, Tuning.Lunge.distance, Tuning.Lunge.duration)
    elseif stalker.phase == "Lunging" then
        senses.body.halt(stalker.id)
        beginTell(stalker, senses, "Recover", "StalkerRecover", Tuning.recover, now)
    elseif stalker.phase == "Recover" or stalker.phase == "Staggered" then
        waitBeforeTell(stalker, senses, now)
    else
        stalker.phase = "Hunting"
        hunt(stalker, senses, pose, now)
    end
end

-- Moves through at most one phase per step, so a stall can never skip a tell.
local function step(stalker: Stalker, senses: Senses, pose: Pose, now: number)
    -- Hunting has no end time of its own, so it is due on every step.
    local isDue = now >= stalker.phaseEndsAt
    local damage: number? = nil
    if stalker.phase == "Lunging" and lungeHits(stalker, senses.target, pose.position) then
        damage = Tuning.Lunge.damage
    elseif stalker.phase == "Swipe" and isDue and swipeHits(stalker, senses.target, pose.position) then
        damage = Tuning.Swipe.damage
    end
    if isDue then
        advance(stalker, senses, pose, now)
    end
    -- Last, because a hit can end the encounter and remove this Stalker.
    if damage then
        senses.hit(stalker.id, damage)
    end
end

return table.freeze({ maxHealth = Tuning.maxHealth, new = new, stagger = stagger, step = step })
