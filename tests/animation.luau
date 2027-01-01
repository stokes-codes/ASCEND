--!strict
-- How the player's body moves on the player's own screen. Angles in degrees, distances in studs, no Roblox instances.
-- The server's poses, tells and timing stay in charge: these tests fail when an animation would hide or bend one.
local PlayerMotion = require("../src/client/Effects/PlayerMotion") :: any
local CombatPose = require("../src/client/Effects/CombatPose") :: any
local LockedSkillPose = require("../src/client/Effects/LockedSkillPose") :: any
local PowerFlourish = require("../src/client/Effects/PowerFlourish") :: any
local DefeatMotion = require("../src/client/Effects/DefeatMotion") :: any
local FinishMotion = require("../src/client/Effects/FinishMotion") :: any
local PlayerClips = require("../src/client/Effects/PlayerClips") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local CombatTiming = require("../src/client/Combat/Timing") :: any
local Config = require("../src/shared/Config") :: any

local FRAME = 1 / 60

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

-- Whole-body moves: the stagger of a defeat, the legs of a floor clear and the win that ends a run.
local FALLS = { "Back", "Front", "Left", "Right" }

local function limits(pose: any, label: string)
    for _, side in { "Left", "Right" } do
        check(pose[side .. "Knee"].pitch <= 0.01, `{label}: {side} knee bends forward {pose[side .. "Knee"].pitch}`)
        check(pose[side .. "Knee"].pitch >= -135, `{label}: {side} knee folds too far`)
        check(pose[side .. "Elbow"].pitch >= -0.01, `{label}: {side} elbow bends backward {pose[side .. "Elbow"].pitch}`)
    end
end

local function copyBody(pose: any): any
    local copy: { [string]: any } = {}
    for name, joint in pose do
        copy[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
    end
    return copy
end

local function bodyDistance(a: any, b: any): number
    local total = 0
    for name, joint in a do
        for _, axis in PLAYER_AXES do
            total += math.abs(joint[axis] - b[name][axis])
        end
    end
    return total
end

-- How deep the lowest foot or knee is under the hip, in parts of the hip height. Worked out here on its own.
local function lowest(pose: any): number
    local deepest = 0
    for _, side in { "Left", "Right" } do
        local thigh = math.rad(pose.Root.pitch + pose[side .. "Hip"].pitch)
        local shin = thigh + math.rad(pose[side .. "Knee"].pitch)
        local knee = 0.42 * math.cos(thigh)
        deepest = math.max(deepest, knee + 0.08, knee + 0.42 * math.cos(shin) + 0.16)
    end
    return deepest
end

test("every whole-body move bends like a body, stays on the floor and never snaps", function()
    for _, name in { "Back", "Front", "Left", "Right", "Victory", "Calm" } do
        local pose, previous = PlayerClips.new(), nil
        local seconds = PlayerClips.seconds(name)
        for frame = 0, math.ceil(seconds / FRAME) + 5 do
            local drop = PlayerClips.sample(pose, name, frame * FRAME)
            limits(pose, `{name} at {frame * FRAME}`)
            near(lowest(pose) + drop, 1, 1e-6, `{name} at {frame * FRAME} leaves the floor`)
            if frame == 0 then
                check(bodyDistance(pose, PlayerClips.new()) < 1e-6, `{name} starts from the normal pose`)
            end
            if previous then
                for joint, now in pose do
                    for _, axis in PLAYER_AXES do
                        local step = math.abs(now[axis] - previous[joint][axis])
                        -- A killing blow may be sharp. A celebration may not.
                        check(step <= (if name == "Victory" or name == "Calm" then 14 else 34), `{name} {joint} {axis} jumps {step}`)
                    end
                end
            end
            previous = copyBody(pose)
        end
    end
end)

test("a foot lies flat under a standing leg and its toes point back under a kneeling one", function()
    local pose = PlayerClips.new()
    pose.RightHip.pitch, pose.RightKnee.pitch = 20, -40
    PlayerClips.plant(pose)
    near(pose.RightAnkle.pitch, 20, 1e-6, "the sole stays level")
    pose.RightHip.pitch, pose.RightKnee.pitch = 0, -92
    PlayerClips.plant(pose)
    check(pose.RightAnkle.pitch < -30, `the toes point into the floor: {pose.RightAnkle.pitch}`)
end)

test("the four ways to fall look different and follow the blow", function()
    local mid: { [string]: any }, last: { [string]: any } = {}, {}
    for _, name in FALLS do
        local pose = PlayerClips.new()
        PlayerClips.sample(pose, name, DefeatMotion.STAGGER * 0.35)
        mid[name] = copyBody(pose)
        local drop = PlayerClips.sample(pose, name, DefeatMotion.STAGGER)
        last[name] = copyBody(pose)
        check(drop > 0.2, `{name} does not give way at the knees: {drop}`)
        near(PlayerClips.seconds(name), DefeatMotion.STAGGER, 1e-9, `{name} fills the stagger`)
    end
    for i, a in FALLS do
        for j = i + 1, #FALLS do
            local b = FALLS[j]
            check(bodyDistance(mid[a], mid[b]) > 120, `{a} and {b} look alike in the middle`)
            check(bodyDistance(last[a], last[b]) > 90, `{a} and {b} look alike at the end`)
        end
    end
    check(last.Back.Waist.pitch > 10 and last.Front.Waist.pitch < -10, "a blow from the front bends back, one from behind bends forward")
    check(mid.Right.Waist.roll < -10 and mid.Left.Waist.roll > 10, "a blow from the side tips the body away from it")

    -- Looking along -Z. The first two numbers are where the blow pushes the body.
    check(PlayerClips.fall(0, 1, 0, -1) == "Back", "pushed backwards")
    check(PlayerClips.fall(0, -1, 0, -1) == "Front", "pushed forwards")
    check(PlayerClips.fall(1, 0, 0, -1) == "Right", "pushed to the right")
    check(PlayerClips.fall(-1, 0, 0, -1) == "Left", "pushed to the left")
    check(PlayerClips.fall(0, 1, 1, 0) == "Right", "the side counts from where the body looks")
    check(PlayerClips.fall(0, 0, 0, -1) == "Back", "an unknown blow falls backwards")
end)

-- Joshua, 2026-12-29: "Make the final death animation look like the final kill animation".
test("a defeat is timed like the final kill: held, a stagger in slow motion, then limp at full speed", function()
    local order: { string }, limpAt, before = {}, 0, -1
    for frame = 0, math.ceil(TowerTuning.defeatDelay / FRAME) do
        local age = frame * FRAME
        local stage, clock = DefeatMotion.fall(age, false)
        if order[#order] ~= stage then
            table.insert(order, stage)
            limpAt = if stage == "Limp" then age else limpAt
        end
        near(clock, FinishMotion.sample(age, false).clock, 1e-9, "one clock for the light and the body")
        check(clock >= before, "time runs back")
        before = clock
    end
    check(table.concat(order, " ") == "Hold Stagger Limp", table.concat(order, " "))
    check(limpAt > FinishMotion.SLOW, `limp in the middle of the slow motion, at {limpAt}`)
    check(FinishMotion.sample(limpAt, false).speed == 1, "the limp body falls at its own speed")
    check(TowerTuning.defeatDelay - limpAt >= 0.9, `only {TowerTuning.defeatDelay - limpAt} s to land`)
    check(DefeatMotion.STAGGER >= 0.3 and DefeatMotion.STAGGER <= 0.5, `staggers for {DefeatMotion.STAGGER}`)
    local last = math.huge
    for frame = 0, math.ceil(DefeatMotion.STAGGER / FRAME) do
        local slide = DefeatMotion.slide(frame * FRAME)
        check(slide <= last and slide > 0 and slide <= 1, "the stagger only slows down")
        last = slide
    end
end)

test("the win that ends a run kneels, rises, lifts a fist and stands, before the way home", function()
    local pose = PlayerClips.new()
    local deepest, deepestAt, highest, highestAt, drop = 0, 0, 0, 0, 0
    local seconds = PlayerClips.seconds("Victory")
    for frame = 0, math.ceil(seconds / FRAME) do
        local age = frame * FRAME
        drop = PlayerClips.sample(pose, "Victory", age)
        if drop > deepest then
            deepest, deepestAt = drop, age
        end
        if pose.RightShoulder.pitch > highest then
            highest, highestAt = pose.RightShoulder.pitch, age
        end
    end
    check(deepest > 0.38, `only sinks {deepest}`)
    -- The win starts frozen with the final kill and runs on its clock.
    local slow = FinishMotion.sample(FinishMotion.SLOW, false).clock
    check(deepestAt > slow, "the kneel comes after the slow motion of the final kill")
    check(highest > 150, `the fist only reaches {highest}`)
    check(highestAt > deepestAt + 0.8, "the fist comes after the kneel")
    check(drop < 0.04, `ends {drop} too low`)
    check(seconds <= TowerTuning.victoryDelay - 1, `lasts {seconds}`)
    check(pose.RightShoulder.pitch < 60, "the arm comes down again")

    local calm = PlayerClips.new()
    for frame = 0, 120 do
        check(PlayerClips.sample(calm, "Calm", frame * FRAME) < 0.06, "reduced motion does not kneel")
        check(calm.RightShoulder.pitch < 60, "reduced motion does not throw the arm up")
    end
end)

local function winSnapshot(floor: number, phase: string, goesHome: boolean): any
    return { version = 1, runId = "run-win", floor = floor, phase = phase, returnsAt = if goesHome then 100 else nil, enemies = {} }
end

local function won(floor: number, goesHome: boolean): any
    local state = PlayerMotion.new()
    PlayerMotion.watchRun(state, winSnapshot(floor, "Combat", false))
    PlayerMotion.watchRun(state, winSnapshot(floor, "Cleared", goesHome))
    return state
end

-- Plays `seconds` and returns the last limbs and drop, copied.
local function live(state: any, seconds: number, input: any): (any, number)
    local limbs, drop = nil, 0
    for _ = 1, math.round(seconds / FRAME) do
        local full = { deltaTime = FRAME, forward = 0, side = 0, fighting = false, reduced = false }
        for key, value in input do
            (full :: any)[key] = value
        end
        local _
        _, limbs, drop = PlayerMotion.step(state, full)
    end
    return if limbs then copyBody(limbs) else nil, drop
end

test("the opening begins on both knees, gets up like a body and ends on its feet", function()
    local pose, previous = PlayerClips.new(), nil
    local seconds = PlayerClips.seconds("Arise")
    local before = 1
    for frame = 0, math.ceil(seconds / FRAME) + 5 do
        local age = frame * FRAME
        local drop = PlayerClips.sample(pose, "Arise", age)
        limits(pose, `Arise at {age}`)
        near(lowest(pose) + drop, 1, 1e-6, `Arise at {age} leaves the floor`)
        if frame == 0 then
            check(drop > 0.35 and pose.LeftKnee.pitch < -80 and pose.RightKnee.pitch < -80, "starts on both knees")
            check(pose.Neck.pitch < -15, "the head hangs")
        end
        if previous then
            for joint, now in pose do
                for _, axis in PLAYER_AXES do
                    local step = math.abs(now[axis] - previous[joint][axis])
                    check(step <= 8, `Arise {joint} {axis} jumps {step}`)
                end
            end
            check(drop - before < 0.02, `sinks again at {age}`)
        end
        previous, before = copyBody(pose), drop
    end
    check(before < 0.04, `ends {before} too low`)
end)

test("the opening pose only starts on a living body at home, and fades when it is told to stop", function()
    local state = PlayerMotion.new()
    check(PlayerMotion.arise(state), "starts at home")
    local limbs, drop = live(state, FRAME * 2, {})
    check(limbs ~= nil and drop > 0.35, "is on its knees at once")
    PlayerMotion.settle(state)
    local _, partly = live(state, 0.1, {})
    check(partly > 0.02 and partly < 0.35, `does not snap up, {partly}`)
    limbs = live(state, 0.5, {})
    check(limbs == nil and PlayerMotion.cueKind(state) == "None", "lets go")

    local fighting = PlayerMotion.new()
    PlayerMotion.watchRun(fighting, winSnapshot(1, "Combat", false))
    check(not PlayerMotion.arise(fighting), "not in a fight")
    local dead = PlayerMotion.new()
    PlayerMotion.noteDead(dead, true)
    check(not PlayerMotion.arise(dead), "not on a dead body")

    local calm = PlayerMotion.new()
    PlayerMotion.arise(calm)
    local _, low = live(calm, 0.5, { reduced = true })
    check(low < 0.06, "reduced motion stands")
    -- Stopping something else does nothing.
    local win = won(5, true)
    PlayerMotion.settle(win)
    live(win, 0.5, {})
    check(PlayerMotion.cueKind(win) == "Victory", "a win is left alone")
end)

test("only the win that ends a run uses the long move, and a floor clear now uses the legs", function()
    check(PlayerMotion.cueKind(won(5, true)) == "Victory", "the last floor plays the long win")
    check(PlayerMotion.cueKind(won(1, true)) == "Victory", "so does Floor 1 while it is the last floor")
    check(PlayerMotion.cueKind(won(3, false)) == "Floor", "a floor with a gate keeps the short one")
    check(PlayerMotion.cueKind(won(25, true)) == "Checkpoint", "a checkpoint keeps its own")

    local limbs, drop = live(won(3, false), PlayerMotion.FLOOR_BRACE, {})
    check(limbs ~= nil and limbs.LeftKnee.pitch < -25, "the knees take the weight in the brace")
    check(drop > 0.04, `the body sinks only {drop}`)
    limbs, drop = live(won(3, false), PlayerMotion.FLOOR_BRACE + PlayerMotion.FLOOR_SURGE, {})
    check(limbs.LeftKnee.pitch > -14 and drop < 0.05, "the legs drive up in the surge")
    local kneel, low = live(won(5, true), 0.9, {})
    check(low > 0.35 and kneel.RightKnee.pitch < -60, "the long win kneels")
    local _, calm = live(won(5, true), 0.9, { reduced = true })
    check(calm < 0.06, "reduced motion stays on its feet")
end)

test("walking or jumping lets go of a win smoothly, and it does not come back", function()
    for _, input in { { forward = 1 }, { side = -1 }, { airborne = true } } do
        local state = won(5, true)
        local _, before = live(state, 0.9, {})
        local previous = before
        for _ = 1, 30 do
            local _, now = live(state, FRAME, input)
            check(math.abs(now - previous) < 0.08, `jumps from {previous} to {now}`)
            previous = now
        end
        check(PlayerMotion.cueKind(state) == "None", "still posing half a second later")
        local limbs = live(state, 0.5, {})
        check(limbs == nil, "the pose came back after walking")
    end
end)

test("a player who is still running at the last blow poses when they stop, but not much later", function()
    local state = won(5, true)
    local _, running = live(state, 1, { forward = 1 })
    check(running < 0.03, `kneels while running: {running}`)
    local _, stopped = live(state, 0.9, {})
    check(stopped > 0.35, "the win plays after a short run")

    local late = won(5, true)
    live(late, PlayerMotion.WAIT_SECONDS + 0.2, { forward = 1 })
    check(PlayerMotion.cueKind(late) == "None", "the win waits forever")
end)

test("death and a new fight drop the limbs of a win at once", function()
    local state = won(5, true)
    live(state, 0.9, {})
    local limbs = live(state, FRAME, { dead = true })
    check(limbs == nil, "a dead body keeps kneeling")
    local again = won(3, false)
    live(again, 0.3, {})
    PlayerMotion.watchRun(again, winSnapshot(4, "Combat", false))
    check(live(again, FRAME, { fighting = true }) == nil, "the next fight starts in a win pose")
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

-- Joshua, 2026-12-29: "i still dont like the final kill frame". It cut away to a drawing. Now the fight itself stays on screen.
test("the kill that clears the floor freezes, runs slowly and comes back to full speed", function()
    check(FinishMotion.HOLD >= 4 / 30 - 0.02 and FinishMotion.HOLD <= 0.2, `holds for {FinishMotion.HOLD}`)
    check(FinishMotion.SECONDS >= 1 and FinishMotion.SECONDS <= 1.6, `lasts {FinishMotion.SECONDS}`)
    check(FinishMotion.SECONDS < TowerTuning.victoryDelay - 3, "over long before the way home")
    local clock, last = 0, FinishMotion.sample(0, false)
    check(last.speed == 0 and last.clock == 0, "starts frozen")
    for frame = 1, math.ceil(FinishMotion.SECONDS / FRAME) do
        local now = FinishMotion.sample(frame * FRAME, false)
        check(now.speed >= last.speed - 1e-9 and now.speed <= 1, "it only gets faster")
        clock += (now.speed + last.speed) / 2 * FRAME
        near(now.clock, clock, 0.02, "the clock of the pieces follows the speed")
        last = now
    end
    check(last.speed == 1, "ends at full speed")
    local middle = FinishMotion.sample((FinishMotion.HOLD + FinishMotion.SLOW) / 2, false)
    check(middle.speed > 0.05 and middle.speed < 0.35, `slow motion at {middle.speed}`)
end)

test("the world goes dark at once and comes back gently, and nothing is left at the end", function()
    local last = FinishMotion.sample(0, false)
    for frame = 1, math.ceil(FinishMotion.SECONDS / FRAME) do
        local age = frame * FRAME
        local now = FinishMotion.sample(age, false)
        check(last.dark - now.dark < 0.12, `the light jumps at {age}`)
        -- In like a punch, out gently.
        check(now.zoom - last.zoom < 0.2 and last.zoom - now.zoom < 0.06, `the view jumps at {age}`)
        last = now
    end
    check(FinishMotion.sample(FinishMotion.HOLD, false).dark == 1, "dark while it holds")
    check(FinishMotion.sample(FinishMotion.SLOW, false).dark == 1, "and through the slow motion")
    for _, age in { FinishMotion.SECONDS, 60 } do
        local over = FinishMotion.sample(age, false)
        check(over.dark == 0 and over.zoom == 0 and over.slash == 0 and over.speed == 1, `something is left after {age}`)
    end
end)

test("one slash crosses the screen while everything holds, and is gone before the color returns", function()
    check(FinishMotion.sample(0, false).reach < 0.5, "it has to grow to be seen moving")
    local held = FinishMotion.sample(FinishMotion.HOLD, false)
    check(held.reach == 1 and held.slash > 0.9, "all the way across at the end of the hold")
    local seen, flashes = false, 0
    for frame = 0, 120 do
        local isBright = FinishMotion.sample(frame * FRAME, false).slash > 0.5
        if isBright and not seen then
            flashes += 1
        end
        seen = isBright
    end
    check(flashes == 1, `{flashes} flashes`)
    check(FinishMotion.sample(FinishMotion.SLOW, false).slash == 0, "gone before the color returns")
end)

test("the halves of the enemy part along the slash, fall and fade", function()
    local up, down = FinishMotion.piece(0.3, 1), FinishMotion.piece(0.3, -1)
    check(up.across > 0.5 and down.across < -0.5, "to their own sides of the slash")
    check(FinishMotion.piece(0, 1).across == 0 and FinishMotion.piece(0, 1).fade == 0, "whole until the slash is through")
    check(FinishMotion.piece(0.6, 1).fall > FinishMotion.piece(0.3, 1).fall, "faster and faster down")
    local finish = FinishMotion.sample(FinishMotion.SECONDS, false).clock
    check(FinishMotion.piece(finish, 1).fade == 1, "gone at the end")
    local slow = FinishMotion.sample(FinishMotion.SLOW, false).clock
    check(FinishMotion.piece(slow, 1).fade < 0.2, "still there in the slow motion")
    check(FinishMotion.piece(slow, 1).across > 1.4, "and visibly apart")
    -- Roblox stops drawing the glow of a part that turns see-through, so it has to be gone by then.
    for step = 0, 100 do
        local now = FinishMotion.piece(finish * step / 100, 1)
        check(now.fade == 0 or now.glow == 0, "the glow is cut off")
    end
    check(FinishMotion.piece(slow, 1).glow > 0.6 and FinishMotion.piece(0, 1).glow == 1, "glows through the slow motion")
    local early = FinishMotion.sample(0.3, false).clock
    check(FinishMotion.piece(early, 1).across > 0.7, "already apart while the slash is still there")
end)

test("with reduced motion the final kill only dims the light softly", function()
    local last = FinishMotion.sample(0, true)
    check(last.dark == 0, "starts from the normal light")
    local most = 0
    for frame = 1, math.ceil(FinishMotion.SECONDS / FRAME) do
        local now = FinishMotion.sample(frame * FRAME, true)
        check(math.abs(now.dark - last.dark) < 0.08, "no jump in the light")
        check(now.speed == 1 and now.zoom == 0 and now.slash == 0, "no slow motion, zoom or slash")
        most = math.max(most, now.dark)
        last = now
    end
    check(most > 0.2 and most <= 0.6, `dims to {most}`)
    check(last.dark == 0, "and is over")
end)

test("reduced motion holds the hit and has no stagger", function()
    for frame = 0, 60 do
        local stage = DefeatMotion.fall(frame * FRAME, true)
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

test("new player tables stay reused through the polish beats", function()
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

test("the power of a Limitless run surges in the arena and leaves no trace in the lobby", function()
    local motion, flourish = PlayerMotion.new(), PowerFlourish.new()
    local function see(power: string?, isQuiet: boolean): (boolean, string)
        PlayerMotion.watchState(motion, stateSnapshot(100, { powerId = power }), isQuiet)
        PowerFlourish.watchState(flourish, { health = 100, powerId = power, isStunned = false, activeStatuses = {} }, isQuiet)
        local isAttuning, kind = motion.attunePower ~= nil and motion.attuneAge ~= nil, PowerFlourish.kindOf(flourish)
        playFlourish(flourish, PowerFlourish.SURGE_SECONDS + 0.3, {})
        return isAttuning, kind
    end
    see("Flame", true)
    for _, pick in { "Lightning", "Flame" } do
        see(nil, false)
        local _, kind = see(pick, false)
        check(kind == pick .. "Surge", `{pick} in the arena shows {kind}`)
        local attunes, after = see("Flame", true)
        check(not attunes and after == "None", `back in the lobby after {pick}: {attunes} {after}`)
    end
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
