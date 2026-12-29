--!strict
-- Builds Gemini's armor and reward chest from plain parts. Everything here is for show: no part collides, is hit by a
-- ray or has weight, and none exists on the server.
local ArmorFit = require(script.Parent.ArmorFit)
local GearBoxes = require(script.Parent.GearBoxes)

type Paint = { color: Color3, material: Enum.Material }
type Look = { primary: Paint, dark: Paint, trim: Paint, light: Color3 }
export type Piece = { limb: BasePart, parts: { BasePart }, offsets: { CFrame } }
type Placed = { part: BasePart, at: CFrame, size: Vector3, lid: boolean, glow: boolean }
export type Chest = {
    model: Model,
    -- Where it stands, how far the lid is up (0 to 1), its light (0 to 1) and how much of it is there (0 to 1).
    pose: (frame: CFrame, lid: number, glow: number, shown: number) -> (),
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
    for name in R6 do
        if not limbOf(body, name) then
            return false
        end
    end
    return true
end

-- The armor for this body, not attached yet. `offsets` are from the limb.
local function build(body: Instance, armorId: string, parent: Instance): { Piece }
    local pieces: { Piece } = {}
    local look = LOOKS[armorId]
    local sources: { GearBoxes.Piece } = GearBoxes.armor[armorId] or {}
    for _, source in sources do
        local limb = limbOf(body, source.limb)
        if limb and look then
            local piece: Piece = { limb = limb, parts = {}, offsets = {} }
            local order = if source.limb == "UpperTorso" then BODY else LIMB
            for index, box in source.boxes do
                local at = ArmorFit.place(limb.Name, box, limb.Size.X, limb.Size.Y, limb.Size.Z)
                local style: Paint = if source.look == "Light"
                    then { color = look.light, material = Enum.Material.Neon }
                    else (look :: any)[order[(index - 1) % #order + 1]]
                table.insert(piece.parts, newPart(Vector3.new(at.w, at.h, at.d), style.color, style.material, parent))
                table.insert(piece.offsets,
                    CFrame.new(at.x, at.y, at.z) * CFrame.Angles(math.rad(at.tiltX), 0, math.rad(at.tiltZ)))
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

local function undress(character: Instance)
    local old = character:FindFirstChild(ARMOR)
    if old then
        old:Destroy()
    end
end

-- Puts the whole set on a character at once. Nil takes it off.
local function dress(character: Model, armorId: string?)
    undress(character)
    if not armorId or not GearBoxes.armor[armorId] then
        return
    end
    local set = Instance.new("Model")
    set.Name = ARMOR
    for _, piece in build(character, armorId, set) do
        attach(piece)
    end
    set.Parent = character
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

local function dressFigure(figure: Model, armorId: string)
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
                    lid = name == "ChestLid", glow = name == "ChestInteriorGlow",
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
    }
end

return table.freeze({
    hasLimbs = hasLimbs, build = build, attach = attach, dress = dress, undress = undress,
    mannequin = mannequin, dressFigure = dressFigure, chest = chest,
})
