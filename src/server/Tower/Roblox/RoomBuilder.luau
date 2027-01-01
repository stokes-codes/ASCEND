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
-- Flames are paler than what burns, or a whole room turns into one color.
local LAMP_RANGE, LAMP_BRIGHTNESS, LAMP_PALE = 32, 1.1, 0.35
-- The light from above, against the color of the flames. One for each realm. Any stronger and it bleaches bone and iron.
local BEAMS = { Color3.fromRGB(164, 182, 222), Color3.fromRGB(206, 170, 206), Color3.fromRGB(170, 190, 236), Color3.fromRGB(236, 222, 190) }
local BEAM_RANGE, BEAM_BRIGHTNESS = 58, 0.8

local function arenaOf(model: Model, origin: Vector3, entry: { number }, spawns: { { number } }): Greybox.Arena
    local entrance = origin + vector(entry) + Vector3.yAxis * STAND_HEIGHT
    local spawnPoints: { Vector3 } = {}
    for _, spawn in spawns do
        table.insert(spawnPoints, origin + vector(spawn))
    end
    return { model = model, entrance = CFrame.lookAt(entrance, entrance - Vector3.zAxis), spawnPoints = spawnPoints }
end

type Look = { name: string, realm: number, mood: string }

local function createPlanned(kind: Look, plan: RoomPlans.Plan, origin: Vector3, parent: Instance): Greybox.Arena
    local mood, materials = RoomMoods[kind.mood], MATERIALS[kind.realm]
    local model = Instance.new("Model")
    model.Name = kind.name
    model.WorldPivot = CFrame.new(origin)
    -- The player's screen sets its light by these.
    model:SetAttribute("Ambient", rgb(mood.ambient))
    model:SetAttribute("Haze", rgb(mood.haze))
    model:SetAttribute("Tint", rgb(mood.trim))
    -- What the player's screen puts over the blocks.
    model:SetAttribute("Whole", plan.whole)
    if plan.landmark then
        model:SetAttribute("Landmark", plan.landmark.asset)
        model:SetAttribute("LandmarkAt", vector(plan.landmark.at))
    end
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
        part.Name = if piece.plain then "Plain" elseif piece.torch then "Torch" else "Decor"
        part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
        part.CastShadow = piece.look ~= "glow"
        addPart(part, piece.size, CFrame.new(vector(piece.at)) * CFrame.Angles(0, math.rad(piece.turn), math.rad(piece.tilt)), piece.look)
    end
    local function addLight(at: { number }, color: Color3, range: number, brightness: number): BasePart
        -- Only the place and the color. The player's screen makes the light: lights that came from the server stayed dark in
        -- Studio, and those of the uploaded rooms, which are made there too, never did.
        local holder = Instance.new("Part")
        holder.Name = "Decor"
        holder.Anchored = true
        holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = false, false, false, false
        holder.Transparency = 1
        holder.Size = Vector3.one * 0.2
        holder.Position = origin + vector(at)
        holder:SetAttribute("Light", color)
        holder:SetAttribute("Range", range)
        holder:SetAttribute("Brightness", brightness)
        holder.Parent = model
        return holder
    end
    for index, at in plan.lamps do
        -- The artist of a whole room chose its colors.
        local own = plan.lampColors and plan.lampColors[index]
        local color = if own then rgb(own) else rgb(mood.glow):Lerp(Color3.new(1, 1, 1), LAMP_PALE)
        addLight(at, color, LAMP_RANGE, LAMP_BRIGHTNESS):SetAttribute("IsLamp", true)
    end
    for _, at in plan.beams do
        addLight(at, BEAMS[kind.realm], BEAM_RANGE, BEAM_BRIGHTNESS)
    end
    -- The player's screen waits for this many before it lights and covers the room.
    model:SetAttribute("Parts", #model:GetChildren())
    model.Parent = parent
    return arenaOf(model, origin, plan.entry, plan.spawns)
end

-- `origin` is the top of the floor in the middle of the room.
local function create(floor: number, origin: Vector3, parent: Instance): Greybox.Arena
    local mixed, mix = RoomPlans.of(floor), RoomMix.of(floor)
    if mixed and mix then
        return createPlanned({ name = "Room" .. floor, realm = mix.realm, mood = mix.mood }, mixed, origin, parent)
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

-- The arena of Limitless.
local function createArena(origin: Vector3, parent: Instance): Greybox.Arena
    return createPlanned({ name = "Limitless", realm = 3, mood = "Void" }, RoomPlans.arena(), origin, parent)
end

-- Tells the player's screen which of Gemini's models this room and the next one need.
local function announce(model: Model, floor: number)
    local ahead = RoomPlans.of(floor + 1)
    model:SetAttribute("Models", table.concat(RoomPlans.models(floor), ","))
    model:SetAttribute("NextModels", table.concat(RoomPlans.models(floor + 1), ","))
    model:SetAttribute("NextIsWhole", ahead ~= nil and ahead.whole ~= nil)
end

return table.freeze({ create = create, createArena = createArena, announce = announce })
