--!strict
-- Which enemies a skill reaches. Must agree with what src/client/Effects/SkillLook.luau draws; tests/skills.luau compares.
type Target = { id: string, position: vector }
type Skill = { shape: string, reach: number, width: number, damage: number, falloff: { number }? }
export type Reached = { id: string, damage: number }

-- With no enemy in reach, an aimed area lands this far ahead.
local AHEAD = 12
local AIM_COSINE = math.cos(math.rad(60))

local function level(from: vector, to: vector): vector
    return vector.create(to.x - from.x, 0, to.z - from.z)
end

local function aimed(origin: vector, aim: vector, targets: { Target }, reach: number): Target?
    local best: Target?, bestDistance = nil, reach
    for _, target in targets do
        local offset = level(origin, target.position)
        local distance = vector.magnitude(offset)
        local ahead = distance < 1e-3 or vector.dot(offset, aim) / distance >= AIM_COSINE
        if ahead and distance <= bestDistance then
            best, bestDistance = target, distance
        end
    end
    return best
end

local function center(origin: vector, aim: vector, targets: { Target }, reach: number): vector
    local target = aimed(origin, aim, targets, reach)
    return if target then target.position else origin + aim * math.min(AHEAD, reach)
end

local function onPath(origin: vector, aim: vector, target: vector, length: number, width: number): boolean
    local offset = level(origin, target)
    local along = vector.dot(offset, aim)
    local aside = vector.magnitude(offset - aim * along)
    -- The body of an enemy sticks out, so its middle may lie a little past the end.
    return along >= -1 and along <= length + 1 and aside <= width
end

-- `middle` is where an area lands. Other shapes start from `origin`.
local function reached(skill: Skill, origin: vector, aim: vector, middle: vector?, targets: { Target }): { Reached }
    local list: { Reached } = {}
    if skill.shape == "chain" then
        local first = aimed(origin, aim, targets, skill.reach)
        if not first then
            return list
        end
        table.insert(list, { id = first.id, damage = skill.damage })
        local others: { Target } = {}
        for _, target in targets do
            if target ~= first and vector.magnitude(target.position - first.position) <= skill.width then
                table.insert(others, target)
            end
        end
        table.sort(others, function(a: Target, b: Target): boolean
            return vector.magnitude(a.position - first.position) < vector.magnitude(b.position - first.position)
        end)
        local falloff: { number } = skill.falloff or {}
        for index, damage in ipairs(falloff) do
            local target = others[index]
            if target then
                table.insert(list, { id = target.id, damage = damage })
            end
        end
        return list
    end
    for _, target in targets do
        local hit = false
        if skill.shape == "path" then
            hit = onPath(origin, aim, target.position, skill.reach, skill.width)
        elseif skill.shape == "ring" then
            hit = vector.magnitude(level(origin, target.position)) <= skill.reach
        elseif skill.shape == "area" and middle then
            hit = vector.magnitude(level(middle, target.position)) <= skill.width
        end
        if hit then
            table.insert(list, { id = target.id, damage = skill.damage })
        end
    end
    return list
end

return table.freeze({ center = center, reached = reached })
