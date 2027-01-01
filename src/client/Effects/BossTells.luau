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

    -- The floor between two circles, in plates.
    local function floorOf(scene: any, center: Vector3, from: number, reach: number, rows: number): { any }
        local plates, sections, deep = {}, 24, (reach - from) / rows
        for index = 1, sections do
            local way = CFrame.new(center) * CFrame.Angles(0, 2 * math.pi * index / sections, 0)
            for row = 1, rows do
                local far = from + row * deep
                local wide = 2 * far * math.tan(math.pi / sections) * 0.94
                local plate = effects.addPart(scene, Vector3.new(wide, 0.05, deep * 0.96), way * CFrame.new(0, 0.05 + 0.01 * (index % 2), deep / 2 - far), scene.main, 1)
                table.insert(plates, plate)
            end
        end
        return plates
    end
    local function tint(plates: { any }, transparency: number)
        for _, plate in plates do
            plate.Transparency = transparency
        end
    end
    -- A sword out of the dark, point first. Dark steel, because white is only for the place where it is safe. Hands
    -- over what puts it `height` over the floor, and what lets it go.
    local function sword(scene: any, center: Vector3, long: number, turn: number): ((height: number) -> (), (seconds: number) -> ())
        local steel, metal = Color3.fromRGB(92, 84, 108), Enum.Material.Metal
        local parts: { any } = {
            effects.addPart(scene, Vector3.new(long * 0.13, long * 0.72, long * 0.03), CFrame.new(center), steel, 0, metal),
            effects.addPart(scene, Vector3.new(long * 0.04, long * 0.7, long * 0.045), CFrame.new(center), scene.main, 0),
            effects.addPart(scene, Vector3.new(long * 0.4, long * 0.05, long * 0.06), CFrame.new(center), steel, 0, metal),
            effects.addPart(scene, Vector3.new(long * 0.05, long * 0.24, long * 0.05), CFrame.new(center), steel, 0, metal),
        }
        local at = { 0.36, 0.36, 0.74, 0.88 }
        return function(height: number)
            local base = CFrame.new(center + Vector3.yAxis * height) * CFrame.Angles(0.06, turn, 0.05)
            for index, part in parts do
                part.CFrame = base * CFrame.new(0, at[index] * long, 0)
            end
        end, function(seconds: number)
            effects.after(scene, seconds, function()
                effects.fadeAll(parts, 0.35)
            end)
        end
    end

    -- A black sun over his head. What it will strike fills up, near and far in turn, and the edge between them stays bright.
    local function sun(act: any)
        local scene, center = act.scene, act.frame.Position
        local inner, beats = act.from, act.width
        kit.charge(act, "CrestGlow", 60, 1, effects.GLINT)
        local halves = { floorOf(scene, center, inner, act.reach, 3), floorOf(scene, center, 0, inner, 2) }
        local edge = shapes.ring(scene, center, inner, 0.3, 0.14, scene.core, 0)
        local height = Vector3.yAxis * 19
        local dark = effects.addPart(scene, Vector3.one * 0.5, CFrame.new(center + height), Color3.new(0, 0, 0), 0, Enum.Material.SmoothPlastic)
        local rim = effects.addPart(scene, Vector3.one * 0.5, CFrame.new(center + height), scene.core, 0.35)
        dark.Shape, rim.Shape = Enum.PartType.Ball, Enum.PartType.Ball
        local function blow(plates: { any })
            tint(plates, 0.1)
            for index, plate in plates do
                if index % 6 == 0 then
                    tools.sparks(scene, plate.Position, 6, 20)
                end
            end
            effects.tween(rim, 0.08, { Size = Vector3.one * 9.6 })
            effects.after(scene, 0.1, function()
                effects.tween(rim, 0.3, { Size = Vector3.one * 7.4 })
            end)
            effects.run(scene, 0.4, function(part: number)
                tint(plates, 0.1 + 0.88 * part)
            end)
            effects.flash(scene, center + height, 60, 4, 0.35)
            kit.quake(center, act.reach + 10, 0.9)
        end
        return function(part: number)
            tint(halves[1], 0.95 - 0.45 * part)
            tint(halves[2], 1)
            dark.Size, rim.Size = Vector3.one * (0.5 + 6.5 * effects.easeOut(part)), Vector3.one * (0.6 + 6.8 * effects.easeOut(part))
        end, function()
            blow(halves[1])
            for beat = 1, beats - 1 do
                effects.after(scene, (beat - 1) * act.grows, function()
                    local plates = halves[beat % 2 + 1]
                    effects.run(scene, act.grows, function(part: number)
                        -- The half before this one is still fading while it begins.
                        tint(plates, 0.95 - 0.45 * part)
                    end, function()
                        blow(plates)
                    end)
                end)
            end
            effects.after(scene, (beats - 1) * act.grows + 0.3, function()
                effects.fadeAll({ dark, rim }, 0.4)
                effects.fadeAll(edge, 0.4)
            end)
        end
    end

    -- The whole floor is judged but for one pillar of white light, and a sword as high as the room hangs over it all.
    local function judgment(act: any)
        local scene, center = act.scene, act.frame.Position
        local white = Color3.fromRGB(255, 250, 236)
        local plates = floorOf(scene, center, act.reach, act.reach + 54, 5)
        local edge = shapes.ring(scene, center, act.reach, 0.45, 0.16, white, 0)
        local ground = effects.disc(scene, center + Vector3.yAxis * 0.08, act.reach, white, 0.55)
        local pillar = effects.addPart(scene, Vector3.new(36, act.reach * 2, act.reach * 2), CFrame.new(center + Vector3.yAxis * 18) * CFrame.Angles(0, 0, math.pi / 2), white, 0.86)
        pillar.Shape = Enum.PartType.Cylinder
        effects.stream(scene, ground, act.seconds, 34, { texture = effects.GLINT, count = 0, size = 0.7, speed = 7, life = 1.4, rise = 6 })
        local blades = {}
        for index = 1, if scene.reduced then 0 else 9 do
            local way = CFrame.Angles(0, 2.4 * index, 0).LookVector * (act.reach + 7 + 3.4 * index)
            local move, drop = sword(scene, center + way, 11, 1.7 * index)
            blades[index] = { move = move, drop = drop }
        end
        return function(part: number)
            tint(plates, 0.96 - 0.5 * part * part)
            pillar.Transparency = 0.86 - 0.05 * math.sin(part * 20)
            for index, blade in blades do
                blade.move(20 + 0.6 * math.sin(part * 9 + index))
            end
        end, function()
            tint(plates, 0)
            effects.run(scene, 0.55, function(part: number)
                tint(plates, 0.05 + 0.93 * part)
            end)
            for _, blade in blades do
                effects.run(scene, 0.09, function(part: number)
                    blade.move(20 * (1 - part) - 1.5)
                end)
                blade.drop(0.9)
            end
            effects.fade(pillar, 0.6)
            effects.fade(ground, 0.6)
            effects.fadeAll(edge, 0.6)
            shapes.shock(scene, center, act.reach + 34, 0.5, 1.4)
            effects.flash(scene, center + Vector3.yAxis * 12, 60, 6, 0.5)
            kit.quake(center, act.reach + 60, 1.2)
        end
    end

    -- One sword that falls where the player was.
    local function falling(act: any)
        local scene, center = act.scene, act.frame.Position
        local area = shapes.circle(scene, center, act.reach)
        local move, drop = sword(scene, center, 9, center.X + center.Z)
        return function(part: number)
            area.show(part)
            move(30 * (1 - part * part))
        end, function()
            area.strike()
            move(-1.6)
            drop(0.7)
            shapes.shock(scene, center, act.reach, 0.25, 0.6)
            shapes.rubble(scene, center, 6, act.reach * 0.4, 16)
            tools.sparks(scene, center + Vector3.yAxis * 0.5, 14, 20)
            kit.quake(center, act.reach * 3, 0.4)
        end
    end

    local attacks: Drawings = {
        CrownCut = tools.cut("WeaponGlow", 1, 2, 5, 2.4, 0.13), CrownReturn = tools.cut("WeaponGlow", -1, -10, 4, 2.4, 0.12),
        CrownFall = tools.lights("WeaponGlow", "Chest"), CrownLunge = tools.rush("WeaponGlow", 0.35, 5, 2.2),
        CrownBlades = tools.lights("CrestGlow"), CrownEclipse = sun, CrownPulse = sun,
        CrownJudgment = tools.lights("WeaponGlow", "CrestGlow"), CrownVerdict = tools.lights("WeaponGlow", "Chest"),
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
        CrownBlades = falling, CrownJudgment = judgment, CrownVerdict = judgment,
        CrownFall = tools.burstRing(12, 5, 0.2, function(scene: any, center: Vector3, reach: number)
            shapes.pillar(scene, center, reach * 0.35, 24, 0.35)
            shapes.rubble(scene, center, 14, reach * 0.7, 22)
            tools.sparks(scene, center + Vector3.yAxis * 0.5, 40, 26)
            kit.quake(center, reach + 25, 1.1)
        end),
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
