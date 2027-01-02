--!strict
-- High-detail dark-fantasy armored knight training dummies for Sanctuary and Cliffside Bastion.
-- Pure client visuals: hides the server's grey hitbox PrimaryPart (LocalTransparencyModifier = 1)
-- while keeping server collision, hitboxes, and practice damage math 100% unchanged.
-- Features spring-damped directional hit recoil and ember target flare with zero idle CPU cost.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

-- Palette (dark obsidian / forged iron / walnut / muted crimson / ember — zero banned hexes)
local BASALT = Color3.fromRGB(36, 33, 44)
local SLATE_STONE = Color3.fromRGB(56, 52, 68)
local IRON_DARK = Color3.fromRGB(48, 46, 58)
local IRON = Color3.fromRGB(82, 80, 96)
local IRON_TRIM = Color3.fromRGB(118, 112, 134)
local WALNUT = Color3.fromRGB(76, 52, 36)
local LEATHER = Color3.fromRGB(58, 38, 28)
local CANVAS = Color3.fromRGB(70, 62, 74)
local ROPE = Color3.fromRGB(132, 112, 82)
local CRIMSON = Color3.fromRGB(128, 34, 40)
local CRIMSON_DARK = Color3.fromRGB(82, 22, 28)
local OBSIDIAN = Color3.fromRGB(14, 12, 18)
local EMBER = Color3.fromRGB(240, 110, 46)
local EMBER_DIM = Color3.fromRGB(156, 68, 32)
local EMBER_HOT = Color3.fromRGB(255, 228, 178)

local VISUAL_NAME = "DummyVisual"
local PIVOT_Y = 0.75
local STIFFNESS = 145
local DAMPING = 10.5
local MAX_TILT = 0.56
local REDUCED_MAX_TILT = 0.12
local SETTLE_EPS = 0.002
local COOL_RATE = 2.6

type MovingPart = { part: BasePart, offset: CFrame }
type Rig = {
    dummy: Model,
    root: BasePart,
    visual: Folder,
    pivot: CFrame,
    moving: { MovingPart },
    embers: { BasePart },
    pitch: number,
    roll: number,
    yaw: number,
    vPitch: number,
    vRoll: number,
    vYaw: number,
    heat: number,
    awake: boolean,
}

local rigs: { [Model]: Rig } = {}
local stepConn: RBXScriptConnection? = nil
local started = false

local function makePart(
    parent: Instance,
    name: string,
    shape: Enum.PartType,
    size: Vector3,
    cf: CFrame,
    color: Color3,
    material: Enum.Material
): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Shape = shape
    part.Size = size
    part.CFrame = cf
    part.Color = color
    part.Material = material
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = material ~= Enum.Material.Neon
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = parent
    return part
end

local function makeWedge(
    parent: Instance,
    name: string,
    size: Vector3,
    cf: CFrame,
    color: Color3,
    material: Enum.Material
): WedgePart
    local part = Instance.new("WedgePart")
    part.Name = name
    part.Size = size
    part.CFrame = cf
    part.Color = color
    part.Material = material
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = true
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Parent = parent
    return part
end

local function roomYaw(dummy: Model): number
    local parent = dummy.Parent
    if parent and parent.Name == "Sanctuary" then
        -- Local -Z front faces -X toward the Sanctuary altar and player.
        return math.rad(90)
    end
    -- Cliffside Bastion (default): local -Z front faces +Z toward the player & spotlight.
    return math.rad(180)
end

local function applyPose(rig: Rig)
    local tilt = CFrame.fromEulerAnglesYXZ(rig.yaw, rig.pitch, rig.roll)
    local worldPivot = rig.pivot * tilt
    for _, item in rig.moving do
        item.part.CFrame = worldPivot * item.offset
    end
    local emberColor = EMBER:Lerp(EMBER_HOT, rig.heat)
    for _, glow in rig.embers do
        glow.Color = emberColor
    end
end

local function stopLoopIfIdle()
    for _, rig in rigs do
        if rig.awake then
            return
        end
    end
    if stepConn then
        stepConn:Disconnect()
        stepConn = nil
    end
end

local function onStep(dt: number)
    local stepDt = math.min(dt, 0.05)
    local anyAwake = false
    for model, rig in rigs do
        if not model.Parent or not rig.visual.Parent then
            rigs[model] = nil
            continue
        end
        if not rig.awake then
            continue
        end
        local aPitch = -STIFFNESS * rig.pitch - DAMPING * rig.vPitch
        local aRoll = -STIFFNESS * rig.roll - DAMPING * rig.vRoll
        local aYaw = -STIFFNESS * 0.9 * rig.yaw - DAMPING * 1.15 * rig.vYaw
        rig.vPitch += aPitch * stepDt
        rig.vRoll += aRoll * stepDt
        rig.vYaw += aYaw * stepDt
        rig.pitch += rig.vPitch * stepDt
        rig.roll += rig.vRoll * stepDt
        rig.yaw += rig.vYaw * stepDt
        local limit = if GuiService.ReducedMotionEnabled then REDUCED_MAX_TILT else MAX_TILT
        rig.pitch = math.clamp(rig.pitch, -limit, limit)
        rig.roll = math.clamp(rig.roll, -limit, limit)
        rig.yaw = math.clamp(rig.yaw, -0.32, 0.32)
        rig.heat = math.max(0, rig.heat - COOL_RATE * stepDt)

        local energy = math.abs(rig.pitch) + math.abs(rig.roll) + math.abs(rig.yaw)
            + math.abs(rig.vPitch) * 0.05 + math.abs(rig.vRoll) * 0.05 + math.abs(rig.vYaw) * 0.05
        if energy < SETTLE_EPS and rig.heat <= 0.005 then
            rig.pitch, rig.roll, rig.yaw = 0, 0, 0
            rig.vPitch, rig.vRoll, rig.vYaw = 0, 0, 0
            rig.heat = 0
            rig.awake = false
        else
            anyAwake = true
        end
        applyPose(rig)
    end
    if not anyAwake then
        stopLoopIfIdle()
    end
end

local function ensureLoop()
    if not stepConn then
        stepConn = RunService.RenderStepped:Connect(onStep)
    end
end

local function dress(dummy: Model): Rig?
    local existing = rigs[dummy]
    if existing and existing.visual.Parent then
        return existing
    end
    local root = dummy.PrimaryPart
    if not root then
        return nil
    end

    -- Hide server hitbox block cleanly without affecting server collisions or hit detection.
    root.LocalTransparencyModifier = 1

    local oldVisual = dummy:FindFirstChild(VISUAL_NAME)
    if oldVisual then
        oldVisual:Destroy()
    end

    local visual = Instance.new("Folder")
    visual.Name = VISUAL_NAME

    local footPos = root.Position - Vector3.new(0, root.Size.Y / 2, 0)
    local baseCF = CFrame.new(footPos) * CFrame.Angles(0, roomYaw(dummy), 0)
    local pivotCF = baseCF * CFrame.new(0, PIVOT_Y, 0)

    local moving: { MovingPart } = {}
    local embers: { BasePart } = {}

    local function static(name: string, shape: Enum.PartType, size: Vector3, localCF: CFrame, color: Color3, material: Enum.Material): Part
        return makePart(visual, name, shape, size, baseCF * localCF, color, material)
    end

    local function upper(name: string, shape: Enum.PartType, size: Vector3, localCF: CFrame, color: Color3, material: Enum.Material, isEmber: boolean?): Part
        local part = makePart(visual, name, shape, size, pivotCF * localCF, color, material)
        table.insert(moving, { part = part, offset = localCF })
        if isEmber then
            table.insert(embers, part)
        end
        return part
    end

    local function upperWedge(name: string, size: Vector3, localCF: CFrame, color: Color3, material: Enum.Material): WedgePart
        local part = makeWedge(visual, name, size, pivotCF * localCF, color, material)
        table.insert(moving, { part = part, offset = localCF })
        return part
    end

    -- === STATIC GROUND BASE (Y = 0 .. 0.78) ===
    -- Heavy octagonal dark-basalt pedestal
    static("PedestalA", Enum.PartType.Block, Vector3.new(3.15, 0.28, 3.15), CFrame.new(0, 0.14, 0), BASALT, Enum.Material.Basalt)
    static("PedestalB", Enum.PartType.Block, Vector3.new(3.15, 0.28, 3.15), CFrame.new(0, 0.14, 0) * CFrame.Angles(0, math.rad(45), 0), BASALT, Enum.Material.Basalt)
    static("PlinthTop", Enum.PartType.Block, Vector3.new(2.55, 0.22, 2.55), CFrame.new(0, 0.34, 0), SLATE_STONE, Enum.Material.Slate)
    static("PlinthRim", Enum.PartType.Block, Vector3.new(2.68, 0.08, 2.68), CFrame.new(0, 0.44, 0), IRON_DARK, Enum.Material.Metal)
    static("InlayRing", Enum.PartType.Cylinder, Vector3.new(0.06, 3.65, 3.65), CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.rad(90)), EMBER_DIM, Enum.Material.Neon)

    -- 4 corner forged iron anchor bolts
    for _, sx in { -1, 1 } do
        for _, sz in { -1, 1 } do
            static(
                "AnchorBolt",
                Enum.PartType.Cylinder,
                Vector3.new(0.18, 0.26, 0.26),
                CFrame.new(sx * 1.02, 0.50, sz * 1.02) * CFrame.Angles(0, 0, math.rad(90)),
                IRON_TRIM,
                Enum.Material.Metal
            )
        end
    end

    -- Cast-iron spring collar socket & 3 torsion coils
    static("SpringSocket", Enum.PartType.Cylinder, Vector3.new(0.20, 1.06, 1.06), CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)), IRON_DARK, Enum.Material.Metal)
    for i = 0, 2 do
        local ringY = 0.62 + i * 0.085
        static("SpringCoil" .. i, Enum.PartType.Cylinder, Vector3.new(0.055, 0.78 - i * 0.04, 0.78 - i * 0.04), CFrame.new(0, ringY, 0) * CFrame.Angles(0, 0, math.rad(90)), IRON_TRIM, Enum.Material.Metal)
    end

    -- === PIVOTING UPPER ASSEMBLY (local Y = 0 is world PIVOT_Y = 0.75) ===
    -- Central dark walnut spine post & riveted iron binding collars
    upper("SpinePost", Enum.PartType.Cylinder, Vector3.new(3.9, 0.58, 0.58), CFrame.new(0, 1.95, 0) * CFrame.Angles(0, 0, math.rad(90)), WALNUT, Enum.Material.WoodPlanks)
    upper("LowerCollar", Enum.PartType.Cylinder, Vector3.new(0.22, 0.76, 0.76), CFrame.new(0, 0.24, 0) * CFrame.Angles(0, 0, math.rad(90)), IRON, Enum.Material.Metal)
    upper("MidCollar", Enum.PartType.Cylinder, Vector3.new(0.18, 0.72, 0.72), CFrame.new(0, 1.05, 0) * CFrame.Angles(0, 0, math.rad(90)), IRON, Enum.Material.Metal)

    -- Tapered padded gambeson torso + leather waist belt & iron buckle
    upper("GambesonLower", Enum.PartType.Block, Vector3.new(1.52, 0.85, 0.96), CFrame.new(0, 1.65, 0), CANVAS, Enum.Material.Fabric)
    upper("GambesonUpper", Enum.PartType.Block, Vector3.new(1.88, 1.15, 1.08), CFrame.new(0, 2.60, 0), CANVAS, Enum.Material.Fabric)
    upper("WaistBelt", Enum.PartType.Block, Vector3.new(1.66, 0.26, 1.08), CFrame.new(0, 1.68, 0), LEATHER, Enum.Material.Leather)
    upper("BeltBuckle", Enum.PartType.Block, Vector3.new(0.42, 0.34, 0.14), CFrame.new(0, 1.68, -0.56), IRON_TRIM, Enum.Material.Metal)

    -- Layered dark-iron & crimson tasset skirt plates
    for _, side in { -1, 1 } do
        upper("TassetFront" .. side, Enum.PartType.Block, Vector3.new(0.62, 0.72, 0.12), CFrame.new(side * 0.44, 1.24, -0.56) * CFrame.Angles(math.rad(-14), 0, math.rad(side * 6)), IRON_DARK, Enum.Material.Metal)
        upper("TassetSide" .. side, Enum.PartType.Block, Vector3.new(0.12, 0.68, 0.82), CFrame.new(side * 0.84, 1.26, 0) * CFrame.Angles(0, 0, math.rad(-side * 12)), CRIMSON_DARK, Enum.Material.Fabric)
    end
    upper("TassetTabard", Enum.PartType.Block, Vector3.new(0.56, 0.88, 0.08), CFrame.new(0, 1.16, -0.60) * CFrame.Angles(math.rad(-8), 0, 0), CRIMSON, Enum.Material.Fabric)
    upper("TassetBack", Enum.PartType.Block, Vector3.new(1.18, 0.78, 0.10), CFrame.new(0, 1.22, 0.56) * CFrame.Angles(math.rad(12), 0, 0), CRIMSON_DARK, Enum.Material.Fabric)

    -- Forged dark-iron V-angled knight breastplate + crossed harness straps
    upper("BreastLeft", Enum.PartType.Block, Vector3.new(1.06, 1.38, 0.24), CFrame.new(-0.46, 2.58, -0.52) * CFrame.Angles(0, math.rad(12), 0), IRON, Enum.Material.Metal)
    upper("BreastRight", Enum.PartType.Block, Vector3.new(1.06, 1.38, 0.24), CFrame.new(0.46, 2.58, -0.52) * CFrame.Angles(0, math.rad(-12), 0), IRON, Enum.Material.Metal)
    upper("BackPlate", Enum.PartType.Block, Vector3.new(1.78, 1.36, 0.22), CFrame.new(0, 2.58, 0.52), IRON_DARK, Enum.Material.Metal)
    upper("SternumRidge", Enum.PartType.Block, Vector3.new(0.14, 1.42, 0.16), CFrame.new(0, 2.58, -0.64), IRON_TRIM, Enum.Material.Metal)
    upper("StrapA", Enum.PartType.Block, Vector3.new(0.18, 1.72, 0.08), CFrame.new(0, 2.56, -0.66) * CFrame.Angles(0, 0, math.rad(42)), LEATHER, Enum.Material.Leather)
    upper("StrapB", Enum.PartType.Block, Vector3.new(0.18, 1.72, 0.08), CFrame.new(0, 2.56, -0.66) * CFrame.Angles(0, 0, math.rad(-42)), LEATHER, Enum.Material.Leather)

    -- Chest Ember Target Sigil (clear focal target for players testing hits)
    upper("TargetBezel", Enum.PartType.Block, Vector3.new(0.86, 0.86, 0.14), CFrame.new(0, 2.62, -0.68) * CFrame.Angles(0, 0, math.rad(45)), IRON_DARK, Enum.Material.Metal)
    upper("TargetInner", Enum.PartType.Block, Vector3.new(0.66, 0.66, 0.12), CFrame.new(0, 2.62, -0.71) * CFrame.Angles(0, 0, math.rad(45)), OBSIDIAN, Enum.Material.SmoothPlastic)
    upper("TargetCore", Enum.PartType.Block, Vector3.new(0.36, 0.36, 0.12), CFrame.new(0, 2.62, -0.74) * CFrame.Angles(0, 0, math.rad(45)), EMBER, Enum.Material.Neon, true)
    for _, angle in { 0, 90, 180, 270 } do
        local rad = math.rad(angle)
        upper("TargetTick" .. angle, Enum.PartType.Block, Vector3.new(0.10, 0.24, 0.10), CFrame.new(math.sin(rad) * 0.56, 2.62 + math.cos(rad) * 0.56, -0.71) * CFrame.Angles(0, 0, -rad), IRON_TRIM, Enum.Material.Metal)
    end

    -- Beveled iron gorget collar
    upper("Gorget", Enum.PartType.Cylinder, Vector3.new(0.32, 1.38, 1.38), CFrame.new(0, 3.36, 0) * CFrame.Angles(0, 0, math.rad(90)), IRON_TRIM, Enum.Material.Metal)

    -- Heavy oak & iron shoulder crossbeam (3.8 studs wide) + end caps
    upper("CrossBeam", Enum.PartType.Block, Vector3.new(3.85, 0.44, 0.48), CFrame.new(0, 3.04, 0), WALNUT, Enum.Material.WoodPlanks)
    for _, side in { -1, 1 } do
        upper("BeamCap" .. side, Enum.PartType.Block, Vector3.new(0.22, 0.54, 0.58), CFrame.new(side * 1.94, 3.04, 0), IRON_TRIM, Enum.Material.Metal)
        -- Layered angled knight pauldrons
        upper("PauldronTop" .. side, Enum.PartType.Block, Vector3.new(0.86, 0.26, 1.18), CFrame.new(side * 1.16, 3.34, 0) * CFrame.Angles(0, 0, math.rad(-side * 22)), IRON, Enum.Material.Metal)
        upper("PauldronMid" .. side, Enum.PartType.Block, Vector3.new(0.68, 0.24, 1.04), CFrame.new(side * 1.38, 3.06, 0) * CFrame.Angles(0, 0, math.rad(-side * 34)), IRON_DARK, Enum.Material.Metal)
        upper("PauldronTrim" .. side, Enum.PartType.Block, Vector3.new(0.72, 0.10, 1.08), CFrame.new(side * 1.44, 2.94, 0) * CFrame.Angles(0, 0, math.rad(-side * 34)), CRIMSON, Enum.Material.Fabric)
    end

    -- Left arm (-X): riveted iron & dark-oak practice buckler shield
    local shieldCF = CFrame.new(-1.98, 2.74, -0.34) * CFrame.Angles(0, math.rad(18), math.rad(6))
    upper("BucklerWood", Enum.PartType.Cylinder, Vector3.new(0.18, 1.66, 1.66), shieldCF * CFrame.Angles(0, math.rad(90), 0), WALNUT, Enum.Material.WoodPlanks)
    upper("BucklerRim", Enum.PartType.Cylinder, Vector3.new(0.12, 1.78, 1.78), shieldCF * CFrame.new(0, 0, 0.04) * CFrame.Angles(0, math.rad(90), 0), IRON, Enum.Material.Metal)
    upper("BucklerBoss", Enum.PartType.Ball, Vector3.new(0.56, 0.56, 0.56), shieldCF * CFrame.new(0, 0, -0.10), IRON_TRIM, Enum.Material.Metal)
    for i = 0, 5 do
        local a = math.rad(i * 60)
        upper("BucklerStud" .. i, Enum.PartType.Ball, Vector3.new(0.14, 0.14, 0.14), shieldCF * CFrame.new(math.cos(a) * 0.72, math.sin(a) * 0.72, -0.10), IRON_TRIM, Enum.Material.Metal)
    end

    -- Right arm (+X): banded leather-and-rope strike bolster + iron counterweight pommel
    upper("BolsterCore", Enum.PartType.Cylinder, Vector3.new(1.52, 0.78, 0.78), CFrame.new(2.04, 2.92, -0.28) * CFrame.Angles(math.rad(90), 0, 0), ROPE, Enum.Material.Fabric)
    upper("BolsterBandA", Enum.PartType.Cylinder, Vector3.new(0.14, 0.86, 0.86), CFrame.new(2.04, 2.92, -0.76) * CFrame.Angles(math.rad(90), 0, 0), LEATHER, Enum.Material.Leather)
    upper("BolsterBandB", Enum.PartType.Cylinder, Vector3.new(0.14, 0.86, 0.86), CFrame.new(2.04, 2.92, 0.22) * CFrame.Angles(math.rad(90), 0, 0), LEATHER, Enum.Material.Leather)
    upper("BolsterPommel", Enum.PartType.Ball, Vector3.new(0.54, 0.54, 0.54), CFrame.new(2.04, 2.92, 0.52), IRON_TRIM, Enum.Material.Metal)

    -- === SCULPTED KNIGHT GREATHELM (local Y = 3.65 .. 4.95 -> world Y = 4.40 .. 5.70) ===
    upper("HelmShell", Enum.PartType.Block, Vector3.new(1.06, 1.12, 1.12), CFrame.new(0, 4.10, 0), IRON, Enum.Material.Metal)
    upper("HelmCrown", Enum.PartType.Cylinder, Vector3.new(1.12, 1.06, 1.06), CFrame.new(0, 4.64, 0) * CFrame.Angles(0, 0, math.rad(90)), IRON_DARK, Enum.Material.Metal)
    upper("HelmBrowRidge", Enum.PartType.Block, Vector3.new(1.14, 0.14, 0.20), CFrame.new(0, 4.30, -0.52), IRON_TRIM, Enum.Material.Metal)
    upper("HelmNoseRidge", Enum.PartType.Block, Vector3.new(0.14, 0.82, 0.18), CFrame.new(0, 4.02, -0.54), IRON_TRIM, Enum.Material.Metal)
    -- Recessed obsidian T-visor with faint glowing ember core
    upper("VisorSlitH", Enum.PartType.Block, Vector3.new(0.76, 0.16, 0.12), CFrame.new(0, 4.18, -0.53), OBSIDIAN, Enum.Material.SmoothPlastic)
    upper("VisorSlitV", Enum.PartType.Block, Vector3.new(0.18, 0.50, 0.10), CFrame.new(0, 3.92, -0.53), OBSIDIAN, Enum.Material.SmoothPlastic)
    upper("VisorEmber", Enum.PartType.Block, Vector3.new(0.56, 0.08, 0.08), CFrame.new(0, 4.18, -0.54), EMBER, Enum.Material.Neon, true)
    -- Horizontal cheek breath-vents
    for _, side in { -1, 1 } do
        for v = 0, 1 do
            upper("Vent" .. side .. v, Enum.PartType.Block, Vector3.new(0.24, 0.05, 0.08), CFrame.new(side * 0.30, 3.84 + v * 0.12, -0.54), OBSIDIAN, Enum.Material.SmoothPlastic)
        end
    end
    -- Dark crimson crest plume sweeping backward
    upper("PlumeMount", Enum.PartType.Block, Vector3.new(0.22, 0.24, 0.64), CFrame.new(0, 4.86, 0.06), IRON_TRIM, Enum.Material.Metal)
    upperWedge("PlumeMain", Vector3.new(0.20, 0.62, 1.05), CFrame.new(0, 4.98, 0.36) * CFrame.Angles(math.rad(-14), math.rad(180), 0), CRIMSON, Enum.Material.Fabric)
    upperWedge("PlumeTail", Vector3.new(0.16, 0.54, 0.72), CFrame.new(0, 4.62, 0.86) * CFrame.Angles(math.rad(-42), math.rad(180), 0), CRIMSON_DARK, Enum.Material.Fabric)

    visual.Parent = dummy

    local rig: Rig = {
        dummy = dummy,
        root = root,
        visual = visual,
        pivot = pivotCF,
        moving = moving,
        embers = embers,
        pitch = 0,
        roll = 0,
        yaw = 0,
        vPitch = 0,
        vRoll = 0,
        vYaw = 0,
        heat = 0,
        awake = false,
    }
    rigs[dummy] = rig
    applyPose(rig)
    return rig
end

local function hit(dummy: Model, damage: number, attackerPosition: Vector3?)
    local rig = rigs[dummy] or dress(dummy)
    if not rig then
        return
    end
    local strength = math.clamp((damage or 15) / 22, 0.65, 1.75)
    if GuiService.ReducedMotionEnabled then
        rig.vPitch += 1.4 * strength
    else
        local push = Vector3.new(0, 0, 1)
        if attackerPosition then
            local away = (rig.root.Position - attackerPosition) * Vector3.new(1, 0, 1)
            if away.Magnitude > 0.05 then
                local localDir = rig.pivot:VectorToObjectSpace(away.Unit)
                push = Vector3.new(localDir.X, 0, localDir.Z)
            end
        end
        rig.vPitch += push.Z * 7.8 * strength
        rig.vRoll += -push.X * 6.5 * strength
        rig.vYaw += (math.random() - 0.5) * 3.6 * strength
    end
    rig.heat = 1
    rig.awake = true
    applyPose(rig)
    ensureLoop()
end

local function tryDress(instance: Instance)
    if instance:IsA("Model") and instance:GetAttribute("Dummy") ~= nil then
        if instance.PrimaryPart then
            dress(instance)
        else
            task.defer(function()
                if instance.Parent and instance.PrimaryPart then
                    dress(instance)
                end
            end)
        end
    end
end

local function start()
    if started then
        return
    end
    started = true

    local function watchTower(tower: Instance)
        for _, desc in tower:GetDescendants() do
            tryDress(desc)
        end
        tower.DescendantAdded:Connect(tryDress)
        tower.DescendantRemoving:Connect(function(desc)
            if desc:IsA("Model") and rigs[desc] then
                rigs[desc] = nil
            end
        end)
    end

    local tower = Workspace:FindFirstChild("Tower")
    if tower then
        watchTower(tower)
    else
        local waitConn: RBXScriptConnection? = nil
        waitConn = Workspace.ChildAdded:Connect(function(child)
            if child.Name == "Tower" then
                if waitConn then
                    waitConn:Disconnect()
                    waitConn = nil
                end
                watchTower(child)
            end
        end)
    end
end

return table.freeze({
    start = start,
    hit = hit,
    dress = dress,
})
