--!strict
-- Loads the uploaded rooms of Floors 2 to 5 and shows one at a time. Everything here is for show: the server owns the
-- floors, walls and ramps a player stands on. A room that does not load leaves the greybox visible.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local PhysicsService = game:GetService("PhysicsService")

local FloorLayout = require(script.Parent.FloorLayout)
local Surfaces = script.Parent:WaitForChild("FloorSurfaces")

local ATTEMPTS = 3
local AT_ONCE = 8
local SPOT_RANGE, LAMP_RANGE = 60, 45
-- The game camera only stops at walls that collide. In this group they stop the camera and never a player.
local CAMERA_WALLS = "CameraWalls"

local rooms: { [number]: Model } = {}
local shown: Model? = nil

local function vector(p: { number }): Vector3
    return Vector3.new(p[1], p[2], p[3])
end

local function try<T>(load: () -> T): T?
    for attempt = 1, ATTEMPTS do
        local ok, result = pcall(load)
        if ok then
            return result
        end
        if attempt == ATTEMPTS then
            warn("[ASCEND] Floor not loaded: " .. tostring(result))
        else
            task.wait(attempt)
        end
    end
    return nil
end

local function loadTextures(floor: FloorLayout.Floor): boolean
    local wanted: { Instance } = {}
    for _, look in floor.looks do
        if look.surface then
            table.insert(wanted, Surfaces:FindFirstChild(look.surface) :: Instance)
        end
    end
    return try(function(): boolean
        local failed: string? = nil
        ContentProvider:PreloadAsync(wanted, function(id: string, status: Enum.AssetFetchStatus)
            if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
                failed = id
            end
        end)
        assert(not failed, `texture {failed}`)
        return true
    end) == true
end

local function loadPiece(floor: FloorLayout.Floor, piece: FloorLayout.Piece): MeshPart?
    local look = floor.looks[piece.look]
    local part = try(function(): MeshPart
        return (AssetService :: any):CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. piece.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
    end)
    if not part then
        return nil
    end
    part.Name = piece.look
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = not look.glow
    part.Material = if look.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
    local color = look.color
    part.Color = if color then Color3.fromRGB(color[1], color[2], color[3]) else Color3.new(1, 1, 1)
    if look.surface then
        (Surfaces:FindFirstChild(look.surface) :: Instance):Clone().Parent = part
    end
    if piece.wall and PhysicsService:IsCollisionGroupRegistered(CAMERA_WALLS) then
        part.CanCollide = true
        part.CanQuery = true
        part.CollisionGroup = CAMERA_WALLS
    end
    return part
end

-- One piece of any floor, for a room that is mixed from several. Yields. Nil when it does not load.
local single: { [string]: MeshPart } = {}
local textured: { [number]: boolean } = {}
local function loadSingle(number: number, name: string): MeshPart?
    local key = `{number}{name}`
    if not single[key] then
        local floor = FloorLayout.floors[number]
        textured[number] = textured[number] or loadTextures(floor)
        local part = if textured[number] then loadPiece(floor, floor.pieces[name]) else nil
        if part then
            -- Walls keep their blocks, which stop the camera. Pillars and crates are seen through (SeeThrough).
            part.CanCollide, part.CanQuery = false, false
            single[key] = part
        end
    end
    return single[key]
end

local function addLamp(model: Model, lamp: FloorLayout.Lamp)
    local holder = Instance.new("Part")
    holder.Name = lamp.name
    holder.Anchored = true
    holder.CanCollide = false
    holder.CanQuery = false
    holder.CanTouch = false
    holder.Transparency = 1
    holder.Size = Vector3.one * 0.2
    local light: Light
    if lamp.to then
        local spot = Instance.new("SpotLight")
        spot.Face = Enum.NormalId.Front
        spot.Angle = lamp.angle or 90
        spot.Range = SPOT_RANGE
        holder.CFrame = CFrame.lookAt(vector(lamp.at), vector(lamp.to))
        light = spot
    else
        local point = Instance.new("PointLight")
        point.Range = LAMP_RANGE
        holder.CFrame = CFrame.new(vector(lamp.at))
        light = point
    end
    light.Color = Color3.fromHex(lamp.color)
    light.Brightness = lamp.brightness
    light.Shadows = lamp.shadows == true
    light.Parent = holder
    holder.Parent = model
end

-- Yields. True when the whole room is ready to show.
local function load(number: number): boolean
    local floor = FloorLayout.floors[number]
    if rooms[number] then
        return true
    end
    if not floor or not loadTextures(floor) then
        return false
    end
    local templates: { [string]: MeshPart } = {}
    local loading, broken = 0, false
    for name, piece in floor.pieces do
        while loading >= AT_ONCE do
            task.wait()
        end
        loading += 1
        task.spawn(function()
            local part = loadPiece(floor, piece)
            if part then
                templates[name] = part
            else
                broken = true
            end
            loading -= 1
        end)
    end
    while loading > 0 do
        task.wait()
    end
    if broken then
        return false
    end
    local model = Instance.new("Model")
    model.Name = "Floor" .. number
    for _, placed in floor.placed do
        local a = placed.at
        local at = CFrame.new(a[1], a[2], a[3], a[4], a[5], a[6], a[7])
        for _, name in placed.pieces do
            local part = templates[name]:Clone()
            part.CFrame = at * CFrame.new(vector(floor.pieces[name].center))
            part.Parent = model
        end
    end
    for _, lamp in floor.lamps do
        addLamp(model, lamp)
    end
    model.WorldPivot = CFrame.identity
    rooms[number] = model
    return true
end

local function hide()
    if shown then
        shown.Parent = nil
        shown = nil
    end
end

-- `middle` is the top of the floor in the middle of the room. False when the room is not loaded.
local function show(number: number, middle: CFrame): boolean
    local model = rooms[number]
    if shown ~= model then
        hide()
    end
    if not model then
        return false
    end
    model:PivotTo(middle)
    model.Parent = workspace
    shown = model
    return true
end

return table.freeze({ load = load, loadSingle = loadSingle, show = show, hide = hide })
