--!strict
-- Loads Gemini's uploaded models by name and places copies of them, on this screen only. Everything here is for show: no
-- copy collides, is hit by a ray or has weight. A model that does not load leaves what the server built visible.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")

local KitIndex = require(script.Parent.KitIndex)
local Surfaces = script.Parent:WaitForChild("KitSurfaces")

local ATTEMPTS = 3
local AT_ONCE = 6
-- The artist's lights are bright colors. At full strength Neon turns them white or pink.
local GLOW = 0.72

-- One of each piece, by mesh and look: pieces that are the same share one upload.
local templates: { [string]: MeshPart } = {}
local textured: { [string]: boolean } = {}
-- True while it loads, so nobody asks for the same model twice.
local loading: { [string]: boolean } = {}
local ready: { [string]: boolean } = {}
local running = 0

local function vector(p: { number }): Vector3
    return Vector3.new(p[1], p[2], p[3])
end

local function try<T>(what: string, load: () -> T): T?
    for attempt = 1, ATTEMPTS do
        local ok, result = pcall(load)
        if ok then
            return result
        elseif attempt == ATTEMPTS then
            warn(`[ASCEND] {what} not loaded: {result}`)
        else
            task.wait(attempt)
        end
    end
    return nil
end

local function loadTexture(name: string): boolean
    if not textured[name] then
        textured[name] = try(name, function(): boolean
            local failed: string? = nil
            ContentProvider:PreloadAsync({ Surfaces:FindFirstChild(name) :: Instance }, function(id: string, status: Enum.AssetFetchStatus)
                if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
                    failed = id
                end
            end)
            assert(not failed, `texture {failed}`)
            return true
        end) == true
    end
    return textured[name]
end

local function keyOf(piece: KitIndex.Piece): string
    return piece.mesh .. piece.look
end

local function loadPiece(piece: KitIndex.Piece, look: KitIndex.Look): boolean
    local key = keyOf(piece)
    if templates[key] then
        return true
    elseif look.surface and not loadTexture(look.surface) then
        return false
    end
    local part = try(piece.look, function(): MeshPart
        return (AssetService :: any):CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. piece.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box })
    end)
    if not part then
        return false
    end
    part.Name = piece.look
    part.Anchored = true
    part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
    part.CastShadow = not look.glow
    part.DoubleSided = true
    part.Material = if look.glow then Enum.Material.Neon elseif look.metal then Enum.Material.Metal else Enum.Material.SmoothPlastic
    local color = look.color
    local dim = if look.glow then GLOW else 1
    part.Color = if color then Color3.fromRGB(color[1] * dim, color[2] * dim, color[3] * dim) else Color3.new(1, 1, 1)
    if look.surface then
        local surface = (Surfaces:FindFirstChild(look.surface) :: Instance):Clone() :: SurfaceAppearance
        if look.tint then
            surface.Color = Color3.fromRGB(look.tint[1], look.tint[2], look.tint[3])
        end
        surface.Parent = part
    end
    templates[key] = part
    return true
end

-- Yields. True when the whole model is ready to place.
local function load(asset: string): boolean
    local found = KitIndex.find(asset)
    if not found then
        return false
    end
    while loading[asset] do
        task.wait()
    end
    if ready[asset] then
        return true
    end
    loading[asset] = true
    local waiting, broken = 0, false
    for _, piece in found.pieces do
        while running >= AT_ONCE do
            task.wait()
        end
        running += 1
        waiting += 1
        task.spawn(function()
            local ok, done = pcall(loadPiece, piece, found.looks[piece.look])
            broken = broken or not (ok and done)
            running -= 1
            waiting -= 1
        end)
    end
    while waiting > 0 do
        task.wait()
    end
    loading[asset] = nil
    ready[asset] = not broken
    return not broken
end

-- Yields. True when every one of them is ready.
local function loadAll(assets: { string }): boolean
    local waiting, all = 0, true
    for _, asset in assets do
        waiting += 1
        task.spawn(function()
            all = load(asset) and all
            waiting -= 1
        end)
    end
    while waiting > 0 do
        task.wait()
    end
    return all
end

local function isReady(asset: string): boolean
    return ready[asset] == true
end

-- Only after `load`. `at` is where the middle of the model's own space goes. The parts are anchored.
local function place(asset: string, at: CFrame, parent: Instance, scale: Vector3?): { MeshPart }
    local parts: { MeshPart } = {}
    local found = KitIndex.find(asset)
    if not found or not ready[asset] then
        return parts
    end
    local size = scale or Vector3.one
    for name, piece in found.pieces do
        local part = templates[keyOf(piece)]:Clone()
        part.Name = name
        part.Size = vector(piece.size) * size
        part.CFrame = at * CFrame.new(vector(piece.at) * size)
        part.Parent = parent
        table.insert(parts, part)
    end
    return parts
end

return table.freeze({ load = load, loadAll = loadAll, isReady = isReady, place = place })
