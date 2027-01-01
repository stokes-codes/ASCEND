--!strict
-- What armor and swords are worth from Floor 1 to Floor 100. No Roblox instances.
-- Joshua, 2027-01-01: "the higher armours should protect you more", high floors hard "to the poin that no armour would kill
-- you in one to two hits", the best set and sword "super OP on the early stages but not ... on the last stages", and
-- "make level one super easy and just the tutiorial type stage".
-- Run: luau tests/gear_worth.luau
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local FloorScaling = require("../src/server/Enemies/FloorScaling") :: any
local Gear = require("../src/shared/Gear") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local PlayerCombat = require("../src/server/Combat/PlayerCombat") :: any
local Crimson = require("../src/server/Enemies/CrimsonTuning") :: any
local Depths = require("../src/server/Enemies/DepthsTuning") :: any
local Fallen = require("../src/server/Enemies/FallenTuning") :: any
local Shattered = require("../src/server/Enemies/ShatteredTuning") :: any

local BEST_ARMOR, BEST_SWORD = "uncrowned_champion", "crownless"
local count, failures = 0, {}
local function test(name: string, run: () -> ())
    count += 1
    local ok, message = pcall(run)
    if not ok then
        table.insert(failures, `{name}\n    {message}`)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 3)
    end
end

-- What each enemy hits for on Floor 1, from the design documents and the lists of moves.
local damages: { [string]: { number } } = { HollowStalker = { 12, 18 }, AshCantor = { 14, 20 }, VaultWarden = { 24, 18 } }
for _, list in { Depths, Crimson, Shattered, Fallen } do
    for kind, info in list do
        damages[kind] = {}
        for _, move in info.moves do
            if move.damage > 0 then
                table.insert(damages[kind], move.damage)
            end
        end
    end
end
-- The middle one of everything that regular enemies throw on a floor.
local function usual(floor: number): number?
    local all: { number } = {}
    for _, wave in EnemyTuning.encounterAt(floor).waves do
        for _, slot in wave.slots or { { kind = "HollowStalker" } } do
            for _, damage in damages[slot.kind] or {} do
                table.insert(all, damage)
            end
        end
    end
    table.sort(all)
    return all[math.ceil(#all / 2)]
end
-- Full health to nothing, for a player whose level is the floor.
local function hitsToDie(floor: number, armorId: string?): number?
    local damage = usual(floor)
    if not damage then
        return nil
    end
    local taken = math.round(FloorScaling.damage(damage, floor) * Gear.boost(floor, armorId, nil, floor).taken)
    return math.ceil(PlayerCombat.maxHealthAt(floor) / taken)
end
local function blowsToKill(kind: string, floor: number, armorId: string?, swordId: string?): number
    local boost = Gear.boost(floor, armorId, swordId, floor)
    local left, blows = Kinds[kind].maxHealth(floor), 0
    while left > 0 do
        left -= math.round(({ 10, 12, 18 })[blows % 3 + 1] * boost.dealt * boost.blade)
        blows += 1
    end
    return blows
end
-- The set for this part of the tower: the nineteen are spread evenly over it.
local function setFor(floor: number): string?
    local index = math.floor(#Gear.chests * floor / 100 + 1e-6)
    return if index > 0 then Gear.chests[index].armorId else nil
end
local function swordFor(floor: number): string
    for _, sword in Gear.swords do
        if sword.sharpTo >= floor then
            return sword.id
        end
    end
    error("no sword")
end

test("without armor the top of the tower kills in one or two hits", function()
    for floor = 90, 99 do
        local hits = hitsToDie(floor)
        check(hits == nil or hits <= 2, `floor {floor}: {hits} hits`)
    end
    for floor = 60, 89 do
        local hits = hitsToDie(floor)
        check(hits == nil or hits <= 4, `floor {floor}: {hits} hits`)
    end
end)
test("the best set takes away more than three quarters of every hit, and each set protects more than the one before", function()
    check(math.abs(Gear.armor[BEST_ARMOR].protection - 0.77) < 1e-9, `{Gear.armor[BEST_ARMOR].protection}`)
    local last = 0
    for _, chest in Gear.chests do
        local protection = Gear.armor[chest.armorId].protection
        check(protection >= last + 0.0199, `{chest.armorId} {protection} after {last}`)
        last = protection
    end
end)
test("the best set and sword are far too strong for the first floors", function()
    for floor = 1, 4 do
        check((hitsToDie(floor, BEST_ARMOR) :: number) >= 15, `floor {floor}: {hitsToDie(floor, BEST_ARMOR)} hits to die`)
        check(blowsToKill("HollowStalker", floor, BEST_ARMOR, BEST_SWORD) <= 2, `floor {floor}: a Stalker`)
    end
    check(blowsToKill("VaultWarden", 4, BEST_ARMOR, BEST_SWORD) <= 4, "a Warden")
end)
test("with them the last floors are still a fight", function()
    for floor = 90, 99 do
        local hits = hitsToDie(floor, BEST_ARMOR)
        check(hits == nil or hits >= 4 and hits <= 9, `floor {floor}: {hits} hits to die`)
        check(blowsToKill("HollowStalker", floor, BEST_ARMOR, BEST_SWORD) >= 4, `floor {floor}: a Stalker`)
    end
end)
test("the Robux set and sword make them easier, not easy", function()
    for floor = 90, 99 do
        local hits = hitsToDie(floor, "eclipse_plate")
        check(hits == nil or hits >= 4 and hits <= 10, `floor {floor}: {hits} hits to die`)
        check(blowsToKill("HollowStalker", floor, "eclipse_plate", "eclipse_blade") >= 4, `floor {floor}: a Stalker`)
    end
end)
test("with the set and sword of its part of the tower every floor is about as hard as the others", function()
    for floor = 10, 99 do
        local hits = hitsToDie(floor, setFor(floor))
        check(hits == nil or hits >= 4 and hits <= 9, `floor {floor}: {hits} hits to die`)
        local blows = blowsToKill("HollowStalker", floor, setFor(floor), swordFor(floor))
        check(blows >= 4 and blows <= 7, `floor {floor}: {blows} blows for a Stalker`)
    end
end)
test("nobody on the first floor has more health than a plain Stalker", function()
    for name, encounter in { first = EnemyTuning.firstRun, later = EnemyTuning.encounterAt(1) } :: { [string]: any } do
        for index, wave in encounter.waves do
            check(60 * (wave.health or 1) <= 60, `{name} {index}: {60 * (wave.health or 1)} health`)
        end
    end
    for _, wave in EnemyTuning.encounterAt(1).waves do
        check(60 * wave.health <= 40, "three blows of the plain sword")
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} gear worth checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Gear worth checks passed ({count})`)
