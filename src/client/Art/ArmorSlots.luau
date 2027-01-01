--!strict
-- Where each piece of Gemini's armor sits on a body. The artist made every piece around its own middle, looking along +Z.
-- A Roblox body looks along -Z, so the set is turned round, and what the artist calls left is worn on the right.
-- `at` is from the middle of the limb, `body` the size of that limb in the artist's drawing. Studs. Plain numbers for tests.
export type Slot = { limb: string, at: { number }, body: { number }, isOrnament: boolean?, isBack: boolean? }

local function slot(limb: string, y: number, w: number, h: number, d: number): Slot
    return { limb = limb, at = { 0, y, 0 }, body = { w, h, d } }
end

-- A round sign on the chest. It keeps its shape where a plate may stretch.
local function ornament(on: Slot): Slot
    on.isOrnament = true
    return on
end
local function back(on: Slot): Slot
    on.isBack = true
    return on
end

local r15: { [string]: Slot } = {
    Helmet = slot("Head", 0, 1.2, 1.2, 1.2),
    -- Drawn for a body of one piece, whose middle is a little lower than that of the upper half.
    Cuirass = slot("UpperTorso", -0.2, 2, 1.6, 1), Back = back(slot("UpperTorso", -0.2, 2, 1.6, 1)), Accent = ornament(slot("UpperTorso", -0.2, 2, 1.6, 1)),
    LeftPauldron = slot("RightUpperArm", 0.1, 1, 1.17, 1), RightPauldron = slot("LeftUpperArm", 0.1, 1, 1.17, 1),
    LeftGauntlet = slot("RightLowerArm", -0.4, 1, 1.05, 1), RightGauntlet = slot("LeftLowerArm", -0.4, 1, 1.05, 1),
    LeftGreave = slot("RightLowerLeg", 0, 1, 1.19, 1), RightGreave = slot("LeftLowerLeg", 0, 1, 1.19, 1),
}
local r6: { [string]: Slot } = {
    -- The head of this body is a wide box with a smaller head drawn in it.
    Helmet = slot("Head", 0, 2, 1, 1),
    Cuirass = slot("Torso", 0, 2, 2, 1), Back = back(slot("Torso", 0, 2, 2, 1)), Accent = ornament(slot("Torso", 0, 2, 2, 1)),
    LeftPauldron = slot("Right Arm", 0.5, 1, 2, 1), RightPauldron = slot("Left Arm", 0.5, 1, 2, 1),
    LeftGauntlet = slot("Right Arm", -0.8, 1, 2, 1), RightGauntlet = slot("Left Arm", -0.8, 1, 2, 1),
    LeftGreave = slot("Right Leg", -0.5, 1, 2, 1), RightGreave = slot("Left Leg", -0.5, 1, 2, 1),
}
-- An odd body never makes a piece tiny or huge.
local LEAST, MOST = 0.6, 1.6
-- A limb of a newer avatar is drawn at an angle inside its part. Armor never leans more than this.
local MOST_LEAN = math.rad(45)
-- Of a part's own width. What is left of it cannot be thinner.
local THINNEST = 0.6

-- Which of the player's own things armor replaces. Layered clothes puff out through the plates.
local HEAD = { Hat = true, Hair = true, Face = true }
local BODY = {
    Back = true, Front = true, Shoulder = true, Neck = true, Waist = true,
    Jacket = true, Sweater = true, Shirt = true, TShirt = true,
}
-- Where an accessory hangs that is too old to say what it is.
local HANGS: { { zone: string, at: { string } } } = {
    { zone = "Head", at = { "^Hat", "^Hair", "^Face" } }, { zone = "Body", at = { "^Body", "^Neck", "Shoulder", "Collar", "^Waist" } },
}

-- "LeftPauldron_metal" is a part of the left pauldron.
local function of(piece: string, isR15: boolean): Slot?
    local name = string.match(piece, "^(%a+)_")
    return if name then (if isR15 then r15 else r6)[name] else nil
end
-- False while the parts of a new body are still arriving. The head comes last, and a set that is built before it has no
-- helmet. The hand is for the sword.
local function isWhole(has: (limb: string) -> boolean): boolean
    local isR15 = has("UpperTorso")
    if not isR15 and not has("Torso") then
        return false
    end
    local slots: { [string]: Slot } = if isR15 then r15 else r6
    for _, place in slots do
        if not has(place.limb) then
            return false
        end
    end
    return not isR15 or has("RightHand")
end

local function scale(slotOf: Slot, width: number, height: number, depth: number): (number, number, number)
    local body = slotOf.body
    return math.clamp(width / body[1], LEAST, MOST), math.clamp(height / body[2], LEAST, MOST), math.clamp(depth / body[3], LEAST, MOST)
end

-- One size for both ways across the chest.
local function ornamentScale(slotOf: Slot, width: number, height: number, depth: number): (number, number, number)
    local x, y, z = scale(slotOf, width, height, depth)
    local even = math.sqrt(x * y)
    return even, even, z
end

-- The direction of a limb from its lower joint to its upper one, in the space of its part. Straight up for a straight limb.
local function lean(upper: vector, lower: vector): vector
    local way = upper - lower
    local beside = math.sqrt(way.x * way.x + way.z * way.z)
    if way.y <= 0 or beside < 1e-4 then
        return vector.create(0, 1, 0)
    end
    local angle = math.min(math.atan2(beside, way.y), MOST_LEAN)
    return vector.create(way.x / beside * math.sin(angle), math.cos(angle), way.z / beside * math.sin(angle))
end

-- Where the limb runs at the middle of its part, and how wide and deep that leaves it. Never more than a quarter aside.
local function centre(upper: vector, lower: vector, width: number, depth: number): (number, number, number, number)
    local tall = upper.y - lower.y
    if tall < 0.05 then
        return 0, 0, width, depth
    end
    local part = upper.y / tall
    local x = math.clamp(upper.x + (lower.x - upper.x) * part, -width / 4, width / 4)
    local z = math.clamp(upper.z + (lower.z - upper.z) * part, -depth / 4, depth / 4)
    return x, z, width - 2 * math.abs(x), depth - 2 * math.abs(z)
end

-- The part is the box around a limb. One that leans in it is thinner than the box.
local function thickness(width: number, height: number, depth: number, way: vector): (number, number, number)
    local function across(size: number, sine: number): number
        local s = math.abs(sine)
        local even = 1 - 2 * s * s
        local real = if even > 0.1 then (size * math.sqrt(1 - s * s) - height * s) / even else 0
        return if s < 1e-4 then size else math.clamp(real, size * THINNEST, size)
    end
    return across(width, way.x), height, across(depth, way.z)
end

-- "Head" goes under a helmet, "Body" under everything else. Nil stays as it is.
local function zone(kind: string, attachment: string?): string?
    if HEAD[kind] then
        return "Head"
    elseif BODY[kind] then
        return "Body"
    elseif kind == "Unknown" and attachment then
        for _, place in HANGS do
            for _, pattern in place.at do
                if string.find(attachment, pattern) then
                    return place.zone
                end
            end
        end
    end
    return nil
end

return table.freeze({ of = of, isWhole = isWhole, scale = scale, ornament = ornamentScale, lean = lean, centre = centre, thickness = thickness, zone = zone })
