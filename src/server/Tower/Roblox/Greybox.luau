--!strict
-- Placeholder Sanctuary and Floor 1 arena (Cinder Landing), built from parts. South is +Z.
-- Sizes come from docs/SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md.
local CHARCOAL = Color3.fromRGB(38, 36, 42)
local ARENA_FLOOR = Color3.fromRGB(72, 69, 76)
local GOLD = Color3.fromRGB(196, 150, 62)
local PURPLE = Color3.fromRGB(150, 110, 220)
local WALL_HEIGHT = 16
-- Above a standing player's feet by enough that the character drops onto the floor.
local STAND_HEIGHT = 3.5

export type Arena = { model: Model, entrance: CFrame, spawnPoints: { Vector3 } }

local function style(part: BasePart, name: string, size: Vector3, position: Vector3, color: Color3, parent: Instance)
    part.Name = name
    part.Anchored = true
    part.Size = size
    part.Position = position
    part.Color = color
    part.Material = Enum.Material.Slate
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = parent
end

local function addPart(name: string, size: Vector3, position: Vector3, color: Color3, parent: Instance): Part
    local part = Instance.new("Part")
    style(part, name, size, position, color, parent)
    return part
end

-- A floor whose top is at `origin`, with a wall along each edge.
local function addRoom(model: Model, origin: Vector3, width: number, depth: number, floorColor: Color3)
    addPart("Floor", Vector3.new(width, 2, depth), origin - Vector3.yAxis, floorColor, model)
    for _, side in { -1, 1 } do
        local alongX = Vector3.new(0, WALL_HEIGHT / 2, side * (depth / 2 + 1))
        local alongZ = Vector3.new(side * (width / 2 + 1), WALL_HEIGHT / 2, 0)
        addPart("Wall", Vector3.new(width + 4, WALL_HEIGHT, 2), origin + alongX, CHARCOAL, model)
        addPart("Wall", Vector3.new(2, WALL_HEIGHT, depth), origin + alongZ, CHARCOAL, model)
    end
end

local function createSanctuary(origin: Vector3, parent: Instance): SpawnLocation
    local model = Instance.new("Model")
    model.Name = "Sanctuary"
    addRoom(model, origin, 40, 40, CHARCOAL)
    for _, side in { -1, 1 } do
        addPart("Trim", Vector3.new(40, 0.4, 0.4), origin + Vector3.new(0, 0.2, side * 19.8), GOLD, model)
        addPart("Trim", Vector3.new(0.4, 0.4, 40), origin + Vector3.new(side * 19.8, 0.2, 0), GOLD, model)
        addPart("TowerGate", Vector3.new(1.5, 11, 1.5), origin + Vector3.new(side * 4, 5.5, -19), GOLD, model)
    end
    addPart("TowerGate", Vector3.new(9.5, 1.5, 1.5), origin + Vector3.new(0, 11.7, -19), GOLD, model)
    local keeper = addPart("Keeper", Vector3.new(2, 6, 2), origin + Vector3.new(-9, 3, -8), PURPLE, model)
    local light = Instance.new("PointLight")
    light.Color = PURPLE
    light.Range = 45
    light.Parent = keeper

    local pad = Instance.new("SpawnLocation")
    style(pad, "SpawnPad", Vector3.new(8, 0.4, 8), origin + Vector3.new(0, 0.2, 10), GOLD, model)
    pad.Neutral = true
    pad.Duration = 0
    model.Parent = parent
    return pad
end

local function createArena(origin: Vector3, parent: Instance): Arena
    local model = Instance.new("Model")
    model.Name = "CinderLanding"
    addRoom(model, origin, 80, 60, ARENA_FLOOR)
    for _, side in { -1, 1 } do
        -- Taller than a Stalker's root, so they break a lunge, but lower than its head.
        addPart("Pillar", Vector3.new(6, 4.5, 6), origin + Vector3.new(side * 13, 2.25, 0), CHARCOAL, model)
        addPart("SouthGate", Vector3.new(1.5, 11, 0.5), origin + Vector3.new(side * 4, 5.5, 29.7), GOLD, model)
    end
    model.Parent = parent

    local entrance = origin + Vector3.new(0, STAND_HEIGHT, 24)
    local spawnPoints: { Vector3 } = {}
    for _, offset in {
        Vector3.new(-24, 0, -22),
        Vector3.new(0, 0, -24),
        Vector3.new(24, 0, -22),
        Vector3.new(-34, 0, -6),
        Vector3.new(34, 0, -6),
    } do
        table.insert(spawnPoints, origin + offset)
    end
    return { model = model, entrance = CFrame.lookAt(entrance, entrance - Vector3.zAxis), spawnPoints = spawnPoints }
end

return table.freeze({ createSanctuary = createSanctuary, createArena = createArena })
