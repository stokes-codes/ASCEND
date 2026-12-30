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
}

local function create(deps: Dependencies)
    assert(not game:GetService("Players").CharacterAutoLoads, "Install C22 before composing encounters")
    assert(type(deps.getSpawnPoints) == "function" and type(deps.onTell) == "function"
        and type(deps.onCleared) == "function", "Missing encounter hooks")

    -- Both constructors are passive. Hooks run only after both sides exist.
    local combat: typeof(CombatWiring.create({} :: CombatWiring.Dependencies))
    local enemies = EnemyRuntime.create({
        getSpawnPoints = deps.getSpawnPoints,
        onTell = deps.onTell,
        getEncounterPlayer = function(id)
            return combat.getEncounterPlayer(id)
        end,
        hasPlayerActed = function(id)
            return combat.hasActed(id)
        end,
        isLearning = function(player, floor)
            return FirstRun.isLearning(deps.data.GetProfile(player), floor)
        end,
        hitPlayer = function(player, amount, sourceId, canParry)
            combat.hitPlayer(player, amount, sourceId, canParry)
        end,
        onCleared = function(id)
            -- Tower unbinds now to cancel queued hits. Only rewards wait.
            if combat.getEncounterPlayer(id) then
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
        getSnapshots = enemies.getSnapshots,
        combat = combat,
    }
end

return table.freeze({ create = create })
