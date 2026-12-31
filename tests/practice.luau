--!strict
-- The training area of the new lobby: two dummies to hit, with the real CombatService and a hand-driven clock.
local Bastion = require("../src/shared/Bastion") :: any
local CombatService = require("../src/server/Combat/CombatService") :: any
local Practice = require("../src/server/Combat/Practice") :: any
local PracticeHits = require("../src/shared/PracticeHits") :: any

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

local AHEAD = vector.create(0, 0, -1)

-- Two dummies four studs in front of the players, side by side, and an enemy called "stalker" in the encounter "run1".
local function yard(): any
    local a: any = {
        now = 100, players = {}, inYard = {}, poses = {}, defeats = {}, spawns = 0, notes = {}, changes = {}, real = { hits = {} },
    }
    local practice: any
    local world = {
        now = function() return a.now end,
        getPose = function(player: any) return a.poses[player] end,
        getPing = function() return 0 end,
        dash = function() end,
        setMoveMultiplier = function() end,
        spawnCharacter = function() a.spawns += 1 end,
        getBasicChill = function(player: any) return player.chill or 0 end,
    }
    practice = Practice.new({
        now = world.now, hits = PracticeHits,
        places = { vector.create(-1, 0, -4), vector.create(1, 0, -4) },
        mayPractise = function(player: any) return a.inYard[player] == true end,
        join = function(player: any, id: string) return a.service.JoinEncounter(player, id) end,
        leave = function(player: any, id: string) return a.service.UnbindEncounter(player, id) end,
        onChanged = function(player: any, isOn: boolean) table.insert(a.changes, `{player.name} {isOn}`) end,
        onHits = function(player: any, text: string) a.notes[player] = text a.told = (a.told or 0) + 1 end,
    }, {
        getTargets = function(id: string) return if id == "run1" then { { id = "stalker", position = vector.create(0, 0, -4) } } else {} end,
        damage = function(id: string, amount: number) table.insert(a.real.hits, `{id} {amount}`) return "Hit" end,
        stagger = function(id: string) table.insert(a.real.hits, id .. " stagger") return true end,
        slow = function(id: string) table.insert(a.real.hits, id .. " slow") end,
    })
    a.practice = practice
    a.service = CombatService.new(world, practice.enemies, function(player: any, id: string)
        table.insert(a.defeats, id)
    end)
    function a.join(name: string, chill: number?): any
        local player = { name = name, chill = chill }
        table.insert(a.players, player)
        a.poses[player] = { position = vector.zero, facing = AHEAD }
        a.service.SpawnPlayer(player)
        a.inYard[player] = true
        return player
    end
    function a.wait(seconds: number)
        local to = a.now + seconds
        while a.now < to - 1e-9 do
            a.now = math.min(to, a.now + 1 / 60)
            a.service.Step()
            practice.step(a.players)
        end
    end
    function a.act(player: any, id: string): any
        return a.service.HandleAction(player, { actionId = id, aim = AHEAD, released = false })
    end
    -- Every number the player saw, "dummy:damage".
    function a.seen(player: any): string
        local found: { string } = {}
        for _, hit in PracticeHits.fresh(a.notes[player], 0) do
            table.insert(found, `{hit.dummy}:{hit.damage}`)
        end
        return table.concat(found, " ")
    end
    return a
end

test("only somebody in the training area can swing in the lobby", function()
    local a = yard()
    local ada = a.join("Ada")
    a.inYard[ada] = false
    a.wait(0.1)
    equal(a.act(ada, "Basic").reason, "WrongPhase")
    a.inYard[ada] = true
    a.wait(0.1)
    equal(a.act(ada, "Basic").ok, true)
    a.inYard[ada] = false
    a.wait(0.1)
    equal(a.act(ada, "Basic").reason, "WrongPhase", "after leaving")
    equal(table.concat(a.changes, ", "), "Ada true, Ada false")
end)

test("a sword hit lands on both dummies with the damage of a real one", function()
    local a = yard()
    local ada = a.join("Ada")
    a.wait(0.1)
    a.act(ada, "Basic")
    a.wait(0.5)
    -- The first swing of the combo does 10, as in the specification.
    equal(a.seen(ada), "1:10 2:10")
    equal(#a.real.hits, 0, "no real enemy was asked")
end)

test("a dummy never falls and never runs out", function()
    local a = yard()
    local ada = a.join("Ada")
    a.wait(0.1)
    for _ = 1, 60 do
        a.act(ada, "Basic")
        a.wait(0.5)
        local hits = PracticeHits.fresh(a.notes[ada], 0)
        equal(#hits >= 2 and hits[#hits].damage > 0, true)
    end
    equal(a.service.IsFighting(ada), true)
end)

test("two players at the same dummies each see only their own numbers", function()
    local a = yard()
    local ada, ben = a.join("Ada"), a.join("Ben")
    a.wait(0.1)
    a.act(ada, "Basic")
    a.wait(0.5)
    equal(a.seen(ada), "1:10 2:10")
    equal(a.notes[ben], nil)
    a.act(ben, "Basic")
    a.wait(0.5)
    equal(a.seen(ben), "1:10 2:10")
end)

test("Frost freezes a dummy without asking the real enemies", function()
    local a = yard()
    local ada = a.join("Ada", 1)
    a.wait(0.1)
    for _ = 1, 6 do
        a.act(ada, "Basic")
        a.wait(0.5)
    end
    equal(#a.real.hits, 0)
end)

test("a real fight takes a player out of practice, also in the same moment", function()
    local a = yard()
    local ada = a.join("Ada")
    a.wait(0.1)
    equal(a.service.BindEncounter(ada, "run1").ok, true)
    a.inYard[ada] = false
    a.act(ada, "Basic")
    a.wait(0.5)
    equal(#a.real.hits, 1, "the Stalker was hit")
    equal(a.service.IsFighting(ada), true, "leaving the yard does not end the real fight")
    equal(a.changes[#a.changes], "Ada false")
    equal(a.service.BindEncounter(ada, "run2").reason, "Conflict", "a real fight still does not give way")
end)

test("a real fight never gives way to practice", function()
    local a = yard()
    local ada = a.join("Ada")
    a.inYard[ada] = false
    a.service.BindEncounter(ada, "run1")
    a.inYard[ada] = true
    a.wait(0.1)
    equal(#a.changes, 0)
    a.act(ada, "Basic")
    a.wait(0.5)
    equal(a.real.hits[1], "stalker 10")
end)

test("whoever loses their body in the yard gets a new one and no defeat", function()
    local a = yard()
    local ada = a.join("Ada")
    a.wait(0.1)
    local spawns = a.spawns
    a.service.HandleCharacterLost(ada)
    equal(a.spawns, spawns + 1)
    equal(#a.defeats, 0)
    a.wait(0.1)
    equal(a.act(ada, "Basic").ok, true, "and goes on with practice")
end)

test("a hit is sent to the screen once, and a dummy of somebody who left is gone", function()
    local a = yard()
    local ada = a.join("Ada")
    a.wait(0.1)
    a.act(ada, "Basic")
    a.wait(0.5)
    equal(a.told, 1, "sent")
    a.practice.forget(ada)
    equal(a.practice.enemies.damage("Practice:1:1", 5), "Gone")
    equal(#a.real.hits, 0, "the real enemies are not asked")
end)

test("somebody who leaves the game is forgotten", function()
    local a = yard()
    local ada = a.join("Ada")
    a.wait(0.1)
    a.service.CleanupPlayer(ada)
    a.players = {}
    a.practice.forget(ada)
    a.wait(0.1)
    equal(a.practice.count(), 0)
end)

-- What the screen reads --
test("the screen shows every hit once, also when an update was skipped", function()
    local notes = PracticeHits.new()
    PracticeHits.add(notes, 1, 10, 5.0)
    PracticeHits.add(notes, 2, 12.4, 5.0)
    local first = PracticeHits.text(notes)
    local hits, last = PracticeHits.fresh(first, 0)
    equal(#hits, 2)
    equal(hits[2].dummy, 2)
    equal(hits[2].damage, 12.4)
    PracticeHits.add(notes, 1, 7, 5.1)
    PracticeHits.add(notes, 1, 8, 5.2)
    hits, last = PracticeHits.fresh(PracticeHits.text(notes), last)
    equal(#hits, 2)
    equal(hits[1].damage, 7)
    equal(#(PracticeHits.fresh(PracticeHits.text(notes), last)), 0, "nothing new")
end)
test("old hits leave the text, and their numbers are never used again", function()
    local notes = PracticeHits.new()
    PracticeHits.add(notes, 1, 10, 5)
    PracticeHits.add(notes, 1, 11, 7)
    local hits, last = PracticeHits.fresh(PracticeHits.text(notes), 0)
    equal(#hits, 1)
    equal(hits[1].damage, 11)
    equal(last, 2)
end)
test("a text that makes no sense shows nothing", function()
    for _, text in { "", "x", "1:2", ":::", "1:1:-", 7 } :: { any } do
        local hits, last = PracticeHits.fresh(text, 3)
        equal(#hits, 0, tostring(text))
        equal(last, 3)
    end
    equal(#(PracticeHits.fresh(nil, 0)), 0)
end)

-- Where it is --
test("the dummies stand in the yard, and nothing else of the lobby does", function()
    for _, at in Bastion.dummies do
        equal(Bastion.isInYard(at[1], at[2]), true)
        equal(Bastion.isInYard(at[1], at[2] - 6), true, "with room to stand in front")
    end
    equal(#Bastion.dummies, 2)
    local others: { { number } } = { Bastion.spawn, Bastion.shop }
    for _, bay in Bastion.bays do
        table.insert(others, bay.at)
    end
    for _, gate in Bastion.gates do
        table.insert(others, gate.at)
    end
    for _, at in others do
        equal(Bastion.isInYard(at[1], at[2], 6), false, `{at[1]}, {at[2]}`)
    end
    -- Whoever is in leaves a little later, so nobody flickers on the edge.
    equal(Bastion.isInYard(48, 9), false)
    equal(Bastion.isInYard(48, 9, 2), true)
end)

if #failures > 0 then
    error(`{#failures} of {count} practice checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Practice checks passed ({count})`)
