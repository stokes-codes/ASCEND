--!strict
-- The ways to play: where to go and how many go together. The words are proposals.
-- `gate` is where a gate stands in the lobby, sideways from the middle of the north wall. There are two, one for each world,
-- and how many go together is picked on the screen. World "Tower" is what players read as the campaign.
-- TowerService and LimitlessService decide how many players a mode takes; tests/mode_screen.luau holds them together.
export type World = "Tower" | "Limitless"
export type Mode = { id: string, world: World, name: string, line: string, size: number, isOpen: boolean, gate: number? }

local list: { Mode } = {
    { id = "Solo", world = "Tower", name = "Solo", line = "Climb the tower alone.", size = 1, isOpen = true, gate = -14 },
    { id = "Duo", world = "Tower", name = "Duo", line = "2 players. Face more foes and share bosses.", size = 2, isOpen = true, gate = nil },
    { id = "Trio", world = "Tower", name = "Trio", line = "3 players. Face more foes and share bosses.", size = 3, isOpen = true, gate = nil },
    { id = "Squad", world = "Tower", name = "Squad", line = "4 players. Face more foes and share bosses.", size = 4, isOpen = true, gate = nil },
    { id = "Limitless", world = "Limitless", name = "Limitless", line = "One arena. The waves never end.", size = 1, isOpen = true, gate = 14 },
    { id = "LimitlessDuo", world = "Limitless", name = "Limitless Duo", line = "2 players. Fight waves and share bosses.", size = 2, isOpen = true, gate = nil },
    { id = "LimitlessTrio", world = "Limitless", name = "Limitless Trio", line = "3 players. Fight waves and share bosses.", size = 3, isOpen = true, gate = nil },
    { id = "LimitlessSquad", world = "Limitless", name = "Limitless Squad", line = "4 players. Fight waves and share bosses.", size = 4, isOpen = true, gate = nil },
}

-- Image IDs, 0 for none yet. Every size of Limitless shares one. Gemini's paintings (PR 201).
local pictures: { [string]: number } = {
    Solo = 80579988545554, Duo = 88093999881020, Trio = 135656448033009, Squad = 100198621891168,
    Limitless = 140562362635591,
}

local function get(id: any): Mode?
    for _, mode in list do
        if mode.id == id then
            return mode
        end
    end
    return nil
end

-- The way to play for a place to go and a number of players.
local function of(world: World, size: number): Mode?
    for _, mode in list do
        if mode.world == world and mode.size == size then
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
        if mode.gate and math.abs(x - mode.gate) <= HALF then
            return mode.id
        end
    end
    return nil
end

return table.freeze({ list = table.freeze(list), pictures = table.freeze(pictures), get = get, of = of, gateAt = gateAt })
