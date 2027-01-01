--!strict
-- Connects EnemyService to real bodies, pathfinding, the server clock and Heartbeat.
-- Keep rules out of this file: it needs Studio to test, and EnemyService does not.
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local CombatService = require("../../Combat/CombatService")
local BodyPlans = require("../BodyPlans")
local EnemyService = require("../EnemyService")
local ServiceTypes = require("../../ServiceTypes")
local StalkerBody = require("./StalkerBody")
local TellParts = require("./TellParts")
local groundDash = require("../../Combat/Roblox/groundDash")

local ENEMY_GROUP = "AscendEnemies"
local PLAYER_GROUP = "AscendPlayers"
-- Walls that exist on one screen only, to stop the camera (client/Art/FloorRooms).
local CAMERA_GROUP = "CameraWalls"
-- Walls that nobody sees and that only stop a walk (Tower/Roblox/RoomBuilder).
local UNSEEN_WALL = "AscendUnseenWall"
-- From just above the feet to the ground.
local ANKLE = 0.6
-- How far apart the ground is checked, and how much it may change on the way. A ramp rises 0.5.
local GROUND_STEP, GROUND_CHANGE = 2, 1.2
-- From the middle of a player to just above their feet.
local LOW_TARGET = Vector3.new(0, 2.4, 0)
local REPATH_SECONDS = 0.5
local WAYPOINT_REACHED = 2

export type Hooks = {
    -- Points on the arena floor. A wave needs at least as many points as enemies.
    getSpawnPoints: (encounterId: string, floor: number) -> { Vector3 },
    -- Both come from CombatRuntime. Pass functions that look it up when called: CombatRuntime is created after this.
    getEncounterPlayer: (encounterId: string) -> Player?,
    -- Everybody alive in the room of an encounter. Without it there is only that player.
    getStanding: ((encounterId: string) -> { Player })?,
    -- Optional. Without it, only walking wakes distant enemies.
    hasPlayerActed: ((encounterId: string) -> boolean)?,
    -- Optional. Without it everybody gets the normal floors.
    isLearning: ((player: Player, floor: number) -> boolean)?,
    hitPlayer: (player: Player, amount: number, sourceId: string, canParry: boolean) -> (),
    onTell: (encounterId: string, tell: EnemyService.Tell) -> (),
    onCleared: (encounterId: string) -> (),
}
export type Runtime = {
    service: ServiceTypes.EnemyService,
    -- Pass to CombatRuntime.create.
    enemies: CombatService.Enemies,
    -- Living enemies for RunChanged.enemies.
    getSnapshots: (encounterId: string) -> { EnemyService.Snapshot },
    -- For runs with several players. The approved contract knows one player for one encounter.
    teams: {
        spawn: (encounterId: string, floor: number, seed: number, options: EnemyService.Options) -> CombatService.Result,
        hasBoss: (floor: number) -> boolean,
        withdraw: (encounterId: string) -> (),
        giveBack: (encounterId: string) -> (),
        setStrength: (encounterId: string, strength: number) -> (),
    },
    -- Register with Lifecycle.boot, before Combat.
    component: { name: string, init: () -> (), start: () -> () },
}
type Actor = {
    body: StalkerBody.StalkerBody,
    cancelDash: (() -> ())?,
    waypoints: { Vector3 },
    pathRequestedAt: number,
    -- Both go with the body, whatever happens to it.
    ring: { BasePart },
    scar: { BasePart },
    -- What still falls on the floor.
    drops: { BasePart },
    bolt: BasePart?,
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
    -- By encounter: where helpers are about to come up.
    local marked: { [string]: { BasePart } } = {}

    local function solidWorld(extra: { Instance }): RaycastParams
        local ignored: { Instance } = { folder }
        table.move(extra, 1, #extra, 2, ignored)
        for _, player in Players:GetPlayers() do
            if player.Character then
                table.insert(ignored, player.Character)
            end
        end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = ignored
        params.RespectCanCollide = true
        return params
    end

    local function isPathClear(from: Vector3, to: Vector3): boolean
        return Workspace:Raycast(from, to - from, solidWorld({})) == nil
    end

    local function isSightClear(from: Vector3, to: Vector3): boolean
        return Workspace:Raycast(from, to - from, solidWorld(CollectionService:GetTagged(UNSEEN_WALL))) == nil
    end

    local function groundBelow(position: Vector3, depth: number, params: RaycastParams): Vector3?
        local hit = Workspace:Raycast(position, Vector3.yAxis * -depth, params)
        return if hit then hit.Position else nil
    end

    -- Follows the ground from one point to the other: how high it is at the end, or nil at the first drop, step or hole.
    local function floorAt(from: Vector3, to: Vector3): number?
        local params = solidWorld({})
        local ground = groundBelow(from, 8, params)
        if not ground then
            return nil
        end
        local way = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
        local steps = math.max(math.ceil(way.Magnitude / GROUND_STEP), 1)
        local height = ground.Y
        for index = 1, steps do
            local at = from + way * (index / steps)
            local found = groundBelow(Vector3.new(at.X, height + GROUND_CHANGE, at.Z), GROUND_CHANGE * 2, params)
            if not found then
                return nil
            end
            height = found.Y
        end
        return height
    end

    -- The box starts above the step a body can take, so that the ground and a ramp do not count.
    local function hasRoom(plan: BodyPlans.Plan, from: Vector3, to: Vector3): boolean
        local ground = floorAt(from, to)
        if not ground then
            return false
        end
        local params = solidWorld({})
        local around = OverlapParams.new()
        around.FilterType = params.FilterType
        around.FilterDescendantsInstances = params.FilterDescendantsInstances
        around.RespectCanCollide = true
        around.MaxParts = 1
        local width, height = plan.agentRadius * 2, plan.height * 2 - GROUND_CHANGE
        local middle = CFrame.new(to.X, ground + GROUND_CHANGE + height / 2, to.Z)
        return #Workspace:GetPartBoundsInBox(middle, Vector3.new(width, height, width), around) == 0
    end

    -- An attack on a player in the air still lies on the ground below them.
    local function onGround(position: Vector3): Vector3
        return groundBelow(position, 40, solidWorld({})) or position - Vector3.yAxis * 3
    end

    -- Pathfinding yields, so it runs in the background and the Stalker follows the last finished route.
    local function requestPath(enemyId: string, actor: Actor, goal: Vector3)
        local now = os.clock()
        if now - actor.pathRequestedAt < REPATH_SECONDS then
            return
        end
        actor.pathRequestedAt = now
        task.spawn(function()
            local path = PathfindingService:CreatePath({
                AgentRadius = actor.body.plan.agentRadius, AgentHeight = actor.body.plan.height * 2, AgentCanJump = false,
            })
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
        local low = Vector3.yAxis * (actor.body.plan.height - ANKLE)
        if isPathClear(position, goal) and isPathClear(position - low, goal - LOW_TARGET) then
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

    local function setRing(actor: Actor, parts: { BasePart })
        for _, part in actor.ring do
            part:Destroy()
        end
        actor.ring = parts
    end

    local function setScar(actor: Actor, parts: { BasePart })
        for _, part in actor.scar do
            part:Destroy()
        end
        actor.scar = parts
    end

    local function clearDrops(actor: Actor)
        for _, part in actor.drops do
            part:Destroy()
        end
        table.clear(actor.drops)
    end

    local function setBolt(actor: Actor, bolt: BasePart?)
        if actor.bolt then
            actor.bolt:Destroy()
        end
        actor.bolt = bolt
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
                ring = {},
                scar = {},
                drops = {},
                bolt = nil,
            }
        end,
        removeBody = function(enemyId: string, died: boolean)
            local actor = actors[enemyId]
            if actor then
                actors[enemyId] = nil
                clearDrops(actor)
                stopDash(actor)
                setRing(actor, {})
                setScar(actor, {})
                setBolt(actor, nil)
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
        isSightClear = function(from: vector, to: vector): boolean
            return isSightClear(from :: any, to :: any)
        end,
        hasFloor = function(from: vector, to: vector): boolean
            return floorAt(from :: any, to :: any) ~= nil
        end,
        hasRoom = function(enemyId: string, from: vector, to: vector): boolean
            local actor = actors[enemyId]
            return actor ~= nil and hasRoom(actor.body.plan, from :: any, to :: any)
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
        pose = function(enemyId: string, poseId: string)
            local actor = actors[enemyId]
            if actor then
                -- Every tell sets its pose first, and any other pose ends the one before it.
                StalkerBody.clearMarkings(actor.body)
                StalkerBody.pose(actor.body, poseId)
                actor.body.model:SetAttribute("Pose", poseId)
            end
        end,
        ring = function(enemyId: string, ring)
            local actor = actors[enemyId]
            if actor then
                local parts: { BasePart } = if ring
                    then TellParts.ring(onGround(ring.center :: any), ring.radius, ring.duration, folder, StalkerBody.look(actor.body))
                    else {}
                if ring then
                    for _, part in parts do
                        part:SetAttribute("Move", ring.move)
                        part:SetAttribute("PullRadius", ring.pulls and ring.pulls.radius)
                        part:SetAttribute("PullSpeed", ring.pulls and ring.pulls.speed)
                    end
                end
                setRing(actor, parts)
            end
        end,
        moveRing = function(enemyId: string, center: vector)
            local actor = actors[enemyId]
            if actor and actor.ring[1] then
                local ground = onGround(center :: any)
                for _, part in actor.ring do
                    local over = part.Position.Y - actor.ring[1].Position.Y
                    part.CFrame = part.CFrame.Rotation + ground + Vector3.yAxis * (TellParts.OUTLINE_HEIGHT + over)
                end
            end
        end,
        scar = function(enemyId: string, scar)
            local actor = actors[enemyId]
            if actor then
                setScar(actor, if scar
                    then TellParts.scar(onGround(scar.center :: any), scar.radius, scar.duration, folder, StalkerBody.look(actor.body))
                    else {})
            end
        end,
        show = function(enemyId: string, name: string, value: any)
            local actor = actors[enemyId]
            if actor then
                actor.body.model:SetAttribute(name, value)
            end
        end,
        order = function(enemyId: string, order: number)
            local actor = actors[enemyId]
            if actor then
                actor.body.model:SetAttribute("TellOrder", order)
            end
        end,
        shades = function(enemyId: string, shades)
            local actor = actors[enemyId]
            if actor then
                actor.body.model:SetAttribute("ShadesAt", if shades then onGround(shades.center :: any) else nil)
                actor.body.model:SetAttribute("Shades", if shades then shades.count else nil)
            end
        end,
        drop = function(enemyId: string, ring)
            local actor = actors[enemyId]
            if not actor then
                return
            elseif not ring then
                clearDrops(actor)
                return
            end
            local parts = TellParts.ring(onGround(ring.center :: any), ring.radius, ring.duration, folder, StalkerBody.look(actor.body))
            for _, part in parts do
                part:SetAttribute("Move", ring.move)
                -- A little longer than it falls, so that every screen sees it land.
                Debris:AddItem(part, ring.duration + 0.15)
                table.insert(actor.drops, part)
            end
        end,
        warp = function(enemyId: string, position: vector)
            local actor = actors[enemyId]
            if actor then
                stopDash(actor)
                table.clear(actor.waypoints)
                local root = actor.body.root
                local ground = onGround(position :: any)
                root.CFrame = root.CFrame.Rotation + ground + Vector3.yAxis * actor.body.plan.height
                root.AssemblyLinearVelocity = Vector3.zero
            end
        end,
        aura = function(enemyId: string, name: string, endsAt: number?, from: string?)
            local actor = actors[enemyId]
            if actor then
                actor.body.model:SetAttribute(name .. "EndsAt", endsAt)
                actor.body.model:SetAttribute(name .. "From", if endsAt then from else nil)
            end
        end,
        bolt = function(enemyId: string, bolt)
            local actor = actors[enemyId]
            if actor then
                setBolt(actor, if bolt
                    then TellParts.bolt(bolt.position :: any, bolt.direction :: any, bolt.speed, folder, StalkerBody.look(actor.body))
                    else nil)
            end
        end,
        burst = function(enemyId: string, center: vector, radius: number)
            local actor = actors[enemyId]
            if actor then
                TellParts.burst(onGround(center :: any), radius, folder, StalkerBody.look(actor.body))
            end
        end,
        mark = function(encounterId: string, archetypeId: string, marks)
            local before = marked[encounterId]
            if before then
                for _, part in before do
                    part:Destroy()
                end
            end
            local parts: { BasePart } = {}
            local plan = BodyPlans[archetypeId]
            local main, core = plan.tellColor, plan.tellCore
            local look: TellParts.Look = {
                main = Color3.fromRGB(main[1], main[2], main[3]), core = Color3.fromRGB(core[1], core[2], core[3]), style = "Rise",
            }
            for _, mark in marks do
                local center = onGround((mark.center :: any) + Vector3.yAxis)
                table.move(TellParts.ring(center, mark.radius, mark.duration, folder, look), 1, 2, #parts + 1, parts)
            end
            marked[encounterId] = nil
            if #parts > 0 then
                marked[encounterId] = parts
            end
        end,
    }

    local enemies = EnemyService.new(world, {
        getTargetPosition = function(encounterId: string): vector?
            local player = hooks.getEncounterPlayer(encounterId)
            return if player then getRootPosition(player) :: any else nil
        end,
        hasTargetActed = hooks.hasPlayerActed,
        isLearning = function(encounterId: string, floor: number): boolean
            local player = hooks.getEncounterPlayer(encounterId)
            return player ~= nil and hooks.isLearning ~= nil and hooks.isLearning(player, floor)
        end,
        getPeople = if hooks.getStanding then function(encounterId: string): { { who: any, position: vector, isPrey: boolean } }
            local people = {}
            local prey = hooks.getEncounterPlayer(encounterId)
            for _, player in hooks.getStanding(encounterId) do
                local position = getRootPosition(player)
                if position then
                    table.insert(people, { who = player, position = position :: any, isPrey = player == prey })
                end
            end
            return people
        end else nil,
        hitTarget = function(encounterId: string, amount: number, sourceId: string, canParry: boolean, who: any?)
            local player = (who :: Player?) or hooks.getEncounterPlayer(encounterId)
            if player then
                hooks.hitPlayer(player, amount, sourceId, canParry)
            end
        end,
        onTell = function(encounterId: string, tell: EnemyService.Tell)
            local actor = actors[tell.sourceId]
            if actor then
                StalkerBody.showTell(actor.body, tell.tellId, tell.duration)
            end
            hooks.onTell(encounterId, tell)
        end,
        onCleared = hooks.onCleared,
    })

    local service: ServiceTypes.EnemyService = {
        SpawnEncounter = function(encounterId: string, floor: number, seed: number)
            return enemies.SpawnEncounter(encounterId, floor, seed)
        end,
        ClearEncounter = enemies.ClearEncounter,
        GetAliveCount = enemies.GetAliveCount,
    }

    return {
        service = service,
        enemies = enemies.Enemies,
        getSnapshots = enemies.GetSnapshots,
        teams = {
            spawn = enemies.SpawnEncounter, hasBoss = enemies.HasBoss, withdraw = enemies.Withdraw, giveBack = enemies.Return, setStrength = enemies.SetStrength,
        },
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
