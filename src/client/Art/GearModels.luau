--!strict
-- Builds Gemini's armor and reward chest from plain parts. Everything here is for show: no part collides, is hit by a
-- ray or has weight, and none exists on the server.
local ArmorFit = require(script.Parent.ArmorFit)
local ArmorSlots = require(script.Parent.ArmorSlots)
local GearBoxes = require(script.Parent.GearBoxes)
local KitIndex = require(script.Parent.KitIndex)
local KitLibrary = require(script.Parent.KitLibrary)

type Paint = { color: Color3, material: Enum.Material }
type Look = { primary: Paint, dark: Paint, trim: Paint, light: Color3 }
-- The back of a set is a piece of its own, because it closes from the other side.
export type Piece = { limb: BasePart, isBack: boolean, parts: { BasePart }, offsets: { CFrame } }
type Placed = { part: BasePart, at: CFrame, size: Vector3, lid: boolean, glow: boolean, light: boolean, style: Paint }
export type Chest = {
    model: Model,
    -- Where it stands, how far the lid is up (0 to 1), its light (0 to 1) and how much of it is there (0 to 1).
    pose: (frame: CFrame, lid: number, glow: number, shown: number) -> (),
    -- Other colors, for a crate.
    paint: (main: Color3, light: Color3) -> (),
}

local ARMOR = "ASCENDArmor"
local LID_DEGREES = 104

local function paint(r: number, g: number, b: number, material: Enum.Material): Paint
    return { color = Color3.fromRGB(r, g, b), material = material }
end

-- Gemini's palettes (F1_5_PROGRESSION_ARMOR.md). Never the yellow of an enemy warning.
local LOOKS: { [string]: Look } = {
    ashen_guard = {
        primary = paint(78, 74, 86, Enum.Material.Slate), dark = paint(47, 44, 56, Enum.Material.Slate),
        trim = paint(124, 106, 84, Enum.Material.CorrodedMetal), light = Color3.fromRGB(150, 110, 220),
    },
    sanctuary_iron = {
        primary = paint(90, 96, 112, Enum.Material.Metal), dark = paint(54, 59, 72, Enum.Material.Metal),
        trim = paint(146, 160, 178, Enum.Material.Metal), light = Color3.fromRGB(150, 110, 220),
    },
    sentinel_plate = {
        primary = paint(90, 85, 104, Enum.Material.Metal), dark = paint(58, 53, 72, Enum.Material.Metal),
        trim = paint(167, 180, 194, Enum.Material.Metal), light = Color3.fromRGB(120, 160, 255),
    },
}
-- Chest plate, belly, back, then the straps and edges. Arm pieces have fewer boxes and use the start of the list.
local BODY = { "primary", "dark", "primary", "trim", "trim", "dark" }
local LIMB = { "primary", "trim", "dark" }

local WOOD = paint(52, 46, 62, Enum.Material.WoodPlanks)
local IRON = paint(86, 82, 96, Enum.Material.Metal)
local BRONZE = paint(142, 117, 70, Enum.Material.Metal)
local GLOW = Color3.fromRGB(168, 112, 232)

local R6: { [string]: string } = {
    UpperTorso = "Torso", LeftUpperArm = "Left Arm", LeftLowerArm = "Left Arm",
    RightUpperArm = "Right Arm", RightLowerArm = "Right Arm",
}
local TURN = CFrame.Angles(0, math.pi, 0)
-- The joints at both ends of a limb.
local JOINTS: { [string]: { string } } = {
    UpperArm = { "Shoulder", "Elbow" }, LowerArm = { "Elbow", "Wrist" }, LowerLeg = { "Knee", "Ankle" },
}

local function newPart(size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
    local part = Instance.new("Part")
    part.Name = "Plate"
    part.Size = size
    part.Color = color
    part.Material = material
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.Massless = true
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = parent
    return part
end

local function limbOf(body: Instance, name: string): BasePart?
    local limb = body:FindFirstChild(name) or body:FindFirstChild(R6[name])
    return if limb and limb:IsA("BasePart") then limb else nil
end

-- False while the body parts of a new character are still arriving.
local function hasLimbs(body: Instance): boolean
    return ArmorSlots.isWhole(function(name: string): boolean
        local limb = body:FindFirstChild(name)
        return limb ~= nil and limb:IsA("BasePart")
    end)
end

-- One of the sets that were uploaded as models.
local function isModel(armorId: string): boolean
    return KitIndex.find(armorId) ~= nil
end

-- How a limb lies in its own part, and how thick it really is. A piece of armor is turned and sized like that.
local function lieOf(limb: BasePart): (CFrame, Vector3)
    local side, kind = string.match(limb.Name, "^(%a-)(%u%l+%u%l+)$")
    local joints = if side and kind then JOINTS[kind] else nil
    local upper = if joints then limb:FindFirstChild(`{side}{joints[1]}RigAttachment`) else nil
    local lower = if joints then limb:FindFirstChild(`{side}{joints[2]}RigAttachment`) else nil
    if not upper or not upper:IsA("Attachment") or not lower or not lower:IsA("Attachment") then
        return CFrame.identity, limb.Size
    elseif kind == "UpperArm" and math.abs(upper.Position.X) > limb.Size.X * 0.4 then
        -- A square arm turns around its inner edge. That says nothing about the way it points.
        return CFrame.identity, limb.Size
    end
    local way = ArmorSlots.lean(upper.Position :: any, lower.Position :: any) :: any
    local x, z, width, depth = 0, 0, limb.Size.X, limb.Size.Z
    if kind == "LowerArm" then
        -- Legs fill their parts, wherever their joints are.
        x, z, width, depth = ArmorSlots.centre(upper.Position :: any, lower.Position :: any, limb.Size.X, limb.Size.Z)
    end
    return CFrame.new(x, 0, z) * CFrame.fromRotationBetweenVectors(Vector3.yAxis, way), Vector3.new(ArmorSlots.thickness(width, limb.Size.Y, depth, way))
end

local function buildModel(body: Instance, armorId: string, parent: Instance): { Piece }
    local isR15 = body:FindFirstChild("UpperTorso") ~= nil
    local pieces: { [string]: Piece } = {}
    local list: { Piece } = {}
    local parts = KitLibrary.place(armorId, CFrame.identity, parent)
    -- The middle of the sign on the chest. Its parts keep their places around it.
    local middle, signs = Vector3.zero, 0
    for _, part in parts do
        local slot = ArmorSlots.of(part.Name, isR15)
        if slot and slot.isOrnament then
            middle += part.Position
            signs += 1
        end
    end
    middle /= math.max(signs, 1)
    for _, part in parts do
        local slot = ArmorSlots.of(part.Name, isR15)
        local limb = if slot then body:FindFirstChild(slot.limb) else nil
        if slot and limb and limb:IsA("BasePart") then
            local lie, size = CFrame.identity, limb.Size
            if slot.limb ~= "LeftUpperArm" and slot.limb ~= "RightUpperArm" then
                -- A shoulder plate lies on the shoulder, wherever the arm points.
                lie, size = lieOf(limb)
            end
            local scale = Vector3.new(ArmorSlots.scale(slot, size.X, size.Y, size.Z))
            local place = part.Position * scale
            if slot.isOrnament then
                local even = Vector3.new(ArmorSlots.ornament(slot, size.X, size.Y, size.Z))
                place = middle * scale + (part.Position - middle) * even
                part.Size *= even
            else
                part.Size *= scale
            end
            local offset = lie * CFrame.new(Vector3.new(slot.at[1], slot.at[2], slot.at[3]) * scale) * TURN * CFrame.new(place)
            local isBack = slot.isBack == true
            local key = limb.Name .. (if isBack then "Back" else "")
            local known: Piece? = pieces[key]
            local piece: Piece = known or { limb = limb, isBack = isBack, parts = {}, offsets = {} }
            if not known then
                pieces[key] = piece
                table.insert(list, piece)
            end
            table.insert(piece.parts, part)
            table.insert(piece.offsets, offset)
        else
            part:Destroy()
        end
    end
    return list
end

-- The armor for this body, not attached yet. `offsets` are from the limb.
local function build(body: Instance, armorId: string, parent: Instance): { Piece }
    if isModel(armorId) then
        return buildModel(body, armorId, parent)
    end
    local pieces: { Piece } = {}
    local look = LOOKS[armorId]
    local sources: { GearBoxes.Piece } = GearBoxes.armor[armorId] or {}
    for _, source in sources do
        local limb = limbOf(body, source.limb)
        if limb and look then
            local piece: Piece = { limb = limb, isBack = false, parts = {}, offsets = {} }
            local lie, size = lieOf(limb)
            local order = if source.limb == "UpperTorso" then BODY else LIMB
            for index, box in source.boxes do
                local at = ArmorFit.place(limb.Name, box, size.X, size.Y, size.Z)
                local style: Paint = if source.look == "Light"
                    then { color = look.light, material = Enum.Material.Neon }
                    else (look :: any)[order[(index - 1) % #order + 1]]
                table.insert(piece.parts, newPart(Vector3.new(at.w, at.h, at.d), style.color, style.material, parent))
                table.insert(piece.offsets,
                    lie * CFrame.new(at.x, at.y, at.z) * CFrame.Angles(math.rad(at.tiltX), 0, math.rad(at.tiltZ)))
            end
            table.insert(pieces, piece)
        end
    end
    return pieces
end

local function attach(piece: Piece)
    for index, part in piece.parts do
        part.Anchored = false
        part.CFrame = piece.limb.CFrame * piece.offsets[index]
        local weld = Instance.new("Weld")
        weld.Part0 = piece.limb
        weld.Part1 = part
        weld.C0 = piece.offsets[index]
        weld.Parent = part
    end
end

-- On the character: the set it wears, and the look from the shop that covers whatever that is. A weak table would not do:
-- Roblox drops an Instance from it while the character still stands there.
local WORN, COVER = "ShownArmor", "ShownArmorLook"
-- What somebody puts on while its model still loads.
local wanted: { [Instance]: string } = setmetatable({}, { __mode = "k" }) :: any

-- What the player brought that this set replaces: "Head", "Body" or nil. The first three sets are only a few plates, so
-- there just the thick clothes go.
local function zoneOf(accessory: Accessory, handle: BasePart, isWhole: boolean): string?
    local hook = handle:FindFirstChildOfClass("Attachment")
    local zone = ArmorSlots.zone(accessory.AccessoryType.Name, if hook then hook.Name else nil)
    local isCloth = handle:FindFirstChildOfClass("WrapLayer") ~= nil
    return if isWhole or (zone == "Body" and isCloth) then zone else nil
end

local function eachAccessory(character: Instance, act: (accessory: Accessory, handle: BasePart) -> ())
    for _, accessory in character:GetChildren() do
        local handle = accessory:FindFirstChild("Handle")
        if accessory:IsA("Accessory") and handle and handle:IsA("BasePart") then
            act(accessory, handle)
        end
    end
end

-- Hair and hats would stick out of a helmet, a backpack or a jacket out of a breastplate or a cape.
local function tidy(character: Instance)
    local set = character:FindFirstChild(ARMOR)
    local isWhole = set ~= nil and set:GetAttribute("IsModel") == true
    local hasCape = character:GetAttribute("HasCape") == true
    eachAccessory(character, function(accessory, handle)
        local isHidden = set ~= nil and zoneOf(accessory, handle, isWhole) ~= nil
            or hasCape and accessory.AccessoryType == Enum.AccessoryType.Back
        handle.Transparency = if isHidden then 1 else 0
    end)
end

-- The same while a set is still on its way: lets what belongs to one zone fade, from 0 to 1. `tidy` ends it.
local function fade(character: Instance, armorId: string, zone: string, amount: number)
    eachAccessory(character, function(accessory, handle)
        if zoneOf(accessory, handle, isModel(armorId)) == zone then
            handle.Transparency = math.max(handle.Transparency, amount)
        end
    end)
end

-- The own look of a player can arrive, or grow, after the armor is on.
local watched: { [Instance]: { RBXScriptConnection } } = setmetatable({}, { __mode = "k" }) :: any

local function unwatch(character: Instance)
    local links: { RBXScriptConnection }? = watched[character]
    if links then
        for _, link in links do
            link:Disconnect()
        end
    end
    watched[character] = nil :: any
end

local function undress(character: Instance)
    wanted[character] = nil
    unwatch(character)
    local old = character:FindFirstChild(ARMOR)
    if old then
        old:Destroy()
        tidy(character)
    end
end

local function draw(character: Model)
    local armorId: string? = (character:GetAttribute(COVER) or character:GetAttribute(WORN)) :: any
    undress(character)
    if not armorId or not (GearBoxes.armor[armorId] or isModel(armorId)) then
        return
    elseif isModel(armorId) and not KitLibrary.isReady(armorId) then
        wanted[character] = armorId
        task.spawn(function()
            if KitLibrary.load(armorId) and wanted[character] == armorId and character.Parent then
                draw(character)
            end
        end)
        return
    end
    local set = Instance.new("Model")
    set.Name = ARMOR
    local links: { RBXScriptConnection } = {}
    local isAsked = false
    for _, piece in build(character, armorId, set) do
        attach(piece)
        table.insert(links, piece.limb:GetPropertyChangedSignal("Size"):Connect(function()
            -- All limbs change at once. One new fit is enough.
            if not isAsked then
                isAsked = true
                task.defer(function()
                    if set.Parent == character then
                        draw(character)
                    end
                end)
            end
        end))
    end
    watched[character] = links
    set:SetAttribute("IsModel", isModel(armorId))
    set.Parent = character
    tidy(character)
end

local function isReady(armorId: string): boolean
    return not isModel(armorId) or KitLibrary.isReady(armorId)
end

-- Puts the whole set on a character at once. Nil takes it off.
local function dress(character: Model, armorId: string?)
    character:SetAttribute(WORN, armorId)
    draw(character)
end

-- A look from the shop covers every armor, also none at all. Nil shows the real one again.
local function cover(character: Model, asset: string?)
    if character:GetAttribute(COVER) ~= asset then
        character:SetAttribute(COVER, asset)
        draw(character)
    end
end

-- A dark figure that stands still, for the pictures on the chest screen.
local function mannequin(parent: Instance): Model
    local figure = Instance.new("Model")
    figure.Name = "Figure"
    local function limb(name: string, width: number, height: number, depth: number, x: number, y: number)
        local part = newPart(Vector3.new(width, height, depth), Color3.fromRGB(30, 27, 38), Enum.Material.SmoothPlastic, figure)
        part.Name = name
        part.Anchored = true
        part.CFrame = CFrame.new(x, y, 0)
    end
    limb("Head", 1.1, 1.15, 1.1, 0, 1.5)
    limb("UpperTorso", 2, 1.6, 1, 0, 0)
    limb("LowerTorso", 2, 0.4, 1, 0, -1)
    for _, name in { "Left", "Right" } do
        local sign = if name == "Left" then -1 else 1
        limb(name .. "UpperArm", 0.98, 1.169, 0.98, 1.5 * sign, 0.17)
        limb(name .. "LowerArm", 0.98, 1.052, 0.98, 1.5 * sign, -0.9)
        limb(name .. "UpperLeg", 0.96, 1.2, 0.98, 0.5 * sign, -1.8)
        limb(name .. "LowerLeg", 0.96, 1.2, 0.98, 0.5 * sign, -3)
    end
    figure.Parent = parent
    return figure
end

-- Yields while the set is loading.
local function dressFigure(figure: Model, armorId: string)
    if isModel(armorId) and not KitLibrary.load(armorId) then
        return
    end
    for _, piece in build(figure, armorId, figure) do
        for index, part in piece.parts do
            part.Anchored = true
            part.CFrame = piece.limb.CFrame * piece.offsets[index]
        end
    end
end

-- The chest stands on `frame` and its lock looks along the frame's front.
local function chest(parent: Instance): Chest
    local model = Instance.new("Model")
    model.Name = "Chest"
    local placed: { Placed } = {}
    for name, piece in GearBoxes.chest do
        local light = name == "ChestLockSigil" or name == "ChestInteriorGlow"
        local hinge = CFrame.new(piece.at[1], piece.at[2], piece.at[3])
        local groups: { { boxes: { GearBoxes.Box }, style: Paint } } = {
            { boxes = piece.wood, style = WOOD }, { boxes = piece.trim, style = IRON }, { boxes = piece.bronze, style = BRONZE },
        }
        for _, group in groups do
            local style = group.style
            for _, box in group.boxes do
                local size = Vector3.new(box[4], box[5], box[6])
                local part = newPart(size, if light then GLOW else style.color,
                    if light then Enum.Material.Neon else style.material, model)
                part.Anchored = true
                local turned = CFrame.new(box[1], box[2], box[3])
                    * CFrame.Angles(math.rad(box[7] or 0), 0, math.rad(box[8] or 0))
                local item: Placed = {
                    part = part :: BasePart, at = if name == "ChestLid" then turned else hinge * turned, size = size,
                    lid = name == "ChestLid", glow = name == "ChestInteriorGlow", light = light, style = style,
                }
                table.insert(placed, item)
            end
        end
    end
    local hingeAt = GearBoxes.chest.ChestLid.at
    local hinge = CFrame.new(hingeAt[1], hingeAt[2], hingeAt[3])
    model.Parent = parent
    return {
        model = model,
        pose = function(frame: CFrame, lid: number, glow: number, shown: number)
            local swing = hinge * CFrame.Angles(math.rad(LID_DEGREES * lid), 0, 0)
            for _, item in placed do
                local at = if item.lid then swing * item.at else item.at
                item.part.Size = item.size * math.max(shown, 0.02)
                item.part.CFrame = frame * CFrame.new(at.Position * shown) * at.Rotation
                item.part.Transparency = if shown <= 0.02 then 1 elseif item.glow then 1 - glow else 0
            end
        end,
        paint = function(main: Color3, light: Color3)
            local black = Color3.new()
            for _, item in placed do
                item.part.Color = if item.light then light
                    elseif item.style == WOOD then main:Lerp(black, 0.45)
                    elseif item.style == IRON then main
                    else main:Lerp(light, 0.45)
            end
        end,
    }
end

return table.freeze({
    hasLimbs = hasLimbs, build = build, attach = attach, dress = dress, cover = cover, tidy = tidy, fade = fade, isReady = isReady, undress = undress,
    mannequin = mannequin, dressFigure = dressFigure, chest = chest,
})
