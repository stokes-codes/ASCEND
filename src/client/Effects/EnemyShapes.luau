--!strict
-- The shapes that enemy attacks are drawn with: marked floors that fill up until the blow, blades of light, cracks, rubble.
-- A marked floor covers exactly the area the server gives. Its solid edge sets it apart from the player's own rings,
-- which are dashed. EnemyTells says which attack uses what.
local EffectKit = require(script.Parent.EffectKit)
local MotionMath = require(script.Parent.MotionMath)

type Scene = EffectKit.Scene
-- `show` takes how much of the warning is over, from 0 to 1. `strike` is the blow.
export type Area = { show: (part: number) -> (), strike: () -> () }

local addPart, everyFrame, fade, tween, strut = EffectKit.addPart, EffectKit.everyFrame, EffectKit.fade, EffectKit.tween, EffectKit.strut
local TINT, EDGE, FRONT = 0.05, 0.1, 0.13
local EDGE_WIDTH = 0.18
local QUIET, LOUD = 0.93, 0.78
local FAN_STEP = 12
local RING_PIECES = 24
local STONE = Color3.fromRGB(70, 64, 78)

local function lie(part: BasePart, from: Vector3, to: Vector3)
    local length = (to - from).Magnitude
    part.Size = Vector3.new(part.Size.X, part.Size.Y, math.max(length, 0.05))
    if length > 1e-3 then
        part.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
    end
end

-- A flat line on the floor.
local function line(scene: Scene, from: Vector3, to: Vector3, width: number, color: Color3, transparency: number): Part
    local part = addPart(scene, Vector3.new(width, 0.06, 0.1), CFrame.new(from), color, transparency)
    lie(part, from, to)
    return part
end

-- The blow: the whole floor lights up for a moment and goes out.
local function spend(tint: { BasePart }, edges: { BasePart })
    for _, part in tint do
        part.Transparency = 0.5
        fade(part, 0.25)
    end
    for _, part in edges do
        fade(part, 0.25)
    end
end

-- Half of a slice of the fan: a flat triangle, so slices meet without a gap and without covering each other.
local function halfSlice(scene: Scene, tip: Vector3, ahead: Vector3, aside: Vector3, length: number, half: number): WedgePart
    local part = Instance.new("WedgePart")
    part.Anchored = true
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Material = Enum.Material.Neon
    part.Color = scene.main
    part.Transparency = QUIET
    part.Size = Vector3.new(0.05, half, length)
    part.CFrame = CFrame.fromMatrix(tip + ahead * (length / 2) + aside * (half / 2), aside:Cross(ahead), aside, ahead)
    part.Parent = scene.folder
    return part
end

-- `frame` stands on the floor and looks where the enemy looks.
local function fan(scene: Scene, frame: CFrame, reach: number, degrees: number): Area
    local pieces = math.max(math.round(degrees / FAN_STEP), 4)
    local slice = math.rad(degrees / pieces)
    local half = reach * math.tan(slice / 2)
    local tint: { BasePart }, edges: { BasePart }, front: { Part } = {}, {}, {}
    local function spot(angle: number, distance: number, height: number): Vector3
        return (frame * CFrame.Angles(0, angle, 0) * CFrame.new(0, height, -distance)).Position
    end
    local start = -math.rad(degrees) / 2
    for index = 1, pieces do
        local turned = frame * CFrame.Angles(0, start + (index - 0.5) * slice, 0)
        for _, side in { -1, 1 } do
            table.insert(tint, halfSlice(scene, (turned * CFrame.new(0, TINT, 0)).Position, turned.LookVector, turned.RightVector * side, reach, half))
        end
        local from, to = start + (index - 1) * slice, start + index * slice
        table.insert(edges, line(scene, spot(from, reach, EDGE), spot(to, reach, EDGE), EDGE_WIDTH, scene.core, 0.1))
        table.insert(front, line(scene, spot(from, 0.1, FRONT), spot(to, 0.1, FRONT), 0.4, scene.main, 0.15))
    end
    for _, side in { -1, 1 } do
        table.insert(edges, line(scene, spot(start * side, 0.6, EDGE), spot(start * side, reach, EDGE), EDGE_WIDTH, scene.core, 0.1))
    end
    return {
        show = function(part)
            for index, piece in front do
                lie(piece, spot(start + (index - 1) * slice, reach * part, FRONT), spot(start + index * slice, reach * part, FRONT))
            end
            for _, piece in tint do
                piece.Transparency = QUIET + (LOUD - QUIET) * part * part
            end
        end,
        strike = function()
            for _, piece in front do
                piece:Destroy()
            end
            spend(tint, edges)
        end,
    }
end

-- A straight path, with arrows that light up one after the other.
local function lane(scene: Scene, frame: CFrame, from: number, reach: number, width: number): Area
    local length = reach - from
    local function spot(aside: number, along: number, height: number): Vector3
        return (frame * CFrame.new(aside, height, -along)).Position
    end
    local tint: { BasePart } = { addPart(scene, Vector3.new(width, 0.05, length), frame * CFrame.new(0, TINT, -(from + reach) / 2), scene.main, QUIET) }
    local half = width / 2
    local edges: { BasePart } = {
        line(scene, spot(-half, from, EDGE), spot(-half, reach, EDGE), EDGE_WIDTH, scene.core, 0.1),
        line(scene, spot(half, from, EDGE), spot(half, reach, EDGE), EDGE_WIDTH, scene.core, 0.1),
        line(scene, spot(-half, reach, EDGE), spot(half, reach, EDGE), EDGE_WIDTH, scene.core, 0.1),
        line(scene, spot(-half, from, EDGE), spot(half, from, EDGE), EDGE_WIDTH, scene.core, 0.1),
    }
    local front = line(scene, spot(-half, from, FRONT), spot(half, from, FRONT), 0.45, scene.main, 0.1)
    local arrows: { { at: number, parts: { Part } } } = {}
    for index = 1, math.floor(length / 2.6) do
        local at = from + index * 2.6 - 0.4
        local parts = {}
        for _, side in { -1, 1 } do
            local arm = line(scene, spot(half * 0.55 * side, at - 1, EDGE), spot(0, at, EDGE), 0.28, scene.main, 0.8)
            table.insert(parts, arm)
            table.insert(edges, arm)
        end
        table.insert(arrows, { at = at, parts = parts })
    end
    return {
        show = function(part)
            local at = from + length * part
            lie(front, spot(-half, at, FRONT), spot(half, at, FRONT))
            tint[1].Transparency = QUIET + (LOUD - QUIET) * part * part
            for _, arrow in arrows do
                for _, piece in arrow.parts do
                    piece.Transparency = 0.8 - 0.75 * MotionMath.smooth((at - arrow.at) / 2 + 0.5)
                end
            end
        end,
        strike = function()
            front:Destroy()
            spend(tint, edges)
        end,
    }
end

local function ringSpot(center: Vector3, radius: number, angle: number, height: number): Vector3
    return center + Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
end

-- A closed line around `center`.
local function ring(scene: Scene, center: Vector3, radius: number, width: number, height: number, color: Color3, transparency: number): { Part }
    local parts = {}
    for index = 1, RING_PIECES do
        local from, to = (index - 1) / RING_PIECES * 2 * math.pi, index / RING_PIECES * 2 * math.pi
        table.insert(parts, line(scene, ringSpot(center, radius, from, height), ringSpot(center, radius, to, height), width, color, transparency))
    end
    return parts
end

local function sizeRing(parts: { Part }, center: Vector3, radius: number, height: number)
    for index, part in parts do
        local from, to = (index - 1) / RING_PIECES * 2 * math.pi, index / RING_PIECES * 2 * math.pi
        lie(part, ringSpot(center, radius, from, height), ringSpot(center, radius, to, height))
    end
end

-- Fills from the middle until it reaches the edge.
local function circle(scene: Scene, center: Vector3, radius: number): Area
    local tint = EffectKit.disc(scene, center + Vector3.yAxis * TINT, radius, scene.main, QUIET - 0.04)
    local fill = EffectKit.disc(scene, center + Vector3.yAxis * (TINT + 0.03), 0.1, scene.main, 0.82)
    local edges: { BasePart } = {}
    for _, part in ring(scene, center, radius, EDGE_WIDTH * 1.4, EDGE, scene.core, 0.1) do
        table.insert(edges, part)
    end
    return {
        show = function(part)
            local across = math.max(radius * 2 * part, 0.1)
            fill.Size = Vector3.new(0.05, across, across)
        end,
        strike = function()
            fill:Destroy()
            spend({ tint }, edges)
        end,
    }
end

-- Turns flat pieces together around `center`, `speed` radians a second, for as long as they exist.
local function spin(scene: Scene, parts: { Part }, center: Vector3, speed: number)
    if scene.reduced then
        return
    end
    local base = CFrame.new(center)
    local places = {}
    for index, part in parts do
        places[index] = base:ToObjectSpace(part.CFrame)
    end
    everyFrame(scene, function(age)
        local turned = base * CFrame.Angles(0, speed * age, 0)
        for index, part in parts do
            part.CFrame = turned * places[index]
        end
        return parts[1].Parent == nil
    end)
end

-- A star drawn in one line: every point is joined to the one `skip` further on.
local function star(scene: Scene, center: Vector3, radius: number, points: number, skip: number, width: number, transparency: number): { Part }
    local parts = {}
    for index = 1, points do
        local from, to = index / points * 2 * math.pi, (index + skip) / points * 2 * math.pi
        table.insert(parts, line(scene, ringSpot(center, radius, from, EDGE), ringSpot(center, radius, to, EDGE), width, scene.main, transparency))
    end
    return parts
end

-- Cracks that run from `center` to the edge. The function it returns opens them up to that share.
local function cracks(scene: Scene, center: Vector3, radius: number, count: number): ({ Part }, (part: number) -> ())
    local parts: { Part }, opens: { number } = {}, {}
    for index = 1, count do
        local angle, at = index / count * 2 * math.pi + (math.random() - 0.5) * 0.3, 0.6
        local from = ringSpot(center, at, angle, EDGE)
        while at < radius - 0.4 do
            at = math.min(at + radius * (0.16 + math.random() * 0.12), radius - 0.2)
            angle += (math.random() - 0.5) * 0.42
            local to = ringSpot(center, at, angle, EDGE)
            local width = 0.12 + 0.42 * (1 - at / radius)
            table.insert(parts, line(scene, from, to, width, scene.main, 1))
            table.insert(opens, at / radius)
            from = to
        end
    end
    return parts, function(part)
        for index, piece in parts do
            piece.Transparency = 1 - 0.9 * MotionMath.smooth((part - opens[index]) * 6 + 0.8)
        end
    end
end

export type Slash = {
    radius: number, thickness: number,
    -- Degrees from the way it looks. Positive is left.
    from: number, to: number,
    height: number, tilt: number, seconds: number, linger: number,
}

-- A blade of light that is drawn from one side to the other, thick in the middle and sharp at its ends.
local function slash(scene: Scene, frame: CFrame, cut: Slash)
    local pieces = 18
    local base = frame * CFrame.new(0, cut.height, 0) * CFrame.Angles(0, 0, math.rad(cut.tilt))
    local step = math.rad(cut.to - cut.from) / pieces
    local spread = 2 * math.tan(math.abs(step) / 2)
    local blades: { { halo: Part, core: Part, wide: number, place: CFrame } } = {}
    for index = 1, pieces do
        local wide = cut.thickness * math.sin(math.pi * (index - 0.5) / pieces) ^ 0.7
        local place = base * CFrame.Angles(0, math.rad(cut.from) + step * (index - 0.5), 0)
        local halo = addPart(scene, Vector3.new(spread * (cut.radius - wide / 2), 0.1, wide), place * CFrame.new(0, 0, -cut.radius + wide / 2), scene.main, 1)
        local core = addPart(scene, Vector3.new(spread * cut.radius, 0.16, wide * 0.3), place * CFrame.new(0, 0, -cut.radius + wide * 0.15), scene.core, 1)
        table.insert(blades, { halo = halo, core = core, wide = wide, place = place })
    end
    local sweep = if scene.reduced then 0 else cut.seconds
    everyFrame(scene, function(age)
        for index, blade in blades do
            local own = age - sweep * index / pieces
            local gone = math.clamp(own / cut.linger, 0, 1)
            -- It thins towards its outer edge while it goes out.
            local wide = math.max(blade.wide * (1 - gone * 0.85), 0.05)
            blade.halo.Transparency = if own < 0 then 1 else 0.35 + 0.65 * gone
            blade.core.Transparency = if own < 0 then 1 else gone * gone
            blade.halo.Size = Vector3.new(spread * (cut.radius - wide / 2), 0.1, wide)
            blade.halo.CFrame = blade.place * CFrame.new(0, 0, -cut.radius + wide / 2)
            blade.core.Size = Vector3.new(spread * cut.radius, 0.16, wide * 0.3)
            blade.core.CFrame = blade.place * CFrame.new(0, 0, -cut.radius + wide * 0.15)
        end
        if age < sweep + cut.linger then
            return false
        end
        for _, blade in blades do
            blade.halo:Destroy()
            blade.core:Destroy()
        end
        return true
    end)
end

-- A ring that runs outward over the floor to `radius` and no further.
local function shock(scene: Scene, center: Vector3, radius: number, seconds: number, width: number)
    local parts = ring(scene, center, 0.5, width, FRONT, scene.core, 0.1)
    EffectKit.run(scene, seconds, function(part)
        sizeRing(parts, center, 0.5 + (radius - 0.5) * EffectKit.easeOut(part), FRONT)
        for _, piece in parts do
            piece.Transparency = 0.1 + 0.9 * part * part
            piece.Size = Vector3.new(width * (1 - 0.7 * part), piece.Size.Y, piece.Size.Z)
        end
    end, function()
        for _, piece in parts do
            piece:Destroy()
        end
    end)
end

-- Stones thrown up from the floor. They fall back and sink in.
local function rubble(scene: Scene, center: Vector3, count: number, spread: number, speed: number)
    for _ = 1, if scene.reduced then math.ceil(count / 3) else count do
        local size = 0.35 + math.random() * 0.8
        local angle, out = math.random() * 2 * math.pi, math.random() * spread
        local from = center + Vector3.new(math.cos(angle) * out, 0.2, math.sin(angle) * out)
        local throw = Vector3.new(math.cos(angle) * speed * 0.35, speed * (0.6 + math.random() * 0.6), math.sin(angle) * speed * 0.35)
        local turn = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
        local stone = addPart(scene, Vector3.new(size, size * 0.7, size * 1.2), CFrame.new(from), STONE, 0, Enum.Material.Slate)
        everyFrame(scene, function(age)
            local place = from + throw * age - Vector3.yAxis * (45 * age * age)
            if place.Y < center.Y - 1 then
                stone:Destroy()
                return true
            end
            stone.CFrame = CFrame.new(place) * CFrame.Angles(turn.X * age, turn.Y * age, turn.Z * age)
            return false
        end)
    end
end

-- A column of light that shoots up and thins away.
local function pillar(scene: Scene, center: Vector3, radius: number, height: number, seconds: number)
    for _, layer in { { 1, 0.72, scene.main }, { 0.55, 0.45, scene.core } } :: { { any } } do
        local wide = radius * 2 * layer[1]
        local part = addPart(scene, Vector3.new(0.1, wide, wide), CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2), layer[3], layer[2])
        part.Shape = Enum.PartType.Cylinder
        EffectKit.run(scene, seconds, function(share)
            local tall = height * EffectKit.easeOut(math.min(share / 0.3, 1))
            local now = math.max(wide * (1 - MotionMath.smooth((share - 0.2) / 0.8)), 0.05)
            part.Size = Vector3.new(math.max(tall, 0.1), now, now)
            part.CFrame = CFrame.new(center + Vector3.yAxis * tall / 2) * CFrame.Angles(0, 0, math.pi / 2)
            part.Transparency = layer[2] + (1 - layer[2]) * share * share
        end, function()
            part:Destroy()
        end)
    end
end

-- A copy of the enemy in light that stays behind where it was.
local function ghost(scene: Scene, model: Model, seconds: number)
    for _, child in model:GetDescendants() do
        if child:IsA("BasePart") and child.Transparency < 0.9 and child.LocalTransparencyModifier < 0.9 then
            local copy = child:Clone()
            copy:ClearAllChildren()
            copy.Anchored = true
            copy.CanCollide = false
            copy.CanQuery = false
            copy.CanTouch = false
            copy.CastShadow = false
            copy.Material = Enum.Material.Neon
            copy.Color = scene.main
            copy.Transparency = 0.6
            copy.CFrame = child.CFrame
            if copy:IsA("MeshPart") then
                copy.TextureID = ""
            end
            copy.Parent = scene.folder
            fade(copy, seconds)
        end
    end
end

-- A great blade of light that hangs point down. The functions it returns put its point somewhere, and let it go out.
local function blade(scene: Scene, length: number): ((point: CFrame, transparency: number) -> (), () -> ())
    local pieces: { { part: BasePart, place: CFrame, clear: number } } = {}
    local function add(size: Vector3, at: Vector3, color: Color3, clear: number)
        table.insert(pieces, { part = addPart(scene, size, CFrame.new(at), color, 1) :: BasePart, place = CFrame.new(at), clear = clear })
    end
    local wide = length * 0.17
    add(Vector3.new(0.16, length * 0.8, wide), Vector3.new(0, length * 0.6, 0), scene.main, 0.4)
    add(Vector3.new(0.26, length * 0.82, wide * 0.28), Vector3.new(0, length * 0.59, 0), scene.core, 0)
    add(Vector3.new(0.6, length * 0.05, length * 0.5), Vector3.new(0, length * 1.02, 0), scene.core, 0.05)
    add(Vector3.new(0.35, length * 0.28, 0.35), Vector3.new(0, length * 1.18, 0), scene.main, 0.2)
    add(Vector3.new(0.7, 0.7, 0.7), Vector3.new(0, length * 1.34, 0), scene.core, 0)
    -- The point: two triangles that meet at the bottom.
    for _, side in { -1, 1 } do
        local tip = Instance.new("WedgePart")
        tip.Anchored, tip.CanCollide, tip.CanQuery, tip.CanTouch, tip.CastShadow = true, false, false, false, false
        tip.Material = Enum.Material.Neon
        tip.Color = scene.main
        tip.Size = Vector3.new(0.16, wide / 2, length * 0.2)
        tip.Transparency = 1
        tip.Parent = scene.folder
        local up, aside = Vector3.yAxis, Vector3.zAxis * side
        table.insert(pieces, {
            part = tip :: BasePart, clear = 0.3,
            place = CFrame.fromMatrix(up * length * 0.1 + aside * wide / 4, aside:Cross(up), aside, up),
        })
    end
    return function(point, transparency)
        for _, piece in pieces do
            piece.part.CFrame = point * piece.place
            piece.part.Transparency = piece.clear + (1 - piece.clear) * transparency
        end
    end, function()
        for _, piece in pieces do
            tween(piece.part, 0.4, { Size = piece.part.Size * Vector3.new(0.2, 1, 0.2) })
            fade(piece.part, 0.4)
        end
    end
end

-- A thin beam that is there at once and dies down.
local function beam(scene: Scene, from: Vector3, to: Vector3, width: number, seconds: number)
    for _, layer in { { 1, 0.5, scene.main }, { 0.35, 0, scene.core } } :: { { any } } do
        local part = strut(scene, from, to, width * layer[1], layer[3], layer[2])
        tween(part, seconds, { Size = Vector3.new(0.05, 0.05, part.Size.Z) }, Enum.EasingStyle.Quad)
        fade(part, seconds)
    end
end

return table.freeze({
    fan = fan, lane = lane, circle = circle, ring = ring, sizeRing = sizeRing, spin = spin, star = star, cracks = cracks,
    slash = slash, shock = shock, rubble = rubble, pillar = pillar, ghost = ghost, blade = blade, beam = beam, line = line,
})
