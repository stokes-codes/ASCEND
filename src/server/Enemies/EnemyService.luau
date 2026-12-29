--!strict
-- Owns regular enemies: encounters, waves, health and the clear signal (C18).
-- Bodies, clock and the player are passed in, so this file has no Roblox instances.
-- Step runs once per server frame. Nothing here yields.
local CombatService = require("../Combat/CombatService")
local AshCantor = require("./AshCantor")
local Kinds = require("./Kinds")
local Reach = require("./Reach")
local Tuning = require("./Tuning")

export type World = {
    getPose: (enemyId: string) -> Kinds.Pose?,
    -- For walking and lunging.
    isPathClear: (from: vector, to: vector) -> boolean,
    -- For shooting. A wall that nobody can see does not stop it.
    isSightClear: (from: vector, to: vector) -> boolean,
    -- Whether the way between two points stays on floor it can walk, with no drop.
    hasFloor: (from: vector, to: vector) -> boolean,
    chase: (enemyId: string, position: vector, speed: number) -> (),
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    lunge: (enemyId: string, direction: vector, distance: number, duration: number) -> (),
    pose: (enemyId: string, poseId: string) -> (),
    -- Both belong to one enemy, which has at most one of each. removeBody takes them along.
    bolt: (enemyId: string, bolt: AshCantor.Bolt?) -> (),
    ring: (enemyId: string, ring: Reach.Ring?) -> (),
    burst: (enemyId: string, center: vector, radius: number) -> (),
    now: () -> number,
    getSpawnPoints: (encounterId: string, floor: number) -> { vector },
    spawnBody: (enemyId: string, archetypeId: string, position: vector) -> (),
    removeBody: (enemyId: string, died: boolean) -> (),
}
-- `center` is set when the attack lands on a fixed spot. It stays on the server: the player sees the ring there.
export type Tell = { sourceId: string, tellId: string, duration: number, startedAt: number, center: vector? }
export type Hooks = {
    -- Position of the living player bound to this encounter.
    getTargetPosition: (encounterId: string) -> vector?,
    -- Whether that player used a combat action in this encounter. Without it, only walking wakes distant enemies.
    hasTargetActed: ((encounterId: string) -> boolean)?,
    hitTarget: (encounterId: string, amount: number, sourceId: string, canParry: boolean) -> (),
    onTell: (encounterId: string, tell: Tell) -> (),
    -- C18: fires once, after the last wave has spawned and every enemy is dead. It may clear the encounter.
    onCleared: (encounterId: string) -> (),
}
export type Snapshot = { enemyId: string, archetypeId: string, health: number, maxHealth: number, isBoss: boolean }
type Enemy = { id: string, archetypeId: string, kind: Kinds.Kind, health: number, maxHealth: number, brain: Kinds.Brain }
-- What every kind can sense. HollowStalker has the narrowest list and the others add to it.
type Senses = {
    body: World,
    target: vector?,
    -- How the player walks, level and smoothed. Being placed does not count.
    velocity: vector,
    pressure: Tuning.Pressure,
    sideOf: (enemyId: string) -> number,
    awake: boolean,
    random: (min: number, max: number) -> number,
    canTell: (tellId: string) -> boolean,
    tell: (enemyId: string, tellId: string, duration: number, center: vector?) -> (),
    hit: (enemyId: string, amount: number, canParry: boolean) -> (),
}
type Encounter = {
    id: string,
    floor: number,
    waves: { Tuning.Wave },
    wavesSpawned: number,
    startedAt: number,
    enemies: { Enemy },
    enemiesSpawned: number,
    senses: Senses,
    -- Where the player was first seen, and on the last step.
    stoodAt: vector?,
    seenAt: vector?,
    seenTime: number,
    random: (min: number, max: number) -> number,
}

local DEFAULT_KIND = "HollowStalker"

-- Park-Miller generator, so a seed replays the same fight here and in Studio.
local function seededRandom(seed: number): (min: number, max: number) -> number
    local state = seed % 2147483646 + 1
    return function(min: number, max: number): number
        state = state * 48271 % 2147483647
        return min + (max - min) * (state / 2147483647)
    end
end

-- These warn without attacking, so they never count as an attack in the air.
local NO_ATTACK = { StalkerRecover = true, WardenGuard = true, CantorRetreat = true, CantorRecover = true, WardenRecover = true }
-- A dash is faster than this and says nothing about where the player is going.
local TOP_SPEED = 20
local SMOOTH_SECONDS = 0.12

-- `pressures` is for tests. The game uses Tuning's.
local function new(world: World, hooks: Hooks, pressures: { [number]: Tuning.Pressure }?)
    local encounters: { [string]: Encounter } = {}
    local encounterOf: { [string]: Encounter } = {}

    local function findEnemy(encounter: Encounter, enemyId: string): (Enemy?, number)
        for index, enemy in encounter.enemies do
            if enemy.id == enemyId then
                return enemy, index
            end
        end
        return nil, 0
    end

    -- Prefers an unused point away from the player, else the unused point farthest from them.
    -- `free` holds the numbers of the unused points, and `places` those this enemy may take.
    local function takeSpawnPoint(encounter: Encounter, points: { vector }, free: { number }, places: { number }?): vector
        local open: { number } = {}
        for _, number in free do
            if not places or table.find(places, number) then
                table.insert(open, number)
            end
        end
        local target = hooks.getTargetPosition(encounter.id)
        local best, bestDistance = 1, -math.huge
        local first = math.floor(encounter.random(0, #open))
        for offset = 0, #open - 1 do
            local index = (first + offset) % #open + 1
            local distance = if target then vector.magnitude(points[open[index]] - target) else math.huge
            if distance >= Tuning.minSpawnDistance then
                best = index
                break
            elseif distance > bestDistance then
                best, bestDistance = index, distance
            end
        end
        local number = open[best]
        table.remove(free, table.find(free, number))
        return points[number]
    end

    local function spawnWave(encounter: Encounter)
        encounter.wavesSpawned += 1
        local points = world.getSpawnPoints(encounter.id, encounter.floor)
        local free: { number } = {}
        for number in points do
            table.insert(free, number)
        end
        local wave = encounter.waves[encounter.wavesSpawned]
        for index = 1, wave.count do
            local slot = if wave.slots then wave.slots[index] else nil
            local archetypeId = if slot then slot.kind else DEFAULT_KIND
            local kind = Kinds[archetypeId]
            encounter.enemiesSpawned += 1
            local id = `{encounter.id}:{encounter.enemiesSpawned}`
            world.spawnBody(id, archetypeId, takeSpawnPoint(encounter, points, free, if slot then slot.places else nil))
            encounterOf[id] = encounter
            table.insert(encounter.enemies, {
                id = id,
                archetypeId = archetypeId,
                kind = kind,
                health = kind.maxHealth(encounter.floor),
                maxHealth = kind.maxHealth(encounter.floor),
                brain = kind.new(id, encounter.senses, world.now(), encounter.floor),
            })
        end
    end

    local function kill(encounter: Encounter, enemyId: string)
        local _, index = findEnemy(encounter, enemyId)
        table.remove(encounter.enemies, index)
        encounterOf[enemyId] = nil
        world.removeBody(enemyId, true)
        if #encounter.enemies == 0 and encounter.wavesSpawned == #encounter.waves then
            hooks.onCleared(encounter.id)
        end
    end

    local function newSenses(encounterId: string, random: (number, number) -> number, pressure: Tuning.Pressure): Senses
        local tellReadyAt: { [string]: number } = {}
        local attackEndsAt: { [string]: number } = {}
        local sides: { [string]: number } = {}
        local lastSide = -1
        local function attacksInAir(): number
            local now, attacks = world.now(), 0
            for enemyId, endsAt in attackEndsAt do
                if endsAt <= now or not encounterOf[enemyId] then
                    attackEndsAt[enemyId] = nil
                else
                    attacks += 1
                end
            end
            return attacks
        end
        return {
            body = world,
            target = nil,
            velocity = vector.zero,
            pressure = pressure,
            sideOf = function(enemyId: string): number
                local side = sides[enemyId]
                if not side then
                    lastSide = -lastSide
                    side = lastSide
                    sides[enemyId] = side
                end
                return side
            end,
            awake = false,
            random = random,
            canTell = function(tellId: string): boolean
                return world.now() >= (tellReadyAt[tellId] or -math.huge)
                    and (NO_ATTACK[tellId] or attacksInAir() < pressure.together)
            end,
            tell = function(enemyId: string, tellId: string, duration: number, center: vector?)
                local now = world.now()
                tellReadyAt[tellId] = now + Tuning.tellSpacing + random(0, Tuning.tellSpacingJitter)
                if not NO_ATTACK[tellId] then
                    attackEndsAt[enemyId] = now + duration
                end
                hooks.onTell(encounterId, {
                    sourceId = enemyId, tellId = tellId, duration = duration, startedAt = now, center = center,
                })
            end,
            hit = function(enemyId: string, amount: number, canParry: boolean)
                -- Two hits can land in one step, and the first may have ended the encounter.
                if encounterOf[enemyId] then
                    hooks.hitTarget(encounterId, amount, enemyId, canParry)
                end
            end,
        }
    end

    local function flatDistance(from: vector, to: vector): number
        return vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z))
    end

    -- Once the player walks or acts, every enemy of the encounter hunts, including later waves.
    local function watchTarget(encounter: Encounter, now: number)
        local senses = encounter.senses
        local target = hooks.getTargetPosition(encounter.id)
        encounter.senses.target = target
        if not target then
            senses.awake, encounter.stoodAt, encounter.seenAt = false, nil, nil
            senses.velocity = vector.zero
            return
        end
        local stoodAt, seenAt = encounter.stoodAt, encounter.seenAt
        local seconds = now - encounter.seenTime
        encounter.seenAt, encounter.seenTime = target, now
        if seenAt and seconds > 0 then
            local moved = vector.create(target.x - seenAt.x, 0, target.z - seenAt.z)
            local speed = vector.magnitude(moved) / seconds
            if vector.magnitude(moved) > Tuning.placedDistance then
                senses.velocity = vector.zero
            elseif speed <= TOP_SPEED then
                senses.velocity += (moved / seconds - senses.velocity) * math.min(seconds / SMOOTH_SECONDS, 1)
            end
        end
        if not stoodAt or not seenAt or flatDistance(seenAt, target) > Tuning.placedDistance then
            encounter.stoodAt = target
        elseif flatDistance(stoodAt, target) >= Tuning.wakeDistance then
            encounter.senses.awake = true
        end
        if hooks.hasTargetActed and hooks.hasTargetActed(encounter.id) then
            encounter.senses.awake = true
        end
    end

    local function stepEncounter(encounter: Encounter, now: number)
        local nextWave = encounter.waves[encounter.wavesSpawned + 1]
        if nextWave and (#encounter.enemies == 0 or now >= encounter.startedAt + nextWave.spawnAfter) then
            spawnWave(encounter)
        end
        watchTarget(encounter, now)
        for _, enemy in table.clone(encounter.enemies) do
            -- A callback may have cleared this encounter or killed this enemy.
            if encounterOf[enemy.id] == encounter then
                local pose = world.getPose(enemy.id)
                if pose then
                    enemy.kind.step(enemy.brain, encounter.senses, pose, now)
                else
                    -- The body fell out of the world. It must not block the clear.
                    kill(encounter, enemy.id)
                end
            end
        end
    end

    -- C19: CombatService's access to enemies. Internal to the gameplay folders.
    local function getTargets(encounterId: string): { CombatService.Target }
        local targets: { CombatService.Target } = {}
        local encounter = encounters[encounterId]
        if not encounter then
            return targets
        end
        for _, enemy in encounter.enemies do
            local pose = world.getPose(enemy.id)
            if pose then
                table.insert(targets, { id = enemy.id, position = pose.position })
            end
        end
        return targets
    end

    local function damage(enemyId: string, amount: number, from: vector?): "Hit" | "Killed" | "Gone"
        assert(amount >= 0 and amount < math.huge, "damage must be finite and not negative")
        local encounter = encounterOf[enemyId]
        local enemy = if encounter then findEnemy(encounter, enemyId) else nil
        if not encounter or not enemy then
            return "Gone"
        end
        local pose = world.getPose(enemyId)
        local share = if pose then enemy.kind.damageTaken(enemy.brain, pose.position, from) else 1
        enemy.health = math.max(0, enemy.health - (if share == 1 then amount else math.round(amount * share)))
        if enemy.health > 0 then
            enemy.kind.damaged(enemy.brain, enemy.health)
            return "Hit"
        end
        kill(encounter, enemyId)
        return "Killed"
    end

    local function stagger(enemyId: string, seconds: number)
        local encounter = encounterOf[enemyId]
        local enemy = if encounter then findEnemy(encounter, enemyId) else nil
        if enemy then
            enemy.kind.stagger(enemy.brain, world, seconds, world.now())
        end
    end

    local combatAccess: CombatService.Enemies = { getTargets = getTargets, damage = damage, stagger = stagger }
    local service = { Enemies = combatAccess }

    function service.SpawnEncounter(encounterId: string, floor: number, seed: number): CombatService.Result
        if type(encounterId) ~= "string" or encounterId == "" or type(floor) ~= "number" then
            return { ok = false, reason = "Invalid" }
        elseif type(seed) ~= "number" or not (math.abs(seed) < math.huge) then
            return { ok = false, reason = "Invalid" }
        elseif encounters[encounterId] then
            return { ok = false, reason = "Duplicate" }
        end
        local authored = Tuning.encounters[floor]
        if not authored then
            return { ok = false, reason = "Unavailable" }
        end
        local points = #world.getSpawnPoints(encounterId, floor)
        for _, wave in authored.waves do
            if points < wave.count then
                return { ok = false, reason = "Unavailable" }
            end
            local slots: { Tuning.Slot } = wave.slots or {}
            for _, slot in slots do
                local places: { number } = slot.places or {}
                for _, place in places do
                    if place > points then
                        return { ok = false, reason = "Unavailable" }
                    end
                end
            end
        end
        local random = seededRandom(math.floor(seed))
        local encounter: Encounter = {
            id = encounterId,
            floor = floor,
            waves = authored.waves,
            wavesSpawned = 0,
            startedAt = world.now(),
            enemies = {},
            enemiesSpawned = 0,
            senses = newSenses(encounterId, random, (pressures or Tuning.pressure)[floor] or Tuning.calm),
            seenTime = world.now(),
            random = random,
        }
        encounters[encounterId] = encounter
        spawnWave(encounter)
        return { ok = true }
    end

    -- Removes everything without a clear signal. Tower calls it after a clear, a defeat or a leave.
    function service.ClearEncounter(encounterId: string)
        local encounter = encounters[encounterId]
        if not encounter then
            return
        end
        encounters[encounterId] = nil
        for _, enemy in encounter.enemies do
            encounterOf[enemy.id] = nil
            world.removeBody(enemy.id, false)
        end
        encounter.enemies = {}
    end

    function service.GetAliveCount(encounterId: string): number
        local encounter = encounters[encounterId]
        return if encounter then #encounter.enemies else 0
    end

    -- Living enemies for RunChanged.enemies (C09).
    function service.GetSnapshots(encounterId: string): { Snapshot }
        local snapshots: { Snapshot } = {}
        local encounter = encounters[encounterId]
        if not encounter then
            return snapshots
        end
        for _, enemy in encounter.enemies do
            table.insert(snapshots, {
                enemyId = enemy.id,
                archetypeId = enemy.archetypeId,
                health = enemy.health,
                maxHealth = enemy.maxHealth,
                isBoss = enemy.kind.isBoss,
            })
        end
        return snapshots
    end

    function service.Step()
        local now = world.now()
        for id, encounter in table.clone(encounters) do
            if encounters[id] == encounter then
                stepEncounter(encounter, now)
            end
        end
    end

    return service
end

return table.freeze({ new = new })
