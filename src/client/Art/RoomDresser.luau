--!strict
-- Covers a room above Floor 5 with uploaded models, on this screen only: a whole room of Gemini's where the server built
-- one, else pieces for its walls, floor, cover and landmark in the color of its mood. The server's blocks stay solid.
-- A room whose pieces do not load stays as the server built it.
local UserInputService = game:GetService("UserInputService")

local FloorLayout = require(script.Parent.FloorLayout)
local FloorRooms = require(script.Parent.FloorRooms)
local KitLibrary = require(script.Parent.KitLibrary)
local RoomDress = require(script.Parent.RoomDress)
local SeeThrough = require(script.Parent.SeeThrough)

-- A pillar, crate or landmark with everything that is drawn for it.
export type Screen = { blocks: { SeeThrough.Block }, parts: { MeshPart }, shown: number }

local AT_ONCE = 8
-- How far the pieces turn from their own color to that of the mood.
local TINT = 0.75
-- Gemini's kits have the colors of their realm already, in a stone so pale that the lamps wash it out. This much of it stays.
local KIT_TINT, KIT_LIGHT = 0.35, 0.5
-- Under the steps, so nobody sees through them from the side.
local UNDER_STEPS = Vector3.new(0, -0.7, 0)

-- A phone gets the room without its fine pieces.
local function hasPower(): boolean
    return not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled
end
-- The models that the server chose, out of a list with commas.
local function listOf(models: any): { string }
    return if type(models) == "string" and models ~= "" then string.split(models, ",") else {}
end

-- Yields. `models` is what the server says it needs. True when every piece of this floor is here. A landmark that is
-- missing keeps its blocks and does not hold up the rest.
local function load(floor: number, models: any, isWhole: boolean): boolean
    local named = listOf(models)
    if isWhole then
        return #named > 0 and KitLibrary.loadAll(named)
    elseif not RoomDress.kitOf(floor) then
        return false
    end
    local loading, whole = 1, true
    task.spawn(function()
        KitLibrary.loadAll(named)
        whole = KitLibrary.loadAll(RoomDress.assets(floor)) and whole
        loading -= 1
    end)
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
local function tintOf(color: any, much: number): Color3
    if typeof(color) ~= "Color3" then
        return Color3.new(1, 1, 1)
    end
    local brightest = math.max(color.R, color.G, color.B, 0.01)
    return Color3.new(1, 1, 1):Lerp(Color3.new(color.R / brightest, color.G / brightest, color.B / brightest), much)
end

local function dye(parts: { MeshPart }, tint: Color3)
    for _, part in parts do
        local surface = part:FindFirstChildOfClass("SurfaceAppearance")
        if surface then
            surface.Color = tint
        elseif part.Material ~= Enum.Material.Neon then
            -- Plain metal and gilding.
            local own = part.Color
            part.Color = Color3.new(own.R * tint.R, own.G * tint.G, own.B * tint.B):Lerp(own, 0.4)
        end
    end
end

local function hide(block: Instance)
    if block:IsA("BasePart") then
        block.Transparency = 1
        block.CastShadow = false
    end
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

local function screenOf(block: BasePart): SeeThrough.Block
    local _, turn = block.CFrame:ToOrientation()
    return { at = block.Position :: any, half = (block.Size / 2) :: any, turn = math.deg(turn) }
end

-- Returns what can stand between the camera and the player. Roblox's camera does not see the hidden blocks behind it.
local function show(room: Model, floor: number): { Screen }
    local screens: { Screen } = {}
    local middle = room:GetPivot()
    local whole = room:GetAttribute("Whole")
    if type(whole) == "string" then
        local model = Instance.new("Model")
        model.Name = "Dress"
        for _, asset in { whole, whole .. "_roof" } do
            KitLibrary.place(asset, middle, model)
        end
        for _, block in room:GetChildren() do
            hide(block)
        end
        model.Parent = room
        return screens
    end
    local solids, blocks, lamps = {}, {} :: { [string]: BasePart }, {}
    for _, holder in room:GetChildren() do
        if holder:IsA("BasePart") and holder:GetAttribute("IsLamp") then
            local at = middle:PointToObjectSpace(holder.Position)
            table.insert(lamps, { at.X, at.Y, at.Z })
        end
    end
    for _, block in room:GetChildren() do
        if block:IsA("BasePart") and block.Name ~= "Decor" and block.Name ~= "Plain" and block.Name ~= "Torch" then
            local at = middle:PointToObjectSpace(block.Position)
            local _, turn = block.CFrame:ToOrientation()
            blocks[block.Name] = block
            table.insert(solids, {
                name = block.Name, at = { at.X, at.Y, at.Z }, size = { block.Size.X, block.Size.Y, block.Size.Z }, turn = math.deg(turn),
            })
        end
    end
    local color = room:GetAttribute("Tint")
    local tint, kitTint = tintOf(color, TINT), Color3.new():Lerp(tintOf(color, KIT_TINT), KIT_LIGHT)
    local isOwn, hangs = #RoomDress.pieces(floor) == 0, false
    local dress = Instance.new("Model")
    dress.Name = "Dress"
    for _, item in RoomDress.plan(solids, floor, lamps, hasPower()) do
        hangs = hangs or item.kind == "Light"
        local layout = FloorLayout.floors[item.floor]
        local sideways = item.kind == "Wall" and RoomDress.isSideways(item.floor)
        local scale = if sideways
            then Vector3.new(item.scale[3], item.scale[2], item.scale[1])
            else Vector3.new(item.scale[1], item.scale[2], item.scale[3])
        local at = middle * CFrame.new(item.at[1], item.at[2], item.at[3])
            * CFrame.Angles(0, math.rad(item.turn - (if sideways then 90 else 0)), 0)
        local parts: { MeshPart } = {}
        if item.asset then
            parts = KitLibrary.place(item.asset, at, dress, scale)
            dye(parts, kitTint)
        end
        for _, name in item.pieces do
            local template = FloorRooms.loadSingle(item.floor, name)
            if template then
                local part, piece = template:Clone(), layout.pieces[name]
                local size, center = piece.size, piece.center
                part.Size = Vector3.new(size[1], size[2], size[3]) * scale
                part.CFrame = at * CFrame.new(Vector3.new(center[1], center[2], center[3]) * scale)
                dye({ part }, tint)
                part.Parent = dress
                table.insert(parts, part)
            end
        end
        if item.kind == "Pillar" or item.kind == "Cover" then
            table.insert(screens, { blocks = { screenOf(blocks[item.on]) }, parts = parts, shown = 0 })
        end
    end
    local landmark, foot = room:GetAttribute("Landmark"), room:GetAttribute("LandmarkAt")
    if type(landmark) == "string" and typeof(foot) == "Vector3" and KitLibrary.isReady(landmark) then
        local shapes: { SeeThrough.Block } = {}
        for name, block in blocks do
            if string.find(name, "^Landmark") then
                table.insert(shapes, screenOf(block))
                hide(block)
            end
        end
        table.insert(screens, { blocks = shapes, parts = KitLibrary.place(landmark, middle * CFrame.new(foot), dress), shown = 0 })
    end
    for _, name in RoomDress.hidden(solids) do
        local block = blocks[name]
        if string.find(name, "Ramp") then
            local under = block:Clone()
            under.Name = "Decor"
            under.CanCollide, under.CanQuery, under.CanTouch = false, false, false
            under.Position += UNDER_STEPS
            under.Parent = dress
        end
        hide(block)
    end
    dress.Parent = room
    for _, block in room:GetChildren() do
        if block.Name == "Plain" or (block.Name == "Torch" and isOwn and hangs) then
            hide(block)
        end
    end
    return screens
end

return table.freeze({ load = load, light = light, show = show })
