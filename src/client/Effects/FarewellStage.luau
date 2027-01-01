--!strict
-- The body in the farewell of a boss (CutsceneShots.Farewells): a copy on this screen only, because the server takes the
-- real one away with the last blow. StalkerAnimator moves it. What it lays down stays until the player leaves the floor.
local Workspace = game:GetService("Workspace")

local CutsceneShots = require(script.Parent.CutsceneShots)
local MotionMath = require(script.Parent.MotionMath)
local StalkerAnimator = require(script.Parent.StalkerAnimator)

local TEXTURES = "rbxasset://textures/particles/"
local EMBER, ASH = Color3.fromRGB(255, 132, 52), Color3.fromRGB(96, 88, 92)
local CHAINS, WEAPON, WEAPON_GLOW = "Shackles", "Weapon", "WeaponGlow"
-- From its feet: in front of the kneeling body, and flat. Half of the weapon's height is added.
local LAID = CFrame.new(1.6, 0, -6.2) * CFrame.Angles(0, math.rad(64), 0)
local DROP_SECONDS, LAY_SECONDS, CHAIN_FADE = 0.45, 0.3, 0.9
-- The blaze in its chest becomes a hearth fire.
local FIRE, HEARTH = { range = 26, brightness = 3.2, size = 1 }, { range = 11, brightness = 1.3, size = 0.5 }
-- The face goes last. Each part takes this share of the whole time.
local ORDER = { "LeftLeg", "RightLeg", "RightArm", "LeftArm", "Torso", "Chest", "Head" }
local PART_SHARE = 0.4

type Loose = { part: BasePart, from: CFrame }
export type Stage = { begin: (startedAt: number) -> (), step: (age: number) -> (), settle: () -> (), close: () -> () }

local function emitter(parent: BasePart, texture: string, color: Color3, size: number, rate: number): ParticleEmitter
    local made = Instance.new("ParticleEmitter")
    made.Texture = TEXTURES .. texture
    made.Color = ColorSequence.new(color)
    made.LightEmission = if color == EMBER then 1 else 0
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

-- Nil when the body cannot be copied. `home` is the floor under it, the way it faced.
local function new(source: Model, home: CFrame, farewell: CutsceneShots.Farewell, reduced: boolean): Stage?
    local model = source:Clone()
    local root = if model then model.PrimaryPart else nil
    if not root then
        return nil
    end
    model.Name = source.Name
    -- So that nothing takes it for an enemy.
    for _, name in { "EnemyId", "ArchetypeId", "Tell", "TellAt", "TellSeconds", "Trial", "Poise" } do
        model:SetAttribute(name, nil)
    end
    local parts: { [string]: BasePart } = {}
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
    local height = tonumber(model:GetAttribute("BodyHeight")) or 3
    local clear: { [BasePart]: number } = {}
    for _, part in parts do
        clear[part] = part.Transparency
    end
    local chest: BasePart? = parts.Chest
    local chestSize = if chest then chest.Size else Vector3.one
    local light = Instance.new("PointLight")
    light.Color = EMBER
    light.Parent = chest or root
    local embers = emitter(parts.Torso or root, "fire_sparkles_main.dds", EMBER, 0.5, 46)
    local ashes = emitter(parts.Torso or root, "smoke_main.dds", ASH, 1.8, 30)
    local chains: Loose?, weapon: Loose? = nil, nil
    local glow, glowOffset = parts[WEAPON_GLOW] :: BasePart?, CFrame.identity
    local isOpen, isSettled = false, false

    -- Cut from the body, where it is now.
    local function loosen(name: string): Loose?
        local part: BasePart? = parts[name]
        if not part then
            return nil
        end
        local from = part.CFrame
        for _, child in part:GetChildren() do
            if child:IsA("Weld") then
                child.Enabled = false
            end
        end
        part.Anchored = true
        return { part = part, from = from }
    end

    local function lay(part: number)
        local laid = weapon
        if laid then
            laid.part.CFrame = laid.from:Lerp(home * LAID * CFrame.new(0, laid.part.Size.Y / 2, 0), part)
            if glow then
                glow.CFrame = laid.part.CFrame * glowOffset
            end
        end
    end

    local function dissolve(part: number)
        for place, name in ORDER do
            local limb: BasePart? = parts[name]
            if limb then
                local from = (1 - PART_SHARE) * (place - 1) / (#ORDER - 1)
                local gone = MotionMath.smooth(math.clamp((part - from) / PART_SHARE, 0, 1))
                limb.Transparency = clear[limb] + (1 - clear[limb]) * gone
            end
        end
    end

    local function step(age: number)
        if not isOpen or isSettled then
            return
        end
        if age >= farewell.chains then
            chains = chains or loosen(CHAINS)
            local fallen = chains
            if fallen then
                local along = math.min((age - farewell.chains) / DROP_SECONDS, 1)
                local down = math.max((home:Inverse() * fallen.from).Y - fallen.part.Size.X * 0.14, 0)
                fallen.part.CFrame = CFrame.new(0, -down * along * along, 0) * fallen.from * CFrame.Angles(0, 0, 0.5 * along)
                fallen.part.Transparency = math.clamp((age - farewell.chains - DROP_SECONDS) / CHAIN_FADE, 0, 1)
            end
        end
        if age >= farewell.lays then
            if not weapon then
                weapon = loosen(WEAPON)
                if weapon and glow then
                    glowOffset = weapon.from:ToObjectSpace(glow.CFrame)
                    loosen(WEAPON_GLOW)
                end
            end
            lay(MotionMath.smooth(math.min((age - farewell.lays) / LAY_SECONDS, 1)))
        end
        local ash = math.clamp((age - farewell.ash.from) / (farewell.ash.to - farewell.ash.from), 0, 1)
        local small = MotionMath.smooth(math.clamp((age - farewell.chains) / (farewell.lays - farewell.chains), 0, 1))
        light.Range = FIRE.range + (HEARTH.range - FIRE.range) * small
        light.Brightness = (FIRE.brightness + (HEARTH.brightness - FIRE.brightness) * small) * (1 - ash)
        if chest then
            chest.Size = chestSize * (FIRE.size + (HEARTH.size - FIRE.size) * small)
        end
        local burns = ash > 0 and ash < 0.9 and not reduced
        embers.Enabled, ashes.Enabled = burns, burns
        dissolve(ash)
    end

    -- However the scene ended: the body is gone, and the weapon lies there.
    local function settle()
        if not isOpen or isSettled then
            return
        end
        step(farewell.ash.to)
        lay(1)
        isSettled = true
        light:Destroy()
        embers.Enabled, ashes.Enabled = false, false
        if chains then
            chains.part.Transparency = 1
        end
    end

    return {
        begin = function(startedAt: number)
            isOpen = true
            model:SetAttribute("SpawnedAt", startedAt)
            model:SetAttribute("Pose", farewell.clip)
            model:PivotTo(home * CFrame.new(0, height, 0) * root.CFrame:ToObjectSpace(model:GetPivot()))
            model.Parent = Workspace
            StalkerAnimator.adopt(model)
        end,
        step = step,
        settle = settle,
        close = function()
            isOpen = false
            model:Destroy()
        end,
    }
end

return table.freeze({ new = new })
