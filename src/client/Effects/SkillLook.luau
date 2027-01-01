--!strict
-- What each locked skill draws: shape, size, timing and color. Plain numbers, no Roblox instances.
-- Sizes and durations are the documented ones in docs/MILESTONE_1_FIVE_FLOOR.md. Nothing here decides a hit.
export type Shape = "arc" | "lane" | "circle" | "chain" | "aura"
export type Rgb = { number }
export type Look = {
    shape: Shape,
    -- Studs: the length of a lane, the radius of a circle, the jump of a chain. An aura follows the body.
    size: number,
    -- Seconds after the key press, matched to the moment the pose strikes.
    strikeAt: number,
    -- Seconds the effect stays after the strike.
    lasts: number,
    core: Rgb,
    main: Rgb,
    -- How a straight attack is drawn.
    picture: ("Shard" | "Dash" | "Needle")?,
}

-- With no enemy in reach, an aimed area lands this far ahead.
local AHEAD = 12
-- An enemy counts as aimed at inside this half angle.
local AIM_COSINE = math.cos(math.rad(60))

local function look(shape: Shape, size: number, strikeAt: number, lasts: number, core: Rgb, main: Rgb, picture: string?): Look
    return table.freeze({ shape = shape, size = size, strikeAt = strikeAt, lasts = lasts, core = core, main = main, picture = picture }) :: any
end

local FIRE_CORE: Rgb, FIRE: Rgb = { 255, 176, 128 }, { 255, 92, 28 }
local BOLT_CORE: Rgb, BOLT: Rgb = { 244, 238, 255 }, { 156, 120, 255 }
local ICE_CORE: Rgb, ICE: Rgb = { 236, 250, 255 }, { 120, 206, 255 }

local LOOKS: { [string]: Look } = {
    -- Not in the pose set: Cinder Sweep from Combat/Timing.luau, Volt Dash and Frost Bolt from src/shared/Skills.luau.
    -- CombatEffects draws the burning cone of Cinder Sweep.
    FlameSkill1 = look("arc", 16, 0.18, 0, FIRE_CORE, FIRE),
    LightningSkill1 = look("lane", 16, 0.05, 0, BOLT_CORE, BOLT, "Dash"),
    FrostSkill1 = look("lane", 26, 0.18, 0, ICE_CORE, ICE, "Shard"),
    FlameSkill2 = look("lane", 10, 0.28, 3, FIRE_CORE, FIRE),
    FlameSkill3 = look("circle", 12, 0.42, 0, FIRE_CORE, FIRE),
    FlameUltimate = look("circle", 18, 1, 0, FIRE_CORE, FIRE),
    LightningSkill2 = look("lane", 28, 0.31, 0, BOLT_CORE, BOLT, "Needle"),
    LightningSkill3 = look("chain", 10, 0.35, 0, BOLT_CORE, BOLT),
    LightningUltimate = look("aura", 0, 0.34, 4, BOLT_CORE, BOLT),
    FrostSkill2 = look("circle", 10, 0.39, 4, ICE_CORE, ICE),
    FrostSkill3 = look("aura", 0, 0.31, 4, ICE_CORE, ICE),
    FrostUltimate = look("circle", 16, 0.51, 0, ICE_CORE, ICE),
}

local function get(name: string): Look?
    return LOOKS[name]
end

local function level(from: vector, to: vector): vector
    return vector.create(to.x - from.x, 0, to.z - from.z)
end

-- The nearest enemy in front, within `reach`.
local function aimed(origin: vector, aim: vector, targets: { vector }, reach: number): number?
    local best: number?, bestDistance = nil, reach
    for index, target in targets do
        local offset = level(origin, target)
        local distance = vector.magnitude(offset)
        local ahead = distance < 1e-3 or vector.dot(offset, aim) / distance >= AIM_COSINE
        if ahead and distance <= bestDistance then
            best, bestDistance = index, distance
        end
    end
    return best
end

-- Where an aimed area lands: on the enemy aimed at, or a little ahead.
local function areaCenter(origin: vector, aim: vector, targets: { vector }, reach: number): vector
    local index = aimed(origin, aim, targets, reach)
    return if index then targets[index] else origin + aim * math.min(AHEAD, reach)
end

-- The enemy aimed at, then up to two others near it, nearest first. Never invents a target.
local function chain(origin: vector, aim: vector, targets: { vector }, reach: number, jump: number): { vector }
    local index = aimed(origin, aim, targets, reach)
    if not index then
        return {}
    end
    local first = targets[index]
    local others: { vector } = {}
    for other, target in targets do
        if other ~= index and vector.magnitude(target - first) <= jump then
            table.insert(others, target)
        end
    end
    table.sort(others, function(a: vector, b: vector): boolean
        return vector.magnitude(a - first) < vector.magnitude(b - first)
    end)
    local hops: { vector } = { first }
    for position = 1, math.min(#others, 2) do
        table.insert(hops, others[position])
    end
    return hops
end

-- Those in a straight lane, nearest first, each with the share of the way at which they are reached.
local function inLane(origin: vector, aim: vector, targets: { vector }, reach: number, width: number): { { at: vector, share: number } }
    local found: { { at: vector, share: number } } = {}
    for _, target in targets do
        local offset = level(origin, target)
        local ahead = vector.dot(offset, aim)
        if ahead > 0 and ahead <= reach and vector.magnitude(offset - aim * ahead) <= width then
            table.insert(found, { at = target, share = ahead / reach })
        end
    end
    table.sort(found, function(a: { at: vector, share: number }, b: { at: vector, share: number }): boolean
        return a.share < b.share
    end)
    return found
end

-- Points along a lightning bolt. `random` gives 0 to 1. The ends stay where they are.
local function jagged(from: vector, to: vector, segments: number, bend: number, random: () -> number): { vector }
    local points: { vector } = { from }
    local along = to - from
    local flat = vector.create(-along.z, 0, along.x)
    local side = if vector.magnitude(flat) > 1e-3 then vector.normalize(flat) else vector.create(1, 0, 0)
    for index = 1, segments - 1 do
        local sideways = side * ((random() * 2 - 1) * bend)
        local up = vector.create(0, (random() * 2 - 1) * bend, 0)
        table.insert(points, from + along * (index / segments) + sideways + up)
    end
    table.insert(points, to)
    return points
end

return table.freeze({ get = get, areaCenter = areaCenter, chain = chain, inLane = inLane, jagged = jagged })
