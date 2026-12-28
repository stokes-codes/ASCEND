--!strict
-- Connects EnemyService to real bodies, pathfinding, the server clock and Heartbeat.
-- Keep rules out of this file: it needs Studio to test, and EnemyService does not.
local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatService = require("../../Combat/CombatService")
local EnemyService = require("../EnemyService")
local ServiceTypes = require("../../ServiceTypes")
local StalkerBody = require("./StalkerBody")
local StalkerPose = require("../StalkerPose")
local groundDash = require("../../Combat/Roblox/groundDash")

local ENEMY_GROUP = "AscendEnemies"
local PLAYER_GROUP = "AscendPlayers"
-- Walls that exist on one screen only, to stop the camera (client/Art/FloorRooms).
local CAMERA_GROUP = "CameraWalls"
-- From the middle of a body to just above its feet.
local LOW = Vector3.new(0, 2.4, 0)
local REPATH_SECONDS = 0.5
local WAYPOINT_REACHED = 2

export type Hooks = {
    -- Points on the arena floor. A wave needs at least as many points as enemies.
    getSpawnPoints: (encounterId: string, floor: number) -> { Vector3 },
    -- Both come from CombatRuntime. Pass functions that look it up when called: CombatRuntime is created after this.
    getEncounterPlayer: (encounterId: string) -> Player?,
    -- Optional. Without it, only walking wakes distant enemies.
    hasPlayerActed: ((encounterId: string) -> boolean)?,
    hitPlayer: (player: Player, amount: number, sourceId: string) -> (),
    onTell: (encounterId: string, tell: EnemyService.Tell) -> (),
    onCleared: (encounterId: string) -> (),
}
export type Runtime = {
    service: ServiceTypes.EnemyService,
    -- Pass to CombatRuntime.create.
    enemies: CombatService.Enemies,
    -- Living enemies for RunChanged.enemies.
    getSnapshots: (encounterId: string) -> { EnemyService.Snapshot },
    -- Register with Lifecycle.boot, before Combat.
    component: { name: string, init: () -> (), start: () -> () },
}
type Actor = {
    body: StalkerBody.StalkerBody,
    cancelDash: (() -> ())?,
    waypoints: { Vector3 },
    pathRequestedAt: number,
}

local function getRootPosition(player: Player): Vector3?
    local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    return if root and root:IsA("BasePart") then root.Position else nil
end

-- Enemies and players pass through each other. Otherwise a lunge would shove or fling the player.
local function setPlayerCollisions(character: Model)
    local function apply(instance: Instance)
        if instance:IsA("BasePart") then
            instance.CollisionGroup = PLAYER_GROUP
        end
    end
    character.DescendantAdded:Connect(apply)
    for _, descendant in character:GetDescendants() do
        apply(descendant)
    end
end

local function watchPlayer(player: Player)
    player.CharacterAdded:Connect(setPlayerCollisions)
    if player.Character then
        setPlayerCollisions(player.Character)
    end
end

local function create(hooks: Hooks): Runtime
    local folder = Instance.new("Folder")
    folder.Name = "Enemies"
    local actors: { [string]: Actor } = {}

    local function isPathClear(from: Vector3, to: Vector3): boolean
        local ignored: { Instance } = { folder }
        for _, player in Players:GetPlayers() do
            if player.Character then
                table.insert(ignored, player.Character)
            end
        end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = ignored
        params.RespectCanCollide = true
        return Workspace:Raycast(from, to - from, params) == nil
    end

    -- Pathfinding yields, so it runs in the background and the Stalker follows the last finished route.
    local function requestPath(enemyId: string, actor: Actor, goal: Vector3)
        local now = os.clock()
        if now - actor.pathRequestedAt < REPATH_SECONDS then
            return
        end
        actor.pathRequestedAt = now
        task.spawn(function()
            local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 6, AgentCanJump = false })
            local ok = pcall(path.ComputeAsync, path, actor.body.root.Position, goal)
            if ok and path.Status == Enum.PathStatus.Success and actors[enemyId] == actor then
                local waypoints: { Vector3 } = {}
                for index, waypoint in path:GetWaypoints() do
                    -- The first waypoint is where the Stalker already stands.
                    if index > 1 then
                        table.insert(waypoints, waypoint.Position)
                    end
                end
                actor.waypoints = waypoints
            end
        end)
    end

    local function nextStep(enemyId: string, actor: Actor, goal: Vector3): Vector3
        local position = actor.body.root.Position
        -- The low line finds a ledge that the high one passes over. The way up is a ramp.
        if isPathClear(position, goal) and isPathClear(position - LOW, goal - LOW) then
            table.clear(actor.waypoints)
            return goal
        end
        requestPath(enemyId, actor, goal)
        while actor.waypoints[1] do
            local offset = actor.waypoints[1] - position
            if Vector3.new(offset.X, 0, offset.Z).Magnitude > WAYPOINT_REACHED then
                return actor.waypoints[1]
            end
            table.remove(actor.waypoints, 1)
        end
        return goal
    end

    local function stopDash(actor: Actor)
        if actor.cancelDash then
            actor.cancelDash()
            actor.cancelDash = nil
        end
    end

    local world: EnemyService.World = {
        now = function(): number
            return Workspace:GetServerTimeNow()
        end,
        getSpawnPoints = function(encounterId: string, floor: number): { vector }
            return hooks.getSpawnPoints(encounterId, floor) :: any
        end,
        spawnBody = function(enemyId: string, archetypeId: string, position: vector)
            local body = StalkerBody.create(enemyId, archetypeId, position :: any, ENEMY_GROUP, folder)
            -- Only for the client's StalkerAnimator, like Pose below. No rule reads them.
            body.model:SetAttribute("SpawnedAt", Workspace:GetServerTimeNow())
            actors[enemyId] = {
                body = body,
                cancelDash = nil,
                waypoints = {},
                pathRequestedAt = -math.huge,
            }
        end,
        removeBody = function(enemyId: string, died: boolean)
            local actor = actors[enemyId]
            if actor then
                actors[enemyId] = nil
                stopDash(actor)
                StalkerBody.remove(actor.body, died)
            end
        end,
        getPose = function(enemyId: string)
            local actor = actors[enemyId]
            local root = actor and actor.body.root
            -- A Stalker whose Humanoid died to the world counts as lost, like one that fell out of it.
            return if root and root:IsDescendantOf(Workspace) and actor.body.humanoid.Health > 0
                then { position = root.Position :: any, facing = root.CFrame.LookVector :: any }
                else nil
        end,
        isPathClear = function(from: vector, to: vector): boolean
            return isPathClear(from :: any, to :: any)
        end,
        chase = function(enemyId: string, position: vector, speed: number)
            local actor = actors[enemyId]
            if actor then
                actor.body.humanoid.WalkSpeed = speed
                actor.body.humanoid.AutoRotate = true
                actor.body.humanoid:MoveTo(nextStep(enemyId, actor, position :: any))
            end
        end,
        halt = function(enemyId: string)
            local actor = actors[enemyId]
            if actor then
                stopDash(actor)
                StalkerBody.clearMarkings(actor.body)
                actor.body.humanoid.WalkSpeed = 0
                actor.body.humanoid.AutoRotate = false
            end
        end,
        face = function(enemyId: string, direction: vector)
            local actor = actors[enemyId]
            if actor then
                local position = actor.body.root.Position
                actor.body.root.CFrame = CFrame.lookAt(position, position + (direction :: any))
            end
        end,
        lunge = function(enemyId: string, direction: vector, distance: number, duration: number)
            local actor = actors[enemyId]
            if actor then
                stopDash(actor)
                actor.cancelDash = groundDash(actor.body.root, direction, distance, duration)
            end
        end,
        pose = function(enemyId: string, poseId: StalkerPose.PoseId)
            local actor = actors[enemyId]
            if actor then
                StalkerBody.pose(actor.body, poseId)
                actor.body.model:SetAttribute("Pose", poseId)
            end
        end,
    }

    local enemies = EnemyService.new(world, {
        getTargetPosition = function(encounterId: string): vector?
            local player = hooks.getEncounterPlayer(encounterId)
            return if player then getRootPosition(player) :: any else nil
        end,
        hasTargetActed = hooks.hasPlayerActed,
        hitTarget = function(encounterId: string, amount: number, sourceId: string)
            local player = hooks.getEncounterPlayer(encounterId)
            if player then
                hooks.hitPlayer(player, amount, sourceId)
            end
        end,
        onTell = function(encounterId: string, tell: EnemyService.Tell)
            local actor = actors[tell.sourceId]
            if actor then
                StalkerBody.showTell(actor.body, tell.tellId)
            end
            hooks.onTell(encounterId, tell)
        end,
        onCleared = hooks.onCleared,
    })

    local service: ServiceTypes.EnemyService = {
        SpawnEncounter = enemies.SpawnEncounter,
        ClearEncounter = enemies.ClearEncounter,
        GetAliveCount = enemies.GetAliveCount,
    }

    return {
        service = service,
        enemies = enemies.Enemies,
        getSnapshots = enemies.GetSnapshots,
        component = {
            name = "Enemies",
            init = function()
                PhysicsService:RegisterCollisionGroup(ENEMY_GROUP)
                PhysicsService:RegisterCollisionGroup(PLAYER_GROUP)
                PhysicsService:RegisterCollisionGroup(CAMERA_GROUP)
                PhysicsService:CollisionGroupSetCollidable(ENEMY_GROUP, PLAYER_GROUP, false)
                PhysicsService:CollisionGroupSetCollidable(CAMERA_GROUP, PLAYER_GROUP, false)
                folder.Parent = Workspace
            end,
            start = function()
                Players.PlayerAdded:Connect(watchPlayer)
                for _, player in Players:GetPlayers() do
                    watchPlayer(player)
                end
                RunService.Heartbeat:Connect(enemies.Step)
            end,
        },
    }
end

return table.freeze({ create = create })
