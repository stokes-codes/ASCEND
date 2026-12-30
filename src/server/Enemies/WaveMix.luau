--!strict
-- Who waits on Floors 6 to 100. Every floor puts its groups together in another way. Data only. Provisional: which groups
-- there are, and that the monsters of Floors 6 to 25 also hunt above them, until those floors have their own.
local S, W = "HollowStalker", "VaultWarden"
local HOUND, CLEAVER, BELL, MOTH, FLAYER = "CinderHound", "SootCleaver", "AshBellCantor", "MothVesper", "IroncladFlayer"
local REAVER, SOWER, BULWARK, PHALANX = "KilnReaver", "SlagSower", "GrateBulwark", "RelicPhalanx"
local SCRIBE, MENDER, ACOLYTE, CENSER, PRECENTOR = "CinderScribe", "ChoirMender", "BrazierAcolyte", "CenserWarden", "FurnacePrecentor"

-- The floor where each of them shows up first. One new monster at a time.
local DEBUT: { [string]: number } = {
    [HOUND] = 6, [CLEAVER] = 7, [BELL] = 8, [MOTH] = 9, [FLAYER] = 10, [REAVER] = 11, [SOWER] = 12, [BULWARK] = 13, [PHALANX] = 14,
    [SCRIBE] = 15, [MENDER] = 17, [ACOLYTE] = 18, [CENSER] = 20, [PRECENTOR] = 22,
}
-- The first two waves of the Ashen Depths, floor by floor. A newcomer comes twice.
local DEPTHS: { [number]: { { string } } } = {
    [6] = { { HOUND, HOUND, S }, { HOUND, HOUND, W } },
    [7] = { { CLEAVER, CLEAVER }, { CLEAVER, HOUND, HOUND } },
    [8] = { { BELL, S, S }, { BELL, HOUND, W } },
    [9] = { { MOTH, MOTH, HOUND }, { MOTH, MOTH, CLEAVER } },
    [10] = { { BELL, MOTH, HOUND }, { FLAYER, BELL } },
    [11] = { { REAVER, HOUND }, { REAVER, CLEAVER } },
    [12] = { { SOWER, SOWER, MOTH }, { REAVER, SOWER, SOWER } },
    [13] = { { BULWARK, BELL }, { BULWARK, MOTH, MOTH } },
    [14] = { { PHALANX, CLEAVER }, { PHALANX, SOWER } },
    [15] = { { SCRIBE, SCRIBE, CLEAVER }, { BULWARK, SCRIBE } },
    [16] = { { HOUND, CLEAVER, MOTH }, { REAVER, CLEAVER } },
    [17] = { { MENDER, CLEAVER, HOUND }, { MENDER, REAVER } },
    [18] = { { ACOLYTE, ACOLYTE, SCRIBE }, { ACOLYTE, BULWARK, MOTH } },
    [19] = { { PHALANX, BELL }, { SOWER, SCRIBE, CLEAVER } },
    [20] = { { CENSER, HOUND }, { CENSER, ACOLYTE, BELL } },
    [21] = { { REAVER, MENDER }, { FLAYER, MOTH } },
    [22] = { { SCRIBE, SOWER, BELL }, { PRECENTOR, ACOLYTE } },
    [23] = { { CENSER, CLEAVER }, { MENDER, BULWARK } },
    [24] = { { CLEAVER, CLEAVER }, { PHALANX, MENDER, SOWER } },
    [25] = { { BULWARK, ACOLYTE }, { PRECENTOR, SCRIBE } },
}

-- An opening weighs 6 and an answer 7 or 8. Small ones count 2, a Cleaver 3, big ones 4, a Flayer or a Precentor 6. So every
-- floor is about as hard as the fights of Floors 2 to 4, and what makes it harder is its number, not its luck.
local OPENINGS: { { string } } = {
    { HOUND, HOUND, S }, { CLEAVER, CLEAVER }, { BELL, S, S }, { MOTH, MOTH, SOWER }, { REAVER, HOUND }, { ACOLYTE, ACOLYTE, SCRIBE },
    { BULWARK, BELL }, { MENDER, PHALANX }, { SOWER, SCRIBE, BELL }, { CENSER, MOTH }, { W, HOUND }, { SCRIBE, HOUND, S }, { REAVER, MENDER },
}
local ANSWERS: { { string } } = {
    { FLAYER, HOUND }, { REAVER, CLEAVER }, { BULWARK, MOTH, MOTH }, { PRECENTOR, ACOLYTE }, { CENSER, CLEAVER }, { MENDER, REAVER, SOWER },
    { PHALANX, SCRIBE, BELL }, { FLAYER, MENDER }, { CLEAVER, CLEAVER, HOUND }, { ACOLYTE, SOWER, SCRIBE, MOTH }, { PRECENTOR, BELL },
    { PHALANX, BULWARK }, { W, SCRIBE, SOWER }, { CENSER, REAVER }, { FLAYER, MOTH }, { CLEAVER, MENDER, ACOLYTE },
}

-- The next group on the list in which nobody is still a stranger on this floor.
local function pick(list: { { string } }, number: number, floor: number): { string }
    for index = number, number + #list - 1 do
        local group = list[index % #list + 1]
        local known = true
        for _, kind in group do
            known = known and (DEBUT[kind] or 0) <= floor
        end
        if known then
            return group
        end
    end
    error(`nobody for floor {floor}`)
end

-- Two waves, then `extra` more. The lists have no common length, so the pairs come back only after 208 floors.
local function of(floor: number, extra: number): { { string } }
    local own = DEPTHS[floor]
    local waves = if own then { own[1], own[2] } else { pick(OPENINGS, floor, floor), pick(ANSWERS, floor * 3, floor) }
    for index = 1, extra do
        table.insert(waves, if index % 2 == 1 then pick(OPENINGS, floor * 5 + 2 + index, floor) else pick(ANSWERS, floor * 7 + 1, floor))
    end
    return waves
end

return table.freeze({ of = of })
