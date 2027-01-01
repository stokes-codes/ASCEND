--!strict
-- Teammates see each other fight: the server tells every accepted move once, and the screen of a teammate shows it.
local CombatService = require("../src/server/Combat/CombatService") :: any
local Moves = require("../src/shared/Moves") :: any
local OthersMoves = require("../src/client/Effects/OthersMoves") :: any
local Skills = require("../src/shared/Skills") :: any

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

local function fight(): any
    local a: any = { now = 100, told = {}, player = { name = "Ada" } }
    local service = CombatService.new({
        now = function() return a.now end,
        getPose = function() return { position = vector.zero, facing = AHEAD } end,
        getPing = function() return 0 end,
        dash = function() end,
        setMoveMultiplier = function() end,
        spawnCharacter = function() end,
        getSkills = function() return Skills.open("Frost", 20) end,
        onMove = function(player: any, name: string, aim: any)
            assert(player == a.player and type(aim) == "vector")
            table.insert(a.told, name)
        end,
    }, {
        getTargets = function() return {} end,
        damage = function() return "Hit" end,
        stagger = function() return true end,
        slow = function() end,
    }, function() end)
    a.service = service
    service.SpawnPlayer(a.player)
    service.BindEncounter(a.player, "run1")
    function a.act(id: string, released: boolean?): any
        return service.HandleAction(a.player, { actionId = id, aim = AHEAD, released = released == true })
    end
    function a.wait(seconds: number)
        for _ = 1, math.ceil(seconds * 60) do
            a.now += 1 / 60
            service.Step()
        end
    end
    function a.heard(): string
        local text = table.concat(a.told, " ")
        table.clear(a.told)
        return text
    end
    return a
end

test("each hit of the combo is told with its number", function()
    local a = fight()
    for _ = 1, 4 do
        equal(a.act("Basic").ok, true)
        a.wait(0.4)
    end
    equal(a.heard(), "Basic1 Basic2 Basic3 Basic1")
end)

test("a refused key is told to nobody", function()
    local a = fight()
    a.act("Dodge")
    equal(a.act("Dodge").ok, false)
    equal(a.act("Nonsense").ok, false)
    equal(a.heard(), "Dodge")
end)

test("skills and the parry are told by their slot", function()
    local a = fight()
    for _, id in { "Skill1", "Parry", "Skill2" } do
        equal(a.act(id).ok, true, id)
        a.wait(1.5)
    end
    equal(a.heard(), "Skill1 Parry Skill2")
end)

test("a guard is told once, and its end once", function()
    local a = fight()
    a.act("Block")
    a.act("Block")
    a.wait(0.2)
    a.act("Block", true)
    a.act("Block", true)
    a.wait(0.2)
    equal(a.heard(), "Block End")
end)

test("a guard that runs out of mana ends for everybody", function()
    local a = fight()
    a.act("Block")
    for _ = 1, 120 do
        a.wait(0.5)
        if not a.service.GetCombatState(a.player).isBlocking then
            break
        end
    end
    equal(a.service.GetCombatState(a.player).isBlocking, false, "still up")
    equal(a.heard(), "Block End")
end)

test("a swing out of the guard needs no end", function()
    local a = fight()
    a.act("Block")
    a.wait(0.2)
    a.act("Basic")
    a.wait(0.5)
    equal(a.heard(), "Block Basic1")
end)

test("whoever falls or leaves the fight ends the guard", function()
    local a = fight()
    a.act("Block")
    a.service.HandleCharacterLost(a.player)
    a.wait(0.1)
    equal(a.heard(), "Block End", "fallen")
    local b = fight()
    b.act("Block")
    b.service.UnbindEncounter(b.player, "run1")
    b.wait(0.1)
    equal(b.heard(), "Block End", "left")
end)

test("a move survives the way over the network", function()
    local move = Moves.read(Moves.text(12, "FrostSkill2", vector.create(0.6, 0.25, -0.76)))
    equal(move.number, 12)
    equal(move.name, "FrostSkill2")
    equal(vector.magnitude(move.aim - vector.normalize(vector.create(0.6, 0.25, -0.76))) < 0.01, true, "aim")
end)

test("a text that makes no sense is no move", function()
    for _, text in { "", "1", "x:Basic1:0:0:1", "1:Basic1:0:0", "1:Basic1:0:0:1:1", "1:Basic1:a:0:1", "1:Basic1:0:0:0", "1:Basic1:nan:0:1", "1:Basic1:inf:0:1", 7, false } :: { any } do
        equal(Moves.read(text), nil, tostring(text))
    end
    equal(Moves.read(nil), nil)
end)

-- The screen of a teammate.
local function signal(): any
    local made: any = { listeners = {} }
    function made:Connect(act: any): any
        self.listeners[act] = true
        return { Disconnect = function() self.listeners[act] = nil end }
    end
    function made.fire(...: any)
        for act in table.clone(made.listeners) do
            act(...)
        end
    end
    return made
end
local function newPlayer(name: string, run: string?): any
    local values: { [string]: any }, changed: { [string]: any } = { RunId = run }, {}
    local made: any = { name = name, Character = { of = name }, CharacterAdded = signal(), CharacterRemoving = signal() }
    function made:GetAttribute(key: string): any return values[key] end
    function made:GetAttributeChangedSignal(key: string): any
        changed[key] = changed[key] or signal()
        return changed[key]
    end
    function made.set(key: string, value: any)
        values[key] = value
        if changed[key] then changed[key].fire() end
    end
    local number = 0
    function made.move(what: string)
        number += 1
        made.set("Move", Moves.text(number, what, AHEAD))
    end
    return made
end
local function screen(others: { any }): any
    local s: any = { seen = {}, me = newPlayer("Me", "run1") }
    local all = table.clone(others)
    table.insert(all, s.me)
    s.players = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return all end }
    OthersMoves.start(s.players, s.me, Moves.read, function(character: any, move: any): (ended: boolean) -> ()
        table.insert(s.seen, `{character.of} {move.name}`)
        return function(ended)
            table.insert(s.seen, `{character.of} {if ended then "ends" else "goes on from"} {move.name}`)
        end
    end)
    function s.heard(): string
        local text = table.concat(s.seen, ", ")
        table.clear(s.seen)
        return text
    end
    return s
end

test("a teammate's moves show, and the own ones do not", function()
    local ben = newPlayer("Ben", "run1")
    local s = screen({ ben })
    ben.move("Basic1")
    ben.move("Basic2")
    s.me.move("Basic1")
    equal(s.heard(), "Ben Basic1, Ben goes on from Basic1, Ben Basic2")
end)

test("the same move is never shown twice", function()
    local ben = newPlayer("Ben", "run1")
    local s = screen({ ben })
    ben.move("Dodge")
    ben.set("Move", ben:GetAttribute("Move"))
    equal(s.heard(), "Ben Dodge")
end)

test("somebody in another run is not shown, and everybody in the lobby is", function()
    local cleo = newPlayer("Cleo", "run2")
    local s = screen({ cleo })
    cleo.move("Basic1")
    equal(s.heard(), "", "another run")
    s.me.set("RunId", nil)
    cleo.set("RunId", nil)
    cleo.move("Basic2")
    equal(s.heard(), "Cleo Basic2", "lobby")
end)

test("the end takes a guard down", function()
    local ben = newPlayer("Ben", "run1")
    local s = screen({ ben })
    ben.move("Block")
    ben.move("End")
    ben.move("End")
    equal(s.heard(), "Ben Block, Ben ends Block")
end)

test("whoever arrives later sees a guard that is up, but no old swing", function()
    local ben, cleo = newPlayer("Ben", "run1"), newPlayer("Cleo", "run1")
    ben.move("Block")
    cleo.move("Basic3")
    local s = screen({ ben, cleo })
    equal(s.heard(), "Ben Block")
    cleo.move("Basic1")
    equal(s.heard(), "Cleo Basic1")
end)

test("a lost body and a player who leaves end their move", function()
    local ben, cleo = newPlayer("Ben", "run1"), newPlayer("Cleo", "run1")
    local s = screen({ ben, cleo })
    ben.move("Block")
    cleo.move("Block")
    s.heard()
    ben.CharacterRemoving.fire(ben.Character)
    ben.Character = nil
    ben.move("Basic1")
    equal(s.heard(), "Ben ends Block", "no body")
    s.players.PlayerRemoving.fire(cleo)
    cleo.move("Basic1")
    equal(s.heard(), "Cleo ends Block", "gone")
end)

test("somebody who joins during the fight is shown too", function()
    local s = screen({})
    local dora = newPlayer("Dora", "run1")
    s.players.PlayerAdded.fire(dora)
    dora.move("Parry")
    equal(s.heard(), "Dora Parry")
end)

if #failures > 0 then
    error(`{#failures} of {count} move checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Shared moves checks passed ({count})`)
