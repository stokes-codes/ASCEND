--!strict
-- Draws the moves of everybody else on their bodies: pose, sword arc, guard, parry and skills, the same as on their own screen.
-- Walking, turning and the dash itself arrive with the body. No screen shake and no flash: those belong to whoever acts.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PoseJoints = require(script.Parent.Parent.Combat.PoseJoints)
local Timing = require(script.Parent.Parent.Combat.Timing)
local CombatEffects = require(script.Parent.CombatEffects)
local CombatPose = require(script.Parent.CombatPose)
local LockedSkillPose = require(script.Parent.LockedSkillPose)
local MotionMath = require(script.Parent.MotionMath)
local OthersMoves = require(script.Parent.OthersMoves)
local SkillEffects = require(script.Parent.SkillEffects)
local StrikeClips = require(script.Parent.StrikeClips)
local ASCEND = game:GetService("ReplicatedStorage").ASCEND
local Moves = require(ASCEND.Moves)
local Skills = require(ASCEND.Skills)

local FOLLOW_THROUGH = 0.12

type Pose = {
    name: string, startedAt: number, seconds: number, holds: boolean, joints: { Instance },
    -- The normal animation under each joint, and what was written over it.
    layers: { [Instance]: { base: CFrame, written: CFrame } },
    -- How the joints stood in the move before this one.
    carried: { [Instance]: CFrame },
}
local poses: { [Model]: Pose } = {}

local function findJoints(character: Model): { Instance }
    local joints: { Instance } = {}
    for _, joint in character:GetDescendants() do
        if PoseJoints.usable(joint.Name, joint.ClassName, joint:IsA("Motor6D")) then
            table.insert(joints, joint)
        end
    end
    return joints
end

-- A joint that no animation moved this frame still holds what was written last.
local function baseOf(pose: Pose, joint: Instance): CFrame
    local layer, animated: CFrame = pose.layers[joint], (joint :: any).Transform
    return if layer and animated:FuzzyEq(layer.written) then layer.base else animated
end

local function letGo(character: Model)
    local pose = poses[character]
    if pose then
        poses[character] = nil
        for joint in pose.layers do
            (joint :: any).Transform = baseOf(pose, joint)
        end
    end
end

local function step()
    local now, reduced = os.clock(), GuiService.ReducedMotionEnabled
    for character, pose in poses do
        local progress = (now - pose.startedAt) / pose.seconds
        local humanoid = character:FindFirstChildOfClass("Humanoid")
        if not character.Parent or not humanoid or humanoid.Health <= 0 or (progress >= 1 and not pose.holds) then
            letGo(character)
            continue
        end
        if pose.holds then
            progress = math.min(progress, 0.5)
        end
        local angles: { [string]: any }, weight, sink = {}, 0, 0
        if LockedSkillPose.owns(pose.name) then
            angles, weight = LockedSkillPose.sample(pose.name, progress, reduced, false)
        elseif StrikeClips.owns(pose.name) then
            -- How somebody else holds the movement keys is not known, but how fast they go is.
            local root = humanoid.RootPart
            local speed = if root then (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude else 0
            angles, weight, sink = StrikeClips.sample(pose.name, progress, reduced, 1 - MotionMath.smooth((speed - 1) / 5))
            sink *= weight * humanoid.HipHeight
        else
            angles, weight = CombatPose.sample(pose.name, progress)
        end
        local blend = MotionMath.blend(now - pose.startedAt)
        for _, joint in pose.joints do
            local target: any = angles[joint.Name]
            local before = if blend < 1 then pose.carried[joint] else nil
            if target or before then
                local base = baseOf(pose, joint)
                local written = base
                if target then
                    local turned = CFrame.Angles(0, math.rad(target.yaw), 0) * CFrame.Angles(math.rad(target.pitch), 0, math.rad(target.roll or 0))
                    written = base:Lerp(turned, weight * (target.share or 1))
                end
                if sink > 0 and joint.Name == "Root" then
                    written = CFrame.new(0, -sink, 0) * written
                end
                if before then
                    written = before:Lerp(written, blend)
                end;
                (joint :: any).Transform = written
                pose.layers[joint] = { base = base, written = written }
            elseif pose.layers[joint] then
                -- Only the move before this one held it.
                (joint :: any).Transform = baseOf(pose, joint)
                pose.layers[joint] = nil
            end
        end
    end
end

local function play(character: Model, name: string, seconds: number, holds: boolean?)
    local old, carried: { [Instance]: CFrame } = poses[character], {}
    if old then
        for joint, layer in old.layers do
            carried[joint] = layer.written
        end
    end
    letGo(character)
    poses[character] = {
        name = name, startedAt = os.clock(), seconds = seconds, holds = holds == true, joints = findJoints(character), layers = {}, carried = carried,
    }
end

-- For the skills that look for somebody themselves.
local function findTargets(): { vector }
    local targets: { vector } = {}
    local enemies = Workspace:FindFirstChild("Enemies")
    local models: { Instance } = if enemies then enemies:GetChildren() else {}
    for _, model in models do
        local root = if model:IsA("Model") then model.PrimaryPart else nil
        if root then
            table.insert(targets, root.Position :: any)
        end
    end
    return targets
end

local function show(character: Model, move: OthersMoves.Move): (ended: boolean) -> ()
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root or not root:IsA("BasePart") then
        return function() end
    end
    local name, aim = move.name, move.aim :: any
    local hit = tonumber(string.match(name, "^Basic(%d)$"))
    local swing = if hit then Timing.Basic.combo[hit] else nil
    local power, slot = string.match(name, "^(%a-)(Skill%d)$")
    if swing then
        play(character, StrikeClips.pick(name, character:FindFirstChild("ASCENDSword") ~= nil), swing.windup + swing.active + FOLLOW_THROUGH)
        CombatEffects.swing(root, aim, swing.reach, swing.arcDegrees, swing.windup, swing.active, hit == 2)
        if hit == 3 then
            CombatEffects.slam(root, aim, swing.reach, swing.arcDegrees, swing.windup)
        end
    elseif name == "Dodge" then
        play(character, "Dodge", Timing.Dodge.duration)
    elseif name == "Parry" then
        play(character, "Parry", Timing.Parry.window + FOLLOW_THROUGH)
        CombatEffects.parry(root)
    elseif name == "Block" then
        play(character, "Block", 1, true)
        local lower = CombatEffects.guard(root)
        return function()
            lower()
            local pose = poses[character]
            if pose and pose.holds then
                letGo(character)
            end
        end
    elseif name == "FlameSkill1" then
        local sweep = Timing.Skill1
        play(character, "Skill1", sweep.windup + sweep.active + FOLLOW_THROUGH)
        CombatEffects.sweep(root, aim, sweep.reach, sweep.arcDegrees, sweep.windup, sweep.active)
        SkillEffects.play(name, character, root, aim, findTargets())
    elseif slot == "Skill1" then
        local skill = Skills.get(power, "Skill1")
        if skill then
            local dash = skill.dash
            play(character, name, if dash then dash.duration else skill.windup + 0.1 + FOLLOW_THROUGH)
            SkillEffects.play(name, character, root, aim, findTargets())
        end
    elseif LockedSkillPose.owns(name) then
        play(character, name, LockedSkillPose.seconds(name))
        SkillEffects.play(name, character, root, aim, findTargets())
    end
    return function() end
end

local function start()
    OthersMoves.start(Players, Players.LocalPlayer, Moves.read, show)
    -- After the normal animation, like the own body.
    RunService.PreSimulation:Connect(step)
end

return table.freeze({ start = start, show = show })
