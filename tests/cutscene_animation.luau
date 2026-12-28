--!strict
-- Client-only procedural cutscene animation. Plain numbers, no Roblox instances.
-- Covers all six sequences, beat progression, skip/cancel rest, Reduced Motion, and table reuse.
local CutsceneMotion = require("../src/client/Effects/CutsceneMotion") :: any
local CutsceneAnimator = require("../src/client/Effects/CutsceneAnimator") :: any
local StalkerMotion = require("../src/client/Effects/StalkerMotion") :: any

local FRAME = 1 / 60
local IDS = { "SanctuaryKeeper", "Floor1Gate", "Cinderlock", "Glasscrown", "Riftmason", "Uncrowned" }
local JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftHip", "RightHip" }
local BODY_NUMBERS = { "rise", "drop", "head", "headYaw", "headRoll", "dim" }
local CAMERA_KEYS = { "dolly", "lift", "truck", "pitch", "yaw", "roll", "fov", "shake" }

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body :: any)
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

local function copyJoint(joint: any): any
    return { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
end

local function copyBody(body: any): any
    local copy: any = {}
    for _, name in JOINTS do
        copy[name] = copyJoint(body[name])
    end
    for _, key in BODY_NUMBERS do
        copy[key] = body[key]
    end
    return copy
end

local function copyCamera(camera: any): any
    local copy: any = {}
    for _, key in CAMERA_KEYS do
        copy[key] = camera[key]
    end
    return copy
end

local function copyFrame(frame: any): any
    return {
        sequence = frame.sequence,
        beat = frame.beat,
        age = frame.age,
        duration = frame.duration,
        playing = frame.playing,
        skipped = frame.skipped,
        complete = frame.complete,
        player = copyBody(frame.player),
        actor = copyBody(frame.actor),
        camera = copyCamera(frame.camera),
        prop = { gate = frame.prop.gate, lantern = frame.prop.lantern },
    }
end

local function play(id: string, reduced: boolean): (any, { any })
    local state = CutsceneMotion.new()
    check(CutsceneMotion.play(state, id), "play rejected " .. id)
    local frames: { any } = {}
    local duration = CutsceneMotion.duration(id)
    local steps = math.max(1, math.round(duration / FRAME))
    for _ = 1, steps do
        table.insert(frames, copyFrame(CutsceneMotion.step(state, FRAME, reduced)))
    end
    return state, frames
end

local function peakJoint(frames: { any }, who: string, joint: string, axis: string): number
    local most = 0
    for _, frame in frames do
        most = math.max(most, math.abs(frame[who][joint][axis]))
    end
    return most
end

local function peakBody(frames: { any }, who: string, key: string): number
    local most = 0
    for _, frame in frames do
        most = math.max(most, math.abs(frame[who][key]))
    end
    return most
end

local function peakCamera(frames: { any }, key: string): number
    local most = 0
    for _, frame in frames do
        most = math.max(most, math.abs(frame.camera[key]))
    end
    return most
end

local function signedPeakCamera(frames: { any }, key: string, sign: number): number
    local best = 0
    for _, frame in frames do
        local value = frame.camera[key] * sign
        best = math.max(best, value)
    end
    return best
end

local function beatsSeen(frames: { any }): { [string]: boolean }
    local seen: { [string]: boolean } = {}
    for _, frame in frames do
        if frame.playing then
            seen[frame.beat] = true
        end
    end
    return seen
end

local function bodyAtRest(body: any, label: string)
    for _, name in JOINTS do
        near(body[name].pitch, 0, 1e-9, label .. " " .. name .. " pitch")
        near(body[name].yaw, 0, 1e-9, label .. " " .. name .. " yaw")
        near(body[name].roll, 0, 1e-9, label .. " " .. name .. " roll")
    end
    for _, key in BODY_NUMBERS do
        near(body[key], 0, 1e-9, label .. " " .. key)
    end
end

local function cameraAtRest(camera: any, label: string)
    for _, key in CAMERA_KEYS do
        near(camera[key], 0, 1e-9, label .. " camera " .. key)
    end
end

local function frameAtRest(frame: any, label: string)
    check(frame.playing == false, label .. " still playing")
    bodyAtRest(frame.player, label .. " player")
    bodyAtRest(frame.actor, label .. " actor")
    cameraAtRest(frame.camera, label)
    near(frame.prop.gate, 0, 1e-9, label .. " gate")
    near(frame.prop.lantern, 0, 1e-9, label .. " lantern")
end

local function maxJump(frames: { any }): number
    local jump = 0
    for index = 2, #frames do
        local previous, current = frames[index - 1], frames[index]
        if previous.playing and current.playing then
            for _, who in { "player", "actor" } do
                for _, name in JOINTS do
                    for _, axis in { "pitch", "yaw", "roll" } do
                        jump = math.max(jump, math.abs(current[who][name][axis] - previous[who][name][axis]))
                    end
                end
                jump = math.max(jump, math.abs(current[who].rise - previous[who].rise) * 8)
                jump = math.max(jump, math.abs(current[who].headYaw - previous[who].headYaw))
            end
            for _, key in CAMERA_KEYS do
                jump = math.max(jump, math.abs(current.camera[key] - previous.camera[key]))
            end
        end
    end
    return jump
end

test("six canon sequences exist, stay short, and keep proposal copy", function()
    local ids = CutsceneMotion.ids()
    check(#ids == 6, "expected six sequences")
    for index, id in IDS do
        check(ids[index] == id, "sequence order drifted at " .. id)
        check(CutsceneMotion.isSequence(id), id .. " missing")
        local duration = CutsceneMotion.duration(id)
        check(duration > 1.5 and duration <= CutsceneMotion.MAX_SECONDS, id .. " duration " .. duration)
        local copy = CutsceneMotion.copy(id)
        check(copy ~= nil and copy.title ~= "" and copy.line ~= "", id .. " copy missing")
        check(#copy.line <= 48, id .. " intro line is longer than 48")
    end
    check(CutsceneMotion.copy("SanctuaryKeeper").speaker == "Keeper", "Keeper speaker")
    check(CutsceneMotion.copy("Cinderlock").title == "Cinderlock", "Cinderlock name")
    check(CutsceneMotion.copy("Glasscrown").title == "Glasscrown", "Glasscrown name")
    check(CutsceneMotion.copy("Riftmason").title == "Riftmason", "Riftmason name")
    check(CutsceneMotion.copy("Uncrowned").title == "The Uncrowned", "Uncrowned name")
    check(CutsceneMotion.copy("Floor1Gate").title == "Cinder Landing", "Floor 1 banner")
    check(not CutsceneMotion.isSequence("HollowSentinel"), "Floor 5 sentinel is not a major-boss intro")
    check(CutsceneMotion.play(CutsceneMotion.new(), "Nope") == false, "unknown sequence must fail")
end)

test("early sequences never carry an explicit false-summit reveal", function()
    for _, id in { "SanctuaryKeeper", "Floor1Gate", "Cinderlock", "Glasscrown", "Riftmason" } do
        local copy = CutsceneMotion.copy(id)
        local blob = string.lower(copy.title .. " " .. copy.line)
        check(string.find(blob, "lid", 1, true) == nil, id .. " mentions a lid")
        check(string.find(blob, "false summit", 1, true) == nil, id .. " names the false summit")
        check(string.find(blob, "true top", 1, true) == nil, id .. " names the true top")
        check(string.find(blob, "fifty", 1, true) == nil, id .. " mentions fifty floors")
        check(string.find(blob, "50 floors", 1, true) == nil, id .. " mentions 50 floors")
    end
    local summit = string.lower(CutsceneMotion.copy("Uncrowned").line)
    check(string.find(summit, "lid", 1, true) ~= nil, "Floor 100 may point at the lid")
end)

test("each sequence advances through its named beats and then rests", function()
    local expected: { [string]: { string } } = {
        SanctuaryKeeper = { "Rest", "Raise", "Gesture", "Steady" },
        Floor1Gate = { "Gate", "Plant", "Rise", "Snap" },
        Cinderlock = { "Presence", "Stomp", "LockBreak", "Sweep" },
        Glasscrown = { "Poise", "CrownTilt", "Rise", "Hold" },
        Riftmason = { "Stance", "Spread", "Dutch", "Hold" },
        Uncrowned = { "Silence", "Descent", "Raise", "Summit" },
    }
    for _, id in IDS do
        local listed = CutsceneMotion.beats(id)
        check(#listed == #expected[id], id .. " beat count")
        for index, name in expected[id] do
            check(listed[index] == name, `{id} beat {index} expected {name}, got {listed[index]}`)
        end
        local state, frames = play(id, false)
        local seen = beatsSeen(frames)
        for _, name in expected[id] do
            check(seen[name] == true, id .. " never showed beat " .. name)
        end
        check(state.phase == "Complete", id .. " did not complete")
        check(frames[#frames].complete == true, id .. " last frame not complete")
        frameAtRest(frames[#frames], id .. " complete")
        check(maxJump(frames) <= 14, id .. " jumped " .. maxJump(frames))
    end
end)

test("Sanctuary Keeper raises the lantern, gestures to the gate, and the player turns then steadies", function()
    local _, frames = play("SanctuaryKeeper", false)
    check(peakJoint(frames, "actor", "RightShoulder", "pitch") > 70, "Keeper lantern arm never rose")
    check(peakBody(frames, "actor", "rise") < 0.2, "Keeper should stay planted")
    local lanternPeak = 0
    local gestureYaw = 0
    local playerTurn = 0
    local steadyHip = 0
    for _, frame in frames do
        lanternPeak = math.max(lanternPeak, frame.prop.lantern)
        if frame.beat == "Gesture" then
            gestureYaw = math.max(gestureYaw, math.abs(frame.actor.LeftShoulder.yaw))
            playerTurn = math.max(playerTurn, math.abs(frame.player.Root.yaw))
        end
        if frame.beat == "Steady" then
            steadyHip = math.max(steadyHip, math.abs(frame.player.LeftHip.pitch))
        end
    end
    check(lanternPeak > 0.8, "lantern never lit as a raise cue")
    check(gestureYaw > 20, "Keeper never gestured toward the gate")
    check(playerTurn > 20, "player never turned toward the gate")
    check(steadyHip > 6, "player never planted to steady")
end)

test("Floor 1 opens the gate, plants the player, and reveals the Stalker with StalkerMotion rise proportions", function()
    local riseState = StalkerMotion.new(1)
    local buried = StalkerMotion.step(riseState, { deltaTime = 0, speed = 0, pose = "Idle", age = 0, reduced = false })
    near(buried.rise, -CutsceneMotion.STALKER_RISE_DEPTH, 1e-6, "StalkerMotion rise depth drifted")
    near(CutsceneMotion.STALKER_RISE_PITCH, 25, 0, "cutscene rise pitch must match StalkerMotion")

    local _, frames = play("Floor1Gate", false)
    local gateOpen = 0
    local buriedRise = 0
    local buriedHead = 0
    local plantShoulder = 0
    local snapYaw = 0
    for _, frame in frames do
        gateOpen = math.max(gateOpen, frame.prop.gate)
        if frame.beat == "Gate" or frame.beat == "Rise" then
            buriedRise = math.min(buriedRise, frame.actor.rise)
            buriedHead = math.min(buriedHead, frame.actor.head)
        end
        if frame.beat == "Plant" then
            plantShoulder = math.max(plantShoulder, frame.player.LeftShoulder.pitch)
        end
        if frame.beat == "Snap" then
            snapYaw = math.max(snapYaw, math.abs(frame.actor.headYaw))
        end
    end
    check(gateOpen > 0.95, "gate never opened")
    near(buriedRise, -CutsceneMotion.STALKER_RISE_DEPTH, 0.05, "Stalker silhouette rise depth")
    near(buriedHead, -CutsceneMotion.STALKER_RISE_PITCH, 0.2, "Stalker silhouette buried pitch")
    check(plantShoulder > 18, "player never took a combat-ready plant")
    check(snapYaw > 24, "Stalker head never snapped into the reveal")
    check(frames[#frames].actor.dim == 0, "complete frame left the Stalker dimmed")
end)

test("boss intros stay distinct: Cinderlock stomp, Glasscrown levitation, Riftmason dutch, Uncrowned summit", function()
    local _, cinder = play("Cinderlock", false)
    local _, glass = play("Glasscrown", false)
    local _, rift = play("Riftmason", false)
    local _, crown = play("Uncrowned", false)

    check(peakBody(cinder, "actor", "drop") > 0.6, "Cinderlock never stomped")
    check(signedPeakCamera(cinder, "lift", -1) > 1.4, "Cinderlock camera never dropped to a low angle")
    check(peakCamera(cinder, "shake") > 0.3, "Cinderlock stomp never shook the camera")
    check(peakJoint(cinder, "actor", "LeftShoulder", "yaw") > 30, "Cinderlock never broke the lock pose")

    check(peakBody(glass, "actor", "rise") > 1.8, "Glasscrown never levitated")
    check(peakJoint(glass, "actor", "Neck", "roll") > 10, "Glasscrown crown never tilted")
    check(peakCamera(glass, "lift") > 2.0, "Glasscrown camera never rose")
    check(peakBody(glass, "actor", "drop") < 0.2, "Glasscrown should not stomp")

    check(peakCamera(rift, "roll") > 10, "Riftmason never canted the camera")
    check(peakJoint(rift, "actor", "LeftShoulder", "yaw") > 60, "Riftmason left arm never spread")
    check(peakJoint(rift, "actor", "RightShoulder", "yaw") > 60, "Riftmason right arm never spread")
    check(peakBody(rift, "actor", "rise") < 1.0, "Riftmason should not levitate like Glasscrown")

    check(peakBody(crown, "actor", "rise") > 2.2, "The Uncrowned never started from a high descent")
    check(peakJoint(crown, "actor", "RightShoulder", "pitch") > 100, "The Uncrowned never raised blade or hand")
    check(peakCamera(crown, "lift") > 2.2, "summit framing never lifted")
    check(peakCamera(crown, "pitch") > 16, "summit framing never looked up")
    check(peakCamera(crown, "shake") < 0.05, "The Uncrowned reveal should stay silent, without shake")
end)

test("skip and cancel restore a clean rest from every sequence", function()
    for _, id in IDS do
        local skipped = CutsceneMotion.new()
        CutsceneMotion.play(skipped, id)
        for _ = 1, 20 do
            CutsceneMotion.step(skipped, FRAME, false)
        end
        check(skipped.phase == "Playing", id .. " ended before skip")
        CutsceneMotion.skip(skipped)
        local afterSkip = CutsceneMotion.step(skipped, FRAME, false)
        check(skipped.phase == "Skipped", id .. " skip phase")
        check(afterSkip.skipped == true, id .. " skip flag")
        frameAtRest(afterSkip, id .. " skip")

        local cancelled = CutsceneMotion.new()
        CutsceneMotion.play(cancelled, id)
        CutsceneMotion.step(cancelled, 0.4, false)
        CutsceneMotion.cancel(cancelled)
        check(cancelled.phase == "Idle", id .. " cancel should idle")
        frameAtRest(cancelled.frame, id .. " cancel")

        CutsceneMotion.play(cancelled, id)
        CutsceneMotion.step(cancelled, 0.2, false)
        check(cancelled.phase == "Playing", id .. " could not replay after cancel")
    end
end)

test("Reduced Motion halves joint and camera angles, cuts shake and roll, and keeps beats readable", function()
    for _, id in IDS do
        local _, full = play(id, false)
        local _, quiet = play(id, true)
        local fullShoulder = math.max(
            peakJoint(full, "actor", "RightShoulder", "pitch"),
            peakJoint(full, "player", "RightShoulder", "pitch"),
            peakJoint(full, "actor", "LeftShoulder", "yaw")
        )
        local quietShoulder = math.max(
            peakJoint(quiet, "actor", "RightShoulder", "pitch"),
            peakJoint(quiet, "player", "RightShoulder", "pitch"),
            peakJoint(quiet, "actor", "LeftShoulder", "yaw")
        )
        check(fullShoulder > 8, id .. " full pose too small to judge reduced motion")
        check(quietShoulder > 3, id .. " reduced pose lost the beat")
        near(quietShoulder, fullShoulder * 0.5, 1.5, id .. " reduced joint scale")

        local fullCam = math.max(peakCamera(full, "pitch"), peakCamera(full, "yaw"), peakCamera(full, "lift"), peakCamera(full, "dolly"))
        local quietCam = math.max(peakCamera(quiet, "pitch"), peakCamera(quiet, "yaw"), peakCamera(quiet, "lift"), peakCamera(quiet, "dolly"))
        check(quietCam > 0.2, id .. " reduced camera lost framing")
        near(quietCam, fullCam * 0.5, 0.35, id .. " reduced camera scale")
        near(peakCamera(quiet, "shake"), 0, 1e-9, id .. " reduced shake")
        near(peakCamera(quiet, "roll"), 0, 1e-9, id .. " reduced roll")

        local seen = beatsSeen(quiet)
        for _, name in CutsceneMotion.beats(id) do
            check(seen[name] == true, id .. " reduced motion skipped beat " .. name)
        end
    end
end)

test("pose, camera, and body tables are reused every frame", function()
    local state = CutsceneMotion.new()
    CutsceneMotion.play(state, "Glasscrown")
    local first = CutsceneMotion.step(state, FRAME, false)
    local player, actor, camera, prop = first.player, first.actor, first.camera, first.prop
    local waist = first.player.Waist
    local second = CutsceneMotion.step(state, FRAME, false)
    check(first == second, "step must return the same frame table")
    check(second.player == player, "player body table must be reused")
    check(second.actor == actor, "actor body table must be reused")
    check(second.camera == camera, "camera table must be reused")
    check(second.prop == prop, "prop table must be reused")
    check(second.player.Waist == waist, "joint tables must be reused")
    CutsceneMotion.skip(state)
    local rested = CutsceneMotion.step(state, FRAME, false)
    check(rested == first, "skip still writes into the reused frame")
    check(rested.player.Waist == waist, "skip must not allocate a new joint")
    local other = CutsceneMotion.new()
    check(other.frame ~= state.frame, "a new state has its own frame")
end)

test("the presenter restores mock joints and camera on skip, cancel, and completion", function()
    local function mocks(): any
        local function blank(): any
            return { pitch = 1, yaw = 2, roll = 3 }
        end
        return {
            playerJoints = {
                Root = blank(),
                Waist = blank(),
                Neck = blank(),
                LeftShoulder = blank(),
                RightShoulder = blank(),
                LeftHip = blank(),
                RightHip = blank(),
            },
            actorJoints = {
                Root = blank(),
                Waist = blank(),
                Neck = blank(),
                LeftShoulder = blank(),
                RightShoulder = blank(),
                Head = blank(),
            },
            actorWelds = {
                Head = blank(),
                LeftArm = blank(),
                RightArm = blank(),
            },
            cameraState = blank(),
            reduced = false,
        }
    end

    local handle = CutsceneAnimator.new()
    local bind = mocks()
    check(handle.play("SanctuaryKeeper", bind), "presenter rejected Keeper intro")
    check(handle.isPlaying(), "presenter not playing")
    check(math.abs(bind.actorJoints.RightShoulder.pitch) > 10, "presenter never posed the Keeper lantern arm")
    handle.skip()
    check(handle.inspect().restored, "skip did not restore")
    near(bind.playerJoints.Waist.pitch, 1, 0, "player waist leftover after skip")
    near(bind.actorJoints.RightShoulder.pitch, 1, 0, "Keeper arm leftover after skip")
    near(bind.cameraState.pitch, 1, 0, "camera leftover after skip")
    near(bind.actorWelds.Head.yaw, 2, 0, "weld leftover after skip")

    bind = mocks()
    handle.play("Floor1Gate", bind)
    handle.step(0.5, false)
    handle.cancel()
    check(handle.inspect().restored, "cancel did not restore")
    near(bind.playerJoints.LeftShoulder.pitch, 1, 0, "player leftover after cancel")

    bind = mocks()
    handle.play("Cinderlock", bind)
    local guard = 0
    while handle.isPlaying() and guard < 400 do
        handle.step(FRAME, false)
        guard += 1
    end
    check(not handle.isPlaying(), "Cinderlock presenter never finished")
    check(handle.inspect().complete, "completion flag missing")
    check(handle.inspect().restored, "completion did not restore")
    near(bind.cameraState.roll, 3, 0, "camera leftover after completion")

    bind = mocks()
    bind.reduced = true
    handle.play("Riftmason", bind)
    handle.step(1.6, true)
    check(handle.inspect().reduced, "presenter ignored Reduced Motion")
    near(bind.cameraState.roll, 0, 1e-9, "reduced presenter still applied dutch roll")
    handle.skip()
    near(bind.cameraState.roll, 3, 0, "reduced skip leftover")
    near(bind.cameraState.pitch, 1, 0, "reduced skip leftover pitch")
end)

if #failures > 0 then
    error(`Cutscene animation tests failed: {#failures}/{count}\n` .. table.concat(failures, "\n"))
end
print(`Cutscene animation tests passed: {count}`)
