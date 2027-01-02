--!strict
-- Covers the lobby and the arena of Limitless with Gemini's models (KitRooms says where).
local UserInputService = game:GetService("UserInputService")

local KitLibrary = require(script.Parent.KitLibrary)
local KitRooms = require(script.Parent.KitRooms)

-- A phone gets the room without the extra pieces on its walls.
local function hasPower(): boolean
    return not UserInputService.TouchEnabled or UserInputService.KeyboardEnabled
end

local function itemsOf(room: string): { KitRooms.Item }
    local items: { KitRooms.Item } = {}
    local all: { KitRooms.Item } = KitRooms[room] or {}
    for _, item in all do
        if not item.high or hasPower() then
            table.insert(items, item)
        end
    end
    return items
end

-- Yields. False when a part of the room did not load. Then the server's room stays as it is.
local function load(room: string): boolean
    local wanted: { string } = {}
    for _, item in itemsOf(room) do
        if not item.isLate and not table.find(wanted, item.asset) then
            table.insert(wanted, item.asset)
        end
    end
    return KitLibrary.loadAll(wanted)
end

-- `middle` is the top of the floor in the middle of the room.
local function show(room: string, middle: CFrame, parent: Instance)
    local model = Instance.new("Model")
    model.Name = "Models"
    local late: { KitRooms.Item } = {}
    local function place(item: KitRooms.Item)
        KitLibrary.place(item.asset, middle * CFrame.new(item.at[1], item.at[2], item.at[3]) * CFrame.Angles(0, math.rad(item.turn or 0), 0), model)
    end
    for _, item in itemsOf(room) do
        if item.asset == "training_dummy" then
            continue
        end
        if item.isLate then
            table.insert(late, item)
        else
            place(item)
        end
    end
    model.Parent = parent
    if #late == 0 then
        return
    end
    task.spawn(function()
        for _, item in late do
            -- The room can be gone by then.
            if KitLibrary.load(item.asset) and model:IsDescendantOf(game) then
                place(item)
            end
        end
    end)
end

return table.freeze({ load = load, show = show })
