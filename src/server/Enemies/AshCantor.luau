--!strict
-- AshCantor behavior: keep range, warn, cast, recover, wait. Decides only, like HollowStalker. Nothing spawns it yet.
-- A bolt and a hymn ring live on after the cast, so they step on their own clock and a stagger does not remove them.
local FloorScaling = require("./FloorScaling")
local Tuning = require("./FutureTuning").AshCantor

export type Pose = { position: vector, facing: vector }
export type Bolt = { position: vector, direction: vector, speed: number, range: number }
export type TellId = "CantorBolt" | "CantorHymn" | "CantorRetreat"
export type PoseId = TellId | "Idle" | "CantorRecover" | "Stagger"
export type Body = {
    isPathClear: (from: vector, to: vector) -> boolean,
    chase: (enemyId: string, position: vector, speed: number) -> (),
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    lunge: (enemyId: string, direction: vector, distance: number, duration: number) -> (),
    pose: (enemyId: string, poseId: PoseId) -> (),
    -- Shows a bolt, or removes it when nil.
    bolt: (enemyId: string, bolt: Bolt?) -> (),
}
export type Senses = {
    body: Body,
    target: vector?,
    random: (min: number, max: number) -> number,
    canTell: (tellId: TellId) -> boolean,
    -- `center` is the middle of the hymn ring.
    tell: (enemyId: string, tellId: TellId, duration: number, center: vector?) -> (),
    hit: (enemyId: string, amount: number, canParry: boolean) -> (),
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

local function flatDirection(from: vector, to: vector, fallback: vector): vector
    local flat = vector.create(to.x - from.x, 0, to.z - from.z)
    return if vector.magnitude(flat) >= 1e-3 then vector.normalize(flat) else fallback
end

local function wait(cantor: Cantor, senses: Senses, now: number)
    cantor.phase = "Idle"
    cantor.phaseEndsAt = now + senses.random(Tuning.idle.min, Tuning.idle.max)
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

local function hunt(cantor: Cantor, senses: Senses, pose: Pose, now: number)
    local target, body = senses.target, senses.body
    local distance = if target then vector.magnitude(target - pose.position) else math.huge
    cantor.hunting = target ~= nil and (cantor.hunting or distance <= Tuning.aggroRange)
    if not target or not cantor.hunting then
        body.halt(cantor.id)
        return
    end

    cantor.aim = flatDirection(pose.position, target, cantor.aim)
    if distance > Tuning.maxRange then
        cantor.closing = true
    elseif distance <= Tuning.preferredRange then
        cantor.closing = false
    end
    if cantor.closing then
        cantor.spacingSince = nil
        body.chase(cantor.id, target, Tuning.moveSpeed)
        return
    end

    local retreat = Tuning.Retreat
    local meleeSince = cantor.meleeSince
    if meleeSince and now - meleeSince >= retreat.meleeTime
        and body.isPathClear(pose.position, pose.position - cantor.aim * retreat.distance)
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
        if now - since < Tuning.spacingTime and body.isPathClear(pose.position, back) then
            body.chase(cantor.id, back, Tuning.moveSpeed)
            return
        end
    end

    local canBolt = body.isPathClear(pose.position, target)
    local canHymn = cantor.lastCast ~= "CantorHymn"
    if not canBolt and not canHymn then
        body.chase(cantor.id, target, Tuning.moveSpeed)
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
        cantor.ring = target
        beginTell(cantor, senses, "Hymn", tellId, Tuning.Hymn.windup, now, target)
    else
        beginTell(cantor, senses, "Bolt", tellId, Tuning.Bolt.windup, now)
    end
end

local function advance(cantor: Cantor, senses: Senses, pose: Pose, now: number)
    local body = senses.body
    if cantor.phase == "Bolt" then
        local bolt = Tuning.Bolt
        cantor.bolt = { position = pose.position, direction = cantor.aim, left = bolt.range, steppedAt = now }
        body.bolt(cantor.id, { position = pose.position, direction = cantor.aim, speed = bolt.speed, range = bolt.range })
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

-- Moves the bolt and says whether it reached the player. Checks the whole path, so a slow frame cannot skip past.
local function boltHits(cantor: Cantor, senses: Senses, now: number): boolean
    local bolt = cantor.bolt
    if not bolt then
        return false
    end
    local length = math.min(Tuning.Bolt.speed * (now - bolt.steppedAt), bolt.left)
    local from, target = bolt.position, senses.target
    local to = from + bolt.direction * length
    bolt.position, bolt.steppedAt, bolt.left = to, now, bolt.left - length
    local reached = false
    if target then
        local along = math.clamp(vector.dot(target - from, bolt.direction), 0, length)
        reached = vector.magnitude(target - (from + bolt.direction * along)) <= Tuning.Bolt.hitRadius
    end
    if not senses.body.isPathClear(from, to) then
        reached = false
        bolt.left = 0
    end
    if reached or bolt.left <= 0 then
        cantor.bolt = nil
        senses.body.bolt(cantor.id, nil)
    end
    return reached
end

local function hymnHits(cantor: Cantor, target: vector?, now: number): boolean
    local ring, burstsAt = cantor.ring, cantor.burstsAt
    if not ring or not burstsAt or now < burstsAt then
        return false
    end
    cantor.ring, cantor.burstsAt = nil, nil
    return target ~= nil and vector.magnitude(target - ring) <= Tuning.Hymn.radius
end

-- Moves through at most one phase per step, so a stall can never skip a tell.
local function step(cantor: Cantor, senses: Senses, pose: Pose, now: number)
    local target = senses.target
    local inMelee = target ~= nil and vector.magnitude(target - pose.position) <= Tuning.Retreat.range
    cantor.meleeSince = if inMelee then cantor.meleeSince or now else nil
    -- The bolt leaves toward where the player is at release, so the hands follow them until then.
    if cantor.phase == "Bolt" and target then
        cantor.aim = flatDirection(pose.position, target, cantor.aim)
        senses.body.face(cantor.id, cantor.aim)
    end
    local hitByBolt = boltHits(cantor, senses, now)
    local hitByHymn = hymnHits(cantor, target, now)
    if now >= cantor.phaseEndsAt then
        advance(cantor, senses, pose, now)
    end
    -- Last, because a hit can end the encounter and remove this Cantor.
    if hitByBolt then
        senses.hit(cantor.id, cantor.boltDamage, true)
    end
    if hitByHymn then
        senses.hit(cantor.id, cantor.hymnDamage, false)
    end
end

local function maxHealth(floor: number): number
    return FloorScaling.health(Tuning.maxHealth, floor)
end

return table.freeze({ maxHealth = maxHealth, new = new, stagger = stagger, step = step })
