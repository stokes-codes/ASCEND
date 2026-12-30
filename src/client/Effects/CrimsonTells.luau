--!strict
-- What the attacks of the enemies of Floors 26 to 50 look like: mirrors, splinters and light that is bent. DepthsTells
-- explains the drawings and hands over the tools.
type Drawing = (act: any) -> ((part: number) -> (), () -> ())

local function nothing() end

local function make(kit: any): ({ [string]: Drawing }, { [string]: Drawing })
    local shapes, effects = kit.shapes, kit.effects

    -- Glass that breaks: glints fly up and fall.
    local function splinters(scene: any, at: Vector3, count: number, speed: number, direction: Vector3?, spread: number?)
        effects.burst(scene, at, {
            texture = effects.GLINT, count = count, size = 0.55, speed = speed, life = 0.8, rise = -22, spread = spread or 70,
            direction = direction or Vector3.yAxis,
        })
    end
    -- A dash along a needle of light. Its reflections stay behind for a moment.
    local function thrust(act: any, copies: number, seconds: number, width: number)
        local scene = act.scene
        local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
        kit.charge(act, "WeaponGlow", 60, 0.6, effects.GLINT)
        return area.show, function()
            area.strike()
            kit.streak(act, seconds, copies)
            shapes.beam(scene, kit.ahead(act, 1, 2.4), kit.ahead(act, act.reach, 2.4), width, 0.3)
            effects.after(scene, seconds, function()
                splinters(scene, kit.ahead(act, act.reach, 2.4), 22, 16, act.frame.LookVector)
            end)
        end
    end
    -- A lance that breaks the floor open where it stops.
    local function charge(act: any, seconds: number)
        local scene = act.scene
        local show, strike = thrust(act, 6, seconds, 0.6)
        return show, function()
            strike()
            for step = 1, 4 do
                effects.after(scene, seconds * step / 4, function()
                    local at = kit.ahead(act, act.reach * step / 4, 0.3)
                    splinters(scene, at + act.frame.RightVector * act.width * 0.4, 7, 13)
                    splinters(scene, at - act.frame.RightVector * act.width * 0.4, 7, 13)
                end)
            end
            effects.after(scene, seconds, function()
                local landing = kit.ahead(act, act.reach, 0)
                shapes.shock(scene, landing, 4, 0.28, 0.5)
                kit.quake(landing, 16, 0.5)
            end)
        end
    end

    local attacks: { [string]: Drawing } = {
        DuelistLunge = function(act)
            return thrust(act, 4, 0.18, 0.32)
        end,
        -- One cut and its reflection.
        DuelistFlick = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.5, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 1, from = half, to = -half, height = 2.6, tilt = 12, seconds = 0.08, linger = 0.24,
                })
                effects.after(scene, 0.05, function()
                    shapes.slash(scene, act.frame, {
                        radius = act.reach - 1.4, thickness = 0.5, from = half, to = -half, height = 1.4, tilt = -12, seconds = 0.08, linger = 0.2,
                    })
                end)
            end
        end,
        -- No danger until somebody hits it: the signs of something that cannot be cut turn around it.
        DuelistGuard = function(act)
            local scene, at = act.scene, act.frame.Position
            kit.charge(act, "WeaponGlow", 90, 0.8, effects.GLINT)
            for level = 0, 1 do
                local middle = at + Vector3.yAxis * (1.6 + 2.2 * level)
                local sign = shapes.star(scene, middle, 2.6 - 0.4 * level, 4, 1, 0.16, 0.1)
                shapes.spin(scene, sign, middle, if level == 0 then 2 else -2)
            end
            effects.flash(scene, act.frame.Position + act.frame.LookVector * 2 + Vector3.yAxis * 4, 14, 2, 0.35)
            return nothing, nothing
        end,
        DuelistRiposte = function(act)
            local scene = act.scene
            local show, strike = thrust(act, 5, 0.2, 0.7)
            effects.flash(scene, kit.ahead(act, 2, 4), 20, 4, 0.3)
            splinters(scene, kit.ahead(act, 2, 4), 26, 18, act.frame.LookVector)
            return show, function()
                strike()
                shapes.shock(scene, kit.ahead(act, 1, 0), 4, 0.24, 0.5)
                kit.quake(act.frame.Position, 16, 0.5)
            end
        end,

        LancerCharge = function(act)
            return charge(act, 0.45)
        end,
        LancerReturn = function(act)
            return charge(act, 0.4)
        end,
        -- One ray goes into the point of the lance and three come out.
        LancerPierce = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.6, effects.GLINT)
            return area.show, function()
                area.strike()
                local point = kit.ahead(act, 5, 2.6)
                shapes.beam(scene, kit.ahead(act, 1, 2.8), point, 0.6, 0.3)
                for ray = -1, 1 do
                    local out = (act.frame * CFrame.Angles(0, math.rad(act.degrees * 0.42 * ray), 0)).LookVector
                    shapes.beam(scene, point, act.frame.Position + out * act.reach + Vector3.yAxis * 1.2, 0.3, 0.34)
                end
                splinters(scene, kit.ahead(act, act.reach - 1, 1.2), 18, 14, act.frame.LookVector)
            end
        end,
        -- The halo fills with light. What hits is the ring on the floor.
        LancerHalo = function(act)
            kit.charge(act, "SecondGlow", 80, 0.8, effects.GLINT)
            return nothing, nothing
        end,

        VeilPass = function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, "WeaponGlow", 45, 0.5, effects.GLINT)
            kit.charge(act, "SecondGlow", 45, 0.5, effects.GLINT)
            return area.show, function()
                area.strike()
                kit.streak(act, 0.24, 6)
                for side = -1, 1, 2 do
                    local aside = act.frame.RightVector * side * 1.1
                    shapes.beam(scene, kit.ahead(act, 0, 1.6) + aside, kit.ahead(act, act.reach, 1.6) + aside, 0.22, 0.4)
                end
            end
        end,
        -- One stab from above, straight down the middle.
        VeilBackstab = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 70, 0.6, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 1.5, from = 86, to = -10, height = 0.8, tilt = 76, seconds = 0.07, linger = 0.28,
                })
                splinters(scene, kit.ahead(act, act.reach * 0.7, 1), 16, 12, act.frame.LookVector)
            end
        end,
        -- Two cuts that cross.
        VeilCross = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 50, 0.5, effects.GLINT)
            kit.charge(act, "SecondGlow", 50, 0.5, effects.GLINT)
            return area.show, function()
                area.strike()
                for side = -1, 1, 2 do
                    shapes.slash(scene, act.frame, {
                        radius = act.reach, thickness = 1.1, from = half * side, to = -half * 0.5 * side, height = 2, tilt = 28 * side,
                        seconds = 0.08, linger = 0.26,
                    })
                end
            end
        end,

        -- The floor under the maul breaks like a window.
        PaneCrush = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 55, 1.1, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 2.6, from = 100, to = -6, height = 1, tilt = 90, seconds = 0.09, linger = 0.3,
                })
                local at = kit.ahead(act, act.reach * 0.7, 0)
                local lines, open = shapes.cracks(scene, at, act.reach * 0.4, 8)
                open(1)
                effects.fadeAll(lines, 0.9)
                shapes.shock(scene, at, act.reach * 0.45, 0.28, 0.9)
                shapes.rubble(scene, at, 8, 2, 17)
                splinters(scene, at + Vector3.yAxis * 0.5, 36, 24)
                kit.quake(at, 24, 0.9)
            end
        end,
        -- Seven splinters, each along its own line, to the very edge.
        PaneShards = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 80, 0.9, effects.GLINT)
            return area.show, function()
                area.strike()
                for shard = -3, 3 do
                    effects.after(scene, 0.012 * (shard + 3), function()
                        local out = (act.frame * CFrame.Angles(0, math.rad(act.degrees * 0.15 * shard), 0)).LookVector
                        local from, to = act.frame.Position + out * 5, act.frame.Position + out * act.reach
                        shapes.beam(scene, from + Vector3.yAxis * 0.8, to + Vector3.yAxis * (1.4 + shard % 2), 0.45, 0.32)
                        splinters(scene, from + Vector3.yAxis, 9, 46, out, 8)
                    end)
                end
                kit.quake(act.frame.Position, 18, 0.5)
            end
        end,
        PaneSpin = function(act)
            kit.charge(act, "WeaponGlow", 70, 1.2, effects.GLINT)
            return nothing, nothing
        end,
        -- The pane it pulls out of the rack shines before it flies.
        PaneThrow = function(act)
            kit.charge(act, "Rack", 60, 0.9, effects.GLINT)
            return nothing, nothing
        end,

        AegisBash = function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, "ShieldGlow", 55, 0.9, effects.GLINT)
            return area.show, function()
                area.strike()
                kit.streak(act, 0.22, 3)
                effects.after(scene, 0.2, function()
                    local landing = kit.ahead(act, act.reach, 0)
                    shapes.shock(scene, landing, 4.5, 0.26, 0.8)
                    splinters(scene, landing + Vector3.yAxis * 2.5, 24, 18, act.frame.LookVector)
                    kit.quake(landing, 16, 0.6)
                end)
            end
        end,
        -- White light gathers in the baton. A thin line shows where the ray will go.
        AegisBeam = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            local prism = kit.ahead(act, 3, 0)
            shapes.spin(scene, shapes.star(scene, prism, 1.8, 3, 1, 0.16, 0.1), prism, 3)
            kit.charge(act, "WeaponGlow", 90, 0.9, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.beam(scene, kit.ahead(act, 2, 3.4), kit.ahead(act, act.reach, 1.4), 1.1, 0.34)
                shapes.beam(scene, kit.ahead(act, 2, 3.4), kit.ahead(act, act.reach, 1.4), 0.3, 0.5)
                splinters(scene, kit.ahead(act, act.reach, 1.4), 26, 20, -act.frame.LookVector)
                effects.flash(scene, kit.ahead(act, 3, 3.4), 18, 3, 0.3)
            end
        end,
        -- What went in as one ray comes out as nine, one after the other.
        AegisSplit = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 90, 0.7, effects.GLINT)
            return area.show, function()
                area.strike()
                for ray = -4, 4 do
                    effects.after(scene, 0.014 * (4 - ray), function()
                        local out = (act.frame * CFrame.Angles(0, math.rad(act.degrees * 0.12 * ray), 0)).LookVector
                        shapes.beam(scene, act.frame.Position + out * 1.5 + Vector3.yAxis * 3, act.frame.Position + out * act.reach + Vector3.yAxis * 0.5, 0.36, 0.3)
                    end)
                end
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 0.5, from = act.degrees / 2, to = -act.degrees / 2, height = 0.6, tilt = 0,
                    seconds = 0.12, linger = 0.3,
                })
            end
        end,
        AegisDome = function(act)
            kit.charge(act, "ShieldGlow", 80, 1.2, effects.GLINT)
            return nothing, nothing
        end,

        -- One tine sings, the other one answers. What hits is the ring.
        EchoNote = function(act)
            kit.charge(act, "WeaponGlow", 70, 0.7, effects.GLINT)
            return nothing, nothing
        end,
        EchoAnswer = function(act)
            kit.charge(act, "SecondGlow", 70, 0.7, effects.GLINT)
            return nothing, nothing
        end,
        EchoPulse = function(act)
            kit.charge(act, "WeaponGlow", 50, 0.7, effects.GLINT)
            kit.charge(act, "SecondGlow", 50, 0.7, effects.GLINT)
            return nothing, nothing
        end,
        EchoReturn = function(act)
            kit.charge(act, "WeaponGlow", 50, 0.7, effects.GLINT)
            kit.charge(act, "SecondGlow", 50, 0.7, effects.GLINT)
            return nothing, nothing
        end,

        -- A long cut low over the floor, with a second one in the glass behind it.
        TribuneSweep = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 70, 1, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 2.2, from = -half, to = half, height = 1.6, tilt = 0, seconds = 0.12, linger = 0.32,
                })
                effects.after(scene, 0.06, function()
                    shapes.slash(scene, act.frame, {
                        radius = act.reach - 3, thickness = 0.7, from = -half, to = half, height = 3, tilt = 8, seconds = 0.12, linger = 0.26,
                    })
                end)
                kit.dust(scene, kit.ahead(act, act.reach * 0.6, 0.4), 16, 2.5, 14)
                kit.quake(act.frame.Position, 20, 0.6)
            end
        end,
        TribuneThrust = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 90, 0.9, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.beam(scene, kit.ahead(act, 2, 3), kit.ahead(act, act.reach, 2), 1.2, 0.3)
                for side = -1, 1, 2 do
                    local aside = act.frame.RightVector * side
                    shapes.beam(scene, kit.ahead(act, 4, 2.6) + aside, kit.ahead(act, act.reach, 1.6) + aside * 3, 0.26, 0.36)
                end
                shapes.shock(scene, kit.ahead(act, act.reach - 2, 0), 4, 0.26, 0.6)
                splinters(scene, kit.ahead(act, act.reach - 1, 2), 26, 20, act.frame.LookVector)
                kit.quake(act.frame.Position, 18, 0.6)
            end
        end,
        TribuneMarch = function(act)
            return charge(act, 0.4)
        end,
        TribuneCrown = function(act)
            for _, fin in { "SecondGlow", "RightFinGlow", "LeftFinGlow" } do
                kit.charge(act, fin, 45, 1, effects.GLINT)
            end
            return nothing, nothing
        end,
        TribuneRain = function(act)
            for _, fin in { "SecondGlow", "RightFinGlow", "LeftFinGlow" } do
                kit.charge(act, fin, 45, 0.8, effects.GLINT)
            end
            return nothing, nothing
        end,
    }

    -- The halo comes down as a crown of spikes, and every spike shoots out.
    local function halo(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local crown = shapes.star(scene, center, act.reach * 0.7, 12, 5, 0.12, 0.35)
        shapes.spin(scene, crown, center, 0.8)
        return area.show, function()
            area.strike()
            effects.fadeAll(crown, 0.25)
            for spike = 0, 11 do
                local out = CFrame.Angles(0, math.rad(30 * spike), 0).LookVector
                shapes.beam(scene, center + out * 1.5 + Vector3.yAxis * 3, center + out * act.reach + Vector3.yAxis * 0.4, 0.34, 0.34)
            end
            shapes.shock(scene, center, act.reach, 0.3, 0.6)
            splinters(scene, center + Vector3.yAxis * 3, 40, 26, nil, 180)
            kit.quake(center, act.reach * 2, 0.5)
        end
    end
    -- The maul goes around twice as fast as the eye, with broken glass behind it.
    local function whirl(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        return area.show, function()
            area.strike()
            for turn = 0, 3 do
                effects.after(scene, 0.03 * turn, function()
                    local frame = act.frame * CFrame.Angles(0, math.rad(-90 * turn), 0)
                    shapes.slash(scene, frame, {
                        radius = act.reach, thickness = 2.4, from = 50, to = -50, height = 2, tilt = 0, seconds = 0.05, linger = 0.3,
                    })
                    splinters(scene, (frame * CFrame.new(0, 1.4, -act.reach * 0.8)).Position, 12, 26, frame.RightVector, 40)
                end)
            end
            shapes.shock(scene, center, act.reach, 0.32, 0.9)
            kit.quake(center, act.reach * 2, 0.8)
        end
    end
    -- A square pane comes down flat. Cracks run through its shadow as it nears, and it breaks along them.
    local function pane(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local lines, open = shapes.cracks(scene, center, act.reach, 9)
        local sheet = shapes.star(scene, center, act.reach * 0.8, 4, 1, 0.22, 0.25)
        return function(part: number)
            area.show(part)
            open(part)
        end, function()
            area.strike()
            effects.fadeAll(lines, 0.6)
            effects.fadeAll(sheet, 0.3)
            for corner = 0, 3 do
                local out = CFrame.Angles(0, math.rad(90 * corner), 0).LookVector
                shapes.beam(scene, center + Vector3.yAxis * 12, center + out * act.reach * 0.7, 0.3, 0.3)
            end
            shapes.shock(scene, center, act.reach, 0.3, 0.9)
            shapes.rubble(scene, center, 8, act.reach * 0.6, 18)
            splinters(scene, center + Vector3.yAxis, 46, 26)
            effects.flash(scene, center + Vector3.yAxis * 2, 20, 3, 0.35)
            kit.quake(center, act.reach * 2, 0.7)
        end
    end
    -- A dome of light: ribs grow out of the shield's rim and bend back to the floor.
    local function dome(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local facets = shapes.star(scene, center, act.reach * 0.86, 6, 1, 0.16, 0.3)
        return area.show, function()
            area.strike()
            effects.fadeAll(facets, 0.35)
            for rib = 0, 5 do
                local out = CFrame.Angles(0, math.rad(60 * rib), 0).LookVector
                local knee = center + out * act.reach * 0.6 + Vector3.yAxis * 6
                shapes.beam(scene, center + Vector3.yAxis * 8, knee, 0.4, 0.4)
                shapes.beam(scene, knee, center + out * act.reach, 0.4, 0.4)
            end
            shapes.shock(scene, center, act.reach, 0.32, 0.9)
            splinters(scene, center + Vector3.yAxis, 34, 22)
            kit.quake(center, act.reach * 2, 0.7)
        end
    end
    -- Sound you can see: three rings run out, one behind the other.
    local function waves(scene: any, center: Vector3, reach: number)
        for wave = 0, 2 do
            effects.after(scene, 0.07 * wave, function()
                shapes.shock(scene, center + Vector3.yAxis * 0.5 * wave, reach * (1 - 0.18 * wave), 0.34, 0.5)
            end)
        end
    end
    local function pulse(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        return area.show, function()
            area.strike()
            waves(scene, center, act.reach)
            splinters(scene, center + Vector3.yAxis * 5, 22, 18, nil, 180)
            kit.quake(center, act.reach * 2, 0.4)
        end
    end
    -- The note stands in the air over you as a turning sign, and drops.
    local function note(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local sign = shapes.star(scene, center, act.reach * 0.62, 8, 3, 0.12, 0.3)
        shapes.spin(scene, sign, center, 1.6)
        return area.show, function()
            area.strike()
            effects.fadeAll(sign, 0.3)
            shapes.pillar(scene, center, act.reach * 0.3, 12, 0.3)
            waves(scene, center, act.reach)
            splinters(scene, center + Vector3.yAxis, 24, 20)
        end
    end
    -- Seven fins, seven rays from the ceiling, and a crown of them on the floor.
    local function crown(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local sign = shapes.star(scene, center, act.reach * 0.9, 7, 3, 0.18, 0.2)
        shapes.spin(scene, sign, center, -0.5)
        return area.show, function()
            area.strike()
            effects.fadeAll(sign, 0.4)
            for fin = 0, 6 do
                local out = CFrame.Angles(0, math.rad(360 / 7 * fin), 0).LookVector
                shapes.beam(scene, center + out * act.reach * 0.8 + Vector3.yAxis * 14, center + out * act.reach * 0.8, 0.8, 0.45)
                splinters(scene, center + out * act.reach * 0.8 + Vector3.yAxis * 0.5, 8, 18)
            end
            shapes.shock(scene, center, act.reach, 0.34, 1.1)
            effects.flash(scene, center + Vector3.yAxis * 4, 26, 4, 0.4)
            kit.quake(center, act.reach * 2, 1)
        end
    end
    -- Blades of glass fall in a circle, the last one in the middle.
    local function rain(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local lines, open = shapes.cracks(scene, center, act.reach, 7)
        return function(part: number)
            area.show(part)
            open(part * 0.8)
        end, function()
            area.strike()
            open(1)
            effects.fadeAll(lines, 0.7)
            for blade = 0, 5 do
                effects.after(scene, 0.02 * blade, function()
                    local at = center + CFrame.Angles(0, math.rad(60 * blade), 0).LookVector * act.reach * 0.6
                    shapes.beam(scene, at + Vector3.new(1, 15, 0), at, 0.6, 0.32)
                    splinters(scene, at + Vector3.yAxis * 0.4, 9, 20)
                end)
            end
            shapes.beam(scene, center + Vector3.yAxis * 18, center, 1.4, 0.4)
            shapes.shock(scene, center, act.reach, 0.3, 0.8)
            kit.quake(center, act.reach * 2, 0.7)
        end
    end
    -- By attack for those around the enemy, by enemy for what it throws.
    local rings: { [string]: Drawing } = {
        LancerHalo = halo, PaneSpin = whirl, PaneShatterer = pane, AegisDome = dome, EchoPulse = pulse, EchoReturn = pulse,
        EchoCantor = note, TribuneCrown = crown, GlassTribune = rain,
    }

    return attacks, rings
end

return table.freeze({ make = make })
