--!strict
-- How bodies move on the player's own screen. Angles in degrees, distances in studs, no Roblox instances.
-- The server's poses, tells and timing stay in charge: these tests fail when an animation would hide or bend one.
local PlayerMotion = require("../src/client/Effects/PlayerMotion") :: any
local StalkerMotion = require("../src/client/Effects/StalkerMotion") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local CombatTiming = require("../src/client/Combat/Timing") :: any
local Config = require("../src/shared/Config") :: any

local FRAME = 1 / 60
local SPEED = EnemyTuning.HollowStalker.moveSpeed
local STALKER_PARTS = { "pitch", "roll", "yaw", "drop", "head", "leftArm", "rightArm", "leftLeg", "rightLeg" }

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
local function near(actual: number, expected: number, tolerance: number, label: string)
    check(math.abs(actual - expected) <= tolerance, `{label}: expected {expected} within {tolerance}, got {actual}`)
end

-- Plays frames and returns every one of them.
local function play(state: any, seconds: number, input: any): { any }
    local frames: { any } = {}
    for _ = 1, math.round(seconds / FRAME) do
        local full = { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false }
        for key, value in input do
            (full :: any)[key] = value
        end
        local frame = StalkerMotion.step(state, full)
        table.insert(frames, frame)
    end
    return frames
end
local function range(frames: { any }, key: string): number
    local low: number, high: number = math.huge, -math.huge
    for _, frame in frames do
        low, high = math.min(low, frame[key]) :: number, math.max(high, frame[key]) :: number
    end
    return high - low
end
local function peak(frames: { any }, key: string): number
    local most = 0
    for _, frame in frames do
        most = math.max(most, math.abs(frame[key]))
    end
    return most
end

test("a Stalker that stands still breathes and keeps its feet planted", function()
    local frames = play(StalkerMotion.new(1), 6, {})
    check(range(frames, "pitch") > 0.5 and range(frames, "pitch") < 6, `breathing moved {range(frames, "pitch")} degrees`)
    check(frames[#frames].head < -5, "the head hangs low")
    check(peak(frames, "leftLeg") == 0 and peak(frames, "rightLeg") == 0, "the legs stay still")
    check(range(frames, "dim") > 0.05, "the chest light breathes")
end)

test("a chasing Stalker swings its legs in turn, with a long uneven stride", function()
    local state = StalkerMotion.new(1)
    play(state, 1, { speed = SPEED })
    local frames = play(state, 3, { speed = SPEED })
    check(range(frames, "leftLeg") > 40 and range(frames, "rightLeg") > 40, "both legs take long steps")
    check(math.abs(range(frames, "leftLeg") - range(frames, "rightLeg")) > 4, "the stride is uneven")
    for index, frame in frames do
        check(frame.leftLeg * frame.rightLeg <= 1e-6, `legs swing the same way in frame {index}`)
        check(frame.leftArm * frame.leftLeg <= 1e-6, `an arm swings with its own leg in frame {index}`)
    end
    check(frames[#frames].head > -3, "the head is up")
end)

test("steps follow the distance covered, so feet do not skate at another speed or frame rate", function()
    local function crossings(speed: number, frame: number): number
        local state = StalkerMotion.new(1)
        local total, last = 0, 0
        for _ = 1, math.round(280 / speed / frame) do
            local pose = StalkerMotion.step(state, {
                deltaTime = frame, speed = speed, pose = "Idle", age = 100, reduced = false,
            })
            if last * pose.leftLeg < 0 then
                total += 1
            end
            last = pose.leftLeg
        end
        return total
    end
    local steps = crossings(SPEED, FRAME)
    check(steps >= 40 and steps <= 80, `{steps} steps in 280 studs`)
    near(crossings(SPEED / 2, FRAME), steps, 2, "steps at half speed")
    near(crossings(SPEED, 1 / 30), steps, 2, "steps at 30 frames a second")
end)

test("a tell shows exactly the server's pose, from well before it lands", function()
    for _, tell in { "StalkerSwipe", "StalkerLunge" } do
        for _, reduced in { false, true } do
            local state = StalkerMotion.new(1)
            play(state, 1, { speed = SPEED, reduced = reduced })
            local settled = StalkerPose[tell].blend
            play(state, settled, { pose = tell, reduced = reduced })
            for _, frame in play(state, 0.6, { pose = tell, speed = 50, reduced = reduced }) do
                for _, part in STALKER_PARTS do
                    near(frame[part], 0, 1e-6, `{tell} {part}`)
                end
                near(frame.dim, 0, 1e-6, `{tell} chest light`)
            end
        end
    end
end)

test("arms follow through after a swipe, then the Stalker slowly stands up", function()
    local state = StalkerMotion.new(1)
    play(state, 0.55, { pose = "StalkerSwipe" })
    local frames = play(state, EnemyTuning.HollowStalker.recover, { pose = "StalkerRecover" })
    check(peak({ table.unpack(frames, 1, 12) }, "yaw") > 10, "the body turns through the swipe")
    check(frames[#frames].pitch > frames[8].pitch + 5, "it is standing up by the end")
    for _, frame in frames do
        local lean = StalkerPose.StalkerRecover.lean + frame.pitch
        check(lean <= -20, `the opening must stay readable, but it leaned {lean}`)
    end
end)

test("a parried Stalker hitches once and then holds a swaying stagger", function()
    local state = StalkerMotion.new(1)
    play(state, 0.55, { pose = "StalkerSwipe" })
    local frames = play(state, 0.8, { pose = "Stagger" })
    local early = peak({ table.unpack(frames, 1, 15) }, "roll")
    local late = peak({ table.unpack(frames, 31) }, "roll")
    check(early > 6, `hitch of {early} degrees`)
    check(late > 0.3 and late < early / 2, `held sway of {late} degrees`)
    check(peak(frames, "leftLeg") == 0 and peak(frames, "rightLeg") == 0, "the wide feet stay planted")
end)

test("a hit jolts the Stalker for a moment and never bends a tell far", function()
    local state = StalkerMotion.new(1)
    play(state, 0.4, { pose = "StalkerSwipe" })
    StalkerMotion.flinch(state)
    local inTell = play(state, 0.4, { pose = "StalkerSwipe" })
    check(peak(inTell, "pitch") > 1 and peak(inTell, "pitch") <= 5, `jolt of {peak(inTell, "pitch")} in a tell`)
    near(inTell[#inTell].pitch, 0, 1e-6, "the tell pose is back")

    local calm = StalkerMotion.new(1)
    local before = play(calm, 1, {})
    StalkerMotion.flinch(calm)
    local jolt = play(calm, 0.1, {})
    check(peak(jolt, "pitch") > 8 + peak(before, "pitch"), "a clear jolt outside a tell")
end)

test("a new Stalker rises out of the floor and is up before it can attack", function()
    local state = StalkerMotion.new(1)
    local function riseAt(age: number, pose: string): number
        return StalkerMotion.step(state, { deltaTime = FRAME, speed = 0, pose = pose, age = age, reduced = false }).rise
    end
    check(riseAt(0, "Idle") < -2, "starts below the floor")
    check(riseAt(0.2, "Idle") > riseAt(0.1, "Idle"), "comes up")
    near(riseAt(EnemyTuning.HollowStalker.idle.min, "Idle"), 0, 1e-6, "up by the earliest tell")
    near(riseAt(0.1, "StalkerSwipe"), 0, 1e-6, "a tell is never shown from under the floor")
end)

test("a dead Stalker folds forward and sinks", function()
    local start, middle, finish = StalkerMotion.collapse(0), StalkerMotion.collapse(0.5), StalkerMotion.collapse(1)
    for _, part in STALKER_PARTS do
        near(start[part], 0, 1e-6, `start {part}`)
    end
    check(finish.pitch < middle.pitch and middle.pitch < -5, "folds forward")
    check(finish.drop > middle.drop and finish.drop > 1 and finish.drop < 2.5, "sinks without falling through the floor")
end)

test("Stalkers do not move in step with each other", function()
    local one = play(StalkerMotion.new(1), 1, { speed = SPEED })
    local two = play(StalkerMotion.new(2), 1, { speed = SPEED })
    local apart = 0
    for index, frame in one do
        apart = math.max(apart, math.abs(frame.leftLeg - two[index].leftLeg))
    end
    check(apart > 5, `only {apart} degrees apart`)
end)

test("reduced motion keeps the walk and drops the swaying and shaking", function()
    local state = StalkerMotion.new(1)
    local walk = play(state, 2, { speed = SPEED, reduced = true })
    check(range(walk, "leftLeg") > 40, "still walks")
    check(peak(walk, "roll") == 0, "no sway")
    check(peak(play(state, 0.8, { pose = "Stagger", reduced = true }), "roll") == 0, "no hitch")
end)

test("no Stalker motion jumps between two frames", function()
    local state = StalkerMotion.new(3)
    local frames: { any } = {}
    for _, part in {
        { 0.8, "Idle", 0 }, { 1, "Idle", SPEED }, { 0.55, "StalkerSwipe", 0 }, { 0.45, "StalkerRecover", 0 }, { 0.7, "Idle", SPEED },
        { 0.8, "StalkerLunge", 0 }, { 0.28, "StalkerLunge", 50 }, { 0.45, "StalkerRecover", 0 }, { 0.3, "StalkerSwipe", 0 },
        { 0.8, "Stagger", 0 }, { 1, "Idle", SPEED },
    } :: { { any } } do
        for _, frame in play(state, part[1], { pose = part[2], speed = part[3] }) do
            table.insert(frames, frame)
        end
    end
    for index = 2, #frames do
        for _, part in STALKER_PARTS do
            local change = math.abs(frames[index][part] - frames[index - 1][part])
            check(change <= 14, `{part} jumped {change} at frame {index}`)
        end
    end
end)

-- Player
local function copyPose(pose: any): any
    local copied = {}
    for name, joint in pose do
        copied[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
    end
    return copied
end

local function move(state: any, seconds: number, input: any): any
    local result
    for _ = 1, math.round(seconds / FRAME) do
        local full = { deltaTime = FRAME, forward = 0, side = 0, fighting = false, dodge = nil, reduced = false }
        for key, value in input do
            (full :: any)[key] = value
        end
        result = PlayerMotion.step(state, full)
    end
    return copyPose(result)
end

test("a player who stands outside a fight keeps the normal Roblox animation", function()
    for name, joint in move(PlayerMotion.new(), 1, {}) do
        check(joint.pitch == 0 and joint.yaw == 0 and joint.roll == 0, name .. " moved")
    end
end)

test("the body leans into the way it runs", function()
    check(move(PlayerMotion.new(), 1, { forward = 1 }).Waist.pitch < -4, "forward")
    check(move(PlayerMotion.new(), 1, { forward = -1 }).Waist.pitch > 2, "backward")
    local right, left = move(PlayerMotion.new(), 1, { side = 1 }).Waist.roll, move(PlayerMotion.new(), 1, { side = -1 }).Waist.roll
    -- A negative roll tips the head to the right.
    check(right < -3 and left > 3, `sideways {right} and {left}`)
    near(move(PlayerMotion.new(), 1, { forward = 1 }).Root.pitch, 0, 1e-6, "the legs stay under the body")
end)

test("a fight raises the hands, and they go down again after it", function()
    local state = PlayerMotion.new()
    local ready = move(state, 1, { fighting = true })
    check(ready.LeftShoulder.pitch > 15 and ready.RightShoulder.pitch > 15, "hands up")
    near(move(state, 1, {}).LeftShoulder.pitch, 0, 0.5, "hands down")
end)

test("a dodge throws the whole body forward and lands upright", function()
    local state = PlayerMotion.new()
    local duration = CombatTiming.Dodge.duration
    local deepest, last = 0, 0
    for frame = 0, math.round(duration / FRAME) do
        last = move(state, FRAME, { fighting = true, dodge = math.min(frame * FRAME / duration, 1) }).Root.pitch
        deepest = math.min(deepest, last)
    end
    check(deepest < -15 and deepest > -45, `leaned {deepest}`)
    near(last, 0, 2, "upright when the dodge ends")
end)

test("a hit throws the player back for a moment, but not behind a raised guard", function()
    local open, guarded = PlayerMotion.new(), PlayerMotion.new()
    PlayerMotion.hurt(open, false)
    PlayerMotion.hurt(guarded, true)
    check(move(open, 0.06, {}).Waist.pitch > 8, "a clear jolt")
    near(move(open, 0.5, {}).Waist.pitch, 0, 1e-6, "over quickly")
    near(move(guarded, 0.06, {}).Waist.pitch, 0, 1e-6, "no body reaction behind Block")
end)

local PLAYER_JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder" }
local PLAYER_AXES = { "pitch", "yaw", "roll" }

local function runSnapshot(runId: string, floor: number, phase: string): any
    return { runId = runId, floor = floor, phase = phase, enemies = {} }
end

local function playCue(state: any, seconds: number, reduced: boolean?): { any }
    local frames: { any } = {}
    for _ = 1, math.round(seconds / FRAME) do
        local frame = copyPose(PlayerMotion.step(state, {
            deltaTime = FRAME, forward = 0, side = 0, fighting = false, dodge = nil, reduced = reduced == true,
        }))
        table.insert(frames, frame)
    end
    return frames
end

local function jointPeak(frames: { any }, name: string, axis: string): number
    local most = 0
    for _, frame in frames do
        most = math.max(most, math.abs(frame[name][axis]))
    end
    return most
end

local function signature(pose: any): string
    local parts: { string } = {}
    for _, name in PLAYER_JOINTS do
        for _, axis in PLAYER_AXES do
            table.insert(parts, string.format("%.2f", pose[name][axis]))
        end
    end
    return table.concat(parts, ",")
end

local function poseDistance(a: any, b: any): number
    local total = 0
    for _, name in PLAYER_JOINTS do
        for _, axis in PLAYER_AXES do
            total += math.abs(a[name][axis] - b[name][axis])
        end
    end
    return total
end

test("the checkpoint interval matches the shared tower config", function()
    check(PlayerMotion.CHECKPOINT == Config.CheckpointInterval, "PlayerMotion and Config disagree on the 25-floor checkpoint")
    check(PlayerMotion.isCheckpoint(25) and PlayerMotion.isCheckpoint(50), "25 and 50 are checkpoints")
    check(PlayerMotion.isCheckpoint(75) and PlayerMotion.isCheckpoint(100), "75 and 100 are checkpoints")
    check(not PlayerMotion.isCheckpoint(1) and not PlayerMotion.isCheckpoint(24), "ordinary floors are not checkpoints")
    check(not PlayerMotion.isCheckpoint(26) and not PlayerMotion.isCheckpoint(5), "the floor after a checkpoint is ordinary")
end)

test("clearing a floor or stepping onto the next one plays the next-floor sequence", function()
    local cleared = PlayerMotion.new()
    PlayerMotion.watchRun(cleared, runSnapshot("run-a", 1, "Combat"))
    check(PlayerMotion.cueKind(cleared) == "None", "entering floor 1 does not play a transition")
    PlayerMotion.watchRun(cleared, runSnapshot("run-a", 1, "Cleared"))
    check(PlayerMotion.cueKind(cleared) == "Floor", "Cleared on a normal floor starts the next-floor motion")
    local peak = move(cleared, 0.55, {})
    check(peak.Neck.pitch > 10 and peak.LeftShoulder.pitch > 20, "the body looks up and lifts both arms")
    near(move(cleared, PlayerMotion.FLOOR_SECONDS, {}).Neck.pitch, 0, 1, "the next-floor motion settles")

    local advanced = PlayerMotion.new()
    PlayerMotion.watchRun(advanced, runSnapshot("run-a", 1, "Combat"))
    PlayerMotion.watchRun(advanced, runSnapshot("run-a", 2, "Combat"))
    check(PlayerMotion.cueKind(advanced) == "None", "a floor rise into Combat waits so tells stay readable")
    PlayerMotion.watchRun(advanced, runSnapshot("run-a", 2, "Cleared"))
    check(PlayerMotion.cueKind(advanced) == "Floor", "clearing the new floor starts the next-floor motion")
end)

test("every 25-floor checkpoint is distinct, and ordinary floors never use that motion", function()
    local peaks: { [number]: any } = {}
    for _, floor in { 25, 50, 75, 100 } do
        local state = PlayerMotion.new()
        PlayerMotion.cueAdvance(state, floor)
        check(PlayerMotion.cueKind(state) == "Checkpoint", `{floor} starts checkpoint motion`)
        peaks[floor] = move(state, 0.7, {})
        local reach = 0
        for _, name in PLAYER_JOINTS do
            reach = math.max(reach, math.abs(peaks[floor][name].pitch), math.abs(peaks[floor][name].yaw), math.abs(peaks[floor][name].roll))
        end
        check(reach > 20, `{floor} checkpoint only moved {reach} degrees`)
    end
    local marks = { 25, 50, 75, 100 }
    for i = 1, #marks do
        for j = i + 1, #marks do
            local apart = poseDistance(peaks[marks[i]], peaks[marks[j]])
            check(apart > 40, `{marks[i]} and {marks[j]} look too alike ({apart})`)
            check(signature(peaks[marks[i]]) ~= signature(peaks[marks[j]]), `{marks[i]} and {marks[j]} share a pose`)
        end
    end

    local later = PlayerMotion.new()
    PlayerMotion.cueAdvance(later, 125)
    check(PlayerMotion.cueKind(later) == "Checkpoint", "125 is still a checkpoint")
    local high = move(later, 0.7, {})
    check(poseDistance(high, peaks[25]) > 4, "a later multiple of 25 is not a copy of floor 25")

    for _, floor in { 1, 2, 5, 24, 26, 49, 51, 99 } do
        local state = PlayerMotion.new()
        PlayerMotion.watchRun(state, runSnapshot("run-b", math.max(floor - 1, 1), "Combat"))
        if floor == 1 then
            PlayerMotion.watchRun(state, runSnapshot("run-b", 1, "Cleared"))
        else
            PlayerMotion.watchRun(state, runSnapshot("run-b", floor, "Combat"))
            check(PlayerMotion.cueKind(state) == "None", `{floor} does not gesture during Combat`)
            PlayerMotion.watchRun(state, runSnapshot("run-b", floor, "Cleared"))
        end
        check(PlayerMotion.cueKind(state) == "Floor", `{floor} must use the ordinary next-floor motion`)
        check(PlayerMotion.cueKind(state) ~= "Checkpoint", `{floor} triggered checkpoint motion`)
    end

    local cleared = PlayerMotion.new()
    PlayerMotion.watchRun(cleared, runSnapshot("run-c", 25, "Combat"))
    PlayerMotion.watchRun(cleared, runSnapshot("run-c", 25, "Cleared"))
    check(PlayerMotion.cueKind(cleared) == "Checkpoint", "clearing floor 25 plays the checkpoint")
end)

test("a checkpoint lasts longer and reads larger than a regular next-floor transition", function()
    local floor = PlayerMotion.new()
    PlayerMotion.cueAdvance(floor, 2)
    local floorFrames = playCue(floor, PlayerMotion.FLOOR_SECONDS, false)
    local checkpoint = PlayerMotion.new()
    PlayerMotion.cueAdvance(checkpoint, 50)
    local checkpointFrames = playCue(checkpoint, PlayerMotion.CHECKPOINT_SECONDS, false)
    check(PlayerMotion.CHECKPOINT_SECONDS > PlayerMotion.FLOOR_SECONDS, "the checkpoint holds longer")
    check(jointPeak(checkpointFrames, "LeftShoulder", "pitch") > jointPeak(floorFrames, "LeftShoulder", "pitch") + 20, "checkpoint arms rise higher")
    playCue(floor, FRAME, false)
    playCue(checkpoint, FRAME, false)
    check(PlayerMotion.cueKind(floor) == "None", "the next-floor motion ends")
    check(PlayerMotion.cueKind(checkpoint) == "None", "the checkpoint motion ends")
end)

test("defeat and a lost character play a death collapse that holds, then resets on respawn", function()
    local defeated = PlayerMotion.new()
    PlayerMotion.watchRun(defeated, runSnapshot("run-d", 1, "Combat"))
    PlayerMotion.watchRun(defeated, runSnapshot("run-d", 1, "Defeat"))
    check(PlayerMotion.cueKind(defeated) == "Death", "Defeat starts the death motion")
    local start = move(defeated, FRAME, {})
    local middle = move(defeated, 0.35, {})
    local settled = move(defeated, 0.6, {})
    check(start.Root.pitch > middle.Root.pitch and middle.Root.pitch > settled.Root.pitch, "the body folds forward")
    check(settled.Root.pitch < -40 and settled.Waist.pitch < -20, "the collapse is readable")
    local held = move(defeated, 1.2, {})
    near(held.Root.pitch, settled.Root.pitch, 1e-6, "the collapse holds until respawn")
    PlayerMotion.watchAlive(defeated, true)
    check(PlayerMotion.cueKind(defeated) == "Death", "Defeat keeps the collapse while the same body is still up")
    PlayerMotion.revive(defeated)
    check(PlayerMotion.cueKind(defeated) == "None", "respawn clears the death motion")
    for name, joint in move(defeated, 0.2, {}) do
        check(joint.pitch == 0 and joint.yaw == 0 and joint.roll == 0, name .. " still posed after respawn")
    end

    local fallen = PlayerMotion.new()
    PlayerMotion.watchHealth(fallen, 0)
    check(PlayerMotion.cueKind(fallen) == "Death", "health 0 starts the death motion")
    PlayerMotion.watchAlive(fallen, false)
    check(PlayerMotion.cueKind(fallen) == "Death", "a dead character keeps the collapse")
    PlayerMotion.watchAlive(fallen, true)
    check(PlayerMotion.cueKind(fallen) == "Death", "a still-living body does not cancel the collapse")
    PlayerMotion.revive(fallen)
    check(PlayerMotion.cueKind(fallen) == "None", "a replacement character resets the pose")

    local victory = PlayerMotion.new()
    PlayerMotion.watchRun(victory, runSnapshot("run-e", 1, "Cleared"))
    PlayerMotion.watchHealth(victory, 0)
    PlayerMotion.watchAlive(victory, false)
    check(PlayerMotion.cueKind(victory) ~= "Death", "a reset during Cleared does not play the defeat collapse")
end)

test("health 0 before Defeat holds the collapse instead of restarting it", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, runSnapshot("run-f", 1, "Combat"))
    PlayerMotion.watchHealth(state, 0)
    check(PlayerMotion.cueKind(state) == "Death", "health 0 starts death")
    move(state, 0.3, {})
    PlayerMotion.watchAlive(state, true)
    check(PlayerMotion.cueKind(state) == "Death", "the same living body keeps the collapse")
    local held = move(state, FRAME, {})
    PlayerMotion.watchRun(state, runSnapshot("run-f", 1, "Defeat"))
    check(PlayerMotion.cueKind(state) == "Death", "Defeat does not restart death")
    local after = move(state, FRAME, {})
    check(after.Root.pitch <= held.Root.pitch + 1e-6, "the collapse keeps folding instead of snapping back")
end)

test("leaving the run lets a Sanctuary reset play the death collapse", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, runSnapshot("run-g", 1, "Combat"))
    PlayerMotion.watchRun(state, runSnapshot("run-g", 1, "Cleared"))
    PlayerMotion.revive(state)
    PlayerMotion.leaveRun(state)
    PlayerMotion.watchAlive(state, false)
    check(PlayerMotion.cueKind(state) == "Death", "a Sanctuary reset after the run plays death")
end)

test("death folds from the pose already on the body", function()
    local state = PlayerMotion.new()
    local before = move(state, 0.4, { fighting = true, dodge = 0.5 })
    PlayerMotion.beginDeath(state)
    local first = move(state, FRAME, {})
    check(math.abs(first.Root.pitch - before.Root.pitch) < 8, "death starts from the current pose")
    check(math.abs(first.LeftShoulder.pitch - before.LeftShoulder.pitch) < 8, "the guard does not snap off")
end)

test("a checkpoint waits until the floor is cleared, then does not replay", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, runSnapshot("run-h", 24, "Combat"))
    PlayerMotion.watchRun(state, runSnapshot("run-h", 25, "Combat"))
    check(PlayerMotion.cueKind(state) == "None", "entering floor 25 during Combat does not gesture")
    PlayerMotion.watchRun(state, runSnapshot("run-h", 25, "Cleared"))
    check(PlayerMotion.cueKind(state) == "Checkpoint", "clearing floor 25 plays the checkpoint")
    move(state, PlayerMotion.CHECKPOINT_SECONDS + FRAME, {})
    check(PlayerMotion.cueKind(state) == "None", "the checkpoint pose ends")
    PlayerMotion.watchRun(state, runSnapshot("run-h", 25, "Cleared"))
    check(PlayerMotion.cueKind(state) == "None", "a repeated Cleared snapshot does not replay the checkpoint")
end)

test("a dead Cleared character keeps its run phase across frames", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, runSnapshot("run-i", 1, "Combat"))
    PlayerMotion.watchRun(state, runSnapshot("run-i", 1, "Cleared"))
    check(PlayerMotion.cueKind(state) == "Floor", "the clear still plays the floor cue")
    for _ = 1, 8 do
        check(PlayerMotion.watchBody(state, true, false) == "Hold", "Cleared death holds without resetting")
        check(PlayerMotion.cueKind(state) ~= "Death", "reset during Cleared does not start the collapse")
    end
    check(PlayerMotion.watchBody(state, false, false) == "Reset", "no character rebuilds motion")
    PlayerMotion.revive(state)
    PlayerMotion.leaveRun(state)
    check(PlayerMotion.cueKind(state) == "None", "Sanctuary respawn drops a leftover floor cue")
end)

test("floor, checkpoint and death motion stay smooth from frame to frame", function()
    local function maxJump(frames: { any }): number
        local most = 0
        for index = 2, #frames do
            for _, name in PLAYER_JOINTS do
                for _, axis in PLAYER_AXES do
                    most = math.max(most, math.abs(frames[index][name][axis] - frames[index - 1][name][axis]))
                end
            end
        end
        return most
    end
    local floor = PlayerMotion.new()
    PlayerMotion.cueAdvance(floor, 3)
    check(maxJump(playCue(floor, PlayerMotion.FLOOR_SECONDS, false)) <= 8, "next-floor motion jumped")
    for _, mark in { 25, 50, 75, 100, 125 } do
        local state = PlayerMotion.new()
        PlayerMotion.cueAdvance(state, mark)
        check(maxJump(playCue(state, PlayerMotion.CHECKPOINT_SECONDS, false)) <= 10, `{mark} checkpoint jumped`)
    end
    local dead = PlayerMotion.new()
    PlayerMotion.beginDeath(dead)
    check(maxJump(playCue(dead, 1.2, false)) <= 8, "death motion jumped")
end)

test("reduced motion keeps floor, checkpoint and death readable with smaller angles", function()
    local floor = PlayerMotion.new()
    PlayerMotion.cueAdvance(floor, 4)
    local full = jointPeak(playCue(floor, PlayerMotion.FLOOR_SECONDS, false), "Neck", "pitch")
    local reducedState = PlayerMotion.new()
    PlayerMotion.cueAdvance(reducedState, 4)
    local reduced = jointPeak(playCue(reducedState, PlayerMotion.FLOOR_SECONDS, true), "Neck", "pitch")
    check(reduced > 5 and reduced < full, `reduced next-floor look of {reduced} against {full}`)

    local checkpoint = PlayerMotion.new()
    PlayerMotion.cueAdvance(checkpoint, 100)
    local high = jointPeak(playCue(checkpoint, PlayerMotion.CHECKPOINT_SECONDS, false), "LeftShoulder", "pitch")
    local quiet = PlayerMotion.new()
    PlayerMotion.cueAdvance(quiet, 100)
    local low = jointPeak(playCue(quiet, PlayerMotion.CHECKPOINT_SECONDS, true), "LeftShoulder", "pitch")
    check(low > 20 and low < high, `reduced checkpoint arms of {low} against {high}`)

    local dead = PlayerMotion.new()
    PlayerMotion.beginDeath(dead)
    local collapse = move(dead, 1, { reduced = true })
    check(collapse.Root.pitch < -20 and collapse.Root.pitch > -50, `reduced collapse of {collapse.Root.pitch}`)
end)

test("Stalker death collapse is unchanged by the player sequences", function()
    local start, finish = StalkerMotion.collapse(0), StalkerMotion.collapse(1)
    near(start.pitch, 0, 1e-6, "Stalker collapse still starts at rest")
    check(finish.pitch < -50 and finish.drop > 1, "Stalker still folds forward and sinks")
end)

if #failures > 0 then
    error(`{#failures} of {count} animation tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Animation tests passed: {count}`)
