--!strict
-- Passive composition. The caller supplies C11, C22 readiness and existing remotes.
local Players = game:GetService("Players")
local Types = require(game:GetService("ReplicatedStorage").ASCEND.Types)
local CombatWiring = require(script.Parent.CombatWiring)
local EncounterWiring = require(script.Parent.EncounterWiring)
local TowerRuntime = require(script.Parent.Tower.Roblox.TowerRuntime)
local SkipReturnAdapter = require(script.Parent.Network.SkipReturnAdapter)
local PlayerSpawn = require(script.Parent.PlayerSpawn)
local Services = require(script.Parent.ServiceTypes)

export type Dependencies = CombatWiring.PlayerDependencies & {
    -- Only the durable B01 adapter may occupy the commit slot. Memory fixtures are Studio-only.
    commitEncounterRewards: ((Player, string, number, number) -> Services.Result)?,
    grantEncounterRewards: ((Player, string, number, number) -> Services.Result)?,
    CombatTell: RemoteEvent,
    RunChanged: RemoteEvent,
    SkipReturn: RemoteEvent,
}

local function create(deps: Dependencies)
    local adapter = deps.commitEncounterRewards
    if adapter == nil and game:GetService("RunService"):IsStudio() then
        adapter = deps.grantEncounterRewards
    end
    local commit = assert(adapter, "Missing durable C11 adapter")
    local function checkRemote(remote: RemoteEvent, name: string)
        assert(remote and remote:IsA("RemoteEvent") and remote.Name == name, "Invalid remote " .. name)
    end
    checkRemote(deps.CombatTell, "CombatTell")
    checkRemote(deps.RunChanged, "RunChanged")
    checkRemote(deps.SkipReturn, "SkipReturn")

    -- Runtime constructors never invoke their hooks before registration.
    local tower: TowerRuntime.Runtime
    local lookup: (string) -> Player?
    local encounters = EncounterWiring.create({
        data = deps.data, progression = deps.progression, getPower = deps.getPower,
        CombatAction = deps.CombatAction, ActionRejected = deps.ActionRejected,
        StateChanged = deps.StateChanged,
        getSpawnPoints = function(id, floor) return tower.getSpawnPoints(id, floor) end,
        onPlayerDefeated = function(player, id) tower.onPlayerDefeated(player, id) end,
        onCleared = function(id) tower.onEncounterCleared(id) end,
        onTell = function(id, tell)
            local owner = lookup(id)
            if owner and owner.Parent == Players then
                local message: Types.CombatTell = {
                    sourceId = tell.sourceId, tellId = tell.tellId,
                    duration = tell.duration, startedAt = tell.startedAt,
                }
                deps.CombatTell:FireClient(owner, message)
            end
        end,
    })
    local combat = encounters.combat
    lookup = combat.getEncounterPlayer
    tower = TowerRuntime.create({
        combat = combat.service, enemies = encounters.enemies,
        getSnapshots = encounters.getSnapshots, getPower = deps.getPower,
        grantEncounterRewards = function(player, id, xp, gold)
            local result = commit(player, id, xp, gold)
            -- Match Tower's settled outcomes. A HUD error must never retry a payment.
            if result.ok == true or (result.ok == false and result.reason == "Duplicate") then
                local sent = pcall(combat.publish, player)
                if not sent then warn("[ASCEND] Reward snapshot failed") end
            end
            return result
        end,
        onRunChanged = function(player, snapshot: TowerRuntime.RunSnapshot)
            if player.Parent == Players then
                if snapshot.phase == "Securing" or snapshot.phase == "Cleared" then
                    combat.holdVictoryCharacter(player)
                end
                deps.RunChanged:FireClient(player, snapshot)
            end
        end,
        onReturned = function(player) combat.publish(player) end,
    })
    local components = table.clone(encounters.components)
    table.insert(components, tower.component)
    local disconnectSkip: (() -> ())? = nil
    table.insert(components, {
        name = "SkipReturn",
        init = function()
            assert(type(tower.skipReturn) == "function", "Missing Tower skip handler")
        end,
        start = function()
            assert(not disconnectSkip, "SkipReturn already bound")
            disconnectSkip = SkipReturnAdapter.bind(deps.SkipReturn, tower.skipReturn)
        end,
    })
    table.insert(components, PlayerSpawn.create(combat.service))
    return {
        components = components,
        combat = combat,
        tower = tower.service,
        publishRun = tower.publish,
        disconnectNetwork = function()
            if disconnectSkip then disconnectSkip() end
            combat.disconnectNetwork()
        end,
    }
end

return table.freeze({ create = create })
