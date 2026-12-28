--!strict
-- Owns regular enemies: encounters, waves, health and the clear signal (C18).
-- Bodies, clock and the player are passed in, so this file has no Roblox instances.
-- Step runs once per server frame. Nothing here yields.
local CombatService = require("../Combat/CombatService")
local HollowStalker = require("./HollowStalker")
local Tuning = require("./Tuning")

export type World = HollowStalker.Body & {
    now: () -> number,
    getSpawnPoints: (encounterId: string, floor: number) -> { vector },
    spawnBody: (enemyId: string, archetypeId: string, position: vector) -> (),
    removeBody: (enemyId: string, died: boolean) -> (),
}
export type Tell = { sourceId: string, tellId: string, duration: number, startedAt: number }
export type Hooks = {
    -- Position of the living player bound to this encounter.
    getTargetPosition: (encounterId: string) -> vector?,
    -- Whether that player used a combat action in this encounter. Without it, only walking wakes distant enemies.
    hasTargetActed: ((encounterId: string) -> boolean)?,
    hitTarget: (encounterId: string, amount: number, sourceId: string) -> (),
    onTell: (encounterId: string, tell: Tell) -> (),
    -- C18: fires once, after the last wave has spawned and every enemy is dead. It may clear the encounter.
    onCleared: (encounterId: string) -> (),
}
export type Snapshot = { enemyId: string, archetypeId: string, health: number, maxHealth: number, isBoss: boolean }
type Enemy = { id: string, health: number, stalker: HollowStalker.Stalker }
type Encounter = {
    id: string,
    floor: number,
    waves: { Tuning.Wave },
    wavesSpawned: number,
    startedAt: number,
    enemies: { Enemy },
    enemiesSpawned: number,
    senses: HollowStalker.Senses,
    -- Where the player was first seen, and on the last step.
    stoodAt: vector?,
    seenAt: vector?,
    random: (min: number, max: number) -> number,
}

local ARCHETYPE = "HollowStalker"

-- Park-Miller generator, so a seed replays the same fight here and in Studio.
local function seededRandom(seed: number): (min: number, max: number) -> number
    local state = seed % 2147483646 + 1
    return function(min: number, max: number): number
        state = state * 48271 % 2147483647
        return min + (max - min) * (state / 2147483647)
    end
end

local function new(world: World, hooks: Hooks)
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
    local function takeSpawnPoint(encounter: Encounter, points: { vector }): vector
        local target = hooks.getTargetPosition(encounter.id)
        local best, bestDistance = 1, -math.huge
        local first = math.floor(encounter.random(0, #points))
        for offset = 0, #points - 1 do
            local index = (first + offset) % #points + 1
            local distance = if target then vector.magnitude(points[index] - target) else math.huge
            if distance >= Tuning.minSpawnDistance then
                best = index
                break
            elseif distance > bestDistance then
                best, bestDistance = index, distance
            end
        end
        return table.remove(points, best) :: vector
    end

    local function spawnWave(encounter: Encounter)
        encounter.wavesSpawned += 1
        local points = table.clone(world.getSpawnPoints(encounter.id, encounter.floor))
        for _ = 1, encounter.waves[encounter.wavesSpawned].count do
            encounter.enemiesSpawned += 1
            local id = `{encounter.id}:{encounter.enemiesSpawned}`
            world.spawnBody(id, ARCHETYPE, takeSpawnPoint(encounter, points))
            encounterOf[id] = encounter
            table.insert(encounter.enemies, {
                id = id,
                health = HollowStalker.maxHealth,
                stalker = HollowStalker.new(id, encounter.senses, world.now()),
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

    local function newSenses(encounterId: string, random: (number, number) -> number): HollowStalker.Senses
        local tellReadyAt: { [string]: number } = {}
        return {
            body = world,
            target = nil,
            awake = false,
            random = random,
            canTell = function(tellId: string): boolean
                return world.now() >= (tellReadyAt[tellId] or -math.huge)
            end,
            tell = function(enemyId: string, tellId: string, duration: number)
                local now = world.now()
                tellReadyAt[tellId] = now + Tuning.tellSpacing + random(0, Tuning.tellSpacingJitter)
                hooks.onTell(encounterId, { sourceId = enemyId, tellId = tellId, duration = duration, startedAt = now })
            end,
            hit = function(enemyId: string, amount: number)
                hooks.hitTarget(encounterId, amount, enemyId)
            end,
        }
    end

    local function flatDistance(from: vector, to: vector): number
        return vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z))
    end

    -- Once the player walks or acts, every enemy of the encounter hunts, including later waves.
    local function watchTarget(encounter: Encounter)
        local target = hooks.getTargetPosition(encounter.id)
        encounter.senses.target = target
        if not target then
            encounter.senses.awake, encounter.stoodAt, encounter.seenAt = false, nil, nil
            return
        end
        local stoodAt, seenAt = encounter.stoodAt, encounter.seenAt
        encounter.seenAt = target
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
        watchTarget(encounter)
        for _, enemy in table.clone(encounter.enemies) do
            -- A callback may have cleared this encounter or killed this enemy.
            if encounterOf[enemy.id] == encounter then
                local pose = world.getPose(enemy.id)
                if pose then
                    HollowStalker.step(enemy.stalker, encounter.senses, pose, now)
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

    local function damage(enemyId: string, amount: number): "Hit" | "Killed" | "Gone"
        assert(amount >= 0 and amount < math.huge, "damage must be finite and not negative")
        local encounter = encounterOf[enemyId]
        local enemy = if encounter then findEnemy(encounter, enemyId) else nil
        if not encounter or not enemy then
            return "Gone"
        end
        enemy.health = math.max(0, enemy.health - amount)
        if enemy.health > 0 then
            return "Hit"
        end
        kill(encounter, enemyId)
        return "Killed"
    end

    local function stagger(enemyId: string, seconds: number)
        local encounter = encounterOf[enemyId]
        local enemy = if encounter then findEnemy(encounter, enemyId) else nil
        if enemy then
            HollowStalker.stagger(enemy.stalker, world, seconds, world.now())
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
            senses = newSenses(encounterId, random),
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
                archetypeId = ARCHETYPE,
                health = enemy.health,
                maxHealth = HollowStalker.maxHealth,
                isBoss = false,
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
