--!strict
-- Thin client presenter for CutsceneMotion. UI, flow owners, or a Studio preview harness call play/skip.
-- Nothing here auto-plays, binds remotes, or registers in Bootstrap.
-- Player joints use Motor6D.Transform. Stalker and other welded actors use Weld.C1.
-- Camera framing is an optional additive offset. Skip, cancel, or completion restore every saved value at once.
-- Roblox constructors no-op when Instance/CFrame/game are missing so CLI tests can require this module.

local CutsceneMotion = require("./CutsceneMotion")

local PLAYER_JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftHip", "RightHip" }
local STALKER_LIMBS = { "Torso", "Chest", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

export type MockJoint = { pitch: number, yaw: number, roll: number }
export type Bindings = {
    player: any?,
    actor: any?,
    camera: any?,
    playerJoints: { [string]: MockJoint }?,
    actorJoints: { [string]: MockJoint }?,
    actorWelds: { [string]: MockJoint }?,
    cameraState: MockJoint?,
    reduced: boolean?,
}

export type Inspect = {
    playing: boolean,
    sequence: string,
    beat: string,
    skipped: boolean,
    complete: boolean,
    restored: boolean,
    reduced: boolean,
    cameraBound: boolean,
}

type SavedMotor = { motor: any, transform: any }
type SavedWeld = { weld: any, c1: any }
type SavedCamera = { camera: any, cframe: any, fov: number, cameraType: any }
type Handle = {
    play: (sequenceId: string, bindings: Bindings?) -> boolean,
    skip: () -> (),
    cancel: () -> (),
    step: (deltaTime: number, reduced: boolean?) -> CutsceneMotion.Frame,
    restore: () -> (),
    isPlaying: () -> boolean,
    inspect: () -> Inspect,
    frame: () -> CutsceneMotion.Frame,
}

local function tryService(name: string): any
    local ok, service = pcall(function()
        return game:GetService(name)
    end)
    if ok then
        return service
    end
    return nil
end

local function hasCFrame(): boolean
    local ok = pcall(function()
        return CFrame.identity
    end)
    return ok
end

local function reducedNow(explicit: boolean?): boolean
    if type(explicit) == "boolean" then
        return explicit
    end
    local gui = tryService("GuiService")
    if gui ~= nil then
        local ok, value = pcall(function()
            return gui.ReducedMotionEnabled == true
        end)
        if ok then
            return value
        end
    end
    return false
end

local function turned(pitch: number, yaw: number, roll: number): any
    return CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
end

local function cameraOffset(cam: CutsceneMotion.Camera, age: number): any
    local shake = cam.shake
    local ox, oy = 0, 0
    if shake > 0 then
        ox = math.sin(age * 37) * shake * 0.12
        oy = math.cos(age * 29) * shake * 0.08
    end
    return CFrame.new(cam.truck + ox, cam.lift + oy, -cam.dolly)
        * CFrame.Angles(math.rad(cam.pitch), math.rad(cam.yaw), math.rad(cam.roll))
end

local function findMotor(model: any, name: string): any
    if model == nil then
        return nil
    end
    local ok, found = pcall(function()
        for _, item in model:GetDescendants() do
            if item.Name == name and (item:IsA("Motor6D") or item:IsA("AnimationConstraint")) then
                return item
            end
        end
        return nil
    end)
    if ok then
        return found
    end
    return nil
end

local function findWeld(model: any, name: string): any
    if model == nil then
        return nil
    end
    local ok, found = pcall(function()
        local part = model:FindFirstChild(name)
        if part == nil then
            return nil
        end
        return part:FindFirstChildOfClass("Weld")
    end)
    if ok then
        return found
    end
    return nil
end

local function snapshotMocks(source: { [string]: MockJoint }?): { [string]: MockJoint }
    local saved: { [string]: MockJoint } = {}
    if source == nil then
        return saved
    end
    for name, joint in source do
        saved[name] = { pitch = joint.pitch, yaw = joint.yaw, roll = joint.roll }
    end
    return saved
end

local function writeMock(target: MockJoint, pitch: number, yaw: number, roll: number)
    target.pitch = pitch
    target.yaw = yaw
    target.roll = roll
end

local function restoreMocks(live: { [string]: MockJoint }?, saved: { [string]: MockJoint })
    if live == nil then
        return
    end
    for name, joint in live do
        local original = saved[name]
        if original then
            writeMock(joint, original.pitch, original.yaw, original.roll)
        else
            writeMock(joint, 0, 0, 0)
        end
    end
end

local function applyMockBody(live: { [string]: MockJoint }?, body: CutsceneMotion.Body)
    if live == nil then
        return
    end
    for _, name in PLAYER_JOINTS do
        local joint = live[name]
        local pose = (body :: any)[name]
        if joint and pose then
            writeMock(joint, pose.pitch, pose.yaw, pose.roll)
        end
    end
    local head = live.Head
    if head then
        writeMock(head, body.head, body.headYaw, body.headRoll)
    end
end

local function new(): Handle
    local state = CutsceneMotion.new()
    local bindings: Bindings = {}
    local motors: { SavedMotor } = {}
    local welds: { SavedWeld } = {}
    local cameraSave: SavedCamera? = nil
    local mockPlayer: { [string]: MockJoint } = {}
    local mockActor: { [string]: MockJoint } = {}
    local mockWelds: { [string]: MockJoint } = {}
    local mockCamera: MockJoint? = nil
    local restored = true
    local reduced = false
    local boundCamera = false

    local function restore()
        for _, saved in motors do
            pcall(function()
                saved.motor.Transform = saved.transform
            end)
        end
        for _, saved in welds do
            pcall(function()
                saved.weld.C1 = saved.c1
            end)
        end
        local cam = cameraSave
        if cam ~= nil then
            pcall(function()
                cam.camera.CFrame = cam.cframe
                cam.camera.FieldOfView = cam.fov
                if cam.cameraType ~= nil then
                    cam.camera.CameraType = cam.cameraType
                end
            end)
        end
        restoreMocks(bindings.playerJoints, mockPlayer)
        restoreMocks(bindings.actorJoints, mockActor)
        restoreMocks(bindings.actorWelds, mockWelds)
        if bindings.cameraState ~= nil and mockCamera ~= nil then
            writeMock(bindings.cameraState, mockCamera.pitch, mockCamera.yaw, mockCamera.roll)
        end
        table.clear(motors)
        table.clear(welds)
        cameraSave = nil
        boundCamera = false
        restored = true
    end

    local function capture(nextBindings: Bindings)
        restore()
        bindings = nextBindings
        mockPlayer = snapshotMocks(nextBindings.playerJoints)
        mockActor = snapshotMocks(nextBindings.actorJoints)
        mockWelds = snapshotMocks(nextBindings.actorWelds)
        if nextBindings.cameraState ~= nil then
            mockCamera = {
                pitch = nextBindings.cameraState.pitch,
                yaw = nextBindings.cameraState.yaw,
                roll = nextBindings.cameraState.roll,
            }
        else
            mockCamera = nil
        end
        local player = nextBindings.player
        if player ~= nil then
            for _, name in PLAYER_JOINTS do
                local motor = findMotor(player, name)
                if motor ~= nil then
                    table.insert(motors, { motor = motor, transform = motor.Transform })
                end
            end
        end
        local actor = nextBindings.actor
        if actor ~= nil then
            for _, name in PLAYER_JOINTS do
                local motor = findMotor(actor, name)
                if motor ~= nil then
                    table.insert(motors, { motor = motor, transform = motor.Transform })
                end
            end
            for _, name in STALKER_LIMBS do
                local weld = findWeld(actor, name)
                if weld ~= nil then
                    table.insert(welds, { weld = weld, c1 = weld.C1 })
                end
            end
        end
        local camera = nextBindings.camera
        if camera == nil then
            local workspace = tryService("Workspace")
            if workspace ~= nil then
                pcall(function()
                    camera = workspace.CurrentCamera
                end)
            end
        end
        if camera ~= nil and hasCFrame() then
            local ok = pcall(function()
                cameraSave = {
                    camera = camera,
                    cframe = camera.CFrame,
                    fov = camera.FieldOfView,
                    cameraType = camera.CameraType,
                }
            end)
            boundCamera = ok and cameraSave ~= nil
        elseif nextBindings.cameraState ~= nil then
            boundCamera = true
        end
        restored = false
    end

    local function applyMotors(model: any, body: CutsceneMotion.Body)
        if model == nil or not hasCFrame() then
            return
        end
        for _, saved in motors do
            local motor = saved.motor
            local belongs = false
            pcall(function()
                belongs = motor:IsDescendantOf(model)
            end)
            if belongs then
                local pose = (body :: any)[motor.Name]
                if pose then
                    pcall(function()
                        motor.Transform = turned(pose.pitch, pose.yaw, pose.roll) * saved.transform
                    end)
                end
            end
        end
    end

    local function applyWelds(body: CutsceneMotion.Body)
        if not hasCFrame() then
            return
        end
        for _, saved in welds do
            local weld = saved.weld
            local name = ""
            pcall(function()
                name = weld.Parent.Name
            end)
            local pitch, yaw, roll = 0, 0, 0
            if name == "Head" then
                pitch, yaw, roll = body.head, body.headYaw, body.headRoll
            elseif name == "LeftArm" then
                pitch, yaw, roll = body.LeftShoulder.pitch, body.LeftShoulder.yaw, body.LeftShoulder.roll
            elseif name == "RightArm" then
                pitch, yaw, roll = body.RightShoulder.pitch, body.RightShoulder.yaw, body.RightShoulder.roll
            elseif name == "LeftLeg" then
                pitch = body.LeftHip.pitch
            elseif name == "RightLeg" then
                pitch = body.RightHip.pitch
            elseif name == "Torso" or name == "Chest" then
                pitch, yaw, roll = body.Waist.pitch, body.Waist.yaw, body.Waist.roll
            end
            pcall(function()
                weld.C1 = saved.c1 * turned(pitch, yaw, roll):Inverse()
            end)
        end
    end

    local function applyCamera(frame: CutsceneMotion.Frame)
        local cam = frame.camera
        if bindings.cameraState ~= nil then
            writeMock(bindings.cameraState, cam.pitch, cam.yaw, cam.roll)
        end
        local saved = cameraSave
        if saved == nil or not hasCFrame() then
            return
        end
        pcall(function()
            saved.camera.CameraType = Enum.CameraType.Scriptable
            saved.camera.CFrame = saved.cframe * cameraOffset(cam, frame.age)
            saved.camera.FieldOfView = saved.fov + cam.fov
        end)
    end

    local function apply(frame: CutsceneMotion.Frame)
        applyMockBody(bindings.playerJoints, frame.player)
        applyMockBody(bindings.actorJoints, frame.actor)
        if bindings.actorWelds ~= nil then
            local weldsLive = bindings.actorWelds
            if weldsLive.Head then
                writeMock(weldsLive.Head, frame.actor.head, frame.actor.headYaw, frame.actor.headRoll)
            end
            if weldsLive.LeftArm then
                writeMock(weldsLive.LeftArm, frame.actor.LeftShoulder.pitch, frame.actor.LeftShoulder.yaw, frame.actor.LeftShoulder.roll)
            end
            if weldsLive.RightArm then
                writeMock(
                    weldsLive.RightArm,
                    frame.actor.RightShoulder.pitch,
                    frame.actor.RightShoulder.yaw,
                    frame.actor.RightShoulder.roll
                )
            end
        end
        applyMotors(bindings.player, frame.player)
        applyMotors(bindings.actor, frame.actor)
        applyWelds(frame.actor)
        applyCamera(frame)
        restored = false
    end

    local function play(sequenceId: string, nextBindings: Bindings?): boolean
        if not CutsceneMotion.isSequence(sequenceId) then
            return false
        end
        capture(if type(nextBindings) == "table" then nextBindings else {})
        reduced = reducedNow(bindings.reduced)
        if not CutsceneMotion.play(state, sequenceId :: CutsceneMotion.SequenceId) then
            restore()
            return false
        end
        local frame = CutsceneMotion.step(state, 0, reduced)
        apply(frame)
        return true
    end

    local function skip()
        CutsceneMotion.skip(state)
        restore()
    end

    local function cancel()
        CutsceneMotion.cancel(state)
        restore()
    end

    local function step(deltaTime: number, reducedFlag: boolean?): CutsceneMotion.Frame
        if reducedFlag ~= nil then
            reduced = reducedFlag
        else
            reduced = reducedNow(bindings.reduced)
        end
        local frame = CutsceneMotion.step(state, deltaTime, reduced)
        if frame.playing then
            apply(frame)
        else
            restore()
        end
        return frame
    end

    local function isPlaying(): boolean
        return state.phase == "Playing"
    end

    local function inspect(): Inspect
        return {
            playing = state.phase == "Playing",
            sequence = state.sequence,
            beat = state.frame.beat,
            skipped = state.phase == "Skipped" or state.frame.skipped,
            complete = state.phase == "Complete" or state.frame.complete,
            restored = restored,
            reduced = reduced,
            cameraBound = boundCamera,
        }
    end

    local function frame(): CutsceneMotion.Frame
        return state.frame
    end

    return {
        play = play,
        skip = skip,
        cancel = cancel,
        step = step,
        restore = restore,
        isPlaying = isPlaying,
        inspect = inspect,
        frame = frame,
    }
end

return table.freeze({
    new = new,
})
