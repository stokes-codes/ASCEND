--!strict
-- Fire, lightning and ice for the locked Skill2, Skill3 and Ultimate. Built from parts and engine textures, so it
-- needs no uploaded assets. It only draws: SkillLook says what, and the server decides what is hit.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SkillLook = require(script.Parent.SkillLook)

local TEXTURES = "rbxasset://textures/particles/"
local FIRE, SPARKS, SMOKE = TEXTURES .. "fire_main.dds", TEXTURES .. "fire_sparks_main.dds", TEXTURES .. "smoke_main.dds"
local GLINT = TEXTURES .. "sparkles_main.dds"
local FEET = 2.9
local FADE = 0.3
local HANDS = { "LeftHand", "RightHand", "Left Arm", "Right Arm" }

-- One use of a skill. Everything it makes goes in `folder`, so stopping it removes all of it.
type Cast = {
    look: SkillLook.Look,
    core: Color3,
    main: Color3,
    character: Model,
    root: BasePart,
    aim: Vector3,
    folder: Folder,
    alive: boolean,
    reduced: boolean,
    links: { RBXScriptConnection },
}
type Spray = {
    texture: string, count: number, size: number, speed: number, life: number,
    spread: number?, rise: number?, direction: Vector3?, colors: ColorSequence?, glow: number?,
}

local function rgb(color: SkillLook.Rgb): Color3
    return Color3.fromRGB(color[1], color[2], color[3])
end

local function after(cast: Cast, seconds: number, act: () -> ())
    task.delay(seconds, function()
        if cast.alive then
            act()
        end
    end)
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
    TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

local function addPart(cast: Cast, size: Vector3, frame: CFrame, color: Color3, transparency: number, material: Enum.Material?): Part
    local part = Instance.new("Part")
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = material or Enum.Material.Neon
    part.Size = size
    part.CFrame = frame
    part.Color = color
    part.Transparency = transparency
    part.Parent = cast.folder
    return part
end

local function fade(part: BasePart, seconds: number)
    tween(part, seconds, { Transparency = 1 })
    task.delay(seconds, function()
        part:Destroy()
    end)
end

local function addEmitter(cast: Cast, parent: Instance, spray: Spray): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = spray.texture
    emitter.Color = spray.colors or ColorSequence.new(cast.core, cast.main)
    emitter.LightEmission = spray.glow or 0.9
    emitter.LightInfluence = 0
    emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, spray.size), NumberSequenceKeypoint.new(1, spray.size * 0.15) })
    emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 1) })
    emitter.Lifetime = NumberRange.new(spray.life * 0.5, spray.life)
    emitter.Speed = NumberRange.new(spray.speed * 0.4, spray.speed)
    emitter.SpreadAngle = Vector2.new(spray.spread or 180, spray.spread or 180)
    emitter.Acceleration = Vector3.new(0, spray.rise or 0, 0)
    emitter.Drag = 2
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.RotSpeed = NumberRange.new(-120, 120)
    emitter.Rate = 0
    emitter.Parent = parent
    return emitter
end

local function amount(cast: Cast, count: number): number
    return if cast.reduced then math.ceil(count * 0.4) else count
end

-- One puff of particles. `direction` turns a narrow spread that way.
local function burst(cast: Cast, position: Vector3, spray: Spray)
    local frame = CFrame.new(position)
    local direction = spray.direction
    if direction then
        -- Particles leave through the top of the holder.
        frame = CFrame.lookAt(position, position + direction) * CFrame.Angles(-math.pi / 2, 0, 0)
    end
    local holder = addPart(cast, Vector3.one * 0.2, frame, cast.main, 1)
    addEmitter(cast, holder, spray):Emit(amount(cast, spray.count))
    task.delay(spray.life + 0.1, function()
        holder:Destroy()
    end)
end

-- Particles that keep coming for `seconds`.
local function stream(cast: Cast, parent: Instance, seconds: number, rate: number, spray: Spray)
    local emitter = addEmitter(cast, parent, spray)
    emitter.Rate = amount(cast, rate)
    task.delay(seconds, function()
        emitter.Enabled = false
        task.delay(spray.life, function()
            emitter:Destroy()
        end)
    end)
end

local function flash(cast: Cast, position: Vector3, range: number, brightness: number, seconds: number)
    if cast.reduced then
        return
    end
    local holder = addPart(cast, Vector3.one * 0.2, CFrame.new(position), cast.main, 1)
    local light = Instance.new("PointLight")
    light.Color = cast.main
    light.Range = range
    light.Brightness = brightness
    light.Shadows = false
    light.Parent = holder
    tween(light, seconds, { Brightness = 0 })
    task.delay(seconds, function()
        holder:Destroy()
    end)
end

local function strut(cast: Cast, from: Vector3, to: Vector3, width: number, color: Color3, transparency: number): Part
    local length = (to - from).Magnitude
    local middle = from:Lerp(to, 0.5)
    local frame = if length > 1e-3 then CFrame.lookAt(middle, to) else CFrame.new(middle)
    return addPart(cast, Vector3.new(width, width, length), frame, color, transparency)
end

-- A flat outline on the floor, made of separate dashes. That and its color set it apart from an enemy warning.
local function floorRing(cast: Cast, center: Vector3, radius: number, dashes: number, width: number, color: Color3, transparency: number): { Part }
    local parts: { Part } = {}
    local length = 2 * math.pi * radius / dashes * 0.72
    for index = 1, dashes do
        local frame = CFrame.new(center) * CFrame.Angles(0, index / dashes * 2 * math.pi, 0) * CFrame.new(0, 0.04, -radius)
        table.insert(parts, addPart(cast, Vector3.new(length, 0.06, width), frame, color, transparency))
    end
    return parts
end

-- Grows a ring's dashes outward from its middle.
local function growRing(parts: { Part }, center: Vector3, fromShare: number, seconds: number)
    for _, part in parts do
        local final, size = part.CFrame, part.Size
        part.CFrame = final - (final.Position - center) * (1 - fromShare)
        part.Size = Vector3.new(size.X * fromShare, size.Y, size.Z)
        tween(part, seconds, { CFrame = final, Size = size })
    end
end

local function fadeAll(parts: { Part }, seconds: number)
    for _, part in parts do
        fade(part, seconds)
    end
end

-- A see-through glow that lies under the enemy warnings, so it never hides one.
local function disc(cast: Cast, center: Vector3, radius: number, color: Color3, transparency: number): Part
    local part = addPart(cast, Vector3.new(0.05, radius * 2, radius * 2), CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), color, transparency)
    part.Shape = Enum.PartType.Cylinder
    return part
end

local function bolt(cast: Cast, from: Vector3, to: Vector3, width: number, bend: number, seconds: number)
    local segments = math.clamp(math.round((to - from).Magnitude / 2.5), 3, 10)
    local points: any = SkillLook.jagged(from :: any, to :: any, segments, if cast.reduced then bend * 0.4 else bend, function(): number
        return math.random()
    end)
    for index = 1, #points - 1 do
        fade(strut(cast, points[index], points[index + 1], width, cast.core, 0), seconds)
        fade(strut(cast, points[index], points[index + 1], width * 2.6, cast.main, 0.55), seconds)
    end
end

-- An ice spike that shoots up out of the floor, stands for `seconds`, then sinks.
local function spike(cast: Cast, base: Vector3, height: number, lean: Vector3, seconds: number)
    local up = (Vector3.yAxis * 3 + lean).Unit
    local frame = CFrame.lookAt(base, base + up) * CFrame.Angles(-math.pi / 2, math.random() * math.pi, 0)
    local part = Instance.new("CornerWedgePart")
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.SmoothPlastic
    part.Reflectance = 0.15
    part.Color = if math.random() < 0.5 then cast.core else cast.main
    part.Transparency = 0.05
    part.Size = Vector3.new(height * 0.32, height, height * 0.32)
    part.CFrame = frame * CFrame.new(0, -height * 0.6, 0)
    part.Parent = cast.folder
    tween(part, 0.12, { CFrame = frame * CFrame.new(0, height * 0.42, 0) }, Enum.EasingStyle.Back)
    task.delay(seconds, function()
        tween(part, FADE, { CFrame = frame * CFrame.new(0, -height * 0.6, 0), Transparency = 1 })
        task.delay(FADE, function()
            part:Destroy()
        end)
    end)
end

local function floorUnder(cast: Cast, position: Vector3): Vector3
    return Vector3.new(position.X, cast.root.Position.Y - FEET, position.Z)
end

-- Energy gathering at the hands until the strike.
local function gather(cast: Cast, texture: string)
    for _, name in HANDS do
        local hand = cast.character:FindFirstChild(name)
        if hand and hand:IsA("BasePart") then
            -- Attached to a part of its own, so nothing is left on the character.
            local holder = addPart(cast, Vector3.one * 0.3, hand.CFrame, cast.main, 1)
            table.insert(cast.links, RunService.PreRender:Connect(function()
                if hand.Parent then
                    holder.CFrame = hand.CFrame
                end
            end))
            stream(cast, holder, cast.look.strikeAt, 70, { texture = texture, count = 0, size = 0.9, speed = 3, life = 0.25 })
        end
    end
end

local function forward(cast: Cast, distance: number, height: number): Vector3
    return cast.root.Position + cast.aim * distance + Vector3.yAxis * height
end

-- A wave of fire that runs along the lane and leaves it burning.
local function hearthstep(cast: Cast)
    local look = cast.look
    burst(cast, forward(cast, 1.5, 0), { texture = FIRE, count = 22, size = 2.4, speed = 34, life = 0.4, spread = 14, direction = cast.aim })
    flash(cast, forward(cast, 3, 1), 18, 3, 0.35)
    for step = 1, 5 do
        after(cast, step * 0.045, function()
            local spot = floorUnder(cast, forward(cast, step * look.size / 5 - 1, 0))
            burst(cast, spot + Vector3.yAxis, { texture = FIRE, count = 12, size = 2.6, speed = 9, life = 0.5, rise = 14 })
            burst(cast, spot + Vector3.yAxis, { texture = SPARKS, count = 8, size = 0.6, speed = 18, life = 0.5, rise = -18 })
            local strip = addPart(cast, Vector3.new(3.2, 0.06, 1.4), CFrame.lookAt(spot, spot + cast.aim) * CFrame.new(0, 0.04, 0), cast.main, 0.35)
            stream(cast, strip, look.lasts, 16, { texture = FIRE, count = 0, size = 1.5, speed = 3, life = 0.6, spread = 20, rise = 5 })
            after(cast, look.lasts, function()
                fade(strip, FADE)
            end)
        end)
    end
end

-- A wall of fire that rolls out from the player to the edge of the ring.
local function pyreRing(cast: Cast)
    local look, center = cast.look, floorUnder(cast, cast.root.Position)
    local outline = floorRing(cast, center, look.size, 28, 0.35, cast.main, 0.3)
    growRing(outline, center, 0.2, look.strikeAt)
    after(cast, look.strikeAt, function()
        fadeAll(outline, 0.45)
        flash(cast, center + Vector3.yAxis * 2, 28, 4, 0.45)
        local glow = disc(cast, center, 1, cast.main, 0.68)
        tween(glow, 0.28, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) })
        fade(glow, 0.5)
        for wave = 1, 3 do
            after(cast, (wave - 1) * 0.08, function()
                local spokes = if cast.reduced then 8 else 14
                for index = 1, spokes do
                    local angle = (index + wave * 0.5) / spokes * 2 * math.pi
                    local spot = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (look.size * wave / 3 - 0.6)
                    burst(cast, spot + Vector3.yAxis * 0.8, { texture = FIRE, count = 6, size = 1.4 + wave * 0.5, speed = 6, life = 0.45, rise = 16 })
                end
            end)
        end
        burst(cast, center + Vector3.yAxis * 1.5, { texture = SPARKS, count = 50, size = 0.7, speed = 42, life = 0.6, rise = -20 })
    end)
end

-- A marked circle that closes for a second, then one heavy column of fire.
local function ashenVerdict(cast: Cast, center: Vector3)
    local look = cast.look
    local floor = floorUnder(cast, center)
    local outline = floorRing(cast, floor, look.size, 36, 0.5, cast.main, 0.15)
    local closing = floorRing(cast, floor, look.size * 0.96, 24, 0.3, cast.core, 0.25)
    for _, part in closing do
        local offset = part.CFrame.Position - floor
        tween(part, look.strikeAt, { CFrame = part.CFrame - offset * 0.93, Size = Vector3.new(0.3, 0.06, 0.3) }, Enum.EasingStyle.Linear)
    end
    local embers = addPart(cast, Vector3.new(look.size * 1.3, 0.1, look.size * 1.3), CFrame.new(floor), cast.main, 1)
    stream(cast, embers, look.strikeAt, 45, { texture = SPARKS, count = 0, size = 0.6, speed = 8, life = 0.8, spread = 10, rise = 6 })
    after(cast, look.strikeAt, function()
        fadeAll(outline, 0.6)
        fadeAll(closing, 0.05)
        for index, width in { 5, 9 } do
            local color = if index == 1 then cast.core else cast.main
            local column = addPart(cast, Vector3.new(2, width, width), CFrame.new(floor + Vector3.yAxis) * CFrame.Angles(0, 0, math.pi / 2), color, if index == 1 then 0.1 else 0.55)
            column.Shape = Enum.PartType.Cylinder
            tween(column, 0.14, { Size = Vector3.new(34, width, width), CFrame = CFrame.new(floor + Vector3.yAxis * 17) * CFrame.Angles(0, 0, math.pi / 2) })
            after(cast, 0.22, function()
                tween(column, 0.4, { Size = Vector3.new(34, 0.4, 0.4) })
                fade(column, 0.4)
            end)
        end
        local scorch = disc(cast, floor, 2, cast.main, 0.68)
        tween(scorch, 0.25, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) })
        fade(scorch, 0.8)
        flash(cast, floor + Vector3.yAxis * 4, 50, 6, 0.7)
        burst(cast, floor + Vector3.yAxis * 2, { texture = FIRE, count = 60, size = 5, speed = 40, life = 0.7, rise = 10 })
        burst(cast, floor + Vector3.yAxis * 2, { texture = SPARKS, count = 70, size = 0.9, speed = 60, life = 0.9, rise = -24 })
        burst(cast, floor + Vector3.yAxis * 3, { texture = SMOKE, count = 14, size = 6, speed = 12, life = 1.2, rise = 6, glow = 0, colors = ColorSequence.new(Color3.fromRGB(70, 44, 40)) })
        for index = 1, 10 do
            local angle = index / 10 * 2 * math.pi
            local spot = floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * look.size * 0.75
            burst(cast, spot + Vector3.yAxis, { texture = FIRE, count = 7, size = 3, speed = 8, life = 0.6, rise = 14 })
        end
    end)
end

-- One thin bolt with a bright tip.
local function staticNeedle(cast: Cast)
    local from, to = forward(cast, 1.5, 0.6), forward(cast, cast.look.size, 0.6)
    fade(strut(cast, from, to, 0.22, cast.core, 0), 0.22)
    fade(strut(cast, from, to, 0.7, cast.main, 0.5), 0.28)
    bolt(cast, from, to, 0.12, 0.9, 0.18)
    after(cast, 0.05, function()
        bolt(cast, from, to, 0.1, 1.2, 0.18)
    end)
    burst(cast, from, { texture = GLINT, count = 14, size = 1.1, speed = 30, life = 0.3, spread = 22, direction = cast.aim })
    burst(cast, to, { texture = GLINT, count = 24, size = 1.3, speed = 22, life = 0.4 })
    flash(cast, from, 16, 3, 0.2)
    flash(cast, to, 16, 3, 0.25)
end

-- Jumps from enemy to enemy. With nobody in reach it only crackles in front of the hands.
local function chainFlash(cast: Cast, hops: { Vector3 })
    local from = forward(cast, 1.5, 0.6)
    burst(cast, from, { texture = GLINT, count = 18, size = 1.2, speed = 24, life = 0.3 })
    flash(cast, from, 16, 3, 0.2)
    if #hops == 0 then
        local side = cast.aim:Cross(Vector3.yAxis)
        for index = -1, 1 do
            bolt(cast, from, forward(cast, 7, 0.6) + side * index * 3, 0.14, 0.8, 0.2)
        end
        return
    end
    for index, target in hops do
        local start = if index == 1 then from else hops[index - 1]
        after(cast, (index - 1) * 0.11, function()
            for _ = 1, 2 do
                bolt(cast, start, target, 0.24 - index * 0.04, 0.9, 0.24)
            end
            burst(cast, target, { texture = GLINT, count = 28 - index * 6, size = 1.4, speed = 26, life = 0.4 })
            flash(cast, target, 16, 4 - index * 0.8, 0.25)
        end)
    end
end

local function aura(cast: Cast, count: number, make: (index: number) -> Part, place: (index: number, age: number) -> CFrame): { Part }
    local parts: { Part } = {}
    for index = 1, count do
        table.insert(parts, make(index))
    end
    local startedAt = os.clock()
    table.insert(cast.links, RunService.PreRender:Connect(function()
        local age = os.clock() - startedAt
        for index, part in parts do
            if part.Parent then
                part.CFrame = cast.root.CFrame * place(index, age)
            end
        end
    end))
    return parts
end

-- Sparks and short arcs that circle the body.
local function stormstride(cast: Cast)
    local look, floor = cast.look, floorUnder(cast, cast.root.Position)
    local ring = floorRing(cast, floor, 6, 18, 0.35, cast.main, 0.1)
    growRing(ring, floor, 0.15, 0.2)
    fadeAll(ring, 0.6)
    flash(cast, cast.root.Position, 24, 4, 0.4)
    burst(cast, cast.root.Position, { texture = GLINT, count = 40, size = 1.3, speed = 30, life = 0.5 })
    for index = 1, 5 do
        local angle = index / 5 * 2 * math.pi
        bolt(cast, cast.root.Position + Vector3.yAxis * 9, floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 4, 0.16, 1, 0.25)
    end
    local spin = if cast.reduced then 2 else 7
    local arcs = aura(cast, 6, function(index)
        return addPart(cast, Vector3.new(0.18, 0.18, 2.3), cast.root.CFrame, if index % 2 == 0 then cast.core else cast.main, 0)
    end, function(index, age)
        local height = -2 + (index - 1) * 0.85
        local turn = age * spin * (if index % 2 == 0 then -1 else 1) + index * 1.9
        return CFrame.Angles(0, turn, 0) * CFrame.new(2.7, height, 0) * CFrame.Angles(math.sin(age * 9 + index) * 0.5, 0, 0)
    end)
    stream(cast, arcs[3], look.lasts, 40, { texture = GLINT, count = 0, size = 0.8, speed = 5, life = 0.4 })
    stream(cast, arcs[4], look.lasts, 40, { texture = GLINT, count = 0, size = 0.8, speed = 5, life = 0.4 })
    after(cast, look.lasts, function()
        fadeAll(arcs, FADE)
    end)
end

-- Frozen ground: a ring, a six-sided lattice inside it, ice around the edge and drifting snow.
local function rimeField(cast: Cast, center: Vector3)
    local look, floor = cast.look, floorUnder(cast, center)
    local lines = floorRing(cast, floor, look.size, 24, 0.35, cast.core, 0.1)
    growRing(lines, floor, 0.1, 0.25)
    for index = 1, 6 do
        local a, b = index / 6 * 2 * math.pi, (index + 1) / 6 * 2 * math.pi
        local function corner(angle: number, share: number): Vector3
            return floor + Vector3.new(math.cos(angle) * look.size * share, 0.05, math.sin(angle) * look.size * share)
        end
        for _, pair in { { corner(a, 0.12), corner(a, 0.94) }, { corner(a, 0.55), corner(b, 0.55) } } do
            local line = strut(cast, pair[1], pair[2], 0.16, cast.main, 0.2)
            line.Size = Vector3.new(0.18, 0.05, line.Size.Z)
            table.insert(lines, line)
        end
    end
    local frost = disc(cast, floor, 1, cast.main, 0.78)
    tween(frost, 0.25, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) })
    table.insert(lines, frost)
    for index = 1, 12 do
        local angle = index / 12 * 2 * math.pi
        local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
        after(cast, index * 0.02, function()
            spike(cast, floor + out * look.size * 0.93, 1.6 + math.random() * 1.6, out * 0.7, look.lasts - 0.3)
        end)
    end
    burst(cast, floor + Vector3.yAxis, { texture = SMOKE, count = 22, size = 4, speed = 20, life = 0.8, glow = 0.4 })
    flash(cast, floor + Vector3.yAxis * 2, 22, 3, 0.4)
    local snow = addPart(cast, Vector3.new(look.size * 1.3, 0.1, look.size * 1.3), CFrame.new(floor), cast.main, 1)
    stream(cast, snow, look.lasts, 45, { texture = GLINT, count = 0, size = 0.7, speed = 4, life = 1.1, spread = 25 })
    stream(cast, snow, look.lasts, 7, { texture = SMOKE, count = 0, size = 4, speed = 1.5, life = 1.4, spread = 60, glow = 0.3 })
    after(cast, look.lasts, function()
        fadeAll(lines, FADE)
    end)
end

-- Ice plates that close around the body, then break off.
local function iceguard(cast: Cast)
    local look = cast.look
    burst(cast, cast.root.Position, { texture = SMOKE, count = 14, size = 3, speed = 12, life = 0.6, glow = 0.4 })
    burst(cast, cast.root.Position, { texture = GLINT, count = 26, size = 1, speed = 20, life = 0.5 })
    flash(cast, cast.root.Position, 18, 3, 0.35)
    local plates = aura(cast, 10, function(index)
        local plate = addPart(cast, Vector3.new(1.5, 2.4, 0.14), cast.root.CFrame, if index % 2 == 0 then cast.core else cast.main, 0.74)
        return plate
    end, function(index, age)
        local upper = index > 5
        local turn = (index % 5) / 5 * 2 * math.pi + (if upper then math.pi / 5 else 0) + age * 0.4
        local out = 2.1 + math.max(0, 0.18 - age) * 18
        return CFrame.Angles(0, turn, 0) * CFrame.new(0, if upper then 1.2 else -1.1, -out) * CFrame.Angles(if upper then -0.25 else 0.15, 0, 0)
    end)
    stream(cast, plates[1], look.lasts, 14, { texture = GLINT, count = 0, size = 0.7, speed = 3, life = 0.6 })
    stream(cast, plates[7], look.lasts, 14, { texture = GLINT, count = 0, size = 0.7, speed = 3, life = 0.6 })
    after(cast, look.lasts, function()
        burst(cast, cast.root.Position, { texture = GLINT, count = 24, size = 0.9, speed = 18, life = 0.5, rise = -20 })
        fadeAll(plates, FADE)
    end)
end

-- A wave of ice that runs out from the player and throws up spikes.
local function stillheart(cast: Cast)
    local look, floor = cast.look, floorUnder(cast, cast.root.Position)
    flash(cast, floor + Vector3.yAxis * 3, 40, 2.5, 0.6)
    burst(cast, floor + Vector3.yAxis * 1.5, { texture = SMOKE, count = 26, size = 4, speed = 60, life = 0.7, glow = 0.1, spread = 180 })
    burst(cast, floor + Vector3.yAxis * 2, { texture = GLINT, count = 45, size = 1, speed = 64, life = 0.7 })
    local wave = disc(cast, floor, 1, cast.main, 0.7)
    tween(wave, 0.35, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) })
    fade(wave, 0.8)
    local ring = floorRing(cast, floor, look.size, 32, 0.6, cast.core, 0)
    growRing(ring, floor, 0.1, 0.35)
    fadeAll(ring, 0.9)
    local perRow = if cast.reduced then 7 else 11
    for row = 1, 3 do
        after(cast, row * 0.08, function()
            for index = 1, perRow do
                local angle = (index + row * 0.5) / perRow * 2 * math.pi
                local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
                spike(cast, floor + out * look.size * row / 3.3, 1.8 + row * 0.9 + math.random(), out, 0.7)
            end
        end)
    end
end

-- Every cast still on screen, so a defeat or the end of a fight can clear them together.
local casts: { [Cast]: (onlyWindup: boolean?) -> () } = {}

local function stopAll()
    for _, stop in table.clone(casts) do
        stop()
    end
end

-- Draws one skill. The function it returns stops it at once. With `onlyWindup` it leaves a skill that already
-- struck alone, because a stun does not take back fire that is on the floor.
local function play(name: string, character: Model, root: BasePart, aim: Vector3, targets: { vector }): (onlyWindup: boolean?) -> ()
    local look = SkillLook.get(name)
    if not look then
        return function() end
    end
    local folder = Instance.new("Folder")
    folder.Name = "ASCENDSkillEffect"
    folder.Parent = Workspace
    local cast: Cast = {
        look = look, core = rgb(look.core), main = rgb(look.main), character = character, root = root, aim = aim,
        folder = folder, alive = true, reduced = GuiService.ReducedMotionEnabled, links = {},
    }
    local startedAt = os.clock()
    local function stop(onlyWindup: boolean?)
        if not cast.alive or (onlyWindup and os.clock() - startedAt >= look.strikeAt) then
            return
        end
        cast.alive = false
        casts[cast] = nil
        for _, link in cast.links do
            link:Disconnect()
        end
        folder:Destroy()
    end
    casts[cast] = stop

    local isFire, isIce = string.sub(name, 1, 5) == "Flame", string.sub(name, 1, 5) == "Frost"
    gather(cast, if isFire then FIRE elseif isIce then SMOKE else GLINT)
    local origin: any, facing: any = root.Position, aim
    if name == "FlameSkill3" then
        pyreRing(cast)
    elseif name == "FlameUltimate" then
        ashenVerdict(cast, SkillLook.areaCenter(origin, facing, targets, look.size) :: any)
    else
        after(cast, look.strikeAt, function()
            local now: any = root.Position
            if name == "FlameSkill2" then
                hearthstep(cast)
            elseif name == "LightningSkill2" then
                staticNeedle(cast)
            elseif name == "LightningSkill3" then
                chainFlash(cast, SkillLook.chain(now, facing, targets, 18, look.size) :: any)
            elseif name == "LightningUltimate" then
                stormstride(cast)
            elseif name == "FrostSkill2" then
                rimeField(cast, SkillLook.areaCenter(now, facing, targets, 18) :: any)
            elseif name == "FrostSkill3" then
                iceguard(cast)
            else
                stillheart(cast)
            end
        end)
    end
    -- Long enough for the last particle, then nothing is left behind.
    task.delay(look.strikeAt + look.lasts + 2, function()
        stop()
    end)
    return stop
end

return table.freeze({ play = play, stopAll = stopAll })
