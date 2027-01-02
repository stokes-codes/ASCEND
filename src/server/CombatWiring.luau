--!strict
-- Server composition for Slice 0. Loading this module never activates combat.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Types = require(game:GetService("ReplicatedStorage").ASCEND.Types)
local Skills = require(game:GetService("ReplicatedStorage").ASCEND.Skills)
local Moves = require(game:GetService("ReplicatedStorage").ASCEND.Moves)
local Services = require(script.Parent.ServiceTypes)
local Combat = require(script.Parent.Combat.CombatService)
local StateWatch = require(script.Parent.Combat.StateWatch)
local Runtime = require(script.Parent.Combat.Roblox.CombatRuntime)
local Adapter = require(script.Parent.Network.CombatActionAdapter)

export type PlayerDependencies = {
    data: Services.DataService,
    progression: Services.ProgressionService,
    getPower: (Player) -> Types.PowerId?,
    -- What level and armor multiply damage with. Optional: only the play copy has armor.
    getBoost: ((Player) -> Combat.Boost)?,
    -- Optional single-floor / single-wave passive boost card modifier.
    getBoon: ((Player) -> Combat.BoonModifier?)?,
    -- The skills a player opened. Optional: without it only the Slice 0 set works.
    getSkills: ((Player) -> { [string]: any })?,
    onDeed: ((Player, "Evaded" | "Parried") -> ())?,
    CombatAction: RemoteEvent,
    ActionRejected: RemoteEvent,
    StateChanged: RemoteEvent,
}

export type CommonDependencies = PlayerDependencies & { onPlayerDefeated: (Player, string) -> () }
export type Dependencies = CommonDependencies & { enemies: Combat.Enemies }

local actions: {Types.ActionId} = {
    "Basic", "Dodge", "Parry", "Block", "Skill1", "Skill2", "Skill3", "Ultimate",
}

local function snapshot(runtime: Runtime.Runtime, deps: Dependencies, player: Player, revision: number): Types.StateChanged?
    local profile = deps.data.GetProfile(player)
    local state = runtime.service.GetCombatState(player)
    local timers = runtime.getCooldownEndsAt(player)
    if not profile or not state or not timers then return nil end

    -- G01 already uses server time. Never convert to durations or expose private keys.
    local cooldowns: {[Types.ActionId]: number} = {}
    local now = Workspace:GetServerTimeNow()
    for _, id: Types.ActionId in actions do
        local deadline = timers[id]
        if deadline and deadline > now and deadline < math.huge then
            cooldowns[id] = deadline
        end
    end
    return {
        version = 1, revision = revision, powerId = deps.getPower(player),
        level = profile.level, xp = profile.xp, gold = profile.gold,
        xpToNextLevel = deps.progression.GetXpToNextLevel(profile.level),
        health = state.health, maxHealth = state.maxHealth,
        mana = state.mana, maxMana = state.maxMana,
        isDodging = state.isDodging, isParrying = state.isParrying,
        isBlocking = state.isBlocking, isStunned = state.isStunned,
        activeStatuses = table.clone(state.activeStatuses),
        cooldownEndsAt = cooldowns,
    }
end

local function create(deps: Dependencies)
    -- For the screens of the others. A skill goes out with its power, because no two powers look the same.
    local moves: {[Player]: number} = {}
    local function tellOthers(player: Player, name: string, aim: vector)
        moves[player] = (moves[player] or 0) + 1
        local isSkill = name == "Ultimate" or string.sub(name, 1, 5) == "Skill"
        player:SetAttribute("Move", Moves.text(moves[player], if isSkill then (deps.getPower(player) or "Flame") .. name else name, aim))
    end
    local publishChanges: () -> ()
    local runtime = Runtime.create(deps.enemies, deps.onPlayerDefeated, function()
        publishChanges()
    end, function(player: Player): number?
        local profile = deps.data.GetProfile(player)
        return if profile then profile.level else nil
    end, deps.getBoost, deps.getSkills, if deps.getSkills then function(player: Player): number
        return Skills.basicChill(deps.getPower(player))
    end else nil, deps.onDeed, tellOthers, deps.getBoon)
    local revisions: {[Player]: number} = {}
    local watches: {[Player]: StateWatch.Watch} = {}
    local active = false
    local initialized = false
    local started = false
    local disconnect: (() -> ())? = nil
    local leaving: RBXScriptConnection? = nil

    -- Also used by the join, power and run publishers. No defaults
    -- for players still waiting for their profile or combat record.
    local function publish(player: Player): boolean
        if not active or player.Parent ~= Players then return false end
        local nextRevision = (revisions[player] or 0) + 1
        local message = snapshot(runtime, deps, player, nextRevision)
        if not message or not active or player.Parent ~= Players then return false end
        revisions[player] = nextRevision
        deps.StateChanged:FireClient(player, message)
        return true
    end

    -- Keeps the HUD live during a fight, with one last update when it ends. Other publishers own the rest.
    function publishChanges()
        for _, player in Players:GetPlayers() do
            local state = runtime.service.GetCombatState(player)
            local timers = runtime.getCooldownEndsAt(player)
            if state and timers and runtime.isFighting(player) then
                local watch = watches[player] or StateWatch.new()
                watches[player] = watch
                local due = StateWatch.step(watch, {
                    health = state.health, mana = state.mana,
                    isDodging = state.isDodging, isParrying = state.isParrying,
                    isBlocking = state.isBlocking, isStunned = state.isStunned,
                    activeStatuses = state.activeStatuses, cooldownEndsAt = timers,
                }, Workspace:GetServerTimeNow())
                -- Forget an update that could not be sent, so the next frame tries again.
                if due and not publish(player) then watches[player] = nil end
            elseif watches[player] then
                watches[player] = nil
                publish(player)
            end
        end
    end

    local function init()
        assert(not started, "Combat wiring already started")
        assert(not Players.CharacterAutoLoads, "C22 join and respawn must be installed first")
        assert(type(deps.enemies.getTargets) == "function" and type(deps.enemies.damage) == "function"
            and type(deps.enemies.stagger) == "function" and type(deps.enemies.slow) == "function", "Missing C19 enemy runtime")
        assert(type(deps.onPlayerDefeated) == "function" and type(deps.getPower) == "function",
            "Missing defeat or power owner")
        assert(type(deps.data.GetProfile) == "function" and type(deps.progression.GetXpToNextLevel) == "function",
            "Missing B01 profile readers")
        local function checkRemote(name: string, remote: RemoteEvent)
            assert(remote and remote:IsA("RemoteEvent") and remote.Name == name, "Invalid remote " .. name)
        end
        checkRemote("CombatAction", deps.CombatAction)
        checkRemote("ActionRejected", deps.ActionRejected)
        checkRemote("StateChanged", deps.StateChanged)
        runtime.component.init()
        initialized = true
    end

    local function start()
        assert(initialized and not Players.CharacterAutoLoads, "Combat wiring not ready")
        assert(not started, "Combat wiring already started")
        started = true
        runtime.component.start()
        leaving = Players.PlayerRemoving:Connect(function(player)
            revisions[player] = nil
            watches[player] = nil
            moves[player] = nil
        end)
        disconnect = Adapter.bind(deps.CombatAction, deps.ActionRejected, runtime.service.HandleAction)
        active = true
    end

    local function disconnectNetwork()
        active = false
        if disconnect then disconnect() end
        if leaving then leaving:Disconnect() end
        table.clear(revisions)
        table.clear(watches)
    end

    return {
        component = { name = "Combat", init = init, start = start },
        service = runtime.service,
        getEncounterPlayer = runtime.getEncounterPlayer,
        hitPlayer = runtime.hitPlayer,
        hasActed = runtime.hasActed,
        isFighting = runtime.isFighting,
        isLoading = runtime.isLoading,
        join = runtime.join,
        mend = runtime.mend,
        protect = runtime.protect,
        holdVictoryCharacter = runtime.holdVictoryCharacter,
        publish = publish,
        disconnectNetwork = disconnectNetwork,
    }
end

return table.freeze({ create = create })
