--!strict
-- The combo with a sword in the hand, and the starter attacks of Lightning and Frost. Works out where the blade and the
-- free hand really point, so a swing the wrong way or a strike before its time fails. No Roblox instances.
local StrikeClips = require("../src/client/Effects/StrikeClips") :: any
local CombatPose = require("../src/client/Effects/CombatPose") :: any
local LockedSkillPose = require("../src/client/Effects/LockedSkillPose") :: any
local PoseJoints = require("../src/client/Combat/PoseJoints") :: any
local Timing = require("../src/client/Combat/Timing") :: any
local Skills = require("../src/shared/Skills") :: any

local FRAME = 1 / 60
-- As CombatController adds to every strike, and as SwordModels puts the blade in the hand.
local FOLLOW_THROUGH = 0.12
local GRIP = -125
local NAMES = { "Blade1", "Blade2", "Blade3", "LightningSkill1", "FrostSkill1" }

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, `{name}: {err}`)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 2)
    end
end

type Point = { x: number, y: number, z: number }
-- As CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll) turns a direction.
local function turn(point: Point, pitch: number, yaw: number, roll: number): Point
    local p, w, r = math.rad(pitch), math.rad(yaw), math.rad(roll)
    local x, y, z = point.x * math.cos(r) - point.y * math.sin(r), point.x * math.sin(r) + point.y * math.cos(r), point.z
    y, z = y * math.cos(p) - z * math.sin(p), y * math.sin(p) + z * math.cos(p)
    return { x = x * math.cos(w) + z * math.sin(w), y = y, z = -x * math.sin(w) + z * math.cos(w) }
end
local function through(pose: any, point: Point, joints: { string }): Point
    for _, name in joints do
        local joint = pose[name]
        point = turn(point, joint.pitch, joint.yaw, joint.roll)
    end
    return point
end
local function blade(pose: any): Point
    return through(pose, turn({ x = 0, y = 1, z = 0 }, GRIP, 0, 0), { "RightWrist", "RightElbow", "RightShoulder", "Waist", "Root" })
end
local function freeHand(pose: any): Point
    return through(pose, { x = 0, y = -1, z = 0 }, { "LeftElbow", "LeftShoulder", "Waist", "Root" })
end
-- Degrees to the left of straight ahead, and above the horizon.
local function bearing(point: Point): (number, number)
    return math.deg(math.atan2(-point.x, -point.z)), math.deg(math.asin(math.clamp(point.y, -1, 1)))
end
local function at(name: string, progress: number, reduced: boolean?, standing: number?): (any, number, number)
    local pose, weight, sink = StrikeClips.sample(name, progress, reduced == true, standing or 1)
    local copy: { [string]: any } = {}
    for joint, angles in pose do
        copy[joint] = { pitch = angles.pitch, yaw = angles.yaw, roll = angles.roll, share = angles.share }
    end
    return copy, weight, sink
end
local function span(index: number): (number, number)
    local swing = Timing.Basic.combo[index]
    local seconds = swing.windup + swing.active + FOLLOW_THROUGH
    return swing.windup / seconds, (swing.windup + swing.active) / seconds
end

test("a sword changes the three hits, an empty hand and everything else keep their pose", function()
    for index = 1, 3 do
        check(StrikeClips.pick("Basic" .. index, true) == "Blade" .. index, `hit {index} with a sword`)
        check(StrikeClips.pick("Basic" .. index, false) == "Basic" .. index, `hit {index} without one`)
    end
    for _, name in { "Skill1", "Dodge", "Parry", "Block", "FlameSkill2", "LightningSkill1" } do
        check(StrikeClips.pick(name, true) == name, name)
    end
    for _, name in NAMES do
        check(StrikeClips.owns(name), name)
        check(not LockedSkillPose.owns(name), name .. " would turn the body with the camera")
    end
    check(not StrikeClips.owns("Skill1") and not StrikeClips.owns("Dodge"), "the old poses stay")
end)

test("the blade cuts from right to left, back again, and then down from above, while the server hits", function()
    for index, way in { 1, -1 } do
        local from, to = span(index)
        local first, last = bearing(blade((at("Blade" .. index, from)))), bearing(blade((at("Blade" .. index, to))))
        local half = Timing.Basic.combo[index].arcDegrees / 2
        check(first * way <= -half, `hit {index} starts at {first}`)
        check(last * way >= half, `hit {index} ends at {last}`)
        local before = first * way
        for step = 1, 20 do
            local now, height = bearing(blade((at("Blade" .. index, from + (to - from) * step / 20))))
            check(now * way >= before - 0.5, `hit {index} turns back at {step}`)
            check(math.abs(now) > half or math.abs(height) < 45, `hit {index} points {height} up at {now}`)
            before = now * way
        end
    end
    local from, to = span(3)
    local _, high = bearing(blade((at("Blade3", from * 0.8))))
    local side, low = bearing(blade((at("Blade3", to))))
    check(high > 35, `the last hit starts at {high}`)
    check(low < 0 and math.abs(side) < 20, `the last hit ends at {low}, {side} to the side`)
end)

test("the last hit has both hands at the hilt and the widest stance", function()
    local from, to = span(3)
    for _, progress in { from, (from + to) / 2, to } do
        local pose = at("Blade3", progress)
        for _, joint in { "Shoulder", "Elbow" } do
            local left, right = pose["Left" .. joint], pose["Right" .. joint]
            check(math.abs(left.pitch - right.pitch) < 12 and math.abs(left.yaw + right.yaw) < 12, `{joint} at {progress}`)
        end
    end
    local function stride(name: string, progress: number): number
        local pose = at(name, progress)
        return math.abs(pose.LeftHip.pitch - pose.RightHip.pitch)
    end
    local _, one = span(1)
    check(stride("Blade3", to) > stride("Blade1", one) + 10, "the finisher steps further")
    -- One foot leads, then the other.
    local a, b = at("Blade1", one), at("Blade2", one)
    check(a.LeftHip.pitch > a.RightHip.pitch and b.RightHip.pitch > b.LeftHip.pitch, "the feet change")
end)

test("each hit begins about where the one before ended", function()
    for index = 1, 2 do
        local swing = Timing.Basic.combo[index]
        local cut = Timing.Basic.cooldown / (swing.windup + swing.active + FOLLOW_THROUGH)
        local before, after = at("Blade" .. index, cut), at("Blade" .. index + 1, 0)
        local function apart(name: string, axis: string): number
            return math.abs(before[name][axis] - after[name][axis])
        end
        check(apart("Waist", "yaw") < 45 and apart("RightShoulder", "yaw") < 75, `between {index} and {index + 1}`)
    end
end)

test("Volt Dash is a low lunge behind the blade, from the first moment", function()
    local skill = Skills.get("Lightning", "Skill1")
    local pose = at("LightningSkill1", 0.35)
    local side, height = bearing(blade(pose))
    check(math.abs(side) < 20 and math.abs(height) < 20, `the blade points {side}, {height}`)
    check(pose.LeftHip.pitch - pose.RightHip.pitch > 70 or pose.RightHip.pitch - pose.LeftHip.pitch > 70, "the legs are wide apart")
    check(pose.Root.pitch + pose.Waist.pitch < -25, "the body leans into it")
    check(StrikeClips.seconds("LightningSkill1") == skill.dash.duration, "as long as the dash")
    local _, _, sink = at("LightningSkill1", 0.35)
    check(sink > 0.1, `sinks {sink}`)
    -- The legs belong to the dash, also with a movement key down.
    check(at("LightningSkill1", 0.35, false, 0).LeftHip.share == 1, "no running legs in a dash")
end)

test("Frost Bolt leaves the free hand at the moment of the strike", function()
    local skill = Skills.get("Frost", "Skill1")
    local seconds = StrikeClips.seconds("FrostSkill1")
    check(math.abs(seconds - (skill.windup + 0.1 + FOLLOW_THROUGH)) < 1e-6, `lasts {seconds}`)
    local strike = skill.windup / seconds
    local side, height = bearing(freeHand((at("FrostSkill1", strike))))
    check(math.abs(side) < 15 and math.abs(height) < 15, `the hand points {side}, {height}`)
    check(at("FrostSkill1", strike).LeftElbow.pitch < 12, "the arm is straight")
    for step = 0, 20 do
        local _, tip = bearing(blade((at("FrostSkill1", step / 20))))
        check(tip > -25, `the blade scrapes the floor at {step}: {tip}`)
    end
    check(at("FrostSkill1", strike * 0.45).LeftElbow.pitch > 70, "the arm is drawn back first")
end)

test("the five are different from each other and from every pose there was", function()
    local function apart(a: any, b: any): number
        local total = 0
        for _, joint in { "Root", "Waist", "LeftShoulder", "RightShoulder" } do
            for _, axis in { "pitch", "yaw", "roll" } do
                local left, right = a[joint], b[joint]
                total += math.abs((if left then left[axis] or 0 else 0) - (if right then right[axis] or 0 else 0))
            end
        end
        return total
    end
    for index, name in NAMES do
        local pose = at(name, 0.5)
        for other = index + 1, #NAMES do
            check(apart(pose, (at(NAMES[other], 0.5))) > 90, `{name} and {NAMES[other]}`)
        end
        for _, old in { "Skill1", "Dodge", "Parry", "Block" } do
            check(apart(pose, (CombatPose.sample(old, 0.5))) > 90, `{name} and {old}`)
        end
        for _, old in LockedSkillPose.names() do
            check(apart(pose, (LockedSkillPose.sample(old, 0.5, false, false))) > 90, `{name} and {old}`)
        end
    end
end)

test("feet stay on the floor, knees and elbows bend the right way, and nothing snaps", function()
    for _, name in NAMES do
        local seconds = StrikeClips.seconds(name)
        local frames = math.round(seconds / FRAME)
        local before: any = nil
        for step = 0, frames do
            local pose, _, sink = at(name, step / frames)
            check(sink > -0.02 and sink < 0.55, `{name} sinks {sink} at {step}`)
            for joint, angles in pose do
                check(PoseJoints.wanted(joint), `{joint} is never looked up`)
                if string.find(joint, "Knee") then
                    check(angles.pitch <= 0.01, `{name} {joint} bends forward at {step}`)
                elseif string.find(joint, "Elbow") then
                    check(angles.pitch >= -0.01, `{name} {joint} bends back at {step}`)
                end
                if before then
                    for _, axis in { "pitch", "yaw", "roll" } do
                        local jump = math.abs(angles[axis] - before[joint][axis])
                        check(jump <= 42, `{name} {joint} {axis} jumps {jump} at {step}`)
                    end
                end
            end
            before = pose
        end
        for _, edge in { -1, 0, 1, 2 } do
            local _, weight = at(name, edge)
            check(math.abs(weight) < 1e-6, `{name} hands the body back at {edge}`)
        end
        local _, weight = at(name, 0.4)
        check(weight == 1, `{name} is shown whole`)
    end
end)

test("an empty hand strikes exactly as before, with the steps of the same hit under it", function()
    for index = 1, 3 do
        local name = "Basic" .. index
        check(StrikeClips.owns(name), name)
        for step = 0, 20 do
            local old, oldWeight = CombatPose.sample(name, step / 20)
            local pose, weight, sink = at(name, step / 20)
            check(weight == oldWeight, `{name} weighs {weight}`)
            for joint, angles in pose do
                if old[joint] then
                    check(angles.pitch == old[joint].pitch and angles.yaw == old[joint].yaw and angles.roll == 0, `{name} {joint} at {step}`)
                else
                    check(string.find(joint, "Hip") ~= nil or string.find(joint, "Knee") ~= nil or string.find(joint, "Ankle") ~= nil, `{name} moves {joint}`)
                end
            end
            for joint in old do
                check(pose[joint] ~= nil, `{name} lost {joint}`)
            end
            local blade = at("Blade" .. index, step / 20)
            check(pose.LeftHip.pitch == blade.LeftHip.pitch and sink > -0.02 and sink < 0.55, `{name} steps at {step}`)
        end
        local walking, _, sink = at(name, 0.5, false, 0)
        check(walking.LeftHip.share == 0 and sink == 0, `{name} walks`)
    end
end)

test("who walks keeps walking legs, and the body does not sink then", function()
    for index = 1, 3 do
        local pose, _, sink = at("Blade" .. index, 0.5, false, 0)
        for _, joint in { "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle" } do
            check(pose[joint].share == 0, `{joint} of hit {index}`)
        end
        check(sink == 0 and pose.RightShoulder.share == 1, `hit {index} sinks {sink}`)
        local half = at("Blade" .. index, 0.5, false, 0.5)
        check(half.LeftHip.share == 0.5, "halfway between")
    end
end)

test("reduced motion keeps the arms readable and halves the body", function()
    for _, name in NAMES do
        local full, soft = at(name, 0.5), at(name, 0.5, true)
        for _, joint in { "Root", "Waist", "LeftHip", "RightHip" } do
            for _, axis in { "pitch", "yaw", "roll" } do
                check(math.abs(soft[joint][axis] - full[joint][axis] / 2) < 1e-6, `{name} {joint} {axis}`)
            end
        end
        check(soft.RightShoulder.pitch == full.RightShoulder.pitch, name .. " keeps the arm")
    end
end)

test("the same table comes back every frame, and an unknown name moves nothing", function()
    check(StrikeClips.sample("Blade1", 0.2, false, 1) == StrikeClips.sample("Blade3", 0.6, false, 1), "one table")
    local pose, weight, sink = StrikeClips.sample("Dodge", 0.5, false, 1)
    check(next(pose) == nil and weight == 0 and sink == 0, "unknown")
end)

if #failures > 0 then
    error(`{#failures} of {count} strike clip tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Strike clip tests passed: {count}`)
