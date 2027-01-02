--!strict
-- Puts the gate, the Keeper, the braziers and the pillars into the rooms the server built, on this screen only.
-- The server's parts stay for collision and are hidden here. A room keeps its greybox look until its models loaded.
local Workspace = game:GetService("Workspace")

local Bastion = require(game:GetService("ReplicatedStorage").ASCEND.Bastion)
local KitRoom = require(script.Parent.KitRoom)
local KitRooms = require(script.Parent.KitRooms)
local ModelLayout = require(script.Parent.ModelLayout)
local ModelLibrary = require(script.Parent.ModelLibrary)

local VaultLayout = require(script.Parent.VaultLayout)
local STONE = Color3.fromRGB(50, 47, 61)
local OBSIDIAN = Color3.fromRGB(26, 24, 35)
local BRASS = Color3.fromRGB(151, 115, 68)

-- Parent to the floor so streaming or destroying it removes the entire vault.
local function cover(model: Model, floor: BasePart)
    if floor:FindFirstChild("GothicVault") then return end
    local plan = VaultLayout.plan(model.Name, floor.Size.X, floor.Size.Z)
    if #plan == 0 then return end
    local roof = Instance.new("Folder")
    roof.Name = "GothicVault"
    roof:AddTag("ASCENDCameraVault")
    local origin = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
    for _, piece in plan do
        local part: BasePart = if piece.name == "Gable" then Instance.new("WedgePart") else Instance.new("Part")
        part.Name = piece.name
        part.Size = Vector3.new(piece.width, piece.height, piece.depth)
        part.CFrame = origin * CFrame.new(piece.x, piece.y, piece.z) * CFrame.Angles(0, piece.yaw, piece.roll)
        local trim = piece.name == "Rib" or piece.name == "Stringer" or piece.name == "Cornice"
            or piece.name == "Boss" or piece.name == "Ridge"
        part.Material = if trim then Enum.Material.Basalt else Enum.Material.Slate
        part.Color = if piece.name == "Inlay" then BRASS elseif trim then OBSIDIAN else STONE
        part.Anchored = true
        -- Poppercam needs a solid surface above the 16-stud walls.
        part.CanCollide = true
        part.CanTouch = false
        part.CanQuery = true
        part.CastShadow = false
        part.Parent = roof
    end
    -- The flat kit bars stop short of the walls. Vault ribs replace them
    -- only on this client, including bars that stream in after the floor.
    local hidden: {[BasePart]: number?} = {}
    local function conceal(child: Instance)
        if child.Name == "KIT_CeilingRib" and child:IsA("BasePart") and hidden[child] == nil then
            hidden[child] = child.LocalTransparencyModifier
            child.LocalTransparencyModifier = 1
        end
    end
    local function restore(child: Instance)
        if not child:IsA("BasePart") then return end
        local previous = hidden[child]
        if previous ~= nil then
            child.LocalTransparencyModifier = previous
            hidden[child] = nil
        end
    end
    local added = model.ChildAdded:Connect(conceal)
    local removed = model.ChildRemoved:Connect(restore)
    for _, child in model:GetChildren() do conceal(child) end
    roof.Destroying:Connect(function()
        added:Disconnect()
        removed:Disconnect()
        for bar in hidden do restore(bar) end
    end)
    roof.Parent = floor
end

local SCAN_SECONDS = 0.5
-- On a room that has its models. A weak table forgets a room that is still there, and a second Keeper appears.
local DRESSED = "HasModels"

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
    local room = model.Name
    local origin = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0)
    if KitRooms[room] then
        KitRoom.show(room, origin, model)
    end
    for _, piece in ModelLayout.world[room].pieces do
        if piece.kind == "Effigy" then
            continue
        end
        for _, layout in ModelLayout.kinds[piece.kind] do
            local part = ModelLibrary.copy(layout.mesh, layout.look)
            part.Anchored = true
            part.CFrame = origin
                * CFrame.new(piece.at[1], piece.at[2], piece.at[3])
                * CFrame.Angles(0, math.rad(piece.turn or 0), 0)
                * CFrame.new(layout.center[1], layout.center[2], layout.center[3])
            part.Parent = model
        end
    end
    local function hide(instance: Instance)
        if instance:IsA("BasePart") and ModelLayout.isReplaced(room, instance.Name) then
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
        -- Keep room discovery responsive while optional meshes preload.
        task.spawn(function()
            -- The one everybody arrives in comes first. The other lobby is not in this game.
            local lobby, other = "Lobby", "Bastion"
            if Bastion.isOpen then
                lobby, other = other, lobby
            end
            local function prepare(name: string)
                loaded[name] = load(ModelLayout.world[name]) and (KitRooms[name] == nil or KitRoom.load(name))
            end
            prepare(lobby)
            for name in ModelLayout.world do
                if name ~= lobby and name ~= other then
                    prepare(name)
                end
            end
        end)
        while true do
            local tower = Workspace:FindFirstChild("Tower")
            for _, model in if tower then tower:GetChildren() else {} do
                local floor = model:FindFirstChild("Floor")
                if ModelLayout.world[model.Name] and model:IsA("Model") and floor and floor:IsA("BasePart") then
                    cover(model, floor)
                    if loaded[model.Name] and not model:GetAttribute(DRESSED) then
                        model:SetAttribute(DRESSED, true)
                        dress(model, floor)
                    end
                end
            end
            task.wait(SCAN_SECONDS)
        end
    end)
end

return table.freeze({ start = start })
