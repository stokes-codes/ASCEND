--!strict
-- Moves the rings, bolts and bursts that the server places (server/Enemies/Roblox/TellParts), on this screen only.
-- The server's clock says how far each one is, so what is shown is where the hit is. Nothing here can hit anyone.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TellTiming = require(script.Parent.TellTiming)

type Tell = { part: BasePart, kind: string, origin: CFrame, size: Vector3, startedAt: number, seconds: number, speed: number, fill: Part? }

local tells: { [BasePart]: Tell } = {}
local started = false

-- Lies on the server's disc and grows until it covers it. That is the moment to be out of it.
local function addFill(face: BasePart): Part
    local fill = Instance.new("Part")
    fill.Name = "Fill"
    fill.Shape = Enum.PartType.Cylinder
    fill.Anchored = true
    fill.CanCollide = false
    fill.CanQuery = false
    fill.CanTouch = false
    fill.CastShadow = false
    fill.Material = Enum.Material.Neon
    fill.Color = face.Color
    fill.Transparency = 0.35
    fill.Size = Vector3.new(face.Size.X, 0.1, 0.1)
    fill.CFrame = face.CFrame + Vector3.yAxis * 0.03
    fill.Parent = face
    return fill
end

local function addTrail(ball: BasePart)
    local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
    top.Position = Vector3.yAxis * ball.Size.Y * 0.4
    bottom.Position = Vector3.yAxis * ball.Size.Y * -0.4
    top.Parent, bottom.Parent = ball, ball
    local trail = Instance.new("Trail")
    trail.Attachment0, trail.Attachment1 = top, bottom
    trail.Color = ColorSequence.new(ball.Color)
    trail.Transparency = NumberSequence.new(0.35, 1)
    trail.WidthScale = NumberSequence.new(1, 0)
    trail.Lifetime = 0.28
    trail.LightEmission = 0.7
    trail.FaceCamera = true
    trail.Parent = ball
    local light = Instance.new("PointLight")
    light.Color = ball.Color
    light.Range = 12
    light.Brightness = 1.6
    light.Parent = ball
end

local KINDS = { TellRing = true, TellBolt = true, TellBurst = true }

local function follow(part: BasePart): Tell
    local tell: Tell = {
        part = part, kind = part.Name, origin = part.CFrame, size = part.Size,
        startedAt = tonumber(part:GetAttribute("StartedAt")) or Workspace:GetServerTimeNow(),
        seconds = tonumber(part:GetAttribute("Seconds")) or 1,
        speed = tonumber(part:GetAttribute("Speed")) or 0,
        fill = nil,
    }
    if tell.kind == "TellRing" then
        tell.fill = addFill(part)
    elseif tell.kind == "TellBolt" then
        addTrail(part)
    end
    tells[part] = tell
    return tell
end

local function show(tell: Tell, age: number, reduced: boolean)
    if tell.kind == "TellBolt" then
        tell.part.CFrame = tell.origin * CFrame.new(0, 0, -tell.speed * math.max(age, 0))
    elseif tell.kind == "TellRing" then
        local share = TellTiming.fill(age, tell.seconds)
        local fill = tell.fill :: Part
        fill.Size = Vector3.new(tell.size.X, math.max(tell.size.Y * share, 0.1), math.max(tell.size.Z * share, 0.1))
    else
        local spread, transparency = TellTiming.burst(age, reduced)
        tell.part.Size = Vector3.new(tell.size.X, tell.size.Y * spread, tell.size.Z * spread)
        tell.part.Transparency = transparency
    end
end

local function step()
    local folder = Workspace:FindFirstChild("Enemies")
    for part in tells do
        if part.Parent ~= folder then
            tells[part] = nil
        end
    end
    if not folder then
        return
    end
    local now, reduced = Workspace:GetServerTimeNow(), GuiService.ReducedMotionEnabled
    for _, part in folder:GetChildren() do
        if part:IsA("BasePart") and KINDS[part.Name] then
            local tell = tells[part] or follow(part)
            show(tell, now - tell.startedAt, reduced)
        end
    end
end

local function start()
    if not started then
        started = true
        RunService.PreRender:Connect(step)
    end
end

return table.freeze({ start = start })
