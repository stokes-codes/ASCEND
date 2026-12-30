--!strict
-- What the attacks of the bosses look like. DepthsTells explains the drawings, RealmTells hands over some of its tools.
type Drawing = (act: any) -> ((part: number) -> (), () -> ())
type Drawings = { [string]: Drawing }

local SECTIONS = 30
local FLAME_HEIGHT, FLAME_DEPTH = 0.7, 0.5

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
                flames[index] = effects.addPart(scene, Vector3.new(0.2, FLAME_HEIGHT, FLAME_DEPTH), frames[index], scene.main, 0.6)
                effects.stream(scene, flames[index], act.grows, 26, {
                    texture = effects.FIRE, count = 0, size = 3.4, speed = 5, life = 0.45, rise = 8, spread = 14, direction = Vector3.yAxis,
                })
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

    -- A ray like the hand of a clock. The warning shows where it starts and which way it goes: the floor it will pass lights up
    -- in that direction. What stays dark is safe.
    local function ray(act: any)
        local scene, sections = act.scene, 16
        local step = act.degrees / sections
        local function toward(degrees: number): CFrame
            return act.frame * CFrame.Angles(0, math.rad(-degrees), 0)
        end
        kit.charge(act, "WeaponGlow", 70, 1.2, effects.GLINT)
        local wide = 2 * act.reach * math.tan(math.rad(math.abs(step) / 2))
        local plates: { any } = {}
        for index = 1, sections do
            for ring = 1, 2 do
                local deep = act.reach / 2
                local frame = toward(act.turn + (index - 0.5) * step) * CFrame.new(0, 0.05, -(ring - 0.5) * deep)
                local plate = effects.addPart(scene, Vector3.new(wide * ring / 2 * 0.9, 0.05, deep * 0.95), frame, scene.main, 1)
                table.insert(plates, plate)
            end
        end
        local start = effects.addPart(scene, Vector3.new(act.width, 0.1, act.reach), toward(act.turn) * CFrame.new(0, 0.12, -act.reach / 2), scene.core, 0.75)
        return function(part: number)
            start.Transparency = 0.75 - 0.6 * part
            for index, plate in plates do
                -- The light runs ahead of the ray, twice while she aims.
                local place = math.ceil(index / 2) / sections
                local near = 1 - math.min(math.abs((part * 2) % 1 - place) * 5, 1)
                plate.Transparency = 0.93 - 0.1 * part - 0.35 * near
            end
        end, function()
            start:Destroy()
            effects.flash(scene, kit.ahead(act, 3, 4), 24, 4, 0.3)
            local beam = effects.addPart(scene, Vector3.new(0.7, 0.7, act.reach), act.frame, scene.core, 0)
            local glow = effects.addPart(scene, Vector3.new(act.width, 1.8, act.reach), act.frame, scene.main, 0.55)
            local trail = effects.addPart(scene, Vector3.new(act.width, 0.08, act.reach), act.frame, scene.main, 0.2)
            effects.stream(scene, glow, act.grows, 60, {
                texture = effects.GLINT, count = 0, size = 0.9, speed = 5, life = 0.5, rise = 3, spread = 60, direction = Vector3.yAxis,
            })
            effects.run(scene, act.grows, function(part: number)
                local frame = toward(act.turn + act.degrees * part)
                beam.CFrame = frame * CFrame.new(0, 2.6, -act.reach / 2)
                glow.CFrame = beam.CFrame
                trail.CFrame = frame * CFrame.new(0, 0.1, -act.reach / 2)
                for index, plate in plates do
                    if math.ceil(index / 2) / sections <= part then
                        plate.Transparency = 1
                    end
                end
            end, function()
                effects.fadeAll({ beam, glow, trail }, 0.2)
                effects.fadeAll(plates, 0.1)
            end)
        end
    end

    -- Three thirds of the floor. Each lights up once, in the order in which they will strike, and then it is dark again.
    local function echo(act: any)
        local scene, center, sections = act.scene, act.frame.Position, 5
        local order = tonumber(act.model:GetAttribute("TellOrder")) or 123
        local turnOf = { math.floor(order / 100), math.floor(order / 10) % 10, order % 10 }
        local step = act.degrees / sections
        local wide = 2 * act.reach * math.tan(math.rad(step / 2))
        kit.charge(act, "CrownGlow", 60, 1, effects.GLINT)
        local thirds: { { any } } = {}
        for place, third in turnOf do
            thirds[place] = {}
            for index = 1, sections do
                for ring = 1, 2 do
                    local deep = act.reach / 2
                    local turn = (third - 1) * 120 - act.degrees / 2 + (index - 0.5) * step
                    local frame = act.frame * CFrame.Angles(0, math.rad(-turn), 0) * CFrame.new(0, 0.05, -(ring - 0.5) * deep)
                    local plate = effects.addPart(scene, Vector3.new(wide * ring / 2 * 0.94, 0.06, deep * 0.97), frame, scene.main, 1)
                    table.insert(thirds[place], plate)
                end
            end
        end
        return function(part: number)
            for place, plates in thirds do
                local since = part * 3 - (place - 1)
                -- Up at once and slowly out, so that every light is seen on its own.
                local light = if since < 0 or since > 1 then 0 elseif since < 0.15 then since / 0.15 else 1 - math.max(since - 0.55, 0) / 0.45
                for _, plate in plates do
                    plate.Transparency = 1 - 0.75 * light
                end
            end
        end, function()
            for place, plates in thirds do
                effects.after(scene, (place - 1) * act.grows, function()
                    for _, plate in plates do
                        plate.Color, plate.Transparency = scene.core, 0.1
                    end
                    effects.fadeAll(plates, 0.45)
                    kit.quake(center, act.reach + 6, 0.5)
                    local middle = act.frame * CFrame.Angles(0, math.rad(-(turnOf[place] - 1) * 120), 0)
                    for _, far in { 8, 17, 26 } do
                        tools.sparks(scene, (middle * CFrame.new(0, 0.5, -far)).Position, 14, 20)
                    end
                end)
            end
        end
    end

    -- Images of her around the player, copied from the real one every frame. They swing like her, but only her crown shines.
    local function images(act: any)
        local model, scene = act.model, act.scene
        local at, count = model:GetAttribute("ShadesAt"), tonumber(model:GetAttribute("Shades")) or 1
        local frames = { act.frame }
        local pairs: { { real: BasePart, copy: BasePart, turn: CFrame } } = {}
        if typeof(at) == "Vector3" then
            for index = 1, count - 1 do
                local turn = CFrame.new(at) * CFrame.Angles(0, 2 * math.pi * index / count, 0) * CFrame.new(-at)
                table.insert(frames, turn * act.frame)
                for _, part in model:GetDescendants() do
                    -- The server's own boxes are hidden under the model (StalkerSkin), and an image has none.
                    if part:IsA("BasePart") and part.Transparency < 0.9 and part.LocalTransparencyModifier < 0.9 then
                        local copy = part:Clone()
                        for _, child in copy:GetDescendants() do
                            if not child:IsA("SurfaceAppearance") and not child:IsA("SpecialMesh") then
                                child:Destroy()
                            end
                        end
                        copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
                        copy.Transparency = math.max(part.Transparency, 0.12)
                        local name = part.Name .. (part.Parent :: Instance).Name
                        if string.find(name, "Glow") or string.find(name, "Chest") then
                            copy.Material, copy.Color = Enum.Material.Glass, Color3.fromRGB(70, 62, 84)
                        end
                        copy.Parent = scene.folder
                        table.insert(pairs, { real = part, copy = copy, turn = turn })
                    end
                end
            end
            kit.charge(act, "CrownGlow", 90, 1.5, effects.GLINT)
            effects.everyFrame(scene, function(age: number): boolean
                if age > act.seconds + 0.1 then
                    return true
                end
                for _, pair in pairs do
                    pair.copy.CFrame = pair.turn * pair.real.CFrame
                    -- One that stands in front of the camera must not hide the fight.
                    local eye = (workspace.CurrentCamera :: Camera).CFrame.Position
                    pair.copy.LocalTransparencyModifier = if (pair.copy.Position - eye).Magnitude < 9 then 0.8 else 0
                end
                return false
            end)
        end
        kit.charge(act, "WeaponGlow", 40, 0.8, effects.GLINT)
        local fans: { any } = {}
        for index, frame in frames do
            fans[index] = shapes.fan(scene, frame, act.reach, act.degrees)
        end
        return function(part: number)
            for _, fan in fans do
                fan.show(part)
            end
        end, function()
            for _, fan in fans do
                fan.strike()
            end
            for _, pair in pairs do
                pair.copy:Destroy()
            end
            for index = 2, #frames do
                tools.sparks(scene, frames[index].Position + Vector3.yAxis * 5, 40, 16)
            end
            shapes.slash(scene, act.frame, { radius = act.reach, thickness = 2.4, from = 40, to = -50, height = 4, tilt = 48, seconds = 0.14, linger = 0.3 })
            tools.sparks(scene, kit.ahead(act, act.reach * 0.7, 1), 20, 20)
            kit.quake(act.frame.Position, act.reach + 8, 0.8)
        end
    end

    -- The floor as a chessboard. The first color fills up while he winds up, the second only shows its edges and fills after.
    local function board(act: any)
        local scene, tile, count = act.scene, act.width, math.floor(act.reach / act.width)
        kit.charge(act, "WeaponGlow", 60, 1.2, effects.GLINT)
        local colors: { { any } } = { {}, {} }
        for along = -count, count - 1 do
            for aside = -count, count - 1 do
                local frame = act.frame * CFrame.new((aside + 0.5) * tile, 0.05, -(along + 0.5) * tile)
                local plate = effects.addPart(scene, Vector3.new(tile - 0.5, 0.06, tile - 0.5), frame, scene.main, 1)
                table.insert(colors[(along + aside) % 2 + 1], plate)
            end
        end
        local function fill(plates: { any }, transparency: number)
            for _, plate in plates do
                plate.Transparency = transparency
            end
        end
        local function blow(plates: { any })
            for index, plate in plates do
                plate.Color, plate.Transparency = scene.core, 0.05
                effects.tween(plate, 0.12, { Size = plate.Size + Vector3.yAxis * 1.6 })
                if index % 4 == 0 then
                    tools.sparks(scene, plate.Position, 8, 22)
                end
            end
            effects.fadeAll(plates, 0.4)
            kit.quake(act.frame.Position, act.reach + 8, 0.8)
        end
        return function(part: number)
            fill(colors[1], 0.92 - 0.42 * part)
            fill(colors[2], 0.97)
        end, function()
            blow(colors[1])
            effects.run(scene, act.grows, function(part: number)
                fill(colors[2], 0.92 - 0.42 * part)
            end, function()
                blow(colors[2])
            end)
        end
    end

    -- Dust and light run to the middle, faster and faster, and so does the player.
    local function well(act: any)
        local scene, center = act.scene, act.frame.Position
        local far = act.pulls.radius
        local area = shapes.circle(scene, center, act.reach)
        local hole = effects.disc(scene, center + Vector3.yAxis * 0.07, 1.2, Color3.new(0, 0, 0), 0.05)
        local waves: { any } = {}
        for index = 1, 3 do
            waves[index] = shapes.ring(scene, center, far, 0.35, 0.1, scene.main, 0.6)
        end
        local last = os.clock()
        return function(part: number)
            local now = os.clock()
            kit.pull(center, far, act.pulls.speed, now - last)
            last = now
            area.show(part)
            hole.Size = Vector3.new(0.05, 2.4 + 5 * part, 2.4 + 5 * part)
            for index, wave in waves do
                local way = (part * (2 + part) + index / 3) % 1
                shapes.sizeRing(wave, center, math.max(far * (1 - way), 0.6), 0.1)
                for _, piece in wave do
                    piece.Transparency = 1 - 0.6 * way
                end
            end
        end, function()
            area.strike()
            for _, wave in waves do
                effects.fadeAll(wave, 0.1)
            end
            effects.fade(hole, 0.5)
            shapes.pillar(scene, center, act.reach * 0.8, 26, 0.35)
            shapes.shock(scene, center, act.reach * 1.6, 0.4, 0.9)
            shapes.rubble(scene, center, 16, act.reach * 0.6, 26)
            kit.quake(center, act.reach * 3, 1)
        end
    end

    -- A gate on the floor where he will come out: a tall frame of light that opens.
    local function gate(act: any)
        local scene, center = act.scene, act.frame.Position
        local eye = (workspace.CurrentCamera :: Camera).CFrame.Position
        local face = CFrame.lookAt(center, Vector3.new(eye.X, center.Y, eye.Z))
        local edge = shapes.ring(scene, center, act.reach, 0.3, 0.1, scene.core, 0.1)
        local veil = effects.addPart(scene, Vector3.new(0.4, 13, 0.3), face * CFrame.new(0, 6.5, 0), scene.main, 0.45)
        local sides = {}
        for index, side in { -1, 1 } do
            sides[index] = effects.addPart(scene, Vector3.new(0.6, 14, 0.6), face * CFrame.new(side * 0.4, 7, 0), scene.core, 0)
        end
        return function(part: number)
            local wide = 0.4 + 6.6 * effects.easeOut(part)
            veil.Size = Vector3.new(wide, 13, 0.3)
            for index, side in { -1, 1 } do
                sides[index].CFrame = face * CFrame.new(side * wide / 2, 7, 0)
            end
        end, function()
            effects.fadeAll({ veil, sides[1], sides[2] }, 0.6)
            effects.fadeAll(edge, 0.4)
            effects.flash(scene, center + Vector3.yAxis * 6, 26, 5, 0.4)
            tools.sparks(scene, center + Vector3.yAxis * 6, 30, 20)
        end
    end

    local attacks: Drawings = {
        RiftSwing = tools.cut("WeaponGlow", -1, 12, 3, 3.4, 0.17), RiftMaul = tools.lights("WeaponGlow", "Chest"),
        RiftGate = tools.lights("PlumbGlow", "Chest"), RiftCharge = tools.rush("Chest", 0.4, 6, 3.4),
        RiftGrid = board, RiftRelay = board,
        RiftWell = tools.lights("PlumbGlow"), RiftCrumble = tools.lights("PlumbGlow", "Chest"),
        MirrorSweep = tools.cut("WeaponGlow", 1, -6, 3.2, 1.6, 0.13),
        MirrorThrust = tools.rush("WeaponGlow", 0.32, 4, 2),
        MirrorStep = tools.lights("CrownGlow"), MirrorShades = tools.lights("CrownGlow", "Chest", "WeaponGlow"),
        MirrorReap = images, MirrorBeam = ray, MirrorReturn = ray, MirrorEcho = echo,
        ForgeCrescent = tools.cut("WeaponGlow", -1, 8, 3.4, 3, 0.16),
        ForgeBackhand = tools.cut("WeaponGlow", 1, -14, 1.8, 2.4, 0.14),
        ForgeLunge = tools.rush("WeaponGlow", 0.4, 5, 3),
        ForgeBreaker = tools.lights("WeaponGlow", "Chest"),
        ForgeEmbers = embers, ForgeFlare = embers,
    }
    local rings: Drawings = {
        Riftmason = gate, RiftWell = well,
        RiftCrumble = tools.burstRing(4, 1, -1.2, function(scene: any, center: Vector3, reach: number)
            shapes.rubble(scene, center, 12, reach * 0.8, 18)
        end),
        RiftMaul = tools.burstRing(8, 3, 0.3, function(scene: any, center: Vector3, reach: number)
            shapes.rubble(scene, center, 18, reach * 0.8, 24)
            local lines, open = shapes.cracks(scene, center, reach, 12)
            open(1)
            effects.after(scene, 1.6, function()
                effects.fadeAll(lines, 0.4)
            end)
            tools.sparks(scene, center + Vector3.yAxis * 0.5, 36, 24)
            kit.quake(center, reach + 25, 1.1)
        end),
        -- Where she steps out of the light: a star of glass.
        Glasscrown = tools.burstRing(7, 3, 0.8, function(scene: any, center: Vector3, reach: number)
            shapes.pillar(scene, center, reach * 0.7, 14, 0.3)
            tools.sparks(scene, center + Vector3.yAxis * 3, 34, 18)
        end),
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
