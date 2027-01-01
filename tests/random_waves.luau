--!strict
-- random_server.luau for Limitless: up to four players on one server start alone or as a team, fight, fall, get up, leave, come
-- back and use the shop of a break, all at random. The real LimitlessService, combat, enemies, Gold and shop. No Roblox.
-- After every step: who fights has a fight and who does not has none, enemies are only there for somebody who stands, a wave pays
-- once, whoever just got up cannot be hurt, and no run stands still.
-- Run: luau tests/random_waves.luau   (more: -a 200)
local ActionRequest = require("../src/server/Combat/ActionRequest") :: any
local CombatService = require("../src/server/Combat/CombatService") :: any
local DataService = require("../src/server/Data/DataService") :: any
local EconomyService = require("../src/server/Economy/EconomyService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local Gear = require("../src/shared/Gear") :: any
local GearService = require("../src/server/Progression/GearService") :: any
local LimitlessService = require("../src/server/Limitless/LimitlessService") :: any
local Skills = require("../src/shared/Skills") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local UIState = require("../src/client/UI/Slice0UIState") :: any

local STEP, SECONDS = 1 / 20, 300
local GAMES = tonumber((...)) or 12
local HOLDERS = { "ada", "bo", "cy", "di" }
local MODES = { "Limitless", "LimitlessDuo", "LimitlessDuo", "LimitlessTrio", "LimitlessSquad", "LimitlessSquad", "Cancel" }
-- An arena without a wave: a break, an open shop, somebody who loads, and a little more.
local LONGEST_BREAK = LimitlessService.BREAK_SECONDS + LimitlessService.SHOP_SECONDS + 20

local function dice(seed: number): (number, number) -> number
    local state = seed * 7919 % 2147483646 + 1
    return function(low: number, high: number): number
        state = state * 48271 % 2147483647
        return low + (high - low) * state / 2147483647
    end
end

local seen: { [string]: number } = {}
local function note(what: string)
    seen[what] = (seen[what] or 0) + 1
end

local function play(seed: number): (any, any)
    local random = dice(seed)
    local function chance(share: number): boolean
        return random(0, 1) < share
    end
    local function pick(list: { any }): any
        return list[math.min(math.floor(random(0, 1) * #list) + 1, #list)]
    end
    local now = 1000
    local store = DataService.new()
    local economy = EconomyService.new(store.applyGrant)
    local gold: { [number]: number }, paid: { [string]: boolean } = {}, {}
    local arenas: { [string]: boolean }, fights: { [string]: boolean }, away: { [string]: boolean } = {}, {}, {}
    -- Everybody who ever came. Weak: whoever is in it after a clean-up is still held by the server.
    local everybody: { [any]: string } = setmetatable({}, { __mode = "k" }) :: any
    local bodies: { [string]: vector }, poses: { [any]: any }, online: { [string]: any } = {}, {}, {}
    local shown: { [any]: any }, status: { [any]: any }, waits: { [any]: any } = {}, {}, {}
    local safeUntil: { [any]: number } = {}
    local offers, hurts, might = chance(0.6), random(0, 1), random(4, 30)
    local problem = ""
    local function wrong(text: string)
        if problem == "" then
            problem = string.format("game %d at %.2f s: %s", seed, now - 1000, text)
        end
    end

    local combat, enemies, limitless, gear
    enemies = EnemyService.new(setmetatable({
        now = function() return now end,
        getSpawnPoints = function()
            local points = {}
            for index = 1, 8 do
                points[index] = vector.create(math.cos(index * math.pi / 4), 0, math.sin(index * math.pi / 4)) * 24
            end
            return points
        end,
        getPose = function(id: string)
            return if bodies[id] then { position = bodies[id], facing = vector.create(0, 0, 1) } else nil
        end,
        isPathClear = function() return true end, isSightClear = function() return true end, hasFloor = function() return true end,
        hasRoom = function() return true end,
        chase = function(id: string, goal: vector, speed: number)
            local way = goal - bodies[id]
            local far = vector.magnitude(way)
            bodies[id] += if far > 0.1 then way * math.min(speed * STEP / far, 1) else vector.zero
        end,
        warp = function(id: string, at: vector) bodies[id] = at end,
        spawnBody = function(id: string, _kind: string, at: vector) bodies[id] = at end,
        removeBody = function(id: string) bodies[id] = nil end,
    }, { __index = function() return function() end end }), {
        getTargetPosition = function(id: string)
            local prey = limitless.GetPrey(id, combat.IsFighting)
            local pose = if prey then poses[prey] else nil
            return if pose then pose.position else nil
        end,
        hasTargetActed = function() return true end,
        getPeople = function(id: string)
            local people = {}
            local prey = limitless.GetPrey(id, combat.IsFighting)
            for _, player in limitless.GetStanding(id) do
                if poses[player] and combat.IsFighting(player) then
                    table.insert(people, { who = player, position = poses[player].position, isPrey = player == prey })
                end
            end
            return people
        end,
        hitTarget = function(id: string, amount: number, source: string, canParry: boolean, who: any)
            local player = who or limitless.GetPrey(id, combat.IsFighting)
            if not player or not chance(hurts) then
                return
            end
            combat.ApplyIncomingDamage(player, amount, source, canParry)
        end,
        onTell = function() end,
        onCleared = function(id: string) limitless.OnEncounterCleared(id) end,
    })
    local function levelOf(player: any): number
        return player.level
    end
    gear = GearService.new({
        catalog = Gear, getProfile = store.service.GetProfile, applyGrant = store.applyGrant,
        isShopOpen = function(player: any) return limitless.IsShopOpen(player) end,
        getFloor = function(player: any) return limitless.FloorOf(player) end,
    })
    combat = CombatService.new({
        now = function() return now end,
        getPose = function(player: any) return poses[player] end,
        getPing = function() return random(0, 0.2) end,
        dash = function(player: any, way: vector, distance: number)
            local pose = poses[player]
            if pose then
                poses[player] = { position = pose.position + way * distance, facing = pose.facing }
            end
        end,
        setMoveMultiplier = function() end,
        spawnCharacter = function(player: any)
            poses[player], player.place, player.bodyAt = nil, "home", now + (if chance(0.03) then random(9, 12) else random(0, 1.5))
        end,
        getLevel = levelOf, getBoost = function(player: any) return gear.GetBoost(player) end,
        getSkills = function(player: any)
            local loadout = limitless.LoadoutOf(player)
            return if loadout then Skills.first(loadout.power, loadout.skills) else Skills.open(player.power, levelOf(player))
        end,
        onDeed = function() end,
    }, {
        getTargets = enemies.Enemies.getTargets, stagger = enemies.Enemies.stagger, slow = enemies.Enemies.slow,
        -- Strong enough to get somewhere.
        damage = function(id: string, amount: number, from: vector?) return enemies.Enemies.damage(id, amount * might, from) end,
    }, function(player: any, id: string) limitless.OnPlayerDefeated(player, id) end)

    local runIds = 0
    limitless = LimitlessService.new({
        now = function() return now end,
        newRunId = function()
            runIds += 1
            return "run" .. runIds
        end,
        newSeed = function() return math.floor(random(1, 1e6)) end,
        openArena = function(id: string)
            if arenas[id] then
                wrong(`arena {id} is open already`)
            end
            arenas[id] = true
        end,
        expect = function(id: string)
            if not arenas[id] then
                wrong(`foes for {id}, which is closed`)
            end
        end,
        hasBody = function(player: any) return poses[player] ~= nil end,
        enterArena = function(player: any, id: string): boolean
            if not arenas[id] then
                wrong(`{player.name} enters {id}, which is closed`)
            end
            if not poses[player] then
                return false
            end
            poses[player] = { position = vector.create(0, 0, 10), facing = vector.create(0, 0, -1) }
            player.place = id
            return true
        end,
        closeArena = function(id: string)
            if not arenas[id] then
                wrong(`{id} is closed twice`)
            end
            arenas[id] = nil
        end,
    }, {
        combat = combat, join = combat.JoinEncounter, setStrength = enemies.SetStrength,
        onWaiting = function(player: any, waiting: any) waits[player] = waiting end,
        spawn = function(id: string, floor: number, number: number, options: any)
            if chance(0.004) then
                note("no enemies")
                return { ok = false, reason = "Unavailable" }
            end
            local result = enemies.SpawnEncounter(id, floor, number, options)
            fights[id] = result.ok or nil
            return result
        end,
        clear = function(id: string)
            fights[id], away[id] = nil, nil
            enemies.ClearEncounter(id)
        end,
        withdraw = function(id: string)
            away[id] = true
            enemies.Withdraw(id)
        end,
        giveBack = function(id: string)
            if not away[id] then
                wrong(`{id} comes back and was never away`)
            end
            away[id] = nil
            enemies.Return(id)
        end,
        countAlive = enemies.GetAliveCount, getSnapshots = enemies.GetSnapshots, getLevel = levelOf,
        onRunChanged = function(player: any, snapshot: any)
            if not UIState.isRunSnapshot(snapshot) then
                wrong(`the HUD refuses {snapshot.phase}`)
            end
            local before = shown[player]
            if before and before.runId == snapshot.runId and snapshot.revision < before.revision then
                wrong(`revision {snapshot.revision} after {before.revision}`)
            end
            shown[player] = snapshot
        end,
        powers = Skills.powers, onPower = function() note("power") end,
        onStatus = function(player: any, now_: any) status[player] = now_ end,
        offersRevive = function(player: any) return offers and player.pays end,
        onChanged = function(player: any, state: string)
            note(state)
            if state == "Fighting" and player.revived then
                -- As ReviveWiring, but it asks before the player stands.
                player.revived = false
            end
        end,
        pay = function(player: any, id: string, amount: number)
            local key = `{player.UserId} {id}`
            if paid[key] then
                wrong(`{key} is paid twice`)
            end
            paid[key] = true
            gold[player.UserId] = (gold[player.UserId] or 0) + amount
            if not economy.GrantGold(player, amount, id).ok then
                wrong(`{key} is refused`)
            end
            note("wave paid")
        end,
        onReturned = function(player: any, summary: any)
            if summary.seconds < 0 or summary.kills < 0 or summary.seconds > now - 1000 then
                wrong(`a result of {summary.seconds} s and {summary.kills} kills`)
            end
            note("home")
            shown[player], status[player], player.revived = nil, nil, nil
        end,
    })

    local function leave(player: any)
        local first = chance(0.5)
        if first then
            combat.CleanupPlayer(player)
        end
        limitless.HandlePlayerLeaving(player)
        if not first then
            combat.CleanupPlayer(player)
        end
        if limitless.IsInRun(player) or combat.GetCombatState(player) then
            wrong(`{player.name} left and is still known`)
        end
        shown[player], status[player], waits[player] = nil, nil, nil
    end
    local function join(name: string)
        local player: any = {
            name = name, UserId = table.find(HOLDERS, name), level = math.floor(random(1, 101)), pays = chance(0.7),
            power = if chance(0.7) then pick({ "Flame", "Lightning", "Frost" }) else nil,
        }
        online[name], everybody[player] = player, `{name} of {math.floor(now - 1000)} s`
        combat.SpawnPlayer(player)
    end
    for _, name in HOLDERS do
        join(name)
    end

    local goods: { string } = {}
    for _, list in { Gear.chests, Gear.swords } do
        for _, offer in list do
            table.insert(goods, offer.id)
        end
    end
    local function buy(player: any)
        local before = store.service.GetProfile(player).gold
        local wasOpen = limitless.IsShopOpen(player)
        if gear.Buy(player, pick(goods)).ok then
            note("bought")
            gold[player.UserId] -= before - store.service.GetProfile(player).gold
            if not wasOpen then
                wrong(`{player.name} bought in the middle of a wave`)
            end
        end
    end
    local actions = { "Basic", "Basic", "Basic", "Dodge", "Parry", "Block", "Skill1", "Skill2", "Skill3", "Ultimate" }
    local function one(player: any)
        if player.bodyAt and now >= player.bodyAt then
            player.bodyAt = nil
            poses[player] = { position = vector.create(0, 0, 200), facing = vector.create(0, 0, -1) }
        end
        local fighting = combat.IsFighting(player)
        local snapshot = shown[player]
        local aim = vector.create(0, 0, -1)
        if fighting and poses[player] and snapshot then
            for _, target in enemies.Enemies.getTargets(snapshot.encounterId) do
                local way = target.position - poses[player].position
                local far = vector.magnitude(way)
                aim = vector.normalize(vector.create(way.x, 0, way.z + 1e-6))
                poses[player] = { position = poses[player].position + (if far > 5 then aim * 0.8 else vector.zero), facing = aim }
                break
            end
        end
        if poses[player] and chance(if fighting then 0.35 else 0.02) then
            local parsed = ActionRequest.parse({ actionId = pick(actions), aim = aim }, poses[player].facing)
            if parsed.ok then
                combat.HandleAction(player, parsed.request)
            end
        end
        if chance(if limitless.IsInRun(player) then 0.002 else 0.05) then
            if limitless.BeginRun(player, pick(MODES)).ok then
                note("began")
            end
        end
        if chance(0.02) then
            -- As ReviveWiring: the protection is asked for first and starts in the fight.
            local state = limitless.StateOf(player)
            if limitless.Revive(player).ok then
                note("revived")
                player.revived = true
                combat.Protect(player, TowerTuning.safeSeconds)
                if state ~= "Down" then
                    wrong(`{player.name} got up from {state}`)
                end
            end
        end
        if chance(0.03) then
            local before = limitless.LoadoutOf(player)
            local choice: any = pick({ "Flame", "Lightning", "Frost", "Shadow", 5 })
            if limitless.ChoosePower(player, choice).ok then
                note("picked")
                if not before or before.power or type(choice) ~= "string" or choice == "Shadow" then
                    wrong(`{player.name} picked {choice} with {before and before.power}`)
                end
            end
        end
        if chance(0.01) then
            limitless.HoldRevive(player)
        end
        if chance(0.05) then
            limitless.Browse(player, chance(0.5))
        end
        if chance(0.05) then
            buy(player)
        end
        if snapshot and chance(if limitless.IsShopOpen(player) then 0.02 else 0.002) then
            if limitless.SkipReturn(player, snapshot.runId).ok then
                note("skipped")
            end
        end
        if chance(0.005) then
            limitless.Publish(player)
        end
        if poses[player] and chance(if fighting then 0.0006 else 0.0002) then
            note("fell out of the world")
            poses[player] = nil
            combat.HandleCharacterLost(player)
        elseif chance(0.0006) then
            note("left")
            online[player.name], poses[player] = nil, nil
            leave(player)
        end
    end

    local picked: { [any]: { run: string, power: string?, skills: number } } = {}
    local since: { [string]: { key: string, at: number } } = {}
    -- Seconds that `what` has been the same.
    local function age(what: string, key: string): number
        local known = since[what]
        if not known or known.key ~= key then
            since[what] = { key = key, at = now }
            return 0
        end
        return now - known.at
    end
    local function check()
        local standing: { [string]: number }, inside: { [string]: number }, arriving: { [string]: number } = {}, {}, {}
        for name, player in online do
            local state = combat.GetCombatState(player)
            if not (state.health >= 0 and state.health <= state.maxHealth) or not (state.mana >= 0 and state.mana <= state.maxMana + 1e-6) then
                wrong(`{name} has {state.health} health and {state.mana} mana`)
            end
            local inRun, snapshot = limitless.IsInRun(player), shown[player]
            if inRun ~= (snapshot ~= nil) then
                wrong(`{name}: in a run {inRun}, but the screen says {snapshot and snapshot.phase}`)
            elseif inRun and waits[player] then
                wrong(`{name} waits for a team in a run`)
            elseif not inRun and (status[player] or combat.IsFighting(player)) then
                wrong(`{name} is at home and still counts or fights`)
            end
            -- The power of a run stays, its attacks only get more, and the arena is empty until everybody has one.
            local loadout, last = limitless.LoadoutOf(player), picked[player]
            if inRun ~= (loadout ~= nil) then
                wrong(`{name}: in a run {inRun}, with a power for it: {loadout ~= nil}`)
            elseif loadout and snapshot then
                if last and last.run == snapshot.runId and ((last.power and last.power ~= loadout.power) or loadout.skills < last.skills) then
                    wrong(`{name} had {last.power} with {last.skills} and has {loadout.power} with {loadout.skills}`)
                elseif (loadout.power == nil) ~= (loadout.skills == 0) or loadout.skills > 4 then
                    wrong(`{name} has {loadout.skills} attacks of {loadout.power}`)
                elseif not loadout.power and #snapshot.enemies > 0 then
                    wrong(`{name} is in a fight without a power`)
                end
                if loadout.skills == 4 then
                    note("all attacks")
                end
                picked[player] = { run = snapshot.runId, power = loadout.power, skills = loadout.skills }
            end
            if snapshot then
                local id, where = snapshot.encounterId, limitless.StateOf(player)
                inside[id] = (inside[id] or 0) + 1
                standing[id] = (standing[id] or 0) + (if where == "Fighting" and snapshot.phase ~= "Defeat" then 1 else 0)
                arriving[id] = (arriving[id] or 0) + (if where == "Arriving" then 1 else 0)
                local isUp = snapshot.phase ~= "Defeat"
                if isUp ~= combat.IsFighting(player) then
                    wrong(`{name} fights: {combat.IsFighting(player)}, the screen says {snapshot.phase}, state {where}`)
                elseif isUp and not status[player] then
                    wrong(`{name} fights without a wave on the screen`)
                elseif isUp and player.place ~= id then
                    wrong(`{name} fights from {player.place}`)
                end
                if where == "Arriving" and age(name .. " arrives", tostring(player)) > 10.2 then
                    wrong(`{name} arrives for ever`)
                elseif where ~= "Arriving" then
                    since[name .. " arrives"] = nil
                end
            end
        end
        for id in inside do
            if not arenas[id] then
                wrong(`{id} has no arena`)
            end
        end
        for id in arenas do
            if not inside[id] then
                wrong(`arena {id} is left over`)
                continue
            end
            local parts, key = 0, ""
            for fight in fights do
                if string.sub(fight, 1, #id + 1) == id .. "#" then
                    parts += 1
                    if (standing[id] == 0) ~= (away[fight] == true) then
                        wrong(`{fight} is {if away[fight] then "away" else "there"} and {standing[id]} stand`)
                    elseif standing[id] > 0 and enemies.GetAliveCount(fight) == 0 and age(fight .. " empty", "yes") > 12 then
                        wrong(`{fight} has nobody left and does not end`)
                    end
                    if enemies.GetAliveCount(fight) > 0 then
                        since[fight .. " empty"] = nil
                    end
                    if standing[id] > 0 and not limitless.GetPrey(fight) then
                        wrong(`{fight} is after nobody`)
                    end
                end
            end
            -- An empty arena, or one where all lie, goes on by itself.
            key = `{parts} {standing[id]} {arriving[id]}`
            if (parts == 0 or standing[id] == 0) and age(id, key) > (if standing[id] == 0 then TowerTuning.holdSeconds + 5 else LONGEST_BREAK) then
                if standing[id] == 0 or inside[id] > 1 then
                    wrong(`{id} stands still: {key}`)
                end
            elseif parts > 0 and standing[id] > 0 then
                since[id] = nil
            end
        end
        for fight in fights do
            if not arenas[(string.gsub(fight, "#%d+$", ""))] then
                wrong(`fight {fight} is left over`)
            end
        end
        for userId, amount in gold do
            local has = store.service.GetProfile({ UserId = userId }).gold
            if has ~= amount or has < 0 then
                wrong(`player {userId} has {has} Gold, not {amount}`)
            end
        end
    end

    while now - 1000 < SECONDS and problem == "" do
        now += STEP
        local ran, err = xpcall(function()
            for _, name in HOLDERS do
                local player = online[name]
                if player then
                    one(player)
                elseif chance(0.02) then
                    join(name)
                end
            end
            local health: { [any]: number } = {}
            for _, player in online do
                health[player] = combat.GetCombatState(player).health
            end
            enemies.Step()
            combat.Step()
            for _, player in online do
                -- A hit lands a moment after the blow.
                if combat.GetCombatState(player).health < health[player] then
                    note("hurt")
                    if now < (safeUntil[player] or 0) then
                        wrong(`{player.name} is hurt {safeUntil[player] - now} s too early`)
                    end
                end
            end
            limitless.Step()
            for _, player in online do
                -- The protection counts from the moment the player stands.
                if player.revived == false then
                    player.revived, safeUntil[player] = nil, now + TowerTuning.safeSeconds - STEP * 2
                end
            end
            check()
            return nil
        end, function(message: any) return tostring(message) .. "\n" .. debug.traceback() end)
        if not ran then
            wrong(err :: any)
        end
    end
    for name, player in table.clone(online) do
        leave(player)
        online[name] = nil
    end
    limitless.Step()
    if problem == "" and (next(arenas) or next(fights) or next(bodies)) then
        wrong("something is left behind")
    end
    if problem ~= "" then
        error(problem, 0)
    end
    -- This file's own notes about them.
    for _, own in { poses, shown, status, waits, safeUntil } :: { any } do
        table.clear(own)
    end
    return everybody, { limitless, combat, enemies, gear, economy, store }
end

-- The test runner has it, Roblox does not.
local collect = (getfenv() :: any).collectgarbage
local failures: { string } = {}
for seed = 1, GAMES do
    local ok, err, server: any = pcall(play, seed)
    if not ok then
        table.insert(failures, tostring(err))
    else
        -- Looked at from here, where nothing of the game itself is left but the services.
        collect("collect")
        local _, held = next(err :: any)
        if held and server then
            table.insert(failures, `game {seed}: everybody left, and the server still holds {held}`)
        end
    end
end
if #failures > 0 then
    error(`{#failures} of {GAMES} random Limitless games went wrong:\n{table.concat(failures, "\n", 1, math.min(#failures, 12))}`, 0)
end
if (...) then
    for what, times in seen do
        print(what, times)
    end
end
for _, what in { "began", "hurt", "Down", "Fighting", "revived", "wave paid", "skipped", "home", "left", "fell out of the world" } do
    assert(seen[what], `nobody ever: {what}`)
end
print(`Random Limitless games passed: {GAMES}`)
