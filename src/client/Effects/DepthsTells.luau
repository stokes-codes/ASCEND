--!strict
-- What the attacks of the first enemies of Floors 6 to 25 look like. EnemyTells plays them and hands over its tools, so
-- this file has no Roblox instances of its own. Each drawing gives a `show` (0 to 1 over the warning) and a `strike`.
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
        BellKnell = function(act)
            kit.charge(act, "Head", 40, 0.8, effects.GLINT)
            return nothing, nothing
        end,
        BellToll = function(act)
            kit.charge(act, "WeaponGlow", 60, 0.9, effects.GLINT)
            return nothing, nothing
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
    local rings: { [string]: Drawing } = { FlayerWhirl = whirl, IroncladFlayer = whirl, BellToll = bell, AshBellCantor = bell }

    return attacks, rings, plain
end

return table.freeze({ make = make })
