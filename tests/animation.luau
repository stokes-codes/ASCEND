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

-- StalkerMotion reuses one motion table per actor, so a stored frame must be a copy.
local function copyMotion(frame: any): any
    return {
        pitch = frame.pitch, roll = frame.roll, yaw = frame.yaw, drop = frame.drop, rise = frame.rise,
        head = frame.head, leftArm = frame.leftArm, rightArm = frame.rightArm,
        leftLeg = frame.leftLeg, rightLeg = frame.rightLeg, dim = frame.dim,
    }
end

-- Plays frames and returns every one of them.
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

test("a hit jolts the Stalker for a moment and never bends a tell", function()
    for _, tell in { "StalkerSwipe", "StalkerLunge" } do
        local hit, quiet = StalkerMotion.new(1), StalkerMotion.new(1)
        play(hit, 1, { speed = SPEED })
        play(quiet, 1, { speed = SPEED })
        StalkerMotion.flinch(hit)
        local hitOpen = play(hit, 0.1, { pose = tell, speed = SPEED })
        local quietOpen = play(quiet, 0.1, { pose = tell, speed = SPEED })
        for index, frame in hitOpen do
            near(frame.pitch, quietOpen[index].pitch, 1e-6, `{tell} opening pitch after a hit`)
        end
        play(hit, 0.3, { pose = tell })
        local inTell = play(hit, 0.4, { pose = tell })
        for _, frame in inTell do
            for _, part in STALKER_PARTS do
                near(frame[part], 0, 1e-6, `{tell} {part} during a hit`)
            end
            near(frame.dim, 0, 1e-6, `{tell} chest light during a hit`)
        end
    end

    local calm = StalkerMotion.new(1)
    local before = play(calm, 1, {})
    StalkerMotion.flinch(calm)
    local jolt = play(calm, 0.1, {})
    check(peak(jolt, "pitch") > 8 + peak(before, "pitch"), "a clear jolt outside a tell")
    play(calm, 0.4, {})
    local after = play(calm, 1, {})
    check(peak(after, "pitch") < 4, "the jolt ends")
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

test("reduced motion halves a Stalker hit flinch", function()
    local open, gentle = StalkerMotion.new(1), StalkerMotion.new(1)
    play(open, 1, {})
    play(gentle, 1, { reduced = true })
    StalkerMotion.flinch(open)
    StalkerMotion.flinch(gentle)
    local full = peak(play(open, 0.1, {}), "pitch")
    local half = peak(play(gentle, 0.1, { reduced = true }), "pitch")
    check(full > 8, `full flinch of {full}`)
    check(half < full * 0.7 and half > full * 0.3, `reduced flinch of {half} against {full}`)
end)

test("StalkerMotion reuses one motion table and a new actor starts clean", function()
    local state = StalkerMotion.new(1)
    local first = StalkerMotion.step(state, { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false })
    local second = StalkerMotion.step(state, { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false })
    check(first == second, "the same table is filled each frame")
    StalkerMotion.flinch(state)
    play(state, 0.05, {})
    local fresh = StalkerMotion.new(2)
    near(StalkerMotion.step(fresh, { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false }).pitch, 0, 2, "no leftover flinch")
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
    local out = {}
    for name, joint in pose do
        out[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
    end
    return out
end

local function move(state: any, seconds: number, input: any): any
    local result
    for _ = 1, math.round(seconds / FRAME) do
        local full = {
            deltaTime = FRAME, forward = 0, side = 0, fighting = false, dodge = nil, reduced = false,
            blocking = false, parrying = false, busy = false,
        }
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

test("a hit throws the player back for a moment", function()
    local open = PlayerMotion.new()
    PlayerMotion.hurt(open, false)
    local hit = move(open, 0.06, {})
    check(hit.Waist.pitch > 8, "a clear jolt")
    check(hit.Neck.pitch > 4, "the neck follows")
    near(move(open, 0.5, {}).Waist.pitch, 0, 1e-6, "over quickly")
end)

test("holding Block raises a braced guard above the fight-ready hands", function()
    local state = PlayerMotion.new()
    local ready = move(state, 1, { fighting = true })
    local held = move(state, 0.4, { fighting = true, blocking = true })
    check(held.LeftShoulder.pitch > ready.LeftShoulder.pitch + 8, "left arm rises into the guard")
    check(held.RightShoulder.pitch > ready.RightShoulder.pitch + 8, "right arm rises into the guard")
    check(held.Waist.pitch < ready.Waist.pitch - 4, "the torso braces")
    local released = move(state, 0.4, { fighting = true, blocking = false })
    near(released.LeftShoulder.pitch, ready.LeftShoulder.pitch, 2, "the guard eases back to fight-ready")
end)

test("a blocked hit absorbs in the guard instead of an open flinch", function()
    local open, guarded, held = PlayerMotion.new(), PlayerMotion.new(), PlayerMotion.new()
    move(open, 0.3, { fighting = true })
    local rest = move(held, 0.3, { fighting = true, blocking = true })
    move(guarded, 0.3, { fighting = true, blocking = true })
    PlayerMotion.hurt(open, false)
    PlayerMotion.hurt(guarded, true)
    local flinch = move(open, 0.06, { fighting = true })
    local absorb = move(guarded, 0.06, { fighting = true, blocking = true })
    check(flinch.Waist.pitch > 8, "an open hit still jolts")
    check(absorb.Root.pitch < rest.Root.pitch - 1, "the held guard dips on the blocked hit")
    check(absorb.Neck.pitch > rest.Neck.pitch + 1, "the neck nods with the absorb")
    check(absorb.Waist.pitch > rest.Waist.pitch + 1, "the waist rocks with the absorb")
    check(absorb.Waist.pitch - rest.Waist.pitch < flinch.Waist.pitch - 4, "absorb stays smaller than an open hit")
    near(move(guarded, 0.5, { fighting = true, blocking = true }).Root.pitch, rest.Root.pitch, 0.4, "absorb ends in the held guard")
end)

test("a Parry window lifts the guard and a successful Parry flourishes", function()
    local state = PlayerMotion.new()
    local ready = move(state, 0.4, { fighting = true })
    local window = move(state, 0.2, { fighting = true, parrying = true })
    check(window.LeftShoulder.pitch > ready.LeftShoulder.pitch + 8, "the parry arm comes up")
    check(window.Waist.yaw < ready.Waist.yaw - 6, "the torso turns into the parry")
    PlayerMotion.parried(state)
    local flourish = move(state, 0.06, { fighting = true, parrying = true })
    check(math.abs(flourish.Waist.yaw - window.Waist.yaw) > 6, "the deflection snaps the torso")
    near(move(state, 0.5, { fighting = true }).Waist.yaw, ready.Waist.yaw, 2, "the flourish ends")
end)

test("Block and Parry yield while a dodge or attack is busy", function()
    local state = PlayerMotion.new()
    move(state, 0.4, { fighting = true, blocking = true })
    local busy = move(state, 0.3, { fighting = true, blocking = true, busy = true, dodge = 0.5 })
    check(busy.Root.pitch < -10, "the dodge dive still owns the root")
    local attack = PlayerMotion.new()
    move(attack, 0.4, { fighting = true, blocking = true })
    local swung = move(attack, 0.3, { fighting = true, blocking = true, busy = true })
    check(swung.LeftShoulder.pitch < 26 + 8, "block extras fade so the attack pose can read")
end)

test("reduced motion halves player hit, absorb and parry flourish angles", function()
    local open, gentle = PlayerMotion.new(), PlayerMotion.new()
    PlayerMotion.hurt(open, false)
    PlayerMotion.hurt(gentle, false)
    local full = move(open, 0.06, {}).Waist.pitch
    local half = move(gentle, 0.06, { reduced = true }).Waist.pitch
    check(full > 8, `full jolt of {full}`)
    check(half < full * 0.7 and half > full * 0.3, `reduced jolt of {half} against {full}`)

    local block, soft = PlayerMotion.new(), PlayerMotion.new()
    move(block, 0.3, { fighting = true, blocking = true })
    move(soft, 0.3, { fighting = true, blocking = true, reduced = true })
    PlayerMotion.hurt(block, true)
    PlayerMotion.hurt(soft, true)
    local absorb = move(block, 0.06, { fighting = true, blocking = true }).Root.pitch
    local mild = move(soft, 0.06, { fighting = true, blocking = true, reduced = true }).Root.pitch
    check(absorb < -1, "blocked absorb dips")
    check(mild > absorb, "reduced absorb is gentler")

    local parry, quiet = PlayerMotion.new(), PlayerMotion.new()
    local window = move(parry, 0.2, { fighting = true, parrying = true }).Waist.yaw
    local softWindow = move(quiet, 0.2, { fighting = true, parrying = true, reduced = true }).Waist.yaw
    PlayerMotion.parried(parry)
    PlayerMotion.parried(quiet)
    local snap = move(parry, 0.06, { fighting = true, parrying = true }).Waist.yaw
    local hush = move(quiet, 0.06, { fighting = true, parrying = true, reduced = true }).Waist.yaw
    check(math.abs(snap - window) > math.abs(hush - softWindow) + 2, "reduced flourish is smaller")
end)

test("PlayerMotion reuses one pose table and a new body starts clean", function()
    local state = PlayerMotion.new()
    local first = PlayerMotion.step(state, {
        deltaTime = FRAME, forward = 0, side = 0, fighting = true, reduced = false, blocking = true,
    })
    local second = PlayerMotion.step(state, {
        deltaTime = FRAME, forward = 0, side = 0, fighting = true, reduced = false, blocking = true,
    })
    check(first == second, "the same pose table is filled each frame")
    PlayerMotion.hurt(state, false)
    PlayerMotion.parried(state)
    move(state, 0.05, { fighting = true, blocking = true, parrying = true })
    local fresh = move(PlayerMotion.new(), FRAME, {})
    for name, joint in fresh do
        check(joint.pitch == 0 and joint.yaw == 0 and joint.roll == 0, name .. " leftover after reset")
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} animation tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Animation tests passed: {count}`)
