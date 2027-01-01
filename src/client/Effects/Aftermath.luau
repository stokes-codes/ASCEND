--!strict
-- What an attack leaves behind on the floor for a moment: scorched spots, cracks with a last spark in them, patches of
-- frost. Plain numbers, no Roblox instances. Only for the eye: nothing here can be hit, and nothing breaks.
export type Kind = "Scorch" | "Crack" | "Frost"
-- `turn` in radians. `delay` in seconds after the marks begin.
export type Mark = { at: vector, size: number, turn: number, delay: number }
export type Trace = {
    kind: Kind,
    marks: { Mark },
    stays: number,
    -- Ground that keeps burning or freezing shows its marks when that ends.
    late: boolean,
}
export type Shelf<T> = { add: (item: T) -> (), remove: (item: T) -> () }

-- The top of a mark over the floor. The lowest enemy warning starts at 0.05, so a mark never covers one.
local TOP = 0.035
-- Marks of everybody together. Beyond that the oldest go.
local MOST = 28
local HOP_DELAY = 0.11

local COLORS: { [Kind]: { number } } = {
    Scorch = { 34, 24, 22 },
    Crack = { 92, 74, 148 },
    Frost = { 214, 238, 250 },
}

type Place = { origin: vector, aim: vector, center: vector, hops: { vector } }
type Spot = { at: vector, size: number, delay: number }

-- `degrees` to the side of the aim.
local function ahead(place: Place, distance: number, degrees: number): vector
    local angle = math.rad(degrees)
    local side = vector.create(-place.aim.z, 0, place.aim.x)
    return place.origin + (place.aim * math.cos(angle) + side * math.sin(angle)) * distance
end

local function lane(place: Place, distances: { number }, size: number, seconds: number): { Spot }
    local spots: { Spot } = {}
    for index, distance in distances do
        table.insert(spots, { at = ahead(place, distance, 0), size = size, delay = seconds * index / #distances })
    end
    return spots
end

local function around(middle: vector, count: number, radius: number, size: number, turn: number, delay: number): { Spot }
    local spots: { Spot } = {}
    for index = 1, count do
        local angle = index / count * 2 * math.pi + turn
        table.insert(spots, { at = middle + vector.create(math.cos(angle), 0, math.sin(angle)) * radius, size = size, delay = delay })
    end
    return spots
end

type Plan = { kind: Kind, stays: number, late: boolean?, spots: (place: Place, turn: number) -> { Spot } }
local PLANS: { [string]: Plan } = {
    FlameSkill1 = { kind = "Scorch", stays = 2.2, spots = function(place): { Spot }
        return {
            { at = ahead(place, 5, 0), size = 2.4, delay = 0.03 }, { at = ahead(place, 10, -20), size = 3, delay = 0.07 },
            { at = ahead(place, 10, 20), size = 3, delay = 0.07 }, { at = ahead(place, 13.5, 0), size = 2.6, delay = 0.1 },
        }
    end },
    FlameSkill2 = { kind = "Scorch", stays = 2.4, late = true, spots = function(place): { Spot }
        return lane(place, { 2, 5, 8 }, 2.8, 0)
    end },
    FlameSkill3 = { kind = "Scorch", stays = 2.6, spots = function(place, turn): { Spot }
        return around(place.origin, 6, 8.5, 3.4, turn, 0.3)
    end },
    FlameUltimate = { kind = "Scorch", stays = 3.6, spots = function(place, turn): { Spot }
        local spots = around(place.center, 5, 10.5, 4, turn, 0.3)
        table.insert(spots, { at = place.center, size = 6, delay = 0.05 })
        return spots
    end },
    LightningSkill1 = { kind = "Crack", stays = 1.8, spots = function(place): { Spot }
        return lane(place, { 2, 7, 12 }, 2, 0.24)
    end },
    LightningSkill2 = { kind = "Crack", stays = 1.8, spots = function(place): { Spot }
        return lane(place, { 9, 18, 26 }, 2.2, 0.12)
    end },
    LightningSkill3 = { kind = "Crack", stays = 2, spots = function(place): { Spot }
        local spots: { Spot } = {}
        for index, hop in place.hops do
            table.insert(spots, { at = hop, size = 3, delay = (index - 1) * HOP_DELAY })
        end
        return spots
    end },
    LightningUltimate = { kind = "Crack", stays = 3.2, spots = function(place, turn): { Spot }
        return around(place.origin, 5, 4, 2.4, turn, 0.05)
    end },
    FrostSkill1 = { kind = "Frost", stays = 2, spots = function(place): { Spot }
        return lane(place, { 6, 12, 18, 24 }, 1.8, 0.16)
    end },
    FrostSkill2 = { kind = "Frost", stays = 2.2, late = true, spots = function(place, turn): { Spot }
        return around(place.center, 4, 5.5, 3.2, turn, 0)
    end },
    FrostSkill3 = { kind = "Frost", stays = 2.2, spots = function(place, turn): { Spot }
        return around(place.origin, 3, 2.6, 2.2, turn, 0.1)
    end },
    FrostUltimate = { kind = "Frost", stays = 3.6, spots = function(place, turn): { Spot }
        return around(place.origin, 7, 11, 4, turn, 0.35)
    end },
}

-- All positions lie on the floor. `random` gives 0 to 1.
local function plan(name: string, origin: vector, aim: vector, center: vector, hops: { vector }, random: () -> number): Trace?
    local found = PLANS[name]
    if not found then
        return nil
    end
    local marks: { Mark } = {}
    for _, spot in found.spots({ origin = origin, aim = aim, center = center, hops = hops }, random() * 2 * math.pi) do
        table.insert(marks, {
            at = spot.at, size = spot.size * (0.85 + random() * 0.3), turn = random() * 2 * math.pi, delay = spot.delay,
        })
    end
    return if #marks > 0 then { kind = found.kind, marks = marks, stays = found.stays, late = found.late == true } else nil
end

-- Holds at most `most` things and hands the oldest to `drop` when one more comes.
local function shelf<T>(most: number, drop: (item: T) -> ()): Shelf<T>
    local items: { T } = {}
    return {
        add = function(item: T)
            table.insert(items, item)
            if #items > most then
                drop(table.remove(items, 1) :: T)
            end
        end,
        remove = function(item: T)
            local index = table.find(items, item)
            if index then
                table.remove(items, index)
            end
        end,
    }
end

return table.freeze({ plan = plan, shelf = shelf, TOP = TOP, MOST = MOST, COLORS = COLORS })
