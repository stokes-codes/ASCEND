--!strict
-- Owns runtime combat for every player: state, attacks, Burn, incoming hits and defeat.
-- The world (characters, clock, latency) and enemies are passed in, so this file has no Roblox instances.
-- Step runs once per server frame. Nothing here yields.
local HitShape = require("./HitShape")
local PlayerCombat = require("./PlayerCombat")
local Tuning = require("./Tuning")

-- Player instances are only used as keys and handed back to the world.
type Player = any
export type Pose = { position: vector, facing: vector }
export type World = {
    now: () -> number,
    -- nil while the character is missing or still loading.
    getPose: (player: Player) -> Pose?,
    getPing: (player: Player) -> number,
    dash: (player: Player, direction: vector, distance: number, duration: number) -> (),
    setMoveMultiplier: (player: Player, multiplier: number) -> (),
    -- Must return at once and load the character in the background.
    spawnCharacter: (player: Player) -> (),
    -- Sets how much mana a player can hold. Without it everybody holds the full amount.
    getLevel: ((player: Player) -> number?)?,
    -- What level and armor multiply damage with. Without it everybody fights at plain strength.
    getBoost: ((player: Player) -> Boost)?,
}
export type Boost = { dealt: number, taken: number }
export type Target = { id: string, position: vector }
-- C19: internal to the gameplay folders, not a shared contract.
export type Enemies = {
    -- Living enemies of one encounter.
    getTargets: (encounterId: string) -> { Target },
    -- `from` is where the attacker stood. Burn has none.
    damage: (enemyId: string, amount: number, from: vector?) -> "Hit" | "Killed" | "Gone",
    -- Decides itself whether this enemy can be staggered.
    stagger: (enemyId: string, seconds: number) -> (),
}
type Attack = {
    id: string,
    shape: PlayerCombat.LiveAttack,
    aim: vector,
    startsAt: number,
    endsAt: number,
    struck: boolean,
    hitIds: { [string]: boolean },
}
type Burning = { damage: number, interval: number, ticksLeft: number, nextTickAt: number }
type PendingHit = {
    amount: number, sourceId: string, frontal: boolean, canParry: boolean?, hitAt: number, resolveAt: number, grace: number,
}
type Record = {
    state: PlayerCombat.State,
    encounterId: string?,
    -- Whether an action was accepted since the encounter was bound.
    hasActed: boolean?,
    attack: Attack?,
    burns: { [string]: Burning },
    hits: { PendingHit },
    moveMultiplier: number?,
}
type CombatState = {
    health: number,
    maxHealth: number,
    mana: number,
    maxMana: number,
    isDodging: boolean,
    isParrying: boolean,
    isBlocking: boolean,
    isStunned: boolean,
    hasIFrames: boolean,
    activeStatuses: { string },
}
type Reason = PlayerCombat.Reason | "Invalid" | "Duplicate" | "WrongPhase"
export type Result = { ok: true } | { ok: false, reason: Reason }
type DamageResult =
    { ok: true, hitEnemyIds: { string }, killedEnemyIds: { string } }
    | { ok: false, reason: Reason }

local PLAIN: Boost = { dealt = 1, taken = 1 }

local function fail(reason: Reason): { ok: false, reason: Reason }
    return { ok = false, reason = reason }
end

local function new(world: World, enemies: Enemies, onPlayerDefeated: (player: Player, encounterId: string) -> ())
    local records: { [Player]: Record } = {}
    local nextAttack = 0

    local function maxManaOf(player: Player): number?
        local getLevel = world.getLevel
        -- A profile that is still loading counts as a new player.
        return if getLevel then PlayerCombat.maxManaAt(getLevel(player) or 1) else nil
    end

    local function maxHealthOf(player: Player): number?
        local getLevel = world.getLevel
        return if getLevel then PlayerCombat.maxHealthAt(getLevel(player) or 1) else nil
    end

    local function boostOf(player: Player): Boost
        local getBoost = world.getBoost
        return if getBoost then getBoost(player) else PLAIN
    end

    -- Whole points, so health bars and damage numbers agree. A hit that did something still does.
    local function scaled(amount: number, by: number): number
        return if by == 1 or amount <= 0 then amount else math.max(1, math.round(amount * by))
    end

    local function followLevel(player: Player, record: Record)
        local maxMana = maxManaOf(player)
        if maxMana and maxMana ~= record.state.maxMana then
            PlayerCombat.setMaxMana(record.state, maxMana)
        end
        local maxHealth = maxHealthOf(player)
        if maxHealth and maxHealth ~= record.state.maxHealth then
            PlayerCombat.setMaxHealth(record.state, maxHealth)
        end
    end

    local function syncMovement(player: Player, record: Record)
        local state = record.state
        local multiplier = if state.dead then 0 elseif state.blocking then Tuning.Block.moveMultiplier else 1
        if record.moveMultiplier ~= multiplier then
            record.moveMultiplier = multiplier
            world.setMoveMultiplier(player, multiplier)
        end
    end

    local function dropCombat(record: Record)
        record.attack = nil
        record.burns = {}
        record.hits = {}
    end

    local function defeat(player: Player, record: Record)
        local encounterId = record.encounterId
        dropCombat(record)
        syncMovement(player, record)
        if encounterId then
            onPlayerDefeated(player, encounterId)
        end
    end

    -- Hits each enemy at most once per attack. Damaging the last enemy may end the encounter from inside
    -- this loop, so it stops as soon as the attack is no longer the player's current one.
    local function strike(player: Player, record: Record, attack: Attack, now: number): DamageResult
        local hitEnemyIds: { string }, killedEnemyIds: { string } = {}, {}
        local pose, encounterId = world.getPose(player), record.encounterId
        attack.struck = true
        if pose and encounterId then
            local shape = attack.shape
            local dealt = boostOf(player).dealt
            for _, target in enemies.getTargets(encounterId) do
                if record.attack ~= attack then
                    break
                end
                if not attack.hitIds[target.id]
                    and HitShape.inArc(pose.position, attack.aim, target.position, shape.reach, shape.arcDegrees)
                then
                    attack.hitIds[target.id] = true
                    local outcome = enemies.damage(target.id, scaled(shape.damage, dealt), pose.position)
                    if outcome ~= "Gone" then
                        table.insert(hitEnemyIds, target.id)
                    end
                    if outcome == "Killed" then
                        table.insert(killedEnemyIds, target.id)
                    elseif outcome == "Hit" and shape.burn and record.attack == attack then
                        record.burns[target.id] = {
                            damage = scaled(shape.burn.damagePerTick, dealt),
                            interval = shape.burn.tickInterval,
                            ticksLeft = shape.burn.ticks,
                            nextTickAt = now + shape.burn.tickInterval,
                        }
                    end
                end
            end
        end
        return { ok = true, hitEnemyIds = hitEnemyIds, killedEnemyIds = killedEnemyIds }
    end

    local function settleAttack(player: Player, record: Record, now: number)
        local attack = record.attack
        if not attack or now < attack.startsAt then
            return
        end
        -- After a stall the window may already be over. It still lands once.
        if now < attack.endsAt or not attack.struck then
            strike(player, record, attack, now)
        end
        if now >= attack.endsAt and record.attack == attack then
            record.attack = nil
        end
    end

    local function settleHits(player: Player, record: Record, now: number)
        while record.hits[1] and record.hits[1].resolveAt <= now do
            local hit = table.remove(record.hits, 1) :: PendingHit
            local result = PlayerCombat.resolveHit(record.state, hit, hit.grace)
            if result.outcome == "Parried" and result.stagger then
                enemies.stagger(hit.sourceId, result.stagger)
            elseif result.killed then
                defeat(player, record)
            end
        end
    end

    local function settleBurns(record: Record, now: number)
        local burns = record.burns
        for enemyId, burn in burns do
            while burn.ticksLeft > 0 and burn.nextTickAt <= now do
                burn.ticksLeft -= 1
                burn.nextTickAt += burn.interval
                if enemies.damage(enemyId, burn.damage) ~= "Hit" then
                    burn.ticksLeft = 0
                end
                if record.burns ~= burns then
                    return
                end
            end
            if burn.ticksLeft == 0 then
                burns[enemyId] = nil
            end
        end
    end

    -- Brings one player up to now. Callbacks may unbind, respawn or remove the player at any point.
    local function settle(player: Player, record: Record, now: number)
        PlayerCombat.advance(record.state, now)
        followLevel(player, record)
        -- Owner decision: a win beats a defeat in the same step. So everything that can kill an enemy goes first, and
        -- a clear drops the hits that are still waiting.
        settleAttack(player, record, now)
        settleBurns(record, now)
        settleHits(player, record, now)
        if records[player] == record then
            syncMovement(player, record)
        end
    end

    local function beginAttack(record: Record, shape: PlayerCombat.LiveAttack, aim: vector, now: number)
        nextAttack += 1
        record.attack = {
            id = "attack-" .. nextAttack,
            shape = shape,
            aim = aim,
            startsAt = now + shape.windup,
            endsAt = now + shape.windup + shape.active,
            struck = false,
            hitIds = {},
        }
    end

    local service = {}

    -- Takes a CombatAction the network adapter already validated and rate limited. Never pass a raw payload here.
    function service.HandleAction(player: Player, action: any): Result
        local now = world.now()
        if records[player] then
            settle(player, records[player], now)
        end
        local record = records[player]
        if not record then
            return fail("Unavailable")
        end
        local state = record.state
        local request = {
            actionId = action.actionId,
            aim = action.aim,
            released = action.released == true,
            requestId = action.requestId,
        }
        if not request.released and not state.dead then
            if not record.encounterId then
                return fail("WrongPhase")
            elseif not world.getPose(player) then
                return fail("Unavailable")
            end
        end

        local result = PlayerCombat.tryAction(state, request, now)
        if not result.ok then
            return fail(result.reason)
        end
        if not result.ignored then
            record.attack = nil
        end
        if not request.released and record.encounterId then
            record.hasActed = true
        end
        if result.attack then
            beginAttack(record, result.attack, request.aim, now)
        elseif result.dash then
            world.dash(player, result.dash.direction, result.dash.distance, result.dash.duration)
        end
        syncMovement(player, record)
        return { ok = true }
    end

    -- Step calls the same code during the active window, so callers do not have to.
    function service.ApplyDamage(attackId: string): DamageResult
        local now = world.now()
        for player, record in records do
            local attack = record.attack
            if attack and attack.id == attackId then
                if now < attack.startsAt then
                    return fail("Unavailable")
                elseif now >= attack.endsAt and attack.struck then
                    break
                end
                return strike(player, record, attack, now)
            end
        end
        return fail("Invalid")
    end

    function service.GetCombatState(player: Player): CombatState?
        local record = records[player]
        if not record then
            return nil
        end
        followLevel(player, record)
        local flags = PlayerCombat.flags(record.state, world.now())
        return {
            health = record.state.health,
            maxHealth = record.state.maxHealth,
            mana = record.state.mana,
            maxMana = record.state.maxMana,
            isDodging = flags.isDodging,
            isParrying = flags.isParrying,
            isBlocking = flags.isBlocking,
            -- Nothing in Slice 0 stuns a player.
            isStunned = false,
            hasIFrames = flags.hasIFrames,
            activeStatuses = {},
        }
    end

    -- StateChanged needs cooldowns, but the approved CombatState has no field for them.
    function service.GetCooldownEndsAt(player: Player): { [string]: number }?
        local record = records[player]
        return if record then table.clone(record.state.cooldownEndsAt) else nil
    end

    -- Queues the hit for the player's latency grace, so a parry pressed in time still counts.
    -- canParry is internal, like GetEncounterPlayer: the approved contract has the first three only.
    function service.ApplyIncomingDamage(player: Player, amount: number, sourceId: string, canParry: boolean?): Result
        local record = records[player]
        if not record then
            return fail("Unavailable")
        elseif type(amount) ~= "number" or not (amount >= 0 and amount < math.huge) then
            return fail("Invalid")
        elseif type(sourceId) ~= "string" or sourceId == "" then
            return fail("Invalid")
        elseif record.state.dead then
            return fail("Dead")
        elseif not record.encounterId then
            return fail("WrongPhase")
        end
        local now = world.now()
        local pose = world.getPose(player)
        local frontal = false
        if pose then
            for _, target in enemies.getTargets(record.encounterId) do
                if target.id == sourceId then
                    frontal = HitShape.inArc(
                        pose.position, pose.facing, target.position, math.huge, Tuning.Player.guardArcDegrees
                    )
                end
            end
        end
        local ping = world.getPing(player)
        local grace = if ping > 0 then math.min(ping, Tuning.Parry.maxLatencyGrace) else 0
        table.insert(record.hits, {
            amount = scaled(amount, boostOf(player).taken),
            sourceId = sourceId,
            frontal = frontal,
            canParry = canParry ~= false,
            hitAt = now,
            resolveAt = now + grace,
            grace = grace,
        })
        return { ok = true }
    end

    -- In an encounter and alive. Internal, like GetEncounterPlayer.
    function service.IsFighting(player: Player): boolean
        local record = records[player]
        return record ~= nil and record.encounterId ~= nil and not record.state.dead
    end

    -- The living player bound to an encounter. Internal: enemies use it to find and hit their target.
    function service.GetEncounterPlayer(encounterId: string): Player?
        for player, record in records do
            if record.encounterId == encounterId and not record.state.dead then
                return player
            end
        end
        return nil
    end

    -- Whether the living player bound to an encounter has attacked, dodged, parried or blocked in it.
    -- Internal: enemies wake up on it.
    function service.HasActed(encounterId: string): boolean
        local player = service.GetEncounterPlayer(encounterId)
        return player ~= nil and records[player].hasActed == true
    end

    function service.BindEncounter(player: Player, encounterId: string): Result
        local record = records[player]
        if not record then
            return fail("Unavailable")
        elseif type(encounterId) ~= "string" or encounterId == "" then
            return fail("Invalid")
        elseif record.state.dead then
            return fail("Dead")
        elseif record.encounterId == encounterId then
            return fail("Duplicate")
        elseif record.encounterId then
            return fail("Conflict")
        end
        for _, other in records do
            if other.encounterId == encounterId then
                return fail("Conflict")
            end
        end
        record.encounterId = encounterId
        record.hasActed = nil
        followLevel(player, record)
        PlayerCombat.refill(record.state)
        return { ok = true }
    end

    function service.UnbindEncounter(player: Player, encounterId: string): Result
        local record = records[player]
        if not record or not record.encounterId then
            return fail("Unavailable")
        elseif record.encounterId ~= encounterId then
            return fail("Invalid")
        end
        record.encounterId = nil
        dropCombat(record)
        PlayerCombat.stop(record.state, world.now())
        syncMovement(player, record)
        return { ok = true }
    end

    function service.CleanupPlayer(player: Player)
        local record = records[player]
        if record then
            dropCombat(record)
            records[player] = nil
        end
    end

    -- Always starts fresh and outside any encounter. Tower binds the next one.
    function service.SpawnPlayer(player: Player)
        service.CleanupPlayer(player)
        local record: Record = { state = PlayerCombat.new(world.now(), maxManaOf(player), maxHealthOf(player)), burns = {}, hits = {} }
        records[player] = record
        world.spawnCharacter(player)
        syncMovement(player, record)
    end

    -- The character died outside combat rules, for example by falling out of the world.
    function service.HandleCharacterLost(player: Player)
        local record = records[player]
        if not record or record.state.dead then
            return
        elseif record.encounterId then
            PlayerCombat.kill(record.state)
            defeat(player, record)
        else
            service.SpawnPlayer(player)
        end
    end

    function service.Step()
        local now = world.now()
        for player, record in table.clone(records) do
            if records[player] == record then
                settle(player, record, now)
            end
        end
    end

    return service
end

return table.freeze({ new = new })
