--!strict
-- The three swords as plain boxes, in studs. The hand holds the sword at zero and the blade goes up along Y.
-- Stand-ins until Gemini's models may be uploaded. Never the yellow of an enemy warning.
-- One box: x, y, z, width (thin), height, depth (the cutting edge looks along -Z), paint, tilt in degrees.
export type Box = { any }
export type Paint = { r: number, g: number, b: number, material: string }
export type Shape = { boxes: { Box }, paints: { [string]: Paint }, length: number }

local function paint(r: number, g: number, b: number, material: string): Paint
    return { r = r, g = g, b = b, material = material }
end

local function shape(boxes: { Box }, paints: { [string]: Paint }): Shape
    local length = 0
    for _, box in boxes do
        length = math.max(length, box[2] + box[5] / 2)
    end
    return { boxes = boxes, paints = paints, length = length }
end

local shapes: { [string]: Shape } = {
    -- A short, broad blade with an ember line.
    cinder_edge = shape({
        { 0, 0, 0, 0.2, 1, 0.2, "grip" }, { 0, -0.58, 0, 0.3, 0.2, 0.3, "trim" },
        { 0, 0.58, 0, 0.26, 0.2, 1.05, "trim" },
        { 0, 1.7, 0, 0.12, 2.1, 0.5, "blade" }, { 0, 1.7, 0, 0.15, 1.9, 0.09, "glow" },
        { 0, 2.8, 0, 0.1, 0.36, 0.36, "blade", 45 },
    }, {
        grip = paint(44, 34, 34, "Fabric"), trim = paint(98, 74, 62, "CorrodedMetal"),
        blade = paint(92, 88, 98, "Metal"), glow = paint(214, 74, 48, "Neon"),
    }),
    -- A straight knight's sword with a violet stone.
    keepers_oath = shape({
        { 0, 0, 0, 0.2, 1.1, 0.2, "grip" }, { 0, -0.66, 0, 0.3, 0.3, 0.3, "glow", 45 },
        { 0, 0.62, 0, 0.26, 0.18, 1.5, "trim" }, { 0, 0.62, 0.78, 0.3, 0.34, 0.16, "trim" },
        { 0, 0.62, -0.78, 0.3, 0.34, 0.16, "trim" }, { 0, 0.62, 0, 0.32, 0.28, 0.28, "glow", 45 },
        { 0, 2.06, 0, 0.12, 2.7, 0.42, "blade" }, { 0, 2, 0, 0.15, 2.5, 0.07, "trim" },
        { 0, 3.46, 0, 0.1, 0.3, 0.3, "blade", 45 },
    }, {
        grip = paint(50, 42, 66, "Fabric"), trim = paint(146, 160, 178, "Metal"),
        blade = paint(196, 202, 216, "Metal"), glow = paint(168, 112, 232, "Neon"),
    }),
    -- A long dark fang with teeth along the back.
    hollowfang = shape({
        { 0, 0, 0, 0.22, 1.3, 0.22, "grip" }, { 0, -0.78, 0, 0.34, 0.34, 0.34, "trim", 45 },
        { 0, 0.76, -0.3, 0.28, 0.24, 0.9, "trim", 24 }, { 0, 0.76, 0.3, 0.28, 0.24, 0.9, "trim", -24 },
        { 0, 2.3, 0, 0.16, 3, 0.56, "blade" }, { 0, 2.3, -0.26, 0.18, 2.8, 0.08, "glow" },
        { 0, 1.6, 0.3, 0.12, 0.34, 0.34, "blade", 45 }, { 0, 2.3, 0.3, 0.12, 0.34, 0.34, "blade", 45 },
        { 0, 3, 0.3, 0.12, 0.34, 0.34, "blade", 45 }, { 0, 3.86, -0.12, 0.12, 0.7, 0.36, "blade", 20 },
    }, {
        grip = paint(30, 27, 38, "Fabric"), trim = paint(90, 85, 104, "Metal"),
        blade = paint(46, 42, 58, "Metal"), glow = paint(120, 160, 255, "Neon"),
    }),
}

return table.freeze({ shapes = table.freeze(shapes) })
