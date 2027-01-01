--!strict
-- Every second game has teams and free revives, and every fourth has nothing but boss floors. Three players on one server who do random things: start runs, press every key, walk, die, fall out of the world, shop, skip,
-- leave and come back. Payments fail now and then. Everything here is the real server code but the enemies' heads and the world:
-- combat, tower, Gold, XP, shop and powers. No Roblox instances.
-- After every step the books are checked: health and mana in range, every won floor paid once, no Gold from nowhere, no arena
-- or fight without a run, and no run that never ends.
-- Run: luau tests/random_server.luau   (more: -a 200)
local ActionRequest = require("../src/server/Combat/ActionRequest") :: any
local CombatService = require("../src/server/Combat/CombatService") :: any
local DataService = require("../src/server/Data/DataService") :: any
local EconomyService = require("../src/server/Economy/EconomyService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local Gear = require("../src/shared/Gear") :: any
local GearService = require("../src/server/Progression/GearService") :: any
local ProgressionService = require("../src/server/Progression/ProgressionService") :: any
local Skills = require("../src/shared/Skills") :: any
local StarterPower = require("../src/server/Powers/StarterPower") :: any
local TowerService = require("../src/server/Tower/TowerService") :: any
local UIState = require("../src/client/UI/Slice0UIState") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local Trials = require("../src/shared/Trials") :: any

local STEP, SECONDS, TOP = 1 / 20, 240, 100
local GAMES = tonumber((...)) or 12
local BOSS_FLOORS = { 5, 25, 50, 75, 100 }
local HOLDERS = { "ada", "bo", "cy" }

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
    local economy, progression = EconomyService.new(store.applyGrant), ProgressionService.new(store.applyGrant)
    -- What the books have to say, by UserId. Kept apart from the code under test.
    local earned: { [number]: number }, spent: { [number]: number } = {}, {}
    local owed: { [string]: any }, paid: { [string]: boolean } = {}, {}
    local arenas: { [string]: boolean }, fights: { [string]: boolean } = {}, {}
    local poses: { [any]: any }, online: { [string]: any } = {}, {}
    local revisions: { [any]: number } = {}
    local shown: { [any]: any } = {}
    -- Everybody who ever came. Weak: whoever is still in it after a clean-up is held by the server.
    local everybody: { [any]: string } = setmetatable({}, { __mode = "k" }) :: any
    local problem = ""
    local function wrong(text: string)
        if problem == "" then
            problem = string.format("game %d at %.2f s: %s", seed, now - 1000, text)
        end
    end

    local combat, tower, gear, power, enemies
    local withTeams = seed % 2 == 0
    -- Every second game with teams has nothing but boss floors.
    local withBosses = seed % 4 == 0
    local function floorOf(floor: number): number
        return if withBosses then BOSS_FLOORS[(floor - 1 + seed // 4) % #BOSS_FLOORS + 1] else floor
    end
    -- Who an encounter is after, and the room that it is a part of.
    local function preyOf(id: string): any
        return if withTeams then tower.GetPrey(id, combat.IsFighting) else combat.GetEncounterPlayer(id)
    end
    local function roomOf(id: string): string
        return (string.gsub(id, "#%d+$", ""))
    end
    -- What a boss has left for each player who stands, as this test counts it: only hits may change it.
    local books: { [string]: { each: number, left: number, slack: number, standing: number } } = {}
    local function bossesIn(room: string): { any }
        local list = {}
        for _, enemy in enemies.GetSnapshots(room) do
            if enemy.isBoss then
                table.insert(list, enemy)
            end
        end
        return list
    end
    local function bookBosses()
        for id in fights do
            local standing = #tower.GetStanding(id)
            if withBosses and roomOf(id) == id and standing > 0 then
                for _, boss in bossesIn(id) do
                    local book = books[boss.enemyId]
                    -- A boss gets a new id when everybody was down and somebody gets up.
                    for other, old in books do
                        if not book and string.find(other, id, 1, true) == 1 then
                            book = old
                            books[other] = nil
                            note("boss came back")
                        end
                    end
                    book = book or { each = boss.maxHealth / standing, left = boss.maxHealth / standing, slack = 0.5, standing = standing }
                    books[boss.enemyId] = book
                    if standing ~= book.standing then
                        note(if standing > book.standing then "boss grew" else "boss shrank")
                        -- One rounding each time.
                        book.standing, book.slack = standing, book.slack + 0.5
                    end
                    if math.abs(boss.maxHealth - book.each * standing) > 0.5 * standing + 0.5 then
                        wrong(`the boss of {id} has {boss.maxHealth} for {standing}, not {book.each} for each`)
                    elseif math.abs(boss.health / standing - book.left) > book.slack and boss.health > 1 then
                        wrong(`the boss of {id} has {boss.health} for {standing}, not {book.left} for each`)
                    end
                end
            end
        end
    end
    local bodies: { [string]: vector } = {}
    enemies = EnemyService.new({
        now = function() return now end,
        getPose = function(id: string)
            return if bodies[id] then { position = bodies[id], facing = vector.create(0, 0, 1) } else nil
        end,
        getSpawnPoints = function()
            local points = {}
            for index = 1, 8 do
                points[index] = vector.create(index * 6 - 27, 3, -16)
            end
            return points
        end,
        isPathClear = function() return true end, isSightClear = function() return true end, hasFloor = function() return true end,
        hasRoom = function() return true end,
        chase = function(id: string, goal: vector, speed: number)
            local way = goal - bodies[id]
            local far = vector.magnitude(way)
            bodies[id] += if far > 0.1 then way * math.min(speed * STEP / far, 1) else vector.zero
        end,
        halt = function() end, face = function() end, lunge = function() end, pose = function() end, ring = function() end, moveRing = function() end,
        scar = function() end, bolt = function() end, drop = function() end, shades = function() end, order = function() end, aura = function() end,
        burst = function() end, mark = function() end,
        warp = function(id: string, at: vector) bodies[id] = at end,
        spawnBody = function(id: string, _kind: string, at: vector) bodies[id] = at end,
        removeBody = function(id: string) bodies[id] = nil end,
    }, {
        getTargetPosition = function(id: string)
            local player = preyOf(id)
            local pose = if player then poses[player] else nil
            return if pose then pose.position else nil
        end,
        hasTargetActed = function(id: string) return combat.HasActed(roomOf(id)) end,
        getPeople = if withTeams then function(id: string)
            local people = {}
            for _, player in tower.GetStanding(id) do
                if poses[player] and combat.IsFighting(player) then
                    table.insert(people, { who = player, position = poses[player].position, isPrey = player == preyOf(id) })
                end
            end
            return people
        end else nil,
        hitTarget = function(id: string, amount: number, source: string, canParry: boolean, who: any)
            local player = who or preyOf(id)
            if player then
                combat.ApplyIncomingDamage(player, amount, source, canParry)
            end
        end,
        onTell = function() end,
        onCleared = function(id: string) tower.OnEncounterCleared(id) end,
    })
    local function levelOf(player: any): number
        return store.service.GetProfile(player).level
    end
    gear = GearService.new({
        catalog = Gear, getProfile = store.service.GetProfile, applyGrant = store.applyGrant,
        isShopOpen = function(player: any) return tower.IsShopOpen(player) end,
        getFloor = function(player: any) return tower.FloorOf(player) end,
    })
    power = StarterPower.new({ level = levelOf, isInRun = function(player: any) return tower.IsInRun(player) end, trials = Trials, onTrial = function() end })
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
        setMoveMultiplier = function(player: any, share: number)
            if not (share >= 0 and share <= 3) then
                wrong(`{player.name} walks at {share}`)
            end
        end,
        -- The body comes a moment later, as in the game.
        spawnCharacter = function(player: any) poses[player], player.place, player.bodyAt = nil, "home", now + random(0, 0.6) end,
        getLevel = levelOf, getBoost = function(player: any) return gear.GetBoost(player) end,
        getSkills = function(player: any) return Skills.open(power.GetPower(player), levelOf(player)) end,
        onDeed = power.Deed,
    }, {
        getTargets = enemies.Enemies.getTargets, stagger = enemies.Enemies.stagger, slow = enemies.Enemies.slow,
        -- Strong enough to get somewhere.
        damage = function(id: string, amount: number, from: vector?)
            local book = books[id]
            if not book then
                return enemies.Enemies.damage(id, amount * (if withBosses then 40 else 4), from)
            end
            -- By its own room: the id of an enemy starts with it.
            local standing = 1
            local function health(): number
                for room in fights do
                    for _, boss in bossesIn(roomOf(room)) do
                        if boss.enemyId == id then
                            standing = #tower.GetStanding(room)
                            return boss.health
                        end
                    end
                end
                return 0
            end
            local before = health()
            local answer = enemies.Enemies.damage(id, amount * 4, from)
            book.left -= (before - health()) / standing
            note("boss hit")
            if answer == "Killed" then
                books[id] = nil
                note("boss killed")
            end
            return answer
        end,
    }, function(player: any, id: string) tower.OnPlayerDefeated(player, id) end)

    local runIds = 0
    tower = TowerService.new({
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
        hasBody = function(player: any): boolean return poses[player] ~= nil end,
        enterArena = function(player: any, id: string): boolean
            if not poses[player] or chance(0.02) then
                note("not loaded")
                return false
            end
            poses[player] = { position = vector.create(0, 3, 20), facing = vector.create(0, 0, -1) }
            player.place = id
            return true
        end,
        closeArena = function(id: string) arenas[id] = nil end,
        openGate = function(id: string)
            if not arenas[id] then
                wrong(`a gate in {id}, which is closed`)
            end
        end,
        -- As TowerRuntime: a new body stands in the Sanctuary, and the one that came in is gone.
        checkGate = function(player: any, id: string)
            return if not poses[player] or player.place ~= id then "Gone" elseif chance(0.05) then "Through" else "Waiting"
        end,
        crossGate = function() note("gate") end,
    }, {
        combat = combat,
        enemies = {
            SpawnEncounter = function(id: string, floor: number, number: number)
                local result = enemies.SpawnEncounter(id, floor, number)
                fights[id] = result.ok or nil
                return result
            end,
            ClearEncounter = function(id: string)
                fights[id] = nil
                enemies.ClearEncounter(id)
            end,
        },
        getSnapshots = enemies.GetSnapshots, getPower = power.GetPower, getLevel = levelOf,
        grantEncounterRewards = function(player: any, id: string, xp: number, gold: number): any
            local what = random(0, 1)
            if what < 0.1 then
                error("the store is away")
            elseif what < 0.2 then
                return { ok = false, reason = "Unavailable" }
            end
            local first = progression.GrantExperience(player, xp, id)
            if what < 0.3 then
                -- XP arrived, Gold did not.
                return { ok = false, reason = "Unavailable" }
            end
            local second = economy.GrantGold(player, gold, id)
            local isNew = second.ok
            local key = `{player.UserId} {id}`
            if isNew then
                if paid[key] then
                    wrong(`{key} is paid twice`)
                end
                paid[key], owed[key] = true, nil
                earned[player.UserId] = (earned[player.UserId] or 0) + gold
            end
            if what < 0.35 then
                error("the answer got lost")
            end
            return if isNew then second elseif first.ok then { ok = true } else second
        end,
        onRunChanged = function(player: any, snapshot: any)
            if not UIState.isRunSnapshot(snapshot) then
                wrong(`the HUD refuses {snapshot.phase}`)
            end
            if snapshot.revision <= (revisions[player] or 0) then
                wrong(`revision {snapshot.revision} after {revisions[player]}`)
            end
            revisions[player] = snapshot.revision
            local before = shown[player]
            if snapshot.phase == "Cleared" and (not before or before.phase ~= "Cleared") then
                note("cleared")
                owed[`{player.UserId} {snapshot.encounterId}`] = { id = snapshot.encounterId, at = now }
            elseif snapshot.phase == "Defeat" and (not before or before.phase ~= "Defeat") then
                note("defeat")
            end
            shown[player] = snapshot
        end,
        onReturned = function(player: any) shown[player] = nil end,
        onGrantFailed = function() note("payment failed") end,
        teams = if withTeams then {
            spawn = function(id: string, floor: number, number: number, options: any)
                local result = enemies.SpawnEncounter(id, floorOf(floor), number, options)
                fights[id] = result.ok or nil
                return result
            end,
            hasBoss = function(floor: number) return enemies.HasBoss(floorOf(floor)) end, withdraw = enemies.Withdraw, giveBack = enemies.Return, setStrength = enemies.SetStrength,
            join = combat.JoinEncounter,
            offersRevive = function() return true end,
            onChanged = function() end,
            onWaiting = function(player: any, info: any)
                player.waits = info
                if info then
                    note("waits")
                end
            end,
        } else nil,
    }, TOP)

    -- Roblox tells each service on its own, so they must not depend on who hears it first.
    local function leave(player: any)
        local first = chance(0.5)
        if first then
            combat.CleanupPlayer(player)
            power.CleanupPlayer(player)
        end
        tower.HandlePlayerLeaving(player)
        if not first then
            power.CleanupPlayer(player)
            combat.CleanupPlayer(player)
        end
        if combat.GetCombatState(player) or power.GetPower(player) or tower.IsInRun(player) then
            wrong(`{player.name} left and is still known`)
        end
    end
    local function join(name: string)
        -- The same person, in a new Player object.
        local player: any = { name = name, UserId = table.find(HOLDERS, name), bodyAt = nil, since = now }
        online[name], everybody[player] = player, `{name} of {math.floor(now - 1000)} s`
        combat.SpawnPlayer(player)
    end
    for _, name in HOLDERS do
        join(name)
    end

    local actions = { "Basic", "Basic", "Basic", "Dodge", "Parry", "Block", "Skill1", "Skill2", "Skill3", "Ultimate" }
    local aims: { any } = { vector.create(0, 0, -1), vector.zero, vector.create(1, 0, 1), vector.create(0, 1, 0), vector.create(0 / 0, 0, 0), vector.create(math.huge, 0, 0), "north", 5 }
    local offers: { string } = { "nothing", "" }
    for _, list in { Gear.chests, Gear.swords } do
        for _, offer in list do
            table.insert(offers, offer.id)
        end
    end
    local wearable = table.clone(offers)
    for id in Gear.armor do
        table.insert(wearable, id)
    end
    local function buy(player: any)
        local before = store.service.GetProfile(player).gold
        local id = pick(offers)
        local result = gear.Buy(player, id)
        local offer = Gear.swordById(id) or Gear.chestById(id)
        local after = store.service.GetProfile(player).gold
        if result.ok then
            note("bought")
            spent[player.UserId] = (spent[player.UserId] or 0) + offer.price
            if before - after ~= offer.price or not tower.IsShopOpen(player) then
                wrong(`{id} cost {before - after}`)
            end
        elseif before ~= after then
            wrong(`{id} was refused and cost {before - after}`)
        end
    end
    local function act(player: any)
        local pose = poses[player]
        local payload: any = { actionId = if chance(0.97) then pick(actions) else pick({ "Fly", 3, false }), aim = if chance(0.9) then aims[1] else pick(aims) }
        if payload.actionId == "Block" and chance(0.5) then
            payload.released = true
        elseif chance(0.02) then
            payload.extra = 1
        end
        local parsed = ActionRequest.parse(payload, if pose then pose.facing else nil)
        if parsed.ok then
            local result = combat.HandleAction(player, parsed.request)
            note(if result.ok then "action" else "refused")
        end
    end

    local function one(player: any)
        local name = player.name
        if player.bodyAt and now >= player.bodyAt then
            player.bodyAt = nil
            poses[player] = { position = vector.create(0, 3, 200), facing = vector.create(0, 0, -1) }
        end
        local fighting = combat.IsFighting(player)
        if fighting and poses[player] then
            -- Near the first enemy, looking at it.
            local snapshot = shown[player]
            for _, target in enemies.Enemies.getTargets(if snapshot then snapshot.encounterId else "") do
                local way = target.position - poses[player].position
                local far = vector.magnitude(way)
                if far > 0.5 then
                    local look = vector.normalize(vector.create(way.x, 0, way.z + 1e-6))
                    poses[player] = { position = poses[player].position + (if far > 5 then look * 0.8 else vector.zero), facing = look }
                    aims[1] = look
                end
                break
            end
        end
        if chance(if fighting then 0.35 else 0.05) then
            act(player)
        end
        if chance(0.06) then
            tower.BeginRun(player, if withTeams then pick({ "Solo", "Duo", "Duo", "Trio", "Trio", "Trio", "Squad", "Cancel" })
                elseif chance(0.95) then "Solo"
                else pick({ "Duo", 5 }))
        end
        if withTeams and chance(0.03) and tower.Revive(player).ok then
            note("revived")
        end
        if withTeams and chance(0.02) then
            tower.HoldRevive(player)
        end
        if chance(0.03) then
            power.ChoosePower(player, pick({ "Flame", "Lightning", "Frost", "Moon" }))
        end
        if chance(0.05) then
            buy(player)
        end
        if chance(0.03) then
            gear.Wear(player, pick(wearable))
        end
        if chance(0.03) then
            tower.Browse(player, chance(0.4))
        end
        if chance(0.01) then
            local snapshot = shown[player]
            tower.SkipReturn(player, if snapshot and chance(0.8) then snapshot.runId else pick({ "run0", 7 }))
        end
        if chance(0.01) then
            local snapshot = shown[player]
            tower.CompleteFloor(player, if snapshot then snapshot.encounterId else "run1:none")
        end
        if chance(0.01) then
            tower.Publish(player)
        end
        if poses[player] and chance(if fighting then 0.0004 elseif player.place ~= "home" then 0.006 else 0.00002) then
            note("fell")
            poses[player] = nil
            combat.HandleCharacterLost(player)
        elseif chance(0.0007) then
            note("left")
            online[name], poses[player], shown[player] = nil, nil, nil
            leave(player)
            player.gone = now
        end
    end

    local inPhase: { [any]: { key: string, since: number } } = {}
    local function check()
        local runs: { [string]: boolean }, rooms: { [string]: boolean } = {}, {}
        for name, player in online do
            local state = combat.GetCombatState(player)
            if not state then
                wrong(`{name} has no state`)
                return
            elseif not (state.health >= 0 and state.health <= state.maxHealth and state.health % 0.5 == 0) then
                wrong(`{name} has {state.health} of {state.maxHealth} health`)
            elseif not (state.mana >= 0 and state.mana <= state.maxMana + 1e-6) then
                wrong(`{name} has {state.mana} of {state.maxMana} mana`)
            end
            local inRun = tower.IsInRun(player)
            local snapshot = shown[player]
            if inRun and snapshot then
                runs[snapshot.encounterId] = true
                if player.waits then
                    wrong(`{name} waits for a team in a run`)
                end
            end
            if inRun ~= (snapshot ~= nil) then
                wrong(`{name}: in a run {inRun}, but the screen says {snapshot and snapshot.phase}`)
            end
            if snapshot and (snapshot.phase == "Combat" or snapshot.phase == "Boss") then
                rooms[snapshot.encounterId] = true
                if not fights[snapshot.encounterId] or not combat.IsFighting(player) then
                    wrong(`{name} is in {snapshot.encounterId} without a fight`)
                end
            elseif combat.IsFighting(player) and tower.StateOf(player) ~= "Arriving" then
                wrong(`{name} still fights after {snapshot and snapshot.phase}`)
            end
            -- Nobody stays in one phase for ever.
            local key = if snapshot then `{snapshot.encounterId} {snapshot.phase}` else "home"
            local known = inPhase[player]
            if not known or known.key ~= key then
                inPhase[player] = { key = key, since = now }
            elseif snapshot and now - known.since > 60 then
                wrong(`{name} is stuck in {key}`)
            end
        end
        for id in runs do
            if not arenas[id] then
                wrong(`{id} has no arena`)
            end
        end
        for id in arenas do
            if not runs[id] then
                wrong(`arena {id} is left over`)
            end
        end
        for id in fights do
            -- While everybody of a room is down it has no fight on any screen, but the enemies wait for a revive.
            if not rooms[roomOf(id)] and not (withTeams and #tower.GetMembers(roomOf(id)) > 0) then
                wrong(`fight {id} is left over`)
            end
        end
        for _, userId in { 1, 2, 3 } do
            local profile = store.service.GetProfile({ UserId = userId })
            local due = (earned[userId] or 0) - (spent[userId] or 0)
            if profile.gold ~= due or profile.gold < 0 then
                wrong(`player {userId} has {profile.gold} Gold, not {due}`)
            elseif profile.level < 1 or profile.level > 100 or profile.xp < 0 then
                wrong(`player {userId} is level {profile.level} with {profile.xp} XP`)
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
                    note("joined again")
                    join(name)
                end
            end
            enemies.Step()
            combat.Step()
            tower.Step()
            check()
            bookBosses()
            return nil
        end, function(message: any) return tostring(message) .. "\n" .. debug.traceback() end)
        if not ran then
            wrong(err :: any)
        end
    end
    -- Everybody goes home. What was won is still paid.
    for name, player in table.clone(online) do
        leave(player)
        online[name] = nil
    end
    for _ = 1, 400 do
        now += 1
        tower.Step()
    end
    if problem == "" and (next(arenas) or next(fights) or next(bodies)) then
        wrong("something is left behind")
    elseif problem == "" and next(owed) then
        wrong(`never paid: {next(owed)}`)
    end
    if problem ~= "" then
        error(problem, 0)
    end
    -- This file's own notes about them.
    for _, own in { poses, revisions, shown } :: { any } do
        table.clear(own)
    end
    return everybody, { tower, combat, power, gear, enemies, store }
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
    error(`{#failures} of {GAMES} random games went wrong:\n{table.concat(failures, "\n")}`, 0)
end
for _, what in { "action", "bought", "cleared", "defeat", "fell", "gate", "joined again", "left", "not loaded", "payment failed", "waits", "revived",
    "boss hit", "boss shrank", "boss grew", "boss came back" } do
    assert(seen[what], `nobody ever: {what}`)
end
if (...) then
    for what, times in seen do
        print(what, times)
    end
end
assert(TowerTuning.lastFloor == 1, "the game itself still ends after Floor 1")
print(`Random server games passed: {GAMES}`)
