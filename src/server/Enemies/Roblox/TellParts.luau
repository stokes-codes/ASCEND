--!strict
-- Rings, bolts and bursts in the world. The server decides where they are and how long they last. Each one carries what
-- the player's screen needs to draw it well (client/Effects/EnemyTells), which hides these. They read without that too.
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Theme = require("../../Art/Theme")

-- `style` names the attack, or the enemy for a bolt or a burst.
export type Look = { main: Color3, core: Color3, style: string }

local OUTLINE = Color3.fromRGB(Theme.palette.tellOutline.r, Theme.palette.tellOutline.g, Theme.palette.tellOutline.b)
local OUTLINE_WIDTH = 0.35
local BURST_SECONDS = 0.7
local BOLT_SIZE = 1.3

local function addPart(name: string, shape: Enum.PartType, size: Vector3, cframe: CFrame, color: Color3): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Shape = shape
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = color
    part.Size = size
    part.CFrame = cframe
    return part
end

-- A flat disc. A cylinder lies along its own X axis.
local function disc(name: string, ground: Vector3, height: number, radius: number, color: Color3): Part
    return addPart(name, Enum.PartType.Cylinder, Vector3.new(0.06, radius * 2, radius * 2),
        CFrame.new(ground + Vector3.yAxis * height) * CFrame.Angles(0, 0, math.pi / 2), color)
end

local function describe(part: BasePart, look: Look)
    part:SetAttribute("Core", look.core)
    part:SetAttribute("Style", look.style)
    part:SetAttribute("StartedAt", Workspace:GetServerTimeNow())
end

-- How high over the floor the outline of a ring lies.
local OUTLINE_HEIGHT = 0.05

-- `seconds` is the time until it goes off.
local function ring(ground: Vector3, radius: number, seconds: number, parent: Instance, look: Look): { BasePart }
    local outline = disc("TellOutline", ground, OUTLINE_HEIGHT, radius + OUTLINE_WIDTH, OUTLINE)
    outline.Material = Enum.Material.SmoothPlastic
    outline.Transparency = 0.2
    outline.Parent = parent
    local face = disc("TellRing", ground, 0.09, radius, look.main)
    face.Transparency = 0.62
    describe(face, look)
    face:SetAttribute("Seconds", seconds)
    face.Parent = parent
    return { outline, face }
end

-- Floor that stays dangerous for `seconds`.
local function scar(ground: Vector3, radius: number, seconds: number, parent: Instance, look: Look): { BasePart }
    local parts = ring(ground, radius, seconds, parent, look)
    parts[2].Name = "TellScar"
    return parts
end

local function bolt(from: Vector3, direction: Vector3, speed: number, parent: Instance, look: Look): BasePart
    local part = addPart("TellBolt", Enum.PartType.Ball, Vector3.one * BOLT_SIZE, CFrame.lookAlong(from, direction), look.main)
    describe(part, look)
    part:SetAttribute("Speed", speed)
    part.Parent = parent
    return part
end

local function burst(ground: Vector3, radius: number, parent: Instance, look: Look)
    local part = disc("TellBurst", ground, 0.12, radius, look.main)
    part.Transparency = 1
    describe(part, look)
    part.Parent = parent
    Debris:AddItem(part, BURST_SECONDS)
end

return table.freeze({ OUTLINE_HEIGHT = OUTLINE_HEIGHT, scar = scar, ring = ring, bolt = bolt, burst = burst })
