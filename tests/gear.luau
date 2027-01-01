--!strict
-- Chests, armor and what a level is worth. No Roblox instances.
-- Expected values are the provisional numbers of 2027-01-01, written out by hand and not read from Gear.
local DataService = require("../src/server/Data/DataService") :: any
local Gear = require("../src/shared/Gear") :: any
local GearService = require("../src/server/Progression/GearService") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, name .. "\n    " .. tostring(err))
    end
end
local function equal(actual: any, expected: any, label: string?)
    if actual ~= expected then
        error(`{label or "value"}: expected {expected}, got {actual}`, 2)
    end
end
local function near(actual: number, expected: number, label: string?)
    if math.abs(actual - expected) > 1e-6 then
        error(`{label or "value"}: expected {expected}, got {actual}`, 2)
    end
end
local function refused(result: any, reason: string)
    equal(result.ok, false, "ok")
    equal(result.reason, reason, "reason")
end

local function shop(gold: number): any
    local s: any = { ada = { UserId = 1 }, bo = { UserId = 2 }, running = false, floor = nil }
    local store = DataService.new()
    s.store = store
    if gold > 0 then
        store.applyGrant(s.ada, "Gold", gold, "start", function(profile: any) profile.gold += gold end)
    end
    s.gear = GearService.new({
        catalog = Gear,
        getProfile = store.service.GetProfile,
        applyGrant = store.applyGrant,
        isShopOpen = function(_player: any) return not s.running end,
        getFloor = function(_player: any) return s.floor end,
    })
    function s.gold(): number
        return store.service.GetProfile(s.ada).gold
    end
    return s
end

-- What is for sale
test("every chest has fixed contents and costs more than the one before, starting with the first three", function()
    local expected = {
        { "cinder-cache", 80, "ashen_guard" },
        { "keeper-reliquary", 150, "sanctuary_iron" },
        { "depths-strongbox", 300, "sentinel_plate" },
    }
    equal(#Gear.chests, 19)
    for index, row in expected do
        local chest = Gear.chests[index]
        equal(chest.id, row[1])
        equal(chest.price, row[2])
        equal(chest.armorId, row[3])
        assert(Gear.armor[chest.armorId], "no such armor")
    end
    local last: any, seen: { [string]: boolean } = { price = 0, power = -1, protection = 0 }, {}
    for _, chest in Gear.chests do
        local armor = Gear.armor[chest.armorId]
        assert(armor and armor.id == chest.armorId and not seen[armor.id], `{chest.id}: no such armor, or twice`)
        seen[armor.id] = true
        assert(table.isfrozen(chest) and table.isfrozen(armor), "must stay as shown")
        assert(chest.price > last.price and chest.price <= 1000, `{chest.id}: price`)
        assert(armor.power > last.power and armor.protection >= last.protection, `{armor.id} is weaker than the one before`)
        assert(armor.protection <= 0.77 and armor.power <= 0.32, `{armor.id} makes the fight too easy`)
        assert(#chest.id <= 36 and #armor.id <= 36, "longer than a request may be")
        last = { price = chest.price, power = armor.power, protection = armor.protection }
    end
end)

-- Strength
test("each level adds 3 percent damage, up to level 100", function()
    for level, expected in { 1, 1.03, 1.06, 1.09, 1.12, 1.15, 1.18 } do
        near(Gear.boost(level, nil).dealt, expected, `level {level}`)
        equal(Gear.boost(level, nil).taken, 1)
    end
    near(Gear.boost(100, nil).dealt, 3.97)
    near(Gear.boost(101, nil).dealt, 3.97)
end)
test("armor adds to the level", function()
    near(Gear.boost(1, "ashen_guard").dealt, 1)
    near(Gear.boost(1, "ashen_guard").taken, 0.88)
    near(Gear.boost(3, "sanctuary_iron").dealt, 1.14)
    near(Gear.boost(3, "sanctuary_iron").taken, 0.80)
    near(Gear.boost(6, "sentinel_plate").dealt, 1.30)
    near(Gear.boost(6, "sentinel_plate").taken, 0.73)
    equal(Gear.boost(1, "nonsense").taken, 1, "unknown armor does nothing")
end)

-- Buying
test("a chest costs its price once and puts the armor on", function()
    local s = shop(100)
    local bought = s.gear.Buy(s.ada, "cinder-cache")
    equal(bought.ok, true)
    equal(bought.armorId, "ashen_guard")
    equal(s.gold(), 20)
    equal(s.gear.Get(s.ada).worn, "ashen_guard")
    equal(s.gear.Get(s.ada).owned.ashen_guard, true)
    refused(s.gear.Buy(s.ada, "cinder-cache"), "Owned")
    equal(s.gold(), 20, "a double click pays once")
end)
test("too little Gold changes nothing, and earning the rest makes it work", function()
    local s = shop(79)
    refused(s.gear.Buy(s.ada, "cinder-cache"), "NotEnoughGold")
    equal(s.gold(), 79)
    equal(s.gear.Get(s.ada).owned.ashen_guard, nil)
    s.store.applyGrant(s.ada, "Gold", 1, "one more", function(profile: any) profile.gold += 1 end)
    equal(s.gear.Buy(s.ada, "cinder-cache").ok, true, "exactly enough")
    equal(s.gold(), 0)
end)
test("nothing can be bought or changed during a run", function()
    local s = shop(500)
    s.gear.Buy(s.ada, "cinder-cache")
    s.gear.Buy(s.ada, "keeper-reliquary")
    s.running = true
    refused(s.gear.Buy(s.ada, "depths-strongbox"), "InRun")
    refused(s.gear.Wear(s.ada, "ashen_guard"), "InRun")
    equal(s.gold(), 270)
    equal(s.gear.Get(s.ada).worn, "sanctuary_iron")
end)
test("unknown chests, unknown armor and people without a profile are refused", function()
    local s = shop(500)
    refused(s.gear.Buy(s.ada, "golden-chest"), "Invalid")
    refused(s.gear.Wear(s.ada, "golden-armor"), "Invalid")
    refused(s.gear.Buy({ UserId = nil }, "cinder-cache"), "Invalid")
    equal(s.gold(), 500)
end)

-- Wearing
test("only armor that is owned can be worn, and it can be changed back", function()
    local s = shop(500)
    refused(s.gear.Wear(s.ada, "ashen_guard"), "NotOwned")
    s.gear.Buy(s.ada, "cinder-cache")
    s.gear.Buy(s.ada, "keeper-reliquary")
    equal(s.gear.Wear(s.ada, "ashen_guard").ok, true)
    equal(s.gear.Wear(s.ada, "ashen_guard").ok, true, "twice is harmless")
    equal(s.gear.Get(s.ada).worn, "ashen_guard")
end)
test("players do not share armor", function()
    local s = shop(500)
    s.gear.Buy(s.ada, "cinder-cache")
    equal(s.gear.Get(s.bo).worn, nil)
    refused(s.gear.Wear(s.bo, "ashen_guard"), "NotOwned")
end)
test("what Get returns cannot be used to give yourself armor", function()
    local s = shop(0)
    s.gear.Get(s.ada).owned.sentinel_plate = true
    refused(s.gear.Wear(s.ada, "sentinel_plate"), "NotOwned")
end)
test("the boost follows the level and the armor of that player", function()
    local s = shop(500)
    near(s.gear.GetBoost(s.ada).dealt, 1)
    s.gear.Buy(s.ada, "depths-strongbox")
    near(s.gear.GetBoost(s.ada).dealt, 1.15)
    near(s.gear.GetBoost(s.ada).taken, 0.73)
    s.store.applyGrant(s.ada, "Experience", 1, "level", function(profile: any) profile.level = 2 end)
    near(s.gear.GetBoost(s.ada).dealt, 1.18)
end)

-- Requests from the network
-- Swords. Joshua, 2026-12-29: "add an option to buy things like swords".
test("every weapon costs more, hits harder and stays sharp longer than the one before it", function()
    local expected = {
        { "cinder_edge", 120, 0.14 }, { "keepers_oath", 260, 0.42 }, { "hollowfang", 600, 0.95 }, { "vaultsplitter", 800, 1.72 }, { "crownless", 1000, 3 },
    }
    equal(#Gear.swords, 25)
    local last: any = { price = 0, power = 0, sharpTo = 5 }
    for _, sword in Gear.swords do
        assert(sword.price > last.price and sword.price <= 1000, `{sword.id}: price`)
        assert(sword.power > last.power and sword.sharpTo > last.sharpTo, `{sword.id} is no better than the one before`)
        assert(sword.sharpTo - last.sharpTo <= 6, `nothing new to buy before {sword.id}`)
        assert(#sword.id <= 36, "longer than a request may be")
        last = sword
    end
    -- These five keep their price. Joshua, 2027-01-01: the best sword is "super OP on the early stages".
    for _, row in expected do
        local sword: any = Gear.swordById(row[1])
        equal(sword.price, row[2])
        near(sword.power, row[3])
        assert(table.isfrozen(sword), "must stay as shown")
        assert(not Gear.armor[sword.id] and not Gear.chestById(sword.id), "one name for two things")
    end
    equal(Gear.swordById("ashen_guard"), nil)
end)
test("a sword costs its price once, goes into the hand and leaves the armor on", function()
    local s = shop(500)
    s.gear.Buy(s.ada, "cinder-cache")
    local bought = s.gear.Buy(s.ada, "cinder_edge")
    equal(bought.ok, true)
    equal(s.gold(), 300)
    local gear = s.gear.Get(s.ada)
    equal(gear.sword, "cinder_edge")
    equal(gear.worn, "ashen_guard")
    refused(s.gear.Buy(s.ada, "cinder_edge"), "Owned")
    equal(s.gold(), 300)
    near(s.gear.GetBoost(s.ada).dealt, 1.14)
    near(s.gear.GetBoost(s.ada).taken, 0.88)
end)
test("everything on sale can really be paid for: the Gold store takes at most 1000 at a time", function()
    local s = shop(0)
    for step = 1, 60 do
        s.store.applyGrant(s.ada, "Gold", 500, "earned" .. step, function(profile: any) profile.gold += 500 end)
    end
    for _, list in { Gear.chests, Gear.swords } do
        for _, offer in list do
            local before = s.gold()
            local result = s.gear.Buy(s.ada, offer.id)
            assert(result.ok, `{offer.id} for {offer.price} Gold: {result.reason}`)
            equal(before - s.gold(), offer.price, offer.id)
        end
    end
end)
test("swords follow the same rules as armor", function()
    local s = shop(400)
    refused(s.gear.Buy(s.ada, "hollowfang"), "NotEnoughGold")
    refused(s.gear.Wear(s.ada, "cinder_edge"), "NotOwned")
    s.gear.Buy(s.ada, "cinder_edge")
    s.gear.Buy(s.ada, "keepers_oath")
    equal(s.gear.Get(s.ada).sword, "keepers_oath")
    equal(s.gear.Wear(s.ada, "cinder_edge").ok, true)
    equal(s.gear.Get(s.ada).sword, "cinder_edge")
    s.running = true
    refused(s.gear.Wear(s.ada, "keepers_oath"), "InRun")
    refused(s.gear.Buy(s.ada, "hollowfang"), "InRun")
    equal(s.gear.Get(s.bo).sword, "plain_sword", "what one player buys is not in the hand of another")
end)
-- Joshua, 2027-01-01: "add in a robux sword and armour that are better than all the ones that can be bought with coins".
test("the two Robux items beat everything that Gold buys, and never go dull", function()
    local sword, armor = Gear.swordById("eclipse_blade"), Gear.armor.eclipse_plate
    assert(sword and armor, "not there")
    for _, other in Gear.swords do assert(sword.power > other.power and sword.id ~= other.id, other.id) end
    for id, other in Gear.armor do
        assert(id == armor.id or (armor.protection > other.protection and armor.power > other.power), id)
    end
    -- Limitless counts its floors on above 100.
    for _, floor in { 1, 100, 150, 400 } do equal(Gear.keenness(sword.id, floor), 1, `floor {floor}`) end
end)
test("Gold, a made up request or somebody else's purchase never give a Robux item", function()
    local s = shop(1000)
    for _, id in { "eclipse_blade", "eclipse_plate" } do
        refused(s.gear.Buy(s.ada, id), "Invalid")
        refused(s.gear.Wear(s.ada, id), "NotOwned")
    end
    equal(s.gold(), 1000)
    equal(s.gear.SetPremium(s.bo, "eclipse_blade", true), true)
    refused(s.gear.Wear(s.ada, "eclipse_blade"), "NotOwned")
    -- And what Gold buys does not come this way.
    equal(s.gear.SetPremium(s.ada, "crownless", true), false)
    equal(s.gear.SetPremium(s.ada, "uncrowned_champion", true), false)
    equal(s.gear.Get(s.ada).sword, "plain_sword")
end)
test("a Robux item is worn as soon as Roblox says it is theirs, and only then once", function()
    local s = shop(500)
    s.gear.Buy(s.ada, "cinder-cache")
    equal(s.gear.SetPremium(s.ada, "eclipse_plate", true), true)
    equal(s.gear.SetPremium(s.ada, "eclipse_blade", true), true)
    local gear = s.gear.Get(s.ada)
    equal(gear.worn, "eclipse_plate")
    equal(gear.sword, "eclipse_blade")
    near(s.gear.GetBoost(s.ada).taken, 1 - Gear.armor.eclipse_plate.protection)
    -- The player's own choice stays when Roblox is asked again.
    s.gear.Wear(s.ada, "ashen_guard")
    equal(s.gear.SetPremium(s.ada, "eclipse_plate", true), false)
    equal(s.gear.Get(s.ada).worn, "ashen_guard")
    equal(s.gear.Wear(s.ada, "eclipse_plate").ok, true)
    -- A pass that is gone, after a refund for example.
    equal(s.gear.SetPremium(s.ada, "eclipse_plate", false), true)
    equal(s.gear.SetPremium(s.ada, "eclipse_blade", false), true)
    gear = s.gear.Get(s.ada)
    equal(gear.worn, nil)
    equal(gear.sword, "plain_sword")
    equal(gear.owned.ashen_guard, true)
    refused(s.gear.Wear(s.ada, "eclipse_plate"), "NotOwned")
end)
-- Joshua, 2026-12-31: "make the player spawn with them most basic sword".
test("everybody starts with the plain sword in hand, and it is worth what the empty hand was", function()
    local s = shop(500)
    local gear = s.gear.Get(s.ada)
    equal(gear.sword, "plain_sword")
    equal(gear.owned.plain_sword, true)
    equal(gear.worn, nil)
    near(s.gear.GetBoost(s.ada).dealt, 1)
    near(s.gear.GetBoost(s.ada).taken, 1)
    for _, row in { { 5, 1 }, { 6, 0.95 }, { 100, 0.40 } } do
        s.floor = row[1]
        near(s.gear.GetBoost(s.ada).blade, row[2], `floor {row[1]}`)
    end
    -- It is not for sale, and it can be taken back in hand after another one.
    refused(s.gear.Buy(s.ada, "plain_sword"), "Owned")
    equal(s.gold(), 500)
    for _, sword in Gear.swords do assert(sword.id ~= "plain_sword", "on the shelf") end
    s.gear.Buy(s.ada, "cinder_edge")
    equal(s.gear.Wear(s.ada, "plain_sword").ok, true)
    equal(s.gear.Get(s.ada).sword, "plain_sword")
end)
test("the starter sword goes dull above Floor 5, and every better sword lasts longer", function()
    for _, row in {
        -- sword, floor, share of its damage
        { nil, 1, 1 }, { nil, 5, 1 }, { nil, 6, 0.95 }, { nil, 10, 0.75 }, { nil, 17, 0.40 }, { nil, 100, 0.40 },
        { "cinder_edge", 12, 1 }, { "cinder_edge", 13, 0.95 }, { "cinder_edge", 24, 0.40 },
        { "keepers_oath", 25, 1 }, { "keepers_oath", 30, 0.75 }, { "keepers_oath", 60, 0.40 },
        { "hollowfang", 45, 1 }, { "hollowfang", 50, 0.75 }, { "hollowfang", 100, 0.40 },
        { "vaultsplitter", 70, 1 }, { "vaultsplitter", 80, 0.50 }, { "crownless", 71, 1 }, { "crownless", 100, 1 },
    } :: { any } do
        near(Gear.keenness(row[1], row[2]), row[3], `{row[1] or "starter"} on Floor {row[2]}`)
    end
    -- No floor: the Sanctuary.
    equal(Gear.keenness(nil, nil), 1)
end)
test("only the sword goes dull: skills, level and armor keep their strength", function()
    local s = shop(1000)
    s.floor = 10
    near(s.gear.GetBoost(s.ada).blade, 0.75)
    near(s.gear.GetBoost(s.ada).dealt, 1)
    s.gear.Buy(s.ada, "cinder_edge")
    near(s.gear.GetBoost(s.ada).blade, 1)
    s.floor = 15
    near(s.gear.GetBoost(s.ada).blade, 0.85)
    near(s.gear.GetBoost(s.ada).dealt, 1.14)
end)
test("the Gold of a first climb pays for a sharp weapon all the way up, also for one who skips some", function()
    local Tower = require("../src/server/Tower/Tuning") :: any
    local gold, spent, held, worst = 0, 0, nil :: string?, 1
    for floor = 1, 100 do
        worst = math.min(worst, Gear.keenness(held, floor))
        gold += Tower.floorAt(floor).gold
        -- Buys when the one in hand is about to go dull: the best that can be paid for.
        if Gear.keenness(held, floor + 1) < 1 then
            for index = #Gear.swords, 1, -1 do
                local sword = Gear.swords[index]
                if gold - spent >= sword.price and Gear.keenness(sword.id, floor + 1) == 1 then
                    spent += sword.price
                    held = sword.id
                    break
                end
            end
        end
    end
    assert(gold - spent >= 1000, `only {gold - spent} Gold are left for armor`)
    assert(worst >= 0.85, `somebody who buys swords gets as low as {worst}`)
end)
test("only a well formed request is read", function()
    local read = GearService.parse({ action = "Buy", id = "cinder-cache", token = 7 })
    equal(read.action, "Buy")
    equal(read.id, "cinder-cache")
    equal(read.token, 7)
    equal(GearService.parse({ action = "Wear", id = "ashen_guard", token = 1 }).action, "Wear")
    for index, bad in {
        "Buy", {}, { action = "Buy", token = 1 }, { action = "Buy", id = 5, token = 1 },
        { action = "Sell", id = "cinder-cache", token = 1 },
        { action = "Buy", id = "cinder-cache", token = 1, price = 1 },
        { action = "Buy", id = string.rep("x", 37), token = 1 },
        { id = "cinder-cache", token = 1 },
        { action = "Buy", id = "cinder-cache" }, { action = "Buy", id = "cinder-cache", token = "1" },
        { action = "Buy", id = "cinder-cache", token = 0 }, { action = "Buy", id = "cinder-cache", token = 1.5 },
        { action = "Buy", id = "cinder-cache", token = 0 / 0 }, { action = "Buy", id = "cinder-cache", token = math.huge },
    } :: { any } do
        equal(GearService.parse(bad), nil, `payload {index}`)
    end
    equal(GearService.parse(nil), nil)
end)

if #failures > 0 then
    error(`{#failures} of {count} gear tests failed:\n` .. table.concat(failures, "\n"))
end
print(`Gear tests passed: {count}`)
