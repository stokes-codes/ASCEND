--!strict
-- The kill that clears a floor, on this screen only: the fight stays in view, turns dark violet and slows down while
-- one slash cuts the last enemy apart. A defeat gets the same light and slash, but the player stays whole. FinishMotion has the timing. Nothing here touches the server's rules.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CloneGuard = require(script.Parent.CloneGuard)
local FinishMotion = require(script.Parent.FinishMotion)

local WHITE = Color3.new(1, 1, 1)
local VIOLET = Color3.fromRGB(150, 84, 255)
local EMBER = Color3.fromRGB(255, 98, 40)
-- The light at full strength. The rooms are dark already, so it adds violet instead of taking light away.
local TINT = Color3.fromRGB(158, 112, 255)
local BRIGHTNESS = 0.1
local CONTRAST = 0.12
local SATURATION = -0.6
-- Degrees the view gets narrower, and the slope of the slash on the screen.
local ZOOM = 16
local SLOPE = -27
-- Over the world and under the HUD.
local DISPLAY_ORDER = -2

type Piece = { part: BasePart, frame: CFrame, side: number, away: Vector3, out: Vector3, turn: Vector3, transparency: number }
type Playing = {
    startedAt: number, reduced: boolean, at: Vector3, across: Vector3,
    folder: Model, pieces: { Piece }, whole: boolean, light: ColorCorrectionEffect, outline: Highlight?, gui: ScreenGui, lines: { { frame: Frame, height: number } },
    camera: Camera, field: number, written: number?,
}
local playing: Playing? = nil

local function stop()
    local current = playing
    if not current then
        return
    end
    playing = nil
    -- Somebody else may have taken over the view since.
    if current.written and math.abs(current.camera.FieldOfView - current.written) < 0.01 then
        current.camera.FieldOfView = current.field
    end
    current.light:Destroy()
    current.gui:Destroy()
    current.folder:Destroy()
end

local function addLine(gui: ScreenGui, color: Color3, transparency: number, height: number, order: number): { frame: Frame, height: number }
    local frame = Instance.new("Frame")
    frame.AnchorPoint = Vector2.new(0.5, 0.5)
    frame.BackgroundColor3 = color
    frame.BackgroundTransparency = transparency
    frame.BorderSizePixel = 0
    frame.Rotation = SLOPE
    frame.ZIndex = order
    -- Pointed at both ends.
    local round = Instance.new("UICorner")
    round.CornerRadius = UDim.new(0.5, 0)
    round.Parent = frame
    local fade = Instance.new("UIGradient")
    fade.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0), NumberSequenceKeypoint.new(0.7, 0),
        NumberSequenceKeypoint.new(1, 1),
    })
    fade.Parent = frame
    frame.Parent = gui
    return { frame = frame, height = height }
end

-- Copies everything of the enemy that can be seen, so it can come apart after the server has removed it.
local function copy(current: Playing, model: Model)
    for _, item in model:GetDescendants() do
        if not item:IsA("BasePart") or item.Transparency >= 0.95 or item.LocalTransparencyModifier >= 0.95 or not item.Archivable then
            continue
        end
        local cloned: any = item:Clone()
        if not CloneGuard.usable(item.Archivable, cloned) then
            continue
        end
        local part = cloned :: BasePart
        for _, child in part:GetChildren() do
            if not child:IsA("SurfaceAppearance") and not child:IsA("DataModelMesh") and not child:IsA("Decal") then
                child:Destroy()
            end
        end
        part.Anchored = true
        part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
        part.LocalTransparencyModifier = 0
        table.insert(current.pieces, {
            part = part, frame = item.CFrame, side = 1, away = Vector3.zero, out = Vector3.zero,
            turn = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit,
            transparency = item.Transparency,
        })
        part.Parent = current.folder
    end
    -- Only here. The server removes its own body in a moment.
    model.Parent = nil
end

-- The slash goes through the middle of the body as it lies, and everything belongs to one side of it.
local function cut(current: Playing)
    local pieces = current.pieces
    if #pieces == 0 then
        return
    end
    local sum = Vector3.zero
    for _, item in pieces do
        sum += item.frame.Position
    end
    current.at = sum / #pieces
    -- The upper half lifts off along the cut. The lower half has the floor under it, so it slides the other way.
    local up = current.across
    local level = up * Vector3.new(1, 0, 1)
    local aside = if level.Magnitude > 0.05 then level.Unit else current.camera.CFrame.RightVector
    for _, item in pieces do
        local from = item.frame.Position - current.at
        item.side = if from:Dot(up) >= 0 then 1 else -1
        item.away = if item.side > 0 then up else aside
        local flat = from * Vector3.new(1, 0, 1)
        item.out = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zero
    end
end

-- `at` is where the last enemy stood. The models may already be gone, then only the light and the slash are left.
-- `victim` glows and is not cut. `whole`: nor are the models, which stand as the blow met them until the light is over.
local function start(models: { Model }, at: Vector3, victim: Model?, whole: boolean?)
    stop()
    local camera, playerGui = Workspace.CurrentCamera, Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not camera or not playerGui then
        return
    end
    local light = Instance.new("ColorCorrectionEffect")
    light.Name = "ASCENDFinalBlow"
    light.Parent = Lighting
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDFinalBlow"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = DISPLAY_ORDER
    gui.Parent = playerGui
    -- A model, because a Highlight does not work on a folder.
    local folder = Instance.new("Model")
    folder.Name = "ASCENDFinalBlow"
    folder.Parent = Workspace
    local slope = math.rad(SLOPE)
    local current: Playing = {
        startedAt = os.clock(), reduced = GuiService.ReducedMotionEnabled, at = at,
        -- Straight up from the slash as the camera sees it. On the screen y points down.
        across = camera.CFrame.RightVector * math.sin(slope) + camera.CFrame.UpVector * math.cos(slope),
        folder = folder, pieces = {}, whole = whole == true, light = light, outline = nil, gui = gui, lines = {},
        camera = camera, field = camera.FieldOfView, written = nil,
    }
    playing = current
    if current.reduced then
        return
    end
    current.lines = {
        addLine(gui, VIOLET, 0.55, 0.075, 1), addLine(gui, EMBER, 0.1, 0.022, 2), addLine(gui, WHITE, 0, 0.009, 3),
    }
    for _, model in models do
        copy(current, model)
    end
    cut(current)
    local outline = Instance.new("Highlight")
    outline.FillColor = WHITE
    outline.OutlineColor = EMBER
    -- Seen through the player, who usually stands in front of it.
    outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    outline.Adornee = victim or folder
    outline.Parent = folder
    current.outline = outline
end

-- Once per frame. Returns how fast the player's own body moves, from 0 to 1.
local function step(now: number): number
    local current = playing
    if not current then
        return 1
    end
    local look = FinishMotion.sample(now - current.startedAt, current.reduced)
    if now - current.startedAt >= FinishMotion.SECONDS then
        stop()
        return 1
    end
    local light, dark = current.light, look.dark
    light.TintColor = WHITE:Lerp(TINT, dark)
    light.Brightness = BRIGHTNESS * dark
    light.Contrast = CONTRAST * dark
    light.Saturation = SATURATION * dark
    local camera = current.camera
    if not current.reduced and (current.written == nil or math.abs(camera.FieldOfView - (current.written :: number)) < 0.01) then
        camera.FieldOfView = current.field - ZOOM * look.zoom
        current.written = camera.FieldOfView
    end
    local size = camera.ViewportSize
    local point = camera:WorldToViewportPoint(current.at)
    local middle = if point.Z > 0 then Vector2.new(point.X, point.Y) else size / 2
    for _, line in current.lines do
        line.frame.Visible = look.slash > 0.01
        line.frame.Position = UDim2.fromOffset(middle.X, middle.Y)
        line.frame.Size = UDim2.fromOffset(size.X * 1.5 * look.reach, size.Y * line.height * look.slash)
    end
    local outline = current.outline
    if outline then
        local glow = FinishMotion.piece(look.clock, 1).glow
        -- White-hot with the slash, then ember.
        outline.FillColor = EMBER:Lerp(WHITE, look.slash)
        outline.FillTransparency = 1 - (0.45 + 0.5 * look.slash) * glow
        outline.OutlineTransparency = 1 - glow
    end
    if not current.whole then
        for _, item in current.pieces do
            local moved = FinishMotion.piece(look.clock, item.side)
            local offset = item.away * moved.across + item.out * moved.out - Vector3.yAxis * moved.fall
            item.part.CFrame = CFrame.new(offset) * item.frame * CFrame.fromAxisAngle(item.turn, math.rad(moved.turn))
            item.part.Transparency = item.transparency + (1 - item.transparency) * moved.fade
        end
    end
    return look.speed
end

local function isPlaying(): boolean
    return playing ~= nil
end

return table.freeze({ start = start, step = step, stop = stop, isPlaying = isPlaying })
