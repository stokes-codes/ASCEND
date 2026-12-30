--!strict
-- Builds the solid room of Floors 2 to 5, which each player's screen covers with the uploaded one, and the whole room of
-- every floor above, from RoomPlans.
local CollectionService = game:GetService("CollectionService")

local FloorPlans = require("../FloorPlans")
local RoomMix = require("../RoomMix")
local RoomMoods = require("../RoomMoods")
local RoomPlans = require("../RoomPlans")
local Greybox = require("./Greybox")

-- Matches the entrance height of Floor 1.
local STAND_HEIGHT = 3.5
-- The walls that keep players on the bridge. A Cantor sees and shoots through them (Enemies/Roblox/EnemyRuntime).
local UNSEEN_WALL, UNSEEN = "AscendUnseenWall", "^BridgeEdge"
local STONE = Color3.fromRGB(58, 54, 68)

local function vector(p: { number }): Vector3
    return Vector3.new(p[1], p[2], p[3])
end

local function rgb(c: { number }): Color3
    return Color3.fromRGB(c[1], c[2], c[3])
end

-- What each realm is made of: Ashen Forge, Crimson Abyss, Shattered Realm, Fallen Kingdom.
local MATERIALS: { { [string]: Enum.Material } } = {
    { stone = Enum.Material.Basalt, trim = Enum.Material.Brick, metal = Enum.Material.CorrodedMetal },
    { stone = Enum.Material.Marble, trim = Enum.Material.Slate, metal = Enum.Material.Metal },
    { stone = Enum.Material.Slate, trim = Enum.Material.Rock, metal = Enum.Material.Metal },
    { stone = Enum.Material.Limestone, trim = Enum.Material.Marble, metal = Enum.Material.Metal },
}
local LAMP_RANGE, LAMP_BRIGHTNESS = 34, 1.6

local function arenaOf(model: Model, origin: Vector3, entry: { number }, spawns: { { number } }): Greybox.Arena
    local entrance = origin + vector(entry) + Vector3.yAxis * STAND_HEIGHT
    local spawnPoints: { Vector3 } = {}
    for _, spawn in spawns do
        table.insert(spawnPoints, origin + vector(spawn))
    end
    return { model = model, entrance = CFrame.lookAt(entrance, entrance - Vector3.zAxis), spawnPoints = spawnPoints }
end

local function createMixed(floor: number, plan: RoomPlans.Plan, origin: Vector3, parent: Instance): Greybox.Arena
    local mix = RoomMix.of(floor) :: RoomMix.Mix
    local mood, materials = RoomMoods[mix.mood], MATERIALS[mix.realm]
    local model = Instance.new("Model")
    model.Name = "Room" .. floor
    model.WorldPivot = CFrame.new(origin)
    -- The player's screen sets its light by these.
    model:SetAttribute("Ambient", rgb(mood.ambient))
    model:SetAttribute("Haze", rgb(mood.haze))
    local function addPart(part: BasePart, size: { number }, place: CFrame, look: string)
        part.Anchored = true
        part.Size = vector(size)
        part.CFrame = CFrame.new(origin) * place
        part.Color = rgb((mood :: any)[look])
        part.Material = if look == "glow" then Enum.Material.Neon else materials[look] or Enum.Material.Fabric
        part.Parent = model
    end
    for _, solid in plan.solids do
        local part: BasePart = if solid.ramp then Instance.new("WedgePart") else Instance.new("Part")
        part.Name = solid.name
        addPart(part, solid.size, CFrame.new(vector(solid.at)) * CFrame.Angles(0, math.rad(solid.turn), 0), solid.look)
    end
    for _, piece in plan.decor do
        local part = Instance.new("Part")
        part.Name = "Decor"
        part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
        part.CastShadow = piece.look ~= "glow"
        addPart(part, piece.size, CFrame.new(vector(piece.at)) * CFrame.Angles(0, math.rad(piece.turn), math.rad(piece.tilt)), piece.look)
    end
    for _, at in plan.lamps do
        local holder = Instance.new("Attachment")
        local light = Instance.new("PointLight")
        light.Color = rgb(mood.glow)
        light.Range = LAMP_RANGE
        light.Brightness = LAMP_BRIGHTNESS
        light.Parent = holder
        holder.Parent = model:FindFirstChild("Floor")
        holder.WorldPosition = origin + vector(at)
    end
    model.Parent = parent
    return arenaOf(model, origin, plan.entry, plan.spawns)
end

-- `origin` is the top of the floor in the middle of the room.
local function create(floor: number, origin: Vector3, parent: Instance): Greybox.Arena
    local mixed = RoomPlans.of(floor)
    if mixed then
        return createMixed(floor, mixed, origin, parent)
    end
    local plan = FloorPlans[floor]
    local model = Instance.new("Model")
    model.Name = "Floor" .. floor
    model.WorldPivot = CFrame.new(origin)
    for _, solid in plan.solids do
        local part: BasePart = if solid.ramp then Instance.new("WedgePart") else Instance.new("Part")
        part.Name = solid.name
        part.Anchored = true
        part.Size = vector(solid.size)
        part.CFrame = CFrame.new(origin + vector(solid.at)) * CFrame.Angles(0, math.rad(solid.turn), 0)
        part.Color = STONE
        part.Material = Enum.Material.Slate
        if string.find(solid.name, UNSEEN) then
            CollectionService:AddTag(part, UNSEEN_WALL)
        end
        part.Parent = model
    end
    model.Parent = parent

    return arenaOf(model, origin, plan.entry, plan.spawns)
end

return table.freeze({ create = create })
