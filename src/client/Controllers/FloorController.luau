--!strict
-- Covers the server's plain room of Floors 2 to 5 with the uploaded one, on this screen only, and sets its light.
-- While a room is still loading, or if it never does, the plain room stays visible and the fight is the same.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Art = script.Parent.Parent.Art
local FloorLayout = require(Art.FloorLayout)
local FloorRooms = require(Art.FloorRooms)

local REMOTE_TIMEOUT = 10
-- How long the server's room may take to show here.
local ARRIVE_SECONDS = 5

local function rgb(c: { number }): Color3
    return Color3.fromRGB(c[1], c[2], c[3])
end

local function new()
    -- The fight whose room is wanted. Loading yields, and the player may have moved on by then.
    local current: string? = nil
    local loading: { [number]: boolean } = {}
    local covering: RBXScriptConnection? = nil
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

    local function setLight(floor: FloorLayout.Floor)
        local ambient, haze = rgb(floor.ambient), rgb(floor.haze)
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

    local function leave()
        current = nil
        if covering then
            covering:Disconnect()
            covering = nil
        end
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

    local function enter(encounterId: string, number: number)
        local floor = FloorLayout.floors[number]
        local ready = floor ~= nil and ensure(number)
        local room = if ready then findRoom(encounterId) else nil
        if room and current == encounterId and FloorRooms.show(number, room:GetPivot()) then
            covering = room.ChildAdded:Connect(cover)
            for _, block in room:GetChildren() do
                cover(block)
            end
            setLight(floor)
        end
        -- Get the next one ready during this fight.
        local tower = Workspace:FindFirstChild("Tower")
        local last = tower and tower:GetAttribute("LastFloor")
        if type(last) == "number" and number < last and FloorLayout.floors[number + 1] then
            ensure(number + 1)
        end
    end

    local function onRun(update: any)
        if type(update) ~= "table" or type(update.encounterId) ~= "string" or type(update.floor) ~= "number" then
            return
        end
        if (update.phase == "Combat" or update.phase == "Boss") and update.encounterId ~= current then
            leave()
            current = update.encounterId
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
            task.spawn(listen)
        end,
    }
end

return table.freeze({ new = new })
