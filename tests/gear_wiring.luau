-- Run through check_gear.py, which inserts the real GearWiring. GearService, DataService and Gear are the real ones.
local DataService = require("./Data/DataService") :: any
local Gear = require("../shared/Gear") :: any
local GearService = require("./Progression/GearService") :: any

local function signal(): any
    local listeners = {}
    return {
        Connect = function(_, callback) table.insert(listeners, callback) end,
        fire = function(...) for _, callback in listeners do callback(...) end end,
    }
end
local clock = 0
local players: any = { PlayerAdded = signal(), PlayerRemoving = signal() }
local function player(id: number): any
    local p: any = { UserId = id, Parent = players, attributes = {}, answers = {} }
    function p:SetAttribute(name: string, value: any) p.attributes[name] = value end
    return p
end
local ada, bo = player(1), player(2)
players.GetPlayers = function() return { ada } end
local remotes: any = {}
local game = { GetService = function(_, name) assert(name == "Players") return players end }
local Instance = { new = function(class: string)
    assert(class == "RemoteEvent")
    local remote: any = { OnServerEvent = signal(), FireClient = function(_, p, value) table.insert(p.answers, value) end }
    return setmetatable({}, { __index = remote, __newindex = function(_, key, value)
        remote[key] = value
        if key == "Name" then remotes[value] = remote end
    end })
end }
local os = { clock = function() return clock end }
local script = { Parent = { Progression = { GearService = "./Progression/GearService" } } }
local warnings = 0
local later: { () -> () } = {}
local task = { delay = function(_: number, act: () -> ()) table.insert(later, act) end }
local function pass() local due = later later = {} for _, act in due do act() end end
local function warn() warnings += 1 end
local function load(): any
    -- INSERT GEAR
end
local GearWiring = load()

local store = DataService.new()
local running = false
local gear = GearService.new({ catalog = Gear, getProfile = store.service.GetProfile, applyGrant = store.applyGrant,
    isShopOpen = function() return not running end })
local published, broken, refused = 0, false, 0
local browsed: { any } = {}
local setPremium: any, wearPremium: any = nil, nil
local wiring = GearWiring.create({ gear = gear, network = { IsDescendantOf = function() return false end },
    browse = function(p, open) table.insert(browsed, { p, open }) end,
    premium = function(set, wear) setPremium, wearPremium = set, wear end,
    publish = function() published += 1 if broken then error("no HUD") end if refused > 0 then refused -= 1 return false end return true end })
wiring.component.init()
wiring.component.start()
players.PlayerAdded.fire(bo)
assert(ada.attributes.OwnedArmor == "plain_sword" and bo.attributes.OwnedArmor == "plain_sword" and ada.attributes.WornArmor == nil)
assert(ada.attributes.WornSword == "plain_sword" and bo.attributes.WornSword == "plain_sword", "the first sword is not in the hand")
store.applyGrant(ada, "Gold", 400, "start", function(profile: any) profile.gold += 400 end)
local fire = remotes.GearRequest.OnServerEvent.fire
local function last(p: any): any return p.answers[#p.answers] end

-- Two clicks in one frame pay once.
fire(ada, { action = "Buy", id = "cinder-cache", token = 1 })
fire(ada, { action = "Buy", id = "cinder-cache", token = 1 })
assert(store.service.GetProfile(ada).gold == 320 and published == 1)
assert(ada.answers[1].ok and ada.answers[1].armorId == "ashen_guard" and last(ada).reason == "Owned")
assert(ada.attributes.OwnedArmor == "ashen_guard,plain_sword" and ada.attributes.WornArmor == "ashen_guard")
assert(#bo.answers == 0 and bo.attributes.OwnedArmor == "plain_sword")
-- Every answer, a refusal too, carries the number of its request.
clock += 2
fire(ada, { action = "Wear", id = "ashen_guard", token = 41 })
assert(last(ada).ok and last(ada).token == 41)
fire(ada, { action = "Buy", id = "cinder-cache", token = 42 })
assert(last(ada).reason == "Owned" and last(ada).token == 42)
clock += 2
fire(ada, { action = "Buy", id = "depths-strongbox", token = 1 })
assert(ada.attributes.OwnedArmor == "ashen_guard,plain_sword,sentinel_plate" and ada.attributes.WornArmor == "sentinel_plate")
fire(ada, { action = "Buy", id = "keeper-reliquary", token = 1 })
assert(last(ada).reason == "NotEnoughGold" and store.service.GetProfile(ada).gold == 20)
-- A HUD that fails does not take the purchase or the answer away.
broken = true
fire(ada, { action = "Wear", id = "ashen_guard", token = 1 })
assert(last(ada).ok and warnings == 1 and ada.attributes.WornArmor == "ashen_guard")
-- It is tried again until it works, and then no more.
pass()
assert(#later == 1)
broken = false
local tries = published
pass()
assert(published == tries + 1 and #later == 0)
clock += 2
refused, tries = 2, published
fire(ada, { action = "Wear", id = "sentinel_plate", token = 1 })
fire(ada, { action = "Wear", id = "ashen_guard", token = 1 })
pass()
assert(published >= tries + 3 and #later == 0, "a refused update has to be sent again")
-- Not forever, and not for somebody who left.
refused = 1000
fire(ada, { action = "Wear", id = "ashen_guard", token = 1 })
for _ = 1, 50 do pass() end
assert(#later == 0)
fire(ada, { action = "Wear", id = "ashen_guard", token = 1 })
ada.Parent = nil
tries = published
pass()
assert(#later == 0 and published == tries)
ada.Parent = players
refused = 0
-- A made up price, an extra argument and a run.
clock += 2
fire(ada, { action = "Buy", id = "keeper-reliquary", price = 0, token = 1 })
assert(last(ada).reason == "Invalid")
fire(ada, { action = "Wear", id = "ashen_guard", token = 1 }, "extra")
assert(last(ada).reason == "Invalid")
running = true
fire(ada, { action = "Wear", id = "sentinel_plate", token = 1 })
assert(last(ada).reason == "InRun" and ada.attributes.WornArmor == "ashen_guard")
running = false
-- More than four a second are dropped without an answer.
clock += 2
local before = #ada.answers
for _ = 1, 20 do fire(ada, { action = "Wear", id = "ashen_guard", token = 1 }) end
assert(#ada.answers == before + 4)
-- Looking around in the shop holds the timer to the next floor. Every message counts: a lost one would hold it for good.
local look = remotes.GearBrowse.OnServerEvent.fire
for index = 1, 10 do look(ada, index % 2 == 1) end
assert(#browsed == 10 and browsed[1][1] == ada and browsed[1][2] == true and browsed[10][2] == false)
for _, bad in { "yes", 1, {} } :: { any } do look(ada, bad) end
look(ada) look(ada, true, "extra")
assert(#browsed == 10, "only a plain yes or no")
-- Somebody who already left.
bo.Parent = nil
fire(bo, { action = "Buy", id = "cinder-cache", token = 1 })
assert(#bo.answers == 0)
-- The Robux shop says what belongs to somebody, and it is on the player at once.
setPremium(ada, "eclipse_blade", true)
assert(ada.attributes.WornSword == "eclipse_blade" and string.find(ada.attributes.OwnedArmor, "eclipse_blade", 1, true))
assert(gear.Wear(ada, "plain_sword").ok)
wearPremium(ada, "eclipse_blade")
assert(ada.attributes.WornSword == "eclipse_blade")
wearPremium(ada, "eclipse_plate")
assert(ada.attributes.WornArmor == "ashen_guard", "wears what is not theirs")
setPremium(ada, "eclipse_blade", false)
assert(ada.attributes.WornSword == "plain_sword" and not string.find(ada.attributes.OwnedArmor, "eclipse_blade", 1, true))
print("Gear requests, double clicks, limits and refusals passed")
