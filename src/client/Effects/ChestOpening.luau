--!strict
-- A bought chest opens in front of the player: it lands, shakes, bursts open, and the armor flies onto them piece by
-- piece. On this screen only. The armor is already theirs, so walking or pressing anything ends the scene at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArmorFlight = require(script.Parent.Parent.Art.ArmorFlight)
local ChestMotion = require(script.Parent.ChestMotion)
local EffectKit = require(script.Parent.EffectKit)
local Gear = require(ReplicatedStorage.ASCEND.Gear)
local GearModels = require(script.Parent.Parent.Art.GearModels)
local GearState = require(script.Parent.Parent.UI.GearState)
local MotionMath = require(script.Parent.MotionMath)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

local STEP = "ASCENDChestOpening"
-- From the player to the chest, and what has to be free in front of them.
local REACH, ROOM = 5, 13
-- The press that bought the chest must not end the scene.
local GRACE = 0.5
local CORE, MAIN = Color3.fromRGB(236, 220, 255), Color3.fromRGB(150, 96, 232)
local SPARK = EffectKit.GLINT

-- From the feet to the top of the head, for which the camera was set.
local USUAL_HEIGHT = 5.2

-- A piece on its way: it moves and grows as one, around its own middle.
type Flyer = {
    piece: GearModels.Piece, middle: Vector3, places: { CFrame }, sizes: { Vector3 }, turn: number,
    path: (part: number) -> vector,
    landedAt: number?,
}

export type Handle = { finish: () -> () }

-- Where the chest can stand: the player's own front first, then to the sides.
local function openSide(root: BasePart, character: Model): Vector3
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { character }
    local front = root.CFrame.LookVector * Vector3.new(1, 0, 1)
    front = if front.Magnitude > 1e-3 then front.Unit else -Vector3.zAxis
    local best, room = front, 0
    for _, turn in { 0, 45, -45, 90, -90, 135, -135, 180 } do
        local way = CFrame.Angles(0, math.rad(turn), 0) * front
        local hit = Workspace:Raycast(root.Position, way * ROOM, params)
        local free = if hit then hit.Distance else ROOM
        if free > room + 0.5 then
            best, room = way, free
        end
        if room >= ROOM then
            break
        end
    end
    return best
end

local function groundUnder(position: Vector3, character: Model, otherwise: number): number
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { character }
    local hit = Workspace:Raycast(position, -Vector3.yAxis * 12, params)
    return if hit then hit.Position.Y else otherwise
end

local function words(parent: Instance, armorId: string): (ScreenGui, { TextLabel })
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDChestOpening"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 30
    local armor = Gear.armor[armorId]
    local labels: { TextLabel } = {}
    local function label(text: string, y: number, size: number, color: string, title: boolean)
        local item = Instance.new("TextLabel")
        item.AnchorPoint = Vector2.new(0.5, 0.5)
        item.Position = UDim2.fromScale(0.5, y)
        item.Size = UDim2.new(1, -40, 0, size + 12)
        item.Text = text
        Theme.styleLabel(item, size, color, title)
        item.TextTransparency = 1
        item.TextStrokeTransparency = 1
        item.Parent = gui
        table.insert(labels, item)
    end
    label(string.upper(armor.name), 0.80, 40, "ivory", true)
    label(table.concat(GearState.effects(armor), "   ·   "), 0.87, 20, "lilac", false)
    gui.Parent = parent
    return gui, labels
end

-- `onDone` runs once, however the scene ends. The caller puts the finished armor on.
local function play(character: Model, armorId: string, screen: Instance, onDone: () -> ()): Handle?
    local root = character:FindFirstChild("HumanoidRootPart")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local camera = Workspace.CurrentCamera
    if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or not camera then
        return nil
    end
    local way = openSide(root, character)
    root.CFrame = CFrame.lookAt(root.Position, root.Position + way)
    local stand = root.Position
    local ground = groundUnder(stand + way * REACH, character, stand.Y - 3)
    local spot = Vector3.new(stand.X, ground, stand.Z) + way * REACH
    -- The lock looks at the player.
    local floor = CFrame.lookAt(spot, spot - way)

    local scene = EffectKit.open("ASCENDChest", CORE, MAIN)
    local box = GearModels.chest(scene.folder)
    local pieces = GearModels.build(character, armorId, scene.folder)
    -- How wide and tall this body is. Every way around it starts from that.
    local half, top = 1, 2
    for _, limb in character:GetChildren() do
        if limb:IsA("BasePart") and limb ~= root then
            local at = root.CFrame:PointToObjectSpace(limb.Position)
            half = math.max(half, math.abs(at.X) + limb.Size.X / 2)
            top = if limb.Name == "Head" then at.Y + limb.Size.Y / 2 else top
        end
    end
    local flyers: { Flyer } = {}
    local stages: { number } = {}
    local mouth = root.CFrame:PointToObjectSpace(spot + Vector3.yAxis * 0.9)
    for _, piece in pieces do
        local middle = Vector3.zero
        for _, offset in piece.offsets do
            middle += offset.Position / #piece.offsets
        end
        local places: { CFrame }, sizes: { Vector3 } = {}, {}
        for slot, part in piece.parts do
            part.Anchored = true
            part.Transparency = 1
            places[slot] = CFrame.new(-middle) * piece.offsets[slot]
            sizes[slot] = part.Size
        end
        local stage = ArmorFlight.stage(piece.limb.Name, piece.isBack)
        if not table.find(stages, stage) then
            table.insert(stages, stage)
        end
        local goal = root.CFrame:PointToObjectSpace(piece.limb.CFrame * middle)
        table.insert(flyers, {
            piece = piece, middle = middle, places = places, sizes = sizes, turn = stage,
            path = ArmorFlight.path(piece.limb.Name, piece.isBack, goal :: any, mouth :: any, half, top), landedAt = nil,
        })
    end
    table.sort(stages)
    for _, flyer in flyers do
        -- The right one of a pair is a moment ahead.
        local ahead = if string.find(flyer.piece.limb.Name, "Right", 1, true) then 0.15 else 0
        flyer.turn = math.max(1, (table.find(stages, flyer.turn) :: number) - ahead)
    end
    local tall = math.clamp((root.Position.Y + top - ground) / USUAL_HEIGHT, 0.85, 1.6)
    local lightHolder = EffectKit.addPart(scene, Vector3.one * 0.2, floor * CFrame.new(0, 1.4, 0), MAIN, 1)
    local light = Instance.new("PointLight")
    light.Color = MAIN
    light.Range = 18
    light.Brightness = 0
    light.Parent = lightHolder
    local gui, labels = words(screen, armorId)
    local cameraType, field = camera.CameraType, camera.FieldOfView
    camera.CameraType = Enum.CameraType.Scriptable

    local startedAt = os.clock()
    local opened, worn = false, false
    local pressed: RBXScriptConnection? = nil
    local over = false

    local function finish()
        if over then
            return
        end
        over = true
        RunService:UnbindFromRenderStep(STEP)
        if pressed then
            pressed:Disconnect()
        end
        gui:Destroy()
        EffectKit.close(scene)
        camera.FieldOfView = field
        -- Leave it alone if something else took the camera in the meantime.
        if camera.CameraType == Enum.CameraType.Scriptable then
            camera.CameraType = cameraType
        end
        onDone()
    end

    local side = way:Cross(Vector3.yAxis)
    local function step()
        local age = os.clock() - startedAt
        local moved = (root.Position - stand) * Vector3.new(1, 0, 1)
        local walks = age > GRACE and (humanoid.MoveDirection.Magnitude > 0.1 or moved.Magnitude > 1)
        if age >= ChestMotion.SECONDS or walks or humanoid.Health <= 0 or not character:IsDescendantOf(Workspace) then
            finish()
            return
        end
        local look = ChestMotion.sample(age, scene.reduced)
        local wobble = CFrame.new(0, math.abs(look.shake) * 0.08, 0) * CFrame.Angles(0, 0, look.shake * 0.06)
        box.pose(floor * wobble, look.lid, look.glow, look.chest)
        light.Brightness = look.glow * 3.2
        if not opened and age >= ChestMotion.OPENS then
            opened = true
            EffectKit.burst(scene, (floor * CFrame.new(0, 1.2, 0)).Position, { texture = SPARK, count = 60, size = 0.5, speed = 13, life = 1.1, spread = 50, rise = -6, direction = Vector3.yAxis })
            EffectKit.growRing(EffectKit.floorRing(scene, spot, 3.2, 18, 0.12, MAIN, 0.2), spot, 0.2, 0.6)
        end
        for _, flyer in flyers do
            local piece = flyer.piece
            local limb = piece.limb
            local flown = ChestMotion.flight(flyer.turn, #stages, age)
            if flown >= 1 and not flyer.landedAt then
                flyer.landedAt = age
                EffectKit.burst(scene, limb.Position, { texture = SPARK, count = 14, size = 0.35, speed = 7, life = 0.5 })
            end
            local goal = limb.CFrame * CFrame.new(flyer.middle)
            -- The body breathes meanwhile. The nearer a piece is, the more it moves along.
            local at = root.CFrame * (flyer.path(flown) :: any)
            local still = root.CFrame * (flyer.path(1) :: any)
            local frame = CFrame.new(at + (goal.Position - still) * flown) * goal.Rotation * CFrame.Angles(0, ArmorFlight.turn(flown, scene.reduced), 0)
            local size = ArmorFlight.size(flown, age - (flyer.landedAt or age), scene.reduced)
            for slot, part in piece.parts do
                local place = flyer.places[slot]
                part.CFrame = frame * CFrame.new(place.Position * size) * place.Rotation
                part.Size = flyer.sizes[slot] * size
                part.Transparency = if flown <= 0 then 1 else 0
            end
            -- Hair and a jacket go as the piece over them closes.
            local closed = math.clamp((flown - ArmorFlight.HOVER) / (1 - ArmorFlight.HOVER), 0, 1)
            if closed > 0 and not piece.isBack and (limb.Name == "Head" or limb.Name == "UpperTorso" or limb.Name == "Torso") then
                GearModels.fade(character, armorId, if limb.Name == "Head" then "Head" else "Body", closed)
            end
        end
        if not worn and age >= ChestMotion.WORN then
            worn = true
            EffectKit.flash(scene, root.Position, 16, 3, 0.5)
            EffectKit.burst(scene, root.Position, { texture = SPARK, count = 50, size = 0.45, speed = 9, life = 1, rise = 3 })
        end
        for _, label in labels do
            label.TextTransparency = 1 - look.words
            label.TextStrokeTransparency = 1 - 0.55 * look.words
        end
        -- From the side, where chest and player both show, to the player's front.
        -- Ends low, so the words have the floor behind them and not the player.
        local turn = MotionMath.smooth(look.camera)
        local angle = math.rad(72 - 50 * turn)
        local away = (11.5 - 3 * turn) * tall
        local target = stand + way * REACH * 0.5 * (1 - turn) + Vector3.yAxis * (0.1 - 1.2 * turn) * tall
        local eye = target + (way * math.cos(angle) + side * math.sin(angle)) * away + Vector3.yAxis * (2.6 - 0.4 * turn)
        camera.CFrame = CFrame.lookAt(eye, target)
        camera.FieldOfView = 55
    end

    EffectKit.animate(scene)
    RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
    pressed = UserInputService.InputBegan:Connect(function(input)
        local kind = input.UserInputType
        local counts = kind == Enum.UserInputType.Keyboard or kind == Enum.UserInputType.MouseButton1
            or kind == Enum.UserInputType.Touch or string.find(kind.Name, "Gamepad", 1, true) ~= nil
        if counts and os.clock() - startedAt > GRACE then
            finish()
        end
    end)
    return { finish = finish }
end

return table.freeze({ play = play })
