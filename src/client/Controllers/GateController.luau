--!strict
-- Shows the player going through a gate: they are drawn in, turn to light, and form again in the next room.
-- The gate of the hall leads to the first floor the same way. This screen only. The server decides when a crossing starts and when the player moves, and marks the gate.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HallGate = require(script.Parent.Parent.Effects.HallGate)
local PortalLook = require(script.Parent.Parent.Effects.PortalLook)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

local STEP, WALK = "ASCENDPortal", "ASCENDPortalWalk"
local REMOTE_TIMEOUT = 10
local HUD = "ASCENDSlice0"
-- Over the HUD and the cutscene bars, under the defeat screen.
local DISPLAY_ORDER = 45
local LIGHT = Color3.fromRGB(206, 180, 255)
local BODY = Color3.fromRGB(226, 208, 255)
-- The light stays until the new room is there and its lamps are up, but never longer than this.
local COVER_SECONDS, COVER_LONGEST = 0.25, 1.5
-- When the next floor never comes, the player gets their screen back.
local GIVE_UP = 3
-- The crossing that no run comes before.
local HALL = "Hall"
-- Where the camera waits before it is pulled in, and where it ends, from the ground in the middle of the gate.
local EYE_FROM, EYE_TO, EYE_AT = Vector3.new(0, 5.5, 11), Vector3.new(0, 5, 1), Vector3.new(0, 5, -6)
-- Sparks when the gate opens, and how many times more of them fly while someone goes through.
local BURST, RUSH = 90, 5
-- Degrees the view opens up by on arrival.
local WIDER = 16

type Fade = { part: BasePart, before: number }
type Crossing = {
    from: string, seconds: number, startedAt: number,
    -- Set once the next floor's fight has begun, then once its room is there.
    floor: number?, movedAt: number?, shownAt: number?,
    ground: Vector3, reduced: boolean,
    character: Model, root: BasePart, humanoid: Humanoid, fades: { Fade }, outline: Highlight, motes: ParticleEmitter,
    camera: Camera, cameraType: Enum.CameraType, eye: CFrame, field: number,
    gui: ScreenGui, cover: Frame, hud: ScreenGui?,
    gate: Model, light: PointLight?, pull: ParticleEmitter?, pullRate: number, rings: { Frame }, ringGui: SurfaceGui?,
    -- The hall keeps its gate, which moves by itself. A floor is gone afterwards.
    isHall: boolean,
}

local function makeMotes(root: BasePart): ParticleEmitter
    local motes = Instance.new("ParticleEmitter")
    motes.Name = "PortalMotes"
    motes.Color = ColorSequence.new(BODY, LIGHT)
    motes.LightEmission = 1
    motes.LightInfluence = 0
    motes.Size = NumberSequence.new(0.35, 0)
    motes.Lifetime = NumberRange.new(0.5, 0.9)
    motes.Speed = NumberRange.new(1, 4)
    motes.SpreadAngle = Vector2.new(180, 180)
    motes.Rate = 0
    motes.Shape = Enum.ParticleEmitterShape.Box
    motes.Parent = root
    return motes
end

-- Rings that spread over the gate like a stone dropped in water.
local function makeRings(veil: BasePart): (SurfaceGui, { Frame })
    local gui = Instance.new("SurfaceGui")
    gui.Name = "PortalRings"
    -- The side of the entrance. The front of a part looks north.
    gui.Face = Enum.NormalId.Back
    gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
    gui.PixelsPerStud = 40
    gui.LightInfluence = 0
    gui.Brightness = 2
    gui.ClipsDescendants = true
    local rings = {}
    for _ = 1, 3 do
        local ring = Instance.new("Frame")
        ring.AnchorPoint = Vector2.new(0.5, 0.5)
        ring.Position = UDim2.fromScale(0.5, 0.65)
        ring.BackgroundTransparency = 1
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = ring
        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.new(1, 1, 1)
        stroke.Thickness = 7
        stroke.Transparency = 1
        stroke.Parent = ring
        ring.Parent = gui
        table.insert(rings, ring)
    end
    gui.Parent = veil
    return gui, rings
end

-- The gate's own effects, once this screen has it: a burst as it opens, or stillness for reduced motion.
local function greet(gate: Model)
    local reduced = Theme.reducedMotionEnabled()
    for _, emitter in gate:GetDescendants() do
        if emitter:IsA("ParticleEmitter") and emitter.Name ~= "Flame" then
            if reduced then
                emitter.Enabled = false
                emitter:Clear()
            elseif emitter.Name == "Pull" then
                emitter:Emit(BURST)
            end
        end
    end
end

-- The uploaded room of this floor, or one the server built whole. The room of the encounter `from` was the last one.
local function isRoomShown(floor: number, from: string): boolean
    local tower = Workspace:FindFirstChild("Tower")
    for _, room in if tower then tower:GetChildren() else {} do
        local number = tonumber(room:GetAttribute("Room"))
        local isWhole = room:GetAttribute("Ambient") ~= nil
        if number and room:GetAttribute("EncounterId") ~= from and (isWhole or Workspace:FindFirstChild("Floor" .. number)) then
            return true
        end
    end
    return Workspace:FindFirstChild("Floor" .. floor) ~= nil
end

local function new(onEnter: (() -> ())?)
    local crossing: Crossing? = nil
    -- The win whose gate is being watched.
    local watching: string? = nil
    local hall = HallGate.new()

    local function finish()
        local now = crossing
        if not now then
            return
        end
        crossing = nil
        hall.rush(0)
        RunService:UnbindFromRenderStep(STEP)
        RunService:UnbindFromRenderStep(WALK)
        for _, fade in now.fades do
            fade.part.LocalTransparencyModifier = fade.before
        end
        now.outline:Destroy()
        now.motes:Destroy()
        now.gui:Destroy()
        if now.ringGui then
            now.ringGui:Destroy()
        end
        if now.hud then
            now.hud.Enabled = true
        end
        now.camera.FieldOfView = now.field
        -- Leave it alone if something else took the camera in the meantime.
        if now.camera.CameraType == Enum.CameraType.Scriptable then
            now.camera.CameraType = now.cameraType
        end
    end

    -- The player walks into the light by themselves. Their own keys wait.
    local function walk()
        local now = crossing
        if now then
            local offset = (now.ground - now.root.Position) * Vector3.new(1, 0, 1)
            Players.LocalPlayer:Move(if offset.Magnitude > 0.8 then offset.Unit else Vector3.zero)
        end
    end

    local function showBody(now: Crossing, look: PortalLook.Look)
        for _, fade in now.fades do
            fade.part.LocalTransparencyModifier = math.max(fade.before, 1 - look.body)
        end
        now.outline.FillTransparency = 1 - look.glow * 0.9
        now.outline.OutlineTransparency = 1 - look.glow
        now.outline.Enabled = look.body > 0.02
        now.motes.Rate = if look.body < 1 and look.body > 0 and not now.reduced then 220 else 0
        now.cover.BackgroundTransparency = 1 - look.light
    end

    -- Behind the light: the camera goes back to the player, who faces the new room.
    local function arrive(now: Crossing)
        now.shownAt = os.clock()
        now.motes.Acceleration = Vector3.new(0, 6, 0)
        if now.camera.CameraType == Enum.CameraType.Scriptable then
            now.camera.CameraType = now.cameraType
        end
        if now.hud then
            now.hud.Enabled = true
        end
    end

    local function step()
        local now = crossing
        if not now then
            return
        end
        local clock = os.clock()
        if now.humanoid.Health <= 0 or Players.LocalPlayer.Character ~= now.character
            or Workspace.CurrentCamera ~= now.camera
            or (not now.floor and clock - now.startedAt > now.seconds + GIVE_UP) then
            finish()
            return
        end
        local moved = now.movedAt
        if moved and not now.shownAt then
            local waited = clock - moved
            if waited >= COVER_LONGEST or (waited >= COVER_SECONDS and isRoomShown(now.floor :: number, now.from)) then
                arrive(now)
            end
        end
        local shown = now.shownAt
        if shown then
            local age = clock - shown
            local look = PortalLook.leave(age, now.reduced)
            showBody(now, look)
            now.camera.FieldOfView = now.field + WIDER * look.pull
            if age >= PortalLook.leaveSeconds then
                finish()
            end
            return
        end

        local age = clock - now.startedAt
        local look = PortalLook.enter(age, now.seconds, now.reduced)
        showBody(now, look)
        if not now.reduced then
            -- First behind the player, then after them into the gate.
            local behind = CFrame.lookAt(now.ground + EYE_FROM, now.ground + EYE_AT)
            local inside = CFrame.lookAt(now.ground + EYE_TO, now.ground + EYE_AT)
            now.camera.CFrame = now.eye:Lerp(behind, math.min(look.pull * 2, 1)):Lerp(inside, math.max(look.pull * 2 - 1, 0))
        end
        if now.isHall then
            hall.rush(look.glow)
        end
        for _, sheet in now.gate:GetChildren() do
            if not now.isHall and sheet:IsA("BasePart") and (sheet.Name == "Veil" or sheet.Name == "VeilPoint") then
                sheet.Transparency = 0.35 * (1 - look.glow)
            end
        end
        if now.pull and not now.isHall then
            now.pull.Rate = now.pullRate * (1 + (RUSH - 1) * look.glow)
        end
        if now.light and not now.isHall then
            now.light.Brightness = 2 + 5 * look.glow
        end
        for index, ring in now.rings do
            local progress = math.clamp((age / now.seconds - (index - 1) * 0.18) / 0.6, 0, 1)
            ring.Size = UDim2.fromOffset(40 + 420 * progress, 40 + 420 * progress)
            local stroke = ring:FindFirstChildOfClass("UIStroke")
            if stroke then
                stroke.Transparency = if progress > 0 and progress < 1 then 0.1 + 0.9 * progress else 1
            end
        end
    end

    local function begin(encounterId: string, gate: Model, seconds: number)
        local character, camera = Players.LocalPlayer.Character, Workspace.CurrentCamera
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local veil = gate:FindFirstChild("Veil")
        if crossing or not character or not camera or not root or not root:IsA("BasePart") or not humanoid
            or not playerGui or not veil or not veil:IsA("BasePart") then
            return
        end
        -- First of all: whatever else has the camera or hides the HUD gives them back, before both are remembered here.
        if onEnter then
            onEnter()
        end
        local reduced = Theme.reducedMotionEnabled()
        local fades: { Fade } = {}
        for _, part in character:GetDescendants() do
            if part:IsA("BasePart") then
                table.insert(fades, { part = part, before = part.LocalTransparencyModifier })
            end
        end
        local outline = Instance.new("Highlight")
        outline.FillColor, outline.OutlineColor = BODY, LIGHT
        outline.FillTransparency, outline.OutlineTransparency = 1, 1
        outline.DepthMode = Enum.HighlightDepthMode.Occluded
        outline.Adornee = character
        outline.Parent = character
        local gui = Instance.new("ScreenGui")
        gui.Name = "ASCENDPortal"
        gui.IgnoreGuiInset = true
        gui.ResetOnSpawn = false
        gui.DisplayOrder = DISPLAY_ORDER
        local cover = Instance.new("Frame")
        cover.Size = UDim2.fromScale(1, 1)
        cover.BorderSizePixel = 0
        cover.BackgroundColor3 = LIGHT
        cover.BackgroundTransparency = 1
        cover.Parent = gui
        gui.Parent = playerGui
        local hud = playerGui:FindFirstChild(HUD)
        local motes = makeMotes(root)
        local ground = veil.Position - Vector3.yAxis * veil.Size.Y / 2
        -- What is left of the body drifts into the gate.
        motes.Acceleration = Vector3.new(0, 4, -26)
        local ringGui: SurfaceGui?, rings: { Frame } = nil, {}
        if not reduced then
            ringGui, rings = makeRings(veil)
        end
        local pull = gate:FindFirstChild("Pull", true)
        local now: Crossing = {
            from = encounterId, seconds = seconds, startedAt = os.clock(),
            floor = nil, movedAt = nil, shownAt = nil,
            ground = ground, reduced = reduced,
            character = character, root = root, humanoid = humanoid, fades = fades, outline = outline, motes = motes,
            camera = camera, cameraType = camera.CameraType, eye = camera.CFrame, field = camera.FieldOfView,
            gui = gui, cover = cover, hud = if hud and hud:IsA("ScreenGui") and hud.Enabled then hud else nil,
            gate = gate,
            pull = if pull and pull:IsA("ParticleEmitter") then pull else nil,
            pullRate = if pull and pull:IsA("ParticleEmitter") then pull.Rate else 0,
            light = veil:FindFirstChildOfClass("PointLight"), rings = rings, ringGui = ringGui,
            isHall = encounterId == HALL,
        }
        crossing = now
        local sign = veil:FindFirstChildOfClass("BillboardGui")
        if sign then
            sign.Enabled = false
        end
        if now.hud then
            now.hud.Enabled = false
        end
        if not reduced then
            camera.CameraType = Enum.CameraType.Scriptable
        end
        -- Right after the game has read the player's keys.
        RunService:BindToRenderStep(WALK, Enum.RenderPriority.Input.Value + 1, walk)
        RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
    end

    -- The server marks the gate of this player's room when they step into it.
    local function watch(encounterId: string)
        local greeted = false
        while watching == encounterId do
            local tower = Workspace:FindFirstChild("Tower")
            for _, room in if tower then tower:GetChildren() else {} do
                local gate = if room:GetAttribute("EncounterId") == encounterId then room:FindFirstChild("Gate") else nil
                local seconds = gate and gate:GetAttribute("Crossing")
                if gate and gate:IsA("Model") and not greeted
                    and gate:FindFirstChild("Pull", true) and gate:FindFirstChild("Mist", true) then
                    -- The gate itself arrives before its parts.
                    greeted = true
                    greet(gate)
                end
                if gate and gate:IsA("Model") and type(seconds) == "number" then
                    watching = nil
                    begin(encounterId, gate, seconds)
                    return
                end
            end
            RunService.Heartbeat:Wait()
        end
    end

    local function onRun(update: any)
        if type(update) ~= "table" or type(update.encounterId) ~= "string" or type(update.floor) ~= "number" then
            return
        end
        local id = update.encounterId
        if update.phase == "Cleared" and update.returnsAt == nil then
            if watching ~= id and not crossing then
                watching = id
                task.spawn(watch, id)
            end
            return
        end
        watching = nil
        local now = crossing
        if not now then
            return
        elseif update.phase == "Combat" or update.phase == "Boss" then
            if id ~= now.from and not now.floor then
                now.floor, now.movedAt = update.floor, os.clock()
                -- The last step into the gate would carry on into the next room.
                RunService:UnbindFromRenderStep(WALK)
                Players.LocalPlayer:Move(Vector3.zero)
            end
        else
            -- Sent home, or defeated.
            finish()
        end
    end

    -- The server takes the player in, by the gate of the hall.
    local function onHall()
        local seconds, gate = Players.LocalPlayer:GetAttribute("GateSeconds"), hall.model()
        if type(seconds) == "number" and gate then
            begin(HALL, gate, seconds)
        end
    end

    local function onState(state: any)
        if type(state) == "table" then
            hall.wake(state.powerId ~= nil)
        end
    end

    local function listen(name: string, handle: (any) -> ())
        while true do
            local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
            local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
            local event = network and network:WaitForChild(name, REMOTE_TIMEOUT)
            if event and event:IsA("RemoteEvent") then
                event.OnClientEvent:Connect(handle)
                return
            end
            task.wait(5)
        end
    end

    return {
        init = function() end,
        start = function()
            Players.LocalPlayer.CharacterAdded:Connect(finish)
            task.spawn(listen, "RunChanged", onRun)
            task.spawn(listen, "StateChanged", onState)
            Players.LocalPlayer:GetAttributeChangedSignal("GateAt"):Connect(onHall)
            RunService.PreRender:Connect(hall.step)
        end,
    }
end

return table.freeze({ new = new })
