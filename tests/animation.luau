--!strict
-- How bodies move on the player's own screen. Angles in degrees, distances in studs, no Roblox instances.
-- The server's poses, tells and timing stay in charge: these tests fail when an animation would hide or bend one.
local PlayerMotion = require("../src/client/Effects/PlayerMotion") :: any
local StalkerMotion = require("../src/client/Effects/StalkerMotion") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local CombatTiming = require("../src/client/Combat/Timing") :: any

local FRAME = 1 / 60
local SPEED = EnemyTuning.HollowStalker.moveSpeed
local STALKER_PARTS = {
    "pitch", "roll", "yaw", "drop", "head", "headYaw", "headRoll",
    "leftArm", "rightArm", "leftArmYaw", "rightArmYaw", "leftArmRoll", "rightArmRoll",
    "leftLeg", "rightLeg",
}
local MOTION_KEYS = {
    "pitch", "roll", "yaw", "drop", "rise", "head", "headYaw", "headRoll",
    "leftArm", "rightArm", "leftArmYaw", "rightArmYaw", "leftArmRoll", "rightArmRoll",
    "leftLeg", "rightLeg", "dim",
}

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

local function copyMotion(frame: any): any
    local copy = {}
    for _, key in MOTION_KEYS do
        copy[key] = frame[key]
    end
    return copy
end

-- Plays frames and returns every one of them. Each frame is copied, because StalkerMotion reuses its motion table.
local function play(state: any, seconds: number, input: any): { any }
    local frames: { any } = {}
    for _ = 1, math.round(seconds / FRAME) do
        local full = { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false }
        for key, value in input do
            (full :: any)[key] = value
        end
        table.insert(frames, copyMotion(StalkerMotion.step(state, full)))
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

test("a swipe recover is a cross-body claw slash, distinct from a lunge slam", function()
    local swipeState, lungeState = StalkerMotion.new(1), StalkerMotion.new(1)
    play(swipeState, 0.55, { pose = "StalkerSwipe" })
    play(lungeState, 0.8, { pose = "StalkerLunge" })
    local swipe = play(swipeState, EnemyTuning.HollowStalker.recover, { pose = "StalkerRecover" })
    local lunge = play(lungeState, EnemyTuning.HollowStalker.recover, { pose = "StalkerRecover" })
    check(peak(swipe, "yaw") > 28, `swipe yaw of {peak(swipe, "yaw")}`)
    check(peak(lunge, "yaw") < 10, `lunge yaw of {peak(lunge, "yaw")} should stay small`)
    check(peak(swipe, "rightArmYaw") > 35, "the right claw cuts across")
    check(peak(swipe, "leftArmYaw") > 12, "the left arm counters")
    check(swipe[8].rightArmYaw * swipe[8].leftArmYaw < 0, "the arms yaw opposite ways")
    check(peak(swipe, "headYaw") > 10, "the head tracks the slash")
    check(range(swipe, "leftLeg") > 8 and range(swipe, "rightLeg") > 8, "the feet plant through the slash")
    local deepest = 0
    for _, frame in lunge do
        deepest = math.min(deepest, frame.pitch)
    end
    check(deepest < -16, `lunge slammed to {deepest}`)
    check(peak(lunge, "drop") > 0.4, "the lunge drops its weight")
    check(peak(lunge, "leftArm") > 20 and peak(lunge, "rightArm") > 20, "both arms rake")
    check(lunge[8].leftArmYaw * lunge[8].rightArmYaw < 0, "the lunge arms spread")
    check(peak(swipe, "yaw") > peak(lunge, "yaw") + 18, "swipe and lunge stay visually distinct")
    check(math.abs(deepest) > peak(swipe, "pitch") + 4, "the lunge pitches farther than the swipe")
end)

test("a tell stays the server pose, with no leftover slash or slam", function()
    for _, tell in { "StalkerSwipe", "StalkerLunge" } do
        local state = StalkerMotion.new(1)
        play(state, 1, { speed = SPEED })
        play(state, StalkerPose[tell].blend, { pose = tell })
        for _, frame in play(state, 0.5, { pose = tell, speed = 40 }) do
            for _, part in STALKER_PARTS do
                near(frame[part], 0, 1e-6, `{tell} leftover {part}`)
            end
        end
    end
end)

test("reduced motion halves the swipe and lunge follow-through", function()
    local function recover(tell: string, reduced: boolean): { any }
        local state = StalkerMotion.new(1)
        play(state, 0.6, { pose = tell, reduced = reduced })
        return play(state, EnemyTuning.HollowStalker.recover, { pose = "StalkerRecover", reduced = reduced })
    end
    local swipe, swipeSoft = recover("StalkerSwipe", false), recover("StalkerSwipe", true)
    local lunge, lungeSoft = recover("StalkerLunge", false), recover("StalkerLunge", true)
    near(peak(swipeSoft, "yaw"), peak(swipe, "yaw") / 2, 0.6, "reduced swipe yaw")
    near(peak(swipeSoft, "rightArmYaw"), peak(swipe, "rightArmYaw") / 2, 0.6, "reduced swipe claw")
    near(peak(lungeSoft, "drop"), peak(lunge, "drop") / 2, 0.05, "reduced lunge drop")
    check(peak(swipeSoft, "yaw") > 10, "reduced swipe is still readable")
end)

test("a recover interrupted by stagger or a new tell never snaps", function()
    local state = StalkerMotion.new(1)
    play(state, 0.55, { pose = "StalkerSwipe" })
    local frames = play(state, 0.08, { pose = "StalkerRecover" })
    for _, frame in play(state, 0.3, { pose = "Stagger" }) do
        table.insert(frames, frame)
    end
    play(state, 0.8, { pose = "StalkerLunge" })
    for _, frame in play(state, 0.08, { pose = "StalkerRecover" }) do
        table.insert(frames, frame)
    end
    for _, frame in play(state, 0.3, { pose = "StalkerSwipe" }) do
        table.insert(frames, frame)
    end
    for index = 2, #frames do
        for _, part in STALKER_PARTS do
            local change = math.abs(frames[index][part] - frames[index - 1][part])
            check(change <= 14, `{part} jumped {change} at interrupt frame {index}`)
        end
    end
end)

test("StalkerMotion reuses its motion table and a new actor starts clean", function()
    local state = StalkerMotion.new(1)
    local first = StalkerMotion.step(state, { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false })
    local second = StalkerMotion.step(state, { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false })
    check(first == second, "step reuses the same motion table")
    play(state, 0.55, { pose = "StalkerSwipe" })
    play(state, 0.2, { pose = "StalkerRecover" })
    check(state.recover > 0 and state.attack == "StalkerSwipe", "recover remembers the swipe")
    local fresh = StalkerMotion.new(2)
    check(fresh.recover == 0 and fresh.stagger == 0 and fresh.attack == "" and fresh.pose == "Idle", "new actor is idle")
    local other = StalkerMotion.step(fresh, { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false })
    check(other ~= first, "a new actor has its own motion table")
    near(other.yaw, 0, 8, "a new actor is not mid-slash")
    local fallen = StalkerMotion.collapse(0.5)
    local again = StalkerMotion.collapse(1)
    check(fallen == again, "collapse reuses its motion table")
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
    local start = copyMotion(StalkerMotion.collapse(0))
    local middle = copyMotion(StalkerMotion.collapse(0.5))
    local finish = copyMotion(StalkerMotion.collapse(1))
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

if #failures > 0 then
    error(`{#failures} of {count} animation tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Animation tests passed: {count}`)
