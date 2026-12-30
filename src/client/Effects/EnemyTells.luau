--!strict
-- What every enemy attack looks like, on this screen only. The server says which attack it is, what it covers and when it
-- lands (StalkerBody.showTell and TellParts). This hides the server's plain markings and draws its own over exactly the
-- same floor, by the server's clock. Nothing here can hit anyone.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AuraLook = require(script.Parent.AuraLook)
local CombatEffects = require(script.Parent.CombatEffects)
local DecreePrompt = require(script.Parent.Parent.UI.DecreePrompt)
local DepthsTells = require(script.Parent.DepthsTells)
local EffectKit = require(script.Parent.EffectKit)
local EnemyClips = require(script.Parent.EnemyClips)
local EnemyShapes = require(script.Parent.EnemyShapes)
local MotionMath = require(script.Parent.MotionMath)
local RealmTells = require(script.Parent.RealmTells)
local BossTells = require(script.Parent.BossTells)
local GravityPull = require(script.Parent.GravityPull)
local TellTiming = require(script.Parent.TellTiming)

local FIRE, SPARKS, SMOKE, GLINT = EffectKit.FIRE, EffectKit.SPARKS, EffectKit.SMOKE, EffectKit.GLINT
local DUST = ColorSequence.new(Color3.fromRGB(118, 108, 126), Color3.fromRGB(60, 55, 68))
-- How long the last of an attack may stay after its blow.
local LEAVES = 2.2
-- The server takes a ring away as it goes off. Its message can be a little ahead of this clock.
local EARLY = 0.15
-- How much of its way a ring that follows somebody catches up in a frame.
local FOLLOWS = 0.35
local HIDDEN = { Tell = true, TellOutline = true, TellRing = true, TellScar = true, TellBolt = true, TellBurst = true }

type Act = {
    scene: EffectKit.Scene,
    -- The enemy, for its own attacks. A ring on the floor has none.
    model: Model?,
    name: string,
    -- On the floor under the enemy, looking where it looks. For a ring, its middle.
    frame: CFrame,
    seconds: number,
    from: number, reach: number, degrees: number, width: number,
    -- How far a cross is turned aside, or the gap of a wave. How many seconds a wave runs.
    turn: number?, grows: number?,
    -- A ring that pulls the player to its middle, so many studs a second.
    pulls: { radius: number, speed: number }?,
    startedAt: number,
    struck: boolean,
    show: (part: number) -> (),
    strike: () -> (),
}
type Drawing = (act: Act) -> ((part: number) -> (), () -> ())

local function nothing() end

local function limb(act: Act, name: string): BasePart?
    local part = act.model and act.model:FindFirstChild(name)
    return if part and part:IsA("BasePart") then part else nil
end

-- The far end of a limb or a weapon.
local function tipOf(part: BasePart): Vector3
    return part.CFrame * Vector3.new(0, -part.Size.Y / 2, 0)
end

-- Particles that pour from the end of a limb for as long as the warning lasts.
local function charge(act: Act, name: string, rate: number, size: number, texture: string)
    local part = limb(act, name)
    if not part then
        return
    end
    local holder = EffectKit.addPart(act.scene, Vector3.one * 0.3, part.CFrame, act.scene.main, 1)
    local light = Instance.new("PointLight")
    light.Color = act.scene.main
    light.Range = 9
    light.Brightness = 0
    light.Enabled = not act.scene.reduced
    light.Parent = holder
    EffectKit.everyFrame(act.scene, function(age)
        if part.Parent then
            holder.CFrame = CFrame.new(tipOf(part))
        end
        light.Brightness = 2 * math.min(age / act.seconds, 1)
        return act.struck
    end)
    EffectKit.stream(act.scene, holder, act.seconds, rate, { texture = texture, count = 0, size = size, speed = 3, life = 0.35 })
    task.delay(act.seconds + 0.1, function()
        light:Destroy()
    end)
end

local function dust(scene: EffectKit.Scene, position: Vector3, count: number, size: number, speed: number)
    EffectKit.burst(scene, position + Vector3.yAxis * 0.4, {
        texture = SMOKE, count = count, size = size, speed = speed, life = 0.9, rise = 2, colors = DUST, glow = 0.05,
    })
end

-- Shakes this player's camera if they stand near.
local function quake(position: Vector3, reach: number, strength: number)
    local character = Players.LocalPlayer.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if humanoid and root and root:IsA("BasePart") then
        local near = 1 - (root.Position - position).Magnitude / reach
        if near > 0 then
            CombatEffects.shake(humanoid, strength * (0.4 + 0.6 * near))
        end
    end
end

local function ahead(act: Act, distance: number, height: number): Vector3
    return (act.frame * CFrame.new(0, height, -distance)).Position
end

-- Copies of the enemy along the way it flies, and dust behind it.
local function streak(act: Act, seconds: number, copies: number)
    local model, scene = act.model, act.scene
    local root = model and model.PrimaryPart
    if not model or not root then
        return
    end
    for index = 0, if scene.reduced then 0 else copies - 1 do
        EffectKit.after(scene, index * seconds / copies, function()
            if model.Parent then
                EnemyShapes.ghost(scene, model, 0.35)
            end
        end)
    end
    local floor = act.frame.Position.Y
    EffectKit.runner(scene, seconds, 70, { texture = SMOKE, count = 0, size = 2.6, speed = 4, life = 0.7, rise = 2, colors = DUST, glow = 0.05 }, function()
        return Vector3.new(root.Position.X, floor + 0.5, root.Position.Z)
    end)
    EffectKit.runner(scene, seconds, 60, { texture = SPARKS, count = 0, size = 0.6, speed = 10, life = 0.4 }, function()
        return root.Position
    end)
end

local ATTACKS: { [string]: Drawing } = {
    -- One small chop.
    ShardlingSwipe = function(act)
        local scene = act.scene
        local area = EnemyShapes.fan(scene, act.frame, act.reach, act.degrees)
        charge(act, "RightArm", 26, 0.4, GLINT)
        return area.show, function()
            area.strike()
            EnemyShapes.slash(scene, act.frame, {
                radius = act.reach, thickness = 0.7, from = -act.degrees / 2, to = act.degrees / 2,
                height = 0.9, tilt = -9, seconds = 0.08, linger = 0.16,
            })
            local landing = ahead(act, act.reach * 0.6, 0)
            EnemyShapes.rubble(scene, landing, 2, 0.6, 9)
            dust(scene, landing, 6, 1.4, 7)
        end
    end,
    -- Three claws at once.
    StalkerSwipe = function(act)
        local scene = act.scene
        local area = EnemyShapes.fan(scene, act.frame, act.reach, act.degrees)
        charge(act, "RightArm", 60, 0.7, FIRE)
        return area.show, function()
            area.strike()
            for claw = 0, 2 do
                EffectKit.after(scene, claw * 0.025, function()
                    EnemyShapes.slash(scene, act.frame, {
                        radius = act.reach - claw * 1.25, thickness = 1.15, from = -act.degrees / 2, to = act.degrees / 2,
                        height = 3.6 - claw * 0.95, tilt = 14, seconds = 0.09, linger = 0.26,
                    })
                end)
            end
            EffectKit.burst(scene, ahead(act, 4, 2.4), {
                texture = SPARKS, count = 26, size = 0.6, speed = 26, life = 0.4, spread = 50, direction = -act.frame.RightVector,
            })
        end
    end,
    StalkerLunge = function(act)
        local scene = act.scene
        local area = EnemyShapes.lane(scene, act.frame, act.from, act.reach, act.width)
        charge(act, "LeftArm", 40, 0.6, FIRE)
        charge(act, "RightArm", 40, 0.6, FIRE)
        return area.show, function()
            area.strike()
            streak(act, 0.28, 5)
            -- The claws tear the floor along the way.
            for claw = -1, 1 do
                local from = (act.frame * CFrame.new(claw * 0.9, 0.12, -1)).Position
                local to = (act.frame * CFrame.new(claw * 0.7, 0.12, -(act.reach + act.from))).Position
                local cut = EnemyShapes.line(scene, from, from + act.frame.LookVector * 0.1, 0.3, scene.core, 0)
                EffectKit.tween(cut, 0.26, { Size = Vector3.new(0.3, 0.06, (to - from).Magnitude), CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to) }, Enum.EasingStyle.Linear)
                EffectKit.after(scene, 0.34, function()
                    EffectKit.fade(cut, 0.5)
                end)
            end
            EffectKit.after(scene, 0.27, function()
                local landing = ahead(act, act.reach + act.from, 0)
                EnemyShapes.shock(scene, landing, 4, 0.3, 0.5)
                dust(scene, landing, 14, 2.6, 14)
                EnemyShapes.rubble(scene, landing, 6, 1.5, 13)
                quake(landing, 14, 0.5)
            end)
        end
    end,

    -- Ash drawn in from all sides until it is one burning ball between the hands.
    CantorBolt = function(act)
        local scene = act.scene
        local core = EffectKit.addPart(scene, Vector3.one * 0.1, act.frame, scene.core, 0)
        local shell = EffectKit.addPart(scene, Vector3.one * 0.1, act.frame, scene.main, 0.6)
        core.Shape, shell.Shape = Enum.PartType.Ball, Enum.PartType.Ball
        local motes: { Part } = {}
        for index = 1, if scene.reduced then 4 else 10 do
            motes[index] = EffectKit.addPart(scene, Vector3.one * 0.22, act.frame, scene.main, 0.1)
        end
        local place = act.frame.Position + Vector3.yAxis * 4
        local function show(part: number)
            local left, right = limb(act, "LeftArm"), limb(act, "RightArm")
            if left and right then
                place = tipOf(left):Lerp(tipOf(right), 0.5) + act.frame.LookVector * 0.6
            end
            local size = 0.2 + 1.3 * part
            core.Size, shell.Size = Vector3.one * size * 0.6, Vector3.one * size * (1 + 0.08 * math.sin(part * 40))
            core.CFrame, shell.CFrame = CFrame.new(place), CFrame.new(place)
            for index, mote in motes do
                -- Each one spirals in again and again, faster as it goes.
                local own = (part * 2.6 + index / #motes) % 1
                local angle = index * 2.4 + own * 7
                local out = 3.4 * (1 - own) ^ 1.5
                mote.CFrame = CFrame.new(place + act.frame:VectorToWorldSpace(Vector3.new(math.cos(angle) * out, math.sin(angle) * out, math.sin(index * 1.7) * out * 0.5)))
                    * CFrame.Angles(angle, angle, 0)
                mote.Transparency = 0.9 - 0.85 * own
            end
        end
        return show, function()
            for _, part in motes do
                part:Destroy()
            end
            core:Destroy()
            EffectKit.tween(shell, 0.2, { Size = Vector3.one * 4 })
            EffectKit.fade(shell, 0.2)
            EffectKit.flash(scene, place, 14, 3, 0.25)
            EffectKit.burst(scene, place, { texture = SPARKS, count = 24, size = 0.6, speed = 24, life = 0.4, spread = 60, direction = -act.frame.LookVector })
        end
    end,
    -- Around the singer. The ring where it lands is its own.
    CantorHymn = function(act)
        local scene, hands = act.scene, { "LeftArm", "RightArm" }
        for _, name in hands do
            charge(act, name, 45, 0.8, GLINT)
        end
        local halo = EnemyShapes.star(scene, act.frame.Position, 2.6, 7, 3, 0.14, 0.25)
        EnemyShapes.spin(scene, halo, act.frame.Position, 1.6)
        return nothing, function()
            EffectKit.after(scene, 0.35, function()
                EffectKit.fadeAll(halo, 0.3)
            end)
        end
    end,
    CantorRetreat = function(act)
        local scene = act.scene
        charge(act, "Torso", 40, 1.4, SMOKE)
        return nothing, function()
            streak(act, 0.3, 4)
            EffectKit.burst(scene, act.frame.Position + Vector3.yAxis * 2.5, { texture = SMOKE, count = 26, size = 3, speed = 12, life = 0.8, rise = 3, glow = 0.1 })
        end
    end,

    -- The blow itself is the ring on the floor.
    WardenSlam = function(act)
        charge(act, "WeaponHead", 70, 1, FIRE)
        return nothing, nothing
    end,
    WardenSweep = function(act)
        local scene = act.scene
        local area = EnemyShapes.fan(scene, act.frame, act.reach, act.degrees)
        charge(act, "WeaponHead", 60, 0.9, FIRE)
        return area.show, function()
            area.strike()
            for _, cut in { { act.reach, 3.4, 2.1, 0.34 }, { act.reach - 2.4, 1.4, 1.3, 0.24 } } do
                EnemyShapes.slash(scene, act.frame, {
                    radius = cut[1], thickness = cut[2], from = -act.degrees / 2, to = act.degrees / 2,
                    height = cut[3], tilt = -4, seconds = 0.14, linger = cut[4],
                })
            end
            -- The maul grinds along the floor.
            local half = math.rad(act.degrees / 2)
            local function along(part: number): Vector3
                return (act.frame * CFrame.Angles(0, half * (2 * part - 1), 0) * CFrame.new(0, 0.5, -act.reach * 0.8)).Position
            end
            EffectKit.runner(scene, 0.14, 160, { texture = SMOKE, count = 0, size = 2.8, speed = 6, life = 0.8, rise = 3, colors = DUST, glow = 0.05 }, along)
            EffectKit.runner(scene, 0.14, 220, { texture = SPARKS, count = 0, size = 0.6, speed = 20, life = 0.45, rise = -20 }, along)
            for index = 1, 5 do
                EffectKit.after(scene, index * 0.026, function()
                    EnemyShapes.rubble(scene, along(index / 5) - Vector3.yAxis * 0.5, 2, 0.8, 14)
                end)
            end
            quake(act.frame.Position, 18, 0.5)
        end
    end,
    -- A wall of plates in front of the shield that moves with the enemy and bursts when the guard ends.
    WardenGuard = function(act)
        local scene = act.scene
        local root = act.model and act.model.PrimaryPart
        local plates: { { part: Part, place: CFrame, order: number } } = {}
        for row = 0, 2 do
            for column = -2, 2 do
                local shift = if row % 2 == 0 then 0 else 0.5
                local place = CFrame.Angles(0, math.rad((column + shift) * 17), 0) * CFrame.new(0, 1.3 + row * 1.75, -4.2)
                local part = EffectKit.addPart(scene, Vector3.new(1.16, 1.6, 0.1), act.frame * place, scene.main, 1, Enum.Material.ForceField)
                table.insert(plates, { part = part, place = place, order = (math.abs(column) + row) / 5 })
            end
        end
        local height = if root then root.Position.Y - act.frame.Position.Y else 3.6
        local gone = false
        EffectKit.everyFrame(scene, function(age)
            if gone then
                return true
            end
            local base = if root and root.Parent then root.CFrame * CFrame.new(0, -height, 0) else act.frame
            for _, plate in plates do
                local own = MotionMath.smooth((age / act.seconds - plate.order * 0.6) / 0.4)
                plate.part.CFrame = base * plate.place * CFrame.new(0, 0, 1.5 * (1 - own))
                plate.part.Transparency = 1 - own * (0.75 + 0.15 * math.sin(age * 5 + plate.order * 6))
            end
            return false
        end)
        return nothing, function()
            gone = true
            for _, plate in plates do
                EffectKit.tween(plate.part, 0.3, { CFrame = plate.part.CFrame * CFrame.new(0, 0, -1.6) * CFrame.Angles(0, 0, 0.6), Size = Vector3.new(0.3, 0.4, 0.1) })
                EffectKit.fade(plate.part, 0.3)
            end
        end
    end,

    -- One blade from high to low, and a wave that runs to the edge.
    SentinelCleave = function(act)
        local scene = act.scene
        local area = EnemyShapes.fan(scene, act.frame, act.reach, act.degrees)
        charge(act, "Weapon", 60, 0.9, GLINT)
        return area.show, function()
            area.strike()
            for _, cut in { { act.reach - 0.6, 4.4, 0.36 }, { act.reach - 4, 1.8, 0.26 } } do
                EnemyShapes.slash(scene, act.frame, {
                    radius = cut[1], thickness = cut[2], from = -act.degrees / 2, to = act.degrees / 2,
                    height = 4.4, tilt = 20, seconds = 0.12, linger = cut[3],
                })
            end
            EffectKit.after(scene, 0.06, function()
                for index = -3, 3 do
                    local turned = act.frame * CFrame.Angles(0, math.rad(act.degrees / 7 * index), 0)
                    EnemyShapes.beam(scene, (turned * CFrame.new(0, 0.2, -3)).Position, (turned * CFrame.new(0, 0.2, -act.reach)).Position, 0.5, 0.4)
                end
            end)
            EffectKit.flash(scene, ahead(act, 5, 3), 22, 3, 0.3)
            quake(ahead(act, 5, 0), 20, 0.6)
        end
    end,
    SentinelPulse = function(act)
        charge(act, "Weapon", 70, 1.2, GLINT)
        return nothing, nothing
    end,
    SentinelGlyph = function(act)
        charge(act, "LeftArm", 60, 1, GLINT)
        return nothing, nothing
    end,
    SentinelRush = function(act)
        local scene = act.scene
        local area = EnemyShapes.lane(scene, act.frame, act.from, act.reach, act.width)
        charge(act, "Weapon", 70, 1, GLINT)
        return area.show, function()
            area.strike()
            streak(act, 0.36, 5)
            EnemyShapes.beam(scene, ahead(act, act.from, 3.6), ahead(act, act.reach, 3.6), 2.2, 0.5)
            EffectKit.after(scene, 0.34, function()
                local landing = ahead(act, act.reach + act.from, 0)
                EnemyShapes.shock(scene, landing, 6, 0.35, 0.7)
                dust(scene, landing, 18, 3.4, 18)
                EnemyShapes.rubble(scene, landing, 9, 2, 16)
                quake(landing, 20, 0.7)
            end)
        end
    end,
}

-- The rings on the floor. The first two are named after the attack, the others after the enemy that called them.
local RINGS: { [string]: Drawing } = {
    -- Not an attack: something is about to come up here. The floor cracks, and light stands in the cracks.
    Rise = function(act)
        local scene, center = act.scene, act.frame.Position
        local sign = EnemyShapes.star(scene, center, act.reach, 5, 2, 0.12, 0.3)
        EnemyShapes.spin(scene, sign, center, 1.8)
        local cracks, open = EnemyShapes.cracks(scene, center, act.reach, 6)
        return open, function()
            open(1.4)
            EffectKit.fadeAll(sign, 0.25)
            for _, crack in cracks do
                EffectKit.fade(crack, 0.7)
            end
            EnemyShapes.rubble(scene, center, 6, act.reach * 0.5, 12)
            dust(scene, center, 12, 2.2, 10)
        end
    end,
    -- The floor cracks open, and breaks.
    WardenSlam = function(act)
        local scene, center = act.scene, act.frame.Position
        local area = EnemyShapes.circle(scene, center, act.reach)
        local cracks, open = EnemyShapes.cracks(scene, center, act.reach, 11)
        return function(part)
            area.show(part)
            open(part)
        end, function()
            area.strike()
            open(2)
            for _, crack in cracks do
                crack.Color = scene.core
                EffectKit.fade(crack, 0.9)
            end
            EnemyShapes.shock(scene, center, act.reach, 0.34, 1.1)
            EnemyShapes.rubble(scene, center, 20, act.reach * 0.75, 20)
            dust(scene, center, 34, 4, 30)
            EffectKit.burst(scene, center + Vector3.yAxis, { texture = SPARKS, count = 40, size = 0.7, speed = 44, life = 0.6, rise = -30 })
            EffectKit.flash(scene, center + Vector3.yAxis * 2, 24, 3.5, 0.35)
            quake(center, act.reach * 2.4, 1.1)
        end
    end,
    -- Rings run in to the bar, then out again.
    SentinelPulse = function(act)
        local scene, center = act.scene, act.frame.Position
        local area = EnemyShapes.circle(scene, center, act.reach)
        local star = EnemyShapes.star(scene, center, act.reach - 0.6, 8, 3, 0.16, 0.45)
        EnemyShapes.spin(scene, star, center, 0.35)
        local inward: { { Part } } = {}
        for index = 1, if scene.reduced then 1 else 3 do
            inward[index] = EnemyShapes.ring(scene, center, act.reach, 0.22, 0.12, scene.core, 0.4)
        end
        return function(part)
            area.show(part)
            for index, ring in inward do
                local own = (part * 2 + index / #inward) % 1
                EnemyShapes.sizeRing(ring, center, math.max(act.reach * (1 - own), 0.4), 0.12)
                for _, piece in ring do
                    piece.Transparency = 0.9 - 0.7 * own
                end
            end
        end, function()
            area.strike()
            EffectKit.fadeAll(star, 0.3)
            for index, ring in inward do
                EffectKit.fadeAll(ring, 0.1)
                EffectKit.after(scene, (index - 1) * 0.09, function()
                    EnemyShapes.shock(scene, center, act.reach, 0.4, 1.3 - index * 0.25)
                end)
            end
            -- Lances of light stand up all over it.
            for index = 1, if scene.reduced then 6 else 16 do
                local share = math.sqrt((index - 0.5) / 16)
                local angle = index * 2.39996
                local foot = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * act.reach * share * 0.95
                EffectKit.after(scene, share * 0.16, function()
                    EnemyShapes.beam(scene, foot, foot + Vector3.yAxis * (6 + 4 * math.random()), 0.6, 0.45)
                end)
            end
            EffectKit.flash(scene, center + Vector3.yAxis * 3, 32, 4, 0.4)
            quake(center, act.reach * 2, 1.1)
        end
    end,
    -- A circle of song. Crystals break out of it.
    AshCantor = function(act)
        local scene, center = act.scene, act.frame.Position
        local area = EnemyShapes.circle(scene, center, act.reach)
        local star = EnemyShapes.star(scene, center, act.reach - 0.5, 9, 4, 0.16, 0.3)
        local inner = EnemyShapes.star(scene, center, act.reach * 0.45, 5, 2, 0.14, 0.2)
        EnemyShapes.spin(scene, star, center, 0.5)
        EnemyShapes.spin(scene, inner, center, -1.1)
        local posts: { Part } = {}
        for index = 1, 9 do
            local angle = index / 9 * 2 * math.pi
            local foot = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (act.reach - 0.3)
            posts[index] = EffectKit.addPart(scene, Vector3.new(0.14, 0.1, 0.14), CFrame.new(foot), scene.main, 0.35)
        end
        return function(part)
            area.show(part)
            for _, post in posts do
                local tall = 0.1 + 4 * part * part
                post.Size = Vector3.new(0.14, tall, 0.14)
                post.CFrame = CFrame.new(post.Position.X, center.Y + tall / 2, post.Position.Z)
            end
        end, function()
            area.strike()
            for _, group in { star, inner, posts } do
                EffectKit.fadeAll(group, 0.25)
            end
            EnemyShapes.pillar(scene, center, 1.8, 18, 0.45)
            EnemyShapes.shock(scene, center, act.reach, 0.3, 0.8)
            for index = 1, if scene.reduced then 8 else 18 do
                local share = math.sqrt(index / 18)
                local angle = index * 2.39996
                local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
                EffectKit.spike(scene, center + out * act.reach * share * 0.9, 2 + 2.6 * (1 - share) + math.random(), out, 0.45)
            end
            EffectKit.burst(scene, center + Vector3.yAxis, { texture = GLINT, count = 40, size = 0.9, speed = 26, life = 0.8, rise = 6 })
            quake(center, act.reach * 2, 0.7)
        end
    end,
    -- A blade hangs over the sign, and falls.
    HollowSentinel = function(act)
        local scene, center = act.scene, act.frame.Position
        local area = EnemyShapes.circle(scene, center, act.reach)
        local star = EnemyShapes.star(scene, center, act.reach - 0.5, 8, 2, 0.18, 0.3)
        local inner = EnemyShapes.star(scene, center, act.reach * 0.5, 4, 1, 0.18, 0.2)
        EnemyShapes.spin(scene, star, center, -0.4)
        EnemyShapes.spin(scene, inner, center, 0.9)
        local put, dissolve = EnemyShapes.blade(scene, 9)
        local facing = CFrame.new(center) * CFrame.Angles(0, math.random() * math.pi, 0)
        return function(part)
            area.show(part)
            local drop = MotionMath.smooth((part - 0.9) / 0.1) ^ 2
            local wait = 7.5 + 1.2 * math.min(part / 0.9, 1)
            local turn = if scene.reduced then 0 else (1 - drop) * part * 2.4
            put(facing * CFrame.Angles(0, turn, 0) * CFrame.new(0, wait * (1 - drop) - 1 * drop, 0), 1 - MotionMath.smooth((part - 0.12) / 0.3))
        end, function()
            area.strike()
            EffectKit.fadeAll(star, 0.3)
            EffectKit.fadeAll(inner, 0.3)
            put(facing * CFrame.new(0, -1, 0), 0)
            EffectKit.after(scene, 0.35, dissolve)
            EnemyShapes.pillar(scene, center, 1.6, 26, 0.4)
            EnemyShapes.shock(scene, center, act.reach, 0.36, 1.2)
            local cracks, open = EnemyShapes.cracks(scene, center, act.reach * 0.9, 9)
            open(2)
            for _, crack in cracks do
                EffectKit.fade(crack, 0.8)
            end
            EnemyShapes.rubble(scene, center, 14, act.reach * 0.4, 20)
            dust(scene, center, 22, 3.6, 26)
            EffectKit.flash(scene, center + Vector3.yAxis * 3, 30, 4, 0.4)
            quake(center, act.reach * 2.2, 1)
        end
    end,
}

type Watch = { warnedAt: number?, act: Act?, kneeling: EffectKit.Scene?, puffAt: number, entered: number, auras: { [string]: AuraLook.Aura }, ordered: Act? }
type Shot = { scene: EffectKit.Scene, origin: CFrame, startedAt: number, speed: number, parts: { Part } }

local watched: { [Model]: Watch } = {}
local rings: { [BasePart]: Act } = {}
local shots: { [BasePart]: Shot } = {}
local started = false
-- For the small things that belong to no attack, like dust under a heavy foot.
local ground: EffectKit.Scene? = nil

local function getGround(): EffectKit.Scene
    local current = ground
    if current then
        current.reduced = GuiService.ReducedMotionEnabled
        return current
    end
    local created = EffectKit.open("ASCENDEnemyGround", Color3.new(1, 1, 1), Color3.new(1, 1, 1))
    EffectKit.animate(created)
    ground = created
    return created
end

local function open(name: string, main: Color3, core: any): EffectKit.Scene
    local scene = EffectKit.open(name, if typeof(core) == "Color3" then core else main, main)
    EffectKit.animate(scene)
    return scene
end

local kit = {
    shapes = EnemyShapes, effects = EffectKit, charge = charge, dust = dust, quake = quake, ahead = ahead, streak = streak, pull = GravityPull.pull,
}
local depthsAttacks, depthsRings, plain = DepthsTells.make(kit)
local realmAttacks, realmRings, SCARS, tools = RealmTells.make(kit)
local bossAttacks, bossRings = BossTells.make(kit, tools)
for _, attacks in { depthsAttacks, realmAttacks, bossAttacks } do
    for name, draw in attacks do
        ATTACKS[name] = draw :: any
    end
end
for _, drawings in { depthsRings, realmRings, bossRings } do
    for name, draw in drawings do
        RINGS[name] = draw :: any
    end
end

local function begin(act: Act, draw: Drawing): Act
    act.show, act.strike = draw(act)
    return act
end

local function strike(act: Act)
    if act.struck then
        return
    end
    act.struck = true
    act.show(1)
    act.strike()
    task.delay(LEAVES, function()
        EffectKit.close(act.scene)
    end)
end

local function cancel(act: Act)
    if not act.struck then
        act.struck = true
        EffectKit.close(act.scene)
    end
end

local function number(instance: Instance, name: string, otherwise: number): number
    return tonumber(instance:GetAttribute(name)) or otherwise
end

-- A new attack of an enemy, if there is one.
local function newAct(model: Model, warnedAt: number): Act?
    local name, frame = model:GetAttribute("Tell"), model:GetAttribute("TellFrame")
    local draw = if type(name) == "string" then ATTACKS[name] or (if name ~= "" then plain :: any else nil) else nil
    local color = model:GetAttribute("TellColor")
    if not draw or typeof(frame) ~= "CFrame" or typeof(color) ~= "Color3" then
        return nil
    end
    return begin({
        scene = open("ASCENDEnemyAttack", color, model:GetAttribute("TellCore")),
        model = model, name = name :: string, frame = frame, seconds = math.max(number(model, "TellSeconds", 0.8), 0.05),
        from = number(model, "TellFrom", 0), reach = number(model, "TellReach", 0),
        degrees = number(model, "TellDegrees", 0), width = number(model, "TellWidth", 0), turn = number(model, "TellTurn", 0),
        grows = number(model, "TellGrows", 0),
        startedAt = warnedAt, struck = false, show = nothing, strike = nothing,
    }, draw)
end

-- The two moments of an entrance: the chest catches fire, and the weapon goes up.
local function enter(watch: Watch, root: BasePart, entrance: any, age: number)
    local moment = if age >= entrance.lifts then 2 elseif age >= entrance.lights then 1 else 0
    if moment <= watch.entered then
        return
    end
    watch.entered = moment
    local scene = getGround()
    local floor = root.Position - Vector3.yAxis * number(root.Parent :: Instance, "BodyHeight", 4.8)
    if moment == 1 then
        EffectKit.flash(scene, root.Position + root.CFrame.LookVector * 2, 22, 3, 0.9)
        EffectKit.burst(scene, root.Position + root.CFrame.LookVector * 1.4, {
            texture = SPARKS, count = 26, size = 0.5, speed = 7, life = 0.8, rise = 3,
        })
    else
        EffectKit.burst(scene, floor, {
            texture = SMOKE, count = 24, size = 3, speed = 11, life = 1, rise = 1, colors = DUST, glow = 0.1,
        })
        EnemyShapes.rubble(scene, floor, 9, 3, 13)
        quake(floor, 70, 0.4)
    end
end

local function watchEnemy(model: Model, now: number)
    local watch = watched[model]
    if not watch then
        local created: Watch = { warnedAt = nil, act = nil, kneeling = nil, puffAt = 0, entered = 0, auras = {} }
        watch = created
        watched[model] = created
    end
    local root = model.PrimaryPart
    local isDead = root == nil or root.Anchored
    local pose = tostring(model:GetAttribute("Pose") or "Idle")
    local warnedAt = tonumber(model:GetAttribute("TellAt"))
    if warnedAt and warnedAt ~= watch.warnedAt then
        watch.warnedAt = warnedAt
        if watch.act then
            cancel(watch.act)
        end
        watch.act = if isDead then nil else newAct(model, warnedAt)
        local order = if watch.act then RealmTells.ORDERS[watch.act.name] else nil
        if watch.act and order then
            DecreePrompt.show(order, watch.act.seconds, warnedAt + watch.act.seconds, function()
                return Workspace:GetServerTimeNow()
            end)
            watch.ordered = watch.act
        end
    end
    local act = watch.act
    if act and act.struck and (act.grows or 0) > 0 and (isDead or string.find(pose, "Break$")) then
        -- A new phase, or the end of the enemy, ends what was still going on over the floor.
        act.grows = 0
        EffectKit.close(act.scene)
    end
    if act and not act.struck then
        local age = now - act.startedAt
        if isDead or pose == "Stagger" or pose == "SentinelKneel" or pose == "MirrorStuck" or string.find(pose, "Break$") then
            cancel(act)
            -- Nobody has to obey somebody who was interrupted.
            if watch.ordered == act then
                DecreePrompt.hide()
            end
        elseif act.name == "WardenGuard" then
            -- It lasts as long as the server holds the pose.
            if pose ~= "WardenGuard" then
                strike(act)
            end
        elseif age >= act.seconds then
            strike(act)
        else
            act.show(TellTiming.fill(age, act.seconds))
        end
    end

    AuraLook.watch(model, watch.auras, isDead)

    local entrance = EnemyClips.ENTRANCES[pose]
    local entering = if entrance and not isDead then now - number(model, "SpawnedAt", now) else 0
    if root and entrance and entering > 0 then
        enter(watch, root, entrance, entering)
    end

    local isSealed = pose == "SentinelKneel" or pose == "ForgeBreak" or pose == "MirrorBreak" or pose == "RiftBreak" or pose == "CrownBreak" or (entrance ~= nil and entering >= entrance.lights)
    if (isSealed and not isDead) ~= (watch.kneeling ~= nil) then
        local color = model:GetAttribute("TellColor")
        if watch.kneeling then
            EffectKit.close(watch.kneeling)
            watch.kneeling = nil
        elseif root and typeof(color) == "Color3" then
            -- Nothing gets through: signs turn around it.
            local scene = open("ASCENDEnemyAttack", color, model:GetAttribute("TellCore"))
            for level = 0, 2 do
                local middle = root.Position + Vector3.yAxis * (level * 2 - 3.6)
                local sign = EnemyShapes.star(scene, middle, 3.8 - level * 0.5, 6, 1, 0.22, 0.15)
                EnemyShapes.spin(scene, sign, middle, if level % 2 == 0 then 1.4 else -1.4)
            end
            watch.kneeling = scene
        end
    end

    -- Ash falls from a Cantor wherever it floats.
    if root and not isDead and model.Name == "AshCantor" and now >= watch.puffAt then
        watch.puffAt = now + 0.16
        local scene = getGround()
        EffectKit.burst(scene, root.Position - Vector3.yAxis * 2.6, {
            texture = SMOKE, count = 2, size = 1.5, speed = 1.5, life = 1, rise = -1, colors = DUST, glow = 0.1,
        })
    end
end

local function watchRing(face: BasePart, now: number)
    local act = rings[face]
    if not act then
        local radius = face.Size.Y / 2
        act = begin({
            scene = open("ASCENDEnemyAttack", face.Color, face:GetAttribute("Core")),
            model = nil, name = tostring(face:GetAttribute("Style")), frame = CFrame.new(face.Position),
            seconds = math.max(number(face, "Seconds", 1), 0.05), from = 0, reach = radius, degrees = 360, width = 0,
            startedAt = number(face, "StartedAt", now), struck = false, show = nothing, strike = nothing,
            pulls = if face:GetAttribute("PullSpeed") then { radius = number(face, "PullRadius", 0), speed = number(face, "PullSpeed", 0) } else nil,
        }, (if face.Name == "TellScar" then SCARS :: any else RINGS)[tostring(face:GetAttribute("Move"))]
            or (if face.Name == "TellScar" then SCARS :: any else RINGS)[tostring(face:GetAttribute("Style"))] or RINGS.WardenSlam)
        rings[face] = act
    end
    if not act.struck then
        -- Some rings go where the player goes. The server moves them in steps, this makes a line of it.
        if (face.Position - act.frame.Position).Magnitude > 0.02 then
            act.frame = CFrame.new(act.frame.Position:Lerp(face.Position, FOLLOWS))
        end
        local part = TellTiming.fill(now - act.startedAt, act.seconds)
        if part >= 1 then
            strike(act)
        else
            act.show(part)
        end
    end
end

-- A burning ball with a dark tail, and sparks that wind around it.
local function newShot(ball: BasePart, now: number): Shot
    local scene = open("ASCENDEnemyAttack", ball.Color, ball:GetAttribute("Core"))
    local size = ball.Size.X
    local core = EffectKit.addPart(scene, Vector3.one * size * 0.75, ball.CFrame, scene.core, 0)
    local shell = EffectKit.addPart(scene, Vector3.one * size * 1.35, ball.CFrame, scene.main, 0.55)
    core.Shape, shell.Shape = Enum.PartType.Ball, Enum.PartType.Ball
    local parts = { core, shell }
    for _ = 1, if scene.reduced then 0 else 3 do
        local mote = EffectKit.addPart(scene, Vector3.one * 0.26, ball.CFrame, scene.core, 0)
        local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
        top.Position, bottom.Position = Vector3.yAxis * 0.13, Vector3.yAxis * -0.13
        top.Parent, bottom.Parent = mote, mote
        local trail = Instance.new("Trail")
        trail.Attachment0, trail.Attachment1 = top, bottom
        trail.Color = ColorSequence.new(scene.main)
        trail.Transparency = NumberSequence.new(0.1, 1)
        trail.WidthScale = NumberSequence.new(1, 0)
        trail.Lifetime = 0.32
        trail.LightEmission = 0.8
        trail.FaceCamera = true
        trail.Parent = mote
        table.insert(parts, mote)
    end
    local light = Instance.new("PointLight")
    light.Color = scene.main
    light.Range = 14
    light.Brightness = 2
    light.Enabled = not scene.reduced
    light.Parent = core
    EffectKit.stream(scene, core, 3, 55, { texture = SMOKE, count = 0, size = 1.8, speed = 1.5, life = 0.5, glow = 0.1 })
    EffectKit.stream(scene, core, 3, 30, { texture = SPARKS, count = 0, size = 0.5, speed = 4, life = 0.4 })
    return {
        scene = scene, origin = ball.CFrame, startedAt = number(ball, "StartedAt", now), speed = number(ball, "Speed", 0), parts = parts,
    }
end

local function moveShot(shot: Shot, now: number)
    local age = math.max(now - shot.startedAt, 0)
    local place = shot.origin * CFrame.new(0, 0, -shot.speed * age)
    for index, part in shot.parts do
        if index <= 2 then
            part.CFrame = place
        else
            local angle = age * 13 + index * 2 * math.pi / 3
            part.CFrame = place * CFrame.new(math.cos(angle) * 1.15, math.sin(angle) * 1.15, 0.3)
        end
    end
end

local function endShot(shot: Shot)
    local scene, place = shot.scene, shot.parts[1].Position
    for _, part in shot.parts do
        part:Destroy()
    end
    local shell = EffectKit.addPart(scene, Vector3.one, CFrame.new(place), scene.main, 0.3)
    shell.Shape = Enum.PartType.Ball
    EffectKit.tween(shell, 0.22, { Size = Vector3.one * 5 })
    EffectKit.fade(shell, 0.22)
    EffectKit.burst(scene, place, { texture = SPARKS, count = 30, size = 0.6, speed = 26, life = 0.45 })
    EffectKit.burst(scene, place, { texture = SMOKE, count = 14, size = 2.4, speed = 8, life = 0.6, glow = 0.1 })
    EffectKit.flash(scene, place, 14, 3, 0.25)
    task.delay(LEAVES, function()
        EffectKit.close(scene)
    end)
end

-- Without a living enemy the fight is over. What the server takes away then did not go off.
local function isFighting(folder: Instance?): boolean
    if not folder then
        return false
    end
    for _, child in folder:GetChildren() do
        local root = if child:IsA("Model") then child.PrimaryPart else nil
        if root and not root.Anchored then
            return true
        end
    end
    return false
end

local function step()
    local folder = Workspace:FindFirstChild("Enemies")
    local now = Workspace:GetServerTimeNow()
    for model, watch in watched do
        if model.Parent ~= folder then
            if watch.act then
                cancel(watch.act)
            end
            if watch.kneeling then
                EffectKit.close(watch.kneeling)
            end
            if watch.ordered and not watch.ordered.struck then
                DecreePrompt.hide()
            end
            AuraLook.drop(watch.auras)
            watched[model] = nil
        end
    end
    for face, act in rings do
        if face.Parent ~= folder then
            rings[face] = nil
            if now - act.startedAt >= act.seconds - EARLY and isFighting(folder) then
                strike(act)
            else
                cancel(act)
            end
        end
    end
    for ball, shot in shots do
        if ball.Parent ~= folder then
            shots[ball] = nil
            if isFighting(folder) then
                endShot(shot)
            else
                EffectKit.close(shot.scene)
            end
        end
    end
    if not folder then
        return
    end
    for _, child in folder:GetChildren() do
        if child:IsA("Model") then
            watchEnemy(child, now)
        elseif child:IsA("BasePart") and HIDDEN[child.Name] then
            child.LocalTransparencyModifier = 1
            if child.Name == "TellRing" or child.Name == "TellScar" then
                watchRing(child, now)
            elseif child.Name == "TellBolt" then
                local shot = shots[child] or newShot(child, now)
                shots[child] = shot
                moveShot(shot, now)
            end
        end
    end
end

-- A heavy foot came down at `position`.
local function footfall(_model: Model, position: Vector3)
    dust(getGround(), position, 5, 1.7, 7)
end

local function start()
    if not started then
        started = true
        RunService.PreRender:Connect(step)
    end
end

return table.freeze({ start = start, footfall = footfall })
