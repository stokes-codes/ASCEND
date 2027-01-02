--!strict
-- The place of the two closing scenes (EndingShots), on this screen only and far away from everything the server built: the
-- top floor without its roof, and the tower from outside at dawn. The hero is a copy, so the real player never moves.
-- Gemini's uploaded models. One that did not load is left out. `close` puts ground and light back.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local EndingShots = require(script.Parent.EndingShots)
local KitLibrary = require(script.Parent.Parent.Art.KitLibrary)

-- High over the tower's floors, which are near the middle of the world.
local PLACE = Vector3.new(0, 1200, 9000)
local ROOM, SEAT, CROWN = "f100_uncrowned_colonnade", "landmark_empty_dais", "landmark_broken_crown"
local TOWER, GATE = "vista_tower", "landmark_heraldic_arch"
local RUINS: { { asset: string, at: Vector3, turn: number, scale: number } } = {
    { asset = "landmark_fallen_colonnade", at = Vector3.new(-34, -1, -34), turn = 24, scale = 1.3 },
    { asset = "wall_sheared_breach", at = Vector3.new(21, -0.8, -26), turn = -18, scale = 1.2 },
    { asset = "col_broken", at = Vector3.new(12, -0.5, -19), turn = 10, scale = 1.2 },
    { asset = "col_broken_crown", at = Vector3.new(-13, -0.5, -17), turn = 70, scale = 1.2 },
    { asset = "landmark_collapsed_viaduct", at = Vector3.new(62, -2, -66), turn = -30, scale = 2 },
}
local MODELS = { ROOM, SEAT, CROWN, TOWER, GATE }
for _, ruin in RUINS do
    table.insert(MODELS, ruin.asset)
end
local TOWER_AT, TOWER_SCALE = Vector3.new(-16, 10, -370), Vector3.new(2.8, 4.4, 2.8)
local TOWER_TOP, TOWER_FOOT = 280, 30
local SEAT_AT = Vector3.new(0, 0, -19)
local CROWN_AT = CFrame.new(1, 0.4, 12.5) * CFrame.Angles(math.rad(-82), math.rad(24), 0)
local CROWN_SCALE = Vector3.one * 0.2
local GOLD = Color3.fromRGB(232, 200, 128)
local DAY, STEP, LAMP = Color3.fromRGB(255, 226, 176), Color3.fromRGB(255, 200, 104), Color3.fromRGB(255, 176, 92)
-- Roblox's own walk fits this speed.
local WALK_SPEED = 14
-- The ground: a middle and a radius each.
local GROUND = 220
local HILLS: { { at: Vector3, radius: number, material: Enum.Material } } = {
    { at = Vector3.new(-16, -92, -370), radius = 124, material = Enum.Material.Rock },
    { at = Vector3.new(-150, -84, -150), radius = 100, material = Enum.Material.Grass },
    { at = Vector3.new(150, -96, -190), radius = 110, material = Enum.Material.Grass },
}
local AIR = Enum.Material.Air
-- Towards the sun the ground ends, and there is the sea, with dark land on both sides of the light.
local SHORE, SEA_WIDE, SEA_LONG = 36, 1400, 900
local LAND: { { turn: number, far: number, radius: number, down: number } } = {
    { turn = 24, far = 560, radius = 150, down = -112 },
    { turn = 36, far = 430, radius = 130, down = -78 },
    { turn = -22, far = 600, radius = 160, down = -126 },
    { turn = -38, far = 400, radius = 120, down = -66 },
}
-- Rays into the hall: how far to the side and up each one ends, and how wide.
local RAYS = { { -24, 6, 7 }, { -15, 0, 5 }, { -7, 9, 8 }, { 0, 1, 9 }, { 8, 8, 6 }, { 16, 0, 7 }, { 25, 5, 5 } }
local MOTE = "rbxasset://textures/particles/sparkles_main.dds"

local HALL_LIGHT: { [string]: any } = {
    ClockTime = 6.1, GeographicLatitude = 20, Brightness = 1.3, Ambient = Color3.fromRGB(112, 104, 134), OutdoorAmbient = Color3.fromRGB(112, 104, 134),
    EnvironmentDiffuseScale = 0.25, EnvironmentSpecularScale = 0.2,
}
local DAWN_LIGHT: { [string]: any } = {
    ClockTime = 6.3, GeographicLatitude = 20, Brightness = 3, Ambient = Color3.fromRGB(128, 108, 124), OutdoorAmbient = Color3.fromRGB(150, 124, 138),
    EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 0.4,
}
local AIR_LOOK: { [string]: any } = {
    Color = Color3.fromRGB(255, 196, 160), Decay = Color3.fromRGB(214, 120, 120), Density = 0.34, Haze = 1.7, Glare = 0.6, Offset = 0.4,
}
local GRADE: { [string]: any } = { Contrast = 0.06, Saturation = 0.04, TintColor = Color3.fromRGB(255, 236, 222) }

export type Stage = { frame: CFrame, step: (age: number) -> (), close: () -> () }

local function vector3(p: vector): Vector3
    return Vector3.new(p.x, p.y, p.z)
end

local function make(parent: Instance, size: Vector3, color: Color3): Part
    local part = Instance.new("Part")
    part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
    part.Material, part.Color, part.Size = Enum.Material.Neon, color, size
    part.Parent = parent
    return part
end

-- Remembers what was there, and puts it back in the opposite order.
local function newLight(): ((Instance?, { [string]: any }) -> (), () -> ())
    local before: { { item: Instance, name: string, value: any } } = {}
    local known: { [string]: boolean } = {}
    return function(item, values)
        if not item then
            return
        end
        for name, value in values do
            local key = item.Name .. name
            if not known[key] then
                known[key] = true
                table.insert(before, { item = item, name = name, value = (item :: any)[name] })
            end
            (item :: any)[name] = value
        end
    end, function()
        for index = #before, 1, -1 do
            local old = before[index];
            (old.item :: any)[old.name] = old.value
        end
    end
end

-- What the player wears, without anything that acts by itself.
local function copyHero(character: Model, parent: Instance): (Model?, BasePart?, number)
    local archivable = character.Archivable
    character.Archivable = true
    local copy = character:Clone()
    character.Archivable = archivable
    local root = if copy then copy:FindFirstChild("HumanoidRootPart") else nil
    local humanoid = if copy then copy:FindFirstChildOfClass("Humanoid") else nil
    if not copy or not root or not root:IsA("BasePart") or not humanoid then
        return nil, nil, 0
    end
    for _, item in copy:GetDescendants() do
        if item:IsA("LuaSourceContainer") or item:IsA("BillboardGui") or item:IsA("Sound") then
            item:Destroy()
        elseif item:IsA("BasePart") then
            item.CanCollide, item.CanQuery, item.CanTouch, item.Anchored = false, false, false, item == root
            item.LocalTransparencyModifier = 0
        elseif item:IsA("Motor6D") then
            item.Transform = CFrame.identity
        end
    end
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    humanoid.EvaluateStateMachine = false
    copy.Name = "ASCENDHero"
    copy.Parent = parent
    return copy, root, humanoid.HipHeight + root.Size.Y / 2
end

-- Roblox's own movement, as this body has it.
local function track(character: Model, copy: Model, kind: string): AnimationTrack?
    local animate = character:FindFirstChild("Animate")
    local group = animate and animate:FindFirstChild(kind)
    local animation = group and group:FindFirstChildOfClass("Animation")
    local humanoid = copy:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if not animation or not animator then
        return nil
    end
    local ok, made = pcall(animator.LoadAnimation, animator, animation)
    return if ok then made else nil
end

-- Yields. Worth calling while the player still decides.
local function load()
    KitLibrary.loadAll(MODELS)
end

local function shape(frame: CFrame, fill: boolean)
    local terrain = Workspace.Terrain
    local outside = frame * CFrame.new(EndingShots.OUTSIDE, 0, 0)
    terrain:FillBlock(outside * CFrame.new(0, -8, -100), Vector3.new(GROUND * 2, 16, GROUND * 2), if fill then Enum.Material.Grass else AIR)
    for _, hill in HILLS do
        terrain:FillBall(outside * hill.at, hill.radius + (if fill then 0 else 8), if fill then hill.material else AIR)
    end
    local toSun = outside * CFrame.Angles(0, math.rad(EndingShots.SUN), 0)
    local sea = toSun * CFrame.new(0, 0, -SHORE - SEA_LONG / 2)
    terrain:FillBlock(sea, Vector3.new(SEA_WIDE, 120, SEA_LONG), AIR)
    if fill then
        terrain:FillBlock(sea * CFrame.new(0, -12, 0), Vector3.new(SEA_WIDE, 12, SEA_LONG), Enum.Material.Water)
    end
    for _, land in LAND do
        local at = (toSun * CFrame.Angles(0, math.rad(land.turn), 0) * CFrame.new(0, land.down, -land.far)).Position
        terrain:FillBall(at, land.radius + (if fill then 0 else 8), if fill then Enum.Material.Rock else AIR)
    end
end

-- Gold dust in the air, in a box around `at`.
local function motes(parent: Instance, at: CFrame, size: Vector3, rate: number)
    local box = make(parent, size, DAY)
    box.Transparency, box.CFrame = 1, at
    local dust = Instance.new("ParticleEmitter")
    dust.Texture, dust.Color = MOTE, ColorSequence.new(DAY, STEP)
    dust.Shape, dust.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
    dust.LightEmission, dust.LightInfluence, dust.Rate = 1, 0, rate
    dust.Lifetime, dust.Speed = NumberRange.new(4, 7), NumberRange.new(0.3, 1.2)
    dust.Acceleration, dust.SpreadAngle = Vector3.new(0, 0.15, 0), Vector2.new(180, 180)
    dust.Size = NumberSequence.new(0.14)
    dust.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.25), NumberSequenceKeypoint.new(1, 1),
    })
    dust.Parent = box
end

local function new(ending: EndingShots.Ending, character: Model): Stage
    local put, restore = newLight()
    local folder = Instance.new("Folder")
    folder.Name = "ASCENDEndingStage"
    -- The morning has to be where the hero turns to.
    put(Lighting, DAWN_LIGHT)
    local sun = Lighting:GetSunDirection() * Vector3.new(1, 0, 1)
    local toSun = if sun.Magnitude > 0.01 then CFrame.lookAlong(Vector3.zero, sun) else CFrame.identity
    local frame = toSun * CFrame.Angles(0, math.rad(-EndingShots.SUN), 0) + PLACE
    local outside = frame * CFrame.new(EndingShots.OUTSIDE, 0, 0)

    -- The top floor would be seen from outside.
    local hall = Instance.new("Folder")
    KitLibrary.place(ROOM, frame, hall)
    KitLibrary.place(SEAT, frame * CFrame.new(SEAT_AT), hall)
    for _, part in KitLibrary.place(CROWN, frame * CROWN_AT, hall, CROWN_SCALE) do
        -- It is a stone landmark elsewhere. Here it is his crown.
        part:ClearAllChildren()
        part.Material, part.Color, part.Reflectance = Enum.Material.Metal, GOLD, 0.15
    end
    -- The way down is dark.
    local stairs = make(hall, Vector3.new(16, 20, 0.4), Color3.fromRGB(8, 6, 14))
    stairs.Material, stairs.CFrame = Enum.Material.SmoothPlastic, frame * CFrame.new(0, 9, 55.4)
    local gleam = make(hall, Vector3.one * 0.2, DAY)
    gleam.Transparency, gleam.CFrame = 1, frame * CFrame.new(1.5, 3.4, 14)
    local gleamLight = Instance.new("PointLight")
    gleamLight.Color, gleamLight.Range, gleamLight.Brightness = DAY, 9, 4
    gleamLight.Parent = gleam
    KitLibrary.place(TOWER, outside * CFrame.new(TOWER_AT), folder, TOWER_SCALE)
    KitLibrary.place(GATE, outside * CFrame.new(0, -0.6, -15), folder)
    for _, ruin in RUINS do
        KitLibrary.place(ruin.asset, outside * CFrame.new(ruin.at) * CFrame.Angles(0, math.rad(ruin.turn), 0), folder, Vector3.one * ruin.scale)
    end
    shape(frame, true)

    -- The light at the end of the steps, and the same light in the gate outside.
    for index = 0, 15 do
        local ring = make(hall, Vector3.new(0.1, 24 + index * 1.8, 24 + index * 1.8), DAY)
        ring.Shape = Enum.PartType.Cylinder
        ring.Transparency = if index == 0 then 0.3 else 0.87 + 0.007 * index
        ring.CFrame = frame * CFrame.new(0, 21, -38 - index * 0.12) * CFrame.Angles(0, math.rad(90), 0)
    end
    -- Two points of each ray: in the light, and on the floor of the hall.
    local source = make(hall, Vector3.one * 0.2, DAY)
    source.Transparency, source.CFrame = 1, frame * CFrame.new(0, 22, -37)
    for _, ray in RAYS do
        local from, to = Instance.new("Attachment"), Instance.new("Attachment")
        from.Position, to.Position = Vector3.new(ray[1] * 0.25, 2, 0), Vector3.new(ray[1], ray[2] - 22, 42)
        from.Parent, to.Parent = source, source
        local beam = Instance.new("Beam")
        beam.Attachment0, beam.Attachment1, beam.FaceCamera = from, to, true
        beam.Width0, beam.Width1, beam.Color = 2, ray[3], ColorSequence.new(DAY)
        beam.LightEmission, beam.LightInfluence, beam.Segments = 1, 0, 1
        beam.Transparency = NumberSequence.new(0.84, 1)
        beam.Parent = source
    end
    motes(hall, frame * CFrame.new(0, 9, -6), Vector3.new(26, 18, 40), 26)
    motes(folder, outside * CFrame.new(4, 6, 6), Vector3.new(50, 12, 50), 40)
    local shine = Instance.new("SurfaceLight")
    -- Nearer than the disc: Roblox leaves out a light that is far from the camera.
    local window = make(hall, Vector3.new(8, 12, 0.1), DAY)
    window.Transparency, window.CFrame = 1, frame * CFrame.new(0, 12, -22)
    shine.Face, shine.Angle, shine.Range, shine.Brightness, shine.Color = Enum.NormalId.Back, 150, 60, 1.3, DAY
    shine.Parent = window
    local door = make(folder, Vector3.new(6.4, 13, 0.3), DAY)
    door.CFrame = outside * CFrame.new(0, 6, -15)
    local doorShine = shine:Clone()
    doorShine.Range, doorShine.Parent = 30, door
    local treads: { Part } = {}
    for index = 1, if ending.steps then EndingShots.TREADS else 0 do
        local tread = make(hall, Vector3.new(5, 0.22, EndingShots.TREAD_DEEP * 0.86), STEP)
        tread.CFrame = frame * CFrame.new(vector3(EndingShots.treadAt(index)) - Vector3.yAxis * 0.11)
        tread.Transparency = 1
        treads[index] = tread
    end
    local lamp: Part? = nil
    if ending.lamp then
        local made = make(folder, Vector3.one * 9, LAMP)
        made.Shape = Enum.PartType.Ball
        local light = Instance.new("PointLight")
        light.Color, light.Range, light.Brightness = LAMP, 60, 6
        light.Parent = made
        lamp = made
    end

    -- A sky, an air and a grade of its own. Roblox draws the first it finds, so the others wait.
    local others: { Instance } = {}
    for _, item in Lighting:GetChildren() do
        if item:IsA("Sky") or item:IsA("Atmosphere") or item:IsA("ColorCorrectionEffect")
            or item:IsA("BloomEffect") or item:IsA("SunRaysEffect") then
            item.Parent = nil
            table.insert(others, item)
        end
    end
    local sky, air, grade = Instance.new("Sky"), Instance.new("Atmosphere"), Instance.new("ColorCorrectionEffect")
    sky.SunAngularSize, sky.MoonAngularSize = 18, 0
    put(air, AIR_LOOK)
    put(grade, GRADE)
    local bloom, rays = Instance.new("BloomEffect"), Instance.new("SunRaysEffect")
    bloom.Intensity, bloom.Size, bloom.Threshold = 0.5, 36, 1.4
    rays.Intensity, rays.Spread = 0.12, 0.7
    bloom.Parent, rays.Parent = Lighting, Lighting
    local clouds = Instance.new("Clouds")
    clouds.Cover, clouds.Density, clouds.Color = 0.62, 0.35, Color3.fromRGB(255, 214, 196)
    clouds.Parent = Workspace.Terrain
    sky.Parent, air.Parent, grade.Parent = Lighting, Lighting, Lighting
    folder.Parent = Workspace
    local copy, root, height = copyHero(character, folder)
    local walk = if copy then track(character, copy, "walk") else nil
    local idle = if copy then track(character, copy, "idle") else nil
    if idle then
        idle:Play(0)
    end

    -- Roblox rounds the ground, so its height is measured.
    local ground = RaycastParams.new()
    ground.FilterType, ground.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { Workspace.Terrain }
    local function groundAt(at: Vector3): number
        local hit = Workspace:Raycast(at + Vector3.yAxis * 30, Vector3.yAxis * -60, ground)
        return if hit then hit.Position.Y - at.Y else 0
    end

    return {
        frame = frame,
        step = function(age)
            local isInside = age < ending.leaves
            put(Lighting, if isInside then HALL_LIGHT else DAWN_LIGHT)
            hall.Parent = if isInside then folder else nil
            local hero = EndingShots.heroAt(ending, age)
            if root then
                local at = vector3(hero.at)
                local rise = height + (if not isInside then groundAt(frame * at) else 0)
                root.CFrame = frame * CFrame.new(at + Vector3.yAxis * rise) * CFrame.Angles(0, math.rad(hero.yaw), 0)
            end
            if walk then
                if hero.speed > 0 and not walk.IsPlaying then
                    walk:Play(0.2)
                elseif hero.speed == 0 and walk.IsPlaying then
                    walk:Stop(0.25)
                end
                walk:AdjustSpeed(hero.speed / WALK_SPEED)
            end
            for index, tread in treads do
                tread.Transparency = 1 - 0.85 * EndingShots.litAt(ending, index, age)
            end
            if lamp then
                local y = TOWER_TOP + (TOWER_FOOT - TOWER_TOP) * EndingShots.lampAt(ending, age)
                lamp.CFrame = outside * CFrame.new(TOWER_AT.X, y, TOWER_AT.Z + 60)
            end
        end,
        close = function()
            folder:Destroy()
            shape(frame, false)
            restore()
            for _, item in { sky, air, grade, bloom, rays, clouds, hall } :: { Instance } do
                item:Destroy()
            end
            for _, item in others do
                item.Parent = Lighting
            end
        end,
    }
end

return table.freeze({ load = load, new = new })
