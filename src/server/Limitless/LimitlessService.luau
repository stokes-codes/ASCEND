--!strict
-- Limitless: one arena, one to four players, waves until nobody stands. No Roblox. Beside TowerService, which knows nothing of
-- it: no floors, no XP and nothing saved. The enemies are those of the tower, and so are the rules for a team: a wave comes
-- once for every player who stands, as an encounter of its own, and goes with them when they fall. A boss is one enemy with
-- health for all. The fallen are back when the arena is empty, or at once with a revive. When nobody stands, the wave is kept
-- for as long as a revive is on offer. After every fifth wave there is a break with the shop. Everybody picks a power for the
-- run before the first wave, and its attacks open one after the other. Every number is provisional.
local EnemyService = require("../Enemies/EnemyService")
local Gathering = require("../Tower/Gathering")
local TowerService = require("../Tower/TowerService")
local Tuning = require("../Tower/Tuning")
local Waves = require("./Waves")

type Player = any
type Result = TowerService.Result
-- For the player's screen. `nextAt` is when the next wave comes, while the arena is empty. In a break the shop is open.
export type Status = {
    number: number, kind: string, nextAt: number?, cleared: number, kills: number, startedAt: number, strength: number,
    isBreak: boolean,
    -- Somebody in the team still picks a power, and until when they may. `skills` is how many attacks of the own power are
    -- open: 0 before it is picked, and nil where there is nothing to pick.
    isChoosing: boolean, chooseBy: number?, power: string?, skills: number?,
}
-- What a player fights with in a run, whatever they have in the campaign.
export type Loadout = { power: string?, skills: number }
export type Summary = { runId: string, cleared: number, kills: number, seconds: number }
export type World = {
    now: () -> number,
    -- 36 characters: SkipReturn takes nothing else.
    newRunId: () -> string,
    newSeed: () -> number,
    -- `foes` is who comes first, so the screen can load them.
    openArena: (encounterId: string, foes: { string }) -> (),
    expect: (encounterId: string, foes: { string }) -> (),
    -- Whether `enterArena` would work now.
    hasBody: (player: Player) -> boolean,
    -- False while the character is missing or still loading. `place` is the player's number in the team.
    enterArena: (player: Player, encounterId: string, place: number) -> boolean,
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
    -- Like BindEncounter, with teammates in the same room.
    join: (player: Player, encounterId: string) -> Result,
    -- For how many players a boss is strong.
    setStrength: (encounterId: string, strength: number) -> (),
    -- nil when the player does not wait for a team any more.
    onWaiting: (player: Player, waiting: Gathering.Waiting?) -> (),
    -- Takes the enemies of an encounter away without beating them, and brings them back as they were.
    withdraw: (encounterId: string) -> (),
    giveBack: (encounterId: string) -> (),
    offersRevive: (player: Player) -> boolean,
    -- After a fall, and once the player stands in the arena again.
    onChanged: (player: Player, state: "Down" | "Fighting") -> (),
    pay: (player: Player, transactionId: string, gold: number) -> (),
    clear: (encounterId: string) -> (),
    countAlive: (encounterId: string) -> number,
    getSnapshots: (room: string) -> { TowerService.EnemySnapshot },
    getLevel: (player: Player) -> number,
    onRunChanged: (player: Player, snapshot: TowerService.RunSnapshot) -> (),
    onStatus: (player: Player, status: Status?) -> (),
    -- What there is to pick from. Without it nobody picks and everybody keeps the power they came with.
    powers: { string }?,
    -- `LoadoutOf` has another power for this player.
    onPower: ((player: Player) -> ())?,
    -- The run is over and the player is on the way back to the Sanctuary.
    onReturned: (player: Player, summary: Summary) -> (),
    -- Optional single-wave boost card hooks.
    onWaveCleared: ((player: Player, clearedWave: number, nextWave: number, nextStrength: number) -> ())?,
    onWaveStarted: ((player: Player, wave: number, strength: number) -> ())?,
}
-- One wave for one player, or a boss for all. `left` is how many lived when it was taken away for a while.
type Part = { wave: number, kind: string, count: number, owner: Member?, left: number? }
type Member = {
    player: Player,
    -- The number in the team. It stays the same.
    place: number,
    -- Arriving: a new character is on its way back into the arena.
    state: "Fighting" | "Down" | "Arriving",
    fellAt: number,
    arriveBy: number,
    power: string?,
}
type Run = {
    id: string, encounterId: string, members: { Member }, level: number, seed: number, phase: "Combat" | "Held" | "Defeat",
    -- `serial` counts the encounters, so every one has an ID of its own.
    number: number, serial: number, kind: string, strength: number, waveAt: number, startedAt: number, endedAt: number,
    cleared: number, kills: number, parts: { [string]: Part }, enemies: { TowerService.EnemySnapshot }, revision: number,
    -- Since when nobody stands. Held is until when a revive can still bring the run back, and at most until `holdsUntil`.
    idleSince: number?, heldUntil: number, holdsUntil: number,
    -- In a break: who is in the shop, who wants to go on, and how long a team waits for the shop at most.
    browsing: { [Player]: boolean }, ready: { [Player]: boolean }, shopsUntil: number,
    -- Before the first wave, until everybody has a power.
    isChoosing: boolean, chooseBy: number?,
}

local PREFIX = "Limitless:"
local SIZES: { [string]: number } = { Limitless = 1, LimitlessDuo = 2, LimitlessTrio = 3, LimitlessSquad = 4 }
-- The most enemies in the arena for each player who stands. A wave that does not fit waits.
local FIELD = 8
-- Before the first wave and between two waves. Joshua wants little waiting. Provisional.
local FIRST_WAIT, WAIT = 3, 3
-- The break after every fifth wave, so after every elite and every boss, and how much longer a team waits for an open shop.
local BREAK_EVERY, BREAK_SECONDS, SHOP_SECONDS = 5, 30, 30
-- Once everybody wants to go on, or the shop closes.
local READY_SECONDS = 3
-- How long a team waits for the last ones to pick a power, once the first one has. Alone there is no limit.
local CHOOSE_SECONDS = 30
-- One attack from the start, one more after this many waves each, and how many there are.
local SKILL_EVERY, SKILLS = 5, 4
-- For everybody who stands when a wave is beaten. Five waves pay for one chest.
local GOLD: { [string]: number } = { Wave = 10, Elite = 25, Boss = 60 }
-- After this long the next wave comes into the one that is still there. Never next to a boss or before a break.
local RUSH = 45
-- The share of the health that a cleared wave gives back.
local MENDS: { [string]: number } = { Wave = 0.25, Elite = 0.6, Boss = 1 }
local DEFEAT_SECONDS = 2
-- How long a new character may take. After that the player goes home and the others go on.
local ARRIVE_SECONDS = 10
-- A boss turns to somebody else after this long.
local PREY_SECONDS = 6
-- Snapshots count floors. This is none, so no scene, lesson or room of the tower answers to it.
local NO_FLOOR = 0

local function fail(reason: any): Result
    return { ok = false, reason = reason }
end

-- Whether an encounter or a part of one belongs to Limitless.
local function owns(encounterId: string): boolean
    return string.sub(encounterId, 1, #PREFIX) == PREFIX
end

-- Whether a way to play is one of these.
local function isMode(modeId: any): boolean
    return type(modeId) == "string" and SIZES[modeId] ~= nil
end

local function countOf(run: Run, state: string): number
    local found = 0
    for _, member in run.members do
        found += if member.state == state then 1 else 0
    end
    return found
end

-- Whether the last wave before a break was the latest one.
local function isLast(run: Run): boolean
    return run.number > 0 and run.number % BREAK_EVERY == 0
end

local function isBreak(run: Run): boolean
    return run.phase == "Combat" and isLast(run) and next(run.parts) == nil
end

local function skillsOf(run: Run, member: Member): number
    return if member.power then math.min(SKILLS, 1 + run.cleared // SKILL_EVERY) else 0
end

local function new(world: World, deps: Dependencies)
    local powers = deps.powers
    local runs: { [Player]: Run } = {}
    local rooms: { [string]: Run } = {}

    local function runOf(encounterId: string): Run?
        return rooms[(string.gsub(encounterId, "#%d+$", ""))]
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

    local function send(run: Run, member: Member)
        local boss: TowerService.EnemySnapshot? = nil
        for _, enemy in run.enemies do
            boss = if enemy.isBoss then enemy else boss
        end
        -- Until they really stand in the arena again.
        local phase: any = if run.phase ~= "Combat" or member.state ~= "Fighting" then "Defeat" elseif boss then "Boss" else "Combat"
        deps.onRunChanged(member.player, {
            version = 1, revision = run.revision, runId = run.id, returnsAt = if run.phase == "Held" then run.heldUntil else nil, floor = NO_FLOOR, phase = phase,
            encounterId = run.encounterId, enemies = run.enemies,
            boss = if boss then { name = boss.archetypeId, health = boss.health, maxHealth = boss.maxHealth } else nil,
        })
    end

    local function publish(run: Run)
        run.enemies = deps.getSnapshots(run.encounterId)
        run.revision += 1
        for _, member in table.clone(run.members) do
            send(run, member)
        end
    end

    -- What the screen counts: the wave that is here, or the one that comes next.
    local function tell(run: Run)
        local isEmpty = next(run.parts) == nil
        local shown = if isEmpty then Waves.at(run.number + 1, run.level, run.seed) else nil
        local kind: string = if shown then shown.kind else run.kind
        for _, member in table.clone(run.members) do
            deps.onStatus(member.player, {
                number = if shown then run.number + 1 else run.number,
                kind = kind,
                strength = if shown then shown.strength else run.strength,
                nextAt = if isEmpty and not run.isChoosing then run.waveAt else nil,
                cleared = run.cleared, kills = run.kills, startedAt = run.startedAt, isBreak = isBreak(run),
                isChoosing = run.isChoosing, chooseBy = if run.isChoosing and #run.members > 1 then run.chooseBy else nil,
                power = member.power, skills = if powers then skillsOf(run, member) else nil,
            })
        end
    end

    local function dropPart(run: Run, id: string)
        local part = run.parts[id]
        -- A boss may have helpers, and they do not count.
        run.kills += math.max(0, part.count - (part.left or deps.countAlive(id)))
        run.parts[id] = nil
        deps.clear(id)
    end

    local function finish(run: Run)
        run.phase, run.endedAt = "Defeat", run.idleSince or world.now()
        for _, member in run.members do
            if member.state == "Fighting" then
                deps.combat.UnbindEncounter(member.player, run.encounterId)
            end
        end
        for id in table.clone(run.parts) do
            dropPart(run, id)
        end
        publish(run)
        for _, member in run.members do
            deps.onStatus(member.player, nil)
        end
    end

    local function setPower(member: Member, power: string)
        member.power = power
        if deps.onPower then
            deps.onPower(member.player)
        end
    end

    -- The countdown starts once everybody has a power. True while it has to wait.
    local function stepChoice(run: Run): boolean
        local list = powers
        if not run.isChoosing or not list then
            return false
        end
        local now = world.now()
        local isLate = run.chooseBy ~= nil and now >= run.chooseBy and #run.members > 1
        for _, member in run.members do
            if not member.power then
                if not isLate then
                    return true
                end
                setPower(member, list[1])
            end
        end
        run.isChoosing = false
        run.waveAt, run.startedAt = now + FIRST_WAIT, now + FIRST_WAIT
        tell(run)
        return false
    end

    -- Ends a break early once everybody wants that.
    local function goOnTogether(run: Run)
        for _, member in run.members do
            if not run.ready[member.player] then
                return
            end
        end
        run.waveAt = math.min(run.waveAt, world.now() + READY_SECONDS)
        tell(run)
    end

    -- Takes a player out of a run. The last one closes the arena.
    local function remove(run: Run, member: Member)
        runs[member.player] = nil
        run.browsing[member.player], run.ready[member.player] = nil, nil
        table.remove(run.members, table.find(run.members, member))
        if isBreak(run) then
            -- They may have been the only one the others waited for.
            goOnTogether(run)
        end
    end

    local function closeEmpty(run: Run)
        if #run.members == 0 and rooms[run.encounterId] == run then
            for id in table.clone(run.parts) do
                dropPart(run, id)
            end
            rooms[run.encounterId] = nil
            world.closeArena(run.encounterId)
        end
    end

    local function goHome(run: Run, member: Member)
        local player = member.player
        local endedAt = if run.phase == "Defeat" then run.endedAt else run.idleSince or world.now()
        remove(run, member)
        deps.combat.SpawnPlayer(player)
        closeEmpty(run)
        if run.phase ~= "Defeat" then
            deps.onStatus(player, nil)
        end
        deps.onReturned(player, {
            runId = run.id, cleared = run.cleared, kills = run.kills,
            seconds = if run.isChoosing then 0 else math.max(0, endedAt - run.startedAt),
        })
    end

    -- One wave is beaten when nothing of it is left, whoever did it.
    local function settleWave(run: Run, wave: number, kind: string)
        for _, part in run.parts do
            if part.wave == wave then
                return
            end
        end
        run.cleared += 1
        local offerNext = run.number == wave
        local nextWave = wave + 1
        local nextStrength = if offerNext then Waves.at(nextWave, run.level, run.seed).strength else run.strength
        for _, member in run.members do
            if member.state == "Fighting" then
                deps.combat.Mend(member.player, MENDS[kind])
                deps.pay(member.player, `{run.id}-W{wave}`, GOLD[kind])
                if deps.onWaveCleared and offerNext then
                    deps.onWaveCleared(member.player, wave, nextWave, nextStrength)
                end
            end
        end
        if next(run.parts) == nil then
            run.waveAt = world.now() + (if isLast(run) then BREAK_SECONDS else WAIT)
            run.shopsUntil = run.waveAt + SHOP_SECONDS
            table.clear(run.browsing)
            table.clear(run.ready)
        end
    end

    -- What came for a player goes with them. When nobody stands any more, everything is kept for whoever gets up.
    local function takeAway(run: Run, member: Member)
        local standing = countOf(run, "Fighting")
        if standing == 0 then
            run.idleSince = world.now()
            for id, part in run.parts do
                part.left = deps.countAlive(id)
                deps.withdraw(id)
            end
            return
        end
        for id, part in table.clone(run.parts) do
            if part.owner == member then
                dropPart(run, id)
                settleWave(run, part.wave, part.kind)
            elseif not part.owner then
                deps.setStrength(id, standing)
            end
        end
    end

    -- A player stands in the arena again.
    local function comeBack(run: Run, member: Member)
        member.state = "Fighting"
        local since = run.idleSince
        run.idleSince = nil
        if since then
            -- Lying there is no time in the fight.
            local away = world.now() - since
            run.waveAt += away
            run.startedAt += away
            run.shopsUntil += away
            run.chooseBy = if run.chooseBy then run.chooseBy + away else nil
        end
        for id, part in run.parts do
            if not part.owner then
                deps.setStrength(id, countOf(run, "Fighting"))
            end
            if part.left then
                part.left = nil
                part.owner = if part.owner then member else nil
                deps.giveBack(id)
            end
        end
        deps.onChanged(member.player, "Fighting")
        publish(run)
        tell(run)
    end

    -- Nobody stands. Somebody who can still buy a revive keeps the run for a while.
    local function hold(run: Run): boolean
        for _, member in run.members do
            if deps.offersRevive(member.player) then
                local now = world.now()
                run.phase, run.heldUntil, run.holdsUntil = "Held", now + Tuning.reviveSeconds, now + Tuning.holdSeconds
                publish(run)
                for _, other in run.members do
                    deps.onStatus(other.player, nil)
                end
                return true
            end
        end
        return false
    end

    -- After somebody fell or left.
    local function settle(run: Run)
        if #run.members == 0 then
            closeEmpty(run)
        elseif run.phase == "Combat" and countOf(run, "Fighting") == 0 and countOf(run, "Arriving") == 0 then
            if not hold(run) then
                finish(run)
            end
        else
            publish(run)
            if run.phase == "Combat" then
                tell(run)
            end
        end
    end

    local function startWave(run: Run)
        local number = run.number + 1
        local wave = Waves.at(number, run.level, run.seed)
        local standing: { Member } = {}
        for _, member in run.members do
            if member.state == "Fighting" then
                table.insert(standing, member)
            end
        end
        run.number, run.kind, run.strength, run.waveAt = number, wave.kind, wave.strength, world.now()
        local isShared = wave.kind == "Boss"
        for index, member in standing do
            if isShared and index > 1 then
                break
            end
            run.serial += 1
            local id = `{run.encounterId}#{run.serial}`
            run.parts[id] = { wave = number, kind = wave.kind, count = #wave.kinds, owner = if isShared then nil else member }
            local result = deps.spawn(id, wave.strength, run.seed + run.serial, {
                room = run.encounterId, strength = if isShared then #standing else nil, waves = { Waves.encounter(wave) },
            })
            if not result.ok then
                -- Nobody can be stuck in an empty arena.
                run.parts[id] = nil
                finish(run)
                return
            end
        end
        world.expect(run.encounterId, foesOf(run, number + 1))
        if deps.onWaveStarted then
            for _, member in standing do
                deps.onWaveStarted(member.player, number, wave.strength)
            end
        end
        publish(run)
        tell(run)
    end

    local function start(players: { Player }): Result
        local id = world.newRunId()
        local now = world.now()
        local level = 0
        for _, player in players do
            level += deps.getLevel(player)
        end
        local run: Run = {
            id = id, encounterId = PREFIX .. id, members = {}, level = math.max(1, math.floor(level / #players)), seed = world.newSeed(),
            phase = "Combat", number = 0, serial = 0, kind = "Wave", strength = 0, waveAt = now + FIRST_WAIT, startedAt = now + FIRST_WAIT,
            endedAt = 0, cleared = 0, kills = 0, parts = {}, enemies = {}, revision = 0, idleSince = nil, heldUntil = 0, holdsUntil = 0, browsing = {}, ready = {},
            shopsUntil = 0, isChoosing = powers ~= nil, chooseBy = nil,
        }
        world.openArena(run.encounterId, foesOf(run, 1))
        local refusal: Result = fail("Unavailable")
        -- Whoever cannot come in stays in the lobby, and the others fight without them.
        for place, player in players do
            if world.enterArena(player, run.encounterId, place) then
                local bound = if #players > 1 then deps.join(player, run.encounterId) else deps.combat.BindEncounter(player, run.encounterId)
                if bound.ok then
                    table.insert(run.members, { player = player, place = place, state = "Fighting", fellAt = 0, arriveBy = 0, power = nil } :: Member)
                    runs[player] = run
                else
                    refusal = bound
                    deps.combat.SpawnPlayer(player)
                end
            end
        end
        if #run.members == 0 then
            world.closeArena(run.encounterId)
            return refusal
        end
        rooms[run.encounterId] = run
        publish(run)
        tell(run)
        if powers and deps.onPower then
            -- The power of the campaign stays outside. Last, so the screen knows already that this is a run.
            for _, member in run.members do
                deps.onPower(member.player)
            end
        end
        return { ok = true }
    end

    -- A power is not needed to come in: everybody picks one in the arena.
    local function isReady(player: Player): boolean
        return deps.combat.GetCombatState(player) ~= nil
    end
    local gathering = Gathering.new({
        sizes = SIZES, isReady = isReady, hasBody = world.hasBody, onWaiting = deps.onWaiting,
        start = function(team: { Player }): Result
            return start(team)
        end,
    })

    local service = {}

    -- Alone it starts at once. The others wait until enough players chose the same, and "Cancel" stops waiting.
    function service.BeginRun(player: Player, modeId: any): Result
        local mode = if modeId == nil then "Limitless" else modeId
        if mode == "Cancel" then
            return if gathering.Leave(player) then { ok = true } else fail("WrongPhase")
        elseif Gathering.isAct(mode) then
            return gathering.Act(player, mode)
        elseif not isMode(mode) then
            return fail("Invalid")
        elseif runs[player] then
            return fail("Conflict")
        elseif not isReady(player) then
            return fail("Unavailable")
        end
        return gathering.Join(player, mode)
    end

    -- For this run only. `power` comes from the client and may be anything.
    function service.ChoosePower(player: Player, power: any): Result
        local run, member = memberOf(player)
        if not run or not member or not powers or run.phase ~= "Combat" then
            return fail("WrongPhase")
        elseif member.power then
            return fail("Conflict")
        elseif not table.find(powers, power) then
            return fail("Invalid")
        end
        setPower(member, power)
        run.chooseBy = run.chooseBy or world.now() + CHOOSE_SECONDS
        if stepChoice(run) then
            tell(run)
        end
        return { ok = true }
    end

    -- nil outside of Limitless, and where nobody picks.
    function service.LoadoutOf(player: Player): Loadout?
        local run, member = memberOf(player)
        return if run and member and powers then { power = member.power, skills = skillsOf(run, member) } else nil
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
        settleWave(run, part.wave, part.kind)
        publish(run)
        tell(run)
    end

    function service.OnPlayerDefeated(player: Player, encounterId: string)
        local run, member = memberOf(player)
        if not run or not member or run.encounterId ~= encounterId or run.phase ~= "Combat" or member.state ~= "Fighting" then
            return
        end
        member.state, member.fellAt = "Down", world.now()
        deps.combat.UnbindEncounter(player, encounterId)
        takeAway(run, member)
        deps.onChanged(player, "Down")
        settle(run)
    end

    -- Gets a fallen player up, also in the middle of a wave.
    function service.Revive(player: Player): Result
        local run, member = memberOf(player)
        if not run or not member or member.state ~= "Down" or run.phase == "Defeat" then
            return fail("WrongPhase")
        end
        run.phase = "Combat"
        member.state, member.arriveBy = "Arriving", world.now() + ARRIVE_SECONDS
        deps.combat.SpawnPlayer(player)
        publish(run)
        return { ok = true }
    end

    -- The purchase window is open, so the countdown waits for it, but not forever.
    function service.HoldRevive(player: Player)
        local run = runs[player]
        if run and run.phase == "Held" then
            run.heldUntil = math.max(run.heldUntil, run.holdsUntil)
            publish(run)
        end
    end

    -- Only in a break, and only for somebody who stands there.
    function service.IsShopOpen(player: Player): boolean
        local run, member = memberOf(player)
        return run ~= nil and member ~= nil and member.state == "Fighting" and isBreak(run)
    end

    -- An open shop holds the next wave.
    function service.Browse(player: Player, isOpen: boolean)
        local run = runs[player]
        if not run or not service.IsShopOpen(player) then
            return
        end
        if isOpen then
            run.browsing[player] = true
        elseif run.browsing[player] then
            run.browsing[player] = nil
            -- A moment to put things away, but a team waits no longer than for a shop that stayed open.
            run.waveAt = math.max(run.waveAt, math.min(world.now() + READY_SECONDS, if #run.members > 1 then run.shopsUntil else math.huge))
            tell(run)
        end
    end

    -- After a fall, for somebody who does not want to wait, and in a break to go on. `runId` comes from the client and may be
    -- anything.
    function service.SkipReturn(player: Player, runId: any): Result
        local run, member = memberOf(player)
        if not run or not member or run.id ~= runId then
            return fail("Invalid")
        elseif service.IsShopOpen(player) then
            run.ready[player], run.browsing[player] = true, nil
            goOnTogether(run)
            return { ok = true }
        elseif run.phase ~= "Defeat" and member.state ~= "Down" then
            return fail("WrongPhase")
        end
        goHome(run, member)
        return { ok = true }
    end

    function service.HandlePlayerLeaving(player: Player)
        gathering.Leave(player)
        local run, member = memberOf(player)
        if not run or not member then
            return
        end
        local wasFighting = run.phase == "Combat" and member.state == "Fighting"
        if wasFighting then
            deps.combat.UnbindEncounter(player, run.encounterId)
        end
        remove(run, member)
        if wasFighting and #run.members > 0 then
            takeAway(run, member)
        end
        settle(run)
    end

    function service.IsInRun(player: Player): boolean
        return runs[player] ~= nil
    end

    -- How strong the enemies are, as a floor. A sword goes dull by it.
    function service.FloorOf(player: Player): number?
        local run = runs[player]
        return if run then math.max(1, run.strength) else nil
    end

    -- nil outside of Limitless.
    function service.StateOf(player: Player): string?
        local _, member = memberOf(player)
        return if member then member.state else nil
    end

    -- What came for this player alone, joined by commas: a wave may come into the one before it.
    function service.PartsOf(player: Player): string?
        local run, member = memberOf(player)
        local ids: { string } = {}
        for id, part in (if run then run.parts else {}) :: { [string]: Part } do
            if part.owner == member then
                table.insert(ids, id)
            end
        end
        table.sort(ids)
        return if #ids > 0 then table.concat(ids, ",") else nil
    end

    -- Whom an encounter came for, as the number in the team. A boss counts as the first one's.
    function service.PlaceOf(encounterId: string): number
        local run = runOf(encounterId)
        local part = if run then run.parts[encounterId] else nil
        return if part and part.owner then part.owner.place else 1
    end

    -- Everybody who stands in the arena and can be hit there.
    function service.GetStanding(encounterId: string): { Player }
        local run = runOf(encounterId)
        local players: { Player } = {}
        for _, member in (if run and run.phase == "Combat" then run.members else {}) :: { Member } do
            if member.state == "Fighting" then
                table.insert(players, member.player)
            end
        end
        return players
    end

    -- Whom the enemies of a part are after. A boss turns to somebody else now and then.
    function service.GetPrey(encounterId: string, isAlive: ((player: Player) -> boolean)?): Player?
        local run = runOf(encounterId)
        local part = if run then run.parts[encounterId] else nil
        local owner = if part then part.owner else nil
        local found: { Player } = {}
        for _, player in service.GetStanding(encounterId) do
            if (not owner or owner.player == player) and (not isAlive or isAlive(player)) then
                table.insert(found, player)
            end
        end
        return if #found > 0 then found[math.floor(world.now() / PREY_SECONDS) % #found + 1] else nil
    end

    -- Everybody in the run, also the fallen.
    function service.GetMembers(encounterId: string): { Player }
        local run = runOf(encounterId)
        local players: { Player } = {}
        for _, member in (if run then run.members else {}) :: { Member } do
            table.insert(players, member.player)
        end
        return players
    end

    -- Resends the current run, for a client that missed it. False when there is none.
    function service.Publish(player: Player): boolean
        local run = runs[player]
        if run then
            publish(run)
        end
        return run ~= nil
    end

    -- Brings the fallen back while the arena is empty. True while the next wave has to wait for one of them.
    local function stepFallen(run: Run): boolean
        local now = world.now()
        local isWaiting = false
        for _, member in table.clone(run.members) do
            if member.state == "Down" and next(run.parts) == nil then
                isWaiting = true
                -- The fall has a moment for itself.
                if now >= member.fellAt + DEFEAT_SECONDS then
                    member.state, member.arriveBy = "Arriving", now + ARRIVE_SECONDS
                    deps.combat.SpawnPlayer(member.player)
                end
            elseif member.state == "Arriving" then
                isWaiting = true
                if world.enterArena(member.player, run.encounterId, member.place) and deps.join(member.player, run.encounterId).ok then
                    comeBack(run, member)
                elseif now >= member.arriveBy then
                    goHome(run, member)
                    settle(run)
                end
            end
        end
        return isWaiting
    end

    -- Whether the next wave waits for somebody in the shop. Alone there is no limit.
    local function isShopping(run: Run, now: number): boolean
        return isBreak(run) and next(run.browsing) ~= nil and (#run.members == 1 or now < run.shopsUntil)
    end

    local function stepRun(run: Run)
        local now = world.now()
        if run.phase == "Held" and now >= run.heldUntil then
            finish(run)
        end
        if run.phase == "Defeat" then
            if now >= run.endedAt + DEFEAT_SECONDS then
                for _, member in table.clone(run.members) do
                    if runs[member.player] == run then
                        goHome(run, member)
                    end
                end
            end
            return
        elseif run.phase == "Held" then
            -- Only a revive goes on from here, also when the arena is empty.
            return
        end
        local isWaiting = stepFallen(run)
        if #run.members == 0 or run.phase ~= "Combat" or stepChoice(run) then
            return
        end
        local enemies = deps.getSnapshots(run.encounterId)
        local isEmpty = next(run.parts) == nil
        local isDue = not isWaiting and countOf(run, "Fighting") > 0 and not isShopping(run, now) and now >= run.waveAt + (if isEmpty then 0 else RUSH)
        if isDue and not isEmpty then
            local after = Waves.at(run.number + 1, run.level, run.seed)
            local standing = countOf(run, "Fighting")
            isDue = not isLast(run) and after.kind ~= "Boss" and #enemies + #after.kinds * standing <= FIELD * standing
        end
        if isDue then
            startWave(run)
        elseif not TowerService.sameEnemies(run.enemies, enemies) then
            publish(run)
        end
    end

    function service.Step()
        local stepped: { [Run]: boolean } = {}
        for player, run in table.clone(runs) do
            if runs[player] == run and not stepped[run] then
                stepped[run] = true
                stepRun(run)
            end
        end
        gathering.Step()
    end

    return service
end

return table.freeze({ new = new, owns = owns, isMode = isMode, SIZES = table.freeze(SIZES), FIELD = FIELD, BREAK_SECONDS = BREAK_SECONDS, SHOP_SECONDS = SHOP_SECONDS,
    SKILL_EVERY = SKILL_EVERY,
    GOLD = table.freeze(GOLD),
})
