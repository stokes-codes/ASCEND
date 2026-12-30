--!strict
-- Who waits on Floors 6 to 100. Every floor puts its groups together in another way. Data only. Provisional: which groups
-- there are, and that the monsters of Floors 6 to 25 also hunt above Floor 50, until those floors have their own.
local Realm = require("./RealmWaves")

local S, W = "HollowStalker", "VaultWarden"
local HOUND, CLEAVER, BELL, MOTH, FLAYER = "CinderHound", "SootCleaver", "AshBellCantor", "MothVesper", "IroncladFlayer"
local REAVER, SOWER, BULWARK, PHALANX = "KilnReaver", "SlagSower", "GrateBulwark", "RelicPhalanx"
local SCRIBE, MENDER, ACOLYTE, CENSER, PRECENTOR = "CinderScribe", "ChoirMender", "BrazierAcolyte", "CenserWarden", "FurnacePrecentor"
local VEIL, DUELIST, LANCER, ECHO = "CrimsonVeil", "MirrorDuelist", "ShardLancer", "EchoCantor"
local SHATTERER, AEGIS, TRIBUNE = "PaneShatterer", "PrismAegis", "GlassTribune"

-- The floor where each of them shows up first. One new monster at a time.
local DEBUT: { [string]: number } = {
    [HOUND] = 6, [CLEAVER] = 7, [BELL] = 8, [MOTH] = 9, [FLAYER] = 10, [REAVER] = 11, [SOWER] = 12, [BULWARK] = 13, [PHALANX] = 14,
    [SCRIBE] = 15, [MENDER] = 17, [ACOLYTE] = 18, [CENSER] = 20, [PRECENTOR] = 22,
    [VEIL] = 26, [DUELIST] = 27, [LANCER] = 28, [ECHO] = 29, [SHATTERER] = 30, [AEGIS] = 31, [TRIBUNE] = 33,
}
-- The first waves of the Ashen Depths and of the Abyss, floor by floor. A newcomer comes twice.
local OWN: { [number]: { { string } } } = {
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
    [26] = { { VEIL, VEIL, VEIL }, { VEIL, VEIL, VEIL, VEIL }, { VEIL, VEIL } },
    [27] = { { DUELIST, DUELIST }, { DUELIST, VEIL, VEIL }, { VEIL, VEIL, VEIL } },
    [28] = { { LANCER, LANCER }, { LANCER, DUELIST, VEIL }, { DUELIST, DUELIST } },
    [29] = { { ECHO, ECHO, VEIL }, { ECHO, LANCER, DUELIST }, { LANCER, LANCER } },
    [30] = { { SHATTERER, VEIL }, { SHATTERER, ECHO, ECHO }, { DUELIST, LANCER } },
    [31] = { { AEGIS, ECHO }, { AEGIS, DUELIST }, { ECHO, VEIL, VEIL } },
    [32] = { { LANCER, DUELIST }, { SHATTERER, LANCER }, { AEGIS, VEIL } },
    [33] = { { VEIL, VEIL, ECHO }, { TRIBUNE, VEIL }, { SHATTERER, ECHO } },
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
-- The same for the Crimson Abyss.
local ABYSS_OPENINGS: { { string } } = {
    { VEIL, VEIL, ECHO }, { DUELIST, DUELIST }, { SHATTERER, VEIL }, { LANCER, LANCER }, { AEGIS, ECHO }, { DUELIST, LANCER },
    { VEIL, VEIL, VEIL }, { SHATTERER, ECHO }, { AEGIS, VEIL }, { ECHO, ECHO, VEIL },
}
local ABYSS_ANSWERS: { { string } } = {
    { TRIBUNE, ECHO }, { SHATTERER, LANCER }, { DUELIST, VEIL, ECHO }, { AEGIS, DUELIST }, { LANCER, VEIL, VEIL }, { TRIBUNE, VEIL },
    { SHATTERER, AEGIS }, { DUELIST, LANCER, ECHO }, { SHATTERER, VEIL, VEIL }, { AEGIS, ECHO, ECHO }, { LANCER, ECHO, VEIL },
    { AEGIS, LANCER }, { SHATTERER, DUELIST },
}
local ABYSS: Realm.Lists = { from = 26, to = 50, debut = DEBUT, own = OWN, openings = ABYSS_OPENINGS, answers = ABYSS_ANSWERS }
local DEPTHS: Realm.Lists = { from = 6, to = 100, debut = DEBUT, own = OWN, openings = OPENINGS, answers = ANSWERS }
-- The first one that has the floor counts. Realm.SHATTERED and Realm.FALLEN join before DEPTHS when their models are in the game.
local LISTS = { ABYSS, DEPTHS }

-- The next group on the list in which nobody is still a stranger on this floor.
local function pick(list: { { string } }, number: number, floor: number, debut: { [string]: number }): { string }
    for index = number, number + #list - 1 do
        local group = list[index % #list + 1]
        local known = true
        for _, kind in group do
            known = known and (debut[kind] or 0) <= floor
        end
        if known then
            return group
        end
    end
    error(`nobody for floor {floor}`)
end

-- Two waves, then `extra` more. The lists of a realm have no common length, so their pairs take long to come back.
local function mix(lists: Realm.Lists, floor: number, extra: number): { { string } }
    local waves: { { string } } = {}
    for index = 1, 2 + extra do
        local own = lists.own[floor] and lists.own[floor][index]
        if own then
            waves[index] = own
        elseif index % 2 == 1 then
            waves[index] = pick(lists.openings, floor * (if index == 1 then 1 else 5) + index - 1, floor, lists.debut)
        else
            waves[index] = pick(lists.answers, if index == 2 then floor * 3 else floor * 7 + 1, floor, lists.debut)
        end
    end
    return waves
end

local function of(floor: number, extra: number): { { string } }
    for _, lists in LISTS do
        if floor >= lists.from and floor <= lists.to then
            return mix(lists, floor, extra)
        end
    end
    error(`nobody for floor {floor}`)
end

return table.freeze({ of = of, mix = mix })
