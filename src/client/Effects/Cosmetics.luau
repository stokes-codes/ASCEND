--!strict
-- Draws the looks from the Robux shop and the earned ones on every player, on this screen only. A look with a model shows
-- Gemini's, the others and the time until a model is loaded use simple shapes.
-- Nothing here collides, weighs anything or hides an enemy. The server says who wears what (StoreWiring).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Art = script.Parent.Parent.Art
local ArmorSlots = require(Art.ArmorSlots)
local GearModels = require(Art.GearModels)
local KitLibrary = require(Art.KitLibrary)
local SwordModels = require(Art.SwordModels)

local Cosmetics = {}

type Look = { slot: string, main: { number }, core: { number }, model: string? }
-- Moves with the body every frame.
type Moving = { character: Model, root: BasePart, step: (time: number, speed: number) -> () }

local NAME, SWORD = "ASCENDLooks", "ASCENDSword"
local STRIPS, STRIP_HEIGHT = 4, 0.72
local HALO_PARTS, HALO_RADIUS = 12, 0.8
-- The artist's models look along +Z, a body along -Z.
local TURN = CFrame.Angles(0, math.pi, 0)

local function rgb(color: { number }): Color3
    return Color3.fromRGB(color[1], color[2], color[3])
end

local function addPart(parent: Instance, limb: BasePart, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): (BasePart, Weld)
    local part = Instance.new("Part")
    part.Name = "Look"
    part.Size, part.Color, part.Material = size, color, material
    part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Massless = false, false, false, false, true
    part.CFrame = limb.CFrame * at
    local weld = Instance.new("Weld")
    weld.Part0, weld.Part1, weld.C0 = limb, part, at
    weld.Parent = part
    part.Parent = parent
    return part, weld
end

-- Welds a model to a limb. The answer moves all of it to another place on that limb.
local function addModel(folder: Instance, limb: BasePart, asset: string, scale: Vector3): (at: CFrame) -> ()
    local welds: { Weld }, rests: { CFrame } = {}, {}
    for index, part in KitLibrary.place(asset, CFrame.identity, folder, scale) do
        local weld = Instance.new("Weld")
        weld.Part0, weld.Part1 = limb, part
        weld.Parent = part
        rests[index], welds[index] = TURN * part.CFrame, weld
        part.CastShadow = false
        part.Anchored = false
    end
    return function(at)
        for index, weld in welds do
            weld.C0 = at * rests[index]
        end
    end
end

-- The cape swings on the shoulders.
local function addCapeModel(folder: Instance, torso: BasePart, asset: string): (time: number, speed: number) -> ()
    local slot = ArmorSlots.of("Back_", torso.Name == "UpperTorso") :: ArmorSlots.Slot
    local scale = Vector3.new(ArmorSlots.scale(slot, torso.Size.X, torso.Size.Y, torso.Size.Z))
    local move = addModel(folder, torso, asset, scale)
    local rest = CFrame.new(0, slot.at[2] * scale.Y, 0)
    local shoulders = CFrame.new(0, torso.Size.Y / 2, torso.Size.Z / 2)
    local lift = 0
    return function(time, speed)
        lift += (math.clamp(speed / 16, 0, 1.4) - lift) * 0.12
        local sway = if GuiService.ReducedMotionEnabled then 0 else math.sin(time * (2 + 3 * lift)) * (0.015 + 0.04 * lift)
        move(shoulders * CFrame.Angles(-lift * 0.32 + sway, 0, 0) * shoulders:Inverse() * rest)
    end
end

-- Behind the head, so the ring is seen around it.
local function addHaloModel(folder: Instance, head: BasePart, asset: string): (time: number, speed: number) -> ()
    local move = addModel(folder, head, asset, Vector3.one)
    return function(time)
        local bob = if GuiService.ReducedMotionEnabled then 0 else math.sin(time * 1.4) * 0.05
        move(CFrame.new(0, head.Size.Y / 2 + bob, 0.4))
    end
end

-- Strips of cloth, each hanging from the one above it.
local function addCape(folder: Instance, torso: BasePart, look: Look): (time: number, speed: number) -> ()
    local welds: { Weld } = {}
    for index = 1, STRIPS do
        local isHem = index == STRIPS
        local _, weld = addPart(folder, torso, Vector3.new(1.8 + 0.14 * index, STRIP_HEIGHT + 0.06, 0.07), CFrame.identity,
            rgb(if isHem then look.core else look.main), if isHem then Enum.Material.Neon else Enum.Material.Fabric)
        welds[index] = weld
    end
    addPart(folder, torso, Vector3.new(1.9, 0.2, 0.2), CFrame.new(0, torso.Size.Y / 2 - 0.05, torso.Size.Z / 2 + 0.06), rgb(look.core), Enum.Material.Metal)
    local top = CFrame.new(0, torso.Size.Y / 2 - 0.05, torso.Size.Z / 2 + 0.1)
    local lift = 0
    return function(time, speed)
        lift += (math.clamp(speed / 16, 0, 1.4) - lift) * 0.12
        local frame = top
        for index, weld in welds do
            local sway = if GuiService.ReducedMotionEnabled then 0 else math.sin(time * (2 + 3 * lift) - index * 0.8) * (0.02 + 0.05 * lift)
            frame *= CFrame.Angles((if index == 1 then -0.1 else -0.02) - lift * 0.2 + sway, 0, 0)
            weld.C0 = frame * CFrame.new(0, -STRIP_HEIGHT / 2, 0)
            frame *= CFrame.new(0, -STRIP_HEIGHT, 0)
        end
    end
end

local function addHalo(folder: Instance, head: BasePart, look: Look): (time: number, speed: number) -> ()
    local welds: { Weld } = {}
    for index = 1, HALO_PARTS do
        local isLong = index % 3 == 0
        local _, weld = addPart(folder, head, Vector3.new(0.3, 0.09, if isLong then 0.26 else 0.1), CFrame.identity,
            rgb(if isLong then look.core else look.main), Enum.Material.Neon)
        welds[index] = weld
    end
    return function(time)
        local turn = if GuiService.ReducedMotionEnabled then 0 else time * 0.5
        local middle = CFrame.new(0, head.Size.Y / 2 + 0.75, 0.15) * CFrame.Angles(math.rad(-12), turn, 0)
        for index, weld in welds do
            weld.C0 = middle * CFrame.Angles(0, index / HALO_PARTS * math.pi * 2, 0) * CFrame.new(0, 0, HALO_RADIUS)
        end
    end
end

local function addAura(folder: Instance, root: BasePart, look: Look)
    local host = addPart(folder, root, Vector3.new(2.6, 0.2, 2.6), CFrame.new(0, -2.6, 0), rgb(look.main), Enum.Material.SmoothPlastic)
    host.Transparency = 1
    local motes = Instance.new("ParticleEmitter")
    motes.Color = ColorSequence.new(rgb(look.core), rgb(look.main))
    motes.LightEmission, motes.LightInfluence = 0.8, 0
    motes.Size = NumberSequence.new(0.16, 0)
    motes.Transparency = NumberSequence.new(0.35, 1)
    motes.Lifetime, motes.Speed = NumberRange.new(0.9, 1.5), NumberRange.new(1.2, 2.2)
    motes.SpreadAngle = Vector2.new(8, 8)
    motes.Rate = if GuiService.ReducedMotionEnabled then 3 else 9
    motes.Parent = host
end

local function addTrail(folder: Instance, torso: BasePart, look: Look)
    local host = addPart(folder, torso, Vector3.new(0.2, 0.2, 0.2), CFrame.new(0, 0, torso.Size.Z / 2), rgb(look.main), Enum.Material.SmoothPlastic)
    host.Transparency = 1
    local ends: { Attachment } = {}
    for index, y in { 0.7, -0.7 } do
        local attachment = Instance.new("Attachment")
        attachment.Position = Vector3.new(0, y, 0)
        attachment.Parent = host
        ends[index] = attachment
    end
    local trail = Instance.new("Trail")
    trail.Attachment0, trail.Attachment1 = ends[1], ends[2]
    trail.Color = ColorSequence.new(rgb(look.core), rgb(look.main))
    trail.Transparency = NumberSequence.new(0.55, 1)
    trail.WidthScale = NumberSequence.new(1, 0.2)
    trail.Lifetime, trail.LightEmission, trail.LightInfluence, trail.MinLength = 0.4, 0.5, 0, 0.2
    trail.Parent = host
end

local function volume(part: BasePart): number
    local size: Vector3 = part.Size
    return size.X * size.Y * size.Z
end

-- Without a model the sword keeps its shape. Its two largest parts take the bright color. `nil` gives the old colors back.
local function paintSword(character: Model, look: Look?)
    local model = if look then look.model else nil
    SwordModels.skin(character, model)
    if model then
        return
    end
    local sword = character:FindFirstChild(SWORD)
    if not sword then
        return
    end
    local parts: { BasePart } = {}
    for _, part in sword:GetChildren() do
        if part:IsA("BasePart") then
            table.insert(parts, part)
            if part:GetAttribute("Plain") == nil then
                part:SetAttribute("Plain", part.Color)
                part:SetAttribute("PlainMaterial", part.Material.Name)
            end
        end
    end
    table.sort(parts, function(a: BasePart, b: BasePart): boolean
        return volume(a) > volume(b)
    end)
    for index, part in parts do
        if look then
            part.Color = rgb(if index <= 2 then look.core else look.main)
            part.Material = if index <= 2 then Enum.Material.Neon else Enum.Material.Metal
        else
            part.Color = part:GetAttribute("Plain") :: Color3
            part.Material = (Enum.Material :: any)[part:GetAttribute("PlainMaterial") :: string]
        end
    end
end

function Cosmetics.start(looks: { [string]: Look }, slots: { string })
    local moving: { [Player]: { Moving } } = {}
    local swords: { [Player]: RBXScriptConnection } = {}

    local function lookOf(player: Player, slot: string): Look?
        local id = player:GetAttribute("Look" .. slot)
        local look = if type(id) == "string" then looks[id] else nil
        return if look and look.slot == slot then look else nil
    end

    -- Models that are on their way.
    local asked: { [string]: boolean } = {}

    local dressAll: () -> ()

    -- Asks for a model once. Everybody is dressed again when it is there.
    local function fetch(look: Look?)
        local model = if look then look.model else nil
        if model and not KitLibrary.isReady(model) and not asked[model] then
            asked[model] = true
            task.spawn(function()
                if KitLibrary.load(model) then
                    dressAll()
                end
            end)
        end
    end

    local function dress(player: Player)
        moving[player] = nil
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local torso = character and (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso"))
        local head = character and character:FindFirstChild("Head")
        if not character or not root or not root:IsA("BasePart") or not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
            return
        end
        local old = character:FindFirstChild(NAME)
        if old then
            old:Destroy()
        end
        paintSword(character, lookOf(player, "Sword"))
        local armor = lookOf(player, "Armor")
        GearModels.cover(character, if armor then armor.model else nil)
        local cape, halo, aura, trail = lookOf(player, "Cape"), lookOf(player, "Halo"), lookOf(player, "Aura"), lookOf(player, "Trail")
        character:SetAttribute("HasCape", cape ~= nil)
        GearModels.tidy(character)
        if not (cape or halo or aura or trail) then
            return
        end
        fetch(cape)
        fetch(halo)
        local folder = Instance.new("Folder")
        folder.Name = NAME
        local steps: { Moving } = {}
        if cape then
            table.insert(steps, { character = character, root = root, step = if cape.model and KitLibrary.isReady(cape.model) then addCapeModel(folder, torso, cape.model) else addCape(folder, torso, cape) })
        end
        if halo then
            table.insert(steps, { character = character, root = root, step = if halo.model and KitLibrary.isReady(halo.model) then addHaloModel(folder, head, halo.model) else addHalo(folder, head, halo) })
        end
        if aura then
            addAura(folder, root, aura)
        end
        if trail then
            addTrail(folder, torso, trail)
        end
        folder.Parent = character
        moving[player] = steps
    end
    function dressAll()
        for _, player in Players:GetPlayers() do
            dress(player)
        end
    end

    local function onCharacter(player: Player, character: Model)
        -- Late news of a body that is already replaced.
        if player.Character ~= character then
            return
        end
        if swords[player] then
            swords[player]:Disconnect()
        end
        swords[player] = character.ChildAdded:Connect(function(child)
            if child.Name == SWORD then
                -- Its parts are in it already, see SwordModels.hold.
                paintSword(character, lookOf(player, "Sword"))
            end
        end)
        task.spawn(function()
            if character:WaitForChild("HumanoidRootPart", 20) and character:WaitForChild("Head", 20) and player.Character == character then
                dress(player)
            end
        end)
    end

    local function onPlayer(player: Player)
        for _, slot in slots do
            player:GetAttributeChangedSignal("Look" .. slot):Connect(function()
                -- Several slots change at once. The last one draws them all.
                task.defer(dress, player)
            end)
        end
        player.CharacterAdded:Connect(function(character)
            onCharacter(player, character)
        end)
        player.CharacterAppearanceLoaded:Connect(function()
            dress(player)
        end)
        if player.Character then
            onCharacter(player, player.Character)
        end
    end
    Players.PlayerAdded:Connect(onPlayer)
    Players.PlayerRemoving:Connect(function(player)
        moving[player] = nil
        if swords[player] then
            swords[player]:Disconnect()
            swords[player] = nil
        end
    end)
    for _, player in Players:GetPlayers() do
        onPlayer(player)
    end
    RunService.PreAnimation:Connect(function()
        local time = os.clock()
        for player, steps in moving do
            for _, item in steps do
                if player.Character == item.character and item.character.Parent then
                    local speed = item.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
                    item.step(time, speed.Magnitude)
                end
            end
        end
    end)
end

return table.freeze(Cosmetics)
