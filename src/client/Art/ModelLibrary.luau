--!strict
-- Loads the uploaded models once and hands out copies. Everything here is for show: no copy collides, is hit by a
-- ray or has weight, and none exists on the server. A model that does not load leaves its greybox parts visible.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")

local ModelLayout = require(script.Parent.ModelLayout)
local Surfaces = script.Parent:WaitForChild("Surfaces")

type Plain = { color: Color3, material: Enum.Material }
-- Neon only where the artist's notes ask for it. The lantern and coals stay away from the tell gold.
local PLAIN: { [string]: Plain } = {
    Slate = { color = Color3.fromRGB(42, 40, 51), material = Enum.Material.Slate },
    -- The practice targets: pale enough to stand out from the walls.
    Effigy = { color = Color3.fromRGB(112, 108, 120), material = Enum.Material.Slate },
    -- The guards of the Bastion. Their mesh is painted dark already.
    Guard = { color = Color3.fromRGB(255, 252, 255), material = Enum.Material.Slate },
    Trim = { color = Color3.fromRGB(62, 59, 72), material = Enum.Material.Slate },
    Iron = { color = Color3.fromRGB(43, 38, 36), material = Enum.Material.CorrodedMetal },
    Coals = { color = Color3.fromRGB(168, 52, 26), material = Enum.Material.Neon },
    Lantern = { color = Color3.fromRGB(150, 122, 190), material = Enum.Material.Neon },
    Eyes = { color = Color3.fromRGB(255, 179, 71), material = Enum.Material.Neon },
    Chest = { color = Color3.fromRGB(235, 200, 110), material = Enum.Material.Neon },
    Painted = { color = Color3.fromRGB(255, 255, 255), material = Enum.Material.SmoothPlastic },
    ColdLight = { color = Color3.fromRGB(167, 180, 194), material = Enum.Material.Neon },
    Unlit = { color = Color3.fromRGB(58, 54, 66), material = Enum.Material.SmoothPlastic },
}
local ATTEMPTS = 3

local templates: { [string]: MeshPart } = {}
local surfaces: { [string]: SurfaceAppearance } = {}
local failed: { [string]: string } = {}

local function try<T>(load: () -> T): T?
    for attempt = 1, ATTEMPTS do
        local ok, result = pcall(load)
        if ok then
            return result
        end
        if attempt == ATTEMPTS then
            warn("[ASCEND] Model not loaded: " .. tostring(result))
        else
            task.wait(attempt)
        end
    end
    return nil
end

-- A mesh without its textures would be plain white, so they have to arrive first.
local function surface(set: string): SurfaceAppearance?
    if not surfaces[set] then
        local found = Surfaces:FindFirstChild(set) :: SurfaceAppearance
        local made = try(function(): SurfaceAppearance
            ContentProvider:PreloadAsync({ found }, function(id: string, status: Enum.AssetFetchStatus)
                if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
                    failed[set] = id
                end
            end)
            local id = failed[set]
            failed[set] = nil
            assert(not id, `texture {id} of {set}`)
            return found
        end)
        if not made then
            return nil
        end
        surfaces[set] = made
    end
    return surfaces[set]
end

-- What every copy of a mesh is called.
local function nameOf(mesh: string): string
    return "Model_" .. mesh
end

-- The same shape can be worn in two looks: a living Stalker and a stone one.
local function keyOf(mesh: string, look: string): string
    return mesh .. "/" .. look
end

-- Yields. True when the mesh is ready to copy in this look.
local function load(mesh: string, look: string): boolean
    local key = keyOf(mesh, look)
    if templates[key] then
        return true
    end
    local plain = PLAIN[look]
    local skin = if plain then nil else surface(look)
    if not plain and not skin then
        return false
    end
    local part = try(function(): MeshPart
        return (AssetService :: any):CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. ModelLayout.meshes[mesh]), { CollisionFidelity = Enum.CollisionFidelity.Box })
    end)
    if not part then
        return false
    end
    part.Name = nameOf(mesh)
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Massless = true
    part.DoubleSided = true
    part.Color = if plain then plain.color else Color3.new(1, 1, 1)
    part.Material = if plain then plain.material else Enum.Material.SmoothPlastic
    if skin then
        skin:Clone().Parent = part
    end
    templates[key] = part
    return true
end

local function copy(mesh: string, look: string): MeshPart
    return templates[keyOf(mesh, look)]:Clone()
end

return table.freeze({ load = load, copy = copy, nameOf = nameOf })
