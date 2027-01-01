--!strict
-- Fire, lightning and ice for the attacks of the three powers. Each gathers at the hands, strikes, and leaves smoke, sparks
-- or cold on the hands and a few marks on the floor for a moment. Built from parts and engine textures, so it
-- needs no uploaded assets. It only draws: SkillLook says what, and the server decides what is hit.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Aftermath = require(script.Parent.Aftermath)
local EffectKit = require(script.Parent.EffectKit)
local MotionMath = require(script.Parent.MotionMath)
local SkillLook = require(script.Parent.SkillLook)

local FIRE, SPARKS, SMOKE, GLINT = EffectKit.FIRE, EffectKit.SPARKS, EffectKit.SMOKE, EffectKit.GLINT
local FEET = 2.9
local FADE = 0.55
-- The smoke picture thins out toward its edge, so a patch is drawn larger than the mark.
local PUFF = 1.4
-- The color of dust, as under the enemies' feet.
local DUST = ColorSequence.new(Color3.fromRGB(122, 112, 118))
-- A bolt touches whoever stands this close to its line.
local LANE_WIDTH = 2.5
-- Blows that lift dust, and how far from their middle.
local HEAVY: { [string]: number } = { FlameSkill3 = 4, FlameUltimate = 7, LightningUltimate = 3, FrostUltimate = 5 }
-- The last mark begins within half a second and is gone after four more.
local LONGEST_MARK = 4.5
local HANDS = { "LeftHand", "RightHand", "Left Arm", "Right Arm" }

-- One use of a skill. Everything it makes goes in `folder`, so stopping it removes all of it.
type Cast = {
    look: SkillLook.Look,
    core: Color3,
    main: Color3,
    character: Model,
    root: BasePart,
    aim: Vector3,
    folder: Folder,
    alive: boolean,
    reduced: boolean,
    -- Called every frame with the time since it was added, until it returns true.
    jobs: { EffectKit.Job },
    link: RBXScriptConnection?,
}

local rgb, after, tween, everyFrame, run = EffectKit.rgb, EffectKit.after, EffectKit.tween, EffectKit.everyFrame, EffectKit.run
local easeOut, addPart, fade, burst, stream = EffectKit.easeOut, EffectKit.addPart, EffectKit.fade, EffectKit.burst, EffectKit.stream
local runner, flash, strut, floorRing, growRing = EffectKit.runner, EffectKit.flash, EffectKit.strut, EffectKit.floorRing, EffectKit.growRing
local fadeAll, disc, bolt, spike = EffectKit.fadeAll, EffectKit.disc, EffectKit.bolt, EffectKit.spike

local function floorUnder(cast: Cast, position: Vector3): Vector3
    return Vector3.new(position.X, cast.root.Position.Y - FEET, position.Z)
end

-- Calls `act` with a part that follows each hand for `seconds`.
local function atHands(cast: Cast, seconds: number, act: (holder: Part) -> ())
    for _, name in HANDS do
        local hand = cast.character:FindFirstChild(name)
        if hand and hand:IsA("BasePart") then
            -- A part of its own, so nothing is left on the character.
            local holder = addPart(cast, Vector3.one * 0.3, hand.CFrame, cast.main, 1)
            everyFrame(cast, function(age)
                if hand.Parent then
                    holder.CFrame = hand.CFrame
                end
                return age > seconds
            end)
            act(holder)
        end
    end
end

-- Energy gathering at the hands until the strike.
local function gather(cast: Cast, texture: string)
    atHands(cast, cast.look.strikeAt, function(holder)
        stream(cast, holder, cast.look.strikeAt, 70, { texture = texture, count = 0, size = 0.9, speed = 3, life = 0.25 })
    end)
end

-- What is still on the hands after the strike: smoke that rises, cold that sinks, or a last crackle.
local function cool(cast: Cast, kind: Aftermath.Kind)
    atHands(cast, 0.8, function(holder)
        if kind == "Crack" then
            stream(cast, holder, 0.4, 26, { texture = GLINT, count = 0, size = 0.5, speed = 7, life = 0.2 })
        elseif kind == "Frost" then
            stream(cast, holder, 0.5, 14, { texture = SMOKE, count = 0, size = 0.9, speed = 1, life = 0.6, rise = -5, glow = 0.3 })
        else
            stream(cast, holder, 0.5, 14, { texture = SMOKE, count = 0, size = 0.9, speed = 1, life = 0.6, rise = 6, glow = 0, colors = DUST })
        end
    end)
end

local function dropMark(mark: Folder)
    mark:Destroy()
end
-- The marks of everybody on this screen.
local marks: Aftermath.Shelf<Folder> = Aftermath.shelf(Aftermath.MOST, dropMark)

-- The floor below a point, or nothing beside an edge. Nobody's body counts as floor.
local function findFloor(ignored: { Instance }, position: Vector3): Vector3?
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignored
    params.RespectCanCollide = true
    local found = Workspace:Raycast(position + Vector3.yAxis, Vector3.yAxis * -7, params)
    return if found and found.Normal.Y > 0.95 then found.Position else nil
end

local function bodies(cast: Cast): { Instance }
    local ignored: { Instance } = { cast.folder, cast.character }
    local enemies = Workspace:FindFirstChild("Enemies")
    if enemies then
        table.insert(ignored, enemies)
    end
    for _, player in Players:GetPlayers() do
        if player.Character then
            table.insert(ignored, player.Character)
        end
    end
    return ignored
end

-- A flat piece of a mark. Its top is at Aftermath.TOP over the floor, or `under` studs lower.
local function flat(mark: Folder, cast: Cast, frame: CFrame, wide: number, long: number, color: Color3, transparency: number, under: number?): Part
    local thick = Aftermath.TOP - 0.005
    local part = addPart(cast, Vector3.new(wide, thick, long), frame * CFrame.new(0, thick / 2 + 0.005 - (under or 0), 0),
        color, 1, Enum.Material.SmoothPlastic)
    part.Parent = mark
    if transparency < 1 then
        tween(part, 0.15, { Transparency = transparency }, Enum.EasingStyle.Sine)
    end
    return part
end

-- A soft, ragged patch: a puff of smoke laid on the floor. A flat disc looks like a hole.
local function patch(mark: Folder, cast: Cast, frame: CFrame, size: number, color: Color3, transparency: number, under: number): Decal
    local board = flat(mark, cast, frame, size * PUFF, size * PUFF, color, 1, under)
    local picture = Instance.new("Decal")
    picture.Face = Enum.NormalId.Top
    picture.Texture = SMOKE
    picture.Color3 = color
    picture.Transparency = 1
    picture.Parent = board
    tween(picture, 0.12, { Transparency = transparency }, Enum.EasingStyle.Sine)
    return picture
end

local function drawMark(cast: Cast, trace: Aftermath.Trace, spot: Aftermath.Mark, ground: Vector3)
    local mark = Instance.new("Folder")
    mark.Name = trace.kind
    mark.Parent = cast.folder
    -- Also when the whole attack is taken away at once.
    mark.Destroying:Connect(function()
        marks.remove(mark)
    end)
    marks.add(mark)
    local color, size, stays = rgb(Aftermath.COLORS[trace.kind]), spot.size, trace.stays
    local frame = CFrame.new(ground) * CFrame.Angles(0, spot.turn, 0)
    local parts: { any } = {}
    if trace.kind == "Scorch" then
        -- Three uneven patches, and a glow in the middle that goes out.
        for index, share in { 1, 0.75, 0.6 } do
            local aside = CFrame.Angles(0, index * 2.1, 0) * CFrame.new(size * 0.14 * (index - 1), 0, 0)
            table.insert(parts, patch(mark, cast, frame * aside, size * share, color, 0.15, index * 0.003))
        end
        local ember = patch(mark, cast, frame, size * 0.7, cast.main, 0.2, 0)
        after(cast, 0.15, function()
            tween(ember, 0.9, { Transparency = 1 }, Enum.EasingStyle.Sine)
        end)
        if not cast.reduced then
            stream(cast, parts[1].Parent :: Part, stays * 0.6, 5, { texture = SPARKS, count = 0, size = 0.3, speed = 2.5, life = 1, rise = 2 })
        end
    elseif trace.kind == "Crack" then
        -- The light in it goes out first.
        local function line(from: Vector3, to: Vector3)
            local middle = frame * CFrame.lookAt(from:Lerp(to, 0.5), to)
            local part = flat(mark, cast, middle, 0.26, (to - from).Magnitude, cast.core, 0.1)
            part.Material = Enum.Material.Neon
            tween(part, 0.7, { Color = color }, Enum.EasingStyle.Sine)
            table.insert(parts, part)
        end
        -- Every crack runs its own way: a bent line of four pieces, and a short branch to a changing side.
        local half = size * 0.8
        local last = Vector3.new(0, 0, -half)
        local glow = patch(mark, cast, frame, size * 1.6, cast.main, 0.3, 0.003)
        after(cast, 0.15, function()
            tween(glow, 0.9, { Transparency = 1 }, Enum.EasingStyle.Sine)
        end)
        for piece = 1, 4 do
            local side = if piece % 2 == 0 then 1 else -1
            local to = Vector3.new(side * half * (0.1 + math.random() * 0.25), 0, half * (piece / 2 - 1))
            line(last, to)
            if piece < 4 and math.random() < 0.7 then
                line(to, to + Vector3.new(side * half * (0.3 + math.random() * 0.4), 0, half * (math.random() - 0.3) * 0.6))
            end
            last = to
        end
        if not cast.reduced then
            stream(cast, parts[2], 0.5, 12, { texture = GLINT, count = 0, size = 0.4, speed = 5, life = 0.3 })
        end
    else
        -- A thin patch with a star of ice on it.
        for index = 1, 2 do
            table.insert(parts, patch(mark, cast, frame * CFrame.Angles(0, index * 1.7, 0), size * 1.2, color, 0.35, index * 0.003))
        end
        for arm = 0, 2 do
            table.insert(parts, flat(mark, cast, frame * CFrame.Angles(0, arm * math.pi / 3, 0), 0.14, size * 0.92, color, 0.35))
        end
        if not cast.reduced then
            stream(cast, parts[1].Parent :: Part, stays * 0.6, 4, { texture = GLINT, count = 0, size = 0.35, speed = 1, life = 0.9, rise = 1 })
        end
    end
    after(cast, stays - FADE, function()
        fadeAll(parts, FADE)
        after(cast, FADE, function()
            mark:Destroy()
        end)
    end)
end

-- Lays the marks of an attack that struck now.
local function leaveMarks(cast: Cast, name: string, center: Vector3, hops: { Vector3 })
    local function level(position: Vector3): any
        return floorUnder(cast, position)
    end
    local floors: { any } = {}
    for _, hop in hops do
        table.insert(floors, level(hop))
    end
    local trace = Aftermath.plan(name, level(cast.root.Position), cast.aim :: any, level(center), floors :: any, function(): number
        return math.random()
    end)
    if not trace then
        return
    end
    cool(cast, trace.kind)
    local ignored = bodies(cast)
    local wait = if trace.late then math.max(cast.look.lasts - 0.4, 0) else 0
    for _, spot in trace.marks do
        after(cast, wait + spot.delay, function()
            local ground = findFloor(ignored, spot.at :: any)
            if ground then
                drawMark(cast, trace, spot, ground)
            end
        end)
    end
end

-- Dust that a heavy blow lifts. Low, thin and short, so a warning stays readable through it.
local function dust(cast: Cast, center: Vector3, radius: number)
    for index = 1, 5 do
        local angle = index / 5 * 2 * math.pi
        local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
        burst(cast, center + out * radius + Vector3.yAxis * 0.4, {
            texture = SMOKE, count = 4, size = 2.4, speed = 9, life = 0.7, spread = 30, direction = out, colors = DUST, glow = 0.05,
        })
    end
end

local function forward(cast: Cast, distance: number, height: number): Vector3
    return cast.root.Position + cast.aim * distance + Vector3.yAxis * height
end

-- A wave of fire that rolls along the lane and leaves it burning.
local function hearthstep(cast: Cast)
    -- The lane burns where it was laid, so it keeps the direction of this moment.
    local look, seconds, aim = cast.look, 0.3, cast.aim
    local start = floorUnder(cast, forward(cast, 1, 0))
    local side = aim:Cross(Vector3.yAxis)
    flash(cast, forward(cast, 3, 1), 18, 2.5, 0.35)
    burst(cast, forward(cast, 1.5, 0), { texture = FIRE, count = 16, size = 2.2, speed = 30, life = 0.45, spread = 16, direction = aim })
    for lane = -1, 1 do
        runner(cast, seconds, 120, { texture = FIRE, count = 0, size = 2.6, speed = 5, life = 0.6, rise = 12 }, function(part)
            return start + aim * (look.size * easeOut(part)) + side * lane + Vector3.yAxis
        end)
    end
    runner(cast, seconds, 90, { texture = SPARKS, count = 0, size = 0.6, speed = 16, life = 0.6, rise = -16 }, function(part)
        return start + aim * (look.size * easeOut(part)) + Vector3.yAxis
    end)
    -- The burning ground grows with the wave. Its dashed edge marks it as the player's.
    local strip = addPart(cast, Vector3.new(3, 0.05, 0.1), CFrame.lookAt(start, start + aim), cast.main, 0.6)
    tween(strip, seconds, { Size = Vector3.new(3, 0.05, look.size), CFrame = strip.CFrame * CFrame.new(0, 0, -look.size / 2) }, Enum.EasingStyle.Cubic)
    stream(cast, strip, look.lasts, 90, { texture = FIRE, count = 0, size = 1.7, speed = 3, life = 0.8, spread = 18, rise = 5 })
    stream(cast, strip, look.lasts, 14, { texture = SPARKS, count = 0, size = 0.4, speed = 6, life = 1, spread = 25, rise = 4 })
    local edges: { Part } = {}
    for step = 1, 5 do
        for _, edge in { -1.6, 1.6 } do
            local spot = start + aim * ((step - 0.5) * look.size / 5) + side * edge
            local dash = addPart(cast, Vector3.new(0.2, 0.07, 1.3), CFrame.lookAt(spot, spot + aim), cast.main, 1)
            table.insert(edges, dash)
            after(cast, step * 0.04, function()
                tween(dash, 0.25, { Transparency = 0.2 }, Enum.EasingStyle.Sine)
            end)
        end
    end
    after(cast, look.lasts, function()
        fade(strip, FADE)
        fadeAll(edges, FADE)
    end)
end

-- A wall of fire that swirls out from the player to the edge of the ring.
local function pyreRing(cast: Cast)
    local look, center = cast.look, floorUnder(cast, cast.root.Position)
    local outline = floorRing(cast, center, look.size, 28, 0.35, cast.main, 0.3)
    growRing(outline, center, 0.2, look.strikeAt)
    after(cast, look.strikeAt, function()
        fadeAll(outline, 0.7)
        flash(cast, center + Vector3.yAxis * 2, 28, 3.5, 0.5)
        local glow = disc(cast, center, 1, cast.main, 0.68)
        tween(glow, 0.42, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Cubic)
        fade(glow, 0.9)
        local spokes = if cast.reduced then 8 else 16
        for index = 1, spokes do
            local angle = index / spokes * 2 * math.pi
            runner(cast, 0.42, 75, { texture = FIRE, count = 0, size = 3, speed = 5, life = 0.55, rise = 12 }, function(part)
                local out, turn = 1.5 + (look.size - 2) * easeOut(part), angle + easeOut(part) * 0.8
                return center + Vector3.new(math.cos(turn) * out, 0.9, math.sin(turn) * out)
            end)
        end
        burst(cast, center + Vector3.yAxis * 1.5, { texture = SPARKS, count = 50, size = 0.7, speed = 42, life = 0.8, rise = -16 })
    end)
end

-- A marked circle that closes for a second, then one heavy column of fire.
local function ashenVerdict(cast: Cast, center: Vector3)
    local look = cast.look
    local floor = floorUnder(cast, center)
    local outline = floorRing(cast, floor, look.size, 36, 0.5, cast.main, 0.15)
    growRing(outline, floor, 0.7, 0.35)
    local count = 24
    local closing = floorRing(cast, floor, look.size * 0.96, count, 0.3, cast.core, 0.25)
    run(cast, look.strikeAt, function(part)
        -- Steady, so the moment it lands can be read, with a slow turn.
        local radius = look.size * 0.96 * (1 - part * 0.93)
        for index, dash in closing do
            local frame = CFrame.new(floor) * CFrame.Angles(0, index / count * 2 * math.pi + part * 1.2, 0)
            dash.CFrame = frame * CFrame.new(0, 0.04, -radius)
            dash.Size = Vector3.new(2 * math.pi * radius / count * 0.72, 0.06, 0.3)
        end
    end)
    local embers = addPart(cast, Vector3.new(look.size * 1.3, 0.1, look.size * 1.3), CFrame.new(floor), cast.main, 1)
    stream(cast, embers, look.strikeAt + 0.6, 60, { texture = SPARKS, count = 0, size = 0.6, speed = 9, life = 1, spread = 10, rise = 8 })
    after(cast, look.strikeAt, function()
        fadeAll(outline, 0.9)
        fadeAll(closing, 0.2)
        local upright = CFrame.Angles(0, 0, math.pi / 2)
        for index, width in { 5, 9 } do
            local clear = if index == 1 then 0.1 else 0.6
            local column = addPart(cast, Vector3.new(1, 1, 1), CFrame.new(floor) * upright, if index == 1 then cast.core else cast.main, clear)
            column.Shape = Enum.PartType.Cylinder
            run(cast, 0.85, function(part)
                local tall = 34 * easeOut(math.min(part / 0.25, 1))
                local wide = width * easeOut(math.min(part / 0.2, 1)) * (1 - 0.92 * MotionMath.smooth((part - 0.3) / 0.7))
                column.Size = Vector3.new(math.max(tall, 0.1), wide, wide)
                column.CFrame = CFrame.new(floor + Vector3.yAxis * tall / 2) * upright
                column.Transparency = clear + (1 - clear) * MotionMath.smooth((part - 0.55) / 0.45)
            end, function()
                column:Destroy()
            end)
        end
        local scorch = disc(cast, floor, 2, cast.main, 0.68)
        tween(scorch, 0.4, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Cubic)
        fade(scorch, 1.2)
        flash(cast, floor + Vector3.yAxis * 4, 50, 4.5, 0.7)
        -- Fire that winds up around the column, and fire that rolls out over the floor.
        for index = 1, 3 do
            runner(cast, 0.6, 110, { texture = FIRE, count = 0, size = 3.4, speed = 5, life = 0.6, rise = 8 }, function(part)
                local turn = index / 3 * 2 * math.pi + part * 7
                return floor + Vector3.new(math.cos(turn) * 4, 1 + part * 20, math.sin(turn) * 4)
            end)
        end
        local spokes = if cast.reduced then 6 else 12
        for index = 1, spokes do
            local angle = index / spokes * 2 * math.pi
            runner(cast, 0.45, 60, { texture = FIRE, count = 0, size = 3.4, speed = 5, life = 0.7, rise = 11 }, function(part)
                local out, turn = 2 + (look.size - 4) * easeOut(part), angle + part * 0.6
                return floor + Vector3.new(math.cos(turn) * out, 1, math.sin(turn) * out)
            end)
        end
        burst(cast, floor + Vector3.yAxis * 2, { texture = SPARKS, count = 70, size = 0.9, speed = 56, life = 1.1, rise = -20 })
        burst(cast, floor + Vector3.yAxis * 3, { texture = SMOKE, count = 14, size = 6, speed = 12, life = 1.4, rise = 6, glow = 0, colors = ColorSequence.new(Color3.fromRGB(70, 44, 40)) })
    end)
end

-- A spear of ice that flies down the lane, and a puff of cold on everybody it passes.
local function frostShard(cast: Cast, targets: { vector })
    local seconds, reach = 0.17, cast.look.size
    local function place(): CFrame
        return CFrame.lookAlong(forward(cast, 0, 0.6), cast.aim)
    end
    local pieces: { { part: Part, frame: CFrame } } = {}
    local function piece(size: Vector3, frame: CFrame, color: Color3, transparency: number)
        local part = addPart(cast, size, place() * frame, color, transparency, Enum.Material.Glass)
        table.insert(pieces, { part = part, frame = frame })
    end
    piece(Vector3.new(0.34, 0.34, 3.4), CFrame.Angles(0, 0, math.pi / 4), cast.core, 0.05)
    piece(Vector3.new(0.62, 0.62, 1.7), CFrame.new(0, 0, 0.5), cast.main, 0.3)
    piece(Vector3.new(0.2, 0.2, 1.3), CFrame.new(0.5, 0.15, 1.3) * CFrame.Angles(0, 0.2, 0.6), cast.core, 0.15)
    piece(Vector3.new(0.2, 0.2, 1.1), CFrame.new(-0.45, -0.2, 1.5) * CFrame.Angles(0, -0.2, 0.3), cast.core, 0.15)
    local function at(part: number): CFrame
        return place() * CFrame.new(0, 0, -1.5 - (reach - 1.5) * part)
    end
    run(cast, seconds, function(part)
        local frame = at(part) * CFrame.Angles(0, 0, part * 5)
        for _, one in pieces do
            one.part.CFrame = frame * one.frame
        end
    end, function()
        for _, one in pieces do
            one.part:Destroy()
        end
        local tip = at(1).Position
        burst(cast, tip, { texture = GLINT, count = 18, size = 0.8, speed = 20, life = 0.45, rise = -12 })
        burst(cast, tip, { texture = SMOKE, count = 6, size = 2, speed = 8, life = 0.6, glow = 0.3 })
        flash(cast, tip, 12, 1.6, 0.25)
    end)
    runner(cast, seconds, 120, { texture = SMOKE, count = 0, size = 1.1, speed = 1.5, life = 0.5, rise = -2, glow = 0.3 }, function(part)
        return at(part).Position
    end)
    runner(cast, seconds, 90, { texture = GLINT, count = 0, size = 0.6, speed = 3, life = 0.5, rise = -6 }, function(part)
        return at(part).Position
    end)
    flash(cast, at(0).Position, 14, 1.8, 0.2)
    for _, passed in SkillLook.inLane(cast.root.Position :: any, cast.aim :: any, targets, reach, LANE_WIDTH) do
        after(cast, seconds * passed.share, function()
            burst(cast, passed.at :: any, { texture = SMOKE, count = 8, size = 2.2, speed = 9, life = 0.5, glow = 0.3 })
            burst(cast, passed.at :: any, { texture = GLINT, count = 14, size = 0.9, speed = 18, life = 0.45, rise = -14 })
        end)
    end
end

-- The way of the dash as a live bolt: it hangs between the start and the body, then thins away.
local function voltDash(cast: Cast)
    local start, aim = forward(cast, 0, 0), cast.aim
    for index, height in { -0.6, 0.9 } do
        local first = true
        bolt(cast, function()
            -- The bends are made for the whole way, because at first both ends are the same.
            if first then
                first = false
                return start, start + aim * cast.look.size
            end
            return start + Vector3.yAxis * height, cast.root.Position + Vector3.yAxis * height
        end, 0.3 - index * 0.06, 0.9, 0.46)
    end
    burst(cast, start, { texture = GLINT, count = 20, size = 1.2, speed = 18, life = 0.4 })
    flash(cast, start, 16, 2.5, 0.2)
    runner(cast, 0.3, 120, { texture = GLINT, count = 0, size = 0.9, speed = 6, life = 0.45 }, function()
        return cast.root.Position
    end)
    after(cast, 0.28, function()
        burst(cast, cast.root.Position, { texture = GLINT, count = 24, size = 1.3, speed = 24, life = 0.4 })
        flash(cast, cast.root.Position, 16, 2.5, 0.25)
    end)
end

-- One thin bolt that shoots out behind a bright tip. It stays on the player and the camera until it is gone.
local function staticNeedle(cast: Cast)
    local function place(): CFrame
        return CFrame.lookAlong(forward(cast, 0, 0.6), cast.aim)
    end
    -- From here on everything is measured from `place`, where forward is -Z.
    local near, far = Vector3.zAxis * -1.5, Vector3.zAxis * -cast.look.size
    local start = place()
    local needle = strut(cast, start * near, start * near, 0.22, cast.core, 0)
    local halo = strut(cast, start * near, start * near, 0.7, cast.main, 0.5)
    run(cast, 0.36, function(part)
        local tip = near:Lerp(far, easeOut(math.min(part / 0.3, 1)))
        local tail = near:Lerp(far, MotionMath.smooth((part - 0.45) / 0.55) * 0.9)
        local thin = 1 - MotionMath.smooth((part - 0.4) / 0.6)
        local length = math.max((tip - tail).Magnitude, 0.05)
        local frame = place() * CFrame.new(tail:Lerp(tip, 0.5))
        needle.Size, needle.CFrame = Vector3.new(0.05 + 0.2 * thin, 0.05 + 0.2 * thin, length), frame
        halo.Size, halo.CFrame = Vector3.new(0.1 + 0.65 * thin, 0.1 + 0.65 * thin, length), frame
        halo.Transparency = 1 - 0.5 * thin
    end, function()
        needle:Destroy()
        halo:Destroy()
    end)
    bolt(cast, function()
        return place() * near, place() * far
    end, 0.13, 1, 0.32)
    runner(cast, 0.11, 260, { texture = GLINT, count = 0, size = 0.9, speed = 5, life = 0.45 }, function(part)
        return place() * near:Lerp(far, easeOut(part))
    end)
    after(cast, 0.09, function()
        -- The sparks stay on the tip for as long as the bolt shows.
        runner(cast, 0.2, 130, { texture = GLINT, count = 0, size = 1.3, speed = 22, life = 0.35 }, function()
            return place() * far
        end)
        flash(cast, place() * far, 16, 3, 0.25)
    end)
    flash(cast, start * near, 16, 2.5, 0.2)
end

-- Jumps from enemy to enemy. With nobody in reach it only crackles in front of the hands.
local function chainFlash(cast: Cast, hops: { Vector3 })
    local from = forward(cast, 1.5, 0.6)
    burst(cast, from, { texture = GLINT, count = 18, size = 1.2, speed = 20, life = 0.4 })
    flash(cast, from, 16, 2.5, 0.2)
    if #hops == 0 then
        for index = -1, 1 do
            bolt(cast, function()
                -- Wide and rising, because the camera sits behind the player and the body would hide a narrow fan.
                local rise = if index == 0 then 3 else 1
                return forward(cast, 1.5, 0.6), forward(cast, 11, rise) + cast.aim:Cross(Vector3.yAxis) * index * 6
            end, 0.2, 1, 0.3)
        end
        return
    end
    for index, target in hops do
        -- The first bolt leaves the hands, wherever they are by now.
        local function ends(): (Vector3, Vector3)
            return if index == 1 then forward(cast, 1.5, 0.6) else hops[index - 1], target
        end
        after(cast, (index - 1) * 0.11, function()
            for _ = 1, 2 do
                bolt(cast, ends, 0.28 - index * 0.04, 0.9, 0.24)
            end
            burst(cast, target, { texture = GLINT, count = 28 - index * 6, size = 1.4, speed = 22, life = 0.5 })
            flash(cast, target, 16, 3.5 - index * 0.7, 0.25)
        end)
    end
end

-- Parts that follow the body until the cast ends. `place` gives their spot around it.
local function aura(cast: Cast, count: number, make: (index: number) -> Part, place: (index: number, age: number) -> CFrame): { Part }
    local parts: { Part } = {}
    for index = 1, count do
        table.insert(parts, make(index))
    end
    everyFrame(cast, function(age)
        for index, part in parts do
            part.CFrame = cast.root.CFrame * place(index, age)
        end
        return false
    end)
    return parts
end

-- Ribbons of light that circle the body.
local function stormstride(cast: Cast)
    local look, floor = cast.look, floorUnder(cast, cast.root.Position)
    local ring = floorRing(cast, floor, 6, 18, 0.35, cast.main, 0.1)
    growRing(ring, floor, 0.15, 0.4)
    fadeAll(ring, 0.8)
    flash(cast, cast.root.Position, 24, 3, 0.45)
    burst(cast, cast.root.Position, { texture = GLINT, count = 40, size = 1.3, speed = 26, life = 0.6 })
    for index = 1, 5 do
        local angle = index / 5 * 2 * math.pi
        local sky, ground = cast.root.Position + Vector3.yAxis * 9, floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 4
        bolt(cast, function()
            return sky, ground
        end, 0.18, 1, 0.34)
    end
    local spin = if cast.reduced then 2.5 else 7
    local trails: { Trail } = {}
    local carriers = aura(cast, 5, function(index)
        local carrier = addPart(cast, Vector3.one * 0.1, cast.root.CFrame, cast.core, 1)
        local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
        top.Position, bottom.Position = Vector3.yAxis * 0.26, Vector3.yAxis * -0.26
        top.Parent, bottom.Parent = carrier, carrier
        local trail = Instance.new("Trail")
        trail.Attachment0, trail.Attachment1 = top, bottom
        trail.Color = if index % 2 == 0 then ColorSequence.new(cast.core, cast.main) else ColorSequence.new(cast.main)
        trail.LightEmission = 1
        trail.LightInfluence = 0
        trail.FaceCamera = true
        trail.Lifetime = 0.38
        trail.MinLength = 0.05
        trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
        trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 1) })
        trail.Parent = carrier
        table.insert(trails, trail)
        return carrier
    end, function(index, age)
        local way = if index % 2 == 0 then -1 else 1
        local turn = age * spin * way + index * 1.9
        local height = -2.2 + (index - 1) * 1.1 + math.sin(age * 2.6 + index * 1.7) * 0.7
        local out = 0.6 + 2 * easeOut(math.min(age / 0.4, 1)) + math.sin(age * 3.1 + index) * 0.25
        return CFrame.Angles(0, turn, 0) * CFrame.new(0, height, -out)
    end)
    for _, index in { 2, 4 } do
        stream(cast, carriers[index], look.lasts, 40, { texture = GLINT, count = 0, size = 0.8, speed = 3, life = 0.5 })
    end
    after(cast, look.lasts, function()
        -- The ribbons run out behind themselves.
        for _, trail in trails do
            trail.Enabled = false
        end
    end)
end

-- Frozen ground: a ring, a six-sided lattice inside it, ice around the edge and drifting snow.
local function rimeField(cast: Cast, center: Vector3)
    local look, floor = cast.look, floorUnder(cast, center)
    local ring = floorRing(cast, floor, look.size, 24, 0.4, cast.core, 0.1)
    growRing(ring, floor, 0.1, 0.5)
    local lines: { Part } = {}
    for index = 1, 6 do
        local a, b = index / 6 * 2 * math.pi, (index + 1) / 6 * 2 * math.pi
        local function corner(angle: number, share: number): Vector3
            return floor + Vector3.new(math.cos(angle) * look.size * share, 0.05, math.sin(angle) * look.size * share)
        end
        for order, pair in { { corner(a, 0.12), corner(a, 0.94) }, { corner(a, 0.55), corner(b, 0.55) } } do
            -- Each line of frost creeps out from its first end.
            local from: Vector3, to: Vector3 = pair[1], pair[2]
            local length = (to - from).Magnitude
            local line = strut(cast, from, to, 0.18, cast.main, 0.2)
            local final = line.CFrame
            line.Size, line.CFrame = Vector3.new(0.18, 0.05, 0.05), final * CFrame.new(0, 0, length / 2)
            table.insert(lines, line)
            after(cast, (order - 1) * 0.22, function()
                tween(line, 0.4, { Size = Vector3.new(0.18, 0.05, length), CFrame = final }, Enum.EasingStyle.Cubic)
            end)
        end
    end
    local frost = disc(cast, floor, 1, cast.main, 0.78)
    tween(frost, 0.5, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Quint)
    table.insert(lines, frost)
    for index = 1, 12 do
        local angle = index / 12 * 2 * math.pi
        local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
        after(cast, 0.15 + index * 0.03, function()
            spike(cast, floor + out * look.size * 0.93, 1.6 + math.random() * 1.6, out * 0.7, look.lasts - 0.6)
        end)
    end
    -- The rim gets thinner as the time runs out.
    after(cast, 0.55, function()
        for _, dash in ring do
            tween(dash, look.lasts - 0.55, { Size = Vector3.new(dash.Size.X, dash.Size.Y, 0.1) }, Enum.EasingStyle.Linear)
        end
    end)
    burst(cast, floor + Vector3.yAxis, { texture = SMOKE, count = 14, size = 3.5, speed = 24, life = 0.9, glow = 0.05 })
    flash(cast, floor + Vector3.yAxis * 2, 22, 1.4, 0.45)
    local snow = addPart(cast, Vector3.new(look.size * 1.3, 0.1, look.size * 1.3), CFrame.new(floor), cast.main, 1)
    stream(cast, snow, look.lasts, 55, { texture = GLINT, count = 0, size = 0.7, speed = 4, life = 1.4, spread = 25 })
    stream(cast, snow, look.lasts, 8, { texture = SMOKE, count = 0, size = 4, speed = 1.5, life = 1.8, spread = 60, glow = 0.2 })
    after(cast, look.lasts, function()
        fadeAll(ring, FADE)
        fadeAll(lines, FADE)
    end)
end

-- Ice plates that glide in around the body, float there, then drift apart.
local function iceguard(cast: Cast)
    local look = cast.look
    burst(cast, cast.root.Position, { texture = SMOKE, count = 14, size = 3, speed = 10, life = 0.8, glow = 0.3 })
    burst(cast, cast.root.Position, { texture = GLINT, count = 26, size = 1, speed = 18, life = 0.6 })
    flash(cast, cast.root.Position, 18, 2.5, 0.4)
    local plates = aura(cast, 10, function(index)
        local plate = addPart(cast, Vector3.new(1.5, 2.4, 0.14), cast.root.CFrame, if index % 2 == 0 then cast.core else cast.main, 1)
        tween(plate, 0.4, { Transparency = 0.74 }, Enum.EasingStyle.Sine)
        return plate
    end, function(index, age)
        local upper = index > 5
        local arriving = 1 - easeOut(math.min(age / 0.45, 1))
        local leaving = MotionMath.smooth((age - look.lasts) / FADE)
        local turn = (index % 5) / 5 * 2 * math.pi + (if upper then math.pi / 5 else 0) + age * 0.6 - arriving * 1.4
        local out = 2.1 + arriving * 3 + leaving * 2.2 + math.sin(age * 2.2 + index) * 0.08
        local height = (if upper then 1.2 else -1.1) + math.sin(age * 2 + index * 1.3) * 0.12
        return CFrame.Angles(0, turn, 0) * CFrame.new(0, height, -out) * CFrame.Angles((if upper then -0.25 else 0.15) - leaving * 0.8, 0, 0)
    end)
    for _, index in { 1, 7 } do
        stream(cast, plates[index], look.lasts, 14, { texture = GLINT, count = 0, size = 0.7, speed = 3, life = 0.8 })
    end
    after(cast, look.lasts, function()
        burst(cast, cast.root.Position, { texture = GLINT, count = 24, size = 0.9, speed = 14, life = 0.7, rise = -14 })
        fadeAll(plates, FADE)
    end)
end

-- One wave of ice that rolls out from the player and raises spikes as it passes.
local function stillheart(cast: Cast)
    local look, floor = cast.look, floorUnder(cast, cast.root.Position)
    local seconds = 0.5
    flash(cast, floor + Vector3.yAxis * 3, 40, 2.2, 0.6)
    burst(cast, floor + Vector3.yAxis * 2, { texture = GLINT, count = 45, size = 1, speed = 60, life = 0.9 })
    local wave = disc(cast, floor, 1, cast.main, 0.7)
    tween(wave, seconds, { Size = Vector3.new(0.05, look.size * 2, look.size * 2) }, Enum.EasingStyle.Cubic)
    fade(wave, 1.2)
    local ring = floorRing(cast, floor, look.size, 32, 0.6, cast.core, 0)
    for _, dash in ring do
        local final, size = dash.CFrame, dash.Size
        dash.CFrame, dash.Size = final - (final.Position - floor) * 0.9, Vector3.new(size.X * 0.1, size.Y, size.Z)
        tween(dash, seconds, { CFrame = final, Size = size }, Enum.EasingStyle.Cubic)
    end
    fadeAll(ring, 1.2)
    local spokes = if cast.reduced then 6 else 12
    for index = 1, spokes do
        local angle = index / spokes * 2 * math.pi
        runner(cast, seconds, 45, { texture = SMOKE, count = 0, size = 3.4, speed = 3, life = 0.7, rise = 3, glow = 0.15 }, function(part)
            local out, turn = 1 + (look.size - 1.5) * easeOut(part), angle + part * 0.4
            return floor + Vector3.new(math.cos(turn) * out, 0.8, math.sin(turn) * out)
        end)
    end
    local spikes = if cast.reduced then 16 else 34
    for index = 1, spikes do
        -- A sunflower layout: even cover without rows. Each one rises as the wave reaches it.
        local share = math.sqrt((index + 2) / (spikes + 2))
        local angle = index * 2.39996
        local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
        after(cast, seconds * (1 - (1 - share * 0.95) ^ (1 / 3)), function()
            spike(cast, floor + out * look.size * share * 0.95, 1.8 + share * 2.6 + math.random(), out, 0.75)
        end)
    end
end

-- Every cast still on screen, so a defeat or the end of a fight can clear them together.
local casts: { [Cast]: (onlyWindup: boolean?) -> () } = {}

local function stopAll()
    for _, stop in table.clone(casts) do
        stop()
    end
end

-- Draws one skill. The function it returns stops it at once. With `onlyWindup` it leaves a skill that already
-- struck alone, because a stun does not take back fire that is on the floor.
-- `aimNow` is asked every frame, so a skill points where the player looks and not where they looked at the key press.
local function play(
    name: string, character: Model, root: BasePart, aim: Vector3, targets: { vector }, aimNow: (() -> Vector3)?
): (onlyWindup: boolean?) -> ()
    local look = SkillLook.get(name)
    if not look then
        return function() end
    end
    local scene = EffectKit.open("ASCENDSkillEffect", rgb(look.core), rgb(look.main))
    local cast: Cast = {
        look = look, core = scene.core, main = scene.main, character = character, root = root, aim = aim,
        folder = scene.folder, alive = true, reduced = scene.reduced, jobs = scene.jobs, link = nil,
    }
    EffectKit.animate(cast, function()
        if aimNow then
            cast.aim = aimNow()
        end
    end)
    local startedAt = os.clock()
    local function stop(onlyWindup: boolean?)
        if not cast.alive or (onlyWindup and os.clock() - startedAt >= look.strikeAt) then
            return
        end
        casts[cast] = nil
        EffectKit.close(cast)
    end
    casts[cast] = stop

    local isFire, isIce = string.sub(name, 1, 5) == "Flame", string.sub(name, 1, 5) == "Frost"
    gather(cast, if isFire then FIRE elseif isIce then SMOKE else GLINT)
    local origin: any, pressed: any = root.Position, aim
    local center: Vector3, hops: { Vector3 } = root.Position, {}
    if name == "FlameSkill3" then
        pyreRing(cast)
    elseif name == "FlameUltimate" then
        center = SkillLook.areaCenter(origin, pressed, targets, look.size) :: any
        ashenVerdict(cast, center)
    end
    after(cast, look.strikeAt, function()
        local now: any, facing: any = root.Position, cast.aim
        if look.picture == "Shard" then
            frostShard(cast, targets)
        elseif look.picture == "Dash" then
            voltDash(cast)
        elseif look.picture == "Needle" then
            staticNeedle(cast)
        elseif name == "FlameSkill2" then
            hearthstep(cast)
        elseif name == "LightningSkill3" then
            hops = SkillLook.chain(now, facing, targets, 18, look.size) :: any
            chainFlash(cast, hops)
        elseif name == "LightningUltimate" then
            stormstride(cast)
        elseif name == "FrostSkill2" then
            center = SkillLook.areaCenter(now, facing, targets, 18) :: any
            rimeField(cast, center)
        elseif name == "FrostSkill3" then
            iceguard(cast)
        elseif name == "FrostUltimate" then
            stillheart(cast)
        end
        leaveMarks(cast, name, center, hops)
        if HEAVY[name] then
            dust(cast, floorUnder(cast, if name == "FlameUltimate" then center else root.Position), HEAVY[name])
        end
    end)
    -- Long enough for the last particle, then nothing is left behind.
    task.delay(look.strikeAt + look.lasts + LONGEST_MARK, function()
        stop()
    end)
    return stop
end

return table.freeze({ play = play, stopAll = stopAll })
