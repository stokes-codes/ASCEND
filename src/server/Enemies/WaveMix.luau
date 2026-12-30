--!strict
-- Who waits on Floors 6 to 100. Every floor puts its groups together in another way. Data only. Provisional: which groups
-- there are, and that the monsters of Floors 6 to 25 also hunt above them, until those floors have their own.
local S, C, W = "HollowStalker", "AshCantor", "VaultWarden"
local H, B, F = "CinderHound", "AshBellCantor", "IroncladFlayer"

-- One new monster at a time: the Hound on Floor 6, the Bell Cantor on Floor 8, the Flayer on Floor 10.
local FIRST: { [number]: { { string } } } = {
    [6] = { { H, H, S }, { H, H, W } },
    [7] = { { W, H }, { S, H, H, H } },
    [8] = { { B, S, S }, { B, H, W } },
    [9] = { { H, H, B }, { B, B, W } },
    [10] = { { H, H, H }, { F, B } },
}

-- An opening weighs 6 and an answer 6 to 8, counting a Warden as two others and a Flayer as three. So every floor is about
-- as hard as the fights of Floors 2 to 4, and what makes it harder is its number, not its luck.
local OPENINGS: { { string } } = { { H, H, S }, { B, S, S }, { W, H }, { C, H, H }, { B, B, H }, { H, H, H }, { S, B, C } }
local ANSWERS: { { string } } = {
    { F, H }, { H, H, W }, { F, B }, { B, B, W }, { S, H, W }, { F, S }, { H, H, H, B }, { F, C }, { C, B, W }, { S, B, H },
}

local function pick(list: { { string } }, number: number): { string }
    return list[number % #list + 1]
end

-- Two waves, then `extra` more. The lists have no common length, so the pairs come back only after 70 floors.
local function of(floor: number, extra: number): { { string } }
    local first = FIRST[floor]
    local waves = if first then { first[1], first[2] } else { pick(OPENINGS, floor), pick(ANSWERS, floor * 3) }
    for index = 1, extra do
        table.insert(waves, if index % 2 == 1 then pick(OPENINGS, floor * 5 + 2 + index) else pick(ANSWERS, floor * 7 + 1))
    end
    return waves
end

return table.freeze({ of = of })
