--!strict
-- The body in the farewell of a boss (CutsceneShots.Farewells): a copy on this screen only, because the server takes the
-- real one away with the last blow. StalkerAnimator moves it, and FarewellProps has everything around it. What it lays down
-- stays until the player leaves the floor.
local Workspace = game:GetService("Workspace")

local CutsceneShots = require(script.Parent.CutsceneShots)
local FarewellProps = require(script.Parent.FarewellProps)
local MotionMath = require(script.Parent.MotionMath)
local StalkerAnimator = require(script.Parent.StalkerAnimator)

local WEAPON, WEAPON_GLOW = "Weapon", "WeaponGlow"
local LAY_SECONDS = 0.3
-- The face goes last, each with what hangs on it. Every group takes this share of the whole time.
local ORDER: { { string } } = {
    { "LeftLeg" }, { "RightLeg" }, { "RightArm" }, { "LeftArm" }, { "Torso", "Mantle", "Keystones" }, { "Chest" },
    { "Head", "Halo", "CrownGlow", "CrestGlow", "PlumbGlow" },
}
local PART_SHARE = 0.4

type Fire = { range: number, brightness: number, size: number }
-- `laid` is where the weapon ends, from the feet. `dust` is what the body becomes, and `spark` glows in it.
type Look = { light: Color3, spark: Color3, dust: Color3, high: Fire, low: Fire, laid: CFrame }
local function laid(x: number, y: number, z: number, turn: number): CFrame
    return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(turn), 0)
end
local EMBER = Color3.fromRGB(255, 132, 52)
local LOOKS: { [string]: Look } = {
    HollowSentinel = {
        -- Its slit is cold light.
        light = Color3.fromRGB(190, 206, 224), spark = Color3.fromRGB(190, 206, 224), dust = Color3.fromRGB(96, 88, 92),
        high = { range = 14, brightness = 0.9, size = 1 }, low = { range = 4, brightness = 0, size = 0.8 }, laid = CFrame.identity,
    },
    -- The blaze in his chest becomes a hearth fire.
    Cinderlock = {
        light = EMBER, spark = EMBER, dust = Color3.fromRGB(96, 88, 92),
        high = { range = 26, brightness = 3.2, size = 1 }, low = { range = 11, brightness = 1.3, size = 0.5 },
        laid = laid(1.6, 1.66, -6.2, 64),
    },
    -- The halberd lies on its flat side.
    Glasscrown = {
        light = Color3.fromRGB(255, 150, 210), spark = Color3.fromRGB(255, 190, 230), dust = Color3.fromRGB(206, 190, 218),
        high = { range = 22, brightness = 2, size = 1 }, low = { range = 12, brightness = 1, size = 0.6 },
        laid = laid(2.4, 0.25, -5.6, 62) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, math.rad(90), 0),
    },
    Riftmason = {
        light = Color3.fromRGB(120, 190, 255), spark = Color3.fromRGB(150, 170, 255), dust = Color3.fromRGB(116, 118, 138),
        high = { range = 22, brightness = 2, size = 1 }, low = { range = 12, brightness = 1, size = 0.6 },
        laid = laid(8.6, 1.83, -1.5, 30),
    },
    Uncrowned = {
        light = Color3.fromRGB(196, 206, 255), spark = Color3.fromRGB(255, 240, 206), dust = Color3.fromRGB(214, 206, 196),
        high = { range = 22, brightness = 1.8, size = 1 }, low = { range = 12, brightness = 0.9, size = 0.6 },
        laid = laid(4.2, 0.5, -3.4, 38),
    },
}

type Loose = FarewellProps.Loose
export type Stage = { begin: (startedAt: number, home: CFrame) -> (), step: (age: number) -> (), settle: () -> (), close: () -> () }

local function emitter(parent: BasePart, texture: string, color: Color3, glows: boolean, size: number, rate: number): ParticleEmitter
    local made = Instance.new("ParticleEmitter")
    made.Texture = "rbxasset://textures/particles/" .. texture
    made.Color = ColorSequence.new(color)
    made.LightEmission = if glows then 1 else 0
    made.Size = NumberSequence.new(size, 0)
    made.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
    made.Lifetime = NumberRange.new(0.9, 1.9)
    made.Speed = NumberRange.new(1, 3)
    made.Acceleration = Vector3.new(0, 3.5, 0)
    made.SpreadAngle = Vector2.new(180, 180)
    made.Rate = rate
    made.Enabled = false
    made.Parent = parent
    return made
end

-- Only what the server built, without anything that makes it an enemy.
local function copyOf(source: Model): (Model?, { [string]: BasePart })
    local parts: { [string]: BasePart } = {}
    local model = source:Clone()
    local root = if model then model.PrimaryPart else nil
    if not root then
        return nil, parts
    end
    model.Name = source.Name
    for _, name in { "EnemyId", "ArchetypeId", "Tell", "TellAt", "TellSeconds", "Trial", "Poise" } do
        model:SetAttribute(name, nil)
    end
    for _, item in model:GetDescendants() do
        if item:IsA("BasePart") and item.Parent ~= model then
            -- StalkerSkin puts its own pieces on the copy.
            item:Destroy()
        elseif item:IsA("Highlight") or item:IsA("ParticleEmitter") or item:IsA("Light") then
            item:Destroy()
        elseif item:IsA("BasePart") then
            item.Anchored = item == root
            item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
            item.Massless = true
            parts[item.Name] = item
        end
    end
    return model, parts
end

-- Nil when the body cannot be copied.
local function new(source: Model, farewell: CutsceneShots.Farewell, reduced: boolean): Stage?
    local look = LOOKS[farewell.kind]
    local copied, parts = copyOf(source)
    if not look or not copied or not copied.PrimaryPart then
        return nil
    end
    local model: Model, root: BasePart = copied, copied.PrimaryPart
    local height = tonumber(model:GetAttribute("BodyHeight")) or 3
    local clear: { [BasePart]: number } = {}
    for _, part in parts do
        clear[part] = part.Transparency
    end
    local chest: BasePart? = parts.Chest
    local chestSize = if chest then chest.Size else Vector3.one
    local light = Instance.new("PointLight")
    light.Color = look.light
    light.Parent = chest or root
    local sparks = emitter(parts.Torso or root, "fire_sparkles_main.dds", look.spark, true, 0.5, 46)
    local dust = emitter(parts.Torso or root, "smoke_main.dds", look.dust, false, 1.8, 30)
    local home = CFrame.identity
    local weapon: Loose? = nil
    local taken: { [string]: boolean } = {}
    local isOpen, isSettled = false, false

    -- Cut from the body, where they are now. The others keep their place on the first.
    local function loosen(names: { string }): Loose?
        local first: BasePart? = parts[names[1]]
        if not first then
            return nil
        end
        local from, others = first.CFrame, {} :: { [BasePart]: CFrame }
        for _, name in names do
            local part: BasePart? = parts[name]
            if part then
                taken[name] = true
                others[part] = from:ToObjectSpace(part.CFrame)
                for _, child in part:GetChildren() do
                    if child:IsA("Weld") then
                        child.Enabled = false
                    end
                end
                part.Anchored = true
            end
        end
        return {
            part = first, from = from,
            put = function(at: CFrame)
                for part, offset in others do
                    part.CFrame = at * offset
                end
            end,
            fade = function(gone: number)
                for part in others do
                    part.Transparency = clear[part] + (1 - clear[part]) * gone
                end
            end,
        }
    end

    local props = FarewellProps.new(farewell, {
        kind = farewell.kind, height = height, reduced = reduced, loosen = loosen,
        copy = function(): (Model?, { [string]: BasePart })
            return copyOf(source)
        end,
    })

    local function lay(part: number)
        if weapon then
            weapon.put(weapon.from:Lerp(home * look.laid, part))
        end
    end

    local function dissolve(part: number)
        for place, names in ORDER do
            local from = (1 - PART_SHARE) * (place - 1) / (#ORDER - 1)
            local gone = MotionMath.smooth(math.clamp((part - from) / PART_SHARE, 0, 1))
            for _, name in names do
                local limb: BasePart? = parts[name]
                if limb and not taken[name] then
                    limb.Transparency = clear[limb] + (1 - clear[limb]) * gone
                end
            end
        end
    end

    local function step(age: number)
        if not isOpen or isSettled then
            return
        end
        local walk = farewell.props.walk
        if walk then
            local x, z, turn = CutsceneShots.walkAt(walk, age)
            root.CFrame = home * CFrame.new(x, height, z) * CFrame.Angles(0, math.rad(turn), 0)
        end
        if farewell.lays and age >= farewell.lays then
            weapon = weapon or loosen({ WEAPON, WEAPON_GLOW })
            lay(MotionMath.smooth(math.min((age - farewell.lays) / LAY_SECONDS, 1)))
        end
        props.step(age)
        local ash = if farewell.ash then math.clamp((age - farewell.ash.from) / (farewell.ash.to - farewell.ash.from), 0, 1) else 0
        local small = CutsceneShots.during(farewell.fire, age)
        light.Range = look.high.range + (look.low.range - look.high.range) * small
        light.Brightness = (look.high.brightness + (look.low.brightness - look.high.brightness) * small) * (1 - ash)
        if chest then
            chest.Size = chestSize * (look.high.size + (look.low.size - look.high.size) * small)
        end
        local burns = ash > 0 and ash < 0.9 and not reduced
        sparks.Enabled, dust.Enabled = burns, burns
        if ash > 0 then
            dissolve(ash)
        end
    end

    -- However the scene ended: the body is gone, and the weapon lies there. A statue stays.
    local function settle()
        if not isOpen or isSettled then
            return
        end
        step(farewell.seconds)
        lay(1)
        props.settle()
        isSettled = true
        light:Destroy()
        sparks.Enabled, dust.Enabled = false, false
    end

    return {
        -- `at` is the floor under it, the way it faces.
        begin = function(startedAt: number, at: CFrame)
            isOpen, home = true, at
            model:SetAttribute("SpawnedAt", startedAt)
            model:SetAttribute("Pose", farewell.clip)
            root.CFrame = home * CFrame.new(0, height, 0)
            model.Parent = Workspace
            StalkerAnimator.adopt(model)
            props.begin(startedAt, at)
        end,
        step = step,
        settle = settle,
        close = function()
            isOpen = false
            props.close()
            model:Destroy()
        end,
    }
end

return table.freeze({ new = new })
