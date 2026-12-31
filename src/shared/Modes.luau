--!strict
-- The ways to play, in the order in which the lobby shows them. The words are proposals.
-- TowerService decides how many players a mode takes; tests/mode_screen.luau holds the two together.
export type Mode = { id: string, name: string, line: string, size: number, isOpen: boolean }

local list: { Mode } = {
    { id = "Solo", name = "Solo", line = "Climb the tower alone.", size = 1, isOpen = true },
    { id = "Duo", name = "Duo", line = "Two players, twice the enemies.", size = 2, isOpen = true },
    { id = "Trio", name = "Trio", line = "Three players, three times the enemies.", size = 3, isOpen = true },
    { id = "Squad", name = "Squad", line = "Four players, four times the enemies.", size = 4, isOpen = true },
    { id = "Limitless", name = "Limitless", line = "One arena. The waves never end.", size = 1, isOpen = false },
}

local function get(id: any): Mode?
    for _, mode in list do
        if mode.id == id then
            return mode
        end
    end
    return nil
end

return table.freeze({ list = table.freeze(list), get = get })
