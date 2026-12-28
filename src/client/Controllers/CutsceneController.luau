--!strict
-- Plays a short scene on this screen only. The server is not told and does not wait, so a scene must never keep a
-- player from their fight: Skip, any step or combat key, a hit, or the end of the fight gives the camera back.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CutsceneOverlay = require(script.Parent.Parent.UI.CutsceneOverlay)
local CutsceneShots = require(script.Parent.Parent.Effects.CutsceneShots)

local STEP = "ASCENDCutscene"
local REMOTE_TIMEOUT = 10
-- How long the server's move to the arena may take to show here.
local ARRIVE_SECONDS = 1.5
local ARRIVE_DISTANCE = 60
-- The press that entered the tower can still be held down when the scene starts.
local INPUT_GRACE = 0.35
-- Covers touch controls and anything else that moves the player without a key press here.
local WALKED = 1
-- The combat HUD would show around the bars.
local HUD = "ASCENDSlice0"

type Playing = {
    character: Model, root: BasePart, humanoid: Humanoid, frame: CFrame, startedAt: number,
    hud: ScreenGui?,
    camera: Camera, cameraType: Enum.CameraType, connections: { RBXScriptConnection },
}

local function new()
    local overlay: CutsceneOverlay.CutsceneOverlayHandle? = nil
    local playing: Playing? = nil
    local fighting = false
    -- The server's number. Hits in a fight never change Humanoid.Health.
    local health: number? = nil
    -- Once per visit to the game. A retry goes straight to the fight.
    local seen = false

    local function finish()
        local current = playing
        if not current then
            return
        end
        playing = nil
        RunService:UnbindFromRenderStep(STEP)
        for _, connection in current.connections do
            connection:Disconnect()
        end
        if overlay then
            overlay.hide()
        end
        if current.hud then
            current.hud.Enabled = true
        end
        -- Leave it alone if something else took the camera in the meantime.
        if current.camera.CameraType == Enum.CameraType.Scriptable then
            current.camera.CameraType = current.cameraType
        end
    end

    local function step()
        local current = playing
        if not current then
            return
        end
        local humanoid = current.humanoid
        local age = os.clock() - current.startedAt
        local at, look = CutsceneShots.sample(CutsceneShots.CinderLanding, age)
        local moved = (current.root.Position - current.frame.Position) * Vector3.new(1, 0, 1)
        local walks = age > INPUT_GRACE and (humanoid.MoveDirection.Magnitude > 0.1 or moved.Magnitude > WALKED)
        if not at or not look or walks or not fighting or humanoid.Health <= 0
            or Players.LocalPlayer.Character ~= current.character
            or Workspace.CurrentCamera ~= current.camera then
            finish()
            return
        end
        local place = current.frame * Vector3.new(at.x, at.y, at.z)
        current.camera.CFrame = CFrame.lookAt(place, current.frame * Vector3.new(look.x, look.y, look.z))
    end

    local function play(character: Model, root: BasePart, humanoid: Humanoid)
        local camera, shown = Workspace.CurrentCamera, overlay
        if playing or not camera or not shown then
            return
        end
        local facing = root.CFrame.LookVector * Vector3.new(1, 0, 1)
        if facing.Magnitude < 1e-3 then
            return
        end
        local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
        local hud = playerGui and playerGui:FindFirstChild(HUD)
        local current: Playing = {
            character = character, root = root, humanoid = humanoid,
            frame = CFrame.lookAlong(root.Position, facing), startedAt = os.clock(),
            camera = camera, cameraType = camera.CameraType, connections = {},
            hud = if hud and hud:IsA("ScreenGui") and hud.Enabled then hud else nil,
        }
        playing = current
        camera.CameraType = Enum.CameraType.Scriptable
        if current.hud then
            current.hud.Enabled = false
        end
        shown.show({ title = "Cinder Landing", subtitle = "Floor 1", onSkip = finish })
        table.insert(current.connections, UserInputService.InputBegan:Connect(function(input, processed)
            local isPress = input.UserInputType == Enum.UserInputType.Keyboard
                or input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Gamepad1
            if isPress and not processed and os.clock() - current.startedAt > INPUT_GRACE then
                finish()
            end
        end))
        RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
        step()
    end

    -- The room the player stands in, once the server has moved them and it has arrived here.
    local function hasArrived(root: BasePart): boolean
        for _, folder in Workspace:GetChildren() do
            if not folder:IsA("Folder") then
                continue
            end
            -- Every player in the tower has a room of this name.
            for _, room in folder:GetChildren() do
                -- The middle of the model will not do: effect parts parked at the world origin pull it away.
                local floor = if room.Name == "CinderLanding" then room:FindFirstChild("Floor") else nil
                if floor and floor:IsA("BasePart") and (floor.Position - root.Position).Magnitude < ARRIVE_DISTANCE then
                    return true
                end
            end
        end
        return false
    end

    local function enter()
        local deadline = os.clock() + ARRIVE_SECONDS
        while fighting and os.clock() < deadline do
            local character = Players.LocalPlayer.Character
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if character and humanoid and root and root:IsA("BasePart") and hasArrived(root) then
                -- A moving camera is what reduced motion asks us to leave out.
                if not GuiService.ReducedMotionEnabled and humanoid.Health > 0 then
                    play(character, root, humanoid)
                end
                return
            end
            task.wait(0.05)
        end
    end

    local function onRun(update: any)
        if type(update) ~= "table" then
            return
        end
        local wasFighting = fighting
        fighting = update.phase == "Combat" and update.floor == 1
        if fighting and not wasFighting and not seen then
            seen = true
            task.spawn(enter)
        end
    end

    local function onState(update: any)
        if type(update) ~= "table" or type(update.health) ~= "number" then
            return
        end
        if health and update.health < health then
            finish()
        end
        health = update.health
    end

    local function listen(name: string, handle: (update: any) -> ())
        task.spawn(function()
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
        end)
    end

    return {
        init = function() end,
        start = function()
            overlay = CutsceneOverlay.new(Players.LocalPlayer:WaitForChild("PlayerGui"))
            listen("RunChanged", onRun)
            listen("StateChanged", onState)
        end,
    }
end

return table.freeze({ new = new })
