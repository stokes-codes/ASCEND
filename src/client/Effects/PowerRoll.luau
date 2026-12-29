--!strict
-- The altar of the Sanctuary and the wheel of powers above it, on this screen only. RollMotion has the timing.
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EffectKit = require(script.Parent.EffectKit)
local RollMotion = require(script.Parent.RollMotion)
local SkillLook = require(script.Parent.SkillLook)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

local ALTAR = "ASCENDAltar"
local STONE, DARK, INLAY = Color3.fromRGB(78, 72, 92), Color3.fromRGB(46, 42, 58), Color3.fromRGB(150, 84, 255)
-- The wheel, in studs over the floor and from the middle of the altar.
local HEIGHT, RADIUS = 4, 1.9
local GEM = 0.62
-- What each power looks like, and what it is good for.
local POWERS: { [string]: { look: string, spray: string, line: string } } = {
    Flame = { look = "FlameSkill2", spray = EffectKit.FIRE, line = "Cinder Sweep burns enemies in a wide arc." },
    Lightning = { look = "LightningSkill2", spray = EffectKit.SPARKS, line = "" },
    Frost = { look = "FrostSkill2", spray = EffectKit.GLINT, line = "" },
}

-- `prompt` is shown while the wheel waits for the press.
export type Roll = { step: (age: number, prompt: string) -> (), close: () -> () }
type Gem = { slot: number, core: Part, shell: Part, trail: ParticleEmitter }

local function colorsOf(power: string): (Color3, Color3)
    local look = SkillLook.get(POWERS[power].look) :: SkillLook.Look
    return EffectKit.rgb(look.core), EffectKit.rgb(look.main)
end

-- Built once and left standing, so the player finds it again.
local function placeAltar(floor: CFrame)
    if Workspace:FindFirstChild(ALTAR) then
        return
    end
    local altar = Instance.new("Model")
    altar.Name = ALTAR
    local function block(size: Vector3, y: number, turn: number, color: Color3, glows: boolean?)
        local part = Instance.new("Part")
        part.Anchored = true
        part.Size = size
        part.CFrame = floor * CFrame.new(0, y, 0) * CFrame.Angles(0, math.rad(turn), 0)
        part.Color = color
        part.Material = if glows then Enum.Material.Neon else Enum.Material.Slate
        part.CanCollide = not glows
        part.Parent = altar
    end
    -- Two eight-sided steps, a foot and a slab.
    for turn = 0, 45, 45 do
        block(Vector3.new(4.6, 0.4, 4.6), 0.2, turn, DARK)
        block(Vector3.new(3.4, 0.4, 3.4), 0.6, turn, STONE)
        block(Vector3.new(1.5, 1.4, 1.5), 1.5, turn, DARK)
        block(Vector3.new(2.5, 0.35, 2.5), 2.35, turn, STONE)
        block(Vector3.new(2.56, 0.07, 2.56), 2.35, turn, INLAY, true)
    end
    altar.Parent = Workspace
end

local function label(gui: ScreenGui, y: number, size: number, color: string, isTitle: boolean): TextLabel
    local item = Instance.new("TextLabel")
    item.AnchorPoint = Vector2.new(0.5, 0.5)
    item.Position = UDim2.fromScale(0.5, y)
    item.Size = UDim2.new(1, -40, 0, size + 14)
    item.Text = ""
    Theme.styleLabel(item, size, color, isTitle)
    item.TextTransparency = 1
    item.Parent = gui
    return item
end

-- `floor` is the ground under the altar, -z away from the player. `power` is what the server will be asked for.
local function new(floor: CFrame, power: string, screen: Instance): Roll
    placeAltar(floor)
    local winner = assert(table.find(RollMotion.POWERS, power), "Unknown power")
    local core, main = colorsOf(power)
    local scene = EffectKit.open("ASCENDRoll", core, main)
    local center = floor * CFrame.new(0, HEIGHT, 0)
    local gems: { Gem } = {}
    for slot = 1, RollMotion.SLOTS do
        local name = RollMotion.powerOf(slot)
        local bright, deep = colorsOf(name)
        local heart = EffectKit.addPart(scene, Vector3.one, center, bright, 0)
        local gem: Gem = {
            slot = slot, core = heart, shell = EffectKit.addPart(scene, Vector3.one, center, deep, 0.45),
            trail = EffectKit.addEmitter(scene, heart, {
                texture = POWERS[name].spray, count = 0, size = 0.55, speed = 1, life = 0.5, rise = 2,
                colors = ColorSequence.new(bright, deep),
            }),
        }
        gem.trail.Rate = EffectKit.amount(scene, 14)
        table.insert(gems, gem)
    end
    local holder = EffectKit.addPart(scene, Vector3.one * 0.2, center, main, 1)
    local light = Instance.new("PointLight")
    light.Range, light.Brightness, light.Shadows = 18, 2, false
    light.Parent = holder

    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDRoll"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    -- Under the bars of the scene.
    gui.DisplayOrder = 38
    local title, line = label(gui, 0.2, 64, "ivory", true), label(gui, 0.285, 22, "ivory", false)
    local ask = label(gui, 0.76, 34, "ivory", true)
    line.Text = POWERS[power].line
    local grow = Instance.new("UIScale")
    grow.Parent = title
    gui.Parent = screen

    local revealed = false
    EffectKit.animate(scene)

    local function reveal()
        local at = center.Position
        EffectKit.flash(scene, at, 34, 5, 0.9)
        EffectKit.burst(scene, at, { texture = POWERS[power].spray, count = 90, size = 1.5, speed = 15, life = 1.1, rise = 5 })
        EffectKit.burst(scene, at, { texture = EffectKit.SPARKS, count = 60, size = 0.6, speed = 20, life = 1.2, rise = -8 })
        local ground = floor.Position + Vector3.yAxis * 0.1
        EffectKit.growRing(EffectKit.floorRing(scene, ground, 7, 28, 0.2, main, 0.15), ground, 0.2, 0.9)
        for _, gem in gems do
            if gem.slot ~= winner then
                EffectKit.tween(gem.core, 0.4, { Transparency = 1 })
                EffectKit.tween(gem.shell, 0.4, { Transparency = 1 })
                gem.trail.Enabled = false
            else
                -- The one that was given burns.
                gem.trail.Size = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.3, 1.5), NumberSequenceKeypoint.new(1, 0.1),
                })
                gem.trail.Acceleration = Vector3.yAxis * 7
                gem.trail.Lifetime = NumberRange.new(0.5, 0.9)
                gem.trail.Rate = EffectKit.amount(scene, 90)
            end
        end
        if not scene.reduced then
            grow.Scale = 1.7
            TweenService:Create(grow, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
        end
    end

    return {
        step = function(age: number, prompt: string)
            local look = RollMotion.sample(age, winner, scene.reduced)
            local clock = os.clock()
            for _, gem in gems do
                local won = gem.slot == winner
                local turn = look.angle + RollMotion.slotAngle(gem.slot)
                -- 1 for the one in front of the player.
                local near = (math.cos(turn) + 1) / 2
                local bob = if scene.reduced then 0 else math.sin(clock * 2 + gem.slot) * 0.07
                local away = if won then RADIUS * (1 - look.reveal) else RADIUS
                local lift = if won then look.reveal * 0.5 else 0
                local spin = if scene.reduced then 0 else clock * 1.4
                local frame = center * CFrame.new(math.sin(turn) * away, bob + lift, math.cos(turn) * away)
                    * CFrame.Angles(0, spin, 0) * CFrame.Angles(math.rad(45), 0, math.rad(35.26))
                local size = GEM * (0.6 + 0.6 * near ^ 3) * (if won then 1 + 0.35 * look.reveal else 1)
                gem.core.Size, gem.shell.Size = Vector3.one * size * 0.62, Vector3.one * size
                gem.core.CFrame, gem.shell.CFrame = frame, frame
            end
            local _, tone = colorsOf(look.front)
            light.Color = tone
            light.Brightness = 2 + 2.5 * look.reveal
            title.Text = string.upper(look.front)
            title.TextColor3 = tone:Lerp(Color3.new(1, 1, 1), 0.25)
            -- The names run past while the wheel turns.
            local isSpinning = age > RollMotion.READY and not scene.reduced
            title.TextTransparency = 1 - (if isSpinning then 0.8 + 0.2 * look.reveal else look.reveal)
            line.TextTransparency = 1 - look.reveal
            ask.Text = prompt
            ask.TextTransparency = if age ~= RollMotion.READY then 1 elseif scene.reduced then 0 else 0.25 + 0.25 * math.sin(clock * 5)
            if look.reveal > 0 and not revealed then
                revealed = true
                reveal()
            end
        end,
        close = function()
            gui:Destroy()
            EffectKit.close(scene)
        end,
    }
end

return table.freeze({ new = new })
