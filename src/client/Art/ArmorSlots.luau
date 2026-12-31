--!strict
-- Where each piece of Gemini's armor sits on a body. The artist made every piece around its own middle, looking along +Z.
-- A Roblox body looks along -Z, so the set is turned round, and what the artist calls left is worn on the right.
-- `at` is from the middle of the limb, `body` the size of that limb in the artist's drawing. Studs. Plain numbers for tests.
export type Slot = { limb: string, at: { number }, body: { number } }

local function slot(limb: string, y: number, w: number, h: number, d: number): Slot
    return { limb = limb, at = { 0, y, 0 }, body = { w, h, d } }
end

local r15: { [string]: Slot } = {
    Helmet = slot("Head", 0, 1.2, 1.2, 1.2),
    -- Drawn for a body of one piece, whose middle is a little lower than that of the upper half.
    Cuirass = slot("UpperTorso", -0.2, 2, 1.6, 1), Back = slot("UpperTorso", -0.2, 2, 1.6, 1), Accent = slot("UpperTorso", -0.2, 2, 1.6, 1),
    LeftPauldron = slot("RightUpperArm", 0.1, 1, 1.17, 1), RightPauldron = slot("LeftUpperArm", 0.1, 1, 1.17, 1),
    LeftGauntlet = slot("RightLowerArm", -0.4, 1, 1.05, 1), RightGauntlet = slot("LeftLowerArm", -0.4, 1, 1.05, 1),
    LeftGreave = slot("RightLowerLeg", 0, 1, 1.19, 1), RightGreave = slot("LeftLowerLeg", 0, 1, 1.19, 1),
}
local r6: { [string]: Slot } = {
    -- The head of this body is a wide box with a smaller head drawn in it.
    Helmet = slot("Head", 0, 2, 1, 1),
    Cuirass = slot("Torso", 0, 2, 2, 1), Back = slot("Torso", 0, 2, 2, 1), Accent = slot("Torso", 0, 2, 2, 1),
    LeftPauldron = slot("Right Arm", 0.5, 1, 2, 1), RightPauldron = slot("Left Arm", 0.5, 1, 2, 1),
    LeftGauntlet = slot("Right Arm", -0.8, 1, 2, 1), RightGauntlet = slot("Left Arm", -0.8, 1, 2, 1),
    LeftGreave = slot("Right Leg", -0.5, 1, 2, 1), RightGreave = slot("Left Leg", -0.5, 1, 2, 1),
}
-- An odd body never makes a piece tiny or huge.
local LEAST, MOST = 0.6, 1.6

-- "LeftPauldron_metal" is a part of the left pauldron.
local function of(piece: string, isR15: boolean): Slot?
    local name = string.match(piece, "^(%a+)_")
    return if name then (if isR15 then r15 else r6)[name] else nil
end

local function scale(slotOf: Slot, width: number, height: number, depth: number): (number, number, number)
    local body = slotOf.body
    return math.clamp(width / body[1], LEAST, MOST), math.clamp(height / body[2], LEAST, MOST), math.clamp(depth / body[3], LEAST, MOST)
end

return table.freeze({ of = of, scale = scale })
