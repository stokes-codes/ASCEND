--!strict
-- SentinelShardling behavior: walk up, warn for long, chop once, stand open. The Hollow Sentinel calls them at its kneels.
-- Decides only, like HollowStalker. The chop keeps the direction it had when its tell started.
local HitShape = require("../Combat/HitShape")
local Reach = require("./Reach")
local Tuning = require("./FutureTuning").SentinelShardling

export type Pose = { position: vector, facing: vector }
export type TellId = "ShardlingSwipe" | "ShardlingRecover"
export type PoseId = TellId | "Idle" | "Stagger"
export type Body = {
    chase: (enemyId: string, position: vector, speed: number) -> (),
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    pose: (enemyId: string, poseId: PoseId) -> (),
}
export type Senses = {
    body: Body,
    target: vector?,
    random: (min: number, max: number) -> number,
    canTell: (tellId: TellId, enemyId: string, landsIn: number) -> boolean,
    tell: (enemyId: string, tellId: TellId, duration: number, center: vector?, landsIn: number?) -> (),
    -- Teammates in the same room. An attack hits everybody who stands in it.
    who: any?,
    others: { Reach.Person }?,
    -- `who` is nil for the player it is after.
    hit: (enemyId: string, amount: number, canParry: boolean, who: any?) -> (),
}
type Stage = "Waiting" | "Hunting" | "Warning" | "Recover" | "Staggered"
export type Shardling = { id: string, stage: Stage, stageEndsAt: number, aim: vector }

local function new(id: string, senses: Senses, now: number): Shardling
    senses.body.pose(id, "Idle")
    return { id = id, stage = "Waiting", stageEndsAt = now + Tuning.firstWait, aim = vector.create(0, 0, -1) }
end

local function stagger(shardling: Shardling, body: Body, seconds: number, now: number)
    body.halt(shardling.id)
    shardling.stage = "Staggered"
    shardling.stageEndsAt = now + seconds
    body.pose(shardling.id, "Stagger")
end

local function hunt(shardling: Shardling, senses: Senses, pose: Pose, now: number)
    local target, body = senses.target, senses.body
    if not target then
        body.halt(shardling.id)
        return
    end
    shardling.aim = Reach.flatDirection(pose.position, target, shardling.aim)
    if vector.magnitude(target - pose.position) > Tuning.Swipe.startRange then
        body.chase(shardling.id, target, Tuning.moveSpeed)
        return
    end
    body.halt(shardling.id)
    if not senses.canTell("ShardlingSwipe", shardling.id, Tuning.Swipe.windup) then
        return
    end
    body.face(shardling.id, shardling.aim)
    shardling.stage = "Warning"
    shardling.stageEndsAt = now + Tuning.Swipe.windup
    body.pose(shardling.id, "ShardlingSwipe")
    senses.tell(shardling.id, "ShardlingSwipe", Tuning.Swipe.windup, nil, Tuning.Swipe.windup)
end

local function advance(shardling: Shardling, senses: Senses, pose: Pose, now: number)
    if shardling.stage == "Warning" then
        shardling.stage = "Recover"
        shardling.stageEndsAt = now + Tuning.recover
        senses.body.pose(shardling.id, "ShardlingRecover")
        senses.tell(shardling.id, "ShardlingRecover", Tuning.recover)
    elseif shardling.stage == "Recover" or shardling.stage == "Staggered" then
        shardling.stage = "Waiting"
        shardling.stageEndsAt = now + senses.random(Tuning.idle.min, Tuning.idle.max)
        senses.body.pose(shardling.id, "Idle")
    else
        shardling.stage = "Hunting"
        hunt(shardling, senses, pose, now)
    end
end

-- Moves through at most one stage per step, so a stall can never skip a tell.
local function step(shardling: Shardling, senses: Senses, pose: Pose, now: number)
    if now < shardling.stageEndsAt then
        return
    end
    local swipe = Tuning.Swipe
    local hits: { Reach.Person } = {}
    if shardling.stage == "Warning" then
        for _, one in Reach.everybody(senses) do
            if HitShape.inArc(pose.position, shardling.aim, one.position, swipe.reach, swipe.arcDegrees) then
                table.insert(hits, one)
            end
        end
    end
    advance(shardling, senses, pose, now)
    -- Last, because a hit can end the encounter and remove it.
    for _, one in hits do
        senses.hit(shardling.id, swipe.damage, true, one.who)
    end
end

return table.freeze({ maxHealth = Tuning.maxHealth, new = new, stagger = stagger, step = step })
