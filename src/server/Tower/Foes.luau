--!strict
-- Who a player meets from a floor on, nearest first. The client loads their models in this order.
local Bosses = require("../Enemies/BossTuning")
local EnemyTuning = require("../Enemies/Tuning")
local Moves = require("../Enemies/Moves")
local Summon = require("../Enemies/FutureTuning").HollowSentinel.Summon

-- How many floors ahead.
local FLOORS = 3
-- Who stands in a wave that names nobody, as in EnemyService.
local USUAL = "HollowStalker"

-- An attribute holds a text and no list.
local function ahead(floor: number, lastFloor: number): string
    local names: { string } = {}
    local function add(name: string)
        if not table.find(names, name) then
            table.insert(names, name)
        end
    end
    for number = floor, math.min(floor + FLOORS, lastFloor) do
        local encounter = EnemyTuning.encounterAt(number)
        local waves: { EnemyTuning.Wave } = if encounter then encounter.waves else {}
        for _, wave in waves do
            local slots: { EnemyTuning.Slot } = wave.slots or { { kind = USUAL } }
            for _, slot in slots do
                add(slot.kind)
                if slot.kind == "HollowSentinel" then
                    add(Summon.kind)
                end
                local boss = Bosses[slot.kind]
                local trials: { Moves.Trial } = if boss and boss.trials then boss.trials else {}
                for _, trial in trials do
                    if trial.helpers then
                        add(trial.helpers.kind)
                    end
                end
            end
        end
    end
    return table.concat(names, ",")
end

return table.freeze({ ahead = ahead })
