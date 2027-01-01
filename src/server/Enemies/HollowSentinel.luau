--!strict
-- HollowSentinel behavior: it gets up, then three phases by health, a kneel between them, and one warned attack at a
-- time. Decides only, like HollowStalker. An attack keeps the direction it had when its tell started.
local HitShape = require("../Combat/HitShape")
local Reach = require("./Reach")
local Tuning = require("./FutureTuning").HollowSentinel

export type Pose = { position: vector, facing: vector }
export type AttackId = "SentinelCleave" | "SentinelPulse" | "SentinelGlyph" | "SentinelRush"
export type TellId = AttackId | "SentinelRecover"
export type PoseId = TellId | "Idle" | "SentinelRise" | "SentinelKneel" | "SentinelDown"
export type Body = {
    isPathClear: (from: vector, to: vector) -> boolean,
    chase: (enemyId: string, position: vector, speed: number) -> (),
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    lunge: (enemyId: string, direction: vector, distance: number, duration: number) -> (),
    pose: (enemyId: string, poseId: PoseId) -> (),
    -- Shows a ring on the ground, or removes it when nil.
    ring: (enemyId: string, ring: Reach.Ring?) -> (),
    -- Shows an attack go off around a point. For the eye only.
    burst: (enemyId: string, center: vector, radius: number) -> (),
    -- What only the screen needs: how near it is to the floor, and what it asks for.
    show: ((enemyId: string, name: string, value: any) -> ())?,
}
export type Senses = {
    body: Body,
    target: vector?,
    random: (min: number, max: number) -> number,
    canTell: (tellId: TellId, enemyId: string, landsIn: number) -> boolean,
    -- `center` is the middle of the glyph.
    tell: (enemyId: string, tellId: TellId, duration: number, center: vector?, landsIn: number?) -> (),
    -- Teammates in the same room. An attack hits everybody who stands in it.
    who: any?,
    others: { Reach.Person }?,
    -- `who` is nil for the player it is after.
    hit: (enemyId: string, amount: number, canParry: boolean, who: any?) -> (),
    -- Asks for helpers. They come up after their marks, and only as far as there is room for them.
    summon: (enemyId: string, archetypeId: string, count: number) -> (),
    -- How many of them live or are on their way, and how many players it stands against.
    helpersOf: ((enemyId: string) -> number)?,
    strengthOf: ((enemyId: string) -> number)?,
}
-- While it gets up it turns only for a player who is somewhere else entirely, as after coming through the gate.
local TURNS_BELOW = 0.5
-- Two parries count as one when they are nearer than this, and every tenth of its health counts like one.
local PARRY_SPACE, BLOWS = 0.4, 10
-- Helpers need this long to be there at all.
local HELPERS_COME = 1.5

type Stage = "Rising" | "Waiting" | "Hunting" | "Warning" | "Rushing" | "Recover" | "Kneel" | "Down"
export type Sentinel = {
    id: string,
    -- 1 to 3. `duePhase` is the phase its health calls for, reached one kneel at a time.
    phase: number,
    duePhase: number,
    stage: Stage,
    stageEndsAt: number,
    attack: AttackId?,
    aim: vector,
    glyph: vector?,
    burstsAt: number?,
    -- Where the rush was on the last step, and whom it already hit.
    sweepFrom: vector?,
    rushMet: { [any]: boolean },
    -- As in Fighter: counted in parries.
    poise: number, poiseShown: number, poiseAt: number, share: number,
    shieldedUntil: number?,
}

local function new(id: string, senses: Senses, now: number): Sentinel
    senses.body.pose(id, "SentinelRise")
    return {
        id = id,
        phase = 1,
        duePhase = 1,
        stage = "Rising",
        stageEndsAt = now + Tuning.rise,
        attack = nil,
        aim = vector.create(0, 0, -1),
        glyph = nil,
        burstsAt = nil,
        sweepFrom = nil,
        rushMet = {},
        poise = 0, poiseShown = -1, poiseAt = now, share = 1,
        shieldedUntil = nil,
    }
end

local function stands(sentinel: Sentinel): boolean
    return sentinel.stage ~= "Rising" and sentinel.stage ~= "Kneel" and sentinel.stage ~= "Down" and sentinel.duePhase <= sentinel.phase
end

local function show(sentinel: Sentinel, senses: Senses, name: string, value: any)
    if senses.body.show then
        senses.body.show(sentinel.id, name, value)
    end
end

-- Call after every hit it takes. A phase never goes back down.
local function setHealth(sentinel: Sentinel, health: number)
    local share = health / Tuning.maxHealth
    local phase = if share <= Tuning.phaseAt[2] then 3 elseif share <= Tuning.phaseAt[1] then 2 else 1
    sentinel.duePhase = math.max(sentinel.duePhase, phase)
    -- One blow never counts for more than a parry.
    if stands(sentinel) then
        sentinel.poise += math.clamp((sentinel.share - share) * BLOWS, 0, 1)
    end
    sentinel.share = share
end

local function phase(sentinel: Sentinel): number
    return sentinel.phase
end

-- The share of a hit that gets through. It takes nothing while it gets up, nor from the moment a kneel is due until the
-- kneel ends. On the floor it takes more.
local function damageTaken(sentinel: Sentinel): number
    if sentinel.stage == "Down" and sentinel.duePhase <= sentinel.phase then
        return Tuning.downShare
    end
    return if sentinel.stage == "Rising" or sentinel.stage == "Kneel" or sentinel.duePhase > sentinel.phase then 0 else 1
end

-- One parry never stops it, but so many bring it down.
local function stagger(sentinel: Sentinel, _body: any, _seconds: number, now: number): boolean
    if stands(sentinel) and now >= sentinel.poiseAt then
        sentinel.poise += 1
        sentinel.poiseAt = now + PARRY_SPACE
    end
    return false
end

local function poiseNeeded(sentinel: Sentinel, senses: Senses): number
    return Tuning.poise * (if senses.strengthOf then senses.strengthOf(sentinel.id) else 1)
end

-- Stops whatever it did.
local function drop(sentinel: Sentinel, senses: Senses)
    senses.body.halt(sentinel.id)
    sentinel.attack = nil
    if sentinel.glyph then
        senses.body.ring(sentinel.id, nil)
    end
    sentinel.glyph, sentinel.burstsAt = nil, nil
    sentinel.sweepFrom = nil
end

local function fall(sentinel: Sentinel, senses: Senses, now: number)
    drop(sentinel, senses)
    sentinel.poise = 0
    show(sentinel, senses, "Poise", 0)
    sentinel.stage = "Down"
    sentinel.stageEndsAt = now + Tuning.down
    senses.body.pose(sentinel.id, "SentinelDown")
end

local function kneel(sentinel: Sentinel, senses: Senses, now: number)
    local body = senses.body
    drop(sentinel, senses)
    sentinel.phase += 1
    sentinel.stage = "Kneel"
    sentinel.stageEndsAt = now + Tuning.kneel
    sentinel.shieldedUntil = now + Tuning.shielded
    body.pose(sentinel.id, "SentinelKneel")
    senses.summon(sentinel.id, Tuning.Summon.kind, Tuning.Summon.count)
    show(sentinel, senses, "Trial", "Helpers")
end

-- Its shardlings hold it together: as long as they live it stays down there and nothing hurts it.
local function endKneel(sentinel: Sentinel, senses: Senses, now: number): boolean
    local till = sentinel.shieldedUntil
    if not till or not senses.helpersOf then
        return false
    end
    local isBroken = now >= till - Tuning.shielded + HELPERS_COME and senses.helpersOf(sentinel.id) == 0
    if not isBroken and now < till then
        return true
    end
    sentinel.shieldedUntil = nil
    show(sentinel, senses, "Trial", nil)
    if isBroken then
        fall(sentinel, senses, now)
    end
    return isBroken
end

-- Attacks that reach the player from here. The same one never comes twice in a row while there is another.
local function choices(sentinel: Sentinel, senses: Senses, position: vector, target: vector): { AttackId }
    local distance = vector.magnitude(target - position)
    local found: { AttackId } = {}
    if distance <= Tuning.Cleave.reach then
        table.insert(found, "SentinelCleave" :: AttackId)
    end
    if distance <= Tuning.Pulse.radius then
        table.insert(found, "SentinelPulse" :: AttackId)
    end
    if sentinel.phase >= 2 and distance <= Tuning.Glyph.range then
        table.insert(found, "SentinelGlyph" :: AttackId)
    end
    if sentinel.phase >= 3 and distance <= Tuning.Rush.distance and senses.body.isPathClear(position, target) then
        table.insert(found, "SentinelRush" :: AttackId)
    end
    local last = sentinel.attack
    local repeated = if last then table.find(found, last) else nil
    if repeated and #found > 1 then
        table.remove(found, repeated)
    end
    return found
end

local function windup(sentinel: Sentinel, attack: AttackId): number
    if attack == "SentinelCleave" then
        return Tuning.Cleave.windup[sentinel.phase]
    elseif attack == "SentinelPulse" then
        return Tuning.Pulse.windup
    elseif attack == "SentinelGlyph" then
        return Tuning.Glyph.windup
    end
    return Tuning.Rush.windup
end

-- From the start of the warning to the blow. A rush may hit anywhere on its way, so its middle counts.
local function landsIn(attack: AttackId, seconds: number): number
    if attack == "SentinelGlyph" then
        return seconds + Tuning.Glyph.hold
    elseif attack == "SentinelRush" then
        return seconds + Tuning.Rush.duration / 2
    end
    return seconds
end

local function hunt(sentinel: Sentinel, senses: Senses, pose: Pose, now: number)
    local target, body = senses.target, senses.body
    if not target then
        body.halt(sentinel.id)
        return
    end
    sentinel.aim = Reach.flatDirection(pose.position, target, sentinel.aim)
    local found = choices(sentinel, senses, pose.position, target)
    if #found == 0 then
        body.chase(sentinel.id, target, Tuning.moveSpeed)
        return
    end
    local attack: AttackId = found[math.min(math.floor(senses.random(0, 1) * #found) + 1, #found)] :: any
    body.halt(sentinel.id)
    local seconds = windup(sentinel, attack)
    local blowIn = landsIn(attack, seconds)
    if not senses.canTell(attack, sentinel.id, blowIn) then
        return
    end
    body.face(sentinel.id, sentinel.aim)
    sentinel.attack = attack
    sentinel.stage = "Warning"
    sentinel.stageEndsAt = now + seconds
    sentinel.glyph = if attack == "SentinelGlyph" then target else nil
    if attack == "SentinelGlyph" then
        body.ring(sentinel.id, { center = target, radius = Tuning.Glyph.radius, duration = seconds + Tuning.Glyph.hold })
    end
    body.pose(sentinel.id, attack)
    senses.tell(sentinel.id, attack, seconds, sentinel.glyph, blowIn)
end

local function recover(sentinel: Sentinel, senses: Senses, seconds: number, now: number)
    sentinel.stage = "Recover"
    sentinel.stageEndsAt = now + seconds
    senses.body.pose(sentinel.id, "SentinelRecover")
    senses.tell(sentinel.id, "SentinelRecover", seconds)
end

local function advance(sentinel: Sentinel, senses: Senses, pose: Pose, now: number)
    if sentinel.stage == "Rising" then
        sentinel.stage = "Waiting"
        sentinel.stageEndsAt = now + Tuning.firstWait
        senses.body.pose(sentinel.id, "Idle")
    elseif sentinel.stage == "Warning" and sentinel.attack == "SentinelRush" then
        sentinel.stage = "Rushing"
        sentinel.stageEndsAt = now + Tuning.Rush.duration
        sentinel.sweepFrom, sentinel.rushMet = pose.position, {}
        senses.body.lunge(sentinel.id, sentinel.aim, Tuning.Rush.distance, Tuning.Rush.duration)
    elseif sentinel.stage == "Warning" then
        if sentinel.attack == "SentinelGlyph" then
            sentinel.burstsAt = now + Tuning.Glyph.hold
        end
        recover(sentinel, senses, Tuning.recover[sentinel.phase], now)
    elseif sentinel.stage == "Rushing" then
        senses.body.halt(sentinel.id)
        sentinel.sweepFrom = nil
        recover(sentinel, senses, Tuning.Rush.recover, now)
    else
        if sentinel.stage ~= "Hunting" then
            sentinel.stage = "Hunting"
            senses.body.pose(sentinel.id, "Idle")
        end
        hunt(sentinel, senses, pose, now)
    end
end

local function strikeDamage(sentinel: Sentinel, target: vector, position: vector): number?
    local cleave, pulse = Tuning.Cleave, Tuning.Pulse
    if sentinel.attack == "SentinelCleave" then
        return if HitShape.inArc(position, sentinel.aim, target, cleave.reach, cleave.arcDegrees) then cleave.damage else nil
    elseif sentinel.attack == "SentinelPulse" then
        return if vector.magnitude(target - position) <= pulse.radius then pulse.damage else nil
    end
    return nil
end

-- Everybody that the rush went through since the last step. Each only once.
local function rushHits(sentinel: Sentinel, people: { Reach.Person }, position: vector, hits: { [any]: number? })
    local from = sentinel.sweepFrom
    if not from then
        return
    end
    sentinel.sweepFrom = position
    for _, one in people do
        if not sentinel.rushMet[one.who] and Reach.passes(from, position, one.position, Tuning.Rush.hitRadius) then
            sentinel.rushMet[one.who], hits[one.who] = true, Tuning.Rush.damage
        end
    end
end

-- The glyph, if it bursts now.
local function burstOf(sentinel: Sentinel, senses: Senses, now: number): vector?
    local glyph, burstsAt = sentinel.glyph, sentinel.burstsAt
    if not glyph or not burstsAt or now < burstsAt then
        return nil
    end
    sentinel.glyph, sentinel.burstsAt = nil, nil
    senses.body.ring(sentinel.id, nil)
    senses.body.burst(sentinel.id, glyph, Tuning.Glyph.radius)
    return glyph
end

local function lookUp(sentinel: Sentinel, senses: Senses, pose: Pose)
    if senses.target then
        local direction = Reach.flatDirection(pose.position, senses.target, sentinel.aim)
        if vector.dot(direction, pose.facing) < TURNS_BELOW then
            sentinel.aim = direction
            senses.body.face(sentinel.id, direction)
        end
    end
end

-- Moves through at most one stage per step, so a stall can never skip a tell.
local function step(sentinel: Sentinel, senses: Senses, pose: Pose, now: number)
    if sentinel.duePhase > sentinel.phase and sentinel.stage ~= "Kneel" then
        kneel(sentinel, senses, now)
        return
    elseif stands(sentinel) and sentinel.poise >= poiseNeeded(sentinel, senses) then
        fall(sentinel, senses, now)
        return
    end
    if sentinel.poise ~= sentinel.poiseShown then
        sentinel.poiseShown = sentinel.poise
        show(sentinel, senses, "Poise", math.min(sentinel.poise / poiseNeeded(sentinel, senses), 1))
    end
    local people = Reach.everybody(senses)
    local isDue = now >= sentinel.stageEndsAt
    local stage: Stage = sentinel.stage
    local hits: { [any]: number? } = {}
    if stage == "Rising" then
        lookUp(sentinel, senses, pose)
    elseif stage == "Rushing" then
        rushHits(sentinel, people, pose.position, hits)
    elseif stage == "Warning" and isDue then
        for _, one in people do
            hits[one.who] = strikeDamage(sentinel, one.position, pose.position)
        end
    end
    local burst = burstOf(sentinel, senses, now)
    if stage == "Warning" and isDue and sentinel.attack == "SentinelPulse" then
        senses.body.burst(sentinel.id, pose.position, Tuning.Pulse.radius)
    end
    if isDue then
        if sentinel.stage == "Kneel" and sentinel.duePhase > sentinel.phase then
            kneel(sentinel, senses, now)
        elseif sentinel.stage ~= "Kneel" or not endKneel(sentinel, senses, now) then
            advance(sentinel, senses, pose, now)
        end
    end
    -- Last, because a hit can end the encounter and remove it.
    for _, one in people do
        local damage = hits[one.who]
        if damage then
            senses.hit(sentinel.id, damage, true, one.who)
        end
        if burst and vector.magnitude(one.position - burst) <= Tuning.Glyph.radius then
            senses.hit(sentinel.id, Tuning.Glyph.damage, false, one.who)
        end
    end
end

return table.freeze({
    maxHealth = Tuning.maxHealth,
    new = new,
    setHealth = setHealth,
    phase = phase,
    damageTaken = damageTaken,
    stagger = stagger,
    step = step,
})
