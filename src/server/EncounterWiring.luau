--!strict
-- Staged only. Tower owns arena points and final run transitions.
local CombatWiring = require(script.Parent.CombatWiring)
local EnemyRuntime = require(script.Parent.Enemies.Roblox.EnemyRuntime)
local EnemyService = require(script.Parent.Enemies.EnemyService)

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
        hitPlayer = function(player, amount, sourceId)
            combat.service.ApplyIncomingDamage(player, amount, sourceId)
        end,
        onCleared = function(id)
            -- Finish the resolving hit before Tower can unbind or clear the arena.
            local owner = combat.getEncounterPlayer(id)
            if owner then
                task.defer(function()
                    if combat.getEncounterPlayer(id) == owner then
                        deps.onCleared(id)
                    end
                end)
            end
        end,
    })
    combat = CombatWiring.create({
        enemies = enemies.enemies, onPlayerDefeated = deps.onPlayerDefeated,
        data = deps.data, progression = deps.progression, getPower = deps.getPower,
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
