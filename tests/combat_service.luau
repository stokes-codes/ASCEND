--!strict
-- CombatService with a hand-driven clock and an in-memory world. No Roblox instances.
-- Expected values come from docs/SLICE_0_VERTICAL_SLICE.md and the C01-C23 decisions, not from Tuning.
local ActionRequest = require("../src/server/Combat/ActionRequest") :: any
local CombatService = require("../src/server/Combat/CombatService") :: any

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
local function near(actual: any, expected: number, label: string?)
    if type(actual) ~= "number" or math.abs(actual - expected) > 1e-4 then
        error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
    end
end

local FORWARD = vector.create(0, 0, -1)
local BEHIND = vector.create(0, 0, 5)

-- A tiny arena: player at the origin facing -Z, enemies with health, and a clock that tests move by hand.
local function arena(options: any?): any
    local a: any = {
        now = 100, ping = if options and options.ping then options.ping else 0, player = { name = "Ada" },
        pose = { position = vector.zero, facing = FORWARD }, enemies = {}, order = {}, staggers = {}, dashes = {}, origins = {}, safe = {},
        speeds = {}, spawns = 0, defeats = {}, goneCalls = 0, onDamage = function() end, onDefeat = function() end,
    }
    local world = {
        now = function() return a.now end,
        getPose = function(_player: any) return a.pose end,
        getPing = function(_player: any) return a.ping end,
        dash = function(_player: any, direction: vector, distance: number, duration: number)
            table.insert(a.dashes, { direction = direction, distance = distance, duration = duration })
        end,
        setMoveMultiplier = function(_player: any, multiplier: number) table.insert(a.speeds, multiplier) end,
        spawnCharacter = function(_player: any) a.spawns += 1 end,
        getLevel = if options and options.level then function(_player: any) return options.level end else nil,
        getBoost = if options and options.boost then function(_player: any) return options.boost end else nil,
        onSafe = function(_player: any, seconds: number) table.insert(a.safe, seconds) end,
    }
    local enemies = {
        getTargets = function(encounterId: string)
            local list = {}
            for _, id in a.order do
                local enemy = a.enemies[id]
                if enemy.health > 0 and enemy.encounterId == encounterId then
                    table.insert(list, { id = id, position = enemy.position })
                end
            end
            return list
        end,
        damage = function(enemyId: string, amount: number, from: vector?)
            table.insert(a.origins, from or "nowhere")
            local enemy = a.enemies[enemyId]
            if not enemy or enemy.health <= 0 then
                a.goneCalls += 1
                return "Gone"
            end
            enemy.health -= amount
            table.insert(enemy.hits, amount)
            a.onDamage()
            return if enemy.health <= 0 then "Killed" else "Hit"
        end,
        stagger = function(enemyId: string, seconds: number)
            table.insert(a.staggers, { id = enemyId, seconds = seconds })
        end,
    }
    function a.enemy(id: string, position: vector, health: number?, encounterId: string?)
        a.enemies[id] = { position = position, health = health or 60, encounterId = encounterId or "run1", hits = {} }
        table.insert(a.order, id)
        return a.enemies[id]
    end
    a.service = CombatService.new(world, enemies, function(player: any, encounterId: string)
        table.insert(a.defeats, { player = player, encounterId = encounterId })
        a.onDefeat()
    end)
    -- Moves time to `to` in 1/60 s frames, like Heartbeat.
    function a.run(to: number)
        while a.now < to - 1e-9 do
            a.now = math.min(to, a.now + 1 / 60)
            a.service.Step()
        end
    end
    function a.act(actionId: string, extra: any?): any
        local payload: any = { actionId = actionId, aim = FORWARD }
        for key, value in extra or {} :: any do
            payload[key] = value
        end
        -- Same record CombatActionAdapter builds: parsed once, omitted released stays omitted.
        local parsed = ActionRequest.parse(payload, if a.pose then a.pose.facing else nil)
        if not parsed.ok then
            return parsed
        end
        return a.service.HandleAction(a.player, {
            actionId = parsed.request.actionId,
            aim = parsed.request.aim,
            requestId = parsed.request.requestId,
            released = if payload.released == nil then nil else parsed.request.released,
        })
    end
    function a.state(): any
        return a.service.GetCombatState(a.player)
    end
    a.service.SpawnPlayer(a.player)
    if not (options and options.unbound) then
        a.service.BindEncounter(a.player, "run1")
    end
    return a
end
local function accepted(result: any)
    if not (result and result.ok) then
        error(`expected success, got {result and result.reason}`, 2)
    end
end
local function refused(result: any, reason: string)
    equal(result and result.ok, false, "ok")
    equal(result.reason, reason, "reason")
end

---- Spawning and state

test("spawning creates a character and full Slice 0 state", function()
    local a = arena()
    equal(a.spawns, 1)
    local state = a.state()
    equal(state.health, 100)
    equal(state.maxHealth, 100)
    equal(state.mana, 100)
    equal(state.maxMana, 100)
    equal(state.isStunned, false)
    equal(#state.activeStatuses, 0)
end)
test("an unknown player has no state and every call refuses", function()
    local a = arena()
    local stranger = { name = "Stranger" }
    equal(a.service.GetCombatState(stranger), nil)
    equal(a.service.GetCooldownEndsAt(stranger), nil)
    refused(a.service.HandleAction(stranger, { actionId = "Basic", aim = FORWARD }), "Unavailable")
    refused(a.service.ApplyIncomingDamage(stranger, 5, "e1"), "Unavailable")
    refused(a.service.BindEncounter(stranger, "run2"), "Unavailable")
    refused(a.service.UnbindEncounter(stranger, "run2"), "Unavailable")
end)
test("cleanup forgets the player and stops their attacks and burns", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Skill1"))
    a.run(100.3)
    equal(#enemy.hits, 1)
    a.service.CleanupPlayer(a.player)
    a.run(104)
    equal(#enemy.hits, 1)
    equal(a.state(), nil)
end)
test("respawning restores full health, mana and cooldowns and needs a new encounter", function()
    local a = arena()
    accepted(a.act("Skill1"))
    a.service.SpawnPlayer(a.player)
    equal(a.spawns, 2)
    equal(a.state().mana, 100)
    equal(next(a.service.GetCooldownEndsAt(a.player)), nil)
    refused(a.act("Basic"), "WrongPhase")
    accepted(a.service.BindEncounter(a.player, "run2"))
    accepted(a.act("Basic"))
end)

---- Encounters

test("binding validates the ID, repeats, conflicts and foreign encounters", function()
    local a = arena({ unbound = true })
    refused(a.service.BindEncounter(a.player, ""), "Invalid")
    refused(a.service.BindEncounter(a.player, 5), "Invalid")
    accepted(a.service.BindEncounter(a.player, "run1"))
    refused(a.service.BindEncounter(a.player, "run1"), "Duplicate")
    refused(a.service.BindEncounter(a.player, "run2"), "Conflict")
    local other = { name = "Grace" }
    a.service.SpawnPlayer(other)
    refused(a.service.BindEncounter(other, "run1"), "Conflict")
    accepted(a.service.BindEncounter(other, "run2"))
end)
test("unbinding needs the matching encounter", function()
    local a = arena()
    refused(a.service.UnbindEncounter(a.player, "old"), "Invalid")
    accepted(a.act("Basic"))
    accepted(a.service.UnbindEncounter(a.player, "run1"))
    refused(a.service.UnbindEncounter(a.player, "run1"), "Unavailable")
end)
test("outside an encounter actions are WrongPhase and cost nothing, but a Block release is silent", function()
    local a = arena({ unbound = true })
    refused(a.act("Dodge"), "WrongPhase")
    equal(a.state().mana, 100)
    equal(#a.dashes, 0)
    accepted(a.act("Block", { released = true }))
end)
test("unbinding ends Block, the attack in progress, burns and waiting hits", function()
    local a = arena({ ping = 0.1 })
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Skill1"))
    a.run(100.3)
    accepted(a.act("Basic"))
    accepted(a.service.ApplyIncomingDamage(a.player, 12, "e1"))
    accepted(a.service.UnbindEncounter(a.player, "run1"))
    a.run(104)
    equal(#enemy.hits, 1)
    equal(a.state().health, 100)
    accepted(a.service.BindEncounter(a.player, "run2"))
    accepted(a.act("Block"))
    accepted(a.service.UnbindEncounter(a.player, "run2"))
    equal(a.state().isBlocking, false)
    equal(a.speeds[#a.speeds], 1)
end)

---- Attacks

test("a Basic hits after its wind-up, once per enemy, for 10", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Basic"))
    a.run(100.07)
    equal(#enemy.hits, 0)
    a.run(100.5)
    equal(table.concat(enemy.hits, ","), "10")
end)
test("an attack hits only living enemies of this encounter inside its shape", function()
    local a = arena()
    local front = a.enemy("front", vector.create(0, 0, -7))
    local far = a.enemy("far", vector.create(0, 0, -9))
    local behind = a.enemy("behind", BEHIND)
    local foreign = a.enemy("foreign", vector.create(0, 0, -5), 60, "run9")
    accepted(a.act("Basic"))
    a.run(100.5)
    equal(#front.hits, 1)
    equal(#far.hits + #behind.hits + #foreign.hits, 0)
end)
test("an enemy that steps in during the active window is hit, one that arrives later is not", function()
    local a = arena()
    local early = a.enemy("early", BEHIND)
    local late = a.enemy("late", BEHIND)
    accepted(a.act("Basic"))
    a.run(100.12)
    early.position = vector.create(0, 0, -5)
    a.run(100.25)
    late.position = vector.create(0, 0, -5)
    a.run(100.5)
    equal(#early.hits, 1)
    equal(#late.hits, 0)
end)
test("an attack follows the attacker's position but keeps its accepted aim", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(20, 0, -5))
    accepted(a.act("Basic"))
    a.pose = { position = vector.create(20, 0, 0), facing = vector.create(0, 0, 1) }
    a.run(100.5)
    equal(#enemy.hits, 1)
end)
test("a server stall longer than the whole window still lands the attack once", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Basic"))
    a.now = 100.6
    a.service.Step()
    a.now = 100.7
    a.service.Step()
    equal(#enemy.hits, 1)
end)
test("the next action after a stall does not cancel an attack that was already due", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Basic"))
    a.now = 100.4
    accepted(a.act("Basic"))
    equal(#enemy.hits, 1)
end)
test("dodging during the wind-up cancels the attack and dashes 12 studs", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Basic"))
    a.run(100.05)
    accepted(a.act("Dodge", { aim = vector.create(3, 2, 0) }))
    a.run(100.5)
    equal(#enemy.hits, 0)
    equal(#a.dashes, 1)
    equal(a.dashes[1].direction, vector.create(1, 0, 0))
    equal(a.dashes[1].distance, 12)
    equal(a.dashes[1].duration, 0.28)
end)
test("a dodge without direction uses server-side facing", function()
    local a = arena()
    accepted(a.act("Dodge", { aim = vector.zero }))
    equal(a.dashes[1].direction, FORWARD)
end)
test("ApplyDamage refuses unknown, waiting and finished attacks", function()
    local a = arena()
    a.enemy("e1", vector.create(0, 0, -5))
    refused(a.service.ApplyDamage("nope"), "Invalid")
    accepted(a.act("Basic"))
    refused(a.service.ApplyDamage("attack-1"), "Unavailable")
    a.now = 100.1
    local result = a.service.ApplyDamage("attack-1")
    accepted(result)
    equal(table.concat(result.hitEnemyIds, ","), "e1")
    equal(#result.killedEnemyIds, 0)
    equal(#a.service.ApplyDamage("attack-1").hitEnemyIds, 0)
    a.run(100.5)
    refused(a.service.ApplyDamage("attack-1"), "Invalid")
end)
test("ApplyDamage reports kills", function()
    local a = arena()
    a.enemy("e1", vector.create(0, 0, -5), 10)
    a.enemy("e2", vector.create(0, 0, -6), 11)
    accepted(a.act("Basic"))
    a.now = 100.1
    local result = a.service.ApplyDamage("attack-1")
    equal(table.concat(result.hitEnemyIds, ","), "e1,e2")
    equal(table.concat(result.killedEnemyIds, ","), "e1")
end)

test("combat ending during a strike leaves later enemies and Burn alone", function()
    for _, ending in { "UnbindEncounter", "CleanupPlayer", "SpawnPlayer" } do
        local a = arena()
        local first = a.enemy("e1", vector.create(0, 0, -5))
        local second = a.enemy("e2", vector.create(0, 0, -6))
        a.onDamage = function()
            a.onDamage = function() end
            a.service[ending](a.player, "run1")
        end
        accepted(a.act("Skill1"))
        a.run(104)
        equal(#first.hits, 1, ending)
        equal(#second.hits, 0, ending)
    end
end)
test("combat ending during a Burn tick stops the other burns", function()
    for _, ending in { "UnbindEncounter", "CleanupPlayer", "SpawnPlayer" } do
        local a = arena()
        local first = a.enemy("e1", vector.create(0, 0, -5))
        local second = a.enemy("e2", vector.create(0, 0, -6))
        accepted(a.act("Skill1"))
        a.run(100.5)
        a.onDamage = function()
            a.onDamage = function() end
            a.service[ending](a.player, "run1")
        end
        a.run(104)
        equal(#first.hits + #second.hits, 3, ending)
    end
end)

---- Burn

test("Cinder Sweep deals 22, then Burn deals 4 once per second for 3 s", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -15))
    accepted(a.act("Skill1"))
    a.run(100.9)
    equal(table.concat(enemy.hits, ","), "22")
    a.run(101.3)
    equal(table.concat(enemy.hits, ","), "22,4")
    a.run(106)
    equal(table.concat(enemy.hits, ","), "22,4,4,4")
end)
test("Burn stops when it kills and never touches a dead enemy", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5), 26)
    accepted(a.act("Skill1"))
    a.run(106)
    equal(table.concat(enemy.hits, ","), "22,4")
    local killed = a.enemy("e2", vector.create(0, 0, -5), 22)
    accepted(a.act("Skill1"))
    a.run(112)
    equal(table.concat(killed.hits, ","), "22")
    equal(a.goneCalls, 0)
end)
test("burn ticks missed in a stall are caught up", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Skill1"))
    a.run(100.3)
    a.now = 104
    a.service.Step()
    equal(table.concat(enemy.hits, ","), "22,4,4,4")
end)

---- Incoming damage

test("an enemy hit reduces health", function()
    local a = arena()
    a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.service.ApplyIncomingDamage(a.player, 12, "e1"))
    a.run(100.1)
    equal(a.state().health, 88)
end)
test("incoming damage validates amount, source and phase", function()
    local a = arena()
    for _, amount in { 0 / 0, -1, math.huge, "5" } :: { any } do
        refused(a.service.ApplyIncomingDamage(a.player, amount, "e1"), "Invalid")
    end
    refused(a.service.ApplyIncomingDamage(a.player, 5, ""), "Invalid")
    refused(a.service.ApplyIncomingDamage(a.player, 5, nil), "Invalid")
    a.service.UnbindEncounter(a.player, "run1")
    refused(a.service.ApplyIncomingDamage(a.player, 5, "e1"), "WrongPhase")
    a.run(101)
    equal(a.state().health, 100)
end)
test("a parry negates the hit and staggers its source for 0.80 s", function()
    local a = arena()
    a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Parry"))
    accepted(a.service.ApplyIncomingDamage(a.player, 18, "e1"))
    a.run(100.1)
    equal(a.state().health, 100)
    equal(#a.staggers, 1)
    equal(a.staggers[1].id, "e1")
    equal(a.staggers[1].seconds, 0.8)
end)
test("an attack that cannot be parried goes through a perfect parry, but not a Block or a dodge", function()
    local function healthAfter(actionId: string): (number, number)
        local a = arena()
        a.enemy("e1", vector.create(0, 0, -5))
        accepted(a.act(actionId))
        a.run(100.1)
        accepted(a.service.ApplyIncomingDamage(a.player, 20, "e1", false))
        a.run(100.2)
        return a.state().health, #a.staggers
    end
    local health, staggers = healthAfter("Parry")
    equal(health, 80, "after a parry")
    equal(staggers, 0, "staggers")
    equal((healthAfter("Block")), 90, "after a Block")
    equal((healthAfter("Dodge")), 100, "after a dodge")
end)
test("an enemy hears where a strike came from, and Burn comes from nowhere", function()
    local a = arena()
    a.pose.position = vector.create(1, 0, 2)
    a.enemy("e1", vector.create(1, 0, -3)).health = 1000
    accepted(a.act("Skill1"))
    a.run(106)
    equal(#a.origins > 1, true, "Skill1 burns")
    equal(a.origins[1], vector.create(1, 0, 2), "strike")
    for index = 2, #a.origins do
        equal(a.origins[index], "nowhere", "Burn")
    end
end)
test("a parry facing away from the enemy fails and does not stagger it", function()
    local a = arena()
    a.enemy("e1", BEHIND)
    accepted(a.act("Parry"))
    a.run(100.05)
    accepted(a.service.ApplyIncomingDamage(a.player, 12, "e1"))
    a.run(100.1)
    equal(a.state().health, 88)
    equal(#a.staggers, 0)
end)
test("a late parry counts within the player's latency, capped at 0.10 s", function()
    local function healthAfter(ping: number, delay: number): number
        local a = arena({ ping = ping })
        a.enemy("e1", vector.create(0, 0, -5))
        accepted(a.service.ApplyIncomingDamage(a.player, 18, "e1"))
        a.run(100 + delay)
        a.act("Parry")
        a.run(101)
        return a.state().health
    end
    equal(healthAfter(0.08, 0.05), 100)
    equal(healthAfter(0.02, 0.05), 82)
    equal(healthAfter(0.5, 0.09), 100)
    equal(healthAfter(0.5, 0.15), 82)
    equal(healthAfter(0 / 0, 0.05), 82)
end)
test("a hit always resolves within 0.10 s however high the ping", function()
    local a = arena({ ping = 3 })
    a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.service.ApplyIncomingDamage(a.player, 12, "e1"))
    a.run(100.12)
    equal(a.state().health, 88)
end)
test("Block halves hits from the front only, judged from where the source was", function()
    local a = arena({ ping = 0.05 })
    local front = a.enemy("front", vector.create(1, 0, -5))
    a.enemy("back", BEHIND)
    accepted(a.act("Block"))
    accepted(a.service.ApplyIncomingDamage(a.player, 12, "front"))
    front.position = BEHIND
    a.run(100.5)
    equal(a.state().health, 94)
    accepted(a.service.ApplyIncomingDamage(a.player, 12, "back"))
    a.run(101)
    equal(a.state().health, 82)
end)
test("Block slows movement to 0.45 and restores it on release and on a mana break", function()
    local a = arena()
    accepted(a.act("Block"))
    equal(a.speeds[#a.speeds], 0.45)
    accepted(a.act("Block", { released = true }))
    equal(a.speeds[#a.speeds], 1)
    accepted(a.act("Block"))
    local changes = #a.speeds
    a.run(114)
    equal(a.state().isBlocking, false)
    equal(a.speeds[#a.speeds], 1)
    equal(#a.speeds, changes + 1)
end)

---- Defeat

test("death reports defeat once with the encounter and stops combat", function()
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.act("Skill1"))
    a.run(100.4)
    accepted(a.act("Basic"))
    accepted(a.service.ApplyIncomingDamage(a.player, 500, "e1"))
    a.run(105)
    equal(#a.defeats, 1)
    equal(a.defeats[1].player, a.player)
    equal(a.defeats[1].encounterId, "run1")
    equal(a.state().health, 0)
    equal(a.speeds[#a.speeds], 0)
    equal(table.concat(enemy.hits, ","), "22")
    refused(a.act("Basic"), "Dead")
    refused(a.service.ApplyIncomingDamage(a.player, 5, "e1"), "Dead")
    refused(a.service.BindEncounter(a.player, "run2"), "Dead")
end)
-- One Stalker with 4 health left after Cinder Sweep, so its first Burn tick kills it. Like Tower, the test ends
-- combat as soon as the last enemy dies.
local function burningLastEnemy(): any
    local a = arena()
    local enemy = a.enemy("e1", vector.create(0, 0, -5), 26)
    a.onDamage = function()
        if enemy.health <= 0 then
            accepted(a.service.UnbindEncounter(a.player, "run1"))
        end
    end
    accepted(a.act("Skill1"))
    a.run(100.5)
    equal(enemy.health, 4)
    return a
end
test("the last enemy and the player dying in the same step is a win, whichever was due first", function()
    for _, hitAt in { 100.6, 102 } do
        local a = burningLastEnemy()
        a.now = hitAt
        accepted(a.service.ApplyIncomingDamage(a.player, 500, "e1"))
        a.now = 102
        a.service.Step()
        equal(a.enemies.e1.health, 0, `hit at {hitAt}`)
        equal(#a.defeats, 0, `hit at {hitAt}`)
        equal(a.state().health, 100, `hit at {hitAt}`)
        refused(a.service.ApplyIncomingDamage(a.player, 500, "e1"), "WrongPhase")
        a.run(104)
        equal(#a.defeats, 0)
    end
end)
test("a player who dies a step before the last enemy would have is defeated", function()
    local a = burningLastEnemy()
    accepted(a.service.ApplyIncomingDamage(a.player, 500, "e1"))
    a.run(104)
    equal(#a.defeats, 1)
    equal(a.enemies.e1.health, 4)
end)
test("dying in the same step as an enemy is a defeat while another enemy lives", function()
    local a = arena()
    a.enemy("e1", vector.create(0, 0, -5), 26)
    a.enemy("e2", vector.create(0, 0, 30))
    accepted(a.act("Skill1"))
    a.run(100.5)
    accepted(a.service.ApplyIncomingDamage(a.player, 500, "e1"))
    a.now = 102
    a.service.Step()
    equal(a.enemies.e1.health, 0)
    equal(#a.defeats, 1)
    equal(a.state().health, 0)
end)
test("Tower may unbind and respawn inside the defeat callback", function()
    local a = arena()
    a.enemy("e1", vector.create(0, 0, -5))
    a.onDefeat = function()
        accepted(a.service.UnbindEncounter(a.player, "run1"))
        a.service.SpawnPlayer(a.player)
    end
    accepted(a.service.ApplyIncomingDamage(a.player, 500, "e1"))
    accepted(a.service.ApplyIncomingDamage(a.player, 500, "e1"))
    a.run(101)
    equal(#a.defeats, 1)
    equal(a.state().health, 100)
    equal(a.speeds[#a.speeds], 1)
end)
test("losing the character in combat is a defeat, and in Sanctuary it respawns", function()
    local a = arena()
    a.service.HandleCharacterLost(a.player)
    a.service.HandleCharacterLost(a.player)
    equal(#a.defeats, 1)
    equal(a.state().health, 0)
    local b = arena({ unbound = true })
    b.service.HandleCharacterLost(b.player)
    equal(#b.defeats, 0)
    equal(b.spawns, 2)
    b.service.HandleCharacterLost({ name = "Stranger" })
    equal(b.spawns, 2)
end)

---- Requests

test("the adapter owns the request limit, so refusals here are not counted again", function()
    local a = arena({ unbound = true })
    for _ = 1, 9 do
        refused(a.act("Basic"), "WrongPhase")
    end
    accepted(a.service.BindEncounter(a.player, "run1"))
    accepted(a.act("Basic"))
end)
test("actions wait until the character exists, but a Block release does not", function()
    local a = arena()
    a.pose = nil
    refused(a.act("Basic"), "Unavailable")
    accepted(a.act("Block", { released = true }))
    a.pose = { position = vector.zero, facing = FORWARD }
    accepted(a.act("Basic"))
end)
test("cooldowns are absolute times in a copy callers cannot use to cheat", function()
    local a = arena()
    accepted(a.act("Skill1"))
    local cooldowns = a.service.GetCooldownEndsAt(a.player)
    near(cooldowns.Skill1, 105)
    cooldowns.Skill1 = 0
    a.run(101)
    refused(a.act("Skill1"), "Cooldown")
end)
test("two players do not affect each other", function()
    local a = arena()
    local other = { name = "Grace" }
    a.service.SpawnPlayer(other)
    accepted(a.service.BindEncounter(other, "run2"))
    local mine = a.enemy("mine", vector.create(0, 0, -5))
    local theirs = a.enemy("theirs", vector.create(0, 0, -5), 60, "run2")
    accepted(a.act("Basic"))
    accepted(a.service.ApplyIncomingDamage(other, 12, "theirs"))
    a.run(100.5)
    equal(#mine.hits, 1)
    equal(#theirs.hits, 0)
    equal(a.state().health, 100)
    equal(a.service.GetCombatState(other).health, 88)
end)

test("a player is fighting from the start of an encounter until it ends", function()
    local a = arena({ unbound = true })
    equal(a.service.IsFighting(a.player), false)
    a.service.BindEncounter(a.player, "floor-1")
    equal(a.service.IsFighting(a.player), true)
    a.service.UnbindEncounter(a.player, "floor-1")
    equal(a.service.IsFighting(a.player), false)
    a.service.BindEncounter(a.player, "floor-2")
    a.service.HandleCharacterLost(a.player)
    equal(a.service.IsFighting(a.player), false, "after dying")
end)

test("every encounter starts at full health and mana, and keeps running cooldowns", function()
    local a = arena()
    accepted(a.act("Skill1"))
    a.service.ApplyIncomingDamage(a.player, 30, "s1")
    a.run(100.5)
    equal(a.state().health, 70)
    equal(a.state().mana < 100, true)
    local ready = a.service.GetCooldownEndsAt(a.player).Skill1
    accepted(a.service.UnbindEncounter(a.player, "run1"))
    equal(a.state().health, 70, "after the fight")
    accepted(a.service.BindEncounter(a.player, "run2"))
    equal(a.state().health, 100)
    equal(a.state().mana, 100)
    equal(a.service.GetCooldownEndsAt(a.player).Skill1, ready)
end)

---- Levels and armor

test("a boost makes every blow and the burn stronger, in whole points", function()
    local a = arena({ boost = { dealt = 1.15, taken = 1 } })
    local enemy = a.enemy("e1", vector.create(0, 0, -5), 500)
    accepted(a.act("Basic"))
    a.run(a.now + 0.35)
    accepted(a.act("Basic"))
    a.run(a.now + 0.35)
    accepted(a.act("Basic"))
    a.run(a.now + 0.6)
    accepted(a.act("Skill1"))
    a.run(a.now + 4)
    -- 10, 12, 18, 22 and three times 4, each by 1.15 and rounded.
    equal(table.concat(enemy.hits, " "), "12 14 21 25 5 5 5")
end)
test("a dull sword cuts less, but skills and the burn keep their strength", function()
    local a = arena({ boost = { dealt = 1, taken = 1, blade = 0.5 } })
    local enemy = a.enemy("e1", vector.create(0, 0, -5), 500)
    accepted(a.act("Basic"))
    a.run(a.now + 0.6)
    accepted(a.act("Skill1"))
    a.run(a.now + 4)
    equal(table.concat(enemy.hits, " "), "5 22 4 4 4")
end)
test("protection takes a share off a hit before Block does", function()
    local a = arena({ boost = { dealt = 1, taken = 0.85 } })
    a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.service.ApplyIncomingDamage(a.player, 20, "e1"))
    a.run(a.now + 0.5)
    equal(a.state().health, 83)
    accepted(a.act("Block"))
    a.run(a.now + 0.1)
    accepted(a.service.ApplyIncomingDamage(a.player, 20, "e1"))
    a.run(a.now + 0.2)
    equal(a.state().health, 74.5)
end)
test("armor never makes a real hit harmless", function()
    local a = arena({ boost = { dealt = 1, taken = 0.1 } })
    a.enemy("e1", vector.create(0, 0, -5))
    accepted(a.service.ApplyIncomingDamage(a.player, 2, "e1"))
    a.run(a.now + 0.2)
    equal(a.state().health, 99)
end)

test("the first level fights with 50 mana, and the next level raises it from the next frame on", function()
    local options = { level = 1 }
    local a = arena(options)
    a.service.BindEncounter(a.player, "run1")
    equal(a.state().maxMana, 50)
    near(a.state().mana, 50)
    equal(a.act("Dodge").ok, true)
    near(a.state().mana, 40)
    options.level = 2
    a.run(a.now + 1 / 60)
    equal(a.state().maxMana, 60)
    near(a.state().mana, 50, "with the ten of the new level")
    a.run(a.now + 10)
    near(a.state().mana, 60)
end)
-- The reward and the message about it come in the same frame, after the last step.
test("the state read right after a level gain already has the new maximum", function()
    local options = { level = 1 }
    local a = arena(options)
    options.level = 2
    equal(a.state().maxMana, 60)
    near(a.state().mana, 60)
end)
test("a level gained in a fight gives its health at once, on top of what is left", function()
    local options = { level = 10 }
    local a = arena(options)
    a.service.BindEncounter(a.player, "run1")
    local before = a.state()
    a.service.ApplyIncomingDamage(a.player, 30, "one")
    a.run(a.now + 0.2)
    near(a.state().health, before.maxHealth - 30)
    options.level = 11
    a.run(a.now + 1 / 60)
    local more = a.state().maxHealth - before.maxHealth
    equal(more > 0, true)
    near(a.state().health, before.maxHealth - 30 + more)
end)
test("an enemy wakes for the whole team as soon as one living teammate acts", function()
    local a = arena({ unbound = true })
    local other = { name = "Bo" }
    a.service.SpawnPlayer(other)
    a.service.JoinEncounter(a.player, "run1")
    a.service.JoinEncounter(other, "run1")
    equal(a.service.HasActed("run1"), false)
    equal(a.act("Dodge").ok, true)
    equal(a.service.HasActed("run1"), true)
    equal(a.service.HasActed("run2"), false, "another fight sleeps on")
    a.service.HandleCharacterLost(a.player)
    equal(a.service.HasActed("run1"), false, "the other one did nothing yet")
    equal(a.service.GetEncounterPlayer("run1"), other)
end)
test("a new body and a new fight keep the mana of the level", function()
    local options = { level = 3 }
    local a = arena(options)
    equal(a.state().maxMana, 70)
    options.level = 4
    a.service.BindEncounter(a.player, "run1")
    near(a.state().mana, 80, "a fight starts full")
    a.service.SpawnPlayer(a.player)
    near(a.state().mana, 80)
end)
test("a player whose level is not known yet starts like the first level", function()
    local options: any = { level = 1 }
    local a = arena(options)
    options.level = nil
    a.service.SpawnPlayer(a.player)
    equal(a.state().maxMana, 50)
end)

test("whoever got up again is safe for a moment, counted from being back in the fight", function()
    local a = arena()
    a.service.SpawnPlayer(a.player)
    a.service.Protect(a.player, 3)
    -- The new body takes its time to load.
    a.run(a.now + 5)
    equal(#a.safe, 0)
    equal(a.service.JoinEncounter(a.player, "run1").ok, true)
    equal(a.safe[1], 3)
    local back = a.now
    a.run(back + 2.9)
    a.service.ApplyIncomingDamage(a.player, 30, "stalker")
    a.run(back + 3.1)
    near(a.state().health, 100)
    a.service.ApplyIncomingDamage(a.player, 30, "stalker")
    a.run(back + 3.5)
    near(a.state().health, 70)
    -- Once for each time they get up.
    a.service.UnbindEncounter(a.player, "run1")
    a.service.BindEncounter(a.player, "run2")
    equal(#a.safe, 1)
end)

if #failures > 0 then
    error(`{#failures} of {count} combat service checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Combat service checks passed ({count})`)
