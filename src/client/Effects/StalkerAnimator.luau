--!strict
-- Puts StalkerMotion on every enemy, on this screen only. The server poses the body with Weld.C0. This sets Weld.C1 so
-- that the limb ends up where the motion wants it, whatever that pose is, so the server's coarse steps are never seen.
-- It never moves the root, which is what hits are measured from.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local StalkerSkin = require(script.Parent.Parent.Art.StalkerSkin)
local EnemyTells = require(script.Parent.EnemyTells)
local StalkerMotion = require(script.Parent.StalkerMotion)

-- The motion is drawn for a Stalker, whose root floats this high. A taller body moves in proportion.
local STALKER_HEIGHT = 3
-- The server fades a dead body over this time.
local FALL_SECONDS = 0.4
-- Faster than any walk is a teleport.
local MAX_SPEED = 60
-- Hang on the right arm and turn with its wrist.
local WEAPON = { "Weapon", "WeaponHead", "WeaponGlow" }
-- How much the hips turn with the chest.
local HIP_TURN = 0.3
local LIMBS = { "Torso", "Chest", "Head", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

-- `rest` is where the limb sits from the root when the body stands straight.
type Limb = { part: BasePart, weld: Weld, isLeg: boolean, rest: Vector3 }
-- `limb` is the limb the part is or hangs on. Both offsets are from the root, at the moment of death.
type Fallen = { offset: CFrame, name: string, limb: Limb?, limbOffset: CFrame }
type Fall = { startedAt: number, root: CFrame, parts: { [BasePart]: Fallen } }
type Actor = {
    root: BasePart,
    -- Where the hip is from the root, and how many times taller than a Stalker the body is. Both from BodyPlans.
    hip: CFrame,
    scale: number,
    limbs: { [string]: Limb },
    -- Each with where it belongs, and the hand it turns around, both from the right arm.
    weapon: { { weld: Weld, place: CFrame, hand: CFrame } },
    -- Floats, so its feet do not hold it down.
    floats: boolean,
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
        local rest = part and part:GetAttribute("Rest")
        if not part or not part:IsA("BasePart") or not weld or typeof(rest) ~= "Vector3" then
            return nil
        end
        limbs[name] = { part = part, weld = weld, isLeg = name == "LeftLeg" or name == "RightLeg", rest = rest }
    end
    local weapon = {}
    for _, name in WEAPON do
        local weld = model:FindFirstChild(name) and (model:FindFirstChild(name) :: Instance):FindFirstChild("LookWeld")
        if weld and weld:IsA("Weld") then
            local grip = -limbs.RightArm.part.Size.Y / 2 + 0.3
            table.insert(weapon, { weld = weld, place = weld.C0, hand = CFrame.new(weld.C0.X, grip, 0) })
        end
    end
    seeds += 1
    return {
        root = root,
        hip = CFrame.new(0, tonumber(model:GetAttribute("HipHeight")) or -1, 0),
        scale = (tonumber(model:GetAttribute("BodyHeight")) or STALKER_HEIGHT) / STALKER_HEIGHT,
        limbs = limbs,
        weapon = weapon,
        floats = model.Name == "AshCantor",
        state = StalkerMotion.new(seeds, model.Name),
        position = root.Position,
        speed = 0,
        fall = nil,
        input = { deltaTime = 0, speed = 0, pose = "Idle", age = 100, reduced = false },
    }
end

-- With its legs apart a body stands lower. This is by how many studs, so the front foot stays on the floor.
local function plant(actor: Actor, motion: StalkerMotion.Motion): number
    if actor.floats then
        return 0
    end
    local left = math.cos(math.rad(motion.leftLeg)) * math.cos(math.rad(motion.leftLegSpread))
    local right = math.cos(math.rad(motion.rightLeg)) * math.cos(math.rad(motion.rightLegSpread))
    return actor.limbs.LeftLeg.part.Size.Y * (1 - math.max(left, right))
end

local function wholeBody(actor: Actor, motion: StalkerMotion.Motion): CFrame
    return CFrame.new(motion.side * actor.scale, motion.rise * actor.scale - plant(actor, motion), -motion.fore * actor.scale)
end

local function upperBody(actor: Actor, motion: StalkerMotion.Motion): CFrame
    return wholeBody(actor, motion)
        * CFrame.new(0, -motion.drop * actor.scale, 0)
        * actor.hip
        * CFrame.Angles(0, math.rad(motion.yaw), 0)
        * CFrame.Angles(math.rad(motion.pitch), 0, math.rad(motion.roll))
        * actor.hip:Inverse()
end

-- A limb that hangs from its top end. `side` is 1 on the right.
local function hang(limb: Limb, forward: number, spread: number, twist: number, side: number): CFrame
    local half = CFrame.new(0, limb.part.Size.Y / 2, 0)
    return CFrame.new(limb.rest) * half
        * CFrame.Angles(math.rad(forward), 0, 0) * CFrame.Angles(0, 0, math.rad(spread) * side) * CFrame.Angles(0, math.rad(twist) * side, 0)
        * half:Inverse()
end

-- Where a limb belongs, from the root.
local function place(actor: Actor, name: string, limb: Limb, motion: StalkerMotion.Motion, upper: CFrame, lower: CFrame): CFrame
    if name == "LeftArm" then
        return upper * hang(limb, motion.leftArm, motion.leftSpread, motion.leftTwist, -1)
    elseif name == "RightArm" then
        return upper * hang(limb, motion.rightArm, motion.rightSpread, motion.rightTwist, 1)
    elseif name == "LeftLeg" then
        return lower * hang(limb, motion.leftLeg, motion.leftLegSpread, 0, -1)
    elseif name == "RightLeg" then
        return lower * hang(limb, motion.rightLeg, motion.rightLegSpread, 0, 1)
    elseif name == "Head" then
        local neck = CFrame.new(0, -limb.part.Size.Y / 2, 0)
        return upper * CFrame.new(limb.rest) * neck
            * CFrame.Angles(0, math.rad(motion.headYaw), 0) * CFrame.Angles(math.rad(motion.head), 0, math.rad(motion.headRoll))
            * neck:Inverse()
    end
    return upper * CFrame.new(limb.rest)
end

-- Turns a limb around the end that joins the body.
local function swing(part: BasePart, pitch: number, yaw: number, roll: number, fromTop: boolean): CFrame
    local joint = CFrame.new(0, part.Size.Y / 2 * (if fromTop then 1 else -1), 0)
    return joint * CFrame.Angles(math.rad(pitch), math.rad(yaw), math.rad(roll)) * joint:Inverse()
end

-- How a limb gives way in a fall, on top of where it was.
local function limbSwing(name: string, part: BasePart, motion: StalkerMotion.Motion): CFrame
    if name == "Head" then
        return swing(part, motion.head, 0, 0, false)
    elseif name == "LeftArm" then
        return swing(part, motion.leftArm, 0, 0, true)
    elseif name == "RightArm" then
        return swing(part, motion.rightArm, 0, 0, true)
    end
    return CFrame.identity
end

local function show(actor: Actor, model: Model, motion: StalkerMotion.Motion)
    local upper = upperBody(actor, motion)
    local lower = wholeBody(actor, motion) * CFrame.Angles(0, math.rad(motion.yaw * HIP_TURN), 0)
    for name, limb in actor.limbs do
        -- Part = Root * C0 * C1:Inverse()
        limb.weld.C1 = place(actor, name, limb, motion, upper, lower):Inverse() * limb.weld.C0
    end
    for _, piece in actor.weapon do
        local turned = piece.hand * CFrame.Angles(math.rad(motion.wrist), 0, 0) * piece.hand:Inverse() * piece.place
        piece.weld.C1 = turned:Inverse() * piece.weld.C0
    end
    local dim = math.clamp(motion.dim, 0, 1)
    actor.limbs.Chest.part.LocalTransparencyModifier = dim
    StalkerSkin.follow(model, dim)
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
        local attack, warnedAt = model:GetAttribute("Tell"), model:GetAttribute("TellAt")
        input.attack = if type(attack) == "string" then attack else nil
        input.attackAge = if type(warnedAt) == "number" then serverNow - warnedAt else nil
        input.attackSeconds = tonumber(model:GetAttribute("TellSeconds"))
        local motion = StalkerMotion.step(actor.state, input)
        show(actor, model, motion)
        if motion.footfall ~= 0 then
            local foot = if motion.leftLeg > motion.rightLeg then actor.limbs.LeftLeg.part else actor.limbs.RightLeg.part
            EnemyTells.footfall(model, foot.CFrame * Vector3.new(0, -foot.Size.Y / 2, 0))
        end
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
