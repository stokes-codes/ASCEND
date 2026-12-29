--!strict
-- Owns solo runs: start, floor clear, rewards, the way up, defeat and the return to Sanctuary.
-- Arenas, clock and the other services are passed in, so this file has no Roblox instances.
-- Step runs once per server frame. Only the reward grant may yield.
local Tuning = require("./Tuning")

-- Player instances are only used as keys and handed back to the world.
type Player = any
type Result = { ok: true } | { ok: false, reason: any }
export type EnemySnapshot = { enemyId: string, archetypeId: string, health: number, maxHealth: number, isBoss: boolean }
export type RunSnapshot = {
    version: number,
    revision: number,
    runId: string,
    returnsAt: number?,
    floor: number,
    phase: "Combat" | "Boss" | "Securing" | "Returned" | "Cleared" | "Defeat" | "Conquest",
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
    -- False while the character is missing or still loading.
    enterArena: (player: Player, encounterId: string) -> boolean,
    -- Optional for worlds without character instances. Missing bodies are not proof of death.
    originalCharacterDied: ((Player, string) -> boolean)?,
    closeArena: (encounterId: string) -> (),
    openGate: (encounterId: string, floor: number) -> (),
    -- "Gone" when the character died or is missing.
    checkGate: (player: Player, encounterId: string) -> "Waiting" | "Through" | "Gone",
    -- The player has stepped in and leaves this floor in `seconds`.
    crossGate: (encounterId: string, seconds: number) -> (),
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
    -- C11: grants XP then Gold, and is ok only when both are done.
    grantEncounterRewards: (player: Player, transactionId: string, xp: number, gold: number) -> Result,
    onRunChanged: (player: Player, snapshot: RunSnapshot) -> (),
    -- The run is over and the player is on the way back to Sanctuary.
    onReturned: (player: Player) -> (),
    -- For the log, once per reason. The reward is still owed and will be tried again.
    onGrantFailed: (player: Player, transactionId: string, reason: string) -> (),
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
type Run = {
    id: string,
    floor: number,
    -- Also the reward transaction ID.
    encounterId: string,
    phase: "Combat" | "Securing" | "Returned" | "Cleared" | "Defeat",
    -- When the player leaves this floor. Set by a win or a defeat.
    leavesAt: number,
    -- The next stop is the Sanctuary, not another floor.
    goesHome: boolean,
    -- The way up waits for the player to walk through it.
    gateOpen: boolean,
    -- When a player who stepped into the gate arrives on the next floor.
    crossesAt: number?,
    enemies: { EnemySnapshot },
    -- Set by a win.
    reward: Reward?,
}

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

local function new(world: World, deps: Dependencies, lastFloor: number?)
    local top = lastFloor or Tuning.lastFloor
    local runs: { [Player]: Run } = {}
    local revisions: { [Player]: number } = {}
    -- Floors whose gate a player has been through, until they leave the server. The timer takes them up from there.
    local climbed: { [Player]: { [number]: boolean } } = {}
    -- Rewards that are not granted yet, oldest first.
    local owed: { Reward } = {}

    local function publish(player: Player, run: Run)
        local revision = (revisions[player] or 0) + 1
        revisions[player] = revision
        run.enemies = deps.getSnapshots(run.encounterId)
        local boss: EnemySnapshot? = nil
        for _, enemy in run.enemies do
            if enemy.isBoss and run.phase == "Combat" then
                boss = enemy
            end
        end
        deps.onRunChanged(player, {
            version = 1,
            revision = revision,
            runId = run.id,
            floor = run.floor,
            phase = if boss then "Boss" else run.phase,
            encounterId = run.encounterId,
            enemies = run.enemies,
            boss = if boss then { name = boss.archetypeId, health = boss.health, maxHealth = boss.maxHealth } else nil,
            returnsAt = if run.phase == "Cleared" and run.goesHome then run.leavesAt else nil,
        })
    end

    -- Unbinding also drops hits still in flight, so nothing can defeat the player after a clear.
    local function stopCombat(player: Player, run: Run)
        deps.combat.UnbindEncounter(player, run.encounterId)
        deps.enemies.ClearEncounter(run.encounterId)
    end

    local function endCombat(player: Player, run: Run, phase: "Cleared" | "Defeat")
        local now = world.now()
        run.phase = if phase == "Cleared" then "Securing" else "Defeat"
        run.gateOpen = false
        run.crossesAt = nil
        run.goesHome = phase == "Defeat" or run.floor >= top
        run.leavesAt = now + (if phase == "Defeat" then Tuning.defeatDelay else Tuning.saveWait)
        if phase == "Cleared" then
            local floor = Tuning.floors[run.floor]
            local reward: Reward = {
                player = player,
                transactionId = run.encounterId,
                xp = floor.xp,
                gold = floor.gold,
                state = "Owed",
                retryAt = now,
                retryDelay = Tuning.grantRetry,
                failure = nil,
            }
            run.reward = reward
            table.insert(owed, reward)
        end
        stopCombat(player, run)
        publish(player, run)
    end

    local function returnToSanctuary(player: Player, run: Run)
        runs[player] = nil
        if run.phase == "Securing" then
            run.phase = "Returned"
            publish(player, run)
        end
        deps.combat.SpawnPlayer(player)
        world.closeArena(run.encounterId)
        deps.onReturned(player)
    end

    -- Opens a floor, moves the player in and starts its fight. After a refusal the caller closes the arena, and brings
    -- the player home if they were moved.
    local function enterFloor(player: Player, encounterId: string, floor: number): (Result, boolean)
        world.openArena(encounterId, floor)
        if not world.enterArena(player, encounterId) then
            return fail("Unavailable"), false
        end
        -- Bound before the enemies spawn, so they can keep their distance from the player.
        local result = deps.combat.BindEncounter(player, encounterId)
        if result.ok then
            result = deps.enemies.SpawnEncounter(encounterId, floor, world.newSeed())
            if not result.ok then
                deps.combat.UnbindEncounter(player, encounterId)
            end
        end
        return result, true
    end

    -- The HUD keeps a win on screen until it has a time of return.
    local function endRun(player: Player, run: Run)
        run.goesHome = true
        run.leavesAt = world.now()
        publish(player, run)
        returnToSanctuary(player, run)
    end

    local function goUp(player: Player, run: Run)
        -- Revalidate the original body at the handoff, including timed replays.
        if world.checkGate(player, run.encounterId) == "Gone" then
            endRun(player, run)
            return
        end
        local floor, left = run.floor + 1, run.encounterId
        local encounterId = `{run.id}:{Tuning.floors[floor].encounter}`
        if enterFloor(player, encounterId, floor).ok then
            world.closeArena(left)
            local known = climbed[player] or {}
            known[run.floor] = true
            climbed[player] = known
            run.floor, run.encounterId, run.phase, run.reward = floor, encounterId, "Combat", nil
            publish(player, run)
            return
        end
        world.closeArena(encounterId)
        endRun(player, run)
    end

    -- The first time up a floor waits at a gate. After that the timer is enough.
    local function leaveFloor(player: Player, run: Run)
        local reward = run.reward
        if not reward or reward.state ~= "Granted" then
            endRun(player, run)
            return
        elseif not run.gateOpen and not (climbed[player] and climbed[player][run.floor]) then
            run.gateOpen = true
            world.openGate(run.encounterId, run.floor)
        end
        local gate = world.checkGate(player, run.encounterId)
        local crossesAt = run.crossesAt
        if gate == "Gone" then
            endRun(player, run)
        elseif not run.gateOpen or (crossesAt and world.now() >= crossesAt) then
            goUp(player, run)
        elseif gate == "Through" and not crossesAt then
            run.crossesAt = world.now() + Tuning.gateSeconds
            world.crossGate(run.encounterId, Tuning.gateSeconds)
        end
    end

    -- Returning a dead player releases the room only. The separate owed entry
    -- can still settle after respawn, including during the next run.
    local function releasePending(player: Player, run: Run): boolean
        local died = world.originalCharacterDied
        return world.now() >= run.leavesAt or (died ~= nil and died(player, run.encounterId))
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
        if answer.ok == true or (answer.ok == false and answer.reason == "Duplicate") then
            reward.state = "Granted"
            table.remove(owed, table.find(owed, reward))
            -- A suspended write can outlive its player, run or arena.
            local run = runs[reward.player]
            if run and run.reward == reward and run.phase == "Securing" then
                -- A suspended grant can resume before the next heartbeat.
                if releasePending(reward.player, run) then
                    returnToSanctuary(reward.player, run)
                else
                    run.phase = "Cleared"
                    run.leavesAt = world.now() + (if run.goesHome then Tuning.victoryDelay else Tuning.nextFloorDelay)
                    publish(reward.player, run)
                end
            end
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

    function service.BeginRun(player: Player, modeId: any): Result
        local current = runs[player]
        if modeId ~= "Solo" then
            return fail("Invalid")
        elseif current then
            return fail(if current.phase == "Combat" then "Conflict" else "WrongPhase")
        elseif not deps.combat.GetCombatState(player) or not deps.getPower(player) then
            return fail("Unavailable")
        end
        local floor = 1
        local id = world.newRunId()
        local encounterId = `{id}:{Tuning.floors[floor].encounter}`

        local result, moved = enterFloor(player, encounterId, floor)
        if not result.ok then
            if moved then
                deps.combat.SpawnPlayer(player)
            end
            world.closeArena(encounterId)
            return result
        end

        local run: Run = {
            id = id,
            floor = floor,
            encounterId = encounterId,
            phase = "Combat",
            leavesAt = 0,
            goesHome = false,
            gateOpen = false,
            crossesAt = nil,
            enemies = {},
            reward = nil,
        }
        runs[player] = run
        publish(player, run)
        return { ok = true }
    end

    -- Pays a won floor now instead of waiting for Step. Works after the return too, while the reward is owed.
    function service.CompleteFloor(player: Player, transactionId: string): Result
        local run = runs[player]
        if run and run.encounterId == transactionId then
            return if run.reward then pay(run.reward) else fail("WrongPhase")
        end
        for _, reward in owed do
            if reward.player == player and reward.transactionId == transactionId then
                return pay(reward)
            end
        end
        return fail("Invalid")
    end

    -- The winner does not want to wait for the countdown. `runId` comes from the client and may be anything.
    function service.SkipReturn(player: Player, runId: any): Result
        local run = runs[player]
        if not run or run.id ~= runId then
            return fail("Invalid")
        elseif run.phase ~= "Cleared" or not run.goesHome then
            return fail("WrongPhase")
        end
        returnToSanctuary(player, run)
        return { ok = true }
    end

    -- C18. This can arrive from inside a combat step, so the grant waits for Tower's own Step.
    function service.OnEncounterCleared(encounterId: string)
        for player, run in runs do
            if run.encounterId == encounterId and run.phase == "Combat" then
                endCombat(player, run, "Cleared")
                return
            end
        end
    end

    -- C17.
    function service.OnPlayerDefeated(player: Player, encounterId: string)
        local run = runs[player]
        if run and run.encounterId == encounterId and run.phase == "Combat" then
            endCombat(player, run, "Defeat")
        end
    end

    -- No defeat and no respawn for a player who left. A reward they already won is still owed.
    function service.HandlePlayerLeaving(player: Player)
        local run = runs[player]
        runs[player] = nil
        revisions[player] = nil
        climbed[player] = nil
        if run then
            stopCombat(player, run)
            world.closeArena(run.encounterId)
        end
    end

    -- Resends the current run, for a client that missed it. False when there is no run.
    function service.Publish(player: Player): boolean
        local run = runs[player]
        if run then
            publish(player, run)
        end
        return run ~= nil
    end

    function service.Step()
        for player, run in table.clone(runs) do
            -- Returning one player may change another player's run.
            if runs[player] ~= run then
                continue
            elseif run.phase == "Securing" then
                if releasePending(player, run) then
                    returnToSanctuary(player, run)
                end
            elseif run.phase ~= "Combat" then
                if world.now() < run.leavesAt then
                    continue
                elseif run.goesHome then
                    returnToSanctuary(player, run)
                else
                    leaveFloor(player, run)
                end
            elseif not sameEnemies(run.enemies, deps.getSnapshots(run.encounterId)) then
                publish(player, run)
            end
        end
        -- After the runs, so a slow grant never holds one up.
        for _, reward in table.clone(owed) do
            if world.now() >= reward.retryAt then
                pay(reward)
            end
        end
    end

    return service
end

return table.freeze({ new = new })
