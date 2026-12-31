--!strict
-- The ways to play, in the order in which the lobby shows them. The words are proposals.
-- `gate` is where the mode's gate stands in the lobby, sideways from the middle of the north wall.
-- TowerService decides how many players a mode of the tower takes; tests/mode_screen.luau holds the two together.
-- Limitless has a service of its own (Server/Limitless).
export type Mode = { id: string, name: string, line: string, size: number, isOpen: boolean, gate: number }

local list: { Mode } = {
    { id = "Solo", name = "Solo", line = "Climb the tower alone.", size = 1, isOpen = true, gate = 0 },
    { id = "Duo", name = "Duo", line = "Two players, twice the enemies.", size = 2, isOpen = true, gate = -14 },
    { id = "Trio", name = "Trio", line = "Three players, three times the enemies.", size = 3, isOpen = true, gate = -28 },
    { id = "Squad", name = "Squad", line = "Four players, four times the enemies.", size = 4, isOpen = true, gate = 14 },
    { id = "Limitless", name = "Limitless", line = "One arena. The waves never end.", size = 1, isOpen = true, gate = 28 },
}

local function get(id: any): Mode?
    for _, mode in list do
        if mode.id == id then
            return mode
        end
    end
    return nil
end

-- Which gate somebody is walking into, from the middle of the lobby's floor. -z is north.
local NEAR, HALF = -16.5, 4
local function gateAt(x: number, z: number): string?
    if z > NEAR then
        return nil
    end
    for _, mode in list do
        if math.abs(x - mode.gate) <= HALF then
            return mode.id
        end
    end
    return nil
end

return table.freeze({ list = table.freeze(list), get = get, gateAt = gateAt })
