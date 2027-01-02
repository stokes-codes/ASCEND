--!strict
-- What is around a boss in its farewell (FarewellStage), on this screen only: Cinderlock's chains, Glasscrown's reflections
-- and her crown, the floor and the steps of Riftmason, and the seat, the crown and the daylight of The Uncrowned.
-- The seat, the slabs and the steps are Gemini's models. A model that did not load is left out.
local Workspace = game:GetService("Workspace")

local CutsceneShots = require(script.Parent.CutsceneShots)
local KitLibrary = require(script.Parent.Parent.Art.KitLibrary)
local StalkerAnimator = require(script.Parent.StalkerAnimator)

export type Loose = { part: BasePart, from: CFrame, put: (at: CFrame) -> (), fade: (gone: number) -> () }
-- `loosen` cuts parts from the body, the first one leads. `copy` is another body of the same boss.
export type Body = {
    kind: string, height: number, reduced: boolean,
    loosen: (names: { string }) -> Loose?,
    copy: () -> (Model?, { [string]: BasePart }),
}
type Prop = { begin: (startedAt: number, home: CFrame) -> (), step: (age: number) -> (), settle: () -> (), close: () -> () }
type Farewell = CutsceneShots.Farewell

-- Any time after the end.
local LATER = 1000
local function nothing() end
local NONE: Prop = { begin = nothing, step = nothing, settle = nothing, close = nothing }

local function vector3(p: vector): Vector3
    return Vector3.new(p.x, p.y, p.z)
end

local function newFolder(): Folder
    local folder = Instance.new("Folder")
    folder.Name = "ASCENDFarewell"
    return folder
end

local function setUp(part: BasePart)
    part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
end

-- Cinderlock. They fall off his shoulders, turn a little and are gone.
local DROP_SECONDS, CHAIN_FADE = 0.45, 0.9
local function chains(body: Body, drops: number): Prop
    local home = CFrame.identity
    local fallen: Loose? = nil
    return {
        begin = function(_, at)
            home = at
        end,
        step = function(age)
            if age < drops then
                return
            end
            fallen = fallen or body.loosen({ "Shackles" })
            if fallen then
                local along = math.min((age - drops) / DROP_SECONDS, 1)
                local down = math.max((home:Inverse() * fallen.from).Y - fallen.part.Size.X * 0.14, 0)
                fallen.put(CFrame.new(0, -down * along * along, 0) * fallen.from * CFrame.Angles(0, 0, 0.5 * along))
                fallen.fade(math.clamp((age - drops - DROP_SECONDS) / CHAIN_FADE, 0, 1))
            end
        end,
        settle = function()
            if fallen then
                fallen.fade(1)
            end
        end,
        close = nothing,
    }
end

-- Glasscrown. Where her reflections stand, in the order they bow, and how clear glass is.
local PLACES = { Vector3.new(-7.6, 0, -1.6), Vector3.new(5, 0, 6), Vector3.new(-5, 0, 6), Vector3.new(7.6, 0, -1.6) }
local CLEAR = 0.45
-- The share of a bow after which a reflection starts to go dark.
local BOWED = 0.55
-- Where she holds the crown, from her feet.
local HELD = CFrame.new(-1.3, 6.6, -3.4) * CFrame.Angles(math.rad(-24), 0, 0)
local SHARDS, FALL, FLOOR = 22, 30, 0.12
local SHARD_COLORS = { Color3.fromRGB(226, 220, 240), Color3.fromRGB(255, 150, 206), Color3.fromRGB(196, 190, 220) }

type Reflection = { model: Model, parts: { [BasePart]: number }, bowsAt: number, bows: boolean }
type Shard = { part: BasePart, way: Vector3, spin: Vector3, lasts: number }
local function glass(body: Body, bows: { number }, bowSeconds: number, lifts: number, breaks: number): Prop
    local home, began = CFrame.identity, 0
    local folder = newFolder()
    local reflections: { Reflection } = {}
    for _, bowsAt in bows do
        local model, parts = body.copy()
        if model and model.PrimaryPart then
            local clear: { [BasePart]: number } = {}
            for _, part in parts do
                clear[part] = part.Transparency
                part.Transparency += (1 - part.Transparency) * CLEAR
            end
            table.insert(reflections, { model = model, parts = clear, bowsAt = bowsAt, bows = false })
        end
    end
    local shards: { Shard } = {}
    local random = Random.new(50)
    for index = 1, SHARDS do
        local part = Instance.new("WedgePart")
        setUp(part)
        part.Material = Enum.Material.Glass
        part.Color = SHARD_COLORS[index % #SHARD_COLORS + 1]
        part.Reflectance = 0.25
        part.Transparency = 1
        part.Size = Vector3.new(0.08, random:NextNumber(0.35, 1.1), random:NextNumber(0.25, 0.7))
        part.Parent = folder
        local shard: Shard = {
            part = part, lasts = random:NextNumber(0.9, 1.6),
            way = Vector3.new(random:NextNumber(-7, 7), random:NextNumber(0, 8), random:NextNumber(-8, 4)),
            spin = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-9, 9), random:NextNumber(-9, 9)),
        }
        table.insert(shards, shard)
    end
    local flash = Instance.new("PointLight")
    flash.Color, flash.Range, flash.Brightness = SHARD_COLORS[2], 20, 0
    flash.Parent = shards[1].part
    local crown: Loose? = nil

    local function bow(age: number)
        for _, one in reflections do
            local part = (age - one.bowsAt) / bowSeconds
            if part >= 0 and not one.bows then
                one.bows = true
                one.model:SetAttribute("SpawnedAt", began + one.bowsAt)
                one.model:SetAttribute("Pose", "MirrorBow")
            end
            local gone = CLEAR + (1 - CLEAR) * math.clamp((part - BOWED) / (1 - BOWED), 0, 1)
            for limb, clear in one.parts do
                limb.Transparency = clear + (1 - clear) * gone
            end
        end
    end

    local function shatter(since: number)
        local from = home * HELD
        flash.Brightness = math.max(0, 1 - since / 0.35) * 5
        for index, shard in shards do
            local offset = Vector3.new(math.cos(index * 2.4) * 1.5, math.sin(index * 2.4) * 1.4, 0)
            local at = (from * CFrame.new(offset)).Position + home:VectorToWorldSpace(shard.way) * since
            local y = at.Y - FALL / 2 * since * since
            local isDown = y < home.Y + FLOOR
            local turned = if isDown then math.min(since, 0.8) else since
            shard.part.CFrame = CFrame.new(at.X, math.max(y, home.Y + FLOOR), at.Z)
                * CFrame.Angles(shard.spin.X * turned, shard.spin.Y * turned, shard.spin.Z * turned)
            shard.part.Transparency = 0.15 + 0.85 * math.clamp((since - shard.lasts) / 0.6, 0, 1)
        end
    end

    return {
        begin = function(startedAt, at)
            home, began = at, startedAt
            folder.Parent = Workspace
            for index, one in reflections do
                local place = PLACES[(index - 1) % #PLACES + 1]
                local root = one.model.PrimaryPart :: BasePart
                -- A little towards her.
                root.CFrame = home * CFrame.new(place + Vector3.new(0, body.height, 0)) * CFrame.Angles(0, math.rad(place.X * 3), 0)
                one.model:SetAttribute("SpawnedAt", startedAt)
                one.model:SetAttribute("Pose", "Idle")
                one.model.Parent = Workspace
                StalkerAnimator.adopt(one.model)
            end
        end,
        step = function(age)
            bow(age)
            if age < lifts then
                return
            end
            crown = crown or body.loosen({ "Halo", "CrownGlow" })
            local held = crown
            if held then
                held.put(held.from:Lerp(home * HELD, CutsceneShots.during({ from = lifts, to = lifts + 0.6 }, age)))
                held.fade(if age >= breaks then 1 else 0)
            end
            if age >= breaks then
                shatter(age - breaks)
            end
        end,
        settle = function()
            bow(LATER)
            folder:Destroy()
        end,
        close = function()
            folder:Destroy()
            for _, one in reflections do
                one.model:Destroy()
            end
        end,
    }
end

-- Riftmason. Where the slabs belong and how far they drifted off: east, up, south, and how much they tilt in degrees.
local SLAB = "floor_shifted_slab"
-- Darker than it is, like the floor of this room.
local SLAB_TINT, TREAD_TINT = Color3.fromRGB(112, 114, 142), Color3.fromRGB(176, 178, 206)
local SLABS: { { at: Vector3, off: Vector3, tilt: Vector3, turn: number } } = {
    { at = Vector3.new(-6.2, 0, -4.2), off = Vector3.new(-2.4, 3.4, -1), tilt = Vector3.new(24, 0, -18), turn = 0 },
    { at = Vector3.new(6.2, 0, -5), off = Vector3.new(2.6, 5, 0.6), tilt = Vector3.new(-20, 0, 26), turn = 90 },
    { at = Vector3.new(-7.4, 0, 1.6), off = Vector3.new(-3, 6, 1.4), tilt = Vector3.new(14, 0, 34), turn = 180 },
    { at = Vector3.new(7.4, 0, 1), off = Vector3.new(3.2, 2.6, 1), tilt = Vector3.new(-30, 0, -10), turn = 270 },
    { at = Vector3.new(-3.4, 0, 6.4), off = Vector3.new(-1, 7.4, 3), tilt = Vector3.new(28, 0, 12), turn = 90 },
    { at = Vector3.new(4, 0, 6.6), off = Vector3.new(1.4, 4.4, 3.4), tilt = Vector3.new(-16, 0, -28), turn = 0 },
}
-- The last one waits in front of him.
local LAST_AT, LAST_HEIGHT = Vector3.new(0, 0, -5.2), 3.6
local SLAB_SCALE = Vector3.new(1.35, 1.35, 1.35)
-- The flight is made of the same slabs, one tread after the other towards the gate. The first lies at `STEPS_AT`.
local TREADS, TREAD_SCALE = 5, Vector3.new(1.8, 1.9, 0.5)
local TREAD_UP, TREAD_BACK, STEPS_AT = 0.62, 1.5, Vector3.new(0, 0.45, -2)
local DUST = Color3.fromRGB(150, 150, 172)

type Piece = { part: BasePart, offset: CFrame }
local function put(pieces: { Piece }, at: CFrame)
    for _, piece in pieces do
        piece.part.CFrame = at * piece.offset
    end
end

local function stones(closes: CutsceneShots.Span, sets: CutsceneShots.Span, steps: CutsceneShots.Span): Prop
    local home = CFrame.identity
    local folder = newFolder()
    local slabs: { { Piece } } = {}
    local treads: { { Piece } } = {}
    local puffed: { [number]: boolean } = {}
    task.spawn(KitLibrary.load, SLAB)

    local function make(scale: Vector3, tint: Color3): { Piece }
        local pieces: { Piece } = {}
        for _, part in KitLibrary.place(SLAB, CFrame.identity, folder, scale) do
            local surface = part:FindFirstChildOfClass("SurfaceAppearance")
            if surface then
                surface.Color = tint
            end
            local piece: Piece = { part = part, offset = part.CFrame }
            table.insert(pieces, piece)
        end
        return pieces
    end

    -- Stone dust where a slab lands.
    local function puff(index: number, at: Vector3, amount: number)
        if puffed[index] then
            return
        end
        puffed[index] = true
        local part = Instance.new("Part")
        setUp(part)
        part.Transparency, part.Size, part.CFrame = 1, Vector3.new(5, 0.2, 5), home * CFrame.new(at)
        part.Parent = folder
        local dust = Instance.new("ParticleEmitter")
        dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
        dust.Color = ColorSequence.new(DUST)
        dust.Size = NumberSequence.new(1, 3.4)
        dust.Transparency = NumberSequence.new(0.55, 1)
        dust.Lifetime, dust.Speed = NumberRange.new(0.5, 1.1), NumberRange.new(2, 6)
        dust.SpreadAngle = Vector2.new(80, 80)
        dust.Drag, dust.Rate, dust.Enabled = 3, 0, false
        dust.Parent = part
        dust:Emit(amount)
    end

    local function step(age: number, isQuiet: boolean)
        local open = 1 - CutsceneShots.during(closes, age)
        for index, slab in SLABS do
            -- Each a little after the one before.
            local off = math.clamp(open * 1.5 - (#SLABS - index) * 0.1, 0, 1)
            local turned = CFrame.Angles(math.rad(slab.tilt.X * off), math.rad(slab.turn), math.rad(slab.tilt.Z * off))
            put(slabs[index] or {}, home * CFrame.new(slab.at + slab.off * off) * turned)
            if off == 0 and not isQuiet then
                puff(index, slab.at, 8)
            end
        end
        local down = math.clamp((age - sets.from) / (sets.to - sets.from), 0, 1) ^ 3
        local hover = math.sin(age * 2.2) * 0.2 * (1 - down)
        put(slabs[#SLABS + 1] or {}, home * CFrame.new(LAST_AT + Vector3.new(0, LAST_HEIGHT * (1 - down) + hover, 0))
            * CFrame.Angles(math.rad(10 * (1 - down)), math.rad(180), 0))
        if down == 1 and not isQuiet then
            puff(#SLABS + 1, LAST_AT, 26)
        end
        -- Out of the floor, the lowest first.
        for index, tread in treads do
            local from = steps.from + (steps.to - steps.from) * 0.6 * (index - 1) / (TREADS - 1)
            local up = CutsceneShots.during({ from = from, to = from + (steps.to - steps.from) * 0.4 }, age)
            local at = STEPS_AT + Vector3.new(0, TREAD_UP * (index - 1), TREAD_BACK * (index - 1))
            put(tread, home * CFrame.new(at.X, at.Y - (at.Y + 0.7) * (1 - up), at.Z))
            if up > 0 and not isQuiet then
                puff(#SLABS + 1 + index, Vector3.new(0, 0, at.Z), 10)
            end
        end
    end

    return {
        begin = function(_, at)
            home = at
            for index = 1, #SLABS + 1 do
                slabs[index] = make(SLAB_SCALE, SLAB_TINT)
            end
            for index = 1, TREADS do
                treads[index] = make(TREAD_SCALE, TREAD_TINT)
            end
            step(0, true)
            folder.Parent = Workspace
        end,
        step = function(age)
            step(age, false)
        end,
        settle = function()
            step(LATER, true)
            if #(treads[1] or {}) > 0 then
                -- So that the player walks up the steps and not through them. They rise towards the gate.
                local ramp = Instance.new("WedgePart")
                setUp(ramp)
                local height, deep = STEPS_AT.Y + TREAD_UP * (TREADS - 1), TREAD_BACK * TREADS
                ramp.CanCollide, ramp.Transparency, ramp.Size = true, 1, Vector3.new(4 * TREAD_SCALE.X, height, deep)
                ramp.CFrame = home * CFrame.new(STEPS_AT.X, height / 2, STEPS_AT.Z + (deep - TREAD_BACK) / 2)
                ramp.Parent = folder
            end
        end,
        close = function()
            folder:Destroy()
        end,
    }
end

-- The Uncrowned. The seat is two pillars with nothing between them, until the daylight comes through.
local SEAT = "landmark_empty_dais"
local DAY = Color3.fromRGB(255, 240, 208)
-- The light between the pillars: how wide and high it gets, and where its foot is.
local GAP, GAP_HEIGHT, GAP_FOOT = 7, 15, 3.2
local SLIP_SECONDS, ROLL_SECONDS, ROLLS = 0.45, 1.7, 3
-- A crown that stands on its edge and one that lies, from the middle to the floor.
local EDGE, FLAT = 1.05, 0.26

local function throne(body: Body, seat: vector, slips: number, rests: vector, daylight: CutsceneShots.Span): Prop
    local home = CFrame.identity
    local folder = newFolder()
    local crown: Loose? = nil
    task.spawn(KitLibrary.load, SEAT)
    local slit, haze = Instance.new("Part"), Instance.new("Part")
    for part, clear in { [slit] = 0, [haze] = 0.72 } do
        setUp(part)
        part.Material, part.Color, part.Transparency = Enum.Material.Neon, DAY, clear
    end
    local light = Instance.new("SurfaceLight")
    light.Face, light.Angle, light.Color, light.Range, light.Brightness = Enum.NormalId.Front, 120, DAY, 60, 0
    light.Parent = slit

    local function step(age: number)
        local open = CutsceneShots.during(daylight, age)
        local foot = home * CFrame.new(vector3(seat)) * CFrame.new(0, GAP_FOOT + GAP_HEIGHT / 2, 0)
        slit.Parent = if open > 0 then folder else nil
        haze.Parent = slit.Parent
        slit.Size = Vector3.new(math.max(GAP * open, 0.1), GAP_HEIGHT, 0.2)
        slit.CFrame = foot
        haze.Size = Vector3.new(math.min(GAP * open + 1.2, GAP + 0.6), GAP_HEIGHT + 0.8, 0.1)
        haze.CFrame = foot * CFrame.new(0, 0, -0.4)
        light.Brightness = 2 * open
        if age < slips then
            return
        end
        crown = crown or body.loosen({ "Halo" })
        local fallen = crown
        if fallen then
            local from = home:ToObjectSpace(fallen.from)
            local since = age - slips
            local target = vector3(rests)
            if since < SLIP_SECONDS then
                -- Over the back of his head and down.
                local part = since / SLIP_SECONDS
                local z = from.Z - 2.4 * part
                fallen.put(home * CFrame.new(from.X, from.Y + (EDGE - from.Y) * part * part, z) * CFrame.Angles(math.rad(-100 * part), 0, 0))
            else
                local part = math.min((since - SLIP_SECONDS) / ROLL_SECONDS, 1)
                local along = 1 - (1 - part) ^ 2
                local start = Vector3.new(from.X, 0, from.Z - 2.4)
                local turn = math.rad(-100 - (360 * ROLLS - 10) * along)
                -- The last turn ends flat on the floor.
                local y = FLAT + (EDGE - FLAT) * math.abs(math.cos(turn))
                local at = start:Lerp(target, along)
                fallen.put(home * CFrame.new(at.X, y, at.Z) * CFrame.Angles(0, math.rad(24 * along), 0) * CFrame.Angles(turn, 0, 0))
            end
        end
    end

    return {
        begin = function(_, at)
            home = at
            KitLibrary.place(SEAT, home * CFrame.new(vector3(seat)), folder)
            folder.Parent = Workspace
        end,
        step = step,
        settle = function()
            step(LATER)
        end,
        close = function()
            folder:Destroy()
            slit:Destroy()
            haze:Destroy()
        end,
    }
end

-- Made while the boss still lives, so that everything is there at the end.
local function new(farewell: Farewell, body: Body): Prop
    local props = farewell.props
    if props.drops then
        return chains(body, props.drops)
    elseif props.bows and props.bowSeconds and props.lifts and props.breaks then
        return glass(body, props.bows, props.bowSeconds, props.lifts, props.breaks)
    elseif props.closes and props.sets and props.steps then
        return stones(props.closes, props.sets, props.steps)
    elseif props.seat and props.slips and props.crownRests and props.daylight then
        return throne(body, props.seat, props.slips, props.crownRests, props.daylight)
    end
    return NONE
end

return table.freeze({ new = new })
