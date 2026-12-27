--!strict
-- Connects CombatService to real characters, the server clock and Heartbeat.
-- Keep rules out of this file: it needs Studio to test, and CombatService does not.
-- Players still join through Roblox auto-loading until the C22 change calls SpawnPlayer for them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require("../CombatService")
local Tuning = require("../Tuning")
local groundDash = require("./groundDash")
local ServiceTypes = require("../../ServiceTypes")

export type Runtime = {
    service: ServiceTypes.CombatService,
    -- Absolute server times for StateChanged.cooldownEndsAt. CombatState has no field for them.
    getCooldownEndsAt: (player: Player) -> { [string]: number }?,
    -- The living player bound to an encounter, for EnemyRuntime.
    getEncounterPlayer: (encounterId: string) -> Player?,
    holdVictoryCharacter: (player: Player) -> (),
    -- Register with Lifecycle.boot.
    component: { name: string, init: () -> (), start: () -> () },
}

local function getRoot(player: Player): BasePart?
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    return if root and root:IsA("BasePart") then root else nil
end

local function create(
    enemies: CombatService.Enemies,
    onPlayerDefeated: (player: Player, encounterId: string) -> ()
): Runtime
    local moveMultipliers: { [Player]: number } = {}
    local characterConnections: { [Player]: RBXScriptConnection } = {}
    -- One active load per session. Cleanup invalidates work suspended in Roblox.
    local loading: { [Player]: {} } = {}
    local victoryCharacter: { [Player]: Model? } = {}
    local onCharacterLost: (player: Player) -> ()

    local function applyMoveSpeed(player: Player)
        local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.WalkSpeed = Tuning.Player.walkSpeed * (moveMultipliers[player] or 1)
        end
    end

    local function onCharacterAdded(player: Player, character: Model)
        local humanoid = character:WaitForChild("Humanoid", 10)
        if not humanoid or not humanoid:IsA("Humanoid") or player.Character ~= character or not characterConnections[player] then
            return
        end
        if victoryCharacter[player] ~= character then
            victoryCharacter[player] = nil
        end
        applyMoveSpeed(player)
        humanoid.Died:Once(function()
            -- Tower alone returns this character on Skip or timeout.
            if victoryCharacter[player] == character then return end
            -- A replaced character must not defeat the player who already respawned.
            if player.Character == character and characterConnections[player] then
                onCharacterLost(player)
            end
        end)
    end

    local combat = CombatService.new({
        now = function(): number
            return Workspace:GetServerTimeNow()
        end,
        getPose = function(player: Player): CombatService.Pose?
            local root = getRoot(player)
            return if root
                then { position = root.Position :: any, facing = root.CFrame.LookVector :: any }
                else nil
        end,
        getPing = function(player: Player): number
            return player:GetNetworkPing()
        end,
        -- The owning client simulates its character, so the dash is a replicated constraint, not a position write.
        dash = function(player: Player, direction: vector, distance: number, duration: number)
            local root = getRoot(player)
            if root then
                groundDash(root, direction, distance, duration)
            end
        end,
        setMoveMultiplier = function(player: Player, multiplier: number)
            moveMultipliers[player] = multiplier
            applyMoveSpeed(player)
        end,
        spawnCharacter = function(player: Player)
            if not characterConnections[player] then
                characterConnections[player] = player.CharacterAdded:Connect(function(character)
                    onCharacterAdded(player, character)
                end)
            end
            -- An in-flight load already targets the same Sanctuary pad.
            if loading[player] then return end
            local previous = player.Character
            local ticket = {}
            loading[player] = ticket
            -- Loading yields, so it must not run on the caller's thread.
            task.spawn(function()
                -- Keep a single retry worker until success or session cleanup.
                local delaySeconds = 1
                local attempt = 0
                while loading[player] == ticket and player.Parent == Players do
                    -- A late replacement can finish during backoff. Never count
                    -- the existing arena character as the Sanctuary replacement.
                    local current = player.Character
                    if attempt > 0 and current and current ~= previous and current.Parent == Workspace then
                        local humanoid = current:FindFirstChildOfClass("Humanoid")
                        if humanoid and humanoid.Health > 0 and getRoot(player) then break end
                    end
                    attempt += 1
                    -- Studio types this call as returning nothing, which hides pcall's error message.
                    local ok: boolean, err: any = (pcall :: any)(player.LoadCharacterAsync, player)
                    if loading[player] ~= ticket then return end
                    if ok or player.Parent ~= Players then break end
                    if attempt <= 3 or attempt % 10 == 0 then
                        warn(`[ASCEND] Character load {attempt} failed for {player.UserId}, retrying in {delaySeconds}s: {err}`)
                    end
                    task.wait(delaySeconds)
                    delaySeconds = math.min(delaySeconds * 2, 30)
                end
                if loading[player] == ticket then loading[player] = nil end
            end)
        end,
    }, enemies, onPlayerDefeated)
    onCharacterLost = combat.HandleCharacterLost

    local service: ServiceTypes.CombatService = {
        HandleAction = combat.HandleAction,
        ApplyDamage = combat.ApplyDamage,
        GetCombatState = combat.GetCombatState,
        ApplyIncomingDamage = combat.ApplyIncomingDamage,
        BindEncounter = combat.BindEncounter,
        UnbindEncounter = combat.UnbindEncounter,
        SpawnPlayer = function(player: Player)
            -- A delayed respawn can arrive after the player has left and been cleaned up.
            if player.Parent == Players then
                combat.SpawnPlayer(player)
            end
        end,
        CleanupPlayer = function(player: Player)
            combat.CleanupPlayer(player)
            victoryCharacter[player] = nil
            loading[player] = nil
            moveMultipliers[player] = nil
            local connection = characterConnections[player]
            if connection then
                connection:Disconnect()
                characterConnections[player] = nil
            end
        end,
    }

    return {
        service = service,
        holdVictoryCharacter = function(player: Player)
            victoryCharacter[player] = player.Character
        end,
        getCooldownEndsAt = combat.GetCooldownEndsAt,
        getEncounterPlayer = combat.GetEncounterPlayer,
        component = {
            name = "Combat",
            init = function() end,
            start = function()
                Players.PlayerRemoving:Connect(function(player)
                    service.CleanupPlayer(player)
                end)
                RunService.Heartbeat:Connect(combat.Step)
            end,
        },
    }
end

return table.freeze({ create = create })
