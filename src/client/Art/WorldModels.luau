--!strict
-- Puts the gate, the Keeper, the braziers and the pillars into the rooms the server built, on this screen only.
-- The server's parts stay for collision and are hidden here. A room keeps its greybox look until its models loaded.
local Workspace = game:GetService("Workspace")

local ModelLayout = require(script.Parent.ModelLayout)
local ModelLibrary = require(script.Parent.ModelLibrary)

local SCAN_SECONDS = 0.5

local started = false

local function load(room: ModelLayout.Room): boolean
    for _, piece in room.pieces do
        for _, part in ModelLayout.kinds[piece.kind] do
            if not ModelLibrary.load(part.mesh, part.look) then
                return false
            end
        end
    end
    return true
end

local function dress(model: Model, floor: BasePart)
    local origin = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
    for _, piece in ModelLayout.world[model.Name].pieces do
        for _, layout in ModelLayout.kinds[piece.kind] do
            local part = ModelLibrary.copy(layout.mesh)
            part.Anchored = true
            part.CFrame = origin
                * CFrame.new(piece.at[1], piece.at[2], piece.at[3])
                * CFrame.new(layout.center[1], layout.center[2], layout.center[3])
            part.Parent = model
        end
    end
    local function hide(instance: Instance)
        if instance:IsA("BasePart") and ModelLayout.isReplaced(model.Name, instance.Name) then
            instance.LocalTransparencyModifier = 1
        end
    end
    -- Parts can still be arriving from the server.
    model.DescendantAdded:Connect(hide)
    for _, instance in model:GetDescendants() do
        hide(instance)
    end
end

local function start()
    if started then
        return
    end
    started = true
    task.spawn(function()
        local loaded: { [string]: boolean } = {}
        for name, room in ModelLayout.world do
            loaded[name] = load(room)
        end
        local dressed: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
        while true do
            local tower = Workspace:FindFirstChild("Tower")
            for _, model in if tower then tower:GetChildren() else {} do
                local floor = model:FindFirstChild("Floor")
                if loaded[model.Name] and not dressed[model] and model:IsA("Model") and floor and floor:IsA("BasePart") then
                    dressed[model] = true
                    dress(model, floor)
                end
            end
            task.wait(SCAN_SECONDS)
        end
    end)
end

return table.freeze({ start = start })
