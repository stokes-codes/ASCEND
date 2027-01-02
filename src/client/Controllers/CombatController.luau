--!strict
-- Turns key presses into combat. It moves, turns and animates your own character at once and tells the server what
-- you did. The server alone decides cost, cooldown, invulnerability, hits and damage.
-- Rules that need no Studio live in ../Combat and are tested by tests/combat_input.luau.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ActionGate = require(script.Parent.Parent.Combat.ActionGate)
local AimAssist = require(script.Parent.Parent.Combat.AimAssist)
local DashCurve = require(script.Parent.Parent.Combat.DashCurve)
local HitFeed = require(script.Parent.Parent.Combat.HitFeed)
local Team = require(script.Parent.Team)
local PoseJoints = require(script.Parent.Parent.Combat.PoseJoints)
local RemoteGate = require(script.Parent.Parent.Combat.RemoteGate)
local Timing = require(script.Parent.Parent.Combat.Timing)
local CombatEffects = require(script.Parent.Parent.Effects.CombatEffects)
local CombatPose = require(script.Parent.Parent.Effects.CombatPose)
local DefeatMotion = require(script.Parent.Parent.Effects.DefeatMotion)
local Farewell = require(script.Parent.Parent.Effects.Farewell)
local FinalBlow = require(script.Parent.Parent.Effects.FinalBlow)
local LockedSkillPose = require(script.Parent.Parent.Effects.LockedSkillPose)
local MotionMath = require(script.Parent.Parent.Effects.MotionMath)
local MoveShow = require(script.Parent.Parent.Effects.MoveShow)
local PlayerClips = require(script.Parent.Parent.Effects.PlayerClips)
local PlayerMotion = require(script.Parent.Parent.Effects.PlayerMotion)
local PowerFlourish = require(script.Parent.Parent.Effects.PowerFlourish)
local Ragdoll = require(script.Parent.Parent.Effects.Ragdoll)
local ScreenEffects = require(script.Parent.Parent.Effects.ScreenEffects)
local SkillEffects = require(script.Parent.Parent.Effects.SkillEffects)
local StrikeClips = require(script.Parent.Parent.Effects.StrikeClips)
local EnemyTells = require(script.Parent.Parent.Effects.EnemyTells)
local StalkerAnimator = require(script.Parent.Parent.Effects.StalkerAnimator)
local DummyModels = require(script.Parent.Parent.Art.DummyModels)
local WorldModels = require(script.Parent.Parent.Art.WorldModels)
local Settings = require(script.Parent.Parent.UI.Settings)
local PracticeHits = require(ReplicatedStorage.ASCEND.PracticeHits)
local Skills = require(ReplicatedStorage.ASCEND.Skills)

local REMOTE_TIMEOUT = 60
-- Above the default camera and shift lock bindings, so Left Shift always dodges during a fight.
local DODGE_PRIORITY = Enum.ContextActionPriority.High.Value + 1
-- Block and Parry turn you to a Stalker within this many studs.
local GUARD_RANGE = 12
local TURN_SPEED = math.rad(1800)
local FOLLOW_THROUGH = 0.12
-- Half the body, and the heights at which a dodge looks for walls. Low trim on the floor does not stop it.
local BODY = 1
local WALL_HEIGHTS = { -1, 1 }
local MAX_DASH_SPEED = 120
-- A body without every joint, such as an R6 one, is searched again only this often.
local RESCAN = 0.5
-- How often the nearest Stalker is noted, so the killing hit still knows it after the server has removed it.
local THREAT_SECONDS = 0.1

export type Controller = {
    init: () -> (),
    start: () -> (),
    press: (actionId: string) -> (),
    release: (actionId: string) -> (),
    -- Called when a press cannot work yet, so the HUD can say why.
    setOnRefused: (callback: (actionId: string, reason: string) -> ()) -> (),
    -- Called for every action that goes out, for its sound.
    setOnAction: (callback: (actionId: string) -> ()) -> (),
    -- For the opening scene: the body is on its knees and gets up. False while there is no body to show it on.
    arise: () -> boolean,
    settle: () -> (),
}
type Body = { character: Model, root: BasePart, humanoid: Humanoid }
type Dash = { root: BasePart, direction: vector, position: vector, elapsed: number, stretch: number? }
type Threat = { position: Vector3, notedAt: number }
type Defeat = {
    character: Model, startedAt: number, stage: string,
    -- Which way the body staggers, and the hip as the stagger left it.
    throw: Vector3, fall: string, hip: Instance?, sunk: CFrame,
    -- What the camera follows. The lying body would pull it under the floor.
    watched: Part, height: number,
}
type Playing = { name: string, startedAt: number, seconds: number, holds: boolean }

-- Studs over the middle of the body, where the normal camera looks.
local WATCH_HEIGHT = 1.5

local KEYS: { [Enum.KeyCode]: string } = {
    [Enum.KeyCode.ButtonR2] = "Basic",
    [Enum.KeyCode.ButtonB] = "Dodge",
    [Enum.KeyCode.ButtonX] = "Parry",
    [Enum.KeyCode.ButtonL1] = "Block",
    [Enum.KeyCode.ButtonY] = "Skill1",
    [Enum.KeyCode.ButtonR1] = "Skill2",
    [Enum.KeyCode.ButtonL2] = "Skill3",
    [Enum.KeyCode.DPadUp] = "Ultimate",
}

-- The keyboard follows the settings of the player. Dodge has its own way in, because of shift lock.
local function actionFor(input: InputObject): string?
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        return "Basic"
    end
    local id = KEYS[input.KeyCode] or Settings.actionOf(input.KeyCode.Name)
    return if id == "Dodge" and input.UserInputType == Enum.UserInputType.Keyboard then nil else id
end

local function flat(value: Vector3): Vector3
    return Vector3.new(value.X, 0, value.Z)
end

local function turned(pitch: number, yaw: number, roll: number): CFrame
    return CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
end

local function getBody(): Body?
    local character = Players.LocalPlayer.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
        return { character = character, root = root, humanoid = humanoid }
    end
    return nil
end

-- An invisible point for the camera, as high as it was over the standing body.
local function watch(root: BasePart): Part
    local point = Instance.new("Part")
    point.Name = "ASCENDFallenView"
    point.Anchored, point.Transparency, point.Size = true, 1, Vector3.one * 0.2
    point.CanCollide, point.CanQuery, point.CanTouch = false, false, false
    point.Position = root.Position + Vector3.yAxis * WATCH_HEIGHT
    point.Parent = Workspace
    local camera = Workspace.CurrentCamera
    if camera then
        camera.CameraSubject = point
    end
    return point
end

-- The new body gets the camera by itself. This is for a defeat that ends any other way.
local function unwatch(point: Part)
    local camera, character = Workspace.CurrentCamera, Players.LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if camera and humanoid and camera.CameraSubject == point then
        camera.CameraSubject = humanoid
    end
    point:Destroy()
end

local CombatController = {}

function CombatController.new(): Controller
    local gate = ActionGate.new()
    local feed = HitFeed.new()
    local remote: RemoteEvent? = nil
    local runId: string? = nil
    -- In a run, in the training area of the lobby, or either.
    local inRun, practising, fighting = false, false, false
    local living: { [string]: boolean } = {}
    local dash: Dash? = nil
    local facing: { direction: Vector3, endsAt: number }? = nil
    local playing: Playing? = nil
    -- Stops the last effect of each skill, when the server refuses it or a stun breaks it.
    local stopSkill: { [string]: (onlyWindup: boolean?) -> () } = {}
    -- The stops go too: each holds the body it was cast with.
    local function endSkills()
        SkillEffects.stopAll()
        table.clear(stopSkill)
    end
    local lowerGuard: (() -> ())? = nil
    local blockHeld = false
    local serverBlocking = false
    local lastAction = ""
    local lastAttackAt = -math.huge
    local onRefused: (string, string) -> () = function() end
    local onAction: (string) -> () = function() end
    local remoteGate = RemoteGate.new()
    local poseCache: { character: Model, joints: { Instance }, scannedAt: number }? = nil
    local motion = PlayerMotion.new()
    local flourish = PowerFlourish.new()
    local threat: Threat? = nil
    local fallPose = PlayerClips.new()
    local defeat: Defeat? = nil
    -- The body that made the kill that cleared the floor.
    local finish: BasePart? = nil
    local posedCharacter: Model? = nil
    local snapshotHealth = math.huge
    local powerId: string? = nil
    -- Whether this server has skills that open with levels, and the player's level.
    local skillsOn, level = false, 1
    local stunned = false
    local snapshotDead = false
    -- Reused every pose frame so the flourish does not allocate a new input table.
    local motionInput: PlayerMotion.Input = {
        deltaTime = 0,
        forward = 0,
        side = 0,
        fighting = false,
        dodge = nil :: number?,
        reduced = false,
        blocking = false :: boolean?,
        parrying = false :: boolean?,
        busy = false :: boolean?,
        stunned = false :: boolean?,
        dead = false :: boolean?,
        airborne = false :: boolean?,
    }
    local flourishInput: PowerFlourish.Input = {
        deltaTime = 0,
        reduced = false,
        busy = false :: boolean?,
        suppressed = false :: boolean?,
    }
    -- The normal animation under each joint, and what was written over it.
    local layers: { [Instance]: { base: CFrame, written: CFrame } } = {}
    -- How the joints stood when one attack took over from another, and when that was.
    local carried: { [Instance]: CFrame }, carriedAt = {}, -math.huge
    -- 1 for somebody who stands, 0 for somebody who walks. The legs of an attack go with it.
    local standing = 1
    local wallParams = RaycastParams.new()
    wallParams.FilterType = Enum.RaycastFilterType.Exclude
    wallParams.RespectCanCollide = true
    local collection = game:GetService("CollectionService")

    local function findEnemy(enemyId: string): Model?
        local enemies = Workspace:FindFirstChild("Enemies")
        local models: { Instance } = if enemies then enemies:GetChildren() else {}
        for _, model in models do
            if model:IsA("Model") and model:GetAttribute("EnemyId") == enemyId then
                return model
            end
        end
        return nil
    end

    local function findDummies(): { Model }
        local tower = Workspace:FindFirstChild("Tower")
        local found: { Model } = {}
        for _, name in { "Sanctuary", "Bastion" } do
            local room = tower and tower:FindFirstChild(name)
            local models: { Instance } = if room then room:GetChildren() else {}
            for _, model in models do
                if model:IsA("Model") and model:GetAttribute("Dummy") then
                    table.insert(found, model)
                end
            end
        end
        return found
    end

    local function getTargets(): { vector }
        local targets: { vector } = {}
        local dummies: { Model } = if practising then findDummies() else {}
        for _, dummy in dummies do
            local root = dummy.PrimaryPart
            if root then
                table.insert(targets, root.Position :: any)
            end
        end
        for enemyId in living do
            local model = findEnemy(enemyId)
            local root = model and model.PrimaryPart
            if root then
                table.insert(targets, root.Position :: any)
            end
        end
        return targets
    end

    local function hasFreeMouse(): boolean
        local input = UserInputService:GetLastInputType()
        return UserInputService.MouseEnabled and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter
            and input ~= Enum.UserInputType.Touch and input ~= Enum.UserInputType.Gamepad1
    end

    -- While the right mouse button turns the camera, the cursor is stuck somewhere on the screen.
    local function isTurningCamera(): boolean
        return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition
    end

    -- With a free mouse you attack where you point. Touch, gamepad and a mouse that is locked or turns the camera use the
    -- camera.
    local function pointer(body: Body): Vector3
        local camera = Workspace.CurrentCamera
        if not camera then
            return body.root.CFrame.LookVector
        end
        if hasFreeMouse() and not isTurningCamera() then
            local mouse = UserInputService:GetMouseLocation()
            local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
            local height = body.root.Position.Y - ray.Origin.Y
            -- Above the horizon there is no ground to point at, so the ray's own direction is used.
            if math.abs(ray.Direction.Y) > 0.02 and height / ray.Direction.Y > 0 then
                return ray.Origin + ray.Direction * (height / ray.Direction.Y) - body.root.Position
            end
            return ray.Direction
        end
        return camera.CFrame.LookVector
    end

    local function aimAt(body: Body, reach: number, onlyPointed: boolean?): Vector3
        local look: any = body.root.CFrame.LookVector
        return AimAssist.pick(
            body.root.Position :: any, pointer(body) :: any, getTargets(), reach, look, onlyPointed
        ) :: any
    end

    -- The three elemental skills always go where the camera looks, also with a free mouse.
    local function aimAlongCamera(body: Body): Vector3
        local camera = Workspace.CurrentCamera
        local look: any = body.root.CFrame.LookVector
        return AimAssist.pick(
            body.root.Position :: any, if camera then camera.CFrame.LookVector :: any else look, {}, 0, look
        ) :: any
    end

    local function face(direction: Vector3, seconds: number)
        facing = { direction = direction, endsAt = os.clock() + seconds }
    end

    local function play(name: string, seconds: number, holds: boolean?)
        if playing then
            table.clear(carried)
            carriedAt = os.clock()
            for joint, layer in layers do
                carried[joint] = layer.written
            end
        end
        playing = { name = name, startedAt = os.clock(), seconds = seconds, holds = holds == true }
    end

    local function stopGuard()
        blockHeld = false
        if lowerGuard then
            lowerGuard()
            lowerGuard = nil
        end
        if playing and playing.holds then
            playing = nil
        end
    end

    local function stopDash()
        local current = dash
        dash = nil
        local body = getBody()
        if current and body and body.root == current.root then
            local walk = flat(body.humanoid.MoveDirection) * body.humanoid.WalkSpeed
            body.root.AssemblyLinearVelocity = walk + Vector3.yAxis * body.root.AssemblyLinearVelocity.Y
        end
    end

    local function poseJoints(character: Model): { Instance }
        local cached = poseCache
        if cached and cached.character == character and (#cached.joints >= PoseJoints.count or os.clock() - cached.scannedAt < RESCAN) then
            local stale = false
            for _, joint in cached.joints do
                if joint.Parent == nil then
                    stale = true
                    break
                end
            end
            if not stale then
                return cached.joints
            end
        end
        local joints: { Instance } = {}
        for _, joint in character:GetDescendants() do
            if PoseJoints.usable(joint.Name, joint.ClassName, joint:IsA("Motor6D")) then
                table.insert(joints, joint)
            end
        end
        poseCache = { character = character, joints = joints, scannedAt = os.clock() }
        -- An older body is scanned again and again. Its joints still hold what was written over them.
        if not cached or cached.character ~= character then
            table.clear(layers)
        end
        return joints
    end

    -- Runs after the normal animation, so `moved` and `limbs` lean on top of it. `pose` then replaces the joints it names.
    -- `sink` is how many studs the hips go down.
    local function writePose(
        character: Model, moved: { [string]: any }, limbs: { [string]: any }?, sink: number, pose: { [string]: any }, weight: number
    )
        local blend = MotionMath.blend(os.clock() - carriedAt)
        for _, joint in poseJoints(character) do
            local motor = joint :: any
            local layer = layers[joint]
            local added, target = moved[joint.Name] or (limbs and limbs[joint.Name]), pose[joint.Name]
            local animated: CFrame = motor.Transform
            -- A joint that no animation moved this frame still holds what was written last. Adding to that would pile up.
            local base = if layer and animated:FuzzyEq(layer.written) then layer.base else animated
            local before = if blend < 1 then carried[joint] else nil
            if not added and not target and not before then
                -- An arm or leg that a win has let go of.
                if layer then
                    motor.Transform = base
                    layers[joint] = nil
                end
                continue
            end
            local result = if added then turned(added.pitch, added.yaw, added.roll) * base else base
            if target then
                -- Unlocked CombatPose joints have no roll, so this stays 0 and keeps Basic, Skill1, Dodge, Block and Parry unchanged.
                result = result:Lerp(turned(target.pitch, target.yaw, target.roll or 0), weight * (target.share or 1))
            end
            if sink > 0 and joint.Name == "Root" then
                result = CFrame.new(0, -sink, 0) * result
            end
            if before then
                result = before:Lerp(result, blend)
            end
            motor.Transform = result
            if layer then
                layer.base = base
                layer.written = result
            else
                layers[joint] = { base = base, written = result }
            end
        end
    end

    local function refreshWallFilter(character: Model)
        -- A streamed vault can change even when the character and enemies do not.
        local excluded = collection:GetTagged("ASCENDCameraVault")
        table.insert(excluded, character)
        local enemies = Workspace:FindFirstChild("Enemies")
        if enemies then table.insert(excluded, enemies) end
        wallParams.FilterDescendantsInstances = excluded
    end

    local function castWalls(body: Body): DashCurve.Cast
        refreshWallFilter(body.character)
        return function(from: vector, move: vector): (number?, vector?)
            local forward = vector.normalize(move)
            local side = vector.create(-forward.z, 0, forward.x) * (BODY * 0.9)
            local length = vector.magnitude(move)
            local nearest: number?, normal: vector? = nil, nil
            for _, height in WALL_HEIGHTS do
                for offset = -1, 1 do
                    local start = from + side * offset + vector.create(0, height, 0)
                    local result = Workspace:Raycast(start :: any, (forward * (length + BODY)) :: any, wallParams)
                    if result and (not nearest or result.Distance - BODY < nearest) then
                        nearest, normal = result.Distance - BODY, result.Normal :: any
                    end
                end
            end
            return nearest, normal
        end
    end

    -- Shows an action that was just sent, without waiting for the answer.
    local function perform(body: Body, id: string, aim: Vector3)
        local root = body.root
        if id == "Basic" then
            local index = gate.comboStep
            local attack = Timing.Basic.combo[index]
            local seconds = attack.windup + attack.active + FOLLOW_THROUGH
            face(aim, seconds)
            play(StrikeClips.pick("Basic" .. index, body.character:FindFirstChild("ASCENDSword") ~= nil), seconds)
            CombatEffects.swing(root, aim, attack.reach, attack.arcDegrees, attack.windup, attack.active, index == 2)
            if index == 3 then
                CombatEffects.slam(root, aim, attack.reach, attack.arcDegrees, attack.windup)
            end
        elseif id == "Skill1" and gate.skills.Skill1 and powerId ~= "Flame" then
            local skill = Skills.get(powerId, "Skill1") :: Skills.Skill
            local dashing = skill.dash
            local name = tostring(powerId) .. "Skill1"
            local seconds = if dashing then dashing.duration else skill.windup + 0.1 + FOLLOW_THROUGH
            face(aim, seconds)
            play(name, seconds)
            stopSkill[id] = SkillEffects.play(name, body.character, root, aim, getTargets(), function()
                return if dashing then aim else aimAlongCamera(body)
            end)
            if dashing then
                body.humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
                body.humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
                dash = {
                    root = root, direction = aim :: any, position = root.Position :: any, elapsed = 0,
                    stretch = dashing.distance / Timing.Dodge.distance,
                }
                ScreenEffects.play("Dash", aim)
            end
        elseif id == "Skill1" then
            local attack = Timing.Skill1
            local seconds = attack.windup + attack.active + FOLLOW_THROUGH
            face(aim, seconds)
            play("Skill1", seconds)
            CombatEffects.sweep(root, aim, attack.reach, attack.arcDegrees, attack.windup, attack.active)
            stopSkill[id] = SkillEffects.play("FlameSkill1", body.character, root, aim, getTargets())
            -- With the flames, not with the key.
            task.delay(attack.windup, function()
                if lastAction == "Skill1" and fighting and root.Parent then
                    ScreenEffects.play("Power", aim)
                end
            end)
        elseif LockedSkillPose.locked(id) then
            -- Only skills the player opened get this far. The pose stays off while stunned or dead.
            if stunned or snapshotDead then
                return
            end
            local clip = LockedSkillPose.clipName(powerId, id)
            if clip then
                local seconds = LockedSkillPose.seconds(clip)
                face(aim, seconds)
                play(clip, seconds)
                stopSkill[id] = SkillEffects.play(clip, body.character, root, aim, getTargets(), function()
                    return aimAlongCamera(body)
                end)
            end
        elseif id == "Dodge" then
            -- Without this, hitting a wall in mid-air could drop the player on their back for three seconds.
            body.humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
            body.humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
            dash = { root = root, direction = aim :: any, position = root.Position :: any, elapsed = 0 }
            face(aim, Timing.Dodge.duration)
            play("Dodge", Timing.Dodge.duration)
            CombatEffects.dodge(body.character, Timing.Dodge.duration)
            ScreenEffects.play("Dash", aim)
        elseif id == "Parry" then
            face(aim, Timing.Parry.window)
            play("Parry", Timing.Parry.window + FOLLOW_THROUGH)
            CombatEffects.parry(root)
        elseif id == "Block" then
            blockHeld = true
            lowerGuard = CombatEffects.guard(root)
            play("Block", 1, true)
        end
    end

    local function send(id: string)
        local body, combatAction = getBody(), remote
        if not body then
            return
        end
        if not combatAction then
            if RemoteGate.missing(remoteGate) then
                warn("[ASCEND] CombatAction is not ready, so this combat key was not sent")
            end
            onRefused(id, "Waiting")
            return
        end
        stopGuard()
        ActionGate.sent(gate, id, os.clock())
        local aim: Vector3
        if id == "Dodge" then
            local move = flat(body.humanoid.MoveDirection)
            local direction = if move.Magnitude >= 1e-3 then move else flat(body.root.CFrame.LookVector)
            aim = if direction.Magnitude >= 1e-3 then direction.Unit else -Vector3.zAxis
        else
            local ownWay = id == "Skill1" and gate.skills.Skill1 ~= nil and powerId ~= "Flame"
            aim = if ownWay or LockedSkillPose.clipName(powerId, id) then aimAlongCamera(body)
                else aimAt(body, if id == "Basic" then Timing.Basic.combo[gate.comboStep].reach
                elseif id == "Skill1" then Timing.Skill1.reach
                else GUARD_RANGE, id == "Skill1" and hasFreeMouse())
        end
        combatAction:FireServer({ actionId = id, aim = aim, released = if id == "Block" then false else nil })
        lastAction = id
        if id == "Basic" or id == "Skill1" or LockedSkillPose.locked(id) then
            lastAttackAt = os.clock()
        end
        perform(body, id, aim)
        onAction(id)
    end

    local function press(id: string)
        -- Nothing to fight yet: the screen with the powers of a Limitless run is open.
        local isChoosing = Players.LocalPlayer:GetAttribute("WaveSkills") == 0
        if not fighting or isChoosing or (id == "Block" and blockHeld) then
            return
        end
        local answer, reason = ActionGate.press(gate, id, os.clock())
        if answer == "Send" then
            send(id)
        elseif answer == "Refused" and reason and not (id == "Basic" and reason == "Cooldown") then
            -- Fast clicking is normal, so an early attack says nothing.
            onRefused(id, reason)
        end
    end

    local function release(id: string)
        if id == "Basic" then
            ActionGate.hold(gate, false)
        elseif id == "Block" then
            if gate.queued == "Block" then
                gate.queued = nil
            end
            if blockHeld then
                stopGuard()
                if remote then
                    remote:FireServer({ actionId = "Block", aim = -Vector3.zAxis, released = true })
                end
            end
        end
    end

    local function letGo()
        release("Basic")
        release("Block")
    end

    -- Before each physics step: the next part of a dodge, the turn toward the aim and the pose.
    local function noteThreat(body: Body, now: number)
        if threat and now - threat.notedAt < THREAT_SECONDS then
            return
        end
        local nearest: Model?, least = nil, math.huge
        for enemyId in living do
            local model = findEnemy(enemyId)
            local root = model and model.PrimaryPart
            local distance = if root then (root.Position - body.root.Position).Magnitude else math.huge
            if distance < least then
                nearest, least = model, distance
            end
        end
        local root = nearest and nearest.PrimaryPart
        if not nearest or not root then
            return
        end
        threat = { position = root.Position, notedAt = now }
    end

    -- The kill that clears the floor: slow and dark for a moment, over the game as it plays on.
    local function noteFinish(kills: { HitFeed.Hit }, body: Body?, isFarewell: boolean)
        if #kills == 0 or not body or defeat then
            return
        end
        local models: { Model } = {}
        -- The enemy can be gone before the news arrives. Its last known place is close enough.
        local at = if threat then threat.position else body.root.Position + body.root.CFrame.LookVector * 5
        for _, kill in kills do
            local model = findEnemy(kill.enemyId)
            if model then
                table.insert(models, model)
                at = if model.PrimaryPart then model.PrimaryPart.Position else at
            end
        end
        finish = body.root
        ScreenEffects.stop()
        FinalBlow.start(models, at, nil, isFarewell)
    end

    -- How fast the player's body moves while the final kill is on screen.
    local function showFinish(body: Body?, now: number): number
        if not finish then
            return 1
        elseif defeat or not body or body.root ~= finish then
            -- A reset or a new body ends it early.
            FinalBlow.stop()
            finish = nil
            return 1
        end
        return FinalBlow.step(now)
    end

    -- The killing hit looks like the final kill: held, then slow and violet, then the body drops. True while a defeat is on screen.
    local function showDefeat(body: Body?, now: number): boolean
        local current = defeat
        if not current then
            return false
        end
        if not body or body.character ~= current.character then
            FinalBlow.stop()
            unwatch(current.watched)
            defeat, threat = nil, nil
            return false
        end
        local root, humanoid = body.root, body.humanoid
        local reduced = GuiService.ReducedMotionEnabled
        local speed = FinalBlow.step(now)
        local stage, age = DefeatMotion.fall(now - current.startedAt, reduced)
        current.watched.Position = Vector3.new(root.Position.X, current.height, root.Position.Z)
        local isNew = stage ~= current.stage
        current.stage = stage
        -- After a long frame the stagger can be over before it was seen.
        if (stage == "Stagger" or stage == "Limp") and current.throw == Vector3.zero then
            local away = if threat then root.Position - threat.position else Vector3.zero
            local look = root.CFrame.LookVector
            current.throw = Vector3.new(DefeatMotion.push(away.X, away.Z, look.X, look.Z, reduced))
            current.fall = PlayerClips.fall(away.X, away.Z, look.X, look.Z)
            humanoid.AutoRotate = false
        end
        if stage == "Stagger" then
            local drop = PlayerClips.sample(fallPose, current.fall, age)
            writePose(body.character, fallPose, nil, drop * humanoid.HipHeight, {}, 0)
            local slide = flat(current.throw) * DefeatMotion.slide(age) * speed
            root.AssemblyLinearVelocity = slide + Vector3.yAxis * math.min(root.AssemblyLinearVelocity.Y, 0)
        elseif stage ~= "Limp" then
            root.AssemblyLinearVelocity = Vector3.zero
            if isNew then
                local animator = humanoid:FindFirstChildOfClass("Animator")
                local tracks: { AnimationTrack } = if animator then animator:GetPlayingAnimationTracks() else {}
                for _, track in tracks do
                    track:AdjustSpeed(0)
                end
            end
        elseif isNew then
            -- The hip keeps its place, or the body would jump up as it goes limp.
            for joint, layer in layers do
                if joint.Name == "Root" and not reduced then
                    current.hip, current.sunk = joint, layer.written
                end
            end
            local throw = current.throw
            if not reduced then
                throw = flat(throw) * DefeatMotion.slide(DefeatMotion.STAGGER) + Vector3.yAxis * DefeatMotion.DROP_LIFT
            end
            Ragdoll.drop(body.character, root, humanoid, throw)
        end
        local hip = current.hip
        if hip then
            (hip :: any).Transform = current.sunk
        end
        return true
    end

    local function step(deltaTime: number)
        local now = os.clock()
        local due = ActionGate.step(gate, now)
        if due and fighting then
            send(due)
        end
        local body = getBody()
        local bodySpeed = showFinish(body, now)
        if showDefeat(body, now) then
            dash, facing, playing = nil, nil, nil
            PowerFlourish.leave(flourish)
            snapshotDead = true
            return
        end
        if not body then
            dash, facing, playing = nil, nil, nil
            poseCache = nil
            posedCharacter = nil
            local character = Players.LocalPlayer.Character
            local fallen = character and character:FindFirstChildOfClass("Humanoid")
            local knownDead = snapshotHealth <= 0 or (fallen ~= nil and fallen.Health <= 0)
            -- Humanoid.Health <= 0: the floor flourish must not persist on a dead body.
            if knownDead then
                PlayerMotion.noteDead(motion, true)
            end
            PlayerMotion.leaveRun(motion)
            if knownDead then
                PlayerMotion.noteDead(motion, true)
            end
            PowerFlourish.leave(flourish)
            snapshotDead = true
            stopGuard()
            return
        end
        snapshotDead = body.humanoid.Health <= 0
        if posedCharacter ~= body.character then
            -- A replacement character, including the Sanctuary respawn, must not keep a leftover floor cue.
            PlayerMotion.leaveRun(motion)
            PowerFlourish.leave(flourish)
            posedCharacter = body.character
        end
        if fighting then
            noteThreat(body, now)
        end
        local root, humanoid = body.root, body.humanoid
        local current = dash
        if current and (current.root ~= root or current.elapsed >= Timing.Dodge.duration) then
            stopDash()
        elseif current then
            current.position += DashCurve.step(
                current.position, root.Position.Y, current.direction * (current.stretch or 1), current.elapsed, deltaTime, castWalls(body)
            )
            current.elapsed += deltaTime
            -- Aiming for a position and not for a speed keeps the distance right at any frame rate.
            local velocity = flat((current.position :: any) - root.Position) / math.max(deltaTime, 1e-3)
            if velocity.Magnitude > MAX_DASH_SPEED then
                velocity = velocity.Unit * MAX_DASH_SPEED
            end
            root.AssemblyLinearVelocity = velocity + Vector3.yAxis * root.AssemblyLinearVelocity.Y
        end

        if blockHeld then
            face(aimAt(body, GUARD_RANGE), 0.1)
        end
        -- The body turns with the camera for as long as the skill plays.
        if playing and LockedSkillPose.owns(playing.name) then
            face(aimAlongCamera(body), 0.1)
        end
        local turn = facing
        if turn and now < turn.endsAt then
            humanoid.AutoRotate = false
            local look = flat(root.CFrame.LookVector)
            local angle = math.atan2(look:Cross(turn.direction).Y, look:Dot(turn.direction))
            local limit = TURN_SPEED * deltaTime
            root.CFrame *= CFrame.Angles(0, math.clamp(angle, -limit, limit), 0)
        elseif turn then
            facing = nil
            humanoid.AutoRotate = true
        end

        local isStanding = humanoid.MoveDirection.Magnitude < 0.1 and humanoid.FloorMaterial ~= Enum.Material.Air
        standing = MotionMath.approach(standing, if isStanding then 1 else 0, deltaTime * 8)
        local action = playing
        local pose: { [string]: any }, weight, sink, dodging = {}, 0, 0, nil :: number?
        local reduced = GuiService.ReducedMotionEnabled
        local lockedPlaying = false
        if action then
            action.startedAt += deltaTime * (1 - bodySpeed)
            local progress = (now - action.startedAt) / action.seconds
            if action.holds then
                progress = math.min(progress, 0.5)
            elseif progress >= 1 then
                playing = nil
            end
            if LockedSkillPose.owns(action.name) then
                lockedPlaying = true
                if stunned or snapshotDead then
                    playing = nil
                    pose, weight = {}, 0
                else
                    pose, weight = LockedSkillPose.sample(action.name, progress, reduced, false)
                end
            elseif StrikeClips.owns(action.name) then
                pose, weight, sink = StrikeClips.sample(action.name, progress, reduced, MotionMath.smooth(standing))
                sink *= weight
            else
                pose, weight = CombatPose.sample(action.name, progress)
            end
            dodging = if action.name == "Dodge" then progress else nil
        end
        local walk = root.CFrame:VectorToObjectSpace(flat(humanoid.MoveDirection))
        local actionName = if playing then playing.name else ""
        motionInput.deltaTime = deltaTime * bodySpeed
        motionInput.forward = -walk.Z
        motionInput.side = walk.X
        motionInput.fighting = fighting
        motionInput.dodge = dodging
        motionInput.reduced = reduced
        motionInput.blocking = blockHeld or serverBlocking
        motionInput.parrying = actionName == "Parry"
        motionInput.busy = actionName == "Dodge"
            or actionName == "Skill1"
            or string.sub(actionName, 1, 5) == "Basic"
            or StrikeClips.owns(actionName)
            or lockedPlaying
        motionInput.stunned = stunned
        motionInput.dead = snapshotHealth <= 0 or humanoid.Health <= 0
        motionInput.airborne = humanoid.FloorMaterial == Enum.Material.Air
        local moved, limbs, drop = PlayerMotion.step(motion, motionInput)
        flourishInput.deltaTime = deltaTime
        flourishInput.reduced = reduced
        flourishInput.busy = motionInput.busy
        flourishInput.suppressed = stunned or snapshotDead
        local extra = PowerFlourish.step(flourish, flourishInput)
        for name, joint in extra do
            local layered = moved[name]
            if layered then
                layered.pitch += joint.pitch
                layered.yaw += joint.yaw
                layered.roll += joint.roll
            end
        end
        writePose(body.character, moved, limbs, math.max(drop, sink) * humanoid.HipHeight, pose, weight)
    end

    -- The attacks that are open: by level, or in a Limitless run by the waves.
    local function learn()
        if skillsOn then
            ActionGate.learn(gate, Skills.usable(powerId, level, Players.LocalPlayer:GetAttribute("WaveSkills")) :: any)
        end
    end

    local function onState(update: any)
        if type(update) ~= "table" or type(update.health) ~= "number" or type(update.mana) ~= "number" then
            return
        end
        -- The server speaks in server time and the gate runs on the local clock.
        local offset = os.clock() - Workspace:GetServerTimeNow()
        local readyAt: { [string]: number } = {}
        for id, endsAt in update.cooldownEndsAt or {} do
            readyAt[id] = endsAt + offset
        end
        ActionGate.sync(gate, { mana = update.mana, cooldownEndsAt = readyAt })
        snapshotHealth = update.health
        stunned = update.isStunned == true
        local sanctuary = not fighting
            and motion.phase ~= "Combat"
            and motion.phase ~= "Boss"
            and motion.phase ~= "Cleared"
            and motion.phase ~= "Conquest"
            and motion.phase ~= "Defeat"
        PlayerMotion.watchState(motion, update, sanctuary)
        if update.health <= 0 then
            PlayerMotion.noteDead(motion, true)
        end
        -- A Limitless run has a power of its own, so it can also be gone again.
        powerId = if type(update.powerId) == "string" then update.powerId else nil
        CombatEffects.setPower(powerId)
        ScreenEffects.setPower(powerId)
        if skillsOn and type(update.level) == "number" then
            level = update.level
        end
        learn()
        snapshotDead = update.health <= 0
        -- On the way home the old power comes back without a show.
        PowerFlourish.watchState(flourish, update, sanctuary or motion.phase == "Defeat")
        if (stunned or snapshotDead) and playing and LockedSkillPose.owns(playing.name) then
            playing = nil
        end
        if snapshotDead then
            endSkills()
        elseif stunned then
            for _, stop in stopSkill do
                stop(true)
            end
        end
        local result = HitFeed.state(feed, update, os.clock())
        local body = getBody()
        if body and fighting then
            if result.damage > 0 then
                CombatEffects.hurt(body.root, body.humanoid, result.damage)
                -- Absorb only when the server says Block is up, or was up on the previous snapshot.
                -- The server can judge a hit as blocked at hit time and still publish isBlocking false
                -- if mana ran out before this snapshot. Local blockHeld is not enough: a refused or
                -- unconfirmed Block must still show the open flinch.
                PlayerMotion.hurt(motion, serverBlocking or update.isBlocking == true)
            elseif result.parried and lastAction == "Parry" then
                CombatEffects.parried(body.root, body.humanoid)
                ScreenEffects.play("Parry")
                PlayerMotion.parried(motion)
            end
        end
        -- Block ends by itself when mana runs out. A held guard that the server drops is a break, not a release.
        if serverBlocking and not update.isBlocking then
            if blockHeld or update.mana <= 0 then
                PlayerMotion.guardBreak(motion)
            end
            stopGuard()
        end
        serverBlocking = update.isBlocking == true
    end

    local function onRun(update: any)
        if type(update) ~= "table" or type(update.enemies) ~= "table" then
            return
        end
        local character = Players.LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if snapshotHealth <= 0 or (humanoid ~= nil and humanoid.Health <= 0) then
            PlayerMotion.noteDead(motion, true)
        end
        local wasFighting = fighting
        local isNewDefeat = PlayerMotion.watchRun(motion, update)
        local fallen = if isNewDefeat then getBody() else nil
        if fallen then
            if defeat then
                unwatch(defeat.watched)
            end
            defeat = {
                character = fallen.character, startedAt = os.clock(), stage = "",
                throw = Vector3.zero, fall = "Back", hip = nil, sunk = CFrame.identity,
                watched = watch(fallen.root), height = fallen.root.Position.Y + WATCH_HEIGHT,
            }
            finish = nil
            ScreenEffects.stop()
            FinalBlow.start({}, fallen.root.Position, fallen.character)
        end
        if update.runId ~= runId then
            runId = update.runId
            gate = ActionGate.new()
        end
        table.clear(living)
        for _, enemy in update.enemies do
            if enemy.health > 0 then
                living[enemy.enemyId] = true
            end
        end
        local body = getBody()
        local attacked = os.clock() - lastAttackAt < 0.7
        local hits = HitFeed.run(feed, update, Team.isGone)
        for _, hit in hits do
            StalkerAnimator.flinch(hit.enemyId)
            CombatEffects.hit(findEnemy(hit.enemyId), hit.damage, hit.killed, if body and attacked then body.humanoid else nil)
        end
        -- After the hits: it takes the body of the enemy away.
        local kills = HitFeed.finalKills(update, hits)
        noteFinish(kills, body, Farewell.shared.plays(update))
        inRun = update.phase == "Combat" or update.phase == "Boss"
        fighting = inRun or practising
        if fighting and not wasFighting then
            PlayerMotion.readyUp(motion)
        end
        if fighting and body then
            CombatEffects.prepare(body.character)
        elseif not fighting then
            letGo()
            endSkills()
            gate.queued = nil
            -- A leftover attack pose would sit on top of the floor-cleared flourish.
            -- The blow that made the final kill is held with everything else, and runs out by itself.
            if #kills == 0 then
                playing = nil
            end
        end
    end

    -- The server says when somebody is in the training area. No run comes with it.
    local function onPractice()
        practising = Players.LocalPlayer:GetAttribute("Practice") == true
        local wasFighting = fighting
        fighting = inRun or practising
        if fighting and not wasFighting then
            PlayerMotion.readyUp(motion)
            local body = getBody()
            if body then
                CombatEffects.prepare(body.character)
            end
        elseif wasFighting and not fighting then
            letGo()
            endSkills()
            gate.queued = nil
            playing = nil
        end
    end

    local lastPracticeHit = 0
    local function onPracticeHits()
        local hits, last = PracticeHits.fresh(Players.LocalPlayer:GetAttribute("PracticeHits"), lastPracticeHit)
        lastPracticeHit = last
        local body, attacked = getBody(), os.clock() - lastAttackAt < 0.7
        for _, hit in hits do
            for _, dummy in findDummies() do
                if dummy:GetAttribute("Dummy") == hit.dummy then
                    CombatEffects.hit(dummy, hit.damage, false, if body and attacked then body.humanoid else nil)
                    DummyModels.hit(dummy, hit.damage, if body then body.root.Position else nil)
                end
            end
        end
    end

    local function onRejected(update: any)
        if type(update) ~= "table" or type(update.actionId) ~= "string" then
            return
        end
        ActionGate.refused(gate, update.actionId, update.reason, os.clock())
        if update.actionId == "Dodge" then
            stopDash()
        elseif update.actionId == "Block" then
            stopGuard()
        elseif LockedSkillPose.locked(update.actionId) then
            if playing and LockedSkillPose.owns(playing.name) then
                playing = nil
            end
            local stop = stopSkill[update.actionId]
            if stop then
                stop()
            end
        end
    end

    local function withRemote(name: string, handle: (RemoteEvent) -> ())
        task.spawn(function()
            while true do
                local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
                local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
                skillsOn = skillsOn or (network ~= nil and network:GetAttribute("Skills") == true)
                local event = network and network:WaitForChild(name, REMOTE_TIMEOUT)
                if event and event:IsA("RemoteEvent") then
                    handle(event)
                    return
                end
                if RemoteGate.loadFailed(remoteGate, name) then
                    warn(`[ASCEND] {name} did not load; combat will keep waiting`)
                end
                task.wait(5)
            end
        end)
    end

    local function start()
        withRemote("CombatAction", function(event)
            remote = event
        end)
        for name, handle in { StateChanged = onState, RunChanged = onRun, ActionRejected = onRejected } :: { [string]: (any) -> () } do
            withRemote(name, function(event)
                event.OnClientEvent:Connect(handle)
            end)
        end
        local function leaveRunForLobby()
            if Players.LocalPlayer:GetAttribute("Room") == "Lobby" and inRun then
                inRun = false
                fighting = practising
                table.clear(living)
                letGo()
                endSkills()
                gate.queued = nil
                playing = nil
            end
        end
        Players.LocalPlayer:GetAttributeChangedSignal("Room"):Connect(leaveRunForLobby)
        Players.LocalPlayer:GetAttributeChangedSignal("PrologueDone"):Connect(leaveRunForLobby)
        Players.LocalPlayer:GetAttributeChangedSignal("Practice"):Connect(onPractice)
        Players.LocalPlayer:GetAttributeChangedSignal("WaveSkills"):Connect(learn)
        Players.LocalPlayer:GetAttributeChangedSignal("PracticeHits"):Connect(onPracticeHits)
        onPractice()
        local function onDodge(_: string, state: Enum.UserInputState): Enum.ContextActionResult
            if not fighting or UserInputService:GetFocusedTextBox() then
                return Enum.ContextActionResult.Pass
            end
            if state == Enum.UserInputState.Begin then
                press("Dodge")
            end
            return Enum.ContextActionResult.Sink
        end
        local dodgeKey: string? = nil
        local function bindDodge()
            local key = Settings.keyOf("Dodge") or "LeftShift"
            if key ~= dodgeKey then
                dodgeKey = key
                ContextActionService:UnbindAction("ASCENDDodge")
                ContextActionService:BindActionAtPriority("ASCENDDodge", onDodge, false, DODGE_PRIORITY, (Enum.KeyCode :: any)[key])
            end
        end
        bindDodge()
        Settings.onChanged(bindDodge)
        UserInputService.InputBegan:Connect(function(input, processed)
            if processed or not fighting then
                return
            end
            local id = actionFor(input)
            if id then
                press(id)
                if id == "Basic" then
                    ActionGate.hold(gate, true)
                end
            end
        end)
        UserInputService.InputEnded:Connect(function(input)
            local id = actionFor(input)
            if id then
                release(id)
            end
        end)
        UserInputService.WindowFocusReleased:Connect(letGo)
        RunService.PreSimulation:Connect(step)
        MoveShow.start()
        StalkerAnimator.start()
        EnemyTells.start()
        WorldModels.start()
        DummyModels.start()
    end

    local controller: Controller = {
        init = function() end,
        start = start,
        press = press,
        release = release,
        setOnRefused = function(callback: (string, string) -> ())
            onRefused = callback
        end,
        setOnAction = function(callback: (string) -> ())
            onAction = callback
        end,
        arise = function(): boolean
            local character = Players.LocalPlayer.Character
            -- A new body forgets every pose the first time it is seen here.
            return character ~= nil and posedCharacter == character and not fighting and PlayerMotion.arise(motion)
        end,
        settle = function()
            PlayerMotion.settle(motion)
        end,
    }
    return controller
end

return table.freeze(CombatController)
