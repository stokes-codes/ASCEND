--!strict
-- Fire, lightning and ice for the locked Skill2, Skill3 and Ultimate. Built from parts and engine textures, so it
-- needs no uploaded assets. It only draws: SkillLook says what, and the server decides what is hit.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local MotionMath = require(script.Parent.MotionMath)
local SkillLook = require(script.Parent.SkillLook)

local TEXTURES = "rbxasset://textures/particles/"
local FIRE, SPARKS, SMOKE = TEXTURES .. "fire_main.dds", TEXTURES .. "fire_sparks_main.dds", TEXTURES .. "smoke_main.dds"
local GLINT = TEXTURES .. "sparkles_main.dds"
local FEET = 2.9
local FADE = 0.55
-- How often a live lightning bolt picks a new shape. It glides from one to the next.
local REROLL = 0.05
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
    -- Called every frame with the time since it was added, until it returns true.
    jobs: { { startedAt: number, step: (age: number) -> boolean } },
    link: RBXScriptConnection?,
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

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
    TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal):Play()
end

local function everyFrame(cast: Cast, step: (age: number) -> boolean)
    table.insert(cast.jobs, { startedAt = os.clock(), step = step })
end

-- Calls `draw` every frame with 0 to 1, then `done`.
local function run(cast: Cast, seconds: number, draw: (part: number) -> (), done: (() -> ())?)
    everyFrame(cast, function(age)
        local part = math.min(age / seconds, 1)
        draw(part)
        if part == 1 and done then
            done()
        end
        return part == 1
    end)
end

local function easeOut(part: number): number
    return 1 - (1 - part) ^ 3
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
    tween(part, seconds, { Transparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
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
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, spray.size * 0.35), NumberSequenceKeypoint.new(0.25, spray.size), NumberSequenceKeypoint.new(1, spray.size * 0.1),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.15, 0.1), NumberSequenceKeypoint.new(0.55, 0.4), NumberSequenceKeypoint.new(1, 1),
    })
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
    -- Half at once and half over the next moment, so it billows instead of popping.
    local emitter = addEmitter(cast, holder, spray)
    emitter:Emit(math.ceil(amount(cast, spray.count) / 2))
    emitter.Rate = amount(cast, spray.count) / 2 / 0.12
    task.delay(0.12, function()
        emitter.Enabled = false
    end)
    task.delay(spray.life + 0.25, function()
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

-- A moving source that leaves a continuous trail of particles. `path` turns 0 to 1 into a position.
local function runner(cast: Cast, seconds: number, rate: number, spray: Spray, path: (part: number) -> Vector3)
    local holder = addPart(cast, Vector3.one * 0.6, CFrame.new(path(0)), cast.main, 1)
    stream(cast, holder, seconds, rate, spray)
    run(cast, seconds, function(part)
        holder.CFrame = CFrame.new(path(part))
    end, function()
        task.delay(spray.life + 0.1, function()
            holder:Destroy()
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
    light.Brightness = 0
    light.Shadows = false
    light.Parent = holder
    -- Swells for a moment and dies down, so it never blinks.
    run(cast, seconds * 1.5, function(part)
        light.Brightness = brightness * math.min(part / 0.15, 1) * (1 - part) ^ 2
    end, function()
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
        tween(part, seconds, { CFrame = final, Size = size }, Enum.EasingStyle.Quint)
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

-- A live bolt: it shoots out from its start, keeps gliding into new shapes and thins away. `ends` is asked every frame,
-- so a bolt stays on a player who runs and turns.
local function bolt(cast: Cast, ends: () -> (Vector3, Vector3), width: number, bend: number, seconds: number)
    local from, to = ends()
    local span = math.max((to - from).Magnitude, 0.1)
    local segments = math.clamp(math.round(span / 2.5), 3, 10)
    local reach = if cast.reduced then bend * 0.4 else bend
    local function shape(): { vector }
        -- Drawn along -Z and placed between the two ends below.
        return SkillLook.jagged(vector.zero, vector.create(0, 0, -span), segments, reach, function(): number
            return math.random()
        end)
    end
    local cores: { Part }, halos: { Part } = {}, {}
    for _ = 1, segments do
        table.insert(cores, addPart(cast, Vector3.one * 0.05, CFrame.new(from), cast.core, 0))
        table.insert(halos, addPart(cast, Vector3.one * 0.05, CFrame.new(from), cast.main, 0.55))
    end
    local old, new, rolledAt = shape(), shape(), 0
    run(cast, seconds, function(part)
        local age = part * seconds
        local start, finish = ends()
        local base, stretch = CFrame.lookAt(start, finish), Vector3.new(1, 1, (finish - start).Magnitude / span)
        if age - rolledAt >= REROLL and not cast.reduced then
            old, new, rolledAt = new, shape(), age
        end
        local mixed = MotionMath.smooth((age - rolledAt) / REROLL)
        local shown = easeOut(math.min(part / 0.25, 1)) * segments
        local thickness = width * (1 - MotionMath.smooth((part - 0.35) / 0.65))
        for index = 1, segments do
            local nearEnd: any = old[index] + (new[index] - old[index]) * mixed
            local farEnd: any = old[index + 1] + (new[index + 1] - old[index + 1]) * mixed
            local a: Vector3, b: Vector3 = base * (nearEnd * stretch), base * (farEnd * stretch)
            local filled = math.clamp(shown - index + 1, 0, 1)
            local tip = a:Lerp(b, filled)
            local length = (tip - a).Magnitude
            local frame = if length > 1e-3 then CFrame.lookAt(a:Lerp(tip, 0.5), tip) else CFrame.new(a)
            local core, halo = cores[index], halos[index]
            local shownWidth = if filled > 0 then math.max(thickness, 0.05) else 0.05
            core.CFrame, halo.CFrame = frame, frame
            core.Size = Vector3.new(shownWidth, shownWidth, length)
            halo.Size = Vector3.new(shownWidth * 2.8, shownWidth * 2.8, length)
            local gone = MotionMath.smooth((part - 0.6) / 0.4)
            core.Transparency = if filled > 0 then gone else 1
            halo.Transparency = if filled > 0 then 0.55 + 0.45 * gone else 1
        end
    end, function()
        for index = 1, segments do
            cores[index]:Destroy()
            halos[index]:Destroy()
        end
    end)
end

-- An ice spike that grows out of the floor, stands for `seconds`, then sinks back.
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
    local small, full = Vector3.new(0.05, 0.1, 0.05), Vector3.new(height * 0.32, height, height * 0.32)
    local function standing(size: Vector3): CFrame
        return frame * CFrame.new(0, size.Y / 2 - 0.1, 0)
    end
    part.Size, part.CFrame = small, standing(small)
    part.Parent = cast.folder
    tween(part, 0.32, { Size = full, CFrame = standing(full) }, Enum.EasingStyle.Quint)
    task.delay(math.max(seconds, 0.32), function()
        tween(part, FADE, { Size = small, CFrame = standing(small), Transparency = 0.6 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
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
            everyFrame(cast, function(age)
                if hand.Parent then
                    holder.CFrame = hand.CFrame
                end
                return age > cast.look.strikeAt
            end)
            stream(cast, holder, cast.look.strikeAt, 70, { texture = texture, count = 0, size = 0.9, speed = 3, life = 0.25 })
        end
    end
end

local function forward(cast: Cast, distance: number, height: number): Vector3
    return cast.root.Position + cast.aim * distance + Vector3.yAxis * height
end

-- A wave of fire that rolls along the lane and leaves it burning.
local function hearthstep(cast: Cast)
    -- The lane burns where it was laid, so it keeps the direction of this moment.
    local look, seconds, aim = cast.look, 0.3, cast.aim
    local start = floorUnder(cast, forward(cast, 1, 0))
    local side = aim:Cross(Vector3.yAxis)
    flash(cast, forward(cast, 3, 1), 18, 2.5, 0.35)
    burst(cast, forward(cast, 1.5, 0), { texture = FIRE, count = 16, size = 2.2, speed = 30, life = 0.45, spread = 16, direction = aim })
    for lane = -1, 1 do
        runner(cast, seconds, 120, { texture = FIRE, count = 0, size = 2.6, speed = 5, life = 0.6, rise = 12 }, function(part)
            return start + aim * (look.size * easeOut(part)) + side * lane + Vector3.yAxis
        end)
    end
    runner(cast, seconds, 90, { texture = SPARKS, count = 0, size = 0.6, speed = 16, life = 0.6, rise = -16 }, function(part)
        return start + aim * (look.size * easeOut(part)) + Vector3.yAxis
    end)
    -- The burning ground grows with the wave. Its dashed edge marks it as the player's.
    local strip = addPart(cast, Vector3.new(3, 0.05, 0.1), CFrame.lookAt(start, start + aim), cast.main, 0.6)
    tween(strip, seconds, { Size = Vector3.new(3, 0.05, look.size), CFrame = strip.CFrame * CFrame.new(0, 0, -look.size / 2) }, Enum.EasingStyle.Cubic)
    stream(cast, strip, look.lasts, 90, { texture = FIRE, count = 0, size = 1.7, speed = 3, life = 0.8, spread = 18, rise = 5 })
    stream(cast, strip, look.lasts, 14, { texture = SPARKS, count = 0, size = 0.4, speed = 6, life = 1, spread = 25, rise = 4 })
    local edges: { Part } = {}
    for step = 1, 5 do
        for _, edge in { -1.6, 1.6 } do
            local spot = start + aim * ((step - 0.5) * look.size / 5) + side * edge
            local dash = addPart(cast, Vector3.new(0.2, 0.07, 1.3), CFrame.lookAt(spot, spot + aim), cast.main, 1)
            table.insert(edges, dash)
            after(cast, step * 0.04, function()
                tween(dash, 0.25, { Transparency = 0.2 }, Enum.EasingStyle.Sine)
            end)
        end
    end
    after(cast, look.lasts, function()
        fade(strip, FADE)
        fadeAll(edges, FADE)
    end)
end

-- A wall of fire that swirls out from the player to the edge of the ring.
local function pyreRing(cast: Cast)
    local look, center = cast.look, floorUnder(cast, cast.root.Position)
    local outline = floorRing(cast, center, look.size, 28, 0.35, cast.main, 0.3)
    growRing(outline, center, 0.2, look.strikeAt)
    after(cast, look.strikeAt, function()
        fadeAll(outline, 0.7)
        flash(cast, center + Vector3.yAxis * 2, 28, 3.5, 0.5)
        local glow = disc(cast, center, 1, cast.main, 0.68)
        tween(glow, 0.42, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Cubic)
        fade(glow, 0.9)
        local spokes = if cast.reduced then 8 else 16
        for index = 1, spokes do
            local angle = index / spokes * 2 * math.pi
            runner(cast, 0.42, 75, { texture = FIRE, count = 0, size = 3, speed = 5, life = 0.55, rise = 12 }, function(part)
                local out, turn = 1.5 + (look.size - 2) * easeOut(part), angle + easeOut(part) * 0.8
                return center + Vector3.new(math.cos(turn) * out, 0.9, math.sin(turn) * out)
            end)
        end
        burst(cast, center + Vector3.yAxis * 1.5, { texture = SPARKS, count = 50, size = 0.7, speed = 42, life = 0.8, rise = -16 })
    end)
end

-- A marked circle that closes for a second, then one heavy column of fire.
local function ashenVerdict(cast: Cast, center: Vector3)
    local look = cast.look
    local floor = floorUnder(cast, center)
    local outline = floorRing(cast, floor, look.size, 36, 0.5, cast.main, 0.15)
    growRing(outline, floor, 0.7, 0.35)
    local count = 24
    local closing = floorRing(cast, floor, look.size * 0.96, count, 0.3, cast.core, 0.25)
    run(cast, look.strikeAt, function(part)
        -- Steady, so the moment it lands can be read, with a slow turn.
        local radius = look.size * 0.96 * (1 - part * 0.93)
        for index, dash in closing do
            local frame = CFrame.new(floor) * CFrame.Angles(0, index / count * 2 * math.pi + part * 1.2, 0)
            dash.CFrame = frame * CFrame.new(0, 0.04, -radius)
            dash.Size = Vector3.new(2 * math.pi * radius / count * 0.72, 0.06, 0.3)
        end
    end)
    local embers = addPart(cast, Vector3.new(look.size * 1.3, 0.1, look.size * 1.3), CFrame.new(floor), cast.main, 1)
    stream(cast, embers, look.strikeAt + 0.6, 60, { texture = SPARKS, count = 0, size = 0.6, speed = 9, life = 1, spread = 10, rise = 8 })
    after(cast, look.strikeAt, function()
        fadeAll(outline, 0.9)
        fadeAll(closing, 0.2)
        local upright = CFrame.Angles(0, 0, math.pi / 2)
        for index, width in { 5, 9 } do
            local clear = if index == 1 then 0.1 else 0.6
            local column = addPart(cast, Vector3.new(1, 1, 1), CFrame.new(floor) * upright, if index == 1 then cast.core else cast.main, clear)
            column.Shape = Enum.PartType.Cylinder
            run(cast, 0.85, function(part)
                local tall = 34 * easeOut(math.min(part / 0.25, 1))
                local wide = width * easeOut(math.min(part / 0.2, 1)) * (1 - 0.92 * MotionMath.smooth((part - 0.3) / 0.7))
                column.Size = Vector3.new(math.max(tall, 0.1), wide, wide)
                column.CFrame = CFrame.new(floor + Vector3.yAxis * tall / 2) * upright
                column.Transparency = clear + (1 - clear) * MotionMath.smooth((part - 0.55) / 0.45)
            end, function()
                column:Destroy()
            end)
        end
        local scorch = disc(cast, floor, 2, cast.main, 0.68)
        tween(scorch, 0.4, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Cubic)
        fade(scorch, 1.2)
        flash(cast, floor + Vector3.yAxis * 4, 50, 4.5, 0.7)
        -- Fire that winds up around the column, and fire that rolls out over the floor.
        for index = 1, 3 do
            runner(cast, 0.6, 110, { texture = FIRE, count = 0, size = 3.4, speed = 5, life = 0.6, rise = 8 }, function(part)
                local turn = index / 3 * 2 * math.pi + part * 7
                return floor + Vector3.new(math.cos(turn) * 4, 1 + part * 20, math.sin(turn) * 4)
            end)
        end
        local spokes = if cast.reduced then 6 else 12
        for index = 1, spokes do
            local angle = index / spokes * 2 * math.pi
            runner(cast, 0.45, 60, { texture = FIRE, count = 0, size = 3.4, speed = 5, life = 0.7, rise = 11 }, function(part)
                local out, turn = 2 + (look.size - 4) * easeOut(part), angle + part * 0.6
                return floor + Vector3.new(math.cos(turn) * out, 1, math.sin(turn) * out)
            end)
        end
        burst(cast, floor + Vector3.yAxis * 2, { texture = SPARKS, count = 70, size = 0.9, speed = 56, life = 1.1, rise = -20 })
        burst(cast, floor + Vector3.yAxis * 3, { texture = SMOKE, count = 14, size = 6, speed = 12, life = 1.4, rise = 6, glow = 0, colors = ColorSequence.new(Color3.fromRGB(70, 44, 40)) })
    end)
end

-- One thin bolt that shoots out behind a bright tip. It stays on the player and the camera until it is gone.
local function staticNeedle(cast: Cast)
    local function place(): CFrame
        return CFrame.lookAlong(forward(cast, 0, 0.6), cast.aim)
    end
    -- From here on everything is measured from `place`, where forward is -Z.
    local near, far = Vector3.zAxis * -1.5, Vector3.zAxis * -cast.look.size
    local start = place()
    local needle = strut(cast, start * near, start * near, 0.22, cast.core, 0)
    local halo = strut(cast, start * near, start * near, 0.7, cast.main, 0.5)
    run(cast, 0.36, function(part)
        local tip = near:Lerp(far, easeOut(math.min(part / 0.3, 1)))
        local tail = near:Lerp(far, MotionMath.smooth((part - 0.45) / 0.55) * 0.9)
        local thin = 1 - MotionMath.smooth((part - 0.4) / 0.6)
        local length = math.max((tip - tail).Magnitude, 0.05)
        local frame = place() * CFrame.new(tail:Lerp(tip, 0.5))
        needle.Size, needle.CFrame = Vector3.new(0.05 + 0.2 * thin, 0.05 + 0.2 * thin, length), frame
        halo.Size, halo.CFrame = Vector3.new(0.1 + 0.65 * thin, 0.1 + 0.65 * thin, length), frame
        halo.Transparency = 1 - 0.5 * thin
    end, function()
        needle:Destroy()
        halo:Destroy()
    end)
    bolt(cast, function()
        return place() * near, place() * far
    end, 0.13, 1, 0.32)
    runner(cast, 0.11, 260, { texture = GLINT, count = 0, size = 0.9, speed = 5, life = 0.45 }, function(part)
        return place() * near:Lerp(far, easeOut(part))
    end)
    after(cast, 0.09, function()
        -- The sparks stay on the tip for as long as the bolt shows.
        runner(cast, 0.2, 130, { texture = GLINT, count = 0, size = 1.3, speed = 22, life = 0.35 }, function()
            return place() * far
        end)
        flash(cast, place() * far, 16, 3, 0.25)
    end)
    flash(cast, start * near, 16, 2.5, 0.2)
end

-- Jumps from enemy to enemy. With nobody in reach it only crackles in front of the hands.
local function chainFlash(cast: Cast, hops: { Vector3 })
    local from = forward(cast, 1.5, 0.6)
    burst(cast, from, { texture = GLINT, count = 18, size = 1.2, speed = 20, life = 0.4 })
    flash(cast, from, 16, 2.5, 0.2)
    if #hops == 0 then
        for index = -1, 1 do
            bolt(cast, function()
                -- Wide and rising, because the camera sits behind the player and the body would hide a narrow fan.
                local rise = if index == 0 then 3 else 1
                return forward(cast, 1.5, 0.6), forward(cast, 11, rise) + cast.aim:Cross(Vector3.yAxis) * index * 6
            end, 0.2, 1, 0.3)
        end
        return
    end
    for index, target in hops do
        -- The first bolt leaves the hands, wherever they are by now.
        local function ends(): (Vector3, Vector3)
            return if index == 1 then forward(cast, 1.5, 0.6) else hops[index - 1], target
        end
        after(cast, (index - 1) * 0.11, function()
            for _ = 1, 2 do
                bolt(cast, ends, 0.28 - index * 0.04, 0.9, 0.24)
            end
            burst(cast, target, { texture = GLINT, count = 28 - index * 6, size = 1.4, speed = 22, life = 0.5 })
            flash(cast, target, 16, 3.5 - index * 0.7, 0.25)
        end)
    end
end

-- Parts that follow the body until the cast ends. `place` gives their spot around it.
local function aura(cast: Cast, count: number, make: (index: number) -> Part, place: (index: number, age: number) -> CFrame): { Part }
    local parts: { Part } = {}
    for index = 1, count do
        table.insert(parts, make(index))
    end
    everyFrame(cast, function(age)
        for index, part in parts do
            part.CFrame = cast.root.CFrame * place(index, age)
        end
        return false
    end)
    return parts
end

-- Ribbons of light that circle the body.
local function stormstride(cast: Cast)
    local look, floor = cast.look, floorUnder(cast, cast.root.Position)
    local ring = floorRing(cast, floor, 6, 18, 0.35, cast.main, 0.1)
    growRing(ring, floor, 0.15, 0.4)
    fadeAll(ring, 0.8)
    flash(cast, cast.root.Position, 24, 3, 0.45)
    burst(cast, cast.root.Position, { texture = GLINT, count = 40, size = 1.3, speed = 26, life = 0.6 })
    for index = 1, 5 do
        local angle = index / 5 * 2 * math.pi
        local sky, ground = cast.root.Position + Vector3.yAxis * 9, floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 4
        bolt(cast, function()
            return sky, ground
        end, 0.18, 1, 0.34)
    end
    local spin = if cast.reduced then 2.5 else 7
    local trails: { Trail } = {}
    local carriers = aura(cast, 5, function(index)
        local carrier = addPart(cast, Vector3.one * 0.1, cast.root.CFrame, cast.core, 1)
        local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
        top.Position, bottom.Position = Vector3.yAxis * 0.26, Vector3.yAxis * -0.26
        top.Parent, bottom.Parent = carrier, carrier
        local trail = Instance.new("Trail")
        trail.Attachment0, trail.Attachment1 = top, bottom
        trail.Color = if index % 2 == 0 then ColorSequence.new(cast.core, cast.main) else ColorSequence.new(cast.main)
        trail.LightEmission = 1
        trail.LightInfluence = 0
        trail.FaceCamera = true
        trail.Lifetime = 0.38
        trail.MinLength = 0.05
        trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
        trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 1) })
        trail.Parent = carrier
        table.insert(trails, trail)
        return carrier
    end, function(index, age)
        local way = if index % 2 == 0 then -1 else 1
        local turn = age * spin * way + index * 1.9
        local height = -2.2 + (index - 1) * 1.1 + math.sin(age * 2.6 + index * 1.7) * 0.7
        local out = 0.6 + 2 * easeOut(math.min(age / 0.4, 1)) + math.sin(age * 3.1 + index) * 0.25
        return CFrame.Angles(0, turn, 0) * CFrame.new(0, height, -out)
    end)
    for _, index in { 2, 4 } do
        stream(cast, carriers[index], look.lasts, 40, { texture = GLINT, count = 0, size = 0.8, speed = 3, life = 0.5 })
    end
    after(cast, look.lasts, function()
        -- The ribbons run out behind themselves.
        for _, trail in trails do
            trail.Enabled = false
        end
    end)
end

-- Frozen ground: a ring, a six-sided lattice inside it, ice around the edge and drifting snow.
local function rimeField(cast: Cast, center: Vector3)
    local look, floor = cast.look, floorUnder(cast, center)
    local ring = floorRing(cast, floor, look.size, 24, 0.4, cast.core, 0.1)
    growRing(ring, floor, 0.1, 0.5)
    local lines: { Part } = {}
    for index = 1, 6 do
        local a, b = index / 6 * 2 * math.pi, (index + 1) / 6 * 2 * math.pi
        local function corner(angle: number, share: number): Vector3
            return floor + Vector3.new(math.cos(angle) * look.size * share, 0.05, math.sin(angle) * look.size * share)
        end
        for order, pair in { { corner(a, 0.12), corner(a, 0.94) }, { corner(a, 0.55), corner(b, 0.55) } } do
            -- Each line of frost creeps out from its first end.
            local from: Vector3, to: Vector3 = pair[1], pair[2]
            local length = (to - from).Magnitude
            local line = strut(cast, from, to, 0.18, cast.main, 0.2)
            local final = line.CFrame
            line.Size, line.CFrame = Vector3.new(0.18, 0.05, 0.05), final * CFrame.new(0, 0, length / 2)
            table.insert(lines, line)
            after(cast, (order - 1) * 0.22, function()
                tween(line, 0.4, { Size = Vector3.new(0.18, 0.05, length), CFrame = final }, Enum.EasingStyle.Cubic)
            end)
        end
    end
    local frost = disc(cast, floor, 1, cast.main, 0.78)
    tween(frost, 0.5, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Quint)
    table.insert(lines, frost)
    for index = 1, 12 do
        local angle = index / 12 * 2 * math.pi
        local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
        after(cast, 0.15 + index * 0.03, function()
            spike(cast, floor + out * look.size * 0.93, 1.6 + math.random() * 1.6, out * 0.7, look.lasts - 0.6)
        end)
    end
    -- The rim gets thinner as the time runs out.
    after(cast, 0.55, function()
        for _, dash in ring do
            tween(dash, look.lasts - 0.55, { Size = Vector3.new(dash.Size.X, dash.Size.Y, 0.1) }, Enum.EasingStyle.Linear)
        end
    end)
    burst(cast, floor + Vector3.yAxis, { texture = SMOKE, count = 14, size = 3.5, speed = 24, life = 0.9, glow = 0.05 })
    flash(cast, floor + Vector3.yAxis * 2, 22, 1.4, 0.45)
    local snow = addPart(cast, Vector3.new(look.size * 1.3, 0.1, look.size * 1.3), CFrame.new(floor), cast.main, 1)
    stream(cast, snow, look.lasts, 55, { texture = GLINT, count = 0, size = 0.7, speed = 4, life = 1.4, spread = 25 })
    stream(cast, snow, look.lasts, 8, { texture = SMOKE, count = 0, size = 4, speed = 1.5, life = 1.8, spread = 60, glow = 0.2 })
    after(cast, look.lasts, function()
        fadeAll(ring, FADE)
        fadeAll(lines, FADE)
    end)
end

-- Ice plates that glide in around the body, float there, then drift apart.
local function iceguard(cast: Cast)
    local look = cast.look
    burst(cast, cast.root.Position, { texture = SMOKE, count = 14, size = 3, speed = 10, life = 0.8, glow = 0.3 })
    burst(cast, cast.root.Position, { texture = GLINT, count = 26, size = 1, speed = 18, life = 0.6 })
    flash(cast, cast.root.Position, 18, 2.5, 0.4)
    local plates = aura(cast, 10, function(index)
        local plate = addPart(cast, Vector3.new(1.5, 2.4, 0.14), cast.root.CFrame, if index % 2 == 0 then cast.core else cast.main, 1)
        tween(plate, 0.4, { Transparency = 0.74 }, Enum.EasingStyle.Sine)
        return plate
    end, function(index, age)
        local upper = index > 5
        local arriving = 1 - easeOut(math.min(age / 0.45, 1))
        local leaving = MotionMath.smooth((age - look.lasts) / FADE)
        local turn = (index % 5) / 5 * 2 * math.pi + (if upper then math.pi / 5 else 0) + age * 0.6 - arriving * 1.4
        local out = 2.1 + arriving * 3 + leaving * 2.2 + math.sin(age * 2.2 + index) * 0.08
        local height = (if upper then 1.2 else -1.1) + math.sin(age * 2 + index * 1.3) * 0.12
        return CFrame.Angles(0, turn, 0) * CFrame.new(0, height, -out) * CFrame.Angles((if upper then -0.25 else 0.15) - leaving * 0.8, 0, 0)
    end)
    for _, index in { 1, 7 } do
        stream(cast, plates[index], look.lasts, 14, { texture = GLINT, count = 0, size = 0.7, speed = 3, life = 0.8 })
    end
    after(cast, look.lasts, function()
        burst(cast, cast.root.Position, { texture = GLINT, count = 24, size = 0.9, speed = 14, life = 0.7, rise = -14 })
        fadeAll(plates, FADE)
    end)
end

-- One wave of ice that rolls out from the player and raises spikes as it passes.
local function stillheart(cast: Cast)
    local look, floor = cast.look, floorUnder(cast, cast.root.Position)
    local seconds = 0.5
    flash(cast, floor + Vector3.yAxis * 3, 40, 2.2, 0.6)
    burst(cast, floor + Vector3.yAxis * 2, { texture = GLINT, count = 45, size = 1, speed = 60, life = 0.9 })
    local wave = disc(cast, floor, 1, cast.main, 0.7)
    tween(wave, seconds, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Cubic)
    fade(wave, 1.2)
    local ring = floorRing(cast, floor, look.size, 32, 0.6, cast.core, 0)
    for _, dash in ring do
        local final, size = dash.CFrame, dash.Size
        dash.CFrame, dash.Size = final - (final.Position - floor) * 0.9, Vector3.new(size.X * 0.1, size.Y, size.Z)
        tween(dash, seconds, { CFrame = final, Size = size }, Enum.EasingStyle.Cubic)
    end
    fadeAll(ring, 1.2)
    local spokes = if cast.reduced then 6 else 12
    for index = 1, spokes do
        local angle = index / spokes * 2 * math.pi
        runner(cast, seconds, 45, { texture = SMOKE, count = 0, size = 3.4, speed = 3, life = 0.7, rise = 3, glow = 0.15 }, function(part)
            local out, turn = 1 + (look.size - 1.5) * easeOut(part), angle + part * 0.4
            return floor + Vector3.new(math.cos(turn) * out, 0.8, math.sin(turn) * out)
        end)
    end
    local spikes = if cast.reduced then 16 else 34
    for index = 1, spikes do
        -- A sunflower layout: even cover without rows. Each one rises as the wave reaches it.
        local share = math.sqrt((index + 2) / (spikes + 2))
        local angle = index * 2.39996
        local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
        after(cast, seconds * (1 - (1 - share * 0.95) ^ (1 / 3)), function()
            spike(cast, floor + out * look.size * share * 0.95, 1.8 + share * 2.6 + math.random(), out, 0.75)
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
-- `aimNow` is asked every frame, so a skill points where the player looks and not where they looked at the key press.
local function play(
    name: string, character: Model, root: BasePart, aim: Vector3, targets: { vector }, aimNow: (() -> Vector3)?
): (onlyWindup: boolean?) -> ()
    local look = SkillLook.get(name)
    if not look then
        return function() end
    end
    local folder = Instance.new("Folder")
    folder.Name = "ASCENDSkillEffect"
    folder.Parent = Workspace
    local cast: Cast = {
        look = look, core = rgb(look.core), main = rgb(look.main), character = character, root = root, aim = aim,
        folder = folder, alive = true, reduced = GuiService.ReducedMotionEnabled, jobs = {}, link = nil,
    }
    cast.link = RunService.PreRender:Connect(function()
        local now = os.clock()
        if aimNow then
            cast.aim = aimNow()
        end
        -- Backwards, so a finished job can be removed and a new one waits for the next frame.
        for index = #cast.jobs, 1, -1 do
            local job = cast.jobs[index]
            if job.step(now - job.startedAt) then
                table.remove(cast.jobs, index)
            end
        end
    end)
    local startedAt = os.clock()
    local function stop(onlyWindup: boolean?)
        if not cast.alive or (onlyWindup and os.clock() - startedAt >= look.strikeAt) then
            return
        end
        cast.alive = false
        casts[cast] = nil
        if cast.link then
            cast.link:Disconnect()
        end
        folder:Destroy()
    end
    casts[cast] = stop

    local isFire, isIce = string.sub(name, 1, 5) == "Flame", string.sub(name, 1, 5) == "Frost"
    gather(cast, if isFire then FIRE elseif isIce then SMOKE else GLINT)
    local origin: any, pressed: any = root.Position, aim
    if name == "FlameSkill3" then
        pyreRing(cast)
    elseif name == "FlameUltimate" then
        ashenVerdict(cast, SkillLook.areaCenter(origin, pressed, targets, look.size) :: any)
    else
        after(cast, look.strikeAt, function()
            local now: any, facing: any = root.Position, cast.aim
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
