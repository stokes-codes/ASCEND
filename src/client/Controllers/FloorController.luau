--!strict
-- Covers the server's plain room of Floors 2 to 5 with the uploaded one, on this screen only, and sets its light.
-- While a room is still loading, or if it never does, the plain room stays visible and the fight is the same.
-- It also keeps the camera inside the room on every floor, and looks through a pillar that hides the player.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Art = script.Parent.Parent.Art
local FloorLayout = require(Art.FloorLayout)
local FloorRooms = require(Art.FloorRooms)
local KitRoom = require(Art.KitRoom)
local KitRooms = require(Art.KitRooms)
local RoomArrival = require(Art.RoomArrival)
local RoomCamera = require(Art.RoomCamera)
local RoomDresser = require(Art.RoomDresser)
local SeeThrough = require(Art.SeeThrough)
local StalkerSkin = require(Art.StalkerSkin)

local REMOTE_TIMEOUT = 10
-- How long the server's room may take to show here.
local ARRIVE_SECONDS = 5
local CAMERA_STEP = "AscendRoomCamera"
-- How far the camera stays off the wall of a room that came in one piece.
local OFF_WALL = 0.8

local function rgb(c: { number }): Color3
    return Color3.fromRGB(c[1], c[2], c[3])
end

local function new()
    -- The fight whose room is wanted. Loading yields, and the player may have moved on by then.
    local current: string? = nil
    local loading: { [number]: boolean } = {}
    local covering: RBXScriptConnection? = nil
    -- Where the camera may be, once the room's walls are here.
    local limits: RoomCamera.Box? = nil
    local measuring: RBXScriptConnection? = nil
    -- Limitless says before every wave who comes next.
    local foretelling: RBXScriptConnection? = nil
    -- The pillars and crates of a mixed room.
    local screens: { RoomDresser.Screen } = {}
    -- The blocks of a room that came in one piece. Its walls are round or slanted, so the camera asks them, not a box.
    local walls: RaycastParams? = nil
    local isNight = false
    -- What the light was before, to put back in the Sanctuary.
    local undo: { () -> () } = {}

    local function ensure(number: number): boolean
        while loading[number] do
            task.wait()
        end
        loading[number] = true
        local ok, ready = pcall(FloorRooms.load, number)
        loading[number] = nil
        if not ok then
            warn(`[ASCEND] Floor {number} not loaded: {ready}`)
        end
        return ok and ready == true
    end

    local function set(instance: Instance?, values: { [string]: any })
        if not instance then
            return
        end
        for name, value in values do
            local before = (instance :: any)[name]
            table.insert(undo, function()
                (instance :: any)[name] = before
            end)
            ;(instance :: any)[name] = value
        end
    end

    local function setLight(ambient: Color3, haze: Color3)
        -- The rooms bring their own lamps.
        set(Lighting, {
            Ambient = ambient, OutdoorAmbient = ambient, Brightness = 0, ClockTime = 0,
            EnvironmentDiffuseScale = 0.2, EnvironmentSpecularScale = 0.2,
        })
        set(Lighting:FindFirstChild("AscendAtmosphere"), {
            Color = haze, Decay = haze, Density = 0.18, Haze = 0.6, Glare = 0, Offset = 0,
        })
        set(Lighting:FindFirstChild("AscendGrade"), { Contrast = 0.04, Saturation = -0.08, TintColor = Color3.new(1, 1, 1) })
        set(Lighting:FindFirstChild("AscendBloom"), { Intensity = 0.35, Size = 18, Threshold = 1.3 })
        local sky = Instance.new("Sky")
        sky.StarCount = 0
        sky.CelestialBodiesShown = false
        sky.Parent = Lighting
        table.insert(undo, function()
            sky:Destroy()
        end)
    end

    -- The Bastion lies under the open sky. Provisional until its models are there.
    local function setNight()
        local blue = Color3.fromRGB(74, 80, 112)
        set(Lighting, {
            Ambient = blue, OutdoorAmbient = blue, Brightness = 1.4, ClockTime = 0, GeographicLatitude = 28,
            EnvironmentDiffuseScale = 0.3, EnvironmentSpecularScale = 0.3,
        })
        set(Lighting:FindFirstChild("AscendAtmosphere"), {
            Color = Color3.fromRGB(58, 62, 96), Decay = Color3.fromRGB(28, 26, 48), Density = 0.3, Haze = 1.4, Glare = 0, Offset = 0.1,
        })
        set(Lighting:FindFirstChild("AscendGrade"), { Contrast = 0.06, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
        local sky = Instance.new("Sky")
        sky.StarCount, sky.MoonAngularSize = 3000, 16
        sky.Parent = Lighting
        table.insert(undo, function()
            sky:Destroy()
        end)
    end

    local function leave()
        isNight = false
        current = nil
        if covering then
            covering:Disconnect()
            covering = nil
        end
        if measuring then
            measuring:Disconnect()
            measuring = nil
        end
        if foretelling then
            foretelling:Disconnect()
            foretelling = nil
        end
        limits = nil
        screens = {}
        walls = nil
        FloorRooms.hide()
        for index = #undo, 1, -1 do
            undo[index]()
        end
        table.clear(undo)
    end

    -- Only what is seen changes. The blocks stay solid.
    local function cover(block: Instance)
        if block:IsA("BasePart") then
            block.Transparency = 1
            block.CastShadow = false
        end
    end

    local function findRoom(encounterId: string): Model?
        local deadline = os.clock() + ARRIVE_SECONDS
        while current == encounterId and os.clock() < deadline do
            local tower = Workspace:FindFirstChild("Tower")
            for _, room in if tower then tower:GetChildren() else {} do
                if room:IsA("Model") and room:GetAttribute("EncounterId") == encounterId then
                    return room
                end
            end
            task.wait()
        end
        return nil
    end

    -- The server says which room it built.
    local function roomNumber(room: Model, floor: number): number
        return tonumber(room:GetAttribute("Room")) or floor
    end

    -- Does not wait for the uploaded room: the plain one is open above too.
    local function holdCamera(encounterId: string, floorNumber: number)
        local room = findRoom(encounterId)
        if not room or current ~= encounterId then
            return
        end
        local number = roomNumber(room, floorNumber)
        local function measure()
            local solids = {}
            for _, block in room:GetChildren() do
                if block:IsA("BasePart") and block.Name ~= "Decor" and block.Name ~= "Plain" and block.Name ~= "Torch" then
                    local _, turn = block.CFrame:ToOrientation()
                    table.insert(solids, {
                        name = block.Name, position = block.Position :: any, size = block.Size :: any, turn = math.deg(turn),
                    })
                end
            end
            limits = RoomCamera.box(solids, number)
        end
        measuring = room.ChildAdded:Connect(measure)
        measure()
    end

    -- What stands in front of the player is seen through until it is out of the way, or a cutscene has the camera.
    local function stepScreens(head: vector, eye: vector?, seconds: number)
        for _, screen in screens do
            local isBetween = false
            if eye then
                for _, block in screen.blocks do
                    isBetween = isBetween or SeeThrough.isBetween(block, head, eye)
                end
            end
            local shown = SeeThrough.fade(screen.shown, isBetween, seconds)
            if shown ~= screen.shown then
                screen.shown = shown
                for _, part in screen.parts do
                    part.LocalTransparencyModifier = shown
                end
            end
        end
    end

    -- The player's own body, while the camera is pressed against it.
    local faded: { BasePart | Decal } = {}
    local function fadeBody(much: number)
        if much > 0 and #faded == 0 then
            local character = Players.LocalPlayer.Character
            for _, part in if character then character:GetDescendants() else {} do
                if part:IsA("BasePart") or part:IsA("Decal") then
                    table.insert(faded, part)
                end
            end
        end
        for _, part in faded do
            (part :: any).LocalTransparencyModifier = much
        end
        if much == 0 then
            table.clear(faded)
        end
    end

    -- The lobby, while the player is in it.
    local function restingIn(): RoomCamera.Box?
        local name = Players.LocalPlayer:GetAttribute("Room")
        if type(name) ~= "string" then
            return nil
        end
        local height = RoomCamera.HEIGHTS[name]
        local tower = if height then Workspace:FindFirstChild("Tower") else nil
        local room = tower and tower:FindFirstChild(name)
        local floor = room and room:FindFirstChild("Floor")
        if height and floor and floor:IsA("BasePart") then
            return RoomCamera.inside((floor.Position + Vector3.yAxis * floor.Size.Y / 2) :: any, floor.Size :: any, height)
        end
        return nil
    end

    -- The player keeps the lobby's name on them during Limitless, so a fight counts first.
    local function stepNight()
        local tower = if current == nil and Players.LocalPlayer:GetAttribute("Room") == "Lobby" then Workspace:FindFirstChild("Tower") else nil
        local isWanted = tower ~= nil and tower:FindFirstChild("Bastion") ~= nil
        if isWanted ~= isNight and current == nil then
            leave()
            isNight = isWanted
            if isWanted then
                setNight()
            end
        end
    end

    -- Right after Roblox placed the camera. Cutscenes and the gate use a camera of their own.
    local function stepCamera(seconds: number)
        stepNight()
        local camera = Workspace.CurrentCamera
        local resting = restingIn()
        local limits, walls = resting or limits, if resting then nil else walls
        if not limits or not camera or camera.CameraType ~= Enum.CameraType.Custom then
            stepScreens(vector.zero, nil, seconds)
            fadeBody(0)
            return
        end
        local eye = camera.CFrame.Position
        local kept = RoomCamera.keepInside(limits, camera.Focus.Position :: any, eye :: any) :: any
        if walls then
            local head = camera.Focus.Position
            local hit = Workspace:Raycast(head, kept - head, walls)
            if hit then
                kept = head + (hit.Position - head) * math.max(0, 1 - OFF_WALL / math.max(hit.Distance, 0.01))
            end
        end
        if kept ~= eye then
            camera.CFrame = camera.CFrame.Rotation + kept
        end
        fadeBody(if kept ~= eye then RoomCamera.fade((kept - camera.Focus.Position).Magnitude) else 0)
        stepScreens(camera.Focus.Position :: any, kept, seconds)
    end

    local function enter(encounterId: string, floorNumber: number)
        local room = findRoom(encounterId)
        if not room then
            return
        end
        StalkerSkin.expect(room:GetAttribute("Foes"))
        if current == encounterId then
            foretelling = room:GetAttributeChangedSignal("Foes"):Connect(function()
                StalkerSkin.expect(room:GetAttribute("Foes"))
            end)
        end
        local function isWanted(): boolean
            return current == encounterId and room.Parent ~= nil
        end
        -- When the rest never comes, what is here still gets its light.
        if not RoomArrival.wait(room, ARRIVE_SECONDS, isWanted, os.clock, function() task.wait() end) and not isWanted() then
            return
        end
        local number = roomNumber(room, floorNumber)
        local floor = FloorLayout.floors[number]
        if floor and ensure(number) and room.Parent and current == encounterId and FloorRooms.show(number, room:GetPivot()) then
            covering = room.ChildAdded:Connect(cover)
            for _, block in room:GetChildren() do
                cover(block)
            end
            setLight(rgb(floor.ambient), rgb(floor.haze))
        end
        -- The rooms above are whole as the server builds them and only bring their light.
        local ambient, haze = room:GetAttribute("Ambient"), room:GetAttribute("Haze")
        if not floor and typeof(ambient) == "Color3" and typeof(haze) == "Color3" and current == encounterId then
            setLight(ambient, haze)
            RoomDresser.light(room)
            if KitRooms[room.Name] then
                if KitRoom.load(room.Name) and room.Parent and current == encounterId then
                    KitRoom.show(room.Name, room:GetPivot(), room)
                    for _, block in room:GetChildren() do
                        cover(block)
                    end
                end
            elseif RoomDresser.load(number, room:GetAttribute("Models"), room:GetAttribute("Whole") ~= nil) and room.Parent and current == encounterId then
                screens = RoomDresser.show(room, number)
                if room:GetAttribute("Whole") then
                    local params, blocks = RaycastParams.new(), {} :: { Instance }
                    params.FilterType = Enum.RaycastFilterType.Include
                    for _, block in room:GetChildren() do
                        if block:IsA("BasePart") then
                            table.insert(blocks, block)
                        end
                    end
                    params.FilterDescendantsInstances = blocks
                    walls = params
                end
            end
        end
        -- Get the next one ready during this fight.
        local after = tonumber(room:GetAttribute("NextRoom"))
        if after and FloorLayout.floors[after] then
            ensure(after)
        elseif after then
            RoomDresser.load(after, room:GetAttribute("NextModels"), room:GetAttribute("NextIsWhole") == true)
        end
    end

    local function onRun(update: any)
        if type(update) ~= "table" or type(update.encounterId) ~= "string" or type(update.floor) ~= "number" then
            return
        end
        if (update.phase == "Combat" or update.phase == "Boss") and update.encounterId ~= current then
            leave()
            current = update.encounterId
            task.spawn(holdCamera, update.encounterId, update.floor)
            task.spawn(enter, update.encounterId, update.floor)
        end
    end

    local function listen()
        while true do
            local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
            local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
            local event = network and network:WaitForChild("RunChanged", REMOTE_TIMEOUT)
            if event and event:IsA("RemoteEvent") then
                event.OnClientEvent:Connect(onRun)
                return
            end
            task.wait(5)
        end
    end

    return {
        init = function() end,
        start = function()
            -- Floors are entered with the same character. A new one always starts in the Sanctuary.
            Players.LocalPlayer.CharacterAdded:Connect(leave)
            Players.LocalPlayer.CameraMaxZoomDistance = RoomCamera.FARTHEST
            RunService:BindToRenderStep(CAMERA_STEP, Enum.RenderPriority.Camera.Value + 1, stepCamera)
            task.spawn(listen)
        end,
    }
end

return table.freeze({ new = new })
