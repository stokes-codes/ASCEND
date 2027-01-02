--!strict
-- Everything you see when you fight. Built from parts and engine textures, so it needs no uploaded assets.
-- It only draws: it never decides whether something hit. Player Flame is redder than the gold of enemy tells.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CloneGuard = require(script.Parent.CloneGuard)
local ElementalIdentity = require(script.Parent.ElementalIdentity)
local VfxQuality = require(script.Parent.VfxQuality)
local Settings = require(script.Parent.Parent.UI.Settings)
local budget = VfxQuality.newBudget()

local function rgb(color: ElementalIdentity.Rgb): Color3
    return Color3.fromRGB(color[1], color[2], color[3])
end

local activeIdentity: ElementalIdentity.Identity = ElementalIdentity.get("Flame")
local function setPower(powerId: string?)
    activeIdentity = ElementalIdentity.get(powerId)
end

local HOT = Color3.fromRGB(255, 196, 140)
local EMBER = Color3.fromRGB(255, 104, 36)
local ASH = Color3.fromRGB(96, 34, 22)
local CHARCOAL = Color3.fromRGB(58, 52, 60)
local GOLD = Color3.fromRGB(255, 214, 110)
local HURT = Color3.fromRGB(190, 24, 24)
local DUST = Color3.fromRGB(122, 112, 118)
local SPARKS = "rbxasset://textures/particles/fire_sparks_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FEET = 2.9
local FAN_SLICES = 14

local folder: Folder? = nil
local function getFolder(): Folder
    local current = folder
    if current and current.Parent then
        return current
    end
    local created = Instance.new("Folder")
    created.Name = "ASCENDCombatEffects"
    created.Parent = Workspace
    folder = created
    return created
end

local function addPart(size: Vector3, frame: CFrame, color: Color3, transparency: number): Part
    local part = Instance.new("Part")
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Size = size
    part.CFrame = frame
    part.Color = color
    part.Transparency = transparency
    part.Parent = getFolder()
    return part
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
    TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal):Play()
end

-- Calls `draw` every frame with 0 to 1, then `done`.
local function animate(seconds: number, draw: (number) -> (), done: () -> ())
    local startedAt = os.clock()
    local connection: RBXScriptConnection
    connection = RunService.PreRender:Connect(function()
        local part = math.min((os.clock() - startedAt) / seconds, 1)
        draw(part)
        if part == 1 then
            connection:Disconnect()
            done()
        end
    end)
end

local function burst(position: Vector3, count: number, speed: number, color: ColorSequence)
    local hud = Settings.hud()
    local camera = Workspace.CurrentCamera
    local distance = if camera then (camera.CFrame.Position - position).Magnitude else nil
    local allowed = budget.take(os.clock(), count, hud.vfxQuality, GuiService.ReducedMotionEnabled, distance, false)
    if allowed <= 0 then
        return
    end
    local holder = addPart(Vector3.one * 0.2, CFrame.new(position), EMBER, 1)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SPARKS
    emitter.Color = color
    emitter.LightEmission = 0.9
    emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
    emitter.Lifetime = NumberRange.new(0.2, 0.45)
    emitter.Speed = NumberRange.new(speed * 0.4 * activeIdentity.sparkSpeedScale, speed * activeIdentity.sparkSpeedScale)
    emitter.SpreadAngle = Vector2.new(180, 180)
    emitter.Acceleration = Vector3.new(0, activeIdentity.sparkRise - 24, 0)
    emitter.Drag = activeIdentity.sparkDrag
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.Rate = 0
    emitter.Parent = holder
    emitter:Emit(allowed)
    task.delay(0.6, function()
        holder:Destroy()
    end)
end

-- A flat fan on the floor in front of `root`. Its edges are exactly the area the server tests.
local function addFan(root: BasePart, aim: Vector3, reach: number, degrees: number, color: Color3, transparency: number): { Part }
    local base = CFrame.lookAt(root.Position, root.Position + aim) * CFrame.new(0, -FEET, 0)
    local slice = degrees / FAN_SLICES
    local width = 2 * reach * math.tan(math.rad(slice / 2))
    local parts = {}
    for index = 1, FAN_SLICES do
        local angle = (index - 0.5) * slice - degrees / 2
        local frame = base * CFrame.Angles(0, math.rad(angle), 0) * CFrame.new(0, index * 0.002, -reach / 2)
        table.insert(parts, addPart(Vector3.new(width, 0.05, reach), frame, color, transparency))
    end
    return parts
end

local function fadeAll(parts: { Part }, seconds: number)
    for _, part in parts do
        tween(part, seconds, { Transparency = 1 })
    end
    task.delay(seconds, function()
        for _, part in parts do
            part:Destroy()
        end
    end)
end

-- An ember ribbon that follows the hand through the swing. `fromLeft` flips its direction.
local function swing(root: BasePart, aim: Vector3, reach: number, degrees: number, windup: number, active: number, fromLeft: boolean)
    task.delay(windup * 0.5, function()
        local carrier = addPart(Vector3.one * 0.2, root.CFrame, EMBER, 1)
        local inner, outer = Instance.new("Attachment"), Instance.new("Attachment")
        inner.Position = Vector3.new(0, 0, -reach * 0.35)
        outer.Position = Vector3.new(0, 0, -reach)
        inner.Parent = carrier
        outer.Parent = carrier
        local trail = Instance.new("Trail")
        trail.Attachment0 = inner
        trail.Attachment1 = outer
        local core = rgb(activeIdentity.core)
        local main = rgb(activeIdentity.main)
        trail.Color = ColorSequence.new(core, main)
        trail.LightEmission = 1
        trail.LightInfluence = 0
        trail.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1),
        })
        trail.Lifetime = activeIdentity.trailLifetime
        trail.MinLength = 0
        trail.Parent = carrier
        local side = if fromLeft then 1 else -1
        local half = math.rad(degrees / 2)
        local function place(part: number)
            local eased = 1 - (1 - part) * (1 - part)
            local turn = side * half * (1 - 2 * eased)
            carrier.CFrame = CFrame.lookAt(root.Position, root.Position + aim)
                * CFrame.Angles(0, turn, 0)
                * CFrame.Angles(math.rad(side * 6), 0, 0)
        end
        place(0)
        animate(windup * 0.5 + active, place, function()
            task.delay(trail.Lifetime, function()
                carrier:Destroy()
            end)
        end)
    end)
end

-- Dust that a heavy swing lifts from the floor. Low, thin and short, so a warning stays readable through it.
local function dust(position: Vector3)
    local holder = addPart(Vector3.new(3, 0.1, 3), CFrame.new(position), DUST, 1)
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = SMOKE
    emitter.Color = ColorSequence.new(DUST)
    emitter.LightEmission = 0.05
    emitter.LightInfluence = 0
    emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.4, 2.2), NumberSequenceKeypoint.new(1, 2.6) })
    emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
    emitter.Lifetime = NumberRange.new(0.35, 0.65)
    emitter.Speed = NumberRange.new(3, 8)
    emitter.SpreadAngle = Vector2.new(70, 70)
    emitter.Drag = 4
    emitter.Rotation = NumberRange.new(0, 360)
    emitter.Rate = 0
    emitter.Parent = holder
    emitter:Emit(if GuiService.ReducedMotionEnabled then 4 else 9)
    task.delay(0.7, function()
        holder:Destroy()
    end)
end

-- The third hit also bursts over its whole area.
local function slam(root: BasePart, aim: Vector3, reach: number, degrees: number, windup: number)
    local core = rgb(activeIdentity.core)
    local main = rgb(activeIdentity.main)
    local deep = rgb(activeIdentity.deep)
    task.delay(windup, function()
        dust(root.Position + aim * 5 - Vector3.yAxis * (FEET - 0.3))
        fadeAll(addFan(root, aim, reach, degrees, main, 0.45), 0.25)
        burst(root.Position + aim * 5 - Vector3.yAxis, 26, 34, ColorSequence.new(core, deep))
    end)
end

-- Cinder Sweep: the cone lights up during the wind-up and then burns outward.
local function sweep(root: BasePart, aim: Vector3, reach: number, degrees: number, windup: number, active: number)
    local outline = addFan(root, aim, reach, degrees, EMBER, 1)
    for _, part in outline do
        tween(part, windup, { Transparency = 0.6 })
    end
    task.delay(windup, function()
        for _, part in outline do
            part.Color = HOT
            part.Transparency = 0.15
            tween(part, 0.3, { Color = ASH })
        end
        fadeAll(outline, 0.45)
        for distance = 3, reach, 3 do
            for _, side in { -0.7, 0, 0.7 } do
                local direction = CFrame.Angles(0, math.rad(side * degrees / 2), 0):VectorToWorldSpace(aim)
                task.delay(active * distance / reach, function()
                    burst(root.Position + direction * distance - Vector3.yAxis * 2, 9, 22, ColorSequence.new(HOT, EMBER))
                end)
            end
        end
    end)
end

-- Copies of the body that a dodge leaves behind. Copying in the middle of a dodge costs a slow frame, so they are
-- made once when a fight starts and only moved after that.
type Ghost = { source: BasePart, part: BasePart }
local GHOST_SETS = 3
local ghosts: { character: Model, sets: { { Ghost } } }? = nil

local function prepare(character: Model)
    local old = ghosts
    if old and old.character == character then
        return
    end
    local oldSets: { { Ghost } } = if old then old.sets else {}
    for _, set in oldSets do
        for _, ghost in set do
            ghost.part:Destroy()
        end
    end
    local sets: { { Ghost } } = {}
    for index = 1, GHOST_SETS do
        local set: { Ghost } = {}
        for _, item in character:GetDescendants() do
            if item:IsA("BasePart") and item.Transparency < 1 then
                if not item.Archivable then
                    continue
                end
                -- Clone is typed as BasePart, but it returns nil when the source cannot be copied.
                local cloned: any = item:Clone()
                if not CloneGuard.usable(item.Archivable, cloned) then
                    continue
                end
                local part = cloned :: BasePart
                part:ClearAllChildren()
                part.Anchored = true
                part.CanCollide = false
                part.CanQuery = false
                part.CanTouch = false
                part.CastShadow = false
                part.Material = Enum.Material.ForceField
                part.Color = if index % 2 == 1 then rgb(activeIdentity.ghost) else CHARCOAL
                part.Transparency = 1
                part.Parent = getFolder()
                table.insert(set, { source = item, part = part })
            end
        end
        table.insert(sets, set)
    end
    ghosts = { character = character, sets = sets }
end

local function dodge(character: Model, seconds: number)
    prepare(character)
    local current = ghosts
    local sets: { { Ghost } } = if current then current.sets else {}
    for index, set in sets do
        task.delay(seconds * (index - 1) / GHOST_SETS, function()
            -- A new body has its own, and these are gone.
            if ghosts ~= current then
                return
            end
            for _, ghost in set do
                ghost.part.CFrame = ghost.source.CFrame
                ghost.part.Transparency = 0.25
                tween(ghost.part, 0.3, { Transparency = 1 })
            end
        end)
    end
end

-- A round outline that grows in front of the player.
local function ring(position: Vector3, color: Color3, fromSize: number, toSize: number, seconds: number)
    local holder = addPart(Vector3.one * 0.2, CFrame.new(position), color, 1)
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.fromScale(fromSize, fromSize)
    billboard.LightInfluence = 0
    billboard.AlwaysOnTop = true
    billboard.Adornee = holder
    local circle = Instance.new("Frame")
    circle.AnchorPoint = Vector2.new(0.5, 0.5)
    circle.Position = UDim2.fromScale(0.5, 0.5)
    circle.Size = UDim2.new(1, -10, 1, -10)
    circle.BackgroundTransparency = 1
    circle.Parent = billboard
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent = circle
    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Thickness = 5
    stroke.Parent = circle
    billboard.Parent = holder
    tween(billboard, seconds, { Size = UDim2.fromScale(toSize, toSize) })
    tween(stroke, seconds, { Transparency = 1, Thickness = 1 }, Enum.EasingStyle.Linear)
    task.delay(seconds, function()
        holder:Destroy()
    end)
end

-- Words or numbers that float up and fade.
local function float(position: Vector3, text: string, color: Color3, size: number)
    if not Settings.hud().numbers and string.match(text, "%d") then
        return
    end
    local sideways = (math.random() - 0.5) * 2
    local holder = addPart(Vector3.one * 0.2, CFrame.new(position), color, 1)
    local billboard = Instance.new("BillboardGui")
    billboard.Size = UDim2.fromOffset(200, 60)
    billboard.LightInfluence = 0
    billboard.AlwaysOnTop = true
    billboard.StudsOffset = Vector3.new(sideways, 0, 0)
    billboard.Adornee = holder
    local label = Instance.new("TextLabel")
    label.BackgroundTransparency = 1
    label.Size = UDim2.fromScale(1, 1)
    label.Font = Enum.Font.BuilderSansExtraBold
    label.Text = text
    label.TextColor3 = color
    label.TextSize = size * 1.5
    label.TextStrokeColor3 = Color3.fromRGB(30, 12, 8)
    label.TextStrokeTransparency = 0.1
    label.Parent = billboard
    billboard.Parent = holder
    tween(label, 0.12, { TextSize = size }, Enum.EasingStyle.Back)
    tween(billboard, 0.7, { StudsOffset = Vector3.new(sideways * 1.6, 2.6, 0) })
    task.delay(0.35, function()
        tween(label, 0.35, { TextTransparency = 1, TextStrokeTransparency = 1 })
    end)
    task.delay(0.75, function()
        holder:Destroy()
    end)
end

local function shake(humanoid: Humanoid?, strength: number)
    if not humanoid then
        return
    end
    local hud = Settings.hud()
    local scaled = VfxQuality.effectiveShake(strength, hud.vfxQuality, GuiService.ReducedMotionEnabled, hud.reducedShake)
    if scaled <= 0 then
        humanoid.CameraOffset = Vector3.zero
        return
    end
    animate(0.16, function(part)
        local left = scaled * (1 - part)
        humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * left, (math.random() - 0.5) * left, 0)
    end, function()
        humanoid.CameraOffset = Vector3.zero
    end)
end

-- Called only for damage the server reported.
local function hit(model: Model?, damage: number, killed: boolean, humanoid: Humanoid?)
    local root = model and model.PrimaryPart
    if not model or not root then
        return
    end
    local hud = Settings.hud()
    local softenFlash = GuiService.ReducedMotionEnabled or hud.reducedFlash
    local core = rgb(activeIdentity.core)
    local main = rgb(activeIdentity.main)
    local deep = rgb(activeIdentity.deep)
    local flash = Instance.new("Highlight")
    flash.FillColor = core
    flash.FillTransparency = if softenFlash then 0.55 else 0.1
    flash.OutlineColor = main
    flash.OutlineTransparency = if softenFlash then 0.45 else 0
    flash.DepthMode = Enum.HighlightDepthMode.Occluded
    flash.Adornee = model
    flash.Parent = getFolder()
    tween(flash, 0.2, { FillTransparency = 1, OutlineTransparency = 1 })
    task.delay(0.22, function()
        flash:Destroy()
    end)
    burst(root.Position + Vector3.yAxis * 0.5, if killed then 40 else 14, if killed then 36 else 22, ColorSequence.new(core, deep))
    if killed then
        ring(root.Position, main, 2, 11, 0.35)
    end
    float(root.Position + Vector3.yAxis * 3.4, tostring(math.max(1, math.round(damage))), core, if killed then 34 else 25)
    shake(humanoid, if killed then 0.7 else 0.3)
end

local function parry(root: BasePart)
    ring(root.Position + root.CFrame.LookVector * 1.5, GOLD, 3, 6, 0.2)
end

local function parried(root: BasePart, humanoid: Humanoid?)
    local front = root.Position + root.CFrame.LookVector * 2
    ring(front, GOLD, 3, 14, 0.35)
    burst(front, 36, 40, ColorSequence.new(Color3.new(1, 1, 1), GOLD))
    float(front + Vector3.yAxis * 2.5, "Parry", GOLD, 32)
    shake(humanoid, 0.5)
end

-- Returns a function that lowers the shield again.
local function guard(root: BasePart): () -> ()
    local shield = addPart(Vector3.new(4.4, 4.8, 0.2), root.CFrame, GOLD, 0.35)
    shield.Material = Enum.Material.ForceField
    local follow = RunService.PreRender:Connect(function()
        shield.CFrame = root.CFrame * CFrame.new(0, 0, -2.2)
    end)
    local lowered = false
    return function()
        if lowered then
            return
        end
        lowered = true
        tween(shield, 0.12, { Transparency = 1 })
        task.delay(0.12, function()
            follow:Disconnect()
            shield:Destroy()
        end)
    end
end

local hurtGui: ScreenGui? = nil
local hurtEdges: { Frame } = {}
local function getHurtEdges(): { Frame }
    if hurtGui and hurtGui.Parent then
        return hurtEdges
    end
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDHurt"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = -1
    hurtEdges = {}
    -- Position, size and the direction in which each edge fades out.
    for _, edge in {
        { UDim2.fromScale(0, 0), UDim2.fromScale(0.22, 1), 0 }, { UDim2.fromScale(0.78, 0), UDim2.fromScale(0.22, 1), 180 },
        { UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.25), 90 }, { UDim2.fromScale(0, 0.75), UDim2.fromScale(1, 0.25), 270 },
    } :: { { any } } do
        local frame = Instance.new("Frame")
        frame.BorderSizePixel = 0
        frame.BackgroundColor3 = HURT
        frame.BackgroundTransparency = 1
        frame.Position = edge[1]
        frame.Size = edge[2]
        local gradient = Instance.new("UIGradient")
        gradient.Rotation = edge[3]
        gradient.Transparency = NumberSequence.new(0, 1)
        gradient.Parent = frame
        frame.Parent = gui
        table.insert(hurtEdges, frame)
    end
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    hurtGui = gui
    return hurtEdges
end

local function hurt(root: BasePart, humanoid: Humanoid?, damage: number)
    local hud = Settings.hud()
    local startTransparency = if GuiService.ReducedMotionEnabled or hud.reducedFlash then 0.65 else 0.35
    for _, edge in getHurtEdges() do
        edge.BackgroundTransparency = startTransparency
        tween(edge, 0.45, { BackgroundTransparency = 1 })
    end
    float(root.Position + Vector3.yAxis * 3.5, "-" .. math.max(1, math.round(damage)), Color3.fromRGB(255, 96, 86), 26)
    shake(humanoid, 0.8)
end

return table.freeze({
    setPower = setPower,
    swing = swing, slam = slam, sweep = sweep, prepare = prepare, dodge = dodge, hit = hit,
    parry = parry, parried = parried, guard = guard, hurt = hurt, shake = shake,
})
