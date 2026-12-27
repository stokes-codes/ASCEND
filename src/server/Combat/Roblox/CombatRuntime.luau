--!strict
-- Connects CombatService to real characters, the server clock and Heartbeat.
-- Keep rules out of this file: it needs Studio to test, and CombatService does not.
-- Players still join through Roblox auto-loading until the C22 change calls SpawnPlayer for them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require("../CombatService")
local Tuning = require("../Tuning")
local ServiceTypes = require("../../ServiceTypes")

export type Runtime = {
    service: ServiceTypes.CombatService,
    -- Absolute server times for StateChanged.cooldownEndsAt. CombatState has no field for them.
    getCooldownEndsAt: (player: Player) -> { [string]: number }?,
    -- Register with Lifecycle.boot.
    component: { name: string, init: () -> (), start: () -> () },
}

local function getRoot(player: Player): BasePart?
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    return if root and root:IsA("BasePart") then root else nil
end

-- The owning client simulates its character, so the dash is a replicated constraint, not a position write.
local function dash(player: Player, direction: vector, distance: number, duration: number)
    local root = getRoot(player)
    if not root then
        return
    end
    local speed = distance / duration
    local attachment = Instance.new("Attachment")
    attachment.Name = "DodgeAttachment"
    attachment.Parent = root
    local velocity = Instance.new("LinearVelocity")
    velocity.Name = "DodgeVelocity"
    velocity.Attachment0 = attachment
    velocity.RelativeTo = Enum.ActuatorRelativeTo.World
    velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
    velocity.PrimaryTangentAxis = Vector3.xAxis
    velocity.SecondaryTangentAxis = Vector3.zAxis
    velocity.PlaneVelocity = Vector2.new(direction.x * speed, direction.z * speed)
    velocity.MaxForce = math.huge
    velocity.Parent = root
    task.delay(duration, function()
        velocity:Destroy()
        attachment:Destroy()
    end)
end

local function create(
    enemies: CombatService.Enemies,
    onPlayerDefeated: (player: Player, encounterId: string) -> ()
): Runtime
    local moveMultipliers: { [Player]: number } = {}
    local characterConnections: { [Player]: RBXScriptConnection } = {}
    local onCharacterLost: (player: Player) -> ()

    local function applyMoveSpeed(player: Player)
        local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if humanoid then
            humanoid.WalkSpeed = Tuning.Player.walkSpeed * (moveMultipliers[player] or 1)
        end
    end

    local function onCharacterAdded(player: Player, character: Model)
        local humanoid = character:WaitForChild("Humanoid", 10)
        if not humanoid or not humanoid:IsA("Humanoid") or player.Character ~= character then
            return
        end
        applyMoveSpeed(player)
        humanoid.Died:Once(function()
            -- A replaced character must not defeat the player who already respawned.
            if player.Character == character then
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
        dash = dash,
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
            -- Loading yields, so it must not run on the caller's thread.
            task.spawn(function()
                local ok, err = pcall(player.LoadCharacterAsync, player)
                if not ok and player.Parent == Players then
                    warn(`[ASCEND] Could not load the character for {player.UserId}: {err}`)
                end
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
        getCooldownEndsAt = combat.GetCooldownEndsAt,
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
