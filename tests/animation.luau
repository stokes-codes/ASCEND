--!strict
-- How bodies move on the player's own screen. Angles in degrees, distances in studs, no Roblox instances.
-- The server's poses, tells and timing stay in charge: these tests fail when an animation would hide or bend one.
local PlayerMotion = require("../src/client/Effects/PlayerMotion") :: any
local CombatPose = require("../src/client/Effects/CombatPose") :: any
local LockedSkillPose = require("../src/client/Effects/LockedSkillPose") :: any
local PowerFlourish = require("../src/client/Effects/PowerFlourish") :: any
local StalkerMotion = require("../src/client/Effects/StalkerMotion") :: any
local DefeatMotion = require("../src/client/Effects/DefeatMotion") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local CombatTiming = require("../src/client/Combat/Timing") :: any
local Config = require("../src/shared/Config") :: any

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

local NEW_ATTACKS: { [string]: string } = {
    CantorBolt = "CantorRecover", CantorHymn = "CantorRecover", WardenSlam = "WardenRecover", WardenSweep = "WardenRecover",
    SentinelCleave = "SentinelRecover", SentinelPulse = "SentinelRecover", SentinelGlyph = "SentinelRecover", SentinelRush = "SentinelRecover",
}
test("the other enemies hold their wind-ups, guard and kneel as still as the Stalker does", function()
    local poses = { "WardenGuard", "SentinelKneel", "CantorRetreat" }
    for tell in NEW_ATTACKS do
        table.insert(poses, tell)
    end
    for _, tell in poses do
        local state = StalkerMotion.new(1)
        play(state, 1, { speed = SPEED })
        play(state, math.max(StalkerPose[tell].blend, 0.19), { pose = tell })
        StalkerMotion.flinch(state)
        for _, frame in play(state, 0.5, { pose = tell, speed = 30 }) do
            for _, part in STALKER_PARTS do
                near(frame[part], 0, 1e-6, `{tell} {part}`)
            end
        end
    end
end)

test("every new attack strikes when it lands, then comes to rest without a jump", function()
    for tell, recover in NEW_ATTACKS do
        local state = StalkerMotion.new(1)
        play(state, 0.7, { pose = tell })
        local frames = play(state, 0.12, { pose = recover })
        local most = 0
        for _, part in STALKER_PARTS do
            most = math.max(most, peak(frames, part))
        end
        check(most > 15, `{tell} strikes with {most} degrees`)
        for _, frame in play(state, 0.9, { pose = recover }) do
            table.insert(frames, frame)
        end
        for index = 2, #frames do
            for _, part in STALKER_PARTS do
                local change = math.abs(frames[index][part] - frames[index - 1][part])
                check(change <= 14, `{tell} {part} jumped {change}`)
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
local function copyPoseEarly(pose: any): any
    local copy: { [string]: any } = {}
    for name, joint in pose do
        copy[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
    end
    return copy
end

local function move(state: any, seconds: number, input: any): any
    local result
    for _ = 1, math.round(seconds / FRAME) do
        local full = {
            deltaTime = FRAME, forward = 0, side = 0, fighting = false, dodge = nil, reduced = false,
            blocking = false, parrying = false, busy = false, stunned = false, dead = false,
        }
        for key, value in input do
            (full :: any)[key] = value
        end
        result = PlayerMotion.step(state, full)
    end
    return copyPoseEarly(result)
end

test("a player who stands outside a fight breathes on top of the normal Roblox idle", function()
    local frames: { any } = {}
    local state = PlayerMotion.new()
    for _ = 1, math.round(4 / FRAME) do
        table.insert(frames, copyPoseEarly(PlayerMotion.step(state, {
            deltaTime = FRAME, forward = 0, side = 0, fighting = false, dodge = nil, reduced = false,
        })))
    end
    local waist = 0
    local roll = 0
    for _, frame in frames do
        waist = math.max(waist, math.abs(frame.Waist.pitch))
        roll = math.max(roll, math.abs(frame.Waist.roll))
        check(math.abs(frame.Root.pitch) < 0.4, "idle breathing stays off the root")
        check(math.abs(frame.LeftShoulder.pitch) < 1 and math.abs(frame.RightShoulder.pitch) < 1, "idle keeps the arms quiet")
    end
    check(waist > 0.6 and waist < 3, `idle breath of {waist} degrees`)
    check(roll > 0.4 and roll < 2.5, `idle weight shift of {roll} degrees`)
    local walking = move(PlayerMotion.new(), 1, { forward = 1 })
    check(math.abs(walking.Waist.roll) < 0.4, "walking does not keep the idle weight shift")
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
    local settled = move(open, 0.5, {})
    check(math.abs(settled.Waist.pitch) < 2.2, "the hit ends and idle breath stays small")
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
    PlayerMotion.leaveRun(state)
    local fresh = move(state, FRAME, {})
    for name, joint in fresh do
        check(math.abs(joint.pitch) < 0.2 and math.abs(joint.yaw) < 0.2 and math.abs(joint.roll) < 0.2, name .. " leftover after reset")
    end
end)

local PLAYER_JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder" }
local PLAYER_AXES = { "pitch", "yaw", "roll" }

local function runSnapshot(runId: string, floor: number, phase: string): any
    return { runId = runId, floor = floor, phase = phase, enemies = {} }
end

local function copyPose(pose: any): any
    local copy: { [string]: any } = {}
    for _, name in PLAYER_JOINTS do
        local joint = pose[name]
        copy[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
    end
    return copy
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

test("the checkpoint interval matches the shared tower config", function()
    check(PlayerMotion.CHECKPOINT == Config.CheckpointInterval, "PlayerMotion and Config disagree on the 25-floor checkpoint")
    check(PlayerMotion.isCheckpoint(25) and PlayerMotion.isCheckpoint(50), "25 and 50 are checkpoints")
    check(PlayerMotion.isCheckpoint(75) and PlayerMotion.isCheckpoint(100), "75 and 100 are checkpoints")
    check(PlayerMotion.isCheckpoint(125) and PlayerMotion.isCheckpoint(200), "later multiples of 25 stay checkpoints")
    check(not PlayerMotion.isCheckpoint(1) and not PlayerMotion.isCheckpoint(24), "ordinary floors are not checkpoints")
    check(not PlayerMotion.isCheckpoint(26) and not PlayerMotion.isCheckpoint(5), "the floor after a checkpoint is ordinary")
end)

test("the next-floor flourish waits for Cleared or Conquest and never starts in a fight", function()
    local cleared = PlayerMotion.new()
    PlayerMotion.watchRun(cleared, runSnapshot("run-a", 1, "Combat"))
    check(PlayerMotion.cueKind(cleared) == "None", "entering floor 1 does not play a transition")
    playCue(cleared, 0.4, false)
    check(PlayerMotion.cueKind(cleared) == "None", "combat frames do not start the flourish")
    PlayerMotion.watchRun(cleared, runSnapshot("run-a", 1, "Cleared"))
    check(PlayerMotion.cueKind(cleared) == "Floor", "Cleared on a normal floor starts the next-floor motion")

    local conquest = PlayerMotion.new()
    PlayerMotion.watchRun(conquest, runSnapshot("run-b", 5, "Boss"))
    check(PlayerMotion.cueKind(conquest) == "None", "a boss fight does not gesture")
    PlayerMotion.watchRun(conquest, runSnapshot("run-b", 5, "Conquest"))
    check(PlayerMotion.cueKind(conquest) == "Floor", "Conquest starts the next-floor motion")

    local advanced = PlayerMotion.new()
    PlayerMotion.watchRun(advanced, runSnapshot("run-c", 1, "Combat"))
    PlayerMotion.watchRun(advanced, runSnapshot("run-c", 2, "Combat"))
    check(PlayerMotion.cueKind(advanced) == "None", "a floor rise into Combat waits so tells stay readable")
    PlayerMotion.watchRun(advanced, runSnapshot("run-c", 2, "Cleared"))
    check(PlayerMotion.cueKind(advanced) == "Floor", "clearing the new floor starts the next-floor motion")
end)

test("the next-floor flourish is a three-beat heroic arc, not a tiny look-up", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, runSnapshot("run-d", 3, "Combat"))
    PlayerMotion.watchRun(state, runSnapshot("run-d", 3, "Cleared"))
    local brace = playCue(state, PlayerMotion.FLOOR_BRACE, false)
    check(PlayerMotion.cueBeat(state) == "Brace" or PlayerMotion.cueBeat(state) == "Surge", "brace leads into the surge")
    local braced = brace[#brace]
    check(braced.Waist.pitch < -8, `brace waist only dropped to {braced.Waist.pitch}`)
    check(braced.Root.pitch < -4, `brace root only dropped to {braced.Root.pitch}`)
    check(braced.LeftShoulder.pitch < -6 and braced.RightShoulder.pitch < -6, "shoulders pull back in the brace")

    local surge = playCue(state, PlayerMotion.FLOOR_SURGE, false)
    check(PlayerMotion.cueBeat(state) == "Surge" or PlayerMotion.cueBeat(state) == "Settle", "the flourish reaches the surge")
    local peak = surge[#surge]
    check(peak.RightShoulder.pitch > 120, `weapon hand only rose to {peak.RightShoulder.pitch}`)
    check(peak.LeftShoulder.pitch < peak.RightShoulder.pitch - 60, "the off-hand counterbalances the skyward thrust")
    check(peak.Neck.pitch > 18, `head only looked up {peak.Neck.pitch}`)
    check(peak.Waist.pitch > 10, `chest only opened to {peak.Waist.pitch}`)
    check(math.abs(peak.Waist.yaw) > 8, "the torso twists through the flourish")
    check(peak.RightShoulder.pitch > braced.RightShoulder.pitch + 80, "the surge is far larger than the brace")

    local settle = playCue(state, PlayerMotion.FLOOR_SETTLE, false)
    check(PlayerMotion.cueBeat(state) == "Hold", "the flourish settles and holds")
    local held = settle[#settle]
    check(held.RightShoulder.pitch < peak.RightShoulder.pitch - 40, "the settle lowers the weapon hand from the peak")
    check(held.RightShoulder.pitch > 20, "the ascent stance stays composed instead of snapping to idle")
    check(math.abs(held.Neck.pitch) < math.abs(peak.Neck.pitch) - 8, "the head comes back toward the next floor")
    check(math.abs(held.Waist.yaw) < math.abs(peak.Waist.yaw), "the torso untwists into a forward stance")
    local later = playCue(state, 0.4, false)
    near(later[#later].RightShoulder.pitch, held.RightShoulder.pitch, 0.6, "the ascent stance holds without snapping to idle")
end)

test("every 25-floor checkpoint is distinct, grander than a regular clear, and ordinary floors never use that motion", function()
    local peaks: { [number]: any } = {}
    for _, floor in { 25, 50, 75, 100 } do
        local state = PlayerMotion.new()
        PlayerMotion.cueAdvance(state, floor)
        check(PlayerMotion.cueKind(state) == "Checkpoint", `{floor} starts checkpoint motion`)
        local frames = playCue(state, PlayerMotion.CHECKPOINT_SECONDS * 0.62, false)
        peaks[floor] = frames[#frames]
        local reach = 0
        for _, name in PLAYER_JOINTS do
            reach = math.max(reach, math.abs(peaks[floor][name].pitch), math.abs(peaks[floor][name].yaw), math.abs(peaks[floor][name].roll))
        end
        check(reach > 40, `{floor} checkpoint only moved {reach} degrees`)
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
    local high = playCue(later, PlayerMotion.CHECKPOINT_SECONDS * 0.62, false)
    check(poseDistance(high[#high], peaks[25]) > 4, "a later multiple of 25 is not a copy of floor 25")
    local later150 = PlayerMotion.new()
    PlayerMotion.cueAdvance(later150, 150)
    local high150 = playCue(later150, PlayerMotion.CHECKPOINT_SECONDS * 0.62, false)
    check(poseDistance(high150[#high150], peaks[50]) > 4, "150 is yaw-shifted from floor 50")

    for _, floor in { 1, 2, 5, 24, 26, 49, 51, 99 } do
        local state = PlayerMotion.new()
        PlayerMotion.watchRun(state, runSnapshot("run-e", math.max(floor - 1, 1), "Combat"))
        if floor == 1 then
            PlayerMotion.watchRun(state, runSnapshot("run-e", 1, "Cleared"))
        else
            PlayerMotion.watchRun(state, runSnapshot("run-e", floor, "Combat"))
            check(PlayerMotion.cueKind(state) == "None", `{floor} does not gesture during Combat`)
            PlayerMotion.watchRun(state, runSnapshot("run-e", floor, "Cleared"))
        end
        check(PlayerMotion.cueKind(state) == "Floor", `{floor} must use the ordinary next-floor motion`)
        check(PlayerMotion.cueKind(state) ~= "Checkpoint", `{floor} triggered checkpoint motion`)
    end

    local cleared = PlayerMotion.new()
    PlayerMotion.watchRun(cleared, runSnapshot("run-f", 25, "Combat"))
    PlayerMotion.watchRun(cleared, runSnapshot("run-f", 25, "Cleared"))
    check(PlayerMotion.cueKind(cleared) == "Checkpoint", "clearing floor 25 plays the checkpoint")
end)

test("a checkpoint lasts longer and reads larger than a regular next-floor transition", function()
    local floor = PlayerMotion.new()
    PlayerMotion.cueAdvance(floor, 2)
    local floorFrames = playCue(floor, PlayerMotion.FLOOR_SECONDS, false)
    local checkpoint = PlayerMotion.new()
    PlayerMotion.cueAdvance(checkpoint, 100)
    local checkpointFrames = playCue(checkpoint, PlayerMotion.CHECKPOINT_SECONDS, false)
    check(PlayerMotion.CHECKPOINT_SECONDS > PlayerMotion.FLOOR_SECONDS, "the checkpoint holds longer")
    check(jointPeak(checkpointFrames, "LeftShoulder", "pitch") > jointPeak(floorFrames, "LeftShoulder", "pitch") + 40, "checkpoint arms rise higher")
    check(jointPeak(checkpointFrames, "RightShoulder", "pitch") > jointPeak(floorFrames, "RightShoulder", "pitch") + 8, "checkpoint weapon hand rises higher")
end)

test("a repeated clear, an unchanged floor, and a Sanctuary reset never replay the flourish", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, runSnapshot("run-g", 4, "Combat"))
    PlayerMotion.watchRun(state, runSnapshot("run-g", 4, "Cleared"))
    check(PlayerMotion.cueKind(state) == "Floor", "the first clear starts the flourish")
    playCue(state, 0.4, false)
    local age = state.cueAge
    PlayerMotion.watchRun(state, runSnapshot("run-g", 4, "Cleared"))
    check(PlayerMotion.cueKind(state) == "Floor", "a repeated Cleared snapshot keeps the current flourish")
    near(state.cueAge, age, 1e-9, "a repeated snapshot does not restart the flourish")
    playCue(state, PlayerMotion.FLOOR_SECONDS, false)
    check(PlayerMotion.cueBeat(state) == "Hold", "the settle holds after the three beats")
    PlayerMotion.watchRun(state, runSnapshot("run-g", 4, "Cleared"))
    check(PlayerMotion.cueBeat(state) == "Hold", "a later snapshot does not replay a finished flourish")

    PlayerMotion.leaveRun(state)
    check(PlayerMotion.cueKind(state) == "None", "leaving the run clears the flourish")
    local reset = playCue(state, 0.2, false)
    for _, name in PLAYER_JOINTS do
        check(math.abs(reset[#reset][name].pitch) < 2.2, name .. " still posed after Sanctuary reset")
        near(reset[#reset][name].yaw, 0, 0.4, name .. " yaw after Sanctuary reset")
        check(reset[#reset].RightShoulder.pitch < 8, "Sanctuary reset does not keep the ascent stance")
    end
    PlayerMotion.watchRun(state, runSnapshot("run-g", 4, "Cleared"))
    check(PlayerMotion.cueKind(state) == "None", "a stale Cleared snapshot after Sanctuary reset does not replay")

    local respawn = PlayerMotion.new()
    PlayerMotion.watchRun(respawn, runSnapshot("run-h", 1, "Combat"))
    PlayerMotion.watchRun(respawn, runSnapshot("run-h", 1, "Cleared"))
    playCue(respawn, 0.5, false)
    PlayerMotion.leaveRun(respawn)
    PlayerMotion.watchRun(respawn, runSnapshot("run-h", 1, "Cleared"))
    check(PlayerMotion.cueKind(respawn) == "None", "respawn does not replay the floor flourish")
    playCue(respawn, 0.2, false)
    check(PlayerMotion.cueKind(respawn) == "None", "respawn without a new clear stays idle")

    local nextRun = PlayerMotion.new()
    PlayerMotion.watchRun(nextRun, runSnapshot("run-h", 1, "Combat"))
    PlayerMotion.watchRun(nextRun, runSnapshot("run-h", 1, "Cleared"))
    PlayerMotion.leaveRun(nextRun)
    PlayerMotion.watchRun(nextRun, runSnapshot("run-j", 1, "Combat"))
    PlayerMotion.watchRun(nextRun, runSnapshot("run-j", 1, "Cleared"))
    check(PlayerMotion.cueKind(nextRun) == "Floor", "a later run can play its own clear")
end)

test("a checkpoint waits until the floor is cleared, then does not replay", function()
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, runSnapshot("run-i", 24, "Combat"))
    PlayerMotion.watchRun(state, runSnapshot("run-i", 25, "Combat"))
    check(PlayerMotion.cueKind(state) == "None", "entering floor 25 during Combat does not gesture")
    PlayerMotion.watchRun(state, runSnapshot("run-i", 25, "Cleared"))
    check(PlayerMotion.cueKind(state) == "Checkpoint", "clearing floor 25 plays the checkpoint")
    playCue(state, PlayerMotion.CHECKPOINT_SECONDS + FRAME, false)
    check(PlayerMotion.cueBeat(state) == "Hold", "the checkpoint settle holds")
    PlayerMotion.watchRun(state, runSnapshot("run-i", 25, "Cleared"))
    check(PlayerMotion.cueKind(state) == "Checkpoint", "a repeated Cleared snapshot keeps the held checkpoint")
    local heldAge = state.cueAge
    PlayerMotion.watchRun(state, runSnapshot("run-i", 25, "Conquest"))
    near(state.cueAge, heldAge, 1e-9, "Conquest on the same cleared floor does not restart the checkpoint")
end)

test("floor and checkpoint motion stay smooth from frame to frame", function()
    local floor = PlayerMotion.new()
    PlayerMotion.cueAdvance(floor, 3)
    check(maxJump(playCue(floor, PlayerMotion.FLOOR_SECONDS + 0.2, false)) <= 10, "next-floor motion jumped")
    for _, mark in { 25, 50, 75, 100, 125 } do
        local state = PlayerMotion.new()
        PlayerMotion.cueAdvance(state, mark)
        check(maxJump(playCue(state, PlayerMotion.CHECKPOINT_SECONDS + 0.2, false)) <= 12, `{mark} checkpoint jumped`)
    end
end)

test("reduced motion keeps floor and checkpoint readable with smaller angles", function()
    local floor = PlayerMotion.new()
    PlayerMotion.cueAdvance(floor, 4)
    local full = jointPeak(playCue(floor, PlayerMotion.FLOOR_SECONDS, false), "RightShoulder", "pitch")
    local reducedState = PlayerMotion.new()
    PlayerMotion.cueAdvance(reducedState, 4)
    local reduced = jointPeak(playCue(reducedState, PlayerMotion.FLOOR_SECONDS, true), "RightShoulder", "pitch")
    check(reduced > 40 and reduced < full, `reduced next-floor thrust of {reduced} against {full}`)
    near(reduced, full * 0.5, 8, "reduced motion halves the flourish")

    local checkpoint = PlayerMotion.new()
    PlayerMotion.cueAdvance(checkpoint, 100)
    local high = jointPeak(playCue(checkpoint, PlayerMotion.CHECKPOINT_SECONDS, false), "LeftShoulder", "pitch")
    local quiet = PlayerMotion.new()
    PlayerMotion.cueAdvance(quiet, 100)
    local low = jointPeak(playCue(quiet, PlayerMotion.CHECKPOINT_SECONDS, true), "LeftShoulder", "pitch")
    check(low > 40 and low < high, `reduced checkpoint arms of {low} against {high}`)
end)

test("pose and cue tables are reused every frame", function()
    local state = PlayerMotion.new()
    local input = { deltaTime = FRAME, forward = 0, side = 0, fighting = false, dodge = nil, reduced = false }
    local first = PlayerMotion.step(state, input)
    local second = PlayerMotion.step(state, input)
    check(first == second, "step must return the same pose table")
    check(first.Waist == second.Waist, "joint tables must be reused")
    PlayerMotion.cueAdvance(state, 7)
    local posed = PlayerMotion.step(state, input)
    check(posed == first, "a flourish still writes into the reused pose table")
    check(state.cuePose == state.cuePose, "cue pose table stays on the state")
    local cuePose = state.cuePose
    PlayerMotion.step(state, input)
    check(state.cuePose == cuePose, "cue sampling reuses the same table")
end)

test("Stalker death collapse is unchanged by the player sequences", function()
    local startPose = StalkerMotion.collapse(0)
    local startPitch, startDrop = startPose.pitch, startPose.drop
    local finish = StalkerMotion.collapse(1)
    near(startPitch, 0, 1e-6, "Stalker collapse still starts at rest")
    near(startDrop, 0, 1e-6, "Stalker collapse still starts on the floor")
    check(finish.pitch < -50 and finish.drop > 1, "Stalker still folds forward and sinks")
end)

test("each defeat is shown once, also when it is reported again to a new body", function()
    local state = PlayerMotion.new()
    local function report(runId: string, phase: string): boolean
        return PlayerMotion.watchRun(state, { runId = runId, phase = phase, floor = 1 })
    end
    check(report("run", "Combat") == false, "a fight is no defeat")
    check(report("run", "Defeat") == true, "the first report")
    check(report("run", "Defeat") == false, "the same report")
    PlayerMotion.leaveRun(state)
    check(report("run", "Defeat") == false, "the same report to a new body")
    check(report("run", "Cleared") == false, "a win is no defeat")
    check(report("next run", "Defeat") == true, "the next run")
    check(PlayerMotion.watchRun(state, nil) == false, "a broken report")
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

test("the kill that clears the floor holds its frame longer than a defeat", function()
    local finish = DefeatMotion.FINISH
    check(finish >= DefeatMotion.IMPACT * 1.5 and finish <= 0.4, `lasts {finish}`)
    local order, last = {}, nil
    for frame = 0, 60 do
        local stage = DefeatMotion.stage(frame * FRAME, false, finish)
        if stage ~= last then
            table.insert(order, stage)
            last = stage
        end
    end
    check(table.concat(order, " ") == "White Black Limp", table.concat(order, " "))
    check(DefeatMotion.stage(finish - 0.01, false, finish) == "Black", "still on screen just before the end")
    check(DefeatMotion.stage(finish, false, finish) == "Limp", "over at the end")
    -- The white part does not grow: a longer white screen is harder on the eyes.
    check(DefeatMotion.stage(DefeatMotion.IMPACT / 2, false, finish) == "Black", "the white part stays short")
    check(DefeatMotion.stage(0, true, finish) == "Hold", "reduced motion still shows no flash")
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

local function stateSnapshot(health: number, extra: any?): any
    local snap = {
        health = health,
        mana = 40,
        isStunned = false,
        isBlocking = false,
        powerId = nil :: string?,
    }
    if extra then
        for key, value in extra do
            (snap :: any)[key] = value
        end
    end
    return snap
end

test("a stunned player sways the head and torso and slumps the shoulders", function()
    local calm = PlayerMotion.new()
    local stunned = PlayerMotion.new()
    move(calm, 0.4, { fighting = true })
    local rest = move(stunned, 0.4, { fighting = true })
    local frames: { any } = {}
    for _ = 1, math.round(0.8 / FRAME) do
        table.insert(frames, copyPoseEarly(PlayerMotion.step(stunned, {
            deltaTime = FRAME, forward = 0, side = 0, fighting = true, reduced = false, stunned = true,
        })))
    end
    local held = frames[#frames]
    check(held.LeftShoulder.pitch < rest.LeftShoulder.pitch - 8, "left shoulder slumps")
    check(held.RightShoulder.pitch < rest.RightShoulder.pitch - 8, "right shoulder slumps")
    check(held.Waist.pitch < rest.Waist.pitch - 4, "the torso slumps")
    check(held.Neck.pitch < rest.Neck.pitch - 3, "the head hangs")
    local yawRange, rollRange = 0, 0
    local yawLow, yawHigh, rollLow, rollHigh = math.huge, -math.huge, math.huge, -math.huge
    for _, frame in frames do
        yawLow, yawHigh = math.min(yawLow, frame.Neck.yaw), math.max(yawHigh, frame.Neck.yaw)
        rollLow, rollHigh = math.min(rollLow, frame.Waist.roll), math.max(rollHigh, frame.Waist.roll)
    end
    yawRange, rollRange = (yawHigh :: number) - (yawLow :: number), (rollHigh :: number) - (rollLow :: number)
    check(yawRange > 6, `stunned head sway of {yawRange}`)
    check(rollRange > 2, `stunned torso sway of {rollRange}`)
    local recovered = move(stunned, 0.4, { fighting = true, stunned = false })
    near(recovered.LeftShoulder.pitch, rest.LeftShoulder.pitch, 2, "stun ends back at the fight-ready hands")
end)

test("a held Block that the server drops plays a short guard-break recoil", function()
    local state = PlayerMotion.new()
    local held = move(state, 0.4, { fighting = true, blocking = true })
    PlayerMotion.guardBreak(state)
    local recoil = move(state, 0.07, { fighting = true, blocking = false })
    check(recoil.Waist.pitch > held.Waist.pitch + 4, "the torso recoils")
    check(recoil.Neck.pitch > held.Neck.pitch + 2, "the head snaps with the break")
    check(recoil.LeftShoulder.pitch < held.LeftShoulder.pitch - 4, "the guard drops")
    local after = move(state, 0.4, { fighting = true, blocking = false })
    check(after.Waist.pitch < recoil.Waist.pitch - 1, "the recoil is short")
    near(after.LeftShoulder.pitch, move(PlayerMotion.new(), 0.8, { fighting = true }).LeftShoulder.pitch, 3, "hands return to fight-ready")
end)

test("entering Combat or Boss plays a short ready-up beat", function()
    local combat = PlayerMotion.new()
    local plain = PlayerMotion.new()
    PlayerMotion.watchRun(combat, runSnapshot("run-ready", 1, "Combat"))
    PlayerMotion.readyUp(combat)
    local beat = move(combat, 0.08, { fighting = true })
    local baseline = move(plain, 0.08, { fighting = true })
    local settled = move(combat, 0.5, { fighting = true })
    check(beat.RightShoulder.pitch > baseline.RightShoulder.pitch + 4, "the ready-up lifts the weapon hand")
    check(beat.LeftShoulder.pitch > baseline.LeftShoulder.pitch + 4, "the off-hand comes up with the ready-up")
    near(settled.RightShoulder.pitch, 20, 3, "ready-up ends in the fight-ready guard")

    local boss = PlayerMotion.new()
    local bossPlain = PlayerMotion.new()
    PlayerMotion.watchRun(boss, runSnapshot("run-boss-ready", 5, "Boss"))
    PlayerMotion.readyUp(boss)
    local bossBeat = move(boss, 0.08, { fighting = true })
    local bossBase = move(bossPlain, 0.08, { fighting = true })
    check(bossBeat.RightShoulder.pitch > bossBase.RightShoulder.pitch + 4, "Boss uses the same ready-up")
end)

test("Sanctuary power changes play distinct attune silhouettes and skip repeats or combat", function()
    local function attune(power: string): any
        local state = PlayerMotion.new()
        PlayerMotion.watchState(state, stateSnapshot(100, { powerId = nil }), true)
        PlayerMotion.watchState(state, stateSnapshot(100, { powerId = power }), true)
        return move(state, 0.14, {})
    end
    local flame, lightning, frost = attune("Flame"), attune("Lightning"), attune("Frost")
    check(flame.RightShoulder.pitch > 12, "Flame raises the weapon hand")
    check(lightning.Waist.yaw < -6, "Lightning turns the torso")
    check(frost.Waist.pitch < -3, "Frost braces inward")
    check(poseDistance(flame, lightning) > 18, "Flame and Lightning stay distinct")
    check(poseDistance(flame, frost) > 18, "Flame and Frost stay distinct")
    check(poseDistance(lightning, frost) > 18, "Lightning and Frost stay distinct")

    local repeatPower = PlayerMotion.new()
    PlayerMotion.watchState(repeatPower, stateSnapshot(100, { powerId = "Flame" }), true)
    PlayerMotion.watchState(repeatPower, stateSnapshot(100, { powerId = "Flame" }), true)
    local same = move(repeatPower, 0.14, {})
    check(same.RightShoulder.pitch < 6, "an unchanged powerId does not attune")

    local combat = PlayerMotion.new()
    PlayerMotion.watchState(combat, stateSnapshot(100, { powerId = nil }), true)
    PlayerMotion.watchState(combat, stateSnapshot(100, { powerId = "Flame" }), true)
    PlayerMotion.watchRun(combat, runSnapshot("run-attune", 1, "Combat"))
    local entered = move(combat, 0.1, { fighting = true })
    check(entered.RightShoulder.pitch < 40, "entering combat clears the attune so the ready-up can read")
    check(combat.attunePower == nil, "combat clears the attune power")
end)

test("reduced motion halves stun, guard-break, ready-up and attune angles and removes idle sway", function()
    local idle = PlayerMotion.new()
    local idleFrames: { any } = {}
    for _ = 1, math.round(3 / FRAME) do
        table.insert(idleFrames, copyPoseEarly(PlayerMotion.step(idle, {
            deltaTime = FRAME, forward = 0, side = 0, fighting = false, reduced = true,
        })))
    end
    local roll = 0
    local pitch = 0
    for _, frame in idleFrames do
        roll = math.max(roll, math.abs(frame.Waist.roll))
        pitch = math.max(pitch, math.abs(frame.Waist.pitch))
    end
    near(roll, 0, 1e-6, "reduced motion removes idle sway")
    check(pitch < 1.6, `reduced idle breath of {pitch}`)

    local stun, stunSoft = PlayerMotion.new(), PlayerMotion.new()
    move(stun, 0.3, { fighting = true, stunned = true })
    move(stunSoft, 0.3, { fighting = true, stunned = true, reduced = true })
    local fullStun = move(stun, 0.2, { fighting = true, stunned = true })
    local halfStun = move(stunSoft, 0.2, { fighting = true, stunned = true, reduced = true })
    check(math.abs(halfStun.Waist.pitch) < math.abs(fullStun.Waist.pitch) * 0.7, "reduced stun slump is smaller")
    local swaySoft: { any } = {}
    for _ = 1, math.round(0.8 / FRAME) do
        table.insert(swaySoft, copyPoseEarly(PlayerMotion.step(stunSoft, {
            deltaTime = FRAME, forward = 0, side = 0, fighting = true, reduced = true, stunned = true,
        })))
    end
    local yawLow, yawHigh = math.huge, -math.huge
    for _, frame in swaySoft do
        yawLow, yawHigh = math.min(yawLow, frame.Neck.yaw), math.max(yawHigh, frame.Neck.yaw)
    end
    near((yawHigh :: number) - (yawLow :: number), 0, 0.4, "reduced motion removes stunned sway")

    local brk, brkSoft = PlayerMotion.new(), PlayerMotion.new()
    local heldFull = move(brk, 0.3, { fighting = true, blocking = true }).Waist.pitch
    local heldSoft = move(brkSoft, 0.3, { fighting = true, blocking = true, reduced = true }).Waist.pitch
    PlayerMotion.guardBreak(brk)
    PlayerMotion.guardBreak(brkSoft)
    local fullBreak = move(brk, 0.07, { fighting = true }).Waist.pitch - heldFull
    local halfBreak = move(brkSoft, 0.07, { fighting = true, reduced = true }).Waist.pitch - heldSoft
    check(fullBreak > 6, `full guard-break recoil of {fullBreak}`)
    check(halfBreak < fullBreak and halfBreak > fullBreak * 0.25, `reduced guard-break of {halfBreak} against {fullBreak}`)

    local ready, readySoft = PlayerMotion.new(), PlayerMotion.new()
    PlayerMotion.readyUp(ready)
    PlayerMotion.readyUp(readySoft)
    local fullReady = move(ready, 0.08, { fighting = true }).RightShoulder.pitch
    local halfReady = move(readySoft, 0.08, { fighting = true, reduced = true }).RightShoulder.pitch
    check(halfReady < fullReady, "reduced ready-up is smaller")

    local attune, attuneSoft = PlayerMotion.new(), PlayerMotion.new()
    PlayerMotion.watchState(attune, stateSnapshot(100, { powerId = nil }), true)
    PlayerMotion.watchState(attuneSoft, stateSnapshot(100, { powerId = nil }), true)
    PlayerMotion.watchState(attune, stateSnapshot(100, { powerId = "Lightning" }), true)
    PlayerMotion.watchState(attuneSoft, stateSnapshot(100, { powerId = "Lightning" }), true)
    local fullAttune = math.abs(move(attune, 0.14, {}).Waist.yaw)
    local halfAttune = math.abs(move(attuneSoft, 0.14, { reduced = true }).Waist.yaw)
    near(halfAttune, fullAttune * 0.5, 1.2, "reduced attune yaw")
end)

test("a Stalker that leaves stationary idle for a hunt plays a crouch and head-snap alert", function()
    local state = StalkerMotion.new(1)
    play(state, 1.2, { age = 2 })
    local frames = play(state, 0.4, { speed = SPEED, age = 2 })
    check(peak(frames, "headYaw") > 8, `alert head snap of {peak(frames, "headYaw")}`)
    local deepest = 0
    local drop = 0
    for _, frame in frames do
        deepest = math.min(deepest, frame.pitch)
        drop = math.max(drop, frame.drop)
    end
    check(deepest < -4, `alert crouch pitch of {deepest}`)
    check(drop > 0.08, `alert crouch drop of {drop}`)
    local later = play(state, 0.6, { speed = SPEED, age = 3 })
    check(peak(later, "headYaw") < 3, "the alert ends once the hunt is underway")
end)

test("the Stalker alert fades out during swipe and lunge tells", function()
    for _, tell in { "StalkerSwipe", "StalkerLunge" } do
        local state = StalkerMotion.new(1)
        play(state, 1, { age = 2 })
        play(state, 0.06, { speed = SPEED, age = 2 })
        play(state, StalkerPose[tell].blend, { pose = tell, age = 2 })
        for _, frame in play(state, 0.4, { pose = tell, speed = SPEED, age = 2 }) do
            for _, part in STALKER_PARTS do
                near(frame[part], 0, 1e-6, `{tell} alert leftover {part}`)
            end
        end
    end
end)

test("reduced motion halves the Stalker alert and a still Stalker never alerts", function()
    local full, soft = StalkerMotion.new(1), StalkerMotion.new(1)
    play(full, 1, { age = 2 })
    play(soft, 1, { age = 2, reduced = true })
    local loud = peak(play(full, 0.35, { speed = SPEED, age = 2 }), "headYaw")
    local quiet = peak(play(soft, 0.35, { speed = SPEED, age = 2, reduced = true }), "headYaw")
    near(quiet, loud / 2, 1.2, "reduced alert head snap")
    check(quiet > 3, "reduced alert is still readable")

    local still = StalkerMotion.new(1)
    local frames = play(still, 2, { age = 2 })
    check(peak(frames, "headYaw") < 0.2, "standing idle does not alert")
end)

test("the floor-cleared flourish never plays or persists on a dead player", function()
    local health = PlayerMotion.new()
    PlayerMotion.watchRun(health, runSnapshot("run-dead", 1, "Combat"))
    PlayerMotion.watchState(health, stateSnapshot(0), false)
    PlayerMotion.watchRun(health, runSnapshot("run-dead", 1, "Cleared"))
    check(PlayerMotion.cueKind(health) == "None", "Cleared after health 0 does not start the flourish")
    local posed = move(health, 0.4, { dead = true })
    check(posed.RightShoulder.pitch == 0 and posed.Waist.pitch == 0, "a dead body stays unposed")

    local concurrent = PlayerMotion.new()
    PlayerMotion.watchRun(concurrent, runSnapshot("run-dead-b", 3, "Combat"))
    PlayerMotion.watchRun(concurrent, runSnapshot("run-dead-b", 3, "Cleared"))
    check(PlayerMotion.cueKind(concurrent) == "Floor", "a living clear still starts")
    playCue(concurrent, 0.3, false)
    PlayerMotion.noteDead(concurrent, true)
    check(PlayerMotion.cueKind(concurrent) == "None", "death clears a flourish that already started")
    local after = playCue(concurrent, 0.3, false)
    check(after[#after].RightShoulder.pitch == 0, "the flourish does not persist after death")

    local humanoid = PlayerMotion.new()
    PlayerMotion.watchRun(humanoid, runSnapshot("run-dead-c", 25, "Combat"))
    PlayerMotion.noteDead(humanoid, true)
    PlayerMotion.watchRun(humanoid, runSnapshot("run-dead-c", 25, "Cleared"))
    check(PlayerMotion.cueKind(humanoid) == "None", "Humanoid death suppresses the checkpoint flourish")

    local defeat = PlayerMotion.new()
    PlayerMotion.watchRun(defeat, runSnapshot("run-dead-d", 2, "Combat"))
    PlayerMotion.watchRun(defeat, runSnapshot("run-dead-d", 2, "Cleared"))
    playCue(defeat, 0.2, false)
    PlayerMotion.watchRun(defeat, runSnapshot("run-dead-d", 2, "Defeat"))
    check(PlayerMotion.cueKind(defeat) == "None", "Defeat clears the flourish")

    local stale = PlayerMotion.new()
    PlayerMotion.noteDead(stale, true)
    PlayerMotion.watchRun(stale, runSnapshot("run-dead-e", 4, "Cleared"))
    PlayerMotion.leaveRun(stale)
    PlayerMotion.watchRun(stale, runSnapshot("run-dead-e", 4, "Cleared"))
    check(PlayerMotion.cueKind(stale) == "None", "a stale Cleared after a dead clear does not replay")
end)

test("new player and Stalker tables stay reused through the polish beats", function()
    local player = PlayerMotion.new()
    local input = {
        deltaTime = FRAME, forward = 0, side = 0, fighting = true, reduced = false, stunned = true, dead = false,
    }
    local first = PlayerMotion.step(player, input)
    PlayerMotion.guardBreak(player)
    PlayerMotion.readyUp(player)
    local second = PlayerMotion.step(player, input)
    check(first == second, "stun, break and ready-up reuse the pose table")
    check(first.Waist == second.Waist, "joint tables stay reused")
    local attunePose = player.attunePose
    PlayerMotion.watchState(player, stateSnapshot(100, { powerId = nil }), true)
    PlayerMotion.watchState(player, stateSnapshot(100, { powerId = "Frost" }), true)
    PlayerMotion.step(player, { deltaTime = FRAME, forward = 0, side = 0, fighting = false, reduced = false })
    check(player.attunePose == attunePose, "attune sampling reuses the same table")

    local stalker = StalkerMotion.new(4)
    local a = StalkerMotion.step(stalker, { deltaTime = FRAME, speed = 0, pose = "Idle", age = 2, reduced = false })
    local b = StalkerMotion.step(stalker, { deltaTime = FRAME, speed = SPEED, pose = "Idle", age = 2, reduced = false })
    check(a == b, "the alert still writes into the reused motion table")
end)

-- Locked Skill2 / Skill3 / Ultimate poses, power-up flourishes, and unlocked-pose regression.
local LOCKED_JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder" }
local LOCKED_AXES = { "pitch", "yaw", "roll" }

local function lockedSignature(pose: any): string
    local parts: { string } = {}
    for _, name in LOCKED_JOINTS do
        local joint = pose[name]
        if joint then
            for _, axis in LOCKED_AXES do
                table.insert(parts, string.format("%.2f", joint[axis] or 0))
            end
        end
    end
    return table.concat(parts, ",")
end

local function lockedDistance(a: any, b: any): number
    local total = 0
    for _, name in LOCKED_JOINTS do
        local left, right = a[name], b[name]
        if left and right then
            for _, axis in LOCKED_AXES do
                total += math.abs((left[axis] or 0) - (right[axis] or 0))
            end
        end
    end
    return total
end

local function copyLocked(pose: any): any
    local copy: { [string]: any } = {}
    for name, joint in pose do
        copy[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll or 0 }
    end
    return copy
end

local function peakLocked(name: string, reduced: boolean?): (any, number)
    local best, bestReach = nil, -1
    for step = 0, 20 do
        local pose = LockedSkillPose.sample(name, step / 20, reduced == true, false)
        local reach = 0
        for _, jointName in LOCKED_JOINTS do
            local joint = pose[jointName]
            if joint then
                reach = math.max(reach, math.abs(joint.pitch), math.abs(joint.yaw), math.abs(joint.roll))
            end
        end
        if reach > bestReach then
            best, bestReach = copyLocked(pose), reach
        end
    end
    return best, bestReach
end

test("CombatPose Basic, Skill1, Dodge, Block and Parry stay exactly as they were", function()
    local expected = {
        Basic1 = {
            [0.00] = { weight = 0, RightShoulder = { 95, -75 }, Waist = { 0, -30 } },
            [0.12] = { weight = 1, RightShoulder = { 91.616, -43.416 }, Waist = { -1.8048, -16.464 } },
            [0.50] = { weight = 1, RightShoulder = { 83.75, 30 }, Waist = { -6, 15 } },
            [1.00] = { weight = 0, RightShoulder = { 80, 65 }, Waist = { -8, 30 } },
        },
        Basic2 = {
            [0.00] = { weight = 0, LeftShoulder = { 95, 75 }, Waist = { 0, 30 } },
            [0.50] = { weight = 1, LeftShoulder = { 83.75, -30 }, Waist = { -6, -15 } },
            [1.00] = { weight = 0, LeftShoulder = { 80, -65 }, Waist = { -8, -30 } },
        },
        Basic3 = {
            [0.50] = { weight = 1, LeftShoulder = { 75, 25 }, RightShoulder = { 75, -25 }, Waist = { -17.5, 0 } },
        },
        Skill1 = {
            [0.00] = { weight = 0, LeftShoulder = { 90, -40 }, RightShoulder = { 90, -80 }, Waist = { 6, -40 } },
            [0.50] = { weight = 1, LeftShoulder = { 90, 50 }, RightShoulder = { 90, 10 }, Waist = { -9, 20 } },
            [1.00] = { weight = 0, LeftShoulder = { 90, 80 }, RightShoulder = { 90, 40 }, Waist = { -14, 40 } },
        },
        Dodge = {
            [0.50] = { weight = 1, LeftShoulder = { -45, 0 }, RightShoulder = { -45, 0 }, Waist = { -38, 0 } },
        },
        Parry = {
            [0.50] = { weight = 1, LeftShoulder = { 105, -35 }, Waist = { 0, -18 } },
        },
        Block = {
            [0.50] = { weight = 1, LeftShoulder = { 95, -35 }, RightShoulder = { 95, 35 }, Waist = { -6, 0 } },
        },
    }
    for _, name in { "Basic1", "Basic2", "Basic3", "Skill1", "Dodge", "Parry", "Block" } do
        local marks = (expected :: any)[name]
        for _, progress in { 0.00, 0.12, 0.50, 1.00 } do
            local want = marks[progress]
            if want then
                local pose, weight = CombatPose.sample(name, progress)
                near(weight, want.weight, 1e-6, `{name} weight at {progress}`)
                for _, joint in { "LeftShoulder", "RightShoulder", "Waist" } do
                    local angles = want[joint]
                    if angles then
                        near(pose[joint].pitch, angles[1], 1e-4, `{name} {joint} pitch at {progress}`)
                        near(pose[joint].yaw, angles[2], 1e-4, `{name} {joint} yaw at {progress}`)
                        check(pose[joint].roll == nil, `{name} {joint} gained a roll`)
                    end
                end
            end
        end
        for _, edge in { 0, 1, 2 } do
            local _, weight = CombatPose.sample(name, edge)
            near(weight, 0, 1e-6, `{name} hands the body back at {edge}`)
        end
    end
    local unknown, unknownWeight = CombatPose.sample("FlameSkill2", 0.5)
    check(next(unknown) == nil and unknownWeight == 0, "CombatPose still ignores locked skill names")
end)

test("PlayerMotion Block, Parry and Dodge signatures stay unchanged", function()
    local function signature(pose: any): string
        local parts = {}
        for _, name in PLAYER_JOINTS do
            local joint = pose[name]
            table.insert(parts, string.format("%s:%.6f,%.6f,%.6f", name, joint.pitch, joint.yaw, joint.roll))
        end
        return table.concat(parts, " | ")
    end
    check(
        signature(move(PlayerMotion.new(), 0.4, { fighting = true, blocking = true }))
            == "Root:-3.000000,0.000000,0.000000 | Waist:-8.000000,-8.000000,0.000000 | Neck:4.000000,8.000000,0.000000 | LeftShoulder:42.000000,-8.000000,0.000000 | RightShoulder:40.000000,8.000000,0.000000",
        "Block motion changed"
    )
    check(
        signature(move(PlayerMotion.new(), 0.2, { fighting = true, parrying = true }))
            == "Root:0.000000,0.000000,0.000000 | Waist:-2.458138,-19.168000,0.287179 | Neck:-0.252869,13.168000,0.000000 | LeftShoulder:41.296000,-17.168000,0.000000 | RightShoulder:25.920000,11.168000,0.000000",
        "Parry motion changed"
    )
    check(
        signature(move(PlayerMotion.new(), 0.14, { fighting = true, dodge = 0.5 }))
            == "Root:-28.000000,0.000000,0.000000 | Waist:0.000000,-4.399407,0.000000 | Neck:19.600000,4.399407,0.000000 | LeftShoulder:14.298074,-4.399407,0.000000 | RightShoulder:10.998519,4.399407,0.000000",
        "Dodge motion changed"
    )
end)

test("every locked Skill2, Skill3 and Ultimate clip is named, timed and distinct", function()
    local names = LockedSkillPose.names()
    check(#names == 9, `expected 9 locked clips, got {#names}`)
    local peaks: { [string]: any } = {}
    for _, name in names do
        check(LockedSkillPose.owns(name), name .. " is owned")
        check(LockedSkillPose.seconds(name) > 0.3, name .. " has a presentation time")
        local _, weight = LockedSkillPose.sample(name, 0.5, false, false)
        check(weight > 0.9, name .. " is fully posed at the middle")
        local peak, reach = peakLocked(name, false)
        check(reach > 24, `{name} only moved {reach} degrees`)
        peaks[name] = peak
        local _, startWeight = LockedSkillPose.sample(name, 0, false, false)
        local _, endWeight = LockedSkillPose.sample(name, 1, false, false)
        near(startWeight, 0, 1e-6, name .. " starts by handing the body back")
        near(endWeight, 0, 1e-6, name .. " ends by handing the body back")
        local power = if string.sub(name, 1, 5) == "Flame" then "Flame" elseif string.sub(name, 1, 9) == "Lightning" then "Lightning" else "Frost"
        local action = if string.find(name, "Ultimate") then "Ultimate" elseif string.find(name, "Skill3") then "Skill3" else "Skill2"
        check(LockedSkillPose.clipName(power, action) == name, name .. " maps from power and action")
    end
    for i = 1, #names do
        for j = i + 1, #names do
            local apart = lockedDistance(peaks[names[i]], peaks[names[j]])
            check(apart > 28, `{names[i]} and {names[j]} look too alike ({apart})`)
            check(lockedSignature(peaks[names[i]]) ~= lockedSignature(peaks[names[j]]), `{names[i]} and {names[j]} share a pose`)
        end
    end
    check(LockedSkillPose.locked("Skill2") and LockedSkillPose.locked("Skill3") and LockedSkillPose.locked("Ultimate"), "locked slots")
    check(not LockedSkillPose.locked("Basic") and not LockedSkillPose.locked("Skill1") and not LockedSkillPose.locked("Dodge"), "unlocked slots stay unlocked")
    check(LockedSkillPose.clipName("Lightning", "Skill2") == "LightningSkill2", "Lightning Skill2 clip")
    check(LockedSkillPose.clipName(nil, "Ultimate") == "FlameUltimate", "unknown power falls back to Flame")
    check(LockedSkillPose.seconds("FlameUltimate") > 1.2, "Ashen Verdict keeps the 1.0 s delay readable")
end)

test("Flame, Lightning and Frost locked skills keep their combat identities", function()
    local hearth = peakLocked("FlameSkill2", false)
    check(hearth.Waist.pitch < -16, "Hearthstep leans into the burst")
    check(hearth.RightShoulder.pitch > 80, "Hearthstep thrusts the weapon hand")
    local dodge = CombatPose.sample("Dodge", 0.5)
    check(hearth.RightShoulder.pitch > dodge.RightShoulder.pitch + 80, "Hearthstep is not a Dodge")

    local ring = peakLocked("FlameSkill3", false)
    check(math.abs(ring.LeftShoulder.yaw) > 40 and math.abs(ring.RightShoulder.yaw) > 40, "Pyre Ring opens both arms")
    check(ring.LeftShoulder.yaw * ring.RightShoulder.yaw < 0, "Pyre Ring arms sweep opposite ways")

    local verdict = peakLocked("FlameUltimate", false)
    check(verdict.RightShoulder.pitch > 120, "Ashen Verdict raises the strike")
    check(verdict.Neck.pitch > 10, "Ashen Verdict looks up through the delay")

    local needle = peakLocked("LightningSkill2", false)
    check(needle.RightShoulder.yaw < -40 or needle.RightShoulder.pitch > 80, "Static Needle draws or snaps a thin line")

    local chain = peakLocked("LightningSkill3", false)
    check(chain.LeftShoulder.pitch > 70 and chain.RightShoulder.pitch > 70, "Chain Flash brings both hands up")

    local stride = peakLocked("LightningUltimate", false)
    check(stride.Root.pitch > -12, "Stormstride stays more upright than a Dodge")
    check(math.abs(stride.Waist.yaw) > 6 or math.abs(stride.Root.roll) > 3, "Stormstride coils before the stride")

    local field = peakLocked("FrostSkill2", false)
    check(field.Waist.pitch < -18, "Rime Field plants toward the ground")
    check(field.Neck.pitch < -6, "Rime Field looks down at the lattice")

    local guard = peakLocked("FrostSkill3", false)
    check(guard.LeftShoulder.yaw < -40 and guard.RightShoulder.yaw > 40, "Iceguard crosses the arms")
    local block = CombatPose.sample("Block", 0.5)
    check(math.abs(guard.LeftShoulder.yaw) > math.abs(block.LeftShoulder.yaw) + 10, "Iceguard is not Block")

    local heart = peakLocked("FrostUltimate", false)
    check(heart.LeftShoulder.pitch > 90 and heart.RightShoulder.pitch > 90, "Stillheart opens the nova")
end)

test("locked skill poses stay smooth, reuse tables, and shrink with reduced motion", function()
    for _, name in LockedSkillPose.names() do
        local seconds = LockedSkillPose.seconds(name)
        local previous = copyLocked(LockedSkillPose.sample(name, 0, false, false))
        local first = LockedSkillPose.sample(name, 0.2, false, false)
        local second = LockedSkillPose.sample(name, 0.3, false, false)
        check(first == second, name .. " reuses its pose table")
        local frames = math.max(1, math.round(seconds / FRAME))
        for step = 1, frames do
            local pose = copyLocked(LockedSkillPose.sample(name, step / frames, false, false))
            local jump = 0
            for _, jointName in LOCKED_JOINTS do
                for _, axis in LOCKED_AXES do
                    jump = math.max(jump, math.abs(pose[jointName][axis] - previous[jointName][axis]))
                end
            end
            check(jump <= 20, `{name} jumped {jump} at frame {step}`)
            previous = pose
        end
        local _, fullReach = peakLocked(name, false)
        local _, softReach = peakLocked(name, true)
        check(softReach > 10 and softReach < fullReach, `{name} reduced reach {softReach} against {fullReach}`)
        near(softReach, fullReach * 0.5, 1.5, name .. " reduced motion halves the pose")
    end
end)

test("dead and stunned states suppress locked skill poses", function()
    for _, name in LockedSkillPose.names() do
        local pose, weight = LockedSkillPose.sample(name, 0.5, false, true)
        near(weight, 0, 1e-6, name .. " suppressed weight")
        for _, jointName in LOCKED_JOINTS do
            near(pose[jointName].pitch, 0, 1e-6, name .. " " .. jointName .. " suppressed")
        end
    end
end)

local function playFlourish(state: any, seconds: number, input: any): { any }
    local frames: { any } = {}
    for _ = 1, math.round(seconds / FRAME) do
        local full = { deltaTime = FRAME, reduced = false, busy = false, suppressed = false }
        for key, value in input do
            (full :: any)[key] = value
        end
        table.insert(frames, copyLocked(PowerFlourish.step(state, full)))
    end
    return frames
end

local function flourishPeak(frames: { any }): (any, number)
    local best, bestReach = frames[1], 0
    for _, frame in frames do
        local reach = 0
        for _, name in LOCKED_JOINTS do
            reach = math.max(reach, math.abs(frame[name].pitch), math.abs(frame[name].yaw), math.abs(frame[name].roll))
        end
        if reach > bestReach then
            best, bestReach = frame, reach
        end
    end
    return best, bestReach
end

test("power-up and elemental surge flourishes are distinct and readable", function()
    local kinds = { "Relic", "FlameSurge", "LightningSurge", "FrostSurge", "Stormstride", "Iceguard" }
    local peaks: { [string]: any } = {}
    for _, kind in kinds do
        local state = PowerFlourish.new()
        PowerFlourish.acquire(state, kind)
        check(PowerFlourish.kindOf(state) == kind, kind .. " starts")
        local frames = playFlourish(state, 0.4, {})
        local peak, reach = flourishPeak(frames)
        check(reach > 12, `{kind} only moved {reach} degrees`)
        peaks[kind] = peak
    end
    for i = 1, #kinds do
        for j = i + 1, #kinds do
            local apart = lockedDistance(peaks[kinds[i]], peaks[kinds[j]])
            check(apart > 16, `{kinds[i]} and {kinds[j]} look too alike ({apart})`)
        end
    end
    local idle = PowerFlourish.new()
    local rest = playFlourish(idle, 0.2, {})
    local _, restReach = flourishPeak(rest)
    check(restReach <= 1e-6, "an idle flourish stays at rest")
end)

test("a power picked in the Sanctuary leaves the motion to the attune", function()
    local state = PowerFlourish.new()
    local flame = { health = 100, powerId = "Flame", isStunned = false, activeStatuses = {} }
    PowerFlourish.watchState(state, flame, true)
    check(PowerFlourish.kindOf(state) == "None", "no surge on top of the attune")
    PowerFlourish.watchState(state, flame, false)
    check(PowerFlourish.kindOf(state) == "None", "and none when the run starts")
end)

test("empowerment follows powerId and new statuses without replaying", function()
    local state = PowerFlourish.new()
    PowerFlourish.watchState(state, { health = 100, powerId = "Flame", isStunned = false, activeStatuses = {} })
    check(PowerFlourish.kindOf(state) == "FlameSurge", "choosing Flame attunes")
    playFlourish(state, PowerFlourish.SURGE_SECONDS + 0.3, {})
    check(PowerFlourish.kindOf(state) == "None", "the Flame surge ends")
    PowerFlourish.watchState(state, { health = 100, powerId = "Flame", isStunned = false, activeStatuses = {} })
    check(PowerFlourish.kindOf(state) == "None", "the same powerId does not replay")
    PowerFlourish.watchState(state, { health = 100, powerId = "Lightning", isStunned = false, activeStatuses = {} })
    check(PowerFlourish.kindOf(state) == "LightningSurge", "changing power attunes again")
    PowerFlourish.watchState(state, { health = 100, powerId = "Frost", isStunned = false, activeStatuses = { "Iceguard" } })
    check(PowerFlourish.kindOf(state) == "Iceguard", "a new Iceguard status takes the flourish")
    PowerFlourish.watchState(state, { health = 100, powerId = "Frost", isStunned = false, activeStatuses = { "Iceguard" } })
    check(PowerFlourish.kindOf(state) == "Iceguard", "the same status does not restart from a repeated snapshot")
    PowerFlourish.watchState(state, { health = 100, powerId = "Frost", isStunned = false, activeStatuses = { "CinderRelic" } })
    check(PowerFlourish.kindOf(state) == "Relic", "an unknown relic still plays the acquisition flourish")
end)

test("flourishes layer under combat, shrink with reduced motion, and stop when dead or stunned", function()
    local busy = PowerFlourish.new()
    PowerFlourish.acquire(busy, "Relic")
    playFlourish(busy, 0.2, {})
    local _, held = flourishPeak(playFlourish(busy, 0.05, {}))
    playFlourish(busy, 0.2, { busy = true })
    local _, faded = flourishPeak(playFlourish(busy, 0.05, { busy = true }))
    check(faded < held, "a busy combat pose fades the flourish")

    local full = PowerFlourish.new()
    PowerFlourish.empower(full, "Flame")
    local _, fullReach = flourishPeak(playFlourish(full, 0.4, {}))
    local soft = PowerFlourish.new()
    PowerFlourish.empower(soft, "Flame")
    local _, softReach = flourishPeak(playFlourish(soft, 0.4, { reduced = true }))
    check(softReach > 6 and softReach < fullReach, `reduced surge {softReach} against {fullReach}`)

    local dead = PowerFlourish.new()
    PowerFlourish.acquire(dead, "Relic")
    playFlourish(dead, 0.1, {})
    PowerFlourish.watchState(dead, { health = 0, powerId = "Flame", isStunned = false, activeStatuses = {} })
    check(PowerFlourish.kindOf(dead) == "None", "death clears the flourish")
    local _, deadReach = flourishPeak(playFlourish(dead, 0.1, { suppressed = true }))
    check(deadReach <= 1e-6, "a dead body stays unposed")

    local stunned = PowerFlourish.new()
    PowerFlourish.watchState(stunned, { health = 80, powerId = "Frost", isStunned = false, activeStatuses = {} })
    check(PowerFlourish.kindOf(stunned) == "FrostSurge", "Frost attune starts")
    PowerFlourish.watchState(stunned, { health = 80, powerId = "Frost", isStunned = true, activeStatuses = {} })
    check(PowerFlourish.kindOf(stunned) == "None", "stun clears the flourish")

    local respawn = PowerFlourish.new()
    PowerFlourish.watchState(respawn, { health = 100, powerId = "Flame", isStunned = false, activeStatuses = {} })
    playFlourish(respawn, 0.2, {})
    PowerFlourish.leave(respawn)
    check(PowerFlourish.kindOf(respawn) == "None", "leave clears the pose")
    PowerFlourish.watchState(respawn, { health = 100, powerId = "Flame", isStunned = false, activeStatuses = {} })
    check(PowerFlourish.kindOf(respawn) == "None", "respawn does not replay the same empowerment")
end)

test("PowerFlourish reuses one pose table", function()
    local state = PowerFlourish.new()
    local input = { deltaTime = FRAME, reduced = false, busy = false, suppressed = false }
    local first = PowerFlourish.step(state, input)
    local second = PowerFlourish.step(state, input)
    check(first == second, "step reuses the flourish pose")
    PowerFlourish.acquire(state, "Stormstride")
    local posed = PowerFlourish.step(state, input)
    check(posed == first, "a surge still writes into the reused table")
end)

test("a skill pose flows through its middle beats instead of stopping at each one", function()
    -- Beats where a joint keeps turning the same way, so nothing should bring it to a halt.
    local rows: { any } = {
        { "FlameSkill2", 0.22, "RightShoulder", 0.52 },
        { "FlameSkill2", 0.78, "RightShoulder", 1 },
        { "FlameSkill3", 0.82, "RightShoulder", 1 },
        { "FlameUltimate", 0.82, "RightShoulder", 0.90 },
        { "FrostUltimate", 0.82, "RightShoulder", 1 },
    }
    for _, row in rows do
        local name, at, joint, nextAt = row[1], row[2], row[3], row[4]
        local function pitch(progress: number): number
            return LockedSkillPose.sample(name, progress, false, false)[joint].pitch
        end
        local speed = math.abs(pitch(at + 0.005) - pitch(at - 0.005)) / 0.01
        local average = math.abs(pitch(nextAt) - pitch(at)) / (nextAt - at)
        check(speed >= average * 0.4, `{name} {joint} drops to {speed} at {at}, average {average}`)
    end
end)

test("smoothing keeps the approved arm positions and never swings past them", function()
    local rows: { any } = {
        { "FlameSkill2", 0.52, 118 }, { "FlameUltimate", 0.74, 168 }, { "FlameUltimate", 0.90, 22 }, { "FrostUltimate", 0.58, 132 },
    }
    for _, row in rows do
        local pose = LockedSkillPose.sample(row[1], row[2], false, false)
        check(math.abs(pose.RightShoulder.pitch - row[3]) < 0.01, `{row[1]} at {row[2]} is {pose.RightShoulder.pitch}`)
    end
    for step = 0, 200 do
        local pitch = LockedSkillPose.sample("FlameUltimate", step / 200, false, false).RightShoulder.pitch
        check(pitch >= -0.01 and pitch <= 168.01, `Ashen Verdict swings to {pitch}`)
    end
end)

test("a skill pose eases in and out of the normal animation", function()
    for _, name in LockedSkillPose.names() do
        local _, first = LockedSkillPose.sample(name, 0.01, false, false)
        local _, last = LockedSkillPose.sample(name, 0.99, false, false)
        check(first < 0.04 and last < 0.02, `{name} starts with {first} and ends with {last}`)
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} animation tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Animation tests passed: {count}`)
