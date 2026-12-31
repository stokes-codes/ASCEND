--!strict
-- AshCantor behavior: keep range, warn, cast, recover, wait. Decides only, like HollowStalker.
-- A bolt and a hymn ring live on after the cast, so they step on their own clock and a stagger does not remove them.
local EnemyTuning = require("./Tuning")
local FloorScaling = require("./FloorScaling")
local Reach = require("./Reach")
local Tuning = require("./FutureTuning").AshCantor

export type Pose = { position: vector, facing: vector }
export type Bolt = { position: vector, direction: vector, speed: number, range: number }
export type TellId = "CantorBolt" | "CantorHymn" | "CantorRetreat"
export type PoseId = TellId | "Idle" | "CantorRecover" | "Stagger"
export type Body = {
    isPathClear: (from: vector, to: vector) -> boolean,
    -- Whether the way between two points stays on floor it can walk, with no drop. Leave it out where no floor has an edge.
    hasFloor: ((from: vector, to: vector) -> boolean)?,
    chase: (enemyId: string, position: vector, speed: number) -> (),
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    lunge: (enemyId: string, direction: vector, distance: number, duration: number) -> (),
    pose: (enemyId: string, poseId: PoseId) -> (),
    -- Shows a bolt, or removes it when nil.
    bolt: (enemyId: string, bolt: Bolt?) -> (),
    -- Shows a ring on the ground, or removes it when nil.
    ring: (enemyId: string, ring: Reach.Ring?) -> (),
    -- Shows an attack go off around a point. For the eye only.
    burst: (enemyId: string, center: vector, radius: number) -> (),
}
export type Senses = {
    body: Body,
    target: vector?,
    -- How the player walks, level. Without it nothing aims ahead.
    velocity: vector?,
    pressure: EnemyTuning.Pressure?,
    -- The player walked or acted in this encounter, so distance no longer matters.
    awake: boolean,
    random: (min: number, max: number) -> number,
    canTell: (tellId: TellId) -> boolean,
    -- `center` is the middle of the hymn ring.
    tell: (enemyId: string, tellId: TellId, duration: number, center: vector?) -> (),
    -- Teammates in the same room. An attack hits everybody who stands in it.
    who: any?,
    others: { Reach.Person }?,
    -- `who` is nil for the player it is after.
    hit: (enemyId: string, amount: number, canParry: boolean, who: any?) -> (),
}
type Phase = "Idle" | "Hunting" | "Bolt" | "Hymn" | "Retreat" | "Backstep" | "Recover" | "Staggered"
export type Cantor = {
    id: string,
    phase: Phase,
    phaseEndsAt: number,
    hunting: boolean,
    -- Walking in from beyond maxRange until it reaches preferredRange.
    closing: boolean,
    -- When it started making room, while it does.
    spacingSince: number?,
    meleeSince: number?,
    aim: vector,
    lastCast: TellId?,
    ring: vector?,
    burstsAt: number?,
    bolt: { position: vector, direction: vector, left: number, steppedAt: number }?,
    boltDamage: number,
    hymnDamage: number,
}

local function pressureOf(senses: Senses): EnemyTuning.Pressure
    return senses.pressure or EnemyTuning.calm
end

local function wait(cantor: Cantor, senses: Senses, now: number)
    cantor.phase = "Idle"
    local idle = pressureOf(senses).idle or Tuning.idle
    cantor.phaseEndsAt = now + senses.random(idle.min, idle.max)
    senses.body.pose(cantor.id, "Idle")
end

local function new(id: string, senses: Senses, now: number, floor: number): Cantor
    local cantor: Cantor = {
        id = id,
        phase = "Idle",
        phaseEndsAt = now,
        hunting = false,
        closing = false,
        spacingSince = nil,
        meleeSince = nil,
        aim = vector.create(0, 0, -1),
        lastCast = nil,
        ring = nil,
        burstsAt = nil,
        bolt = nil,
        boltDamage = FloorScaling.damage(Tuning.Bolt.damage, floor),
        hymnDamage = FloorScaling.damage(Tuning.Hymn.damage, floor),
    }
    wait(cantor, senses, now)
    return cantor
end

-- A ring whose warning has ended still bursts. One still being sung does not.
local function stagger(cantor: Cantor, body: Body, seconds: number, now: number): boolean
    body.halt(cantor.id)
    if cantor.phase == "Hymn" then
        cantor.ring = nil
        body.ring(cantor.id, nil)
    end
    cantor.phase = "Staggered"
    cantor.phaseEndsAt = now + seconds
    body.pose(cantor.id, "Stagger")
    return true
end

local function beginTell(cantor: Cantor, senses: Senses, phase: Phase, tellId: TellId, duration: number, now: number, center: vector?)
    senses.body.halt(cantor.id)
    senses.body.face(cantor.id, cantor.aim)
    cantor.spacingSince = nil
    cantor.phase = phase
    cantor.phaseEndsAt = now + duration
    senses.body.pose(cantor.id, tellId)
    senses.tell(cantor.id, tellId, duration, center)
end

local function isFloored(body: Body, from: vector, to: vector): boolean
    return body.hasFloor == nil or body.hasFloor(from, to)
end

local function hunt(cantor: Cantor, senses: Senses, pose: Pose, now: number)
    local target, body = senses.target, senses.body
    local distance = if target then vector.magnitude(target - pose.position) else math.huge
    cantor.hunting = target ~= nil and (cantor.hunting or senses.awake or distance <= Tuning.aggroRange)
    if not target or not cantor.hunting then
        body.halt(cantor.id)
        return
    end

    cantor.aim = Reach.flatDirection(pose.position, target, cantor.aim)
    if distance > Tuning.maxRange then
        cantor.closing = true
    elseif distance <= Tuning.preferredRange then
        cantor.closing = false
    end
    -- At an edge it holds its place and casts from there.
    local canAdvance = isFloored(body, pose.position, pose.position + cantor.aim * Tuning.edgeLook)
    if cantor.closing and canAdvance then
        cantor.spacingSince = nil
        body.chase(cantor.id, target, Tuning.moveSpeed)
        return
    end

    local retreat = Tuning.Retreat
    local meleeSince = cantor.meleeSince
    local behind = pose.position - cantor.aim * retreat.distance
    if meleeSince and now - meleeSince >= retreat.meleeTime
        and body.isPathClear(pose.position, behind) and isFloored(body, pose.position, behind)
    then
        if senses.canTell("CantorRetreat") then
            beginTell(cantor, senses, "Retreat", "CantorRetreat", retreat.windup, now)
        else
            body.halt(cantor.id)
        end
        return
    end

    -- Too near, but not in melee: make room for a moment first.
    if distance > retreat.range and distance < Tuning.minRange then
        local since = cantor.spacingSince or now
        cantor.spacingSince = since
        local back = pose.position - cantor.aim * (Tuning.preferredRange - distance)
        if now - since < Tuning.spacingTime and body.isPathClear(pose.position, back)
            and isFloored(body, pose.position, back)
        then
            body.chase(cantor.id, back, Tuning.moveSpeed)
            return
        end
    end

    local canBolt = distance <= Tuning.Bolt.range + Tuning.Bolt.hitRadius and body.isPathClear(pose.position, target)
    local canHymn = cantor.lastCast ~= "CantorHymn"
    if not canBolt and not canHymn then
        if canAdvance then
            body.chase(cantor.id, target, Tuning.moveSpeed)
        else
            body.halt(cantor.id)
        end
        return
    end
    local wantsHymn = canHymn and (not canBolt or senses.random(0, 1) < Tuning.hymnShare)
    local tellId: TellId = if wantsHymn then "CantorHymn" else "CantorBolt"
    if not senses.canTell(tellId) then
        body.halt(cantor.id)
        return
    end
    cantor.lastCast = tellId
    if wantsHymn then
        local hymn = Tuning.Hymn
        -- Ahead of a runner, but never so far that they are outside when it appears.
        local center = Reach.ahead(target, senses.velocity, Tuning.Hymn.lead, pressureOf(senses).lead)
        if not isFloored(body, target, center) then
            center = target
        end
        cantor.ring = center
        body.ring(cantor.id, { center = center, radius = hymn.radius, duration = hymn.windup + hymn.hold })
        beginTell(cantor, senses, "Hymn", tellId, Tuning.Hymn.windup, now, center)
    else
        beginTell(cantor, senses, "Bolt", tellId, Tuning.Bolt.windup, now)
    end
end

local function advance(cantor: Cantor, senses: Senses, pose: Pose, now: number)
    local body = senses.body
    if cantor.phase == "Bolt" then
        local bolt, target = Tuning.Bolt, senses.target
        -- Not `aim`, which is level: floors have daises and galleries, and a level bolt passes over the player.
        local meets = target
        if target then
            -- Twice, because a player who runs away also makes the flight longer.
            for _ = 1, 2 do
                local flight = vector.magnitude((meets or target) - pose.position) / bolt.speed
                meets = Reach.ahead(target, senses.velocity, flight, pressureOf(senses).lead)
            end
        end
        local offset = if meets then meets - pose.position else cantor.aim
        local direction = if vector.magnitude(offset) >= 1e-3 then vector.normalize(offset) else cantor.aim
        cantor.bolt = { position = pose.position, direction = direction, left = bolt.range, steppedAt = now }
        body.bolt(cantor.id, { position = pose.position, direction = direction, speed = bolt.speed, range = bolt.range })
    elseif cantor.phase == "Hymn" then
        cantor.burstsAt = now + Tuning.Hymn.hold
    elseif cantor.phase == "Retreat" then
        local retreat = Tuning.Retreat
        cantor.phase = "Backstep"
        cantor.phaseEndsAt = now + retreat.duration
        cantor.meleeSince = nil
        body.lunge(cantor.id, -cantor.aim, retreat.distance, retreat.duration)
        return
    elseif cantor.phase == "Backstep" then
        body.halt(cantor.id)
    elseif cantor.phase == "Recover" or cantor.phase == "Staggered" then
        wait(cantor, senses, now)
        return
    else
        cantor.phase = "Hunting"
        hunt(cantor, senses, pose, now)
        return
    end
    cantor.phase = "Recover"
    cantor.phaseEndsAt = now + Tuning.recover
    body.pose(cantor.id, "CantorRecover")
end

-- Moves the bolt and says whom it reached. It stops there.
local function boltHits(cantor: Cantor, senses: Senses, people: { Reach.Person }, now: number): { Reach.Person }
    local bolt = cantor.bolt
    local reached: { Reach.Person } = {}
    if not bolt then
        return reached
    end
    local length = math.min(Tuning.Bolt.speed * (now - bolt.steppedAt), bolt.left)
    local from = bolt.position
    local to = from + bolt.direction * length
    bolt.position, bolt.steppedAt, bolt.left = to, now, bolt.left - length
    if not senses.body.isPathClear(from, to) then
        bolt.left = 0
    else
        for _, one in people do
            if Reach.passes(from, to, one.position, Tuning.Bolt.hitRadius) then
                table.insert(reached, one)
            end
        end
    end
    if #reached > 0 or bolt.left <= 0 then
        cantor.bolt = nil
        senses.body.bolt(cantor.id, nil)
    end
    return reached
end

local function hymnHits(cantor: Cantor, senses: Senses, people: { Reach.Person }, now: number): { Reach.Person }
    local ring, burstsAt = cantor.ring, cantor.burstsAt
    local reached: { Reach.Person } = {}
    if not ring or not burstsAt or now < burstsAt then
        return reached
    end
    cantor.ring, cantor.burstsAt = nil, nil
    senses.body.ring(cantor.id, nil)
    senses.body.burst(cantor.id, ring, Tuning.Hymn.radius)
    for _, one in people do
        if vector.magnitude(one.position - ring) <= Tuning.Hymn.radius then
            table.insert(reached, one)
        end
    end
    return reached
end

-- Moves through at most one phase per step, so a stall can never skip a tell.
local function step(cantor: Cantor, senses: Senses, pose: Pose, now: number)
    local target = senses.target
    local inMelee = target ~= nil and vector.magnitude(target - pose.position) <= Tuning.Retreat.range
    cantor.meleeSince = if inMelee then cantor.meleeSince or now else nil
    -- The bolt leaves toward where the player is at release, so the hands follow them until then.
    if cantor.phase == "Bolt" and target then
        cantor.aim = Reach.flatDirection(pose.position, target, cantor.aim)
        senses.body.face(cantor.id, cantor.aim)
    end
    local people = Reach.everybody(senses)
    local hitByBolt = boltHits(cantor, senses, people, now)
    local hitByHymn = hymnHits(cantor, senses, people, now)
    if now >= cantor.phaseEndsAt then
        advance(cantor, senses, pose, now)
    end
    -- Last, because a hit can end the encounter and remove this Cantor.
    for _, one in hitByBolt do
        senses.hit(cantor.id, cantor.boltDamage, true, one.who)
    end
    for _, one in hitByHymn do
        senses.hit(cantor.id, cantor.hymnDamage, false, one.who)
    end
end

local function maxHealth(floor: number): number
    return FloorScaling.health(Tuning.maxHealth, floor)
end

return table.freeze({ maxHealth = maxHealth, new = new, stagger = stagger, step = step })
