--!strict
-- One way to talk to every enemy's rules, so EnemyService never asks which enemy it has.
local AshCantor = require("./AshCantor")
local Bosses = require("./BossTuning")
local Fallen = require("./FallenTuning")
local Fighter = require("./Fighter")
local FloorScaling = require("./FloorScaling")
local HollowSentinel = require("./HollowSentinel")
local HollowStalker = require("./HollowStalker")
local SentinelShardling = require("./SentinelShardling")
local Shattered = require("./ShatteredTuning")
local VaultWarden = require("./VaultWarden")

export type Pose = HollowStalker.Pose
-- Each kind has its own state, and only its own functions look inside.
export type Brain = any
export type Kind = {
    isBoss: boolean,
    maxHealth: (floor: number) -> number,
    -- `senses` and `body` are those of EnemyService. They offer more than any one kind uses.
    new: (id: string, senses: any, now: number, floor: number) -> Brain,
    step: (brain: Brain, senses: any, pose: Pose, now: number) -> (),
    -- False from one that cannot be staggered or frozen.
    stagger: (brain: Brain, body: any, seconds: number, now: number) -> boolean,
    -- The share of a hit that gets through. `from` is where the attacker stood, and nil for Burn.
    damageTaken: (brain: Brain, position: vector, from: vector?) -> number,
    -- Called after a hit that it survived.
    damaged: (brain: Brain, health: number) -> (),
}

local function always(): number
    return 1
end
local function ignore() end
local function refuse(): boolean
    return false
end

-- The Slice 0 numbers are those of Floor 1, where every multiplier is 1.
local stalker: Kind = {
    isBoss = false,
    maxHealth = function(floor: number): number
        return FloorScaling.health(HollowStalker.maxHealth, floor)
    end,
    new = function(id: string, senses: any, now: number, floor: number): Brain
        local scaled = setmetatable({
            hit = function(enemyId: string, amount: number, canParry: boolean, who: any?)
                senses.hit(enemyId, FloorScaling.damage(amount, floor), canParry, who)
            end,
        }, { __index = senses }) :: any
        return { stalker = HollowStalker.new(id, scaled, now), senses = scaled }
    end,
    step = function(brain: Brain, _senses: any, pose: Pose, now: number)
        HollowStalker.step(brain.stalker, brain.senses, pose, now)
    end,
    stagger = function(brain: Brain, body: any, seconds: number, now: number)
        HollowStalker.stagger(brain.stalker, body, seconds, now)
        return true
    end,
    damageTaken = always,
    damaged = ignore,
}

-- A Cantor shoots over gaps, so what stops its sight is not what stops a walk.
local cantor: Kind = {
    isBoss = false,
    maxHealth = AshCantor.maxHealth,
    new = function(id: string, senses: any, now: number, floor: number): Brain
        local body = setmetatable({ isPathClear = senses.body.isSightClear }, { __index = senses.body })
        local own = setmetatable({ body = body }, { __index = senses }) :: any
        return { cantor = AshCantor.new(id, own, now, floor), senses = own }
    end,
    step = function(brain: Brain, _senses: any, pose: Pose, now: number)
        AshCantor.step(brain.cantor, brain.senses, pose, now)
    end,
    stagger = function(brain: Brain, body: any, seconds: number, now: number)
        return AshCantor.stagger(brain.cantor, body, seconds, now)
    end,
    damageTaken = always,
    damaged = ignore,
}

local warden: Kind = {
    isBoss = false,
    maxHealth = VaultWarden.maxHealth,
    new = VaultWarden.new,
    step = VaultWarden.step,
    stagger = refuse,
    damageTaken = function(brain: Brain, position: vector, from: vector?): number
        return if from then VaultWarden.damageTaken(brain, position, from) else 1
    end,
    damaged = VaultWarden.struck,
}

local sentinel: Kind = {
    isBoss = true,
    maxHealth = function(): number
        return HollowSentinel.maxHealth
    end,
    new = HollowSentinel.new,
    step = HollowSentinel.step,
    stagger = HollowSentinel.stagger,
    damageTaken = HollowSentinel.damageTaken,
    damaged = HollowSentinel.setHealth,
}

local shardling: Kind = {
    isBoss = false,
    maxHealth = function(): number
        return SentinelShardling.maxHealth
    end,
    new = SentinelShardling.new,
    step = SentinelShardling.step,
    stagger = function(brain: Brain, body: any, seconds: number, now: number)
        SentinelShardling.stagger(brain, body, seconds, now)
        return true
    end,
    damageTaken = always,
    damaged = ignore,
}

local kinds: { [string]: Kind } = {
    HollowStalker = table.freeze(stalker) :: any,
    AshCantor = table.freeze(cantor) :: any,
    VaultWarden = table.freeze(warden) :: any,
    HollowSentinel = table.freeze(sentinel) :: any,
    SentinelShardling = table.freeze(shardling) :: any,
    -- Floors 6 to 25.
    CinderHound = Fighter.kind("CinderHound") :: any,
    IroncladFlayer = Fighter.kind("IroncladFlayer") :: any,
    AshBellCantor = Fighter.kind("AshBellCantor") :: any,
    SootCleaver = Fighter.kind("SootCleaver") :: any,
    BrazierAcolyte = Fighter.kind("BrazierAcolyte") :: any,
    GrateBulwark = Fighter.kind("GrateBulwark") :: any,
    SlagSower = Fighter.kind("SlagSower") :: any,
    KilnReaver = Fighter.kind("KilnReaver") :: any,
    MothVesper = Fighter.kind("MothVesper") :: any,
    RelicPhalanx = Fighter.kind("RelicPhalanx") :: any,
    CinderScribe = Fighter.kind("CinderScribe") :: any,
    CenserWarden = Fighter.kind("CenserWarden") :: any,
    ChoirMender = Fighter.kind("ChoirMender") :: any,
    FurnacePrecentor = Fighter.kind("FurnacePrecentor") :: any,
    MirrorDuelist = Fighter.kind("MirrorDuelist") :: any,
    ShardLancer = Fighter.kind("ShardLancer") :: any,
    CrimsonVeil = Fighter.kind("CrimsonVeil") :: any,
    PaneShatterer = Fighter.kind("PaneShatterer") :: any,
    PrismAegis = Fighter.kind("PrismAegis") :: any,
    EchoCantor = Fighter.kind("EchoCantor") :: any,
    GlassTribune = Fighter.kind("GlassTribune") :: any,
}
-- Floors 51 to 100, and the bosses.
for _, realm in { Shattered, Fallen, Bosses } do
    for name, info in realm do
        kinds[name] = Fighter.from(info) :: any
    end
end
return table.freeze(kinds)
