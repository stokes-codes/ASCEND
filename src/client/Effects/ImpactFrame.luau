--!strict
-- The drawn frame of the killing hit: flat silhouettes and speed lines over the whole screen, first black on white,
-- then ember on black. Copies are made when a fight starts, because making them during the hit costs a slow frame.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CloneGuard = require(script.Parent.CloneGuard)

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local EMBER = Color3.fromRGB(255, 84, 30)
local LINES = 60
-- The frame is drawn closer than the game camera, so the two fighters fill it.
local ZOOM = 0.62
-- The view from the side: studs away, and how much further for each stud between the two.
local SIDE_FIELD = 50
local SIDE_DISTANCE = 8
local SIDE_WIDER = 0.6
-- Above the HUD, for an instant.
local DISPLAY_ORDER = 100

-- What is known about the attacker, because the server removes it together with the defeat.
export type Block = { size: Vector3, frame: CFrame }
type Copy = { source: BasePart, part: BasePart }
type Drawing = {
    character: Model, gui: ScreenGui, back: Frame, lines: { Frame }, view: ViewportFrame, camera: Camera,
    copies: { Copy }, blocks: { Part },
}
local drawing: Drawing? = nil

local function flatten(part: BasePart)
    part.Anchored = true
    part.Color = WHITE
    part.Material = Enum.Material.SmoothPlastic
    part.Transparency = 0
    if part:IsA("MeshPart") then
        part.TextureID = ""
    end
    for _, child in part:GetChildren() do
        if child:IsA("SpecialMesh") then
            child.TextureId = ""
        else
            child:Destroy()
        end
    end
end

local function prepare(character: Model)
    local old = drawing
    if old and old.character == character and old.gui.Parent then
        return
    end
    -- Called again with every update of a fight, so it never has to wait.
    local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not playerGui then
        return
    end
    if old then
        old.gui:Destroy()
    end
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDImpactFrame"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = DISPLAY_ORDER
    gui.Enabled = false
    local back = Instance.new("Frame")
    back.Size = UDim2.fromScale(1, 1)
    back.BorderSizePixel = 0
    back.Parent = gui
    local lines: { Frame } = {}
    for _ = 1, LINES do
        local line = Instance.new("Frame")
        line.AnchorPoint = Vector2.new(0.5, 0.5)
        line.BorderSizePixel = 0
        line.ZIndex = 2
        local fade = Instance.new("UIGradient")
        fade.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0), NumberSequenceKeypoint.new(1, 0),
        })
        fade.Parent = line
        line.Parent = gui
        table.insert(lines, line)
    end
    local view = Instance.new("ViewportFrame")
    view.Size = UDim2.fromScale(1, 1)
    view.BackgroundTransparency = 1
    view.Ambient = WHITE
    view.LightColor = BLACK
    view.ZIndex = 3
    local camera = Instance.new("Camera")
    camera.Parent = view
    view.CurrentCamera = camera
    local copies: { Copy } = {}
    for _, item in character:GetDescendants() do
        if item:IsA("BasePart") and item.Transparency < 1 and item.Archivable then
            -- Clone is typed as BasePart, but it returns nil when the source cannot be copied.
            local cloned: any = item:Clone()
            if CloneGuard.usable(item.Archivable, cloned) then
                local part = cloned :: BasePart
                flatten(part)
                part.Parent = view
                table.insert(copies, { source = item, part = part })
            end
        end
    end
    view.Parent = gui
    gui.Parent = playerGui
    drawing = {
        character = character, gui = gui, back = back, lines = lines, view = view, camera = camera,
        copies = copies, blocks = {},
    }
end

-- Speed lines from the edge of the screen towards the hit, in new places for each frame.
local function scatter(current: Drawing, center: Vector2, size: Vector2, color: Color3)
    for index, line in current.lines do
        local angle = (index + math.random() * 0.8) / LINES * 2 * math.pi
        local x, y = math.cos(angle), math.sin(angle)
        -- Each line ends just past the edge of the screen. Roblox does not draw one whose middle is outside.
        local toSide = (if x > 0 then size.X - center.X else center.X) / math.max(math.abs(x), 1e-3)
        local toTop = (if y > 0 then size.Y - center.Y else center.Y) / math.max(math.abs(y), 1e-3)
        local far = math.max(math.min(toSide, toTop), 0) + size.Y * 0.05
        local near = math.min(size.Y * (0.26 + math.random() * 0.14), far * 0.8)
        local middle = center + Vector2.new(x, y) * (near + far) / 2
        line.Position = UDim2.fromOffset(middle.X, middle.Y)
        line.Size = UDim2.fromOffset(far - near, size.Y * (0.003 + math.random() ^ 3 * 0.03))
        line.Rotation = math.deg(angle)
        line.BackgroundColor3 = color
    end
end

-- Seen from the side, so neither fighter hides the other: across the line between them, on the game camera's side.
local function sideView(hero: Vector3, foe: Vector3, eye: CFrame): CFrame
    local between = (foe - hero) * Vector3.new(1, 0, 1)
    local along = if between.Magnitude > 0.1 then between.Unit else eye.LookVector * Vector3.new(1, 0, 1)
    local across = Vector3.yAxis:Cross(along)
    if across:Dot(eye.Position - hero) < 0 then
        across = -across
    end
    local middle = (hero + foe) / 2
    return CFrame.lookAt(middle + across * (SIDE_DISTANCE + between.Magnitude * SIDE_WIDER) + Vector3.yAxis, middle)
end

-- `from` draws it from another place than the game camera, looking at the hit.
local function show(stage: string, root: BasePart, attacker: { Block }, from: CFrame?)
    local current, eye = drawing, Workspace.CurrentCamera
    if not current or not eye then
        return
    end
    local onWhite = stage == "White"
    current.camera.CFrame = from or eye.CFrame
    current.camera.FieldOfView = if from then SIDE_FIELD else eye.FieldOfView * ZOOM
    for _, copy in current.copies do
        copy.part.CFrame = copy.source.CFrame
    end
    for index, block in attacker do
        local part: Part = current.blocks[index] or Instance.new("Part")
        if not current.blocks[index] then
            flatten(part)
            part.Parent = current.view
            current.blocks[index] = part
        end
        part.Size = block.size
        part.CFrame = block.frame
    end
    local ink = if onWhite then BLACK else EMBER
    current.view.ImageColor3 = ink
    current.back.BackgroundColor3 = if onWhite then WHITE else BLACK
    local point, middle = eye:WorldToViewportPoint(root.Position), eye.ViewportSize / 2
    local closer = math.tan(math.rad(eye.FieldOfView / 2)) / math.tan(math.rad(eye.FieldOfView * ZOOM / 2))
    -- Something behind the camera has no place on the screen, so the lines meet in the middle.
    local center = if point.Z > 0 and not from then middle + (Vector2.new(point.X, point.Y) - middle) * closer else middle
    scatter(current, center, eye.ViewportSize, ink)
    current.gui.Enabled = true
end

local function hide()
    local current = drawing
    if current then
        current.gui:Destroy()
        drawing = nil
    end
end

return table.freeze({ prepare = prepare, sideView = sideView, show = show, hide = hide })
