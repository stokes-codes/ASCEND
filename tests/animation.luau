--!strict
-- How bodies move on the player's own screen. Angles in degrees, distances in studs, no Roblox instances.
-- The server's poses, tells and timing stay in charge: these tests fail when an animation would hide or bend one.
local PlayerMotion = require("../src/client/Effects/PlayerMotion") :: any
local StalkerMotion = require("../src/client/Effects/StalkerMotion") :: any
local DefeatMotion = require("../src/client/Effects/DefeatMotion") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local CombatTiming = require("../src/client/Combat/Timing") :: any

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
local function move(state: any, seconds: number, input: any): any
    local result
    for _ = 1, math.round(seconds / FRAME) do
        local full = { deltaTime = FRAME, forward = 0, side = 0, fighting = false, dodge = nil, reduced = false }
        for key, value in input do
            (full :: any)[key] = value
        end
        result = PlayerMotion.step(state, full)
    end
    return result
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

-- Ends of a run
local function after(phase: string, seconds: number): any
    local state = PlayerMotion.new()
    move(state, 1, {})
    PlayerMotion.watchRun(state, "run", phase)
    return move(state, seconds, {})
end

test("a cleared floor lifts the arms once and then lets the body go", function()
    local high = after("Cleared", 0.5)
    check(high.LeftShoulder.pitch > 90 and high.RightShoulder.pitch > 90 and high.Neck.pitch > 8, "arms up, looking up")
    near(high.Root.pitch, 0, 1e-6, "stays on its feet")
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, "run", "Cleared")
    move(state, 2, {})
    PlayerMotion.watchRun(state, "run", "Cleared")
    near(move(state, 0.5, {}).LeftShoulder.pitch, 0, 1e-6, "not a second time")
end)

test("a cheer that is cut short eases down", function()
    for _, seconds in { 0.15, 0.5 } do
        local state = PlayerMotion.new()
        PlayerMotion.watchRun(state, "run", "Cleared")
        local before = move(state, seconds, {}).LeftShoulder.pitch
        PlayerMotion.watchRun(state, "run", "Returning")
        local first = move(state, FRAME, {}).LeftShoulder.pitch
        check(first < before and before - first < 15, `from {before} to {first} in one frame`)
        near(move(state, 0.4, {}).LeftShoulder.pitch, 0, 1e-6, "arms down")
    end
end)

test("reduced motion softens the cheer", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, "run", "Cleared")
    local arms = move(state, 0.5, { reduced = true }).LeftShoulder.pitch
    check(arms > 40 and arms < 80, `arms at {arms}`)
end)

test("a fight or a defeat starts no pose", function()
    for _, phase in { "Combat", "Boss", "Defeat" } do
        local pose = after(phase, 0.5)
        near(pose.Root.pitch, 0, 1e-6, phase)
        near(pose.LeftShoulder.pitch, 0, 1e-6, phase)
    end
end)

test("each defeat is shown once, also when it is reported again to a new body", function()
    local state = PlayerMotion.new()
    check(not PlayerMotion.watchRun(state, "run", "Combat"), "a fight is no defeat")
    check(PlayerMotion.watchRun(state, "run", "Defeat"), "the first report")
    check(not PlayerMotion.watchRun(state, "run", "Defeat"), "the same report")
    PlayerMotion.newBody(state)
    check(not PlayerMotion.watchRun(state, "run", "Defeat"), "the same report to a new body")
    check(not PlayerMotion.watchRun(state, "run", "Cleared"), "a win is no defeat")
    check(PlayerMotion.watchRun(state, "next run", "Defeat"), "the next run")
end)

-- Defeat: an impact frame, then a limp body
test("the impact frame flashes white and then black before the body goes limp", function()
    local order, last = {}, nil
    for frame = 0, 60 do
        local age = frame * FRAME
        local stage = DefeatMotion.stage(age, false)
        if stage ~= last then
            table.insert(order, stage)
            last = stage
        end
    end
    check(table.concat(order, " ") == "White Black Limp", table.concat(order, " "))
    -- Long enough to see at 30 frames a second, short enough to feel like a hit and leave time to fall.
    check(DefeatMotion.IMPACT >= 4 / 30 and DefeatMotion.IMPACT <= 0.25, `lasts {DefeatMotion.IMPACT}`)
    check(DefeatMotion.IMPACT < TowerTuning.defeatDelay - 1.5, "over a second and a half left to fall")
end)

test("reduced motion shows no flash and still holds the hit", function()
    for frame = 0, 60 do
        local stage = DefeatMotion.stage(frame * FRAME, true)
        check(stage == (if frame * FRAME < DefeatMotion.IMPACT then "Hold" else "Limp"), stage)
    end
end)

test("the last hit throws the body away from the attacker and a little up", function()
    local x, y, z = DefeatMotion.push(3, 4, 0, -1, false)
    near(math.sqrt(x * x + z * z), DefeatMotion.PUSH, 1e-6, "speed over the floor")
    near(x / z, 3 / 4, 1e-6, "straight away from the attacker")
    check(x > 0 and z > 0 and y > 5 and y < DefeatMotion.PUSH, "away, and up less than sideways")
end)

test("reduced motion lets the body sink instead of throwing it", function()
    local x, y, z = DefeatMotion.push(3, 4, 0, -1, true)
    local speed = math.sqrt(x * x + z * z)
    check(speed > 2 and speed < DefeatMotion.PUSH / 2, `speed {speed}`)
    near(x / speed, 0.6, 1e-6, "still away from the attacker")
    near(y, 0, 1e-6, "not lifted")
end)

test("without a known attacker the body falls backwards", function()
    -- Looking along -Z, so backwards is +Z.
    for _, unknown in { { 0, 0 }, { 0 / 0, 0 }, { 1e-9, 0 } } do
        local x, _, z = DefeatMotion.push(unknown[1], unknown[2], 0, -1, false)
        near(x, 0, 1e-6, "sideways")
        near(z, DefeatMotion.PUSH, 1e-6, "backwards")
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} animation tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Animation tests passed: {count}`)
