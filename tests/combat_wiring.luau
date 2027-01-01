-- Tests run through check_wiring.py. No fake services are in the Rojo project.
local Lifecycle = require("../../../shared/Lifecycle")
local function signal()
    -- C22 registers Sanctuary before PlayerSpawn. Hash iteration scrambled that order.
    local callbacks, order = {}, {}
    return {
        Connect = function(_, fn)
            local connection = {}
            table.insert(order, connection)
            callbacks[connection] = fn
            return {Disconnect = function() callbacks[connection] = nil end}
        end,
        fire = function(...)
            for i = 1, #order do
                local fn = callbacks[order[i]]
                if fn then fn(...) end
            end
        end,
        empty = function() return next(callbacks) == nil end,
    }
end
local function remote(name)
    local messages = {}
    return {
        Name = name, OnServerEvent = signal(), messages = messages,
        IsA = function(_, class) return class == "RemoteEvent" end,
        FireClient = function(_, player, payload)
            table.insert(messages, {owner = player, value = payload})
        end,
    }
end
local now = 42000
local players = {PlayerRemoving = signal(), CharacterAutoLoads = true}
local heartbeat = signal()
local rayHit = nil
local services = {
    Players = players, RunService = {Heartbeat = heartbeat},
    Workspace = {
        GetServerTimeNow = function() return now end,
        FindFirstChild = function() return nil end,
        Raycast = function() return rayHit end,
    },
    ReplicatedStorage = {ASCEND = {Types = "../../../shared/Types", Skills = "../../../shared/Skills", Bastion = "../../../shared/Bastion", PracticeGround = "../../../shared/PracticeGround", PracticeHits = "../../../shared/PracticeHits", Moves = "../../../shared/Moves"}},
}
local game = {GetService = function(_, name) return assert(services[name], name) end}
local delayed = {}
local task = {spawn = function(fn) fn() end, delay = function(_, fn) table.insert(delayed, fn) end}
local RaycastParams = {new = function()
    return {FilterType = nil, FilterDescendantsInstances = nil, RespectCanCollide = nil}
end}
local Enum = {RaycastFilterType = {Exclude = "Exclude"}}
local CFrame = {new = function(position)
    return setmetatable({position = position, LookVector = vector.create(0,0,-1)}, {__mul = function(moved, turn)
        assert(turn == "turn", "A pulled back player must keep facing the same way")
        return moved
    end})
end}
local Vector3 = {new = vector.create}
local loadWarnings = {}
local function loadRuntime()
    local function warn(message) table.insert(loadWarnings, message) end
    -- INSERT RUNTIME
end
local server = {
    ServiceTypes = "../../ServiceTypes",
    Combat = {ActionRequest = "../ActionRequest", CombatService = "../CombatService", StateWatch = "../StateWatch", Roblox = {}},
    Network = {},
}
local function loadAdapter()
    local script = {Parent = {Parent = server}}
    -- INSERT ADAPTER
end
server.Combat.Roblox.CombatRuntime = loadRuntime()
server.Network.CombatActionAdapter = loadAdapter()
local function loadWiring()
    local script = {Parent = server}
    local import = require
    local function require(module)
        if type(module) == "table" then return module end
        return import(module)
    end
    -- INSERT WIRING
end
local Wiring = loadWiring()

local function player()
    local root = {Position = vector.zero, CFrame = {LookVector = vector.create(0,0,-1), Rotation = "turn"},
        IsA = function(_, class) return class == "BasePart" end}
    return {
        GetNetworkPing = function() return 0.05 end, Parent = players, CharacterAdded = signal(), LoadCharacterAsync = function() end,
        SetAttribute = function(self, name, value) self[name] = value end,
        Character = {FindFirstChild = function() return root end, FindFirstChildOfClass = function() return {Health = 100} end},
    }
end
local a, b = player(), player()
players.GetPlayers = function() return {a, b} end
local profiles = {}
local input, rejected, state = remote("CombatAction"), remote("ActionRejected"), remote("StateChanged")
-- The skills a player opened, for one part of the test.
local skillsOf = nil
local deps = {
    getSkills = function() return skillsOf end,
    enemies = {getTargets = function() return {} end, damage = function() return "Gone" end, stagger = function() return false end, slow = function() end},
    onPlayerDefeated = function() error("unexpected defeat") end,
    data = {GetProfile = function(p) return profiles[p] end},
    progression = {GetXpToNextLevel = function(level) return level * 40 end},
    getPower = function(p) return if p == a then "Flame" else nil end,
    CombatAction = input, ActionRejected = rejected, StateChanged = state,
}

-- A preflight failure must never attach Heartbeat or remote listeners.
local function blocked(fixture)
    local ok = pcall(function() Lifecycle.boot({Wiring.create(fixture).component}) end)
    assert(not ok and heartbeat.empty() and input.OnServerEvent.empty() and players.PlayerRemoving.empty())
end
blocked(deps)
players.CharacterAutoLoads = false
for _, key in {"enemies","onPlayerDefeated","getPower","data","progression","CombatAction","ActionRejected","StateChanged"} do
    local incomplete = table.clone(deps)
    incomplete[key] = nil
    blocked(incomplete)
end
local wrong = table.clone(deps)
wrong.StateChanged = rejected
blocked(wrong)
local pending = Wiring.create(deps)
pending.component.init()
players.CharacterAutoLoads = true
assert(not pcall(pending.component.start) and heartbeat.empty() and input.OnServerEvent.empty())
players.CharacterAutoLoads = false
local bridge = Wiring.create(deps)
assert(not bridge.publish(a) and input.OnServerEvent.empty())
Lifecycle.boot({bridge.component})
assert(not pcall(bridge.component.start))
assert(not bridge.publish(a))
bridge.service.SpawnPlayer(a)
assert(not bridge.publish(a))
profiles[a] = {level = 2, xp = 10, gold = 25, secret = "private"}
profiles[b] = {level = 1, xp = 0, gold = 0}
bridge.service.SpawnPlayer(b)
assert(bridge.publish(a) and bridge.publish(b))
local first = state.messages[1].value
assert(first.version == 1 and first.revision == 1 and first.powerId == "Flame")
assert(first.xp == 10 and first.gold == 25 and first.level == 2 and first.xpToNextLevel == 80)
assert(first.hasIFrames == nil and first.secret == nil and next(first.cooldownEndsAt) == nil)
assert(state.messages[2].owner == b and state.messages[2].value.revision == 1 and not state.messages[2].value.powerId)
local function send(p, id, released)
    input.OnServerEvent.fire(p, {actionId = id, aim = vector.create(0,0,-1), released = released})
end
send(b, "Basic")
assert(rejected.messages[1].owner == b and rejected.messages[1].value.reason == "WrongPhase")
assert(bridge.service.BindEncounter(a, "arena").ok)
send(a, "Block", false)
assert(bridge.publish(a) and state.messages[3].value.isBlocking)
send(a, "Block", true)
send(a, "Block", true)
assert(bridge.publish(a) and not state.messages[4].value.isBlocking and #rejected.messages == 1)
send(a, "Skill1", false)
assert(rejected.messages[2].value.reason == "Invalid")
send(a, "Skill1")
assert(bridge.publish(a))
local skill = state.messages[5].value
assert(skill.revision == 4 and skill.cooldownEndsAt.Skill1 == now + 5)
assert(skill.mana == first.mana - 22)
skill.cooldownEndsAt.Skill1 = 0
assert(bridge.publish(a) and state.messages[6].value.cooldownEndsAt.Skill1 == now + 5)
assert(bridge.publish(b) and not state.messages[7].value.cooldownEndsAt.Skill1)
now += 5
heartbeat.fire()
assert(bridge.publish(a) and state.messages[#state.messages].value.cooldownEndsAt.Skill1 == nil)

-- The HUD follows the fight by itself. Nobody calls publish here.
local function updates(p, fn)
    local before = #state.messages
    fn()
    heartbeat.fire()
    local mine = {}
    for index = before + 1, #state.messages do
        if state.messages[index].owner == p then table.insert(mine, state.messages[index].value) end
    end
    return mine
end
now += 5
heartbeat.fire()
assert(#updates(a, function() now += 1/60 end) == 0, "An idle fighter must not flood the HUD")
local dodge = updates(a, function() send(a, "Dodge") end)
assert(#dodge == 1 and dodge[1].isDodging and dodge[1].mana == 50 and dodge[1].maxMana == 60, "Dodge must reach the HUD by itself")
assert(dodge[1].cooldownEndsAt.Dodge == now + 1.1)
assert(#updates(a, function() now += 0.3 end) == 1, "The end of a dodge must reach the HUD")
assert(#updates(b, function() now += 1 end) == 0, "Nobody else hears about this fight")
-- The owning client moves itself. The server only pulls back a dodge that covered too much ground.
local root = a.Character.FindFirstChild()
local pose = root.CFrame
assert(#delayed == 1, "The server must check a dodge once")
root.Position = vector.create(19, 0, 0)
delayed[1]()
assert(root.CFrame == pose, "A normal dodge and walk must not be touched")
now += 5
root.Position = vector.zero
send(a, "Dodge")
-- 30 studs along the floor and 40 up. Only the floor distance counts, as in DodgeLimit.
root.Position = vector.create(30, 40, 0)
now += 0.53
delayed[2]()
assert(root.CFrame ~= pose and root.CFrame.position.x < 26 and root.CFrame.position.y == 40, "Too far must be pulled back")
local note = loadWarnings[#loadWarnings] or ""
assert(string.find(note, "Pulled back a dodge", 1, true), "A pulled back dodge must leave a note for playtests")
for _, part in {"30.0 studs", "limit 20.0", "ping 50 ms"} do
    assert(string.find(note, part, 1, true), `The pull-back note must say "{part}", got: {note}`)
end
-- Same settle check, now with a wall between the dodge start and the allowed point.
root.CFrame, root.Position = pose, vector.create(40, 7, 0)
rayHit = {Distance = 8}
delayed[2]()
assert(root.CFrame.position.x > 6 and root.CFrame.position.x < 8 and root.CFrame.position.x < 26 and root.CFrame.position.y == 7, "A pull-back must stop at a wall inside the cap")
root.CFrame, root.Position = pose, vector.create(40, 7, 0)
rayHit = {Distance = 0.4}
delayed[2]()
assert(root.CFrame.position.x == 0 and root.CFrame.position.y == 7, "A wall inside the body gap must still pull back")
rayHit = nil
-- Volt Dash right after a dodge: 12 studs and up to 16 more before the dodge is checked.
-- Straight to the service: the message limit runs on the real clock, and this file takes only milliseconds.
local function press(id)
    assert(bridge.service.HandleAction(a, {actionId = id, aim = vector.create(0,0,-1), released = false}).ok, id)
end
now += 5
root.CFrame, root.Position = pose, vector.zero
skillsOf = require("../../../shared/Skills").open("Lightning", 1)
press("Dodge")
now += 0.3
root.Position = vector.create(12, 0, 0)
press("Skill1")
assert(#delayed == 4, "The server must check both")
-- Everybody else learns of each move, a skill with the power it belongs to.
assert(string.match(a.Move, "^%d+:FlameSkill1:0.000:0.000:%-1.000$") and not b.Move, tostring(a.Move))
now += 0.23
root.Position = vector.create(26, 0, 0)
delayed[3]()
assert(root.CFrame == pose, "A dodge and a Volt Dash in a row must not be pulled back")
now += 0.3
root.Position = vector.create(32, 0, 0)
delayed[4]()
assert(root.CFrame == pose, "The Volt Dash itself is measured from where it began")
root.Position = vector.create(60, 0, 0)
delayed[4]()
assert(root.CFrame ~= pose, "Too far after a Volt Dash must be pulled back")
skillsOf = nil
root.CFrame, root.Position = pose, vector.zero
now += 5
send(a, "Dodge")
root.Position = vector.create(500, 0, 0)
assert(#updates(a, function() bridge.service.UnbindEncounter(a, "arena") end) == 1, "The end of a fight must reach the HUD")
delayed[5]()
assert(root.CFrame == pose, "Moving to the Sanctuary is not a dodge")
root.Position = vector.zero
assert(#updates(a, function() now += 1 end) == 0, "Outside a fight the other publishers own the HUD")

players.PlayerRemoving.fire(a)
assert(not bridge.publish(a))
bridge.service.SpawnPlayer(a)
assert(bridge.publish(a) and state.messages[#state.messages].value.revision == 1)
bridge.disconnectNetwork()
assert(input.OnServerEvent.empty() and not bridge.publish(a))
print("C21/C23 staged combat integration passed")

-- Replace only the enemy world boundary. Capture the hooks passed to it.
local hooks
local warnings = {}
local function warn(message) table.insert(warnings, message) end
local enemyWorld = {
    create = function(callbacks)
        hooks = callbacks
        return {
            enemies = deps.enemies, service = {}, getSnapshots = function() return {} end,
            component = {name = "Enemies", init = function() end, start = function()
                assert(input.OnServerEvent.empty())
            end},
        }
    end,
}
local Practice, PracticeHits = require("../Practice"), require("../../../shared/PracticeHits")
local function loadEncounters()
    local script = {Parent = {CombatWiring = Wiring, Combat = {Practice = Practice}, Enemies = {
        EnemyService = {}, Roblox = {EnemyRuntime = enemyWorld},
    }}}
    local function require(module) return if module == services.ReplicatedStorage.ASCEND.PracticeHits then PracticeHits else module end
    -- INSERT ENCOUNTERS
end
local Encounters = loadEncounters()
local options = table.clone(deps)
options.enemies = nil
local clears = 0
local encounters
options.onCleared = function(id)
    assert(id == "floor1" and hooks.getEncounterPlayer(id) == a)
    -- Tower ends combat in its callback. Rewards are outside this fixture.
    assert(encounters.combat.service.UnbindEncounter(a, id).ok)
    clears += 1
end
options.getSpawnPoints = function() return {} end
assert(not pcall(Encounters.create, options) and not hooks)
options.onTell = function() end
players.CharacterAutoLoads = true
assert(not pcall(Encounters.create, options) and not hooks)
players.CharacterAutoLoads = false
encounters = Encounters.create(options)
assert(encounters.components[1].name == "Enemies" and encounters.components[2].name == "Combat")
Lifecycle.boot(encounters.components)
local combat = encounters.combat.service
a.GetNetworkPing = function() return 0 end
combat.SpawnPlayer(a)
combat.SpawnPlayer(b)
assert(not hooks.getEncounterPlayer("floor1"))
assert(combat.BindEncounter(a, "floor1").ok and hooks.getEncounterPlayer("floor1") == a)
local health = combat.GetCombatState(a).health
hooks.hitPlayer(a, 5, "stalker", true)
now += 0.1
heartbeat.fire()
assert(combat.GetCombatState(a).health == health - 5 and combat.GetCombatState(b).health == health)
-- A lethal hit inside latency grace must be gone when Tower unbinds.
a.GetNetworkPing = function() return 0.1 end
hooks.hitPlayer(a, health * 2, "stalker")
hooks.onCleared("floor1")
assert(clears == 1 and not hooks.getEncounterPlayer("floor1"), "Tower must unbind before clear returns")
now += 1
heartbeat.fire()
assert(combat.GetCombatState(a).health == health - 5)
hooks.onCleared("floor1")
assert(clears == 1)
assert(combat.BindEncounter(b, "floor2").ok)
hooks.onCleared("floor1")
assert(clears == 1 and hooks.getEncounterPlayer("floor2") == b)
players.PlayerRemoving.fire(b)
assert(not hooks.getEncounterPlayer("floor2"))
hooks.onCleared("floor2")
assert(clears == 1)
assert(#warnings == 3 and string.find(warnings[3], "floor2"))
-- Whether a hit can be parried has to reach the combat rules.
combat.SpawnPlayer(b)
assert(combat.BindEncounter(b, "floor3").ok)
b.GetNetworkPing = function() return 0 end
local getTargets = deps.enemies.getTargets
deps.enemies.getTargets = function() return {{id = "cantor", position = vector.create(0, 0, -5)}} end
for _, canParry in {true, false} do
    local before = combat.GetCombatState(b).health
    now += 5
    send(b, "Parry")
    hooks.hitPlayer(b, 5, "cantor", canParry)
    now += 0.01
    heartbeat.fire()
    assert(combat.GetCombatState(b).health == (if canParry then before else before - 5), "canParry was lost on the way")
end
deps.enemies.getTargets = getTargets
encounters.combat.disconnectNetwork()
-- The training area of the lobby, over the real combat wiring. Its hits go to the dummy and to the screen of the player.
do
    local mayPractise, realHits = true, 0
    local place = table.clone(options)
    place.yard = {places = {vector.create(0, 0, -5)}, mayPractise = function(who) return who == a and mayPractise end}
    local damage = deps.enemies.damage
    deps.enemies.damage = function() realHits += 1 return "Hit" end
    local hall = Encounters.create(place)
    assert(hall.components[2].name == "Combat" and hall.components[3].name == "Practice")
    Lifecycle.boot(hall.components)
    players.GetPlayers = function() return {a, b} end
    a.SetAttribute = function(self, name, value) self[name] = value end
    b.SetAttribute = a.SetAttribute
    a.GetNetworkPing = function() return 0 end
    hall.combat.service.SpawnPlayer(a)
    hall.combat.service.SpawnPlayer(b)
    now += 5
    heartbeat.fire()
    assert(a.Practice == true and b.Practice == nil)
    send(a, "Basic")
    for _ = 1, 30 do now += 1 / 60 heartbeat.fire() end
    assert(string.match(a.PracticeHits, "^1:1:10"), a.PracticeHits)
    assert(realHits == 0 and b.PracticeHits == nil)
    mayPractise = false
    heartbeat.fire()
    assert(a.Practice == nil and not hall.combat.isFighting(a))
    deps.enemies.damage = damage
    hall.combat.disconnectNetwork()
    players.GetPlayers = nil
end
print("C19/C23 encounter integration passed")

-- Fresh signals for a separate server. Run TowerRuntime and TowerService against
-- fake Roblox geometry and enemy bodies, retaining the real combat stack.
players.PlayerAdded, players.PlayerRemoving = signal(), signal()
heartbeat = signal()
services.RunService.Heartbeat = heartbeat
local alice, bob = player(), player()
players.GetPlayers = function() return {alice, bob} end
for _, p in {alice, bob} do
    profiles[p] = profiles[a]
    p.GetNetworkPing = function() return 0.1 end
    p.Character.IsDescendantOf = function() return true end
    p.Character.PivotTo = function() end
end
local serial = 0
services.HttpService = {GenerateGUID = function()
    serial += 1
    return string.format("%036d", serial)
end}
local pad, lobbyPad = {CFrame = vector.zero}, {CFrame = vector.zero}
local function loadTowerRuntime()
    local function setAttribute(self, name, value) self[name] = value end
    local Instance = {new = function() return {SetAttribute = setAttribute} end}
    local Vector3 = {new = vector.create, xAxis = vector.create(1,0,0), yAxis = vector.create(0,1,0), zero = vector.zero}
    local Random = {new = function() return {NextInteger = function() return 4 end} end}
    local task = {delay = function(_, fn) fn() end}
    local greybox = {
        createSanctuary = function() return pad end,
        createLobby = function() return lobbyPad end,
        createBastion = function() return lobbyPad end,
        createArena = function(origin)
            return {spawnPoints = {origin}, entrance = origin, model = {Destroy = function() end, SetAttribute = setAttribute}}
        end,
    }
    local import = require
    local function require(path)
        if path == "./Greybox" then return greybox end
        -- Floors 2 to 5 are off, so nothing builds their rooms here.
        if path == "./GateBuilder" then return {create = function() error("Slice 0 opened a gate") end} end
        if path == "./RoomBuilder" then return {create = function() error("Slice 0 opened a later floor") end, announce = function() end} end
        for _, name in {"TowerService", "Hall", "Climb", "Foes", "Gates", "Tuning"} do
            if path == "../" .. name then return import("../../Tower/" .. name) end
        end
        return import(path)
    end
    -- INSERT TOWER_RUNTIME
end
local function loadSpawn()
    local script = {Parent = server}
    -- INSERT SPAWN
end
local function loadSkip()
    local os = {clock = function() return now end}
    -- INSERT SKIP
end
local function loadFloor()
    local script = {Parent = {Parent = {Admins = "../../Admins"}}}
    local Enum = {CreatorType = {Group = 1}}
    local asked = {GroupService = {}, RunService = {IsStudio = function() return true end},
        Players = setmetatable({PlayerAdded = signal(), GetPlayers = function() return {} end}, {__index = players})}
    local game = {GetService = function(_, name) return asked[name] end, CreatorId = 0}
    local import = require
    local function require(path) return import(path) end
    -- INSERT FLOOR
end
local function loadEnding()
    local os = {clock = function() return now end}
    -- INSERT ENDING
end
local prompts = {}
local function loadRevive()
    local script = {Parent = {Tower = {
        Revives = "../../Tower/Revives",
        Tuning = {reviveProduct = 0, safeSeconds = 3},
    }}}
    local task = {wait = function() end, delay = function(_, fn, ...) fn(...) end}
    local os = {clock = function() return now end}
    local game = {GetService = function(_, name)
        if name == "RunService" then return {IsStudio = function() return true end} end
        if name == "MarketplaceService" then
            return {PromptProductPurchase = function(_, p, id) table.insert(prompts, {p, id}) end}
        end
        return services[name]
    end}
    local import = require
    local function require(module)
        if type(module) == "table" then return module end
        return import(module)
    end
    -- INSERT REVIVE
end
local function loadAhead()
    local script = {Parent = {Tower = {Skips = "../../Tower/Skips", Tuning = {skipProduct = 0}}}}
    local task = {wait = function() end, delay = function(_, fn, ...) fn(...) end}
    local game = {GetService = function(_, name)
        if name == "RunService" then return {IsStudio = function() return true end} end
        if name == "MarketplaceService" then return {} end
        return services[name]
    end}
    local import = require
    local function require(module)
        if type(module) == "table" then return module end
        return import(module)
    end
    -- INSERT AHEAD
end
-- What the arena of Limitless is told, by the ID of its run.
local arenas = {}
local function loadLimitless()
    local Vector3 = {new = vector.create, xAxis = vector.create(1,0,0), zero = vector.zero}
    local Random = {new = function() return {NextInteger = function() return 4 end} end}
    local task = {delay = function(_, fn) fn() end}
    local import = require
    local function require(path)
        if path == "../../Tower/Roblox/RoomBuilder" then
            return {createArena = function(origin)
                local model = {isOpen = true, Destroy = function(self) self.isOpen = false end,
                    SetAttribute = function(self, name, value) self[name] = value end}
                table.insert(arenas, model)
                return {spawnPoints = {origin, origin, origin, origin, origin, origin, origin, origin}, entrance = origin, model = model}
            end}
        end
        if string.find(path, "Roblox") then return {} end
        return import((string.gsub(path, "^%.%./Limit", "../../Limitless/Limit")))
    end
    -- INSERT LIMITLESS
end
local skipRemote = remote("SkipReturn")
local function loadTowerWiring()
    local script = {Parent = {
        Network = {SkipReturnAdapter = loadSkip(), EndingAdapter = loadEnding(), SkipFloorAdapter = loadFloor()},
        ReviveWiring = loadRevive(), SkipAheadWiring = loadAhead(), PlayerSpawn = loadSpawn(), CombatWiring = Wiring, EncounterWiring = Encounters, ServiceTypes = server.ServiceTypes,
        Tower = {WaitMarks = "../../Tower/WaitMarks", Roblox = {TowerRuntime = loadTowerRuntime()}},
        Limitless = {Roblox = {LimitlessRuntime = loadLimitless()}},
    }}
    local import = require
    local function require(module)
        if type(module) == "table" then return module end
        return import(module)
    end
    -- INSERT TOWER_WIRING
end
local TowerWiring = loadTowerWiring()
local createEnemy = enemyWorld.create
enemyWorld.create = function(callbacks)
    local world = createEnemy(callbacks)
    world.service.SpawnEncounter = function(id, floor)
        assert(callbacks.getEncounterPlayer(id) and #callbacks.getSpawnPoints(id, floor) == 1)
        return {ok = true}
    end
    world.service.ClearEncounter = function() end
    return world
end
local tells, runs, states = remote("CombatTell"), remote("RunChanged"), remote("StateChanged")
local grants = {}
local config = {
    data = deps.data, progression = {GetXpToNextLevel = function() return 55 end},
    getPower = function() return "Flame" end,
    CombatAction = input, ActionRejected = rejected, StateChanged = states,
    CombatTell = tells, RunChanged = runs, SkipReturn = skipRemote,
    grantEncounterRewards = function(p, id, xp, gold)
        table.insert(grants, {p, id, xp, gold})
        profiles[p] = {level = 2, xp = 8, gold = 40}
        if #grants == 3 then return {ok = false, reason = "Duplicate"} end
        return {ok = true}
    end,
}
for _, key in {"CombatTell", "RunChanged", "SkipReturn", "grantEncounterRewards"} do
    local bad = table.clone(config)
    bad[key] = nil
    assert(not pcall(TowerWiring.create, bad) and heartbeat.empty())
end
-- The ending needs both halves, and the right remote.
for _, half in {{ChooseEnding = remote("ChooseEnding")}, {onEnding = function() end}, {ChooseEnding = runs, onEnding = function() end}} do
    local bad = table.clone(config) :: any
    for key, value in half do bad[key] = value end
    assert(not pcall(TowerWiring.create, bad) and heartbeat.empty())
end
local swapped = table.clone(config)
swapped.CombatTell = runs
assert(not pcall(TowerWiring.create, swapped))
players.CharacterAutoLoads = true
assert(not pcall(TowerWiring.create, config))
players.CharacterAutoLoads = false
local stack = TowerWiring.create(config)
assert(heartbeat.empty() and input.OnServerEvent.empty())
for i, name in {"Enemies", "Combat", "Tower", "SkipReturn", "PlayerSpawn"} do assert(stack.components[i].name == name) end
local loads = {}
local function track(p)
    p.LoadCharacterAsync = function()
        assert(p.RespawnLocation == pad or p.RespawnLocation == lobbyPad)
        loads[p] = (loads[p] or 0) + 1
    end
end
track(alice)
track(bob)
Lifecycle.boot(stack.components)
players.PlayerAdded.fire(alice)
assert(not pcall(stack.components[4].start) and not pcall(stack.components[5].start))
assert(loads[alice] == 1 and loads[bob] == 1)
local late = player()
track(late)
late.RespawnLocation = pad
players.PlayerAdded.fire(late)
players.PlayerAdded.fire(late)
assert(loads[late] == 1)
players.PlayerRemoving.fire(late)
late.Parent = nil
players.PlayerAdded.fire(late)
assert(loads[late] == 1 and not stack.combat.service.GetCombatState(late))
for _, p in {alice, bob} do
    assert(p.RespawnLocation == pad)
    assert(stack.combat.service.GetCombatState(p))
    assert(stack.tower.BeginRun(p, "Solo").ok)
end
-- Model Reset/fall via the same Humanoid.Died callback as the runtime.
local function attachDeath(p)
    local died
    local humanoid = {
        IsA = function(_, name) return name == "Humanoid" end,
        Died = {Once = function(_, fn) died = fn end},
    }
    p.Character.WaitForChild = function() return humanoid end
    p.CharacterAdded.fire(p.Character)
    return assert(died)
end
local resetDuringVictory = attachDeath(alice)
local firstId, secondId = runs.messages[1].value.encounterId, runs.messages[2].value.encounterId
assert(firstId ~= secondId and runs.messages[1].owner == alice and runs.messages[2].owner == bob)
local tell = {sourceId = "enemy1", tellId = "StalkerSwipe", duration = 0.55, startedAt = now, private = true}
hooks.onTell(firstId, tell)
hooks.onTell(secondId, tell)
hooks.onTell("missing", tell)
assert(#tells.messages == 2 and tells.messages[1].owner == alice and tells.messages[2].owner == bob)
local payload = tells.messages[1].value
assert(payload.startedAt == now and payload.tellId == tell.tellId and payload.sourceId == tell.sourceId)
assert(payload.duration == 0.55 and not payload.private)
assert(stack.publishRun(alice) and runs.messages[3].value.revision == 2)
hooks.hitPlayer(alice, 10000, "enemy1")
hooks.onCleared(firstId)
assert(not hooks.getEncounterPlayer(firstId) and #grants == 0)
assert(runs.messages[4].value.phase == "Cleared" and runs.messages[4].owner == alice)
local skipFire = skipRemote.OnServerEvent.fire
local won = runs.messages[4].value
assert(won.returnsAt == now + 5)
skipFire(bob, {runId = won.runId})
assert(loads[bob] == 1 and loads[alice] == 1 and hooks.getEncounterPlayer(secondId) == bob)
resetDuringVictory()
assert(loads[alice] == 1, "Reset during Cleared must wait for Tower")
hooks.onTell(firstId, tell)
hooks.hitPlayer(bob, 10000, "enemy2")
now += 0.5
heartbeat.fire()
assert(#grants == 1 and grants[1][1] == alice and grants[1][2] == firstId)
assert(grants[1][3] == 48 and grants[1][4] == 40)
assert(#states.messages == 1 and states.messages[1].owner == alice, "Missing paid snapshot before return")
local paid = states.messages[1].value
assert(paid.level == 2 and paid.xp == 8 and paid.xpToNextLevel == 55 and paid.gold == 40)
assert(runs.messages[5].owner == bob and runs.messages[5].value.phase == "Defeat")
local lost = runs.messages[5].value
assert(not lost.returnsAt)
skipFire(bob, {runId = lost.runId})
assert(stack.publishRun(bob) and loads[bob] == 1 and runs.messages[#runs.messages].value.phase == "Defeat")
players.PlayerRemoving.fire(bob)
hooks.onTell(secondId, tell)
now = won.returnsAt
heartbeat.fire()
skipFire(alice, {runId = won.runId}) -- timeout won this race
assert(#tells.messages == 2 and #grants == 1 and #states.messages == 2)
assert(states.messages[2].owner == alice and states.messages[2].value.revision > paid.revision and not stack.publishRun(alice))
assert(loads[alice] == 2 and loads[bob] == 1)
alice.Character = player().Character
local resetInSanctuary = attachDeath(alice)
resetInSanctuary()
assert(loads[alice] == 3 and #grants == 1, "Ordinary Sanctuary reset must still load once")
-- A character that died cannot enter: Tower would leave it lying in the arena.
do
    alice.Character.IsDescendantOf = function() return true end
    alice.Character.PivotTo = function() error("moved a dead character") end
    alice.Character.FindFirstChildOfClass = function() return {Health = 0} end
    local refused = stack.tower.BeginRun(alice, "Solo")
    assert(not refused.ok and refused.reason == "Unavailable")
    alice.Character.FindFirstChildOfClass = function() return {Health = 100} end
end
-- Exercise the opposite order and an early Skip through the real adapter.
for round = 1, 2 do
    now += 1
    alice.Character.IsDescendantOf = function() return true end
    alice.Character.PivotTo = function() end
    assert(stack.tower.BeginRun(alice, "Solo").ok)
    local active = runs.messages[#runs.messages].value
    skipFire(alice, {runId = active.runId})
    assert(hooks.getEncounterPlayer(active.encounterId) == alice)
    hooks.onCleared(active.encounterId)
    local clear = runs.messages[#runs.messages].value
    now += 0.2
    assert(stack.publishRun(alice) and runs.messages[#runs.messages].value.returnsAt == clear.returnsAt)
    skipFire(alice, {runId = won.runId})
    assert(loads[alice] == 2 + round)
    now = if round == 1 then clear.returnsAt else now + 0.2
    skipFire(alice, {runId = active.runId})
    assert(loads[alice] == 3 + round and not stack.publishRun(alice))
    -- A failed late HUD send must never turn a successful grant into a retry.
    local send = states.FireClient
    local attempted = false
    if round == 1 then states.FireClient = function() attempted = true error("HUD unavailable") end end
    local beforePayment = #states.messages
    heartbeat.fire()
    states.FireClient = send
    if round == 1 then assert(attempted) else assert(#states.messages == beforePayment + 1) end
    now += 6
    heartbeat.fire()
    skipFire(alice, {runId = active.runId})
    heartbeat.fire()
    assert(loads[alice] == 3 + round and #grants == 1 + round)
end
-- Fail the first load on each return path. The arena character still
-- exists during backoff, so merely checking Character would skip recovery.
local originalWait = task.wait
for _, mode in {"Defeat", "Timeout", "Skip"} do
    now += 1
    assert(stack.tower.BeginRun(alice, "Solo").ok)
    local active = runs.messages[#runs.messages].value
    local before, paid = loads[alice], #grants
    local load = alice.LoadCharacterAsync
    local calls = 0
    alice.UserId = 101
    alice.LoadCharacterAsync = function()
        calls += 1
        if calls == 1 then error("temporary return outage") end
        load()
    end
    task.wait = function(delay) assert(delay == 1 and calls == 1) end
    if mode == "Defeat" then
        hooks.hitPlayer(alice, 10000, "enemy1")
        now += 0.5
        heartbeat.fire()
        assert(runs.messages[#runs.messages].value.phase == "Defeat" and calls == 0)
        now += 2.1
    else
        hooks.onCleared(active.encounterId)
        if mode == "Skip" then
            skipFire(alice, {runId = active.runId})
        else
            now += 5
        end
    end
    heartbeat.fire()
    now += 10
    heartbeat.fire()
    assert(calls == 2 and loads[alice] == before + 1 and not stack.publishRun(alice))
    assert(#grants == paid + (if mode == "Defeat" then 0 else 1))
    alice.LoadCharacterAsync = load
    task.wait = originalWait
end
print("C22 transient defeat, timeout and Skip return outages passed")
stack.disconnectNetwork()
assert(skipRemote.OnServerEvent.empty() and input.OnServerEvent.empty())
print("SkipReturn owner, replay, early Skip and deadline races passed")
print("C23 staged Tower composition passed")

-- Suspend the real runtime at the platform load boundary and leave mid-load.
local pending = player()
local calls = 0
pending.LoadCharacterAsync = function()
    calls += 1
    coroutine.yield()
    error("left during load")
end
local loadThread = coroutine.create(function() players.PlayerAdded.fire(pending) end)
assert(coroutine.resume(loadThread) and coroutine.status(loadThread) == "suspended")
players.PlayerAdded.fire(pending)
assert(calls == 1)
players.PlayerRemoving.fire(pending)
pending.Parent = nil
assert(coroutine.resume(loadThread) and coroutine.status(loadThread) == "dead")
assert(calls == 1 and not stack.combat.service.GetCombatState(pending))
local rejoined = player()
rejoined.RespawnLocation = pad
track(rejoined)
players.PlayerAdded.fire(rejoined)
assert(loads[rejoined] == 1 and stack.combat.service.GetCombatState(rejoined))
print("C22 existing, late, duplicate, leave-during-load and fresh join checks passed")

local retry = player()
retry.UserId = 123
local retryCount = 0
local warningCount = #loadWarnings
task.wait = function(delay) assert(delay == retryCount) end
retry.LoadCharacterAsync = function()
    retryCount += 1
    if retryCount < 3 then error("transient load failure") end
end
players.PlayerAdded.fire(retry)
task.wait = originalWait
assert(retryCount == 3 and #loadWarnings == warningCount + 2)
players.PlayerRemoving.fire(retry)
print("C22 transient load retries passed")

-- Recovery beyond the first three failures and cancellation during backoff.
local recovering = player()
recovering.UserId = 456
local attemptsBeforeSuccess = 0
local delays = {1, 2, 4, 8, 16, 30, 30}
task.wait = function(delay)
    assert(delay == delays[attemptsBeforeSuccess])
    players.PlayerAdded.fire(recovering)
end
recovering.LoadCharacterAsync = function()
    attemptsBeforeSuccess += 1
    if attemptsBeforeSuccess <= #delays then error("temporary outage") end
end
players.PlayerAdded.fire(recovering)
assert(attemptsBeforeSuccess == 8, "Recovery stopped after the initial retries")
players.PlayerRemoving.fire(recovering)
task.wait = originalWait
local leaving = player()
leaving.UserId = 789
local failures = 0
leaving.LoadCharacterAsync = function()
    failures += 1
    assert(failures <= 4)
    error("still unavailable")
end
task.wait = function()
    if failures == 4 then
        players.PlayerRemoving.fire(leaving)
        leaving.Parent = nil
    end
end
players.PlayerAdded.fire(leaving)
task.wait = originalWait
assert(failures == 4 and not stack.combat.service.GetCombatState(leaving))
print("C22 extended recovery and backoff cancellation passed")

-- A replacement that finished loading during backoff must survive the retry.
local replaced = player()
replaced.UserId = 987
local replacementAttempts = 0
replaced.LoadCharacterAsync = function()
    replacementAttempts += 1
    if replacementAttempts == 1 then error("late replacement") end
end
task.wait = function()
    local character = player().Character
    character.Parent = services.Workspace
    character.FindFirstChildOfClass = function() return {Health = 100} end
    replaced.Character = character
end
players.PlayerAdded.fire(replaced)
task.wait = originalWait
assert(replacementAttempts == 1, "retry replaced a healthy new character")
players.PlayerRemoving.fire(replaced)

local skip = remote("SkipReturn")
local attempts, returns = 0, 0
local id = string.rep("a",36)
local function handler(p, runId)
    attempts += 1
    if p == alice and runId == id and returns == 0 then returns += 1 end
end
local adapter = loadSkip()
assert(not pcall(adapter.bind, input, handler))
local disconnect = adapter.bind(skip, handler)
local fire = skip.OnServerEvent.fire
fire(alice, nil)
fire(alice, {runId = false})
fire(alice, {runId = "short"})
fire(alice, {runId = id, player = bob})
fire(alice, {runId = id}, 1)
assert(attempts == 0)
fire(bob, {runId = id})
assert(attempts == 1 and returns == 0)
fire(alice, {runId = id})
fire(alice, {runId = id})
assert(attempts == 2 and returns == 1)
now += 1
fire(alice, {runId = id})
assert(attempts == 3 and returns == 1)
disconnect()
now += 1
fire(alice, {runId = id})
assert(attempts == 3)
print("SkipReturn boundary passed with simulated Tower handler")

local endingRemote = remote("ChooseEnding")
local answers = {}
local endingAdapter = loadEnding()
local function choose(_, runId, choice) table.insert(answers, runId .. choice) end
assert(not pcall(endingAdapter.bind, skip, choose) and not pcall(endingAdapter.bind, endingRemote, nil))
local disconnectEnding = endingAdapter.bind(endingRemote, choose)
local answer = endingRemote.OnServerEvent.fire
for _, junk in {false, {runId = id}, {choice = "Home"}, {runId = "short", choice = "Home"}, {runId = id, choice = "home"},
    {runId = id, choice = true}, {runId = id, choice = "Home", floor = 100}} do
    now += 1
    answer(alice, junk)
end
now += 1
answer(alice, {runId = id, choice = "Home"}, 1)
assert(#answers == 0, "junk reached the tower")
answer(alice, {runId = id, choice = "Home"})
answer(alice, {runId = id, choice = "Stay"})
assert(#answers == 1 and answers[1] == id .. "Home")
now += 1
answer(alice, {runId = id, choice = "Stay"})
assert(#answers == 2)
disconnectEnding()
now += 1
answer(alice, {runId = id, choice = "Stay"})
assert(#answers == 2)
print("ChooseEnding boundary passed")

-- Limitless in front of the tower: every question about a run goes to the mode it belongs to.
do
    players.PlayerAdded, players.PlayerRemoving = signal(), signal()
    heartbeat = signal()
    services.RunService.Heartbeat = heartbeat
    services.Workspace.FindFirstChild = function(_, name) return if name == "Tower" then {} else nil end
    local hero = player()
    hero.UserId = 77
    hero.SetAttribute = function(self, name, value) self[name] = value end
    hero.GetAttribute = function(self, name) return self[name] end
    hero.Character.IsDescendantOf = function() return true end
    local stoodAt = nil
    hero.Character.PivotTo = function(_, place) stoodAt = place end
    players.GetPlayers = function() return {hero} end
    track(hero)
    profiles[hero] = {level = 21, xp = 0, gold = 0}
    local spawned, cleared, alive, kept = {}, {}, {}, {}
    local plain = enemyWorld.create
    enemyWorld.create = function(callbacks)
        local world = plain(callbacks)
        world.getSnapshots = function(room) return alive[room] or {} end
        world.service.GetAliveCount = function() return 0 end
        world.service.ClearEncounter = function(encounterId) cleared[encounterId] = true end
        world.teams = {spawn = function(encounterId, floor, _seed, how)
            table.insert(spawned, {id = encounterId, floor = floor, how = how})
            return {ok = true}
        end, withdraw = function(id) kept[id] = true end, giveBack = function(id) kept[id] = nil end}
        return world
    end
    -- The loop for teammates' health sleeps for good here.
    local spawn, wait = task.spawn, task.wait
    task.spawn = function(fn) assert(coroutine.resume(coroutine.create(fn))) end
    task.wait = function() coroutine.yield() end
    local paidBefore = #grants
    local full = table.clone(config) :: any
    full.RunChanged, full.StateChanged, full.CombatTell, full.SkipReturn = remote("RunChanged"), remote("StateChanged"), remote("CombatTell"), remote("SkipReturn")
    full.CombatAction, full.ActionRejected, full.Revive = remote("CombatAction"), remote("ActionRejected"), remote("Revive")
    full.network = {SetAttribute = function() end}
    full.getLevel = function(p) return profiles[p].level end
    full.grantEncounterRewards = function(p, id, xp, gold)
        table.insert(grants, {p, id, xp, gold})
        return {ok = true}
    end
    local Skills = require("../../../shared/Skills")
    full.getPower = function() return "Lightning" end
    full.getSkills = function() return Skills.open("Lightning", 21) end
    full.picks = {powers = Skills.powers, open = Skills.first}
    local both = TowerWiring.create(full)
    Lifecycle.boot(both.components)
    local sent = full.RunChanged.messages
    local function lastRun() return sent[#sent].value end
    assert(both.tower.BeginRun(hero, "Duo").ok and hero.WaitMode == "Duo")
    assert(both.tower.BeginRun(hero, "Limitless").ok and not hero.WaitMode, "still waits for a team")
    assert(both.choosePower(hero, "Flame").ok)
    local run = lastRun()
    assert(run.floor == 0 and run.phase == "Combat" and #run.runId == 36 and run.encounterId == "Limitless:" .. run.runId)
    assert(#arenas == 1 and arenas[1].EncounterId == run.encounterId and arenas[1].Room == 0 and #arenas[1].Foes > 0 and stoodAt)
    assert(hero.Wave == 1 and hero.WaveAt == now + 3 and hero.RunId == run.runId and hero.Fallen == false, "no revive could be offered")
    assert(both.isInRun(hero) and not both.isShopOpen(hero) and both.floorOf(hero) == 1)
    for _, mode in {"Solo", "Duo", "Limitless"} do
        assert(both.tower.BeginRun(hero, mode).reason == "Conflict", mode)
    end
    assert(#spawned == 0)
    now += 4.1
    heartbeat.fire()
    local wave = spawned[1]
    assert(#spawned == 1 and wave.id == run.encounterId .. "#1" and wave.floor == 11 and wave.how.room == run.encounterId)
    assert(#hooks.getSpawnPoints(wave.id, wave.floor) == 8 and #hooks.getSpawnPoints("Limitless:nobody#1", 1) == 0)
    assert(hooks.getEncounterPlayer(wave.id) == hero and both.floorOf(hero) == 11 and hero.WaveFloor == 11 and not hero.WaveAt)
    hooks.onTell(wave.id, tell)
    assert(#full.CombatTell.messages == 1, "no warning reaches the player")
    hooks.hitPlayer(hero, 40, "enemy1")
    now += 0.5
    heartbeat.fire()
    local hurt = both.combat.service.GetCombatState(hero).health
    hooks.onCleared(wave.id)
    assert(cleared[wave.id] and hero.WaveCleared == 1 and hero.Wave == 2 and hero.WaveAt == now + 3 and not hero.WaveBreak)
    assert(#grants == paidBefore + 1 and grants[#grants][3] == 0 and grants[#grants][4] == 10, "a wave pays Gold")
    assert(both.combat.service.GetCombatState(hero).health > hurt, "no health back")
    assert(both.publishRun(hero))
    local before = loads[hero]
    full.SkipReturn.OnServerEvent.fire(hero, {runId = run.runId})
    assert(both.isInRun(hero) and loads[hero] == before, "skipped out of a fight")
    hooks.hitPlayer(hero, 1e6, "enemy1")
    now += 0.5
    heartbeat.fire()
    assert(lastRun().phase == "Defeat" and lastRun().returnsAt == now + 15 and hero.Fallen and not hero.Wave and not hero.WaveResult)
    -- Getting up again goes on with the same run.
    local lost = lastRun().runId
    now += 3
    -- Roblox moves a new body to the pad at the end of its loading. Whoever comes in before that is thrown out again.
    local load, body = hero.LoadCharacterAsync, nil
    hero.LoadCharacterAsync = function() body = coroutine.running() load() coroutine.yield() end
    full.Revive.OnServerEvent.fire(hero)
    stoodAt = nil
    heartbeat.fire()
    assert(hero.Fallen and not stoodAt, "moved a body that was still loading")
    hero.LoadCharacterAsync = load
    assert(coroutine.resume(body))
    heartbeat.fire()
    assert(not hero.Fallen and hero.RunId == lost and hero.Wave == 2 and lastRun().phase == "Combat", "the revive did nothing")
    now += 1
    heartbeat.fire()
    hooks.hitPlayer(hero, 30, "enemy1")
    now += 0.5
    heartbeat.fire()
    local fresh = both.combat.service.GetCombatState(hero)
    assert(fresh.health == fresh.maxHealth and fresh.hasIFrames, "hit while still getting up")
    now += 5
    heartbeat.fire()
    hooks.hitPlayer(hero, 1e6, "enemy1")
    now += 0.5
    heartbeat.fire()
    assert(hero.Fallen)
    before = loads[hero]
    now += 15.1
    heartbeat.fire()
    now += 2.1
    heartbeat.fire()
    assert(loads[hero] == before + 1 and not both.isInRun(hero) and both.isShopOpen(hero) and not arenas[1].isOpen)
    assert(string.find(hero.WaveResult, "^" .. run.runId .. "|1|%d+|%d+$"), hero.WaveResult)
    assert(#grants == paidBefore + 1 and not both.publishRun(hero))
    -- Two together: one arena, a wave for each, and the enemies of the fallen one leave.
    do
        local friend = player()
        friend.UserId = 78
        friend.SetAttribute = function(self, name, value) self[name] = value end
        friend.GetAttribute = hero.GetAttribute
        track(friend)
        friend.RespawnLocation = lobbyPad
        profiles[friend] = {level = 21, xp = 0, gold = 0}
        both.combat.service.SpawnPlayer(friend)
        for _, one in {hero, friend} do
            one.Character.IsDescendantOf = function() return true end
            one.Character.PivotTo = function() end
        end
        players.GetPlayers = function() return {hero, friend} end
        table.clear(spawned)
        assert(both.tower.BeginRun(hero, "LimitlessDuo").ok and hero.WaitMode == "LimitlessDuo" and hero.WaitCount == 1)
        assert(both.tower.BeginRun(hero, "Trio").ok and hero.WaitMode == "Trio", "waits in two lines")
        assert(both.tower.BeginRun(hero, "LimitlessDuo").ok and hero.WaitMode == "LimitlessDuo")
        assert(both.tower.BeginRun(hero, "Cancel").ok and not hero.WaitMode)
        assert(both.tower.BeginRun(hero, "LimitlessDuo").ok)
        local joined = both.tower.BeginRun(friend, "LimitlessDuo")
        assert(joined.ok, joined.reason)
        assert(both.choosePower(hero, "Flame").ok and hero.WaveChoosing and hero.WaveChooseBy == now + 30 and friend.WaveSkills == 0)
        assert(both.choosePower(friend, "Frost").ok and not hero.WaveChoosing and not hero.WaveChooseBy)
        local id = hero.RunId
        assert(id and friend.RunId == id and hero.Fallen == false and not hero.WaitMode and #arenas == 2)
        now += 4.1
        heartbeat.fire()
        local room = "Limitless:" .. id
        assert(#spawned == 2 and spawned[1].id == room .. "#1" and spawned[2].id == room .. "#2")
        assert(hero.Part == room .. "#1" and friend.Part == room .. "#2")
        assert(hooks.getEncounterPlayer(room .. "#2") == friend and #hooks.getStanding(room .. "#1") == 2)
        hooks.hitPlayer(friend, 1e6, "enemy1")
        now += 0.5
        heartbeat.fire()
        assert(friend.Fallen and friend.Part == room .. "#2" and cleared[room .. "#2"] and #hooks.getStanding(room .. "#1") == 1)
        assert(hero.Fallen == false and both.isInRun(friend))
        full.SkipReturn.OnServerEvent.fire(friend, {runId = id})
        assert(not both.isInRun(friend) and not friend.RunId and friend.WaveResult and both.isInRun(hero))
        hooks.hitPlayer(hero, 1e6, "enemy1")
        now += 0.5
        heartbeat.fire()
        now += 15.1
        heartbeat.fire()
        now += 2.1
        heartbeat.fire()
        assert(not both.isInRun(hero) and not hero.RunId and not arenas[2].isOpen)
        players.PlayerRemoving.fire(friend)
        players.GetPlayers = function() return {hero} end
    end
    -- A power for the run: the campaign's waits outside, and both ends of the run reach the HUD.
    do
        hero.Character.IsDescendantOf = function() return true end
        hero.Character.PivotTo = function() end
        local states = full.StateChanged.messages
        local function shownPower() return states[#states].value.powerId end
        assert(both.choosePower(hero, "Frost") == nil, "the altar is asked outside of Limitless")
        assert(both.tower.BeginRun(hero, "Limitless").ok)
        assert(hero.WaveChoosing and hero.WaveSkills == 0 and not hero.WaveAt and not hero.WaveChooseBy)
        assert(shownPower() == nil, "the power of the campaign came along")
        assert(both.choosePower(hero, "Shadow").reason == "Invalid")
        assert(both.choosePower(hero, "Frost").ok and shownPower() == "Frost")
        assert(not hero.WaveChoosing and hero.WaveSkills == 1 and hero.WavePower == "Frost" and hero.WaveAt == now + 3)
        local opened = both.skillsOf(hero)
        assert(opened.Skill1 and not opened.Skill2, "the level of the campaign opens attacks here")
        assert(both.choosePower(hero, "Flame").reason == "Conflict")
        now += 4.1
        heartbeat.fire()
        now += 5
        heartbeat.fire()
        hooks.hitPlayer(hero, 1e6, "enemy1")
        now += 0.5
        heartbeat.fire()
        now += 15.1
        heartbeat.fire()
        now += 2.1
        heartbeat.fire()
        assert(not both.isInRun(hero) and hero.WaveSkills == nil and hero.WavePower == nil and hero.WaveChoosing == nil)
        assert(shownPower() == "Lightning" and both.skillsOf(hero).Ultimate, "the campaign lost its power")
    end
    -- The tower after it. The HUD must not take its messages for old ones.
    hero.Character.IsDescendantOf = function() return true end
    hero.Character.PivotTo = function() end
    local body = hero.Character:FindFirstChild("HumanoidRootPart")
    body.Position = vector.zero
    assert(hero.Room == "Lobby" and hero.RespawnLocation == lobbyPad)
    assert(both.tower.BeginRun(hero, "Solo").ok and hero.Room == "Sanctuary" and both.isInHall(hero) and not both.isInRun(hero))
    assert(hero.RespawnLocation == pad)
    heartbeat.fire()
    assert(not both.isInRun(hero), "climbs without the gate")
    assert(both.tower.BeginRun(hero, "Limitless").reason == "Conflict", "Limitless begins from the hall")
    assert(both.tower.BeginRun(hero, "Cancel").ok and hero.Room == "Lobby" and not both.isInHall(hero))
    now += 1
    assert(both.tower.BeginRun(hero, "Solo").ok)
    -- The practice corner beside the altar: in by walking there, out by walking away or by leaving for the tower.
    body.Position = vector.create(0, 103.5, 10)
    heartbeat.fire()
    assert(hero.Practice == nil and not both.combat.isFighting(hero), "practises at the way in")
    body.Position = vector.create(9, 103.5, 0)
    heartbeat.fire()
    assert(hero.Practice == true and both.combat.isFighting(hero), "no practice beside the targets")
    assert(not both.isInRun(hero), "practice is no run")
    body.Position = vector.create(0, 103.5, 0)
    heartbeat.fire()
    assert(hero.Practice == nil and not both.combat.isFighting(hero), "practice does not end")
    body.Position = vector.create(9, 103.5, 0)
    heartbeat.fire()
    assert(hero.Practice == true, "practice cannot be repeated")
    body.Position = vector.create(0, 103.5, -17)
    heartbeat.fire()
    assert(hero.GateAt == nil, "goes in from before the gate")
    body.Position = vector.create(0, 103.5, -19)
    heartbeat.fire()
    assert(hero.GateAt ~= nil and not both.isInRun(hero), "the gate takes nobody in")
    body.Position = vector.create(0, 103.5, -28)
    now += 2
    heartbeat.fire()
    assert(both.isInRun(hero) and lastRun().floor == 1 and hero.RunId == lastRun().runId)
    heartbeat.fire()
    assert(hero.Practice == nil, "still practises in the tower")
    local seen, count = 0, 0
    for _, message in sent do
        if message.owner == hero then
            count += 1
            assert(seen == 0 or message.value.revision == seen + 1, `a message out of order: {message.value.revision} after {seen}`)
            seen = message.value.revision
        end
    end
    assert(count > 5 and lastRun().revision == seen, `{count} messages, the last is {seen}`)
    assert(both.tower.BeginRun(hero, "Limitless").reason == "Conflict" and #arenas == 3)
    players.PlayerRemoving.fire(hero)
    both.disconnectNetwork()
    enemyWorld.create = plain
    task.spawn, task.wait = spawn, wait
    print("Limitless in front of the tower passed")
end

-- A new server with two clients, real B01 services and fake Roblox instances.
do
    players.PlayerAdded, players.PlayerRemoving = signal(), signal()
    heartbeat = signal()
    services.RunService.Heartbeat = heartbeat
    local one, two = player(), player()
    one.UserId, two.UserId = 101, 202
    players.GetPlayers = function() return {one, two} end
    for _, p in {one, two} do
        track(p)
        p.GetNetworkPing = function() return 0 end
        p.Character.IsDescendantOf = function() return true end
        p.Character.PivotTo = function() end
    end
    local root = services.ReplicatedStorage.ASCEND
    root.FindFirstChild = function(self, key) return self[key] end
    root.Skills = require("../../../shared/Skills")
    root.Trials = require("../../../shared/Trials")
    local Instance = {new = function(class)
        local item = if class == "RemoteEvent" then remote("") else {SetAttribute = function(self, name, value) rawset(self, name, value) end}
        return setmetatable(item, {__newindex = function(self, key, value)
            rawset(self, key, value)
            if key == "Parent" then value[self.Name] = self end
        end})
    end}
    local deferred = {}
    task.defer = function(fn, p) table.insert(deferred, function() fn(p) end) end
    local modules = {
        TowerWiring = TowerWiring, ServiceTypes = server.ServiceTypes,
        Powers = {StarterPower = "../../Powers/StarterPower"}, Network = {},
    }
    local function loadSessionAdapter()
        local os = {clock = function() return now end}
        local script = {Parent = {Parent = modules}}
        -- INSERT SESSION_ADAPTER
    end
    modules.Network.SessionRequestAdapter = loadSessionAdapter()
    local function loadSnapshotAdapter()
        local os = {clock = function() return now end}
        -- INSERT SNAPSHOT_ADAPTER
    end
    modules.Network.SnapshotRequestAdapter = loadSnapshotAdapter()
    local function loadSession()
        local script = {Parent = modules}
        local import = require
        local function require(module)
            if type(module) == "table" then return module end
            return import(module)
        end
        -- INSERT SESSION_WIRING
    end
    local store = require("../../Data/DataService").new()
    local progression = require("../../Progression/ProgressionService").new(store.applyGrant)
    local economy = require("../../Economy/EconomyService").new(store.applyGrant)
    local boosted = {}
    local config = {
        data = store.service, progression = progression,
        getBoost = function(p) boosted[p] = true return {dealt = 1, taken = 1} end,
        grantEncounterRewards = require("../../Progression/EncounterRewards").new(progression, economy),
    }
    local session = loadSession()
    local serverStack = session.create(config)
    assert(not root.Network)
    Lifecycle.boot(serverStack.components)
    local net = root.Network
    assert(net.Skills == false, "the client must not offer skills this server does not have")
    assert(not pcall(session.create, config))
    local snapshots = net.StateChanged.messages
    assert(#snapshots == 2 and not snapshots[1].value.powerId)
    -- Lose the initial delivery, then feed the actual replay to the HUD revision gate.
    local ui = require("../../../client/UI/Slice0UIState")
    local revisions = {}
    local lostJoin = snapshots[1]
    assert(lostJoin.owner == one and ui.canSendSnapshotRequest(3, 0))
    now += 3
    net.RequestSnapshot.OnServerEvent.fire(one, {version = 1})
    assert(#snapshots == 3 and #net.RunChanged.messages == 0)
    -- Lose the first response too. The second request must respect both cooldowns.
    local missed = table.remove(snapshots)
    assert(missed.owner == one and missed.value.revision > lostJoin.value.revision)
    local firstSent = now
    now += 1.75
    assert(not ui.shouldRequestInitialSnapshot(false, 4.75, now, firstSent, true, 1))
    net.RequestSnapshot.OnServerEvent.fire(one, {version = 1})
    assert(#snapshots == 2, "early join retry reached the client")
    now += 0.25
    assert(not ui.shouldRequestInitialSnapshot(false, 5, now, firstSent, true, 1))
    now += 1
    assert(ui.shouldKeepInitialSnapshotRetry(false, true, 6, 1))
    assert(ui.shouldRequestInitialSnapshot(false, 6, now, firstSent, true, 1))
    net.RequestSnapshot.OnServerEvent.fire(one, {version = 1})
    assert(#snapshots == 3 and #net.RunChanged.messages == 0)
    local replay = table.remove(snapshots)
    assert(replay.owner == one and replay.value.revision > missed.value.revision)
    assert(not ui.shouldKeepInitialSnapshotRetry(true, true, 6, 2))
    assert(ui.isCurrent(revisions, "state", replay.value))
    assert(not ui.isCurrent(revisions, "state", missed.value), "delayed reply overwrote join")
    assert(not ui.isCurrent(revisions, "state", lostJoin.value), "stale join accepted")
    net.StartRun.OnServerEvent.fire(two, {modeId = "Solo"})
    local refusal = net.RequestRejected.messages[1]
    assert(refusal.owner == two and refusal.value.request == "StartRun" and refusal.value.reason == "Unavailable")
    assert(#net.RunChanged.messages == 0)
    net.ChoosePower.OnServerEvent.fire(one, {powerId = "Flame"})
    assert(#snapshots == 3 and snapshots[3].owner == one and snapshots[3].value.powerId == "Flame")
    net.StartRun.OnServerEvent.fire(one, {modeId = "Solo"})
    local run = net.RunChanged.messages[1]
    assert(run.owner == one and run.value.phase == "Combat" and #snapshots == 4)
    hooks.onCleared(run.value.encounterId)
    now += 0.5
    heartbeat.fire()
    local result = snapshots[5]
    assert(result.owner == one and result.value.level == 2 and result.value.xp == 8)
    assert(result.value.xpToNextLevel == 55 and result.value.gold == 40)
    assert(store.service.GetProfile(two).gold == 0 and store.service.GetProfile(two).xp == 0)

    -- C13: a client that lost these updates asks again. Undone afterwards, so the counts below stay the same.
    local runs = net.RunChanged.messages
    local function ask(who)
        local states, sent = #snapshots, #runs
        now += ui.snapshotRequestCooldown()
        net.RequestSnapshot.OnServerEvent.fire(who, {version = 1})
        local state = if #snapshots == states + 1 then snapshots[#snapshots] else nil
        local again = if #runs == sent + 1 then runs[#runs] else nil
        assert(#snapshots <= states + 1 and #runs <= sent + 1, "too many answers")
        if state then table.remove(snapshots) end
        return state, again
    end
    local cleared = runs[#runs].value
    local state, again = ask(one)
    assert(state and state.owner == one and state.value.gold == 40 and state.value.revision > result.value.revision, "lost state")
    assert(again and again.owner == one and again.value.phase == "Cleared", "lost victory")
    assert(again.value.runId == cleared.runId and again.value.returnsAt == cleared.returnsAt)
    local paidReplay = state.value
    assert(ui.isCurrent(revisions, "state", paidReplay))
    assert(not ui.victoryRecoveryReturned(true, true, again ~= nil, 2), "active victory dismissed")
    state, again = ask(two)
    assert(state and state.owner == two and state.value.gold == 0 and not again, "another player's run")
    now += 5
    heartbeat.fire()
    -- The return itself was sent too. Forget it, as the client did.
    local lostReturn = table.remove(snapshots)
    assert(lostReturn.owner == one and lostReturn.value.revision > paidReplay.revision)
    assert(ui.shouldRequestVictorySnapshot(cleared.phase, cleared.returnsAt, now, false, true))
    state, again = ask(one)
    assert(state and state.value.health == state.value.maxHealth and not again, "lost return")

    assert(state.owner == one and ui.isCurrent(revisions, "state", state.value))
    assert(not ui.isCurrent(revisions, "state", lostReturn.value), "stale return accepted")
    local recovered = ui.isVictoryRecoveryState(true, paidReplay.revision, state.value.revision)
    assert(not ui.victoryRecoveryReturned(true, recovered, again ~= nil, 0.99))
    assert(ui.victoryRecoveryReturned(true, recovered, again ~= nil, 1), "Sanctuary never restored")
    assert(state.value.gold == 40 and state.value.xp == 8 and state.value.level == 2)
    print("C13 join and return replay, stale delivery and HUD recovery checks passed")

    local latePlayer = player()
    latePlayer.UserId = 303
    players.PlayerAdded.fire(latePlayer)
    assert(#deferred == 1)
    deferred[1]()
    assert(#snapshots == 6 and snapshots[6].owner == latePlayer and snapshots[6].value.gold == 0)
    local departed = player()
    departed.UserId = 404
    players.PlayerAdded.fire(departed)
    players.PlayerRemoving.fire(departed)
    departed.Parent = nil
    deferred[2]()
    assert(#snapshots == 6)
    -- Continue the same server after the first timeout win. The enemy world is
    -- simulated. Keep the real request adapters, Tower, combat and B01 store.
    local function exerciseRepeatRuns()
        local function advance(delta)
            now += delta
            heartbeat.fire()
        end
        local function start(p)
            local before = #runs
            net.StartRun.OnServerEvent.fire(p, {modeId = "Solo"})
            local msg = runs[#runs]
            assert(#runs == before + 1 and msg.owner == p and msg.value.phase == "Combat", "start failed")
            return msg.value
        end
        local function skip(p, id)
            net.SkipReturn.OnServerEvent.fire(p, {runId = id})
        end
        local function leave(p)
            players.PlayerRemoving.fire(p)
            p.Parent = nil
        end
        local function reconnect(p)
            local replacement = player()
            replacement.UserId = p.UserId
            replacement.Character.IsDescendantOf = function() return true end
            replacement.Character.PivotTo = function() end
            track(replacement)
            players.GetPlayers = function() return {replacement, two} end
            players.PlayerAdded.fire(replacement)
            deferred[#deferred]()
            local fresh = snapshots[#snapshots]
            assert(fresh.owner == replacement and fresh.value.revision == 1 and not fresh.value.powerId)
            assert(fresh.value.gold == 80 and loads[replacement] == 1)
            return replacement
        end

        local firstState, firstRun = #snapshots, #runs
        local aLoads, bLoads = loads[one], loads[two]
        net.ChoosePower.OnServerEvent.fire(two, {powerId = "Flame"})
        local aRun, bRun = start(one), start(two)
        assert(aRun.runId ~= cleared.runId and aRun.encounterId ~= bRun.encounterId)
        hooks.onCleared(cleared.encounterId)
        assert(hooks.getEncounterPlayer(aRun.encounterId) == one, "old clear ended a new run")
        hooks.onCleared(aRun.encounterId)
        local win = runs[#runs].value
        assert(win.runId == aRun.runId and win.returnsAt == now + 5)
        assert(serverStack.isInRun(one) and serverStack.isInRun(two) and not boosted[two])
        hooks.hitPlayer(two, 10000, "enemy2")
        assert(boosted[two], "level and armor never reach combat")
        advance(0.25)
        local defeatAt = now
        local defeat = runs[#runs].value
        assert(defeat.phase == "Defeat" and defeat.runId == bRun.runId and not defeat.returnsAt)
        skip(two, win.runId)
        skip(one, cleared.runId)
        advance(0.2)
        skip(two, bRun.runId)
        assert(loads[one] == aLoads and loads[two] == bLoads, "invalid Skip caused a spawn")
        skip(one, win.runId)
        advance(0.2)
        skip(one, win.runId)
        assert(loads[one] == aLoads + 1 and loads[two] == bLoads)
        advance(defeatAt + 1.99 - now)
        assert(loads[two] == bLoads, "early defeat return")
        advance(defeatAt + 2 - now)
        assert(loads[two] == bLoads + 1, "defeat did not return")
        assert(not serverStack.isInRun(one) and not serverStack.isInRun(two))
        advance(4)
        assert(loads[one] == aLoads + 1 and loads[two] == bLoads + 1, "duplicate return")
        assert(store.service.GetProfile(one).gold == 80 and store.service.GetProfile(two).gold == 0)
        for n = firstRun + 1, #runs do
            local msg = runs[n]
            assert(msg.value.runId == aRun.runId or msg.value.runId == bRun.runId)
            assert(msg.owner == (if msg.value.runId == aRun.runId then one else two))
        end
        print("Concurrent win/defeat, state sends", #snapshots - firstState, "run sends", #runs - firstRun)

        local abandoned = start(one)
        local beforeLeave = loads[one]
        leave(one)
        hooks.onCleared(abandoned.encounterId)
        assert(not hooks.getEncounterPlayer(abandoned.encounterId))
        local fresh = reconnect(one)
        local count = #snapshots
        net.RequestSnapshot.OnServerEvent.fire(one, {version = 1})
        assert(#snapshots == count, "departed client got state")
        net.ChoosePower.OnServerEvent.fire(fresh, {powerId = "Flame"})
        local nextRun = start(fresh)
        assert(nextRun.runId ~= abandoned.runId)
        hooks.onCleared(abandoned.encounterId)
        skip(fresh, win.runId)
        assert(hooks.getEncounterPlayer(nextRun.encounterId) == fresh)
        advance(6)
        assert(loads[one] == beforeLeave and loads[fresh] == 1 and store.service.GetProfile(fresh).gold == 80)
        leave(fresh)
        print("Repeated runs, Skip replay, disconnect and same-user reconnect passed")
    end
    exerciseRepeatRuns()
    local beforeDisconnect = #deferred
    serverStack.disconnectNetwork()
    players.PlayerAdded.fire(player())
    assert(#deferred == beforeDisconnect)
    for _, name in {"ChoosePower", "StartRun", "CombatAction", "SkipReturn", "RequestSnapshot"} do
        assert(net[name].OnServerEvent.empty())
    end
    print("C23 session requests, owner-only snapshots and real B01 Floor 1 payout passed")
end
