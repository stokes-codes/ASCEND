--!strict
-- Covers a mixed room with uploaded pieces, on this screen only, in the color of its mood. The server's blocks stay solid.
-- A room whose pieces do not load stays as the server built it.
local FloorLayout = require(script.Parent.FloorLayout)
local FloorRooms = require(script.Parent.FloorRooms)
local RoomDress = require(script.Parent.RoomDress)
local SeeThrough = require(script.Parent.SeeThrough)

-- A pillar or crate with everything that is drawn for it.
export type Screen = { block: SeeThrough.Block, parts: { MeshPart }, shown: number }

local AT_ONCE = 8
-- How far the pieces turn from their own color to that of the mood.
local TINT = 0.75

-- Yields. True when every piece of this floor is here.
local function load(floor: number): boolean
    if not RoomDress.kitOf(floor) then
        return false
    end
    local loading, whole = 0, true
    for _, want in RoomDress.pieces(floor) do
        while loading >= AT_ONCE do
            task.wait()
        end
        loading += 1
        task.spawn(function()
            local ok, part = pcall(FloorRooms.loadSingle, want.floor, want.name)
            whole = whole and ok and part ~= nil
            loading -= 1
        end)
    end
    while loading > 0 do
        task.wait()
    end
    return whole
end

-- The color as a light one, so that textures stay visible.
local function tintOf(color: Color3): Color3
    local brightest = math.max(color.R, color.G, color.B, 0.01)
    return Color3.new(1, 1, 1):Lerp(Color3.new(color.R / brightest, color.G / brightest, color.B / brightest), TINT)
end

-- The lamps, where the server put them.
local function light(room: Model)
    local lamps = Instance.new("Model")
    lamps.Name = "Lamps"
    for _, place in room:GetChildren() do
        local color = place:GetAttribute("Light")
        if place:IsA("BasePart") and typeof(color) == "Color3" then
            local holder = Instance.new("Part")
            holder.Name = "Lamp"
            holder.Anchored = true
            holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow = false, false, false, false
            holder.Transparency = 1
            holder.Size = place.Size
            holder.CFrame = place.CFrame
            local lamp = Instance.new("PointLight")
            lamp.Color = color
            lamp.Range = tonumber(place:GetAttribute("Range")) or 30
            lamp.Brightness = tonumber(place:GetAttribute("Brightness")) or 1
            lamp.Parent = holder
            holder.Parent = lamps
        end
    end
    lamps.Parent = room
end

-- Returns what can stand between the camera and the player. Roblox's camera does not see the hidden blocks behind it.
local function show(room: Model, floor: number): { Screen }
    local screens: { Screen } = {}
    local solids, blocks = {}, {} :: { [string]: BasePart }
    local middle = room:GetPivot()
    for _, block in room:GetChildren() do
        if block:IsA("BasePart") and block.Name ~= "Decor" and block.Name ~= "Plain" then
            local at = middle:PointToObjectSpace(block.Position)
            local _, turn = block.CFrame:ToOrientation()
            blocks[block.Name] = block
            table.insert(solids, {
                name = block.Name, at = { at.X, at.Y, at.Z }, size = { block.Size.X, block.Size.Y, block.Size.Z }, turn = math.deg(turn),
            })
        end
    end
    local color = room:GetAttribute("Tint")
    local tint = if typeof(color) == "Color3" then tintOf(color) else Color3.new(1, 1, 1)
    local dress = Instance.new("Model")
    dress.Name = "Dress"
    for _, item in RoomDress.plan(solids, floor) do
        local layout = FloorLayout.floors[item.floor]
        local sideways = item.kind == "Wall" and RoomDress.isSideways(item.floor)
        local scale = if sideways
            then Vector3.new(item.scale[3], item.scale[2], item.scale[1])
            else Vector3.new(item.scale[1], item.scale[2], item.scale[3])
        local at = middle * CFrame.new(item.at[1], item.at[2], item.at[3])
            * CFrame.Angles(0, math.rad(item.turn - (if sideways then 90 else 0)), 0)
        local parts: { MeshPart } = {}
        for _, name in item.pieces do
            local template = FloorRooms.loadSingle(item.floor, name)
            if template then
                local part, piece = template:Clone(), layout.pieces[name]
                local size, center = piece.size, piece.center
                part.Size = Vector3.new(size[1], size[2], size[3]) * scale
                part.CFrame = at * CFrame.new(Vector3.new(center[1], center[2], center[3]) * scale)
                local surface = part:FindFirstChildOfClass("SurfaceAppearance")
                if surface then
                    surface.Color = tint
                end
                part.Parent = dress
                table.insert(parts, part)
            end
        end
        if item.kind == "Pillar" or item.kind == "Cover" then
            local block = blocks[item.on]
            local _, turn = block.CFrame:ToOrientation()
            table.insert(screens, {
                block = { at = block.Position :: any, half = (block.Size / 2) :: any, turn = math.deg(turn) }, parts = parts, shown = 0,
            })
        end
    end
    dress.Parent = room
    for _, name in RoomDress.hidden(solids) do
        blocks[name].Transparency = 1
        blocks[name].CastShadow = false
    end
    for _, block in room:GetChildren() do
        if block.Name == "Plain" and block:IsA("BasePart") then
            block.Transparency = 1
            block.CastShadow = false
        end
    end
    return screens
end

return table.freeze({ load = load, light = light, show = show })
