--!strict
-- What one enemy does for another, for as long as it lasts: the cord of a Mortar Binder, and the banner of a Squire.
-- The server says it with attributes on the one it helps (EnemyRuntime.aura). Nothing here changes a fight.
local EffectKit = require(script.Parent.EffectKit)
local EnemyShapes = require(script.Parent.EnemyShapes)
local MotionMath = require(script.Parent.MotionMath)

export type Aura = { scene: EffectKit.Scene, name: string, from: string }
local NAMES = { "Bond", "Rally" }
local HEIGHT = 0.12

local function findEnemy(folder: Instance, enemyId: string): Model?
    for _, child in folder:GetChildren() do
        if child:IsA("Model") and child:GetAttribute("EnemyId") == enemyId then
            return child
        end
    end
    return nil
end

local function draw(scene: EffectKit.Scene, name: string, root: BasePart, height: number, helper: BasePart?)
    local function floor(): Vector3
        return root.Position - Vector3.yAxis * height
    end
    local ring = EnemyShapes.ring(scene, floor(), 2.4, 0.3, HEIGHT, scene.main, 0.15)
    if name == "Bond" and helper then
        -- Two strands from the one who holds it to the one it holds, and a wall of light around that one.
        local strands = { EffectKit.strut(scene, helper.Position, root.Position, 0.5, scene.main, 0.45), EffectKit.strut(scene, helper.Position, root.Position, 0.16, scene.core, 0) }
        local wall = EffectKit.addPart(scene, Vector3.new(6, 5.2, 5.2), root.CFrame, scene.main, 0.86)
        wall.Shape = Enum.PartType.Cylinder
        EffectKit.everyFrame(scene, function(age)
            local gone = not root.Parent or not helper.Parent
            if not gone then
                local from, to = helper.Position + Vector3.yAxis, root.Position + Vector3.yAxis
                for index, strand in strands do
                    local width = (if index == 1 then 0.5 else 0.16) * (1 + 0.25 * math.sin(age * 9))
                    strand.Size = Vector3.new(width, width, math.max((to - from).Magnitude, 0.1))
                    strand.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to + Vector3.new(0, 1e-3, 0))
                end
                wall.CFrame = CFrame.new(floor() + Vector3.yAxis * 3) * CFrame.Angles(0, 0, math.pi / 2)
                EnemyShapes.sizeRing(ring, floor(), 2.6, HEIGHT)
            end
            return gone
        end)
    else
        local holder = EffectKit.addPart(scene, Vector3.new(3, 0.2, 3), CFrame.new(floor()), scene.main, 1)
        EffectKit.stream(scene, holder, 30, 24, { texture = EffectKit.SPARKS, count = 0, size = 0.5, speed = 9, life = 0.6, rise = 7 })
        EffectKit.everyFrame(scene, function(age)
            if not root.Parent then
                return true
            end
            holder.CFrame = CFrame.new(floor())
            -- Beats like a drum: out fast, back slowly.
            local beat = 1 - MotionMath.smooth((age % 0.6) / 0.6)
            EnemyShapes.sizeRing(ring, floor(), 2 + 0.9 * beat, HEIGHT)
            return false
        end)
    end
end

-- Starts and ends what `model` shows. `held` is what it showed the last time.
local function watch(model: Model, held: { [string]: Aura }, isDead: boolean)
    for _, name in NAMES do
        local from = model:GetAttribute(name .. "From")
        local now: Aura? = held[name]
        local wanted = if not isDead and type(from) == "string" then from else nil
        if now and now.from ~= wanted then
            EffectKit.close(now.scene)
            held[name] = nil
            now = nil
        end
        local folder, root = model.Parent, model.PrimaryPart
        if wanted and not now and folder and root then
            local helper = findEnemy(folder, wanted)
            local color = (helper or model):GetAttribute("TellColor")
            local core = (helper or model):GetAttribute("TellCore")
            if typeof(color) == "Color3" then
                local scene = EffectKit.open("ASCENDEnemyAura", if typeof(core) == "Color3" then core else color, color)
                EffectKit.animate(scene)
                draw(scene, name, root, tonumber(model:GetAttribute("BodyHeight")) or 3, helper and helper.PrimaryPart)
                held[name] = { scene = scene, name = name, from = wanted }
            end
        end
    end
end

local function drop(held: { [string]: Aura })
    for name, aura in held do
        EffectKit.close(aura.scene)
        held[name] = nil
    end
end

return table.freeze({ watch = watch, drop = drop })
