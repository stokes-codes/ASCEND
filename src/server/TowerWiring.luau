--!strict
-- Passive composition. The caller supplies C11, C22 readiness and existing remotes.
local Players = game:GetService("Players")
local Types = require(game:GetService("ReplicatedStorage").ASCEND.Types)
local CombatWiring = require(script.Parent.CombatWiring)
local EncounterWiring = require(script.Parent.EncounterWiring)
local TowerRuntime = require(script.Parent.Tower.Roblox.TowerRuntime)
local PlayerSpawn = require(script.Parent.PlayerSpawn)
local Services = require(script.Parent.ServiceTypes)

export type Dependencies = CombatWiring.PlayerDependencies & {
    grantEncounterRewards: (Player, string, number, number) -> Services.Result,
    CombatTell: RemoteEvent,
    RunChanged: RemoteEvent,
}

local function create(deps: Dependencies)
    assert(type(deps.grantEncounterRewards) == "function", "Missing C11 grant adapter")
    local function checkRemote(remote: RemoteEvent, name: string)
        assert(remote and remote:IsA("RemoteEvent") and remote.Name == name, "Invalid remote " .. name)
    end
    checkRemote(deps.CombatTell, "CombatTell")
    checkRemote(deps.RunChanged, "RunChanged")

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
        grantEncounterRewards = deps.grantEncounterRewards,
        onRunChanged = function(player, snapshot: Types.RunChanged)
            if player.Parent == Players then
                if snapshot.phase == "Cleared" then
                    combat.holdVictoryCharacter(player)
                end
                deps.RunChanged:FireClient(player, snapshot)
            end
        end,
        onReturned = function(player) combat.publish(player) end,
    })
    local components = table.clone(encounters.components)
    table.insert(components, tower.component)
    table.insert(components, PlayerSpawn.create(combat.service))
    return {
        components = components,
        combat = combat,
        tower = tower.service,
        publishRun = tower.publish,
    }
end

return table.freeze({ create = create })
