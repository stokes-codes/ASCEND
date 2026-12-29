--!strict
-- Fits Gemini's armor boxes to one limb of a real avatar, whatever its proportions. The kit was drawn around one body
-- in torso coordinates. Each limb takes its boxes from there and stretches them to its own size. Plain numbers.
export type Place = {
    x: number, y: number, z: number, w: number, h: number, d: number,
    -- Degrees.
    tiltX: number, tiltZ: number,
}
-- `at` is the middle of the limb in the kit and `size` what the kit covers there.
type Fit = { x: number, y: number, w: number, h: number, d: number }

local FITS: { [string]: Fit } = {
    UpperTorso = { x = 0, y = 0, w = 1.9, h = 1.6, d = 0.98 },
    UpperArm = { x = 1.3, y = 0.17, w = 0.58, h = 1.169, d = 0.72 },
    LowerArm = { x = 1.29, y = -0.42, w = 0.52, h = 1.052, d = 0.62 },
    -- R6 has one arm part from the shoulder to the hand.
    Torso = { x = 0, y = 0, w = 1.9, h = 1.72, d = 0.98 },
    Arm = { x = 1.29, y = 0, w = 0.56, h = 1.75, d = 0.68 },
}

-- `limb` is the name of the body part, in R15 or R6.
local function place(limb: string, box: { number }, width: number, height: number, depth: number): Place
    local side = if string.find(limb, "Left", 1, true) then -1 else 1
    local plain = string.gsub(string.gsub(string.gsub(limb, "Left", ""), "Right", ""), " ", "")
    local fit = FITS[plain]
    local wide, high, deep = width / fit.w, height / fit.h, depth / fit.d
    return {
        x = (box[1] - fit.x * side) * wide,
        y = (box[2] - fit.y) * high,
        z = box[3] * deep,
        w = box[4] * wide,
        h = box[5] * high,
        d = box[6] * deep,
        tiltX = box[7] or 0,
        tiltZ = box[8] or 0,
    }
end

return table.freeze({ place = place })
