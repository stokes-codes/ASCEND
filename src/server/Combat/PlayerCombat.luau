--!strict
-- One player's combat rules as plain state plus server timestamps. No Roblox instances, waits or remotes.
-- Create a new state for every spawn. The caller supplies every `now` from the server clock.
local ActionRequest = require("./ActionRequest")
local Tuning = require("./Tuning")

-- The numbers of one skill from src/shared/Skills.luau, as far as these rules need them.
export type Skill = {
    mana: number, cooldown: number, windup: number, shape: string, reach: number, width: number, damage: number,
    placed: boolean?, falloff: { number }?, burn: Tuning.Burn?,
    field: { damage: number, interval: number, ticks: number, chill: number }?,
    stagger: number?, chill: number?, freeze: number?,
    dash: { distance: number, duration: number, invulnerability: number }?,
    ward: { seconds: number, share: number }?,
    storm: { seconds: number, speed: number, bonus: number, dodge: number }?,
}
-- `isBlow`: made with the sword, so a dull one does less. `isFinisher`: final combo hit for Crushing Blow.
export type LiveAttack = Tuning.Attack & { serial: number, skill: Skill?, isBlow: boolean?, isFinisher: boolean? }
export type Dash = { direction: vector, distance: number, duration: number }
export type State = {
    clock: number,
    health: number,
    mana: number,
    maxMana: number,
    maxHealth: number,
    dead: boolean,
    regenAt: number,
    blocking: boolean,
    blockedAt: number,
    blockEndedAt: number,
    dodgedAt: number,
    parriedAt: number,
    parryOpen: boolean,
    invulnerableUntil: number,
    wardUntil: number,
    wardShare: number,
    comboStep: number,
    lastBasicAt: number,
    attackSerial: number,
    attackEndsAt: number,
    attackLive: boolean,
    cooldownEndsAt: { [string]: number },
    recentActions: { number },
}
export type Reason = "Unavailable" | "Conflict" | "Cooldown" | "InsufficientMana" | "Dead" | "RateLimited"
export type ActionResult =
    { ok: true, attack: LiveAttack?, dash: Dash?, ignored: boolean? }
    | { ok: false, reason: Reason }
-- canParry is false for an attack that only a Block, a dodge or distance helps against.
export type Hit = { amount: number, hitAt: number, frontal: boolean, canParry: boolean? }
export type Flags = { isDodging: boolean, isParrying: boolean, isBlocking: boolean, hasIFrames: boolean }
export type HitResult = {
    outcome: "Hit" | "Blocked" | "Parried" | "Evaded" | "Ignored",
    -- Evaded by a dodge, not by a dash skill or the short safety after a hit.
    dodged: boolean?,
    damage: number,
    killed: boolean,
    stagger: number?,
    -- Iceguard took a part of it.
    warded: boolean?,
}

-- How long a skill counts as striking.
local SKILL_ACTIVE = 0.10
local MANA_COST: { [string]: number } = table.freeze({
    Dodge = Tuning.Dodge.manaCost,
    Skill1 = Tuning.Skill1.manaCost,
} :: { [string]: number })
local COOLDOWN: { [string]: number } = table.freeze({
    Basic = Tuning.Basic.cooldown,
    Dodge = Tuning.Dodge.cooldown,
    Parry = Tuning.Parry.cooldown,
    Skill1 = Tuning.Skill1.cooldown,
} :: { [string]: number })
local SLICE_ACTIONS: { [string]: boolean } =
    table.freeze({ Basic = true, Dodge = true, Parry = true, Block = true, Skill1 = true } :: { [string]: boolean })

-- What a player of this level can hold.
local function maxManaAt(level: number): number
    local rules = Tuning.Player
    return math.min(rules.maxMana, rules.maxManaAtFirstLevel + rules.maxManaPerLevel * math.max(level - 1, 0))
end

local function maxHealthAt(level: number): number
    local rules = Tuning.Player
    return rules.maxHealth + rules.maxHealthPerLevel * math.clamp(level - rules.healthGrowsFrom, 0, rules.lastLevel - rules.healthGrowsFrom)
end

local function new(now: number, maxMana: number?, maxHealth: number?): State
    return {
        clock = now,
        health = maxHealth or Tuning.Player.maxHealth,
        maxHealth = maxHealth or Tuning.Player.maxHealth,
        mana = maxMana or Tuning.Player.maxMana,
        maxMana = maxMana or Tuning.Player.maxMana,
        dead = false,
        regenAt = now,
        blocking = false,
        blockedAt = -math.huge,
        blockEndedAt = -math.huge,
        dodgedAt = -math.huge,
        parriedAt = -math.huge,
        parryOpen = false,
        invulnerableUntil = -math.huge,
        wardUntil = -math.huge,
        wardShare = 1,
        comboStep = 0,
        lastBasicAt = -math.huge,
        attackSerial = 0,
        attackEndsAt = -math.huge,
        attackLive = false,
        cooldownEndsAt = {},
        recentActions = {},
    }
end

local function endBlock(state: State, at: number)
    if state.blocking then
        state.blocking = false
        state.blockEndedAt = at
        state.regenAt = at + Tuning.Player.manaRegenDelay
    end
end

-- Applies Block drain and mana regeneration up to now. Results do not depend on how often this runs.
local function advance(state: State, now: number, manaRegenMultiplier: number?)
    if now <= state.clock then
        return
    end
    local from = state.clock
    state.clock = now
    if state.dead then
        return
    end
    if state.blocking then
        local emptyAt = from + state.mana / Tuning.Block.manaPerSecond
        if emptyAt > now then
            state.mana -= (now - from) * Tuning.Block.manaPerSecond
            return
        end
        state.mana = 0
        endBlock(state, emptyAt)
    end
    local regenTime = math.max(0, now - math.max(from, state.regenAt))
    local regenRate = Tuning.Player.manaRegenPerSecond * (manaRegenMultiplier or 1)
    state.mana = math.min(state.maxMana, state.mana + regenTime * regenRate)
end

local function isAttackLive(state: State, serial: number, now: number): boolean
    return state.attackLive and serial == state.attackSerial and now < state.attackEndsAt
end

-- At most actionsPerSecond attempts pass in any rolling second. Attempts over the cap are not recorded.
local function takeActionSlot(state: State, now: number): boolean
    local recent = state.recentActions
    while recent[1] and now - recent[1] >= 1 do
        table.remove(recent, 1)
    end
    if #recent >= Tuning.Player.actionsPerSecond then
        return false
    end
    table.insert(recent, now)
    return true
end

local function isDashing(state: State, now: number): boolean
    return now < state.dodgedAt + Tuning.Dodge.duration
end

local function isRecovering(state: State, now: number): boolean
    return state.parryOpen and now < state.parriedAt + Tuning.Parry.window + Tuning.Parry.failRecovery
end

local function beginAttack(state: State, attack: Tuning.Attack, now: number): LiveAttack
    state.attackSerial += 1
    state.attackLive = true
    state.attackEndsAt = now + attack.windup + attack.active
    return {
        serial = state.attackSerial,
        damage = attack.damage,
        reach = attack.reach,
        arcDegrees = attack.arcDegrees,
        windup = attack.windup,
        active = attack.active,
        burn = attack.burn,
    }
end

local function beginSkill(state: State, skill: Skill, now: number): LiveAttack
    local dash = skill.dash
    local attack = beginAttack(state, {
        damage = skill.damage, reach = skill.reach, arcDegrees = 360, windup = skill.windup,
        active = if dash then math.max(SKILL_ACTIVE, dash.duration - skill.windup) else SKILL_ACTIVE, burn = skill.burn,
    }, now)
    attack.skill = skill
    if dash then
        state.invulnerableUntil = math.max(state.invulnerableUntil, now + dash.invulnerability)
    end
    return attack
end

local function ward(state: State, share: number, untilTime: number)
    state.wardShare, state.wardUntil = share, untilTime
end

local function nextComboAttack(state: State, now: number): Tuning.Attack
    local combo = Tuning.Basic.combo
    local expired = now - state.lastBasicAt > Tuning.Basic.comboReset
    state.comboStep = if expired then 1 else state.comboStep % #combo + 1
    state.lastBasicAt = now
    return combo[state.comboStep]
end

-- Ends Block, Parry and any attack without spending anything. Used when combat stops around the player.
local function stop(state: State, now: number)
    advance(state, now)
    endBlock(state, state.clock)
    state.attackLive = false
    state.parryOpen = false
    state.wardUntil = -math.huge
end

-- For the start of a fight. Cooldowns keep running.
local function refill(state: State)
    state.health = state.maxHealth
    state.mana = state.maxMana
end

-- No attack does anything until then. It is no dodge, so it counts for no power.
local function protect(state: State, untilTime: number)
    state.invulnerableUntil = math.max(state.invulnerableUntil, untilTime)
end

-- `share` of the whole health, 0 to 1. Nobody comes back from a defeat by it.
local function mend(state: State, share: number)
    if not state.dead then
        state.health = math.min(state.maxHealth, state.health + math.round(state.maxHealth * share))
    end
end

-- Flat health restore for floor-scaled passive boons.
local function healFlat(state: State, amount: number)
    if not state.dead and amount > 0 then
        state.health = math.min(state.maxHealth, state.health + math.round(amount))
    end
end

-- Flat mana restore (e.g., Riposte Crest bonus mana on parry).
local function restoreMana(state: State, amount: number)
    if not state.dead and amount > 0 then
        state.mana = math.min(state.maxMana, state.mana + amount)
    end
end

-- One-shot Last Breath save right after a fatal blow.
local function revive(state: State, share: number, safeUntil: number)
    state.dead = false
    state.health = math.max(1, math.round(state.maxHealth * math.clamp(share, 0.05, 1)))
    state.invulnerableUntil = math.max(state.invulnerableUntil, safeUntil)
end

-- A new level gives its extra mana at once. The rest of the bar stays as it is.
local function setMaxMana(state: State, maxMana: number)
    if not state.dead then
        state.mana = math.min(maxMana, state.mana + math.max(0, maxMana - state.maxMana))
    end
    state.maxMana = maxMana
end

local function setMaxHealth(state: State, maxHealth: number)
    if not state.dead then
        state.health = math.min(maxHealth, state.health + math.max(0, maxHealth - state.maxHealth))
    end
    state.maxHealth = maxHealth
end

local function kill(state: State)
    state.health = 0
    state.dead = true
    state.blocking = false
    state.attackLive = false
    state.parryOpen = false
end

-- Offense waits for the current attack or dodge dash to finish. Dodge, Parry and Block cancel an attack instead.
-- `skills` are the ones this player opened. Without it there is only the Slice 0 set.
local function tryAction(state: State, request: ActionRequest.Request, now: number, skills: { [string]: Skill }?): ActionResult
    advance(state, now)
    now = state.clock
    local id = request.actionId
    local open = if skills then skills[id] else nil
    -- Cinder Sweep keeps its own rules.
    local skill = if open and open.shape ~= "arc" then open else nil
    if not takeActionSlot(state, now) then
        return { ok = false, reason = "RateLimited" }
    end
    -- C16: a release that arrives after Block already ended, even by death, is accepted silently.
    if id == "Block" and request.released then
        local wasBlocking = state.blocking
        endBlock(state, now)
        return { ok = true, ignored = not wasBlocking }
    end

    if state.dead then
        return { ok = false, reason = "Dead" }
    elseif not (SLICE_ACTIONS[id] or skill) then
        return { ok = false, reason = "Unavailable" }
    elseif id == "Block" and state.blocking then
        return { ok = true, ignored = true }
    end

    local offense = id == "Basic" or id == "Skill1" or skill ~= nil
    local cost = if skill then skill.mana else MANA_COST[id] or 0
    local cooldown = if skill then skill.cooldown else COOLDOWN[id]
    if now < (state.cooldownEndsAt[id] or -math.huge) then
        return { ok = false, reason = "Cooldown" }
    elseif
        isRecovering(state, now)
        or (offense and (isDashing(state, now) or isAttackLive(state, state.attackSerial, now)))
    then
        return { ok = false, reason = "Conflict" }
    elseif state.mana < cost or (id == "Block" and state.mana <= 0) then
        return { ok = false, reason = "InsufficientMana" }
    end

    endBlock(state, now)
    state.attackLive = false
    state.parryOpen = false
    if cooldown then
        state.cooldownEndsAt[id] = now + cooldown
    end
    if cost > 0 then
        state.mana -= cost
        state.regenAt = now + Tuning.Player.manaRegenDelay
    end

    if id == "Basic" then
        local blow = beginAttack(state, nextComboAttack(state, now), now)
        blow.isBlow = true
        blow.isFinisher = state.comboStep == #Tuning.Basic.combo
        return { ok = true, attack = blow }
    elseif skill then
        local dash = skill.dash
        return {
            ok = true,
            attack = beginSkill(state, skill, now),
            dash = if dash then { direction = request.aim, distance = dash.distance, duration = dash.duration } else nil,
        }
    elseif id == "Skill1" then
        return { ok = true, attack = beginAttack(state, Tuning.Skill1.attack, now) }
    elseif id == "Dodge" then
        state.dodgedAt = now
        return {
            ok = true,
            dash = { direction = request.aim, distance = Tuning.Dodge.distance, duration = Tuning.Dodge.duration },
        }
    elseif id == "Parry" then
        state.parriedAt = now
        state.parryOpen = true
    else
        state.blocking = true
        state.blockedAt = now
    end
    return { ok = true }
end

local function dodges(state: State, at: number): boolean
    local dodgeStart = state.dodgedAt + Tuning.Dodge.invulnerabilityDelay
    return at >= dodgeStart and at < dodgeStart + Tuning.Dodge.invulnerability
end

local function isInvulnerable(state: State, at: number): boolean
    return at < state.invulnerableUntil or dodges(state, at)
end

-- latencyGrace comes from server data only. It lets a parry accepted just after the hit still count, so the
-- caller must wait that long before resolving a hit.
local function parryCovers(state: State, hitAt: number, latencyGrace: number): boolean
    local grace = if latencyGrace > 0 then math.min(latencyGrace, Tuning.Parry.maxLatencyGrace) else 0
    return state.parryOpen and hitAt >= state.parriedAt - grace and hitAt < state.parriedAt + Tuning.Parry.window
end

local function resolveHit(state: State, hit: Hit, latencyGrace: number): HitResult
    local amount = hit.amount
    assert(amount >= 0 and amount < math.huge, "damage must be finite and not negative")
    advance(state, hit.hitAt)
    if state.dead then
        return { outcome = "Ignored", damage = 0, killed = false }
    elseif isInvulnerable(state, hit.hitAt) then
        return { outcome = "Evaded", damage = 0, killed = false, dodged = dodges(state, hit.hitAt) }
    elseif hit.canParry ~= false and hit.frontal and parryCovers(state, hit.hitAt, latencyGrace) then
        state.parryOpen = false
        state.mana = math.min(state.maxMana, state.mana + Tuning.Parry.manaRestored)
        return { outcome = "Parried", damage = 0, killed = false, stagger = Tuning.Parry.stagger }
    end

    -- Judge Block at the moment of the hit. The caller may resolve it slightly later.
    local guarding = hit.hitAt >= state.blockedAt and (state.blocking or hit.hitAt < state.blockEndedAt)
    local blocked = guarding and hit.frontal
    local damage = if blocked then amount * Tuning.Block.damageMultiplier else amount
    local warded = hit.hitAt < state.wardUntil
    if warded then
        damage *= state.wardShare
        state.wardUntil = -math.huge
    end
    state.health = math.max(0, state.health - damage)
    state.invulnerableUntil = hit.hitAt + Tuning.Player.hitInvulnerability
    if state.health == 0 then
        kill(state)
    end
    return { outcome = if blocked then "Blocked" else "Hit", damage = damage, killed = state.dead, warded = warded }
end

local function flags(state: State, now: number): Flags
    advance(state, now)
    now = state.clock
    return {
        isDodging = not state.dead and isDashing(state, now),
        isParrying = parryCovers(state, now, 0),
        isBlocking = state.blocking,
        hasIFrames = not state.dead and isInvulnerable(state, now),
    }
end

return table.freeze({
    new = new,
    maxManaAt = maxManaAt,
    maxHealthAt = maxHealthAt,
    setMaxHealth = setMaxHealth,
    setMaxMana = setMaxMana,
    refill = refill,
    protect = protect,
    mend = mend,
    healFlat = healFlat,
    restoreMana = restoreMana,
    revive = revive,
    advance = advance,
    tryAction = tryAction,
    stop = stop,
    kill = kill,
    ward = ward,
    isAttackLive = isAttackLive,
    resolveHit = resolveHit,
    flags = flags,
})
