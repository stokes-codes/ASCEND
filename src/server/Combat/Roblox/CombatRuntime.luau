--!strict
-- Connects CombatService to real characters, the server clock and Heartbeat.
-- Keep rules out of this file: it needs Studio to test, and CombatService does not.
-- Players still join through Roblox auto-loading until the C22 change calls SpawnPlayer for them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require("../CombatService")
local DodgeLimit = require("../DodgeLimit")
local Tuning = require("../Tuning")
local ServiceTypes = require("../../ServiceTypes")

-- Time for the last positions of a dodge to arrive before it is checked.
local DODGE_SETTLE = 0.25

export type Runtime = {
    service: ServiceTypes.CombatService,
    -- Absolute server times for StateChanged.cooldownEndsAt. CombatState has no field for them.
    getCooldownEndsAt: (player: Player) -> { [string]: number }?,
    -- The living player bound to an encounter, for EnemyRuntime.
    getEncounterPlayer: (encounterId: string) -> Player?,
    -- For EnemyRuntime only. ApplyIncomingDamage of the approved contract cannot say that a hit cannot be parried.
    hitPlayer: (player: Player, amount: number, sourceId: string, canParry: boolean) -> CombatService.Result,
    hasActed: (encounterId: string) -> boolean,
    isFighting: (player: Player) -> boolean,
    -- A new body is on its way. Roblox still moves it to the pad after it is in the world.
    isLoading: (player: Player) -> boolean,
    -- BindEncounter for a room that teammates are in already.
    join: (player: Player, encounterId: string) -> CombatService.Result,
    mend: (player: Player, share: number) -> (),
    protect: (player: Player, seconds: number) -> (),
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
    onPlayerDefeated: (player: Player, encounterId: string) -> (),
    -- Runs once per frame, right after the combat rules.
    afterStep: () -> (),
    -- Nil while the profile is loading.
    getLevel: (player: Player) -> number?,
    -- Level and armor. Without it everybody fights at plain strength.
    getBoost: ((player: Player) -> CombatService.Boost)?,
    getSkills: ((player: Player) -> { [string]: any })?,
    getBasicChill: ((player: Player) -> number)?,
    onDeed: ((player: Player, deed: "Evaded" | "Parried") -> ())?,
    onMove: ((player: Player, name: string, aim: vector) -> ())?,
    getBoon: ((player: Player) -> CombatService.BoonModifier?)?
): Runtime
    local moveMultipliers: { [Player]: number } = {}
    -- The dashes that are still to be checked.
    local dashes: { [Player]: { DodgeLimit.Dash } } = {}
    local characterConnections: { [Player]: RBXScriptConnection } = {}
    -- One active load per session. Cleanup invalidates work suspended in Roblox.
    local loading: { [Player]: {} } = {}
    local victoryCharacter: { [Player]: Model? } = {}
    local onCharacterLost: (player: Player) -> ()
    local isFighting: (player: Player) -> boolean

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
            -- Tower alone returns this character on Skip or timeout. On the next floor it can die like any other.
            if victoryCharacter[player] == character and not isFighting(player) then return end
            -- A replaced character must not defeat the player who already respawned.
            if player.Character == character and characterConnections[player] then
                onCharacterLost(player)
            end
        end)
    end

    local combat = CombatService.new({
        getLevel = getLevel,
        getBoost = getBoost,
        getBoon = getBoon,
        getSkills = getSkills,
        getBasicChill = getBasicChill,
        onDeed = onDeed,
        onMove = onMove,
        onSafe = function(player: Player, seconds: number)
            -- For the glow on their screen.
            player:SetAttribute("SafeUntil", Workspace:GetServerTimeNow() + seconds)
        end,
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
        -- The owning client simulates its character and starts the dash itself, so it answers the key at once.
        -- The rules above already decided mana, cooldown and i-frames. This only checks the ground it covered.
        dash = function(player: Player, _direction: vector, distance: number, duration: number)
            local root = getRoot(player)
            if not root then
                return
            end
            local from, startedAt = root.Position, Workspace:GetServerTimeNow()
            local before: { DodgeLimit.Dash } = dashes[player] or {}
            local recent: { DodgeLimit.Dash } = {}
            for _, earlier in before do
                if startedAt - earlier.at < 1 then
                    table.insert(recent, earlier)
                end
            end
            table.insert(recent, { at = startedAt, distance = distance })
            dashes[player] = recent
            task.delay(duration + DODGE_SETTLE, function()
                -- A new character or the end of the fight moves the player for other reasons.
                if getRoot(player) ~= root or not isFighting(player) then
                    return
                end
                local elapsed = Workspace:GetServerTimeNow() - startedAt
                local since: { DodgeLimit.Dash } = dashes[player] or {}
                local covered = math.max(distance, DodgeLimit.ground(since, startedAt))
                local allowed = DodgeLimit.clamp(from :: any, root.Position :: any, elapsed, covered)
                if allowed then
                    -- Stay on the dodge-start side of any wall, and never farther from `from` than `allowed`.
                    local fromAny: any = from
                    local allowedAny: any = allowed
                    local dx, dz = allowedAny.x - fromAny.x, allowedAny.z - fromAny.z
                    local travel = math.sqrt(dx * dx + dz * dz)
                    -- Playtests should show whether an honest player ever gets here, and whether lag explains it.
                    local now: any = root.Position
                    local went = math.sqrt((now.x - fromAny.x) ^ 2 + (now.z - fromAny.z) ^ 2)
                    warn(string.format(
                        "[ASCEND] Pulled back a dodge that covered %.1f studs (limit %.1f, ping %d ms)",
                        went, travel, math.round(player:GetNetworkPing() * 1000)
                    ))
                    local destination: any = allowed
                    if travel > 1e-3 then
                        local ignored: { Instance } = {}
                        local character = player.Character
                        if character then
                            table.insert(ignored, character)
                        end
                        local enemies = Workspace:FindFirstChild("Enemies")
                        if enemies then
                            table.insert(ignored, enemies)
                        end
                        local params = RaycastParams.new()
                        params.FilterType = Enum.RaycastFilterType.Exclude
                        params.FilterDescendantsInstances = ignored
                        params.RespectCanCollide = true
                        local hit = Workspace:Raycast(from, Vector3.new(dx, 0, dz), params)
                        destination = DodgeLimit.stopBeforeWall(fromAny, allowed, if hit then hit.Distance else nil)
                    end
                    root.CFrame = CFrame.new(destination) * root.CFrame.Rotation
                end
            end)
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
    isFighting = combat.IsFighting

    local service: ServiceTypes.CombatService = {
        HandleAction = combat.HandleAction,
        ApplyDamage = combat.ApplyDamage,
        GetCombatState = combat.GetCombatState,
        ApplyIncomingDamage = function(player: Player, amount: number, sourceId: string)
            return combat.ApplyIncomingDamage(player, amount, sourceId)
        end,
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
            dashes[player] = nil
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
        hitPlayer = combat.ApplyIncomingDamage,
        hasActed = combat.HasActed,
        isFighting = combat.IsFighting,
        isLoading = function(player: Player): boolean
            return loading[player] ~= nil
        end,
        join = combat.JoinEncounter,
        mend = combat.Mend,
        protect = combat.Protect,
        component = {
            name = "Combat",
            init = function() end,
            start = function()
                Players.PlayerRemoving:Connect(function(player)
                    service.CleanupPlayer(player)
                end)
                RunService.Heartbeat:Connect(function()
                    combat.Step()
                    afterStep()
                end)
            end,
        },
    }
end

return table.freeze({ create = create })
