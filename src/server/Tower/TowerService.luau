--!strict
-- Owns runs, alone or as a team: start, floor clear, rewards, the way up, defeat and the return to Sanctuary.
-- Arenas, clock and the other services are passed in, so this file has no Roblox instances.
-- Step runs once per server frame. Only the reward grant may yield.
local Climb = require("./Climb")
local EnemyService = require("../Enemies/EnemyService")
local Gathering = require("./Gathering")
local Tuning = require("./Tuning")

-- Player instances are only used as keys and handed back to the world.
type Player = any
export type Result = { ok: true } | { ok: false, reason: any }
export type EnemySnapshot = { enemyId: string, archetypeId: string, health: number, maxHealth: number, isBoss: boolean }
export type RunSnapshot = {
    version: number,
    revision: number,
    runId: string,
    returnsAt: number?,
    floor: number,
    phase: "Combat" | "Boss" | "Cleared" | "Defeat" | "Conquest",
    encounterId: string?,
    enemies: { EnemySnapshot },
    boss: { name: string, health: number, maxHealth: number }?,
}
export type World = {
    now: () -> number,
    -- Unique for the life of the game: it becomes part of the reward transaction ID.
    newRunId: () -> string,
    newSeed: () -> number,
    openArena: (encounterId: string, floor: number) -> (),
    -- Whether `enterArena` would work now.
    hasBody: (player: Player) -> boolean,
    -- False while the character is missing or still loading.
    -- `place` is the player's number in the team, so nobody stands inside another.
    enterArena: (player: Player, encounterId: string, place: number) -> boolean,
    closeArena: (encounterId: string) -> (),
    openGate: (encounterId: string, floor: number) -> (),
    -- "Gone" when the character that came in died, is missing or was replaced.
    checkGate: (player: Player, encounterId: string) -> "Waiting" | "Through" | "Gone",
    -- The player has stepped in and leaves this floor in `seconds`.
    crossGate: (encounterId: string, seconds: number) -> (),
}
export type Waiting = Gathering.Waiting
-- Duo, trio and squad runs, and getting up again. Without it only solo runs start and a defeat is final.
export type Teams = {
    hasBoss: (floor: number) -> boolean,
    -- SpawnEncounter for one part of a room, or for a boss against several players.
    spawn: (encounterId: string, floor: number, seed: number, options: EnemyService.Options) -> Result,
    -- One encounter is gone together with its player, and back with them.
    withdraw: (encounterId: string) -> (),
    giveBack: (encounterId: string) -> (),
    -- For how many players a boss is strong.
    setStrength: (encounterId: string, strength: number) -> (),
    -- Like BindEncounter, with teammates in the same room.
    join: (player: Player, encounterId: string) -> Result,
    offersRevive: (player: Player) -> boolean,
    -- Somebody fell, or stands in the room again. At that moment, for who must not miss it.
    onChanged: (player: Player, state: "Down" | "Fighting") -> (),
    -- Who waits for a team in the Sanctuary. nil when the player does not wait any more.
    onWaiting: (player: Player, waiting: Waiting?) -> (),
}
export type Dependencies = {
    combat: {
        GetCombatState: (player: Player) -> any,
        BindEncounter: (player: Player, encounterId: string) -> Result,
        UnbindEncounter: (player: Player, encounterId: string) -> Result,
        -- Loads the character in Sanctuary at full health and mana.
        SpawnPlayer: (player: Player) -> (),
    },
    enemies: {
        SpawnEncounter: (encounterId: string, floor: number, seed: number) -> Result,
        ClearEncounter: (encounterId: string) -> (),
    },
    getSnapshots: (encounterId: string) -> { EnemySnapshot },
    getPower: (player: Player) -> string?,
    -- Without it every floor pays its full XP.
    getLevel: ((player: Player) -> number)?,
    -- C11: grants XP then Gold, and is ok only when both are done.
    grantEncounterRewards: (player: Player, transactionId: string, xp: number, gold: number) -> Result,
    onRunChanged: (player: Player, snapshot: RunSnapshot) -> (),
    -- The run is over and the player is on the way back to Sanctuary.
    onReturned: (player: Player, runId: string) -> (),
    -- Where complete teams go first. Without it a run starts at once.
    gather: ((players: { Player }) -> Result)?,
    -- For the log, once per reason. The reward is still owed and will be tried again.
    onGrantFailed: (player: Player, transactionId: string, reason: string) -> (),
    -- The answer after the last floor of the whole tower. Without it that floor ends like the last of any shorter run.
    onEnding: ((player: Player, choice: string) -> ())?,
    teams: Teams?,
    -- Where the player's next run begins, for the screen, and whether they want to begin at the bottom all the same. Nil
    -- without a checkpoint. Without this there are none, and every run begins on the first floor.
    onCheckpoint: ((player: Player, floor: number?, isFresh: boolean) -> ())?,
    -- Optional single-floor boost card hooks (nextFloor is nil when the run ends after this clear).
    onFloorCleared: ((player: Player, clearedFloor: number, nextFloor: number?) -> ())?,
    onFloorStarted: ((player: Player, floor: number) -> ())?,
    -- Returns true when clearing this floor finishes the first-time pre-lobby prologue and should return straight to Lobby.
    onPrologueCleared: ((player: Player, clearedFloor: number) -> boolean)?,
}
-- Outlives the run, so neither Skip, a new run nor leaving can lose it. Only a server shutdown can.
type Reward = {
    player: Player,
    transactionId: string,
    xp: number,
    gold: number,
    state: "Owed" | "Granting" | "Granted",
    retryAt: number,
    retryDelay: number,
    -- The last reason that was reported.
    failure: string?,
}
type Member = {
    player: Player,
    -- The encounter that came for this player. The first one has the ID of the room.
    part: string,
    -- Arriving: a new character is on its way back into the room.
    state: "Fighting" | "Down" | "Arriving",
    arriveBy: number,
    -- Everything in this part is beaten.
    done: boolean,
    -- The player is in the shop, so the timer to the next floor waits.
    browsing: boolean,
    -- Set by a win.
    reward: Reward?,
}
type Run = {
    id: string,
    floor: number,
    -- The room. Also the reward transaction ID.
    encounterId: string,
    phase: "Combat" | "Cleared" | "Defeat" | "Conquest",
    -- When the players leave this floor. Set by a win or a defeat.
    leavesAt: number,
    -- Until then a team waits for somebody in the shop. Set by a win.
    shopsUntil: number,
    -- The next stop is the Sanctuary, not another floor.
    goesHome: boolean,
    -- The way up waits for the players to walk through it.
    gateOpen: boolean,
    -- When a team goes, whoever is in the gate by then. Set by the first one in it.
    calledAt: number?,
    -- When the players who stepped into the gate arrive on the next floor.
    crossesAt: number?,
    enemies: { EnemySnapshot },
    members: { Member },
    -- How often an admin skipped floors. The rooms after that get names of their own.
    jumps: number,
    -- One enemy for the whole team, not one encounter for each.
    hasBoss: boolean,
    -- Lost, but its enemies are kept while somebody may still get up.
    isHeld: boolean,
    -- The latest end of that countdown, however often the purchase window opens.
    holdsUntil: number,
}

local SIZES: { [string]: number } = { Solo = 1, Duo = 2, Trio = 3, Squad = 4 }

local function fail(reason: any): Result
    return { ok = false, reason = reason }
end

local function sameEnemies(a: { EnemySnapshot }, b: { EnemySnapshot }): boolean
    if #a ~= #b then
        return false
    end
    for index, enemy in a do
        if enemy.enemyId ~= b[index].enemyId or enemy.health ~= b[index].health then
            return false
        end
    end
    return true
end

local function newMember(player: Player): Member
    return { player = player, part = "", state = "Fighting", arriveBy = 0, done = false, browsing = false, reward = nil }
end

local function countOf(run: Run, state: string): number
    local found = 0
    for _, member in run.members do
        found += if member.state == state then 1 else 0
    end
    return found
end

local function new(world: World, deps: Dependencies, lastFloor: number?, firstFloor: number?)
    local top = lastFloor or Tuning.lastFloor
    local teams = deps.teams
    local runs: { [Player]: Run } = {}
    -- From the ID of a room or of a part of it.
    local rooms: { [string]: Run } = {}
    local gathering: Gathering.Gathering
    local revisions: { [Player]: number } = {}
    -- Floors whose gate a player has been through, until they leave the server. The timer takes them up from there.
    local climbed: { [Player]: { [number]: boolean } } = {}
    -- The boss a player stood in front of last, or the floor after one that they beat, and who begins at the bottom all the
    -- same. Until they leave the server: nothing of it is saved.
    local checkpoints: { [Player]: number } = {}
    local fresh: { [Player]: boolean } = {}
    -- Rewards that are not granted yet, oldest first.
    local owed: { Reward } = {}

    -- Won, this floor asks whether to go home or to stay. There is nothing above it.
    local function asksForEnding(run: Run): boolean
        return deps.onEnding ~= nil and run.floor >= Climb.TOP
    end

    local function tellCheckpoint(player: Player)
        if deps.onCheckpoint then
            deps.onCheckpoint(player, checkpoints[player], fresh[player] == true)
        end
    end
    -- It only ever goes up.
    local function reach(player: Player, floor: number)
        if deps.onCheckpoint and floor > (checkpoints[player] or 0) then
            checkpoints[player], fresh[player] = floor, nil
            tellCheckpoint(player)
        end
    end
    -- A beaten boss stays beaten. Whoever beat the last one begins a new climb.
    local function pastBoss(player: Player, floor: number)
        if floor < top then
            reach(player, floor + 1)
        elseif checkpoints[player] then
            checkpoints[player], fresh[player] = nil, nil
            tellCheckpoint(player)
        end
    end
    -- A team begins where all of them have been.
    local function firstFor(players: { Player }): number
        local lowest = math.huge
        for _, player in players do
            lowest = math.min(lowest, if fresh[player] then 0 else checkpoints[player] or 0)
        end
        return math.max(if lowest == math.huge then 0 else lowest, firstFloor or Tuning.firstFloor)
    end

    local function memberOf(player: Player): (Run?, Member?)
        local run = runs[player]
        for _, member in (if run then run.members else {}) :: { Member } do
            if member.player == player then
                return run, member
            end
        end
        return nil, nil
    end

    -- `leaving` is a player who goes home from a won floor, whatever the others do.
    local function publish(run: Run, member: Member, leaving: boolean?)
        local player = member.player
        local revision = (revisions[player] or 0) + 1
        revisions[player] = revision
        -- Until they really stand in the room again.
        local isDown = run.phase == "Combat" and member.state ~= "Fighting"
        local boss: EnemySnapshot? = nil
        for _, enemy in run.enemies do
            if enemy.isBoss and run.phase == "Combat" then
                boss = enemy
            end
        end
        local returnsAt: number? = nil
        if leaving then
            returnsAt = world.now()
        elseif (run.phase == "Cleared" and run.goesHome) or (run.phase == "Defeat" and run.isHeld) then
            returnsAt = run.leavesAt
        end
        deps.onRunChanged(player, {
            version = 1,
            revision = revision,
            runId = run.id,
            floor = run.floor,
            phase = if isDown then "Defeat" elseif boss then "Boss" else run.phase,
            encounterId = run.encounterId,
            enemies = run.enemies,
            boss = if boss then { name = boss.archetypeId, health = boss.health, maxHealth = boss.maxHealth } else nil,
            returnsAt = returnsAt,
        })
    end

    local function publishAll(run: Run)
        run.enemies = deps.getSnapshots(run.encounterId)
        for _, member in table.clone(run.members) do
            publish(run, member)
        end
    end

    local function dropParts(run: Run)
        for id, owner in table.clone(rooms) do
            if owner == run then
                rooms[id] = nil
                deps.enemies.ClearEncounter(id)
            end
        end
        run.isHeld = false
    end

    local function setState(member: Member, state: "Down" | "Fighting")
        member.state = state
        if teams then
            teams.onChanged(member.player, state)
        end
    end

    local function startRespawn(member: Member)
        member.state = "Arriving"
        member.arriveBy = world.now() + Tuning.arriveSeconds
        deps.combat.SpawnPlayer(member.player)
    end

    local function endCombat(run: Run, phase: "Cleared" | "Defeat")
        local now = world.now()
        local isHeld = false
        if phase == "Defeat" and teams then
            for _, member in run.members do
                isHeld = isHeld or teams.offersRevive(member.player)
            end
        end
        local getLevel = deps.getLevel
        run.phase = phase
        run.gateOpen = false
        run.calledAt = nil
        run.crossesAt = nil
        run.goesHome = phase == "Defeat" or (run.floor >= top and not asksForEnding(run))
        run.leavesAt = now
            + (if isHeld then Tuning.reviveSeconds
                elseif phase == "Defeat" then Tuning.defeatDelay
                elseif run.goesHome then Tuning.victoryDelay
                else Tuning.nextFloorDelay)
        run.shopsUntil = now + Tuning.teamShopSeconds
        for _, member in run.members do
            -- Unbinding also drops hits still in flight, so nothing can defeat a player after a clear.
            if member.state == "Fighting" then
                deps.combat.UnbindEncounter(member.player, run.encounterId)
            end
            if phase == "Cleared" then
                local floor = assert(Tuning.floorAt(run.floor), "no such floor")
                local reward: Reward = {
                    player = member.player,
                    transactionId = run.encounterId,
                    -- Settled here once: a retry pays the same.
                    xp = Tuning.xpFor(run.floor, if getLevel then getLevel(member.player) else nil),
                    gold = floor.gold,
                    state = "Owed",
                    retryAt = now,
                    retryDelay = Tuning.grantRetry,
                    failure = nil,
                }
                member.reward = reward
                table.insert(owed, reward)
                if Climb.isBoss(run.floor) then
                    pastBoss(member.player, run.floor)
                end
                if deps.onPrologueCleared and deps.onPrologueCleared(member.player, run.floor) then
                    run.goesHome = true
                    run.leavesAt = now + Tuning.victoryDelay
                end
                if deps.onFloorCleared then
                    local nextFloor = if run.goesHome or asksForEnding(run) then nil else run.floor + 1
                    deps.onFloorCleared(member.player, run.floor, nextFloor)
                end
            end
        end
        if isHeld then
            run.isHeld = true
            run.holdsUntil = now + Tuning.holdSeconds
        else
            dropParts(run)
        end
        if phase == "Cleared" then
            for _, member in run.members do
                if member.state == "Down" then
                    startRespawn(member)
                end
            end
        end
        publishAll(run)
    end

    -- Ends the fight when nobody is left in it, or nothing is.
    local function settle(run: Run): boolean
        local isOpen = run.hasBoss
        for _, member in run.members do
            isOpen = isOpen or (member.state == "Fighting" and not member.done)
        end
        if run.phase ~= "Combat" or countOf(run, "Arriving") > 0 then
            return false
        elseif countOf(run, "Fighting") == 0 then
            endCombat(run, "Defeat")
            return true
        elseif not isOpen then
            endCombat(run, "Cleared")
            return true
        end
        return false
    end

    -- What came for a player goes with them, and comes back with them.
    local function takeAway(run: Run, member: Member)
        local standing = countOf(run, "Fighting")
        if not teams then
            return
        elseif not run.hasBoss then
            teams.withdraw(member.part)
        elseif standing > 0 then
            teams.setStrength(run.encounterId, standing)
        else
            teams.withdraw(run.encounterId)
        end
    end

    local function giveBack(run: Run, member: Member)
        local standing = countOf(run, "Fighting")
        if not teams then
            return
        elseif not run.hasBoss then
            teams.giveBack(member.part)
        elseif standing > 1 then
            teams.setStrength(run.encounterId, standing)
        else
            teams.giveBack(run.encounterId)
        end
    end

    -- Takes a player out of a run. The last one closes it.
    local function remove(run: Run, member: Member)
        runs[member.player] = nil
        table.remove(run.members, table.find(run.members, member))
        if #run.members == 0 then
            dropParts(run)
        end
    end

    local function returnToSanctuary(run: Run, member: Member)
        local player = member.player
        remove(run, member)
        deps.combat.SpawnPlayer(player)
        if #run.members == 0 then
            world.closeArena(run.encounterId)
        end
        deps.onReturned(player, run.id)
    end

    -- The HUD keeps a win on screen until it has a time of return.
    local function endRun(run: Run, member: Member)
        publish(run, member, true)
        returnToSanctuary(run, member)
    end

    local function bind(run: Run, player: Player, encounterId: string): Result
        return if teams and #run.members > 1 then teams.join(player, encounterId) else deps.combat.BindEncounter(player, encounterId)
    end

    -- Opens a floor, moves the players in and starts the fight. After a refusal nothing of the fight is left, and the
    -- caller closes the arena and brings the players home who were moved.
    local function enterFloor(run: Run, encounterId: string, floor: number): (Result, { [Member]: boolean })
        world.openArena(encounterId, floor)
        local moved: { [Member]: boolean } = {}
        local inside: { Member } = {}
        local refusal: Result = fail("Unavailable")
        for place, member in run.members do
            if world.enterArena(member.player, encounterId, place) then
                moved[member] = true
                -- Bound before the enemies spawn, so they can keep their distance from the player.
                local result = bind(run, member.player, encounterId)
                if result.ok then
                    table.insert(inside, member)
                else
                    refusal = result
                end
            end
        end
        if #inside == 0 then
            return refusal, moved
        end
        run.hasBoss = teams ~= nil and #inside > 1 and teams.hasBoss(floor)
        local result: Result = { ok = true }
        for index, member in inside do
            member.part = if index == 1 or run.hasBoss then encounterId else `{encounterId}#{index}`
            member.state, member.done, member.browsing, member.reward = "Fighting", false, false, nil
        end
        for index, member in inside do
            if not result.ok or (run.hasBoss and index > 1) then
                break
            end
            rooms[member.part] = run
            if teams and run.hasBoss then
                result = teams.spawn(member.part, floor, world.newSeed(), { room = nil, strength = #inside, waves = nil })
            elseif teams and index > 1 then
                result = teams.spawn(member.part, floor, world.newSeed(), { room = encounterId, strength = nil, waves = nil })
            else
                result = deps.enemies.SpawnEncounter(member.part, floor, world.newSeed())
            end
            if not result.ok then
                rooms[member.part] = nil
            end
        end
        if not result.ok then
            for _, member in inside do
                deps.combat.UnbindEncounter(member.player, encounterId)
            end
            dropParts(run)
            return result, moved
        end
        for _, member in table.clone(run.members) do
            if not table.find(inside, member) then
                setState(member, "Down")
            else
                if Climb.isBoss(floor) then
                    reach(member.player, floor)
                end
                if deps.onFloorStarted then
                    deps.onFloorStarted(member.player, floor)
                end
            end
        end
        return result, moved
    end

    -- To the next floor, or to another one an admin asked for.
    local function goUp(run: Run, target: number?)
        local floor, left = target or run.floor + 1, run.encounterId
        run.jumps += if target then 1 else 0
        local encounterId = `{run.id}:{assert(Tuning.floorAt(floor), "no such floor").encounter}{if run.jumps > 0 then `:{run.jumps}` else ""}`
        if not enterFloor(run, encounterId, floor).ok then
            world.closeArena(encounterId)
            for _, member in table.clone(run.members) do
                endRun(run, member)
            end
            return
        end
        -- Whoever could not come along goes home from the floor that they won.
        for _, member in table.clone(run.members) do
            if member.state == "Down" then
                endRun(run, member)
            end
        end
        world.closeArena(left)
        if not target then
            for _, member in run.members do
                local known = climbed[member.player] or {}
                known[run.floor] = true
                climbed[member.player] = known
            end
        end
        run.floor, run.encounterId, run.phase = floor, encounterId, "Combat"
        run.gateOpen, run.calledAt, run.crossesAt = false, nil, nil
        publishAll(run)
    end

    -- Alone a player shops as long as they like. Teammates do not wait forever.
    local function shopLimit(run: Run): number
        return if #run.members > 1 then run.shopsUntil else math.huge
    end

    -- The first time up a floor waits at a gate. After that the timer is enough. A team goes together.
    local function leaveFloor(run: Run)
        local isKnown, isBrowsing = true, false
        for _, member in table.clone(run.members) do
            local reward = member.reward
            if not reward or reward.state ~= "Granted" then
                endRun(run, member)
            else
                isKnown = isKnown and climbed[member.player] ~= nil and climbed[member.player][run.floor] == true
                isBrowsing = isBrowsing or member.browsing
            end
        end
        if #run.members == 0 or countOf(run, "Arriving") > 0 then
            return
        elseif not run.gateOpen and not isKnown then
            run.gateOpen = true
            world.openGate(run.encounterId, run.floor)
        elseif not run.gateOpen and isBrowsing and world.now() < shopLimit(run) then
            return
        end
        if not run.gateOpen then
            goUp(run)
            return
        end
        local inside = 0
        for _, member in table.clone(run.members) do
            local gate = world.checkGate(member.player, run.encounterId)
            if gate == "Gone" then
                endRun(run, member)
            elseif gate == "Through" then
                inside += 1
            end
        end
        local now, crossesAt = world.now(), run.crossesAt
        if #run.members == 0 then
            return
        elseif crossesAt then
            if now >= crossesAt then
                goUp(run)
            end
            return
        elseif inside > 0 and not run.calledAt then
            run.calledAt = now + Tuning.callSeconds
        end
        local calledAt = run.calledAt
        if calledAt and (inside == #run.members or now >= calledAt) then
            run.crossesAt = now + Tuning.gateSeconds
            world.crossGate(run.encounterId, Tuning.gateSeconds)
        end
    end

    -- Brings players into the room as soon as their new character is there.
    local function stepArrivals(run: Run)
        for place, member in table.clone(run.members) do
            if member.state ~= "Arriving" then
                continue
            end
            local isIn = world.enterArena(member.player, run.encounterId, place)
            if isIn and run.phase == "Combat" then
                isIn = bind(run, member.player, run.encounterId).ok
            end
            if isIn then
                setState(member, "Fighting")
                if run.phase == "Combat" then
                    giveBack(run, member)
                    if not settle(run) then
                        publishAll(run)
                    end
                else
                    publish(run, member)
                end
            elseif world.now() >= member.arriveBy then
                endRun(run, member)
                settle(run)
            end
        end
    end

    -- The only call that may yield. Repeating it never grants twice.
    local function pay(reward: Reward): Result
        if reward.state == "Granted" then
            return fail("Duplicate")
        elseif reward.state == "Granting" then
            return fail("Conflict")
        end
        reward.state = "Granting"
        local ok, result =
            pcall(deps.grantEncounterRewards, reward.player, reward.transactionId, reward.xp, reward.gold)
        -- An error or a broken answer is a failure like any other.
        local answer: any = if ok and type(result) == "table" then result else {}
        -- C08: Duplicate means an earlier try did pay, but its answer was lost.
        if answer.ok or answer.reason == "Duplicate" then
            reward.state = "Granted"
            table.remove(owed, table.find(owed, reward))
            return { ok = true }
        end
        reward.state = "Owed"
        reward.retryAt = world.now() + reward.retryDelay
        reward.retryDelay = math.min(reward.retryDelay * 2, Tuning.grantRetryMax)
        -- Even Invalid is retried: C08 also uses it for a player who left, and they may rejoin.
        local reason: string = answer.reason or "Unavailable"
        if reason ~= reward.failure then
            reward.failure = reason
            deps.onGrantFailed(reward.player, reward.transactionId, reason)
        end
        return fail(reason)
    end

    local service = {}

    -- With a hall the power can wait: it is chosen there.
    local function isReady(player: Player): boolean
        return deps.combat.GetCombatState(player) ~= nil and (deps.gather ~= nil or deps.getPower(player) ~= nil)
    end

    local function start(players: { Player }): Result
        local floor = firstFor(players)
        local id = world.newRunId()
        local encounterId = `{id}:{assert(Tuning.floorAt(floor), "no such floor").encounter}`
        local run: Run = {
            id = id,
            floor = floor,
            encounterId = encounterId,
            phase = "Combat",
            leavesAt = 0,
            shopsUntil = 0,
            goesHome = false,
            gateOpen = false,
            calledAt = nil,
            crossesAt = nil,
            enemies = {},
            members = {},
            jumps = 0,
            hasBoss = false,
            isHeld = false,
            holdsUntil = 0,
        }
        for _, player in players do
            table.insert(run.members, newMember(player))
        end
        local result, moved = enterFloor(run, encounterId, floor)
        if not result.ok then
            for _, member in run.members do
                if moved[member] then
                    deps.combat.SpawnPlayer(member.player)
                end
            end
            world.closeArena(encounterId)
            return result
        end
        -- Whoever could not come in stays in the Sanctuary, and the others climb without them.
        for index = #run.members, 1, -1 do
            local member = run.members[index]
            if member.state == "Fighting" then
                runs[member.player] = run
            else
                table.remove(run.members, index)
                if moved[member] then
                    deps.combat.SpawnPlayer(member.player)
                end
            end
        end
        publishAll(run)
        return { ok = true }
    end

    gathering = Gathering.new({
        sizes = SIZES,
        isReady = isReady,
        hasBody = world.hasBody,
        onWaiting = function(player: Player, how: Waiting?)
            if teams then
                teams.onWaiting(player, how)
            end
        end,
        start = function(players: { Player }): Result
            return if deps.gather then deps.gather(players) else start(players)
        end,
    })
    -- Begins a run for players who are ready, at the bottom or at their checkpoint. For the hall.
    service.Start = start

    -- "Solo" starts at once. "Duo", "Trio" and "Squad" wait in the Sanctuary until enough players chose the same, and
    -- "Cancel" stops waiting.
    function service.BeginRun(player: Player, modeId: any): Result
        local current = runs[player]
        local size = if type(modeId) == "string" then SIZES[modeId] else nil
        if teams and modeId == "Cancel" then
            return if gathering.Leave(player) then { ok = true } else fail("WrongPhase")
        elseif teams and Gathering.isAct(modeId) then
            return gathering.Act(player, modeId)
        elseif not size or (size > 1 and not teams) then
            return fail("Invalid")
        elseif current then
            return fail(if current.phase == "Combat" then "Conflict" else "WrongPhase")
        elseif not isReady(player) then
            return fail("Unavailable")
        end
        return gathering.Join(player, modeId)
    end

    -- Pays a won floor now instead of waiting for Step. Works after the return too, while the reward is owed.
    function service.CompleteFloor(player: Player, transactionId: string): Result
        local run, member = memberOf(player)
        if run and member and run.encounterId == transactionId then
            return if member.reward then pay(member.reward) else fail("WrongPhase")
        end
        for _, reward in owed do
            if reward.player == player and reward.transactionId == transactionId then
                return pay(reward)
            end
        end
        return fail("Invalid")
    end

    -- The winner does not want to wait for the countdown, or the fallen player does not want to get up. `runId` comes
    -- from the client and may be anything.
    function service.SkipReturn(player: Player, runId: any): Result
        local run, member = memberOf(player)
        if not run or not member or run.id ~= runId then
            return fail("Invalid")
        end
        local gaveUp = member.state == "Down" and (run.phase == "Combat" or run.isHeld)
        if not gaveUp and (run.phase ~= "Cleared" or not run.goesHome) then
            return fail("WrongPhase")
        end
        returnToSanctuary(run, member)
        return { ok = true }
    end

    -- For an admin; who that is, is not decided here. Takes the whole team along. The floor left behind pays nothing and does
    -- not count as climbed.
    function service.SkipTo(player: Player, floor: any): Result
        local run = runs[player]
        if not run then
            return fail("WrongPhase")
        elseif type(floor) ~= "number" or floor % 1 ~= 0 or floor < 1 or floor > top or floor == run.floor then
            return fail("Invalid")
        elseif countOf(run, "Fighting") < #run.members or run.goesHome or run.crossesAt or not (run.phase == "Combat" or run.phase == "Cleared") then
            return fail("WrongPhase")
        end
        if run.phase == "Cleared" then
            for _, member in run.members do
                if not member.reward or member.reward.state ~= "Granted" then
                    return fail("Conflict")
                end
            end
        else
            for _, member in run.members do
                deps.combat.UnbindEncounter(member.player, run.encounterId)
            end
            dropParts(run)
        end
        goUp(run, floor)
        return { ok = true }
    end

    -- For a paid skip to the next floor; whether it is paid is not decided here. Only alone, so nobody takes a floor away from
    -- teammates.
    local function refusalToPass(player: Player): string?
        local run = runs[player]
        if not run or #run.members > 1 or run.phase ~= "Combat" or countOf(run, "Fighting") < 1 or run.floor >= top then
            return "WrongPhase"
        end
        local known = climbed[player]
        return if Climb.isMilestone(run.floor) and not (known and known[run.floor]) then "Locked" else nil
    end
    function service.MayPass(player: Player): boolean
        return refusalToPass(player) == nil
    end
    function service.Pass(player: Player): Result
        local refusal = refusalToPass(player)
        return if refusal then fail(refusal) else service.SkipTo(player, runs[player].floor + 1)
    end

    -- After Floor 100, once. Both answers are a win and lead back to the Sanctuary. Everything comes from the client.
    function service.ChooseEnding(player: Player, runId: any, choice: any): Result
        local run, member = memberOf(player)
        local onEnding = deps.onEnding
        if not run or not member or run.id ~= runId or (choice ~= "Home" and choice ~= "Stay") then
            return fail("Invalid")
        elseif run.phase ~= "Conquest" or not onEnding then
            return fail("WrongPhase")
        elseif choice == "Stay" and not Tuning.isStayOpen then
            return fail("Locked")
        end
        returnToSanctuary(run, member)
        onEnding(player, choice)
        return { ok = true }
    end

    -- Ends a solo run immediately (used when a newcomer clicks Skip Tutorial mid-prologue floor).
    function service.ForceExit(player: Player): boolean
        local run, member = memberOf(player)
        if not run or not member or #run.members ~= 1 then
            return false
        end
        if member.state == "Fighting" and run.phase == "Combat" then
            deps.combat.UnbindEncounter(player, run.encounterId)
        end
        dropParts(run)
        returnToSanctuary(run, member)
        return true
    end

    -- Gets a fallen player up again, in the same fight. Whether it is paid for is not decided here.
    function service.Revive(player: Player): Result
        local run, member = memberOf(player)
        if not run or not member or member.state ~= "Down" or not (run.phase == "Combat" or run.isHeld) then
            return fail("WrongPhase")
        end
        run.phase, run.goesHome, run.isHeld = "Combat", false, false
        startRespawn(member)
        publishAll(run)
        return { ok = true }
    end

    -- The purchase window is open, so the countdown waits for it, but not forever.
    function service.HoldRevive(player: Player)
        local run, member = memberOf(player)
        if run and member and member.state == "Down" and run.isHeld then
            run.leavesAt = math.max(run.leavesAt, run.holdsUntil)
            publishAll(run)
        end
    end

    -- nil in the Sanctuary.
    function service.StateOf(player: Player): string?
        local _, member = memberOf(player)
        return if member then member.state else nil
    end

    -- The encounter that came for this player alone. nil on a boss floor, where one enemy is there for all.
    function service.PartOf(player: Player): string?
        local run, member = memberOf(player)
        return if run and member and not run.hasBoss then member.part else nil
    end

    -- The player that the enemies of an encounter are after. A boss turns to somebody else now and then.
    function service.GetPrey(encounterId: string, isAlive: ((player: Player) -> boolean)?): Player?
        local run = rooms[encounterId]
        local found: { Player } = {}
        for _, member in (if run then run.members else {}) :: { Member } do
            if member.part == encounterId and member.state == "Fighting" and (not isAlive or isAlive(member.player)) then
                table.insert(found, member.player)
            end
        end
        return if #found > 0 then found[math.floor(world.now() / Tuning.preySeconds) % #found + 1] else nil
    end

    -- Everybody who stands in the room of an encounter and can be hit there.
    function service.GetStanding(encounterId: string): { Player }
        local run = rooms[encounterId]
        local players: { Player } = {}
        for _, member in (if run then run.members else {}) :: { Member } do
            if member.state == "Fighting" then
                table.insert(players, member.player)
            end
        end
        return players
    end

    -- Everybody in the run that an encounter belongs to, also the fallen.
    function service.GetMembers(encounterId: string): { Player }
        local run = rooms[encounterId]
        local players: { Player } = {}
        for _, member in (if run then run.members else {}) :: { Member } do
            table.insert(players, member.player)
        end
        return players
    end

    -- C18. This can arrive from inside a combat step, so the grant waits for Tower's own Step.
    function service.OnEncounterCleared(encounterId: string)
        local run = rooms[encounterId]
        if not run or run.phase ~= "Combat" then
            return
        elseif run.hasBoss then
            endCombat(run, "Cleared")
            return
        end
        for _, member in run.members do
            if member.part == encounterId then
                member.done = true
            end
        end
        settle(run)
    end

    -- C17.
    function service.OnPlayerDefeated(player: Player, encounterId: string)
        local run, member = memberOf(player)
        if not run or not member or run.encounterId ~= encounterId or run.phase ~= "Combat" or member.state ~= "Fighting" then
            return
        end
        setState(member, "Down")
        deps.combat.UnbindEncounter(player, encounterId)
        takeAway(run, member)
        if not settle(run) then
            publishAll(run)
        end
    end

    -- No defeat and no respawn for a player who left. A reward they already won is still owed.
    function service.HandlePlayerLeaving(player: Player)
        gathering.Leave(player)
        local run, member = memberOf(player)
        revisions[player] = nil
        climbed[player], checkpoints[player], fresh[player] = nil, nil, nil
        if not run or not member then
            return
        end
        if member.state == "Fighting" then
            deps.combat.UnbindEncounter(player, run.encounterId)
        end
        local wasFighting = run.phase == "Combat" and member.state == "Fighting"
        remove(run, member)
        if #run.members == 0 then
            world.closeArena(run.encounterId)
        else
            if wasFighting then
                takeAway(run, member)
            end
            -- Also after somebody who was on the way back: the others may all be down.
            if not settle(run) and wasFighting then
                publishAll(run)
            end
        end
    end

    -- Resends the current run, for a client that missed it. False when there is no run.
    function service.Publish(player: Player): boolean
        local run, member = memberOf(player)
        if run and member then
            run.enemies = deps.getSnapshots(run.encounterId)
            publish(run, member)
        end
        return run ~= nil
    end

    function service.IsInRun(player: Player): boolean
        return runs[player] ~= nil
    end

    -- Between two floors: won, not on the way home and not in the gate.
    local function isBetween(run: Run): boolean
        return run.phase == "Cleared" and not run.goesHome and not run.crossesAt and not asksForEnding(run)
    end

    function service.IsShopOpen(player: Player): boolean
        local run = runs[player]
        return not run or isBetween(run)
    end

    -- When a team goes on although somebody still shops, for a countdown. Nil when nobody has to hurry:
    -- alone, at a gate, in a fight and at home.
    function service.ShopEndsAt(player: Player): number?
        local run = runs[player]
        if not run or run.gateOpen or #run.members < 2 or not isBetween(run) then
            return nil
        end
        for _, member in run.members do
            local known = climbed[member.player]
            if not known or not known[run.floor] then
                return nil
            end
        end
        return run.shopsUntil
    end

    function service.CheckpointOf(player: Player): number?
        return checkpoints[player]
    end

    -- For whoever wants to climb from the bottom again. The checkpoint stays. `isFresh` comes from the client.
    function service.StartFresh(player: Player, isFresh: any): Result
        if type(isFresh) ~= "boolean" then
            return fail("Invalid")
        elseif not checkpoints[player] then
            return fail("WrongPhase")
        end
        if isFresh == true then
            fresh[player] = true
        else
            fresh[player] = nil
        end
        tellCheckpoint(player)
        return { ok = true }
    end

    function service.FloorOf(player: Player): number?
        local run = runs[player]
        return if run then run.floor else nil
    end

    -- The player opened or closed the shop. A gate already waits as long as they like, so only the timer needs this.
    function service.Browse(player: Player, open: boolean)
        local run, member = memberOf(player)
        if not run or not member or not isBetween(run) then
            return
        elseif member.browsing and not open then
            run.leavesAt = math.max(run.leavesAt, math.min(world.now() + Tuning.afterShop, shopLimit(run)))
        end
        member.browsing = open
    end

    local function stepRun(run: Run)
        stepArrivals(run)
        if #run.members == 0 or run.phase == "Conquest" then
            -- The question waits for its answer, however long it takes.
            return
        elseif run.phase == "Combat" then
            if not sameEnemies(run.enemies, deps.getSnapshots(run.encounterId)) then
                publishAll(run)
            end
        elseif world.now() < run.leavesAt then
            return
        elseif run.goesHome then
            for _, member in table.clone(run.members) do
                -- Returning one player may make another one leave.
                if runs[member.player] == run then
                    returnToSanctuary(run, member)
                end
            end
        elseif asksForEnding(run) then
            -- A reward that is still owed is paid later, as after any run.
            run.phase = "Conquest"
            publishAll(run)
        else
            leaveFloor(run)
        end
    end

    function service.Step()
        local stepped: { [Run]: boolean } = {}
        for player, run in table.clone(runs) do
            -- Returning one player may change another player's run.
            if runs[player] == run and not stepped[run] then
                stepped[run] = true
                stepRun(run)
            end
        end
        gathering.Step()
        -- After the runs, so a slow grant never holds one up.
        for _, reward in table.clone(owed) do
            if world.now() >= reward.retryAt then
                pay(reward)
            end
        end
    end

    return service
end

-- `sameEnemies` is for Limitless, which reports its enemies the same way.
return table.freeze({ new = new, SIZES = table.freeze(SIZES), sameEnemies = sameEnemies })
