--!strict
-- Builds the plain solid room of Floors 2 to 5. Each player's screen covers it with the uploaded room.
local CollectionService = game:GetService("CollectionService")

local FloorPlans = require("../FloorPlans")
local Greybox = require("./Greybox")

-- Matches the entrance height of Floor 1.
local STAND_HEIGHT = 3.5
-- The walls that keep players on the bridge. A Cantor sees and shoots through them (Enemies/Roblox/EnemyRuntime).
local UNSEEN_WALL, UNSEEN = "AscendUnseenWall", "^BridgeEdge"
local STONE = Color3.fromRGB(58, 54, 68)

local function vector(p: { number }): Vector3
    return Vector3.new(p[1], p[2], p[3])
end

-- `origin` is the top of the floor in the middle of the room.
local function create(floor: number, origin: Vector3, parent: Instance): Greybox.Arena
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

    local entrance = origin + vector(plan.entry) + Vector3.yAxis * STAND_HEIGHT
    local spawnPoints: { Vector3 } = {}
    for _, spawn in plan.spawns do
        table.insert(spawnPoints, origin + vector(spawn))
    end
    return { model = model, entrance = CFrame.lookAt(entrance, entrance - Vector3.zAxis), spawnPoints = spawnPoints }
end

return table.freeze({ create = create })
