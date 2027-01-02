--!strict
-- Passive composition. The caller supplies C11, C22 readiness and existing remotes.
local Players = game:GetService("Players")
local Types = require(game:GetService("ReplicatedStorage").ASCEND.Types)
local CombatWiring = require(script.Parent.CombatWiring)
local EncounterWiring = require(script.Parent.EncounterWiring)
local TowerRuntime = require(script.Parent.Tower.Roblox.TowerRuntime)
local LimitlessRuntime = require(script.Parent.Limitless.Roblox.LimitlessRuntime)
local SkipReturnAdapter = require(script.Parent.Network.SkipReturnAdapter)
local EndingAdapter = require(script.Parent.Network.EndingAdapter)
local SkipFloorAdapter = require(script.Parent.Network.SkipFloorAdapter)
local PlayerSpawn = require(script.Parent.PlayerSpawn)
local ReviveWiring = require(script.Parent.ReviveWiring)
local SkipAheadWiring = require(script.Parent.SkipAheadWiring)
local Services = require(script.Parent.ServiceTypes)
local WaitMarks = require(script.Parent.Tower.WaitMarks)

export type Dependencies = CombatWiring.PlayerDependencies & {
    grantEncounterRewards: (Player, string, number, number) -> Services.Result,
    getLevel: ((Player) -> number)?,
    CombatTell: RemoteEvent,
    RunChanged: RemoteEvent,
    SkipReturn: RemoteEvent,
    -- Both or neither. Without them Floor 100 ends like the last floor of a shorter run.
    ChooseEnding: RemoteEvent?,
    onEnding: ((Player, string) -> ())?,
    -- Lets admins jump to another floor.
    SkipFloor: RemoteEvent?,
    -- The paid skip of one floor. Needs Revive, which reads the receipts.
    SkipAhead: RemoteEvent?,
    -- Teams and revives, with the folder that holds the remotes. Without them everybody climbs alone.
    Revive: RemoteEvent?,
    network: Folder?,
    -- After a run, once the player is back and has a new snapshot.
    onReturned: ((Player) -> ())?,
    -- The powers to pick from at the start of a Limitless run, and the attacks that so many waves opened. Without it
    -- everybody fights there with the power and the attacks of the campaign.
    picks: { powers: { string }, open: (powerId: string?, count: number) -> { [string]: any } }?,
    -- Optional single-floor / single-wave boost card hooks.
    boons: {
        offer: (player: Player, mode: "Campaign" | "Limitless", targetFloor: number, targetWave: number) -> (),
        activate: (player: Player, mode: "Campaign" | "Limitless", floor: number, wave: number) -> (),
        expire: (player: Player) -> (),
        clear: (player: Player) -> (),
    }?,
    -- Optional first-time pre-lobby prologue hooks.
    isLearning: ((Player, number) -> boolean)?,
    prologue: {
        onJoin: (player: Player) -> boolean,
        isActive: (player: Player) -> boolean,
        onFloorCleared: (player: Player, clearedFloor: number) -> boolean,
    }?,
}
-- How often teammates see each other's health.
local VITALS_SECONDS = 0.2

local function create(deps: Dependencies)
    assert(type(deps.grantEncounterRewards) == "function", "Missing C11 grant adapter")
    local function checkRemote(remote: RemoteEvent, name: string)
        assert(remote and remote:IsA("RemoteEvent") and remote.Name == name, "Invalid remote " .. name)
    end
    checkRemote(deps.CombatTell, "CombatTell")
    checkRemote(deps.RunChanged, "RunChanged")
    checkRemote(deps.SkipReturn, "SkipReturn")
    local chooseEnding = deps.ChooseEnding
    assert((chooseEnding ~= nil) == (deps.onEnding ~= nil), "An ending needs its remote and its handler")
    if chooseEnding then
        checkRemote(chooseEnding, "ChooseEnding")
    end

    -- Runtime constructors never invoke their hooks before registration.
    local tower: TowerRuntime.Runtime
    local isFighting: (Player) -> boolean
    -- In a Limitless run a player has the power of that run. Everywhere else the power of the campaign.
    local picks = deps.picks
    local limitlessRun: typeof(LimitlessRuntime.create({} :: LimitlessRuntime.Hooks))? = nil
    local function loadoutOf(player: Player): { power: string?, skills: number }?
        return if limitlessRun then limitlessRun.loadoutOf(player) else nil
    end
    local function getPower(player: Player): Types.PowerId?
        local loadout = loadoutOf(player)
        return if loadout then loadout.power :: any else deps.getPower(player)
    end
    local campaignSkills = deps.getSkills
    local getSkills = if campaignSkills then function(player: Player): { [string]: any }
        local loadout = loadoutOf(player)
        return if loadout and picks then picks.open(loadout.power, loadout.skills) else campaignSkills(player)
    end else nil
    local encounters = EncounterWiring.create({
        data = deps.data, progression = deps.progression, getPower = getPower, getBoost = deps.getBoost,
        getBoon = deps.getBoon,
        getSkills = getSkills, onDeed = deps.onDeed,
        CombatAction = deps.CombatAction, ActionRejected = deps.ActionRejected,
        StateChanged = deps.StateChanged,
        getSpawnPoints = function(id, floor) return tower.getSpawnPoints(id, floor) end,
        onPlayerDefeated = function(player, id) tower.onPlayerDefeated(player, id) end,
        onCleared = function(id) tower.onEncounterCleared(id) end,
        onTell = function(id, tell)
            local message: Types.CombatTell = {
                sourceId = tell.sourceId, tellId = tell.tellId,
                duration = tell.duration, startedAt = tell.startedAt,
            }
            -- Teammates see every warning, also when they only watch.
            for _, player in tower.getMembers(id) do
                if player.Parent == Players then
                    deps.CombatTell:FireClient(player, message)
                end
            end
        end,
        getPrey = function(id) return tower.getPrey(id, isFighting) end,
        getStanding = if deps.Revive then function(id: string): { Player }
            local standing: { Player } = {}
            for _, player in tower.getStanding(id) do
                if isFighting(player) then
                    table.insert(standing, player)
                end
            end
            return standing
        end else nil,
        getRoom = function(id) return tower.getRoom(id) end,
        isLearning = deps.isLearning,
        yard = if deps.Revive and #TowerRuntime.dummies > 0 then {
            places = TowerRuntime.dummies,
            mayPractise = function(player: Player, isOn: boolean): boolean
                return not tower.isInRun(player) and tower.isInYard(player, isOn)
            end,
        } else nil,
    })
    local combat = encounters.combat
    isFighting = combat.isFighting
    local revive: typeof(ReviveWiring.create({} :: ReviveWiring.Dependencies))? = nil
    local ahead: typeof(SkipAheadWiring.create({} :: SkipAheadWiring.Dependencies))? = nil
    if deps.Revive and deps.network then
        if deps.SkipAhead then
            ahead = SkipAheadWiring.create({
                SkipAhead = deps.SkipAhead, network = deps.network,
                mayPass = function(player) return tower.mayPass(player) end,
                floorOf = function(player) return tower.floorOf(player) end,
                pass = function(player) return { ok = tower.pass(player).ok } end,
            })
        end
        revive = ReviveWiring.create({
            Revive = deps.Revive, network = deps.network,
            stateOf = function(player) return tower.stateOf(player) end,
            revive = function(player) return { ok = tower.revive(player).ok } end,
            protect = combat.protect,
            hold = function(player) tower.holdRevive(player) end,
            others = if ahead then { [ahead.product] = ahead.receive } else nil,
        })
    end
    -- For the HUD: who climbs together, who is down and who still waits. Attributes, so a late client sees them too.
    local function forgetTeam(player: Player)
        player:SetAttribute("RunId", nil)
        player:SetAttribute("Fallen", nil)
        player:SetAttribute("Part", nil)
        player:SetAttribute("Health", nil)
        player:SetAttribute("MaxHealth", nil)
    end
    local teams: TowerRuntime.Teams? = nil
    if revive then
        local offers, changed = revive.offers, revive.changed
        teams = {
            spawn = encounters.teams.spawn, hasBoss = encounters.teams.hasBoss, withdraw = encounters.teams.withdraw,
            giveBack = encounters.teams.giveBack, setStrength = encounters.teams.setStrength,
            join = combat.join, offersRevive = offers, onChanged = changed,
            onWaiting = WaitMarks.write,
        }
    end
    -- Tower and Limitless count their snapshots on their own, and the HUD drops a number that it has passed.
    local revisions: { [Player]: number } = {}
    local function sendRun(player: Player, snapshot: Types.RunChanged)
        local message = table.clone(snapshot)
        message.revision = (revisions[player] or 0) + 1
        revisions[player] = message.revision
        deps.RunChanged:FireClient(player, message)
    end
    local function grant(player: Player, id: string, xp: number, gold: number): Services.Result
        local result = deps.grantEncounterRewards(player, id, xp, gold)
        -- Match Tower's settled outcomes. A HUD error must never retry a payment.
        if result.ok or result.reason == "Duplicate" then
            local sent = pcall(combat.publish, player)
            if not sent then warn("[ASCEND] Reward snapshot failed") end
        end
        return result
    end
    tower = TowerRuntime.create({
        combat = combat.service, isLoading = combat.isLoading, enemies = encounters.enemies,
        getSnapshots = encounters.getSnapshots, getPower = getPower, getLevel = deps.getLevel,
        grantEncounterRewards = grant,
        onRunChanged = function(player, snapshot: Types.RunChanged)
            if player.Parent == Players then
                if snapshot.phase == "Cleared" then
                    combat.holdVictoryCharacter(player)
                    if teams then
                        local best = player:GetAttribute("ClearedFloor")
                        player:SetAttribute("ClearedFloor", math.max(snapshot.floor, if type(best) == "number" then best else 0))
                    end
                end
                if teams then
                    player:SetAttribute("RunId", snapshot.runId)
                    player:SetAttribute("Part", tower.partOf(player))
                    player:SetAttribute("Fallen", tower.stateOf(player) ~= "Fighting")
                end
                sendRun(player, snapshot)
            end
        end,
        onReturned = function(player)
            if teams then forgetTeam(player) end
            if deps.boons then deps.boons.clear(player) end
            combat.publish(player)
            if deps.onReturned then deps.onReturned(player) end
        end,
        onEnding = deps.onEnding, teams = teams, prologue = deps.prologue,
        onFloorCleared = if deps.boons then function(player: Player, _clearedFloor: number, nextFloor: number?)
            deps.boons.expire(player)
            if nextFloor then
                deps.boons.offer(player, "Campaign", nextFloor, 0)
            end
        end else nil,
        onFloorStarted = if deps.boons then function(player: Player, floor: number)
            deps.boons.activate(player, "Campaign", floor, 0)
        end else nil,
        onCheckpoint = if teams then function(player: Player, floor: number?, isFresh: boolean)
            player:SetAttribute("Checkpoint", floor)
            player:SetAttribute("StartsFresh", if isFresh then true else nil)
        end else nil,
    })
    local components = table.clone(encounters.components)
    table.insert(components, tower.component)
    if teams then
        local limitless = LimitlessRuntime.create({
            join = teams.join, setStrength = teams.setStrength, onWaiting = teams.onWaiting,
            combat = combat.service, isLoading = combat.isLoading, mend = combat.mend, enemies = encounters.enemies, spawn = encounters.teams.spawn,
            getSnapshots = encounters.getSnapshots, getLevel = deps.getLevel,
            powers = if picks then picks.powers else nil,
            onPower = function(player)
                combat.publish(player)
            end,
            withdraw = teams.withdraw, giveBack = teams.giveBack, offersRevive = teams.offersRevive, onChanged = teams.onChanged,
            pay = function(player, id, gold)
                local paid = grant(player, id, 0, gold)
                if not paid.ok and paid.reason ~= "Duplicate" then
                    warn(`[ASCEND] Gold for a wave was not paid: {id}`)
                end
            end,
            onRunChanged = function(player, snapshot, state, parts)
                player:SetAttribute("RunId", snapshot.runId)
                player:SetAttribute("Fallen", state ~= "Fighting")
                -- What left with somebody was not killed, so their screen keeps the last parts.
                if state == "Fighting" then
                    player:SetAttribute("Part", parts)
                end
                sendRun(player, snapshot)
            end,
            onReturned = function(player)
                forgetTeam(player)
                if deps.boons then deps.boons.clear(player) end
                combat.publish(player)
                if deps.onReturned then deps.onReturned(player) end
            end,
            onWaveCleared = if deps.boons then function(player: Player, _clearedWave: number, nextWave: number, nextStrength: number)
                deps.boons.expire(player)
                deps.boons.offer(player, "Limitless", nextStrength, nextWave)
            end else nil,
            onWaveStarted = if deps.boons then function(player: Player, wave: number, strength: number)
                deps.boons.activate(player, "Limitless", strength, wave)
            end else nil,
        })
        limitlessRun = limitless
        tower = limitless.over(tower)
        table.insert(components, limitless.component)
    end
    local disconnectSkip: (() -> ())? = nil
    table.insert(components, {
        name = "SkipReturn",
        init = function()
            assert(type(tower.skipReturn) == "function", "Missing Tower skip handler")
        end,
        start = function()
            assert(not disconnectSkip, "SkipReturn already bound")
            disconnectSkip = SkipReturnAdapter.bind(deps.SkipReturn, tower.skipReturn)
            Players.PlayerRemoving:Connect(function(player) revisions[player] = nil end)
        end,
    })
    local disconnectEnding: (() -> ())? = nil
    if chooseEnding then
        table.insert(components, {
            name = "Ending",
            init = function() end,
            start = function()
                assert(not disconnectEnding, "ChooseEnding already bound")
                disconnectEnding = EndingAdapter.bind(chooseEnding, tower.chooseEnding)
            end,
        })
    end
    local skipFloor = deps.SkipFloor
    local disconnectFloors: (() -> ())? = nil
    if skipFloor then
        checkRemote(skipFloor, "SkipFloor")
        table.insert(components, {
            name = "SkipFloor",
            init = function() end,
            start = function()
                assert(not disconnectFloors, "SkipFloor already bound")
                disconnectFloors = SkipFloorAdapter.bind(skipFloor, tower.skipTo)
            end,
        })
    end
    if revive then
        table.insert(components, revive.component)
        if ahead then
            table.insert(components, ahead.component)
        end
        table.insert(components, {
            name = "TeamVitals",
            init = function() end,
            start = function()
                task.spawn(function()
                    while true do
                        task.wait(VITALS_SECONDS)
                        for _, player in Players:GetPlayers() do
                            local state = if tower.isInRun(player) then combat.service.GetCombatState(player) else nil
                            if state then
                                player:SetAttribute("Health", math.ceil(state.health))
                                player:SetAttribute("MaxHealth", state.maxHealth)
                            end
                            player:SetAttribute("MaySkip", ahead ~= nil and tower.mayPass(player) or nil)
                        end
                    end
                end)
            end,
        })
    end
    table.insert(components, PlayerSpawn.create(combat.service))
    return {
        components = components,
        combat = combat,
        tower = tower.service,
        publishRun = tower.publish,
        isInRun = tower.isInRun,
        isInHall = tower.isInHall,
        isShopOpen = tower.isShopOpen,
        browse = tower.browse,
        floorOf = tower.floorOf,
        startFresh = tower.startFresh,
        graduateToLobby = tower.graduateToLobby,
        skillsOf = getSkills,
        -- For a player in a Limitless run. Nil for everybody else, and then the altar decides.
        choosePower = function(player: Player, powerId: string): Services.Result?
            local limitless = limitlessRun
            return if limitless and limitless.loadoutOf(player) then limitless.choosePower(player, powerId) else nil
        end,
        disconnectNetwork = function()
            if disconnectSkip then disconnectSkip() end
            if disconnectEnding then disconnectEnding() end
            if disconnectFloors then disconnectFloors() end
            if revive then revive.disconnectNetwork() end
            if ahead then ahead.disconnectNetwork() end
            combat.disconnectNetwork()
        end,
    }
end

return table.freeze({ create = create })
