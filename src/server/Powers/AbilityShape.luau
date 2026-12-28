--!strict
-- Which enemies a skill reaches. Positions in, ordered enemies out. Nothing calls it yet.
export type Enemy = { id: string, position: vector }
type Found = { enemy: Enemy, distance: number }

-- Sorted by distance, then id, so equal distances always give the same order.
local function nearestFirst(found: { Found }): { Enemy }
    table.sort(found, function(a: Found, b: Found): boolean
        if a.distance ~= b.distance then
            return a.distance < b.distance
        end
        return a.enemy.id < b.enemy.id
    end)
    local enemies: { Enemy } = {}
    for index, entry in found do
        enemies[index] = entry.enemy
    end
    return enemies
end

local function circle(enemies: { Enemy }, center: vector, radius: number): { Enemy }
    local found: { Found } = {}
    for _, enemy in enemies do
        local distance = vector.magnitude(enemy.position - center)
        if distance <= radius then
            table.insert(found, { enemy = enemy, distance = distance })
        end
    end
    return nearestFirst(found)
end

-- A straight, level strip from `origin`. Empty when `direction` has no horizontal part.
local function line(enemies: { Enemy }, origin: vector, direction: vector, length: number, halfWidth: number): { Enemy }
    local flat = vector.create(direction.x, 0, direction.z)
    if vector.magnitude(flat) < 1e-3 then
        return {}
    end
    local forward = vector.normalize(flat)
    local found: { Found } = {}
    for _, enemy in enemies do
        local offset = enemy.position - origin
        local along = vector.dot(offset, forward)
        if along >= 0 and along <= length and vector.magnitude(offset - forward * along) <= halfWidth then
            table.insert(found, { enemy = enemy, distance = along })
        end
    end
    return nearestFirst(found)
end

-- The first enemy, then up to `jumps` others near it. Empty when the first enemy is gone.
local function chain(enemies: { Enemy }, firstId: string, range: number, jumps: number): { Enemy }
    local first: Enemy? = nil
    local others: { Enemy } = {}
    for _, enemy in enemies do
        if enemy.id == firstId then
            first = enemy
        else
            table.insert(others, enemy)
        end
    end
    if not first then
        return {}
    end
    local hit: { Enemy } = { first }
    for index, enemy in circle(others, first.position, range) do
        if index > jumps then
            break
        end
        table.insert(hit, enemy)
    end
    return hit
end

return table.freeze({ circle = circle, line = line, chain = chain })
