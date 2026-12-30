--!strict
-- What the attacks of the bosses look like. DepthsTells explains the drawings, RealmTells hands over some of its tools.
type Drawing = (act: any) -> ((part: number) -> (), () -> ())
type Drawings = { [string]: Drawing }

local SECTIONS = 30
local FLAME_HEIGHT, FLAME_DEPTH = 2.4, 1.1

local function make(kit: any, tools: any): (Drawings, Drawings)
    local shapes, effects = kit.shapes, kit.effects

    -- Fire that runs outwards over the floor and leaves a gap. The gap stays dark while the rest of the floor lights up, and
    -- two bright lines show where it begins. `degrees` is the gap and `turn` its middle, to the right of where the boss looks.
    local function embers(act: any)
        local scene, center = act.scene, act.frame.Position
        local step = (360 - act.degrees) / SECTIONS
        local function toward(degrees: number): CFrame
            return act.frame * CFrame.Angles(0, math.rad(-degrees), 0)
        end
        kit.charge(act, "Chest", 70, 1.6, effects.FIRE)
        kit.charge(act, "WeaponGlow", 40, 1, effects.GLINT)
        local first = act.turn + act.degrees / 2
        local plates: { any }, edges: { any } = {}, {}
        for index = 1, SECTIONS do
            local wide = 2 * act.reach * math.tan(math.rad(step / 2))
            -- Three pieces, wider towards the outside, so they do not lie on each other near the boss.
            for ring = 1, 3 do
                local deep = act.reach / 3
                local frame = toward(first + (index - 0.5) * step) * CFrame.new(0, 0.05, -(ring - 0.5) * deep)
                local plate = effects.addPart(scene, Vector3.new(wide * ring / 3 * 0.92, 0.05, deep * 0.94), frame, scene.main, 0.96)
                table.insert(plates, plate)
            end
        end
        for _, side in { act.degrees / 2, -act.degrees / 2 } do
            local frame = toward(act.turn + side) * CFrame.new(0, 0.12, -act.reach / 2)
            local edge = effects.addPart(scene, Vector3.new(0.3, 0.08, act.reach), frame, scene.core, 0.1)
            table.insert(edges, edge)
        end
        return function(part: number)
            for _, plate in plates do
                plate.Transparency = 0.96 - 0.26 * part
            end
        end, function()
            effects.fadeAll(plates, act.grows)
            effects.after(scene, act.grows * 0.8, function()
                effects.fadeAll(edges, 0.3)
            end)
            effects.flash(scene, center + Vector3.yAxis * 4, 26, 4, 0.4)
            kit.quake(center, act.reach + 10, 0.7)
            local flames: { any }, frames: { CFrame } = {}, {}
            for index = 1, SECTIONS do
                frames[index] = toward(first + (index - 0.5) * step)
                flames[index] = effects.addPart(scene, Vector3.new(0.2, FLAME_HEIGHT, FLAME_DEPTH), frames[index], if index % 2 == 0 then scene.main else scene.core, 0.35)
                if index % 3 == 0 then
                    effects.stream(scene, flames[index], act.grows, 22, {
                        texture = effects.FIRE, count = 0, size = 2, speed = 4, life = 0.4, rise = 7, spread = 25, direction = Vector3.yAxis,
                    })
                end
            end
            effects.run(scene, act.grows, function(part: number)
                -- As far as the server's ring, which grows at one speed.
                local radius = math.max(act.reach * part, 0.3)
                local wide = 2 * radius * math.tan(math.rad(step / 2)) * 1.06
                for index, flame in flames do
                    local height = FLAME_HEIGHT * (0.8 + 0.3 * math.sin(part * 40 + index * 2.1))
                    flame.Size = Vector3.new(wide, height, FLAME_DEPTH)
                    flame.CFrame = frames[index] * CFrame.new(0, height / 2, -radius)
                end
            end, function()
                effects.fadeAll(flames, 0.2)
            end)
        end
    end

    local attacks: Drawings = {
        ForgeCrescent = tools.cut("WeaponGlow", -1, 8, 3.4, 3, 0.16),
        ForgeBackhand = tools.cut("WeaponGlow", 1, -14, 1.8, 2.4, 0.14),
        ForgeLunge = tools.rush("WeaponGlow", 0.4, 5, 3),
        ForgeBreaker = tools.lights("WeaponGlow", "Chest"),
        ForgeEmbers = embers, ForgeFlare = embers,
    }
    local rings: Drawings = {
        -- The hammer goes in to the shaft: stones, cracks that glow, and fire out of the open furnace for as long as it sticks.
        ForgeBreaker = tools.burstRing(6, 1, 0.5, function(scene: any, center: Vector3, reach: number)
            shapes.rubble(scene, center, 14, reach * 0.7, 20)
            local lines, open = shapes.cracks(scene, center, reach, 9)
            open(1)
            effects.after(scene, 1.6, function()
                effects.fadeAll(lines, 0.4)
            end)
            shapes.pillar(scene, center, 3, 12, 0.35)
            tools.sparks(scene, center + Vector3.yAxis * 0.5, 40, 26)
            kit.quake(center, reach + 25, 1)
        end),
    }
    return attacks, rings
end

return table.freeze({ make = make })
