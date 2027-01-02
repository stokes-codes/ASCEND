--!strict
-- Owns runtime combat for every player: state, attacks, Burn, incoming hits and defeat.
-- The world (characters, clock, latency) and enemies are passed in, so this file has no Roblox instances.
-- Step runs once per server frame. Nothing here yields.
local HitShape = require("./HitShape")
local PlayerCombat = require("./PlayerCombat")
local Practice = require("./Practice")
local SkillAim = require("./SkillAim")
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
    -- Optional single-floor / single-wave passive boost card modifier.
    getBoon: ((player: Player) -> BoonModifier?)?,
    -- The skills this player opened (src/shared/Skills.luau). Without it there is only the Slice 0 set.
    getSkills: ((player: Player) -> { [string]: PlayerCombat.Skill })?,
    -- How much Chill one sword hit of this player adds. Without it none.
    getBasicChill: ((player: Player) -> number)?,
    -- A dodge or parry of this player stopped an attack.
    onDeed: ((player: Player, deed: "Evaded" | "Parried") -> ())?,
    -- This player is back in the fight, and nothing hurts them for so long.
    onSafe: ((player: Player, seconds: number) -> ())?,
    -- The server accepted a move, so everybody may see it: the action, for the sword with the number of the hit. "End" when a
    -- guard went down without another move.
    onMove: ((player: Player, name: string, aim: vector) -> ())?,
}
-- `blade` is what is left of a dull sword. Skills do not use it.
export type Boost = { dealt: number, taken: number, blade: number? }
export type BoonModifier = {
    id: string,
    floor: number,
    mode: string,
    regenPerTick: number,
    regenInterval: number,
    lifestealPerHit: number,
    meleeMultiplier: number,
    skillMultiplier: number,
    finisherMultiplier: number,
    finisherStagger: number,
    takenMultiplier: number,
    dodgeDistanceMultiplier: number,
    parryStaggerMultiplier: number,
    parryBonusMana: number,
    manaRegenMultiplier: number,
    skillCooldownMultiplier: number,
    critChance: number,
    critMultiplier: number,
    secondWindSafeSeconds: number,
    consumeSecondWind: (() -> number?)?,
}
export type Target = { id: string, position: vector }
-- C19: internal to the gameplay folders, not a shared contract.
export type Enemies = {
    -- Living enemies of one encounter.
    getTargets: (encounterId: string) -> { Target },
    -- `from` is where the attacker stood. Burn has none.
    damage: (enemyId: string, amount: number, from: vector?) -> "Hit" | "Killed" | "Gone",
    -- Decides itself whether this enemy can be staggered, and says so.
    stagger: (enemyId: string, seconds: number) -> boolean,
    -- Multiplies its walking speed. A shorter one lies on top of a longer one, and zero seconds end both. `by` is only compared:
    -- everybody has their own on an enemy, and the strongest counts.
    slow: (enemyId: string, multiplier: number, seconds: number, by: any?) -> (),
}
type Attack = {
    id: string,
    shape: PlayerCombat.LiveAttack,
    aim: vector,
    -- Where the player stood at the key press, and where a placed area lands.
    from: vector?,
    middle: vector?,
    startsAt: number,
    endsAt: number,
    struck: boolean,
    hitIds: { [string]: boolean },
}
-- Burning or frozen ground.
type Ground = {
    skill: PlayerCombat.Skill, from: vector, aim: vector, middle: vector?,
    damage: number, interval: number, chill: number, ticksLeft: number, nextTickAt: number,
}
type Chill = { stacks: number, endsAt: number }
type Burning = { damage: number, interval: number, ticksLeft: number, nextTickAt: number }
type PendingHit = {
    amount: number, sourceId: string, frontal: boolean, canParry: boolean?, hitAt: number, resolveAt: number, grace: number,
}
type Record = {
    state: PlayerCombat.State,
    encounterId: string?,
    -- Whether an action was accepted since the encounter was bound.
    hasActed: boolean?,
    -- Everybody was told that this guard is up.
    guarding: boolean?,
    -- How long nothing hurts the player once they are in the next fight.
    safeSeconds: number?,
    attack: Attack?,
    burns: { [string]: Burning },
    hits: { PendingHit },
    moveMultiplier: number?,
    grounds: { Ground },
    chills: { [string]: Chill },
    storm: { endsAt: number, speed: number, bonus: number, dodge: number }?,
    critCarry: number?,
    nextRegenAt: number?,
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

local CHILL_FULL, CHILL_SECONDS, FREEZE_SECONDS = 5, 4, 1
local CHILL_SLOW = 0.06
-- What five Chill do to an enemy that cannot freeze.
local DEEP_SLOW, DEEP_SLOW_SECONDS, CHILL_KEPT = 0.60, 1, 2
-- What Iceguard does to whoever hit it.
local WARD_CHILL = 2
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

    local function boonOf(player: Player): BoonModifier?
        local getBoon = world.getBoon
        return if getBoon then getBoon(player) else nil
    end

    -- Whole points, so health bars and damage numbers agree. A hit that did something still does.
    local function scaled(amount: number, by: number): number
        return if by == 1 or amount <= 0 then amount else math.max(1, math.round(amount * by))
    end

    local function applyCrit(record: Record, boon: BoonModifier?, amount: number): number
        if not boon or boon.critChance <= 0 or amount <= 0 then
            return amount
        end
        local carry = (record.critCarry or 0) + boon.critChance
        if carry >= 1 then
            record.critCarry = carry - 1
            return scaled(amount, boon.critMultiplier)
        end
        record.critCarry = carry
        return amount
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
        local multiplier = if state.dead then 0 elseif state.blocking then Tuning.Block.moveMultiplier elseif record.storm then record.storm.speed else 1
        if record.moveMultiplier ~= multiplier then
            record.moveMultiplier = multiplier
            world.setMoveMultiplier(player, multiplier)
        end
        if record.guarding and not state.blocking then
            record.guarding = nil
            if world.onMove then
                world.onMove(player, "End", vector.create(0, 0, -1))
            end
        end
    end

    local function dropCombat(record: Record)
        record.attack = nil
        record.burns = {}
        record.hits = {}
        record.grounds = {}
        record.chills = {}
        record.storm = nil
        record.critCarry = nil
        record.nextRegenAt = nil
    end

    local function defeat(player: Player, record: Record)
        local encounterId = record.encounterId
        dropCombat(record)
        syncMovement(player, record)
        if encounterId then
            onPlayerDefeated(player, encounterId)
        end
    end

    -- Every Chill slows an enemy. Five freeze it and start over. One that cannot freeze gets a deep slow and keeps two.
    local function chill(record: Record, enemyId: string, stacks: number, now: number, freeze: number?)
        if stacks <= 0 then
            return
        end
        local known = record.chills[enemyId]
        local total = stacks + (if known and now < known.endsAt then known.stacks else 0)
        local full = total >= CHILL_FULL
        if full and enemies.stagger(enemyId, freeze or FREEZE_SECONDS) then
            record.chills[enemyId] = nil
            enemies.slow(enemyId, 1, 0, record)
            return
        end
        local kept = if full then CHILL_KEPT else total
        record.chills[enemyId] = { stacks = kept, endsAt = now + CHILL_SECONDS }
        enemies.slow(enemyId, 1 - CHILL_SLOW * kept, CHILL_SECONDS, record)
        if full then
            enemies.slow(enemyId, DEEP_SLOW, DEEP_SLOW_SECONDS, record)
        end
    end

    local function ignite(record: Record, enemyId: string, burn: Tuning.Burn, dealt: number, now: number)
        record.burns[enemyId] = {
            damage = scaled(burn.damagePerTick, dealt),
            interval = burn.tickInterval,
            ticksLeft = burn.ticks,
            nextTickAt = now + burn.tickInterval,
        }
    end

    -- A skill lands once, all at once. The rules for the end of an encounter are those of `strike`.
    local function cast(player: Player, record: Record, attack: Attack, skill: PlayerCombat.Skill, now: number): DamageResult
        local hitEnemyIds: { string }, killedEnemyIds: { string } = {}, {}
        local pose, encounterId = world.getPose(player), record.encounterId
        attack.struck = true
        if not pose or not encounterId then
            return { ok = true, hitEnemyIds = hitEnemyIds, killedEnemyIds = killedEnemyIds }
        end
        -- The body turns with the camera until the strike, and that is where the player sees it go.
        local from, aim = pose.position, attack.aim
        local flat = vector.create(pose.facing.x, 0, pose.facing.z)
        if skill.dash then
            from = attack.from or from
        elseif vector.magnitude(flat) > 1e-3 then
            aim = vector.normalize(flat)
        end
        local targets = enemies.getTargets(encounterId)
        local middle = attack.middle
        if skill.shape == "area" and not middle then
            middle = SkillAim.center(from, aim, targets, skill.reach)
        end
        local boon = boonOf(player)
        local dealt = boostOf(player).dealt * (if boon then boon.skillMultiplier else 1)
        if skill.storm then
            record.storm = { endsAt = now + skill.storm.seconds, speed = skill.storm.speed, bonus = skill.storm.bonus, dodge = skill.storm.dodge }
        end
        if skill.ward then
            PlayerCombat.ward(record.state, skill.ward.share, now + skill.ward.seconds)
        end
        local field = skill.field
        if field then
            table.insert(record.grounds, {
                skill = skill, from = from, aim = aim, middle = middle, damage = scaled(field.damage, dealt),
                interval = field.interval, chill = field.chill, ticksLeft = field.ticks, nextTickAt = now + field.interval,
            })
        end
        if skill.damage <= 0 then
            return { ok = true, hitEnemyIds = hitEnemyIds, killedEnemyIds = killedEnemyIds }
        end
        for _, target in SkillAim.reached(skill, from, aim, middle, targets) do
            if record.attack ~= attack then
                break
            end
            local outcome = enemies.damage(target.id, applyCrit(record, boon, scaled(target.damage, dealt)), pose.position)
            if outcome ~= "Gone" then
                table.insert(hitEnemyIds, target.id)
            end
            if outcome == "Killed" then
                table.insert(killedEnemyIds, target.id)
            elseif outcome == "Hit" and record.attack == attack then
                if skill.burn then
                    ignite(record, target.id, skill.burn, dealt, now)
                end
                if skill.chill then
                    chill(record, target.id, skill.chill, now, skill.freeze)
                end
                if skill.stagger then
                    enemies.stagger(target.id, skill.stagger)
                end
            end
        end
        return { ok = true, hitEnemyIds = hitEnemyIds, killedEnemyIds = killedEnemyIds }
    end

    -- Hits each enemy at most once per attack. Damaging the last enemy may end the encounter from inside
    -- this loop, so it stops as soon as the attack is no longer the player's current one.
    local function strike(player: Player, record: Record, attack: Attack, now: number): DamageResult
        local skill = attack.shape.skill
        if skill then
            return if attack.struck then { ok = true, hitEnemyIds = {}, killedEnemyIds = {} } else cast(player, record, attack, skill, now)
        end
        local hitEnemyIds: { string }, killedEnemyIds: { string } = {}, {}
        local pose, encounterId = world.getPose(player), record.encounterId
        attack.struck = true
        if pose and encounterId then
            local shape = attack.shape
            local boost = boostOf(player)
            local boon = boonOf(player)
            local dealt = boost.dealt
                * (if shape.isBlow then boost.blade or 1 else 1)
                * (if boon then boon.meleeMultiplier else 1)
                * (if shape.isFinisher and boon then boon.finisherMultiplier else 1)
            local bonus = if record.storm then record.storm.bonus else 0
            for _, target in enemies.getTargets(encounterId) do
                if record.attack ~= attack then
                    break
                end
                if not attack.hitIds[target.id]
                    and HitShape.inArc(pose.position, attack.aim, target.position, shape.reach, shape.arcDegrees)
                then
                    attack.hitIds[target.id] = true
                    local outcome = enemies.damage(target.id, applyCrit(record, boon, scaled(shape.damage + bonus, dealt)), pose.position)
                    if outcome ~= "Gone" then
                        table.insert(hitEnemyIds, target.id)
                        if boon and boon.lifestealPerHit > 0 then
                            PlayerCombat.healFlat(record.state, boon.lifestealPerHit)
                        end
                    end
                    if outcome == "Killed" then
                        table.insert(killedEnemyIds, target.id)
                    elseif outcome == "Hit" and record.attack == attack then
                        if shape.burn then
                            ignite(record, target.id, shape.burn, dealt, now)
                        end
                        if shape.isFinisher and boon and boon.finisherStagger > 0 then
                            enemies.stagger(target.id, boon.finisherStagger)
                        end
                        if world.getBasicChill then
                            chill(record, target.id, world.getBasicChill(player), now)
                        end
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
        local boon = boonOf(player)
        while record.hits[1] and record.hits[1].resolveAt <= now do
            local hit = table.remove(record.hits, 1) :: PendingHit
            local result = PlayerCombat.resolveHit(record.state, hit, hit.grace)
            local onDeed, outcome = world.onDeed, result.outcome
            if onDeed and (outcome == "Parried" or (outcome == "Evaded" and result.dodged)) then
                onDeed(player, outcome)
            end
            if result.outcome == "Parried" then
                if result.stagger then
                    enemies.stagger(hit.sourceId, result.stagger * (if boon then boon.parryStaggerMultiplier else 1))
                end
                if boon and boon.parryBonusMana > 0 then
                    PlayerCombat.restoreMana(record.state, boon.parryBonusMana)
                end
            elseif result.warded and not result.killed then
                chill(record, hit.sourceId, WARD_CHILL, now)
            elseif result.killed then
                local reviveShare = if boon and boon.consumeSecondWind then boon.consumeSecondWind() else nil
                if reviveShare and reviveShare > 0 and boon then
                    PlayerCombat.revive(record.state, reviveShare, now + boon.secondWindSafeSeconds)
                    if world.onSafe then
                        world.onSafe(player, boon.secondWindSafeSeconds)
                    end
                else
                    defeat(player, record)
                end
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

    local function settleGrounds(record: Record, now: number)
        local grounds = record.grounds
        for index = #grounds, 1, -1 do
            local ground = grounds[index]
            while ground.ticksLeft > 0 and ground.nextTickAt <= now do
                local encounterId = record.encounterId
                if not encounterId then
                    return
                end
                ground.ticksLeft -= 1
                ground.nextTickAt += ground.interval
                for _, target in SkillAim.reached(ground.skill, ground.from, ground.aim, ground.middle, enemies.getTargets(encounterId)) do
                    local outcome = enemies.damage(target.id, ground.damage)
                    if record.grounds ~= grounds then
                        return
                    elseif outcome == "Hit" and ground.chill > 0 then
                        chill(record, target.id, ground.chill, now)
                    end
                end
            end
            if ground.ticksLeft == 0 then
                table.remove(grounds, index)
            end
        end
    end

    -- Brings one player up to now. Callbacks may unbind, respawn or remove the player at any point.
    local function settle(player: Player, record: Record, now: number)
        local boon = boonOf(player)
        PlayerCombat.advance(record.state, now, if boon then boon.manaRegenMultiplier else nil)
        followLevel(player, record)
        if record.encounterId and not record.state.dead and boon and boon.regenPerTick > 0 then
            local nextTick = record.nextRegenAt or (now + boon.regenInterval)
            while now >= nextTick and not record.state.dead do
                PlayerCombat.healFlat(record.state, boon.regenPerTick)
                nextTick += boon.regenInterval
            end
            record.nextRegenAt = nextTick
        else
            record.nextRegenAt = nil
        end
        -- Owner decision: a win beats a defeat in the same step. So everything that can kill an enemy goes first, and
        -- a clear drops the hits that are still waiting.
        settleAttack(player, record, now)
        settleBurns(record, now)
        settleGrounds(record, now)
        if record.storm and now >= record.storm.endsAt then
            record.storm = nil
        end
        settleHits(player, record, now)
        if records[player] == record then
            syncMovement(player, record)
        end
    end

    local function beginAttack(player: Player, record: Record, shape: PlayerCombat.LiveAttack, aim: vector, now: number)
        nextAttack += 1
        local skill, pose = shape.skill, world.getPose(player)
        local from, middle = nil :: vector?, nil :: vector?
        if skill and pose then
            from = pose.position
            if skill.placed and record.encounterId then
                middle = SkillAim.center(pose.position, aim, enemies.getTargets(record.encounterId), skill.reach)
            end
        end
        record.attack = {
            id = "attack-" .. nextAttack,
            shape = shape,
            aim = aim,
            from = from,
            middle = middle,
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

        local result = PlayerCombat.tryAction(state, request, now, if world.getSkills then world.getSkills(player) else nil)
        if not result.ok then
            return fail(result.reason)
        end
        local boon = boonOf(player)
        if record.storm and request.actionId == "Dodge" then
            state.cooldownEndsAt.Dodge -= Tuning.Dodge.cooldown * (1 - record.storm.dodge)
        end
        local isSkillAction = request.actionId == "Skill1" or request.actionId == "Skill2" or request.actionId == "Skill3" or request.actionId == "Ultimate"
        if boon and isSkillAction and boon.skillCooldownMultiplier < 1 then
            local endsAt = state.cooldownEndsAt[request.actionId]
            if endsAt and endsAt > now then
                state.cooldownEndsAt[request.actionId] = now + (endsAt - now) * boon.skillCooldownMultiplier
            end
        end
        if not result.ignored then
            record.attack = nil
        end
        if not request.released and record.encounterId then
            record.hasActed = true
        end
        if result.attack then
            beginAttack(player, record, result.attack, request.aim, now)
        end
        if result.dash then
            local distance = result.dash.distance
            if boon and request.actionId == "Dodge" and boon.dodgeDistanceMultiplier > 1 then
                distance *= boon.dodgeDistanceMultiplier
            end
            world.dash(player, result.dash.direction, distance, result.dash.duration)
        end
        if world.onMove and not request.released and not result.ignored then
            record.guarding = if request.actionId == "Block" then true else nil
            world.onMove(player, if request.actionId == "Basic" then "Basic" .. state.comboStep else request.actionId, request.aim)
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
        local now = world.now()
        local flags = PlayerCombat.flags(record.state, now)
        local statuses: { string } = {}
        if record.storm then
            table.insert(statuses, "Stormstride")
        end
        if now < record.state.wardUntil then
            table.insert(statuses, "Iceguard")
        end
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
            activeStatuses = statuses,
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
        local boon = boonOf(player)
        local taken = boostOf(player).taken * (if boon then boon.takenMultiplier else 1)
        table.insert(record.hits, {
            amount = scaled(amount, taken),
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

    -- Whether a living player bound to an encounter has attacked, dodged, parried or blocked in it.
    -- Internal: enemies wake up on it, those of a whole team together.
    function service.HasActed(encounterId: string): boolean
        for _, record in records do
            if record.encounterId == encounterId and not record.state.dead and record.hasActed then
                return true
            end
        end
        return false
    end

    local function join(player: Player, encounterId: string, alone: boolean): Result
        local record = records[player]
        if not record then
            return fail("Unavailable")
        elseif type(encounterId) ~= "string" or encounterId == "" then
            return fail("Invalid")
        elseif record.state.dead then
            return fail("Dead")
        elseif record.encounterId == encounterId then
            return fail("Duplicate")
        elseif record.encounterId and not (Practice.owns(record.encounterId) and not Practice.owns(encounterId)) then
            return fail("Conflict")
        end
        for _, other in records do
            if alone and other.encounterId == encounterId then
                return fail("Conflict")
            end
        end
        if record.encounterId then
            -- A real fight ends practice, with everything that was still in the air.
            service.UnbindEncounter(player, record.encounterId)
        end
        record.encounterId = encounterId
        record.hasActed = nil
        followLevel(player, record)
        PlayerCombat.refill(record.state)
        local safeSeconds = record.safeSeconds
        if safeSeconds then
            record.safeSeconds = nil
            PlayerCombat.protect(record.state, world.now() + safeSeconds)
            if world.onSafe then
                world.onSafe(player, safeSeconds)
            end
        end
        return { ok = true }
    end

    function service.BindEncounter(player: Player, encounterId: string): Result
        return join(player, encounterId, true)
    end

    -- Internal. Teammates may be in there already.
    function service.JoinEncounter(player: Player, encounterId: string): Result
        return join(player, encounterId, false)
    end

    -- Internal. For a player who was got up again: their body still has to load, so the time starts in the fight.
    function service.Protect(player: Player, seconds: number)
        local record = records[player]
        if record then
            record.safeSeconds = seconds
        end
    end

    -- Internal. A cleared wave of Limitless gives health back in the middle of the fight.
    function service.Mend(player: Player, share: number)
        local record = records[player]
        if record then
            PlayerCombat.mend(record.state, share)
        end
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
        local record: Record = { state = PlayerCombat.new(world.now(), maxManaOf(player), maxHealthOf(player)), burns = {}, hits = {}, grounds = {}, chills = {} }
        records[player] = record
        world.spawnCharacter(player)
        syncMovement(player, record)
    end

    -- The character died outside combat rules, for example by falling out of the world.
    function service.HandleCharacterLost(player: Player)
        local record = records[player]
        if not record or record.state.dead then
            return
        elseif record.encounterId and not Practice.owns(record.encounterId) then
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
