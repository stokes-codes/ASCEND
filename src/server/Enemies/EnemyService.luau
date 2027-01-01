--!strict
-- Owns regular enemies: encounters, waves, health and the clear signal (C18).
-- Bodies, clock and the player are passed in, so this file has no Roblox instances.
-- Step runs once per server frame. Nothing here yields.
local CombatService = require("../Combat/CombatService")
local AshCantor = require("./AshCantor")
local Kinds = require("./Kinds")
local Reach = require("./Reach")
local Summon = require("./FutureTuning").HollowSentinel.Summon
local Tuning = require("./Tuning")
local Turns = require("./Turns")

export type World = {
    getPose: (enemyId: string) -> Kinds.Pose?,
    -- For walking and lunging.
    isPathClear: (from: vector, to: vector) -> boolean,
    -- For shooting. A wall that nobody can see does not stop it.
    isSightClear: (from: vector, to: vector) -> boolean,
    -- Whether the way between two points stays on floor it can walk, with no drop.
    hasFloor: (from: vector, to: vector) -> boolean,
    -- The same, and the whole body of this enemy fits where it ends. A low crate is under the line that isPathClear draws.
    hasRoom: (enemyId: string, from: vector, to: vector) -> boolean,
    chase: (enemyId: string, position: vector, speed: number) -> (),
    halt: (enemyId: string) -> (),
    face: (enemyId: string, direction: vector) -> (),
    lunge: (enemyId: string, direction: vector, distance: number, duration: number) -> (),
    pose: (enemyId: string, poseId: string) -> (),
    -- Both belong to one enemy, which has at most one of each. removeBody takes them along.
    bolt: (enemyId: string, bolt: AshCantor.Bolt?) -> (),
    ring: (enemyId: string, ring: Reach.Ring?) -> (),
    -- Puts the ring it has somewhere else, and what a ring left on the floor.
    moveRing: (enemyId: string, center: vector) -> (),
    scar: (enemyId: string, scar: Reach.Ring?) -> (),
    -- Out of one place and into another, without a way between.
    warp: (enemyId: string, position: vector) -> (),
    -- What another enemy does for this one, for the eye only. No `endsAt` ends it.
    aura: (enemyId: string, name: "Bond" | "Rally", endsAt: number?, from: string?) -> (),
    burst: (enemyId: string, center: vector, radius: number) -> (),
    -- For the eye only: the order in which thirds of the floor light up (132 is the first, the third, the second), and how
    -- many of it seem to stand around a place, itself among them.
    order: (enemyId: string, order: number) -> (),
    shades: (enemyId: string, shades: { center: vector, count: number }?) -> (),
    -- One more blade that falls on the floor, on its own and gone when it lands. Nil takes away all that still fall.
    drop: (enemyId: string, ring: Reach.Ring?) -> (),
    -- Where helpers of an encounter are about to come up. Replaces the marks before, so an empty list removes them.
    mark: (encounterId: string, archetypeId: string, marks: { Reach.Ring }) -> (),
    -- What the screen says about a boss: how near it is to the floor (Poise, 0 to 1) and what it asks for (Trial).
    show: ((enemyId: string, name: string, value: any) -> ())?,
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
    -- Whether that player still has to learn the game (shared/FirstRun).
    isLearning: ((encounterId: string, floor: number) -> boolean)?,
    -- Everybody who stands in the room and can be hit there. Without it there is only the target.
    getPeople: ((encounterId: string) -> { { who: any, position: vector, isPrey: boolean } })?,
    -- `who` is one of them, or nil for the target.
    hitTarget: (encounterId: string, amount: number, sourceId: string, canParry: boolean, who: any?) -> (),
    onTell: (encounterId: string, tell: Tell) -> (),
    -- C18: fires once, after the last wave has spawned and every enemy is dead. It may clear the encounter.
    onCleared: (encounterId: string) -> (),
}
export type Snapshot = { enemyId: string, archetypeId: string, health: number, maxHealth: number, isBoss: boolean }
type Slow = { multiplier: number, endsAt: number }
type Slows = { [any]: { long: Slow, short: Slow? } }
-- `from` is the enemy it comes from. It ends with that one.
type Bond = { from: string, share: number, endsAt: number }
type Rally = { from: string, speed: number, force: number, endsAt: number }
type Enemy = {
    id: string, archetypeId: string, kind: Kinds.Kind, health: number, maxHealth: number, brain: Kinds.Brain,
    -- The slows of every player who has some on it. A short one lies on top of a longer one.
    slows: Slows?,
    staggeredUntil: number?,
    bond: Bond?, rally: Rally?,
    origin: Origin?,
}
-- What every kind can sense. HollowStalker has the narrowest list and the others add to it.
type Senses = {
    body: World,
    target: vector?,
    -- How the player walks, level and smoothed. Being placed does not count.
    velocity: vector,
    pressure: Tuning.Pressure,
    sideOf: (enemyId: string) -> number,
    -- The same for three ways in: 1, -1, or 0 for straight ahead.
    laneOf: (enemyId: string) -> number,
    -- Where the nearest other enemy of this encounter stands.
    nearestFriend: (enemyId: string) -> vector?,
    awake: boolean,
    random: (min: number, max: number) -> number,
    -- `landsIn` keeps the blow clear of those that others of this encounter have on their way.
    canTell: (tellId: string, enemyId: string?, landsIn: number?) -> boolean,
    -- It is dead and waits for no turn.
    forget: (enemyId: string) -> (),
    tell: (enemyId: string, tellId: string, duration: number, center: vector?, landsIn: number?) -> (),
    -- Who the target is, and the others in the room.
    who: any?,
    others: { Reach.Person }?,
    hit: (enemyId: string, amount: number, canParry: boolean, who: any?) -> (),
    summon: (enemyId: string, archetypeId: string, count: number) -> (),
    -- How many others of its encounter live or are on their way, and how many players a boss stands against.
    helpersOf: (enemyId: string) -> number,
    strengthOf: (enemyId: string) -> number,
    -- Whether another enemy near this one misses at least half of that share, and giving every hurt one the share back.
    isHurt: (enemyId: string, radius: number, share: number) -> boolean,
    mend: (enemyId: string, radius: number, share: number) -> (),
    -- Whether somebody near is without what this one could do for them.
    hasFriend: (enemyId: string, radius: number, shape: "Bond" | "Rally") -> boolean,
    bond: (enemyId: string, radius: number, share: number, seconds: number) -> (),
    unbind: (enemyId: string) -> (),
    rally: (enemyId: string, radius: number, seconds: number, speed: number, force: number) -> (),
}
-- Helpers that are marked on the floor and not there yet.
type Coming = { archetypeId: string, points: { vector }, at: number }
-- `room` is shared by the encounters of a team, one for every player. `strength` is how many players a boss stands against.
-- `waves` come instead of the floor's own (Limitless).
export type Options = { room: string?, strength: number?, waves: { Tuning.Wave }? }
-- What is left of an encounter whose player is gone, until they are back.
-- The health of a boss before the team changed, for how many it was, and what was made of it. The next change starts from it
-- again, so rounding never adds up.
type Origin = { health: number, maxHealth: number, strength: number, shown: number }
type Held = { archetypeId: string, health: number, maxHealth: number, origin: Origin? }
type Away = { since: number, enemies: { Held } }
type Encounter = {
    id: string,
    room: string,
    strength: number,
    away: Away?,
    floor: number,
    waves: { Tuning.Wave },
    wavesSpawned: number,
    startedAt: number,
    enemies: { Enemy },
    enemiesSpawned: number,
    coming: Coming?,
    senses: Senses,
    -- How the teammates walk, by who they are.
    others: { [any]: { position: vector, velocity: vector, at: number } },
    -- Where the player was first seen, and on the last step.
    stoodAt: vector?,
    seenAt: vector?,
    seenTime: number,
    random: (min: number, max: number) -> number,
}

-- Two bodies closer than this come up inside each other.
local BODY_SPACE = 4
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
local NO_ATTACK = { StalkerRecover = true, WardenGuard = true, CantorRetreat = true, CantorRecover = true, WardenRecover = true, MenderMend = true, DuelistGuard = true, MortarSeal = true, BannerCadence = true }
-- A dash is faster than this and says nothing about where the player is going.
local TOP_SPEED = 20
local SMOOTH_SECONDS = 0.12

-- `pressures` and `waves` are for tests. The game uses Tuning's.
local function new(world: World, hooks: Hooks, pressures: { [number]: Tuning.Pressure }?, waves: { Tuning.Wave }?)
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

    -- The enemies walk through this one, so that a slow reaches every kind.
    local body: World = table.clone(world)
    body.chase = function(enemyId: string, position: vector, speed: number)
        local encounter, now = encounterOf[enemyId], world.now()
        local enemy = if encounter then findEnemy(encounter, enemyId) else nil
        local share = 1
        local all: Slows = if enemy and enemy.slows then enemy.slows else {}
        for _, slows in all do
            local long, short = slows.long, slows.short
            share = if now < long.endsAt then math.min(share, long.multiplier) else share
            share = if short and now < short.endsAt then math.min(share, short.multiplier) else share
        end
        local rally = if enemy then enemy.rally else nil
        world.chase(enemyId, position, speed * share * (if rally then rally.speed else 1))
    end

    local function inRoom(room: string): { Encounter }
        local found: { Encounter } = {}
        for _, encounter in encounters do
            if encounter.room == room then
                table.insert(found, encounter)
            end
        end
        -- Always in the same order, so a snapshot only changes when an enemy does.
        table.sort(found, function(a: Encounter, b: Encounter)
            return a.id < b.id
        end)
        return found
    end

    -- The numbers of the points a wave may use. In a team, those where another part's enemy stands only if there are too few.
    local function freePoints(encounter: Encounter, points: { vector }, wanted: number): { number }
        local free: { number }, held: { number } = {}, {}
        local others: { vector } = {}
        for _, other in inRoom(encounter.room) do
            local neighbors: { Enemy } = if other ~= encounter then other.enemies else {}
            for _, enemy in neighbors do
                local pose = world.getPose(enemy.id)
                if pose then
                    table.insert(others, pose.position)
                end
            end
        end
        for number, point in points do
            local isFree = true
            for _, at in others do
                if vector.magnitude((at - point) * vector.create(1, 0, 1)) < BODY_SPACE then
                    isFree = false
                end
            end
            table.insert(if isFree then free else held, number)
        end
        while #free < wanted and #held > 0 do
            table.insert(free, table.remove(held, 1) :: number)
        end
        return free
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

    local function addEnemy(encounter: Encounter, archetypeId: string, point: vector, share: number?)
        local kind = Kinds[archetypeId]
        local health = math.round(kind.maxHealth(encounter.floor) * (share or 1)) * (if kind.isBoss then encounter.strength else 1)
        encounter.enemiesSpawned += 1
        local id = `{encounter.id}:{encounter.enemiesSpawned}`
        world.spawnBody(id, archetypeId, point)
        encounterOf[id] = encounter
        table.insert(encounter.enemies, {
            id = id,
            archetypeId = archetypeId,
            kind = kind,
            health = health,
            maxHealth = health,
            brain = kind.new(id, encounter.senses, world.now(), encounter.floor),
        })
    end

    local function spawnWave(encounter: Encounter)
        encounter.wavesSpawned += 1
        local points = world.getSpawnPoints(encounter.id, encounter.floor)
        local wave = encounter.waves[encounter.wavesSpawned]
        local slots: { Tuning.Slot } = wave.slots or {}
        local hasPlaces = false
        for _, slot in slots do
            hasPlaces = hasPlaces or slot.places ~= nil
        end
        local free = freePoints(encounter, points, if hasPlaces then #points else wave.count)
        encounter.senses.pressure = wave.pressure or encounter.senses.pressure
        for index = 1, wave.count do
            local slot = if wave.slots then wave.slots[index] else nil
            local archetypeId = if slot then slot.kind else DEFAULT_KIND
            addEnemy(encounter, archetypeId, takeSpawnPoint(encounter, points, free, if slot then slot.places else nil), wave.health)
        end
    end

    local function dropComing(encounter: Encounter)
        local coming = encounter.coming
        if coming then
            encounter.coming = nil
            world.mark(encounter.id, coming.archetypeId, {})
        end
    end

    -- Marks where helpers will come up. They count as enemies only once they are there.
    local function summon(encounter: Encounter, archetypeId: string, count: number)
        if encounter.coming then
            return
        end
        local alive = 0
        for _, enemy in encounter.enemies do
            alive += if enemy.archetypeId == archetypeId then 1 else 0
        end
        local points = world.getSpawnPoints(encounter.id, encounter.floor)
        local free: { number } = {}
        for number, point in points do
            local isClear = true
            for _, enemy in encounter.enemies do
                local pose = world.getPose(enemy.id)
                if pose and vector.magnitude((pose.position - point) * vector.create(1, 0, 1)) < Summon.clearance then
                    isClear = false
                end
            end
            if isClear then
                table.insert(free, number)
            end
        end
        local wanted = math.min(count * encounter.strength, Summon.most * encounter.strength - alive, #free)
        if wanted <= 0 then
            return
        end
        local coming: Coming = { archetypeId = archetypeId, points = {}, at = world.now() + Summon.mark }
        local marks: { Reach.Ring } = {}
        for _ = 1, wanted do
            local point = takeSpawnPoint(encounter, points, free)
            table.insert(coming.points, point)
            table.insert(marks, { center = point, radius = Summon.radius, duration = Summon.mark })
        end
        encounter.coming = coming
        world.mark(encounter.id, archetypeId, marks)
    end

    -- Ends what `from` does for the others, or whatever has run out when there is no `from`.
    local function release(encounter: Encounter, name: "Bond" | "Rally", from: string?)
        local now = world.now()
        for _, enemy in encounter.enemies do
            local held: any = if name == "Bond" then enemy.bond else enemy.rally
            if held and (if from then held.from == from else now >= held.endsAt) then
                if name == "Bond" then
                    enemy.bond = nil
                else
                    enemy.rally = nil
                end
                world.aura(enemy.id, name, nil)
            end
        end
    end

    local function kill(encounter: Encounter, enemyId: string)
        local enemy, index = findEnemy(encounter, enemyId)
        table.remove(encounter.enemies, index)
        encounterOf[enemyId] = nil
        encounter.senses.forget(enemyId)
        world.removeBody(enemyId, true)
        release(encounter, "Bond", enemyId)
        release(encounter, "Rally", enemyId)
        -- Whatever a boss called up falls with it.
        if enemy and enemy.kind.isBoss then
            dropComing(encounter)
            for _, helper in encounter.enemies do
                encounterOf[helper.id] = nil
                world.removeBody(helper.id, true)
            end
            table.clear(encounter.enemies)
        end
        if #encounter.enemies == 0 and encounter.wavesSpawned == #encounter.waves then
            hooks.onCleared(encounter.id)
        end
    end

    -- A helper does nothing for itself, for others of its kind or for a boss. Otherwise two of them never fall.
    local function friendsNear(healerId: string, radius: number): { Enemy }
        local found: { Enemy } = {}
        local encounter, pose = encounterOf[healerId], world.getPose(healerId)
        local healer = if encounter then findEnemy(encounter, healerId) else nil
        if not encounter or not healer or not pose then
            return found
        end
        for _, enemy in encounter.enemies do
            local at = if enemy.archetypeId ~= healer.archetypeId and not enemy.kind.isBoss
                then world.getPose(enemy.id) else nil
            if at and vector.magnitude(at.position - pose.position) <= radius then
                table.insert(found, enemy)
            end
        end
        return found
    end
    local function hurtNear(healerId: string, radius: number): { Enemy }
        local found: { Enemy } = {}
        for _, enemy in friendsNear(healerId, radius) do
            if enemy.health < enemy.maxHealth then
                table.insert(found, enemy)
            end
        end
        return found
    end

    local function newSenses(encounterId: string, random: (number, number) -> number, pressure: Tuning.Pressure): Senses
        local tellReadyAt: { [string]: number } = {}
        local landsAt: { [string]: number } = {}
        local attackEndsAt: { [string]: number } = {}
        -- The how many-th each enemy was to ask for its way in.
        local places: { [string]: number } = {}
        local lastPlace = 0
        local function placeOf(enemyId: string): number
            local place = places[enemyId]
            if not place then
                lastPlace += 1
                place = lastPlace
                places[enemyId] = place
            end
            return place
        end
        local turns = Turns.new(Tuning.patience)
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
        local senses: Senses
        senses = {
            body = body,
            target = nil :: vector?,
            who = nil :: any,
            others = nil :: { Reach.Person }?,
            velocity = vector.zero,
            pressure = pressure,
            sideOf = function(enemyId: string): number
                return if placeOf(enemyId) % 2 == 1 then 1 else -1
            end,
            laneOf = function(enemyId: string): number
                local place = placeOf(enemyId) % 3
                return if place == 1 then 1 elseif place == 2 then -1 else 0
            end,
            nearestFriend = function(enemyId: string): vector?
                local encounter, pose = encounterOf[enemyId], world.getPose(enemyId)
                local nearest: vector?, least = nil, math.huge
                if encounter and pose then
                    for _, enemy in encounter.enemies do
                        local at = if enemy.id ~= enemyId then world.getPose(enemy.id) else nil
                        local far = if at then vector.magnitude(at.position - pose.position) else math.huge
                        if at and far < least then
                            nearest, least = at.position, far
                        end
                    end
                end
                return nearest
            end,
            awake = false,
            random = random,
            canTell = function(tellId: string, enemyId: string?, landsIn: number?): boolean
                local now = world.now()
                local isFree = now >= (tellReadyAt[tellId] or -math.huge)
                    and (NO_ATTACK[tellId] or attacksInAir() < senses.pressure.together)
                if landsIn then
                    for otherId, at in landsAt do
                        if otherId ~= enemyId and encounterOf[otherId] and math.abs(now + landsIn - at) < Summon.blowSpacing then
                            isFree = false
                        end
                    end
                end
                -- A guard or a mend is no attack and takes nobody's turn.
                if not enemyId or NO_ATTACK[tellId] then
                    return isFree
                end
                return turns.ask(enemyId, isFree, now)
            end,
            forget = turns.forget,
            tell = function(enemyId: string, tellId: string, duration: number, center: vector?, landsIn: number?)
                local now = world.now()
                if landsIn then
                    landsAt[enemyId] = now + landsIn
                end
                tellReadyAt[tellId] = now + Tuning.tellSpacing + random(0, Tuning.tellSpacingJitter)
                if not NO_ATTACK[tellId] then
                    attackEndsAt[enemyId] = now + duration
                end
                hooks.onTell(encounterId, {
                    sourceId = enemyId, tellId = tellId, duration = duration, startedAt = now, center = center,
                })
            end,
            hit = function(enemyId: string, amount: number, canParry: boolean, who: any?)
                -- Two hits can land in one step, and the first may have ended the encounter.
                local encounter = encounterOf[enemyId]
                local enemy = if encounter then findEnemy(encounter, enemyId) else nil
                if enemy then
                    local force = if enemy.rally then enemy.rally.force else 1
                    hooks.hitTarget(encounterId, if force == 1 then amount else math.round(amount * force), enemyId, canParry, who)
                end
            end,
            summon = function(enemyId: string, archetypeId: string, count: number)
                local encounter = encounterOf[enemyId]
                if encounter then
                    summon(encounter, archetypeId, count)
                end
            end,
            helpersOf = function(enemyId: string): number
                local encounter = encounterOf[enemyId]
                local coming = if encounter then encounter.coming else nil
                return if encounter then #encounter.enemies - 1 + (if coming then #coming.points else 0) else 0
            end,
            strengthOf = function(enemyId: string): number
                local encounter = encounterOf[enemyId]
                return if encounter then encounter.strength else 1
            end,
            isHurt = function(enemyId: string, radius: number, share: number): boolean
                for _, enemy in hurtNear(enemyId, radius) do
                    if enemy.maxHealth - enemy.health >= enemy.maxHealth * share / 2 then
                        return true
                    end
                end
                return false
            end,
            mend = function(enemyId: string, radius: number, share: number)
                for _, enemy in hurtNear(enemyId, radius) do
                    enemy.health = math.min(enemy.maxHealth, enemy.health + math.round(enemy.maxHealth * share))
                end
            end,
            hasFriend = function(enemyId: string, radius: number, shape: "Bond" | "Rally"): boolean
                for _, enemy in friendsNear(enemyId, radius) do
                    if (if shape == "Bond" then enemy.bond else enemy.rally) == nil then
                        return true
                    end
                end
                return false
            end,
            -- The one with the most health left, because it will be there the longest.
            bond = function(enemyId: string, radius: number, share: number, seconds: number)
                local best: Enemy? = nil
                for _, enemy in friendsNear(enemyId, radius) do
                    if not enemy.bond and (not best or enemy.health > best.health) then
                        best = enemy
                    end
                end
                if best then
                    best.bond = { from = enemyId, share = share, endsAt = world.now() + seconds }
                    world.aura(best.id, "Bond", world.now() + seconds, enemyId)
                end
            end,
            unbind = function(enemyId: string)
                local encounter = encounterOf[enemyId]
                if encounter then
                    release(encounter, "Bond", enemyId)
                end
            end,
            rally = function(enemyId: string, radius: number, seconds: number, speed: number, force: number)
                for _, enemy in friendsNear(enemyId, radius) do
                    enemy.rally = { from = enemyId, speed = speed, force = force, endsAt = world.now() + seconds }
                    world.aura(enemy.id, "Rally", world.now() + seconds, enemyId)
                end
            end,
        }
        return senses
    end

    local function flatDistance(from: vector, to: vector): number
        return vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z))
    end

    -- One step of the smoothed walk of somebody who moved by `moved`.
    local function walked(velocity: vector, moved: vector, seconds: number): vector
        local speed = vector.magnitude(moved) / seconds
        if vector.magnitude(moved) > Tuning.placedDistance then
            return vector.zero
        elseif speed <= TOP_SPEED then
            return velocity + (moved / seconds - velocity) * math.min(seconds / SMOOTH_SECONDS, 1)
        end
        return velocity
    end

    local function watchOthers(encounter: Encounter, now: number)
        local getPeople = hooks.getPeople
        if not getPeople then
            return
        end
        local senses, before = encounter.senses, encounter.others
        local others: { Reach.Person } = {}
        local seen: { [any]: { position: vector, velocity: vector, at: number } } = {}
        senses.who = nil
        for _, one in getPeople(encounter.id) do
            if one.isPrey then
                senses.who = one.who
                continue
            end
            local known = before[one.who]
            local velocity = vector.zero
            if known and now > known.at then
                local moved = vector.create(one.position.x - known.position.x, 0, one.position.z - known.position.z)
                velocity = walked(known.velocity, moved, now - known.at)
            end
            seen[one.who] = { position = one.position, velocity = velocity, at = now }
            local person: Reach.Person = { who = one.who, position = one.position, velocity = velocity }
            table.insert(others, person)
        end
        senses.others, encounter.others = others, seen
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
            senses.velocity = walked(senses.velocity, moved, seconds)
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
        local coming = encounter.coming
        if coming and now >= coming.at then
            dropComing(encounter)
            for _, point in coming.points do
                addEnemy(encounter, coming.archetypeId, point)
            end
        end
        watchTarget(encounter, now)
        watchOthers(encounter, now)
        release(encounter, "Bond")
        release(encounter, "Rally")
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
    -- Everybody in a room can hit every enemy in it.
    local function getTargets(room: string): { CombatService.Target }
        local targets: { CombatService.Target } = {}
        for _, encounter in inRoom(room) do
            for _, enemy in encounter.enemies do
                local pose = world.getPose(enemy.id)
                if pose then
                    table.insert(targets, { id = enemy.id, position = pose.position })
                end
            end
        end
        return targets
    end

    -- A boss changes its phase at a share of its own health, not of the team's.
    local function tellHealth(encounter: Encounter, enemy: Enemy)
        enemy.kind.damaged(enemy.brain, if enemy.kind.isBoss then enemy.health / encounter.strength else enemy.health)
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
        share *= if enemy.bond then enemy.bond.share else 1
        enemy.health = math.max(0, enemy.health - (if share == 1 then amount else math.round(amount * share)))
        if enemy.health > 0 then
            tellHealth(encounter, enemy)
            return "Hit"
        end
        kill(encounter, enemyId)
        return "Killed"
    end

    local function stagger(enemyId: string, seconds: number): boolean
        local encounter, now = encounterOf[enemyId], world.now()
        local enemy = if encounter then findEnemy(encounter, enemyId) else nil
        if not enemy then
            return false
        elseif enemy.staggeredUntil and now + seconds <= enemy.staggeredUntil then
            -- It is staggered for longer already.
            return true
        elseif enemy.kind.stagger(enemy.brain, world, seconds, now) then
            enemy.staggeredUntil = now + seconds
            return true
        end
        return false
    end

    local function slow(enemyId: string, multiplier: number, seconds: number, by: any?)
        local encounter = encounterOf[enemyId]
        local enemy = if encounter then findEnemy(encounter, enemyId) else nil
        if not enemy then
            return
        end
        local slows: Slows, who = enemy.slows or {}, by or "nobody"
        enemy.slows = slows
        local new: Slow = { multiplier = multiplier, endsAt = world.now() + seconds }
        local known = slows[who]
        if seconds <= 0 then
            slows[who] = nil :: any
        elseif known and new.endsAt < known.long.endsAt then
            known.short = new
        else
            slows[who] = { long = new, short = if known then known.short else nil }
        end
    end

    local combatAccess: CombatService.Enemies = { getTargets = getTargets, damage = damage, stagger = stagger, slow = slow }
    local service = { Enemies = combatAccess }

    function service.SpawnEncounter(encounterId: string, floor: number, seed: number, options: Options?): CombatService.Result
        if type(encounterId) ~= "string" or encounterId == "" or type(floor) ~= "number" then
            return { ok = false, reason = "Invalid" }
        elseif type(seed) ~= "number" or not (math.abs(seed) < math.huge) then
            return { ok = false, reason = "Invalid" }
        elseif encounters[encounterId] then
            return { ok = false, reason = "Duplicate" }
        end
        local given = if options and options.waves then options.waves else waves
        local isLearning = not given and hooks.isLearning ~= nil and hooks.isLearning(encounterId, floor)
        local authored = if given then { waves = given } elseif isLearning then Tuning.firstRun else Tuning.encounterAt(floor)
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
            room = if options and options.room then options.room else encounterId,
            strength = if options and options.strength then options.strength else 1,
            away = nil,
            floor = floor,
            waves = authored.waves,
            wavesSpawned = 0,
            startedAt = world.now(),
            enemies = {},
            enemiesSpawned = 0,
            coming = nil,
            senses = newSenses(encounterId, random, if pressures then pressures[floor] or Tuning.calm else Tuning.pressureAt(floor)),
            seenTime = world.now(),
            others = {},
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
        dropComing(encounter)
        for _, enemy in encounter.enemies do
            encounterOf[enemy.id] = nil
            world.removeBody(enemy.id, false)
        end
        encounter.enemies = {}
    end

    -- A boss is one enemy for a whole team. Everything else comes once for every player.
    function service.HasBoss(floor: number): boolean
        local encounter = Tuning.encounterAt(floor)
        local waves: { Tuning.Wave } = if encounter then encounter.waves else {}
        for _, wave in waves do
            local slots: { Tuning.Slot } = wave.slots or {}
            for _, slot in slots do
                if Kinds[slot.kind].isBoss then
                    return true
                end
            end
        end
        return false
    end

    -- The health of a boss for another number of players.
    local function rescale(boss: { health: number, maxHealth: number, origin: Origin? }, from: number, to: number)
        local origin: Origin = boss.origin or { health = boss.health, maxHealth = boss.maxHealth, strength = from, shown = boss.health }
        if origin.shown ~= boss.health then
            -- It was hit since.
            origin = { health = boss.health, maxHealth = boss.maxHealth, strength = from, shown = boss.health }
        end
        local by = to / origin.strength
        boss.maxHealth, boss.health = math.round(origin.maxHealth * by), math.max(1, math.round(origin.health * by))
        origin.shown = boss.health
        boss.origin = origin
    end

    -- A player of this room fell or came back. A boss keeps the share of its health that it had.
    function service.SetStrength(encounterId: string, strength: number)
        local encounter = encounters[encounterId]
        if not encounter or strength < 1 or strength == encounter.strength then
            return
        end
        local before = encounter.strength
        encounter.strength = strength
        local away = encounter.away
        local kept: { Held } = if away then away.enemies else {}
        for _, held in kept do
            if Kinds[held.archetypeId].isBoss then
                rescale(held :: any, before, strength)
            end
        end
        -- The boss itself hears nothing of it: the share it has left is the same, and it takes any word for a blow.
        for _, enemy in encounter.enemies do
            if enemy.kind.isBoss then
                rescale(enemy :: any, before, strength)
            end
        end
    end

    -- The player of this encounter is gone. So is everything that came for them, without a clear signal.
    function service.Withdraw(encounterId: string)
        local encounter = encounters[encounterId]
        if not encounter or encounter.away then
            return
        end
        local away: Away = { since = world.now(), enemies = {} }
        dropComing(encounter)
        for _, enemy in encounter.enemies do
            table.insert(away.enemies, { archetypeId = enemy.archetypeId, health = enemy.health, maxHealth = enemy.maxHealth, origin = enemy.origin })
            encounterOf[enemy.id] = nil
            world.removeBody(enemy.id, false)
        end
        encounter.enemies = {}
        encounter.away = away
    end

    -- They are back, and so is what was left of it.
    function service.Return(encounterId: string)
        local encounter = encounters[encounterId]
        local away = if encounter then encounter.away else nil
        if not encounter or not away then
            return
        end
        encounter.away = nil
        encounter.startedAt += world.now() - away.since
        local points = world.getSpawnPoints(encounter.id, encounter.floor)
        local free = freePoints(encounter, points, #away.enemies)
        for _, held in away.enemies do
            if #free == 0 then
                free = freePoints(encounter, points, #points)
            end
            addEnemy(encounter, held.archetypeId, takeSpawnPoint(encounter, points, free))
            local enemy = encounter.enemies[#encounter.enemies]
            enemy.health, enemy.maxHealth, enemy.origin = held.health, held.maxHealth, held.origin
            if held.health < held.maxHealth then
                tellHealth(encounter, enemy)
            end
        end
    end

    function service.GetAliveCount(encounterId: string): number
        local encounter = encounters[encounterId]
        return if encounter then #encounter.enemies else 0
    end

    -- Living enemies of a whole room for RunChanged.enemies (C09).
    function service.GetSnapshots(room: string): { Snapshot }
        local snapshots: { Snapshot } = {}
        for _, encounter in inRoom(room) do
            for _, enemy in encounter.enemies do
                table.insert(snapshots, {
                    enemyId = enemy.id,
                    archetypeId = enemy.archetypeId,
                    health = enemy.health,
                    maxHealth = enemy.maxHealth,
                    isBoss = enemy.kind.isBoss,
                })
            end
        end
        return snapshots
    end

    function service.Step()
        local now = world.now()
        for id, encounter in table.clone(encounters) do
            if encounters[id] == encounter and not encounter.away then
                stepEncounter(encounter, now)
            end
        end
    end

    return service
end

return table.freeze({ new = new, seededRandom = seededRandom })
