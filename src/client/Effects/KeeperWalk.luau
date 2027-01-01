--!strict
-- Lets the Keeper of the Sanctuary walk with their lantern, on this screen only. The server's Keeper never moves.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CutsceneShots = require(script.Parent.CutsceneShots)
local ModelLibrary = require(script.Parent.Parent.Art.ModelLibrary)

-- What client/Art/WorldModels puts there, and the part of it that shines.
local LANTERN = ModelLibrary.nameOf("Lantern")
local PIECES = { ModelLibrary.nameOf("Keeper"), LANTERN }
local LIGHT = Color3.fromRGB(196, 168, 255)
local RANGE, BRIGHTNESS = 20, 2.4
local SWAY, SWAY_SPEED = 0.07, 7
local HOME_SECONDS = 4

type Piece = { part: BasePart, home: CFrame }
export type Walk = {
    walk: (time: number) -> (),
    -- Back to their own place, on foot unless `atOnce`.
    leave: (atOnce: boolean) -> (),
}

local function getRoom(): (Instance?, CFrame?)
    local tower = Workspace:FindFirstChild("Tower")
    local room = tower and tower:FindFirstChild("Sanctuary")
    local floor = room and room:FindFirstChild("Floor")
    if room and floor and floor:IsA("BasePart") then
        return room, floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
    end
    return nil, nil
end

-- The middle of the Sanctuary's floor.
local function findMiddle(): CFrame?
    local _, middle = getRoom()
    return middle
end

-- Nothing while the room or the uploaded model has not arrived.
local function find(): Walk?
    local room, middle = getRoom()
    if not room or not middle then
        return nil
    end
    local pieces: { Piece } = {}
    local lantern: BasePart? = nil
    for _, child in room:GetChildren() do
        if child:IsA("MeshPart") and table.find(PIECES, child.Name) then
            table.insert(pieces, { part = child :: BasePart, home = child.CFrame })
            if child.Name == LANTERN then
                lantern = child
            end
        end
    end
    local holder = lantern
    if #pieces < #PIECES or not holder then
        return nil
    end
    local homeX, homeZ = CutsceneShots.keeperAt(0)
    local home = middle * CFrame.new(homeX, 0, homeZ)
    local light = Instance.new("PointLight")
    light.Color, light.Range, light.Brightness = LIGHT, RANGE, BRIGHTNESS
    light.Parent = holder

    local atX, atZ = homeX, homeZ
    -- The model looks along +z.
    local function place(x: number, z: number, turned: boolean)
        local far = Vector3.new(x - atX, 0, z - atZ).Magnitude > 1e-3
        atX, atZ = x, z
        local endX, endZ = CutsceneShots.keeperAt(math.huge)
        local yaw = math.atan2(endX - homeX, endZ - homeZ) + (if turned then math.pi else 0)
        local sway = if far then math.abs(math.sin(os.clock() * SWAY_SPEED)) * SWAY else 0
        local frame = middle * CFrame.new(x, sway, z) * CFrame.Angles(0, yaw, 0)
        for _, piece in pieces do
            piece.part.CFrame = frame * home:ToObjectSpace(piece.home)
        end
    end
    local function restore()
        light:Destroy()
        for _, piece in pieces do
            piece.part.CFrame = piece.home
        end
    end

    local left = false
    return {
        walk = function(time: number)
            if not left then
                local x, z = CutsceneShots.keeperAt(time)
                place(x, z, false)
            end
        end,
        leave = function(atOnce: boolean)
            if left then
                return
            end
            left = true
            if atOnce then
                restore()
                return
            end
            local fromX, fromZ, startedAt = atX, atZ, os.clock()
            local connection: RBXScriptConnection
            connection = RunService.RenderStepped:Connect(function()
                local part = (os.clock() - startedAt) / HOME_SECONDS
                if part >= 1 then
                    connection:Disconnect()
                    restore()
                else
                    place(fromX + (homeX - fromX) * part, fromZ + (homeZ - fromZ) * part, true)
                end
            end)
        end,
    }
end

return table.freeze({ find = find, findMiddle = findMiddle })
