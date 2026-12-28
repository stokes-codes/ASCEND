--!strict
-- Puts StalkerMotion on every enemy, on this screen only. The server moves Weld.C0 for its poses and this moves
-- Weld.C1, so neither overwrites the other. It never moves the root, which is what hits are measured from.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local StalkerSkin = require(script.Parent.Parent.Art.StalkerSkin)
local StalkerMotion = require(script.Parent.StalkerMotion)

-- The motion is drawn for a Stalker, whose root floats this high. A taller body moves in proportion.
local STALKER_HEIGHT = 3
-- The server fades a dead body over this time.
local FALL_SECONDS = 0.4
-- Faster than any walk is a teleport.
local MAX_SPEED = 60
local LIMBS = { "Torso", "Chest", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

type Limb = { part: BasePart, weld: Weld, isLeg: boolean }
-- `limb` is the limb the part is or hangs on. Both offsets are from the root, at the moment of death.
type Fallen = { offset: CFrame, name: string, limb: Limb?, limbOffset: CFrame }
type Fall = { startedAt: number, root: CFrame, parts: { [BasePart]: Fallen } }
type Actor = {
    root: BasePart,
    -- Where the hip is from the root, and how many times taller than a Stalker the body is. Both from BodyPlans.
    hip: CFrame,
    scale: number,
    limbs: { [string]: Limb },
    state: StalkerMotion.State,
    position: Vector3,
    speed: number,
    fall: Fall?,
    input: StalkerMotion.Input,
}

local actors: { [Model]: Actor } = {}
local seeds = 0
local started = false

-- Nil until every limb has arrived from the server.
local function newActor(model: Model): Actor?
    local root = model.PrimaryPart
    if not root then
        return nil
    end
    local limbs: { [string]: Limb } = {}
    for _, name in LIMBS do
        local part = model:FindFirstChild(name)
        local weld = part and part:FindFirstChildOfClass("Weld")
        if not part or not part:IsA("BasePart") or not weld then
            return nil
        end
        limbs[name] = { part = part, weld = weld, isLeg = name == "LeftLeg" or name == "RightLeg" }
    end
    seeds += 1
    return {
        root = root,
        hip = CFrame.new(0, tonumber(model:GetAttribute("HipHeight")) or -1, 0),
        scale = (tonumber(model:GetAttribute("BodyHeight")) or STALKER_HEIGHT) / STALKER_HEIGHT,
        limbs = limbs,
        state = StalkerMotion.new(seeds),
        position = root.Position,
        speed = 0,
        fall = nil,
        input = { deltaTime = 0, speed = 0, pose = "Idle", age = 100, reduced = false },
    }
end

local function upperBody(actor: Actor, motion: StalkerMotion.Motion): CFrame
    return CFrame.new(0, (motion.rise - motion.drop) * actor.scale, 0)
        * actor.hip
        * CFrame.Angles(0, math.rad(motion.yaw), 0)
        * CFrame.Angles(math.rad(motion.pitch), 0, math.rad(motion.roll))
        * actor.hip:Inverse()
end

-- Turns a limb around the end that joins the body.
local function swing(part: BasePart, pitch: number, yaw: number, roll: number, fromTop: boolean): CFrame
    local joint = CFrame.new(0, part.Size.Y / 2 * (if fromTop then 1 else -1), 0)
    return joint * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll)) * joint:Inverse()
end

local function limbSwing(name: string, part: BasePart, motion: StalkerMotion.Motion): CFrame
    if name == "Head" then
        return swing(part, motion.head, motion.headYaw, motion.headRoll, false)
    elseif name == "LeftArm" then
        return swing(part, motion.leftArm, motion.leftArmYaw, motion.leftArmRoll, true)
    elseif name == "RightArm" then
        return swing(part, motion.rightArm, motion.rightArmYaw, motion.rightArmRoll, true)
    elseif name == "LeftLeg" then
        return swing(part, motion.leftLeg, 0, 0, true)
    elseif name == "RightLeg" then
        return swing(part, motion.rightLeg, 0, 0, true)
    end
    return CFrame.identity
end

local function show(actor: Actor, model: Model, motion: StalkerMotion.Motion)
    local upper, lower = upperBody(actor, motion), CFrame.new(0, motion.rise * actor.scale, 0)
    for name, limb in actor.limbs do
        local pose = limb.weld.C0
        -- Part = Root * C0 * C1:Inverse(), and the part should end up at Root * body * C0 * swing.
        local offset = pose:Inverse() * (if limb.isLeg then lower else upper) * pose * limbSwing(name, limb.part, motion)
        limb.weld.C1 = offset:Inverse()
    end
    actor.limbs.Chest.part.LocalTransparencyModifier = motion.dim
    StalkerSkin.follow(model, motion.dim)
end

-- The server anchors a dead body, which switches its welds off. From then on this places the parts itself.
local function fall(actor: Actor, model: Model, now: number)
    local current = actor.fall
    if not current then
        local parts: { [BasePart]: Fallen } = {}
        for _, part in model:GetChildren() do
            if part:IsA("BasePart") and part ~= actor.root then
                -- Decor names its limb in LookLimb. Decor without it follows the body only.
                local tag = part:GetAttribute("LookLimb")
                local name = if type(tag) == "string" then tag else part.Name
                local limb = actor.limbs[name]
                local offset = actor.root.CFrame:ToObjectSpace(part.CFrame)
                parts[part] = {
                    offset = offset, name = name, limb = limb,
                    limbOffset = if limb then actor.root.CFrame:ToObjectSpace(limb.part.CFrame) else offset,
                }
            end
        end
        current = { startedAt = now, root = actor.root.CFrame, parts = parts }
        actor.fall = current
    end
    local falling = current :: Fall
    local motion = StalkerMotion.collapse((now - falling.startedAt) / FALL_SECONDS)
    local upper = upperBody(actor, motion)
    for part, fallen in falling.parts do
        local limb, limbOffset = fallen.limb, fallen.limbOffset
        if not limb then
            part.CFrame = falling.root * upper * fallen.offset
        elseif not limb.isLeg then
            -- The limb swings, and whatever hangs on it keeps its place on the limb.
            part.CFrame = falling.root * upper * limbOffset * limbSwing(fallen.name, limb.part, motion)
                * limbOffset:Inverse() * fallen.offset
        end
    end
end

local function step(deltaTime: number)
    local folder = Workspace:FindFirstChild("Enemies")
    local now, serverNow = os.clock(), Workspace:GetServerTimeNow()
    for model in actors do
        if model.Parent ~= folder then
            actors[model] = nil
        end
    end
    for _, model in if folder then folder:GetChildren() else {} do
        if not model:IsA("Model") then
            continue
        end
        local actor = actors[model] or newActor(model)
        if not actor then
            continue
        end
        actors[model] = actor
        if actor.root.Anchored then
            fall(actor, model, now)
            StalkerSkin.follow(model, 0)
            continue
        end
        local position = actor.root.Position
        local moved = (position - actor.position) * Vector3.new(1, 0, 1)
        actor.position = position
        local speed = moved.Magnitude / math.max(deltaTime, 1e-3)
        -- The server's updates arrive unevenly, so the speed is averaged over about a tenth of a second.
        actor.speed += ((if speed > MAX_SPEED then 0 else speed) - actor.speed) * math.min(deltaTime * 10, 1)
        local input = actor.input
        input.deltaTime = deltaTime
        input.speed = actor.speed / actor.scale
        local pose = model:GetAttribute("Pose")
        input.pose = if type(pose) == "string" then pose else "Idle"
        input.age = serverNow - (tonumber(model:GetAttribute("SpawnedAt")) or -math.huge)
        input.reduced = GuiService.ReducedMotionEnabled
        show(actor, model, StalkerMotion.step(actor.state, input))
    end
end

-- Called only for damage the server reported.
local function flinch(enemyId: string)
    for model, actor in actors do
        if model:GetAttribute("EnemyId") == enemyId then
            StalkerMotion.flinch(actor.state)
        end
    end
end

local function start()
    if not started then
        started = true
        StalkerSkin.start()
        RunService.PreRender:Connect(step)
    end
end

return table.freeze({ start = start, flinch = flinch })
