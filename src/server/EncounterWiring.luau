--!strict
-- Staged only. Tower owns arena points and final run transitions.
local CombatWiring = require(script.Parent.CombatWiring)
local EnemyRuntime = require(script.Parent.Enemies.Roblox.EnemyRuntime)
local EnemyService = require(script.Parent.Enemies.EnemyService)
local FirstRun = require(game:GetService("ReplicatedStorage").ASCEND.FirstRun)

export type Dependencies = CombatWiring.CommonDependencies & {
    getSpawnPoints: (string, number) -> {Vector3},
    onTell: (string, EnemyService.Tell) -> (),
    onCleared: (string) -> (),
    -- Whom the enemies of an encounter are after, and the room it belongs to. Without them everybody fights alone.
    getPrey: ((string) -> Player?)?,
    getStanding: ((string) -> { Player })?,
    getRoom: ((string) -> string)?,
}

local function create(deps: Dependencies)
    assert(not game:GetService("Players").CharacterAutoLoads, "Install C22 before composing encounters")
    assert(type(deps.getSpawnPoints) == "function" and type(deps.onTell) == "function"
        and type(deps.onCleared) == "function", "Missing encounter hooks")

    -- Both constructors are passive. Hooks run only after both sides exist.
    local combat: typeof(CombatWiring.create({} :: CombatWiring.Dependencies))
    local function preyOf(id: string): Player?
        return if deps.getPrey then deps.getPrey(id) else combat.getEncounterPlayer(id)
    end
    local enemies = EnemyRuntime.create({
        getSpawnPoints = deps.getSpawnPoints,
        onTell = deps.onTell,
        getEncounterPlayer = preyOf,
        getStanding = deps.getStanding,
        hasPlayerActed = function(id)
            return combat.hasActed(if deps.getRoom then deps.getRoom(id) else id)
        end,
        isLearning = function(player, floor)
            return FirstRun.isLearning(deps.data.GetProfile(player), floor)
        end,
        hitPlayer = function(player, amount, sourceId, canParry)
            combat.hitPlayer(player, amount, sourceId, canParry)
        end,
        onCleared = function(id)
            -- Tower unbinds now to cancel queued hits. Only rewards wait.
            if preyOf(id) then
                deps.onCleared(id)
            else
                warn("[ASCEND] Ignoring clear without a living owner: " .. id)
            end
        end,
    })
    combat = CombatWiring.create({
        enemies = enemies.enemies, onPlayerDefeated = deps.onPlayerDefeated,
        data = deps.data, progression = deps.progression, getPower = deps.getPower, getBoost = deps.getBoost,
        getSkills = deps.getSkills, onDeed = deps.onDeed,
        CombatAction = deps.CombatAction, ActionRejected = deps.ActionRejected,
        StateChanged = deps.StateChanged,
    })
    return {
        components = { enemies.component, combat.component },
        enemies = enemies.service,
        teams = enemies.teams,
        getSnapshots = enemies.getSnapshots,
        combat = combat,
    }
end

return table.freeze({ create = create })
