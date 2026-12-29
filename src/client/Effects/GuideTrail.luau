--!strict
-- Arrows on the floor from the player to an enemy, and one over its head. On this screen only.
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local COLOR = Color3.fromRGB(214, 190, 255)
local COUNT, GAP, FIRST, STOP = 5, 1.9, 2.6, 2.4
local FLOW = 3.2
-- Over the name and the health bar.
local OVER_HEAD, BOUNCE = 4, 0.35

export type Trail = { show: (root: BasePart, ground: number, enemy: Model) -> (), hide: () -> () }
type Arrow = { left: Part, right: Part, size: number }

local function newArrow(folder: Folder, size: number): Arrow
    local function bar(): Part
        local part = Instance.new("Part")
        part.Anchored = true
        part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
        part.Material = Enum.Material.Neon
        part.Color = COLOR
        part.Size = Vector3.new(0.26, 0.08, 1) * size
        part.Transparency = 1
        part.Parent = folder
        return part
    end
    return { left = bar(), right = bar(), size = size }
end

-- The tip points along -z of `frame`.
local function place(arrow: Arrow, frame: CFrame, transparency: number)
    for side, part in { [-1] = arrow.left, [1] = arrow.right } do
        part.CFrame = frame * CFrame.Angles(0, side * math.rad(45), 0) * CFrame.new(0, 0, 0.45 * arrow.size)
        part.Transparency = transparency
    end
end

local function new(): Trail
    local folder: Folder? = nil
    local arrows: { Arrow } = {}
    local marker: Arrow? = nil

    local function build(): Folder
        local made = Instance.new("Folder")
        made.Name = "ASCENDGuide"
        for _ = 1, COUNT do
            table.insert(arrows, newArrow(made, 1))
        end
        marker = newArrow(made, 1.3)
        made.Parent = Workspace
        folder = made
        return made
    end

    local function hide()
        if folder then
            folder:Destroy()
            folder, marker = nil, nil
            table.clear(arrows)
        end
    end

    local function show(root: BasePart, ground: number, enemy: Model)
        local body, camera = enemy.PrimaryPart, Workspace.CurrentCamera
        if not body or not camera then
            hide()
            return
        end
        if not folder then
            build()
        end
        local clock = if GuiService.ReducedMotionEnabled then 0 else os.clock()
        local from = Vector3.new(root.Position.X, ground + 0.12, root.Position.Z)
        local way = (body.Position - root.Position) * Vector3.new(1, 0, 1)
        local distance = way.Magnitude
        local direction = if distance > 1e-3 then way.Unit else Vector3.zAxis
        for index, arrow in arrows do
            local along = FIRST + (index - 1 + clock * FLOW / GAP % 1) * GAP
            -- Comes up at the player's feet and is gone at the far end.
            local share = (along - FIRST) / (COUNT * GAP)
            local shown = if along > distance - STOP then 0 else math.sin(share * math.pi) ^ 0.6
            place(arrow, CFrame.lookAlong(from + direction * along, direction), 1 - 0.85 * shown)
        end
        local top = marker
        if top then
            local height = enemy:GetExtentsSize().Y / 2 + OVER_HEAD + math.abs(math.sin(clock * 3)) * BOUNCE
            local at = body.Position + Vector3.yAxis * height
            local toCamera = (camera.CFrame.Position - at) * Vector3.new(1, 0, 1)
            if toCamera.Magnitude > 1e-3 then
                -- Upright, with the tip down and its flat side to the camera.
                place(top, CFrame.fromMatrix(at, toCamera.Unit:Cross(Vector3.yAxis), toCamera.Unit, Vector3.yAxis), 0.1)
            end
        end
    end

    return { show = show, hide = hide }
end

return table.freeze({ new = new })
