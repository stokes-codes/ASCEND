--!strict
-- The short lesson for an attack that is new to the player: one at a time, until it landed once. In a fight it comes for what
-- just opened, and in the practice corner for the whole power. Plain data, no Roblox instances. DrillController draws it.
-- Nothing is saved, so whatever somebody can do when they join counts as known.
type Skill = { name: string, windup: number, shape: string }
type Kit = { [string]: Skill }
export type Hint = {
    slot: string, skill: Skill, hasMissed: boolean,
    -- Where it stands among those the player can use.
    step: number, of: number,
}
export type Drill = {
    -- By power and slot.
    known: { [string]: boolean },
    power: string?, kit: Kit, hasStarted: boolean,
    -- When each attack was used last, until it landed or missed.
    flights: { [string]: number },
    misses: number, seconds: number, current: string?,
}

local ORDER = table.freeze({ "Skill1", "Skill2", "Skill3", "Ultimate" })
-- After the strike, until the news of a hit must be here.
local LATE = 1.2
local TRIES = 3
-- A fight goes on meanwhile, so the card does not stay for long.
local PATIENCE = 30
local HOW: { [string]: string } = {
    arc = "aim at them, then press", path = "point your view along them", ring = "stand close to them",
    area = "point your view at them", chain = "point your view at one of them", self = "press it before a hard moment",
}

local function new(): Drill
    return {
        known = {}, power = nil, kit = {}, hasStarted = false, flights = {}, misses = 0, seconds = 0, current = nil,
    }
end

local function learn(drill: Drill, slot: string)
    drill.known[tostring(drill.power) .. slot] = true
    drill.flights[slot] = nil
end

-- The attack to teach now.
local function nextSlot(drill: Drill): string?
    for _, slot in ORDER :: any do
        if drill.kit[slot] and not drill.known[tostring(drill.power) .. slot] then
            if drill.current ~= slot then
                drill.current, drill.misses, drill.seconds = slot, 0, 0
            end
            return slot
        end
    end
    drill.current = nil
    return nil
end

-- What the player can use now. `isNew`: the tips of the first floor are still teaching them their first attack.
local function sync(drill: Drill, power: string?, kit: Kit, isNew: boolean)
    if drill.power ~= power then
        table.clear(drill.flights)
        drill.current = nil
    end
    drill.power, drill.kit = power, kit
    for slot in kit do
        if not drill.hasStarted or (isNew and slot == "Skill1") then
            learn(drill, slot)
        end
    end
    drill.hasStarted = true
end

local function skip(drill: Drill)
    for slot in drill.kit do
        learn(drill, slot)
    end
end

-- The whole power from the beginning.
local function restart(drill: Drill)
    for slot in drill.kit do
        drill.known[tostring(drill.power) .. slot] = nil
    end
    table.clear(drill.flights)
    drill.current = nil
end

local function used(drill: Drill, slot: string, now: number)
    local skill = drill.kit[slot]
    if not skill then
        return
    elseif skill.shape == "self" then
        learn(drill, slot)
    else
        drill.flights[slot] = now
    end
end

local function isOver(skill: Skill, at: number, now: number): boolean
    return now > at + skill.windup + LATE
end

-- Something was hit.
local function landed(drill: Drill, now: number)
    for slot, at in table.clone(drill.flights) do
        local skill = drill.kit[slot]
        if skill and not isOver(skill, at, now) then
            learn(drill, slot)
        end
    end
end

-- The card was up for so long in a fight.
local function shown(drill: Drill, seconds: number)
    local slot = nextSlot(drill)
    if slot then
        drill.seconds += seconds
        if drill.seconds > PATIENCE then
            learn(drill, slot)
        end
    end
end

local function hint(drill: Drill, now: number): Hint?
    local slot = nextSlot(drill)
    local at = if slot then drill.flights[slot] else nil
    if slot and at and isOver(drill.kit[slot], at, now) then
        drill.flights[slot] = nil
        drill.misses += 1
        if drill.misses >= TRIES then
            learn(drill, slot)
            slot = nextSlot(drill)
        end
    end
    if not slot then
        return nil
    end
    local step, of = 1, 0
    for other in drill.kit do
        of += 1
        if drill.known[tostring(drill.power) .. other] then
            step += 1
        end
    end
    return { slot = slot, skill = drill.kit[slot], hasMissed = drill.misses > 0, step = step, of = of }
end

local function words(skill: Skill): string
    return `{skill.name}: {HOW[skill.shape]}`
end

return table.freeze({
    new = new, sync = sync, skip = skip, restart = restart, used = used, landed = landed, shown = shown, hint = hint, words = words,
})
