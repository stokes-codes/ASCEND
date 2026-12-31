--!strict
-- Limitless: one player, one arena, waves until they fall. No Roblox. Beside TowerService, which knows nothing of it: no
-- floors, no rewards, nothing saved and no paid revive. The enemies are those of the tower. A wave is one encounter in the
-- player's room, like the part of a teammate. Every number is provisional.
local EnemyService = require("../Enemies/EnemyService")
local TowerService = require("../Tower/TowerService")
local Waves = require("./Waves")

type Player = any
type Result = TowerService.Result
-- For the player's screen. `nextAt` is when the next wave comes, while the arena is empty.
export type Status = {
    number: number, kind: string, nextAt: number?, cleared: number, kills: number, startedAt: number, strength: number,
}
export type Summary = { runId: string, cleared: number, kills: number, seconds: number }
export type World = {
    now: () -> number,
    -- 36 characters: SkipReturn takes nothing else.
    newRunId: () -> string,
    newSeed: () -> number,
    -- `foes` is who comes first, so the screen can load them.
    openArena: (encounterId: string, foes: { string }) -> (),
    expect: (encounterId: string, foes: { string }) -> (),
    -- False while the character is missing or still loading.
    enterArena: (player: Player, encounterId: string) -> boolean,
    closeArena: (encounterId: string) -> (),
}
export type Dependencies = {
    combat: {
        GetCombatState: (player: Player) -> any?,
        BindEncounter: (player: Player, encounterId: string) -> Result,
        UnbindEncounter: (player: Player, encounterId: string) -> Result,
        SpawnPlayer: (player: Player) -> (),
        -- Gives back that share of the whole health.
        Mend: (player: Player, share: number) -> (),
    },
    spawn: (encounterId: string, floor: number, seed: number, options: EnemyService.Options) -> Result,
    clear: (encounterId: string) -> (),
    countAlive: (encounterId: string) -> number,
    getSnapshots: (room: string) -> { TowerService.EnemySnapshot },
    getPower: (player: Player) -> string?,
    getLevel: (player: Player) -> number,
    onRunChanged: (player: Player, snapshot: TowerService.RunSnapshot) -> (),
    onStatus: (player: Player, status: Status?) -> (),
    -- The run is over and the player is on the way back to the Sanctuary.
    onReturned: (player: Player, summary: Summary) -> (),
}
type Part = { number: number, kind: string, count: number }
type Run = {
    id: string, encounterId: string, player: Player, level: number, seed: number, phase: "Combat" | "Defeat",
    number: number, kind: string, strength: number, waveAt: number, startedAt: number, endedAt: number,
    cleared: number, kills: number, parts: { [string]: Part }, enemies: { TowerService.EnemySnapshot }, revision: number,
}

local PREFIX = "Limitless:"
-- The most enemies in the arena. A wave that does not fit waits.
local FIELD = 8
-- Before the first wave, between two waves and after a boss.
local FIRST_WAIT, WAIT, BOSS_WAIT = 4, 5, 8
-- After this long the next wave comes into the one that is still there. Never before or after a boss.
local RUSH = 45
-- The share of the health that a cleared wave gives back.
local MENDS: { [string]: number } = { Wave = 0.25, Elite = 0.6, Boss = 1 }
local DEFEAT_SECONDS = 2
-- Snapshots count floors. This is none, so no scene, lesson or room of the tower answers to it.
local NO_FLOOR = 0

local function fail(reason: any): Result
    return { ok = false, reason = reason }
end

-- Whether an encounter or a part of one belongs to Limitless.
local function owns(encounterId: string): boolean
    return string.sub(encounterId, 1, #PREFIX) == PREFIX
end

local function new(world: World, deps: Dependencies)
    local runs: { [Player]: Run } = {}
    local rooms: { [string]: Run } = {}

    local function runOf(encounterId: string): Run?
        return rooms[(string.gsub(encounterId, "#%d+$", ""))]
    end

    local function foesOf(run: Run, number: number): { string }
        local foes: { string } = {}
        for ahead = number, number + 1 do
            for _, kind in Waves.at(ahead, run.level, run.seed).kinds do
                if not table.find(foes, kind) then
                    table.insert(foes, kind)
                end
            end
        end
        return foes
    end

    local function publish(run: Run)
        run.enemies = deps.getSnapshots(run.encounterId)
        run.revision += 1
        local boss: TowerService.EnemySnapshot? = nil
        for _, enemy in run.enemies do
            boss = if enemy.isBoss then enemy else boss
        end
        deps.onRunChanged(run.player, {
            version = 1, revision = run.revision, runId = run.id, returnsAt = nil, floor = NO_FLOOR,
            phase = if run.phase == "Combat" and boss then "Boss" else run.phase,
            encounterId = run.encounterId, enemies = run.enemies,
            boss = if boss then { name = boss.archetypeId, health = boss.health, maxHealth = boss.maxHealth } else nil,
        })
    end

    -- What the screen counts: the wave that is here, or the one that comes next.
    local function tell(run: Run)
        local isEmpty = next(run.parts) == nil
        local shown = if isEmpty then Waves.at(run.number + 1, run.level, run.seed) else nil
        local status: Status = {
            number = if shown then run.number + 1 else run.number,
            kind = if shown then shown.kind else run.kind,
            strength = if shown then shown.strength else run.strength,
            nextAt = if isEmpty then run.waveAt else nil,
            cleared = run.cleared, kills = run.kills, startedAt = run.startedAt,
        }
        deps.onStatus(run.player, status)
    end

    local function dropParts(run: Run)
        for id in table.clone(run.parts) do
            run.parts[id] = nil
            deps.clear(id)
        end
    end

    local function finish(run: Run)
        for id, part in run.parts do
            -- A boss may have helpers, and they do not count.
            run.kills += math.max(0, part.count - deps.countAlive(id))
        end
        run.phase, run.endedAt = "Defeat", world.now()
        deps.combat.UnbindEncounter(run.player, run.encounterId)
        dropParts(run)
        publish(run)
        deps.onStatus(run.player, nil)
    end

    local function goHome(run: Run)
        runs[run.player], rooms[run.encounterId] = nil, nil
        deps.combat.SpawnPlayer(run.player)
        world.closeArena(run.encounterId)
        deps.onReturned(run.player, {
            runId = run.id, cleared = run.cleared, kills = run.kills, seconds = math.max(0, run.endedAt - run.startedAt),
        })
    end

    local function startWave(run: Run)
        local number = run.number + 1
        local wave = Waves.at(number, run.level, run.seed)
        local id = `{run.encounterId}#{number}`
        run.parts[id] = { number = number, kind = wave.kind, count = #wave.kinds }
        run.number, run.kind, run.strength, run.waveAt = number, wave.kind, wave.strength, world.now()
        local result = deps.spawn(id, wave.strength, run.seed + number, {
            room = run.encounterId, strength = nil, waves = { Waves.encounter(wave) },
        })
        if not result.ok then
            -- Nobody can be stuck in an empty arena.
            run.parts[id] = nil
            finish(run)
            return
        end
        world.expect(run.encounterId, foesOf(run, number + 1))
        publish(run)
        tell(run)
    end

    local service = {}

    function service.BeginRun(player: Player): Result
        if runs[player] then
            return fail("Conflict")
        elseif deps.combat.GetCombatState(player) == nil or deps.getPower(player) == nil then
            return fail("Unavailable")
        end
        local id = world.newRunId()
        local now = world.now()
        local run: Run = {
            id = id, encounterId = PREFIX .. id, player = player, level = deps.getLevel(player), seed = world.newSeed(),
            phase = "Combat", number = 0, kind = "Wave", strength = 0, waveAt = now + FIRST_WAIT, startedAt = now + FIRST_WAIT,
            endedAt = 0, cleared = 0, kills = 0, parts = {}, enemies = {}, revision = 0,
        }
        world.openArena(run.encounterId, foesOf(run, 1))
        if not world.enterArena(player, run.encounterId) then
            world.closeArena(run.encounterId)
            return fail("Unavailable")
        end
        local bound = deps.combat.BindEncounter(player, run.encounterId)
        if not bound.ok then
            deps.combat.SpawnPlayer(player)
            world.closeArena(run.encounterId)
            return bound
        end
        runs[player], rooms[run.encounterId] = run, run
        publish(run)
        tell(run)
        return { ok = true }
    end

    function service.OnEncounterCleared(encounterId: string)
        local run = runOf(encounterId)
        local part = if run then run.parts[encounterId] else nil
        if not run or not part or run.phase ~= "Combat" then
            return
        end
        run.parts[encounterId] = nil
        deps.clear(encounterId)
        run.kills += part.count
        run.cleared += 1
        deps.combat.Mend(run.player, MENDS[part.kind])
        if next(run.parts) == nil then
            run.waveAt = world.now() + (if part.kind == "Boss" then BOSS_WAIT else WAIT)
        end
        publish(run)
        tell(run)
    end

    function service.OnPlayerDefeated(player: Player, encounterId: string)
        local run = runs[player]
        if run and run.encounterId == encounterId and run.phase == "Combat" then
            finish(run)
        end
    end

    -- After a fall, for somebody who does not want to wait. `runId` comes from the client and may be anything.
    function service.SkipReturn(player: Player, runId: any): Result
        local run = runs[player]
        if not run or run.id ~= runId then
            return fail("Invalid")
        elseif run.phase ~= "Defeat" then
            return fail("WrongPhase")
        end
        goHome(run)
        return { ok = true }
    end

    function service.HandlePlayerLeaving(player: Player)
        local run = runs[player]
        if run then
            runs[player], rooms[run.encounterId] = nil, nil
            if run.phase == "Combat" then
                deps.combat.UnbindEncounter(player, run.encounterId)
            end
            dropParts(run)
            world.closeArena(run.encounterId)
        end
    end

    function service.IsInRun(player: Player): boolean
        return runs[player] ~= nil
    end

    -- How strong the enemies are, as a floor. A sword goes dull by it.
    function service.FloorOf(player: Player): number?
        local run = runs[player]
        return if run then math.max(1, run.strength) else nil
    end

    -- Whom the enemies of a wave are after.
    function service.GetPrey(encounterId: string, isAlive: ((player: Player) -> boolean)?): Player?
        local run = runOf(encounterId)
        return if run and run.phase == "Combat" and (not isAlive or isAlive(run.player)) then run.player else nil
    end

    function service.GetMembers(encounterId: string): { Player }
        local run = runOf(encounterId)
        return if run then { run.player } else {}
    end

    -- Resends the current run, for a client that missed it. False when there is none.
    function service.Publish(player: Player): boolean
        local run = runs[player]
        if run then
            publish(run)
        end
        return run ~= nil
    end

    local function stepRun(run: Run)
        local now = world.now()
        if run.phase == "Defeat" then
            if now >= run.endedAt + DEFEAT_SECONDS then
                goHome(run)
            end
            return
        end
        local enemies = deps.getSnapshots(run.encounterId)
        local isDue = now >= run.waveAt + (if next(run.parts) == nil then 0 else RUSH)
        if isDue and next(run.parts) ~= nil then
            local after = Waves.at(run.number + 1, run.level, run.seed)
            isDue = run.kind ~= "Boss" and after.kind ~= "Boss" and #enemies + #after.kinds <= FIELD
        end
        if isDue then
            startWave(run)
        elseif not TowerService.sameEnemies(run.enemies, enemies) then
            publish(run)
        end
    end

    function service.Step()
        for player, run in table.clone(runs) do
            if runs[player] == run then
                stepRun(run)
            end
        end
    end

    return service
end

return table.freeze({ new = new, owns = owns, FIELD = FIELD })
