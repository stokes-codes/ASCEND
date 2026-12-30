--!strict
-- Who waits on Floors 6 to 100, until the enemies of those floors have their bodies. Every floor puts groups of the three
-- known ones together in another way. Data only. Provisional: which groups there are.
local S, C, W = "HollowStalker", "AshCantor", "VaultWarden"

-- An opening weighs 6 and an answer 6 to 8, counting a Warden as two others. So every floor is about as hard as the fights
-- of Floors 2 to 4, and what makes it harder is its number, not its luck.
local OPENINGS: { { string } } = { { S, S, C }, { W, S }, { S, S, S }, { C, C, S }, { W, C }, { C, C, C } }
local ANSWERS: { { string } } = { { S, S, W }, { S, C, W }, { W, W }, { S, S, C, C }, { C, C, W }, { S, S, S, C }, { S, S, S, S } }

local function pick(list: { { string } }, number: number): { string }
    return list[number % #list + 1]
end

-- Two waves, then `extra` more. The lists have no common length, so the pairs come back only after 42 floors.
local function of(floor: number, extra: number): { { string } }
    local waves = { pick(OPENINGS, floor), pick(ANSWERS, floor * 3) }
    for index = 1, extra do
        table.insert(waves, if index % 2 == 1 then pick(OPENINGS, floor * 5 + 2 + index) else pick(ANSWERS, floor * 2 + 1))
    end
    return waves
end

return table.freeze({ of = of })
