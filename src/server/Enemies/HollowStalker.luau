--!strict
-- HollowStalker behavior: hunt, tell, attack, recover, wait. Decides only; EnemyService owns health and waves.
-- An attack keeps the direction it had when its tell started, so the fan or line shown to the player stays true.
local HitShape = require("../Combat/HitShape")
local Reach = require("./Reach")
local StalkerPose = require("./StalkerPose")
local EnemyTuning = require("./Tuning")
local Tuning = EnemyTuning.HollowStalker

export type Pose = { position: vector, facing: vector }
export type Body = {
    getPose: (enemyId: string) -> Pose?,
    isPathClear: (from: vector, to: vector) -> boolean,
    -- Whether the ground goes on all the way. Without it there are no edges.
    hasFloor: ((from: vector, to: vector) -> boolean)?,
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
    -- How the player walks, level. Without it nothing aims ahead.
    velocity: vector?,
    pressure: EnemyTuning.Pressure?,
    -- The side this enemy swings out to: 1 or -1.
    sideOf: ((enemyId: string) -> number)?,
    -- The player walked or acted in this encounter, so distance no longer matters.
    awake: boolean,
    random: (min: number, max: number) -> number,
    -- False while another enemy started the same tell too recently.
    canTell: (tellId: TellId) -> boolean,
    tell: (enemyId: string, tellId: TellId, duration: number) -> (),
    -- Teammates in the same room. An attack hits everybody who stands in it.
    who: any?,
    others: { Reach.Person }?,
    -- `who` is nil for the player it is after.
    hit: (enemyId: string, amount: number, canParry: boolean, who: any?) -> (),
}
type Phase = "Idle" | "Hunting" | "Swipe" | "Lunge" | "Lunging" | "Between" | "Recover" | "Staggered"
export type Stalker = {
    id: string,
    phase: Phase,
    phaseEndsAt: number,
    hunting: boolean,
    aim: vector,
    lungeReadyAt: number,
    -- The next swipe is the second of a chain.
    chained: boolean,
    -- Where it walks to swing out, looked up again after `routeUntil`.
    route: vector?,
    routeUntil: number,
    -- Where the lunge was on the last step, until it hits.
    sweepFrom: vector?,
    lungeMet: { [any]: boolean },
}

local ROUTE_SECONDS = 0.25

local function pressureOf(senses: Senses): EnemyTuning.Pressure
    return senses.pressure or EnemyTuning.calm
end

local function waitBeforeTell(stalker: Stalker, senses: Senses, now: number)
    local idle = pressureOf(senses).idle or Tuning.idle
    stalker.phase = "Idle"
    stalker.phaseEndsAt = now + senses.random(idle.min, idle.max)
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
        chained = false,
        route = nil,
        routeUntil = -math.huge,
        sweepFrom = nil,
        lungeMet = {},
    }
    waitBeforeTell(stalker, senses, now)
    return stalker
end

local function stagger(stalker: Stalker, body: Body, seconds: number, now: number)
    body.halt(stalker.id)
    stalker.phase = "Staggered"
    stalker.chained = false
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
    local lunge = Tuning.Lunge
    local warning = pressureOf(senses).warning or 1
    local aimed = if isLunge
        then Reach.ahead(target, senses.velocity, lunge.windup * warning + lunge.duration / 2, pressureOf(senses).lead)
        else target
    local offset = aimed - pose.position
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
        stalker.lungeReadyAt = now + (pressureOf(senses).lungeCooldown or lunge.cooldown)
        beginTell(stalker, senses, "Lunge", "StalkerLunge", lunge.windup * warning, now)
    else
        beginTell(stalker, senses, "Swipe", "StalkerSwipe", Tuning.Swipe.windup * warning, now)
    end
end

-- Swings out to its own side on the way in, so two Stalkers do not both stand in front of the player.
local function routeTo(stalker: Stalker, senses: Senses, pose: Pose, target: vector, distance: number, now: number): vector
    local flank = pressureOf(senses).flank
    if flank == 0 or not senses.sideOf or distance <= EnemyTuning.flankFrom then
        return target
    elseif now >= stalker.routeUntil then
        local way = Reach.flatDirection(pose.position, target, stalker.aim)
        local width = math.min(distance * 0.8, EnemyTuning.flankWidth) * flank * senses.sideOf(stalker.id)
        local beside = target + vector.create(-way.z, 0, way.x) * width
        local hasFloor = senses.body.hasFloor
        local isOpen = senses.body.isPathClear(target, beside) and (not hasFloor or hasFloor(target, beside))
        stalker.route = if isOpen then beside else nil
        stalker.routeUntil = now + ROUTE_SECONDS
    end
    return stalker.route or target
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
        local speed = pressureOf(senses).stalkerSpeed or Tuning.moveSpeed
        senses.body.chase(stalker.id, routeTo(stalker, senses, pose, target, distance, now), speed)
    elseif senses.canTell(if canLunge then "StalkerLunge" else "StalkerSwipe") then
        beginAttack(stalker, senses, pose, target, canLunge, now)
    else
        senses.body.halt(stalker.id)
    end
end

-- Whether the lunge reached somebody since the last step. Checks the whole path, so a slow frame cannot
-- skip past them, and counts once per lunge.
local function lungeHits(stalker: Stalker, one: Reach.Person, from: vector, position: vector): boolean
    if stalker.lungeMet[one.who] or not Reach.passes(from, position, one.position, Tuning.Lunge.hitRadius) then
        return false
    end
    stalker.lungeMet[one.who] = true
    return true
end

local function swipeHits(stalker: Stalker, one: Reach.Person, position: vector): boolean
    local swipe = Tuning.Swipe
    return HitShape.inArc(position, stalker.aim, one.position, swipe.reach, swipe.arcDegrees)
end

-- Only while the player is still near enough for a second swipe to make sense.
local function chainsOn(senses: Senses, pose: Pose): boolean
    local chance, target = pressureOf(senses).chain, senses.target
    return chance > 0
        and target ~= nil
        and vector.magnitude(target - pose.position) <= Tuning.Swipe.reach + EnemyTuning.chainReach
        and senses.random(0, 1) < chance
end

local function advance(stalker: Stalker, senses: Senses, pose: Pose, now: number)
    if stalker.phase == "Swipe" and not stalker.chained and chainsOn(senses, pose) then
        -- The body keeps the end of the first swipe until the second warning.
        stalker.chained = true
        stalker.phase = "Between"
        stalker.phaseEndsAt = now + EnemyTuning.chainGap
    elseif stalker.phase == "Between" then
        local target = senses.target
        if target and senses.canTell("StalkerSwipe") then
            beginAttack(stalker, senses, pose, target, false, now)
        else
            stalker.chained = false
            beginTell(stalker, senses, "Recover", "StalkerRecover", Tuning.recover, now)
        end
    elseif stalker.phase == "Swipe" then
        stalker.chained = false
        beginTell(stalker, senses, "Recover", "StalkerRecover", Tuning.recover, now)
    elseif stalker.phase == "Lunge" then
        stalker.phase = "Lunging"
        stalker.phaseEndsAt = now + Tuning.Lunge.duration
        stalker.sweepFrom, stalker.lungeMet = pose.position, {}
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
    local hits: { Reach.Person } = {}
    local damage = if stalker.phase == "Lunging" then Tuning.Lunge.damage else Tuning.Swipe.damage
    local from = stalker.sweepFrom
    if (stalker.phase == "Lunging" and from) or (stalker.phase == "Swipe" and isDue) then
        for _, one in Reach.everybody(senses) do
            if if stalker.phase == "Swipe" then swipeHits(stalker, one, pose.position) else lungeHits(stalker, one, from :: vector, pose.position) then
                table.insert(hits, one)
            end
        end
    end
    if stalker.phase == "Lunging" and from then
        stalker.sweepFrom = pose.position
    end
    if isDue then
        advance(stalker, senses, pose, now)
    end
    -- Last, because a hit can end the encounter and remove this Stalker.
    for _, one in hits do
        senses.hit(stalker.id, damage, true, one.who)
    end
end

return table.freeze({ maxHealth = Tuning.maxHealth, new = new, stagger = stagger, step = step })
