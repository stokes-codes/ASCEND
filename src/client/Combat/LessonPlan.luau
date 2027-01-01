--!strict
-- What the hints of the first floor, and of a first run of Limitless, say next. It follows the fight instead of a script: an attack teaches how to defend,
-- the time between two attacks how to strike. Plain data, no Roblox instances. TutorialController draws it.
-- In the order they are taught.
local DEFENCES = table.freeze({ "Dodge", "Block", "Parry" })
local LESSONS = table.freeze({ "Approach", "Basic", "Skill1", "Dodge", "Block", "Parry" })
-- Limitless has no slow attacks to practise a defence on. There it is the keys, once each.
local SHORT = table.freeze({ "Approach", "Basic", "Skill1", "Dodge" })
local NEAR = 9
local STRIKES = 3
-- A warning shorter than this leaves no time to read.
local READABLE = 0.9
-- Before the blow lands. A parry holds 0.18 seconds, and a hand needs a moment to follow the sign.
local NOW_FROM = 0.32
local TRIES = 3
-- News from the server is this late at most. A dodge first seen later began after the blow.
local NEWS = 0.1
-- The result of a parry can still arrive this long after the blow.
local RESULT = 0.3
local ATTACKS = { StalkerSwipe = true, StalkerLunge = true }

-- What the buttons and keys are called on the screen (UI/Slice0UITheme).
export type Names = {
    actionNames: { [string]: string }, controllerKeybinds: { [string]: string }, keybinds: { [string]: string },
}
export type InputKind = "keyboard" | "gamepad" | "touch"
export type Tell = { sourceId: string, tellId: string, duration: number, startedAt: number }
export type State = { isDodging: boolean, isBlocking: boolean, isParrying: boolean, skillUsed: boolean }
export type Hint = {
    id: string,
    -- An attack is on its way. `left` goes from 1 to 0 until it lands, and `isNow` is the moment to press.
    isDefence: boolean, left: number, isNow: boolean,
    -- Strikes that landed.
    count: number, of: number,
}
export type Plan = {
    isShort: boolean,
    learned: { [string]: boolean },
    strikes: number,
    tries: { [string]: number },
    -- How often the attacker died before its blow. The next one teaches what was seen least.
    cut: { [string]: number },
    attack: { sourceId: string, lesson: string, startedAt: number, landsAt: number, hasLanded: boolean }?,
    isBlocking: boolean,
}

local WORDS: { [string]: string } = {
    Approach = "Move toward the monster",
    Basic = "Get close and strike",
    Skill1 = "Use your power",
    Dodge = "It is about to strike. Dodge!",
    Block = "Hold Block until the blow lands",
    Parry = "Parry just before the blow lands",
}
local CALM_DODGE = "Dodge to get out of the way of an attack"
local WALK = { keyboard = "W A S D", gamepad = "LEFT STICK", touch = "DRAG LEFT" }

local function new(isShort: boolean?): Plan
    return { isShort = isShort == true, learned = {}, strikes = 0, tries = {}, cut = {}, attack = nil, isBlocking = false }
end

-- The plan for the other mode. Nobody is taught the same twice, but a dodge in time is more than knowing the key.
local function follow(plan: Plan, isShort: boolean): Plan
    if plan.isShort == isShort then
        return plan
    end
    local after: Plan = new(isShort)
    for id in plan.learned do
        if isShort or id ~= "Dodge" then
            after.learned[id] = true
        end
    end
    after.strikes = plan.strikes
    return after
end

local function learn(plan: Plan, id: string)
    plan.learned[id] = true
    local attack = plan.attack
    if attack and attack.lesson == id then
        plan.attack = nil
    end
end

local function isOver(plan: Plan): boolean
    local lessons: { string } = if plan.isShort then SHORT :: any else LESSONS :: any
    for _, id in lessons do
        if not plan.learned[id] then
            return false
        end
    end
    return true
end

local function noteTell(plan: Plan, tell: Tell, now: number)
    if plan.isShort or plan.attack or not ATTACKS[tell.tellId] or tell.duration < READABLE or tell.startedAt + tell.duration <= now then
        return
    end
    local lesson: string? = nil
    for _, id in DEFENCES do
        if not plan.learned[id] and (not lesson or (plan.cut[id] or 0) < (plan.cut[lesson] or 0)) then
            lesson = id
        end
    end
    if lesson then
        plan.attack = {
            sourceId = tell.sourceId, lesson = lesson, startedAt = tell.startedAt, landsAt = tell.startedAt + tell.duration,
            hasLanded = false,
        }
    end
end

-- An attack of an enemy that died never lands.
local function noteAlive(plan: Plan, alive: { [string]: boolean })
    local attack = plan.attack
    if attack and not alive[attack.sourceId] then
        if not attack.hasLanded then
            plan.cut[attack.lesson] = (plan.cut[attack.lesson] or 0) + 1
        end
        plan.attack = nil
    end
end

-- A block counts when it is up as the blow lands. Whatever comes first after that moment settles it, a picture or news.
local function settle(plan: Plan, now: number)
    local attack = plan.attack
    if attack and not attack.hasLanded and now >= attack.landsAt then
        attack.hasLanded = true
        if attack.lesson == "Block" and plan.isBlocking then
            learn(plan, "Block")
        end
    end
end

local function noteState(plan: Plan, state: State, now: number)
    settle(plan, now)
    if state.skillUsed then
        learn(plan, "Skill1")
    end
    local attack = plan.attack
    if attack and attack.lesson == "Dodge" and state.isDodging and now <= attack.landsAt + NEWS then
        learn(plan, "Dodge")
    end
    if plan.isShort and state.isDodging then
        learn(plan, "Dodge")
    end
    plan.isBlocking = state.isBlocking
end

local function noteParried(plan: Plan)
    learn(plan, "Parry")
end

local function noteHits(plan: Plan, hits: number)
    plan.strikes += hits
    if plan.strikes >= STRIKES then
        learn(plan, "Basic")
    end
end

-- `distance` is that to the nearest enemy, and `canUseSkill` whether there is mana for it now.
local function hint(plan: Plan, now: number, distance: number, canUseSkill: boolean): Hint?
    settle(plan, now)
    local attack = plan.attack
    if attack and now > attack.landsAt + RESULT then
        plan.attack = nil
        local tries = (plan.tries[attack.lesson] or 0) + 1
        plan.tries[attack.lesson] = tries
        if tries >= TRIES then
            learn(plan, attack.lesson)
        end
        attack = nil
    end
    local function say(id: string): Hint
        return { id = id, isDefence = false, left = 1, isNow = false, count = plan.strikes, of = STRIKES }
    end
    if attack and not attack.hasLanded then
        local left = attack.landsAt - now
        local shown = say(attack.lesson)
        shown.isDefence = true
        shown.left = math.clamp(left / (attack.landsAt - attack.startedAt), 0, 1)
        shown.isNow = attack.lesson ~= "Parry" or left <= NOW_FROM
        return shown
    end
    if distance <= NEAR then
        learn(plan, "Approach")
    end
    if not plan.learned.Approach then
        return say("Approach")
    elseif not plan.learned.Basic then
        return say("Basic")
    elseif not plan.learned.Skill1 and canUseSkill then
        return say("Skill1")
    elseif plan.isShort and not plan.learned.Dodge then
        return say("Dodge")
    end
    return nil
end

-- The sentence, and what to press. `skillName` is the player's own first attack, and `isCalm` a hint without a blow coming.
local function words(id: string, kind: InputKind, names: Names, skillName: string?, isCalm: boolean?): (string, string)
    local key = if id == "Approach" then WALK[kind]
        elseif kind == "touch" then names.actionNames[id]
        elseif kind == "gamepad" then names.controllerKeybinds[id]
        else names.keybinds[id]
    local text = if id == "Skill1" and skillName then `{WORDS.Skill1}: {skillName}`
        elseif id == "Dodge" and isCalm then CALM_DODGE
        else WORDS[id]
    return text, if key == "LMB" then "CLICK" elseif id == "Block" then `HOLD {string.upper(key)}` else string.upper(key)
end

return table.freeze({
    LESSONS = LESSONS, NEAR = NEAR, new = new, follow = follow, learn = learn, isOver = isOver, noteTell = noteTell, noteAlive = noteAlive,
    noteState = noteState, noteParried = noteParried, noteHits = noteHits, hint = hint, words = words,
})
