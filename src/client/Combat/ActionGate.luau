--!strict
-- Decides when a press is sent. A press that comes a moment too early waits instead of being thrown away, so
-- quick clicks keep the combo going. It only predicts: the server still accepts or refuses every action.
-- The caller supplies `now` from one clock and reports every send with `sent`.
local Timing = require("./Timing")

-- How early a press may come and still count.
local BUFFER = 0.30
-- Two messages can arrive closer together than they were sent.
local MARGIN = 0.03
-- Wait before the single second try of a refused press.
local RETRY = 0.05

export type Gate = {
    mana: number,
    readyAt: { [string]: number },
    serverReadyAt: { [string]: number },
    attackEndsAt: number,
    dashEndsAt: number,
    recoverEndsAt: number,
    comboStep: number,
    lastBasicAt: number,
    queued: string?,
    holding: boolean,
    retried: { [string]: boolean },
    -- The skills the player opened, by action. Empty when the server has none.
    skills: { [string]: Skill },
    -- Stormstride, which shortens the wait between dodges.
    storm: { endsAt: number, dodge: number }?,
}
export type Skill = {
    mana: number, cooldown: number, windup: number, shape: string, dash: { duration: number }?,
    storm: { seconds: number, dodge: number }?,
}
export type Answer = "Send" | "Queued" | "Refused"

local MANA_COST: { [string]: number } = table.freeze({
    Dodge = Timing.Dodge.manaCost,
    Skill1 = Timing.Skill1.manaCost,
    -- Block drains mana while it is held, so it needs some to start.
    Block = 1,
} :: { [string]: number })
local COOLDOWN: { [string]: number } = table.freeze({
    Basic = Timing.Basic.cooldown,
    Dodge = Timing.Dodge.cooldown,
    Parry = Timing.Parry.cooldown,
    Skill1 = Timing.Skill1.cooldown,
} :: { [string]: number })

-- These need to be opened first. Skill1 always works.
local CLOSED: { [string]: boolean } = table.freeze({ Skill2 = true, Skill3 = true, Ultimate = true }) :: any
-- How long a skill counts as striking, as in PlayerCombat.
local SKILL_ACTIVE = 0.10

-- Cinder Sweep keeps its own rules.
local function skillOf(gate: Gate, id: string): Skill?
    local skill = gate.skills[id]
    return if skill and skill.shape ~= "arc" then skill else nil
end

local function costOf(gate: Gate, id: string): number
    local skill = skillOf(gate, id)
    return if skill then skill.mana else MANA_COST[id] or 0
end

local function cooldownOf(gate: Gate, id: string): number?
    local skill = skillOf(gate, id)
    return if skill then skill.cooldown else COOLDOWN[id]
end

local function learn(gate: Gate, skills: { [string]: Skill })
    gate.skills = skills
end

local function new(): Gate
    return {
        mana = math.huge,
        readyAt = {},
        serverReadyAt = {},
        attackEndsAt = -math.huge,
        dashEndsAt = -math.huge,
        recoverEndsAt = -math.huge,
        comboStep = 0,
        lastBasicAt = -math.huge,
        queued = nil,
        holding = false,
        retried = {},
        skills = {},
    }
end

-- Attacks wait for a swing or dash to finish. Dodge, Parry and Block interrupt a swing.
local function readyTime(gate: Gate, id: string): number
    local ready = gate.readyAt[id] or -math.huge
    if id == "Basic" or id == "Skill1" or CLOSED[id] then
        ready = math.max(ready, gate.attackEndsAt, gate.dashEndsAt)
    end
    return ready
end

local function hasMana(gate: Gate, id: string): boolean
    return gate.mana >= costOf(gate, id)
end

-- "Send" means now: the caller sends it and calls `sent`. "Queued" goes out later through `step`.
local function press(gate: Gate, id: string, now: number): (Answer, string?)
    gate.retried[id] = nil
    if CLOSED[id] and not gate.skills[id] then
        return "Refused", "Unavailable"
    end
    if not hasMana(gate, id) then
        return "Refused", "InsufficientMana"
    end
    local wait = readyTime(gate, id) - now
    if wait <= 0 then
        gate.queued = nil
        return "Send", nil
    elseif wait > BUFFER or id == "Parry" then
        -- A parry is about timing, so it never happens later than the press.
        return "Refused", "Cooldown"
    elseif id ~= "Basic" or not gate.queued then
        -- Quick clicks must not push out a dodge or skill that is already waiting.
        gate.queued = id
    end
    return "Queued", nil
end

-- Records an action that just went out, as if the server accepts it.
local function sent(gate: Gate, id: string, now: number)
    local skill = skillOf(gate, id)
    if skill then
        local dash = skill.dash
        if skill.storm then
            gate.storm = { endsAt = now + skill.windup + skill.storm.seconds, dodge = skill.storm.dodge }
        end
        gate.attackEndsAt = now + math.max(skill.windup + SKILL_ACTIVE, if dash then dash.duration else 0) + MARGIN
    elseif id == "Basic" then
        local expired = now - gate.lastBasicAt > Timing.Basic.comboReset
        gate.comboStep = if expired then 1 else gate.comboStep % #Timing.Basic.combo + 1
        gate.lastBasicAt = now
        local swing = Timing.Basic.combo[gate.comboStep]
        gate.attackEndsAt = now + swing.windup + swing.active
    elseif id == "Skill1" then
        gate.attackEndsAt = now + Timing.Skill1.windup + Timing.Skill1.active + MARGIN
    else
        gate.attackEndsAt = -math.huge
        if id == "Dodge" then
            gate.dashEndsAt = now + Timing.Dodge.duration + MARGIN
        elseif id == "Parry" then
            gate.recoverEndsAt = now + Timing.Parry.window + Timing.Parry.failRecovery + MARGIN
        end
    end
    local cooldown = cooldownOf(gate, id)
    if cooldown then
        local storm = gate.storm
        local share = if id == "Dodge" and storm and now < storm.endsAt then storm.dodge else 1
        gate.readyAt[id] = now + cooldown * share + MARGIN
        gate.mana -= costOf(gate, id)
    end
end

-- Call every frame. Returns the action to send now, if one is due.
local function step(gate: Gate, now: number): string?
    local id = gate.queued
    if id then
        if now < readyTime(gate, id) then
            return nil
        end
        gate.queued = nil
        if hasMana(gate, id) then
            return id
        end
    end
    return if gate.holding and now >= readyTime(gate, "Basic") then "Basic" else nil
end

-- While attack is held, the combo continues by itself.
local function hold(gate: Gate, holding: boolean)
    gate.holding = holding
end

-- The server's own numbers, from StateChanged.
local function sync(gate: Gate, state: { mana: number, cooldownEndsAt: { [string]: number } })
    gate.mana = state.mana
    gate.serverReadyAt = state.cooldownEndsAt
end

-- The server refused an action that was predicted to work.
local function refused(gate: Gate, id: string, reason: string, now: number)
    gate.readyAt[id] = gate.serverReadyAt[id]
    if cooldownOf(gate, id) then
        gate.mana += costOf(gate, id)
    end
    local skill = skillOf(gate, id)
    if id == "Dodge" then
        gate.dashEndsAt = -math.huge
    elseif skill and skill.storm then
        gate.storm = nil
    end
    if id == "Parry" or (reason ~= "Cooldown" and reason ~= "Conflict") then
        return
    end
    -- It arrived a moment early, or during the recovery after a missed parry.
    local wait = if reason == "Conflict" then math.max(RETRY, gate.recoverEndsAt - now) else RETRY
    gate.readyAt[id] = math.max(gate.readyAt[id] or -math.huge, now + wait)
    if not gate.retried[id] and readyTime(gate, id) - now <= math.max(wait, BUFFER) then
        gate.retried[id] = true
        gate.queued = gate.queued or id
    end
end

return table.freeze({
    new = new, learn = learn, press = press, sent = sent, step = step, hold = hold, sync = sync, refused = refused,
})
