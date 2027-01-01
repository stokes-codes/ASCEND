--!strict
-- The gate of the hall, on this screen only: a passage with rings of light that run around it, and the light at its end. It
-- sleeps until the player has a power, then wakes from the front to the back, and stirs when somebody comes near. The server
-- built the passage (server/Art/GothicKit) and decides who goes in.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PortalLook = require(script.Parent.PortalLook)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

-- Textures every Roblox client has.
local GLINT, SMOKE = "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/smoke_main.dds"
local GOLD, VIOLET = Color3.fromRGB(242, 170, 84), Color3.fromRGB(178, 140, 255)
local ASLEEP, DEEP, PALE = Color3.fromRGB(70, 60, 92), Color3.fromRGB(123, 91, 196), Color3.fromRGB(206, 180, 255)
-- From the end of the passage towards the hall: the light, the last ring, the first one and the doorway.
local VEIL_AT, LAST_AT, FIRST_AT, DOOR_AT = 0.4, 1.6, 9.2, 11
local PIECE = Vector3.new(1.35, 0.16, 0.22)
local OPEN_SECONDS = 1.8
-- Radians a second: in its sleep, awake, and what somebody near and somebody going in add.
local CALM, NEAR_SPEED, RUSH_SPEED = 0.35, 0.9, 7
local PULL, MIST = 16, 7
-- Nobody sees it from further away than this.
local SIGHT = 90

export type Handle = {
    step: (seconds: number) -> (),
    wake: (isAwake: boolean) -> (),
    -- How far somebody is on the way in, 0 to 1. The gate runs faster and brighter.
    rush: (share: number) -> (),
    -- The gate with its "Veil", once the room is there.
    model: () -> Model?,
}
type Built = {
    model: Model, finish: BasePart, door: Vector3, veil: Part, light: PointLight, pull: ParticleEmitter, mist: ParticleEmitter,
    rings: { { Part } }, pieces: { BasePart }, centers: { CFrame },
}

local function findEnd(): BasePart?
    local tower = Workspace:FindFirstChild("Tower")
    local room = tower and tower:FindFirstChild("Sanctuary")
    local finish = room and room:FindFirstChild("PassageEnd")
    return if finish and finish:IsA("BasePart") then finish else nil
end

local function addPart(model: Model, name: string, size: Vector3, at: CFrame, color: Color3): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
    part.Size, part.CFrame = size, at
    part.Material, part.Color = Enum.Material.Neon, color
    part.Parent = model
    return part
end

local function addEmitter(host: BasePart, name: string, texture: string, from: Color3, to: Color3): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Name, emitter.Texture, emitter.Color = name, texture, ColorSequence.new(from, to)
    emitter.LightEmission, emitter.LightInfluence, emitter.Rate = 0.8, 0, 0
    emitter.Shape = Enum.ParticleEmitterShape.Box
    emitter.Parent = host
    return emitter
end

local function build(finish: BasePart): Built
    local model = Instance.new("Model")
    model.Name = "ASCENDHallGate"
    -- The middle of the passage's height, where it ends. The hall is at +Z.
    local home = finish.CFrame * CFrame.new(0, 0, finish.Size.Z / 2)
    local wide, high = finish.Size.X - 2, PortalLook.middle * 2
    local veil = addPart(model, "Veil", Vector3.new(wide, high, 0.1), home * CFrame.new(0, 0, VEIL_AT), DEEP)
    local light = Instance.new("PointLight")
    light.Color, light.Range, light.Brightness = VIOLET, 26, 0
    light.Parent = veil

    local rings: { { Part } }, pieces: { BasePart }, centers: { CFrame } = {}, {}, {}
    for ring = 1, PortalLook.rings do
        local back = (ring - 1) / (PortalLook.rings - 1)
        local row: { Part } = {}
        for _ = 1, PortalLook.pieces do
            local part = addPart(model, "Ring", PIECE, home, ASLEEP)
            table.insert(row, part)
            table.insert(pieces, part)
        end
        table.insert(rings, row)
        table.insert(centers, home * CFrame.new(0, -PortalLook.middle, FIRST_AT + (LAST_AT - FIRST_AT) * back))
    end

    -- Sparks that are drawn from the doorway to the light.
    local mouth = addPart(model, "Mouth", Vector3.new(wide, high - 1, 0.2), home * CFrame.new(0, 0, DOOR_AT), PALE)
    mouth.Transparency = 1
    local pull = addEmitter(mouth, "Pull", GLINT, GOLD, PALE)
    pull.EmissionDirection = Enum.NormalId.Front
    pull.Speed, pull.Lifetime, pull.Brightness = NumberRange.new(5, 8), NumberRange.new(1, 1.3), 2
    pull.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 0.45), NumberSequenceKeypoint.new(1, 0.1),
    })
    local ground = addPart(model, "Threshold", Vector3.new(wide, 0.2, 6), home * CFrame.new(0, 0.3 - PortalLook.middle, 7), PALE)
    ground.Transparency = 1
    local mist = addEmitter(ground, "Mist", SMOKE, PALE, DEEP)
    mist.EmissionDirection = Enum.NormalId.Back
    mist.Speed, mist.Lifetime, mist.SpreadAngle = NumberRange.new(0.8, 1.8), NumberRange.new(2.5, 4), Vector2.new(25, 4)
    mist.LightEmission, mist.Size = 0.5, NumberSequence.new(1.4, 3.4)
    mist.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(1, 1),
    })
    mist.Rotation, mist.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-12, 12)
    model.Parent = Workspace
    return {
        model = model, finish = finish, door = (home * CFrame.new(0, 0, DOOR_AT)).Position, veil = veil, light = light,
        pull = pull, mist = mist, rings = rings, pieces = pieces, centers = centers,
    }
end

local function new(): Handle
    local built: Built? = nil
    local isAwake, isKnown = false, false
    local open, phase, rush, pulse = 0, 0, 0, 0

    local function paint(now: Built, close: number, reduced: boolean)
        local frames: { CFrame } = {}
        for ring, row in now.rings do
            local lit = PortalLook.lit(open, ring)
            -- Every second ring runs the other way, and a wave of light goes from the door to the end.
            local turn = if ring % 2 == 0 then -phase else phase
            local wave = if reduced then 0.5 else 0.5 + 0.5 * math.sin(pulse * 2.4 - ring * 1.1)
            local color = ASLEEP:Lerp(GOLD:Lerp(VIOLET, (ring - 1) / (PortalLook.rings - 1)), lit)
            local clear = 0.8 - lit * (0.45 + 0.25 * wave + 0.1 * math.max(close, rush))
            for index, part in row do
                local at = PortalLook.piece(index, turn)
                part.Color, part.Transparency = color, clear
                table.insert(frames, now.centers[ring] * CFrame.new(at.x, at.y, 0) * CFrame.Angles(0, 0, at.turn))
            end
        end
        Workspace:BulkMoveTo(now.pieces, frames, Enum.BulkMoveMode.FireCFrameChanged)
        local back = PortalLook.lit(open, PortalLook.rings)
        now.veil.Color = DEEP:Lerp(PALE, math.max(close * 0.35, rush))
        now.veil.Transparency = 0.92 - back * (0.5 + 0.12 * close + 0.3 * rush)
        -- It flares once while it opens.
        now.light.Brightness = back * (1.6 + 0.8 * close + 5 * rush) + 10 * open * (1 - open)
        now.pull.Rate = if reduced then 0 else PULL * back * (1 + 2 * close + 6 * rush)
        now.mist.Rate = if reduced then 0 else MIST * back
    end

    return {
        step = function(seconds)
            local finish = findEnd()
            local now = built
            if now and now.finish ~= finish then
                now.model:Destroy()
                built, now = nil, nil
            end
            if finish and not now then
                now = build(finish)
                built = now
            end
            local camera = Workspace.CurrentCamera
            if not now or not camera or (camera.CFrame.Position - now.door).Magnitude > SIGHT then
                return
            end
            local character = Players.LocalPlayer.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            local away = if root and root:IsA("BasePart") then (root.Position - now.door).Magnitude else math.huge
            local reduced = Theme.reducedMotionEnabled()
            local close = PortalLook.near(away)
            open = math.clamp(open + (if isAwake then seconds else -seconds) / OPEN_SECONDS, 0, 1)
            pulse += seconds
            if not reduced then
                phase = (phase + seconds * open * (CALM + NEAR_SPEED * close + RUSH_SPEED * rush)) % (2 * math.pi)
            end
            paint(now, close, reduced)
        end,
        wake = function(nowAwake)
            -- Whoever joins with a power finds it open.
            if nowAwake and not isKnown then
                open = 1
            end
            isAwake, isKnown = nowAwake, true
        end,
        rush = function(share)
            rush = share
        end,
        model = function()
            return built and built.model
        end,
    }
end

return table.freeze({ new = new })
