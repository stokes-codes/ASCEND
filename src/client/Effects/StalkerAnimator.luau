--!strict
-- Puts StalkerMotion on every enemy, on this screen only. The server poses the body with Weld.C0. This sets Weld.C1 so
-- that the limb ends up where the motion wants it, whatever that pose is, so the server's coarse steps are never seen.
-- It never moves the root, which is what hits are measured from.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local StalkerSkin = require(script.Parent.Parent.Art.StalkerSkin)
local EnemyTells = require(script.Parent.EnemyTells)
local LimbRig = require(script.Parent.LimbRig)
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
-- Filled again for every limb.
local SWING = LimbRig.new()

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
    -- The names of its legs, of which there may be none.
    legs: { string },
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
-- Bodies that only this screen has. Their roots are anchored because nobody else holds them, not because they are dead.
local guests: { Model } = {}
local seeds = 0
local started = false

-- Nil until every limb has arrived from the server.
local function newActor(model: Model): Actor?
    local root = model.PrimaryPart
    if not root then
        return nil
    end
    -- Only limbs have a Rest. The server says how many there are.
    local limbs: { [string]: Limb } = {}
    local legs: { string } = {}
    local arrived = 0
    for _, part in model:GetChildren() do
        local rest = part:GetAttribute("Rest")
        local weld = part:FindFirstChildOfClass("Weld")
        if part:IsA("BasePart") and weld and typeof(rest) == "Vector3" then
            limbs[part.Name] = { part = part, weld = weld, isLeg = LimbRig.isLeg(part.Name), rest = rest }
            arrived += 1
            if LimbRig.isLeg(part.Name) then
                table.insert(legs, part.Name)
            end
        end
    end
    if not limbs.Torso or arrived ~= model:GetAttribute("Limbs") then
        return nil
    end
    local weapon = {}
    local rightArm: Limb? = limbs.RightArm
    for _, name in WEAPON do
        local weld = model:FindFirstChild(name) and (model:FindFirstChild(name) :: Instance):FindFirstChild("LookWeld")
        if weld and weld:IsA("Weld") and rightArm then
            local grip = -rightArm.part.Size.Y / 2 + 0.3
            table.insert(weapon, { weld = weld, place = weld.C0, hand = CFrame.new(weld.C0.X, grip, 0) })
        end
    end
    seeds += 1
    return {
        root = root,
        hip = CFrame.new(0, tonumber(model:GetAttribute("HipHeight")) or -1, 0),
        scale = (tonumber(model:GetAttribute("BodyHeight")) or STALKER_HEIGHT) / STALKER_HEIGHT,
        limbs = limbs,
        legs = legs,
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
    local first = actor.legs[1]
    return if first then actor.limbs[first].part.Size.Y * LimbRig.sink(actor.legs, motion) else 0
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

-- A limb that turns around its joint.
local function hang(limb: Limb, swing: LimbRig.Swing): CFrame
    local size = limb.part.Size
    local joint = CFrame.new(size.X * swing.jointX, size.Y * swing.jointY, 0)
    return CFrame.new(limb.rest) * joint
        * CFrame.Angles(math.rad(swing.forward), 0, 0) * CFrame.Angles(0, 0, math.rad(swing.spread) * swing.side)
        * CFrame.Angles(0, math.rad(swing.twist) * swing.side, 0)
        * joint:Inverse()
end

-- Where a limb belongs, from the root.
local function place(actor: Actor, name: string, limb: Limb, motion: StalkerMotion.Motion, upper: CFrame, lower: CFrame): CFrame
    if LimbRig.swing(name, motion, os.clock(), actor.input.reduced, SWING) then
        return (if SWING.lower then lower else upper) * hang(limb, SWING)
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
    if actor.limbs.Chest then
        actor.limbs.Chest.part.LocalTransparencyModifier = dim
    end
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
    for index = #guests, 1, -1 do
        if not guests[index].Parent then
            table.remove(guests, index)
        end
    end
    for model in actors do
        if model.Parent ~= folder and not table.find(guests, model) then
            actors[model] = nil
        end
    end
    local bodies: { Instance } = if folder then folder:GetChildren() else {}
    for _, guest in guests do
        table.insert(bodies, guest)
    end
    for _, model in bodies do
        if not model:IsA("Model") then
            continue
        end
        local actor = actors[model] or newActor(model)
        if not actor then
            continue
        end
        actors[model] = actor
        if actor.root.Anchored and not table.find(guests, model) then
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
        if motion.footfall ~= 0 and #actor.legs > 0 then
            -- The foot that is in front.
            local foot, furthest = actor.limbs[actor.legs[1]].part, -math.huge
            for _, name in actor.legs do
                LimbRig.swing(name, motion, 0, true, SWING)
                if SWING.forward > furthest then
                    foot, furthest = actor.limbs[name].part, SWING.forward
                end
            end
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

-- Until it is destroyed.
local function adopt(model: Model)
    table.insert(guests, model)
end

local function start()
    if not started then
        started = true
        StalkerSkin.start()
        RunService.PreRender:Connect(step)
    end
end

return table.freeze({ start = start, flinch = flinch, adopt = adopt })
