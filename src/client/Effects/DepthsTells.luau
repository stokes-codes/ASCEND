--!strict
-- What the attacks of the first enemies of Floors 6 to 25 look like. EnemyTells plays them and hands over its tools, so
-- this file has no Roblox instances of its own. Each drawing gives a `show` (0 to 1 over the warning) and a `strike`.
local CrimsonTells = require("./CrimsonTells")

type Drawing = (act: any) -> ((part: number) -> (), () -> ())

local function nothing() end

local function make(kit: any): ({ [string]: Drawing }, { [string]: Drawing }, Drawing)
    local shapes, effects = kit.shapes, kit.effects

    -- A fan that is cut by one swing. `from` and `to` are the edges it starts and ends at, -1 or 1.
    local function swing(act: any, hand: string, from: number, tilt: number, height: number)
        local scene, half = act.scene, act.degrees / 2
        local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
        kit.charge(act, hand, 60, 0.9, effects.FIRE)
        return area.show, function()
            area.strike()
            -- The chain first, then the head of the flail behind it.
            for index, cut in { { 0, 2.6, 0.3 }, { 2.6, 1.2, 0.22 }, { 4.6, 0.7, 0.16 } } do
                effects.after(scene, (index - 1) * 0.02, function()
                    shapes.slash(scene, act.frame, {
                        radius = act.reach - cut[1], thickness = cut[2], from = half * from, to = -half * from,
                        height = height, tilt = tilt, seconds = 0.12, linger = cut[3],
                    })
                end)
            end
            effects.burst(scene, kit.ahead(act, act.reach * 0.7, 1), {
                texture = effects.SPARKS, count = 30, size = 0.6, speed = 30, life = 0.5, spread = 60, direction = act.frame.RightVector * -from,
            })
            kit.quake(act.frame.Position, 16, 0.4)
        end
    end

    -- For an attack without a look of its own. A hit nobody could see coming would be unfair.
    local function plain(act: any)
        local area = if act.degrees > 0
            then shapes.fan(act.scene, act.frame, act.reach, act.degrees)
            elseif act.width > 0 then shapes.lane(act.scene, act.frame, act.from, act.reach, act.width)
            else nil
        if not area then
            return nothing, nothing
        end
        return area.show, area.strike
    end

    local attacks: { [string]: Drawing } = {
        -- Embers drip from its jaw, then a burning streak.
        HoundPounce = function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, "WeaponGlow", 45, 0.6, effects.FIRE)
            return area.show, function()
                area.strike()
                kit.streak(act, 0.3, 4)
                effects.after(scene, 0.28, function()
                    local landing = kit.ahead(act, act.reach, 0)
                    shapes.shock(scene, landing, 3, 0.25, 0.35)
                    kit.dust(scene, landing, 10, 2, 12)
                end)
            end
        end,
        -- Two short rows of teeth meet in the middle.
        HoundBite = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.7, effects.FIRE)
            return area.show, function()
                area.strike()
                for _, side in { -1, 1 } do
                    shapes.slash(scene, act.frame, {
                        radius = act.reach, thickness = 1, from = half * side, to = 0, height = 1.6 + 0.6 * side, tilt = 24 * side,
                        seconds = 0.07, linger = 0.22,
                    })
                end
                effects.burst(scene, kit.ahead(act, act.reach * 0.6, 1.6), {
                    texture = effects.FIRE, count = 18, size = 0.7, speed = 14, life = 0.35, spread = 70, direction = act.frame.LookVector,
                })
            end
        end,

        FlayerLeft = function(act)
            return swing(act, "SecondGlow", -1, 4, 2.4)
        end,
        FlayerRight = function(act)
            return swing(act, "WeaponGlow", 1, -22, 3)
        end,
        -- The blow itself is the ring on the floor.
        FlayerWhirl = function(act)
            kit.charge(act, "WeaponGlow", 60, 1, effects.FIRE)
            kit.charge(act, "SecondGlow", 60, 1, effects.FIRE)
            return nothing, nothing
        end,
        -- The flails tear two trails through the floor.
        FlayerCharge = function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, "WeaponGlow", 50, 0.9, effects.FIRE)
            kit.charge(act, "SecondGlow", 50, 0.9, effects.FIRE)
            return area.show, function()
                area.strike()
                kit.streak(act, 0.45, 5)
                for step = 1, 5 do
                    effects.after(scene, step * 0.085, function()
                        shapes.rubble(scene, kit.ahead(act, act.reach * step / 5, 0), 4, act.width * 0.5, 14)
                    end)
                end
                effects.after(scene, 0.44, function()
                    local landing = kit.ahead(act, act.reach, 0)
                    shapes.shock(scene, landing, 6, 0.32, 0.7)
                    kit.dust(scene, landing, 18, 3.2, 18)
                    kit.quake(landing, 18, 0.7)
                end)
            end
        end,

        -- The bell on its head and the staff glow. What hits is a ring on the floor.
        BellToll = function(act)
            kit.charge(act, "Head", 40, 0.8, effects.GLINT)
            return nothing, nothing
        end,
        BellKnell = function(act)
            kit.charge(act, "WeaponGlow", 60, 0.9, effects.GLINT)
            return nothing, nothing
        end,

        -- One cut from above. The floor splits all the way along.
        CleaverChop = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 55, 0.9, effects.SPARKS)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 2.4, from = 100, to = -6, height = 1, tilt = 90, seconds = 0.09, linger = 0.32,
                })
                for step = 1, 4 do
                    effects.after(scene, 0.03 * step, function()
                        shapes.rubble(scene, kit.ahead(act, act.reach * step / 4, 0), 4, 0.8, 16)
                    end)
                end
                local tip = kit.ahead(act, act.reach * 0.75, 0)
                kit.dust(scene, tip, 14, 2.6, 14)
                kit.quake(tip, 16, 0.6)
            end
        end,
        -- A low, wide, ragged cut that throws sparks off the floor.
        CleaverDrag = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 70, 0.6, effects.SPARKS)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 1.6, from = -half, to = half, height = 0.9, tilt = 0, seconds = 0.14, linger = 0.26,
                })
                for step = 0, 5 do
                    effects.after(scene, 0.14 * step / 6, function()
                        local turned = act.frame * CFrame.Angles(0, math.rad(-half + act.degrees * step / 5), 0)
                        effects.burst(scene, (turned * CFrame.new(0, 0.3, -act.reach * 0.85)).Position, {
                            texture = effects.SPARKS, count = 9, size = 0.45, speed = 20, life = 0.4, spread = 35, direction = turned.LookVector,
                        })
                    end)
                end
            end
        end,

        -- What hits are the coals, where they land.
        AcolyteCoals = function(act)
            kit.charge(act, "WeaponGlow", 60, 1, effects.FIRE)
            return nothing, nothing
        end,
        AcolyteCoalsAgain = function(act)
            kit.charge(act, "SecondGlow", 60, 1, effects.FIRE)
            return nothing, nothing
        end,
        AcolytePour = function(act)
            kit.charge(act, "WeaponGlow", 60, 1, effects.FIRE)
            kit.charge(act, "SecondGlow", 60, 1, effects.FIRE)
            return nothing, nothing
        end,

        -- Bars of light run ahead of the grate.
        BulwarkShove = function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, "ShieldGlow", 45, 0.8, effects.GLINT)
            return area.show, function()
                area.strike()
                kit.streak(act, 0.28, 3)
                for bar = -2, 2 do
                    local side = act.frame * CFrame.new(act.width * bar / 5, 1.6, 0)
                    shapes.beam(scene, side.Position, (side * CFrame.new(0, 0, -act.reach)).Position, 0.35, 0.3)
                end
                effects.after(scene, 0.26, function()
                    local landing = kit.ahead(act, act.reach, 0)
                    shapes.shock(scene, landing, 4, 0.26, 0.6)
                    kit.dust(scene, landing, 14, 3, 16)
                    kit.quake(landing, 16, 0.6)
                end)
            end
        end,
        -- The grate prints its bars into the floor.
        BulwarkSlam = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "ShieldGlow", 55, 1, effects.GLINT)
            return area.show, function()
                area.strike()
                for bar = -2, 2 do
                    local turned = act.frame * CFrame.Angles(0, math.rad(half * bar / 2.5), 0)
                    shapes.beam(scene, turned.Position, (turned * CFrame.new(0, 0, -act.reach)).Position, 0.5, 0.35)
                end
                shapes.rubble(scene, kit.ahead(act, act.reach * 0.5, 0), 12, act.reach * 0.4, 18)
                kit.dust(scene, kit.ahead(act, act.reach * 0.5, 0), 18, 3.2, 20)
                kit.quake(act.frame.Position, 20, 0.9)
            end
        end,

        SowerSlag = function(act)
            kit.charge(act, "WeaponGlow", 55, 1, effects.FIRE)
            return nothing, nothing
        end,
        -- A fat, short wave of slag.
        SowerScoop = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.8, effects.FIRE)
            return area.show, function()
                area.strike()
                shapes.slash(scene, act.frame, {
                    radius = act.reach, thickness = 3.2, from = half, to = -half, height = 1.2, tilt = -6, seconds = 0.11, linger = 0.3,
                })
                for step = -1, 1 do
                    local turned = act.frame * CFrame.Angles(0, math.rad(-half * 0.6 * step), 0)
                    effects.after(scene, 0.03 * (step + 1), function()
                        effects.burst(scene, (turned * CFrame.new(0, 0.6, -act.reach * 0.55)).Position, {
                            texture = effects.FIRE, count = 12, size = 1, speed = 16, life = 0.45, spread = 40, direction = turned.LookVector,
                        })
                    end)
                end
            end
        end,

        -- A straight punch with a trail of fire, and a ring where the fist stops.
        KilnJab = function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, "WeaponGlow", 70, 1.1, effects.FIRE)
            return area.show, function()
                area.strike()
                kit.streak(act, 0.22, 3)
                effects.after(scene, 0.18, function()
                    local fist = kit.ahead(act, act.reach, 1.6)
                    effects.flash(scene, fist, 14, 3, 0.25)
                    effects.burst(scene, fist, {
                        texture = effects.FIRE, count = 26, size = 1.4, speed = 24, life = 0.35, spread = 35, direction = act.frame.LookVector,
                    })
                end)
            end
        end,
        -- A thick arc of fire from the left.
        KilnHook = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "SecondGlow", 80, 1.1, effects.FIRE)
            return area.show, function()
                area.strike()
                for index = 0, 1 do
                    shapes.slash(scene, act.frame, {
                        radius = act.reach - 1.6 * index, thickness = 2.6 - index, from = half, to = -half, height = 2 - 0.7 * index, tilt = -8 + 12 * index,
                        seconds = 0.1 + 0.03 * index, linger = 0.32,
                    })
                end
                effects.burst(scene, kit.ahead(act, act.reach * 0.6, 1.4), {
                    texture = effects.FIRE, count = 30, size = 1.2, speed = 22, life = 0.45, spread = 60, direction = act.frame.RightVector,
                })
                kit.quake(act.frame.Position, 16, 0.4)
            end
        end,

        KilnErupt = function(act)
            kit.charge(act, "WeaponGlow", 90, 1.2, effects.FIRE)
            kit.charge(act, "SecondGlow", 90, 1.2, effects.FIRE)
            return nothing, nothing
        end,

        -- Dust falls from the wings, then a pale streak.
        MothDive = function(act)
            local scene = act.scene
            local area = shapes.lane(scene, act.frame, act.from, act.reach, act.width)
            kit.charge(act, "WeaponGlow", 35, 0.7, effects.GLINT)
            kit.charge(act, "SecondGlow", 35, 0.7, effects.GLINT)
            return area.show, function()
                area.strike()
                kit.streak(act, 0.36, 5)
                for step = 1, 5 do
                    effects.after(scene, 0.36 * step / 5, function()
                        effects.burst(scene, kit.ahead(act, act.reach * step / 5, 2), {
                            texture = effects.GLINT, count = 8, size = 0.6, speed = 6, life = 0.7, spread = 180, direction = Vector3.yAxis,
                        })
                    end)
                end
            end
        end,

        -- Its ring lies on the floor.
        MothDust = function(act)
            kit.charge(act, "WeaponGlow", 50, 0.8, effects.GLINT)
            kit.charge(act, "SecondGlow", 50, 0.8, effects.GLINT)
            return nothing, nothing
        end,

        -- One needle of light along the spear.
        PhalanxThrust = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 45, 0.6, effects.GLINT)
            return area.show, function()
                area.strike()
                local from, to = kit.ahead(act, 1, 2.2), kit.ahead(act, act.reach, 2.2)
                shapes.beam(scene, from, to, 1.1, 0.16)
                shapes.beam(scene, from, to, 0.35, 0.34)
                effects.burst(scene, to, {
                    texture = effects.SPARKS, count = 24, size = 0.6, speed = 34, life = 0.35, spread = 18, direction = act.frame.LookVector,
                })
            end
        end,
        -- Both shields fly apart: two cuts from the middle outward.
        PhalanxBash = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 45, 0.6, effects.SPARKS)
            return area.show, function()
                area.strike()
                for _, side in { -1, 1 } do
                    shapes.slash(scene, act.frame, {
                        radius = act.reach, thickness = 2.2, from = 0, to = half * side, height = 2, tilt = 0, seconds = 0.09, linger = 0.24,
                    })
                end
                kit.dust(scene, kit.ahead(act, act.reach * 0.5, 0), 14, 2.4, 20)
                kit.quake(act.frame.Position, 14, 0.5)
            end
        end,

        CenserSwing = function(act)
            kit.charge(act, "WeaponGlow", 60, 1.4, effects.FIRE)
            return nothing, nothing
        end,
        -- The chain shoots out, link after link, and the censer bursts at its end.
        CenserCast = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 50, 1.2, effects.FIRE)
            return area.show, function()
                area.strike()
                shapes.beam(scene, kit.ahead(act, 1, 2.6), kit.ahead(act, act.reach - 1, 1), 0.4, 0.3)
                local at = kit.ahead(act, act.reach - 2, 0)
                effects.after(scene, 0.05, function()
                    shapes.shock(scene, at, 3.4, 0.3, 0.7)
                    kit.dust(scene, at, 18, 3.4, 16)
                    effects.burst(scene, at + Vector3.yAxis, {
                        texture = effects.FIRE, count = 20, size = 1.1, speed = 18, life = 0.5, spread = 70, direction = Vector3.yAxis,
                    })
                    kit.quake(at, 14, 0.4)
                end)
            end
        end,
        -- The smoke is pulled back with the chain, from the far edge to its feet.
        CenserDrag = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 1.2, effects.FIRE)
            return area.show, function()
                area.strike()
                for index = 0, 2 do
                    effects.after(scene, 0.035 * index, function()
                        shapes.slash(scene, act.frame, {
                            radius = act.reach - 3 * index, thickness = 1.7, from = -half, to = half, height = 1.4, tilt = 5, seconds = 0.09, linger = 0.26,
                        })
                    end)
                end
                kit.dust(scene, kit.ahead(act, act.reach * 0.5, 0), 20, 3, 14)
            end
        end,

        -- No danger, so nothing on the floor: light runs up the harp and rises from it.
        MenderMend = function(act)
            local scene = act.scene
            kit.charge(act, "WeaponGlow", 80, 0.7, effects.GLINT)
            return nothing, function()
                local at = act.frame.Position
                shapes.pillar(scene, at, 1.4, 16, 0.6)
                effects.flash(scene, at + Vector3.yAxis * 6, 22, 2, 0.5)
                effects.burst(scene, at + Vector3.yAxis * 6, {
                    texture = effects.GLINT, count = 60, size = 0.7, speed = 14, life = 1.2, spread = 180, direction = Vector3.yAxis,
                })
            end
        end,
        MenderNote = function(act)
            kit.charge(act, "WeaponGlow", 45, 0.5, effects.GLINT)
            return nothing, nothing
        end,
        -- A scream: waves run away from its mouth, each one wider.
        MenderChord = function(act)
            local scene, half = act.scene, act.degrees / 2
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.6, effects.GLINT)
            return area.show, function()
                area.strike()
                for wave = 1, 3 do
                    effects.after(scene, 0.05 * (wave - 1), function()
                        shapes.slash(scene, act.frame, {
                            radius = act.reach * wave / 3, thickness = 0.5 + 0.2 * wave, from = half, to = -half, height = 3.4 - 0.5 * wave, tilt = 0,
                            seconds = 0.05, linger = 0.24,
                        })
                    end)
                end
                kit.quake(act.frame.Position, 14, 0.4)
            end
        end,

        -- A wide cut with fire falling from it.
        PrecentorSweep = function(act)
            return swing(act, "WeaponGlow", -1, 5, 2.4)
        end,
        PrecentorReturn = function(act)
            return swing(act, "WeaponGlow", 1, -7, 3)
        end,
        PrecentorOrgan = function(act)
            for _, pipe in { "SecondGlow", "LeftPipeGlow", "RightPipeGlow" } do
                kit.charge(act, pipe, 60, 1.6, effects.FIRE)
            end
            return nothing, nothing
        end,
        PrecentorSermon = function(act)
            kit.charge(act, "SecondGlow", 70, 1.4, effects.FIRE)
            return nothing, nothing
        end,

        -- The signs lie on the floor, not at its hand.
        ScribeVerse = function(act)
            kit.charge(act, "WeaponGlow", 40, 0.5, effects.GLINT)
            return nothing, nothing
        end,
        ScribeVerseAgain = function(act)
            kit.charge(act, "WeaponGlow", 40, 0.5, effects.GLINT)
            return nothing, nothing
        end,
        ScribeVerseLast = function(act)
            kit.charge(act, "WeaponGlow", 70, 0.8, effects.GLINT)
            return nothing, nothing
        end,
        -- A line of ink that jumps up from the floor from near to far.
        ScribeLine = function(act)
            local scene = act.scene
            local area = shapes.fan(scene, act.frame, act.reach, act.degrees)
            kit.charge(act, "WeaponGlow", 60, 0.6, effects.GLINT)
            return area.show, function()
                area.strike()
                shapes.beam(scene, kit.ahead(act, 0.5, 0.3), kit.ahead(act, act.reach, 0.3), 0.7, 0.4)
                for step = 1, 6 do
                    effects.after(scene, 0.018 * step, function()
                        shapes.pillar(scene, kit.ahead(act, act.reach * step / 6, 0), 0.35 + 0.12 * step, 3 + 0.5 * step, 0.3)
                    end)
                end
            end
        end,
    }

    -- Two rings turn over the spot. When the bell sounds they run outward, one after another.
    local function bell(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local sign = shapes.star(scene, center, act.reach * 0.6, 8, 3, 0.14, 0.35)
        shapes.spin(scene, sign, center, 0.9)
        return area.show, function()
            area.strike()
            effects.fadeAll(sign, 0.3)
            for toll = 0, 2 do
                effects.after(scene, toll * 0.11, function()
                    shapes.shock(scene, center, act.reach * (1 - toll * 0.18), 0.34, 0.8 - toll * 0.2)
                end)
            end
            shapes.pillar(scene, center, act.reach * 0.22, 14, 0.4)
            effects.flash(scene, center + Vector3.yAxis * 2, 18, 2.6, 0.35)
            kit.quake(center, act.reach * 2, 0.6)
        end
    end
    -- Two flails go once around.
    local function whirl(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        return area.show, function()
            area.strike()
            for index = 0, 1 do
                for third = 0, 2 do
                    effects.after(scene, third * 0.07, function()
                        shapes.slash(scene, act.frame * CFrame.Angles(0, math.rad(180 * index + 60 * third), 0), {
                            radius = act.reach - 0.6 * third, thickness = 2.2, from = -45, to = 45, height = 2.6 - 0.5 * index, tilt = 3,
                            seconds = 0.1, linger = 0.3,
                        })
                    end)
                end
            end
            shapes.shock(scene, center, act.reach, 0.32, 0.9)
            shapes.rubble(scene, center, 14, act.reach * 0.7, 18)
            kit.dust(scene, center, 24, 3.4, 26)
            kit.quake(center, act.reach * 2.2, 0.9)
        end
    end
    -- Something burning falls onto the spot and is there exactly when the ring is full.
    local function falling(act: any, height: number)
        local center, flight = act.frame.Position, act.seconds * 0.55
        effects.after(act.scene, act.seconds - flight, function()
            if not act.struck then
                effects.runner(act.scene, flight, 90, { texture = effects.FIRE, count = 0, size = 1.5, speed = 2, life = 0.35 }, function(part: number)
                    return center + Vector3.yAxis * height * (1 - part * part)
                end)
            end
        end)
    end
    -- A handful of coals that burst apart.
    local function coals(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        falling(act, 14)
        return area.show, function()
            area.strike()
            shapes.shock(scene, center, act.reach, 0.28, 0.6)
            for coal = 0, 5 do
                local out = CFrame.Angles(0, math.rad(60 * coal), 0).LookVector
                effects.burst(scene, center + out * act.reach * 0.5 + Vector3.yAxis * 0.5, {
                    texture = effects.FIRE, count = 9, size = 0.9, speed = 13, life = 0.45, spread = 30, direction = out + Vector3.yAxis,
                })
            end
            effects.flash(scene, center + Vector3.yAxis * 2, 16, 2.4, 0.3)
            kit.quake(center, act.reach * 2, 0.35)
        end
    end
    -- Both bowls run over: two waves around it, one behind the other.
    local function pour(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        return area.show, function()
            area.strike()
            for wave = 0, 1 do
                effects.after(scene, wave * 0.1, function()
                    shapes.shock(scene, center, act.reach * (1 - 0.25 * wave), 0.32, 1)
                end)
            end
            for tongue = 0, 7 do
                local out = CFrame.Angles(0, math.rad(45 * tongue), 0).LookVector
                effects.burst(scene, center + out * act.reach * 0.6 + Vector3.yAxis * 0.4, {
                    texture = effects.FIRE, count = 8, size = 1.3, speed = 9, life = 0.5, spread = 25, direction = Vector3.yAxis + out * 0.4,
                })
            end
            kit.quake(center, act.reach * 2, 0.5)
        end
    end
    -- A heavy lump of slag that splashes up.
    local function slag(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        falling(act, 20)
        return area.show, function()
            area.strike()
            shapes.shock(scene, center, act.reach, 0.36, 1.1)
            shapes.pillar(scene, center, act.reach * 0.3, 6, 0.35)
            shapes.rubble(scene, center, 9, act.reach * 0.5, 15)
            kit.dust(scene, center, 12, 3, 14)
            kit.quake(center, act.reach * 2, 0.5)
        end
    end
    -- Cracks open from the middle. Then the fire comes up, first in the middle and then around it.
    local function erupt(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local lines, open = shapes.cracks(scene, center, act.reach, 7)
        return function(part: number)
            area.show(part)
            open(part)
        end, function()
            area.strike()
            effects.fadeAll(lines, 0.5)
            shapes.pillar(scene, center, act.reach * 0.35, 11, 0.4)
            for flame = 0, 4 do
                effects.after(scene, 0.05 + 0.02 * flame, function()
                    local out = CFrame.Angles(0, math.rad(72 * flame), 0).LookVector
                    shapes.pillar(scene, center + out * act.reach * 0.65, act.reach * 0.16, 6, 0.32)
                end)
            end
            shapes.rubble(scene, center, 10, act.reach * 0.6, 20)
            effects.flash(scene, center + Vector3.yAxis * 2, 18, 3, 0.35)
            kit.quake(center, act.reach * 2, 0.7)
        end
    end
    -- A cloud that opens like its wings.
    local function dust(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local wings = shapes.star(scene, center, act.reach * 0.8, 6, 2, 0.12, 0.45)
        shapes.spin(scene, wings, center, -0.6)
        return area.show, function()
            area.strike()
            effects.fadeAll(wings, 0.25)
            shapes.shock(scene, center, act.reach, 0.4, 0.5)
            for puff = 0, 9 do
                local out = CFrame.Angles(0, math.rad(36 * puff), 0).LookVector
                effects.burst(scene, center + out * act.reach * 0.45 + Vector3.yAxis * 1.4, {
                    texture = effects.GLINT, count = 9, size = 0.8, speed = 11, life = 0.8, spread = 40, direction = out,
                })
            end
        end
    end
    -- A sign is written, stroke by stroke, and stamped.
    local function verse(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local points = if act.reach > 6 then 7 else 5
        local sign = shapes.star(scene, center, act.reach * 0.92, points, 2, 0.16, 1)
        return function(part: number)
            area.show(part)
            for index, stroke in sign do
                stroke.Transparency = 1 - 0.8 * math.clamp(part * 1.25 * #sign - index + 1, 0, 1)
            end
        end, function()
            area.strike()
            effects.fadeAll(sign, 0.35)
            for point = 1, points do
                local angle = point / points * 2 * math.pi
                local at = center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * act.reach * 0.92
                shapes.pillar(scene, at, 0.22, act.reach * 0.9, 0.3)
            end
            shapes.shock(scene, center, act.reach, 0.26, 0.5)
            effects.flash(scene, center + Vector3.yAxis * 2, 14, 2.2, 0.25)
            kit.quake(center, act.reach * 1.6, 0.3)
        end
    end
    -- The censer flies once around, with its smoke behind it.
    local function smoke(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        return area.show, function()
            area.strike()
            for step = 0, 5 do
                effects.after(scene, 0.025 * step, function()
                    local turn = act.frame * CFrame.Angles(0, math.rad(60 - 60 * step), 0)
                    shapes.slash(scene, turn, {
                        radius = act.reach, thickness = 2, from = 34, to = -34, height = 1.6, tilt = 0, seconds = 0.05, linger = 0.34,
                    })
                    kit.dust(scene, (turn * CFrame.new(0, 0.5, -act.reach * 0.75)).Position, 7, 3.6, 9)
                end)
            end
            kit.quake(center, act.reach * 2, 0.5)
        end
    end
    -- Rings of sound that close in on the spot and jump out again.
    local function note(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local sign = shapes.star(scene, center, act.reach * 0.55, 9, 1, 0.14, 0.3)
        shapes.spin(scene, sign, center, 1.6)
        return area.show, function()
            area.strike()
            effects.fadeAll(sign, 0.2)
            for wave = 0, 1 do
                effects.after(scene, wave * 0.08, function()
                    shapes.shock(scene, center, act.reach * (0.7 + 0.3 * wave), 0.3, 0.45)
                end)
            end
            shapes.pillar(scene, center, 0.7, 9, 0.35)
            effects.burst(scene, center + Vector3.yAxis, {
                texture = effects.GLINT, count = 26, size = 0.6, speed = 17, life = 0.6, spread = 60, direction = Vector3.yAxis,
            })
        end
    end
    -- The pipes of an organ shoot out of the floor all around, the tallest at its back.
    local function organ(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        return area.show, function()
            area.strike()
            for pipe = 0, 15 do
                local angle = math.rad(22.5 * pipe)
                effects.after(scene, 0.012 * math.min(pipe, 16 - pipe), function()
                    local out = (act.frame * CFrame.Angles(0, angle, 0)).LookVector
                    local tall = 9 - 5 * math.cos(angle)
                    shapes.pillar(scene, center + out * act.reach * 0.86, 0.9, tall, 0.45)
                    shapes.pillar(scene, center + out * act.reach * 0.5, 0.6, tall * 0.7, 0.35)
                end)
            end
            shapes.shock(scene, center, act.reach, 0.36, 1.2)
            effects.flash(scene, center + Vector3.yAxis * 4, 30, 3.4, 0.45)
            kit.quake(center, act.reach * 2, 1)
        end
    end
    -- A nave of light: a cross on the floor, and fire that comes down along it.
    local function sermon(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local cross = shapes.star(scene, center, act.reach * 0.9, 4, 2, 0.3, 0.35)
        falling(act, 26)
        return area.show, function()
            area.strike()
            effects.fadeAll(cross, 0.4)
            shapes.pillar(scene, center, act.reach * 0.3, 22, 0.5)
            shapes.shock(scene, center, act.reach, 0.34, 1)
            for arm = 0, 3 do
                local out = CFrame.Angles(0, math.rad(90 * arm), 0).LookVector
                for step = 1, 3 do
                    effects.after(scene, 0.03 * step, function()
                        effects.burst(scene, center + out * act.reach * 0.28 * step + Vector3.yAxis * 0.4, {
                            texture = effects.FIRE, count = 7, size = 1.2, speed = 12, life = 0.45, spread = 25, direction = Vector3.yAxis,
                        })
                    end)
                end
            end
            shapes.rubble(scene, center, 8, act.reach * 0.5, 16)
            effects.flash(scene, center + Vector3.yAxis * 3, 22, 3, 0.4)
            kit.quake(center, act.reach * 2, 0.7)
        end
    end
    local rings: { [string]: Drawing } = {
        CenserSwing = smoke, ChoirMender = note, PrecentorOrgan = organ, FurnacePrecentor = sermon,
        KilnReaver = erupt, MothDust = dust, CinderScribe = verse,
        FlayerWhirl = whirl, IroncladFlayer = whirl, BellToll = bell, AshBellCantor = bell, AcolytePour = pour, BrazierAcolyte = coals,
        SlagSower = slag,
    }

    local crimsonAttacks, crimsonRings = CrimsonTells.make(kit)
    for name, draw in crimsonAttacks do
        attacks[name] = draw
    end
    for name, draw in crimsonRings do
        rings[name] = draw
    end
    return attacks, rings, plain
end

return table.freeze({ make = make })
