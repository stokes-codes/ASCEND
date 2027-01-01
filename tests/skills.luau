--!strict
-- The skills of the three powers: when they open, what they cost and whom they hit. No Roblox instances.
-- Expected values are written out from docs/MILESTONE_1_FIVE_FLOOR.md.
local CombatService = require("../src/server/Combat/CombatService") :: any
local SkillAim = require("../src/server/Combat/SkillAim") :: any
local SkillLook = require("../src/client/Effects/SkillLook") :: any
local Skills = require("../src/shared/Skills") :: any
local StarterPower = require("../src/server/Powers/StarterPower") :: any
local Trials = require("../src/shared/Trials") :: any
local Tuning = require("../src/server/Combat/Tuning") :: any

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

local function arena(powerId: string, level: number): any
    local a: any = {
        now = 100, player = { name = "Ada" }, pose = { position = vector.zero, facing = AHEAD },
        enemies = {}, staggers = {}, slows = {}, slowedBy = {}, deeds = {}, dashes = {}, speed = 1, level = level, powerId = powerId,
    }
    a.service = CombatService.new({
        now = function() return a.now end,
        getPose = function() return a.pose end,
        getPing = function() return 0 end,
        dash = function(_p: any, _d: vector, distance: number) table.insert(a.dashes, distance) end,
        setMoveMultiplier = function(_p: any, multiplier: number) a.speed = multiplier end,
        spawnCharacter = function() end,
        onDeed = function(_p: any, deed: string) table.insert(a.deeds, deed) end,
        getSkills = function() return Skills.open(a.powerId, a.level) end,
        getBasicChill = function() return Skills.basicChill(a.powerId) end,
    }, {
        getTargets = function()
            local list = {}
            for _, enemy in a.enemies do
                if enemy.health > 0 then
                    table.insert(list, { id = enemy.id, position = enemy.position })
                end
            end
            return list
        end,
        damage = function(id: string, amount: number)
            for _, enemy in a.enemies do
                if enemy.id == id and enemy.health > 0 then
                    enemy.health -= amount
                    return if enemy.health <= 0 then "Killed" else "Hit"
                end
            end
            return "Gone"
        end,
        stagger = function(id: string, seconds: number)
            for _, enemy in a.enemies do
                if enemy.id == id and enemy.isBoss then
                    return false
                end
            end
            table.insert(a.staggers, `{id} {seconds}`)
            return true
        end,
        slow = function(id: string, multiplier: number, seconds: number, by: any)
            table.insert(a.slowedBy, by)
            table.insert(a.slows, string.format("%s %.2f %.1f", id, multiplier, seconds))
        end,
    }, function() end)
    function a.enemy(id: string, x: number, z: number, health: number?): any
        local enemy = { id = id, position = vector.create(x, 0, z), health = health or 1000, full = health or 1000 }
        table.insert(a.enemies, enemy)
        return enemy
    end
    function a.lost(enemy: any): number return enemy.full - enemy.health end
    function a.wait(seconds: number)
        for _ = 1, math.round(seconds * 60) do
            a.now += 1 / 60
            a.service.Step()
        end
    end
    function a.use(id: string): any
        return a.service.HandleAction(a.player, { actionId = id, aim = AHEAD, released = false })
    end
    function a.state(): any return a.service.GetCombatState(a.player) end
    a.service.SpawnPlayer(a.player)
    a.service.BindEncounter(a.player, "one")
    return a
end

-- When they open
test("every power has four skills and they open at levels 1, 3, 6 and 10", function()
    equal(Skills.changeLevel, 5)
    for _, powerId in { "Flame", "Lightning", "Frost" } do
        for level, open in { [1] = 1, [2] = 1, [3] = 2, [5] = 2, [6] = 3, [9] = 3, [10] = 4, [100] = 4 } do
            local found = 0
            for _ in Skills.open(powerId, level) do found += 1 end
            equal(found, open, `{powerId} at level {level}`)
        end
    end
    equal(next(Skills.open(nil, 50)), nil)
    equal(Skills.nextUp("Flame", 4).name, "Pyre Ring")
    equal(Skills.nextUp("Flame", 10), nil)
end)
test("the documented costs and cooldowns", function()
    local expected: { [string]: { { any } } } = {
        Flame = { { "Cinder Sweep", 22, 5, 22 }, { "Hearthstep", 18, 7, 14 }, { "Pyre Ring", 28, 10, 26 }, { "Ashen Verdict", 50, 45, 55 } },
        Lightning = { { "Volt Dash", 16, 4.5, 12 }, { "Static Needle", 14, 3.5, 18 }, { "Chain Flash", 26, 9, 20 }, { "Stormstride", 50, 45, 0 } },
        Frost = { { "Frost Bolt", 16, 4, 16 }, { "Rime Field", 24, 9, 0 }, { "Iceguard", 20, 12, 0 }, { "Stillheart", 50, 45, 30 } },
    }
    for powerId, rows in expected do
        for index, row in rows do
            local skill = Skills.get(powerId, Skills.order[index])
            equal(skill.name, row[1])
            equal(skill.mana, row[2], row[1])
            equal(skill.cooldown, row[3], row[1])
            equal(skill.damage, row[4], row[1])
            assert(#skill.line <= 50, "the line must fit")
        end
    end
    local sweep, rules = Skills.get("Flame", "Skill1"), Tuning.Skill1
    equal(sweep.mana, rules.manaCost)
    equal(sweep.cooldown, rules.cooldown)
    equal(sweep.windup, rules.attack.windup)
    equal(sweep.damage, rules.attack.damage)
end)
test("the strike comes with the picture, at the size of the picture", function()
    for _, powerId in Skills.powers do
        for index = if powerId == "Flame" then 2 else 1, 4 do
            local id = Skills.order[index]
            local skill, look = Skills.get(powerId, id), SkillLook.get(powerId .. id)
            equal(skill.windup, look.strikeAt, powerId .. id)
            if skill.shape == "path" or skill.shape == "ring" then
                equal(skill.reach, look.size, powerId .. id)
            elseif skill.shape ~= "self" then
                equal(skill.width, look.size, powerId .. id)
            end
        end
    end
end)
test("the server aims where the picture is drawn", function()
    local seed = 7
    local function roll(): number
        seed = (seed * 16807) % 2147483647
        return seed / 2147483647
    end
    for _ = 1, 200 do
        local targets, places = {}, {}
        for index = 1, 4 do
            local at = vector.create(roll() * 40 - 20, 0, roll() * 40 - 20)
            table.insert(targets, { id = tostring(index), position = at })
            table.insert(places, at)
        end
        equal(SkillAim.center(vector.zero, AHEAD, targets, 18), SkillLook.areaCenter(vector.zero, AHEAD, places, 18))
        local hops = SkillLook.chain(vector.zero, AHEAD, places, 18, 10)
        local reached = SkillAim.reached(Skills.get("Lightning", "Skill3"), vector.zero, AHEAD, nil, targets)
        equal(#reached, #hops)
        for index, hop in hops do
            equal(targets[tonumber(reached[index].id) :: number].position, hop)
        end
    end
end)

-- Using them
test("a closed skill is refused and costs nothing", function()
    local a = arena("Flame", 2)
    local result = a.use("Skill2")
    equal(result.ok, false)
    equal(result.reason, "Unavailable")
    equal(a.state().mana, 100)
    a.level = 3
    equal(a.use("Skill2").ok, true)
    equal(a.state().mana, 82)
    a.wait(0.5)
    equal(a.use("Skill2").reason, "Cooldown")
end)
test("Hearthstep hits along its line and the ground keeps burning", function()
    local a = arena("Flame", 3)
    local near, wide, late = a.enemy("near", 0, -6), a.enemy("wide", 6, -6), a.enemy("late", 0, -30)
    a.use("Skill2")
    a.wait(0.2)
    equal(a.lost(near), 0, "before the strike")
    a.wait(0.2)
    equal(a.lost(near), 14)
    late.position = vector.create(1, 0, -4)
    a.wait(3.2)
    equal(a.lost(near), 14 + 18)
    equal(a.lost(late), 18, "walked into the fire")
    equal(a.lost(wide), 0)
    a.wait(2)
    equal(a.lost(near), 32, "it goes out")
end)
test("Pyre Ring hits all around and staggers", function()
    local a = arena("Flame", 6)
    local front, back, far = a.enemy("front", 0, -8), a.enemy("back", 0, 10), a.enemy("far", 0, 14)
    a.use("Skill3")
    a.wait(0.6)
    equal(a.lost(front), 26)
    equal(a.lost(back), 26)
    equal(a.lost(far), 0)
    equal(table.concat(a.staggers, ","), "front 0.4,back 0.4")
end)
test("Ashen Verdict lands after a second where it was aimed, and burns", function()
    local a = arena("Flame", 10)
    local enemy, far = a.enemy("one", 0, -12), a.enemy("far", 0, -34)
    a.use("Ultimate")
    a.pose = { position = vector.create(40, 0, 0), facing = AHEAD }
    a.wait(0.9)
    equal(a.lost(enemy), 0)
    a.wait(0.2)
    equal(a.lost(enemy), 55)
    a.wait(4.2)
    equal(a.lost(enemy), 55 + 24)
    equal(a.lost(far), 0)
end)
test("a dodge during the windup calls the skill off", function()
    local a = arena("Flame", 10)
    local enemy = a.enemy("one", 0, -8)
    a.use("Ultimate")
    a.wait(0.5)
    equal(a.use("Dodge").ok, true)
    a.wait(2)
    equal(a.lost(enemy), 0)
end)
test("Volt Dash carries the player and hits what it crosses, once", function()
    local a = arena("Lightning", 1)
    local crossed, aside = a.enemy("one", 0, -9), a.enemy("two", 7, -9)
    equal(a.use("Skill1").ok, true)
    equal(a.dashes[1], 16)
    equal(a.state().hasIFrames, true)
    a.pose = { position = vector.create(0, 0, -16), facing = AHEAD }
    a.wait(0.5)
    equal(a.lost(crossed), 12)
    equal(a.lost(aside), 0)
    equal(a.state().hasIFrames, false)
    equal(a.use("Basic").ok, true)
end)
test("Static Needle reaches far and interrupts, Chain Flash jumps twice", function()
    local a = arena("Lightning", 6)
    local first = a.enemy("a", 0, -15)
    local second, third, fourth = a.enemy("b", 4, -15), a.enemy("c", -8, -15), a.enemy("d", 9, -17)
    a.use("Skill2")
    a.wait(0.5)
    equal(a.lost(first), 18)
    equal(a.staggers[1], "a 0.25")
    a.use("Skill3")
    a.wait(0.5)
    equal(a.lost(first), 38)
    equal(a.lost(second), 14)
    equal(a.lost(third), 10)
    equal(a.lost(fourth), 0)
end)
test("only an attack that a dodge or parry stopped is a deed", function()
    local a = arena("Flame", 5)
    a.enemy("one", 0, -5)
    a.use("Dodge")
    a.wait(0.1)
    a.service.ApplyIncomingDamage(a.player, 20, "one")
    a.wait(1.2)
    a.service.ApplyIncomingDamage(a.player, 20, "one")
    a.wait(0.5)
    a.use("Parry")
    a.wait(0.05)
    a.service.ApplyIncomingDamage(a.player, 20, "one")
    a.wait(0.5)
    equal(table.concat(a.deeds, " "), "Evaded Parried")
end)
test("being safe right after a hit is not a dodge", function()
    local a = arena("Flame", 5)
    a.enemy("one", 0, -5)
    a.enemy("two", 1, -5)
    a.service.ApplyIncomingDamage(a.player, 5, "one")
    a.wait(0.05)
    a.service.ApplyIncomingDamage(a.player, 5, "two")
    a.wait(0.5)
    equal(table.concat(a.deeds, " "), "")
end)
test("Lightning and Frost are earned: fifteen dodged and fifteen parried attacks, from level 5", function()
    local level, seen = 4, {}
    local ada, ben = { name = "Ada" }, { name = "Ben" }
    local power = StarterPower.new({
        level = function() return level end, isInRun = function() return false end, trials = Trials,
        onTrial = function(player: any, powerId: string, done: number) seen[player.name .. powerId] = done end,
    })
    equal(power.ChoosePower(ada, "Flame").ok, true)
    for _ = 1, 20 do power.Deed(ada, "Evaded") end
    equal(seen.AdaLightning, nil, "nothing counts before level 5")
    level = 5
    equal(power.ChoosePower(ada, "Lightning").reason, "Unavailable")
    for _ = 1, 14 do power.Deed(ada, "Evaded") end
    equal(power.ChoosePower(ada, "Lightning").reason, "Unavailable")
    power.Deed(ada, "Evaded")
    equal(power.ChoosePower(ada, "Lightning").ok, true)
    equal(power.ChoosePower(ada, "Frost").reason, "Unavailable", "each has its own")
    equal(power.ChoosePower(ada, "Flame").ok, true, "Flame needs nothing")
    for _ = 1, 40 do power.Deed(ada, "Parried") end
    equal(power.ChoosePower(ada, "Frost").ok, true)
    equal(seen.AdaLightning, 15)
    equal(seen.AdaFrost, 15, "it stops counting when it is earned")
    equal(power.ChoosePower(ben, "Frost").reason, "Unavailable", "nobody else earned it")
    power.CleanupPlayer(ada)
    equal(power.ChoosePower(ada, "Frost").reason, "Unavailable", "it lasts for the visit")
end)
test("Stormstride lets a player dodge again sooner, and only while it lasts", function()
    local a = arena("Lightning", 10)
    -- 1.10 s, and 0.77 s in the storm.
    a.use("Dodge")
    a.wait(0.9)
    equal(a.use("Dodge").reason, "Cooldown")
    a.wait(0.3)
    a.use("Ultimate")
    a.wait(0.5)
    equal(a.use("Dodge").ok, true)
    a.wait(0.7)
    equal(a.use("Dodge").reason, "Cooldown")
    a.wait(0.1)
    equal(a.use("Dodge").ok, true)
    a.wait(4)
    a.use("Dodge")
    a.wait(0.9)
    equal(a.use("Dodge").reason, "Cooldown", "over")
end)
test("Stormstride gives speed and stronger strikes for four seconds", function()
    local a = arena("Lightning", 10)
    local enemy = a.enemy("one", 0, -5)
    a.use("Ultimate")
    a.wait(0.5)
    equal(a.speed, 1.35)
    a.use("Basic")
    a.wait(0.3)
    equal(a.lost(enemy), 16)
    a.wait(4)
    equal(a.speed, 1)
    a.use("Basic")
    a.wait(0.3)
    equal(a.lost(enemy), 26)
end)
test("five Chill freeze an enemy and start over", function()
    local a = arena("Frost", 10)
    local enemy = a.enemy("one", 0, -10)
    a.use("Skill1")
    a.wait(0.4)
    equal(a.lost(enemy), 16)
    equal(#a.staggers, 0)
    a.use("Ultimate")
    a.wait(0.7)
    equal(a.lost(enemy), 46)
    equal(a.staggers[1], "one 1.25", "Stillheart freezes longer")
    a.wait(3.5)
    a.use("Skill1")
    a.wait(0.4)
    equal(#a.staggers, 1)
end)
test("each sword hit of Frost adds one Chill, and every Chill slows by 6 percent", function()
    local a = arena("Frost", 1)
    a.enemy("one", 0, -5)
    local function strike(times: number)
        for _ = 1, times do
            a.use("Basic")
            a.wait(0.45)
        end
    end
    strike(5)
    equal(table.concat(a.slows, ", "), "one 0.94 4.0, one 0.88 4.0, one 0.82 4.0, one 0.76 4.0, one 1.00 0.0")
    equal(table.concat(a.staggers, ", "), "one 1", "the fifth freezes, and then the Chill is gone")
    strike(4)
    equal(#a.staggers, 1, "four more are not enough")
    strike(1)
    equal(#a.staggers, 2)
end)
test("every slow says whose it is, so that teammates keep their own", function()
    local a = arena("Frost", 1)
    a.enemy("one", 0, -5)
    local ben = { name = "Ben" }
    a.service.SpawnPlayer(ben)
    a.service.BindEncounter(ben, "two")
    local whose: { [any]: any } = {}
    for _, player in { a.player, ben, a.player, ben, a.player, a.player, a.player } do
        local before = #a.slowedBy
        a.service.HandleAction(player, { actionId = "Basic", aim = AHEAD, released = false })
        a.wait(0.45)
        equal(#a.slowedBy, before + 1)
        local by = a.slowedBy[#a.slowedBy]
        whose[player] = whose[player] or by
        equal(by ~= nil and by == whose[player], true, `always the same for {player.name}`)
    end
    equal(whose[a.player] ~= whose[ben], true, "not the same for both")
    equal(a.slows[#a.slows], "one 1.00 0.0", "also the end of it")
end)
test("a boss's deep slow is somebody's too", function()
    local a = arena("Frost", 1)
    a.enemy("one", 0, -5).isBoss = true
    for _ = 1, 5 do
        a.use("Basic")
        a.wait(0.45)
    end
    equal(a.slows[6], "one 0.60 1.0")
    equal(a.slowedBy[6] ~= nil and a.slowedBy[6] == a.slowedBy[5], true)
end)
test("the swords of Flame and Lightning do not chill", function()
    for _, powerId in { "Flame", "Lightning" } do
        local a = arena(powerId, 1)
        a.enemy("one", 0, -5)
        a.use("Basic")
        a.wait(0.45)
        equal(#a.slows, 0, powerId)
    end
end)
test("a boss never freezes: five Chill slow it for a second and leave two", function()
    local a = arena("Frost", 1)
    local boss = a.enemy("one", 0, -5)
    boss.isBoss = true
    for _ = 1, 6 do
        a.use("Basic")
        a.wait(0.45)
    end
    equal(#a.staggers, 0)
    equal(a.slows[5], "one 0.88 4.0", "two are left")
    equal(a.slows[6], "one 0.60 1.0", "the deep slow")
    equal(a.slows[7], "one 0.82 4.0", "the next hit is the third")
end)
test("Chill fades after four seconds", function()
    local a = arena("Frost", 10)
    a.enemy("one", 0, -10)
    a.use("Skill1")
    a.wait(4.5)
    a.use("Ultimate")
    a.wait(0.7)
    equal(#a.staggers, 0)
end)
test("Rime Field hurts and chills whoever stands in it", function()
    local a = arena("Frost", 3)
    local inside, outside = a.enemy("in", 0, -10), a.enemy("out", 40, 0)
    a.use("Skill2")
    a.wait(4.6)
    equal(a.lost(inside), 24)
    equal(a.lost(outside), 0)
    equal(table.concat(a.slows, ", "), "in 0.94 4.0, in 0.88 4.0, in 0.82 4.0, in 0.76 4.0", "one Chill with every tick")
end)
test("Iceguard halves one hit and chills the attacker, within four seconds", function()
    local a = arena("Frost", 6)
    a.enemy("one", 0, -5)
    a.use("Skill3")
    a.wait(0.5)
    local function hit()
        a.service.ApplyIncomingDamage(a.player, 20, "one")
        a.wait(0.5)
    end
    equal(table.concat(a.state().activeStatuses, ","), "Iceguard")
    hit()
    equal(a.state().health, 90)
    equal(table.concat(a.slows, ", "), "one 0.88 4.0", "two Chill")
    equal(#a.state().activeStatuses, 0)
    hit()
    equal(a.state().health, 70)
    equal(#a.slows, 1)
    a.wait(12)
    equal(a.use("Skill3").ok, true)
    a.wait(4.5)
    hit()
    equal(a.state().health, 50, "too late")
end)
test("the end of a fight takes fields, storm and ward away", function()
    local a = arena("Lightning", 10)
    a.enemy("one", 0, -5)
    a.use("Ultimate")
    a.wait(0.5)
    a.service.UnbindEncounter(a.player, "one")
    a.wait(0.1)
    equal(a.speed, 1)
end)

-- Changing the power
test("the first power is Flame, and from level 5 it can be changed in the Sanctuary", function()
    local ada: any, level, running = {}, 1, false
    local power = StarterPower.new({
        level = function() return level end,
        isInRun = function() return running end, trials = Trials,
    })
    equal(power.ChoosePower(ada, "Frost").reason, "Unavailable")
    equal(power.ChoosePower(ada, "Flame").ok, true)
    equal(power.ChoosePower(ada, "Frost").reason, "Unavailable")
    equal(power.ChoosePower(ada, "Flame").reason, "Conflict")
    level = Skills.changeLevel - 1
    equal(power.ChoosePower(ada, "Frost").reason, "Unavailable")
    level = Skills.changeLevel
    for _ = 1, Trials.Frost.count do power.Deed(ada, "Parried") end
    equal(power.ChoosePower(ada, "Frost").ok, true)
    equal(power.GetPower(ada), "Frost")
    running = true
    equal(power.ChoosePower(ada, "Lightning").reason, "WrongPhase")
    equal(power.GetPower(ada), "Frost")
    equal(power.ChoosePower(ada, "Shadow").reason, "Invalid")
end)
test("without the play copy's rules there is Flame, once", function()
    local ada: any = {}
    local power = StarterPower.new()
    for _, id in { "Lightning", "Frost" } do
        local result = power.ChoosePower(ada, id)
        equal(result.ok, false, id)
        equal(result.reason, "Unavailable", id)
    end
    equal(power.GetPower(ada), nil)
    equal(power.ChoosePower(ada, "Flame").ok, true)
    equal(power.ChoosePower(ada, "Flame").reason, "Conflict")
    power.Deed(ada, "Evaded")
    power.CleanupPlayer(ada)
    equal(power.GetPower(ada), nil, "gone with the player")
end)

if #failures > 0 then
    error(`{#failures} of {count} skill tests failed:\n{table.concat(failures, "\n")}`, 0)
end
print("Skill tests passed: " .. count)
