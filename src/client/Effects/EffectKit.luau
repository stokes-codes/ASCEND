--!strict
-- The drawing tools shared by the player's skills (SkillEffects) and the enemies' attacks (EnemyTells). Built from parts
-- and engine textures, so it needs no uploaded assets. Everything goes into one scene, so one call removes all of it.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local MotionMath = require(script.Parent.MotionMath)
local SkillLook = require(script.Parent.SkillLook)
local VfxQuality = require(script.Parent.VfxQuality)
local Settings = require(script.Parent.Parent.UI.Settings)

local jagged = SkillLook.jagged
local TEXTURES = "rbxasset://textures/particles/"
local FADE = 0.55
-- How often a live lightning bolt picks a new shape. It glides from one to the next.
local REROLL = 0.05
local POOL_LIMIT = 48
local partPool: { Part } = {}
local activeLights = 0
local budget = VfxQuality.newBudget()

local function cameraDistance(position: Vector3?): number?
    if not position then
        return nil
    end
    local camera = Workspace.CurrentCamera
    return if camera then (camera.CFrame.Position - position).Magnitude else nil
end

local function releasePart(part: Part)
    if not part or not part.Parent then
        return
    end
    for _, child in part:GetChildren() do
        child:Destroy()
    end
    if #partPool < POOL_LIMIT then
        part.Transparency = 1
        part.Parent = nil
        table.insert(partPool, part)
    else
        part:Destroy()
    end
end

export type Job = { startedAt: number, step: (age: number) -> boolean }
export type Scene = {
    core: Color3,
    main: Color3,
    folder: Folder,
    alive: boolean,
    reduced: boolean,
    -- Called every frame with the time since it was added, until it returns true.
    jobs: { Job },
    link: RBXScriptConnection?,
}
export type Spray = {
    texture: string, count: number, size: number, speed: number, life: number,
    spread: number?, rise: number?, direction: Vector3?, colors: ColorSequence?, glow: number?,
}

local function rgb(color: { number }): Color3
    return Color3.fromRGB(color[1], color[2], color[3])
end

local function after(scene: Scene, seconds: number, act: () -> ())
    task.delay(seconds, function()
        if scene.alive then
            act()
        end
    end)
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
    TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal):Play()
end

local function everyFrame(scene: Scene, step: (age: number) -> boolean)
    table.insert(scene.jobs, { startedAt = os.clock(), step = step })
end

-- Calls `draw` every frame with 0 to 1, then `done`.
local function run(scene: Scene, seconds: number, draw: (part: number) -> (), done: (() -> ())?)
    everyFrame(scene, function(age)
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

local function addPart(scene: Scene, size: Vector3, frame: CFrame, color: Color3, transparency: number, material: Enum.Material?): Part
    local pooled = table.remove(partPool)
    local part: Part
    if pooled then
        part = pooled
        part.Shape = Enum.PartType.Block
        part.Reflectance = 0
    else
        part = Instance.new("Part")
    end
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
    part.Parent = scene.folder
    return part
end

local function fade(part: BasePart, seconds: number)
    tween(part, seconds, { Transparency = 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
    task.delay(seconds, function()
        if part:IsA("Part") then
            releasePart(part)
        else
            part:Destroy()
        end
    end)
end

local function addEmitter(scene: Scene, parent: Instance, spray: Spray): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = spray.texture
    emitter.Color = spray.colors or ColorSequence.new(scene.core, scene.main)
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

local function amount(scene: Scene, count: number, position: Vector3?, isCriticalTell: boolean?): number
    local hud = Settings.hud()
    return budget.take(os.clock(), count, hud.vfxQuality, scene.reduced, cameraDistance(position), isCriticalTell)
end

-- One puff of particles. `direction` turns a narrow spread that way.
local function burst(scene: Scene, position: Vector3, spray: Spray)
    local total = amount(scene, spray.count, position, false)
    if total <= 0 then
        return
    end
    local frame = CFrame.new(position)
    local direction = spray.direction
    if direction then
        -- Particles leave through the top of the holder.
        frame = CFrame.lookAt(position, position + direction) * CFrame.Angles(-math.pi / 2, 0, 0)
    end
    local holder = addPart(scene, Vector3.one * 0.2, frame, scene.main, 1)
    -- Half at once and half over the next moment, so it billows instead of popping.
    local emitter = addEmitter(scene, holder, spray)
    local immediate = math.ceil(total / 2)
    emitter:Emit(immediate)
    emitter.Rate = (total - immediate) / 0.12
    task.delay(0.12, function()
        emitter.Enabled = false
    end)
    task.delay(spray.life + 0.25, function()
        releasePart(holder)
    end)
end

-- Particles that keep coming for `seconds`.
local function stream(scene: Scene, parent: Instance, seconds: number, rate: number, spray: Spray)
    local preset = VfxQuality.presetOf(Settings.hud().vfxQuality)
    local scaledRate = rate * preset.particleScale * (if scene.reduced then 0.4 else 1)
    if scaledRate <= 0 then
        return
    end
    local emitter = addEmitter(scene, parent, spray)
    emitter.Rate = scaledRate
    task.delay(seconds, function()
        emitter.Enabled = false
        task.delay(spray.life, function()
            emitter:Destroy()
        end)
    end)
end

-- A moving source that leaves a continuous trail of particles. `path` turns 0 to 1 into a position.
local function runner(scene: Scene, seconds: number, rate: number, spray: Spray, path: (part: number) -> Vector3)
    local holder = addPart(scene, Vector3.one * 0.6, CFrame.new(path(0)), scene.main, 1)
    stream(scene, holder, seconds, rate, spray)
    run(scene, seconds, function(part)
        holder.CFrame = CFrame.new(path(part))
    end, function()
        task.delay(spray.life + 0.1, function()
            releasePart(holder)
        end)
    end)
end

local function flash(scene: Scene, position: Vector3, range: number, brightness: number, seconds: number)
    local hud = Settings.hud()
    if not VfxQuality.allowLight(hud.vfxQuality, scene.reduced, hud.reducedFlash, activeLights, cameraDistance(position)) then
        return
    end
    local peak = VfxQuality.effectiveFlash(brightness, hud.vfxQuality, scene.reduced, hud.reducedFlash)
    if peak <= 0 then
        return
    end
    activeLights += 1
    local holder = addPart(scene, Vector3.one * 0.2, CFrame.new(position), scene.main, 1)
    local light = Instance.new("PointLight")
    light.Color = scene.main
    light.Range = range
    light.Brightness = 0
    light.Shadows = false
    light.Parent = holder
    -- Swells for a moment and dies down, so it never blinks.
    run(scene, seconds * 1.5, function(part)
        light.Brightness = peak * math.min(part / 0.15, 1) * (1 - part) ^ 2
    end, function()
        activeLights = math.max(0, activeLights - 1)
        releasePart(holder)
    end)
end

local function strut(scene: Scene, from: Vector3, to: Vector3, width: number, color: Color3, transparency: number): Part
    local length = (to - from).Magnitude
    local middle = from:Lerp(to, 0.5)
    local frame = if length > 1e-3 then CFrame.lookAt(middle, to) else CFrame.new(middle)
    return addPart(scene, Vector3.new(width, width, length), frame, color, transparency)
end

-- A flat outline on the floor, made of separate dashes. That and its color set it apart from an enemy warning.
local function floorRing(scene: Scene, center: Vector3, radius: number, dashes: number, width: number, color: Color3, transparency: number): { Part }
    local parts: { Part } = {}
    local length = 2 * math.pi * radius / dashes * 0.72
    for index = 1, dashes do
        local frame = CFrame.new(center) * CFrame.Angles(0, index / dashes * 2 * math.pi, 0) * CFrame.new(0, 0.04, -radius)
        table.insert(parts, addPart(scene, Vector3.new(length, 0.06, width), frame, color, transparency))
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
local function disc(scene: Scene, center: Vector3, radius: number, color: Color3, transparency: number): Part
    local part = addPart(scene, Vector3.new(0.05, radius * 2, radius * 2), CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), color, transparency)
    part.Shape = Enum.PartType.Cylinder
    return part
end

-- A live bolt: it shoots out from its start, keeps gliding into new shapes and thins away. `ends` is asked every frame,
-- so a bolt stays on a player who runs and turns.
local function bolt(scene: Scene, ends: () -> (Vector3, Vector3), width: number, bend: number, seconds: number)
    local from, to = ends()
    local span = math.max((to - from).Magnitude, 0.1)
    local segments = math.clamp(math.round(span / 2.5), 3, 10)
    local reach = if scene.reduced then bend * 0.4 else bend
    local function shape(): { vector }
        -- Drawn along -Z and placed between the two ends below.
        return jagged(vector.zero, vector.create(0, 0, -span), segments, reach, function(): number
            return math.random()
        end)
    end
    local cores: { Part }, halos: { Part } = {}, {}
    for _ = 1, segments do
        table.insert(cores, addPart(scene, Vector3.one * 0.05, CFrame.new(from), scene.core, 0))
        table.insert(halos, addPart(scene, Vector3.one * 0.05, CFrame.new(from), scene.main, 0.55))
    end
    local old, new, rolledAt = shape(), shape(), 0
    run(scene, seconds, function(part)
        local age = part * seconds
        local start, finish = ends()
        local base, stretch = CFrame.lookAt(start, finish), Vector3.new(1, 1, (finish - start).Magnitude / span)
        if age - rolledAt >= REROLL and not scene.reduced then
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
            releasePart(cores[index])
            releasePart(halos[index])
        end
    end)
end

-- An ice spike that grows out of the floor, stands for `seconds`, then sinks back.
local function spike(scene: Scene, base: Vector3, height: number, lean: Vector3, seconds: number)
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
    part.Color = if math.random() < 0.5 then scene.core else scene.main
    part.Transparency = 0.05
    local small, full = Vector3.new(0.05, 0.1, 0.05), Vector3.new(height * 0.32, height, height * 0.32)
    local function standing(size: Vector3): CFrame
        return frame * CFrame.new(0, size.Y / 2 - 0.1, 0)
    end
    part.Size, part.CFrame = small, standing(small)
    part.Parent = scene.folder
    tween(part, 0.32, { Size = full, CFrame = standing(full) }, Enum.EasingStyle.Quint)
    task.delay(math.max(seconds, 0.32), function()
        tween(part, FADE, { Size = small, CFrame = standing(small), Transparency = 0.6 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
        task.delay(FADE, function()
            part:Destroy()
        end)
    end)
end

local function open(name: string, core: Color3, main: Color3): Scene
    local folder = Instance.new("Folder")
    folder.Name = name
    folder.Parent = Workspace
    return { core = core, main = main, folder = folder, alive = true, reduced = GuiService.ReducedMotionEnabled, jobs = {}, link = nil }
end

-- Runs the jobs of a scene every frame. `before` comes first.
local function animate(scene: Scene, before: (() -> ())?)
    scene.link = RunService.PreRender:Connect(function()
        local now = os.clock()
        if before then
            before()
        end
        -- Backwards, so a finished job can be removed and a new one waits for the next frame.
        for index = #scene.jobs, 1, -1 do
            local job = scene.jobs[index]
            if job.step(now - job.startedAt) then
                table.remove(scene.jobs, index)
            end
        end
    end)
end

local function close(scene: Scene)
    scene.alive = false
    if scene.link then
        scene.link:Disconnect()
    end
    scene.folder:Destroy()
end

return table.freeze({
    FIRE = TEXTURES .. "fire_main.dds", SPARKS = TEXTURES .. "fire_sparks_main.dds",
    SMOKE = TEXTURES .. "smoke_main.dds", GLINT = TEXTURES .. "sparkles_main.dds",
    open = open, animate = animate, close = close,
    rgb = rgb, after = after, tween = tween, everyFrame = everyFrame, run = run, easeOut = easeOut,
    addPart = addPart, fade = fade, addEmitter = addEmitter, amount = amount, burst = burst, stream = stream,
    runner = runner, flash = flash, strut = strut, floorRing = floorRing, growRing = growRing,
    fadeAll = fadeAll, disc = disc, bolt = bolt, spike = spike,
})
