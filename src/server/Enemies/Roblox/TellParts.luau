--!strict
-- Rings, bolts and bursts in the world. The server decides where they are and how long they last. Each one carries what
-- the player's screen needs to move it smoothly (client/Effects/EnemyTells). A ring reads without that too.
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Theme = require("../../Art/Theme")

local GOLD = Color3.fromRGB(Theme.palette.tellGold.r, Theme.palette.tellGold.g, Theme.palette.tellGold.b)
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

-- `seconds` is the time until it goes off.
local function ring(ground: Vector3, radius: number, seconds: number, parent: Instance): { BasePart }
    local outline = disc("TellOutline", ground, 0.05, radius + OUTLINE_WIDTH, OUTLINE)
    outline.Material = Enum.Material.SmoothPlastic
    outline.Transparency = 0.2
    outline.Parent = parent
    local face = disc("TellRing", ground, 0.09, radius, GOLD)
    face.Transparency = 0.62
    face:SetAttribute("StartedAt", Workspace:GetServerTimeNow())
    face:SetAttribute("Seconds", seconds)
    face.Parent = parent
    return { outline, face }
end

local function bolt(from: Vector3, direction: Vector3, speed: number, parent: Instance): BasePart
    local part = addPart("TellBolt", Enum.PartType.Ball, Vector3.one * BOLT_SIZE, CFrame.lookAlong(from, direction), GOLD)
    part:SetAttribute("StartedAt", Workspace:GetServerTimeNow())
    part:SetAttribute("Speed", speed)
    part.Parent = parent
    return part
end

local function burst(ground: Vector3, radius: number, parent: Instance)
    local part = disc("TellBurst", ground, 0.12, radius, GOLD)
    part.Transparency = 1
    part:SetAttribute("StartedAt", Workspace:GetServerTimeNow())
    part.Parent = parent
    Debris:AddItem(part, BURST_SECONDS)
end

return table.freeze({ ring = ring, bolt = bolt, burst = burst })
