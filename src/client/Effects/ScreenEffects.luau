--!strict
-- Draws the effects on the screen itself: a dash, a power, a parry (ScreenLook has their shape). It lies under the HUD,
-- leaves the middle of the screen free, and only one plays at a time. With reduced motion only the soft edge is left.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ElementalIdentity = require(script.Parent.ElementalIdentity)
local Settings = require(script.Parent.Parent.UI.Settings)
local ScreenLook = require(script.Parent.ScreenLook)

-- Under the red edge of a hit (CombatEffects), which matters more.
local DISPLAY_ORDER = -2
type Colors = { edge: Color3, line: Color3 }
local COLORS: { [string]: Colors } = {
    Dash = { edge = Color3.fromRGB(126, 92, 214), line = Color3.fromRGB(226, 214, 255) },
    Power = { edge = Color3.fromRGB(255, 104, 28), line = Color3.fromRGB(255, 204, 120) },
    Parry = { edge = Color3.fromRGB(255, 226, 158), line = Color3.fromRGB(255, 248, 226) },
}

local function setPower(powerId: string?)
    local identity = ElementalIdentity.get(powerId)
    COLORS.Power = {
        edge = Color3.fromRGB(identity.edge[1], identity.edge[2], identity.edge[3]),
        line = Color3.fromRGB(identity.line[1], identity.line[2], identity.line[3]),
    }
end

type Screen = { gui: ScreenGui, edges: { Frame }, lines: { Frame } }
type Playing = { kind: ScreenLook.Kind, startedAt: number, side: number, ahead: number, reduced: boolean }

local screen: Screen? = nil
local playing: Playing? = nil
local link: RBXScriptConnection? = nil

local function addFrame(gui: ScreenGui, name: string): Frame
    local frame = Instance.new("Frame")
    frame.Name = name
    frame.BorderSizePixel = 0
    frame.BackgroundTransparency = 1
    frame.Parent = gui
    return frame
end

local function getScreen(): Screen
    if screen and screen.gui.Parent then
        return screen
    end
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDScreen"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = DISPLAY_ORDER
    gui.Enabled = false
    local made: Screen = { gui = gui, edges = {}, lines = {} }
    -- Position, size and the direction in which each edge fades out.
    for _, edge in {
        { UDim2.fromScale(0, 0), UDim2.fromScale(0.2, 1), 0 }, { UDim2.fromScale(0.8, 0), UDim2.fromScale(0.2, 1), 180 },
        { UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.22), 90 }, { UDim2.fromScale(0, 0.78), UDim2.fromScale(1, 0.22), 270 },
    } :: { { any } } do
        local frame = addFrame(gui, "Edge")
        frame.Position = edge[1]
        frame.Size = edge[2]
        local gradient = Instance.new("UIGradient")
        gradient.Rotation = edge[3]
        gradient.Transparency = NumberSequence.new(0, 1)
        gradient.Parent = frame
        table.insert(made.edges, frame)
    end
    for _ = 1, ScreenLook.LINES do
        local frame = addFrame(gui, "Line")
        frame.AnchorPoint = Vector2.new(0.5, 0.5)
        local gradient = Instance.new("UIGradient")
        gradient.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.1), NumberSequenceKeypoint.new(1, 1),
        })
        gradient.Parent = frame
        table.insert(made.lines, frame)
    end
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    screen = made
    return made
end

local function stop()
    if link then
        link:Disconnect()
        link = nil
    end
    playing = nil
    if screen then
        screen.gui.Enabled = false
    end
end

local function draw()
    local now, shown = playing, screen
    if not now or not shown then
        return
    end
    local age = os.clock() - now.startedAt
    if age >= ScreenLook.seconds(now.kind) then
        stop()
        return
    end
    local look, half = ScreenLook.at(now.kind, age, now.reduced), shown.gui.AbsoluteSize / 2
    for _, edge in shown.edges do
        edge.BackgroundTransparency = 1 - look.glow
    end
    for index, frame in shown.lines do
        frame.Visible = look.lines > 0
        if look.lines > 0 then
            local line = ScreenLook.line(now.kind, index, look.part, now.side, now.ahead)
            -- The screen is wider than it is high, so the way of the line is worked out in pixels.
            local along = Vector2.new(math.cos(line.turn) * half.X, math.sin(line.turn) * half.Y) * line.long
            frame.Position = UDim2.fromOffset(half.X * (1 + line.x), half.Y * (1 + line.y))
            frame.Size = UDim2.fromOffset(along.Magnitude, line.thick * half.Y / 360)
            frame.Rotation = math.deg(math.atan2(along.Y, along.X))
            frame.BackgroundTransparency = 1 - look.lines
        end
    end
end

-- `aim` is the way you go in the world. It bends the lines of a dash.
local function play(kind: ScreenLook.Kind, aim: Vector3?)
    local camera = Workspace.CurrentCamera
    if not camera or not Settings.hud().effects then
        return
    end
    stop()
    local shown, colors = getScreen(), COLORS[kind]
    for _, edge in shown.edges do
        edge.BackgroundColor3 = colors.edge
    end
    for _, line in shown.lines do
        line.BackgroundColor3 = colors.line
    end
    local way = aim or camera.CFrame.LookVector
    local ahead = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
    local hud = Settings.hud()
    playing = {
        kind = kind, startedAt = os.clock(),
        reduced = GuiService.ReducedMotionEnabled or hud.reducedFlash,
        side = way:Dot(camera.CFrame.RightVector), ahead = if ahead.Magnitude > 1e-3 then way:Dot(ahead.Unit) else 1,
    }
    draw()
    shown.gui.Enabled = true
    link = RunService.PreRender:Connect(function()
        draw()
    end)
end

return table.freeze({ setPower = setPower, play = play, stop = stop })
