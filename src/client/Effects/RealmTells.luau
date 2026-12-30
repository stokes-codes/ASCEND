--!strict
-- What the attacks of the enemies of Floors 51 to 100 look like: cut stone and open floors below, orders and old steel
-- above. DepthsTells explains the drawings and hands over the tools. `scars` are for what stays on the floor.
type Drawing = (act: any) -> ((part: number) -> (), () -> ())
type Drawings = { [string]: Drawing }

-- What the player has to do before the warning ends. DecreePrompt puts it on the screen.
local ORDERS: { [string]: string } = { DecreeStill = "Still", RegentEdict = "Still", RegentPursuit = "Move" }

local function nothing() end

-- The last table has the tools that BossTells draws with too.
local function make(kit: any): (Drawings, Drawings, Drawings, { [string]: any })
    local shapes, effects = kit.shapes, kit.effects

    local function sparks(scene: any, at: Vector3, count: number, speed: number, direction: Vector3?, spread: number?)
        effects.burst(scene, at, {
            texture = effects.GLINT, count = count, size = 0.55, speed = speed, life = 0.7, rise = -18, spread = spread or 70,
            direction = direction or Vector3.yAxis,
        })
    end
    local function around(center: Vector3, degrees: number): Vector3
        return CFrame.Angles(0, math.rad(degrees), 0).LookVector
    end

    -- For what lies elsewhere: only the weapon shows that something is coming.
    local function lights(...: string): Drawing
        local names = { ... }
        return function(act)
            for _, name in names do
                kit.charge(act, name, 55, 0.8, effects.GLINT)
            end
            return nothing, nothing
        end
    end
    -- One swing through a fan. `from` is the side it starts on, 1 for left. A second edge follows closer in.
    local function cut(hand: string, from: number, tilt: number, height: number, thick: number, seconds: number): Drawing
        return function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, hand, 60, 0.8, effects.GLINT)
            return area.show, function()
                area.strike()
                for edge = 0, 1 do
                    effects.after(scene, 0.04 * edge, function()
                        shapes.slash(scene, act.frame, {
                            radius = act.reach - 1.8 * edge, thickness = thick / (1 + edge * 1.6), from = half * from, to = -half * from,
                            height = height + 0.7 * edge, tilt = tilt, seconds = seconds, linger = 0.3,
                        })
                    end)
                end
                sparks(scene, kit.ahead(act, act.reach * 0.75, 1), 18, 18, act.frame.RightVector * from, 50)
                kit.quake(act.frame.Position, act.reach + 8, 0.35 * thick)
            end
        end
    end
    -- From above, straight down the middle, into the stone.
    local function chop(hand: string, heavy: number): Drawing
        return function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, hand, 60, 1, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 1.4 + heavy, from = 100, to = -6, height = 1, tilt = 90, seconds = 0.08, linger = 0.3,
                })
                local at = kit.ahead(act, act.reach * 0.7, 0)
                shapes.shock(scene, at, act.reach * 0.4, 0.26, 0.5 + heavy * 0.3)
                shapes.rubble(scene, at, 4 + 3 * heavy, 2, 14)
                sparks(scene, at + Vector3.yAxis * 0.5, 24, 20)
                kit.quake(at, 20, 0.5 + 0.2 * heavy)
            end
        end
    end
    -- A point of light that goes all the way.
    local function pierce(hand: string, width: number): Drawing
        return function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, hand, 75, 0.8, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.beam(scene, kit.ahead(act, 2, 3), kit.ahead(act, act.reach, 1.6), width, 0.32)
                shapes.beam(scene, kit.ahead(act, 2, 3), kit.ahead(act, act.reach, 1.6), width * 0.3, 0.5)
                sparks(scene, kit.ahead(act, act.reach - 1, 1.6), 22, 18, act.frame.LookVector)
                kit.quake(act.frame.Position, 16, 0.4)
            end
        end
    end
    -- The enemy itself is the blow. It leaves its likeness behind on the way.
    local function rush(hand: string, seconds: number, copies: number, heavy: number): Drawing
        return function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, hand, 60, 0.8, effects.GLINT)
            return area.show, function()
                area.strike()
                kit.streak(act, seconds, copies)
                shapes.beam(scene, kit.ahead(act, 1, 2.2), kit.ahead(act, act.reach, 2.2), 0.4, 0.35)
                effects.after(scene, seconds, function()
                    local landing = kit.ahead(act, act.reach, 0)
                    shapes.shock(scene, landing, 3 + heavy, 0.26, 0.4 + 0.3 * heavy)
                    sparks(scene, landing + Vector3.yAxis * 1.5, 20, 16, act.frame.LookVector)
                    if heavy > 0 then
                        shapes.rubble(scene, landing, 3 + 2 * heavy, 2, 13)
                        kit.quake(landing, 18, 0.35 * heavy)
                    end
                end)
            end
        end
    end
    -- Four lines at once, one of them through you.
    local function cross(act: any)
        local scene = act.scene
        local lanes: { any } = {}
        for arm = 0, 3 do
            local frame = act.frame * CFrame.Angles(0, math.rad((act.turn or 0) + 90 * arm), 0)
            table.insert(lanes, { area = shapes.lane(scene, frame, 0, act.reach, act.width), frame = frame })
        end
        kit.charge(act, "WeaponGlow", 80, 1, effects.GLINT)
        return function(part: number)
            for _, lane in lanes do
                lane.area.show(part)
            end
        end, function()
            for _, lane in lanes do
                lane.area.strike()
                for step = 1, 4 do
                    effects.after(scene, 0.025 * step, function()
                        local at = (lane.frame * CFrame.new(0, 0, -act.reach * step / 4)).Position
                        shapes.beam(scene, at, at + Vector3.yAxis * (9 - step), 0.7, 0.32)
                        sparks(scene, at + Vector3.yAxis * 0.4, 8, 18)
                    end)
                end
                shapes.beam(scene, lane.frame.Position + Vector3.yAxis * 0.4, (lane.frame * CFrame.new(0, 0.4, -act.reach)).Position, 0.9, 0.4)
            end
            kit.quake(act.frame.Position, act.reach * 1.6, 0.7)
        end
    end
    -- The floor between two circles. The middle stays dark: that is the place to be.
    local function halo(...: string): Drawing
        local names = { ... }
        return function(act)
            local scene, center = act.scene, act.frame.Position
            for _, name in names do
                kit.charge(act, name, 55, 0.9, effects.GLINT)
            end
            local plates: { any }, count = {}, 24
            local middle, deep = (act.from + act.reach) / 2, act.reach - act.from
            for index = 1, count do
                local frame = CFrame.new(center) * CFrame.Angles(0, index / count * 2 * math.pi, 0) * CFrame.new(0, 0.05, -middle)
                local plate = effects.addPart(scene, Vector3.new(2 * math.pi * middle / count * 0.9, 0.05, deep), frame, scene.main, 0.93)
                table.insert(plates, plate)
            end
            shapes.ring(scene, center, act.reach, 0.26, 0.1, scene.core, 0.1)
            local inner = shapes.ring(scene, center, act.from, 0.34, 0.12, scene.core, 0)
            local front = shapes.ring(scene, center, act.from, 0.3, 0.13, scene.main, 0.2)
            return function(part: number)
                shapes.sizeRing(front, center, act.from + deep * part, 0.13)
                for _, plate in plates do
                    plate.Transparency = 0.93 - 0.2 * part
                end
            end, function()
                for _, plate in plates do
                    plate.Transparency = 0.45
                end
                effects.fadeAll(plates, 0.3)
                effects.fadeAll(inner, 0.3)
                effects.fadeAll(front, 0.2)
                for part = 0, 5 do
                    effects.after(scene, 0.02 * part, function()
                        shapes.slash(scene, act.frame * CFrame.Angles(0, math.rad(-60 * part), 0), {
                            radius = act.reach, thickness = 2.4, from = 34, to = -34, height = 2.2, tilt = 0, seconds = 0.05, linger = 0.32,
                        })
                        sparks(scene, center + around(center, -60 * part) * middle + Vector3.yAxis * 2, 8, 20)
                    end)
                end
                shapes.shock(scene, center, act.reach, 0.32, 0.8)
                kit.quake(center, act.reach * 1.8, 0.7)
            end
        end
    end
    -- It is still there, and then only its light is. RealmTells.rings draws the place where it comes up.
    local function vanish(...: string): Drawing
        local names = { ... }
        return function(act)
            local scene, gone = act.scene, false
            for _, name in names do
                kit.charge(act, name, 70, 0.6, effects.GLINT)
            end
            -- A moment early, because the server moves it as the warning ends.
            local function leave()
                if not gone and act.model then
                    gone = true
                    shapes.ghost(scene, act.model, 0.6)
                    sparks(scene, act.frame.Position + Vector3.yAxis * 2.5, 30, 14, nil, 180)
                    shapes.pillar(scene, act.frame.Position, 1.6, 9, 0.35)
                end
            end
            return function(part: number)
                if part > 0.94 then
                    leave()
                end
            end, leave
        end
    end
    -- An order. The words are on the screen; here the one who gives it stands in a circle of signs, and it goes out over
    -- the whole room when the time is up.
    local function order(points: number, speed: number): Drawing
        return function(act)
            local scene, at = act.scene, act.frame.Position
            kit.charge(act, "WeaponGlow", 90, 0.9, effects.GLINT)
            local signs: { any } = {}
            for level = 0, 2 do
                local middle = at + Vector3.yAxis * (0.2 + 2.6 * level)
                local sign = shapes.star(scene, middle, 4 - level, points, 1, 0.18, 0.1)
                shapes.spin(scene, sign, middle, if level % 2 == 0 then speed else -speed)
                table.insert(signs, sign)
            end
            return nothing, function()
                for _, sign in signs do
                    effects.fadeAll(sign, 0.25)
                end
                for wave = 0, 2 do
                    effects.after(scene, 0.06 * wave, function()
                        shapes.shock(scene, at + Vector3.yAxis * 0.4 * wave, 30 - 6 * wave, 0.45, 0.6)
                    end)
                end
                effects.flash(scene, at + Vector3.yAxis * 5, 30, 4, 0.4)
                kit.quake(at, 40, 0.4)
            end
        end
    end
    -- It gives something to the others.
    local function blessing(...: string): Drawing
        local names = { ... }
        return function(act)
            local scene, at = act.scene, act.frame.Position
            for _, name in names do
                kit.charge(act, name, 60, 0.8, effects.GLINT)
            end
            local sign = shapes.star(scene, at, 4.5, 5, 2, 0.16, 0.25)
            shapes.spin(scene, sign, at, 1)
            return nothing, function()
                effects.fadeAll(sign, 0.3)
                shapes.pillar(scene, at, 1.4, 14, 0.5)
                shapes.shock(scene, at, 12, 0.45, 0.4)
            end
        end
    end

    local fins = { "WeaponGlow", "SecondGlow", "RightFinGlow", "LeftFinGlow" }
    local chopSeam, scoop = chop("WeaponGlow", 1), cut("WeaponGlow", 1, 10, 1, 2, 0.1)
    local attacks: Drawings = {
        SeamChop = function(act)
            local show, strike = chopSeam(act)
            return show, function()
                strike()
                shapes.beam(act.scene, kit.ahead(act, 2, 0.15), kit.ahead(act, act.reach + 1, 0.15), 0.6, 0.9)
            end
        end,
        -- The cut runs on through the floor, stone by stone.
        SeamRip = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.7, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = 9, thickness = 1.6, from = -10, to = 100, height = 1, tilt = 90, seconds = 0.08, linger = 0.26,
                })
                for step = 1, 6 do
                    effects.after(scene, 0.018 * step, function()
                        local at = kit.ahead(act, act.reach * step / 6, 0)
                        shapes.beam(scene, at, at + Vector3.yAxis * (5 - step * 0.4) + act.frame.RightVector * (step % 2 - 0.5), 0.6, 0.35)
                        shapes.rubble(scene, at, 2, 1, 12)
                        sparks(scene, at, 7, 16)
                    end)
                end
                kit.quake(kit.ahead(act, act.reach / 2, 0), 22, 0.5)
            end
        end,
        SeamDrag = cut("WeaponGlow", -1, 4, 1.4, 1.8, 0.12),

        PlumbBeam = pierce("WeaponGlow", 0.9),
        PlumbDrop = lights("LeftPlumbGlow", "RightPlumbGlow"),

        ShardBlink = vanish("WeaponGlow", "SecondGlow"),
        ShardReturn = cut("WeaponGlow", -1, 14, 2.2, 1, 0.07),
        ShardRush = rush("WeaponGlow", 0.26, 5, 0),

        KeystoneBash = rush("ShieldGlow", 0.26, 3, 2),
        KeystoneSlam = chop("WeaponGlow", 2),
        KeystoneFall = lights("ShieldGlow"),

        MortarSeal = blessing("WeaponGlow", "SecondGlow"),
        MortarCast = lights("WeaponGlow"),
        MortarSpill = lights("WeaponGlow", "SecondGlow"),

        TillerFracture = lights("WeaponGlow"),
        TillerScoop = function(act)
            local show, strike = scoop(act)
            return show, function()
                strike()
                shapes.rubble(act.scene, kit.ahead(act, act.reach * 0.6, 0), 9, 4, 12)
            end
        end,
        -- Five stones, each along its own line.
        TillerFling = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.8, effects.GLINT)
            return area.show, function()
                area.strike()
                for stone = -2, 2 do
                    local out = (act.frame * CFrame.Angles(0, math.rad(act.degrees * 0.21 * stone), 0)).LookVector
                    local from, to = act.frame.Position + out * 3 + Vector3.yAxis * 3, act.frame.Position + out * act.reach
                    shapes.beam(scene, from, to + Vector3.yAxis * 0.4, 0.5, 0.3)
                    effects.after(scene, 0.06, function()
                        shapes.rubble(scene, to, 3, 1, 12)
                        sparks(scene, to, 8, 14)
                    end)
                end
                kit.quake(act.frame.Position, 16, 0.3)
            end
        end,

        ArchonVerdict = cross,
        ArchonRevision = cross,
        ArchonRule = cut("WeaponGlow", 1, 0, 1.8, 2.4, 0.12),
        ArchonPlumb = lights("SecondGlow", "RightFinGlow", "LeftFinGlow"),

        OathCut = cut("WeaponGlow", -1, 8, 2.2, 1.6, 0.08),
        OathReversal = cut("WeaponGlow", 1, -16, 2.6, 1.6, 0.08),
        OathBreak = rush("WeaponGlow", 0.24, 4, 1),
        OathCharge = rush("WeaponGlow", 0.4, 6, 1),

        DecreeStill = order(4, 0.6),
        DecreeSigil = lights("WeaponGlow", "RightArchGlow", "LeftArchGlow"),
        DecreeArch = lights("RightArchGlow", "LeftArchGlow"),

        -- Two blades that close on you.
        ScoutScissor = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 50, 0.5, effects.GLINT)
            kit.charge(act, "SecondGlow", 50, 0.5, effects.GLINT)
            return area.show, function()
                area.strike()
                for side = -1, 1, 2 do
                    shapes.slash(scene, act.frame, {
                        radius = act.reach, thickness = 0.9, from = half * side, to = -4 * side, height = 2.2 + 0.4 * side, tilt = 10 * side,
                        seconds = 0.07, linger = 0.26,
                    })
                end
                sparks(scene, kit.ahead(act, act.reach * 0.8, 2.2), 20, 16)
            end
        end,
        ScoutVanish = vanish("WeaponGlow", "SecondGlow"),
        ScoutAmbush = chop("SecondGlow", 0),

        ThroneThrust = pierce("WeaponGlow", 1.2),
        ThroneWall = rush("ShieldGlow", 0.24, 3, 2),
        ThroneReap = cut("WeaponGlow", -1, 6, 1.8, 2, 0.11),

        BannerCadence = blessing("WeaponGlow", "SecondGlow"),
        BannerStake = lights("WeaponGlow", "SecondGlow"),
        BannerSweep = cut("WeaponGlow", 1, 4, 3.4, 1.2, 0.09),

        SeneschalOrbit = halo("WeaponGlow"),
        SeneschalSmoke = lights("WeaponGlow"),
        SeneschalCast = pierce("WeaponGlow", 1),

        RegentSentence = cut("WeaponGlow", -1, 12, 2, 2.8, 0.11),
        RegentAppeal = cut("WeaponGlow", 1, -34, 2.6, 2.4, 0.09),
        RegentEdict = order(6, 0.5),
        RegentPursuit = order(3, 4),
        RegentCrown = halo(table.unpack(fins)),
        RegentMarch = rush("WeaponGlow", 0.4, 6, 2),
    }

    -- A circle on the floor that goes off with `blow`.
    local function burstRing(points: number, skip: number, speed: number, blow: (scene: any, center: Vector3, reach: number) -> ()): Drawing
        return function(act)
            local scene, center = act.scene, act.frame.Position
            local area = shapes.circle(scene, center, act.reach)
            local sign = shapes.star(scene, center, act.reach * 0.7, points, skip, 0.14, 0.3)
            shapes.spin(scene, sign, center, speed)
            return area.show, function()
                area.strike()
                effects.fadeAll(sign, 0.3)
                shapes.shock(scene, center, act.reach, 0.3, 0.7)
                blow(scene, center, act.reach)
                kit.quake(center, act.reach * 2, 0.6)
            end
        end
    end
    -- A weight on a cord hangs over the circle and goes where it goes.
    local function plumb(act: any)
        local scene, reach = act.scene, act.reach
        local function place(): Vector3
            return act.frame.Position
        end
        local edge = shapes.ring(scene, place(), reach, 0.26, 0.1, scene.core, 0.1)
        local front = shapes.ring(scene, place(), 0.5, 0.3, 0.13, scene.main, 0.2)
        local tint = effects.disc(scene, place() + Vector3.yAxis * 0.05, reach, scene.main, 0.86)
        local cord = effects.strut(scene, place() + Vector3.yAxis * 26, place() + Vector3.yAxis * 12, 0.12, scene.core, 0.2)
        local weight = effects.addPart(scene, Vector3.new(1.7, 3, 1.7), CFrame.new(place() + Vector3.yAxis * 11), scene.main, 0.15)
        local flat = CFrame.Angles(0, 0, math.pi / 2)
        return function(part: number)
            local center = place()
            shapes.sizeRing(edge, center, reach, 0.1)
            shapes.sizeRing(front, center, math.max(reach * part, 0.3), 0.13)
            tint.CFrame = CFrame.new(center + Vector3.yAxis * 0.05) * flat
            cord.CFrame = CFrame.lookAt(center + Vector3.yAxis * 19, center + Vector3.yAxis * 12)
            weight.CFrame = CFrame.new(center + Vector3.yAxis * (11 - part)) * CFrame.Angles(0, part * 5, 0)
        end, function()
            local center = place()
            effects.tween(weight, 0.05, { CFrame = CFrame.new(center + Vector3.yAxis * 1.4) })
            effects.fade(weight, 0.5)
            effects.fade(cord, 0.2)
            effects.fade(tint, 0.25)
            effects.fadeAll(edge, 0.3)
            effects.fadeAll(front, 0.2)
            effects.after(scene, 0.04, function()
                shapes.shock(scene, center, reach, 0.28, 0.9)
                shapes.rubble(scene, center, 7, reach * 0.5, 16)
                sparks(scene, center + Vector3.yAxis * 0.5, 30, 22)
                kit.quake(center, reach * 2.4, 0.7)
            end)
        end
    end
    -- The place where somebody comes up out of nothing.
    local function mark(act: any)
        local scene, center = act.scene, act.frame.Position
        local sign = shapes.star(scene, center, act.reach, 4, 1, 0.2, 0.1)
        shapes.spin(scene, sign, center, 3)
        local front = shapes.ring(scene, center, act.reach, 0.2, 0.12, scene.core, 0.1)
        return function(part: number)
            shapes.sizeRing(front, center, math.max(act.reach * (1 - part), 0.3), 0.12)
        end, function()
            effects.fadeAll(sign, 0.3)
            effects.fadeAll(front, 0.1)
            shapes.pillar(scene, center, 1.6, 10, 0.4)
            sparks(scene, center + Vector3.yAxis * 2, 30, 18, nil, 180)
        end
    end
    local function stones(scene: any, center: Vector3, reach: number)
        shapes.rubble(scene, center, 9, reach * 0.6, 17)
        sparks(scene, center + Vector3.yAxis * 0.5, 30, 22)
    end
    local function rays(count: number, tall: number): (scene: any, center: Vector3, reach: number) -> ()
        return function(scene, center, reach)
            for ray = 1, count do
                local at = center + around(center, 360 / count * ray) * reach * 0.75
                shapes.beam(scene, at + Vector3.yAxis * tall, at, 0.5, 0.36)
            end
            sparks(scene, center + Vector3.yAxis, 26, 20)
        end
    end
    local rings: Drawings = {
        KeystoneFall = burstRing(4, 1, 0, stones),
        MortarSpill = burstRing(5, 1, 0.8, stones),
        DecreeArch = burstRing(6, 1, -0.6, rays(6, 9)),
        SeneschalSmoke = burstRing(8, 3, 0.7, function(scene, center, reach)
            kit.dust(scene, center, 26, 3.4, 12)
            sparks(scene, center + Vector3.yAxis, 24, 16, nil, 180)
        end),
        MortarBinder = burstRing(5, 2, 1.2, stones),
        RiftTiller = burstRing(3, 1, -0.4, stones),
        DecreeHerald = burstRing(8, 2, 0.6, rays(4, 14)),
        BannerSquire = burstRing(5, 2, -1, rays(1, 16)),
        PlumblineCaster = plumb, SurveyorArchon = plumb, ShardStrider = mark, CrownlessScout = mark,
    }

    -- The floor stays open: cracks with light under them, a hard edge, and embers for as long as it burns.
    local scars: Drawings = {
        RiftTiller = function(act)
            local scene, center = act.scene, act.frame.Position
            local lines, open = shapes.cracks(scene, center, act.reach, 11)
            open(1)
            local edge = shapes.ring(scene, center, act.reach, 0.24, 0.1, scene.core, 0.15)
            local glow = effects.disc(scene, center + Vector3.yAxis * 0.04, act.reach, scene.main, 0.8)
            local holder = effects.addPart(scene, Vector3.new(act.reach, 0.1, act.reach), CFrame.new(center), scene.main, 1)
            effects.stream(scene, holder, act.seconds, 26, { texture = effects.GLINT, count = 0, size = 0.5, speed = 5, life = 0.8, rise = 5 })
            return function(part: number)
                -- It closes from outside: the last part of its time warns that the floor is safe again soon.
                local left = math.min((1 - part) * 5, 1)
                glow.Transparency = 0.8 + 0.12 * (1 - left) + 0.05 * math.sin(part * act.seconds * 8)
            end, function()
                effects.fadeAll(lines, 0.4)
                effects.fadeAll(edge, 0.4)
                effects.fade(glow, 0.4)
            end
        end,
    }
    scars.Riftmason = scars.RiftTiller
    return attacks, rings, scars, { cut = cut, rush = rush, lights = lights, burstRing = burstRing, sparks = sparks }
end

return table.freeze({ make = make, ORDERS = table.freeze(ORDERS) })
