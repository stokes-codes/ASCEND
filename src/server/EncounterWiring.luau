--!strict
-- Staged only. Tower owns arena points and final run transitions.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CombatWiring = require(script.Parent.CombatWiring)
local EnemyRuntime = require(script.Parent.Enemies.Roblox.EnemyRuntime)
local EnemyService = require(script.Parent.Enemies.EnemyService)
local PracticeHits = require(game:GetService("ReplicatedStorage").ASCEND.PracticeHits)
local Practice = require(script.Parent.Combat.Practice)
local FirstRun = require(game:GetService("ReplicatedStorage").ASCEND.FirstRun)

export type Dependencies = CombatWiring.CommonDependencies & {
    getSpawnPoints: (string, number) -> {Vector3},
    onTell: (string, EnemyService.Tell) -> (),
    onCleared: (string) -> (),
    -- Whom the enemies of an encounter are after, and the room it belongs to. Without them everybody fights alone.
    getPrey: ((string) -> Player?)?,
    getStanding: ((string) -> { Player })?,
    getRoom: ((string) -> string)?,
    -- Optional override (e.g., Pre-Lobby Prologue tutorial floors).
    isLearning: ((Player, number) -> boolean)?,
    -- The training area of the lobby and the practice corner of the Sanctuary. Without it nobody fights outside a run.
    yard: { places: { Vector3 }, mayPractise: (player: Player, isOn: boolean) -> boolean }?,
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
            if deps.isLearning then
                return deps.isLearning(player, floor)
            end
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
    local components = { enemies.component }
    local fighters, yard = enemies.enemies, deps.yard
    local practising: any = nil
    if yard then
        local practice = Practice.new({
            now = function(): number return Workspace:GetServerTimeNow() end,
            hits = PracticeHits :: any, places = yard.places :: any, mayPractise = yard.mayPractise,
            join = function(player, id) return combat.join(player, id) :: any end,
            leave = function(player, id) return combat.service.UnbindEncounter(player, id) end,
            -- The player's screen reads both.
            onChanged = function(player, isOn) player:SetAttribute("Practice", if isOn then true else nil) end,
            onHits = function(player, text) player:SetAttribute("PracticeHits", text) end,
        }, fighters)
        fighters = practice.enemies
        practising = {
            name = "Practice",
            init = function() end,
            start = function()
                Players.PlayerRemoving:Connect(practice.forget)
                RunService.Heartbeat:Connect(function() practice.step(Players:GetPlayers()) end)
            end,
        }
    end
    combat = CombatWiring.create({
        enemies = fighters, onPlayerDefeated = deps.onPlayerDefeated,
        data = deps.data, progression = deps.progression, getPower = deps.getPower, getBoost = deps.getBoost,
        getBoon = deps.getBoon,
        getSkills = deps.getSkills, onDeed = deps.onDeed,
        CombatAction = deps.CombatAction, ActionRejected = deps.ActionRejected,
        StateChanged = deps.StateChanged,
    })
    table.insert(components, combat.component)
    if practising then table.insert(components, practising) end
    return {
        components = components,
        enemies = enemies.service,
        teams = enemies.teams,
        getSnapshots = enemies.getSnapshots,
        combat = combat,
    }
end

return table.freeze({ create = create })
