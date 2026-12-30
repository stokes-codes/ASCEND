--!strict
-- What the hints of the first floor say next. It follows the fight instead of a script: an attack teaches how to defend,
-- the time between two attacks how to strike. Plain data, no Roblox instances. TutorialController draws it.
-- In the order they are taught.
local DEFENCES = table.freeze({ "Dodge", "Block", "Parry" })
local LESSONS = table.freeze({ "Approach", "Basic", "Skill1", "Dodge", "Block", "Parry" })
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
    learned: { [string]: boolean },
    strikes: number,
    tries: { [string]: number },
    attack: { sourceId: string, lesson: string, startedAt: number, landsAt: number, hasLanded: boolean }?,
    isBlocking: boolean,
}

local WORDS: { [string]: string } = {
    Approach = "Move toward the monster",
    Basic = "Get close and strike",
    Skill1 = "Use your power: Cinder Sweep",
    Dodge = "It is about to strike. Dodge!",
    Block = "Hold Block until the blow lands",
    Parry = "Parry just before the blow lands",
}
local WALK = { keyboard = "W A S D", gamepad = "LEFT STICK", touch = "DRAG LEFT" }

local function new(): Plan
    return { learned = {}, strikes = 0, tries = {}, attack = nil, isBlocking = false }
end

local function learn(plan: Plan, id: string)
    plan.learned[id] = true
    local attack = plan.attack
    if attack and attack.lesson == id then
        plan.attack = nil
    end
end

local function isOver(plan: Plan): boolean
    for _, id in LESSONS do
        if not plan.learned[id] then
            return false
        end
    end
    return true
end

local function noteTell(plan: Plan, tell: Tell, now: number)
    if plan.attack or not ATTACKS[tell.tellId] or tell.duration < READABLE or tell.startedAt + tell.duration <= now then
        return
    end
    for _, id in DEFENCES do
        if not plan.learned[id] then
            plan.attack = {
                sourceId = tell.sourceId, lesson = id, startedAt = tell.startedAt, landsAt = tell.startedAt + tell.duration,
                hasLanded = false,
            }
            return
        end
    end
end

-- An attack of an enemy that died never lands.
local function noteAlive(plan: Plan, alive: { [string]: boolean })
    local attack = plan.attack
    if attack and not alive[attack.sourceId] then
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
    end
    return nil
end

-- The sentence, and what to press.
local function words(id: string, kind: InputKind, names: Names): (string, string)
    local key = if id == "Approach" then WALK[kind]
        elseif kind == "touch" then names.actionNames[id]
        elseif kind == "gamepad" then names.controllerKeybinds[id]
        else names.keybinds[id]
    return WORDS[id], if key == "LMB" then "CLICK" elseif id == "Block" then `HOLD {string.upper(key)}` else string.upper(key)
end

return table.freeze({
    LESSONS = LESSONS, NEAR = NEAR, new = new, learn = learn, isOver = isOver, noteTell = noteTell, noteAlive = noteAlive,
    noteState = noteState, noteParried = noteParried, noteHits = noteHits, hint = hint, words = words,
})
